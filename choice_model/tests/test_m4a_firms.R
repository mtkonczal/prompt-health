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
# Taxes: a rise in wages equals the ledger's answer, alone and combined, below, across and above the cap; a rise then the same fall nets to zero; both sides share one cap.
g <- CJ(er = c(0, 5000, 30000), ee = c(0, 4000), mtr = c(NA, .1, .3), wages = c(20000, 175000, 180000, 250000)); L <- ledger_esi_tax_prorated(g$er, g$ee, g$mtr, g$wages); eq(m4a_wage_tax(g$er, g$ee, g$mtr, g$wages), L$er_tot + L$ee_tot, "same as the ledger")
eq(m4a_wage_tax(-10765, 0, .2, 100000), -(.2 + .0765) * 10000, "a $10,765 rise in employer cost cuts pay $10,000"); eq(m4a_wage_tax(5000, -5000 / 1.0765, .2, 90000), 0, "savings that offset leave tax alone")
eq(m4a_wage_tax(g$er, g$ee, g$mtr, g$wages, TRUE), L$dr_on + L$dr_off, "same as the ledger when the plan is dropped: both shares become pay at the same total cost"); eq(m4a_wage_tax(5000, 4000, .2, 90000, c(TRUE, FALSE)), c(9000 / 1.0765, 4000 + 5000 / 1.0765) * (.2 + .0765), "worker by worker")
# Workers outside the choice model: the two-person price where two people have the plan, and the worker's share grown at its own rate.
pr <- cm_params(); m <- cm_esi_means(cm_esi_kff_table(pr)); L6 <- m[firm_class == "Large"]; o <- m4a_outside(data.table(grp = 3L, fam = c(FALSE, TRUE, TRUE, TRUE), lives = c(1, 2, 3, NA)), m4a_choice_config(), pr); fa <- L6[tier == "family"]; si <- L6[tier == "single"]
eq(o$tot, c(si$total, fa$total * c(pr$esi_ee1_prem_ratio, 1, 1)) * pr$esi_prem_growth_2026, "whole premium"); eq(o$ee, c(si$worker * pr$esi_contrib_growth_2026[["single"]], fa$worker * c(pr$esi_ee1_contrib_ratio, 1, 1) * pr$esi_contrib_growth_2026[["family"]]), "worker's share")
# A holder held constant keeps the plan: family of three with one child in the choice (two on the plan), and a couple whose spouse is the holder.
hu <- data.table(offer1 = TRUE, offer2 = FALSE, offer_imputed = TRUE, held_holder1 = TRUE, held_pid1 = c(91, 92), pid1 = c(1, 2), pid2 = NA_real_, n_mod = c(2, 1), n_hc_on_plan = 1, esi_ee_s1 = 1000, esi_ee_f1 = 5000, esi_tot_s1 = 10000, esi_tot_f1 = 30000, esi_ee_s2 = 0, esi_ee_f2 = 0, esi_tot_s2 = 0, esi_tot_f2 = 0)
q <- cbind(PUB = c(.5, .4), EF1 = c(.5, 0), EF2 = 0, S1 = c(0, .6), S2 = 0, S12 = 0); sd <- data.table(pid = 3, elig_esi = FALSE, esi_tot_s = 0, esi_ee_s = 0); K <- list(F = list(fam = list(hiu = hu)), S = list(d = sd), prm = pr)
z0 <- matrix(0, 2, 6); s <- list(Q = list(fQ = q, sQ = cbind(PUB = 1, ESI = 0)), B = list(E = list(kp = 1, cs = 0), con = list(w1 = z0, w2 = z0))); a <- m4a_worker_spend(K, s, m4a_choice_config(min_share = 0)); two <- 30000 * pr$esi_ee1_prem_ratio
eq(a$pid, c(91, 92), "the plan belongs to the holder"); eq(a$tot, c(.5 * 30000 + .5 * 10000, .6 * two + .4 * 10000), "price follows who is on the plan"); eq(a$sent, c(0, 0), "and sends nothing")
cat("test_m4a_firms: all checks passed\n")
