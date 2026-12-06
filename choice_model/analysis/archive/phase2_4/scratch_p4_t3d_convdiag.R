# diagnostic only (not part of the pre-registered scripts): which arm fails to converge, and which component has the largest log ratio. Mirrors setup_families() with trace.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params()); sched <- sch$current_law_2026
arms <- list(off = list(), gdual = list(fam_ecd_shifter = TRUE), segment = list(fam_ecd_shifter = TRUE, fam_ecd_epo = "segment"),
             cov = list(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate"), mcd = list(fam_ecd_shifter = TRUE, fam_ecd_dtype = "mcd"))
for (nm in names(arms)) {
  prm <- do.call(cm_params, arms[[nm]]); on <- isTRUE(prm$fam_ecd_shifter)
  fam <- build_families(p, prm); mom <- fm_all_moments(fam, plans, prm); tc <- fm_type_counts(fam, dual = on)
  prem0 <- fm_premiums(fam, prm, sched); V0 <- fm_base_utility(fam, prm, prem0, mom); A0 <- fm_availability(fam, prm, prem0)
  pf <- prem0; pf$C[] <- 0; od <- if (on) fm_obs_dual(fam$mem) else NULL
  oa <- fm_observed_alt(fam, A0, fm_availability(fam, prm, pf), obs_dual = od); A0 <- oa$A
  alpha <- fm_alpha(fam, A0); probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, prm$beta)
  cat("\n=====", nm, "\n"); t0 <- proc.time()[["elapsed"]]
  r <- tryCatch(calibrate_member_shifters(fam, V0, A0, tc, probs, prm, obs_idx = oa$idx, verbose = TRUE, obs_dual = od, trace_every = 2000L, maxit = 6000L), error = function(e) conditionMessage(e))
  cat(sprintf("%s: %s (%.1f min)\n", nm, if (is.character(r)) r else sprintf("converged in %d iterations", r$iterations), (proc.time()[["elapsed"]] - t0) / 60))
}
