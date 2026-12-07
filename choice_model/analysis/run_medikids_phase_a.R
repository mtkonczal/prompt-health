# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): every cm_params() call here already names "s14" (the frozen pre-D72 preset); no change needed.
# run_medikids_phase_a.R
# MediKids (S. 5037) Phase A side-by-side comparison runner:
#   Compares legacy Stage 1 (<=18) and Stage 2 (<=25, Route S) scores against
#   MediKids Phase A improvements (all behind default-OFF switches):
#     1. 19-25 age-adjusted Medicaid cost (ledger_age_19_25_ratio = 0.5437, MEPS hs_mean ratio)
#     2. Empirically anchored income-decay delta_MCD taste rule (new_mcd_rule = "anchored_decay")
#     3. Dual ESI+Medicaid wraparound pricing (ledger_dual_cost_share = 0.25, bracket [0.15, 0.35])
#     4. On-/off-budget ESI tax-exclusion split with OASDI cap + state CHIP separate share
#
# Never overwrites prior Stage 1/2 result files. Writes new outputs to:
#   choice_model/output/p5_medikids_phase_a_summary.csv
#   choice_model/output/p5_medikids_phase_a_results.md
#
# Run from the repository root (single R process, thread-pinned):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medikids_phase_a.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]

root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- cm_base_file(root)
if (!file.exists(bf)) stop("Base file not found: ", bf, call. = FALSE)
sch <- applicable_pct_schedules()
sched_cl <- sch$current_law_2026

# Helper: re-evaluate ledger_compute() on an existing score_policy(..., include = c("state", "eval")) result
# with overridden ledger parameters (zero extra choice-model or premium-loop solve).
rescore_ledger <- function(bc, res, ledger_ov = list()) {
  bc2 <- bc
  if (length(ledger_ov)) bc2$prm <- do.call(cm_params, c(list(preset = "s14"), modifyList(list(
    sg_par = bc$prm$sg_par, sg_par_cells = bc$prm$sg_par_cells, sg_par_p = bc$prm$sg_par_p
  ), ledger_ov)))
  ledger_compute(bc2, res$state, res$eval, res$premiums$factors_scen, dv = NULL, sched_scen = sched_cl, ptc_full_scen = list(B = res$ptc$full$scen_B))
}

# Helper: extract concise summary row from a scored result + ledger
extract_row <- function(stage, arm, res, led, ages = 0:120) {
  cv_all <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  cv_any <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL"]
  gval <- function(dt, g) { v <- dt[group == g, change]; if (length(v)) v[1] else 0 }
  mcd_fed <- led$medicaid$change_B + (if (!is.null(led$fmap100)) led$fmap100$adj_total_B else 0)
  ptc_chg <- if (!is.null(led$ptc)) led$ptc$change$total_B else NA_real_
  esi_off <- -led$esi$revenue_gain_B
  esi_on  <- if (!is.null(led$esi$on_budget_gain_B)) -led$esi$on_budget_gain_B else NA_real_
  esi_ofb <- if (!is.null(led$esi$off_budget_gain_B)) -led$esi$off_budget_gain_B else NA_real_
  net_all <- led$net_change_B
  net_onb <- if (!is.null(led$on_budget_net_change_B)) led$on_budget_net_change_B else NA_real_
  dual_fed <- if (!is.null(led$medicaid$scen$dual_total_fed_B)) {
    (led$medicaid$scen$dual_total_fed_B - led$medicaid$base$dual_total_fed_B)
  } else 0
  data.table::data.table(
    stage = stage, arm = arm,
    dUN_M = gval(cv_all, "UN"),
    dMCD_only_M = gval(cv_all, "MCD"),
    dDual_M = gval(cv_any, "DUAL_ESI_MCD"),
    dESI_M = gval(cv_all, "ESI"),
    dMKT_M = gval(cv_all, "MKT"),
    dOFF_M = gval(cv_all, "OFF"),
    fed_mcd_B = mcd_fed,
    ptc_B = ptc_chg,
    esi_offset_B = esi_off,
    esi_on_budget_B = esi_on,
    esi_off_budget_B = esi_ofb,
    net_fed_B = net_all,
    net_on_budget_B = net_onb,
    dual_reg_fed_B = dual_fed,
    phi_silver = res$premiums$factors_scen[["S"]]
  )
}

rows <- list()
add_row <- function(r) rows[[length(rows) + 1L]] <<- r

# =============================================================================
# STAGE 1: Children 0-18 (sg_par = FALSE, mBk ON, credit = "enrolled_only")
# =============================================================================
cat("=== Stage 1: calibrating base (sg_par = FALSE) ===\n")
prm_s1 <- cm_params(preset = "s14")
bc_s1 <- calibrate_baseline(readRDS(bf), prm_s1, sched_cl, p_file = bf)
mod19 <- p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only")

run_s1 <- function(label, rule, prm_ov = list()) {
  bc_use <- bc_s1
  if (length(prm_ov)) {
    bc_use$prm <- do.call(cm_params, c(list(preset = "s14"), prm_ov))
  }
  cat(sprintf("  Scoring Stage 1: %s (new_mcd_rule = %s)...\n", label, rule))
  score_policy(bc_use, list(
    label = label, sched_scen = sched_cl, elig_modifier = mod19,
    new_mcd_rule = rule, mk_family_alt = TRUE, mk_lambda = 0.1,
    offers = list(mode = "none"), premium_loop = "solve"
  ), include = c("state", "eval"))
}

s1_base <- run_s1("S1_old_base", "base_cell")
s1_don  <- run_s1("S1_old_donor", "donor_cell")
s1_neu  <- run_s1("S1_old_neutral", "neutral")
s1_anc  <- run_s1("S1_phaseA_main", "anchored_decay", list(new_mcd_decay_fpl0 = 200, new_mcd_decay_rate = 0.50))
s1_d25  <- run_s1("S1_phaseA_decay025", "anchored_decay", list(new_mcd_decay_fpl0 = 200, new_mcd_decay_rate = 0.25))
s1_d75  <- run_s1("S1_phaseA_decay075", "anchored_decay", list(new_mcd_decay_fpl0 = 200, new_mcd_decay_rate = 0.75))

pa_s1_main <- list(ledger_dual_cost_share = 0.25, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s1_d15  <- list(ledger_dual_cost_share = 0.15, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s1_d35  <- list(ledger_dual_cost_share = 0.35, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")

add_row(extract_row("Stage1_0_18", "Old_base_cell",      s1_base, s1_base$ledger))
add_row(extract_row("Stage1_0_18", "Old_donor_cell",     s1_don,  s1_don$ledger))
add_row(extract_row("Stage1_0_18", "Old_neutral",        s1_neu,  s1_neu$ledger))
add_row(extract_row("Stage1_0_18", "Old_neutral_dual25", s1_neu,  rescore_ledger(bc_s1, s1_neu, pa_s1_main)))
add_row(extract_row("Stage1_0_18", "PhaseA_main_dual25", s1_anc,  rescore_ledger(bc_s1, s1_anc, pa_s1_main)))
add_row(extract_row("Stage1_0_18", "PhaseA_dual15",      s1_anc,  rescore_ledger(bc_s1, s1_anc, pa_s1_d15)))
add_row(extract_row("Stage1_0_18", "PhaseA_dual35",      s1_anc,  rescore_ledger(bc_s1, s1_anc, pa_s1_d35)))
add_row(extract_row("Stage1_0_18", "PhaseA_decay025",    s1_d25,  rescore_ledger(bc_s1, s1_d25, pa_s1_main)))
add_row(extract_row("Stage1_0_18", "PhaseA_decay075",    s1_d75,  rescore_ledger(bc_s1, s1_d75, pa_s1_main)))
rm(s1_base, s1_don, s1_neu, s1_anc, s1_d25, s1_d75, bc_s1); invisible(gc())

# =============================================================================
# STAGE 2 / FULL BILL: Under 26 (sg_par = TRUE, cell_type, mcd_oop_1925 = 0)
# =============================================================================
cat("=== Stage 2 / Full bill: calibrating base (sg_par = TRUE, cell_type) ===\n")
prm_s2 <- cm_params(preset = "s14", sg_par = TRUE, sg_par_cells = "cell_type", sg_par_p = "scenario")
bc_s2 <- calibrate_baseline(readRDS(bf), prm_s2, sched_cl, p_file = bf)
mod26 <- p5_medikids(age_lt = 26L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only", stage2 = TRUE)

run_s2 <- function(label, rule, prm_ov = list()) {
  bc_use <- bc_s2
  if (length(prm_ov)) {
    bc_use$prm <- do.call(cm_params, c(list(preset = "s14", sg_par = TRUE, sg_par_cells = "cell_type", sg_par_p = "scenario"), prm_ov))
  }
  cat(sprintf("  Scoring Full Bill (0-25): %s (new_mcd_rule = %s)...\n", label, rule))
  score_policy(bc_use, list(
    label = label, sched_scen = sched_cl, elig_modifier = mod26,
    new_mcd_rule = rule, mcd_oop_1925 = 0,
    offers = list(mode = "none"), premium_loop = "solve"
  ), include = c("state", "eval"))
}

s2_base <- run_s2("Full_old_base", "base_cell")
s2_don  <- run_s2("Full_old_donor", "donor_cell")
s2_neu  <- run_s2("Full_old_neutral", "neutral")
s2_anc  <- run_s2("Full_phaseA_main", "anchored_decay", list(new_mcd_decay_fpl0 = 200, new_mcd_decay_rate = 0.50))

pa_s2_age  <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0,    ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_main <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.25, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_d15  <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.15, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_d35  <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.35, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")

add_row(extract_row("Full_0_25", "Old_base_cell",           s2_base, s2_base$ledger))
add_row(extract_row("Full_0_25", "Old_base_age1925_only",   s2_base, rescore_ledger(bc_s2, s2_base, pa_s2_age)))
add_row(extract_row("Full_0_25", "Old_donor_cell",          s2_don,  s2_don$ledger))
add_row(extract_row("Full_0_25", "Old_donor_phaseA_ledger", s2_don,  rescore_ledger(bc_s2, s2_don, pa_s2_main)))
add_row(extract_row("Full_0_25", "Old_neutral",             s2_neu,  s2_neu$ledger))
add_row(extract_row("Full_0_25", "PhaseA_main_dual25",      s2_anc,  rescore_ledger(bc_s2, s2_anc, pa_s2_main)))
add_row(extract_row("Full_0_25", "PhaseA_dual15",           s2_anc,  rescore_ledger(bc_s2, s2_anc, pa_s2_d15)))
add_row(extract_row("Full_0_25", "PhaseA_dual35",           s2_anc,  rescore_ledger(bc_s2, s2_anc, pa_s2_d35)))

# =============================================================================
# Write outputs
# =============================================================================
res_dt <- data.table::rbindlist(rows, use.names = TRUE)
out_csv <- file.path(root, "choice_model/output/p5_medikids_phase_a_summary.csv")
out_md  <- file.path(root, "choice_model/output/p5_medikids_phase_a_results.md")
data.table::fwrite(res_dt, out_csv)

fmt <- function(x, d = 1) ifelse(is.na(x), "--", sprintf(paste0("%.", d, "f"), x))
md <- c(
  "# MediKids (S. 5037) Phase A Comparison: Old vs. Phase A",
  "",
  sprintf("Generated: %s | Elapsed: %.1f s | Base file: `%s`", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), proc.time()[["elapsed"]] - t00, basename(bf)),
  "Static CY2026, S. 5037 as written, current-law 2026 PTC schedule, offers OFF. Units: millions of persons (M), billions of 2026 dollars per year ($B, deficit-increasing positive).",
  "",
  "Phase A settings: `new_mcd_rule = \"anchored_decay\"` (anchor `f_138_250`, decay `exp(-0.50 * max(0, fpl - 200) / 100)`), `ledger_age_19_25_ratio = 0.5437` (MEPS `hs_mean` ratio 19-25 / 19-64), `ledger_dual_cost_share = 0.25` (bracket `[0.15, 0.35]`), `ledger_esi_budget_split = TRUE` (OASDI capped at $184,500), `ledger_chip_reading = \"state\"`.",
  "",
  "| Stage | Arm | dUN (M) | dMCD-only (M) | dDual (M) | dESI (M) | Fed MCD ($B) | PTC ($B) | ESI Offset ($B) | On-Bdg ESI ($B) | Off-Bdg ESI ($B) | Net Fed ($B) | On-Bdg Net ($B) |",
  "|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
)
for (i in seq_len(nrow(res_dt))) {
  r <- res_dt[i]
  md <- c(md, sprintf("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |",
    r$stage, r$arm, fmt(r$dUN_M, 2), fmt(r$dMCD_only_M, 2), fmt(r$dDual_M, 2), fmt(r$dESI_M, 2),
    fmt(r$fed_mcd_B, 1), fmt(r$ptc_B, 1), fmt(r$esi_offset_B, 1), fmt(r$esi_on_budget_B, 1), fmt(r$esi_off_budget_B, 1),
    fmt(r$net_fed_B, 1), fmt(r$net_on_budget_B, 1)))
}
writeLines(md, out_md)
cat(sprintf("DONE in %.1f s. Wrote:\n  %s\n  %s\n", proc.time()[["elapsed"]] - t00, out_csv, out_md))
