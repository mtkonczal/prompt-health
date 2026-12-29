# =============================================================================
# test_mandate.R   (individual mandate, R/31_mandate.R; hand-built records, fast)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_mandate.R
# =============================================================================
source("choice_model/tests/helpers.R")
r <- mandate_rules(bronze_cap = 5000)

# ---- amounts, by hand ----
ok(mand_amount(1, 1, 0, r) == 895 && mand_amount(0.5, 1, 0, r) == 447.5, "one adult $895, one child half")
ok(mand_amount(4, 5, 0, r) == 3 * 895, "flat amount stops at three adults")
ok(mand_amount(1, 1, 0.025 * (100000 - 16100), r) == 0.025 * 83900, "2.5% of income over the threshold when larger")
ok(mand_amount(1, 1, 9000, r) == 5000 && mand_amount(3, 7, 40000, r) == 25000, "capped at bronze per person, five people at most")
ok(mand_amount(0, 0, 9000, r) == 0, "no liable member, no penalty")

# ---- exemptions ----
x <- data.table(pe_filing_status = "SINGLE", pe_aca_magi_2026 = c(40000, 16000, 40000, 40000, 20000, 20000), pe_aca_magi_fpl_pct = c(250, 100, 250, 250, 125, 125),
                GESTFIPS = c(48, 48, 6, 48, 48, 39), medicaid_chip_elig_hisim = FALSE, A_AGE = 30, lawful_present = c(TRUE, TRUE, TRUE, FALSE, TRUE, TRUE))
ok(identical(mand_static(x, r)$exempt, c(FALSE, TRUE, TRUE, TRUE, TRUE, FALSE)), "exempt: under the threshold, own-mandate state, not lawfully present, coverage gap")

# ---- singles ----
d <- data.table(mand_units = 1, mand_pct = 0, mand_magi = 40000, elig_mcd = FALSE, elig_esi = c(FALSE, FALSE, TRUE, FALSE), esi_ee_s = c(0, 0, 1500, 0),
                mand_dep = c(FALSE, FALSE, FALSE, TRUE), mand_ytu = 80000, income = c(35000, 35000, 35000, 0), A_AGE = 30, fpl = 250, fpl_proj = 250, fpl_proj_base = 250)
s1 <- list(mandate = 1); prm <- list(mandate = r)
pen <- mand_pen_singles(d, prm, s1, c(3000, 6000, 9000, 3000), 0)
ok(identical(pen, c(895, 0, 895, 895)), "coverage above 8.05% of income exempts; a worker is tested on their own offer")
ok(identical(mand_pen_singles(d, prm, list(mandate = 0.5), c(3000, 6000, 9000, 3000), 0), pen / 2), "half version is half the penalty")
C <- matrix(0, 4, 2, dimnames = list(NULL, c("UN", "ESI"))); prem <- list(C = C, pen = pen, pen_dep = d$mand_dep & pen > 0)
ok(identical(unname(cm_utility_cost(prem)[, "UN"]), c(895, 0, 895, 0)) && all(cm_utility_cost(prem)[, "ESI"] == 0) && all(prem$C == 0), "the penalty enters utility only, and only when uninsured; premiums untouched")
pr <- cm_params()
V <- mand_dep_utility(C, d, pr, prem)
ok(all(V[1:3, ] == 0) && V[4, "UN"] < 0 && abs(V[4, "UN"] - cm_beta_single(d, pr)[4] * log((80000 - 895) / 80000)) < 1e-12, "a dependent's penalty is valued at the filer's income")
ok(identical(cm_utility_cost(list(C = C)), C) && identical(mand_dep_utility(C, d, pr, list(C = C)), C), "no mandate: nothing changes")

# ---- families: who is uninsured in each alternative ----
mem <- data.table(h = 1L, tu_id = 7, pid = 1:4, rate_w = 1, ptc_barred = FALSE, rep_ret = FALSE, fpl_ret = 180, magi_ret = 60000, A_AGE = c(40, 38, 10, 5), pub = c(FALSE, FALSE, FALSE, TRUE), lawful = TRUE, lawful_present = TRUE, is_o1 = c(TRUE, FALSE, FALSE, FALSE), is_o2 = c(FALSE, TRUE, FALSE, FALSE),
                  on_plan = c(TRUE, TRUE, TRUE, FALSE), off_plan = c(TRUE, TRUE, TRUE, FALSE), pe_filing_status = "JOINT", pe_aca_magi_2026 = 60000, pe_aca_magi_fpl_pct = 180, GESTFIPS = 48, medicaid_chip_elig_hisim = c(FALSE, FALSE, FALSE, TRUE))
hu <- data.table(h = 1L, base21 = 9999, ptc_reporter = FALSE, pid1 = 1L, pid2 = 2L, offer1 = TRUE, offer2 = TRUE, esi_ee_s1 = 1000, esi_ee_s2 = 1000, esi_ee_f1 = 4000, esi_ee_f2 = 4500)
sc <- c(applicable_pct_schedules()$current_law_2026, s1)
mand_attach_families(hu, mem, r); fp <- mand_pen_families(hu, pr2 <- modifyList(pr, list(mandate = r)), sc, 1)$pen
for (a in fm_alts) {
  u <- sum((fm_member_cover(mem, a) == "U") * c(1, 1, 0.5, 0.5)); want <- mand_amount(u, sum(fm_member_cover(mem, a) == "U"), 0.025 * (60000 - 32200), r)
  if (abs(fp[1, a] - want) > 1e-9) stop("FAIL: family penalty in ", a, ": ", fp[1, a], " against ", want)
}
ok(TRUE, "family penalty matches the uninsured members in every alternative")

# ---- one payment per tax return ----
# Two unmarried parents with separate returns: each owes on their own income.
two <- copy(mem)[1:2]; two[, `:=`(tu_id = c(7, 8), pe_filing_status = "SINGLE", pe_aca_magi_2026 = c(20000, 90000), magi_ret = c(20000, 90000), rep_ret = FALSE, fpl_ret = c(128, 575), is_o1 = FALSE, is_o2 = FALSE)]
h2 <- data.table(h = 1L, base21 = 6000, ptc_reporter = FALSE, pid1 = NA_integer_, pid2 = NA_integer_, offer1 = FALSE, offer2 = FALSE, esi_ee_s1 = 0, esi_ee_s2 = 0, esi_ee_f1 = 0, esi_ee_f2 = 0)
mand_attach_families(h2, two, r, shared = 8); f2 <- mand_pen_families(h2, pr2, sc, 0.8)
ok(near(f2$pen[1, "UN"], 895 + 0.025 * (90000 - 16100)), "two returns in one family each owe on their own income")
rv2 <- copy(h2)[, c("h", "base21", "ptc_reporter", "pid1", "pid2", "offer1", "offer2", "esi_ee_s1", "esi_ee_s2", "esi_ee_f1", "esi_ee_f2")]; mand_attach_families(rv2, two[2:1], r, shared = 8)
ok(near(mand_pen_families(rv2, pr2, sc, 0.8)$pen, f2$pen), "the order of the two returns doesn't matter")
dear <- copy(h2)[, base21 := 11000]   # bronze at $8,800: over 8.05% of $90,000 ($7,245), but the credit makes it nearly free at $20,000
ok(near(mand_pen_families(dear, pr2, sc, 0.8)$pen[1, "UN"], 895), "each return is tested on its own bronze premium and credit")
ok(length(f2$shared) == 1L && f2$shared[[1]]$tu == 8 && f2$shared[[1]]$u[1, "UN"] == 1, "only the return that reaches outside the family is tracked for the joint calculation")
# That second return also has a single person: they and the family member are uninsured with chances 0.6 and 0.5, independently.
P <- matrix(0, 1, length(fm_alts), dimnames = list(NULL, fm_alts)); P[, c("UN", "EF1")] <- c(0.5, 0.5)
sg <- data.table(tu_id = 8, mand_shared = TRUE, mand_units = 1, mand_pct = 0.025 * 73900, wgt = 1e9)
E <- list(sP = cbind(UN = 0.6), fP = P, sp = list(pen = 1847.5, pen_rules = r, pen_share = 1), fp = list(pen = f2$pen, pen_shared = f2$shared))
rv <- mand_revenue(list(d = sg), list(fam = list(hiu = data.table(h2, W = 2e9, n_mod = 2))), E)
ok(near(rv[["separate"]], 0.5 * 895 + (0.6 + 0.5) * 1847.5) && near(rv[["revenue"]], 0.5 * 895 + (1 - 0.4 * 0.5) * 1847.5), "a return pays its income amount once if anyone on it is uninsured")
sg[, mand_pct := 0]; f2$shared[[1]]$pct <- 0; E$sp$pen <- 895; E$fp <- list(pen = f2$pen * 0 + 895 * (f2$pen > 0), pen_shared = f2$shared)
rv <- mand_revenue(list(d = sg), list(fam = list(hiu = data.table(h2, W = 2e9, n_mod = 2))), E)
ok(near(rv[["revenue"]], rv[["separate"]]), "flat amounts under the cap add up across people")
ok(all(mand_revenue(NULL, NULL, list(sp = list())) == 0), "no mandate, no receipts")
