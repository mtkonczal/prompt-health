# =============================================================================
# choice_model/config/v0310_persistence.R
# Locked PROMPT Core v0.3.10 dynamic 10-year persistence config (2026-12-22, branch v0.3.10).
# Identical to choice_model/config/v0310_literature.R except:
#   - offer_persistence_r = 0.9339877845992543 (employee-weighted Abraham,
#     Royalty & Drake 2016 gross worker flows 1.50%/0.73% paired with MEPS-IC
#     2013 I.B.2 stock 84.9%: 1 - 1.50/84.9 - 0.73/15.1)
#   - offer_temp_mult = c(1, 1, 1, 1) (permanent kappa during in-force years)
# Used with eo_persistence_path() (ePTC Option C in-loop) and
# eo_persistence_option_b() / mbi_persistence_option_b() (PO & MBI Option B).
# =============================================================================
list(preset = "v02", overrides = list(
    base_file = "data/processed/base_file/asec2026_persons_v6_areas.rds",
    wealth_file = "data/processed/base_file/asec2026_hiu_wealth_v5.rds",
    spend_scale = 1,
    utility_form = "2021",
    un_wealth = TRUE,
    synthetic_firms_file = "data/processed/base_file/synthetic_firms_M_v6.rds",
    esi_passthrough = TRUE,
    esi_passthrough_oasdi_cap = TRUE,
    esi_contrib_mode = "size_bins",
    offer_two_way = TRUE,
    regularize_shifters = TRUE,
    fam_segment = TRUE,
    fam_ecd_shifter = TRUE,
    ledger_state_fmap = TRUE,
    ledger_bhp_1332 = TRUE,
    un_debt_theta_2021 = 0,
    un_debt_theta = 0,
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.34999999999999998, OFF = 0.34999999999999998),
    mu_family = c(UN = 1, PUB = 0.5, ESI = 0.5, MKT = 0.34999999999999998, OFF = 0.34999999999999998),
    offer_kappa_size = c(
        lt25 = 0.00031854303676023008,
        s25_99 = 0.00031854303676023008,
        s100_999 = 0.00062281373058652113,
        s1000p = 0.00035701249593446209
    ),
    offer_temp_mult = c(lt25 = 1, s25_99 = 1, s100_999 = 1, s1000p = 1),
    shifter_age_cuts = c(25, 31, 37, 43, 49, 55, 61),
    shifter_pool_adjacent = TRUE,
    beta_age_knots = c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63),
    beta_age_values = c(
        42.8455409695014,
        43.132591275890789,
        42.508984486328806,
        37.562277426557081,
        38.035007545417379,
        31.738865668709607,
        32.231791050419893
    ),
    beta_age_form = "linear",
    beta_family_rule = "adult_mean",
    mcd_oop_share = 0.029100000000000001,
    esi_plan = list(D = 1733, c1 = 0.20000000000000001, M = 4573),
    esi_prem_growth_2026 = 1.05,
    esi_contrib_growth_2026 = c(single = 1.1611111111111112, family = 1.0906569343065693),
    shifter_age_cuts_groups = c("MKT", "ESI"),
    beta_fpl_eta = 0.87673629930815578,
    beta_fpl_ref = 214.19999999999999,
    beta_fpl_lo = 138,
    beta_fpl_hi = 400,
    offer_public_freeze = TRUE,
    mbi_av_basis = "covered",
    po_solver = "anderson",
    # ---- v0.3.5 additions + dynamic persistence ----
    offer_nonworker_freeze = TRUE,
    offer_unmatched_priv_impute = "dw_and_p0",
    ledger_esi_budget_split = TRUE,
    ledger_oasdi_cap_prorate = TRUE,
    ledger_holder2_mtr = FALSE,
    mbi_stable_sum = TRUE,
    offer_outer_tol = 1e-8,
    offer_persistence_r = 0.9339877845992543,
    # ---- v0.3.10 numerical architecture ----
    cov_stable_sum = TRUE,
    prem_root_tol = 1e-10,
    prem_inner_tol = 1e-11,
    po_fast_cache = TRUE,
    po_warm_start = TRUE,
    offer_cycle_diag = FALSE
))
