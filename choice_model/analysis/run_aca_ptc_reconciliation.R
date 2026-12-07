# Reproduce the D72 permanent enhanced-PTC score (27adb67) and reconcile
# calendar-year 2026 enrollment and credits under the D34 protocol (7993337).
# Run from the repository root. Pass --out-dir=PATH for a verification run.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_aca_ptc_reconciliation.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L || (length(args) && !grepl("^--out-dir=.+", args))) {
  stop("Usage: Rscript choice_model/analysis/run_aca_ptc_reconciliation.R [--out-dir=PATH]")
}
out_dir <- if (length(args)) sub("^--out-dir=", "", args) else "results/aca_ptc_reconciliation"
ref_path <- "results/d72_refit_2026-12/confirmation_scorecard.csv"
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
account_path <- "choice_model/analysis/aca_ptc_accounting.R"
comparison_path <- "choice_model/analysis/aca_ptc_comparison.R"
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
if (!length(model_files) || any(!file.exists(c(ref_path, base_path, account_path, comparison_path)))) {
  stop("Run from the repository root with the v4 person file, archived scorecard, and audit helpers available.")
}
for (path in model_files) source(path)
source(account_path)
source(comparison_path)
ref <- fread(ref_path)[step == "confirm_perm" & mode == "perm" & scale == "member"]
if (nrow(ref) != 1L) stop("Expected exactly one permanent member score in the D72 archive.")

guard_model <- function(expr) {
  withCallingHandlers(expr, warning = function(w) {
    if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) {
      stop(conditionMessage(w), call. = FALSE)
    }
  })
}
params <- cm_params("d72")
schedules <- applicable_pct_schedules()
cat("Calibrating d72 on v4 under the 2026 current-law schedule\n")
base <- guard_model(calibrate_baseline(readRDS(cm_base_file(file = base_path)), params, schedules$current_law_2026))
cat("Scoring the permanent enhanced schedule with endogenous premiums and offers\n")
score <- guard_model(score_policy(
  base,
  list(label = "aca_ptc_reconciliation", sched_scen = schedules$enhanced, offers = list(mode = "perm")),
  include = c("state", "eval")
))
cat("Reconciling credit dollars and marketplace enrollment\n")
account <- aca_ptc_accounting(base, score, schedules$enhanced)

compare <- function(metric, actual, expected, tolerance = 1e-6) {
  stopifnot(length(metric) == length(actual), length(actual) == length(expected))
  data.table(metric, actual = unname(actual), expected = unname(expected), tolerance)[
    , difference := actual - expected][
    , pass := is.finite(difference) & abs(difference) <= tolerance]
}
assert_checks <- function(checks) {
  failed <- checks[pass == FALSE, sprintf("%s (actual %.12g, expected %.12g, tolerance %g)",
                                 metric, actual, expected, tolerance)]
  if (length(failed)) stop(paste(c("Reconciliation failed:", failed), collapse = "\n"), call. = FALSE)
}

coverage <- score$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all"]
esi <- coverage[convention == "esi_priority" & band == "ALL", setNames(change, group)]
any_mcd <- coverage[convention == "any_source" & band == "ALL" & group == "MCD", change]
annual_cells <- account$cells[fpl_def == "fpl"]
measures <- c("base_ptc_B", "scen_ptc_B", "dPTC_B", "probability_B", "credit_B",
              "base_mkt_m", "scen_mkt_m", "dMKT_m")
by_income <- account$cells[, lapply(.SD, sum), by = .(fpl_def, fpl_band), .SDcols = measures]
income_totals <- by_income[, lapply(.SD, sum), by = fpl_def, .SDcols = measures]
by_income <- rbind(by_income, income_totals[, fpl_band := "all"], use.names = TRUE)
setorder(by_income, fpl_def, fpl_band)
ptc <- score$ptc$full

actual <- c(beta = params$beta, theta = params$un_debt_theta, kappa = score$offers$kappa,
            R0 = base$R0, insured = -esi[["UN"]], employer = esi[["ESI"]], dMKT = esi[["MKT"]],
            dMCD = esi[["MCD"]], dOFF = esi[["OFF"]], offers_lost = score$offers$offers_lost_m,
            dphi_pct = score$premiums$bench_pct, net_federal_B = score$ledger$net_change_B,
            dPTC_B = ptc$change_B, dMKT_ge400 = by_income[fpl_def == "fpl" & fpl_band == "gt400", dMKT_m],
            dMCD_any_source = any_mcd)
# The archived dMKT_ge400 column uses FPL strictly greater than 400.
reproduction <- compare(names(actual), actual, unlist(ref[, names(actual), with = FALSE]))
assert_checks(reproduction)

ledger <- score$ledger$ptc
ptc_reconciliation <- data.table(
  measure = c("base_B", "scen_B", "change_B"),
  accounting_B = annual_cells[, c(sum(base_ptc_B), sum(scen_ptc_B), sum(dPTC_B))],
  model_B = c(ptc$base_B, ptc$scen_B, ptc$change_B),
  ledger_B = c(ledger$base$total_B, ledger$scen$total_B, ledger$change$total_B)
)
ptc_reconciliation[, `:=`(accounting_minus_model_B = accounting_B - model_B,
                           ledger_minus_model_B = ledger_B - model_B)]
# Cross-check each income split against weighted, mixed-state coverage probabilities.
# This path uses the coverage engine and its family MKT mapping.
coverage_counts <- function(S, F, e) {
  singles <- rowSums(e$sP[, c("mB", "mS", "mG")]) * S$d$wgt / 1e6
  families <- p2_family_groups(F, e$fP, e$fk)$esi_priority[, "MKT"]
  counts <- c(singles, families)
  fpl <- c(S$d$fpl, F$fam$hiu$fpl)
  fpl_proj <- c(S$d$fpl_proj, F$fam$hiu$fpl_proj)
  rbind(
    data.table(fpl_def = "fpl", fpl_band = fcase(is.na(fpl), "missing", fpl <= 400, "le400", default = "gt400"), counts),
    data.table(fpl_def = "fpl_proj", fpl_band = fcase(is.na(fpl_proj), "missing", fpl_proj < 400, "lt400", default = "ge400"), counts)
  )[, .(millions = sum(counts)), by = .(fpl_def, fpl_band)]
}
market_base <- coverage_counts(base$S, base$F, base$base_eval)
market_scen <- coverage_counts(score$state$S, score$state$F, score$eval)
market_model <- merge(market_base, market_scen, by = c("fpl_def", "fpl_band"), all = TRUE,
                      suffixes = c("_base", "_scen"))
model_mkt <- coverage[convention == "esi_priority" & band == "ALL" & group == "MKT"]
market_model <- rbind(market_model, data.table(
  fpl_def = c("fpl", "fpl_proj"), fpl_band = "all",
  millions_base = model_mkt$base, millions_scen = model_mkt$scen
))
market_model[, millions_change := millions_scen - millions_base]
market <- merge(
  by_income[, .(fpl_def, fpl_band, base_mkt_m, scen_mkt_m, dMKT_m)], market_model,
  by = c("fpl_def", "fpl_band"), all = TRUE
)
market_key <- paste(market$fpl_def, market$fpl_band, sep = "_")

projected_entrants <- account$entrants_cbo[,
  .(band = fpl_band, entrants_M = positive_mkt_gain_m, entrant_ptc_B = proportional_ptc_B)]
cbo <- aca_ptc_cbo_comparison(projected_entrants, ptc$change_B)

checks <- rbind(
  compare(paste0("ptc_accounting_", ptc_reconciliation$measure), ptc_reconciliation$accounting_B, ptc_reconciliation$model_B),
  compare(paste0("ptc_projected_", ptc_reconciliation$measure),
          by_income[fpl_def == "fpl_proj" & fpl_band == "all", c(base_ptc_B, scen_ptc_B, dPTC_B)],
          ptc_reconciliation$model_B),
  compare(paste0("ptc_ledger_", ptc_reconciliation$measure), ptc_reconciliation$ledger_B, ptc_reconciliation$model_B),
  compare(paste0("market_base_", market_key), market$base_mkt_m, market$millions_base),
  compare(paste0("market_scen_", market_key), market$scen_mkt_m, market$millions_scen),
  compare(paste0("market_change_", market_key), market$dMKT_m, market$millions_change),
  compare(paste("cbo_proxy_gap", cbo$band, cbo$cbo_years, sep = "_"),
          cbo$proxy_entrant_count_effect_B + cbo$proxy_entrant_credit_effect_B, cbo$proxy_entrant_gap_B),
  compare(paste0("cbo_gross_gap_", cbo$cbo_years[cbo$band == "all"]),
          with(cbo[cbo$band == "all", ], proxy_entrant_gap_B + residual_ptc_gap_B),
          cbo$gross_ptc_gap_B[cbo$band == "all"])
)
assert_checks(checks)

checksummed_paths <- c(base_path, ref_path, model_files, account_path, comparison_path,
                       list.files("choice_model/data", pattern = "[.]csv$", full.names = TRUE),
                       "choice_model/analysis/run_aca_ptc_reconciliation.R")
fingerprints <- tools::md5sum(checksummed_paths)
if (anyNA(fingerprints)) stop("Could not checksum the runner, model and scorecard inputs.")
manifest <- rbind(
  data.table(field = c("preset", "base_schedule", "scenario_schedule", "offer_mode", "calendar_year", "R", "data.table"),
             value = c("d72", "current_law_2026", "enhanced", "perm", "2026", as.character(getRversion()),
                       as.character(packageVersion("data.table")))),
  data.table(field = paste0("md5:", names(fingerprints)), value = as.character(fingerprints))
)
outputs <- c(account, list(ptc_reconciliation = ptc_reconciliation, reconciliation_checks = checks,
                           score_reproduction = reproduction, market_counts = market,
                           by_income = by_income, cbo_comparison = cbo, manifest = manifest))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
if (!dir.exists(out_dir)) stop("Could not create output directory: ", out_dir)
for (name in names(outputs)) fwrite(outputs[[name]], file.path(out_dir, paste0(name, ".csv")))
cat(sprintf("Reproduced and reconciled PTC: %.6f -> %.6f B (change %.6f B).\n",
            ptc$base_B, ptc$scen_B, ptc$change_B))
cat("Wrote audit tables to", out_dir, "\n")
