# =============================================================================
# 03_current_year.R
# R translation of programs/run_model/baseline_2026/pgm_current_yr.do
#
# PURPOSE: a "nowcast."
# NHEA data arrive with a lag; the latest vintage ends in 2023. But faster
# surveys already cover 2024 and 2025: KFF's employer survey and a BLS health
# insurance cost series. This step fills the gap between the last NHEA year and
# the start of the forecast by translating survey growth into NHEA growth.
#
# HOW
# 1. Regress NHEA premium growth on BLS, KFF-single and KFF-family growth over
#    every year where all four exist (2004 to 2023):
#      dln(prem_t) = a + b1 * BLS_t + b2 * KFF_single_t + b3 * KFF_family_t + e_t
# 2. From the first forecast year (current_yr = 2024) on, replace NHEA growth
#    with the fitted value and roll the level forward:
#      prem_t = prem_{t-1} * exp(fitted_t)
#    Years with no survey data (2026 on) come out missing; the main forecast
#    takes over from there.
#
# This is done four times: nominal and age/sex-adjusted premiums, each for the
# previous and current data vintages. Note the regression is in nominal terms;
# the macro variables do not enter here.
# =============================================================================

nowcast_one <- function(df, level_col, bls_col, kff_single_col, kff_family_col, current_yr) {
  year <- df$year
  level <- df[[level_col]]
  growth <- log(level) - log(lag_year(level, year))

  reg_data <- tibble::tibble(
    growth = growth,
    bls = df[[bls_col]],
    kff_single = df[[kff_single_col]],
    kff_family = df[[kff_family_col]]
  )
  # lm() drops incomplete rows, as Stata's regress does.
  fit <- stats::lm(growth ~ bls + kff_single + kff_family, data = reg_data)
  fitted_all <- stats::predict(fit, newdata = reg_data)   # NA where any survey value is missing

  # Overwrite growth from current_yr on, then rebuild the level row by row.
  nowcast_rows <- year >= current_yr
  growth[nowcast_rows] <- fitted_all[nowcast_rows]
  level <- fill_levels_recursively(level, exp(fitted_all), fill_rows = nowcast_rows)
  pchange <- level / lag_year(level, year) - 1

  list(level = level, pchange = pchange, fit = fit)
}

run_current_year <- function(merged, phi_vintage, phi_vintage_prev,
                             kff_vintage, kff_vintage_prev,
                             bls_vintage, bls_vintage_prev,
                             current_yr, current_yr_prev) {

  specs <- tibble::tribble(
    ~phi,             ~kff,             ~bls,             ~cy,
    phi_vintage_prev, kff_vintage_prev, bls_vintage_prev, current_yr_prev,
    phi_vintage,      kff_vintage,      bls_vintage,      current_yr
  )

  out <- tibble::tibble(year = merged$year)
  fits <- list()

  for (i in seq_len(nrow(specs))) {
    s <- specs[i, ]
    for (demo in c(FALSE, TRUE)) {
      stem <- if (demo) "prem_demo" else "prem"
      res <- nowcast_one(
        merged,
        level_col      = paste0(stem, "_", s$phi),
        bls_col        = paste0("lndiff_prem_bls_", s$bls),
        kff_single_col = paste0("lndiff_prem_kff_single_", s$kff),
        kff_family_col = paste0("lndiff_prem_kff_family_", s$kff),
        current_yr     = s$cy
      )
      # Stata renames prem_2024 -> prem_current_2024, etc.
      out[[paste0(stem, "_current_", s$phi)]] <- res$level
      out[[paste0("pchange_", stem, "_current_", s$phi)]] <- res$pchange
      fits[[paste0("nowcast_", stem, "_", s$phi)]] <- res$fit
    }
  }

  # Keep years with a current-vintage growth rate (drops 1987 and 2026+).
  keep <- !is.na(out[[paste0("pchange_prem_demo_current_", phi_vintage)]])
  list(data = out[keep, ], fits = fits)
}
