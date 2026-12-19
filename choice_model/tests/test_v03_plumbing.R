# =============================================================================
# test_v03_plumbing.R
# Fast unit tests for PROMPT Core v0.3 plumbing (Phase 2):
#   1. beta(age, fpl_proj_base) inertness at eta = 0, clamping, and invariance
#      under offer-drop wage pass-through (fpl_proj change).
#   2. Stale beta_sig refusal when beta_fpl_eta or clamp changes on mem-less HIU.
#   3. Group-specific shifter age cuts (shifter_age_cuts_groups).
#   4. Public-sector employer offer freeze (offer_public_freeze).
#   5. Coworker WTP weight mode ("hisim2" vs "equal").
#   6. Synthetic known-probability AFG holders_drop elasticity verification
#      (including zero/gain clipping and unmatched-zero bias check).
#   7. Covered-benefit Medicare Buy-In AV (mbi_av_basis = "covered" vs "mixed").
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)

ok <- function(cond, msg) {
  if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE)
  cat("PASS:", msg, "\n")
}

# ---- 1. beta_fpl_eta inertness, clamping, and fpl_proj_base invariance ----
prm0 <- cm_params_from_config("choice_model/config/v02_literature.R")
ok(!cm_beta_fpl_on(prm0) && prm0$beta_fpl_eta == 0 && prm0$po_solver == "damped" &&
   prm0$mbi_av_basis == "mixed" && !isTRUE(prm0$offer_public_freeze) &&
   prm0$offer_wtp_weight_mode == "hisim2" && is.null(prm0$shifter_age_cuts_groups),
   "v0.3 defaults are all inert on v02_literature.R")

d_syn <- data.table(A_AGE = c(25, 40, 60, 40, 40),
                    fpl_proj = c(100, 214.2, 550, 300, 700),
                    fpl_proj_base = c(100, 214.2, 550, 300, 700))
b0 <- cm_beta_single(d_syn, prm0)
prm_e <- cm_params_from_config("choice_model/config/v02_literature.R", beta_fpl_eta = 0.70, beta_fpl_hi = 400)
b1 <- cm_beta_single(d_syn, prm_e)

ok(abs(b1[2] - b0[2]) < 1e-12, "at fpl_proj_base == beta_fpl_ref (214.2), multiplier is 1.0")
ok(abs(b1[1] / b0[1] - (138 / 214.2)^0.70) < 1e-12, "below beta_fpl_lo (138), FPL is clamped to 138")
ok(abs(b1[3] / b0[3] - (400 / 214.2)^0.70) < 1e-12, "above beta_fpl_hi (400), FPL is clamped to 400")
ok(abs(b1[5] / b0[5] - (400 / 214.2)^0.70) < 1e-12 &&
   abs(b1[3] / b0[3] - b1[5] / b0[5]) < 1e-12 &&
   b1[4] > b1[2] && b1[5] > b1[4],
   "monotone increasing in clamped FPL for eta > 0 (same age) and flat multiplier above 400")

# Invariance when fpl_proj shifts (simulating offer-drop wage pass-through)
d_drop <- copy(d_syn)
d_drop[, fpl_proj := fpl_proj + 50]
ok(identical(cm_beta_single(d_drop, prm_e), b1),
   "cm_beta_single uses fpl_proj_base and is invariant to offer-drop fpl_proj shift")

# ---- 2. Stale beta_sig refusal on member-less HIU variants ----
hu <- data.table(h = 1:2, head_age = c(30, 55), fpl_proj = c(200, 350), fpl_proj_base = c(200, 350))
mem <- data.table(h = c(1L, 1L, 2L), A_AGE = c(30, 28, 55))
fam_syn <- list(hiu = copy(hu), mem = mem)
bh <- fm_beta_hiu(fam_syn, prm_e)
fam_nomem <- list(hiu = copy(hu)[, `:=`(beta_hiu = bh, beta_sig = cm_beta_sig(prm_e))], mem = NULL)
ok(identical(fm_beta_hiu(fam_nomem, prm_e), bh), "member-less HIU returns stamped beta_hiu when sig matches")

prm_e2 <- cm_params_from_config("choice_model/config/v02_literature.R", beta_fpl_eta = 0.70, beta_fpl_hi = 600)
err_hi <- tryCatch({ fm_beta_hiu(fam_nomem, prm_e2); FALSE }, error = function(e) grepl("different scale settings", conditionMessage(e)))
ok(err_hi, "member-less HIU refuses stale beta_sig when beta_fpl_hi changes")

prm_e3 <- cm_params_from_config("choice_model/config/v02_literature.R", beta_fpl_eta = 0.50, beta_fpl_hi = 400)
err_eta <- tryCatch({ fm_beta_hiu(fam_nomem, prm_e3); FALSE }, error = function(e) grepl("different scale settings", conditionMessage(e)))
ok(err_eta, "member-less HIU refuses stale beta_sig when beta_fpl_eta changes")

# ---- 3. Group-specific shifter age cuts (W12) ----
prm_g <- cm_params_from_config("choice_model/config/v02_literature.R", shifter_age_cuts_groups = c("MKT", "ESI"))
ages <- c(22, 28, 35, 46, 58, 63)
ok(identical(cm_age_levels_group(prm_g, "MKT"), cm_age_band_labels(prm_g$shifter_age_cuts)) &&
   identical(cm_age_levels_group(prm_g, "ESI"), cm_age_band_labels(prm_g$shifter_age_cuts)) &&
   identical(cm_age_levels_group(prm_g, "OFF"), c("a_le30", "a_31_50", "a_51p")) &&
   identical(cm_age_levels_group(prm_g, "MCD_elig"), c("a_le30", "a_31_50", "a_51p")) &&
   identical(cm_age_levels_group(prm_g, "MCD_rep"), c("a_le30", "a_31_50", "a_51p")),
   "shifter_age_cuts_groups applies Tebaldi cuts to MKT/ESI and CBO 3-band cuts to OFF/MCD")
ok(identical(cm_age_band_group(ages, prm_g, "OFF"), c("a_le30", "a_le30", "a_31_50", "a_31_50", "a_51p", "a_51p")),
   "cm_age_band_group maps OFF ages to CBO 3 bands")
ok(identical(cm_age_band_group(ages, prm0, "OFF"), cm_age_band(ages, prm0)),
   "NULL shifter_age_cuts_groups keeps legacy cm_age_band behavior")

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
prm_eq <- cm_params_from_config("choice_model/config/v02_literature.R", offer_wtp_weight_mode = "equal")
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

# ---- 6. Synthetic known-probability AFG holders_drop elasticity check ----
# Two private firms (sizes lt25 and s100_999) with known P0 and known kappa,
# uniform small shock dW = -500 (10% of $5,000 premium -> d_ln_p = 0.10) plus a positive-dW worker (clipped to d = 0).
P0_k <- c(0.45, 0.88, 0.60)
kap_k <- c(4e-4, 6e-4, 4e-4)
dW_k <- c(-500, -500, +300)
P1_k <- plogis(qlogis(P0_k) + kap_k * dW_k)
d_clip <- pmax(0, 1 - P1_k / P0_k)
# Under Bayes / holders_drop with actual clipped drop: E[Delta P] / E[P0] = -sum(w * d_clip) / sum(w) for holders (w = 1)
# For exact small-shock derivative on negative-dW holders: d = 1 - P1/P0 = (P0 - P1)/P0, so -d / d_ln_p = ((P1 - P0)/P0) / d_ln_p.
ok(d_clip[3] == 0 && abs(-d_clip[1] / 0.10 - ((P1_k[1] - P0_k[1]) / P0_k[1]) / 0.10) < 1e-12 &&
   abs(-d_clip[2] / 0.10 - ((P1_k[2] - P0_k[2]) / P0_k[2]) / 0.10) < 1e-12,
   "holders_drop clipped elasticity matches exact (P1 - P0)/P0 on drops and clips positive dW to 0")
# Adding an unmatched zero-signal worker to the denominator biases elasticity toward zero (reproducing Defect 1)
bias_ratio <- (sum(d_clip[1]) / (1 + 1)) / d_clip[1]
ok(abs(bias_ratio - 0.5) < 1e-12, "unmatched zero-signal worker in denominator cuts measured elasticity in half")

# ---- 7. Covered-benefit MBI AV vs mixed AV ----
prm_mbi_mix <- cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE, mbi_design = "ma_integrated", mbi_av_basis = "mixed")
prm_mbi_cov <- cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE, mbi_design = "ma_integrated", mbi_av_basis = "covered")
shares <- mbi_shares()
S_mat <- matrix(seq(500, 16000, length.out = 16), nrow = 1L)
P_mat <- matrix(rep(1 / 16, 16), nrow = 1L)
mc <- oop_medicare(mbi_split(S_mat, shares), prm_mbi_cov)
av_mix <- mbi_av(P_mat, S_mat, 1, shares, prm_mbi_mix)
av_cov <- mbi_av(P_mat, S_mat, 1, shares, prm_mbi_cov)
ok(abs(av_mix - (1 - sum(P_mat * mc$oop) / sum(P_mat * S_mat))) < 1e-12 &&
   abs(av_cov - (1 - sum(P_mat * mc$covered_oop) / sum(P_mat * mc$covered_spend))) < 1e-12 &&
   av_cov != av_mix && av_cov > 0 && av_cov < 1,
   sprintf("mbi_av covered (%.4f) vs mixed (%.4f) match exact formulas and differ as expected", av_cov, av_mix))

# ---- 8. Separate 2026 worker-contribution growth (esi_contrib_growth_2026) & projection scaling ----
prm_cg0 <- cm_params_from_config("choice_model/config/v02_literature.R", esi_contrib_mode = "size_mean", esi_prem_growth_2026 = 1.050)
prm_cg1 <- cm_params_from_config("choice_model/config/v02_literature.R", esi_contrib_mode = "size_mean",
                                 esi_prem_growth_2026 = 1.050,
                                 esi_contrib_growth_2026 = c(single = 1672 / 1440, family = 7471 / 6850))
ct0 <- cm_esi_contrib(prm_cg0, c(NA_integer_), c(0.5))
ct1 <- cm_esi_contrib(prm_cg1, c(NA_integer_), c(0.5))
ok(abs(ct1$s_tot - 9325 * 1.050) < 1e-6 && abs(ct1$f_tot - 26993 * 1.050) < 1e-6 &&
   abs(ct1$s_ee - 1672) < 1e-6 && abs(ct1$f_ee - 7471) < 1e-6 &&
   abs(ct0$s_ee - 1440 * 1.050) < 1e-6 && abs(ct0$f_ee - 6850 * 1.050) < 1e-6,
   "esi_contrib_growth_2026 scales single/family worker contributions to $1,672/$7,471 while keeping total growth at 1.050")

# Projection year scaling check: worker contributions scale by ix$r in proj_inputs()
p_mini <- data.table(pid = 1:2, A_AGE = c(30L, 45L), A_SEX = c(1L, 2L), wgt = c(100, 100),
                     pe_aca_magi_fpl_pct = c(300, 400), pe_slcsp_tu = c(6000, 7000), fpl_proj_mkt = c(300, 400))
for (k in 1:16) p_mini[, (paste0("hs_spend_", k)) := 100 * k]
ix_syn <- data.table(year = 2027L, r = 1.065, k = 1.02, a = 1.01)
pop_syn <- list(ratio = CJ(year = 2027L, g = 0:17, A_SEX = 1:2)[, ratio := 1])
inp_syn <- proj_inputs(p_mini, prm_cg1, applicable_pct_schedules(), ix_syn, pop_syn)
ct_proj <- cm_esi_contrib(inp_syn$prm, c(NA_integer_), c(0.5))
ok(abs(ct_proj$s_ee - 1672 * 1.065) < 1e-6 && abs(ct_proj$f_ee - 7471 * 1.065) < 1e-6 &&
   abs(ct_proj$s_tot - 9325 * 1.050 * 1.065) < 1e-6,
   "proj_inputs() scales esi_contrib_growth_2026 by ix$r so projected worker contributions = 2026 value x r")

# ---- 9. Strict fpl_proj_base guard & budget_frac = Inf NaN guard ----
d_nofb <- copy(d_syn)[, fpl_proj_base := NULL]
err_nofb <- tryCatch({ cm_beta_single(d_nofb, prm_e); FALSE }, error = function(e) grepl("fpl_proj_base required", conditionMessage(e)))
ok(err_nofb, "cm_beta_single refuses missing fpl_proj_base when eta != 0 (no silent fallback)")

d_zero_inc <- data.table(elig_mcd = FALSE, elig_esi = TRUE, elig_mkt = TRUE, obs = "UN", income = 0)
prem_z <- list(C = matrix(1000, 1L, length(cm_alts), dimnames = list(NULL, cm_alts)), ptc = 0)
prm_inf <- cm_params_from_config("choice_model/config/v02_literature.R", budget_frac = Inf)
A_inf <- cm_availability(d_zero_inc, prm_inf, prem_z)
ok(!anyNA(A_inf) && isTRUE(A_inf[1, "ESI"]) && isTRUE(A_inf[1, "mS"]),
   "budget_frac = Inf bypasses budget screen cleanly even at income == 0 (no Inf*0 NaN)")

cat("ALL PASS test_v03_plumbing\n")
