# =============================================================================
# run_pgm.R
# Runs an R translation of CBO's Private Health Insurance Premium Growth Model
# (PGM) for the Winter 2026 baseline, and checks each stage against the files
# CBO committed to github.com/US-CBO/premium-growth-model.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript pgm_r/run_pgm.R
#
# Do not run R from inside the cloned CBO repo: its .Rprofile bootstraps renv
# and installs packages into the clone.
#
# What the PGM is for: HISIM2 needs to know how fast private premiums grow in
# each projection year. The PGM supplies that growth factor, which HISIM2
# applies to employer premiums, nongroup premiums, deductibles, out-of-pocket
# limits, and HSA/HRA contributions.
#
# Pipeline (each file mirrors one CBO Stata program):
#   R/01_generate_premiums.R  NHEA spending per enrollee, cleaned
#   R/02_merge.R              one row per year with every input
#   R/03_current_year.R       nowcast 2024-2025 from KFF and BLS surveys
#   R/04_forecast.R           regression forecast to 2036, plus the bridge
#                             from the previous baseline
#
# Steps CBO runs that this does NOT redo, because they need raw files that are
# not in the repo (CBO commits their prepped outputs instead, which we use):
#   CPS ASEC age/sex index (IPUMS extract), NHEA Table 21 processing,
#   KFF and BLS spreadsheet processing, CBO's internal macro forecast.
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tidyr)
  library(purrr)
  library(ggplot2)
})

# ---- Locate folders ---------------------------------------------------------
find_project_root <- function(start = getwd()) {
  dir <- normalizePath(start)
  repeat {
    if (dir.exists(file.path(dir, "pgm_r")) && dir.exists(file.path(dir, "references"))) return(dir)
    parent <- dirname(dir)
    if (parent == dir) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
    dir <- parent
  }
}
root <- find_project_root()
repo <- file.path(root, "references/code_releases/github/premium-growth-model")
out_dir <- file.path(root, "pgm_r/output/baseline_2026")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

for (f in sort(list.files(file.path(root, "pgm_r/R"), pattern = "\\.R$", full.names = TRUE))) source(f)

# ---- Parameters (from CBO's programs/set_parameters.do) ---------------------
p <- pgm_parameters_2026()

cbo <- function(...) read_cbo_csv(file.path(repo, ...))
checks <- list()

# ---- Run stages 1-4 (see R/05_pipeline.R) -------------------------------------
cat("Running stages 1-4: premium history, merge, nowcast, forecast\n")
pipe <- run_pipeline(repo, p)
prem_cur <- pipe$prem_cur; prem_prev <- pipe$prem_prev
merged <- pipe$merged; cy <- pipe$cy; fc <- pipe$fc

# ---- Check each stage against CBO's committed file ----------------------------
checks$s1a <- compare_frames(prem_cur,  cbo("prepped_data/phi_premiums", p$phi_vintage, "phi_premiums.csv"), "1 premiums (current)")
checks$s1b <- compare_frames(prem_prev, cbo("prepped_data/phi_premiums", p$phi_vintage_prev, "phi_premiums.csv"), "1 premiums (previous)")
checks$s2 <- compare_frames(merged, cbo("prepped_data/merge_baseline/baseline_2026/merge_baseline.csv"), "2 merge")
checks$s3 <- compare_frames(cy$data, cbo("output/baseline_2026/pgm_current_yr_2026.csv"), "3 nowcast")

wide <- to_cbo_wide(fc$forecasts, p$baseline_vintage, p$baseline_vintage_prev)

cbo_wide <- cbo("output/baseline_2026/pgm_2026.csv")
to_long <- function(w) {
  w |>
    dplyr::select(series, dplyr::starts_with("cy")) |>
    tidyr::pivot_longer(-series, names_to = "year", values_to = "value") |>
    dplyr::mutate(year = as.integer(sub("cy", "", year)))
}
s4 <- dplyr::inner_join(to_long(wide), to_long(cbo_wide), by = c("series", "year"), suffix = c("_r", "_cbo"))
checks$s4 <- s4 |>
  dplyr::group_by(column = series) |>
  dplyr::summarise(
    stage = "4 forecast",
    n_compared = sum(!is.na(value_r) & !is.na(value_cbo)),
    n_missing_mismatch = sum(is.na(value_r) != is.na(value_cbo)),
    max_abs_diff = max(abs(value_r - value_cbo), na.rm = TRUE),
    max_rel_diff = max(abs(value_r - value_cbo) / pmax(abs(value_cbo), 1e-12), na.rm = TRUE),
    .groups = "drop"
  )
stopifnot(setequal(wide$series, cbo_wide$series))

# ---- Validation summary --------------------------------------------------------
validation <- dplyr::bind_rows(checks) |> dplyr::select(stage, column, dplyr::everything())
readr::write_csv(validation, file.path(out_dir, "validation_vs_cbo.csv"))

cat("\nValidation against CBO's committed files (worst column per stage):\n")
validation |>
  dplyr::group_by(stage) |>
  dplyr::summarise(
    columns = dplyr::n(),
    missing_pattern_mismatches = sum(n_missing_mismatch),
    worst_rel_diff = max(max_rel_diff, na.rm = TRUE),
    .groups = "drop"
  ) |>
  print()

# Fail loudly if any stage is off by more than float rounding (CBO writes
# single precision, ~7 significant digits).
tol <- 1e-5
bad <- dplyr::filter(validation, n_missing_mismatch > 0 | max_rel_diff > tol)
if (nrow(bad) > 0) {
  print(bad, n = Inf)
  stop("R translation does not match CBO output within tolerance ", tol, call. = FALSE)
}
cat("All stages match CBO within relative tolerance", tol, "\n")

# ---- Regression coefficients ----------------------------------------------------
coef_table <- purrr::imap_dfr(c(cy$fits, fc$fits), function(fit, name) {
  s <- summary(fit)$coefficients
  tibble::tibble(model = name, term = rownames(s), estimate = s[, 1], std_error = s[, 2],
                 n = stats::nobs(fit), r_squared = summary(fit)$r.squared)
})
readr::write_csv(coef_table, file.path(out_dir, "regression_coefficients.csv"))

cat("\nCurrent-baseline forecast regression (est3a, age/sex adjusted, 1999-2023):\n")
print(dplyr::filter(coef_table, model == "est3a") |> dplyr::select(term, estimate, std_error, n, r_squared))

# ---- Outputs --------------------------------------------------------------------
readr::write_csv(wide, file.path(out_dir, "pgm_2026_r.csv"))

long_out <- dplyr::full_join(fc$forecasts, fc$sources, by = "year") |>
  tidyr::pivot_longer(-year, names_to = c(".value", "step"),
                      names_pattern = "^(pchange_prem|prem)_(.*)$") |>
  dplyr::arrange(step, year)
readr::write_csv(long_out, file.path(out_dir, "pgm_2026_r_long_format.csv"))

# Headline table: current baseline vs previous, 2023-2036.
headline <- fc$forecasts |>
  dplyr::filter(year >= 2023, year <= 2036) |>
  dplyr::transmute(
    year,
    growth_b2026_pct = 100 * pchange_prem_demo_b2026,
    growth_b2025_pct = 100 * pchange_prem_demo_b2025,
    growth_b2026_no_demo_pct = 100 * pchange_prem_b2026,
    level_b2026_dollars = prem_demo_b2026
  )
readr::write_csv(headline, file.path(out_dir, "headline_premium_growth.csv"))
cat("\nPremium growth per enrollee, nominal, % (demo = age/sex adjusted):\n")
print(headline |> dplyr::mutate(dplyr::across(-year, ~ round(.x, 2))), n = Inf)

# ---- Chart ------------------------------------------------------------------------
hist_label <- "NHEA history; 2024-25 survey\nnowcast before CBO adjustments"
plot_df <- dplyr::bind_rows(
  tibble::tibble(year = fc$sources$year, value = fc$sources$pchange_prem_demo_current_2024,
                 series = hist_label),
  tibble::tibble(year = fc$forecasts$year, value = fc$forecasts$pchange_prem_demo_b2026,
                 series = "Winter 2026 baseline"),
  tibble::tibble(year = fc$forecasts$year, value = fc$forecasts$pchange_prem_demo_b2025,
                 series = "Spring 2025 baseline")
) |>
  dplyr::filter(year >= 2005, !is.na(value)) |>
  dplyr::mutate(value = 100 * value) |>
  # History series stops at 2025; forecasts shown from 2024 on.
  dplyr::filter(!(series != hist_label & year < 2024))

# Forecast lines are labeled at their right end; the history label sits in open
# space above the 2007-2015 stretch so it does not collide with other lines.
labels <- plot_df |> dplyr::filter(series != hist_label) |> dplyr::group_by(series) |> dplyr::filter(year == max(year))
hist_colour <- RColorBrewer::brewer.pal(3, "Dark2")[match(hist_label, sort(unique(plot_df$series)))]

chart <- ggplot(plot_df, aes(year, value, colour = series)) +
  geom_vline(xintercept = 2023.5, colour = "grey80", linewidth = 0.4) +
  annotate("text", x = 2023.6, y = max(plot_df$value), label = "Last NHEA year: 2023",
           hjust = 0, vjust = 1, size = 3.2, colour = "grey40") +
  geom_line(linewidth = 0.9) +
  geom_text(data = labels, aes(label = series), hjust = 0, nudge_x = 0.3, size = 3.4, show.legend = FALSE) +
  annotate("text", x = 2007, y = 8.2, label = hist_label, hjust = 0, size = 3.4, colour = hist_colour) +
  scale_colour_brewer(palette = "Dark2", guide = "none") +
  scale_x_continuous(breaks = seq(2005, 2035, 5), expand = expansion(mult = c(0.01, 0.32))) +
  labs(
    title = "CBO's projected growth in private premiums per enrollee",
    subtitle = "Nominal annual growth, age/sex adjusted; R replication of CBO's premium growth model",
    x = NULL, y = "Percent change from previous year",
    caption = "Source: CBO premium-growth-model repository (Winter 2026 baseline), replicated in R."
  ) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = "grey92"),
        plot.title.position = "plot")
ggsave(file.path(out_dir, "premium_growth_2026.png"), chart, width = 9, height = 5.2, dpi = 150, bg = "white")

# ---- Run metadata -------------------------------------------------------------
cbo_commit <- tryCatch(system2("git", c("-C", shQuote(repo), "rev-parse", "HEAD"), stdout = TRUE), error = function(e) NA)
writeLines(c(
  paste("Run at:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("R version:", R.version.string),
  paste("CBO repo commit:", cbo_commit),
  paste("Validation tolerance (relative):", tol),
  "Outputs: pgm_2026_r.csv, pgm_2026_r_long_format.csv, headline_premium_growth.csv,",
  "         regression_coefficients.csv, validation_vs_cbo.csv, premium_growth_2026.png"
), file.path(out_dir, "run_metadata.txt"))

cat("\nWrote outputs to", out_dir, "\n")
