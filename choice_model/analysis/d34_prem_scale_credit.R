# Credit cost at CBO-vintage premium levels on PROMPT v0.1.10 (preset d72).
# Pre-registered: docs/research/decisions/aca_credit_vintage_decisions.md and
# docs/research/preregistrations/aca_credit_vintage_expectations.md (d675e9e).
# Replicates the session 15c t8b premium-scale runs (v0.1.9, s14) on the current default.
#
# For each benchmark-premium scale s: re-read the v4 base file, recalibrate under 2026
# current law (shifters and R0 re-solved at the new premium level), score the permanent
# enhanced schedule with endogenous premiums and permanent offers, then run the unchanged
# reconciliation accounting. prem_scale rescales only the benchmark level; contributions
# and claims are not scaled (as t8b and the registered primary).
#
# Run from the repository root:
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/d34_prem_scale_credit.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

out_dir <- "results/aca_ptc_reconciliation/credit_vintage"
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
account_path <- "choice_model/analysis/aca_ptc_accounting.R"
comparison_path <- "choice_model/analysis/aca_ptc_comparison.R"
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
if (!length(model_files) || any(!file.exists(c(base_path, account_path, comparison_path)))) {
  stop("Run from the repository root with the v4 person file and audit helpers available.")
}
for (path in model_files) source(path)
source(account_path)
source(comparison_path)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

guard_model <- function(expr) {
  withCallingHandlers(expr, warning = function(w) {
    if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) {
      stop(conditionMessage(w), call. = FALSE)
    }
  })
}

# Registered primary scales, then the registered benchmark-level sensitivity (0.89 x 0.93).
# The registered R0-held sensitivity (spend_scale = s / 1.1253) is not run here.
scales <- c(1, 0.92, 0.89, 0.85, 0.83)
cbo_lt400_mean <- 6196.3696369637  # CBO 60437 Table 3 lt400 $7,510 / premium index 1.212
schedules <- applicable_pct_schedules()

run_scale <- function(s) {
  t0 <- Sys.time()
  cat(sprintf("[%s] scale %.2f: calibrating\n", format(t0, "%H:%M:%S"), s))
  params <- cm_params("d72", prem_scale = s)
  # Fresh read each time: score_policy() can mutate the person table in place.
  base <- guard_model(calibrate_baseline(readRDS(cm_base_file(file = base_path)), params,
                                         schedules$current_law_2026))
  score <- guard_model(score_policy(
    base,
    list(label = sprintf("prem_scale_%.2f", s), sched_scen = schedules$enhanced, offers = list(mode = "perm")),
    include = c("state", "eval")
  ))
  account <- aca_ptc_accounting(base, score, schedules$enhanced)
  ent <- as.data.table(account$entrants_cbo)
  cov <- score$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                          convention == "esi_priority" & band == "ALL", setNames(change, group)]
  cbo <- as.data.table(aca_ptc_cbo_comparison(
    ent[, .(band = fpl_band, entrants_M = positive_mkt_gain_m, entrant_ptc_B = proportional_ptc_B)],
    score$ptc$full$change_B
  ))[, scale := s]
  lt <- ent[fpl_band == "lt400"]
  all_row <- cbo[band == "all" & cbo_years == 10]
  row <- data.table(
    scale = s, R0 = base$R0, phi = 1 + score$premiums$bench_pct / 100,
    offers_lost_m = score$offers$offers_lost_m,
    insured_m = -cov[["UN"]], employer_m = cov[["ESI"]], marketplace_m = cov[["MKT"]], medicaid_m = cov[["MCD"]],
    gross_dPTC_B = score$ptc$full$change_B, net_federal_B = score$ledger$net_change_B,
    lt400_entrants_m = lt$positive_mkt_gain_m, lt400_credit_B = lt$proportional_ptc_B,
    lt400_mean_credit = 1000 * lt$proportional_ptc_B / lt$positive_mkt_gain_m,
    all_entrants_m = all_row$model_proxy_entrants_M, all_entrant_credit_B = all_row$model_proxy_entrant_ptc_B,
    minutes = as.numeric(difftime(Sys.time(), t0, units = "mins"))
  )
  row[, r_lt400 := lt400_mean_credit / cbo_lt400_mean]
  row[, r_static := (8427 * s - 1434) / 6196]  # Reviewer2 ruling 14, committed d72 trace
  row[, behavioral_residual := r_lt400 - r_static]
  row[, credit_term_B := (lt400_mean_credit - cbo_lt400_mean) * lt400_entrants_m / 1000]
  if (s == 1) {
    # Registered guard: scale 1 must reproduce the reconciliation exactly.
    got <- c(lt$positive_mkt_gain_m, lt$proportional_ptc_B, score$ptc$full$change_B)
    want <- c(4.15351220231563, 29.0507924588348, 48.5505051706)
    if (any(abs(got - want) > 1e-6)) {
      stop(sprintf("Scale-1 guard failed: got %s, expected %s",
                   paste(signif(got, 12), collapse = ", "), paste(want, collapse = ", ")), call. = FALSE)
    }
    cat("Scale-1 guard passed\n")
  }
  cat(sprintf("  done in %.1f min: lt400 r = %.3f, gross dPTC = %.2fB, net federal = %.2fB\n",
              row$minutes, row$r_lt400, row$gross_dPTC_B, row$net_federal_B))
  list(row = row, cbo = cbo)
}

runs <- lapply(scales, run_scale)
by_scale <- rbindlist(lapply(runs, `[[`, "row"))
cbo_by_scale <- rbindlist(lapply(runs, `[[`, "cbo"), fill = TRUE)

# Break-even scale s*: r = 1, linear interpolation between bracketing primary scales.
prim <- by_scale[scale %in% c(1, 0.92, 0.89, 0.85)][order(scale)]
k <- which(diff(sign(prim$r_lt400 - 1)) != 0)
s_star <- if (length(k)) {
  with(prim, scale[k[1]] + (1 - r_lt400[k[1]]) * (scale[k[1] + 1] - scale[k[1]]) / (r_lt400[k[1] + 1] - r_lt400[k[1]]))
} else NA_real_
r89 <- by_scale[scale == 0.89, r_lt400]
label <- if (r89 > 1.05) "residual excess" else if (r89 < 0.95) "over-accounted" else "price vintage"
phi89 <- by_scale[scale == 0.89, phi]
summary <- data.table(
  item = c("r(0.89)", "label at 0.89", "break-even scale s*", "s* within 0.85-0.92",
           "0.85 / phi(0.89)", "lt400 entrants shift at 0.89 vs 1 (pct)"),
  value = c(sprintf("%.4f", r89), label, sprintf("%.4f", s_star),
            if (is.na(s_star)) "no crossing" else if (s_star >= 0.85 && s_star <= 0.92) "within" else "outside",
            sprintf("%.4f", 0.85 / phi89),
            sprintf("%.2f", 100 * (by_scale[scale == 0.89, lt400_entrants_m] / by_scale[scale == 1, lt400_entrants_m] - 1)))
)

fwrite(by_scale, file.path(out_dir, "by_scale.csv"))
fwrite(cbo_by_scale, file.path(out_dir, "cbo_by_scale.csv"))
fwrite(summary, file.path(out_dir, "summary.csv"))
print(by_scale)
print(summary)
cat("ALLDONE\n")
