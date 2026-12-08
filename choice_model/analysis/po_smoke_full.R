# EXPLORATORY smoke run (not a reported score): public option through score_policy(), singles AND families, d72, static 2026.
# Arms: no option (enhanced credits), central plan (rho 0.25, current-law statute), central plan with the permanent offer response,
# ra = 0 (private-only pool balance, no risk adjustment). Prints coverage changes, per-run diagnostic tables, the OFF decomposition,
# the public off-exchange credit check and the ledger lines. Output stays in choice_model/output/ (po_smoke_full_exploratory.rds).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_smoke_full.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules()
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, sch$current_law_2026)
run <- function(lab, po = NULL, offers = list(mode = "none")) {
  t0 <- proc.time()[["elapsed"]]
  r <- score_policy(bc, c(list(label = lab, sched_scen = sch$enhanced, offers = offers), if (!is.null(po)) list(po = po)), include = c("state", "eval"))
  cat(sprintf("== %s (%.0f s)\n", lab, proc.time()[["elapsed"]] - t0)); r
}
res <- list(ref = run("no option, enhanced"), central = run("central rho 0.25", po_config()),
            offers = run("central + offer response", po_config(), list(mode = "perm")), ra0 = run("ra = 0", po_config(ra = 0)))
cv <- function(r) { x <- r$coverage[scope == "all" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "all", .(group, change)]; setNames(round(x$change, 3), x$group) }
for (nm in names(res)) { cat("\n--", nm, ": coverage change (M, any_source, all bands)\n"); print(cv(res[[nm]]))
  cat(sprintf("   bench pct %.2f; premium factor S %.4f; net federal change %.1f B\n", res[[nm]]$premiums$bench_pct, res[[nm]]$premiums$factors_scen[["S"]], res[[nm]]$ledger$net_change_B)) }
for (nm in c("central", "offers", "ra0")) {
  po <- res[[nm]]$public_option; e <- res[[nm]]$eval; S <- res[[nm]]$state$S
  cat("\n-- ", nm, ": loads private", round(po$silver_load_private, 4), "public", round(po$silver_load_public, 4), "converged", e$po$converged, "\n")
  print(po$run_table); print(po$off_decomp$table)
  w <- S$d$wgt / 1e6; cr <- e$sp$ptc > 0
  cat(sprintf("   public OFF-exchange enrollment of credit-recipient-eligible singles (scenario credits > 0): %.6f M\n", sum(w[cr] * rowSums(e$po$wpub[cr, c("oB", "oS", "oG")]))))
  print(po$ledger)
}
saveRDS(lapply(res, function(r) r[setdiff(names(r), c("state", "eval"))]), "choice_model/output/po_smoke_full_exploratory.rds")
