# =============================================================================
# settings.R: every setting the model uses, in one place. Dollars are 2026 dollars a year unless a line says otherwise.
#
# cm_params() reads this file, checks it, and applies any named changes: cm_params(budget_frac = 0.5).
#
# Changing a behavioral setting (sections 1 to 5) moves every result. It needs published evidence or a bug fix, the project owner's approval, a
# CHANGELOG entry and new expected answers. Nothing here is set to match CBO, Urban or RAND.
# "Fit" means set by choice_model/calibration/fit.R to match published estimates; docs/methods.md lists them.
# =============================================================================
list(
  # ---- 1. How people value coverage ----------------------------------------------------------
  # Expected log utility over 16 health states: sum of p(s) x ln(income - premium - out-of-pocket(s)), plus a fitted constant for each kind of coverage.
  log_cons_floor = 1000,             # least a household is assumed to consume in any health state
  # Price sensitivity by age: fit to Tebaldi (2025). Straight lines between these ages, flat outside them.
  beta_age_knots = c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63),
  beta_age_values = c(43.028906807831547, 43.405701439371299, 44.814672262733922, 37.284682067221361,
                      38.976590906938625, 32.250960169768931, 34.43829456682095),
  beta_age_form = "linear",
  beta_family_rule = "adult_mean",   # a family uses the average over its members 19 and older
  # Price sensitivity by income: multiplied by (income / ref)^eta, with income held between lo and hi (% of poverty). eta is fit to Tebaldi (2025).
  beta_fpl_eta = 0.87402562930195826, beta_fpl_ref = 214.2, beta_fpl_lo = 138, beta_fpl_hi = 400,
  # One price sensitivity for all ages, read only when beta_age_knots is NULL (tests).
  beta = 58.500831016448,
  # How alike the plans within a group are: 1 = as different as plans in other groups, near 0 = the same.
  mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.35, OFF = 0.35),
  mu_family = c(UN = 1, PUB = 0.5, ESI = 0.5, MKT = 0.35, OFF = 0.35),
  # A plan is ruled out if its premium is at least this share of household income. budget_frac_hi spreads the cutoff across people (sensitivity).
  budget_frac = 1, budget_frac_hi = NULL,
  # Extra dislike of a provision's paperwork, in dollars a year. 0 = not modeled (P.L. 119-21 secs. 71303 and 71304).
  pl119_71303_cost = 0, pl119_71304_friction = 0,

  # ---- 2. What being uninsured or on Medicaid costs ------------------------------------------
  mcd_oop_share = 0.0291,            # Medicaid cost sharing as a share of spending (MEPS 2023-24)
  # Uninsured people pay a share of their spending, k0 + k1 x income / 100% of poverty, up to c0 + c1 x income + c2 x liquid assets.
  # Fit to uninsured adults in MEPS 2023-24 by choice_model/calibration/fit_uninsured_wealth.R.
  un_wealth = TRUE,
  un_w_kappa = c(k0 = 0.05423309, k1 = 0.003104624),
  un_w_cap = c(c0 = 0, c1 = 1.042153, c2 = 1),
  un_w_theta_cut = 10000, un_w_theta_low = 1,
  un_debt_theta = 0,   # cost of each unpaid dollar of medical debt
  un_debt_full_fpl = 400,
  un_kappa = c(k0 = 0.0419, k1 = 0.00465), un_cap = c(c0 = Inf, c1 = 0),   # the same rule without wealth, read only when un_wealth is FALSE

  # ---- 3. Employer plans ---------------------------------------------------------------------
  # Worker premiums: KFF 2025 averages by firm size, with each worker drawn from the spread KFF reports, moved to 2026.
  esi_contrib_mode = "size_bins",    # "flat" uses one average for everyone; "size_mean" uses averages by firm size
  esi_ee_contrib_single = 1530, esi_ee_contrib_family = 7260,   # read only with "flat"
  esi_prem_growth_2026 = 1.05,
  esi_contrib_growth_2026 = c(single = 1.1611111111111112, family = 1.0906569343065693),
  esi_contrib_seed = 20261129L,
  esi_plan = list(D = 1733, c1 = 0.2, M = 4573),   # deductible, coinsurance, out-of-pocket limit
  # When an employer drops coverage, what it paid becomes taxable wages, less payroll tax.
  esi_passthrough = TRUE, esi_passthrough_fica = 0.0765, esi_passthrough_oasdi_cap = TRUE,
  esi_passthrough_reporters = TRUE,
  esi_decline_passthrough = 0,       # share passed to workers who turn an offer down
  # A separate employee-plus-one tier. Ratios to family coverage from MEPS-IC 2025, tables I.C.1, I.D.1, I.E.1 (premiums) and I.C.2, I.D.2, I.E.2 (contributions).
  # esi_ee1_tier changes what couples pay when they choose coverage, and the ledger. ledger_ee1_tier changes only the taxes the ledger counts.
  esi_ee1_tier = TRUE, ledger_ee1_tier = TRUE, esi_ee1_contrib_ratio = 0.653, esi_ee1_prem_ratio = 0.681,

  # ---- 4. Employers' decisions to offer ------------------------------------------------------
  # Response to a change in what the offer is worth to workers, by firm size. Fit to Abraham, Feldman and Graven (2014).
  offer_kappa_size = c(lt25 = 0.00033321855998663023, s25_99 = 0.00033321855998663023, s100_999 = 0.00066469975343753506, s1000p = 0.00037868894075195519),
  # "full": the whole long-run response in the first year. "gradual": gradual_employer_rate of the old offer remains each year. Choosing
  # "gradual" also sets offer_temp_mult to 1, because slow adjustment already covers what that multiplier stands for.
  employer_response = "full",
  gradual_employer_rate = 0.93398778459925436,
  # Share of the full response to a policy that lasts three years: 1 - exp(-(r + d) x 3), r = 0.122 (Poterba and Summers 1995), d = yearly firm
  # deaths by size (Census BDS 2017-2022). docs/evidence/offer_temp_mult_derivation.md
  offer_temp_mult = c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309),
  offer_two_way = TRUE,              # employers can add coverage as well as drop it
  offer_gain_scale = 1, offer_gain_dw = "holders",
  offer_public_freeze = TRUE,        # government employers keep offering
  offer_nonworker_freeze = TRUE,     # so do offers held by people who aren't working
  offer_selfemp_freeze = NULL,       # or "all", "inc", "uninc"
  offer_unmatched_priv_impute = "dw_and_p0",   # private workers with no simulated firm get their size group's average
  offer_wtp_weight_mode = "hisim2",  # weight coworkers by (1 + pay percentile) / 3; "equal" weights them the same
  offer_mix = "own_cell", offer_min_cell_n = 30L,
  offer_kappa = NA_real_, offer_kappa_temp = NA_real_,   # one slope for all sizes, read only without a firm file

  # ---- 5. Plans, credits and who can get what ------------------------------------------------
  real_plans = TRUE,                 # 2026 plan prices by state and plan designs from CMS files in plan_data_dir
  plan_data_dir = "choice_model/data",
  # Read only when real_plans is FALSE. B, S, G = bronze, silver, gold; S73, S87, S94 = silver with cost-sharing help.
  tier_prem_ratio = c(B = 0.8, S = 1, G = 1.05),
  tier_ded = c(B = 7500, S = 5300, G = 1600, S73 = 4500, S87 = 800, S94 = 100),
  tier_c1 = c(B = 0.4, S = 0.3, G = 0.2, S73 = 0.25, S87 = 0.15, S94 = 0.1),
  tier_moop = c(B = 10600, S = 10600, G = 8000, S73 = 8450, S87 = 3500, S94 = 3500),
  silver_load = TRUE,                # insurers recover cost-sharing help in silver premiums only
  affordability_pct = 9.96,          # an employer offer blocks credits if the worker's own premium is under this % of income (Rev. Proc. 2025-25)
  ptc_reporters_eligible = TRUE,     # people who report subsidized coverage are treated as eligible
  mkt_proj_income = TRUE,            # Marketplace enrollees' credits use income matched to CMS's 2026 enrollment by income
  mcd_credit_bar = TRUE,             # people eligible for Medicaid can't get credits
  off_dominance = TRUE,              # no one who would get a credit buys the same plan off the exchange
  family_glitch = "0",               # "1" restores the pre-2023 rule on family offers
  ptc_bar_71301_from = NA_integer_,  # first year of the credit bar in P.L. 119-21 sec. 71301; NA = not modeled
  pl119_71302_repeal_from = NA_integer_,   # first year sec. 71302 is repealed; NA = stays in force
  single_contrib_full = FALSE,       # charge a single in a larger tax unit an age share of the unit's required contribution, not all of it
  fam_split_dedupe = TRUE,           # drop a family choice that only repeats another
  fam_imputed_offer_real = TRUE,     # keep TRUE: about 75% of offers imputed to a family head belong to another member's job, usually a spouse's
  fam_obs_tie2 = TRUE, fam_pub_dominance = TRUE,   # children eligible for Medicaid: how ties in reported coverage are read
  family_multiplier = 2,             # family deductibles and limits are twice the single ones
  family_draws = 200L, family_seed = 20261125L,    # draws for the spread of family spending. At 200, changing the seed moves the 2026 cost of permanent credits by under $0.1B

  # ---- 6. Matching 2026 enrollment -----------------------------------------------------------
  tier_share_target = c(B = 0.3985, S = 0.4287, G = 0.1728),   # CMS 2026 open enrollment, bronze, silver and gold plan selections
  shifter_age_cuts = c(25, 31, 37, 43, 49, 55, 61), shifter_age_cuts_groups = c("MKT", "ESI"),
  shifter_pool_adjacent = TRUE, regularize_shifters = TRUE,
  min_cell_n = 25L,                  # smaller groups are merged with a neighbor
  cells_on_proj_income = TRUE, tau_norm = "S", fam_tau_scale = "member",
  fam_segment = TRUE, fam_segment_damp = 0.5, fam_segment_types = c("ESI", "MCD"),   # separate constants for families the 2023 family-offer rule affects
  # Children with both employer coverage and Medicaid.
  fam_ecd_shifter = TRUE, fam_ecd_damp = 0.5, fam_ecd_cells = "all", fam_ecd_epo = "none", fam_ecd_dtype = "esi", fam_ecd_newton = "as_reported",
  base_align_mkt_u65 = NA_real_,     # force 2026 Marketplace enrollment under 65 to this many millions; NA = use the data

  # ---- 7. Federal budget ---------------------------------------------------------------------
  ledger_state_fmap = TRUE,          # each state's own federal Medicaid share
  ledger_bhp_1332 = TRUE,            # include the Basic Health Program and section 1332 waivers
  ledger_esi_budget_split = TRUE,    # split the employer tax exclusion into income and payroll tax
  ledger_oasdi_cap_prorate = TRUE,   # wages that cross the Social Security cap are taxed only up to it
  ledger_liab_once = TRUE,           # a tax liability shared by several buyers is counted once
  ledger_holder2_mtr = FALSE,
  ledger_age_19_25_ratio = NA_real_, # Medicaid cost at 19 to 25 relative to other adults; NA = the same
  ledger_dual_cost_share = 0.25,     # Medicaid's share of a child's cost when an employer plan pays first
  ledger_chip_reading = "a",         # MediKids: whether separate CHIP programs get the 100% federal share. "a" none, "b" all, "state" by state
  new_mcd_decay_fpl0 = 200, new_mcd_decay_rate = 0.5,

  # ---- 8. Policies ---------------------------------------------------------------------------
  mandate = NULL,                    # or mandate_rules()
  po_employer_access = "none",       # who can buy the public option for workers: "none", "small_group", "all_firms"
  # Medicare buy-in (R/26_medicare_buyin.R).
  mbi_on = FALSE, mbi_min_age = 55L, mbi_bar_medicaid = FALSE,
  mbi_design = "ffs_medigap",        # "ffs_bare" (traditional Medicare), "ffs_medigap" (with a supplement), "ma_integrated"
  mbi_pool = "standalone_55_64", mbi_ptc_elig = TRUE, mbi_ptc_peg = "aca_silver",
  mbi_cobra_retiree = FALSE, mbi_cobra_mult = 1.02, mbi_retiree_share = 0.5,
  mbi_price_ratio = c(hosp = 2.282, prof = 1.466, rx = 1.125),   # private prices over Medicare's (CBO Working Paper 2020-08, moved to 2026)
  mbi_source_prices = TRUE,
  mbi_admin = c(ffs = 0.03, ma = 0.09), mbi_wrap_load = 0.15,
  mbi_ma_moop = 5421, mbi_ma_util = 1,
  mbi_cost_share = c(a_ded = 1736, b_ded = 283, b_coins = 0.2, d_ded = 615, d_coins = 0.25, d_cap = 2100),   # Medicare 2026, CMS
  mbi_delta = 0, mbi_lambda = 0.1, mbi_av_basis = "covered", mbi_cost_65p = NA_real_,

  # ---- 9. Projection years -------------------------------------------------------------------
  proj_parts = c("pop", "price", "income"),   # what changes from year to year
  year = 2026L, pov_scale = 1, pov_guideline_year = 2025L, prem_scale = 1, spend_scale = 1,   # projection and backcast years change these

  # ---- 10. Data files ------------------------------------------------------------------------
  base_file = "data/processed/base_file/asec2026_persons_v6_areas.rds",
  wealth_file = "data/processed/base_file/asec2026_hiu_wealth_v5.rds",
  synthetic_firms_file = "data/processed/base_file/synthetic_firms_M_v6.rds",

  # ---- 11. Solving ---------------------------------------------------------------------------
  prem_solver = "joint",             # solve every price together; falls back to "nested" if it stalls
  prem_joint_tol = 1e-7, prem_joint_stall_tol = 1e-5,   # the second applies beside a price jump, where no exact answer exists
  prem_root_tol = 1e-10, prem_inner_tol = 9.9999999999999994e-12,
  offer_outer_tol = 1e-5, offer_outer_maxit = 100L, offer_cv_tol = 0.01, offer_cycle_diag = FALSE,
  po_solver = "anderson", po_fast_cache = TRUE, po_warm_start = TRUE,
  calib_tol = 1e-7, calib_maxit = 5000L,
  cov_stable_sum = TRUE, mbi_stable_sum = TRUE
)
