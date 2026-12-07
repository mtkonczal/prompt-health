# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): every cm_params() call here already names "s14" (the frozen pre-D72 preset); no change needed.
# run_medikids_phase_b.R
# MediKids (S. 5037) Phase B side-by-side comparison runner:
#   Builds on Phase A by activating two Phase B structural upgrades (default-OFF):
#     1. MEPS-IC Employee-Plus-One (EE+1) ESI tier (esi_ee1_tier = TRUE, 0.70 ratio)
#     2. ECD1 dual-coverage hassle calibration (ecd_cal_mode = "target", ecd_target_dual_m = 1.51M CPS reported duals)
#   Also runs an employer-offer sensitivity arm (offers = "perm", esi_passthrough = TRUE, offer_mix = "firm_avg")
#   on Stage 1 (with mBk OFF, since score_policy refuses mBk + offers).
#
# Reads Phase A / Old rows from results/medikids_2026-11/phase_a/p5_medikids_phase_a_summary.csv
# to produce a unified Old vs. Phase A vs. Phase B comparison table.
# Outputs:
#   choice_model/output/p5_medikids_phase_b_summary.csv
#   choice_model/output/p5_medikids_phase_b_results.md
#
# Run from repo root (single R process, thread-pinned):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medikids_phase_b.R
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

rescore_ledger <- function(bc, res, ledger_ov = list()) {
  bc2 <- bc
  base_ov <- list(
    sg_par = bc$prm$sg_par, sg_par_cells = bc$prm$sg_par_cells, sg_par_p = bc$prm$sg_par_p,
    esi_ee1_tier = bc$prm$esi_ee1_tier, esi_ee1_contrib_ratio = bc$prm$esi_ee1_contrib_ratio,
    esi_ee1_prem_ratio = bc$prm$esi_ee1_prem_ratio,
    ecd_cal_mode = bc$prm$ecd_cal_mode, ecd_target_dual_m = bc$prm$ecd_target_dual_m, ecd_penalty = bc$prm$ecd_penalty
  )
  bc2$prm <- do.call(cm_params, c(list(preset = "s14"), modifyList(base_ov, ledger_ov)))
  ledger_compute(bc2, res$state, res$eval, res$premiums$factors_scen, dv = if (!is.null(res$offers)) res$offers$drop_vectors else NULL,
                 sched_scen = sched_cl, ptc_full_scen = list(B = res$ptc$full$scen_B))
}

# Wave 4: explicit age-band coverage deltas (modeled persons, esi_priority, singles + family members) via p5_age_coverage() (R/23_age_coverage.R).
# Scenario: res$state (S, F) and res$eval; base: the calibrated baseline bc (bc$S, bc$F, bc$base_eval). 65+ are not modeled, so "19+" = 19-64.
age_bands <- list(`0_18` = 0:18, `19_25` = 19:25, `26_64` = 26:64, `19p` = 19:64)
band_deltas <- function(res, bc) {
  out <- list()
  for (b in names(age_bands)) {
    s <- p5_age_coverage(res$state$S, res$state$F, res$eval, ages = age_bands[[b]])
    z <- p5_age_coverage(bc$S, bc$F, bc$base_eval, ages = age_bands[[b]])
    g <- function(x, grp) x[scope == "total" & convention == "esi_priority" & group == grp, millions]
    for (grp in c("UN", "MCD", "ESI", "PAR", "ESI_PLUS_PAR", "MKT", "OFF")) out[[sprintf("d%s_%s_M", grp, b)]] <- g(s, grp) - g(z, grp)
  }
  data.table::as.data.table(out)
}

extract_row <- function(stage, arm, res, led, g_dual = NA_real_, bc = NULL) {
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
  bands <- if (is.null(bc)) NULL else band_deltas(res, bc)
  row <-   data.table::data.table(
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
    phi_silver = res$premiums$factors_scen[["S"]],
    g_dual_usd = g_dual
  )
  if (!is.null(bands)) row <- cbind(row, bands)
  row
}

rows <- list()
add_row <- function(r) rows[[length(rows) + 1L]] <<- r

pa_s1_main <- list(ledger_dual_cost_share = 0.25, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s1_d15  <- list(ledger_dual_cost_share = 0.15, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s1_d35  <- list(ledger_dual_cost_share = 0.35, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_main <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.25, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_d15  <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.15, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")
pa_s2_d35  <- list(ledger_age_19_25_ratio = LEDGER_AGE_19_25_RATIO_MEPS, ledger_dual_cost_share = 0.35, ledger_esi_budget_split = TRUE, ledger_chip_reading = "state")

mod19 <- p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only")
mod26 <- p5_medikids(age_lt = 26L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only", stage2 = TRUE)

# =============================================================================
# STAGE 1 Phase A rerun (Wave 4): s14 defaults (no EE+1, no ECD calibration), same scenario as PhaseA_main_dual25, so the
# age-band deltas of Phase A sit beside Phase B (the Phase A CSV has no age bands). Its headline columns should match that CSV row.
# =============================================================================
cat("=== Stage 1 Phase A rerun: calibrating base (s14 defaults) ===\n")
bc_s1_pa <- calibrate_baseline(readRDS(bf), cm_params(preset = "s14"), sched_cl, p_file = bf)
s1_pa_anc <- score_policy(bc_s1_pa, list(
  label = "S1_PhaseA_rerun", sched_scen = sched_cl, elig_modifier = mod19,
  new_mcd_rule = "anchored_decay", mk_family_alt = TRUE, mk_lambda = 0.1,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))
add_row(extract_row("Stage1_0_18", "PhaseA_main_rerun_dual25", s1_pa_anc, rescore_ledger(bc_s1_pa, s1_pa_anc, pa_s1_main), NA_real_, bc_s1_pa))
rm(s1_pa_anc, bc_s1_pa); invisible(gc())

# =============================================================================
# STAGE 1A: Isolate EE+1 tier only (ecd_cal_mode = "off")
# =============================================================================
cat("=== Stage 1A: calibrating base (esi_ee1_tier = TRUE, ecd_cal_mode = off) ===\n")
prm_s1_ee1 <- cm_params(preset = "s14", esi_ee1_tier = TRUE)
bc_s1_ee1 <- calibrate_baseline(readRDS(bf), prm_s1_ee1, sched_cl, p_file = bf)
s1_ee1_anc <- score_policy(bc_s1_ee1, list(
  label = "S1_PhaseB_EE1_only", sched_scen = sched_cl, elig_modifier = mod19,
  new_mcd_rule = "anchored_decay", mk_family_alt = TRUE, mk_lambda = 0.1,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))
add_row(extract_row("Stage1_0_18", "PhaseB_EE1_only", s1_ee1_anc, rescore_ledger(bc_s1_ee1, s1_ee1_anc, pa_s1_main), NA_real_, bc_s1_ee1))
rm(s1_ee1_anc, bc_s1_ee1); invisible(gc())

# =============================================================================
# STAGE 1B: Full Phase B (EE+1 tier + ECD target 1.51M CPS reported duals)
# =============================================================================
cat("=== Stage 1B: calibrating base (esi_ee1_tier = TRUE, ecd_cal_mode = target 1.51M) ===\n")
prm_s1_pb <- cm_params(preset = "s14", esi_ee1_tier = TRUE, ecd_cal_mode = "target", ecd_target_dual_m = 1.51)
bc_s1_pb <- calibrate_baseline(readRDS(bf), prm_s1_pb, sched_cl, p_file = bf)
g1_val <- unname(bc_s1_pb$F$cal$dual$g[["all"]])
cat(sprintf("  Solved base ECD dual hassle shifter g_dual = %.1f $/dual child\n", g1_val))

s1_pb_anc <- score_policy(bc_s1_pb, list(
  label = "S1_PhaseB_main", sched_scen = sched_cl, elig_modifier = mod19,
  new_mcd_rule = "anchored_decay", mk_family_alt = TRUE, mk_lambda = 0.1,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))
s1_pb_don <- score_policy(bc_s1_pb, list(
  label = "S1_PhaseB_donor", sched_scen = sched_cl, elig_modifier = mod19,
  new_mcd_rule = "donor_cell", mk_family_alt = TRUE, mk_lambda = 0.1,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))
s1_pb_eo <- score_policy(bc_s1_pb, list(
  label = "S1_PhaseB_perm_offers", sched_scen = sched_cl, elig_modifier = mod19,
  new_mcd_rule = "anchored_decay", mk_family_alt = FALSE,
  offers = list(mode = "perm"), premium_loop = "solve"
), include = c("state", "eval"))

add_row(extract_row("Stage1_0_18", "PhaseB_main_dual25",    s1_pb_anc, rescore_ledger(bc_s1_pb, s1_pb_anc, pa_s1_main), g1_val, bc_s1_pb))
add_row(extract_row("Stage1_0_18", "PhaseB_dual15",         s1_pb_anc, rescore_ledger(bc_s1_pb, s1_pb_anc, pa_s1_d15),  g1_val, bc_s1_pb))
add_row(extract_row("Stage1_0_18", "PhaseB_dual35",         s1_pb_anc, rescore_ledger(bc_s1_pb, s1_pb_anc, pa_s1_d35),  g1_val, bc_s1_pb))
add_row(extract_row("Stage1_0_18", "PhaseB_donor_dual25",   s1_pb_don, rescore_ledger(bc_s1_pb, s1_pb_don, pa_s1_main), g1_val, bc_s1_pb))
add_row(extract_row("Stage1_0_18", "PhaseB_perm_offers",    s1_pb_eo,  rescore_ledger(bc_s1_pb, s1_pb_eo,  pa_s1_main), g1_val, bc_s1_pb))
rm(s1_pb_anc, s1_pb_don, s1_pb_eo, bc_s1_pb); invisible(gc())

# =============================================================================
# FULL BILL (0-25): Phase B (sg_par = TRUE, EE+1 tier + ECD target 1.51M)
# =============================================================================
cat("=== Full Bill (0-25): calibrating base (sg_par = TRUE, esi_ee1_tier = TRUE, ecd_cal_mode = target 1.51M) ===\n")
prm_s2_pb <- cm_params(preset = "s14", sg_par = TRUE, sg_par_cells = "cell_type", sg_par_p = "scenario",
                       esi_ee1_tier = TRUE, ecd_cal_mode = "target", ecd_target_dual_m = 1.51)
bc_s2_pb <- calibrate_baseline(readRDS(bf), prm_s2_pb, sched_cl, p_file = bf)
g2_val <- unname(bc_s2_pb$F$cal$dual$g[["all"]])
cat(sprintf("  Solved base ECD dual hassle shifter g_dual = %.1f $/dual child\n", g2_val))

s2_pb_anc <- score_policy(bc_s2_pb, list(
  label = "Full_PhaseB_main", sched_scen = sched_cl, elig_modifier = mod26,
  new_mcd_rule = "anchored_decay", mcd_oop_1925 = 0,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))
s2_pb_don <- score_policy(bc_s2_pb, list(
  label = "Full_PhaseB_donor", sched_scen = sched_cl, elig_modifier = mod26,
  new_mcd_rule = "donor_cell", mcd_oop_1925 = 0,
  offers = list(mode = "none"), premium_loop = "solve"
), include = c("state", "eval"))

add_row(extract_row("Full_0_25", "PhaseB_main_dual25",  s2_pb_anc, rescore_ledger(bc_s2_pb, s2_pb_anc, pa_s2_main), g2_val, bc_s2_pb))
add_row(extract_row("Full_0_25", "PhaseB_dual15",       s2_pb_anc, rescore_ledger(bc_s2_pb, s2_pb_anc, pa_s2_d15),  g2_val, bc_s2_pb))
add_row(extract_row("Full_0_25", "PhaseB_dual35",       s2_pb_anc, rescore_ledger(bc_s2_pb, s2_pb_anc, pa_s2_d35),  g2_val, bc_s2_pb))
add_row(extract_row("Full_0_25", "PhaseB_donor_dual25", s2_pb_don, rescore_ledger(bc_s2_pb, s2_pb_don, pa_s2_main), g2_val, bc_s2_pb))

# =============================================================================
# Combine with Old / Phase A benchmarks and write outputs
# =============================================================================
pb_dt <- data.table::rbindlist(rows, use.names = TRUE)
pa_csv <- file.path(root, "results/medikids_2026-11/phase_a/p5_medikids_phase_a_summary.csv")
if (file.exists(pa_csv)) {
  pa_dt <- data.table::fread(pa_csv)
  keep_pa <- pa_dt[arm %in% c("Old_base_cell", "Old_donor_cell", "Old_neutral", "PhaseA_main_dual25")]
  keep_pa[, g_dual_usd := NA_real_]
  res_dt <- data.table::rbindlist(list(keep_pa, pb_dt), use.names = TRUE, fill = TRUE)
  data.table::setorder(res_dt, -stage)
} else {
  res_dt <- pb_dt
}

out_csv <- file.path(root, "choice_model/output/p5_medikids_phase_b_summary.csv")
out_md  <- file.path(root, "choice_model/output/p5_medikids_phase_b_results.md")
data.table::fwrite(res_dt, out_csv)

fmt <- function(x, d = 1) ifelse(is.na(x), "--", sprintf(paste0("%.", d, "f"), x))
md <- c(
  "# MediKids (S. 5037) Phase B Comparison: Old vs. Phase A vs. Phase B",
  "",
  sprintf("Generated: %s | Elapsed: %.1f s | Base file: `%s`", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), proc.time()[["elapsed"]] - t00, basename(bf)),
  sprintf("Solved Phase B ECD dual hassle shifter: `g_dual = %.1f` $/dual child (Stage 1) / `%.1f` $/dual child (Full Bill) targeting 1.51M CPS-reported dual children.", g1_val, g2_val),
  sprintf("EE+1 ratios used (cm_params defaults since Wave 4, MEPS-IC 2025): contribution %.3f, premium %.3f of family.", cm_params("s14")$esi_ee1_contrib_ratio, cm_params("s14")$esi_ee1_prem_ratio),
  "Phase B settings: `esi_ee1_tier = TRUE` (MEPS-IC EE+1 tier), `ecd_cal_mode = \"target\"` (`1.51M` CPS dual target), plus Phase A (`anchored_decay`, `ledger_age_19_25_ratio = 0.5437`, `dual_cost_share = 0.25`, on-/off-budget ESI split, state CHIP).",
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
if ("dUN_19p_M" %in% names(res_dt)) {
  md <- c(md, "", "Age-band coverage changes (M persons, modeled, esi_priority; base = each arm's own calibrated baseline; 19+ = 19-64):", "",
          "| Stage | Arm | dUN 0-18 | dUN 19-25 | dUN 26-64 | dUN 19+ | dESI 19+ | dMCD 19+ | dMKT 19+ |", "|---|---|---:|---:|---:|---:|---:|---:|---:|")
  for (i in which(!is.na(res_dt$dUN_19p_M))) {
    r <- res_dt[i]
    md <- c(md, sprintf("| %s | %s | %s | %s | %s | %s | %s | %s | %s |", r$stage, r$arm, fmt(r$dUN_0_18_M, 2), fmt(r$dUN_19_25_M, 2), fmt(r$dUN_26_64_M, 2),
                        fmt(r$dUN_19p_M, 2), fmt(r$dESI_19p_M, 2), fmt(r$dMCD_19p_M, 2), fmt(r$dMKT_19p_M, 2)))
  }
}
writeLines(md, out_md)
cat(sprintf("DONE in %.1f s. Wrote:\n  %s\n  %s\n", proc.time()[["elapsed"]] - t00, out_csv, out_md))
