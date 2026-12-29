# What an employer plan costs by the number of people on it: one, two, or three and more. Choice, eligibility, pay and the ledger share the rule.
source("choice_model/tests/helpers.R")
near <- function(a, b, tol = 1e-8) all(abs(a - b) < tol)
p1 <- cm_params(); p0 <- cm_params(esi_ee1_tier = FALSE)
stopifnot(isTRUE(p1$esi_ee1_tier), near(cm_esi_by_lives(1:4, 100, 400, p1), c(100, 400 * p1$esi_ee1_contrib_ratio, 400, 400)), near(cm_esi_by_lives(1:4, 100, 400, p0), c(100, 400, 400, 400)))

# Two offers per family; the second family's second worker is newly offered a plan.
hu <- data.table(n_hc_esi_dep = c(0, 1), esi_ee_s1 = 1500, esi_ee_s2 = 1500, esi_ee_f1 = 7000, esi_ee_f2 = 7000, esi_er_s1 = 8000, esi_er_s2 = 8000, esi_er_f1 = 20000, esi_er_f2 = 20000,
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
cat("PASS: two-person premiums and the pay given up for a new offer\n")
