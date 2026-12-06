# =============================================================================
# p4_t3d_arms.R   (Phase 4 T3d; design choice_model/output/p4_t3d_design.md, "v3 pre-registration")
# Five base-calibration arms, subgroup tables within S_C, g sizes, the pre-registered criteria for A and B, and the segment FIT CHECK (not a test).
#   arm0  OFF
#   arm1  g_dual only            fam_ecd_shifter TRUE, epo "none",      dtype "esi"
#   arm2  segment (FIT CHECK)    fam_ecd_shifter TRUE, epo "segment",   dtype "esi"   (fits S_M, so P(ECD1) there falls mechanically: NOT evidence)
#   arm3  covariate (option A)   fam_ecd_shifter TRUE, epo "covariate", dtype "esi"
#   arm4  structural (option B)  fam_ecd_shifter TRUE, epo "none",      dtype "mcd"   (as specified; did not converge in the first attempt: kept in the table as such)
#   arm5  structural B'          as arm4 plus fam_ecd_newton "consistent" (addendum 2: the Newton step counts a D child as MCD, matching the shifter; same damping)
# Run from the repository root, one R process, about 8 minutes:  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t3d_arms.R
# Writes choice_model/output/p4_t3d_arms_<date>.rds (never overwrites an undated name). The scenario (SOFT) checks are separate: see the v3 section.
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params())
arms <- list(arm0_off = list(), arm1_gdual = list(fam_ecd_shifter = TRUE),
             arm2_segment_FITCHECK = list(fam_ecd_shifter = TRUE, fam_ecd_epo = "segment"),
             arm3_covariate_A = list(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate"),
             arm4_structural_B = list(fam_ecd_shifter = TRUE, fam_ecd_dtype = "mcd"),
             arm5_structural_Bprime = list(fam_ecd_shifter = TRUE, fam_ecd_dtype = "mcd", fam_ecd_newton = "consistent"))
stamp <- format(Sys.Date())
# each arm is wrapped in tryCatch and saved on its own (addendum 2): one failure (e.g. non-convergence) cannot kill the others; a failed arm is reported, never tuned
res <- lapply(names(arms), function(nm) {
  t0 <- proc.time()[["elapsed"]]
  r <- tryCatch({
    prm <- do.call(cm_params, arms[[nm]]); F <- setup_families(p, prm, sch$current_law_2026, plans)
    Pr <- F$probs(fm_base_utility(F$fam, prm, F$prem0, F$mom) + F$cal$shift, F$A0)
    d <- F$cal$dual; cat(sprintf("%-24s %.1f min; g_dual %s; g_epo %s; observed-on-ECD HIUs %d; iterations %d\n", nm, (proc.time()[["elapsed"]] - t0) / 60,
        if (is.null(d)) "-" else sprintf("%.3f", d$g), if (is.null(d$epo)) "-" else sprintf("%.3f", d$epo$g), sum(fm_alts[F$oa$idx] %in% c("ECD1", "ECD2")), F$cal$iterations))
    list(sub = fm_ecd_subgroups(F$fam, F$oa$idx, Pr), by_obs = fm_ecd_report(F$fam$hiu, F$oa$idx, Pr), g = d$g, g_epo = d$epo$g, obs_table = table(fm_alts[F$oa$idx]), iterations = F$cal$iterations,
         ecd1_pe = sum(F$fam$hiu$W * Pr[, "ECD1"]) / 1e6, D_persons = sum(Pr * fm_dual_weights(F$fam)) / 1e6,
         D_target = if (is.null(d)) NA_real_ else sum(d$targets) / 1e6, D_obs_alt = { Wd <- fm_dual_weights(F$fam); sum(Wd[cbind(seq_len(nrow(Wd)), F$oa$idx)]) / 1e6 })
  }, error = function(e) { cat(sprintf("%-24s %.1f min; FAILED: %s\n", nm, (proc.time()[["elapsed"]] - t0) / 60, conditionMessage(e))); list(failed = conditionMessage(e)) })
  saveRDS(r, sprintf("choice_model/output/p4_t3d_arm_%s_%s.rds", nm, stamp)); r
}); names(res) <- names(arms)
okarm <- function(a) is.null(res[[a]]$failed)
for (nm in names(res)) {
  if (!okarm(nm)) { cat(sprintf("\n== %s: DID NOT CONVERGE / FAILED (reported, not tuned): %s\n", nm, res[[nm]]$failed)); next }
  cat(sprintf("\n== %s: subgroups within S_C\n", nm)); print(format(res[[nm]]$sub, digits = 3)); cat("predicted mass by OBSERVED alternative:\n"); print(round(res[[nm]]$by_obs, 3)) }
g <- function(a, grp) res[[a]]$sub[res[[a]]$sub$group == grp, ]
ratio <- function(a) g(a, "mcd_only")$pred_ECD1 / g(a, "dual_obs")$pred_ECD1
if (okarm("arm0_off") && okarm("arm2_segment_FITCHECK"))
  cat(sprintf("\nFIT CHECK (not a test; S_M is conditioned on the observed outcome): P(ECD1 | mcd_only) OFF %.3f -> segment arm %.3f\n", g("arm0_off", "mcd_only")$pred_ECD1, g("arm2_segment_FITCHECK", "mcd_only")$pred_ECD1))
if (okarm("arm0_off") && okarm("arm3_covariate_A")) {
  okA1 <- ratio("arm3_covariate_A") < ratio("arm0_off")
  cat(sprintf("CRITERION A.1 (addendum): ratio P(ECD1|mcd_only)/P(ECD1|dual_obs) arm 3 %.3f < arm 0 %.3f -> %s\n", ratio("arm3_covariate_A"), ratio("arm0_off"), if (okA1) "PASS" else "FAIL"))
  cat(sprintf("CRITERION A.2: gap |pred-obs| EPO smaller than OFF in each subgroup -> %s\n",
              if (g("arm3_covariate_A", "mcd_only")$gap_EPO < g("arm0_off", "mcd_only")$gap_EPO && g("arm3_covariate_A", "dual_obs")$gap_EPO < g("arm0_off", "dual_obs")$gap_EPO) "PASS" else "FAIL"))
} else cat("CRITERIA A.1 / A.2: NOT EVALUABLE (arm 0 or arm 3 failed)\n")
crit_B <- function(a, label) {
  if (!okarm(a) || !okarm("arm0_off")) { cat(sprintf("CRITERIA B.1 / B.2 (%s): NOT EVALUABLE: %s\n", label, if (!okarm(a)) paste("arm did not converge:", res[[a]]$failed) else "arm 0 failed")); return(invisible(FALSE)) }
  okB1 <- g(a, "mcd_only")$pred_ECD1 <= 0.8 * g("arm0_off", "mcd_only")$pred_ECD1
  cat(sprintf("CRITERION B.1 (%s): P(ECD1|mcd_only) OFF %.3f -> structural %.3f (need <= 0.8 x OFF) -> %s\n", label, g("arm0_off", "mcd_only")$pred_ECD1, g(a, "mcd_only")$pred_ECD1, if (okB1) "PASS" else "FAIL"))
  okB2 <- g(a, "dual_obs")$pred_ECD1 >= g("arm0_off", "dual_obs")$pred_ECD1 || ratio(a) <= 0.8 * ratio("arm0_off")
  cat(sprintf("CRITERION B.2 (%s, reallocation): P(ECD1|dual_obs) %.3f >= arm 0 %.3f, OR ratio %.3f <= 0.8 x arm 0 %.3f -> %s\n", label, g(a, "dual_obs")$pred_ECD1, g("arm0_off", "dual_obs")$pred_ECD1,
              ratio(a), 0.8 * ratio("arm0_off"), if (okB2) "PASS" else "FAIL"))
  cat(sprintf("%s passes only if B.1 AND B.2: %s\n", label, if (okB1 && okB2) "PASS" else "FAIL (T3d does NOT close D37a through it)")); invisible(okB1 && okB2)
}
crit_B("arm4_structural_B", "arm 4, B as specified"); crit_B("arm5_structural_Bprime", "arm 5, B' consistent Newton step")
cat("\naggregate D persons (M) per converged arm: target (fitted), predicted, D under the observed alternatives; sign of g_dual is printed above (unknown in advance)\n")
print(round(do.call(rbind, lapply(res[sapply(names(res), okarm)], function(r) c(D_target = r$D_target, D_predicted = r$D_persons, D_obs_alt = r$D_obs_alt))), 3))
f <- sprintf("choice_model/output/p4_t3d_arms_%s.rds", stamp); saveRDS(res, f); cat("saved", f, "\n")
