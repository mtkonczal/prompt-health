# choice_model/config/v0315_literature.R
# LOCKED: PROMPT Core v0.3.15, approved by the owner December 23, 2026. Do not edit; a change needs a new version.
# Same values as v0315_candidate.R, which is kept for the record. SHA-256 in v0315_literature.sha256, checked by tests/test_v0315_switches.R.
# Static long-run limit (r = 0): employers respond fully in the first year. Use for one-year scores and the main ten-year path.
# Differences from v0.3.10: joint price solver and looser numerical tolerances, two bug-fix switches (fam_split_dedupe,
# ledger_liab_once), a plan is unavailable only if it costs all of income (was 30%), and a refit to the same literature targets.
# Rules: docs/prereg_v0315_refit.md. Known problems: docs/v0315_release.md.
list(preset = "v02", overrides = list(base_file = "data/processed/base_file/asec2026_persons_v6_areas.rds", 
    wealth_file = "data/processed/base_file/asec2026_hiu_wealth_v5.rds", 
    spend_scale = 1, utility_form = "2021", un_wealth = TRUE, 
    synthetic_firms_file = "data/processed/base_file/synthetic_firms_M_v6.rds", 
    esi_passthrough = TRUE, esi_passthrough_oasdi_cap = TRUE, 
    esi_contrib_mode = "size_bins", offer_two_way = TRUE, regularize_shifters = TRUE, 
    fam_segment = TRUE, fam_ecd_shifter = TRUE, ledger_state_fmap = TRUE, 
    ledger_bhp_1332 = TRUE, un_debt_theta_2021 = 0, un_debt_theta = 0, 
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.34999999999999998, 
    OFF = 0.34999999999999998), mu_family = c(UN = 1, PUB = 0.5, 
    ESI = 0.5, MKT = 0.34999999999999998, OFF = 0.34999999999999998
    ), offer_kappa_size = c(lt25 = 0.00031903391894767049, s25_99 = 0.00031903391894767049, 
    s100_999 = 0.00062232955170204974, s1000p = 0.00035704727749972463
    ), offer_temp_mult = c(lt25 = 0.41099999999999998, s25_99 = 0.371, 
    s100_999 = 0.33800000000000002, s1000p = 0.309), shifter_age_cuts = c(25, 
    31, 37, 43, 49, 55, 61), shifter_pool_adjacent = TRUE, beta_age_knots = c(28.5, 
    34.5, 40.5, 46.5, 52.5, 58.5, 63), beta_age_values = c(43.407427167232953, 
    43.240261430953048, 42.889867234800427, 38.087561673848974, 
    38.525617296767805, 31.938642660747959, 32.506358492454517
    ), beta_age_form = "linear", beta_family_rule = "adult_mean", 
    mcd_oop_share = 0.029100000000000001, esi_plan = list(D = 1733, 
        c1 = 0.20000000000000001, M = 4573), esi_prem_growth_2026 = 1.05, 
    esi_contrib_growth_2026 = c(single = 1.1611111111111112, 
    family = 1.0906569343065693), shifter_age_cuts_groups = c("MKT", 
    "ESI"), beta_fpl_eta = 0.8768356717258845, beta_fpl_ref = 214.19999999999999, 
    beta_fpl_lo = 138, beta_fpl_hi = 400, offer_public_freeze = TRUE, 
    mbi_av_basis = "covered", po_solver = "anderson", offer_nonworker_freeze = TRUE, 
    offer_unmatched_priv_impute = "dw_and_p0", ledger_esi_budget_split = TRUE, 
    ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE, 
    mbi_stable_sum = TRUE, offer_outer_tol = 1.0000000000000001e-05, 
    cov_stable_sum = TRUE, prem_root_tol = 1e-10, prem_inner_tol = 9.9999999999999994e-12, 
    po_fast_cache = TRUE, po_warm_start = TRUE, offer_cycle_diag = FALSE, 
    prem_solver = "joint", offer_cv_tol = 0.01, fam_split_dedupe = TRUE, 
    ledger_liab_once = TRUE, budget_frac = 1))
