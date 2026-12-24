# test_m4a_assign.R: Medicare for America stage 1 rules on made-up people. Fast; the full-population checks are in choice_model/breadth/08_m4a_stage1.R.
suppressPackageStartupMessages(library(data.table)); source("choice_model/R/32_m4a.R"); ok <- function(x, m) { if (!isTRUE(x)) stop("FAILED: ", m, call. = FALSE); cat("ok:", m, "\n") }
x <- data.table(pid = 1:3, w = c(10, 20, 30)); for (k in M4A_PLACES) x[, (k) := 0]
x[1, `:=`(UN = 4, MCD = 3, MKT = 2, ESI = 1)]; x[2, `:=`(ESI = 5, PAR = 5, MIL = 5, IHS = 5)]; x[3, `:=`(MCR = 10, OFF = 10, UN = 10)]
off <- m4a_assign(x, on = FALSE); ok(identical(off[, names(x), with = FALSE], x) && all(off$PUB == 0), "policy off returns the baseline exactly")
on <- m4a_assign(x); ok(m4a_gap(on) < 1e-12, "everyone is in one place"); ok(all(on$PUB == c(9, 0, 30)), "the right people move")
ok(identical(on[, .(ESI, PAR, MIL, IHS)], x[, .(ESI, PAR, MIL, IHS)]), "workers, dependents, military and tribal coverage stay"); ok(all(as.matrix(on[, M4A_MOVES, with = FALSE]) == 0), "nobody is left in a program that ends")
half <- m4a_assign(x, join_un = 0.5); ok(m4a_gap(half) < 1e-12 && all(half$UN == c(2, 0, 5)) && all(half$PUB == c(7, 0, 25)), "partial enrollment leaves the rest uninsured"); ok(all(x$UN == c(4, 0, 10)), "the input table is not changed")
h <- data.table(cov_esi_adj = c(1,0,0,0,0,0,0,NA), cov_esi_out = c(0,1,0,0,0,0,0,0), cov_medicare_adj = c(1,0,1,0,0,0,0,0), cov_other_adj = c(0,0,1,1,0,0,1,0), cov_medicaid_adj = c(1,1,1,1,1,0,0,1), cov_marketplace_adj = 0, cov_offmarket_adj = 0, cov_nongroup_adj = 0, cov_ihs_only = c(0,0,0,0,0,0,1,0))
ok(identical(m4a_held_place(h), c("ESI", "ESI", "MCR", "MIL", "MCD", "UN", "IHS", "MCD")), "people with two sources are placed once, tribal coverage is kept apart from military, and missing flags are safe")
