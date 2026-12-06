# =============================================================================
# 04_forecast.R
# R translation of programs/run_model/baseline_2026/pgm.do
#
# PURPOSE
# Project private premium growth through the end of the baseline (2036).
#
# THE MODEL
# Real (medical-price-deflated) growth in premiums per enrollee follows a
# partial-adjustment relationship with long-run income growth:
#
#   g_t = a + b * g_{t-1} + c * y6_t + e_t
#
#   g_t   = dln(premium per enrollee) - dln(PCEMED)
#           growth in premiums above medical price inflation
#   y6_t  = [ln(PDI_t) - ln(PDI_{t-6})] / 6
#           average annual growth in real disposable income per capita over
#           the last six years, where real PDI per capita =
#           smoothed tax-adjusted disposable income / population / PCE price index
#
# Estimated by OLS on 1999 to 2023 (25 years). The lagged dependent variable
# makes growth persistent; the six-year income term ties long-run premium
# growth to how fast the economy can afford it. CBO excludes pre-1999 data
# (the managed-care era of the 1990s behaves differently).
#
# FORECASTING
# Dynamic, one year at a time: each year's prediction becomes next year's
# lagged term. Then nominal growth = exp(g_t + dln(PCEMED_t)) - 1, using CBO's
# medical price forecast, and levels are rolled forward from the last actual.
#
# JUDGMENTAL ADJUSTMENTS (added to g_t, i.e. percentage points of real growth)
#   Current baseline (Winter 2026): +2.0 pp in 2024, +1.5 pp in 2025, +1.5 pp in 2026
#   Previous baseline (Spring 2025): +2.0 pp in 2024, +2.0 pp in 2025
# CBO's report attributes these to stakeholder interviews (specialty drugs,
# GLP-1s, behavioral health, hospital prices). They are not estimated. Because
# of the lagged term, an adjustment in one year also raises later years, with
# the effect fading at rate b per year.
#
# THE STEPS
# pgm.do produces a bridge from the previous baseline to the current one,
# changing one thing at a time, so the report can say what moved the forecast:
#   step 0  previous baseline, reproduced (previous model, data, macro forecast)
#   step 1  swap in the new premium history; keep old coefficients and macro forecast
#   step 2  also swap in the new macro forecast
#   step 3  re-estimate the coefficients on the new data
#   step 4  current specification (identical to step 3 this year, but runs to 2036)
#   step 5  current baseline: step 4 plus the current judgmental adjustments
# Steps 0 and 5 are also run without the age/sex adjustment ("prem_b2025",
# "prem_b2026"); those are the series without "demo" in the name.
# =============================================================================

# ---- Build the regression variables for one (premium vintage, macro vintage) pair
build_vars <- function(df, phi, mad) {
  year <- df$year
  pdi_real <- df[[paste0("inc_smooth_taxadj_cy_", mad)]] /
    df[[paste0("pop_cy_", mad)]] / df[[paste0("pc_cy_", mad)]]
  pcmed <- df[[paste0("pcmed_cy_", mad)]]
  prem_demo <- df[[paste0("prem_demo_current_", phi)]]   # NHEA history + nowcast
  prem      <- df[[paste0("prem_current_", phi)]]

  tibble::tibble(
    year = year,
    pdi_real_6yr   = (log(pdi_real) - log(lag_year(pdi_real, year, 6))) / 6,
    lndiff_pcmed   = log(pcmed) - log(lag_year(pcmed, year)),
    lndiff_prem_demo = log(prem_demo) - log(lag_year(prem_demo, year)),
    lndiff_prem      = log(prem) - log(lag_year(prem, year))
  ) |>
    dplyr::mutate(
      real_demo = lndiff_prem_demo - lndiff_pcmed,   # g_t, age/sex adjusted
      real      = lndiff_prem - lndiff_pcmed          # g_t, not adjusted
    )
}

# ---- Estimate g_t = a + b*g_{t-1} + c*y6_t on [start, stop]
estimate_pgm <- function(year, g, pdi_real_6yr, start = 1999, stop = 2023) {
  d <- tibble::tibble(year, g, g_lag = lag_year(g, year), pdi_real_6yr) |>
    dplyr::filter(year >= start, year <= stop)
  stats::lm(g ~ g_lag + pdi_real_6yr, data = d)
}

# ---- Dynamic forecast and conversion to nominal levels
#   g          real growth series (history + nowcast); NA beyond the nowcast
#   level0     premium LEVEL from the NHEA history only (ends 2023); the
#              nowcast years are rebuilt from growth, so adjustments show up
#   pre_adj    named vector: added to g in those years before forecasting
#   loop_adj   named vector: added right after that year's prediction
forecast_pgm <- function(fit, year, g, pdi_real_6yr, lndiff_pcmed, level0,
                         forecast_years, pre_adj = c(), loop_adj = c()) {
  b <- stats::coef(fit)   # (Intercept), g_lag, pdi_real_6yr

  for (y in names(pre_adj)) g[year == as.integer(y)] <- g[year == as.integer(y)] + pre_adj[[y]]

  for (y in forecast_years) {
    i <- which(year == y)
    g[i] <- b[["(Intercept)"]] + b[["g_lag"]] * g[year == y - 1] + b[["pdi_real_6yr"]] * pdi_real_6yr[i]
    if (as.character(y) %in% names(loop_adj)) g[i] <- g[i] + loop_adj[[as.character(y)]]
  }

  # Back to nominal: add medical price growth, convert log growth to percent.
  pchange <- exp(g + lndiff_pcmed) - 1
  # Fill missing levels from the last NHEA year forward (Stata: replace prem =
  # L.prem * (1 + pchange) if prem == .).
  level <- fill_levels_recursively(level0, 1 + pchange, fill_rows = is.na(level0))
  list(pchange = pchange, level = level)
}

run_forecast <- function(merged, current_year_out,
                         phi_vintage, phi_vintage_prev,
                         mad_vintage, mad_vintage_prev,
                         baseline_vintage, baseline_vintage_prev) {

  df <- dplyr::full_join(current_year_out, merged, by = "year") |> dplyr::arrange(year)
  year <- df$year

  # Previous-baseline variables (old premiums, old macro) and current ones.
  v_prev <- build_vars(df, phi_vintage_prev, mad_vintage_prev)
  v_cur  <- build_vars(df, phi_vintage, mad_vintage)

  # ---- The five regressions (all 1999-2023) ----
  fits <- list(
    est1a = estimate_pgm(year, v_prev$real_demo, v_prev$pdi_real_6yr),  # previous spec, previous data, demo
    est1b = estimate_pgm(year, v_prev$real,      v_prev$pdi_real_6yr),  # same, no demo adjustment
    est2  = estimate_pgm(year, v_cur$real_demo,  v_cur$pdi_real_6yr),   # previous spec, current data
    est3a = estimate_pgm(year, v_cur$real_demo,  v_cur$pdi_real_6yr),   # current spec, current data
    est3b = estimate_pgm(year, v_cur$real,       v_cur$pdi_real_6yr)    # same, no demo adjustment
  )

  lvl <- function(stem, phi) df[[paste0(stem, "_", phi)]]   # NHEA-only level, ends 2023
  adj_prev <- 0.02                                          # Spring 2025 adjustments
  adj_cur  <- c(`2024` = 0.02, `2025` = 0.015, `2026` = 0.015)
  bp <- baseline_vintage_prev; bc <- baseline_vintage

  runs <- list(
    # Step 0: previous baseline. Forecast from 2025; 2025 adjustment applied in-loop.
    list(name = paste0("demo_b", bp), fit = fits$est1a, g = v_prev$real_demo,
         pdi = v_prev$pdi_real_6yr, pcmed = v_prev$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage_prev),
         years = 2025:2035, pre = c(`2024` = adj_prev), loop = c(`2025` = adj_prev)),
    list(name = paste0("b", bp), fit = fits$est1b, g = v_prev$real,
         pdi = v_prev$pdi_real_6yr, pcmed = v_prev$lndiff_pcmed, level0 = lvl("prem", phi_vintage_prev),
         years = 2025:2035, pre = c(`2024` = adj_prev), loop = c(`2025` = adj_prev)),
    # Step 1: new premium history, deflated with the OLD medical price series.
    list(name = paste0("demo_b", bp, "_step1"), fit = fits$est1a,
         g = v_cur$lndiff_prem_demo - v_prev$lndiff_pcmed,
         pdi = v_prev$pdi_real_6yr, pcmed = v_prev$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage),
         years = 2026:2035, pre = c(`2024` = adj_prev, `2025` = adj_prev)),
    # Step 2: new premium history and new macro forecast, old coefficients.
    list(name = paste0("demo_b", bp, "_step2"), fit = fits$est1a, g = v_cur$real_demo,
         pdi = v_cur$pdi_real_6yr, pcmed = v_cur$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage),
         years = 2026:2035, pre = c(`2024` = adj_prev, `2025` = adj_prev)),
    # Step 3: re-estimated coefficients.
    list(name = paste0("demo_b", bp, "_step3"), fit = fits$est2, g = v_cur$real_demo,
         pdi = v_cur$pdi_real_6yr, pcmed = v_cur$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage),
         years = 2026:2035, pre = c(`2024` = adj_prev, `2025` = adj_prev)),
    # Step 4: current specification, extended to 2036.
    list(name = paste0("demo_b", bp, "_step4"), fit = fits$est3a, g = v_cur$real_demo,
         pdi = v_cur$pdi_real_6yr, pcmed = v_cur$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage),
         years = 2026:2036, pre = c(`2024` = adj_prev, `2025` = adj_prev)),
    # Step 5: current baseline with current adjustments (2026 applied in-loop).
    list(name = paste0("demo_b", bc), fit = fits$est3a, g = v_cur$real_demo,
         pdi = v_cur$pdi_real_6yr, pcmed = v_cur$lndiff_pcmed, level0 = lvl("prem_demo", phi_vintage),
         years = 2026:2036, pre = adj_cur[c("2024", "2025")], loop = adj_cur["2026"]),
    list(name = paste0("b", bc), fit = fits$est3b, g = v_cur$real,
         pdi = v_cur$pdi_real_6yr, pcmed = v_cur$lndiff_pcmed, level0 = lvl("prem", phi_vintage),
         years = 2026:2036, pre = adj_cur[c("2024", "2025")], loop = adj_cur["2026"])
  )

  forecasts <- tibble::tibble(year = year)
  for (r in runs) {
    res <- forecast_pgm(r$fit, year, r$g, r$pdi, r$pcmed, r$level0, r$years,
                        pre_adj = r$pre, loop_adj = if (is.null(r$loop)) c() else r$loop)
    forecasts[[paste0("pchange_prem_", r$name)]] <- res$pchange
    forecasts[[paste0("prem_", r$name)]] <- res$level
  }

  # Source series kept for the long-format file (history and survey benchmarks).
  sources <- tibble::tibble(
    year = year,
    pchange_prem_demo_current_2023 = df[[paste0("pchange_prem_demo_current_", phi_vintage_prev)]],
    pchange_prem_demo_current_2024 = df[[paste0("pchange_prem_demo_current_", phi_vintage)]]
  )

  list(forecasts = forecasts, fits = fits, sources = sources, data = df)
}

# ---- Reshape to CBO's wide layout: one row per series, columns cy1987..cy2036
to_cbo_wide <- function(forecasts, baseline_vintage, baseline_vintage_prev) {
  bp <- baseline_vintage_prev; bc <- baseline_vintage
  order_stems <- c(paste0("demo_b", bp), paste0("demo_b", bp, "_step", 1:4),
                   paste0("demo_b", bc), paste0("b", bp), paste0("b", bc))
  long <- tidyr::pivot_longer(forecasts, -year, names_to = "series", values_to = "value")
  long |>
    dplyr::mutate(
      stem = sub("^(pchange_)?prem_", "", series),
      sort_order = match(stem, order_stems)
    ) |>
    dplyr::arrange(sort_order, series, year) |>
    dplyr::select(-stem, -sort_order) |>
    tidyr::pivot_wider(names_from = year, values_from = value, names_prefix = "cy")
}
