# =============================================================================
# 05_pipeline.R
# Runs stages 1-4 end to end and returns every intermediate result.
# Used by run_pgm.R (pure replication with CBO's inputs) and by
# run_cps_index.R (same model, with the age/sex index rebuilt from IPUMS).
# =============================================================================

run_pipeline <- function(repo, p, age_sex_index_cur = NULL, age_sex_index_prev = NULL) {
  prem_cur  <- generate_premiums(repo, p$phi_vintage, p$nhe_vintage, p$cps_vintage, age_sex_index_cur)
  prem_prev <- generate_premiums(repo, p$phi_vintage_prev, p$nhe_vintage, p$cps_vintage_prev, age_sex_index_prev)

  merged <- merge_inputs(repo, prem_cur, prem_prev,
                         p$mad_vintage, p$mad_vintage_prev,
                         p$kff_vintage, p$kff_vintage_prev,
                         p$bls_vintage, p$bls_vintage_prev,
                         p$baseline_lastyear)

  cy <- run_current_year(merged, p$phi_vintage, p$phi_vintage_prev,
                         p$kff_vintage, p$kff_vintage_prev,
                         p$bls_vintage, p$bls_vintage_prev,
                         p$current_yr, p$current_yr_prev)

  fc <- run_forecast(merged, cy$data,
                     p$phi_vintage, p$phi_vintage_prev,
                     p$mad_vintage, p$mad_vintage_prev,
                     p$baseline_vintage, p$baseline_vintage_prev)

  list(prem_cur = prem_cur, prem_prev = prem_prev, merged = merged, cy = cy, fc = fc)
}

# Parameters from CBO's programs/set_parameters.do (Winter 2026 baseline).
pgm_parameters_2026 <- function() {
  list(
    baseline_vintage = 2026, baseline_vintage_prev = 2025,
    nhe_vintage = 2023,                       # NHEA not updated for Winter 2026
    phi_vintage = 2024, phi_vintage_prev = 2023,
    cps_vintage = 2025, cps_vintage_prev = 2024,
    mad_vintage = "b251028i", mad_vintage_prev = "b241204f",
    kff_vintage = 2025, kff_vintage_prev = 2024,
    bls_vintage = 2025, bls_vintage_prev = 2024,
    current_yr = 2024, current_yr_prev = 2024,
    baseline_lastyear = 2036
  )
}
