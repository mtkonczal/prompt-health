# test_tax_revenue.R: taxes on wages that replace employer coverage, the Social Security cap, tax liability, and ledger prices by year.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_tax_revenue.R
source("choice_model/tests/helpers.R")

# 4. E3 room-based OASDI cap-crossing proration (2025/2026 cap bridge & E3a/E3b)
# 4a. Below $176,000 non-crossing identity at ANY mtr (including 0, 0.05, 0.25, NA)
mtrs <- c(0.00, 0.05, 0.0765, 0.25, 0.40, NA_real_)
er_u <- 8358.10; ee_u <- 1526.40
tx_lo <- ledger_esi_tax_prorated(er_u, ee_u, mtrs, wages = rep(50000, length(mtrs)))
ok(near(tx_lo$er_tot / er_u, ledger_tax_rate(mtrs), tol = 1e-14),
   "E3 below-$176k: employer total rate == ledger_tax_rate(mtr) identically at mtr = 0, 0.05, 0.0765, 0.25, 0.40, NA")
ok(near(tx_lo$ee_tot / ee_u, ledger_tax_rate(mtrs) * (1 + LEDGER_FICA_RATE), tol = 1e-14),
   "E3 below-$176k: employee total rate == ledger_tax_rate(mtr) * 1.0765 identically at all mtr")
ok(ledger_tax_rate_split(0.05, 50000)$total > ledger_tax_rate(0.05) + 0.02,
   "E3 low-MTR floor audit: legacy ledger_tax_rate_split(0.05) had upward distortion removed by prorate")

# 4b. Hand-calculated cap crossing below $176,000 (wages = 175,000; full 2025 embedded OASDI = 0.062)
tx_c1 <- ledger_esi_tax_prorated(20000, 1500, 0.3165, wages = 175000)
w_er_hi_hand <- (20000 - 8000 * 1.0765) / 1.0145
prm_pt <- simple_params(esi_passthrough = TRUE, esi_passthrough_oasdi_cap = TRUE)
ok(near(tx_c1$W_er_lo + tx_c1$W_er_hi, cm_esi_pt_wage(20000, prm_pt, wages = 175000 + 1500), tol = 1e-12),
   "E3 crossing ($175k): restored employer wage matches cm_esi_pt_wage() room algebra identically")
ok(near(tx_c1$ee_on, 1500 * 0.269) && near(tx_c1$ee_off, 1500 * 0.124) &&
   near(tx_c1$er_on, (8000 + w_er_hi_hand) * 0.269) && near(tx_c1$er_off, 8000 * 0.124),
   "E3 crossing ($175k): exact hand-calculated on-budget and off-budget employer & employee taxes")

# 4c. Hand-calculated 2025 PE forward-diff boundary at $176,050 (half-step overlap: embedded OASDI = 0.031!)
# fed_inc = 0.24, ee_hi = 0.0145 -> PE reports mtr = 0.24 + 0.0145 + 0.031 = 0.2855; 2026 room = 184500 - 176050 = 8450
tx_176050 <- ledger_esi_tax_prorated(20000, 1500, 0.2855, wages = 176050)
rm_er_50 <- 8450 - 1500  # 6950
w_hi_50 <- (20000 - rm_er_50 * 1.0765) / 1.0145
ok(near(tx_176050$ee_on, 1500 * 0.269) && near(tx_176050$ee_off, 1500 * 0.124) &&
   near(tx_176050$er_on, (rm_er_50 + w_hi_50) * 0.269) && near(tx_176050$er_off, rm_er_50 * 0.124),
   "E3 boundary ($176,050): exact half-step 2025 embedded OASDI (0.031) recovered, 2026 room $8,450 exact")

# 4d. Hand-calculated mismatch band at $180,000 (above 2025 $176,100 -> PE mtr has ZERO embedded OASDI; 2026 room = $4,500!)
# fed_inc = 0.24, ee_hi = 0.0145 -> PE reports mtr = 0.2545; NOT double-subtracted!
tx_180k <- ledger_esi_tax_prorated(20143, 6850, 0.2545, wages = 180000)
ok(near(tx_180k$ee_on, 6850 * 0.269) && near(tx_180k$ee_off, 4500 * 0.124) &&
   near(tx_180k$er_on, (20143 / 1.0145) * 0.269) && near(tx_180k$er_off, 0),
   "E3 band ($180,000): zero 2025 embedded OASDI (no double-subtraction), 12.4% 2026 OASDI on $4,500 room, 0 above $184.5k")

# 4e. Starting at/above 2026 cap ($184,500 & $250,000): zero OASDI, zero double-subtraction
tx_hi <- ledger_esi_tax_prorated(20143, 6850, c(0.3435, 0.3435), wages = c(184500, 250000))
ok(all(tx_hi$ee_off == 0) && all(tx_hi$er_off == 0) &&
   near(tx_hi$ee_on, rep(6850 * (0.3435 + 0.0145), 2)) &&
   near(tx_hi$er_on, rep((20143 / 1.0145) * (0.3435 + 0.0145), 2)),
   "E3 above-cap ($184,500 & $250,000): zero OASDI and NO double-subtraction of employee OASDI")

# 4f. Missing wages -> below cap (full room = Inf, embedded OASDI = 0.062)
tx_na <- ledger_esi_tax_prorated(er_u, ee_u, c(0.20, NA_real_), wages = c(NA_real_, NA_real_))
ok(near(tx_na$er_tot / er_u, ledger_tax_rate(c(0.20, NA_real_)), tol = 1e-14),
   "E3 missing wages: treated as below cap, matches ledger_tax_rate()")

# 4g. E3a (ledger_holder2_mtr) vs pure proration (holder2_mtr=FALSE, prorate=TRUE) vs E3b (both TRUE)
g26 <- simple_params()$esi_prem_growth_2026
# Two-earner family strictly below $176k with DIFFERENT MTRs (holder 1 = 0.30, holder 2 = 0.15) on S12 + EF2
row_s_lo <- data.frame(A_AGE = 45L, pe_medicaid_group = "not_eligible", pe_chip_eligible = FALSE,
                       pe_fed_payroll_mtr_wages = 0.25, pe_wages = 60000, wgt = 1e6)
held_e3 <- transform(row_s_lo[FALSE, ], cov_medicaid_adj = integer())
S_lo <- list(d = row_s_lo, sg = list(held_constant = held_e3))
mem_lo <- data.frame(
  A_AGE = c(45L, 43L), pe_medicaid_group = c("not_eligible", "not_eligible"),
  pe_chip_eligible = c(FALSE, FALSE), pe_fed_payroll_mtr_wages = c(0.30, 0.15),
  pe_wages = c(50000, 40000), wgt = c(1e6, 1e6), h = c(1L, 1L), pid = 1:2,
  pub = c(FALSE, FALSE), is_o1 = c(TRUE, FALSE), is_o2 = c(FALSE, TRUE), lawful = c(TRUE, TRUE)
)
F_lo <- list(fam = list(mem = mem_lo, hiu = data.frame(n_mod = 2L, n_hc_on_plan = 0, W = 2e6, pid1 = 1L, pid2 = 2L), held_constant = held_e3))
fp_mix <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts))
fp_mix[, c("UN", "S12", "EF2")] <- c(0.3, 0.4, 0.3)
ev_lo <- list(sP = cbind(ESI = 0.5, UN = 0.5, MCD = 0), fP = fp_mix)
mt_lo <- ledger_mtr(S_lo, F_lo)

st_leg0 <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, simple_params(), g26, mt_lo, budget_split = FALSE)
st_pr_only <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, simple_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE), g26, mt_lo, budget_split = TRUE)
st_e3a <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, simple_params(ledger_holder2_mtr = TRUE, ledger_oasdi_cap_prorate = FALSE), g26, mt_lo, budget_split = FALSE)
st_e3b <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, simple_params(ledger_esi_budget_split = TRUE, ledger_holder2_mtr = TRUE, ledger_oasdi_cap_prorate = TRUE), g26, mt_lo, budget_split = TRUE)
ok(near(st_pr_only$tax_parts_B["total", ], st_leg0$tax_parts_B["total", ], tol = 1e-14),
   "E3 separation: prorate=TRUE with holder2_mtr=FALSE reproduces legacy identically below cap even with different holder-2 MTR")
ok(st_e3a$tax_parts_B["total", "employer"] < st_leg0$tax_parts_B["total", "employer"] &&
   near(st_e3a$tax_parts_B["total", ], st_e3b$tax_parts_B["total", ], tol = 1e-14),
   "E3a vs E3b: holder2_mtr=TRUE shifts EF2 & S12 holder-2 onto 0.15 MTR, matching E3b identically below cap")

# Employee-plus-one tier in the ledger: two people on one employer plan are priced at the couple ratio, not the family premium. Two self-only plans, one covered
# person and three or more people don't move. The same ratio sets what couples pay when they choose (esi_ee1_tier).
ok(isTRUE(cm_params()$ledger_ee1_tier) && isTRUE(cm_params()$esi_ee1_tier), "couple tier: on in the ledger and in the choices")
only <- function(a) { e <- ev_lo; e$sP[] <- c(0, 1, 0); e$fP[] <- 0; e$fP[, a] <- 1; e }
base_at <- function(a, on, FF = F_lo) ledger_esi_tax_state(S_lo, FF, only(a), simple_params(ledger_ee1_tier = on), g26, mt_lo, budget_split = FALSE)
for (a in c("EF1", "EF2")) { x <- base_at(a, FALSE); y <- base_at(a, TRUE)
  ok(near(x$base_B, 26993 * g26 / 1e3) && near(y$base_B, 0.681 * x$base_B) && y$tax_parts_B["total", "employer"] < x$tax_parts_B["total", "employer"], paste("couple tier: two people on", a, "are priced at 0.681 of the family premium")) }
ok(near(base_at("S12", TRUE)$base_B, base_at("S12", FALSE)$base_B) && near(base_at("S12", TRUE)$base_B, 2 * 9325 * g26 / 1e3), "couple tier: two self-only plans are still two single premiums")
F_3 <- F_lo; F_3$fam$mem <- rbind(mem_lo, transform(mem_lo[2, ], A_AGE = 10L, pid = 3L, is_o2 = FALSE)); F_3$fam$hiu$n_mod <- 3L; F_3$fam$hiu$W <- 3e6
ok(near(base_at("EF1", TRUE, F_3)$base_B, base_at("EF1", FALSE, F_3)$base_B), "couple tier: three people still pay the family premium")

# PO employer-access S12 guard with holder2_mtr = TRUE
ev_po_s12 <- ev_lo
fpub_s12 <- matrix(0, 1L, length(PO_FESI), dimnames = list(NULL, PO_FESI)); fpub_s12[1L, "S12"] <- 0.1
ev_po_s12$po <- list(esi = list(q_esi = 0.9, s_pub = 0, f_pub = fpub_s12))
ok(errs(ledger_esi_tax_state(S_lo, F_lo, ev_po_s12, simple_params(ledger_holder2_mtr = TRUE), g26, mt_lo, budget_split = FALSE)),
   "E3 PO guard: ledger_holder2_mtr=TRUE refuses ambiguous PO employer-access S12/SPO12 split")
ok(!errs(ledger_esi_tax_state(S_lo, F_lo, ev_po_s12, simple_params(ledger_holder2_mtr = FALSE, ledger_oasdi_cap_prorate = TRUE), g26, mt_lo, budget_split = TRUE)),
   "E3 PO guard: holder2_mtr=FALSE works cleanly with PO employer-access S12")

# 4h. Per-holder BEFORE averaging + dual holder S12 + path_lines == ledger_compute at 2026 prices
row_s <- data.frame(A_AGE = 45L, pe_medicaid_group = "not_eligible", pe_chip_eligible = FALSE,
                    pe_fed_payroll_mtr_wages = 0.2545, pe_wages = 180000, wgt = 1e6)
S_e3 <- list(d = row_s, sg = list(held_constant = held_e3))
mem_e3 <- data.frame(
  A_AGE = c(45L, 43L), pe_medicaid_group = c("not_eligible", "not_eligible"),
  pe_chip_eligible = c(FALSE, FALSE),
  pe_fed_payroll_mtr_wages = c(0.2545, 0.05),
  pe_wages = c(180000, 30000),
  wgt = c(1e6, 1e6), h = c(1L, 1L), pid = 1:2, pub = c(FALSE, FALSE),
  is_o1 = c(TRUE, FALSE), is_o2 = c(FALSE, TRUE), lawful = c(TRUE, TRUE)
)
F_e3 <- list(fam = list(mem = mem_e3, hiu = data.frame(n_mod = 2L, n_hc_on_plan = 0, W = 2e6, pid1 = 1L, pid2 = 2L), held_constant = held_e3))
mk_ev <- function(ps, pf) {
  fp <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts))
  fp[, c("UN", "S12")] <- c(1 - pf, pf)
  list(sP = cbind(ESI = ps, UN = 1 - ps, MCD = 0), fP = fp)
}
eb_e3 <- mk_ev(0.8, 0.9); nd_e3 <- mk_ev(0.5, 0.6); es_e3 <- mk_ev(0.2, 0.3)
prm_e3 <- simple_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = TRUE)

st_e3 <- ledger_esi_tax_state(S_e3, F_e3, es_e3, prm_e3, g26, ledger_mtr(S_e3, F_e3), budget_split = TRUE)
tot1_26 <- LEDGER_KFF$single_total * g26; ee1_26 <- LEDGER_KFF$single_worker * g26; er1_26 <- tot1_26 - ee1_26
h_s <- ledger_esi_tax_prorated(er1_26, ee1_26, 0.2545, 180000)
h_1 <- ledger_esi_tax_prorated(er1_26, ee1_26, 0.2545, 180000)
h_2 <- ledger_esi_tax_prorated(er1_26, ee1_26, 0.05, 30000)
hand_er_on  <- (0.2 * h_s$er_on  + 0.3 * (h_1$er_on  + h_2$er_on))  * 1e6 / 1e9
hand_er_off <- (0.2 * h_s$er_off + 0.3 * (h_1$er_off + h_2$er_off)) * 1e6 / 1e9
hand_ee_on  <- (0.2 * h_s$ee_on  + 0.3 * (h_1$ee_on  + h_2$ee_on))  * 1e6 / 1e9
hand_ee_off <- (0.2 * h_s$ee_off + 0.3 * (h_1$ee_off + h_2$ee_off)) * 1e6 / 1e9
ok(near(st_e3$tax_parts_B["on_budget", "employer"], hand_er_on) &&
   near(st_e3$tax_parts_B["off_budget", "employer"], hand_er_off) &&
   near(st_e3$tax_parts_B["on_budget", "employee"], hand_ee_on) &&
   near(st_e3$tax_parts_B["off_budget", "employee"], hand_ee_off),
   "E3b state: per-holder cap crossing before averaging + dual-holder S12 matches hand sum to 1e-12")

pl_e3 <- ledger_path_lines(S_e3, F_e3, eb_e3, es_e3, 2026, prm_e3, e_nd = nd_e3)
lc_e3 <- ledger_compute(list(prm = prm_e3, S = S_e3, F = F_e3, base_eval = eb_e3), list(S = S_e3, F = F_e3), nd_e3, 1, NULL, NULL)
pl_nd <- ledger_path_lines(S_e3, F_e3, eb_e3, nd_e3, 2026, prm_e3, e_nd = nd_e3)
ok(near(pl_e3$esi_on_budget_gain_B + pl_e3$esi_off_budget_gain_B, pl_e3$esi_revenue_gain_B),
   "E3 path_lines: on-budget + off-budget == total gain")
ok(near(pl_nd$esi_revenue_gain_B, lc_e3$esi$revenue_gain_B) &&
   near(pl_nd$esi_on_budget_gain_B, lc_e3$esi$on_budget_gain_B) &&
   near(pl_nd$esi_off_budget_gain_B, lc_e3$esi$off_budget_gain_B),
   "E3 path_lines vs ledger_compute: identical at 2026 prices (total, on-budget, off-budget)")

prm_leg_sp <- simple_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = FALSE, ledger_holder2_mtr = FALSE)
st_leg <- ledger_esi_tax_state(S_e3, F_e3, es_e3, prm_leg_sp, g26, ledger_mtr(S_e3, F_e3), budget_split = TRUE)
st_dir <- ledger_esi_state(S_e3, F_e3, es_e3, 0.2545, 0.2545, growth = g26, budget_split = TRUE,
                           wages_s = 180000, wages_h = 180000, prorate = FALSE, holder2_mtr = FALSE)
ok(identical(st_leg$tax_parts_B, st_dir$tax_parts_B), "E3 legacy: prorate=FALSE & holder2_mtr=FALSE preserves legacy budget_split bit-identically")

# A new plan at the Social Security cap lowers pay below it, so payroll tax is lost; losing the same plan from the lower pay gives it back.
cap <- LEDGER_OASDI_CAP_2026; pay <- c(50000, cap, cap + 5000, cap + 80000); P <- 20000
cut <- cm_esi_pt_wage_cut(P, list(esi_passthrough_oasdi_cap = TRUE, esi_passthrough_fica = LEDGER_FICA_RATE), pay)
g1 <- ledger_esi_tax_prorated(P - 2000, 2000, 0.3, pay, gain = TRUE); g0 <- ledger_esi_tax_prorated(P - 2000, 2000, 0.3, pay)
ok(near(g1$dr_off, 2 * LEDGER_OASDI_RATE * (pmin(pay, cap) - pmin(pay - cut, cap))) && near(g1$dr_off[c(1, 4)], g0$dr_off[c(1, 4)]) && g0$dr_off[2] == 0 && g1$dr_off[2] > 2000,
   "a new plan is taxed from the lower pay up, which matters only near the Social Security cap")

# A newly offered second worker is taxed on their own pay, not the first worker's, whichever way the ledger treats second workers.
F_g <- F_e3; F_g$fam$mem$pe_wages <- c(60000, cap + 3000); F_g$fam$mem$pe_fed_payroll_mtr_wages <- c(0.2, 0.3)
F_g$fam$hiu <- cbind(F_e3$fam$hiu, gain_wage1 = NA_real_, gain_wage2 = cap + 3000); S_g <- S_e3; S_g$d$wgt <- 0
for (h2 in c(TRUE, FALSE)) { x <- mk_ev(0, 0); x$fP[] <- 0; x$fP[, "S2"] <- 1
  two <- ledger_esi_tax_state(S_g, F_g, x, simple_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = h2), g26, ledger_mtr(S_g, F_g), budget_split = TRUE)
  own <- ledger_esi_tax_prorated(er1_26, ee1_26, 0.3, cap + 3000, gain = TRUE); ok(near(two$tax_drop_B[["off_budget"]], own$dr_off / 1e3) && own$dr_off > 0, paste("a new second offer uses that worker's own pay; ledger_holder2_mtr =", h2)) }

# A child on the plan of a parent the model holds constant: when the child leaves, the parent keeps self-only coverage; when the employer drops, nobody does.
kid_ev <- function(p, lost = 0) { x <- mk_ev(0, 0); x$fP[] <- 0; x$fP[, c("UN", "EF1")] <- c(1 - p, p); x$offer1_lost <- lost; x }
F_kid <- F_e3; F_kid$fam$mem <- mem_e3[1, ]; F_kid$fam$hiu <- data.frame(n_mod = 1L, n_hc_on_plan = 1, W = 1e6, pid1 = 1L, pid2 = NA_integer_, held_holder1 = TRUE, held_wage1 = 60000, held_mtr1 = 0.3)
S_no <- S_e3; S_no$d$wgt <- 0
tk <- function(p, lost = 0) ledger_esi_tax_state(S_no, F_kid, kid_ev(p, lost), prm_e3, g26, ledger_mtr(S_no, F_kid), budget_split = TRUE)
one <- ledger_esi_tax_prorated(er1_26, ee1_26, 0.3, 60000)
ok(near(tk(0)$tax_parts_B["total", ], c(one$er_tot, one$ee_tot) / 1e3) && near(sum(abs(tk(0, 1)$tax_parts_B)), 0) && near(tk(0.5, 0.5)$base_B, tk(1)$base_B / 2) && tk(1)$base_B > tk(0)$base_B,
   "a holder held constant keeps self-only coverage unless the employer drops the plan")

# Tax liability. Unit 100: a single, a two-person family and an ineligible single. Unit 200: one family alone. Unit 300: nobody eligible.
S <- list(d = data.table(pid = 1:3, tu_id = c(100, 100, 300), pe_fed_income_tax_before_refundable = c(9000, 9000, 600), ptc_base_elig = c(TRUE, FALSE, FALSE)))
FF <- list(fam = list(hiu = data.table(h = 1:3), mem = data.table(h = c(1, 1, 2, 2, 3), tu_id = c(100, 100, 200, 200, 300),
  pe_fed_income_tax_before_refundable = c(9000, 9000, 4000, 4000, 600), ptc_elig_m = c(TRUE, FALSE, TRUE, TRUE, FALSE))))
a <- ledger_liability(S, FF); b <- ledger_liability(S, FF, TRUE)
ok(identical(a$s, c(9000, 9000, 600)) && identical(a$h, c(9000, 4000, 600)), "the default gives every unit its tax unit's full liability")
ok(isTRUE(all.equal(b$s, c(4500, 0, 300))) && isTRUE(all.equal(b$h, c(4500, 4000, 300))), "counted once: credit-eligible units split it evenly whatever their size, and each tax unit adds up to its liability")

FF0 <- FF; FF0$fam$hiu <- data.table(h = 1:4)              # HIU 4 has no member rows; no singles at all
e0 <- ledger_liability(list(d = S$d[0]), FF0, TRUE)
ok(length(e0$s) == 0L && isTRUE(all.equal(e0$h, c(9000, 4000, 600, 0))), "counted once: works with no singles and with a unit that has no member rows")
big <- 60000L; a <- rep(seq_len(big) * 100, 2); u <- c(-seq_len(big), rep(seq_len(big / 2), 2)); id <- ledger_pair_id(a, u)   # as many returns and units as the real file
ok(max(id) == nrow(unique(data.frame(a, u))) && identical(!duplicated(id), !duplicated(data.frame(a, u))), "returns and units are paired without building every combination")

A1 <- LEDGER_A1_PATH; A2 <- LEDGER_A2_PATH
stopifnot(identical(rownames(A1$out), LEDGER_A1$group), identical(rownames(A2$enr), LEDGER_A1$group))
# Transcription: groups sum to the printed subtotals (rounding: within $2B and 0.2M).
stopifnot(all(abs(colSums(A1$out) - A1$subtotal) <= 2), all(abs(colSums(A2$enr) - A2$subtotal) <= 0.2))
# The year tables agree with the static FY2026 constants.
stopifnot(all(A1$out[, "2026" == as.character(A1$fy)] == LEDGER_A1$fed_outlay_fy2026_B),
          all(A2$enr[, A2$cy == 2026] == LEDGER_A1$enroll_cy2026_m), all(A2$enr[, A2$cy == 2025] == LEDGER_A1$enroll_cy2025_m))
# FY2026 per-enrollee table identical to the static one; the exclusion index is 1 in 2026 and rising.
stopifnot(identical(ledger_medicaid_per_enrollee_year(2026), ledger_medicaid_per_enrollee()))
stopifnot(ledger_esi_index(2026) == 1, all(diff(sapply(2026:2036, ledger_esi_index)) > 0))
stopifnot(abs(ledger_esi_index(2034) - (743 / (0.75 * 170.1 + 0.25 * 169.8)) / (471 / (0.75 * 166.5 + 0.25 * 165.5))) < 1e-12)
cat(sprintf("ESI index 2034 %.4f; ACA-adult per enrollee FY2026 $%.0f, FY2034 $%.0f\n", ledger_esi_index(2034),
            ledger_medicaid_per_enrollee_year(2026)$per_enrollee_fed[1], ledger_medicaid_per_enrollee_year(2034)$per_enrollee_fed[1]))
cat("test_path_ledger: all passed\n")

# A dropped plan: taxable pay rises by the whole premium over 1 + the employer payroll rate. $20,000 + $7,470 at a 25% marginal rate.
d <- ledger_esi_tax_prorated(20000, 7470, 0.25, 50000)
ok(near(d$dr_on + d$dr_off, 27470 / 1.0765 * (0.25 + 0.0765)), "dropped plan: tax on the whole premium at fixed total compensation, by hand")
ok(near(d$er_tot + d$ee_tot - d$dr_on - d$dr_off, 7470 * (1 - 1 / 1.0765) * (0.25 + 0.0765)), "dropped plan: below the declined-plan rule by the payroll tax on the worker's share")
hi <- ledger_esi_tax_prorated(20000, 7470, 0.37, 300000)
ok(hi$dr_off == 0 && near(hi$dr_on, 27470 / 1.0145 * (0.37 + 0.0145)), "dropped plan: only Medicare tax above the Social Security cap")
b <- ledger_tax_rate_split(0.22, 180000); a <- ledger_esi_tax_prorated(1, 0, 0.22, 180000)
ok(near(b$on_budget, a$er_on), "between the 2025 and 2026 caps, the unprorated rate matches the prorated one")
