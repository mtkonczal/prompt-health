# test_employer_offers.R: employers' offer decisions on hand-made workers and firms: coworker averages, who is frozen, workers with no simulated firm, gradual response.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_employer_offers.R
source("choice_model/tests/helpers.R")

prm0 <- simple_params()

# ---- 4. Public-sector employer offer freeze & 5. WTP weight mode ----
w_syn <- data.table(
  pid = c("p1", "p2", "p3", "g1"),
  private = c(TRUE, TRUE, TRUE, FALSE),
  size_id = c(1L, 1L, 1L, 4L),
  size = c("lt25", "lt25", "lt25", "s1000p"),
  wtp_weight = c(0.4, 0.6, 0.8, 0.5),
  P0 = c(0.50, 0.50, 0.50, 0.85)
)
# Worker 1 has coworkers 2 (1 draw) and 3 (1 draw); M stores wtp_weight[j] row-normalized
M_raw <- sparseMatrix(i = c(1, 1, 2, 3, 4), j = c(2, 3, 1, 1, 4),
                      x = w_syn$wtp_weight[c(2, 3, 1, 1, 4)], dims = c(4, 4))
M_hisim <- methods::as(Diagonal(x = 1 / rowSums(M_raw)) %*% M_raw, "CsparseMatrix")
firms_syn <- list(workers = w_syn, M = M_hisim)

dw_syn <- c(-100, -200, -500, -1000)
fc_hisim <- eo_firm_changes(firms_syn, w_syn$pid, dw_syn, prm0)
prm_eq <- simple_params(offer_wtp_weight_mode = "equal")
fc_eq <- eo_firm_changes(firms_syn, w_syn$pid, dw_syn, prm_eq)
# Worker 1: n=8, own=-100. hisim2 neighbor avg = (0.6*(-200)+0.8*(-500))/(0.6+0.8) = -520/1.4; equal = (-200-500)/2 = -350.
exp_hisim_1 <- (8 * (-520 / 1.4) + (-100)) / 9
exp_eq_1 <- (8 * (-350) + (-100)) / 9
ok(abs(fc_hisim[1] - exp_hisim_1) < 1e-10 && abs(fc_eq[1] - exp_eq_1) < 1e-10,
   "eo_firm_changes matches analytical hisim2 and equal-weight coworker averages")

h_syn <- data.table(src = "s", row = 1:4, pid = w_syn$pid, wgt = 1, firm_size = w_syn$size, P0 = w_syn$P0, PEIO1COW = c(4L, 4L, 4L, 1L))
hd_open <- eo_drop_probs(h_syn, dw_syn, prm0$offer_kappa_size, firm_dw = fc_hisim, public_freeze = FALSE, firms = firms_syn)
hd_froz <- eo_drop_probs(h_syn, dw_syn, prm0$offer_kappa_size, firm_dw = fc_hisim, public_freeze = TRUE, firms = firms_syn)
ok(hd_open[4, d] > 0 && hd_froz[4, d] == 0 && hd_froz[4, P1] == hd_froz[4, P0] &&
   identical(hd_open[1:3, d], hd_froz[1:3, d]),
   "offer_public_freeze zeroes drops on public workers without changing private workers")

# Raw NOEMP mapping before matched firm_size overwrite
ok(identical(eo_raw_noemp_size(c(1L, 2L, 3L, 4L, 5L, 6L, 0L, NA_integer_, -1L)),
             c("lt25", "lt25", "s25_99", "s100_999", "s100_999", "s1000p", NA_character_, NA_character_, NA_character_)),
   "raw_noemp_size: maps 1:2->lt25, 3->s25_99, 4:5->s100_999, 6->s1000p, else NA")

r_vec <- c(lt25 = 0.87, s25_99 = 0.89, s100_999 = 0.92, s1000p = 0.94)
# ---- Nonworker freeze & unmatched self-employed freeze ----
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
                          prm = simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = FALSE), kappa = kappa_test)
r_e1 <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                          prm = simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), kappa = kappa_test)

ok(all(r_e0$holders$d[5:7] > 0), "E1: unmatched COW=0 PEMLR 5:7 respond when offer_nonworker_freeze = FALSE")
ok(all(r_e1$holders$d[5:7] == 0) && all(r_e1$holders$P_eff[5:7] == r_e1$holders$P0[5:7]),
   "E1: unmatched COW=0 PEMLR 5:7 frozen (d=0, P_eff=P0) when offer_nonworker_freeze = TRUE")
ok(r_e1$gainers$g[3] == 0 && r_e1$gainers$P_eff[3] == r_e1$gainers$P0[3], "E1: unmatched COW=0 PEMLR 5 gainer frozen (g=0)")
ok(r_e1$holders$d[2] == 0 && r_e1$gainers$g[2] == 0, "E1: matched public worker still frozen by offer_public_freeze")
ok(near(r_e1$holders$d[c(1, 3, 4, 8, 9, 10, 11)], r_e0$holders$d[c(1, 3, 4, 8, 9, 10, 11)]),
   "E1: matched rows (incl. matched COW=0 PEMLR=5), COW=0 PEMLR=1, COW=8, COW=6/7 untouched")

r_se_all <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = simple_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "all"), kappa = kappa_test)
r_se_inc <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = simple_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "inc"), kappa = kappa_test)
r_se_un  <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1,
                              prm = simple_params(offer_public_freeze = TRUE, offer_selfemp_freeze = "uninc"), kappa = kappa_test)
ok(r_se_all$holders$d[4] > 0 && r_se_all$holders$d[10] == 0 && r_se_all$holders$d[11] == 0 &&
   r_se_all$gainers$g[4] == 0 && r_se_all$gainers$g[5] == 0,
   "selfemp 'all': freezes unmatched COW 6/7 holders & gainers, leaves matched COW 6 active")
ok(r_se_inc$holders$d[10] == 0 && r_se_inc$holders$d[11] > 0 && r_se_inc$gainers$g[4] == 0 && r_se_inc$gainers$g[5] > 0,
   "selfemp 'inc': freezes only unmatched COW 6")
ok(r_se_un$holders$d[10] > 0 && r_se_un$holders$d[11] == 0 && r_se_un$gainers$g[4] > 0 && r_se_un$gainers$g[5] == 0,
   "selfemp 'uninc': freezes only unmatched COW 7")

# =============================================================================
# ---- Unmatched private donor imputation ----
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

prm_e2_dw <- simple_params(offer_unmatched_priv_impute = "dw_only", offer_min_cell_n = 2L)
prm_e2_both <- simple_params(offer_unmatched_priv_impute = "dw_and_p0", offer_min_cell_n = 2L)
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

# ---- Persistence recursion closed-form identities & guards ----
r_w <- 0.9339877846
prm_stat <- simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, employer_response = "full")
prm_r0   <- simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, employer_response = "gradual", gradual_employer_rate = 0)
prm_rw   <- simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, employer_response = "gradual", gradual_employer_rate = r_w)
prm_rvec <- simple_params(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, employer_response = "gradual", gradual_employer_rate = r_vec)

# 5a. r = 0 equals static < 1e-12
resp_stat <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_stat, kappa = kappa_test)
resp_r0   <- eo_offer_response(h_e1, nh_e1, dW_neg, dWn_pos, firms = firms_e1, prm = prm_r0, kappa = kappa_test)
ok(max(abs(resp_r0$holders$d - resp_stat$holders$d)) < 1e-12 &&
   max(abs(resp_r0$gainers$g - resp_stat$gainers$g)) < 1e-12 &&
   max(abs(resp_r0$holders$P_eff - resp_stat$holders$P_eff)) < 1e-12,
   "a yearly rate of 0 gives the full response")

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
# ---- Real eo_scenario() pass vs inert mbi_offer_dv() WITH ----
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
  h = 1:3, hiu_id = 1:3, n_hc_esi_dep = 0, n_mod = c(2L, 2L, 2L), n_on = c(2L, 2L, 2L), n_off = c(2L, 2L, 2L),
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

prm_b4_base <- simple_params(real_plans = FALSE, silver_load = FALSE,
                         offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
                         offer_unmatched_priv_impute = "dw_and_p0", offer_min_cell_n = 2L,
                         offer_two_way = TRUE, esi_passthrough = FALSE,
                         synthetic_firms_file = firms_tmp, mbi_on = TRUE, mbi_cobra_retiree = FALSE)
F_b4$probs   <- function(V, A) gnl_probs(V, A, F_b4$alpha, prm_b4_base$mu_family)
F_b4_g$probs <- function(V, A) gnl_probs(V, A, F_b4_g$alpha, prm_b4_base$mu_family)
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

# ---- Medicare buy-in coverage totals on the same people ----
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
B_mbi_off <- list(S = S_b4, F = F_b4, MF = NULL, prm = simple_params(mbi_stable_sum = FALSE))
B_mbi_on  <- list(S = S_b4, F = F_b4, MF = NULL, prm = simple_params(mbi_stable_sum = TRUE))
ev_mbi <- list(sP = sP_mbi, fPM = fP_mbi, fPB = NULL)
cv_off <- mbi_coverage(B_mbi_off, ev_mbi); cv_on <- mbi_coverage(B_mbi_on, ev_mbi)
ok(near(cv_off$total, cv_on$total, tol = 1e-14) && near(sum(cv_on$total), (sum(S_b4$d$wgt) + sum(F_b4$fam$mem$wgt)) / 1e6, tol = 1e-14),
   "MBI gating: mbi_stable_sum FALSE (legacy) and TRUE (Neumaier) both work and conserve total population")

# ---- Reusing earlier years of a year-by-year run: only for the same policy, settings and baseline ----
fake_bc <- structure(list(prm = cm_params(), S = list(d = data.table(a = 1)), F = list(fam = list(hiu = data.table(a = 1))),
                          phi_base = 1, b0 = list(L = 0.2, Rstd = 1)), class = "base_cal")
fake_spec <- list(sched_scen = list(a = 1), offers = list(mode = "perm", kappa = 1e-4))
other <- list(meta = list(prm = cm_params(employer_response = "gradual", gradual_employer_rate = 0.8), sched_scen = list(a = 1)), years = list(), summary = data.table())
ok(errs(eo_persistence_path(fake_bc, fake_spec, years = 3L, policy_years = 3L, reuse_inforce = other), "does not match"),
   "years from a run with other settings are refused")
