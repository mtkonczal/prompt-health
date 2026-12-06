# MediKids Stage 2 Route S: pre-registered BASE arms (addendum 1; release rule per addendum 2 option d: only on-plan nondependents whose parent is OBSERVED on EF*/EPO*/ECD* are released). Base calibrations only; no scenario. One R process, arms in sequence, each in tryCatch (a failed arm is
# reported, never tuned). Arms: A0d pooled cells, PAR oop 1; A1d cell_type, oop 1 (HEADLINE after the E3 fail); A2d cell_type, oop 0.5; A3d cell_type, oop 1.5. Old A0 (pre-addendum-2) numbers are quoted from p5_stage2_arms_2026-11-30.log.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_stage2_arms.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params())
t0 <- proc.time()[["elapsed"]]; F <- setup_families(p, cm_params(), sch$current_law_2026, plans); pp <- par_parent_prob(F, cm_params())
pa <- data.table(hiu_id = F$fam$hiu$hiu_id, alt = fm_alts[F$oa$idx])
s0 <- p[hiu_size == 1 & A_AGE <= 64]; pp_all <- data.table::copy(pp)[, obs_fam := TRUE]
rel_all <- par_release_flag(s0, pp_all); rel_d <- par_release_flag(s0, pp)
cat(sprintf("on-plan nondependents released under the OLD rule (parent in the choice set) %.3fM; under (d) (parent observed on a family alternative) %.3fM; the OTHER rows kept HELD CONSTANT: %.3fM (%d rows)\n",
            sum(s0$wgt[rel_all]) / 1e6, sum(s0$wgt[rel_d]) / 1e6, sum(s0$wgt[rel_all & !rel_d]) / 1e6, sum(rel_all & !rel_d)))
cat(sprintf("families setup %.1f min; P_parent for %d HIUs\n", (proc.time()[["elapsed"]] - t0) / 60, nrow(pp)))
# ---- reviewer item (1): OBSERVED E2/E3 from the SAME universe and the SAME function (par_nonfitted on a one-hot matrix PAR = obs == "NDC"); the design-population values
# 0.774/0.686 and 0.753/0.449 (8.767M) are printed only as a reference. The pre-registered thresholds 0.044 / 0.15 govern; half the in-universe gaps are reported beside them. ----
# ---- reviewer item (4): tally of the 8.054M on-plan nondependents (cov-label definition of the counts script) by where they sit, so 6.052 + 0.176 + parent-outside-set + rest = 8.054 ----
yy <- p[!is.na(A_AGE) & A_AGE >= 19 & A_AGE <= 25 & nondep_child %in% TRUE & !(cov_medicare_adj %in% 1) & !(cov_other_adj %in% 1) & cov_esi_adj %in% 1 & !(NOW_OWNGRP %in% 1)]
yy[, cls := data.table::fcase(hiu_size > 1, "in a multiperson HIU (not modeled in the singles pass)", pid %in% s0$pid[rel_d], "RELEASED (modeled, PAR)",
                              pid %in% s0$pid[rel_all & !rel_d], "held: parent observed on a non-family alternative (the 0.176M)", !(parent_hiu_id %in% pp$hiu_id), "held: parent HIU outside the family choice set",
                              default = "held: other (ESI + Medicaid, disability Medicaid)")]
tl <- yy[, .(persons_M = round(sum(wgt) / 1e6, 3), rows = .N), by = cls][order(-persons_M)]
cat("\non-plan nondependents (8.054M by the counts-script label) by where they sit:\n"); print(tl); cat(sprintf("TOTAL %.3fM\n", sum(tl$persons_M)))
arms <- list(A0d_pooled_oop1 = list(cells = "cell", oop = 1), A1d_celltype_oop1 = list(cells = "cell_type", oop = 1),
             A2d_celltype_oop0.5 = list(cells = "cell_type", oop = 0.5), A3d_celltype_oop1.5 = list(cells = "cell_type", oop = 1.5))
res <- list()
for (nm in names(arms)) {
  a <- arms[[nm]]; cat("\n==================== ARM", nm, "(cells", a$cells, ", sg_par_oop", a$oop, ") ====================\n"); t1 <- proc.time()[["elapsed"]]
  res[[nm]] <- tryCatch({
    prm <- cm_params(sg_par = TRUE, sg_par_cells = a$cells, sg_par_oop = a$oop)
    S <- setup_singles(p, prm, sch$current_law_2026, plans, pp)       # runs the three assertions before iterating; stops on non-convergence
    Pr <- cm_predict(S$d, cm_base_utility(S$d, prm, S$prem0, S$mom), S$A0, S$cal, prm)
    nf <- par_nonfitted(S$d, Pr, pa)
    Pobs <- matrix(as.numeric(S$d$obs == "NDC"), ncol = 1, dimnames = list(NULL, "PAR"))
    nfo <- par_nonfitted(S$d, Pobs, pa)                                    # in-universe OBSERVED, same function and same rows as the prediction
    gapAge <- nf$by_age[["19-21"]] - nf$by_age[["22-25"]]; gapPar <- nf$by_parent_type[["EF"]] - nf$by_parent_type[["EPO"]]
    oAge <- nfo$by_age[["19-21"]] - nfo$by_age[["22-25"]]; oPar <- nfo$by_parent_type[["EF"]] - nfo$by_parent_type[["EPO"]]
    mx <- sapply(cm_groups_of(S$d), function(g) max(abs(log(S$cal$targets[[g]]) - log(cm_group_pred(Pr, S$d, g, S$d$wgt, S$cal$cells[[g]], names(S$cal$delta[[g]]))))))
    cat("per-group max |log ratio|: ", paste(names(mx), formatC(mx, format = "e", digits = 1), collapse = ", "), "\n")
    cat(sprintf("converged in %d iterations (%.1f min); NDC cells: %d; NDC target total %.3fM; predicted PAR mass %.3fM\n", S$cal$iterations, (proc.time()[["elapsed"]] - t1) / 60,
                length(S$cal$delta$NDC), sum(S$cal$targets$NDC) / 1e6, sum(S$d$wgt * Pr[, "PAR"]) / 1e6))
    cat("delta_NDC by cell (dollar-equivalent units):\n"); print(round(S$cal$delta$NDC, 1))
    cat(sprintf("shifters (UNWEIGHTED means over cells): delta_NDC %.1f, delta_ESI %.1f, delta_MCD %.1f\n", mean(S$cal$delta$NDC), mean(S$cal$delta$ESI), mean(S$cal$delta$MCD)))
    cat(sprintf("in the model universe (%.3fM nondependents, parent observed on EF*/EPO*/ECD*): PREDICTED by age 19-21 %.3f, 22-25 %.3f; by parent type EF %.3f, EPO %.3f\n", nf$n_persons_M,
                nf$by_age[["19-21"]], nf$by_age[["22-25"]], nf$by_parent_type[["EF"]], nf$by_parent_type[["EPO"]]))
    cat(sprintf("in the model universe: OBSERVED (same function, one-hot obs == NDC) by age 19-21 %.3f, 22-25 %.3f (gap %.3f); by parent type EF %.3f, EPO %.3f (gap %.3f). Design-population reference (8.767M): 0.774/0.686 (0.088), 0.753/0.449 (0.304)\n",
                nfo$by_age[["19-21"]], nfo$by_age[["22-25"]], oAge, nfo$by_parent_type[["EF"]], nfo$by_parent_type[["EPO"]], oPar))
    note <- if (a$cells == "cell_type") "  [E3 is PARTLY FITTED under cell_type: the NDC target is by cell x parent type, so the EF/EPO gap is an in-sample fit, not a non-fitted check]" else ""
    cat(sprintf("CHECK E2 age gap (pred 19-21 minus 22-25 = %.3f, margin %+.3f vs the pre-registered 0.044; in-universe observed gap %.3f, half %.3f): %s [verdict against HALF the in-universe gap: %s]\n",
                gapAge, gapAge - 0.044, oAge, oAge / 2, if (gapAge >= 0.044) "PASS" else "FAIL", if (gapAge >= oAge / 2) "PASS" else "FAIL"))
    if (a$cells == "cell_type") cat(sprintf("E3 parent-type gap (pred EF minus EPO = %.3f, margin %+.3f vs 0.15; in-universe observed gap %.3f): IN-SAMPLE (not a check): the target is by cell x parent type\n", gapPar, gapPar - 0.15, oPar))
    else cat(sprintf("CHECK E3 parent-type gap (pred EF minus EPO = %.3f, margin %+.3f vs the pre-registered 0.15; in-universe observed gap %.3f, half %.3f): %s [verdict against HALF the in-universe gap: %s]\n",
                gapPar, gapPar - 0.15, oPar, oPar / 2, if (gapPar >= 0.15) "PASS" else "FAIL", if (gapPar >= oPar / 2) "PASS" else "FAIL"))
    if (a$cells == "cell" && (gapPar >= 0.15) != (gapPar >= oPar / 2)) cat("*** STOP: the A0d E3 verdict would FLIP against half the in-universe gap: PRE-REGISTRATION DEFECT (the thresholds were set from the 8.767M design population). Reported; the lead decides. ***\n")
    cat("base enrollment (PAR on its own line):\n"); print(cm_enrollment(S$d, Pr))
    list(ok = TRUE, oAge = oAge, oPar = oPar, delta_NDC = S$cal$delta$NDC, delta_ESI = S$cal$delta$ESI, delta_MCD = S$cal$delta$MCD, iterations = S$cal$iterations, gapAge = gapAge, gapPar = gapPar,
         by_age = nf$by_age, by_type = nf$by_parent_type, par_mass_M = sum(S$d$wgt * Pr[, "PAR"]) / 1e6, enroll = cm_enrollment(S$d, Pr))
  }, error = function(e) { cat("== ARM ", nm, " DID NOT CONVERGE / FAILED (reported, not tuned): ", conditionMessage(e), "\n", sep = ""); list(ok = FALSE, msg = conditionMessage(e)) })
}
cat("\n==================== MOVEMENT vs A1 (headline cells, oop 1) ====================\n")
a1 <- res$A1d_celltype_oop1
for (nm in c("A2d_celltype_oop0.5", "A3d_celltype_oop1.5")) { r <- res[[nm]]; if (!isTRUE(r$ok) || !isTRUE(a1$ok)) { cat(nm, ": not evaluable\n"); next }
  d <- r$delta_NDC - a1$delta_NDC[names(r$delta_NDC)]
  cat(sprintf("%s: delta_NDC change by cell (UNWEIGHTED mean over cells; the cell sets are the same seven): mean %.1f, max abs %.1f (A1 unweighted mean level %.1f); delta_ESI mean change %.1f; delta_MCD mean change %.1f; E2 gap %.3f -> %.3f; E3 gap %.3f -> %.3f; PAR mass %.3fM -> %.3fM\n",
              nm, mean(d), max(abs(d)), mean(a1$delta_NDC), mean(r$delta_ESI) - mean(a1$delta_ESI), mean(r$delta_MCD) - mean(a1$delta_MCD), a1$gapAge, r$gapAge, a1$gapPar, r$gapPar, a1$par_mass_M, r$par_mass_M)) }
cat("\n==================== A0 SIDE BY SIDE (old rule vs (d)) ====================\n")
r0 <- res$A0d_pooled_oop1
cat("OLD A0 (log 2026-11-30, parent-in-set release): NDC target 6.228M, 111 iterations, delta_NDC lt100 1756 / 100-138 2054 / 138-250 3547 / 250-400 3944 / gt400 5283, by age 0.770 / 0.720 (gap 0.050, E2 PASS), by parent type EF 0.757 / EPO 0.614 (gap 0.143, E3 FAIL)\n")
if (isTRUE(r0$ok)) cat(sprintf("A0d: NDC iterations %d, delta_NDC %s, by age %.3f / %.3f (gap %.3f, E2 %s), by parent type EF %.3f / EPO %.3f (gap %.3f, E3 %s), PAR mass %.3fM\n", r0$iterations,
    paste(round(r0$delta_NDC, 0), collapse = " / "), r0$by_age[["19-21"]], r0$by_age[["22-25"]], r0$gapAge, if (r0$gapAge >= 0.044) "PASS" else "FAIL", r0$by_type[["EF"]], r0$by_type[["EPO"]], r0$gapPar, if (r0$gapPar >= 0.15) "PASS" else "FAIL", r0$par_mass_M)) else cat("A0d not evaluable\n")
saveRDS(res, sprintf("choice_model/output/p5_stage2_arms_d_%s.rds", format(Sys.Date())))
cat("DONE\n")
