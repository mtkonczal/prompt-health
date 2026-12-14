# =============================================================================
# 00_params.R
# Every parameter of the single-person choice model in one place.
#
# CBO publishes no parameter values (hisim2_spec/01_household_choice.md, s. 8).
# Each value below is either from a named public source or a first-pass
# assumption, marked ASSUMPTION. Assumptions are placeholders to be tuned to
# CBO's published policy responses (indirect inference); the base-year fit
# does not depend on them because the shifters are recalibrated to it.
# All dollars are 2026 dollars, annual.
# =============================================================================

# cm_params(preset, ...): the ONE explicit constructor of the model configuration.
#   preset "d72" (DEFAULT since D72, 2026-12-06): s14 with per-member family tier constants (fam_tau_scale = "member") and
#     the D72 joint refit: beta 8.29521875056407e-4, theta 0.0255193037350682, offer kappa 1.69457338866767e-4 (permanent)
#     and 6.74371042428972e-5 (temporary). Presets "p4" = d72 + Phase 4 employer switches; "p4s14" = the pre-D72 p4, frozen.
#   preset "s14" (FROZEN since D72; the default before it): the Session 14 configuration (PROGRESS_PLAN.md D19; the v0.9 anchor):
#     real 2026 plan prices and designs, silver-only CSR loading, beta 1.05e-3, theta 0.030, offer kappa
#     2.45e-4 (permanent) and 9.75e-5 (temporary), the M4 Medicaid-credit bar and the O4 off-exchange
#     dominance both ON, base file v4, spend_scale 1/1.1253. (Called "s11" in the code before NewPath
#     Phase 1; the values are the Session 14 ones.)
#   preset "p2": the session 6-10 default exactly (beta 6.5e-4, theta 0.08, kappa 1.879e-4 / 7e-5,
#     representative plans, one premium factor for every tier, no M4/O4 fixes); verified bit-identical
#     to commit 1c6c78a (choice_model/tests/check_defaults_identity.R).
#   ...: named overrides of any field below. An unknown name is an ERROR (a typo must not silently
#     leave a default in place). real_plans takes TRUE, FALSE, "prices" or "designs" (one part only).
# No environment variable is read here. The old HISIM_* variables are mapped to overrides by the single
# legacy shim cm_params_from_env() at the end of this file (kept so the older analysis scripts run).
# Fields added in NewPath Phase 1: pov_scale (poverty guidelines relative to income, a projection year's
# 1/k_t, passed through prm instead of options()), prem_scale (benchmark premium level, see
# person_benchmark()), proj_parts / emp_reweight / esi_share_g (projection switches, R/13_projection.R),
# plan_data_dir, wealth_file. Pruned: fam_mcd_keep (HISIM_FAM_MCDKEEP; never converged, t8c).
# Presets (D72, 2026-12-06): "d72" (DEFAULT) = s14 with per-member family tier constants (fam_tau_scale = "member") and the D72
# joint refit of beta, un_debt_theta, offer_kappa, offer_kappa_temp (results/d72_refit_2026-12/summary.csv; prereg 27adb67,
# results 5178923). "s14" is FROZEN at the D19 values with fam_tau_scale = "hiu" (legacy identity gates). "p2" legacy, unchanged.
# "p4" = d72 + the Phase 4 employer switches (no separate fit); "p4s14" = the pre-D72 p4 (s14 + the same switches), frozen.
cm_params <- function(preset = c("d72", "s14", "p2", "p4", "p4s14"), ...) {
  preset <- match.arg(preset)
  ov <- list(...)
  if (length(ov) && (is.null(names(ov)) || any(!nzchar(names(ov)))))
    stop("cm_params(): every override must be named.", call. = FALSE)
  if (anyDuplicated(names(ov))) stop("cm_params(): duplicated override names: ", paste(names(ov)[duplicated(names(ov))], collapse = ", "), call. = FALSE)
  p2 <- preset == "p2"; p4 <- preset %in% c("p4", "p4s14"); d72 <- preset %in% c("d72", "p4")
  prm <- list(
    year = 2026L,

    # ---- Utility form (session 7, 2026-11-25) ----
    # "2019": CBO's released code, linear in dollars with a CARA mean-variance
    #   penalty: V = -C - E[OOP] - rho/2 Var[OOP] (+ shifter, in dollars).
    # "2021": CBO's 2021 deck (slides 23, 26, 30), expected log utility over
    #   health states: V = sum_s p(s) ln(Y - C - OOP(s) - theta * debt(s))
    #   (+ shifter, in log points), Y = the HIU's disposable income
    #   (pe_disposable_income_hiu; the deck's gross income minus taxes).
    #   Dollars matter less as income rises (marginal utility 1 / consumption),
    #   and risk aversion comes from the curvature (relative risk aversion 1),
    #   so rho and rho_un are not used.
    # Not in the 2021 form here (no wealth on our base file): the uninsured
    #   OOP cap rising with wealth and theta(w) rising with wealth; theta is
    #   one constant (un_debt_theta_2021). Mandate penalty k_pi is moot (no
    #   federal penalty in 2026). 16 MEPS health states, not CBO's 14.
    # cm_params(utility_form = "2021") selects the 2021 form (beta and theta then take their 2021 values below).
    utility_form = "2019",
    # 2021 form: consumption floor in each health state (annual dollars per
    # HIU). ln() needs Y - C - OOP(s) > 0; 4.8% of people under 65 have
    # disposable HIU income <= 0 in the CPS, and catastrophic states can
    # exceed income. Consumption is floored here. ASSUMPTION: $1,000, a
    # placeholder; it sets how bad a catastrophic uninsured state is for
    # low-income HIUs. People whose consumption is at the floor in every
    # state are price-insensitive (all options give ln(floor)).
    log_cons_floor = 1000,
    # 2021 form: logit scale on log utility (CBO's beta_1: "set exogenously",
    # 2021 deck). Not comparable to the 2019 beta: a dollar moves log utility
    # by 1 / consumption, so the 2019 beta of 6.5e-4 per dollar corresponds
    # to about 6.5e-4 x consumption, about 20-30 for HIUs with $30-50k.
    # Fitted in session 7 on base file v4 (analysis/fit_joint.R u2021, 9-point
    # grid plus a point run): beta 27, theta 0.10 gives CBO 61734's -3.6M
    # uninsured (-3.62M) and R0 1.024 (insurers 1.03); premiums -3.6% vs CBO
    # -8.2%, out of reach at a realistic R0 as in the 2019 form. beta 33
    # matches S.3385's +4.0M instead (+4.13M), the 2021 analogue of P2 (D8).
    # See choice_model/README.md, "2021 utility form".
    beta_single_2021 = 27,
    beta_family_2021 = 27,
    # 2021 form: cost per dollar of unpaid debt for the uninsured (inside the log).
    un_debt_theta_2021 = 0.10,

    # ---- Preferences (2019 linear form: V = -C - E[OOP] - rho/2 Var[OOP] + shifter) ----
    # beta: logit scale per annual dollar. Current best 6.5e-4 (2026-11-25,
    # second-pass fit "P2"): with theta 0.08 and spend_scale 0.889 it matches
    # CBO's held-out S.3385/H.R.1834 2028 effects on insured (+4.2M vs +4.0M)
    # and employer coverage (-1.85M vs -2.1M); it undershoots marketplace
    # (+5.5M vs +6.2M) and premiums (-6.3% vs -9.0%). The alternative P1
    # (1.23e-3) matches the marketplace gain but overshoots insured (+5.6M).
    # Base file v4 (session 6, CMS marketplace calibration): P2 still gives
    # +4.20M insured, but employer -1.28M and premiums -4.9%; beta 5e-4
    # ("P3") matches CBO 61734's 3.6M instead. Kept at P2 pending the owner
    # (PROGRESS_PLAN.md D8).
    # History: 6e-4 (first build), 1.0e-3 (D7, from the singles bridge).
    # Finkelstein-Hendren-Shepard (2019) would imply about 2.3e-3.
    # Session 11 joint refit (real plans, silver-only loading; D17): 1.05e-3.
    # With R0 held at 1.035 (theta 0.027) and the employer offer response, it
    # reproduces CBO 60437's insured +3.4M with the permanent kappa (fitted to
    # -3.5M employer) and S.3385's +4.0M with the temporary kappa (fitted to
    # -2.1M employer). Real plans flatten the coverage response (likely
    # because cheaper real bronze already gives many low-income households
    # near-zero net premiums at current law; not decomposed), hence the rise
    # from P2. choice_model/README.md, "Joint refit and new defaults".
    # D72 (2026-12-06): 8.29521875056407e-4 under fam_tau_scale = "member" (joint refit; weakly identified, insured within 0.05M
    # for beta in about [8.1e-4, 8.5e-4]).
    beta = if (p2) 6.5e-4 else if (d72) 8.29521875056407e-4 else 1.05e-3,
    # CARA risk aversion for insured alternatives and (smaller, per the 2019 deck
    # slide 21) for the uninsured. ASSUMPTION: order of magnitude of Handel (2013).
    rho = 2e-4,
    rho_un = 1e-4,
    # Nest dissimilarity. Singleton nests (uninsured, Medicaid, ESI) are
    # unaffected by mu. ASSUMPTION for the two nongroup nests.
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.5, OFF = 0.5),

    # ---- Out-of-pocket rules for nonplan alternatives ----
    mcd_oop_share = 0.02,          # Medicaid cost sharing as a share of spending (CBO's MCD_pct). ASSUMPTION.
    # Uninsured, CBO 2021 deck slides 25-26 structure. What the uninsured PAY:
    #   paid = min(kappa(fpl) * s, cap), kappa = min(1, k0 + k1 * fpl / 100)
    # k0, k1 fitted 2026-11-25 to mean and SD of out-of-pocket payments of
    # full-year uninsured adults 19-64 in MEPS-HC 2023-24 by income band
    # (choice_model/analysis/fit_uninsured_rule.R): they pay about 4-9% of
    # typical-plan spending. The cap is not identified by MEPS (Inf).
    # What being uninsured COSTS in utility adds unpaid bills:
    #   cost = paid + theta * c(fpl) * (s - paid),  c(fpl) = min(1, fpl / un_debt_full_fpl)
    # c(fpl) is the share of unpaid spending that lands as debt rather than
    # charity care: CBO scales spending down for lower-income people (slide 26);
    # ASSUMPTION that charity care phases out linearly up to 400% FPL.
    # theta is the cost per dollar of unpaid debt (borrowing, collections,
    # credit damage, possible repayment; CBO: theta < 1, rising with wealth).
    # MEPS sees payments, not unpaid bills, so theta is identified by the
    # nongroup premium response (adverse selection), fitted jointly with beta
    # to CBO 61734 (choice_model/analysis/fit_joint.R). 0 until that fit.
    un_kappa = c(k0 = 0.0419, k1 = 0.00465),
    un_cap = c(c0 = Inf, c1 = 0),
    # P2 (2026-11-25): 0.08. Session 11 (D17): 0.027, which puts the base pool's
    # loss ratio R0 at 1.035 (insurers' 2024 experience 1.03) on real 2026
    # premiums; 0.08 was set on representative premiums 4.5% too high.
    # Session 14 (D19): 0.030. The M4 Medicaid-credit bar removes costly single
    # Medicaid reporters from the credit-eligible pool, dropping R0 to 1.029 at
    # theta 0.027; 0.030 restores R0 1.035.
    # D72: 0.0255193037350682 (R0 1.035 under fam_tau_scale = "member").
    un_debt_theta = if (p2) 0.08 else if (d72) 0.0255193037350682 else 0.030,
    # Income at which all unpaid spending counts as debt (c(fpl) = 1). Default
    # 400. Override un_debt_full_fpl for sensitivity runs (session 9
    # selection test: 100 = full debt cost from 100% FPL; 1 = flat).
    un_debt_full_fpl = 400,
    # ---- Session 10: CBO 2021 wealth-based uninsured cost (switch, default OFF) ----
    # HISIM_UN_WEALTH=1 (R/12_uninsured_wealth.R; wealth imputed from the SCF
    # 2022 by base_file/run_wealth_impute.R):
    #   paid = min(kappa_w(fpl) * s, cap),  cap = c0 + c1 * income + c2 * liquid assets
    #   cost = paid + theta(w) * c(fpl) * (s - paid)
    #   theta(w) = un_debt_theta * un_w_theta_low   if net worth <  un_w_theta_cut
    #            = un_debt_theta                    if net worth >= un_w_theta_cut
    # kappa_w and the cap are fit E of analysis/fit_uninsured_wealth.R (MEPS
    # 2023-24 uninsured adults on v4; the cap is "liquid assets plus about a
    # year of income" and binds in about 4% of person-states). theta(w) steps
    # up with wealth (2021 deck slide 23: "increases discretely"). Under the
    # switch, un_debt_theta is the HIGH-wealth theta. HISIM_THETA_W_CUT and
    # HISIM_THETA_W_LOW set the step; un_w_theta_low = 1 is a flat theta.
    un_wealth = FALSE,
    un_w_kappa = c(k0 = 0.05423309, k1 = 0.003104624),
    un_w_cap = c(c0 = 0, c1 = 1.042153, c2 = 1),
    un_w_theta_cut = 10000,
    un_w_theta_low = 1,
    # Wealth file (path relative to the project root), read only when un_wealth is TRUE.
    wealth_file = "data/processed/base_file/asec2026_hiu_wealth_v4.rds",

    # An alternative is unavailable if its net premium is at least this share of
    # disposable income (CBO's budget_constraint_frac). ASSUMPTION.
    budget_frac = 0.30,

    # ---- Employer coverage, single ----
    # Worker contribution: KFF Employer Health Benefits Survey 2025 average for
    # single coverage (about $1,440) grown about 6% to 2026. ASSUMPTION on growth.
    # Contributions are pre-tax (section 125), so the post-tax cost uses the
    # worker's federal income plus payroll marginal rate from PolicyEngine.
    esi_ee_contrib_single = 1530,
    # Plan design: deductible near the KFF 2025 average for single coverage,
    # 20% coinsurance, $5,000 out-of-pocket maximum. ASSUMPTION.
    esi_plan = list(D = 1900, c1 = 0.20, M = 5000),

    # ---- Nongroup plans ----
    # Premium of each tier relative to the benchmark (second-lowest-cost silver).
    # Silver loading puts gold close to silver. ASSUMPTION; replace with CMS
    # 2026 landscape files. Off-marketplace premiums equal marketplace premiums
    # (same plans must be offered outside, CBO's comment in calc_U_nongroup_hiu1.sas).
    tier_prem_ratio = c(B = 0.80, S = 1.00, G = 1.05),
    # Plan designs: representative 2026 designs, not solved for AV. Metal AV
    # (60/70/80%) is defined on CMS's AV-calculator standard population, which
    # spends less than our "typical private plan" measure (2026 mean about
    # $12,000 for the privately insured under 65, after the D1 level scalar).
    # On our population no bronze design with the legal $10,600 maximum gets
    # below an AV of about 0.64, so solving for AV on our population fails.
    # Deductibles: ASSUMPTION, approximate KFF averages of combined medical and
    # drug deductibles for marketplace plans by metal and CSR level; verify
    # against CMS 2026 plan attributes PUF. 2026 self-only maximum $10,600; CSR
    # maximums 1/3 (87% and 94% variants) and 4/5 (73%) of it, rounded down to $50.
    # The AV each design implies on our population is reported in the run log.
    tier_ded  = c(B = 7500,  S = 5300,  G = 1600, S73 = 4500, S87 = 800,  S94 = 100),
    tier_c1   = c(B = 0.40,  S = 0.30,  G = 0.20, S73 = 0.25, S87 = 0.15, S94 = 0.10),
    tier_moop = c(B = 10600, S = 10600, G = 8000, S73 = 8450, S87 = 3500, S94 = 3500),

    # ---- Premium tax credit ----
    # Employer offer is affordable if the worker's single contribution is at most
    # this percent of household income (2026, IRS Rev. Proc. 2025-25).
    affordability_pct = 9.96,
    # People who report subsidized marketplace coverage in the CPS (NOW_MRKS = 1)
    # and are lawfully present are treated as credit-eligible, whatever their
    # annual income, employer offer or Medicaid status says. Mirrors the base
    # file's medicaid_chip_elig_hisim (rules OR reports). Reason: the CPS
    # measures last calendar year's income, the credit runs on income projected
    # at enrollment, and the safe harbor lets people who projected >= 100% FPL
    # keep the credit. Their income for the credit is projected income: annual
    # income clamped into [100%, 400%] FPL, fixed across policy scenarios.
    # Caveat: only reporters get this; similar non-reporters do not.
    ptc_reporters_eligible = TRUE,
    # CMS-calibrated projected income (base file v4, session 6, 2026-11-25).
    # When the base file carries fpl_proj_mkt / mkt_sub_adj
    # (base_file/R/11_marketplace_adjust.R), marketplace enrollees' credit
    # runs on projected income mapped to CMS's 2026 distribution (by state
    # group), and "reporter" status (credit-eligible whatever the rules say)
    # is projected income in 100-400% FPL instead of the CPS subsidy question
    # NOW_MRKS. FALSE = the earlier rule (NOW_MRKS reporters, annual income
    # clamped to 100-400%). Same caveat as above, larger: the mapped income
    # is often well below annual income, and only enrollees get it.
    mkt_proj_income = TRUE,
    # Shifter cells' income band from projected income (fpl_proj: CMS-mapped
    # for marketplace enrollees, annual for everyone else) instead of annual
    # income. CBO's calibration targets are CMS counts by CMS-measured income,
    # so base-year predicted marketplace by income then matches CMS. With
    # annual-income cells, predicted enrollment leaks within a cell to
    # uninsured people with higher projected income (base-year marketplace at
    # 100-150% fell to 34% of the modeled total vs CMS 46%). Session 6.
    cells_on_proj_income = TRUE,

    # ---- Families (multiperson HIUs, pass 1) ----
    # Worker contribution for family coverage: KFF EHBS 2025 average (about
    # $6,850) grown about 6% to 2026. ASSUMPTION on the level and growth.
    esi_ee_contrib_family = 7260,
    # Family deductible and out-of-pocket maximum = 2x self-only (ACA family
    # maximum is 2x self-only). Applied to the family's total spending
    # (aggregate deductible; embedded individual limits ignored). ASSUMPTION.
    family_multiplier = 2,
    # Health-state draws per HIU to get the distribution of family spending
    # (2021 deck slide 30: product of members' state probabilities, members
    # independent). Common random numbers across alternatives; fixed seed.
    family_draws = 100L,
    family_seed = 20261125L,
    # Nest dissimilarities for the family GNL. ASSUMPTION; the singles grid
    # showed mu barely moves responses.
    mu_family = c(ESI = 0.5, MKT = 0.5, OFF = 0.5, PUB = 0.5, UN = 1),

    # ---- Calibration ----
    # National metal-tier shares of marketplace plan selections, the only tier
    # target (CPS does not report tier). CMS 2026 OEP state x metal PUF, 50
    # states + DC, bronze/silver/gold (22.97M; platinum and catastrophic not in
    # the file): B 39.85%, S 42.87%, G 17.28%. 2026 is our base year. (Until
    # 2026-11-25 this was 30/56/14, which matches 2025: 30.1/56.6/13.3.)
    tier_share_target = c(B = 0.3985, S = 0.4287, G = 0.1728),
    # Tier-offset normalization and family scaling (Step 2b consensus item 4, kappa_consensus_final.md; default OFF).
    # tau_norm: which tier offsets are normalized to zero after each calibration step (singles 05_calibrate.R and families
    # 09_family_calibrate.R). "S" (default) = silver 0, as always; "B" = bronze 0; "sum0" = tier_share_target-weighted
    # sum of tau is 0. Singles are invariant to it by algebra (a constant moved from tau to the MKT and OFF deltas);
    # families are not while tau enters once per HIU and delta once per member. [EMPIRICAL MEANING for families]
    tau_norm = "S",
    # fam_tau_scale: how tau enters family utility. "hiu" = once per HIU on every tiered alternative;
    # "member" = times the number of nongroup members under the alternative (N_MKT on m* and SM*, N_OFF on o*), with the
    # tier Newton step divided by the observed mean MKT member count. The Medicare buy-in carries the same term (26_medicare_buyin.R, D72).
    # [EMPIRICAL MEANING] D72: "member" in presets d72 and p4 (the default); "hiu" in s14, p2, p4s14.
    fam_tau_scale = if (d72) "member" else "hiu",
    # Spending level used by the choice model, relative to base file v2's
    # health spending (which carries the D1 level scalar 1.1253 to CBO's
    # $6,700). 1 = as in the base file; 1 / 1.1253 = the pre-scalar
    # (nhea_phc + meps_by_group) level. What the uninsured PAY is held at the
    # MEPS fit whatever the level (kappa is rescaled). Tested 2026-11-25
    # against insurers' actual loss ratio (URR PUF 1.03 in 2024).
    # Set to 1 / 1.1253 on 2026-11-25 (second-pass fit): without the D1 scalar the
    # base pool loss ratio (0.98) matches insurers' 2024 experience (1.03); with it,
    # 1.13. Owner decision 2026-11-25: KEEP, as a labeled stand-in for HISIM2's
    # unmodeled plan-generosity (moral hazard) spending adjustment: CBO's level is
    # spending in a "typical private plan", while marketplace enrollees are in
    # leaner plans. Report headline results both ways; replace with an explicit
    # plan-generosity adjustment later and then return to 1.
    # Session 15 (t6): overridden with cm_params(spend_scale = ...) for the generosity tests
    # (the DEFAULT is not changed).
    spend_scale = 1 / 1.1253,
    # A shifter cell needs at least this many unweighted observed choosers;
    # otherwise it pools to the income band, then to the whole group.
    min_cell_n = 25L,
    # ---- Employer offer response (R/11_employer_offers.R, session 9) ----
    # kappa: logit coefficient of a firm's offer decision on its coworkers'
    # average willingness to pay for the offer (per annual dollar per worker);
    # CBO's beta_k * beta_wtp, value unpublished. Calibrated 2026-11-26 to CBO
    # 60437 (permanent enhanced credits: employment-based coverage -3.5M,
    # "driven primarily by a reduction in offers"); see choice_model/README.md.
    # Fitted value 1.879e-4 (choice_model/analysis/fit_offers.R fit, run
    # 2026-11-26 01:48): employer -3.50M at P2 with the premium loop. It is a
    # long-run, permanent-policy value; scripts use it only when they opt in
    # (validate.R and premium_gap.R with HISIM_OFFERS=1), so every other
    # script's results are unchanged.
    # Session 11 joint refit (D17): 2.36e-4 at beta 1.05e-3, theta 0.027, real
    # plans and silver-only loading (employer -3.5M, insured +3.4M vs CBO
    # 60437's -3.5M and +3.4M). P2 value 1.879e-4.
    # Session 12 (D18): refit to 2.52e-4 after fixing eo_scenario()'s second
    # pass (WTP now at the solved tier factors under silver loading; with the
    # fix, 2.36e-4 gave employer -3.34M). Fit points (analysis/fit_offers.R,
    # output/fit_offers_progress_s12_perm.txt): 2.50e-4 -3.49M, 2.53e-4
    # -3.51M (insured +3.40M, benchmark -3.95%).
    # Session 14 (D19): refit to 2.45e-4 on the M4/O4 fixes (beta 1.05e-3,
    # theta 0.030): employer -3.50M, insured +3.41M, benchmark -4.87%.
    # D72: 1.69457338866767e-4 (employer -3.50M, insured +3.39M under fam_tau_scale = "member").
    offer_kappa = if (p2) 1.879e-4 else if (d72) 1.69457338866767e-4 else 2.45e-4,
    # Temporary-policy kappa (D12): fitted to CBO S.3385's -2.1M employer
    # change (temporary extension through 2028; firms anticipate expiry and
    # have switching costs). A reading of CBO, not a model result. Used by
    # validate.R and premium_gap.R with HISIM_OFFERS=temp. P2 value 7e-5.
    # Session 12 (D18): 1.07e-4 after the eo_scenario() fix (employer -2.10M,
    # insured +4.02M, benchmark -4.58%).
    # Session 14 (D19): refit to 9.75e-5 on the M4/O4 fixes: employer -2.10M,
    # insured +4.04M, benchmark -5.57%.
    # D72: 6.74371042428972e-5 (employer -2.11M, insured +3.89M held out).
    offer_kappa_temp = if (p2) 7e-5 else if (d72) 6.74371042428972e-5 else 9.75e-5,
    # Coworker cells need this many holders and workers, else they pool.
    offer_min_cell_n = 30L,
    synthetic_firms_file = NULL,
    # Provisional size gradient for Phase 2 verification. Phase 3 fits elasticities.
    offer_kappa_size = c(lt25 = 2e-4, s25_99 = 1e-4, s100_999 = 4e-5, s1000p = 1e-5),
    offer_temp_mult = 0.4,
    # Phase 4 T2c (R/11_employer_offers.R eo_holders; decisions choice_model/output/p4_t2c_decisions.md): how coworkers are pooled into
    # firm types. "own_cell" (default, bit-identical): size x industry x WAGE BAND x state group, pooling to size x wage x state group,
    # then size. "firm_avg": size x industry x state group (wage band dropped, industry kept), then size x state group, then size; the
    # cell's WTP change is the (1/3 + 1/3 x wage percentile)-weighted average over the pooled wage distribution (CBO WP 2021-15 pp. 39-40).
    # "size_state": size x state group (6 cells), then size (sensitivity). kappa is NOT refit. [EMPIRICAL MEANING when not "own_cell"]
    offer_mix = if (p4) "firm_avg" else "own_cell",
    # Phase 4 T2d (R/11_employer_offers.R eo_gain_*; decisions choice_model/output/p4_t2d_decisions.md): offer_two_way = TRUE lets cells with
    # dWbar > 0 (the offer is worth MORE under the scenario) start offering: among a cell's non-offering workers the probability of gaining an
    # offer is offer_gain_scale x max(0, (P1 - P0) / (1 - P0)). Default FALSE = the one-way clamp, bit-identical. offer_gain_scale = 0 reproduces
    # the one-way result through the new machinery (identity test; also a labeled sensitivity). kappa is the same for gains and drops, not refit.
    # [EMPIRICAL MEANING when TRUE]
    offer_two_way = p4,
    offer_gain_scale = 1,
    # offer_gain_dw: which WTP change drives a cell's GAIN probability (drops always use the holders' dWbar). "holders" (default): the holders' weighted mean
    # (a non-offering firm decides on the WTP of workers at offering firms in the same cell); "own_nonholders": the weighted mean of the non-offering
    # workers' OWN WTP change for the offer they would get (computed in the full-offer universe); "all": holders and non-holders pooled (CBO averages
    # over all of a firm's employees). Only read when offer_two_way is TRUE.
    offer_gain_dw = "holders",
    # Silver-only CSR loading in the premium loop (D11, built session 9):
    # FALSE = one factor for every tier; TRUE = index rate from standard
    # claims, CSR cost loaded on silver (R/10_premium_loop.R). Default TRUE
    # since session 11 (D13, D17); HISIM_SILVER_LOAD=0 turns it off.
    silver_load = !p2,
    # Real 2026 plan prices and designs (session 10, step 3 of PROGRESS_PLAN.md
    # section 7): FALSE = the representative tier ratios and designs above;
    # TRUE (default since session 11, D13, D17) = state tier price ratios (lowest bronze and lowest gold
    # over the second-lowest silver, age 21, CMS PY2026 Exchange PUF) and
    # national designs by metal and CSR level from CMS 2026 data
    # (choice_model/data_build/exchange_puf_2026.R; see cm_apply_real_plans()).
    # The benchmark level stays PolicyEngine's. HISIM_REAL_PLANS=0 turns it off;
    # HISIM_REAL_PLANS=prices or =designs applies one part only (decomposition).
    real_plans = !p2,   # TRUE/FALSE, or "prices" / "designs" for one part only; stored as TRUE when any part is on
    # ---- Session 14: two fixes to held-out CBO misses (task 1; D19) ----
    # mcd_credit_bar (M4): singles' PTC eligibility excludes everyone flagged
    # Medicaid/CHIP-eligible (medicaid_chip_elig_hisim), as families already do
    # (family members with pub = TRUE are never on a marketplace plan). Without
    # it, single Medicaid reporters who are ineligible on PolicyEngine's rules
    # are also credit-eligible and can leave Medicaid for a credit, which is the
    # model's Medicaid/CHIP miss (session 13, analysis/medicaid_outside_diagnosis.R).
    # ON by default since session 14; HISIM_MCD_BAR=0 turns it off (also off
    # under HISIM_DEFAULTS=p2).
    mcd_credit_bar = !p2,
    # off_dominance (O4): outside-marketplace alternatives are unavailable to a
    # unit whose plan members can all buy on the exchange and who has a positive
    # credit (CBO's logic: the same plan, with the credit only on the exchange).
    # Applied in the base year (observed off-marketplace holders with a credit
    # are relabeled marketplace in build_singles / handled by fm_observed_alt for
    # families) and in scenarios, with shifters recalibrated.
    # ON by default since session 14; HISIM_OFF_DOMINANCE=0 turns it off (also
    # off under HISIM_DEFAULTS=p2).
    off_dominance = !p2,
    # ---- D87 (2026-12-11): family Medicaid/CHIP fix, Change 1 (docs/research/designs/d86_family_medicaid_fix_design.md) ----
    # [EMPIRICAL MEANING] fam_obs_tie2: fm_observed_alt() ranks alternatives exactly tied on the member type score by a second score in
    # which a public-eligible nongroup reporter matches Medicaid and an observed off-exchange member matches a Marketplace type (one way). Moves the
    # all-public-eligible nongroup-reporter HIUs (0.83M persons in the 2025 base, about 0.04M in 2026) from the UN target to PUB.
    # TRUE in d72 and p4 (L inherits it; its config file and hash are untouched); FALSE in the frozen s14, p4s14 and p2.
    # HISIM_FAM_OBS_TIE2=0 turns it off.
    fam_obs_tie2 = d72,
    # [EMPIRICAL MEANING] fam_pub_dominance (Change 2, adopted because Change 1 alone left a -0.318M fall): an HIU whose observed
    # alternative covers a public-eligible child under 19 by Medicaid loses UN in the base and every scenario, and loses S1/S2/S12
    # wherever SPO1/SPO2/SPO12 is available (fm_pub_dominance(), R/08_family_utility.R). This changes the base calibration and the
    # pooled S-group nest allocation in fm_alpha(). Same defaults; HISIM_FAM_PUB_DOMINANCE=0 turns it off.
    fam_pub_dominance = d72,
    # ---- Session 15 (task 6): plan-generosity spending adjustment (switch, default OFF) ----
    # HISIM_GENEROSITY=1 (R/01_plan_design.R, cm_generosity_m()): total spending
    # under a nongroup/employer plan k is spending_ref * m_k, with
    #   m_k = ((1 - AV_k) / (1 - AV_ref))^(-gen_eps)
    # (constant-elasticity demand in the average enrollee cost share 1 - AV; m = 1
    # at the reference plan). AV_k is the plan's AV on the privately insured
    # under-65 at reference spending (build_plan_designs). gen_eps 0.2: RAND HIE
    # elasticity of spending w.r.t. out-of-pocket price (HISIM_GEN_EPS).
    # gen_av_ref: AV of the plan at which the base-file spending is measured;
    # NA = the model's ESI design on our population (HISIM_GEN_AVREF overrides).
    # gen_scope: "claims" (default when on) = m scales insurer claims only (the
    # consumer's utility keeps OOP at reference spending: by the envelope theorem
    # the induced care is valued at its price, so only the cost-share change
    # matters to choice); "both" = OOP moments in utility also use induced
    # spending (no credit for the benefit of the extra care; a sensitivity).
    # Uninsured and Medicaid spending are NOT scaled (the uninsured cost rule is
    # already MEPS-fitted). With the switch off nothing here is read.
    generosity = FALSE,
    gen_eps = 0.2,
    gen_av_ref = NA_real_,
    gen_scope = "claims",
    # gen_form: "price" (default; the formula above) or "av" (m = (AV_k / AV_ref)^gen_eta,
    # milder at high AV; gen_eta 0.3, set to roughly match the federal risk-adjustment
    # induced-utilization factors, see the session 15 t6 report). HISIM_GEN_FORM, HISIM_GEN_ETA.
    gen_form = "price",
    gen_eta = 0.3,
    # Session 15 (t8d): gen_form "csr" = HHS risk-adjustment induced demand factors (CMS, HHS-Operated
    # Risk Adjustment Technical Paper, Oct 2021, App. A, Tables A.1 and A.2): metal IDF (bronze 1.00,
    # silver 1.03, gold 1.08) times CSR IDF (73%: 1.00, 87%: 1.12, 94%: 1.12). gen_csr_idf = the CSR
    # IDFs for S73, S87, S94 (HISIM_GEN_CSR_IDF, comma list; "1,1,1" = no induced demand from CSR,
    # the CMS 2017 EDGE finding). m_k = IDF_k / IDF(AV_ref), IDF(.) interpolated on plan AV on our
    # population. See cm_generosity_m().
    gen_csr_idf = c(1, 1.12, 1.12),
    # ---- Session 15 (t3): family glitch switch, default OFF (current law, the 2023 fix) ----
    # HISIM_FAMILY_GLITCH=1: pre-2023 rule, family members barred from the credit
    # when the worker's SELF-ONLY contribution is affordable; reporters of
    # subsidized coverage stay eligible. =2: same, and the bar binds reporters too.
    # See R/07_family_data.R fm_ptc_eligibility().
    family_glitch = "0",
    # ---- Session 15 (t8c): segment-specific family calibration, default OFF ----
    # HISIM_FAM_SEGMENT=1: adds ESI and MCD member-shifter intercepts for the "glitch-exposed"
    # segment of families (HIUs with a member whose credit eligibility differs between the
    # 2023 rule and the pre-2023 glitch rule) on top of the usual cells, calibrated so predicted
    # ESI and MCD person counts in the segment equal observed counts. Damped fixed point with a
    # convergence guard (R/09_family_calibrate.R). fam_segment_damp: step damping;
    # fam_segment_types: types that get an intercept (HISIM_FAM_SEGMENT_TYPES, "ESI,MCD").
    fam_segment = FALSE,
    regularize_shifters = FALSE,
    fam_segment_damp = 0.5,
    fam_segment_types = c("ESI", "MCD"),
    # ---- Phase 4 T3d (design choice_model/output/p4_t3d_design.md, v2 section): own shifter for ECD1/ECD2, default OFF ----
    # fam_ecd_shifter = TRUE: (1) fm_observed_alt() breaks member-type TIES by the observed dual child (ESI + Medicaid flags, age < 19), so an HIU with
    # one is observed on ECD1/ECD2 instead of EF1/EF2 (identical member types: cover code D counts as ESI); (2) the family shifter gains N_D(alt) x g[cell],
    # g calibrated so predicted dual-child persons by cell equal those under the observed alternatives. Targets are the base file's dual imputation (D37b, a v5
    # base-file question, NOT changed here), so the result is a calibration device, not behavioral evidence. fam_ecd_damp: Newton damping.
    # fam_ecd_epo (read only when fam_ecd_shifter is TRUE): an EPO1/EPO2 constant calibrated so predicted P(EPO) equals the observed-alternative share in a segment.
    #   "none" (default): no constant. "segment": S_M = HIUs whose public children are observed Medicaid-only (a FIT CHECK only: the segment conditions on the observed
    #   outcome, so fitting it mechanically lowers P(ECD1) there). "covariate": S_C = offer, split_ok and a public child, NOT conditioned on observed kid coverage;
    #   its test is the unfitted allocation within S_C (design v3, option A).
    # fam_ecd_dtype (read only when fam_ecd_shifter is TRUE; design v3, option B): "esi" (default) = a D child enters the SHIFTER as an ESI member; "mcd" = as a
    #   Medicaid member (delta_MCD + g_dual instead of delta_ESI + g_dual). Shifter counts only: the reporting type (esi_priority / any_source) is unchanged.
    # fam_ecd_cells: "all" (default, ONE g: the imputation draws one rate per stratum, base_file/R/09_medicaid_adjust.R:15-28) or "band" (income band,
    # pooled to "all" below min_cell_n dual members under the observed alternatives; sensitivity).
    # [EMPIRICAL MEANING when TRUE]
    fam_ecd_shifter = FALSE,
    fam_ecd_damp = 0.5,
    fam_ecd_cells = "all",
    fam_ecd_epo = "none",
    fam_ecd_dtype = "esi",
    # fam_ecd_newton (read only when fam_ecd_shifter TRUE and fam_ecd_dtype "mcd"; design v3 addendum 2): "as_reported" (default) = the Newton steps of the type deltas use
    # nbar and the predicted share with a D child counted as ESI (the reporting type), which mismatches the shifter under dtype "mcd" (arm B did not converge, MCD log ratio
    # stuck at 4.25e-02); "consistent" = nbar and the predicted share use the shifter typing (D counted as MCD). Targets and residuals stay in the reporting types. Damping unchanged.
    fam_ecd_newton = "as_reported",
    # Phase 5 MediKids Stage 2, Route S (design: choice_model/output/p5_medikids_stage2_design.md, "Route S pre-registration"). sg_par = TRUE: nondependents 19-25 on a
    # parent's plan are released from the hold and get ONE extra singles alternative PAR "on a parent's family plan" (marginal premium 0), available with weight P_parent
    # (the parent HIU's probability of a family employer alternative) through available / unavailable sub-rows; one shifter delta_NDC by singles cell is calibrated to
    # the observed on-plan count. Needs the families pass FIRST. sg_par_p (read only when sg_par is TRUE): "scenario" (HEADLINE: P_parent recomputed in each scenario from
    # the scenario families pass) or "base" (SENSITIVITY: P_parent fixed at its base-year value). [EMPIRICAL MEANING when TRUE: a Replication-mode departure from CBO.]
    sg_par = FALSE,
    sg_par_p = "scenario",
    # Addendum 1: sg_par_oop scales the PAR out-of-pocket moments (1 = the ESI single-plan moments; pre-registered arms 0.5 and 1.5, recalibrated). sg_par_cells: "cell"
    # (default: NDC cells = age band x income band) or "cell_type" (SENSITIVITY arm: NDC cells x parent type EF vs EPO/ECD). sg_mcd_oop_1925: NA (default, no change) or the
    # Medicaid cost-sharing share for ages 19-25 in the scenario (0 = the bill as written, 0.02 = sensitivity); read only by the scenario step (not built yet).
    sg_par_oop = 1,
    sg_par_cells = "cell",
    sg_mcd_oop_1925 = NA_real_,
    # Transition layer for temporary and newly enacted policies (session 15, task t4;
    # R/15_transition.R, README "Transition layer"). OFF by default: with the switch off
    # transition_apply() returns the static (steady-state) path untouched and nothing
    # else in the model reads these fields. trans_lambda_cov: share of the gap between
    # the realized and the steady-state insured effect closed each year (coverage
    # inertia, also the decay speed after expiry); trans_lambda_prem: same for the
    # benchmark premium effect (premiums set a year ahead, persistence after expiry).
    transition = FALSE,
    trans_lambda_cov = 0.70,
    trans_lambda_prem = 0.70,
    calib_tol = 1e-7,
    calib_maxit = 5000L,

    # ---- NewPath Phase 1: fields that used to be options() / environment side channels ----
    # pov_scale: poverty guidelines relative to the 2026 guidelines, 1 = 2026 (a projection year sets 1 / k_t,
    # k_t = real income growth, in R/13_projection.R proj_build()). Read by poverty_line() through
    # build_singles(); replaces options(hisim.pov_scale).
    pov_scale = 1,
    # pov_guideline_year: HHS poverty guideline vintage that converts a poverty percentage to dollars (poverty_line()). The base file's
    # pe_aca_magi_fpl_pct uses the guideline of the year BEFORE its coverage year (2026 file: 2025 guidelines, the default; 2025 file:
    # 2024 guidelines). Checked against the file's implied poverty line in calibrate_baseline() (Addendum 1 to D80). 2025 = bit-identical.
    pov_guideline_year = 2025L,
    # prem_scale: level of the benchmark premium relative to the base file's 2026 benchmark (historical
    # vintage checks, e.g. CBO's 2024-vintage prices, about 0.89, t8b / t9 "config A"). Applied in ONE place:
    # person_benchmark(), to the benchmark premium (pe_slcsp_tu: state base premium, singles' own benchmark
    # and families' base premium). Employer and worker contributions, plan designs and claims are NOT scaled
    # here (scale spend_scale beside it if premiums and claims should move together). Replaces the masked
    # readRDS() of analysis/t9_prelude.R. 1 = no-op, bit-identical.
    prem_scale = 1,
    # base_align_mkt_u65 (vintage tests, 2026-12-07; default NA = OFF, bit-identical): if set (millions), calibrate_baseline()
    # adds one constant to every marketplace shifter (singles' MKT cell deltas, families' MKT member deltas) so the base-year
    # under-65 marketplace level (modeled + held constant, as run_projection.R's level_MKT) equals this target, e.g. CBO's
    # June 2024 baseline. CHANGES EMPIRICAL MEANING when on: the base no longer reproduces observed 2026 enrollment.
    base_align_mkt_u65 = NA_real_,
    # ptc_bar_71301_from (2026-12-08; default NA = OFF, bit-identical): P.L. 119-21 sec. 71301 credit bar for lawfully present
    # noncitizens other than LPRs (imputed by OHSS cell shares, R/27_pl119_ptc_bar.R), applied in model years >= this year:
    # run_projection.R years >= it, and calibrate_baseline() when it is <= 2026. The statute's first year is 2027.
    ptc_bar_71301_from = NA_integer_,
    # Projection switches (R/13_projection.R proj_inputs(); defaults = the old environment defaults).
    #   proj_parts: which drivers move with the year: "pop" (reweighting), "price" (r_t, a_t), "income" (k_t).
    #   emp_reweight (session 15 t5): scale employed people 16-64 to CBO's household-survey employment growth.
    #   esi_share_g (session 15 t5): yearly relative decline of workers' share of the ESI premium, 0 = held at 2026.
    proj_parts = c("pop", "price", "income"),
    emp_reweight = FALSE,
    esi_share_g = 0,
    # Phase 4 T2b (R/18_esi_contrib.R; data check choice_model/output/p4_t2b_data_check.md). esi_contrib_mode:
    #   "flat" (default; the scalars esi_ee_contrib_single / _family above, bit-identical), "size_mean" (KFF EHBS 2025 Fig. 6.7
    #   means by firm-size class, no RNG) or "size_bins" (per-worker draws from the Fig. 6.13 / 6.14 bin shares, one common rank
    #   per pid for both tiers, seed esi_contrib_seed). Non-flat modes also attach per-offer employer-paid premium columns
    #   (esi_tot_*, esi_ee_*, esi_er_*) for T2a and feed the 9.96% affordability test. Every 2025 KFF dollar is scaled by
    #   esi_prem_growth_2026 (the flat values used the same 1.06). [EMPIRICAL MEANING when not "flat"]
    esi_contrib_mode = "flat",
    esi_prem_growth_2026 = 1.06,
    esi_contrib_seed = 20261129L,
    # Phase 4 T2a (R/18_esi_contrib.R cm_esi_pt_*, R/11_employer_offers.R; decisions choice_model/output/p4_t2a_decisions.md).
    # esi_passthrough: when an employer offer is DROPPED (no-offer states of the employer-offer module only), the employer-paid
    # premium er of a base-year policyholder becomes taxable wage w = er / (1 + esi_passthrough_fica) (fixed total compensation, CBO/JCT);
    # w raises magi_proj and fpl_proj, and w x (1 - mtr) raises disposable income, so the no-offer utility, the credit and WTP all see it.
    # Default FALSE = bit-identical. esi_passthrough_oasdi_cap: TRUE applies the OASDI taxable wage cap (LEDGER_OASDI_CAP_2026)
    # so wages above the cap bear only the 1.45% Medicare HI employer rate rather than 7.65%. Medicaid eligibility is not recomputed. [EMPIRICAL MEANING when TRUE]
    esi_passthrough = p4,
    esi_passthrough_fica = 0.0765,
    esi_passthrough_oasdi_cap = p4,
    # esi_passthrough_reporters: FALSE = sensitivity, w = 0 for ptc_reporter units (CMS-mapped projected income; the reporter flag overrides the
    # firewall). TRUE (default) = reporters get w like everyone else. Only read when esi_passthrough is TRUE.
    esi_passthrough_reporters = TRUE,
    # Directory with the CMS plan files used by cm_apply_real_plans() (relative paths resolve from the project root).
    plan_data_dir = "choice_model/data",

    # ---- MediKids Phase A switches (default OFF, bit-identical to s14) ----
    # ledger_age_19_25_ratio: NA_real_ (default OFF) or positive multiplier in (0, 2] scaling per-enrollee Medicaid
    #   cost of adult_other / aca_adult enrollees aged 19-25 (empirical MEPS hs_mean ratio 19-25 / 19-64 = 0.5437).
    # ledger_dual_cost_share: share in [0, 1] of full
    #   child/CHIP Medicaid cost for secondary-payer wraparound (e.g., 0.25 headline, [0.15, 0.35] bracket).
    # ledger_esi_budget_split: FALSE (default OFF) or TRUE to split ESI tax-exclusion offset into on-budget
    #   (income + HI Medicare) vs off-budget (OASDI capped at LEDGER_OASDI_CAP_2026).
    # ledger_chip_reading: "a" (default, 0% separate-CHIP federalized), "b" (100% upper bound), or "state"
    #   (state-weighted separate-CHIP share by GESTFIPS).
    # new_mcd_decay_fpl0 / new_mcd_decay_rate: only read when scenario_spec$new_mcd_rule == "anchored_decay".
    #   Anchors newly eligible Medicaid taste above fpl0 to the clean f_138_250 donor cell and decays by
    #   exp(-rate * max(0, fpl - fpl0) / 100). [EMPIRICAL MEANING when active]
    ledger_age_19_25_ratio = NA_real_,
    ledger_dual_cost_share = 0.25,
    ledger_state_fmap = FALSE,
    ledger_bhp_1332 = FALSE,
    base_file = "data/processed/base_file/asec2026_persons_v4.rds",
    esi_decline_passthrough = 0,
    ledger_esi_budget_split = p4,
    ledger_chip_reading = "a",
    new_mcd_decay_fpl0 = 200,
    new_mcd_decay_rate = 0.50,

    # ---- MediKids Phase B switches (default OFF, bit-identical to s14) ----
    # esi_ee1_tier: FALSE (default OFF, 2-tier single/family) or TRUE (3-tier MEPS-IC: single n=1,
    #   employee-plus-one n=2 at esi_ee1_contrib_ratio / esi_ee1_prem_ratio of family, family n>=3).
    # ecd_cal_mode: "off" (default OFF), "target" (calibrates single scalar dual hassle shifter g_dual
    #   on ECD1/ECD2 so base predicted dual-child mass equals ecd_target_dual_m million; 1.51M = CPS
    #   reported dual children), or "penalty" (fixed dollar utility penalty -abs(ecd_penalty) per D child).
    # [EMPIRICAL MEANING when active]
    # Wave 4 (2026-12-02): ratios verified against AHRQ MEPS-IC 2025, private sector, United States, Series I tables
    #   (meps.ahrq.gov/data_stats/summ_tables/insr/national/series_1/2025/ic25_ia_g.pdf): employee-plus-one / family
    #   employee contribution 4,776 / 7,314 = 0.653 (Tables I.E.2 / I.D.2); total premium 17,901 / 26,281 = 0.681 (I.E.1 / I.D.1).
    #   Wave 3 used 0.70 for both (an unverified assumption). Inputs: choice_model/data/meps_ic_ee1_ratios.csv. Used only when esi_ee1_tier = TRUE.
    esi_ee1_tier = FALSE,
    esi_ee1_contrib_ratio = 0.653,
    esi_ee1_prem_ratio = 0.681,
    ecd_cal_mode = "off",
    ecd_target_dual_m = 1.51,
    ecd_penalty = 0,

    # ---- Wave 4: Medicare Buy-In at 55 (R/26_medicare_buyin.R; default OFF, nothing in the core model reads these) ----
    # mbi_on: master switch read only by R/26_medicare_buyin.R (FALSE = the module returns the reference state untouched).
    # mbi_min_age: youngest eligible age (lawfully present, modeled, through 64). mbi_design: "ffs_medigap" (FFS A+B+D plus a
    #   statutory Plan-G-style wrap: Part A deductible and Part B coinsurance covered, Part B deductible kept), "ffs_bare" (no wrap,
    #   no OOP cap on A/B), "ma_integrated" (A+B cost sharing capped at mbi_ma_moop; Part D separate). mbi_pool: "standalone_55_64"
    #   (premium = loaded average cost of buy-in enrollees, solved jointly with the ACA pool) or "pooled_65p" (premium fixed at the
    #   loaded average cost of ALL eligible 55-64 persons; selection losses are a federal Medicare cost). mbi_ptc_elig: premium tax
    #   credits may be applied to the buy-in premium. mbi_ptc_peg: "aca_silver" (default, Wave 4 behavior; credit pegged to the
    #   age-rated ACA silver benchmark) or "mbi_premium" (credit pegged to the community-rated buy-in premium P_mbi; in mixed family
    #   nongroup variants, benchmark is ACA silver for marketplace-staying eligible members plus P_mbi * nBe for buy-in-eligible members).
    #   mbi_cobra_retiree: reprice 55-64 ESI policyholders who are unemployed (PEMLR 3-4,
    #   COBRA proxy, mbi_cobra_mult x full premium) or retired (PEMLR 5, mbi_retiree_share x full premium), full premium = KFF EHBS 2025
    #   x esi_prem_growth_2026, both after tax; applied to reference and scenario alike, shifters NOT recalibrated.
    # Prices: commercial-to-Medicare payment ratios, CBO WP 2020-08 (56811) pp. 2219-2340 of the text extract: hospitals 203% (2020)
    #   to 245% (2030), physicians 125% to 161%, linear to 2026 = 2.282 and 1.466; Rx: single-payer prices 10% below Medicare and 20%
    #   below private in 2030, private / Medicare = 0.90 / 0.80 = 1.125. Admin loads: FFS 0.03, MA 0.09 (WP 2020-08: Medicare FFS
    #   about 2%, all Medicare about 8%). Wrap load 0.15. Cost sharing: CMS 2026 fact sheets (Part A deductible $1,736; Part B
    #   deductible $283; Part D deductible $615, 25% coinsurance, $2,100 OOP threshold); MA MOOP $5,421 = KFF 2026 enrollment-weighted
    #   average in-network limit. mbi_delta: $/yr taste shifter per buy-in enrollee on top of the Marketplace member shifter.
    #   mbi_lambda: scale of the family composite (R/21_kids_family_alt.R pattern), not identified; index scale, lambda / mu_MKT = 0.2 at 0.1; bracket {0.1, 0.5} (mu_MKT = 0.5).
    # [EMPIRICAL MEANING when mbi_on = TRUE]
    mbi_on = FALSE,
    mbi_min_age = 55L,
    mbi_design = "ffs_medigap",
    mbi_pool = "standalone_55_64",
    mbi_ptc_elig = TRUE,
    mbi_ptc_peg = "aca_silver",
    mbi_cobra_retiree = FALSE,
    mbi_cobra_mult = 1.02,
    mbi_retiree_share = 0.50,
    mbi_price_ratio = c(hosp = 2.282, prof = 1.466, rx = 1.125),
    mbi_source_prices = TRUE,
    mbi_admin = c(ffs = 0.03, ma = 0.09),
    mbi_wrap_load = 0.15,
    mbi_ma_moop = 5421,
    mbi_ma_util = 1.0,
    mbi_cost_share = c(a_ded = 1736, b_ded = 283, b_coins = 0.20, d_ded = 615, d_coins = 0.25, d_cap = 2100),
    mbi_delta = 0,
    mbi_lambda = 0.1,
    # mbi_cost_65p (Step 6 Wave 0; default NA): annual Medicare cost per beneficiary 65+ that mbi_pool = "merged_65p" pools with.
    #   No filed source supplies it (medicare_buyin_v02_score_decisions.md), so a merged run must name one; validation stops if unset.
    #   R/26_medicare_buyin.R (G3) charges it as the buy-in premium under "merged_65p"; units: medicare_buyin_v02_score_decisions.md addendum of 2026-12-12.
    mbi_cost_65p = NA_real_,

    # ---- Step 6 policy modules (docs/research/designs/step6_policy_modules_design.md), Wave 0: fields only, default OFF ----
    # Every default leaves the model unchanged; the modules that read these are built in Waves 1-2.
    # pl119_71303_cost / pl119_71304_friction (Wave 2): P.L. 119-21 sec. 71303 verification hassle on passive reenrollment and
    #   sec. 71304 loss of the income-based SEP below 150% FPL, as annual-dollar utility costs. 0 = provision not modeled. The size
    #   is fixed by the pl119 prereg before any MKT run; if it is taken from CBO's own effect those arms are reported, not graded.
    pl119_71303_cost = 0,
    pl119_71304_friction = 0,
    # pl119_71302_repeal_from (Wave 2; default NA = OFF, bit-identical): REPEAL of P.L. 119-21 sec. 71302 in the projection. proj_inputs()
    #   (R/13_projection.R) applies p3_pl119_71302() (R/29) to the year-t person file in years >= this year, after the FPL indexing. The base
    #   already has sec. 71302 in force (the reference), so only a reversal run sets it; calibration never sees it.
    pl119_71302_repeal_from = NA_integer_,
    # po_employer_access (Wave 1, G4): which synthetic firms may buy the public plan for their workers ("none" | "small_group" |
    #   "all_firms"); "none" = nongroup-only plan, the v0.1.10 behavior. po_inertia_y1 (G4, R/15_transition.R): share of the
    #   steady-state public-plan take-up reached in program year 1, rising linearly to 1 by year 3; 1 = no ramp.
    po_employer_access = "none",
    po_inertia_y1 = 1
  )
  # Overrides: validated against the field names above, then applied.
  unknown <- setdiff(names(ov), names(prm))
  if (length(unknown)) stop("cm_params(): unknown parameter name(s): ", paste(unknown, collapse = ", "),
                            ". Known names: ", paste(names(prm), collapse = ", "), ".", call. = FALSE)
  for (n in names(ov)) prm[n] <- list(ov[[n]])
  if ("mbi_price_ratio" %in% names(ov) && !"mbi_source_prices" %in% names(ov)) prm$mbi_source_prices <- FALSE
  rp_parts <- if (isTRUE(prm$real_plans)) c("prices", "designs") else if (is.character(prm$real_plans)) prm$real_plans else NULL
  if (is.character(prm$real_plans) && !all(prm$real_plans %in% c("prices", "designs")))
    stop("cm_params(): real_plans must be TRUE, FALSE, \"prices\" or \"designs\".", call. = FALSE)
  prm$real_plans <- length(rp_parts) > 0
  stopifnot(is.numeric(prm$base_align_mkt_u65), length(prm$base_align_mkt_u65) == 1, is.na(prm$base_align_mkt_u65) || prm$base_align_mkt_u65 > 0)
  stopifnot(length(prm$pl119_71302_repeal_from) == 1, is.na(prm$pl119_71302_repeal_from) ||
            (is.numeric(prm$pl119_71302_repeal_from) && prm$pl119_71302_repeal_from == round(prm$pl119_71302_repeal_from) && prm$pl119_71302_repeal_from >= 2026 && prm$pl119_71302_repeal_from <= 2036))
  stopifnot(length(prm$ptc_bar_71301_from) == 1, is.na(prm$ptc_bar_71301_from) ||
            (is.numeric(prm$ptc_bar_71301_from) && prm$ptc_bar_71301_from == round(prm$ptc_bar_71301_from) && prm$ptc_bar_71301_from >= 2026 && prm$ptc_bar_71301_from <= 2036))
  stopifnot(is.numeric(prm$prem_scale), length(prm$prem_scale) == 1, is.finite(prm$prem_scale), prm$prem_scale > 0,
            is.numeric(prm$pov_scale), length(prm$pov_scale) == 1, is.finite(prm$pov_scale), prm$pov_scale > 0,
            is.numeric(prm$pov_guideline_year), length(prm$pov_guideline_year) == 1, prm$pov_guideline_year %in% c(2024, 2025),
            all(prm$proj_parts %in% c("pop", "price", "income")), is.logical(prm$emp_reweight), is.numeric(prm$esi_share_g),
            is.character(prm$esi_contrib_mode), length(prm$esi_contrib_mode) == 1, prm$esi_contrib_mode %in% c("flat", "size_mean", "size_bins"),
            is.numeric(prm$esi_prem_growth_2026), length(prm$esi_prem_growth_2026) == 1, is.finite(prm$esi_prem_growth_2026), prm$esi_prem_growth_2026 > 0,
            is.numeric(prm$esi_contrib_seed), length(prm$esi_contrib_seed) == 1, is.finite(prm$esi_contrib_seed),
            is.logical(prm$esi_passthrough), length(prm$esi_passthrough) == 1, !is.na(prm$esi_passthrough),
            is.numeric(prm$esi_passthrough_fica), length(prm$esi_passthrough_fica) == 1, is.finite(prm$esi_passthrough_fica),
            prm$esi_passthrough_fica >= 0, prm$esi_passthrough_fica < 0.5,
            is.logical(prm$esi_passthrough_oasdi_cap), length(prm$esi_passthrough_oasdi_cap) == 1, !is.na(prm$esi_passthrough_oasdi_cap),
            is.logical(prm$esi_passthrough_reporters), length(prm$esi_passthrough_reporters) == 1, !is.na(prm$esi_passthrough_reporters),
            is.character(prm$offer_mix), length(prm$offer_mix) == 1, prm$offer_mix %in% c("own_cell", "firm_avg", "size_state"),
            is.logical(prm$offer_two_way), length(prm$offer_two_way) == 1, !is.na(prm$offer_two_way),
            is.logical(prm$fam_ecd_shifter), length(prm$fam_ecd_shifter) == 1, !is.na(prm$fam_ecd_shifter),
            is.numeric(prm$fam_ecd_damp), length(prm$fam_ecd_damp) == 1, is.finite(prm$fam_ecd_damp), prm$fam_ecd_damp > 0, prm$fam_ecd_damp <= 1,
            is.character(prm$fam_ecd_cells), length(prm$fam_ecd_cells) == 1, prm$fam_ecd_cells %in% c("all", "band"),
            is.character(prm$fam_ecd_epo), length(prm$fam_ecd_epo) == 1, prm$fam_ecd_epo %in% c("none", "segment", "covariate"),
            is.character(prm$fam_ecd_dtype), length(prm$fam_ecd_dtype) == 1, prm$fam_ecd_dtype %in% c("esi", "mcd"),
            is.character(prm$fam_ecd_newton), length(prm$fam_ecd_newton) == 1, prm$fam_ecd_newton %in% c("as_reported", "consistent"),
            is.logical(prm$sg_par), length(prm$sg_par) == 1, !is.na(prm$sg_par),
            is.character(prm$sg_par_p), length(prm$sg_par_p) == 1, prm$sg_par_p %in% c("scenario", "base"),
            is.numeric(prm$sg_par_oop), length(prm$sg_par_oop) == 1, is.finite(prm$sg_par_oop), prm$sg_par_oop > 0,
            is.character(prm$sg_par_cells), length(prm$sg_par_cells) == 1, prm$sg_par_cells %in% c("cell", "cell_type"),
            is.numeric(prm$sg_mcd_oop_1925), length(prm$sg_mcd_oop_1925) == 1, is.na(prm$sg_mcd_oop_1925),   # superseded: the Medicaid cost-sharing share is scenario_spec$mcd_oop_1925, never a base parameter
            is.numeric(prm$offer_gain_scale), length(prm$offer_gain_scale) == 1, is.finite(prm$offer_gain_scale), prm$offer_gain_scale >= 0,
            is.character(prm$offer_gain_dw), length(prm$offer_gain_dw) == 1, prm$offer_gain_dw %in% c("holders", "own_nonholders", "all"),
            is.character(prm$tau_norm), length(prm$tau_norm) == 1, prm$tau_norm %in% c("S", "B", "sum0"),
            is.character(prm$fam_tau_scale), length(prm$fam_tau_scale) == 1, prm$fam_tau_scale %in% c("hiu", "member"),
            is.numeric(prm$ledger_age_19_25_ratio), length(prm$ledger_age_19_25_ratio) == 1,
            is.na(prm$ledger_age_19_25_ratio) || (is.finite(prm$ledger_age_19_25_ratio) && prm$ledger_age_19_25_ratio > 0 && prm$ledger_age_19_25_ratio <= 2),
            is.numeric(prm$ledger_dual_cost_share), length(prm$ledger_dual_cost_share) == 1, is.finite(prm$ledger_dual_cost_share),
            prm$ledger_dual_cost_share >= 0, prm$ledger_dual_cost_share <= 1,
            is.logical(prm$ledger_state_fmap), length(prm$ledger_state_fmap) == 1, !is.na(prm$ledger_state_fmap),
            is.logical(prm$ledger_bhp_1332), length(prm$ledger_bhp_1332) == 1, !is.na(prm$ledger_bhp_1332),
            is.character(prm$base_file), length(prm$base_file) == 1, !is.na(prm$base_file), nzchar(prm$base_file),
            is.numeric(prm$esi_decline_passthrough), length(prm$esi_decline_passthrough) == 1,
            is.finite(prm$esi_decline_passthrough), prm$esi_decline_passthrough >= 0, prm$esi_decline_passthrough <= 1,
            is.logical(prm$ledger_esi_budget_split), length(prm$ledger_esi_budget_split) == 1, !is.na(prm$ledger_esi_budget_split),
            is.character(prm$ledger_chip_reading), length(prm$ledger_chip_reading) == 1, prm$ledger_chip_reading %in% c("a", "b", "state"),
            is.numeric(prm$new_mcd_decay_fpl0), length(prm$new_mcd_decay_fpl0) == 1, is.finite(prm$new_mcd_decay_fpl0), prm$new_mcd_decay_fpl0 >= 0,
            is.numeric(prm$new_mcd_decay_rate), length(prm$new_mcd_decay_rate) == 1, is.finite(prm$new_mcd_decay_rate), prm$new_mcd_decay_rate >= 0,
            is.logical(prm$esi_ee1_tier), length(prm$esi_ee1_tier) == 1, !is.na(prm$esi_ee1_tier),
            is.numeric(prm$esi_ee1_contrib_ratio), length(prm$esi_ee1_contrib_ratio) == 1, is.finite(prm$esi_ee1_contrib_ratio),
            prm$esi_ee1_contrib_ratio > 0, prm$esi_ee1_contrib_ratio <= 1,
            is.numeric(prm$esi_ee1_prem_ratio), length(prm$esi_ee1_prem_ratio) == 1, is.finite(prm$esi_ee1_prem_ratio),
            prm$esi_ee1_prem_ratio > 0, prm$esi_ee1_prem_ratio <= 1,
            is.character(prm$ecd_cal_mode), length(prm$ecd_cal_mode) == 1, prm$ecd_cal_mode %in% c("off", "target", "penalty"),
            is.numeric(prm$ecd_target_dual_m), length(prm$ecd_target_dual_m) == 1, is.finite(prm$ecd_target_dual_m), prm$ecd_target_dual_m > 0,
            is.numeric(prm$ecd_penalty), length(prm$ecd_penalty) == 1, is.finite(prm$ecd_penalty), prm$ecd_penalty >= 0,
            is.logical(prm$mbi_on), length(prm$mbi_on) == 1, !is.na(prm$mbi_on),
            is.numeric(prm$mbi_min_age), length(prm$mbi_min_age) == 1, prm$mbi_min_age >= 19, prm$mbi_min_age <= 65,
            is.character(prm$mbi_design), length(prm$mbi_design) == 1, prm$mbi_design %in% c("ffs_medigap", "ffs_bare", "ma_integrated"),
            is.character(prm$mbi_pool), length(prm$mbi_pool) == 1, prm$mbi_pool %in% c("standalone_55_64", "pooled_65p", "merged_65p"),
            is.logical(prm$mbi_ptc_elig), length(prm$mbi_ptc_elig) == 1, !is.na(prm$mbi_ptc_elig),
            is.character(prm$mbi_ptc_peg), length(prm$mbi_ptc_peg) == 1, prm$mbi_ptc_peg %in% c("aca_silver", "mbi_premium"),
            is.logical(prm$mbi_cobra_retiree), length(prm$mbi_cobra_retiree) == 1, !is.na(prm$mbi_cobra_retiree),
            is.numeric(prm$mbi_cobra_mult), length(prm$mbi_cobra_mult) == 1, prm$mbi_cobra_mult > 0,
            is.numeric(prm$mbi_retiree_share), length(prm$mbi_retiree_share) == 1, prm$mbi_retiree_share >= 0, prm$mbi_retiree_share <= 1.5,
            is.numeric(prm$mbi_price_ratio), all(c("hosp", "prof", "rx") %in% names(prm$mbi_price_ratio)), all(prm$mbi_price_ratio > 0),
            is.logical(prm$mbi_source_prices), length(prm$mbi_source_prices) == 1, !is.na(prm$mbi_source_prices),
            is.numeric(prm$mbi_admin), all(c("ffs", "ma") %in% names(prm$mbi_admin)), all(prm$mbi_admin >= 0),
            is.numeric(prm$mbi_wrap_load), length(prm$mbi_wrap_load) == 1, prm$mbi_wrap_load >= 0,
            is.numeric(prm$mbi_ma_moop), length(prm$mbi_ma_moop) == 1, prm$mbi_ma_moop > 0,
            is.numeric(prm$mbi_ma_util), length(prm$mbi_ma_util) == 1, prm$mbi_ma_util > 0,
            is.numeric(prm$mbi_cost_share), all(c("a_ded", "b_ded", "b_coins", "d_ded", "d_coins", "d_cap") %in% names(prm$mbi_cost_share)), all(prm$mbi_cost_share >= 0),
            is.numeric(prm$mbi_delta), length(prm$mbi_delta) == 1, is.finite(prm$mbi_delta),
            is.numeric(prm$mbi_lambda), length(prm$mbi_lambda) == 1, prm$mbi_lambda > 0,
            is.numeric(prm$mbi_cost_65p), length(prm$mbi_cost_65p) == 1, is.na(prm$mbi_cost_65p) || prm$mbi_cost_65p > 0,
            is.numeric(prm$pl119_71303_cost), length(prm$pl119_71303_cost) == 1, is.finite(prm$pl119_71303_cost), prm$pl119_71303_cost >= 0,
            is.numeric(prm$pl119_71304_friction), length(prm$pl119_71304_friction) == 1, is.finite(prm$pl119_71304_friction), prm$pl119_71304_friction >= 0,
            is.character(prm$po_employer_access), length(prm$po_employer_access) == 1, prm$po_employer_access %in% c("none", "small_group", "all_firms"),
            is.numeric(prm$po_inertia_y1), length(prm$po_inertia_y1) == 1, is.finite(prm$po_inertia_y1), prm$po_inertia_y1 > 0, prm$po_inertia_y1 <= 1)
  # "merged_65p" (R/26, G3) prices the buy-in at mbi_cost_65p, which has no default (no filed source), so it must be set.
  if (identical(prm$mbi_pool, "merged_65p") && is.na(prm$mbi_cost_65p))
    stop("cm_params(): mbi_pool = \"merged_65p\" needs mbi_cost_65p (no default; no filed source).", call. = FALSE)
  stopifnot(prm$utility_form %in% c("2019", "2021"), prm$gen_scope %in% c("claims", "both"), prm$gen_form %in% c("price", "av", "csr"))
  if (prm$utility_form == "2021") {
    # Retain the common-beta constructor override for existing diagnostic configs.
    if ("beta" %in% names(ov)) {
      if (!"beta_single_2021" %in% names(ov)) prm$beta_single_2021 <- prm$beta
      if (!"beta_family_2021" %in% names(ov)) prm$beta_family_2021 <- prm$beta
    }
    prm$beta <- prm$beta_single_2021
    if (!"un_debt_theta" %in% names(ov)) prm$un_debt_theta <- prm$un_debt_theta_2021
  }
  for (b in list(prm$beta_single_2021, prm$beta_family_2021, prm$log_cons_floor)) {
    stopifnot(is.numeric(b), length(b) == 1L, is.finite(b), b > 0)
  }
  stopifnot(identical(names(prm$offer_kappa_size), c("lt25", "s25_99", "s100_999", "s1000p")),
            all(is.finite(prm$offer_kappa_size)), all(prm$offer_kappa_size >= 0),
            is.numeric(prm$offer_temp_mult), all(is.finite(prm$offer_temp_mult)), all(prm$offer_temp_mult >= 0))
  # offer_temp_mult: a scalar, or a per-size vector named exactly as offer_kappa_size. R multiplies vectors by position,
  # not by name (eo_kappa(), R/11_employer_offers.R), so the names must match in the same order.
  if (length(prm$offer_temp_mult) != 1L &&
      !identical(names(prm$offer_temp_mult), names(prm$offer_kappa_size)))
    stop("offer_temp_mult must be length 1 or a vector named ", paste(names(prm$offer_kappa_size), collapse = ", "),
         " in that order.", call. = FALSE)
  if (length(rp_parts)) prm <- cm_apply_real_plans(prm, parts = rp_parts)
  prm
}

# Real 2026 plan prices and designs (switch real_plans).
# Built by choice_model/data_build/exchange_puf_2026.R from CMS's PY2026
# Exchange PUFs (HealthCare.gov states) and the 2026 OEP plan design PUF.
#  - tier_ratio_state: per state (GESTFIPS), lowest bronze / benchmark and
#    lowest gold / benchmark (age 21, unweighted mean over rating areas);
#    silver = 1 (the benchmark). State-based-exchange states get the
#    HealthCare.gov average (0.719, 0.980), weighted by 2026 plan selections.
#    Replaces the national tier_prem_ratio (B 0.80, G 1.05) in the premium
#    functions (tier_ratio() in 10_premium_loop.R).
#  - Plan designs: CMS's enrollment-weighted 2026 average deductible
#    (medical + drug) by metal and CSR level; coinsurance and MOOP are
#    plan-count medians from the plan attributes PUF. Replaces tier_ded,
#    tier_c1, tier_moop. Copays are not representable and are ignored.
# The benchmark level itself (PolicyEngine's SLCSP by state, or rating area
# for one-person units) is unchanged. tier_prem_ratio keeps its national
# value, used only where no state is known.
# parts: "prices" (state tier ratios), "designs" (plan designs), or both.
cm_apply_real_plans <- function(prm, parts = c("prices", "designs"), dir = prm$plan_data_dir) {
  stopifnot(length(parts) >= 1, all(parts %in% c("prices", "designs")))
  if (!grepl("^(/|~)", dir)) dir <- file.path(normalizePath("."), dir)   # relative = from the project root
  if ("prices" %in% parts) {
    st <- data.table::fread(file.path(dir, "exchange_py2026_state_tiers.csv"))
    stopifnot(nrow(st) == 51, !anyNA(st$ratio_B), !anyNA(st$ratio_G))
    prm$tier_ratio_state <- st[, .(GESTFIPS = as.integer(GESTFIPS), B = ratio_B, S = 1, G = ratio_G)]
  }
  if ("designs" %in% parts) {
    des <- data.table::fread(file.path(dir, "exchange_py2026_designs.csv"))
    stopifnot(setequal(des$plan, c("B", "S", "G", "S73", "S87", "S94")))
    ord <- names(prm$tier_ded)
    des <- des[match(ord, plan)]
    prm$tier_ded <- stats::setNames(des$D, ord)
    prm$tier_c1 <- stats::setNames(des$c1, ord)
    prm$tier_moop <- stats::setNames(des$M, ord)
  }
  prm$real_plans <- TRUE
  prm$real_plan_parts <- parts
  prm
}

# Base file the fit and validation scripts read. Default v4 (CMS-calibrated
# marketplace, session 6). `file` is a path relative to the project root, e.g.
# "data/processed/base_file/asec2026_persons_v3.rds".
cm_base_file <- function(root = normalizePath("."), file = "data/processed/base_file/asec2026_persons_v4.rds") {
  file.path(root, file)
}

# HHS poverty guidelines by guideline year: base and per additional person, 48 states and DC (US), Alaska (AK, FIPS 2) and Hawaii
# (HI, FIPS 15). 2025 guidelines cover 2026 coverage (matches the poverty lines implied by PolicyEngine's pe_aca_magi_fpl_pct in the
# 2026 base file); 2024 guidelines cover 2025 coverage (the 2025 base file).
poverty_guidelines <- function() {
  data.frame(year = rep(c(2024L, 2025L), each = 3), area = rep(c("US", "AK", "HI"), 2),
             base = c(15060, 18810, 17310, 15650, 19550, 17990), per_person = c(5380, 6730, 6190, 5500, 6880, 6330),
             stringsAsFactors = FALSE)
}

# Poverty line in dollars by tax-unit size. year: guideline year (prm$pov_guideline_year; NULL = 2025). Projection years
# (R/13_projection.R, session 12) pass pov_scale = 1 / k_t (the guidelines' growth relative to income) through prm$pov_scale on top
# of the guideline year; the default 1 is bit-identical to before. (An options(hisim.pov_scale) side channel until NewPath Phase 1.)
poverty_line <- function(size, state_fips, pov_scale = 1, year = 2025L) {
  year <- if (is.null(year)) 2025L else as.integer(year)
  g <- poverty_guidelines(); g <- g[g$year == year, ]
  if (nrow(g) == 0L) stop("poverty_line(): no HHS guideline for year ", year, ".", call. = FALSE)
  b <- stats::setNames(g$base, g$area); pp <- stats::setNames(g$per_person, g$area)
  size <- pmax(as.integer(size), 1L)
  data.table::fcase(state_fips == 2L, b[["AK"]] + pp[["AK"]] * (size - 1L),
                    state_fips == 15L, b[["HI"]] + pp[["HI"]] * (size - 1L),
                    default = b[["US"]] + pp[["US"]] * (size - 1L)) * pov_scale
}
poverty_line_2025 <- function(size, state_fips, pov_scale = 1) poverty_line(size, state_fips, pov_scale, 2025L)

# Load-time check of the guideline vintage: the weighted median poverty line implied by the person file (magi over fpl / 100, size-1
# tax units outside AK and HI with fpl in (50, 600)) must be within `tol` of the table's size-1 line for prm$pov_guideline_year times
# prm$pov_scale. A mismatch means the file and the parameter disagree on the guideline vintage (the 2025 backcast once used the 2025
# guideline on a file built with the 2024 one). Returns the check values invisibly. Call on a BASE-year file.
cm_check_pov_guideline <- function(p, prm, tol = 0.005) {
  ok <- p$tax_unit_size == 1L & !(p$GESTFIPS %in% c(2L, 15L)) & is.finite(p$pe_aca_magi_fpl_pct) & p$pe_aca_magi_fpl_pct > 50 &
    p$pe_aca_magi_fpl_pct < 600 & is.finite(p$pe_aca_magi_2026) & p$wgt > 0
  ok[is.na(ok)] <- FALSE
  if (sum(ok) < 200L) return(invisible(NULL))
  implied <- matrixStats_wmedian(p$pe_aca_magi_2026[ok] / (p$pe_aca_magi_fpl_pct[ok] / 100), p$wgt[ok])
  year <- if (is.null(prm$pov_guideline_year)) 2025L else prm$pov_guideline_year
  expect <- poverty_line(1L, 6L, prm$pov_scale, year)
  out <- c(implied = implied, expected = expect, rel_gap = implied / expect - 1)
  if (abs(out[["rel_gap"]]) > tol)
    stop(sprintf("Poverty guideline vintage: the person file implies a size-1 poverty line of %.0f but pov_guideline_year = %d (x pov_scale %.4g) gives %.0f (gap %.2f%%). Set pov_guideline_year to the guideline the file's pe_aca_magi_fpl_pct uses.",
                 implied, as.integer(year), prm$pov_scale, expect, 100 * out[["rel_gap"]]), call. = FALSE)
  invisible(out)
}

# Applicable percentage schedules (percent of household income), by household
# income as a percent of the poverty line. Linear between knots.
# current_law_2026: original ACA schedule indexed for 2026 (IRS Rev. Proc.
#   2025-25); no credit above 400% FPL. The enhanced credits expired after 2025.
# enhanced: ARPA/IRA schedule in force 2021-2025, no upper income limit.
applicable_pct_schedules <- function() {
  list(
    current_law_2026 = list(
      # Below 133% FPL a flat 2.10%; from 133% the schedule starts at 3.14%.
      below_fpl = 133, below_pct = 2.10,
      fpl = c(133, 150, 200, 250, 300, 400),
      pct = c(3.14, 4.19, 6.60, 8.44, 9.96, 9.96),
      max_fpl = 400
    ),
    enhanced = list(
      fpl = c(0, 150, 200, 250, 300, 400),
      pct = c(0, 0, 2, 4, 6, 8.5),
      max_fpl = Inf
    )
  )
}

# Scenario grid arms (owner ruling 2026-12-08, docs/research/decisions/grid_decisions.md). Fixed in every year (no indexing).
# low: the 2014 statutory percentages (26 USC 36B(b)(3)(A)(i)), index reset to 1, 400% cap; high: ARPA/IRA, identical to
# applicable_pct_schedules()$enhanced; mid: the midpoint of low and high at each point (below 133% too), flat from 400% to a 600% cap.
grid_schedules <- function() {
  hi <- applicable_pct_schedules()$enhanced
  lo <- list(below_fpl = 133, below_pct = 2.0, fpl = c(133, 150, 200, 250, 300, 400), pct = c(3.0, 4.0, 6.3, 8.05, 9.5, 9.5), max_fpl = 400)
  hi_at <- stats::approx(hi$fpl, hi$pct, xout = lo$fpl, rule = 2)$y
  mid <- list(below_fpl = 133, below_pct = (lo$below_pct + 0) / 2, fpl = lo$fpl, pct = (lo$pct + hi_at) / 2, max_fpl = 600)
  list(low = lo, mid = mid, high = hi)
}

# CBO June 2024 (60437 Table 1) current-law index path for vintage tests (2026-12-08; used only when asked for).
# Table 1 prints the 2025 index (0.9102) and the 2034 schedule (9.11% cap, index 9.11 / 9.5); linear in between and
# extrapolated beyond. The schedule is the statutory 2014 one (26 USC 36B(b)(3)(A)(i)) times the index.
cbo2024_index <- function(yr) 0.9102 + (yr - 2025) * (9.11 / 9.5 - 0.9102) / 9
cbo2024_current_law <- function(yr = 2026L) {
  f <- cbo2024_index(yr); cl <- applicable_pct_schedules()$current_law_2026
  cl$below_pct <- 2.0 * f; cl$pct <- c(3.0, 4.0, 6.3, 8.05, 9.5, 9.5) * f
  cl
}

# cm_read_config(path): reads a config file (choice_model/config/*.R): an R expression returning
# list(preset = , overrides = ). Evaluated in its own environment (it must not touch the global one).
cm_read_config <- function(path) {
  if (!file.exists(path)) stop("cm config file not found: ", path, call. = FALSE)
  cfg <- eval(parse(file = path), envir = new.env(parent = baseenv()))
  if (!is.list(cfg) || !all(names(cfg) %in% c("preset", "overrides")) || !is.character(cfg$preset) || length(cfg$preset) != 1 ||
      !is.list(cfg$overrides)) stop("cm config ", path, " must return list(preset = <string>, overrides = <named list>).", call. = FALSE)
  cfg
}

# cm_params_from_config(path, ...): cm_params() with the config file's preset and overrides; further named
# overrides in ... are applied on top (they win; list-valued fields are replaced whole, not merged).
cm_params_from_config <- function(path, ...) {
  cfg <- cm_read_config(path); extra <- list(...)
  ov <- cfg$overrides
  for (n in names(extra)) ov[n] <- list(extra[[n]])
  do.call(cm_params, c(list(preset = cfg$preset), ov))
}

# =============================================================================
# LEGACY SHIM (the ONLY place in choice_model/R/ that reads the environment)
# cm_params_from_env(): maps the old HISIM_* environment variables to cm_params()
# overrides so the many pre-NewPath analysis and validation scripts (which call
# cm_params() after setting HISIM_* in the shell) keep running unchanged in meaning.
# Production code (the R/ modules, run_projection.R) never calls this; new work
# should call cm_params(preset, ...) with explicit overrides and a config record.
# A variable that is unset or empty gives no override (the preset default, or the HISIM_CONFIG file's value, stands).
# Differences from the old reads: HISIM_DEFAULTS "s11" or unset = preset "s14"; HISIM_FAM_MCDKEEP=1
# is an error (switch pruned); the projection variables HISIM_PROJ_PARTS, HISIM_EMP_REWEIGHT and
# HISIM_ESI_SHARE_G map to prm$proj_parts / emp_reweight / esi_share_g; HISIM_PLAN_DATA and
# HISIM_WEALTH_FILE map to prm$plan_data_dir / wealth_file.
# =============================================================================
cm_params_from_env <- function() {
  g <- function(v) { x <- Sys.getenv(v, ""); if (nzchar(x)) x else NULL }
  dflt <- g("HISIM_DEFAULTS")
  if (!is.null(dflt) && !dflt %in% c("s11", "s14", "p2")) stop("HISIM_DEFAULTS must be s11 (default) or p2.", call. = FALSE)
  # HISIM_CONFIG=<path to a choice_model/config/*.R file> is the BASE layer; every other HISIM_* variable is applied on top.
  cfgp <- g("HISIM_CONFIG")
  cfg <- if (is.null(cfgp)) list(preset = "s14", overrides = list()) else cm_read_config(cfgp)
  preset <- if (!is.null(dflt)) { if (identical(dflt, "p2")) "p2" else "s14" } else cfg$preset
  ov <- cfg$overrides
  num <- function(field, v) { x <- g(v); if (!is.null(x)) ov[[field]] <<- as.numeric(x) }
  flg <- function(field, v) { x <- g(v); if (!is.null(x)) ov[[field]] <<- x == "1" }
  chr <- function(field, v) { x <- g(v); if (!is.null(x)) ov[[field]] <<- x }
  lst <- function(field, v, as_num = FALSE) { x <- g(v); if (!is.null(x)) { z <- strsplit(x, ",")[[1]]; ov[[field]] <<- if (as_num) as.numeric(z) else z } }
  chr("utility_form", "HISIM_UTILITY_FORM"); num("un_debt_full_fpl", "HISIM_DEBT_FULL_FPL"); flg("un_wealth", "HISIM_UN_WEALTH")
  num("un_w_theta_cut", "HISIM_THETA_W_CUT"); num("un_w_theta_low", "HISIM_THETA_W_LOW"); num("spend_scale", "HISIM_SPEND_SCALE")
  flg("silver_load", "HISIM_SILVER_LOAD"); flg("mcd_credit_bar", "HISIM_MCD_BAR"); flg("off_dominance", "HISIM_OFF_DOMINANCE"); flg("fam_obs_tie2", "HISIM_FAM_OBS_TIE2"); flg("fam_pub_dominance", "HISIM_FAM_PUB_DOMINANCE")
  rp <- g("HISIM_REAL_PLANS")
  if (!is.null(rp)) ov$real_plans <- if (rp == "1") TRUE else if (rp %in% c("prices", "designs")) rp else FALSE
  flg("generosity", "HISIM_GENEROSITY"); num("gen_eps", "HISIM_GEN_EPS"); num("gen_av_ref", "HISIM_GEN_AVREF")
  chr("gen_scope", "HISIM_GEN_SCOPE"); chr("gen_form", "HISIM_GEN_FORM"); num("gen_eta", "HISIM_GEN_ETA")
  lst("gen_csr_idf", "HISIM_GEN_CSR_IDF", TRUE); chr("family_glitch", "HISIM_FAMILY_GLITCH")
  flg("fam_segment", "HISIM_FAM_SEGMENT"); num("fam_segment_damp", "HISIM_FAM_SEGMENT_DAMP"); lst("fam_segment_types", "HISIM_FAM_SEGMENT_TYPES")
  flg("fam_ecd_shifter", "HISIM_FAM_ECD_SHIFTER"); num("fam_ecd_damp", "HISIM_FAM_ECD_DAMP"); chr("fam_ecd_cells", "HISIM_FAM_ECD_CELLS"); chr("fam_ecd_epo", "HISIM_FAM_ECD_EPO"); chr("fam_ecd_dtype", "HISIM_FAM_ECD_DTYPE"); chr("fam_ecd_newton", "HISIM_FAM_ECD_NEWTON"); flg("sg_par", "HISIM_SG_PAR"); chr("sg_par_p", "HISIM_SG_PAR_P"); num("sg_par_oop", "HISIM_SG_PAR_OOP"); chr("sg_par_cells", "HISIM_SG_PAR_CELLS"); num("sg_mcd_oop_1925", "HISIM_SG_MCD_OOP_1925")   # Phase 5 Stage 2 sg_par: unset = FALSE, "scenario". Phase 4 T3d; unset = FALSE, 0.5, "all", "none", "esi"
  if (identical(g("HISIM_FAM_MCDKEEP"), "1")) stop("HISIM_FAM_MCDKEEP was pruned (it never converged, t8c); unset it.", call. = FALSE)
  flg("transition", "HISIM_TRANSITION"); num("trans_lambda_cov", "HISIM_TRANS_LAMBDA_COV"); num("trans_lambda_prem", "HISIM_TRANS_LAMBDA_PREM")
  lst("proj_parts", "HISIM_PROJ_PARTS"); flg("emp_reweight", "HISIM_EMP_REWEIGHT"); num("esi_share_g", "HISIM_ESI_SHARE_G")
  chr("esi_contrib_mode", "HISIM_ESI_CONTRIB_MODE")   # Phase 4 T2b; unset = "flat"
  flg("esi_passthrough", "HISIM_ESI_PASSTHROUGH")      # Phase 4 T2a; unset = FALSE
  flg("esi_passthrough_reporters", "HISIM_ESI_PASSTHROUGH_REPORTERS")   # T2a sensitivity; unset = TRUE
  chr("offer_mix", "HISIM_OFFER_MIX")                  # Phase 4 T2c; unset = "own_cell"
  flg("offer_two_way", "HISIM_OFFER_TWO_WAY"); num("offer_gain_scale", "HISIM_OFFER_GAIN_SCALE"); chr("offer_gain_dw", "HISIM_OFFER_GAIN_DW")   # Phase 4 T2d; unset = FALSE, 1

  chr("plan_data_dir", "HISIM_PLAN_DATA"); chr("wealth_file", "HISIM_WEALTH_FILE")
  do.call(cm_params, c(list(preset = preset), ov))
}

# Legacy counterpart of cm_base_file(): honours HISIM_BASE_FILE (path relative to the project root).
cm_base_file_from_env <- function(root = normalizePath("."), prm = NULL) {
  f <- Sys.getenv("HISIM_BASE_FILE", "")
  if (nzchar(f)) cm_base_file(root, f) else if (is.null(prm)) cm_base_file(root) else cm_base_file(root, prm$base_file)
}
