# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# step2c_tau_size.R   (Step 2c: size of the family tier-constant normalization; pre-registration
# docs/research/preregistrations/step2c_family_tau_size_prereg.md, commit 30d916c; D71; consensus item 4).
# Specs (cm_params overrides on top of each run's own settings; switches in R/00_params.R, tested by tests/test_tau_norm.R):
#   S       default (tau_norm "S", fam_tau_scale "hiu")            -- must reproduce the saved results (stops otherwise)
#   B       tau_norm = "B"
#   sum0    tau_norm = "sum0"
#   member  fam_tau_scale = "member" (tau_norm "S")
#   memberB fam_tau_scale = "member", tau_norm = "B"  -- validation arm: must agree with member within 1e-4 relative
#           (or 1e-4M people / $0.01B, whichever is larger), on E1 (prereg section 3)
# Runs per spec:
#   E1   ePTC permanent (enhanced schedule, offers "perm"), base v4 + s14            (S reproduces Step 2 row A1_v4_s14)
#   E3   ePTC permanent, base v5_notrim + p4                                         (S reproduces Step 2 row A3_v5notrim_p4)
#   MK   MediKids Stage 1 (0-18), Phase B Wave 4 headline PhaseB_main_dual25 as in run_medikids_phase_b.R: v4, s14 with
#        esi_ee1_tier = TRUE, ecd_cal_mode = "target", ecd_target_dual_m = 1.51 (g_dual re-solved per spec in calibration);
#        p5_medikids(age_lt = 19, ...), anchored_decay, mk_family_alt, lambda 0.1, offers none, premium loop solve; ledger
#        rescored with the Phase A main overrides (dual cost share 0.25, ESI budget split, state CHIP).
#        S reproduces the Stage1_0_18 PhaseB_main_dual25 row of results/medikids_2026-11/phase_b_wave4/p5_medikids_phase_b_summary.csv.
#   memberB runs E1 only.
# Helpers evaluated from source (those scripts run on source and are not rerun): extract_row(), band_deltas(), age_bands, mod19,
# pa_s1_main from run_medikids_phase_b.R; fpl400_decomp(), cov_all_esi() from run_step2b_oep_trim_decomp.R. rescore_ledger() is
# that runner's function with the two tau fields carried into the rebuilt parameters (it rebuilds cm_params from s14).
# Checks (stop on failure): reproduction under S (1e-6); every calibration target matched (max |log(pred / target)| <= 1e-5
# over singles groups x cells, family types x cells, tier shares, and the MK dual target); singles base probabilities
# invariant across specs (max |dP| <= 1e-6 against S on the same base). R0 and tau logged per calibration.
# Before the validation is read: alternatives with tcN$MKT > 0 or tcN$OFF > 0 and no fm_tier are listed (step2c_untiered_alts.csv).
# Outputs: results/step2c_family_tau_2026-12/step2c_{scorecard,basefit,deltas_vs_S,validation,untiered_alts,checks}.csv
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/step2c_tau_size.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
el <- function() proc.time()[["elapsed"]] - t00
say <- function(...) cat(sprintf("[%6.0fs] ", el()), sprintf(...), "\n", sep = "")

# ---- helpers evaluated from the source of other runners ----
pick <- function(file, names) {
  for (e in parse(file.path(root, file))) if (is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) && as.character(e[[2]]) %in% names) eval(e, globalenv())
  miss <- names[!vapply(names, exists, logical(1))]; if (length(miss)) stop("helpers not found in ", file, ": ", paste(miss, collapse = ", "), call. = FALSE)
}
pick("choice_model/analysis/run_step2b_oep_trim_decomp.R", c("fpl400_decomp", "cov_all_esi"))
pick("choice_model/analysis/run_medikids_phase_b.R", c("age_bands", "band_deltas", "extract_row", "pa_s1_main", "mod19"))
rescore_ledger <- function(bc, res, ledger_ov = list()) {   # run_medikids_phase_b.R's function, plus tau_norm / fam_tau_scale carried over
  bc2 <- bc
  base_ov <- list(
    sg_par = bc$prm$sg_par, sg_par_cells = bc$prm$sg_par_cells, sg_par_p = bc$prm$sg_par_p,
    esi_ee1_tier = bc$prm$esi_ee1_tier, esi_ee1_contrib_ratio = bc$prm$esi_ee1_contrib_ratio,
    esi_ee1_prem_ratio = bc$prm$esi_ee1_prem_ratio,
    ecd_cal_mode = bc$prm$ecd_cal_mode, ecd_target_dual_m = bc$prm$ecd_target_dual_m, ecd_penalty = bc$prm$ecd_penalty,
    tau_norm = bc$prm$tau_norm, fam_tau_scale = bc$prm$fam_tau_scale
  )
  bc2$prm <- do.call(cm_params, c(list(preset = "s14"), modifyList(base_ov, ledger_ov)))
  ledger_compute(bc2, res$state, res$eval, res$premiums$factors_scen, dv = if (!is.null(res$offers)) res$offers$drop_vectors else NULL,
                 sched_scen = sched_cl, ptc_full_scen = list(B = res$ptc$full$scen_B))
}

scheds <- applicable_pct_schedules(); sched_cl <- scheds$current_law_2026; sched_enh <- scheds$enhanced
res_dir <- file.path(root, "results/step2c_family_tau_2026-12"); dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
bfile <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
bf_v4 <- cm_base_file(root); stopifnot(identical(normalizePath(bf_v4), normalizePath(bfile("v4"))))
step2 <- data.table::fread(file.path(root, "results/step2_v5_p4_2026-12/step2_d34_scorecard.csv"))
mk_ref <- data.table::fread(file.path(root, "results/medikids_2026-11/phase_b_wave4/p5_medikids_phase_b_summary.csv"))[stage == "Stage1_0_18" & arm == "PhaseB_main_dual25"]
stopifnot(nrow(mk_ref) == 1L)
perm_cols <- c("modeled_pop_m", "R0", "csr_load_base", "base_mkt_m", "base_mkt_lt150_pct", "base_mkt_150_400_pct", "base_mkt_gt400_pct",
               "dUN_perm_m", "dESI_perm_m", "dMKT_perm_m", "dOFF_perm_m", "dMCD_perm_m", "dphi_perm_pct", "offers_lost_perm_m",
               "dMKT_lt400_m", "dMKT_ge400_m", "share_ge400_pct", "dPTC_B", "dPTC_lt400_B", "dPTC_ge400_B", "avg_ptc_ge400_entrant",
               "esi_rev_gain_B", "esi_on_budget_gain_B", "esi_off_budget_gain_B", "net_federal_B")
TOL_REPRO <- 1e-6; TOL_FIT <- 1e-5; TOL_SP <- 1e-6

SPECS <- list(S = list(), B = list(tau_norm = "B"), sum0 = list(tau_norm = "sum0"), member = list(fam_tau_scale = "member"),
              memberB = list(fam_tau_scale = "member", tau_norm = "B"))
RUNS_OF <- list(S = c("E1", "MK", "E3"), B = c("E1", "MK", "E3"), sum0 = c("E1", "MK", "E3"), member = c("E1", "MK", "E3"), memberB = "E1")
MK_PRM <- list(esi_ee1_tier = TRUE, ecd_cal_mode = "target", ecd_target_dual_m = 1.51)

score_rows <- list(); fit_rows <- list(); checks <- list(); sP_S <- list(); untiered <- NULL
flush_out <- function() {
  data.table::fwrite(data.table::rbindlist(score_rows, fill = TRUE), file.path(res_dir, "step2c_scorecard.csv"))
  data.table::fwrite(data.table::rbindlist(fit_rows, fill = TRUE), file.path(res_dir, "step2c_basefit.csv"))
  data.table::fwrite(data.table::rbindlist(checks, fill = TRUE), file.path(res_dir, "step2c_checks.csv"))
}
chk <- function(spec, run, what, value, pass) {
  checks[[length(checks) + 1L]] <<- data.table::data.table(spec = spec, run = run, check = what, value = value, pass = pass)
  say("%s %s %s: %s (%s)", spec, run, what, format(value, digits = 4), if (pass) "PASS" else "FAIL")
  if (!pass) { flush_out(); stop("CHECK FAILED: ", spec, " ", run, " ", what, call. = FALSE) }
}

# ---- base fit of one calibration (and checks) ----
base_fit <- function(bc, spec, base_id) {
  S <- bc$S; F <- bc$F; be <- bc$base_eval; d <- S$d; grp <- cm_group_of(d)
  lr <- c()
  for (g in names(S$cal$targets)) {
    cols <- names(grp)[!is.na(grp) & grp == g]
    pred <- c(tapply(d$wgt * rowSums(be$sP[, cols, drop = FALSE]), factor(S$cal$cells[[g]], levels = names(S$cal$targets[[g]])), sum))
    tg <- S$cal$targets[[g]]; k <- tg > 0; lr[paste0("s_", g)] <- max(abs(log(pred[k] / tg[k])))
  }
  for (t in names(F$cal$targets)) {
    pred <- c(tapply(rowSums(be$fP * F$tc$W[[t]]), factor(F$cal$cells[[t]], levels = names(F$cal$targets[[t]])), sum))
    tg <- F$cal$targets[[t]]; k <- tg > 0; lr[paste0("f_", t)] <- max(abs(log(pred[k] / tg[k])))
  }
  m3 <- c("mB", "mS", "mG"); ts_s <- colSums(d$wgt * be$sP[, m3]); ts_s <- ts_s / sum(ts_s)
  ts_f <- colSums(be$fP[, m3] * F$tc$W$MKT[, m3]); ts_f <- ts_f / sum(ts_f); tgt <- bc$prm$tier_share_target
  dual_m <- NA_real_; dual_lr <- NA_real_; g_dual <- NA_real_
  if (!is.null(F$cal$dual)) {
    dual_m <- sum(rowSums(be$fP * fm_dual_weights(F$fam))) / 1e6; g_dual <- unname(F$cal$dual$g[["all"]])
    if (!is.null(F$cal$dual$targets)) dual_lr <- abs(log(dual_m * 1e6 / sum(F$cal$dual$targets)))
  }
  out <- data.table::data.table(spec = spec, base = base_id, R0 = bc$R0, csr_load_base = if (is.null(bc$b0)) NA_real_ else bc$b0$L,
    s_tau_B = S$cal$tau[["B"]], s_tau_S = S$cal$tau[["S"]], s_tau_G = S$cal$tau[["G"]], f_tau_B = F$cal$tau[["B"]], f_tau_S = F$cal$tau[["S"]], f_tau_G = F$cal$tau[["G"]],
    s_iter = S$cal$iterations, f_iter = F$cal$iterations, max_abs_logratio_singles = max(lr[startsWith(names(lr), "s_")]),
    max_abs_logratio_families = max(lr[startsWith(names(lr), "f_")]),
    max_abs_tier_logratio_singles = max(abs(log(ts_s / tgt[m3]))), max_abs_tier_logratio_families = max(abs(log(ts_f / tgt[m3]))),
    dual_pred_m = dual_m, dual_abs_logratio = dual_lr, g_dual_usd = g_dual, fam_tau_scale = fm_tau_scale_of(F$cal), tau_norm = bc$prm$tau_norm)
  fitmax <- max(out$max_abs_logratio_singles, out$max_abs_logratio_families, out$max_abs_tier_logratio_singles, out$max_abs_tier_logratio_families, out$dual_abs_logratio, na.rm = TRUE)
  chk(spec, base_id, "base fit: max |log(pred / target)|", fitmax, is.finite(fitmax) && fitmax <= TOL_FIT)
  # singles base probabilities against S on the same base
  if (spec == "S") sP_S[[base_id]] <<- be$sP else {
    dP <- max(abs(be$sP - sP_S[[base_id]])); chk(spec, base_id, "singles base P vs S: max |dP|", dP, is.finite(dP) && dP <= TOL_SP)
  }
  # untiered alternatives carrying nongroup members (listed once, before the validation is read)
  if (is.null(untiered)) {
    un <- setdiff(fm_alts, names(fm_tier)[!is.na(fm_tier)])
    untiered <<- data.table::rbindlist(lapply(un, function(a) data.table::data.table(alt = a,
      hius_with_MKT_members = sum(F$tc$N$MKT[, a] > 0), mkt_member_weight_m = sum(F$tc$W$MKT[, a]) / 1e6,
      hius_with_OFF_members = sum(F$tc$N$OFF[, a] > 0), off_member_weight_m = sum(F$tc$W$OFF[, a]) / 1e6)))[hius_with_MKT_members > 0 | hius_with_OFF_members > 0]
    data.table::fwrite(untiered, file.path(res_dir, "step2c_untiered_alts.csv"))
    say("untiered family alternatives with MKT or OFF members: %s", if (nrow(untiered)) paste(untiered$alt, collapse = ", ") else "none")
  }
  fit_rows[[paste(spec, base_id)]] <<- out
  invisible(out)
}

# ---- ePTC permanent run ----
eptc_run <- function(bc, spec, run) {
  res <- score_policy(bc, list(label = paste(spec, run), sched_scen = sched_enh, offers = list(mode = "perm")), include = c("state", "eval"))
  cp <- cov_all_esi(res); dec <- fpl400_decomp(bc, res, sched_enh); last <- res$offers$passes[.N]
  sc <- data.table::data.table(spec = spec, run = run,
    modeled_pop_m = (sum(bc$S$d$wgt) + sum(bc$F$fam$mem$wgt)) / 1e6, R0 = bc$R0, csr_load_base = bc$b0$L,
    base_mkt_m = dec$base_mkt_m, base_mkt_lt150_pct = dec$base_mkt_lt150_pct, base_mkt_150_400_pct = dec$base_mkt_150_400_pct, base_mkt_gt400_pct = dec$base_mkt_gt400_pct,
    dUN_perm_m = cp[["UN"]], dESI_perm_m = cp[["ESI"]], dMKT_perm_m = cp[["MKT"]], dOFF_perm_m = cp[["OFF"]], dMCD_perm_m = cp[["MCD"]],
    dphi_perm_pct = res$premiums$bench_pct, offers_lost_perm_m = res$offers$offers_lost_m, mean_dW = last$mean_dW,
    dMKT_lt400_m = dec$dMKT_lt400_m, dMKT_ge400_m = dec$dMKT_ge400_m, share_ge400_pct = dec$share_ge400_pct,
    dPTC_B = dec$dPTC_B, dPTC_lt400_B = dec$dPTC_lt400_B, dPTC_ge400_B = dec$dPTC_ge400_B, avg_ptc_ge400_entrant = dec$avg_ptc_ge400_entrant,
    esi_rev_gain_B = res$ledger$esi$revenue_gain_B,
    esi_on_budget_gain_B = if (is.null(res$ledger$esi$on_budget_gain_B)) NA_real_ else res$ledger$esi$on_budget_gain_B,
    esi_off_budget_gain_B = if (is.null(res$ledger$esi$off_budget_gain_B)) NA_real_ else res$ledger$esi$off_budget_gain_B,
    net_federal_B = res$ledger$net_change_B)
  if (spec == "S") {
    ref <- step2[arm == c(E1 = "A1_v4_s14", E3 = "A3_v5notrim_p4")[[run]]]
    dif <- vapply(perm_cols, function(v) { x <- sc[[v]]; y <- ref[[v]]; if (is.na(x) && is.na(y)) 0 else abs(x - y) }, numeric(1))
    chk(spec, run, paste0("repro vs Step 2 max |diff| (", names(dif)[which.max(dif)], ")"), max(dif), is.finite(max(dif)) && max(dif) <= TOL_REPRO)
  }
  rm(res); invisible(gc()); sc
}

# ---- MediKids Stage 1, PhaseB_main_dual25 ----
mk_run <- function(bc, spec) {
  res <- score_policy(bc, list(label = paste(spec, "MK"), sched_scen = sched_cl, elig_modifier = mod19,
    new_mcd_rule = "anchored_decay", mk_family_alt = TRUE, mk_lambda = 0.1, offers = list(mode = "none"), premium_loop = "solve"), include = c("state", "eval"))
  g1 <- unname(bc$F$cal$dual$g[["all"]])
  row <- extract_row("Stage1_0_18", "PhaseB_main_dual25", res, rescore_ledger(bc, res, pa_s1_main), g1, bc)
  if (spec == "S") {
    cols <- intersect(names(mk_ref), names(row)); cols <- cols[vapply(cols, function(v) is.numeric(row[[v]]), logical(1))]
    dif <- vapply(cols, function(v) { x <- row[[v]]; y <- mk_ref[[v]]; if (is.na(x) && is.na(y)) 0 else abs(x - y) }, numeric(1))
    chk(spec, "MK", sprintf("repro vs Phase B Wave 4 row max |diff| over %d cols (%s)", length(cols), names(dif)[which.max(dif)]), max(dif), length(cols) >= 30 && is.finite(max(dif)) && max(dif) <= TOL_REPRO)
  }
  row[, `:=`(spec = spec, run = "MK", R0 = bc$R0)]
  rm(res); invisible(gc()); row
}

for (sp in names(SPECS)) {
  ov <- SPECS[[sp]]; runs <- RUNS_OF[[sp]]; say("==== spec %s (%s) ====", sp, if (length(ov)) paste(names(ov), unlist(ov), sep = "=", collapse = ", ") else "default")
  if ("E1" %in% runs) {
    t1 <- el(); bc <- calibrate_baseline(readRDS(bf_v4), do.call(cm_params, c(list(preset = "s14"), ov)), sched_cl)
    base_fit(bc, sp, "v4_s14"); score_rows[[paste(sp, "E1")]] <- eptc_run(bc, sp, "E1"); say("%s E1 done [%.0fs]", sp, el() - t1); flush_out(); rm(bc); invisible(gc())
  }
  if ("MK" %in% runs) {
    t1 <- el(); bc <- calibrate_baseline(readRDS(bf_v4), do.call(cm_params, c(list(preset = "s14"), MK_PRM, ov)), sched_cl, p_file = bf_v4)
    base_fit(bc, sp, "v4_s14_phaseB"); score_rows[[paste(sp, "MK")]] <- mk_run(bc, sp); say("%s MK done [%.0fs]", sp, el() - t1); flush_out(); rm(bc); invisible(gc())
  }
  if ("E3" %in% runs) {
    t1 <- el(); bc <- calibrate_baseline(readRDS(bfile("v5_notrim")), do.call(cm_params, c(list(preset = "p4s14"), ov)), sched_cl)
    base_fit(bc, sp, "v5notrim_p4"); score_rows[[paste(sp, "E3")]] <- eptc_run(bc, sp, "E3"); say("%s E3 done [%.0fs]", sp, el() - t1); flush_out(); rm(bc); invisible(gc())
  }
}

# ---- deltas vs S, materiality (0.1M people or $1B, per output), validation (member vs memberB on E1) ----
sc <- data.table::rbindlist(score_rows, fill = TRUE)
num <- names(sc)[vapply(sc, is.numeric, logical(1))]
lng <- data.table::melt(sc, id.vars = c("spec", "run"), measure.vars = num, variable.name = "stat", variable.factor = FALSE)[!is.na(value)]
unit_of <- function(stat) data.table::fcase(grepl("_m$|_M$", stat), "persons_m", grepl("_B$", stat), "usd_B", default = "other")
dl <- merge(lng[spec != "S"], lng[spec == "S", .(run, stat, value_S = value)], by = c("run", "stat"))[, delta := value - value_S]
dl[, unit := unit_of(stat)][, material := (unit == "persons_m" & abs(delta) > 0.1) | (unit == "usd_B" & abs(delta) > 1)]
data.table::setorder(dl, spec, run, stat)
data.table::fwrite(dl, file.path(res_dir, "step2c_deltas_vs_S.csv"))
v <- merge(lng[spec == "member"], lng[spec == "memberB"], by = c("run", "stat"), suffixes = c("_member", "_memberB"))
v[, unit := unit_of(stat)]
v[, `:=`(abs_diff = abs(value_member - value_memberB), rel_diff = abs(value_member - value_memberB) / pmax(abs(value_member), 1e-300))]
v[, tol := pmax(1e-4 * abs(value_member), data.table::fcase(unit == "persons_m", 1e-4, unit == "usd_B", 0.01, default = 0))]
v[, pass := abs_diff <= tol]
data.table::fwrite(v, file.path(res_dir, "step2c_validation.csv"))
fit <- data.table::rbindlist(fit_rows, fill = TRUE)
say("VALIDATION member vs memberB (E1): %d of %d outputs within tolerance; worst %s (abs %.3g, tol %.3g). Untiered alternatives with nongroup members: %s",
    sum(v$pass), nrow(v), v$stat[which.max(v$abs_diff / pmax(v$tol, 1e-300))], max(v$abs_diff), v$tol[which.max(v$abs_diff / pmax(v$tol, 1e-300))],
    if (nrow(untiered)) paste(untiered$alt, collapse = ", ") else "none")
checks[[length(checks) + 1L]] <- data.table::data.table(spec = "member_vs_memberB", run = "E1", check = "validation: outputs within tolerance", value = sum(v$pass) / nrow(v), pass = all(v$pass))
flush_out()
key <- c("offers_lost_perm_m", "dESI_perm_m", "dUN_perm_m", "dPTC_B", "net_federal_B", "fed_mcd_B", "dESI_M", "dUN_M", "dUN_19p_M", "net_fed_B")
print(fit[, .(spec, base, R0, s_tau_B, s_tau_G, f_tau_B, f_tau_G, g_dual_usd, max_abs_logratio_singles, max_abs_logratio_families)])
print(dl[stat %in% key, .(spec, run, stat, value_S = round(value_S, 3), delta = round(delta, 3), material)])
say("DONE step2c tau size")
