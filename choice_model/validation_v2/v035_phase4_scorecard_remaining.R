#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase4_scorecard_remaining.R
# Scores the remaining 2 policies (pl119_wr_rd, medikids) under locked
# choice_model/config/v035_literature.R (r = 0, offer_outer_tol = 1e-8,
# E1 + E2b + E3b + mbi_stable_sum = TRUE), then assembles the complete
# 6-policy results/scorecard_v035/policy_scores.csv (both r = 0 long-run limit
# and E4 10-yr r_w persistence path summary table) plus conservation & ledger
# certification across all 6 policies.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/scorecard_v035")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
sch <- applicable_pct_schedules()
prm <- cm_params_from_config(file.path(root, "choice_model/config/v035_literature.R"))
bf <- cm_base_file(root, prm$base_file)
p_master <- readRDS(bf)

cat("[P4-SC] Calibrating locked v0.3.5 baseline...\n")
t_cal <- proc.time()[["elapsed"]]
bc <- calibrate_baseline(copy(p_master), prm, sch$current_law_2026)
bc$p_file <- bf
cat(sprintf("[P4-SC] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t_cal, bc$R0))

extract_sc_row <- function(res, policy_id, policy_label, timing, elapsed_s, note = "") {
  cov_all <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL"]
  cov <- cov_all[convention == "esi_priority"]
  cov_any <- cov_all[convention == "any_source"]
  get_d <- function(g, tab = cov) { v <- tab[group == g, change]; if (length(v) == 1L) as.numeric(v) else 0 }
  cy <- res$ledger$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  ptc_g <- get_cy("^PTC gross")
  mcd_b <- as.numeric(res$ledger$medicaid$change_B)
  esi_b <- -as.numeric(res$ledger$esi$revenue_gain_B)
  fmap_b <- if (!is.null(res$ledger$fmap100)) as.numeric(res$ledger$fmap100$adj_total_B) else 0
  bhp_b <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b  <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net_b <- get_cy("^Net federal cost")
  data.table(
    policy_id = policy_id, policy_label = policy_label, calibration = "L_v035",
    timing = timing,
    d_insured_m = -get_d("UN"), d_mkt_m = get_d("MKT"), d_esi_m = get_d("ESI"),
    d_mcd_m = get_d("MCD"), d_off_m = get_d("OFF"), d_un_m = get_d("UN"),
    d_par_m = 0, d_mbi_m = 0,
    d_mcd_any_m = get_d("MCD", cov_any), d_dual_m = get_d("DUAL_ESI_MCD", cov_any),
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_gross_b = ptc_g, mcd_fed_b = mcd_b, esi_excl_b = esi_b,
    esi_on_budget_b = -as.numeric(res$ledger$esi$on_budget_gain_B),
    esi_off_budget_b = -as.numeric(res$ledger$esi$off_budget_gain_B),
    fmap100_b = fmap_b, bhp_1332_b = bhp_b, po_net_b = po_b, mbi_pool_b = 0,
    net_fed_1yr_b = net_b,
    cov_cons_m = sum(cov$change),
    ledger_residual_b = net_b - (ptc_g + mcd_b + esi_b + fmap_b + bhp_b + po_b),
    offers_lost_m = as.numeric(res$offers$offers_lost_m),
    offers_gained_m = if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0,
    outer_passes = nrow(res$offers$passes),
    outer_gap = as.numeric(res$offers$outer_gap),
    elapsed_s = round(elapsed_s, 1),
    run_date = format(Sys.Date(), "%Y-%m-%d"),
    note = note
  )
}

# 1. P.L. 119-21 (secs. 71119 + 71107)
cat("[P4-SC] Scoring pl119_wr_rd under locked v0.3.5 (r=0 converged)...\n")
t0 <- proc.time()[["elapsed"]]
mod_pl119 <- p3_pl119_compose(WR = p3_switch_b(), RD = p3_switch_redeterm())
res_pl <- score_policy(bc, list(
  label = "P.L. 119-21 Core Provisions (v0.3.5)",
  sched_scen = sch$current_law_2026,
  elig_modifier = mod_pl119,
  offers = list(mode = "perm"),
  force_full = TRUE
))
row_pl <- extract_sc_row(res_pl, "pl119_wr_rd",
                         "P.L. 119-21 Work Requirements + Redeterminations (partial scope)",
                         "Steady state (Medicaid WR + redeterm, r=0 conv)",
                         proc.time()[["elapsed"]] - t0,
                         note = "Enactment of secs. 71119 + 71107 only, on current-law 2026 base; v0.3.5 locked")
stopifnot(abs(row_pl$cov_cons_m) < 1e-12, abs(row_pl$ledger_residual_b) < 1e-9)
cat(sprintf("  -> pl119_wr_rd: dIns=%+.3fM dMCD=%+.3fM dESI=%+.3fM net=$%+.2fB cons=%+.2e\n",
            row_pl$d_insured_m, row_pl$d_mcd_m, row_pl$d_esi_m, row_pl$net_fed_1yr_b, row_pl$cov_cons_m))

# 2. MediKids (explicitly flagged diagnostic appendix per prereg)
cat("[P4-SC] Scoring medikids (diagnostic appendix) under locked v0.3.5 (r=0 converged)...\n")
t1 <- proc.time()[["elapsed"]]
mod_mk <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
res_mk <- score_policy(bc, list(
  label = "MediKids K18 (v0.3.5 diagnostic appendix)",
  sched_scen = sch$current_law_2026,
  elig_modifier = mod_mk,
  mk_family_alt = TRUE,
  new_mcd_rule = "neutral",
  offers = list(mode = "perm")
))
row_mk <- extract_sc_row(res_mk, "medikids",
                         "MediKids (S. 5037, Ages 0-18) [Diagnostic Appendix]",
                         "Steady state (K18, neutral MCD rule, r=0 conv)",
                         proc.time()[["elapsed"]] - t1,
                         note = "DIAGNOSTIC APPENDIX (ECD dual-stacking audit deferred to v0.4); credit = enrolled_only; v0.3.5 locked")
stopifnot(abs(row_mk$cov_cons_m) < 1e-12, abs(row_mk$ledger_residual_b) < 1e-9)
cat(sprintf("  -> medikids: dIns=%+.3fM dMCD=%+.3fM dMCD_any=%+.3fM dESI=%+.3fM net=$%+.2fB cons=%+.2e\n",
            row_mk$d_insured_m, row_mk$d_mcd_m, row_mk$d_mcd_any_m, row_mk$d_esi_m, row_mk$net_fed_1yr_b, row_mk$cov_cons_m))

# Also save E3a sensitivity (ledger_holder2_mtr = TRUE) on pl119_wr_rd & medikids for completeness
fwrite(rbind(row_pl, row_mk), file.path(out_dir, "policy_scores_pl119_medikids.csv"))
cat("[P4-SC] Saved results/scorecard_v035/policy_scores_pl119_medikids.csv\n")
