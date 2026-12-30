# What an employer plan costs by the number of people on it: one, two, or three and more. Choice, eligibility, pay and the ledger share the rule.
source("choice_model/tests/helpers.R")
near <- function(a, b, tol = 1e-8) all(abs(a - b) < tol)
p1 <- cm_params(); p0 <- cm_params(esi_ee1_tier = FALSE)
stopifnot(isTRUE(p1$esi_ee1_tier), near(cm_esi_by_lives(1:4, 100, 400, p1), c(100, 400 * p1$esi_ee1_contrib_ratio, 400, 400)), near(cm_esi_by_lives(1:4, 100, 400, p0), c(100, 400, 400, 400)))

# Two offers per family; the second family's second worker is newly offered a plan.
hu <- data.table(n_hc_on_plan = c(0, 1), esi_ee_s1 = 1500, esi_ee_s2 = 1500, esi_ee_f1 = 7000, esi_ee_f2 = 7000, esi_er_s1 = 8000, esi_er_s2 = 8000, esi_er_f1 = 20000, esi_er_f2 = 20000,
                 mtr1 = 0.2, mtr2 = 0.2)
stopifnot(!cm_esi_is_flat(p1))
# Employer share for two = 68.1% of the $27,000 premium less 65.3% of the $7,000 contribution.
er2 <- 27000 * p1$esi_ee1_prem_ratio - 7000 * p1$esi_ee1_contrib_ratio
stopifnot(near(cm_esi_er_by_lives(1, 1, hu, p1), 8000), near(cm_esi_er_by_lives(2, 1, hu, p1), er2), near(cm_esi_er_by_lives(3, 1, hu, p1), 20000), near(cm_esi_er_by_lives(2, 1, hu, p0), 20000))
stopifnot(near(cm_esi_cost_fam(2, 1, hu, p1), 0.8 * 7000 * p1$esi_ee1_contrib_ratio), near(cm_esi_cost_fam(1, 2, hu, p1), 0.8 * 1500))

# A new offer also costs the pay that covers the employer's share; an existing offer doesn't.
hu[, `:=`(gain_wage1 = NA_real_, gain_wage2 = c(NA, 50000))]
stopifnot(near(cm_esi_cost_fam(1, 1, hu, p1), 0.8 * 1500), near(cm_esi_cost_fam(1, 2, hu, p1), 0.8 * c(1500, 1500 + 8000 / 1.0765)),
          near(cm_esi_cost_fam(1, 2, hu, cm_params(esi_passthrough = FALSE)), 0.8 * 1500))

# Gaining an offer and losing it are mirror images: the pay given up on enrolling is the pay restored when the same plan is dropped.
mem <- data.table(h = 1L, pid = 1:2, cov_esi_adj = 1, policyholder = c(TRUE, FALSE), pe_wages = c(50000, 0), WSAL_VAL = c(50000, 0))
one <- hu[1][, `:=`(offer1 = TRUE, offer2 = FALSE, pid1 = 1, pid2 = NA_real_, ptc_reporter = FALSE)]
w <- cm_esi_pt_hiu_w(list(hiu = one, mem = mem), p1, 1)
gained <- copy(one)[, gain_wage1 := 50000]
stopifnot(near(w, er2 / 1.0765), near(cm_esi_cost_fam(2, 1, gained, p1) - cm_esi_cost_fam(2, 1, one, p1), 0.8 * w))
# Each family pays its own worker's premium, whatever the order of the rows, including when only one of them is newly offered a plan.
two <- data.table(n_mod = 2, n_off = 2, n_hc_on_plan = 0, esi_ee_s1 = c(1000, 3000), esi_ee_s2 = c(1200, 2600), esi_ee_f1 = c(6000, 9000), esi_ee_f2 = 7000, esi_er_s1 = c(7000, 9000), esi_er_s2 = c(6500, 8500),
                  esi_er_f1 = 20000, esi_er_f2 = 21000, mtr1 = c(.1, .3), mtr2 = c(.2, .4), gain_wage1 = NA_real_, gain_wage2 = c(NA, 60000))
a <- fm_esi_costs(two, p1); b <- fm_esi_costs(two[2:1], p1)
stopifnot(near(a, b[2:1, ]), near(a[, "S1"], c(1000 * .9, 3000 * .7)), near(a[, "S2"], c(1200 * .8, (2600 + 8500 / 1.0765) * .6)))

# At the Social Security cap: the pay cut for a new plan uses pay above the cap first, and dropping the plan gives the same amount back.
cap <- if (exists("LEDGER_OASDI_CAP_2026")) LEDGER_OASDI_CAP_2026 else 184500
pay <- c(50000, cap - 100, cap, cap + 3000, cap + 60000); er <- 9000; cut <- cm_esi_pt_wage_cut(er, p1, pay)
stopifnot(near(cut[c(1, 3, 5)], er / c(1.0765, 1.0765, 1.0145)), cut[4] > cut[3], cut[4] < cut[5], near(cm_esi_pt_wage(rep(er, 5), p1, pay - cut), cut, 1e-6))
stopifnot(near(cm_esi_cost_fam(1, 1, data.table(n_hc_on_plan = 0, esi_ee_s1 = 1000, esi_ee_f1 = 1, esi_er_s1 = er, esi_er_f1 = 1, mtr1 = 0, gain_wage1 = cap + 3000), p1, scale = 0.5), 500 + cm_esi_pt_wage_cut(er / 2, p1, cap + 3000)))

# An imputed offer held by someone the model holds constant: the plan covers them and the modeled child, at the holder's own premium and pay.
kid <- copy(one)[, `:=`(n_mod = 1, n_off = 1, offer_imputed = TRUE, held_holder1 = TRUE, held_wage1 = 200000, n_hc_on_plan = 1, gain_wage1 = NA_real_, gain_wage2 = NA_real_)]
kid_mem <- data.table(h = 1L, pid = 1, cov_esi_adj = 1, policyholder = FALSE, pe_wages = 0, WSAL_VAL = 0)
stopifnot(near(fm_esi_costs(kid, p1)[, c("EF1", "S1")], 0.8 * 7000 * p1$esi_ee1_contrib_ratio), near(cm_esi_pt_hiu_w(list(hiu = kid, mem = kid_mem), p1, 1), er2 / 1.0145))
# Pay restored after the plan is dropped goes on the worker's own return: a separate filer's pay leaves the family's credit income alone.
ret <- function(tu) { v <- copy(kid)[, `:=`(magi = 30000, magi_proj = 30000, fpl = 150, fpl_proj = 150, income = 28000, tax_unit_size = 1, size_proj = 1, GESTFIPS = 6, tu_magi = 1, tu_proj = 1, tu_o1 = tu, tu_o2 = NA_real_)]
  cm_esi_pt_apply_hiu(v, list(hiu = kid, mem = kid_mem), p1, TRUE, FALSE); v }
stopifnot(near(ret(1)$magi, 30000 + er2 / 1.0145), near(ret(2)$magi, 30000), near(ret(2)$fpl_proj, 150), near(ret(2)$income, 28000 + 0.8 * er2 / 1.0145), near(ret(1)$income, ret(2)$income))
cat("PASS: two-person premiums and the pay given up for a new offer\n")
