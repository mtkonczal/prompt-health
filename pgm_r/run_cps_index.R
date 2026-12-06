# =============================================================================
# run_cps_index.R
# Rebuild CBO's age/sex cost index from raw IPUMS CPS ASEC microdata, check it
# against CBO's prepped files, then rerun the premium growth model on our own
# index instead of CBO's.
#
# Usage, from the cracking_HISIM2 project folder (after the extract is
# downloaded by data_pipeline/ipums_cps/01_request_pgm_extract.R):
#   Rscript pgm_r/run_cps_index.R
#
# Outputs:
#   data/processed/cps/age_sex_index_<v>.csv       same layout as CBO's file
#   data/processed/cps/male_female_matrix_<v>.csv  age/sex shares, CBO's layout
#   pgm_r/output/cps_index/index_validation.csv    our index vs CBO's, by year
#   pgm_r/output/cps_index/share_validation.csv    our shares vs CBO's, by year
#   pgm_r/output/cps_index/forecast_comparison.csv PGM forecast, our index vs CBO's
#   pgm_r/output/cps_index/run_metadata.txt
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tidyr)
  library(purrr)
})

root <- normalizePath(".")
if (!dir.exists(file.path(root, "pgm_r"))) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
repo <- file.path(root, "references/code_releases/github/premium-growth-model")
for (f in sort(list.files(file.path(root, "pgm_r/R"), pattern = "\\.R$", full.names = TRUE))) source(f)

out_dir  <- file.path(root, "pgm_r/output/cps_index")
proc_dir <- file.path(root, "data/processed/cps")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Load the most recent IPUMS extract ---------------------------------------
extract_dirs <- sort(list.dirs(file.path(root, "data/raw/ipums_cps"), recursive = FALSE))
extract_dirs <- extract_dirs[grepl("pgm_age_sex_", basename(extract_dirs))]
ddi_files <- unlist(lapply(extract_dirs, list.files, pattern = "\\.xml$", full.names = TRUE))
if (length(ddi_files) == 0) stop("No IPUMS extract found. Run data_pipeline/ipums_cps/01_request_pgm_extract.R first.", call. = FALSE)
ddi_file <- tail(ddi_files, 1)
cat("Reading", basename(dirname(ddi_file)), "/", basename(ddi_file), "\n")

micro <- ipumsr::read_ipums_micro(
  ipumsr::read_ipums_ddi(ddi_file),
  vars = c(YEAR, AGE, SEX, HCOVPRIV, PHINSUR, HINSWT, ASECWT, HFLAG),
  verbose = FALSE
) |>
  ipumsr::zap_ipums_attributes() |>
  dplyr::mutate(dplyr::across(dplyr::everything(), as.numeric))

# Diagnostics: records per survey year and how many are privately insured
# under CBO's definition. A missing year or a zero count fails loudly.
diag <- micro |>
  dplyr::group_by(YEAR) |>
  dplyr::summarise(
    persons = dplyr::n(),
    private_covered = sum((YEAR < 2014 & HCOVPRIV == 2) | (YEAR >= 2014 & PHINSUR == 2), na.rm = TRUE),
    missing_weight = sum(is.na(dplyr::if_else(YEAR <= 2013, HINSWT, ASECWT))),
    .groups = "drop"
  )
cat("Survey years:", min(diag$YEAR), "to", max(diag$YEAR), "|", format(nrow(micro), big.mark = ","), "person records\n")
stopifnot(all(1988:2025 %in% diag$YEAR), all(diag$private_covered > 0))

yamamoto <- read_cbo_csv(file.path(repo, "prepped_data/yamamoto/yamamoto_index.csv"))

# ---- Build the index for each vintage -----------------------------------------
vintages <- intersect(2024:2026, diag$YEAR)
built <- purrr::map(setNames(vintages, vintages), function(v) {
  shares <- age_sex_shares(micro, last_year = v)
  index <- build_age_sex_index(shares, yamamoto, v)
  readr::write_csv(index, file.path(proc_dir, paste0("age_sex_index_", v, ".csv")))
  readr::write_csv(shares, file.path(proc_dir, paste0("male_female_matrix_", v, ".csv")))
  list(shares = shares, index = index)
})

# ---- Validate against CBO's files (vintages CBO published) --------------------
cbo_vintages <- intersect(vintages, c(2024, 2025))

index_val <- purrr::map_dfr(cbo_vintages, function(v) {
  cbo_idx <- read_cbo_csv(file.path(repo, "prepped_data/cps", paste0("cps_", v), paste0("age_sex_index_", v, ".csv")))
  ours <- built[[as.character(v)]]$index
  dplyr::inner_join(ours, cbo_idx, by = "year", suffix = c("_ours", "_cbo")) |>
    dplyr::transmute(
      vintage = v, year,
      index_ours = .data[[paste0("yamamoto_index_", v, "_ours")]],
      index_cbo  = .data[[paste0("yamamoto_index_", v, "_cbo")]],
      real_ours  = .data[[paste0("real_yamamoto_", v, "_ours")]],
      real_cbo   = .data[[paste0("real_yamamoto_", v, "_cbo")]],
      rel_diff_index = index_ours / index_cbo - 1
    )
})
readr::write_csv(index_val, file.path(out_dir, "index_validation.csv"))

share_val <- purrr::map_dfr(cbo_vintages, function(v) {
  cbo_sh <- read_cbo_csv(file.path(repo, "prepped_data/cps", paste0("cps_", v), "male_female_matrix.csv"))
  dplyr::inner_join(built[[as.character(v)]]$shares, cbo_sh, by = c("year", "age"), suffix = c("_ours", "_cbo")) |>
    dplyr::group_by(year) |>
    dplyr::summarise(
      vintage = v,
      cells = dplyr::n(),
      max_abs_diff_share = max(abs(c(female_popwgt_ours - female_popwgt_cbo, male_popwgt_ours - male_popwgt_cbo))),
      .groups = "drop"
    )
})
readr::write_csv(share_val, file.path(out_dir, "share_validation.csv"))

cat("\nAge/sex index, ours vs CBO (relative difference in the unnormalized index):\n")
index_val |>
  dplyr::group_by(vintage) |>
  dplyr::summarise(years = dplyr::n(), max_abs_rel_diff = max(abs(rel_diff_index)),
                   worst_year = year[which.max(abs(rel_diff_index))], .groups = "drop") |>
  print()
cat("\nAge/sex cell shares, ours vs CBO (largest absolute gap in any cell):\n")
share_val |>
  dplyr::group_by(vintage) |>
  dplyr::summarise(survey_years = dplyr::n(), max_abs_diff = max(max_abs_diff_share),
                   worst_survey_year = year[which.max(max_abs_diff_share)], .groups = "drop") |>
  print()

# ---- Rerun the PGM on our own index -------------------------------------------
p <- pgm_parameters_2026()
cat("\nRerunning the premium growth model with the IPUMS-built index...\n")
base <- run_pipeline(repo, p)
ours <- run_pipeline(repo, p,
                     age_sex_index_cur  = built[[as.character(p$cps_vintage)]]$index,
                     age_sex_index_prev = built[[as.character(p$cps_vintage_prev)]]$index)

series <- c("pchange_prem_demo_b2026", "prem_demo_b2026", "pchange_prem_demo_b2025")
fc_cmp <- dplyr::inner_join(
  base$fc$forecasts |> dplyr::select(year, dplyr::all_of(series)),
  ours$fc$forecasts |> dplyr::select(year, dplyr::all_of(series)),
  by = "year", suffix = c("_cbo_index", "_our_index")
) |>
  dplyr::filter(year >= 2015) |>
  dplyr::mutate(
    growth_gap_pp = 100 * (pchange_prem_demo_b2026_our_index - pchange_prem_demo_b2026_cbo_index),
    level_gap_pct = 100 * (prem_demo_b2026_our_index / prem_demo_b2026_cbo_index - 1)
  )
readr::write_csv(fc_cmp, file.path(out_dir, "forecast_comparison.csv"))

cat("\nWinter 2026 forecast (age/sex adjusted), CBO's index vs ours:\n")
fc_cmp |>
  dplyr::filter(year >= 2020) |>
  dplyr::transmute(year,
                   growth_cbo_index = round(100 * pchange_prem_demo_b2026_cbo_index, 3),
                   growth_our_index = round(100 * pchange_prem_demo_b2026_our_index, 3),
                   growth_gap_pp = round(growth_gap_pp, 4)) |>
  print(n = Inf)

coef_cmp <- dplyr::bind_rows(
  tibble::tibble(index = "CBO", term = names(coef(base$fc$fits$est3a)), estimate = coef(base$fc$fits$est3a)),
  tibble::tibble(index = "ours", term = names(coef(ours$fc$fits$est3a)), estimate = coef(ours$fc$fits$est3a))
)
cat("\nForecast regression coefficients (est3a):\n")
print(tidyr::pivot_wider(coef_cmp, names_from = index, values_from = estimate))

writeLines(c(
  paste("Run at:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("IPUMS extract:", file.path(basename(dirname(ddi_file)), basename(ddi_file))),
  paste("Survey years read:", min(diag$YEAR), "to", max(diag$YEAR)),
  paste("Person records:", nrow(micro)),
  paste("Index vintages built:", paste(vintages, collapse = ", ")),
  paste("R version:", R.version.string)
), file.path(out_dir, "run_metadata.txt"))
readr::write_csv(diag, file.path(out_dir, "records_by_survey_year.csv"))
cat("\nWrote outputs to", out_dir, "and", proc_dir, "\n")
