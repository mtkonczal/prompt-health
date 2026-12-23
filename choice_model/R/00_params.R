# =============================================================================
# 00_params.R
# Model parameters and configuration constructor for PROMPT (v0.2+).
#
# All behavioral parameters in the locked PROMPT calibration
# (choice_model/config/v02_literature.R) come from published academic
# elasticities or preregistered non-CBO rules (zero parameters fit to CBO
# policy scores). All dollars are 2026 dollars, annual.
# =============================================================================

# cm_params(preset = "v02", ...): the single explicit constructor of the model
# configuration.
#   preset "v02" (default): 2021 expected log-utility specification with
#     per-member family tier constants (fam_tau_scale = "member"), real CMS
#     PY2026 plans, silver-only CSR loading, and the D87 family-Medicaid fixes.
#   ...: named overrides of any field below. An unknown name is an ERROR (a typo
#     must not silently leave a default in place). real_plans takes TRUE, FALSE,
#     "prices" or "designs" (one part only).
cm_params <- function(preset = c("v02"), ...) {
  preset <- match.arg(preset)
  ov <- list(...)
  if (length(ov) && (is.null(names(ov)) || any(!nzchar(names(ov)))))
    stop("cm_params(): every override must be named.", call. = FALSE)
  if (anyDuplicated(names(ov))) stop("cm_params(): duplicated override names: ", paste(names(ov)[duplicated(names(ov))], collapse = ", "), call. = FALSE)
  prm <- list(
    year = 2026L,

    # ---- Utility form ----
    # "2021" (default): expected log utility over health states:
    #   V = sum_s p(s) ln(max(Y - C - OOP(s) - theta * debt(s), floor)) + shifter
    #   where Y is HIU disposable income (pe_disposable_income_hiu) and
    #   un_wealth = TRUE caps uninsured OOP using SCF wealth.
    # "2019": legacy linear CARA form retained only for unit-test compatibility.
    utility_form = "2021",
    # Consumption floor in each health state (annual dollars per HIU).
    log_cons_floor = 1000,
    # Logit scale on 2021 log utility (locked v0.2.1 literature fit: CommCare + Tebaldi).
    beta_single_2021 = 58.500831016448,
    beta_family_2021 = 58.500831016448,
    # v0.2.5 age-specific scale (docs/prereg_v025_age_beta.md; cm_beta_age() in R/04_utility.R). NULL knots = scalar
    # beta_single_2021 / beta_family_2021 (every earlier config). Values are absolute scales at the knots (ages);
    # beta_age_form "linear" (continuous, flat outside the knots) or "step" (constant within Tebaldi's seven bins);
    # beta_family_rule "adult_mean" (members 19+) or "oldest_adult".
    beta_age_knots = NULL,
    beta_age_values = NULL,
    beta_age_form = "linear",
    beta_family_rule = "adult_mean",
    # v0.3 income-varying logit scale (docs/prereg_v03.md): multiplies beta(age) by
    #   (clamp(fpl_proj_base, beta_fpl_lo, beta_fpl_hi) / beta_fpl_ref)^beta_fpl_eta.
    # Default beta_fpl_eta = 0 is inert (bit-identical to v0.2.5).
    beta_fpl_eta = 0,
    beta_fpl_ref = 214.2,
    beta_fpl_lo = 138,
    beta_fpl_hi = 400,
    # Cost per dollar of unpaid medical debt above the uninsured OOP cap (v0.2.1 preregistered fallback = 0).
    un_debt_theta_2021 = 0,

    # Active logit scale (set from beta_single_2021 in 2021 mode).
    beta = 58.500831016448,
    # CARA risk aversion (used only when utility_form = "2019").
    rho = 2e-4,
    rho_un = 1e-4,
    # Nest dissimilarity. Singleton nests (UN, MCD, ESI) are unaffected by mu.
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.5, OFF = 0.5),

    # ---- Out-of-pocket rules for nonplan alternatives ----
    mcd_oop_share = 0.02,          # Medicaid cost sharing as a share of spending.
    # Uninsured out-of-pocket rule fitted to MEPS-HC 2023-24 uninsured adults 19-64:
    #   paid = min(kappa(fpl) * s, cap), kappa = min(1, k0 + k1 * fpl / 100)
    #   cost = paid + theta * c(fpl) * (s - paid),  c(fpl) = min(1, fpl / un_debt_full_fpl)
    un_kappa = c(k0 = 0.0419, k1 = 0.00465),
    un_cap = c(c0 = Inf, c1 = 0),
    un_debt_theta = 0,
    # Income at which all unpaid spending counts as debt (c(fpl) = 1).
    un_debt_full_fpl = 400,
    # ---- Session 10: CBO 2021 wealth-based uninsured cost (switch, default OFF) ----
    # (Comments below that name HISIM_* environment variables use the v0.1 switch names; v0.2 configs set the
    # fields directly and no code reads those variables except the legacy cm_base_file_from_env().)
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
    # fam_tau_scale: "member" (default) scales tier constants by nongroup member count.
    fam_tau_scale = "member",
    # Spending level multiplier (1 = base-file health spending without ad-hoc scaling).
    spend_scale = 1,
    # A shifter cell needs at least this many unweighted observed choosers;
    # otherwise it pools to the income band, then to the whole group.
    min_cell_n = 25L,
    # v0.2.5 shifter age bands (cm_age_band(), R/05_calibrate.R): NULL = CBO's <=30, 31-50, 51+; a vector of upper ages
    # cuts bands there (Tebaldi edges: c(25, 31, 37, 43, 49, 55, 61)). shifter_pool_adjacent: a thin FPL x age cell joins
    # the more populated adjacent age band in its FPL band (if that band clears min_cell_n) before the FPL-band rule.
    # v0.3 shifter_age_cuts_groups: NULL (default, apply shifter_age_cuts to every group, bit-identical) or character
    # vector of groups (e.g. c("MKT", "ESI")) that receive shifter_age_cuts while other groups keep CBO's 3 bands (W12).
    shifter_age_cuts = NULL,
    shifter_pool_adjacent = FALSE,
    shifter_age_cuts_groups = NULL,
    # ---- Employer offer response (R/11_employer_offers.R) ----
    # Unused scalar placeholders (when synthetic_firms_file is set, eo_kappa()
    # reads offer_kappa_size and offer_temp_mult).
    offer_kappa = NA_real_,
    offer_kappa_temp = NA_real_,
    # Coworker cells need this many holders and workers, else they pool.
    offer_min_cell_n = 30L,
    synthetic_firms_file = NULL,
    # Literature-calibrated firm-size offer slopes (Abraham, Feldman & Graven).
    offer_kappa_size = c(lt25 = 0.000797028345188818, s25_99 = 0.000797028345188818,
                         s100_999 = 0.000613321354956082, s1000p = 0.00047538497908204),
    # Temporary-policy multiplier by firm size: 1 - exp(-(r + delta_s) * T),
    # r = 0.122 (Poterba & Summers 1995), delta_s from Census BDS 2017-2022, T = 3.
    offer_temp_mult = c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309),
    offer_mix = "own_cell",
    offer_two_way = FALSE,
    offer_gain_scale = 1,
    offer_gain_dw = "holders",
    # v0.3 employer-offer switches (default inert / bit-identical to v0.2.5):
    #   offer_public_freeze: TRUE freezes government employers (firms$workers$private == FALSE) at d = 0, g = 0.
    #   offer_wtp_weight_mode: "hisim2" ((1 + pct)/3 coworker weights in M, default) or "equal" (sensitivity).
    offer_public_freeze = FALSE,
    offer_wtp_weight_mode = "hisim2",
    # v0.3.5 employer-offer hygiene & persistence switches (default inert / bit-identical to v0.3.0):
    #   offer_nonworker_freeze: TRUE freezes unmatched PEIO1COW == 0 & PEMLR %in% 5:7 at P_eff = P0, d = g = 0 (E1).
    #   offer_selfemp_freeze: NULL (off), "all" (unmatched COW 6/7), "inc" (COW 6), or "uninc" (COW 7) (sensitivity).
    #   offer_unmatched_priv_impute: "none" (default/FALSE), "dw_only", or "dw_and_p0" (TRUE) for unmatched COW 4/5 (E2).
    #   offer_persistence_r: NULL (static r = 0), scalar in [0, 1), or named 4-vector (lt25, s25_99, s100_999, s1000p) in [0, 1) (E4).
    #   offer_outer_tol: NULL (legacy passes = 2) or positive scalar tolerance on max(|d_new-d_old|, |g_new-g_old|).
    #   offer_outer_maxit: maximum outer offer-price iterations when offer_outer_tol is set (default 100L).
    offer_nonworker_freeze = FALSE,
    offer_selfemp_freeze = NULL,
    offer_unmatched_priv_impute = "none",
    offer_persistence_r = NULL,
    offer_outer_tol = NULL,
    offer_outer_maxit = 100L,
    # Silver-only CSR loading in the premium loop (R/10_premium_loop.R).
    silver_load = TRUE,
    # Real CMS PY2026 Exchange PUF state tier price ratios and national plan designs.
    real_plans = TRUE,   # TRUE/FALSE, or "prices" / "designs" for one part only; stored as TRUE when any part is on
    # Singles' PTC eligibility excludes Medicaid/CHIP-eligible adults.
    mcd_credit_bar = TRUE,
    # Outside-marketplace alternatives unavailable to units with a positive credit.
    off_dominance = TRUE,
    # Family Medicaid/CHIP tie-break and child public-dominance gate (D87).
    fam_obs_tie2 = TRUE,
    fam_pub_dominance = TRUE,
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
    # v0.2.5 (docs/v025_decisions.md, audit A1): the former 0.70 values were fitted to CBO's S.3385 path (session 15,
    # analysis/t4_transition.R, not in the repository), so they are a CBO fit and are removed. NA: transition = TRUE
    # stops until a literature- or data-sourced value is registered.
    transition = FALSE,
    trans_lambda_cov = NA_real_,
    trans_lambda_prem = NA_real_,
    calib_tol = 1e-7,
    calib_maxit = 5000L,

    # ---- NewPath Phase 1: fields that used to be options() / environment side channels ----
    # pov_scale: poverty guidelines relative to the 2026 guidelines, 1 = 2026 (a projection year sets 1 / k_t,
    # k_t = real income growth, in R/13_projection.R proj_inputs()). Read by poverty_line() through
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
    esi_passthrough = FALSE,
    esi_passthrough_fica = 0.0765,
    esi_passthrough_oasdi_cap = FALSE,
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
    base_file = "data/processed/base_file/asec2026_persons_v6_areas.rds",
    esi_decline_passthrough = 0,
    ledger_esi_budget_split = FALSE,
    # v0.3.5 E3: room-based OASDI cap-crossing proration (matches cm_esi_pt_wage()) and exact below-cap identity
    # with ledger_tax_rate() at any mtr (including 0 <= mtr < 0.0765). Default FALSE preserves legacy TRUE callers.
    # ledger_holder2_mtr: FALSE (default, holder 1 MTR/wages on all family alts) or TRUE (holder 2 MTR/wages on
    # EF2/EPO2/ECD2/S2/SPO2/SM2* and holder 2's self-only plan in S12/SPO12), separated from cap proration (E3a vs E3b).
    ledger_oasdi_cap_prorate = FALSE,
    ledger_holder2_mtr = FALSE,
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
    mbi_bar_medicaid = FALSE,   # TRUE: people eligible for Medicaid cannot buy in (S. 5700)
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
    # v0.3 separate 2026 worker-contribution growth factors (single, family) for KFF EHBS 2025 -> 2026.
    # NULL (default, inert): worker contributions scale by esi_prem_growth_2026, bit-identical to v0.2.5.
    esi_contrib_growth_2026 = NULL,
    # v0.3 Medicare Buy-In AV reporting basis (docs/v024_consensus.md): "mixed" (legacy default) or "covered"
    # (1 - E[oAB + oD] / E[A + B + D], standard covered-benefit Medicare AV). Reporting/comparator selection only.
    mbi_av_basis = "mixed",
    # v0.3.5 hygiene: TRUE uses exact complement fPM = fP - fPB in mbi_f_state() and Neumaier compensated
    # summation in mbi_coverage() (eliminating >1e-12 M drift without any residual plug). Default FALSE keeps E0 bit-identical.
    mbi_stable_sum = FALSE,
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
    po_inertia_y1 = 1,
    # v0.3 Public Option inner CSR loop solver: "damped" (default, bit-identical to v0.2.5) or "anderson" (safeguarded 2-D Anderson acceleration).
    po_solver = "damped",
    # ---- v0.3.10 numerical & solver switches (all inert by default; v0.2/v0.3/v0.3.5 bit-identical when OFF) ----
    # cov_stable_sum: TRUE uses Neumaier compensated summation in p2_coverage() (band, ALL, and total sums) and conservation checks.
    cov_stable_sum = FALSE,
    # prem_root_tol: NULL (legacy uniroot tol: 1e-5 in 10/28, 1e-7 in 26) or positive numeric (1e-10 in v0.3.10).
    prem_root_tol = NULL,
    # prem_inner_tol: NULL (legacy inner CSR load tol) or positive numeric (1e-11 in v0.3.10; raises inner caps & errors on cap hit).
    prem_inner_tol = NULL,
    # po_fast_cache: TRUE enables per-solve price-invariant caching in 28_public_option.R (never attached to base_cal).
    po_fast_cache = FALSE,
    # po_warm_start: TRUE warm-starts (L, L_po) and narrows phi_std bracket across outer passes in 28_public_option.R.
    po_warm_start = FALSE,
    # offer_cycle_diag: FALSE (default; stop on outer non-convergence/2-cycle) or TRUE (diagnostic sensitivities only: capture 2-cycle & quarantine).
    offer_cycle_diag = FALSE,
    # ---- v0.3.15 joint solver (inert by default; every locked config is bit-identical when these are left alone) ----
    # prem_solver: "nested" (bracketing root on phi_std around an inner silver-load loop) or "joint" (Broyden on every price at once:
    #   phi_std and the silver load, plus the public silver load or the buy-in premium). "joint" falls back to "nested" if it stalls.
    prem_solver = "nested",
    # mandate: NULL, or mandate_rules() to add the individual mandate penalty inputs (R/31_mandate.R). It has no effect until a policy
    # schedule also sets $mandate.
    mandate = NULL,
    # prem_joint_tol: largest residual the joint solver accepts (price factors and loads; the buy-in premium as a share of its start).
    prem_joint_tol = 1e-7,
    # prem_joint_stall_tol: largest residual accepted beside a budget-cliff jump, where no exact root exists (result marked prem_discontinuous).
    prem_joint_stall_tol = 1e-5,
    # offer_cv_tol: NULL (legacy: 1e-8 dollars) or the dollar accuracy of each worker's value of an employer offer.
    offer_cv_tol = NULL,
    # ---- v0.3.15 stage 3: choice-set and credit-rule corrections (defaults = v0.3.10 behavior) ----
    # fam_split_dedupe: TRUE offers EPOk (employer plan for members not eligible for Medicaid) only when it covers two or more people and
    #   its policyholder is one of them. Otherwise EPOk repeats SPOk (one worker insured, everyone else on Medicaid), or insures
    #   dependents on the plan of a worker who is on Medicaid.
    fam_split_dedupe = FALSE,
    # fam_imputed_offer_real: keep TRUE. FALSE assumes an offer imputed to the first head (no head has an offer) is a child's own job, but
    #   only about 4% of these families have one; 75% are covered by a held-constant member's job, usually a spouse's. FALSE stops it from
    #   barring the family from the credit, from being dropped by the head's firm, and from covering the head alone or a public plan at work.
    #   The alternatives that cover the whole family stay, so the observed choice is still reachable; no firm can drop them.
    fam_imputed_offer_real = TRUE,
    # single_contrib_full: TRUE charges a modeled single in a multi-person tax unit the unit's full required contribution against their
    #   own benchmark (right when no one else in the unit buys); FALSE charges their age-curve share of it (right when everyone buys).
    single_contrib_full = FALSE,
    # ledger_liab_once: TRUE splits a tax unit's income tax liability across its credit-eligible modeled units by number of members, so it
    #   is counted once. It moves dollars between the revenue and outlay parts of the credit; the total and net cost do not change.
    #   Where an eligible unit does not buy, its part goes unused, so this slightly understates the revenue part.
    ledger_liab_once = FALSE,
    # budget_frac_hi (sensitivity only): NULL = everyone's cutoff is budget_frac. A number spreads cutoffs evenly between budget_frac and
    #   budget_frac_hi across units, fixed by unit id, so availability falls gradually with price instead of all at once.
    budget_frac_hi = NULL
  )
  # Overrides: validated against the field names above, then applied.
  unknown <- setdiff(names(ov), names(prm))
  if (length(unknown)) stop("cm_params(): unknown parameter name(s): ", paste(unknown, collapse = ", "),
                            ". Known names: ", paste(names(prm), collapse = ", "), ".", call. = FALSE)
  for (n in names(ov)) prm[n] <- list(ov[[n]])
  # v0.2.5 guards (docs/v025_decisions.md W14): age knots act only on the 2021 log index, and with knots set the scalar
  # 2021 scales are inert, so an explicit scalar override would be silently ignored.
  if (!is.null(prm$beta_age_knots)) {
    if (!identical(prm$utility_form, "2021")) stop("cm_params(): beta_age_knots require utility_form = \"2021\".", call. = FALSE)
    bad <- intersect(names(ov), c("beta", "beta_single_2021", "beta_family_2021"))
    if (length(bad)) stop("cm_params(): ", paste(bad, collapse = ", "), " would be ignored with beta_age_knots set; ",
                          "the age-specific scale (beta_age_values) is the logit scale.", call. = FALSE)
  }
  stopifnot(is.numeric(prm$beta_fpl_eta), length(prm$beta_fpl_eta) == 1L, is.finite(prm$beta_fpl_eta),
            is.numeric(prm$beta_fpl_ref), length(prm$beta_fpl_ref) == 1L, is.finite(prm$beta_fpl_ref), prm$beta_fpl_ref > 0,
            is.numeric(prm$beta_fpl_lo), length(prm$beta_fpl_lo) == 1L, is.finite(prm$beta_fpl_lo), prm$beta_fpl_lo > 0,
            is.numeric(prm$beta_fpl_hi), length(prm$beta_fpl_hi) == 1L, is.finite(prm$beta_fpl_hi), prm$beta_fpl_hi >= prm$beta_fpl_lo,
            is.null(prm$shifter_age_cuts_groups) || (is.character(prm$shifter_age_cuts_groups) && length(prm$shifter_age_cuts_groups) >= 1L),
            is.logical(prm$offer_public_freeze), length(prm$offer_public_freeze) == 1L, !is.na(prm$offer_public_freeze),
            is.character(prm$offer_wtp_weight_mode), length(prm$offer_wtp_weight_mode) == 1L, prm$offer_wtp_weight_mode %in% c("hisim2", "equal"),
            is.logical(prm$offer_nonworker_freeze), length(prm$offer_nonworker_freeze) == 1L, !is.na(prm$offer_nonworker_freeze),
            is.null(prm$offer_selfemp_freeze) || (is.character(prm$offer_selfemp_freeze) && length(prm$offer_selfemp_freeze) == 1L && prm$offer_selfemp_freeze %in% c("all", "inc", "uninc")),
            is.logical(prm$ledger_oasdi_cap_prorate), length(prm$ledger_oasdi_cap_prorate) == 1L, !is.na(prm$ledger_oasdi_cap_prorate),
            is.logical(prm$ledger_holder2_mtr), length(prm$ledger_holder2_mtr) == 1L, !is.na(prm$ledger_holder2_mtr),
            is.logical(prm$mbi_stable_sum), length(prm$mbi_stable_sum) == 1L, !is.na(prm$mbi_stable_sum),
            is.null(prm$offer_outer_tol) || (is.numeric(prm$offer_outer_tol) && length(prm$offer_outer_tol) == 1L && is.finite(prm$offer_outer_tol) && prm$offer_outer_tol > 0),
            is.numeric(prm$offer_outer_maxit), length(prm$offer_outer_maxit) == 1L, is.finite(prm$offer_outer_maxit), prm$offer_outer_maxit >= 1, prm$offer_outer_maxit == round(prm$offer_outer_maxit),
            is.null(prm$esi_contrib_growth_2026) || (is.numeric(prm$esi_contrib_growth_2026) && length(prm$esi_contrib_growth_2026) == 2L && identical(names(prm$esi_contrib_growth_2026), c("single", "family")) && all(is.finite(prm$esi_contrib_growth_2026)) && all(prm$esi_contrib_growth_2026 > 0)),
            is.character(prm$mbi_av_basis), length(prm$mbi_av_basis) == 1L, prm$mbi_av_basis %in% c("mixed", "covered"),
            is.character(prm$po_solver), length(prm$po_solver) == 1L, prm$po_solver %in% c("damped", "anderson"),
            is.logical(prm$cov_stable_sum), length(prm$cov_stable_sum) == 1L, !is.na(prm$cov_stable_sum),
            is.null(prm$prem_root_tol) || (is.numeric(prm$prem_root_tol) && length(prm$prem_root_tol) == 1L && is.finite(prm$prem_root_tol) && prm$prem_root_tol > 0),
            is.null(prm$prem_inner_tol) || (is.numeric(prm$prem_inner_tol) && length(prm$prem_inner_tol) == 1L && is.finite(prm$prem_inner_tol) && prm$prem_inner_tol > 0),
            is.logical(prm$po_fast_cache), length(prm$po_fast_cache) == 1L, !is.na(prm$po_fast_cache),
            is.logical(prm$po_warm_start), length(prm$po_warm_start) == 1L, !is.na(prm$po_warm_start),
            is.logical(prm$offer_cycle_diag), length(prm$offer_cycle_diag) == 1L, !is.na(prm$offer_cycle_diag),
            all(vapply(prm[c("fam_split_dedupe", "fam_imputed_offer_real", "single_contrib_full", "ledger_liab_once")],
                       function(x) is.logical(x) && length(x) == 1L && !is.na(x), NA)),
            is.character(prm$prem_solver), length(prm$prem_solver) == 1L, prm$prem_solver %in% c("nested", "joint"),
            is.numeric(prm$prem_joint_tol), length(prm$prem_joint_tol) == 1L, is.finite(prm$prem_joint_tol), prm$prem_joint_tol > 0,
            is.numeric(prm$prem_joint_stall_tol), length(prm$prem_joint_stall_tol) == 1L, is.finite(prm$prem_joint_stall_tol), prm$prem_joint_stall_tol > 0, prm$prem_joint_stall_tol <= 1e-3,
            is.null(prm$budget_frac_hi) || (is.numeric(prm$budget_frac_hi) && length(prm$budget_frac_hi) == 1L && is.finite(prm$budget_frac_hi) && is.finite(prm$budget_frac) && prm$budget_frac_hi >= prm$budget_frac),
            is.null(prm$offer_cv_tol) || (is.numeric(prm$offer_cv_tol) && length(prm$offer_cv_tol) == 1L && is.finite(prm$offer_cv_tol) && prm$offer_cv_tol > 0))
  # Normalize and validate v0.3.5 offer_unmatched_priv_impute (accepts logical FALSE/TRUE or "none"/"dw_only"/"dw_and_p0")
  if (is.logical(prm$offer_unmatched_priv_impute) && length(prm$offer_unmatched_priv_impute) == 1L && !is.na(prm$offer_unmatched_priv_impute)) {
    prm$offer_unmatched_priv_impute <- if (isTRUE(prm$offer_unmatched_priv_impute)) "dw_and_p0" else "none"
  }
  if (!(is.character(prm$offer_unmatched_priv_impute) && length(prm$offer_unmatched_priv_impute) == 1L &&
        prm$offer_unmatched_priv_impute %in% c("none", "dw_only", "dw_and_p0"))) {
    stop("cm_params(): offer_unmatched_priv_impute must be \"none\", \"dw_only\", \"dw_and_p0\", FALSE, or TRUE.", call. = FALSE)
  }
  prm$offer_outer_maxit <- as.integer(prm$offer_outer_maxit)
  # Validate offer_persistence_r: NULL, scalar in [0, 1), or named 4-vector (lt25, s25_99, s100_999, s1000p) in [0, 1)
  if (!is.null(prm$offer_persistence_r)) {
    rr <- prm$offer_persistence_r
    ok_scalar <- is.numeric(rr) && length(rr) == 1L && is.finite(rr) && rr >= 0 && rr < 1
    ok_vec <- is.numeric(rr) && length(rr) == 4L && identical(names(rr), c("lt25", "s25_99", "s100_999", "s1000p")) &&
      all(is.finite(rr)) && all(rr >= 0 & rr < 1)
    if (!ok_scalar && !ok_vec) {
      stop("cm_params(): offer_persistence_r must be NULL, a scalar in [0, 1), or a named 4-vector (lt25, s25_99, s100_999, s1000p) in [0, 1).", call. = FALSE)
    }
  }
  if (prm$beta_fpl_eta != 0 && !identical(prm$utility_form, "2021"))
    stop("cm_params(): beta_fpl_eta requires utility_form = \"2021\".", call. = FALSE)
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
            is.logical(prm$mbi_bar_medicaid), length(prm$mbi_bar_medicaid) == 1, !is.na(prm$mbi_bar_medicaid),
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

# Legacy counterpart of cm_base_file(): honours HISIM_BASE_FILE (path relative to the project root).
cm_base_file_from_env <- function(root = normalizePath("."), prm = NULL) {
  f <- Sys.getenv("HISIM_BASE_FILE", "")
  if (nzchar(f)) cm_base_file(root, f) else if (is.null(prm)) cm_base_file(root) else cm_base_file(root, prm$base_file)
}
