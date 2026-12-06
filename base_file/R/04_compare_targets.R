# =============================================================================
# 04_compare_targets.R
# Weighted CPS coverage counts versus CBO's published projections.
#
# Comparison: CPS ASEC 2026, coverage at interview (February-April 2026),
# versus CBO's July 2026 report, calendar 2026 (average monthly), by age group.
# Known reasons the two should differ, before any modeling:
#   * Population: the CPS is the civilian noninstitutional population; CBO's
#     tables since 2023 use the Social Security area population (adds people in
#     institutions, the armed forces overseas, and the territories).
#   * Medicaid: the CPS undercounts Medicaid enrollment relative to
#     administrative records, a long-documented gap CBO adjusts for.
#   * Timing: point in time early in 2026 versus CBO's 2026 monthly average.
#   * CBO's numbers are projections from its February 2026 baseline, not
#     measurements of 2026.
# =============================================================================

# suffix = "" for reported coverage, "_adj" for coverage after the Medicaid
# undercount adjustment (09_medicaid_adjust.R).
cps_coverage_counts <- function(p, suffix = "") {
  groups <- list(age_0_18 = p$A_AGE <= 18, age_19_64 = p$A_AGE >= 19 & p$A_AGE <= 64,
                 under_65 = p$A_AGE <= 64)
  cats <- paste0(c(employment_based = "cov_esi", medicaid_chip = "cov_medicaid",
                   nongroup_and_bhp = "cov_nongroup", medicare = "cov_medicare",
                   other = "cov_other", uninsured = "uninsured"), suffix)
  names(cats) <- c("employment_based", "medicaid_chip", "nongroup_and_bhp", "medicare", "other", "uninsured")
  if (suffix != "") {
    p <- data.table::copy(p)
    p[, n_sources := cov_esi_adj + cov_nongroup_adj + cov_medicaid_adj + cov_medicare_adj + cov_other_adj]
    p[, `:=`(cov_marketplace = cov_marketplace_adj, cov_offmarket = cov_offmarket_adj)]
  }
  purrr::imap_dfr(groups, function(in_group, g) {
    w <- p$wgt[in_group]
    vals <- c(
      vapply(cats, function(v) sum(w * p[[v]][in_group]) / 1e6, numeric(1)),
      population_total = sum(w) / 1e6,
      employment_based_incl_mil = sum(w * pmax(p[[cats["employment_based"]]][in_group], p$cov_other_military[in_group])) / 1e6,
      multiple_sources = sum(w * (p$n_sources[in_group] >= 2)) / 1e6,
      other_military_only = sum(w * p$cov_other_military[in_group]) / 1e6,
      marketplace = sum(w * p$cov_marketplace[in_group]) / 1e6,
      marketplace_subsidized = sum(w * p$cov_marketplace_sub[in_group]) / 1e6,
      offmarketplace = sum(w * p$cov_offmarket[in_group]) / 1e6
    )
    tibble::tibble(age_group = g, category = names(vals), cps = unname(vals))
  })
}

compare_to_cbo <- function(cps_counts, targets_file, edition_pub = 62539, year = 2026) {
  t <- readr::read_csv(targets_file, show_col_types = FALSE) |>
    dplyr::filter(edition_pub == !!edition_pub, year == !!year, preferred,
                  age_group %in% c("age_0_18", "age_19_64", "under_65"),
                  unit == "millions of people") |>
    dplyr::mutate(category = dplyr::if_else(category == "medicare_under65", "medicare", category)) |>
    dplyr::select(age_group, category, cbo = value, cbo_label = category_cbo, cbo_derived = derived)

  dplyr::left_join(cps_counts, t, by = c("age_group", "category")) |>
    dplyr::mutate(
      gap = cps - cbo,
      cps_over_cbo = cps / cbo
    ) |>
    dplyr::arrange(factor(age_group, c("under_65", "age_0_18", "age_19_64")), category)
}
