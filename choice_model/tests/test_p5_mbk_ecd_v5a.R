# =============================================================================
# DRAFT gate test (parse-checked only, NEVER RUN), reviewer item 5: before any ECD arm-A run, exact base reproduction under fam_ecd_shifter = TRUE (covariate) with mk_family_alt, each ECD arm
# against ITS OWN base_cal. P1 as in test_p5_mbk.R (M variants masked on k-eligible HIUs with no offer and no pre-existing eligible member) and the mask identity at eval level.
# Cost: one extra base calibration with the ECD shifter (a few minutes, test_ecd_shifter.R Part 2). Header TODO when moved to tests/: record measured wall time.
# =============================================================================
.t_start <- proc.time()[["elapsed"]]
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4_v5a[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); cl <- applicable_pct_schedules()$current_law_2026; mod <- p5_medikids(credit = "enrolled_only")   # the AS-WRITTEN credit rule (36B(c)(2)(D)); mBk refuses "bar"
arms <- list(ECD_OFF = cm_params(), ECD_A = cm_params(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "esi"))
for (nm in names(arms)) {
  cat("calibrating", nm, "...\n")
  bc <- calibrate_baseline(p, arms[[nm]], cl, p_file = bf); prm <- bc$prm; sched <- bc$sched_base
  ss <- build_scenario_state(bc, mod, mk_family_alt = TRUE); F1 <- ss$F; K <- F1$k; kk <- K$kk
  ok(!is.null(K) && length(kk) > 0, sprintf("%s: F$k built for %d k-eligible HIUs", nm, length(kk)))
  fp <- fm_premiums(F1$fam, prm, sched, factor = 1); fA <- fm_availability(F1$fam, prm, fp); fA[fm_force_index(F1, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F1$fam$hiu$n_on == F1$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fV <- fm_base_utility(F1$fam, prm, fp, F1$mom) + F1$cal$shift
  hk <- K$fam$hiu; nooff <- which(!(hk$offer1 | hk$offer2) & bc$F$fam$hiu$n_pub[kk] == 0); rows <- kk[nooff]
  mskM <- matrix(FALSE, length(kk), 6); mskM[nooff, ] <- TRUE; fA1 <- fA; fA1[rows, "PUB"] <- FALSE
  c1 <- p5_k_compose(F1, fV, fA1, prm, sched, 1, mask_M = mskM); P1 <- F1$probs(c1$V, c1$A)
  d <- max(abs(P1[rows, ] - bc$base_eval$fP[rows, ]))
  ok(length(rows) > 0 && d < 1e-8, sprintf("%s: exact base reproduction against ITS OWN base_cal (max abs diff %.2e over %d HIUs)", nm, d, length(rows)))
  e_on <- eval_both(ss$S, F1, prm, sched, 1)
  ss_m <- build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_test_mask_k = TRUE); e_m <- eval_both(ss_m$S, ss_m$F, prm, sched, 1)
  ss_o <- build_scenario_state(bc, mod); e_o <- eval_both(ss_o$S, ss_o$F, prm, sched, 1)
  ok(identical(e_m$fP, e_o$fP) && identical(e_m$R, e_o$R) && identical(as.data.frame(e_m$f_enr), as.data.frame(e_o$f_enr)), sprintf("%s: mask identity at eval level (every k variant unavailable = OFF, bit for bit)", nm))
  rm(ss, ss_m, ss_o, F1, K); invisible(gc())
}
cat(sprintf("All p5 mBk ECD-arm tests passed. Wall time %.1f min.\n", (proc.time()[["elapsed"]] - .t_start) / 60))
