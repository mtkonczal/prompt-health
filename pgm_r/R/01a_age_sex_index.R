# =============================================================================
# 01a_age_sex_index.R
# R translation of programs/prep_raw_data/cps/2025/create_age_sex_index.do
#
# PURPOSE
# Measure how the age and sex mix of the privately insured changes over time,
# in terms of what that mix implies for health spending. Older enrollees cost
# more, so if the insured population ages, spending per enrollee rises even if
# nothing else changes. Dividing NHEA spending per enrollee by this index
# (01_generate_premiums.R) strips that out.
#
# HOW
# For each CPS ASEC survey year:
#   1. Keep people with private coverage, ages 0-64.
#        Survey years before 2014: HCOVPRIV == 2 ("covered"), weight HINSWT
#        Survey years 2014 on:    PHINSUR == 2 ("yes"),     weight ASECWT
#      CBO switches variables in 2014, when the Census Bureau redesigned the
#      ASEC health insurance questions.
#   2. Compute each single-year age by sex cell's share of the weighted
#      privately insured population (shares sum to 1 across both sexes).
#   3. Multiply each share by Yamamoto's (2013) relative cost factor for that
#      age and sex, and sum: index_y = sum_a [ m_share(a) * malefact(a) + f_share(a) * femfact(a) ].
# Then:
#   4. Copy the 1988 value back to 1984-1987 (no ASEC health data used before 1988).
#   5. Normalize so the latest survey year equals 1.
#   6. Subtract 1 from the year. The ASEC asks about coverage in the previous
#      calendar year, so survey year 2025 describes calendar 2024.
#
# INPUT
#   micro: person-level ASEC data with YEAR, AGE, SEX, HCOVPRIV, PHINSUR,
#          HINSWT, ASECWT (from an IPUMS extract, numeric codes)
#   yamamoto: prepped_data/yamamoto/yamamoto_index.csv (age, malefact, femfact)
# =============================================================================

# Step 1-2: weighted age/sex shares of the privately insured, by survey year.
# Returns the same layout as CBO's male_female_matrix.csv.
age_sex_shares <- function(micro, first_year = 1988, last_year) {
  micro |>
    dplyr::filter(YEAR >= first_year, YEAR <= last_year) |>
    dplyr::filter((YEAR < 2014 & HCOVPRIV == 2) | (YEAR >= 2014 & PHINSUR == 2)) |>
    dplyr::mutate(w = dplyr::if_else(YEAR <= 2013, as.numeric(HINSWT), as.numeric(ASECWT))) |>
    dplyr::filter(AGE >= 0, AGE <= 64, SEX %in% c(1, 2)) |>
    dplyr::group_by(year = YEAR) |>
    dplyr::mutate(total = sum(w, na.rm = TRUE)) |>
    dplyr::group_by(year, age = AGE, sex = SEX) |>
    dplyr::summarise(share = sum(w, na.rm = TRUE) / dplyr::first(total), .groups = "drop") |>
    # An empty cell is a zero share, as in Stata's r(sum).
    tidyr::complete(year, age = 0:64, sex = c(1, 2), fill = list(share = 0)) |>
    tidyr::pivot_wider(names_from = sex, values_from = share, names_prefix = "s") |>
    dplyr::transmute(year = as.integer(year), age = as.integer(age),
                     female_popwgt = s2, male_popwgt = s1) |>
    dplyr::arrange(year, age)
}

# Steps 3-6: combine with Yamamoto factors into the normalized index.
build_age_sex_index <- function(shares, yamamoto, cps_vintage) {
  idx <- shares |>
    dplyr::inner_join(yamamoto, by = "age") |>
    dplyr::group_by(year) |>
    dplyr::summarise(index = sum(female_popwgt * femfact + male_popwgt * malefact), .groups = "drop")

  stopifnot(max(idx$year) == cps_vintage, min(idx$year) == 1988)

  idx <- dplyr::bind_rows(
    tibble::tibble(year = 1984:1987, index = idx$index[idx$year == 1988]),
    idx
  ) |>
    dplyr::arrange(year) |>
    dplyr::mutate(real = index / index[year == cps_vintage],
                  year = year - 1L)

  names(idx) <- c("year", paste0("yamamoto_index_", cps_vintage), paste0("real_yamamoto_", cps_vintage))
  idx
}
