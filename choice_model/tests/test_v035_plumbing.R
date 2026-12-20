# =============================================================================
# choice_model/tests/test_v035_plumbing.R
# Fast unit & stop-rule verification suite for PROMPT Core v0.3.5 plumbing:
#   1. Parameter defaults & strict validation guards (00_params.R)
#   2. E1 nonworker freeze & unmatched self-employed freeze (11_employer_offers.R)
#   3. E2 unmatched private donor imputation (dw_only, dw_and_p0, hierarchy, unknown NOEMP, P0_override)
#   4. E3 room-based OASDI cap-crossing proration (2025/2026 cap bridge $176,050/$180k/$184.5k,
#      below-cap identity at mtr=0/0.05/0.25/NA, E3a vs E3b holder2_mtr separation, PO S12 guard, path_lines)
#   5. E4 persistence recursion (r=0, exact zero-shock guard, 1-r^t, r^(t-3)*(1-r^3), freezes,
#      validation guards, data.table dW_in scoping safety)
#   6. Opus B4 & Codex #3 cross-implementation + outer-loop consistency: real eo_scenario() pass vs
#      inert mbi_offer_dv() with f1/f2 offers, positive gains, shuffled keys, nonzero price feedback,
#      and converged outer-loop state consistency
#   7. 21_v03_heldout.R:60 SM1S/SM2S pure Silver shock (zero net Silver -> 0 shock, ESI untouched)
#   8. MBI mbi_stable_sum gating & Neumaier stable summation conservation (< 1e-13 M)
# Run: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_v035_plumbing.R
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_v025.R")

ok <- function(cond, msg) {
  if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE)
  cat("ok  ", msg, "\n")
}
near <- function(a, b, tol = 1e-12) isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = tol, check.attributes = FALSE))
errs <- function(expr) inherits(tryCatch({ force(expr); NULL }, error = function(e) e), "error")

# =============================================================================
# 1. Parameter defaults & validation guards
# =============================================================================
p0 <- cm_params()
ok(identical(p0$offer_nonworker_freeze, FALSE), "params: offer_nonworker_freeze defaults FALSE")
ok(is.null(p0$offer_selfemp_freeze), "params: offer_selfemp_freeze defaults NULL")
ok(identical(p0$offer_unmatched_priv_impute, "none"), "params: offer_unmatched_priv_impute defaults 'none'")
ok(is.null(p0$offer_persistence_r), "params: offer_persistence_r defaults NULL")
ok(is.null(p0$offer_outer_tol), "params: offer_outer_tol defaults NULL")
ok(identical(p0$offer_outer_maxit, 100L), "params: offer_outer_maxit defaults 100L")
ok(identical(p0$ledger_oasdi_cap_prorate, FALSE), "params: ledger_oasdi_cap_prorate defaults FALSE")
ok(identical(p0$ledger_holder2_mtr, FALSE), "params: ledger_holder2_mtr defaults FALSE")
ok(identical(p0$mbi_stable_sum, FALSE), "params: mbi_stable_sum defaults FALSE")

# Normalization & valid values
ok(identical(cm_params(offer_unmatched_priv_impute = FALSE)$offer_unmatched_priv_impute, "none"), "params: impute FALSE -> 'none'")
ok(identical(cm_params(offer_unmatched_priv_impute = TRUE)$offer_unmatched_priv_impute, "dw_and_p0"), "params: impute TRUE -> 'dw_and_p0'")
ok(identical(cm_params(offer_unmatched_priv_impute = "dw_only")$offer_unmatched_priv_impute, "dw_only"), "params: impute 'dw_only' accepted")
for (sf in c("all", "inc", "uninc")) {
  ok(identical(cm_params(offer_selfemp_freeze = sf)$offer_selfemp_freeze, sf), sprintf("params: selfemp_freeze '%s' accepted", sf))
}
r_vec <- c(lt25 = 0.87, s25_99 = 0.89, s100_999 = 0.92, s1000p = 0.94)
ok(identical(cm_params(offer_persistence_r = 0)$offer_persistence_r, 0), "params: offer_persistence_r = 0 accepted")
ok(identical(cm_params(offer_persistence_r = 0.9339877846)$offer_persistence_r, 0.9339877846), "params: scalar r accepted")
ok(identical(cm_params(offer_persistence_r = r_vec)$offer_persistence_r, r_vec), "params: named 4-vector r accepted")
ok(identical(cm_params(offer_outer_tol = 1e-8, offer_outer_maxit = 50)$offer_outer_maxit, 50L), "params: outer_tol & outer_maxit accepted")
ok(identical(cm_params(ledger_holder2_mtr = TRUE, mbi_stable_sum = TRUE)$mbi_stable_sum, TRUE), "params: ledger_holder2_mtr & mbi_stable_sum TRUE accepted")

# Invalid values rejected
ok(errs(cm_params(offer_nonworker_freeze = NA)), "params: NA offer_nonworker_freeze rejected")
ok(errs(cm_params(offer_selfemp_freeze = "other")), "params: invalid offer_selfemp_freeze rejected")
ok(errs(cm_params(offer_unmatched_priv_impute = "bad")), "params: invalid offer_unmatched_priv_impute rejected")
ok(errs(cm_params(offer_persistence_r = -0.01)), "params: negative offer_persistence_r rejected")
ok(errs(cm_params(offer_persistence_r = 1.0)), "params: offer_persistence_r == 1 rejected")
ok(errs(cm_params(offer_persistence_r = c(lt25 = 0.5, s25_99 = 0.5))), "params: wrong-length vector r rejected")
ok(errs(cm_params(offer_persistence_r = c(a = 0.5, b = 0.5, c = 0.5, d = 0.5))), "params: wrong-names vector r rejected")
ok(errs(cm_params(offer_outer_tol = 0)), "params: zero offer_outer_tol rejected")
ok(errs(cm_params(offer_outer_tol = -1e-8)), "params: negative offer_outer_tol rejected")
ok(errs(cm_params(offer_outer_maxit = 0)), "params: zero offer_outer_maxit rejected")
ok(errs(cm_params(offer_outer_maxit = 2.5)), "params: non-integer offer_outer_maxit rejected")
ok(errs(cm_params(ledger_oasdi_cap_prorate = NA)), "params: NA ledger_oasdi_cap_prorate rejected")
ok(errs(cm_params(ledger_holder2_mtr = NA)), "params: NA ledger_holder2_mtr rejected")
ok(errs(cm_params(mbi_stable_sum = NA)), "params: NA mbi_stable_sum rejected")

# Raw NOEMP mapping before matched firm_size overwrite
ok(identical(eo_raw_noemp_size(c(1L, 2L, 3L, 4L, 5L, 6L, 0L, NA_integer_, -1L)),
             c("lt25", "lt25", "s25_99", "s100_999", "s100_999", "s1000p", NA_character_, NA_character_, NA_character_)),
   "raw_noemp_size: maps 1:2->lt25, 3->s25_99, 4:5->s100_999, 6->s1000p, else NA")

# =============================================================================
# 2. E1 nonworker freeze & unmatched self-employed freeze
# =============================================================================
firms_e1 <- list(
  workers = data.table(
    pid = c(1L, 2L, 3L, 4L, 12L, 13L),
    size_id = c(1L, 2L, 3L, 4L, 1L, 2L),
    size = c("lt25", "s25_99", "s100_999", "s1000p", "lt25", "s25_99"),
    private = c(TRUE, FALSE, TRUE, TRUE, TRUE, FALSE),
    P0 = c(0.55, 0.90, 0.85, 0.95, 0.45, 0.88)
  ),
  M = Matrix::Matrix(0, 6L, 6L, sparse = TRUE),
  M_equal = Matrix::Matrix(0, 6L, 6L, sparse = TRUE)
)
h_e1 <- data.table(
  src = "s", row = 1:11, pid = 1:11, wgt = rep(1000, 11), wtp_w = rep(500, 11),
  NOEMP = c(1L, 3L, 4L, 6L, 0L, 0L, 0L, 0L, 0L, 1L, 1L),
  PEIO1COW = c(4L, 1L, 0L, 6L, 0L, 0L, 0L, 0L, 8L, 6L, 7L),
  PEMLR = c(1L, 1L, 5L, 1L, 5L, 6L, 7L, 1L, 7L, 1L, 1L),
  cell = "all", sgrp = "exp", wage = "mid", P0 = rep(0.60, 11)
)
nh_e1 <- data.table(
  src = "s", row = 101:105, pid = c(12L, 13L, 20L, 21L, 22L), wgt = rep(1000, 5), wtp_w = rep(500, 5),
  NOEMP = c(1L, 3L, 0L, 1L, 1L),
  PEIO1COW = c(4L, 1L, 0L, 6L, 7L),
  PEMLR = c(1L, 1L, 5L, 1L, 1L),
  cell = "all", sgrp = "exp", wage = "mid", P0 = rep(0.40, 5)
)
kappa_test <- c(lt25 = 4e-4, s25_99 = 4e-4, s100_999 = 5e-4, s1000p = 3e-4)
dW_neg <- rep(-1500, nrow(h_e1))
dWn_pos <- rep(1500, nrow(nh_e1))

r_e0 <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                          prm = cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = FALSE), kappa = kappa_test)
r_e1 <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                          prm = cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), kappa = kappa_test)

ok(all(r_e0$holders$d[5:7] > 0), "E1: unmatched COW=0 PEMLR 5:7 respond when offer_nonworker_freeze = FALSE")
ok(all(r_e1$holders$d[5:7] == 0) && all(r_e1$holders$P_eff[5:7] == r_e1$holders$P0[5:7]),
   "E1: unmatched COW=0 PEMLR 5:7 frozen (d=0, P_eff=P0) when offer_nonworker_freeze = TRUE")
ok(r_e1$gainers$g[3] == 0 && r_e1$gainers$P_eff[3] == r_e1$gainers$P0[3], "E1: unmatched COW=0 PEMLR 5 gainer frozen (g=0)")
ok(r_e1$holders$d[2] == 0 && r_e1$gainers$g[2] == 0, "E1: matched public worker still frozen by offer_public_freeze")
ok(near(r_e1$holders$d[c(1, 3, 4, 8, 9, 10, 11)], r_e0$holders$d[c(1, 3, 4, 8, 9, 10, 11)]),
   "E1: matched rows (incl. matched COW=0 PEMLR=5), COW=0 PEMLR=1, COW=8, COW=6/7 untouched")

r_se_all <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = cm_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "all"), kappa = kappa_test)
r_se_inc <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = cm_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "inc"), kappa = kappa_test)
r_se_un  <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = cm_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "uninc"), kappa = kappa_test)
ok(r_se_all$holders$d[4] > 0 && r_se_all$holders$d[10] == 0 && r_se_all$holders$d[11] == 0 &&
   r_se_all$gainers$g[4] == 0 && r_se_all$gainers$g[5] == 0,
   "selfemp 'all': freezes unmatched COW 6/7 holders & gainers, leaves matched COW 6 active")
ok(r_se_inc$holders$d[10] == 0 && r_se_inc$holders$d[11] > 0 && r_se_inc$gainers$g[4] == 0 && r_se_inc$gainers$g[5] > 0,
   "selfemp 'inc': freezes only unmatched COW 6")
ok(r_se_un$holders$d[10] > 0 && r_se_un$holders$d[11] == 0 && r_se_un$gainers$g[4] > 0 && r_se_un$gainers$g[5] == 0,
   "selfemp 'uninc': freezes only unmatched COW 7")

# =============================================================================
# 3. E2 unmatched private donor imputation
# =============================================================================
firms_e2 <- list(
  workers = data.table(
    pid = 1:9,
    size_id = c(rep(1L, 6), 2L, 2L, 3L),
    size = c(rep("lt25", 6), "s25_99", "s25_99", "s100_999"),
    private = rep(TRUE, 9),
    P0 = c(0.50, 0.70, 0.80, 0.80, 0.40, 0.40, 0.75, 0.75, 0.90)
  ),
  M = Matrix::Matrix(0, 9L, 9L, sparse = TRUE),
  M_equal = Matrix::Matrix(0, 9L, 9L, sparse = TRUE)
)
M_before <- firms_e2$M
h_e2 <- data.table(
  src = "s", row = 1:15, pid = c(1:9, 101:106),
  wgt = c(1, 3, 1, 1, 2, 2, 1, 1, 1, rep(5, 6)),
  wtp_w = rep(1, 15),
  NOEMP = c(rep(1L, 6), 3L, 3L, 4L, 1L, 2L, 1L, 4L, 0L, 1L),
  PEIO1COW = c(rep(4L, 9), 4L, 5L, 4L, 4L, 4L, 1L),
  PEMLR = rep(1L, 15),
  sgrp = c(rep("exp", 4), "non", "non", "exp", "exp", "exp", "exp", "exp", "non", "exp", "exp", "exp"),
  wage = c("low", "low", "high", "high", "mid", "mid", "low", "low", "low", "low", "mid", "high", "low", "low", "low"),
  cell = "all", P0 = rep(0.55, 15)
)
dW_e2 <- c(-100, -400, -600, -600, -900, -900, -200, -200, -300, -10, -20, -30, -40, -50, -60)

prm_e2_dw <- cm_params(offer_unmatched_priv_impute = "dw_only", offer_min_cell_n = 2L)
prm_e2_both <- cm_params(offer_unmatched_priv_impute = "dw_and_p0", offer_min_cell_n = 2L)
r_dw <- eo_offer_response(h_e2, NULL, dW_e2, NULL, firms = firms_e2, prm = prm_e2_dw, kappa = kappa_test)
r_both <- eo_offer_response(h_e2, NULL, dW_e2, NULL, firms = firms_e2, prm = prm_e2_both, kappa = kappa_test)

exp_l2_dw <- (1 * (-100) + 3 * (-400) + 1 * (-600) + 1 * (-600)) / 6
exp_l2_p0 <- (1 * 0.50 + 3 * 0.70 + 1 * 0.80 + 1 * 0.80) / 6

ok(near(r_dw$holders$dWbar[10], -325) && near(r_dw$holders$P0[10], 0.55), "E2 dw_only: level-1 dWbar imputed, P0 unchanged")
ok(near(r_both$holders$dWbar[10], -325) && near(r_both$holders$P0[10], 0.65), "E2 dw_and_p0: level-1 dWbar & P0 imputed (worker-weighted)")
ok(near(r_both$holders$dWbar[11], exp_l2_dw) && near(r_both$holders$P0[11], exp_l2_p0), "E2 fallback: drops wage to (raw_noemp_size, sgrp)")
ok(near(r_both$holders$dWbar[12], -900) && near(r_both$holders$P0[12], 0.40), "E2 fallback: non-expansion cell matches (lt25, non)")
ok(near(r_both$holders$dWbar[13], -40) && near(r_both$holders$P0[13], 0.55), "E2 min_n: unsupported size cell retains legacy dWbar & P0")
ok(is.na(r_both$holders$raw_noemp_size[14]) && near(r_both$holders$dWbar[14], -50) && near(r_both$holders$P0[14], 0.55),
   "E2 unknown NOEMP: excluded BEFORE lt25 fallback, retains legacy dWbar & P0")
ok(near(r_both$holders$dWbar[15], -60) && near(r_both$holders$P0[15], 0.55), "E2 scope: non-private COW=1 untouched")
ok(near(r_both$holders$dWbar[1:9], dW_e2[1:9]) && identical(firms_e2$M, M_before), "E2: matched donors & firms$M completely untouched")

firms_e2_y2 <- firms_e2
firms_e2_y2$workers <- copy(firms_e2$workers)[, P0 := pmin(P0 + 0.05, 0.99)]
r_y2 <- eo_offer_response(h_e2, NULL, dW_e2 * 0.5, NULL, firms = firms_e2_y2, prm = prm_e2_both, kappa = kappa_test,
                          P0_override = r_both$P0_state)
ok(near(r_y2$holders$P0, r_both$holders$P0), "E2 P0_override: imputed & matched P0 stay fixed across years")

# =============================================================================
# 4. E3 room-based OASDI cap-crossing proration (2025/2026 cap bridge & E3a/E3b)
# =============================================================================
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
prm_pt <- cm_params(esi_passthrough = TRUE, esi_passthrough_oasdi_cap = TRUE)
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
g26 <- cm_params()$esi_prem_growth_2026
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
F_lo <- list(fam = list(mem = mem_lo, hiu = data.frame(n_mod = 2L, W = 2e6, pid1 = 1L, pid2 = 2L), held_constant = held_e3))
fp_mix <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts))
fp_mix[, c("UN", "S12", "EF2")] <- c(0.3, 0.4, 0.3)
ev_lo <- list(sP = cbind(ESI = 0.5, UN = 0.5, MCD = 0), fP = fp_mix)
mt_lo <- ledger_mtr(S_lo, F_lo)

st_leg0 <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, cm_params(), g26, mt_lo, budget_split = FALSE)
st_pr_only <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, cm_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE), g26, mt_lo, budget_split = TRUE)
st_e3a <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, cm_params(ledger_holder2_mtr = TRUE, ledger_oasdi_cap_prorate = FALSE), g26, mt_lo, budget_split = FALSE)
st_e3b <- ledger_esi_tax_state(S_lo, F_lo, ev_lo, cm_params(ledger_esi_budget_split = TRUE, ledger_holder2_mtr = TRUE, ledger_oasdi_cap_prorate = TRUE), g26, mt_lo, budget_split = TRUE)
ok(near(st_pr_only$tax_parts_B["total", ], st_leg0$tax_parts_B["total", ], tol = 1e-14),
   "E3 separation: prorate=TRUE with holder2_mtr=FALSE reproduces legacy identically below cap even with different holder-2 MTR")
ok(st_e3a$tax_parts_B["total", "employer"] < st_leg0$tax_parts_B["total", "employer"] &&
   near(st_e3a$tax_parts_B["total", ], st_e3b$tax_parts_B["total", ], tol = 1e-14),
   "E3a vs E3b: holder2_mtr=TRUE shifts EF2 & S12 holder-2 onto 0.15 MTR, matching E3b identically below cap")

# PO employer-access S12 guard with holder2_mtr = TRUE
ev_po_s12 <- ev_lo
fpub_s12 <- matrix(0, 1L, length(PO_FESI), dimnames = list(NULL, PO_FESI)); fpub_s12[1L, "S12"] <- 0.1
ev_po_s12$po <- list(esi = list(q_esi = 0.9, s_pub = 0, f_pub = fpub_s12))
ok(errs(ledger_esi_tax_state(S_lo, F_lo, ev_po_s12, cm_params(ledger_holder2_mtr = TRUE), g26, mt_lo, budget_split = FALSE)),
   "E3 PO guard: ledger_holder2_mtr=TRUE refuses ambiguous PO employer-access S12/SPO12 split")
ok(!errs(ledger_esi_tax_state(S_lo, F_lo, ev_po_s12, cm_params(ledger_holder2_mtr = FALSE, ledger_oasdi_cap_prorate = TRUE), g26, mt_lo, budget_split = TRUE)),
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
F_e3 <- list(fam = list(mem = mem_e3, hiu = data.frame(n_mod = 2L, W = 2e6, pid1 = 1L, pid2 = 2L), held_constant = held_e3))
mk_ev <- function(ps, pf) {
  fp <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts))
  fp[, c("UN", "S12")] <- c(1 - pf, pf)
  list(sP = cbind(ESI = ps, UN = 1 - ps, MCD = 0), fP = fp)
}
eb_e3 <- mk_ev(0.8, 0.9); nd_e3 <- mk_ev(0.5, 0.6); es_e3 <- mk_ev(0.2, 0.3)
prm_e3 <- cm_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = TRUE)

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

prm_leg_sp <- cm_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = FALSE, ledger_holder2_mtr = FALSE)
st_leg <- ledger_esi_tax_state(S_e3, F_e3, es_e3, prm_leg_sp, g26, ledger_mtr(S_e3, F_e3), budget_split = TRUE)
st_dir <- ledger_esi_state(S_e3, F_e3, es_e3, 0.2545, 0.2545, growth = g26, budget_split = TRUE,
                           wages_s = 180000, wages_h = 180000, prorate = FALSE, holder2_mtr = FALSE)
ok(identical(st_leg$tax_parts_B, st_dir$tax_parts_B), "E3 legacy: prorate=FALSE & holder2_mtr=FALSE preserves legacy budget_split bit-identically")

# =============================================================================
# 5. E4 persistence recursion closed-form identities & guards
# =============================================================================
r_w <- 0.9339877846
prm_stat <- cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_persistence_r = NULL)
prm_r0   <- cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_persistence_r = 0)
prm_rw   <- cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_persistence_r = r_w)
prm_rvec <- cm_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_persistence_r = r_vec)

# 5a. r = 0 equals static < 1e-12
resp_stat <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_stat, kappa = kappa_test)
resp_r0   <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_r0, kappa = kappa_test)
ok(max(abs(resp_r0$holders$d - resp_stat$holders$d)) < 1e-12 &&
   max(abs(resp_r0$gainers$g - resp_stat$gainers$g)) < 1e-12 &&
   max(abs(resp_r0$holders$P_eff - resp_stat$holders$P_eff)) < 1e-12,
   "E4 r=0: equals static (offer_persistence_r = NULL) to < 1e-12")

# 5b. Exact zero-shock guard under E4 (no 1.11e-16 plogis(qlogis(P0)) round-trip drift!)
firms_rt <- copy(firms_e1)
firms_rt$workers <- copy(firms_e1$workers)[, P0 := c(0.73, 0.91, 0.83, 0.97, 0.37, 0.89)]
# Verify round-trip drift actually exists in IEEE 754 for these P0 values:
ok(max(abs(plogis(qlogis(firms_rt$workers$P0)) - firms_rt$workers$P0)) > 0,
   "E4 zero-shock setup: chosen P0 values exhibit nonzero IEEE-754 plogis(qlogis(P0)) round-trip drift")
P_prev_z <- NULL; P0_z <- NULL; max_z <- 0
for (t in 1:10) {
  rz <- eo_offer_response(h_e1, nh_e1, numeric(nrow(h_e1)), numeric(nrow(nh_e1)),
                          firms = firms_rt, prm = prm_r0, kappa = kappa_test, P_prev = P_prev_z, P0_override = P0_z)
  max_z <- max(max_z, abs(rz$holders$d), abs(rz$gainers$g), abs(rz$holders$P_eff - rz$holders$P0), abs(rz$gainers$P_eff - rz$gainers$P0))
  P_prev_z <- rz$P_state; if (is.null(P0_z)) P0_z <- rz$P0_state
}
ok(max_z == 0, "E4 zero-shock guard: exact bit-for-bit 0.00 drift (d=0, g=0, P_eff==P0) across t=1..10")

# 5c. Validation guards (missing h/nh state components, firms=NULL with persistence, offers=none in path, dW_in scoping)
ok(errs(eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = NULL, prm = prm_rw, kappa = 4e-4)),
   "E4 guard: offer_persistence_r refused when firms is NULL")
ok(errs(eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_rw, kappa = kappa_test,
                          P_prev = list(h = resp_r0$P_state$h, nh = NULL))),
   "E4 guard: missing P_prev$nh rejected when gainers are present")
ok(errs(eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_rw, kappa = kappa_test,
                          P_prev = list(h = NULL, nh = resp_r0$P_state$nh))),
   "E4 guard: missing P_prev$h rejected")
ok(errs(eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_rw, kappa = kappa_test,
                          P0_override = list(h = resp_r0$P0_state$h, nh = NULL))),
   "E4 guard: missing P0_override$nh rejected when gainers are present")
ok(errs(eo_persistence_path(structure(list(prm = prm_rw), class = "base_cal"), list(offers = list(mode = "none")))),
   "E4 guard: eo_persistence_path() refuses offers$mode == 'none'")

# Data.table dW_in scoping safety: pre-existing dW column on h must NOT shadow dW_in argument
h_shadow <- copy(h_e1)[, dW := 999999]
r_sh <- eo_offer_response(h_shadow, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_stat, kappa = kappa_test)
ok(near(r_sh$holders$d, resp_stat$holders$d), "scoping: eo_offer_response uses dW_in even when h carries a dW column")
dp_clean <- eo_drop_probs(eo_firm_rates(copy(h_e1), firms_e1), dW_neg, kappa_test, firm_dw = dW_neg)
dp_sh    <- eo_drop_probs(eo_firm_rates(copy(h_shadow), firms_e1), dW_neg, kappa_test, firm_dw = dW_neg)
ok(near(dp_sh$dW, dW_neg) && identical(dp_sh$d, dp_clean$d), "scoping: eo_drop_probs uses dW_in even when h carries a dW column")

# 5d. Fixed-price permanent shock -> (P_eff_t - P0) / (P* - P0) == 1 - r^t to < 1e-12 (scalar & 4-vector r)
for (nm in c("scalar_rw", "vector_r")) {
  pr <- if (nm == "scalar_rw") prm_rw else prm_rvec
  P_prev_p <- NULL; P0_p <- NULL
  max_err_perm <- 0; all_in_01 <- TRUE; freezes_ok <- TRUE
  for (t in 1:10) {
    rp <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = pr, kappa = kappa_test,
                            P_prev = P_prev_p, P0_override = P0_p)
    hd <- rp$holders; nhp <- rp$gainers
    all_in_01 <- all_in_01 && all(hd$P_eff > 0 & hd$P_eff < 1) && all(nhp$P_eff > 0 & nhp$P_eff < 1)
    freezes_ok <- freezes_ok && all(hd$d[c(2, 5:7)] == 0) && all(hd$P_eff[c(2, 5:7)] == hd$P0[c(2, 5:7)]) &&
      all(nhp$g[c(2, 3)] == 0) && all(nhp$P_eff[c(2, 3)] == nhp$P0[c(2, 3)])
    act_h <- setdiff(seq_len(nrow(hd)), c(2, 5:7))
    act_nh <- setdiff(seq_len(nrow(nhp)), c(2, 3))
    rh <- eo_worker_r(pr$offer_persistence_r, hd$firm_size)[act_h]
    rnh <- eo_worker_r(pr$offer_persistence_r, nhp$firm_size)[act_nh]
    err_h <- max(abs((hd$P_eff[act_h] - hd$P0[act_h]) / (hd$P1[act_h] - hd$P0[act_h]) - (1 - rh^t)))
    err_nh <- max(abs((nhp$P_eff[act_nh] - nhp$P0[act_nh]) / (nhp$P1[act_nh] - nhp$P0[act_nh]) - (1 - rnh^t)))
    max_err_perm <- max(max_err_perm, err_h, err_nh)
    P_prev_p <- rp$P_state; if (is.null(P0_p)) P0_p <- rp$P0_state
  }
  ok(max_err_perm < 1e-12 && all_in_01 && freezes_ok,
     sprintf("E4 permanent (%s): matches 1 - r^t to %.2e (< 1e-12), P_eff in (0,1), freezes hold t=1..10", nm, max_err_perm))
}

# 5e. Fixed-price temporary shock (policy_years = 3): post-expiry t=4..10 matches r^(t-3)*(1-r^3) < 1e-12
P_prev_t <- NULL; P0_t <- NULL; Pstar_h <- NULL; Pstar_nh <- NULL
max_err_tmp <- 0
for (t in 1:10) {
  dw_t <- if (t <= 3L) dW_neg else numeric(nrow(h_e1))
  dwn_t <- if (t <= 3L) dWn_pos else numeric(nrow(nh_e1))
  rt <- eo_offer_response(h_e1, nh_e1, dw_t, dwn_t, firms = firms_e1, prm = prm_rw, kappa = kappa_test,
                          P_prev = P_prev_t, P0_override = P0_t)
  hd <- rt$holders; nhp <- rt$gainers
  if (t == 1L) { Pstar_h <- hd$P1; Pstar_nh <- nhp$P1 }
  act_h <- setdiff(seq_len(nrow(hd)), c(2, 5:7))
  act_nh <- setdiff(seq_len(nrow(nhp)), c(2, 3))
  target_share <- if (t <= 3L) (1 - r_w^t) else (r_w^(t - 3L) * (1 - r_w^3L))
  err_h <- max(abs((hd$P_eff[act_h] - hd$P0[act_h]) / (Pstar_h[act_h] - hd$P0[act_h]) - target_share))
  err_nh <- max(abs((nhp$P_eff[act_nh] - nhp$P0[act_nh]) / (Pstar_nh[act_nh] - nhp$P0[act_nh]) - target_share))
  max_err_tmp <- max(max_err_tmp, err_h, err_nh)
  P_prev_t <- rt$P_state; if (is.null(P0_t)) P0_t <- rt$P0_state
}
ok(max_err_tmp < 1e-12, sprintf("E4 temp (policy_years=3): post-expiry matches r^(t-3)*(1-r^3) to %.2e (< 1e-12)", max_err_tmp))

# =============================================================================
# 6. Opus B4 & Codex #3: Real eo_scenario() pass vs inert mbi_offer_dv() WITH
#    f1/f2 offers, positive gains, shuffled keys, nonzero price feedback, AND
#    outer-loop convergence state consistency
# =============================================================================
set.seed(2026035L)
ns <- 8L; n_draws <- 8L
scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_en <- scheds$enhanced

# Synthetic singles (pids 1..8: 6 holders, 2 gainers)
d_s <- data.table(
  pid = 1:ns, wgt = rep(1000, ns), A_AGE = c(30, 40, 50, 58, 60, 45, 35, 56),
  GESTFIPS = rep(6L, ns), tax_unit_size = rep(1L, ns),
  fpl = c(200, 250, 300, 180, 220, 350, 190, 260),
  fpl_proj = c(200, 250, 300, 180, 220, 350, 190, 260),
  fpl_proj_base = c(200, 250, 300, 180, 220, 350, 190, 260),
  magi = c(30000, 38000, 46000, 27000, 33000, 54000, 29000, 40000),
  magi_proj = c(30000, 38000, 46000, 27000, 33000, 54000, 29000, 40000),
  income = c(26000, 32000, 39000, 24000, 29000, 45000, 25000, 34000),
  mtr = rep(0.22, ns), WSAL_VAL = c(30000, 38000, 46000, 0, 33000, 54000, 29000, 0),
  bench_own = rep(6500, ns), bench_share = rep(1, ns),
  elig_esi = c(rep(TRUE, 6), FALSE, FALSE), esi_own = c(rep(TRUE, 6), FALSE, FALSE),
  NOW_OWNGRP = c(rep(1L, 6), 0L, 0L),
  affordable_esi = rep(FALSE, ns), medicaid_chip_elig_rules = rep(FALSE, ns),
  esi_ee_s = rep(1526, ns), esi_er_s = rep(8358, ns), esi_tot_s = rep(9884, ns),
  esi_cost_post = rep(1526 * (1 - 0.22), ns),
  elig_mcd = rep(FALSE, ns), elig_mkt = rep(TRUE, ns), lawful_present = rep(TRUE, ns),
  ptc_base_elig = rep(TRUE, ns), ptc_barred = rep(FALSE, ns), ptc_reporter = rep(FALSE, ns),
  NOEMP = c(1L, 1L, 3L, 0L, 1L, 4L, 1L, 0L),
  PEIO1COW = c(4L, 4L, 1L, 0L, 4L, 4L, 4L, 0L),
  PEMLR = c(1L, 1L, 1L, 5L, 1L, 1L, 1L, 6L),
  A_MJIND = rep(5L, ns),
  cov_esi_adj = c(rep(1L, 6), 0L, 0L), cov_medicaid_adj = rep(0L, ns),
  obs = c(rep("ESI", 6), "MKT", "UN")
)
P_draw <- matrix(1 / n_draws, ns, n_draws)
S_draw <- matrix(seq(200, 3000, length.out = n_draws), ns, n_draws, byrow = TRUE)
mk_o <- function(frac) frac * S_draw
O_list <- list(ESI = mk_o(0.15), MCD = mk_o(0.03), B = mk_o(0.40), S = mk_o(0.30),
               S73 = mk_o(0.27), S87 = mk_o(0.13), S94 = mk_o(0.06), G = mk_o(0.20), UN = mk_o(0.35))
mom_s <- list(
  P = P_draw, O = O_list,
  plan = lapply(O_list[c("ESI", "B", "S", "S73", "S87", "S94", "G")], function(O) list(e = rowMeans(O), v = rep(0, ns))),
  un = list(e = rowMeans(O_list$UN), v = rep(0, ns)),
  mcd = list(e = rowMeans(O_list$MCD), v = rep(0, ns))
)
cal_s <- list(cells = list(ESI = rep("c", ns), MCD = rep("c", ns), MKT = rep("c", ns), OFF = rep("c", ns)),
              delta = list(ESI = c(c = 0), MCD = c(c = 0), MKT = c(c = 0), OFF = c(c = 0)),
              tau = c(B = 0, S = 0, G = 0))
S_b4 <- list(d = d_s, sg = list(d = d_s, P = P_draw, S = S_draw), mom = mom_s, cal = cal_s,
             ca = list(B = rep(1200, ns), S = rep(1800, ns), S73 = rep(1900, ns), S87 = rep(2200, ns), S94 = rep(2400, ns), G = rep(2300, ns)))
S_b4_g <- copy(S_b4); S_b4_g$d <- copy(d_s)[, elig_esi := TRUE]

# Synthetic 3-HIU families WITH real f1 AND f2 offers + f1/f2 gainers!
# HIU 1: 2 adults, BOTH have offers (pid 101 f1 holder, pid 102 f2 holder)
# HIU 2: 2 adults, f1 has offer (pid 103 f1 holder), f2 is gainer (pid 104 f2 gainer)
# HIU 3: 2 adults, f1 is gainer (pid 105 f1 gainer), f2 has no offer (pid 106)
mem_f <- data.table(
  pid = 101:106, h = c(1L, 1L, 2L, 2L, 3L, 3L), wgt = rep(1000, 6),
  A_AGE = c(40L, 38L, 45L, 43L, 36L, 35L), GESTFIPS = rep(6L, 6),
  pub = rep(FALSE, 6), lawful = rep(TRUE, 6), on_plan = rep(TRUE, 6),
  is_head = rep(TRUE, 6),
  is_o1 = c(TRUE, FALSE, TRUE, FALSE, FALSE, FALSE),
  is_o2 = c(FALSE, TRUE, FALSE, FALSE, FALSE, FALSE),
  offer = c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
  policyholder = c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
  ptc_barred = rep(FALSE, 6), ptc_elig_m = rep(TRUE, 6), rate_w = rep(1.2, 6),
  medicaid_chip_elig_rules = rep(FALSE, 6),
  NOEMP = c(1L, 3L, 4L, 1L, 3L, 1L), PEIO1COW = c(4L, 4L, 4L, 4L, 4L, 4L),
  PEMLR = rep(1L, 6), A_MJIND = rep(5L, 6), WSAL_VAL = rep(35000, 6),
  cov_esi_adj = c(1L, 1L, 1L, 0L, 0L, 0L), cov_medicaid_adj = rep(0L, 6)
)
hiu_f <- data.table(
  h = 1:3, hiu_id = 1:3, n_mod = c(2L, 2L, 2L), n_on = c(2L, 2L, 2L), n_off = c(2L, 2L, 2L),
  n_pub = c(0L, 0L, 0L), n_unlawful = c(0L, 0L, 0L),
  split_ok = c(FALSE, FALSE, FALSE), has_pubkid = c(FALSE, FALSE, FALSE),
  pub_not_o1 = c(FALSE, FALSE, FALSE), pub_not_o2 = c(FALSE, FALSE, FALSE), pub_not_o12 = c(FALSE, FALSE, FALSE),
  n_on_x1 = c(1L, 1L, 1L), n_on_x2 = c(1L, 1L, 1L),
  W = c(2000, 2000, 2000), GESTFIPS = c(6L, 6L, 6L),
  fpl = c(260, 240, 220), fpl_proj = c(260, 240, 220), fpl_proj_base = c(260, 240, 220),
  magi = c(55000, 50000, 46000), magi_proj = c(55000, 50000, 46000),
  income = c(48000, 44000, 40000), eq_scale = c(sqrt(2), sqrt(2), sqrt(2)), base21 = c(5200, 5200, 5200),
  rate_on = c(2.4, 2.4, 2.4), rate_off = c(2.4, 2.4, 2.4), rate_elig = c(2.4, 2.4, 2.4),
  rate_on_x1 = c(1.2, 1.2, 1.2), rate_on_x2 = c(1.2, 1.2, 1.2),
  rate_elig_x1 = c(1.2, 1.2, 1.2), rate_elig_x2 = c(1.2, 1.2, 1.2),
  elig_x1 = c(TRUE, TRUE, TRUE), elig_x2 = c(TRUE, TRUE, TRUE),
  ptc_base_elig = c(TRUE, TRUE, TRUE), ptc_barred = c(FALSE, FALSE, FALSE), ptc_reporter = c(FALSE, FALSE, FALSE),
  offer1 = c(TRUE, TRUE, FALSE), offer2 = c(TRUE, FALSE, FALSE),
  pid1 = c(101L, 103L, NA_integer_), pid2 = c(102L, NA_integer_, NA_integer_),
  mtr1 = c(0.22, 0.22, 0.22), mtr2 = c(0.22, 0.22, 0.22),
  esi_ee_s1 = c(1526, 1526, 1526), esi_ee_s2 = c(1526, 1526, 1526),
  esi_ee_f1 = c(7261, 7261, 7261), esi_ee_f2 = c(7261, 7261, 7261),
  obs = c("EF1", "EF1", "mS"), offer_imputed = c(FALSE, FALSE, FALSE)
)
Sp_f <- matrix(seq(400, 5000, length.out = n_draws), 3L, n_draws, byrow = TRUE)
mom_f_keys <- unique(c(fm_alts, "mS73", "mS87", "mS94", "SM1S73", "SM1S87", "SM1S94", "SM2S73", "SM2S87", "SM2S94"))
# Differentiate OOP fractions across ESI / MKT / UN so WTP for ESI is substantial and positive
mom_f <- stats::setNames(lapply(mom_f_keys, function(a) {
  fr <- if (substr(a, 1, 1) %in% c("E", "S") && !startsWith(a, "SM")) 0.14 else if (a == "UN") 0.38 else 0.28
  list(O = fr * Sp_f, e = rowMeans(fr * Sp_f), v = rep(0, 3L))
}), mom_f_keys)
alpha_f <- matrix(0, length(fm_alts), 5L, dimnames = list(fm_alts, c("ESI", "MKT", "OFF", "PUB", "UN")))
alpha_f["UN", "UN"] <- 1; alpha_f["PUB", "PUB"] <- 1
alpha_f[c("EF1", "EF2", "EPO1", "EPO2", "ECD1", "ECD2", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12"), "ESI"] <- 1
alpha_f[c("mB", "mS", "mG"), "MKT"] <- 1; alpha_f[c("oB", "oS", "oG"), "OFF"] <- 1
alpha_f[c("SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G"), c("ESI", "MKT")] <- 0.5

# Distinct claims across MKT alternatives so shifts in enrollment move R and create nonzero price feedback!
ca_f <- stats::setNames(lapply(mom_f_keys, function(a) c(2600, 3400, 4200)), mom_f_keys)
F_b4 <- list(
  fam = list(mem = mem_f, hiu = hiu_f, Sp = Sp_f),
  mom = mom_f, ca = ca_f,
  tc = fm_type_counts(list(mem = mem_f, hiu = hiu_f)),
  cal = list(shift = matrix(0, 3L, length(fm_alts), dimnames = list(NULL, fm_alts))),
  alpha = alpha_f
)
# Full-offer family universe (pid 104 becomes f2 in HIU 2, pid 105 becomes f1 in HIU 3)
mem_fg <- copy(mem_f)
mem_fg[pid == 104L, `:=`(is_o2 = TRUE, offer = TRUE)]
mem_fg[pid == 105L, `:=`(is_o1 = TRUE, offer = TRUE)]
hiu_fg <- copy(hiu_f)
hiu_fg[h == 2L, `:=`(offer2 = TRUE, pid2 = 104L)]
hiu_fg[h == 3L, `:=`(offer1 = TRUE, pid1 = 105L)]
F_b4_g <- list(
  fam = list(mem = mem_fg, hiu = hiu_fg, Sp = Sp_f),
  mom = mom_f, ca = ca_f,
  tc = fm_type_counts(list(mem = mem_fg, hiu = hiu_fg)),
  cal = list(shift = matrix(0, 3L, length(fm_alts), dimnames = list(NULL, fm_alts))),
  alpha = alpha_f
)

# Write temporary synthetic firms RDS so eo_scenario() loads it through its real code path
firms_b4 <- list(
  workers = data.table(
    pid = c(1L, 2L, 3L, 6L, 7L, 101L, 102L, 103L, 104L, 105L),
    size_id = c(1L, 1L, 2L, 3L, 1L, 1L, 2L, 3L, 1L, 2L),
    size = c("lt25", "lt25", "s25_99", "s100_999", "lt25", "lt25", "s25_99", "s100_999", "lt25", "s25_99"),
    private = c(TRUE, TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE),
    P0 = c(0.60, 0.70, 0.90, 0.85, 0.50, 0.62, 0.78, 0.86, 0.52, 0.68)
  ),
  M = Matrix::Matrix(0, 10L, 10L, sparse = TRUE),
  M_equal = Matrix::Matrix(0, 10L, 10L, sparse = TRUE)
)
firms_tmp <- tempfile(fileext = ".rds")
saveRDS(firms_b4, firms_tmp)
on.exit(unlink(firms_tmp), add = TRUE)

prm_b4_base <- cm_params(utility_form = "2021", real_plans = FALSE, silver_load = FALSE,
                         offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
                         offer_unmatched_priv_impute = "dw_and_p0", offer_min_cell_n = 2L,
                         offer_two_way = TRUE, esi_passthrough = FALSE,
                         synthetic_firms_file = firms_tmp, mbi_on = TRUE, mbi_cobra_retiree = FALSE)
F_b4$probs   <- function(V, A) gnl_probs(V, A, F_b4$alpha, prm_b4_base$mu_family, cm_choice_beta(prm_b4_base))
F_b4_g$probs <- function(V, A) gnl_probs(V, A, F_b4_g$alpha, prm_b4_base$mu_family, cm_choice_beta(prm_b4_base))
V0_b4   <- eo_setup(S_b4, F_b4, prm_b4_base)
V0_b4_g <- eo_setup(S_b4_g, F_b4_g, prm_b4_base)

# Holders: 6 singles (1..6) + 2 f1 holders (101, 103) + 1 f2 holder (102)
h_b4 <- data.table(
  src = c(rep("s", 6), "f1", "f1", "f2"),
  row = c(1:6, 1L, 2L, 1L),
  pid = c(1:6, 101L, 103L, 102L),
  wgt = rep(1000, 9), wtp_w = rep(500, 9),
  NOEMP = c(d_s$NOEMP[1:6], 1L, 4L, 3L),
  PEIO1COW = c(d_s$PEIO1COW[1:6], 4L, 4L, 4L),
  PEMLR = c(d_s$PEMLR[1:6], 1L, 1L, 1L),
  raw_noemp_size = eo_raw_noemp_size(c(d_s$NOEMP[1:6], 1L, 4L, 3L)),
  sgrp = rep("exp", 9), wage = rep("mid", 9), cell = "all", P0 = rep(0.65, 9)
)
# Gainers: 2 singles (7..8) + 1 f2 gainer (104) + 1 f1 gainer (105)
nh_b4 <- data.table(
  src = c("s", "s", "f2", "f1"),
  row = c(7L, 8L, 2L, 3L),
  pid = c(7L, 8L, 104L, 105L),
  wgt = rep(1000, 4), wtp_w = rep(500, 4),
  NOEMP = c(d_s$NOEMP[7:8], 1L, 3L),
  PEIO1COW = c(d_s$PEIO1COW[7:8], 4L, 4L),
  PEMLR = c(d_s$PEMLR[7:8], 1L, 1L),
  raw_noemp_size = eo_raw_noemp_size(c(d_s$NOEMP[7:8], 1L, 3L)),
  sgrp = rep("exp", 4), wage = rep("mid", 4), cell = "all", P0 = rep(0.45, 4)
)
h_b4_r <- eo_firm_rates(copy(h_b4), firms_b4)
gain_b4 <- list(S = S_b4_g, F = F_b4_g, V0 = V0_b4_g, nh = nh_b4)
MS_b4 <- list(elig = d_s$A_AGE >= 55, cost = rep(9000, ns), claims = rep(7500, ns), wrap = rep(0, ns), O = 0.20 * S_draw)
Xh_b4 <- list(S = S_b4, F = F_b4, V0 = V0_b4, MS = MS_b4, MF = NULL)
Xg_b4 <- list(S = S_b4_g, F = F_b4_g, V0 = V0_b4_g, MS = MS_b4, MF = NULL)

e0_b4 <- eval_both(S_b4, F_b4, prm_b4_base, sched_cl, 1)

# 6A. Real eo_scenario() 1-pass vs inert mbi_offer_dv() with f1/f2 offers, positive gains (higher ACA price fac > 1!),
#     AND shuffled P_prev keys under E1, E2, E4 (scalar & vector r)
fac_up <- 1.15  # higher ACA premium -> positive dW -> positive offer gains (g > 0) on both singles and f1/f2!
fac_dn <- 0.85  # lower ACA premium -> negative dW -> positive offer drops (d > 0) on both singles and f1/f2!
for (case in list(
  list(name = "E1+E2_drops_f1f2", fac = fac_dn, r = NULL, use_prev = FALSE, expect_gain = FALSE),
  list(name = "E1+E2+E4_gains_scalar_r_shuffled", fac = fac_up, r = r_w, use_prev = TRUE, expect_gain = TRUE),
  list(name = "E1+E2+E4_drops_vector_r_shuffled", fac = fac_dn, r = r_vec, use_prev = TRUE, expect_gain = FALSE)
)) {
  prm_c <- prm_b4_base; prm_c$offer_persistence_r <- case$r
  B_c <- list(base_cal = list(prm = prm_c, S = S_b4, F = F_b4, V0 = V0_b4),
              prm = prm_c, sched = sched_cl, MS = MS_b4, MF = NULL,
              S = S_b4_g, F = F_b4_g, V0 = V0_b4_g)
  wb_m <- mbi_wtp(B_c, Xh_b4, 1, 0, active = FALSE)
  wb_g_m <- mbi_wtp(B_c, Xg_b4, 1, 0, active = FALSE, targets = nh_b4)
  ord_b4 <- c(which(h_b4_r$src == "s"), which(h_b4_r$src == "f1"), which(h_b4_r$src == "f2"))
  B_c$offers <- list(
    mode = "perm", kappa = kappa_test, h = h_b4_r, firms = firms_b4, gain = gain_b4,
    X = Xg_b4, Xh = Xh_b4, passes = 2L, ord = ord_b4,
    wb = c(wb_m$s[h_b4_r[src == "s", row]], wb_m$f1[h_b4_r[src == "f1", row]], wb_m$f2[h_b4_r[src == "f2", row]]),
    wb_nh = ifelse(nh_b4$src == "s", wb_g_m$s[nh_b4$row], ifelse(nh_b4$src == "f1", wb_g_m$f1[nh_b4$row], wb_g_m$f2[nh_b4$row]))
  )

  # Build shuffled P_prev when requested
  P_prev_c <- NULL
  if (case$use_prev) {
    lp_seed <- eo_scenario(S_b4, F_b4, prm_c, sched_cl, sched_cl, R0 = e0_b4$R, kappa = kappa_test,
                           V0 = V0_b4, h = h_b4, passes = 1L, phi_base = 1, gain = gain_b4)
    # Perturb & shuffle keys to verify keyed lookup handles arbitrary ordering!
    ph <- pmin(pmax(lp_seed$P_state$h * 0.98, 0.05), 0.95)
    pnh <- pmin(pmax(lp_seed$P_state$nh * 1.02, 0.05), 0.95)
    P_prev_c <- list(h = rev(ph), nh = rev(pnh))
  }

  # Run REAL eo_scenario() 1 pass at scenario prices = case$fac (pass 1 evaluates WTP at phi = phi_base,
  # so compare mbi_offer_dv at fac = case$fac against eo_scenario pass 2's solved-price WTP OR at phi_base = 1 vs fac = 1?
  # Even better: pass base_state at phi_base = 1, and shock via sched_en / case$fac!).
  # Actually: mbi_offer_dv(B_c, fac = case$fac, P_mbi = 0, active = FALSE) evaluates wb at 1 and ws at case$fac.
  # In eo_scenario(), pass 1 uses phi = phi_base for BOTH wb and ws; so pass a custom sched_scen OR run
  # eo_scenario() with sched_scen = sched_en at phi_base = 1 and give B_c$sched = sched_en? Wait: B_c$wb is at sched_cl,
  # while mbi_offer_dv uses B_c$sched! So testing at phi_base = 1 (wb at sched_cl, fac = 1) vs fac = case$fac:
  # Run eo_scenario() pass 1 at phi_base = 1 -> solves lp1$phi != 1 (nonzero price feedback!), then pass 2 evaluates ws at lp1$phi!
  # Compare mbi_offer_dv(B_c, fac = lp1$phi, P_mbi = 0, active = FALSE) directly against eo_scenario(..., passes = 2L) pass 2!
  # For gains (fac > 1) vs drops (fac < 1), use a tiny shifted R0 so lp1$phi moves to ~case$fac!
  lp_real <- eo_scenario(S_b4, F_b4, prm_c, sched_cl, sched_cl, R0 = e0_b4$R / case$fac, kappa = kappa_test,
                         V0 = V0_b4, h = h_b4, passes = 2L, phi_base = 1, gain = gain_b4, P_prev = P_prev_c)
  phi_p1 <- lp_real$passes[1L, phi]
  ok(abs(phi_p1 - 1) > 0.01, sprintf("Opus B4 (%s): nonzero price feedback in eo_scenario (phi_1 = %.4f)", case$name, phi_p1))
  mbi_od <- mbi_offer_dv(B_c, phi_p1, 0, active = FALSE, P_prev = P_prev_c)

  diff_max <- max(
    abs(mbi_od$holders$d - lp_real$holders$d),
    abs(mbi_od$gainers$g - lp_real$gainers$g),
    abs(mbi_od$holders$P_eff - lp_real$holders$P_eff),
    abs(mbi_od$gainers$P_eff - lp_real$gainers$P_eff),
    abs(mbi_od$dv$ds - lp_real$dv$ds),
    abs(mbi_od$dv$d1 - lp_real$dv$d1),
    abs(mbi_od$dv$d2 - lp_real$dv$d2)
  )
  has_f_resp <- if (case$expect_gain) {
    any(lp_real$gainers[src %in% c("f1", "f2"), g] > 0) && any(lp_real$gainers[src == "s", g] > 0)
  } else {
    any(lp_real$holders[src %in% c("f1", "f2"), d] > 0) && any(lp_real$holders[src == "s", d] > 0)
  }
  ok(diff_max < 1e-12 && has_f_resp && lp_real$holders$d[3] == 0 && lp_real$holders$d[4] == 0 && lp_real$gainers$g[2] == 0,
     sprintf("Opus B4 (%s): real eo_scenario() == inert mbi_offer_dv() to %.2e (< 1e-12) incl. f1/f2", case$name, diff_max))
}

# 6B. Outer-loop convergence state consistency with NONZERO shock (sched_en vs sched_cl) & NONZERO price feedback
prm_outer <- prm_b4_base
prm_outer$offer_persistence_r <- r_w
prm_outer$offer_outer_tol <- 1e-8
prm_outer$offer_outer_maxit <- 30L
lp_conv <- eo_scenario(S_b4, F_b4, prm_outer, sched_cl, sched_en, R0 = e0_b4$R, kappa = kappa_test,
                       V0 = V0_b4, h = h_b4, phi_base = 1, gain = gain_b4)
dv_from_committed <- eo_drop_vectors(rbind(lp_conv$holders[, .(src, row, d)], lp_conv$gainers[, .(src, row, d = 1 - g)]),
                                     gain_b4$S, gain_b4$F)
ok(isTRUE(lp_conv$outer_converged) && is.finite(lp_conv$outer_gap) && lp_conv$outer_gap < 1e-8 &&
   abs(lp_conv$phi - 1) > 1e-4 && sum(lp_conv$holders$d) > 0,
   sprintf("E4 outer convergence (nonzero shock): converged in %d passes, phi=%.5f, gap=%.2e < 1e-8",
           nrow(lp_conv$passes), lp_conv$phi, lp_conv$outer_gap))
ok(identical(lp_conv$dv$ds, dv_from_committed$ds) &&
   identical(lp_conv$dv$d1, dv_from_committed$d1) &&
   identical(lp_conv$dv$d2, dv_from_committed$d2) &&
   near(lp_conv$passes[.N, offers_lost_m], sum(lp_conv$holders$wgt * lp_conv$holders$d) / 1e6, tol = 1e-15) &&
   near(lp_conv$passes[.N, gained_m], sum(lp_conv$gainers$wgt * lp_conv$gainers$g) / 1e6, tol = 1e-15) &&
   identical(unname(lp_conv$P_state$h), lp_conv$holders$P_eff) &&
   identical(unname(lp_conv$P_state$nh), lp_conv$gainers$P_eff),
   "E4 outer consistency: lp, dv, passes[.N], holders, gainers, and P_state all match the exact same converged state")

# Non-convergence cap error check
prm_cap1 <- prm_outer; prm_cap1$offer_outer_maxit <- 1L
err_cap1 <- tryCatch({
  eo_scenario(S_b4, F_b4, prm_cap1, sched_cl, sched_en, R0 = e0_b4$R, kappa = kappa_test,
              V0 = V0_b4, h = h_b4, phi_base = 1, gain = gain_b4)
  NULL
}, error = function(e) conditionMessage(e))
ok(!is.null(err_cap1) && grepl("did not converge", err_cap1, fixed = TRUE),
   "E4 outer convergence: offer_outer_maxit = 1L stops with explicit non-convergence error")

# =============================================================================
# 7. 21_v03_heldout.R:60 SM1S/SM2S pure Silver shock (v025_silver_net_charge)
# =============================================================================
C_f_test <- matrix(0, 3L, length(fm_alts), dimnames = list(NULL, fm_alts))
C_f_test[1L, c("S1", "SM1S", "S2", "SM2S", "mS", "EF1")] <- c(1500, 1500, 1200, 1200, 800, 6000)
C_f_test[2L, c("S1", "SM1S", "S2", "SM2S", "mS", "EF1")] <- c(1500, 2700, 1200, 1800, 2000, 6000)
C_f_test[3L, c("S1", "SM1S", "mS")] <- c(1000, 1000, 0)

chg_f <- v025_silver_net_charge(C_f_test, pct = 0.01)
ok(chg_f[1L, "SM1S"] == 0 && chg_f[1L, "SM2S"] == 0 && near(chg_f[1L, "mS"], 8),
   "21_v03_heldout fix: zero net Silver on SM1S/SM2S produces 0 shock (ESI leg untouched)")
ok(near(chg_f[2L, "SM1S"], 12) && near(chg_f[2L, "SM2S"], 6) && near(chg_f[2L, "mS"], 20),
   "21_v03_heldout fix: positive net Silver produces pure 0.01*(C[SMkS]-C[Sk]) shock")
other_cols <- setdiff(fm_alts, c("mS", "SM1S", "SM2S"))
ok(all(chg_f[, other_cols] == 0) && all(chg_f[3L, ] == 0),
   "21_v03_heldout fix: non-Silver columns and zero-net-Silver rows receive identically 0 charge")

# =============================================================================
# 8. MBI mbi_stable_sum gating & Neumaier stable summation conservation (< 1e-13 M)
# =============================================================================
set.seed(20260351L)
N_big <- 30000L
w_big <- runif(N_big, 500, 4000)
P_base <- matrix(rexp(N_big * length(MBI_TYPES)), N_big, length(MBI_TYPES), dimnames = list(NULL, MBI_TYPES))
P_base <- P_base / rowSums(P_base)
P_scen <- matrix(rexp(N_big * length(MBI_TYPES)), N_big, length(MBI_TYPES), dimnames = list(NULL, MBI_TYPES))
P_scen <- P_scen / rowSums(P_scen)
s0 <- mbi_stable_colsums(w_big * P_base) / 1e6
s1 <- mbi_stable_colsums(w_big * P_scen) / 1e6
cons_gap <- abs(sum(s1 - s0))
ok(cons_gap < 1e-13, sprintf("MBI stable summation: conservation gap %.2e M (< 1e-13 M, no residual plug)", cons_gap))

# Verify mbi_coverage() runs cleanly under both mbi_stable_sum = FALSE (legacy rowsum) and TRUE (Neumaier)
sP_mbi <- matrix(0, ns, length(cm_alts) + 1L, dimnames = list(NULL, c(cm_alts, "MBI")))
sP_mbi[, "ESI"] <- 0.6; sP_mbi[, "MBI"] <- 0.4
fP_mbi <- matrix(0, 3L, length(fm_alts), dimnames = list(NULL, fm_alts)); fP_mbi[, "EF1"] <- 1
B_mbi_off <- list(S = S_b4, F = F_b4, MF = NULL, prm = cm_params(mbi_stable_sum = FALSE))
B_mbi_on  <- list(S = S_b4, F = F_b4, MF = NULL, prm = cm_params(mbi_stable_sum = TRUE))
ev_mbi <- list(sP = sP_mbi, fPM = fP_mbi, fPB = NULL)
cv_off <- mbi_coverage(B_mbi_off, ev_mbi); cv_on <- mbi_coverage(B_mbi_on, ev_mbi)
ok(near(cv_off$total, cv_on$total, tol = 1e-14) && near(sum(cv_on$total), (sum(S_b4$d$wgt) + sum(F_b4$fam$mem$wgt)) / 1e6, tol = 1e-14),
   "MBI gating: mbi_stable_sum FALSE (legacy) and TRUE (Neumaier) both work and conserve total population")

cat("All v0.3.5 plumbing unit tests passed.\n")
