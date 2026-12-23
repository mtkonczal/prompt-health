# choice_model/breadth/05_generic_public_option.R: generic public option, not a bill (docs/public_options_handoff.md). DRAFT, never run to the end.
# The earlier PROMPT design, kept as it was: po_config() defaults, 125% hospital / 110% physician, sold on and off the exchange.
# rho is how much of the public plan's cost advantage private insurers match. 0.25 is a judgment with no source, so 0 and 0.5 run beside it.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/05_generic_public_option.R [--part=1|2]
source("choice_model/breadth/common.R")
bc <- breadth_base()
part <- as.integer(sub("--part=", "", grep("^--part=", commandArgs(TRUE), value = TRUE)))
todo <- list(list(0.25, "none", 1), list(0.25, "perm", 1), list(0, "none", 2), list(0.5, "none", 2), list(0, "perm", 2), list(0.5, "perm", 1))
rows <- list()
for (x in todo) if (!length(part) || x[[3]] == part) {
  res <- score_policy(bc, list(label = "generic", sched_scen = sch$current_law_2026, po = po_config(rho = x[[1]]), offers = list(mode = x[[2]])), include = c("state", "eval"))
  r <- breadth_row(res, "Generic public option", sprintf("insurers match %.0f%%", 100 * x[[1]]), if (x[[2]] == "none") "fixed" else "respond")
  r[, new_plan := public_m(res$eval, res$state$S, res$state$F)]
  rows[[length(rows) + 1]] <- r; breadth_save(rbindlist(rows), paste0("generic_public_option", if (length(part)) paste0("_part", part)))
}
