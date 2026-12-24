# Hand-checked: firm averages, the employer rule and whose job a plan comes from (Medicare for America stages 4 and 5).
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
eq <- function(a, b, m) if (!isTRUE(all.equal(unname(a), unname(b), tolerance = 1e-9))) stop("FAILED: ", m, " (", paste(a, collapse = " "), " vs ", paste(b, collapse = " "), ")", call. = FALSE)
f <- list(i = c(1L, 1L, 2L), j = c(2L, 2L, 3L), m = c(3L, 2L, 1L, 1L)); eq(m4a_firm_mean(f, c(10, 40, 20, 5)), c(30, 30, 20, 5), "a firm averages its anchor and coworkers")
# Four one-worker firms. Large at $100,000: the charge is $8,000. Coverage at $10,000 saves 20%; at $8,000 saves nothing. A small firm saves everything. A firm that doesn't offer has nothing to drop.
g <- list(i = integer(0), j = integer(0), m = rep(1L, 5)); g$i <- 1L; g$j <- 1L; g$m[1] <- 2L
w <- data.table(pay = 1e5, is_large = c(TRUE, TRUE, FALSE, TRUE, TRUE), offers = c(TRUE, TRUE, TRUE, FALSE, TRUE), private = c(TRUE, TRUE, TRUE, TRUE, FALSE), federal = FALSE); cost <- c(10000, 8000, 5000, 0, 10000)
r <- m4a_drop_rule(w, g, cost, 0); eq(r$save, c(.2, 0, 1, 0, .2), "savings"); eq(r$drop, c(TRUE, FALSE, TRUE, FALSE, FALSE), "drops if it saves anything; government keeps offering")
eq(m4a_drop_rule(w, g, cost, .25)$drop, c(FALSE, FALSE, TRUE, FALSE, FALSE), "needs 25%"); eq(m4a_drop_rule(w, g, cost, 0, public_drop = TRUE)$drop[5], TRUE, "government may drop")
p <- data.table(pid = 1:7, PH_SEQ = c(1, 1, 1, 1, 2, 2, 3), cov_esi_own = c(1, 0, 0, 0, 1, 0, 0), spouse_pid = c(2, 1, NA, NA, NA, NA, NA), par1_pid = c(NA, NA, 1, NA, NA, NA, NA), par2_pid = NA_real_, cov_esi_out = c(0, 0, 0, 0, 0, 1, 0), wgt = 1)
eq(m4a_policyholder(p), c(1, 1, 1, 1, 5, NA, NA), "own job, spouse, parent, same household, outside, none")
# Drawing firms leaves the pay distribution alone: coworkers' average pay equals the pool's.
set.seed(1); n <- 4000; v <- data.table(pid = 1:n, wgt = 1, private = TRUE, federal = FALSE, sz = 4L, grp = 2L, offers = TRUE, n = 60L, pay = exp(rnorm(n, 10.7, .8))); h <- m4a_firm_draw(v, c(.3, .4, .4)); stopifnot(abs(mean(v$pay[h$j]) / mean(v$pay) - 1) < 0.03, all(h$m == 60L))
# Taxes: a rise in wages equals the locked ledger's answer, alone and combined, below, across and above the cap; a rise then the same fall nets to zero; both sides share one cap.
g <- CJ(er = c(0, 5000, 30000), ee = c(0, 4000), mtr = c(NA, .1, .3), wages = c(20000, 175000, 180000, 250000)); L <- ledger_esi_tax_prorated(g$er, g$ee, g$mtr, g$wages); eq(m4a_wage_tax(g$er, g$ee, g$mtr, g$wages), L$er_tot + L$ee_tot, "same as the ledger")
eq(m4a_wage_tax(-10765, 0, .2, 100000), -(.2 + .0765) * 10000, "a $10,765 rise in employer cost cuts pay $10,000"); eq(m4a_wage_tax(5000, -5000 / 1.0765, .2, 90000), 0, "savings that offset leave tax alone")
cat("test_m4a_firms: all checks passed\n")
