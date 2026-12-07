# CBO/JCT letter 60437 (June 24, 2024), p. 3 and Table 3.
# bands is a data.frame with projected-FPL positive-unit proxy counts (millions)
# and allocated credits (billions of 2026 dollars), either at all five Table 3
# bands or pooled above and below 400% FPL.
aca_ptc_cbo_comparison <- function(bands, gross_ptc_B) {
  cbo <- data.frame(
    band = c("lt400", "400_499", "500_599", "600_749", "750_plus"),
    cbo_published_2025_34_avg_entrants_M = c(3.4, 1.4, 1.0, 0.7, 0.4),
    cbo_nominal_mean_ptc = c(7510, 4190, 2980, 2560, 2030),
    cbo_nominal_window_entrant_ptc_B = c(255.4, 58.1, 29.0, 17.1, 8.9)
  )
  # Impute the denominator from reported dollars and mean credit so their
  # product reproduces the cost. Retain the rounded published counts separately.
  cbo$cbo_window_entrant_years_M <- 1000 * cbo$cbo_nominal_window_entrant_ptc_B /
    cbo$cbo_nominal_mean_ptc
  above_ptc_B <- sum(cbo$cbo_nominal_window_entrant_ptc_B[-1L])
  above_years_M <- sum(cbo$cbo_window_entrant_years_M[-1L])
  totals <- data.frame(
    band = c("ge400", "all"),
    cbo_published_2025_34_avg_entrants_M = c(3.5, 6.9),
    cbo_nominal_mean_ptc = c(1000 * above_ptc_B / above_years_M, 5370),
    cbo_nominal_window_entrant_ptc_B = c(above_ptc_B, 368.5),
    cbo_window_entrant_years_M = c(above_years_M, 1000 * 368.5 / 5370)
  )
  fine <- setequal(cbo$band, bands$band)
  stopifnot(
    fine || setequal(c("lt400", "ge400"), bands$band), !anyDuplicated(bands$band),
    all(is.finite(bands$entrants_M)), all(bands$entrants_M >= 0),
    all(is.finite(bands$entrant_ptc_B)), all(bands$entrant_ptc_B >= 0),
    all(bands$entrants_M > 0 | bands$entrant_ptc_B == 0),
    length(gross_ptc_B) == 1L, is.finite(gross_ptc_B)
  )
  bands <- as.data.frame(bands)[, c("band", "entrants_M", "entrant_ptc_B")]
  if (fine) {
    above <- bands$band != "lt400"
    bands <- rbind(bands, data.frame(
      band = "ge400", entrants_M = sum(bands$entrants_M[above]),
      entrant_ptc_B = sum(bands$entrant_ptc_B[above])
    ))
  } else {
    cbo <- cbo[1L, , drop = FALSE]
  }
  # Sum exclusive bands for All. The aggregate above-cliff row overlaps its bands.
  exclusive <- if (fine) bands$band != "ge400" else rep(TRUE, nrow(bands))
  bands <- rbind(bands, data.frame(
    band = "all", entrants_M = sum(bands$entrants_M[exclusive]),
    entrant_ptc_B = sum(bands$entrant_ptc_B[exclusive])
  ))
  cbo <- rbind(cbo, totals)
  bands <- bands[match(cbo$band, bands$band), , drop = FALSE]
  cbo$model_proxy_entrants_M <- bands$entrants_M
  cbo$model_proxy_entrant_ptc_B <- bands$entrant_ptc_B
  cbo$model_proxy_mean_ptc <- ifelse(
    cbo$model_proxy_entrants_M > 0,
    1000 * cbo$model_proxy_entrant_ptc_B / cbo$model_proxy_entrants_M,
    NA_real_
  )

  # Use the Session 15 premium-growth normalization for both year divisors.
  # The nine-year sensitivity assumes no CY2025 coverage effect.
  do.call(rbind, lapply(c(10, 9), function(years) {
    out <- cbo
    out$cbo_years <- years
    out$premium_index <- 1.212
    out$cbo_implied_annual_entrants_M <- out$cbo_window_entrant_years_M / years
    out$cbo_normalized_mean_ptc <- out$cbo_nominal_mean_ptc / out$premium_index
    out$cbo_normalized_annual_entrant_ptc_B <- out$cbo_nominal_window_entrant_ptc_B /
      (years * out$premium_index)
    out$proxy_entrant_gap_B <- out$model_proxy_entrant_ptc_B -
      out$cbo_normalized_annual_entrant_ptc_B
    out$proxy_entrant_count_effect_B <- (out$model_proxy_entrants_M -
      out$cbo_implied_annual_entrants_M) * out$cbo_normalized_mean_ptc / 1000
    # Equivalent to model count times the mean-credit gap. This expression
    # also gives zero when the model has zero proxy entrants in a band.
    out$proxy_entrant_credit_effect_B <- out$model_proxy_entrant_ptc_B -
      out$model_proxy_entrants_M * out$cbo_normalized_mean_ptc / 1000

    # CBO publishes the gross PTC increase only for the full marketplace.
    total <- out$band == "all"
    out$model_gross_ptc_change_B <- ifelse(total, gross_ptc_B, NA_real_)
    out$cbo_normalized_annual_gross_ptc_B <- ifelse(
      total, 415 / (years * out$premium_index), NA_real_
    )
    out$gross_ptc_gap_B <- out$model_gross_ptc_change_B -
      out$cbo_normalized_annual_gross_ptc_B
    out$model_residual_ptc_B <- out$model_gross_ptc_change_B - out$model_proxy_entrant_ptc_B
    out$cbo_residual_ptc_B <- out$cbo_normalized_annual_gross_ptc_B -
      out$cbo_normalized_annual_entrant_ptc_B
    out$residual_ptc_gap_B <- out$model_residual_ptc_B - out$cbo_residual_ptc_B
    out
  }))
}
