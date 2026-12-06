# =============================================================================
# 01_generate_premiums.R
# R translation of programs/prep_raw_data/generate_premiums/2024/generate_premiums.do
#
# PURPOSE
# Build the historical series the whole model is about: private health
# insurance spending per enrollee, from the National Health Expenditure
# Accounts (NHEA). CBO calls this "premiums," though it is really spending per
# privately insured person, which is what premiums have to cover.
#
# Two versions come out:
#   prem       nominal dollars per enrollee
#   prem_demo  the same, divided by an age/sex cost index, so it removes the
#              part of growth caused by the privately insured getting older
#              (or younger). This is the series the forecast is mostly built on.
#
# INPUTS (all prepped files committed in CBO's repo)
#   prepped_data/nhe/<nhe_vintage>/nhe.csv
#       From NHEA Table 21: private health insurance (PHI) spending ($ billions)
#       and enrollment (millions), Medigap spending and enrollment, Medicare
#       spending per enrollee.
#   prepped_data/hit_premiums/HIT_Premiums.csv
#       The ACA's Health Insurance Tax collected through premiums, $ billions,
#       2014 to 2020 (zero in the 2017 and 2019 moratorium years).
#   prepped_data/cps/cps_<cps_vintage>/age_sex_index_<cps_vintage>.csv
#       Age/sex cost index for the privately insured, built from CPS ASEC age
#       and sex counts weighted by Yamamoto (2013) relative cost factors, and
#       normalized to 1 in the latest year.
# =============================================================================

# age_sex_index: optional data frame (year, ..., real_yamamoto_<v>) to use in
# place of CBO's prepped index, e.g. one we built from raw IPUMS data with
# 01a_age_sex_index.R. NULL uses CBO's file.
generate_premiums <- function(repo, phi_vintage, nhe_vintage, cps_vintage, age_sex_index = NULL) {

  # ---- Load the three inputs ----------------------------------------------
  nhe <- read_cbo_csv(file.path(repo, "prepped_data/nhe", nhe_vintage, "nhe.csv"))
  # Strip the vintage suffix (e.g. "total_phi_exp_2023" -> "total_phi_exp").
  names(nhe) <- sub(paste0("_", nhe_vintage, "$"), "", names(nhe))

  hit <- read_cbo_csv(file.path(repo, "prepped_data/hit_premiums/HIT_Premiums.csv")) |>
    dplyr::transmute(year = as.integer(Year), hit_premiums = HIT_Premiums)

  age_sex <- if (is.null(age_sex_index)) {
    read_cbo_csv(file.path(
      repo, "prepped_data/cps", paste0("cps_", cps_vintage),
      paste0("age_sex_index_", cps_vintage, ".csv")
    ))
  } else {
    age_sex_index
  }
  # Stata refers to this as `real_yamamoto`, an abbreviation of
  # real_yamamoto_<cps_vintage>. It is the cost index normalized to the last year.
  age_sex <- dplyr::select(age_sex, year, real_yamamoto = dplyr::starts_with("real_yamamoto"))

  # ---- Merge: keep every NHEA year -----------------------------------------
  # The HIT tax did not exist outside 2014-2020, so missing years are zero.
  df <- nhe |>
    dplyr::mutate(year = as.integer(year)) |>
    dplyr::left_join(hit, by = "year") |>
    dplyr::mutate(hit_premiums = dplyr::coalesce(hit_premiums, 0)) |>
    dplyr::left_join(age_sex, by = "year") |>
    dplyr::arrange(year)
  stopifnot(!anyNA(df$real_yamamoto))   # Stata asserts every NHEA year has an index value

  # ---- Medigap before 2001 -------------------------------------------------
  # NHEA reports Medigap spending only from 2001. Medigap is private insurance
  # for people on Medicare, so it does not belong in a series about the
  # under-65 privately insured. To remove it for earlier years, CBO assumes
  # Medigap spending per enrollee grew at the same rate as Medicare spending
  # per enrollee, and back-casts from the 2001 value.
  medicare_pc_2001 <- df$per_cap_medicare_exp[df$year == 2001]
  medigap_pc_2001  <- df$per_cap_medigap_exp[df$year == 2001]
  df <- df |>
    dplyr::mutate(
      per_cap_medigap_exp = dplyr::if_else(
        year < 2001, per_cap_medicare_exp / medicare_pc_2001 * medigap_pc_2001, per_cap_medigap_exp
      ),
      # enrollment (millions) x dollars per enrollee / 1000 = $ billions
      medigap_exp = dplyr::if_else(
        year < 2001, medigap_enrollment * per_cap_medigap_exp / 1000, medigap_exp
      )
    )

  # ---- Remove Medigap and the HIT tax --------------------------------------
  # Spending: total PHI minus Medigap minus the HIT tax (the tax raised
  # premiums during 2014-2020 without reflecting medical spending).
  # Enrollment: total PHI minus Medigap enrollees.
  df <- df |>
    dplyr::mutate(
      adj_total_phi_exp        = total_phi_exp - medigap_exp - hit_premiums,
      adj_total_phi_enrollment = total_phi_enrollment - medigap_enrollment,
      # $ billions / millions of people x 1000 = dollars per enrollee
      prem      = 1000 * adj_total_phi_exp / adj_total_phi_enrollment,
      # Divide out the age/sex cost index: what spending per enrollee would be
      # if the insured population had the latest year's age/sex mix.
      prem_demo = prem / real_yamamoto
    )

  # ---- Growth rates, then two judgmental fixes -----------------------------
  smooth_series <- function(level, year) {
    growth <- level / lag_year(level, year) - 1

    # ACA implementation: CBO judges 2013 growth was held down and 2014 growth
    # pushed up by ACA transition effects, so it moves half a percentage point
    # from 2014 back to 2013.
    growth[year == 2013] <- growth[year == 2013] + 0.005
    growth[year == 2014] <- growth[year == 2014] - 0.005

    # Rebuild the level from the first year with the adjusted growth rates
    # (Stata: replace prem = L.prem * (1 + pchange) if _n > 1). The 1987
    # starting level is kept as reported; every later year is rebuilt.
    level <- fill_levels_recursively(level, 1 + growth, fill_rows = seq_along(level) > 1)

    # COVID: 2020 spending fell because care was deferred, then rebounded.
    # CBO replaces the 2020 level with the average of 2019 and 2021, so the
    # dip and rebound do not distort growth in either year.
    level[year == 2020] <- mean(level[year %in% c(2019, 2021)])
    growth <- level / lag_year(level, year) - 1

    list(level = level, growth = growth)
  }

  nominal <- smooth_series(df$prem, df$year)
  demo    <- smooth_series(df$prem_demo, df$year)

  out <- tibble::tibble(
    year = df$year,
    prem = nominal$level,
    prem_demo = demo$level,
    pchange_prem = nominal$growth,
    pchange_prem_demo = demo$growth
  )
  names(out)[-1] <- paste0(names(out)[-1], "_", phi_vintage)
  out
}
