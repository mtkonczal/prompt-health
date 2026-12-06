# =============================================================================
# 06_validate.R
# Checks on the imputed spending distributions. Returns one long table.
# =============================================================================

# CBO, HISIM2 data paper (WP 2019-04), Figures 8 and 9, 2015. CBO publishes the
# charts without data labels; these values were measured from the bar geometry
# in the PDF's vector graphics (targets/cbo_spending_figures_8_9_extracted.csv),
# calibrated to the axis gridlines. Check: the total bar, $6,695, matches the
# text's "about $6,700".
cbo_fig9 <- data.table::data.table(
  group = c("total", "kids_0_18", "male_19_39", "female_19_39", "male_40_64", "female_40_64"),
  cbo_hisim2_2015 = c(6695, 3320, 2857, 5683, 10321, 9309),
  cbo_meps_2015 = c(6962, 3257, 2896, 5471, 9905, 10110))
cbo_fig8 <- data.table::data.table(
  group14 = 1:14,
  label = c("0", "1-500", "501-1,000", "1,001-1,500", "1,501-2,000", "2,001-3,000", "3,001-4,000", "4,001-5,000",
            "5,001-7,500", "7,501-10,000", "10,001-15,000", "15,001-20,000", "20,001-25,000", ">25,000"),
  cbo_hisim2_pct = c(13.3, 22.2, 13.6, 8.7, 6.1, 8.2, 5.2, 3.6, 5.5, 3.0, 3.3, 1.8, 1.0, 4.6),
  cbo_meps_pct = c(12.8, 21.5, 13.2, 8.7, 6.2, 8.7, 5.2, 3.6, 5.8, 3.0, 3.4, 1.9, 1.1, 4.9))

validate_health_spending <- function(x, P, S, obj, aging, defl_2015, seed, state) {
  G <- ncol(P); n_base <- obj$fit$n_base
  rows <- list()
  add <- function(section, group, metric, value, reference = NA_real_, note = "") {
    rows[[length(rows) + 1]] <<- data.table::data.table(section, group, metric, value = as.numeric(value),
                                                        reference = as.numeric(reference), note)
  }
  mu <- rowSums(P * S)

  # 1. Probabilities sum to one.
  dev <- abs(rowSums(P) - 1)
  add("probabilities", "all_under_65", "max_abs_deviation_of_sum_from_1", max(dev), 0, sprintf("%d persons", nrow(P)))
  add("probabilities", "all_under_65", "min_probability", min(P), 0, "should be >= 0")
  add("probabilities", "all_under_65", "n_missing", sum(is.na(P)), 0, "")

  # 2. Figure 9: expected spending, privately insured, vs aligned MEPS actual.
  wmean <- function(v, w) sum(v * w) / sum(w)
  grp <- as.character(x$mg); priv <- x$NOW_PRIV == 1
  pool <- data.table::copy(obj$pool)
  pool[, mg := as.character(model_group(age, female))]
  pool[, spend26 := spend * aging]
  pool[, TOTEXP_base := TOTEXP * obj$to_base[as.character(year %% 100)]]   # raw MEPS in base-year dollars
  for (g in cbo_fig9$group) {
    i <- if (g == "total") priv else priv & grp == g
    j_fy <- pool$full_year_private & (g == "total" | pool$mg == g)
    j_any <- pool$any_private & (g == "total" | pool$mg == g)
    ref <- cbo_fig9[group == g]
    m26 <- wmean(mu[i], x$wgt[i])
    add("fig9_private_2026", g, "cps_expected_mean_2026usd", m26, NA, "CPS NOW_PRIV==1, under 65")
    add("fig9_private_2026", g, "meps_aligned_actual_fullyear_private_2026usd", wmean(pool$spend26[j_fy], pool$w[j_fy]), NA,
        "MEPS 2023+2024 aligned, 12 months private, aged to 2026")
    add("fig9_private_2026", g, "meps_aligned_actual_any_private_2026usd", wmean(pool$spend26[j_any], pool$w[j_any]), NA,
        "MEPS 2023+2024 aligned, any private coverage, aged to 2026")
    add("fig9_private_2015eq", g, "cps_expected_mean_2015eq", m26 / defl_2015, ref$cbo_hisim2_2015,
        "reference = CBO HISIM2 estimate, Fig. 9, read from chart")
    add("fig9_private_2015eq", g, "meps_aligned_fullyear_private_2015eq", wmean(pool$spend26[j_fy], pool$w[j_fy]) / defl_2015,
        ref$cbo_meps_2015, "reference = CBO aligned MEPS actual, Fig. 9, read from chart")
  }

  # 2b. Size of the NHEA alignment: ours (2023-24) vs CBO's (2015).
  raw_pool <- pool[full_year_private == TRUE]
  for (g in cbo_fig9$group) {
    j <- g == "total" | raw_pool$mg == g
    ours <- sum(raw_pool$spend[j] * raw_pool$w[j]) / sum(raw_pool$TOTEXP_base[j] * raw_pool$w[j])
    add("alignment_size", g, "ours_aligned_over_raw_meps_2023_24", ours, NA, "full-year private <65")
    if (!is.null(obj$raw2015)) add("alignment_size", g, "cbo_aligned_2015_over_raw_meps_2015",
                                   cbo_fig9[group == g, cbo_meps_2015] / obj$raw2015[group == g, raw_mean_2015], NA,
                                   "CBO Fig. 9 aligned MEPS / raw MEPS HC-181 (our calculation)")
  }

  # 3. CBO's headline: mean expected spending, HISIM2 population under 65.
  m_all <- wmean(mu, x$wgt)
  add("headline", "all_under_65", "cps_expected_mean_2026usd", m_all, NA, "all CPS persons under 65, any coverage")
  add("headline", "all_under_65", "cps_expected_mean_2015eq", m_all / defl_2015, 6700, "reference = CBO data paper p. 27, base year 2015")
  for (cv in c("NOW_PRIV", "cov_medicaid", "uninsured")) if (cv %in% names(x)) {
    i <- x[[cv]] %in% c(1, TRUE)
    add("headline", cv, "cps_expected_mean_2026usd", wmean(mu[i], x$wgt[i]), NA, "expected spending in a typical private plan")
  }

  # 4. Figure 8: distribution across groups, privately insured.
  P14 <- cbind(P[, 1:(n_base - 1)], rowSums(P[, n_base:G, drop = FALSE]))
  fy <- pool[full_year_private == TRUE]
  fy[, g14 := pmin(assign_group(spend, obj$fit$edges), n_base)]
  for (k in 1:n_base) {
    add("fig8_private_pct", cbo_fig8$label[k], "cps_mean_predicted_pct", 100 * wmean(P14[priv, k], x$wgt[priv]),
        cbo_fig8$cbo_hisim2_pct[k], "reference = CBO HISIM2, Fig. 8 (2015 dollars; ours are 2024 aligned dollars)")
    add("fig8_private_pct", cbo_fig8$label[k], "meps_actual_fullyear_private_pct", 100 * fy[, sum(w * (g14 == k)) / sum(w)],
        cbo_fig8$cbo_meps_pct[k], "reference = CBO aligned MEPS, Fig. 8")
  }
  if (G > n_base) for (k in n_base:G) {
    add("top_groups_private_pct", sprintf("group_%d", k), "cps_mean_predicted_pct", 100 * wmean(P[priv, k], x$wgt[priv]),
        100 * fy[, sum(w * (assign_group(spend, obj$fit$edges) == k)) / sum(w)], "reference = MEPS actual share")
  }

  # 5. In-sample fit on the MEPS estimation sample (prior-year spending observed).
  est <- data.table::copy(obj$est)
  Pe <- predict_group_probs(obj$fit, est)
  for (k in 1:G) add("in_sample_pct", sprintf("group_%d", k), "meps_mean_predicted_pct", 100 * wmean(Pe[, k], est$w),
                     100 * est[, sum(w * (grp == k)) / sum(w)], "reference = actual share in estimation sample")

  # 6. Group dollar amounts: mean imputed amount vs MEPS donor mean (2026 dollars).
  for (k in 2:G) add("group_amounts_2026usd", sprintf("group_%d", k), "cps_mean_amount", wmean(S[, k], x$wgt),
                     obj$donors[grp == k, sum(spend * w) / sum(w)] * aging, "reference = MEPS donor mean before state factors")

  # 7. Alignment and state factors.
  for (r in seq_len(nrow(obj$align))) with(obj$align[r], {
    add("alignment_billions", paste(year, payer_group), "meps_raw", meps_raw_b, benchmark_b, "reference = MEPS-consistent NHEA benchmark")
    add("alignment_billions", paste(year, payer_group), "after_medicaid_upweight", step1_b, benchmark_b, "")
    add("alignment_billions", paste(year, payer_group), "after_high_cost_upweight", step2_b, benchmark_b, "")
    add("alignment_billions", paste(year, payer_group), "aligned", aligned_b, benchmark_b, "")
  })
  for (r in seq_len(nrow(obj$top))) with(obj$top[r], {
    add("alignment_top3", paste(year, cov_group), "top3_weight_multiplier_minus_1", top3_upweight, NA, "")
    add("alignment_top3", paste(year, cov_group), "top3_share_after", top_share_after, 0.03, "BSP 2010: 3.2-4.3 percent")
  })
  add("state_factors", "all", "min", min(state$factor), NA, ""); add("state_factors", "all", "max", max(state$factor), NA, "")
  add("state_factors", "all", "max_abs_gap_rel_after", max(abs(state$rel_nhea - state$rel_cps * state$factor_raw)), 0, "")

  # 8. Parameters.
  add("parameters", "all", "seed", seed, NA, "")
  add("parameters", "all", "aging_factor_2024_to_2026", aging, NA, "PGM prem_demo_b2026, cy2026 / cy2024")
  add("parameters", "all", "deflator_2026_to_2015", defl_2015, NA, "PGM prem_demo_b2026, cy2026 / cy2015")
  add("parameters", "all", "n_groups", G, NA, paste("upper edges:", paste(head(obj$fit$edges, -1), collapse = ",")))
  add("parameters", "all", "n_estimation_sample", nrow(obj$est), NA, "MEPS full-year private <65, panel-linked, 2023+2024")
  data.table::rbindlist(rows)
}
