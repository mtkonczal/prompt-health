# test_po_enhanced.R: a public plan plus enhanced credits solves with the ten-year runs' premium limit, from two starting points, to the same answer.
# At the default limit (1e-5) it does not: households crossing the 30% budget cutoff move prices by more than that, so no exact solution exists.
source("choice_model/breadth/common.R")
ok <- function(x, msg) { if (!isTRUE(x)) stop("FAILED: ", msg, call. = FALSE); cat("ok  ", msg, "\n", sep = "") }
bc <- breadth_base(); bc$prm$prem_joint_stall_tol <- 1e-4
real_joint <- joint_solve; shift <- 0
joint_solve <- function(r_of, x, ...) real_joint(r_of, x + shift, ...)
po <- po_config(rates = "rates_100_100", rho = 0, off_exchange = FALSE)
one <- function(s) { shift <<- s; res <- score_policy(bc, list(label = "t", sched_scen = sch$enhanced, po = po, offers = list(mode = "none")), include = c("state", "eval"))
  list(row = breadth_row(res, "CHOICE", "t", "fixed"), resid = max(abs(res$eval$prem_resid), res$eval$po$inner_gap)) }
a <- one(0); b <- one(-0.05)
ok(a$row$converged && b$row$converged && max(a$resid, b$resid) < 1e-4, sprintf("both solve (largest residual %.1e)", max(a$resid, b$resid)))
ok(abs(a$row$sum_check) < 1e-9, "coverage changes sum to zero")
dc <- max(abs(unlist(a$row[, .(insured, employer, marketplace)]) - unlist(b$row[, .(insured, employer, marketplace)]))); dn <- abs(a$row$net_federal_b - b$row$net_federal_b)
ok(dc < 0.01 && dn < 0.1, sprintf("starting point does not matter: coverage within %.4fM, cost within $%.3fB", dc, dn))
cat("ALL PASSED: test_po_enhanced\n")
