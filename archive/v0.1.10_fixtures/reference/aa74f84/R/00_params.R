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

cm_params <- function() {
  # ---- Default configuration (session 14, 2026-11-26: Medicaid + off-exchange fixes, PROGRESS_PLAN.md D19) ----
  # Default ("s11"): real 2026 plan prices and designs, silver-only CSR
  # loading, beta 1.05e-3, theta 0.030, offer kappa 2.45e-4 (permanent) and
  # 9.75e-5 (temporary), the M4 Medicaid-credit bar and the O4 off-exchange
  # dominance both ON, base file v4, spend_scale 1/1.1253.
  # HISIM_DEFAULTS=p2 restores the session 6-10 default exactly (P2: beta
  # 6.5e-4, theta 0.08, kappa 1.879e-4, representative plans, one premium
  # factor for every tier, no M4/O4 fixes); verified bit-identical to commit
  # 1c6c78a (choice_model/tests/check_defaults_identity.R). The single
  # switches still work on top of either preset: HISIM_REAL_PLANS=0|1|prices|designs,
  # HISIM_SILVER_LOAD=0|1, HISIM_MCD_BAR=0|1, HISIM_OFF_DOMINANCE=0|1.
  p2 <- Sys.getenv("HISIM_DEFAULTS") == "p2"
  if (!Sys.getenv("HISIM_DEFAULTS") %in% c("", "s11", "p2")) stop("HISIM_DEFAULTS must be s11 (default) or p2.", call. = FALSE)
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
    # The environment variable HISIM_UTILITY_FORM overrides the default, so
    # the fit and validation scripts can run either form unchanged.
    utility_form = Sys.getenv("HISIM_UTILITY_FORM", "2019"),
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
    beta_2021 = 27,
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
    beta = if (p2) 6.5e-4 else 1.05e-3,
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
    un_debt_theta = if (p2) 0.08 else 0.030,
    # Income at which all unpaid spending counts as debt (c(fpl) = 1). Default
    # 400. HISIM_DEBT_FULL_FPL overrides it for sensitivity runs (session 9
    # selection test: 100 = full debt cost from 100% FPL; 1 = flat).
    un_debt_full_fpl = as.numeric(Sys.getenv("HISIM_DEBT_FULL_FPL", "400")),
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
    un_wealth = Sys.getenv("HISIM_UN_WEALTH") == "1",
    un_w_kappa = c(k0 = 0.05423309, k1 = 0.003104624),
    un_w_cap = c(c0 = 0, c1 = 1.042153, c2 = 1),
    un_w_theta_cut = as.numeric(Sys.getenv("HISIM_THETA_W_CUT", "10000")),
    un_w_theta_low = as.numeric(Sys.getenv("HISIM_THETA_W_LOW", "1")),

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
    # Session 15 (t6): HISIM_SPEND_SCALE overrides it for the generosity tests
    # (unset = 1 / 1.1253, bit-identical; the DEFAULT is not changed).
    spend_scale = as.numeric(Sys.getenv("HISIM_SPEND_SCALE", 1 / 1.1253)),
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
    offer_kappa = if (p2) 1.879e-4 else 2.45e-4,
    # Temporary-policy kappa (D12): fitted to CBO S.3385's -2.1M employer
    # change (temporary extension through 2028; firms anticipate expiry and
    # have switching costs). A reading of CBO, not a model result. Used by
    # validate.R and premium_gap.R with HISIM_OFFERS=temp. P2 value 7e-5.
    # Session 12 (D18): 1.07e-4 after the eo_scenario() fix (employer -2.10M,
    # insured +4.02M, benchmark -4.58%).
    # Session 14 (D19): refit to 9.75e-5 on the M4/O4 fixes: employer -2.10M,
    # insured +4.04M, benchmark -5.57%.
    offer_kappa_temp = if (p2) 7e-5 else 9.75e-5,
    # Coworker cells need this many holders and workers, else they pool.
    offer_min_cell_n = 30L,
    # Silver-only CSR loading in the premium loop (D11, built session 9):
    # FALSE = one factor for every tier; TRUE = index rate from standard
    # claims, CSR cost loaded on silver (R/10_premium_loop.R). Default TRUE
    # since session 11 (D13, D17); HISIM_SILVER_LOAD=0 turns it off.
    silver_load = Sys.getenv("HISIM_SILVER_LOAD", if (p2) "0" else "1") == "1",
    # Real 2026 plan prices and designs (session 10, step 3 of PROGRESS_PLAN.md
    # section 7): FALSE = the representative tier ratios and designs above;
    # TRUE (default since session 11, D13, D17) = state tier price ratios (lowest bronze and lowest gold
    # over the second-lowest silver, age 21, CMS PY2026 Exchange PUF) and
    # national designs by metal and CSR level from CMS 2026 data
    # (choice_model/data_build/exchange_puf_2026.R; see cm_apply_real_plans()).
    # The benchmark level stays PolicyEngine's. HISIM_REAL_PLANS=0 turns it off;
    # HISIM_REAL_PLANS=prices or =designs applies one part only (decomposition).
    real_plans = Sys.getenv("HISIM_REAL_PLANS", if (p2) "0" else "1") %in% c("1", "prices", "designs"),
    # ---- Session 14: two fixes to held-out CBO misses (task 1; D19) ----
    # mcd_credit_bar (M4): singles' PTC eligibility excludes everyone flagged
    # Medicaid/CHIP-eligible (medicaid_chip_elig_hisim), as families already do
    # (family members with pub = TRUE are never on a marketplace plan). Without
    # it, single Medicaid reporters who are ineligible on PolicyEngine's rules
    # are also credit-eligible and can leave Medicaid for a credit, which is the
    # model's Medicaid/CHIP miss (session 13, analysis/medicaid_outside_diagnosis.R).
    # ON by default since session 14; HISIM_MCD_BAR=0 turns it off (also off
    # under HISIM_DEFAULTS=p2).
    mcd_credit_bar = Sys.getenv("HISIM_MCD_BAR", if (p2) "0" else "1") == "1",
    # off_dominance (O4): outside-marketplace alternatives are unavailable to a
    # unit whose plan members can all buy on the exchange and who has a positive
    # credit (CBO's logic: the same plan, with the credit only on the exchange).
    # Applied in the base year (observed off-marketplace holders with a credit
    # are relabeled marketplace in build_singles / handled by fm_observed_alt for
    # families) and in scenarios, with shifters recalibrated.
    # ON by default since session 14; HISIM_OFF_DOMINANCE=0 turns it off (also
    # off under HISIM_DEFAULTS=p2).
    off_dominance = Sys.getenv("HISIM_OFF_DOMINANCE", if (p2) "0" else "1") == "1",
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
    generosity = Sys.getenv("HISIM_GENEROSITY", "0") == "1",
    gen_eps = as.numeric(Sys.getenv("HISIM_GEN_EPS", "0.2")),
    gen_av_ref = as.numeric(Sys.getenv("HISIM_GEN_AVREF", NA)),
    gen_scope = Sys.getenv("HISIM_GEN_SCOPE", "claims"),
    # gen_form: "price" (default; the formula above) or "av" (m = (AV_k / AV_ref)^gen_eta,
    # milder at high AV; gen_eta 0.3, set to roughly match the federal risk-adjustment
    # induced-utilization factors, see the session 15 t6 report). HISIM_GEN_FORM, HISIM_GEN_ETA.
    gen_form = Sys.getenv("HISIM_GEN_FORM", "price"),
    gen_eta = as.numeric(Sys.getenv("HISIM_GEN_ETA", "0.3")),
    # Session 15 (t8d): gen_form "csr" = HHS risk-adjustment induced demand factors (CMS, HHS-Operated
    # Risk Adjustment Technical Paper, Oct 2021, App. A, Tables A.1 and A.2): metal IDF (bronze 1.00,
    # silver 1.03, gold 1.08) times CSR IDF (73%: 1.00, 87%: 1.12, 94%: 1.12). gen_csr_idf = the CSR
    # IDFs for S73, S87, S94 (HISIM_GEN_CSR_IDF, comma list; "1,1,1" = no induced demand from CSR,
    # the CMS 2017 EDGE finding). m_k = IDF_k / IDF(AV_ref), IDF(.) interpolated on plan AV on our
    # population. See cm_generosity_m().
    gen_csr_idf = as.numeric(strsplit(Sys.getenv("HISIM_GEN_CSR_IDF", "1,1.12,1.12"), ",")[[1]]),
    # ---- Session 15 (t3): family glitch switch, default OFF (current law, the 2023 fix) ----
    # HISIM_FAMILY_GLITCH=1: pre-2023 rule, family members barred from the credit
    # when the worker's SELF-ONLY contribution is affordable; reporters of
    # subsidized coverage stay eligible. =2: same, and the bar binds reporters too.
    # See R/07_family_data.R fm_ptc_eligibility().
    family_glitch = Sys.getenv("HISIM_FAMILY_GLITCH", "0"),
    # ---- Session 15 (t8c): segment-specific family calibration, default OFF ----
    # HISIM_FAM_SEGMENT=1: adds ESI and MCD member-shifter intercepts for the "glitch-exposed"
    # segment of families (HIUs with a member whose credit eligibility differs between the
    # 2023 rule and the pre-2023 glitch rule) on top of the usual cells, calibrated so predicted
    # ESI and MCD person counts in the segment equal observed counts. Damped fixed point with a
    # convergence guard (R/09_family_calibrate.R). fam_segment_damp: step damping;
    # fam_segment_types: types that get an intercept (HISIM_FAM_SEGMENT_TYPES, "ESI,MCD").
    fam_segment = Sys.getenv("HISIM_FAM_SEGMENT", "0") == "1",
    fam_segment_damp = as.numeric(Sys.getenv("HISIM_FAM_SEGMENT_DAMP", "0.5")),
    fam_segment_types = strsplit(Sys.getenv("HISIM_FAM_SEGMENT_TYPES", "ESI,MCD"), ",")[[1]],
    # HISIM_FAM_MCDKEEP=1: children flagged Medicaid/CHIP-eligible (pub) who are observed on
    # employer coverage are counted as observed Medicaid (obs_type MCD) in the family calibration,
    # so a family leaving the employer plan does not move them from ESI to MCD (t7c finding).
    fam_mcd_keep = Sys.getenv("HISIM_FAM_MCDKEEP", "0") == "1",
    # Transition layer for temporary and newly enacted policies (session 15, task t4;
    # R/15_transition.R, README "Transition layer"). OFF by default: with the switch off
    # transition_apply() returns the static (steady-state) path untouched and nothing
    # else in the model reads these fields. trans_lambda_cov: share of the gap between
    # the realized and the steady-state insured effect closed each year (coverage
    # inertia, also the decay speed after expiry); trans_lambda_prem: same for the
    # benchmark premium effect (premiums set a year ahead, persistence after expiry).
    transition = Sys.getenv("HISIM_TRANSITION", "0") == "1",
    trans_lambda_cov = as.numeric(Sys.getenv("HISIM_TRANS_LAMBDA_COV", "0.70")),
    trans_lambda_prem = as.numeric(Sys.getenv("HISIM_TRANS_LAMBDA_PREM", "0.70")),
    calib_tol = 1e-7,
    calib_maxit = 5000L
  )
  stopifnot(prm$utility_form %in% c("2019", "2021"), prm$gen_scope %in% c("claims", "both"), prm$gen_form %in% c("price", "av", "csr"))
  # Under the 2021 form, beta and theta take their 2021 values (the code
  # everywhere reads prm$beta and prm$un_debt_theta; scripts that set those
  # directly override either form).
  if (prm$utility_form == "2021") {
    prm$beta <- prm$beta_2021
    prm$un_debt_theta <- prm$un_debt_theta_2021
  }
  if (isTRUE(prm$real_plans)) {
    rp <- Sys.getenv("HISIM_REAL_PLANS", "1")
    prm <- cm_apply_real_plans(prm, parts = if (rp == "1") c("prices", "designs") else rp)
  }
  prm
}

# Real 2026 plan prices and designs (switch real_plans, HISIM_REAL_PLANS=1).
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
cm_apply_real_plans <- function(prm, parts = c("prices", "designs"),
                                dir = Sys.getenv("HISIM_PLAN_DATA", file.path(normalizePath("."), "choice_model/data"))) {
  stopifnot(length(parts) >= 1, all(parts %in% c("prices", "designs")))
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
# marketplace, session 6). Override with the environment variable
# HISIM_BASE_FILE (path relative to the project root), e.g.
# HISIM_BASE_FILE=data/processed/base_file/asec2026_persons_v3.rds
cm_base_file <- function(root = normalizePath(".")) {
  f <- Sys.getenv("HISIM_BASE_FILE", "data/processed/base_file/asec2026_persons_v4.rds")
  file.path(root, f)
}

# HHS poverty guidelines used for 2026 coverage (2025 guidelines), by tax-unit
# size. Matches the poverty lines implied by PolicyEngine's pe_aca_magi_fpl_pct.
# Projection years (R/13_projection.R, session 12) set options(hisim.pov_scale)
# to the guidelines' growth relative to income; unset, the factor is 1 and the
# result is bit-identical to before.
poverty_line_2025 <- function(size, state_fips) {
  size <- pmax(as.integer(size), 1L)
  data.table::fcase(state_fips == 2L, 19550 + 6880 * (size - 1L),
                    state_fips == 15L, 17990 + 6330 * (size - 1L),
                    default = 15650 + 5500 * (size - 1L)) * getOption("hisim.pov_scale", 1)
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
