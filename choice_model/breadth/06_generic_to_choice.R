# choice_model/breadth/06_generic_to_choice.R: generic public option to the Affordable CHOICE Act, one change at a time. DRAFT scores, not for citing.
# Plan: docs/research/breadth_consensus/agreed_plan.md, step 2. Locked v0.3.15, 2026 population and dollars, current-law credits.
#   generic: 125% hospital / 110% physician, on and off the exchange -> exchange only -> CHOICE: Medicare rates, exchange only.
# offers: fixed; y1, y5, y10 = gradual employer response after that many years (r^t, as in eo_persistence_option_b); full = long run.
# rho: share of the public plan's cost advantage that private insurers match. lambda: how readily buyers switch between the two plans. Neither has a source.
# Each finished cell is saved, and a rerun skips it. --part=i/n splits the cells; at most two processes at once. --combine writes the table.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/06_generic_to_choice.R --part=1/2
library(data.table)
args <- commandArgs(TRUE); out_dir <- "choice_model/output/generic_to_choice"; dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
cells <- rbind(CJ(design = c("generic", "exchange_only", "choice"), rho = c(0.25, 0), lambda = 0.25, offers = c("fixed", "y1", "y5", "y10", "full"), sorted = FALSE),
               CJ(design = c("generic", "choice"), rho = c(0.25, 0), lambda = 0.15, offers = c("fixed", "y1", "y5", "y10", "full"), sorted = FALSE))
cells[, file := file.path(out_dir, sprintf("%s_rho%g_lambda%g_%s.csv", design, rho, lambda, offers))]
if ("--combine" %in% args) {
  done <- cells[file.exists(file)]; cat(sprintf("%d of %d cells done\n", nrow(done), nrow(cells)))
  unsolved <- "choice_rho0_lambda0.15_full.csv"   # does not solve at the locked limits (best price error 2.8e-05, limit 1e-05); left out, not loosened
  stopifnot(setequal(basename(cells[!file.exists(file), file]), unsolved), !anyDuplicated(cells$file))   # no partial tables. Cells are cached: delete choice_model/output/generic_to_choice after any model or settings change
  fwrite(rbindlist(lapply(done$file, fread), fill = TRUE), "results/breadth/generic_to_choice.csv"); quit(save = "no")
}
part <- as.integer(strsplit(sub("--part=", "", grep("^--part=", args, value = TRUE)), "/")[[1]])
todo <- cells[seq_len(.N) %% part[2] == part[1] %% part[2]][!file.exists(file)]
source("choice_model/breadth/common.R")
bc <- breadth_base(); r_year <- cm_params_from_config("choice_model/config/v0315_persistence.R")$offer_persistence_r
stopifnot(length(r_year) == 1L, r_year > 0, r_year < 1, !po_esi_on(bc$prm))
for (i in seq_len(nrow(todo))) {
  x <- todo[i]; b <- bc; t0 <- proc.time()[["elapsed"]]
  if (startsWith(x$offers, "y")) b$prm$offer_persistence_r <- r_year^as.integer(sub("y", "", x$offers))
  po <- po_config(rates = if (x$design == "choice") "rates_100_100" else "rates_125_110", rho = x$rho, lambda = x$lambda, off_exchange = x$design == "generic")
  res <- tryCatch(score_policy(b, list(label = x$design, sched_scen = sch$current_law_2026, po = po, offers = list(mode = if (x$offers == "fixed") "none" else "perm")), include = c("state", "eval")),
                  error = function(e) { cat("FAILED ", x$file, ": ", conditionMessage(e), "\n", sep = ""); NULL })
  if (is.null(res)) next
  r <- breadth_row(res, x$design, sprintf("rho %g, lambda %g", x$rho, x$lambda), x$offers)
  r[, new_plan := public_m(res$eval, res$state$S, res$state$F)]
  r[, `:=`(rho = x$rho, lambda = x$lambda, price_ratio = po$q, ledger_resid_b = eo_ledger_components(res)$ledger_resid_B,
           cap_hit = isTRUE(res$premiums$any_cap_hit) || isTRUE(res$public_option$any_cap_hit), seconds = proc.time()[["elapsed"]] - t0)]
  r[, checks_pass := converged & !price_jump & !cap_hit & abs(sum_check) < 1e-9 & abs(ledger_resid_b) < 1e-9]
  fwrite(r, x$file)
  cat(sprintf("%s: %.0fs, insured %+.3f, employer %+.3f, net $%+.2fB, checks %s\n", basename(x$file), r$seconds, r$insured, r$employer, r$net_federal_b, r$checks_pass)); rm(res); gc(verbose = FALSE)
}
