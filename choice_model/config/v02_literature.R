list(preset = "v02", overrides = list(base_file = "data/processed/base_file/asec2026_persons_v6_areas.rds", 
    wealth_file = "data/processed/base_file/asec2026_hiu_wealth_v5.rds", 
    spend_scale = 1, utility_form = "2021", un_wealth = TRUE, 
    synthetic_firms_file = "data/processed/base_file/synthetic_firms_M_v6.rds", 
    esi_passthrough = TRUE, esi_passthrough_oasdi_cap = TRUE, 
    esi_contrib_mode = "size_bins", offer_two_way = TRUE, regularize_shifters = TRUE, 
    fam_segment = TRUE, fam_ecd_shifter = TRUE, ledger_state_fmap = TRUE, 
    ledger_bhp_1332 = TRUE, un_debt_theta_2021 = 0, un_debt_theta = 0, 
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.5, OFF = 0.5), mu_family = c(ESI = 0.5, 
    MKT = 0.5, OFF = 0.5, PUB = 0.5, UN = 1), offer_kappa_size = c(lt25 = 0.00079427429544599696, 
    s25_99 = 0.00079427429544599696, s100_999 = 0.000623747087095849, 
    s1000p = 0.00048323143195642103), offer_temp_mult = c(lt25 = 0.41099999999999998, 
    s25_99 = 0.371, s100_999 = 0.33800000000000002, s1000p = 0.309
    ), shifter_age_cuts = c(25, 31, 37, 43, 49, 55, 61), shifter_pool_adjacent = TRUE, 
    beta_age_knots = c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63
    ), beta_age_values = c(35.489864643960097, 35.0883284643796, 
    36.3122380984437, 28.964056811252402, 31.687438811682199, 
    25.688177567474, 25.867378011928199), beta_age_form = "linear", 
    beta_family_rule = "adult_mean"))
