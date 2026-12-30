# =============================================================================
# choice_model/comparisons/v05_worked_example.R
# Illustrative Stage 2B worked example for PROMPT 0.5 comparative methods brief
# and teaching deck (docs/plans/v05_comparative_methods.md).
#
# Subject: One illustrative single 58-year-old lawful adult at 450% FPL in
# Florida Rating Area 60 (unweighted median of 349 HealthCare.gov PY2026 rating
# areas across 30 states; $0 state income tax), 2025 tax rules paired with PY2026
# premiums (matching PROMPT's base-file convention).
#   Main path: self-employed, no employer offer.
#   Sidebar:   wage-employed with an affordable, minimum-value single ESI offer
#              (KFF EHBS 2025 Fig. 6.7 Large 200+ and Small 10-199 averages
#              scaled separately to 2026; KFF EHBS 2026 plan design).
#
# IMPORTANT TAX SIMPLIFICATION: Neither PROMPT nor this illustrative script
# models the IRC 162(l) self-employed health insurance deduction or the circular
# IRS Rev. Proc. 2014-41 deduction/PTC reconciliation (see IRS Pub. 974). No
# other tax adjustments or credits are included. Under real IRS rules, deducting
# premiums lowers MAGI and can push a self-employed buyer at 450% FPL below the
# 400% current-law cliff or increase enhanced PTCs.
#
# Runs ONLY single-person arithmetic using PROMPT v0.4.4 functions; does NOT
# run any official test or full-population policy simulation.
# =============================================================================

suppressPackageStartupMessages(library(data.table))

source("choice_model/R/00_params.R")
source("choice_model/R/01_plan_design.R")
source("choice_model/R/02_nested_logit.R")
source("choice_model/R/04_utility.R")
source("choice_model/R/18_ledger.R")

prm <- cm_params()
scheds <- applicable_pct_schedules()
sched_cl  <- scheds$current_law
sched_enh <- scheds$enhanced

# ---- 1. Location, rating area, plan designs, and statutory inputs -----------
ra <- fread("choice_model/data/exchange_py2026_rating_areas.csv")
n_hc_areas <- nrow(ra)                        # 349 rating areas across 30 HC.gov states
fl60 <- ra[state == "FL" & rating_area == "Rating Area 60"]
stopifnot(nrow(fl60) == 1L)

age <- 58L
fpl_guideline_2025 <- 15650                   # 2025 HHS size-1 guideline in force for 2026
fpl_pct <- 450.0
magi <- fpl_guideline_2025 * fpl_pct / 100    # $70,425.00
age_factor <- aca_age_curve(age)              # 2.548

# Monthly age-21 premiums in FL Rating Area 60 -> annual age-58 premiums
bench_21_mo <- fl60$S_2nd                     # $503.51/mo (unweighted median of 349 HC.gov areas)
bench_58_yr <- bench_21_mo * 12 * age_factor  # $15,395.32/yr
ratio_B <- fl60$ratio_B                       # 0.7382773
ratio_G <- fl60$ratio_G                       # 0.9786499

gross_B <- bench_58_yr * ratio_B
gross_S <- bench_58_yr
gross_G <- bench_58_yr * ratio_G

# Plan designs (PY2026 CMS enrollment-weighted deductibles + KFF EHBS 2026 ESI plan design)
des <- fread("choice_model/data/exchange_py2026_designs.csv")
plans <- rbind(
  des[plan %in% c("B", "S", "G"), .(plan, D, c1, M)],
  data.table(plan = "ESI", D = prm$esi_plan$D, c1 = prm$esi_plan$c1, M = prm$esi_plan$M)
)

# ---- 2. Synthetic 16-state spending profile and wealth (age 56-60, 400-500% FPL) ----
p_base <- readRDS(prm$base_file)
w_base <- readRDS(prm$wealth_file)
hiu_sz <- p_base[, .N, by = .(PH_SEQ, hiu_id)]
p_base <- merge(p_base, hiu_sz, by = c("PH_SEQ", "hiu_id"))
sub_sp <- p_base[A_AGE >= 56 & A_AGE <= 60 & pe_aca_magi_fpl_pct >= 400 &
                   pe_aca_magi_fpl_pct <= 500 & lawful_present == TRUE]
n_sub_sp <- nrow(sub_sp)                      # 714 lawful persons aged 56-60 at 400-500% FPL
P_sub <- as.matrix(sub_sp[, paste0("hs_prob_", 1:16), with = FALSE])
S_sub <- as.matrix(sub_sp[, paste0("hs_spend_", 1:16), with = FALSE])
indiv_esp <- rowSums(P_sub * S_sub)
group_mean_esp <- weighted.mean(indiv_esp, sub_sp$wgt)   # $19,716.89 weighted mean of individual E[spend]

# Synthetic 16-state profile constructed from separate weighted-mean state probabilities and amounts
P_vec <- colSums(P_sub * sub_sp$wgt) / sum(sub_sp$wgt)
P_vec <- P_vec / sum(P_vec)
S_vec <- colSums(S_sub * sub_sp$wgt) / sum(sub_sp$wgt)
synth_exp_spend <- sum(P_vec * S_vec)         # $19,845.76 synthetic profile expected spending

# Unweighted median liquid assets and net worth across 189 lawful singles aged 56-60 at 400-500% FPL
s1_sub <- p_base[N == 1L & A_AGE >= 56 & A_AGE <= 60 & pe_aca_magi_fpl_pct >= 400 &
                   pe_aca_magi_fpl_pct <= 500 & lawful_present == TRUE]
n_s1_sub <- nrow(s1_sub)                      # 189 singles
s1_idx <- match(s1_sub$hiu_id, w_base$hiu_id)
liq_med <- median(w_base$liq[s1_idx], na.rm = TRUE)
nw_med  <- median(w_base$networth[s1_idx], na.rm = TRUE)

# ---- 3. Self-employed tax formulas (2025 statutory brackets, FL $0 state tax, fixed MAGI, no IRC 162(l)) ----
se_tax_rate <- 0.9235 * 0.153
se_inc <- magi / (1 - 0.5 * se_tax_rate)      # $75,778.59 net SE earnings for fixed $70,425 MAGI
se_tax <- se_inc * se_tax_rate                # $10,707.17
half_se_ded <- 0.5 * se_tax                   # $5,353.58
std_ded_2025 <- 15750.0                       # 2025 single standard deduction (post-OBBBA)
taxable_pre_qbi <- magi - std_ded_2025        # $54,675.00
qbi_ded <- 0.20 * taxable_pre_qbi             # $10,935.00 (20% of taxable income limit)
taxable_se <- taxable_pre_qbi - qbi_ded       # $43,740.00
fed_inc_tax_calc <- function(ti) {
  pmax(pmin(ti, 11925), 0) * 0.10 +
    pmax(pmin(ti, 48475) - 11925, 0) * 0.12 +
    pmax(pmin(ti, 103350) - 48475, 0) * 0.22
}
fed_tax_se <- fed_inc_tax_calc(taxable_se)    # $5,010.30
Y_se <- se_inc - fed_tax_se - se_tax          # $60,061.11 disposable income

# Illustrative IRC 162(l) memo (NOT used in PROMPT or choice probabilities below):
# Under Rev. Proc. 2014-41 iterative solution on enhanced Silver (no feedback, gross_S = $15,395.32):
# MAGI_iter = magi - net_S, net_S = 0.085 * MAGI_iter => MAGI_iter = magi / 1.085 = $64,907.83, net_S = $5,517.17, PTC = $9,878.15.
irc162l_enh_magi <- magi / 1.085
irc162l_enh_netS <- 0.085 * irc162l_enh_magi
irc162l_enh_ptc  <- gross_S - irc162l_enh_netS
irc162l_cl_bronze_magi <- magi - gross_B      # $59,058.98 (377.4% FPL, below 400% cliff before Rev. Proc. 2014-41 iteration)

# ---- 4. PROMPT beta(58, 450% FPL clamped at 400%) and OOP vectors -----------
beta_age_58 <- cm_beta_age(age, prm, prm$beta)
fpl_mult_450 <- cm_beta_fpl_mult(fpl_pct, prm)
beta_58_450 <- beta_age_58 * fpl_mult_450

P_mat <- matrix(P_vec, nrow = 1)
S_mat <- matrix(S_vec, nrow = 1)
O_B   <- oop(S_mat, D = plans[plan == "B", D],   c0 = 1, c1 = plans[plan == "B", c1],   M = plans[plan == "B", M])
O_S   <- oop(S_mat, D = plans[plan == "S", D],   c0 = 1, c1 = plans[plan == "S", c1],   M = plans[plan == "S", M])
O_G   <- oop(S_mat, D = plans[plan == "G", D],   c0 = 1, c1 = plans[plan == "G", c1],   M = plans[plan == "G", M])
O_ESI <- oop(S_mat, D = plans[plan == "ESI", D], c0 = 1, c1 = plans[plan == "ESI", c1], M = plans[plan == "ESI", M])
O_UN  <- uninsured_cost(S_mat, fpl = fpl_pct, income = Y_se, prm = prm, part = "cost", liq = liq_med, nw = nw_med)
# Note: in PROMPT (04_utility.R), part="debt" equals c(fpl) * (S - paid), i.e., all care not paid by the uninsured person (including charity care).
O_UN_unpaid <- uninsured_cost(S_mat, fpl = fpl_pct, income = Y_se, prm = prm, part = "debt", liq = liq_med, nw = nw_med)

# Custom nested-logit inclusive value matching 02_nested_logit.R (not calling eo_log_cv() directly)
cm_nest_vec <- c(UN = "UN", MCD = "MCD", ESI = "ESI",
                 mB = "MKT", mS = "MKT", mG = "MKT",
                 oB = "OFF", oS = "OFF", oG = "OFF")

nl_logsum_exact <- function(V, avail, nest, mu, beta = 1) {
  nests <- unique(nest)
  logI <- matrix(-Inf, nrow(V), length(nests), dimnames = list(NULL, nests))
  for (m in nests) {
    j <- which(nest == m)
    A_m <- beta * V[, j, drop = FALSE] / mu[[m]]
    A_m[!avail[, j, drop = FALSE]] <- -Inf
    has <- rowSums(avail[, j, drop = FALSE]) > 0
    if (any(has)) logI[has, m] <- mu[[m]] * logsumexp_rows(A_m[has, , drop = FALSE])
  }
  as.numeric(logsumexp_rows(logI))
}

# ---- 5. Self-employed scenarios across flat premium-shock multipliers -------
# Note: applies flat multiplier phi across Bronze, Silver, and Gold as an illustration
# (in full PROMPT, D3-PR-02 allows Silver to move differently from Bronze/Gold via silver loading).
eval_se_case <- function(label, sched, phi_flat = 1.0, delta_MKT = 0, delta_OFF = 0) {
  gB <- gross_B * phi_flat
  gS <- gross_S * phi_flat
  gG <- gross_G * phi_flat
  elig_ptc <- fpl_pct <= sched$max_fpl
  ptc <- ptc_amount(elig_ptc, fpl_pct, magi, gS, 1.0, sched)
  ap_pct <- applicable_pct(fpl_pct, sched)
  req_contrib <- if (is.na(ap_pct)) NA_real_ else ap_pct / 100 * magi
  net_mB <- max(gB - ptc, 0)
  net_mS <- max(gS - ptc, 0)
  net_mG <- max(gG - ptc, 0)

  avail <- c(UN = TRUE, MCD = FALSE, ESI = FALSE, mB = TRUE, mS = TRUE, mG = TRUE,
             oB = (ptc == 0), oS = (ptc == 0), oG = (ptc == 0))
  C_vec <- c(UN = 0, MCD = 0, ESI = 0, mB = net_mB, mS = net_mS, mG = net_mG, oB = gB, oS = gS, oG = gG)
  avail[C_vec >= Y_se & C_vec > 0] <- FALSE
  avail["UN"] <- TRUE

  eu <- c(
    UN  = log_eu(P_mat, O_UN, Y_se, 0,      prm$log_cons_floor),
    MCD = 0, ESI = 0,
    mB  = log_eu(P_mat, O_B,  Y_se, net_mB, prm$log_cons_floor),
    mS  = log_eu(P_mat, O_S,  Y_se, net_mS, prm$log_cons_floor),
    mG  = log_eu(P_mat, O_G,  Y_se, net_mG, prm$log_cons_floor),
    oB  = log_eu(P_mat, O_B,  Y_se, gB,     prm$log_cons_floor),
    oS  = log_eu(P_mat, O_S,  Y_se, gS,     prm$log_cons_floor),
    oG  = log_eu(P_mat, O_G,  Y_se, gG,     prm$log_cons_floor)
  )
  sh <- c(UN = 0, MCD = 0, ESI = 0,
          mB = delta_MKT, mS = delta_MKT, mG = delta_MKT,
          oB = delta_OFF, oS = delta_OFF, oG = delta_OFF)
  V <- matrix(beta_58_450 * eu + sh, nrow = 1, dimnames = list(NULL, names(eu)))
  A <- matrix(avail, nrow = 1, dimnames = list(NULL, names(avail)))
  probs <- setNames(as.numeric(nl_probs(V, A, cm_nest_vec, prm$mu)), names(eu))

  # Conditional (full-credit) and expected PTC using PROMPT's fixed pre-refundable income tax liability split
  cred_mB <- min(ptc, gB); cred_mS <- min(ptc, gS); cred_mG <- min(ptc, gG)
  exp_ptc <- probs["mB"] * cred_mB + probs["mS"] * cred_mS + probs["mG"] * cred_mG
  ptc_rev_if_S <- min(cred_mS, fed_tax_se)
  ptc_out_if_S <- max(cred_mS - ptc_rev_if_S, 0)
  exp_ptc_rev <- probs["mB"] * min(cred_mB, fed_tax_se) + probs["mS"] * min(cred_mS, fed_tax_se) + probs["mG"] * min(cred_mG, fed_tax_se)
  exp_ptc_out <- exp_ptc - exp_ptc_rev

  data.table(
    case = label, phi_flat = phi_flat,
    gross_B = gB, gross_S = gS, gross_G = gG,
    ap_pct = ap_pct, req_contrib = req_contrib, ptc_max = ptc,
    net_mB = net_mB, net_mS = net_mS, net_mG = net_mG,
    p_UN = probs["UN"], p_MKT = sum(probs[c("mB", "mS", "mG")]),
    p_OFF = sum(probs[c("oB", "oS", "oG")]),
    p_mB = probs["mB"], p_mS = probs["mS"], p_mG = probs["mG"],
    ptc_if_enrolled_S = cred_mS, ptc_rev_if_S = ptc_rev_if_S, ptc_out_if_S = ptc_out_if_S,
    exp_ptc = exp_ptc, exp_ptc_rev = exp_ptc_rev, exp_ptc_out = exp_ptc_out,
    L_val = nl_logsum_exact(V, A, cm_nest_vec, prm$mu)
  )
}

delta_ng_25 <- uniroot(function(d) eval_se_case("tmp", sched_cl, 1.0, d, d)$p_UN - 0.25,
                       c(-20, 20), tol = 1e-10)$root

phi_prompt <- 1 - 0.033147    # PROMPT 2026 permanent ePTC benchmark change (-3.31%)
phi_urban  <- 1 / 1.06        # Reciprocal of Urban U-06 +6% expiration average (-5.66%)
phi_cbo    <- 0.924           # CBO Pub. 61734 2026-35 decade-average benchmark drop (-7.6%)

se_cases <- rbindlist(list(
  eval_se_case("1_CurrentLaw_ZeroShifter",   sched_cl,  1.0,        0, 0),
  eval_se_case("2_Enhanced_ZeroShifter",     sched_enh, 1.0,        0, 0),
  eval_se_case("3_CurrentLaw_Cal25UN",       sched_cl,  1.0,        delta_ng_25, delta_ng_25),
  eval_se_case("4_Enhanced_NoFeedback",      sched_enh, 1.0,        delta_ng_25, delta_ng_25),
  eval_se_case("5_Enhanced_PROMPT_m3.3pct",  sched_enh, phi_prompt, delta_ng_25, delta_ng_25),
  eval_se_case("6_Enhanced_Urban_m5.7pct",   sched_enh, phi_urban,  delta_ng_25, delta_ng_25),
  eval_se_case("7_Enhanced_CBO_m7.6pct",     sched_enh, phi_cbo,    delta_ng_25, delta_ng_25)
))

# ---- 6. Sidebar: Employer Offer (Large 200+ & Small 10-199 KFF 2025 scaled to 2026) ----
kff <- fread("choice_model/data/kff_ehbs_2025_esi_contrib.csv")
wages_base <- magi                                          # $70,425.00 cash wages
fed_tax_w_base <- fed_inc_tax_calc(wages_base - std_ded_2025) # $6,942.50
fica_ee_base <- wages_base * 0.0765                         # $5,387.51
Y_w_base <- wages_base - fed_tax_w_base - fica_ee_base      # $58,094.99
mtr_w <- 0.22 + 0.0765                                      # 0.2965 (22% fed + 7.65% ee FICA)
afford_threshold <- prm$affordability_pct / 100 * wages_base # $7,014.33

eval_esi_firm <- function(firm_class_kff, phi_enh = phi_prompt) {
  tot_25 <- kff[figure == "6.7" & firm_class == firm_class_kff & tier == "single" & item == "total", value]
  ee_25  <- kff[figure == "6.7" & firm_class == firm_class_kff & tier == "single" & item == "worker", value]
  tot_26 <- tot_25 * prm$esi_prem_growth_2026
  ee_26  <- ee_25  * prm$esi_contrib_growth_2026[["single"]]
  er_26  <- tot_26 - ee_26
  ee_post <- ee_26 * (1 - mtr_w)
  aff_pct <- 100 * ee_26 / wages_base

  # Exact PROMPT ledger tax receipts via 18_ledger.R::ledger_esi_tax_prorated()
  tx <- ledger_esi_tax_prorated(er = er_26, ee = ee_26, mtr = mtr_w, wages = wages_base)
  # Offer drop receipts: dr_on + dr_off (whole plan becomes wages at constant total compensation)
  drop_rev_on  <- tx$dr_on
  drop_rev_off <- tx$dr_off
  drop_rev_tot <- tx$dr_on + tx$dr_off
  # Voluntary decline receipts: ee_on + ee_off (ended Sec. 125 deduction taxed with both sides of FICA + income tax; 0 employer pass-through)
  vol_rev_on   <- tx$ee_on
  vol_rev_off  <- tx$ee_off
  vol_rev_tot  <- tx$ee_on + tx$ee_off
  worker_tax_saving <- ee_26 * mtr_w

  # Conditional wage pass-through when observed ESI policyholder's firm drops offer (18_esi_contrib.R)
  w_pt <- er_26 / 1.0765
  magi_drop <- wages_base + w_pt
  fpl_drop  <- 100 * magi_drop / fpl_guideline_2025
  Y_drop    <- Y_w_base + w_pt * (1 - mtr_w)

  ptc_drop_cl_phi1  <- ptc_amount(fpl_drop <= sched_cl$max_fpl,  fpl_drop, magi_drop, gross_S,            1.0, sched_cl)
  ptc_drop_enh_phi1 <- ptc_amount(fpl_drop <= sched_enh$max_fpl, fpl_drop, magi_drop, gross_S,            1.0, sched_enh)
  ptc_drop_enh_fb   <- ptc_amount(fpl_drop <= sched_enh$max_fpl, fpl_drop, magi_drop, gross_S * phi_enh,  1.0, sched_enh)
  net_fed_drop_phi1 <- ptc_drop_enh_phi1 - drop_rev_tot
  net_fed_drop_fb   <- ptc_drop_enh_fb   - drop_rev_tot

  O_UN_keep <- uninsured_cost(S_mat, fpl = fpl_pct,  income = Y_w_base, prm = prm, part = "cost", liq = liq_med, nw = nw_med)
  O_UN_drop <- uninsured_cost(S_mat, fpl = fpl_drop, income = Y_drop,   prm = prm, part = "cost", liq = liq_med, nw = nw_med)

  eval_w <- function(Y_in, has_offer, sched, phi, d_ESI, d_NG) {
    O_un_use <- if (has_offer) O_UN_keep else O_UN_drop
    fpl_use  <- if (has_offer) fpl_pct else fpl_drop
    magi_use <- if (has_offer) wages_base else magi_drop
    elig_ptc <- (!has_offer) && (fpl_use <= sched$max_fpl)
    ptc <- ptc_amount(elig_ptc, fpl_use, magi_use, gross_S * phi, 1.0, sched)
    C_vec <- c(UN = 0, MCD = 0, ESI = ee_post,
               mB = max(gross_B * phi - ptc, 0), mS = max(gross_S * phi - ptc, 0), mG = max(gross_G * phi - ptc, 0),
               oB = gross_B * phi, oS = gross_S * phi, oG = gross_G * phi)
    avail <- c(UN = TRUE, MCD = FALSE, ESI = has_offer, mB = TRUE, mS = TRUE, mG = TRUE,
               oB = (ptc == 0), oS = (ptc == 0), oG = (ptc == 0))
    avail[C_vec >= Y_in & C_vec > 0] <- FALSE
    avail["UN"] <- TRUE
    eu <- c(
      UN  = log_eu(P_mat, O_un_use, Y_in, 0,           prm$log_cons_floor),
      MCD = 0,
      ESI = log_eu(P_mat, O_ESI,    Y_in, ee_post,     prm$log_cons_floor),
      mB  = log_eu(P_mat, O_B,      Y_in, C_vec["mB"], prm$log_cons_floor),
      mS  = log_eu(P_mat, O_S,      Y_in, C_vec["mS"], prm$log_cons_floor),
      mG  = log_eu(P_mat, O_G,      Y_in, C_vec["mG"], prm$log_cons_floor),
      oB  = log_eu(P_mat, O_B,      Y_in, C_vec["oB"], prm$log_cons_floor),
      oS  = log_eu(P_mat, O_S,      Y_in, C_vec["oS"], prm$log_cons_floor),
      oG  = log_eu(P_mat, O_G,      Y_in, C_vec["oG"], prm$log_cons_floor)
    )
    sh <- c(UN = 0, MCD = 0, ESI = d_ESI, mB = d_NG, mS = d_NG, mG = d_NG, oB = d_NG, oS = d_NG, oG = d_NG)
    V <- matrix(beta_58_450 * eu + sh, nrow = 1, dimnames = list(NULL, names(eu)))
    A <- matrix(avail, nrow = 1, dimnames = list(NULL, names(avail)))
    nl_logsum_exact(V, A, cm_nest_vec, prm$mu)
  }

  solve_cv <- function(sched, phi, d_ESI, d_NG) {
    L_no <- eval_w(Y_drop, FALSE, sched, phi, d_ESI, d_NG)
    uniroot(function(x) eval_w(Y_w_base - x, TRUE, sched, phi, d_ESI, d_NG) - L_no,
            c(-30000, 30000), tol = 1e-6)$root
  }

  wtp_cl_z  <- solve_cv(sched_cl,  1.0,     0, 0)
  wtp_en_z  <- solve_cv(sched_enh, phi_enh, 0, 0)
  wtp_cl_e  <- solve_cv(sched_cl,  1.0,     delta_ng_25, delta_ng_25)
  wtp_en_1  <- solve_cv(sched_enh, 1.0,     delta_ng_25, delta_ng_25)
  wtp_en_fb <- solve_cv(sched_enh, phi_enh, delta_ng_25, delta_ng_25)

  list(
    tot_25 = tot_25, ee_25 = ee_25, tot_26 = tot_26, ee_26 = ee_26, er_26 = er_26,
    aff_pct = aff_pct, ee_post = ee_post,
    drop_rev_on = drop_rev_on, drop_rev_off = drop_rev_off, drop_rev_tot = drop_rev_tot,
    vol_rev_on = vol_rev_on, vol_rev_off = vol_rev_off, vol_rev_tot = vol_rev_tot,
    worker_tax_saving = worker_tax_saving,
    w_pt = w_pt, magi_drop = magi_drop, fpl_drop = fpl_drop, Y_drop = Y_drop,
    ptc_drop_cl_phi1 = ptc_drop_cl_phi1, ptc_drop_enh_phi1 = ptc_drop_enh_phi1, ptc_drop_enh_fb = ptc_drop_enh_fb,
    net_fed_drop_phi1 = net_fed_drop_phi1, net_fed_drop_fb = net_fed_drop_fb,
    wtp_cl_zero = wtp_cl_z, wtp_enh_fb_zero = wtp_en_z, dW_fb_zero = wtp_en_z - wtp_cl_z,
    wtp_cl_eq = wtp_cl_e, wtp_enh_phi1_eq = wtp_en_1, dW_phi1_eq = wtp_en_1 - wtp_cl_e,
    wtp_enh_fb_eq = wtp_en_fb, dW_fb_eq = wtp_en_fb - wtp_cl_e
  )
}

lg <- eval_esi_firm("Large", phi_prompt)
sm <- eval_esi_firm("Small", phi_prompt)

# Illustrative firm-level drop probabilities using PROMPT offer_kappa_size and EXPLICITLY ASSUMED P0 & coworker weight (15%):
drop_prob <- function(p0, kappa, dw) max(0, 1 - plogis(qlogis(p0) + kappa * dw) / p0)
p0_large_assump <- 0.98
p0_small_assump <- 0.45
coworker_wt_assump <- 0.15

drop_lg_1000p_15 <- drop_prob(p0_large_assump, prm$offer_kappa_size[["s1000p"]],  coworker_wt_assump * lg$dW_fb_eq)
drop_lg_100_999_15 <- drop_prob(p0_large_assump, prm$offer_kappa_size[["s100_999"]], coworker_wt_assump * lg$dW_fb_eq)
drop_sm_lt25_15  <- drop_prob(p0_small_assump, prm$offer_kappa_size[["lt25"]],    coworker_wt_assump * sm$dW_fb_eq)

# ---- 7. Print summary and save CSV ------------------------------------------
cat("=== ILLUSTRATIVE 58-YEAR-OLD AT 450% FPL (FL Rating Area 60, PY2026) ===\n")
cat(sprintf("Location: FL RA 60 (unweighted median of %d HC.gov areas, $%.2f/mo age-21); age-58 factor %.3f\n", n_hc_areas, bench_21_mo, age_factor))
cat(sprintf("Taxes (2025 brackets, fixed MAGI, NO IRC 162(l)): SE=$%.2f, MAGI=$%.2f, SE_tax=$%.2f, Fed_tax=$%.2f, Y=$%.2f\n",
            se_inc, magi, se_tax, fed_tax_se, Y_se))
cat(sprintf("IRC 162(l) memo (not modeled): CL Bronze MAGI=$%.2f (377.4%% FPL < 400%%); Enh Silver iter MAGI=$%.2f, netS=$%.2f, PTC=$%.2f\n",
            irc162l_cl_bronze_magi, irc162l_enh_magi, irc162l_enh_netS, irc162l_enh_ptc))
cat(sprintf("Spending: synthetic profile=$%.2f (group weighted mean=$%.2f across %d people); wealth unweighted medians across %d singles: liq=$%.0f, nw=$%.0f\n",
            synth_exp_spend, group_mean_esp, n_sub_sp, n_s1_sub, liq_med, nw_med))
cat(sprintf("E[OOP]: UN=$%.2f (unpaid care incl. charity=$%.2f, theta=0), B=$%.2f, S=$%.2f, G=$%.2f, ESI=$%.2f\n\n",
            sum(P_vec * O_UN), sum(P_vec * O_UN_unpaid), sum(P_vec * O_B), sum(P_vec * O_S), sum(P_vec * O_G), sum(P_vec * O_ESI)))

print(se_cases[, .(case, phi = round(phi_flat, 4), gross_S = round(gross_S, 0), ptc_max = round(ptc_max, 0),
                   net_B = round(net_mB, 0), net_S = round(net_mS, 0), net_G = round(net_mG, 0),
                   p_UN = round(p_UN, 4), rev_S = round(ptc_rev_if_S, 0), out_S = round(ptc_out_if_S, 0), exp_ptc = round(exp_ptc, 2))])

cat("\n=== SIDEBAR: LARGE (200+ KFF) & SMALL (10-199 KFF) EMPLOYER OFFERS (CONSISTENT -3.31% FEEDBACK) ===\n")
cat(sprintf("Large KFF 2025->2026: Total=$%.2f ($%.0f*1.05), Worker=$%.2f ($%.0f*1.1611, %.2f%% <= 9.96%%), ER=$%.2f, post-tax=$%.2f\n",
            lg$tot_26, lg$tot_25, lg$ee_26, lg$ee_25, lg$aff_pct, lg$er_26, lg$ee_post))
cat(sprintf("  Offer-drop fed receipts (ledger_esi_tax_prorated): $%.2f (on=$%.2f, off=$%.2f)\n", lg$drop_rev_tot, lg$drop_rev_on, lg$drop_rev_off))
cat(sprintf("  Vol-decline fed receipts (ledger_esi_tax_prorated): $%.2f (on=$%.2f, off=$%.2f) | Worker tax saving alone: $%.2f\n",
            lg$vol_rev_tot, lg$vol_rev_on, lg$vol_rev_off, lg$worker_tax_saving))
cat(sprintf("  Drop (-3.31%% flat shock): w=+$%.2f -> MAGI=$%.2f (%.1f%% FPL), PTC=$%.2f, Cond. Net Fed Cost=+$%.2f (phi=1: PTC=$%.2f, Net=+$%.2f)\n",
            lg$w_pt, lg$magi_drop, lg$fpl_drop, lg$ptc_drop_enh_fb, lg$net_fed_drop_fb, lg$ptc_drop_enh_phi1, lg$net_fed_drop_phi1))
cat(sprintf("  CV Large (-3.31%%): equal-shifter CL=$%.2f -> Enh=$%.2f (dW=$%.2f) | zero-shifter CL=$%.2f -> Enh=$%.2f (dW=$%.2f)\n",
            lg$wtp_cl_eq, lg$wtp_enh_fb_eq, lg$dW_fb_eq, lg$wtp_cl_zero, lg$wtp_enh_fb_zero, lg$dW_fb_zero))
cat(sprintf("  Drop prob (assumed P0=98%%, 15%% coworker wt): 1,000+ slope=%.2f%% | 100-999 slope=%.2f%%\n",
            100 * drop_lg_1000p_15, 100 * drop_lg_100_999_15))

cat(sprintf("\nSmall KFF 2025->2026: Total=$%.2f ($%.0f*1.05), Worker=$%.2f ($%.0f*1.1611, %.2f%% <= 9.96%%), ER=$%.2f, post-tax=$%.2f\n",
            sm$tot_26, sm$tot_25, sm$ee_26, sm$ee_25, sm$aff_pct, sm$er_26, sm$ee_post))
cat(sprintf("  CV Small (-3.31%%): equal-shifter CL=$%.2f -> Enh=$%.2f (dW=$%.2f) | Drop prob (<25 slope, assumed P0=45%%, 15%% wt)=%.2f%%\n",
            sm$wtp_cl_eq, sm$wtp_enh_fb_eq, sm$dW_fb_eq, 100 * drop_sm_lt25_15))

out_tbl <- rbindlist(list(
  data.table(section = "inputs", metric = c(
    "age", "n_hc_areas", "fpl_guideline_2025", "fpl_pct", "magi", "se_net_earnings", "se_tax", "fed_inc_tax_se", "Y_disp_se",
    "irc162l_cl_bronze_magi", "irc162l_enh_silver_magi", "irc162l_enh_silver_net", "irc162l_enh_silver_ptc",
    "fl60_bench21_mo", "age58_factor", "gross_B", "gross_S", "gross_G", "ratio_B", "ratio_G",
    "n_sub_sp", "group_mean_esp", "synth_exp_spend", "n_s1_sub", "median_liq", "median_nw",
    "e_oop_UN", "e_unpaid_care_UN", "e_oop_B", "e_oop_S", "e_oop_G", "e_oop_ESI",
    "beta_age_58", "fpl_mult_400clamp", "beta_eff_58_450", "cal_shifter_25pct_un"
  ), value = c(
    age, n_hc_areas, fpl_guideline_2025, fpl_pct, magi, se_inc, se_tax, fed_tax_se, Y_se,
    irc162l_cl_bronze_magi, irc162l_enh_magi, irc162l_enh_netS, irc162l_enh_ptc,
    bench_21_mo, age_factor, gross_B, gross_S, gross_G, ratio_B, ratio_G,
    n_sub_sp, group_mean_esp, synth_exp_spend, n_s1_sub, liq_med, nw_med,
    sum(P_vec * O_UN), sum(P_vec * O_UN_unpaid), sum(P_vec * O_B), sum(P_vec * O_S), sum(P_vec * O_G), sum(P_vec * O_ESI),
    beta_age_58, fpl_mult_450, beta_58_450, delta_ng_25
  )),
  melt(se_cases, id.vars = "case", variable.name = "metric", value.name = "value")[, .(section = case, metric = as.character(metric), value = as.numeric(value))],
  data.table(section = "sidebar_large", metric = c(
    "wages_base", "fed_inc_tax_w", "fica_ee_w", "Y_disp_w", "mtr_w", "afford_threshold_996",
    "esi_tot_2025", "esi_ee_2025", "esi_tot_2026", "esi_ee_2026", "esi_er_2026", "afford_share_pct", "esi_ee_posttax",
    "drop_rev_tot", "drop_rev_on", "drop_rev_off", "vol_rev_tot", "vol_rev_on", "vol_rev_off", "worker_tax_saving",
    "w_passthrough", "magi_after_drop", "fpl_after_drop", "Y_after_drop",
    "ptc_drop_cl_phi1", "ptc_drop_enh_phi1", "net_fed_drop_phi1", "ptc_drop_enh_fb", "net_fed_drop_fb",
    "wtp_cl_zero", "wtp_enh_fb_zero", "dW_fb_zero",
    "wtp_cl_eq", "wtp_enh_phi1_eq", "dW_phi1_eq", "wtp_enh_fb_eq", "dW_fb_eq",
    "p0_large_assump", "coworker_wt_assump", "drop_prob_1000p_15pct", "drop_prob_100_999_15pct"
  ), value = c(
    wages_base, fed_tax_w_base, fica_ee_base, Y_w_base, mtr_w, afford_threshold,
    lg$tot_25, lg$ee_25, lg$tot_26, lg$ee_26, lg$er_26, lg$aff_pct, lg$ee_post,
    lg$drop_rev_tot, lg$drop_rev_on, lg$drop_rev_off, lg$vol_rev_tot, lg$vol_rev_on, lg$vol_rev_off, lg$worker_tax_saving,
    lg$w_pt, lg$magi_drop, lg$fpl_drop, lg$Y_drop,
    lg$ptc_drop_cl_phi1, lg$ptc_drop_enh_phi1, lg$net_fed_drop_phi1, lg$ptc_drop_enh_fb, lg$net_fed_drop_fb,
    lg$wtp_cl_zero, lg$wtp_enh_fb_zero, lg$dW_fb_zero,
    lg$wtp_cl_eq, lg$wtp_enh_phi1_eq, lg$dW_phi1_eq, lg$wtp_enh_fb_eq, lg$dW_fb_eq,
    p0_large_assump, coworker_wt_assump, drop_lg_1000p_15, drop_lg_100_999_15
  )),
  data.table(section = "sidebar_small", metric = c(
    "esi_tot_2025", "esi_ee_2025", "esi_tot_2026", "esi_ee_2026", "esi_er_2026", "afford_share_pct", "esi_ee_posttax",
    "drop_rev_tot", "vol_rev_tot", "w_passthrough", "magi_after_drop", "fpl_after_drop",
    "ptc_drop_enh_fb", "net_fed_drop_fb", "wtp_cl_eq", "wtp_enh_fb_eq", "dW_fb_eq",
    "p0_small_assump", "coworker_wt_assump", "drop_prob_lt25_15pct"
  ), value = c(
    sm$tot_25, sm$ee_25, sm$tot_26, sm$ee_26, sm$er_26, sm$aff_pct, sm$ee_post,
    sm$drop_rev_tot, sm$vol_rev_tot, sm$w_pt, sm$magi_drop, sm$fpl_drop,
    sm$ptc_drop_enh_fb, sm$net_fed_drop_fb, sm$wtp_cl_eq, sm$wtp_enh_fb_eq, sm$dW_fb_eq,
    p0_small_assump, coworker_wt_assump, drop_sm_lt25_15
  ))
))

fwrite(out_tbl, "results/v05/worked_example_58yo_450fpl.csv")
cat("\nSaved results/v05/worked_example_58yo_450fpl.csv (", nrow(out_tbl), " rows)\n", sep = "")
