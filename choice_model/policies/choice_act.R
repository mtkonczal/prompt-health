# choice_model/policies/choice_act.R: Affordable CHOICE Act, S. 3599 (docs/specs/public_option.md). DRAFT.
# Public plan on the exchange at Medicare rates (main) or 125% hospital / 110% physician; with and without enhanced credits. No employer access.
# The public plan's share within a metal tier still comes from the existing choice setting (lambda = 0.25, no source), not a fixed share.
# Sold only on the exchange, as in the bill (off_exchange = FALSE). The first draft also sold it off the exchange: results/policies/choice_act_first_draft.csv.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/choice_act.R
source("choice_model/policies/common.R")
po_config_all <- po_config
bc <- policy_base(); stopifnot(!po_esi_on(bc$prm))
run <- function(version, sched, po, md) {
  spec <- list(label = version, sched_scen = sched, offers = list(mode = md)); if (!is.null(po)) spec$po <- po
  t0 <- proc.time()[["elapsed"]]
  # Public plan plus enhanced credits: the solver finds no exact price solution (cause open; the model has no 30% budget cutoff). It stops just above the
  # default limit (1e-5). These rows use the ten-year runs' limits (docs/results_and_known_problems.md). The solutions found are within 2e-5.
  if (!is.null(po) && identical(sched, en)) { bc$prm$prem_joint_stall_tol <- 1e-4; bc$prm$offer_outer_tol <- 5e-4 }
  res <- score_policy(bc, spec, include = c("state", "eval"))
  r <- breadth_row(res, "Affordable CHOICE Act", version, if (md == "none") "fixed" else "respond")
  r[, new_plan := public_m(res$eval, res$state$S, res$state$F)]   # people on the public plan, already counted in marketplace or other_nongroup
  # The credit benchmark falls below the private second-lowest silver when the public plan is cheap. Singles, weighted by Marketplace enrollment.
  S <- res$state$S; e <- res$eval; w <- S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")])
  b1 <- if (is.null(e$po)) S$d$bench_own * (1 + r$benchmark_pct / 100) else e$po$bench / tier_factor(bc$factors_base)[["S"]]
  r[, credit_benchmark_pct := 100 * (weighted.mean(b1, w) / weighted.mean(S$d$bench_own, w) - 1)]
  cat(sprintf("%s, offers %s: %.0fs\n", version, md, proc.time()[["elapsed"]] - t0)); r
}
po_config <- function(...) po_config_all(..., off_exchange = FALSE)
cl <- sch$current_law_2026; en <- sch$enhanced; med <- po_config(rates = "rates_100_100", rho = 0); hi <- po_config(rates = "rates_125_110", rho = 0)   # rho = 0: private insurers do not respond (spec, first version, step 3)
med_r <- po_config(rates = "rates_100_100", rho = 0.25); hi_r <- po_config(rates = "rates_125_110", rho = 0.25)   # alternative: they cut provider payments by a quarter of the gap
# Each row is saved as it finishes; a run that fails to solve is reported and skipped. --part=1, 2, 3 or 4 splits the work.
# "check" is not a score: a public plan priced like private ones should change coverage by less than 0.05M.
todo <- list(list("Medicare rates", cl, med, "none", 1), list("Medicare rates", cl, med, "perm", 1), list("check: same price as private", cl, po_config(rates = "rates_100_100", rho = 0, price_equal = TRUE), "none", 1),
             list("Medicare rates + enhanced credits", en, med, "none", 4), list("Medicare rates + enhanced credits", en, med, "perm", 4),
             list("125/110 rates", cl, hi, "none", 2), list("125/110 rates", cl, hi, "perm", 2),
             # alternative: private insurers cut provider payments
             list("Medicare rates, private insurers respond", cl, med_r, "none", 3), list("Medicare rates, private insurers respond", cl, med_r, "perm", 3), list("125/110 rates, private insurers respond", cl, hi_r, "perm", 3),
             list("enhanced credits alone", en, NULL, "none", 3), list("enhanced credits alone", en, NULL, "perm", 3))
part <- as.integer(sub("--part=", "", grep("^--part=", commandArgs(TRUE), value = TRUE)))
rows <- list()
for (x in todo) if (!length(part) || x[[5]] == part) {
  r <- tryCatch(run(x[[1]], x[[2]], x[[3]], x[[4]]), error = function(e) { cat("FAILED ", x[[1]], ", offers ", x[[4]], ": ", conditionMessage(e), "\n", sep = ""); NULL })
  if (!is.null(r)) { rows[[length(rows) + 1]] <- r; breadth_save(rbindlist(rows), paste0("choice_act", if (length(part)) paste0("_part", part))) }
}
