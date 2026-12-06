# =============================================================================
# 02_merge.R
# R translation of programs/prep_raw_data/merge/2026/merge.do
#
# PURPOSE
# Put every input on one row per calendar year, 1987 through the last baseline
# year (2036). Each source is kept in two vintages: the one used for the
# previous baseline (Spring 2025) and the one for the current baseline
# (Winter 2026). Keeping both lets the forecast step decompose how much of the
# change between baselines came from new data versus new modeling choices.
#
# INPUTS
#   Premium history (from 01_generate_premiums.R), two vintages:
#     prem_<v>, prem_demo_<v>, pchange_prem_<v>, pchange_prem_demo_<v>
#   CBO's macroeconomic forecast (prepped_data/mad/<vintage>/macro_forecast.csv).
#     This is CBO's internal forecast; the raw files are not public but the
#     prepped CSV is in the repo. Series, all calendar-year:
#       gdp_cy     nominal GDP ($ billions)
#       pop_cy     population (millions; CBO's "nnia" series)
#       pc_cy      PCE price index (overall consumer prices)
#       pcmed_cy   PCE price index for medical spending (PCEMED)
#       inc_cy     personal disposable income ($ billions; CBO's "yd")
#       inc_smooth_taxadj_cy
#                  disposable income with 2020-2024 values scaled to spread
#                  pandemic stimulus payments and temporary tax changes over
#                  time (factors hardcoded in process_MAD.do)
#   KFF Employer Health Benefits Survey premium growth (log differences),
#     single and family coverage (prepped_data/kff/<vintage>/kff.csv)
#   BLS health insurance cost growth (log differences) from a monthly BLS
#     series averaged to calendar years (prepped_data/bls/<vintage>/bls.csv).
#     The repo does not name the series ID.
# =============================================================================

merge_inputs <- function(repo, premiums_cur, premiums_prev,
                         mad_vintage, mad_vintage_prev,
                         kff_vintage, kff_vintage_prev,
                         bls_vintage, bls_vintage_prev,
                         baseline_lastyear) {

  read_macro <- function(v) {
    read_cbo_csv(file.path(repo, "prepped_data/mad", v, "macro_forecast.csv")) |>
      dplyr::mutate(year = as.integer(year)) |>
      dplyr::filter(year >= 1987, year <= baseline_lastyear, !is.na(year))
  }

  # KFF and BLS files have generic column names; tag them with their vintage.
  read_kff <- function(v) {
    read_cbo_csv(file.path(repo, "prepped_data/kff", v, "kff.csv")) |>
      dplyr::mutate(year = as.integer(year)) |>
      dplyr::rename_with(~ paste0(.x, "_", v), -year)
  }
  read_bls <- function(v) {
    read_cbo_csv(file.path(repo, "prepped_data/bls", v, "bls.csv")) |>
      dplyr::mutate(year = as.integer(year)) |>
      dplyr::rename_with(~ paste0(.x, "_", v), -year)
  }

  # The macro forecast defines the year spine (Stata: keep(master match)), so
  # the merged file runs 1987 to the last baseline year.
  merged <- read_macro(mad_vintage) |>
    dplyr::inner_join(read_macro(mad_vintage_prev), by = "year") |>
    dplyr::left_join(premiums_cur, by = "year") |>
    dplyr::left_join(premiums_prev, by = "year") |>
    # KFF and BLS are full merges in Stata; their years all fall inside the spine.
    dplyr::full_join(read_kff(kff_vintage), by = "year") |>
    dplyr::full_join(read_kff(kff_vintage_prev), by = "year") |>
    dplyr::full_join(read_bls(bls_vintage), by = "year") |>
    dplyr::full_join(read_bls(bls_vintage_prev), by = "year") |>
    dplyr::arrange(year)

  # Years must be consecutive for the lag logic downstream.
  stopifnot(all(diff(merged$year) == 1))
  merged
}
