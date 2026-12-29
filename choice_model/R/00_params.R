# =============================================================================
# 00_params.R: reads choice_model/settings.R, checks it, and builds the list of parameters every function takes as `prm`.
#   prm <- cm_params()                                the model as it stands
#   prm <- cm_params(employer_response = "gradual")   employers adjust over several years
#   prm <- cm_params(budget_frac = 0.5)               any named setting changed
# An unknown name is an error, so a typo can't leave the old value in place.
# =============================================================================

cm_settings <- function(path = "choice_model/settings.R") {
  if (!file.exists(path)) stop("Can't find ", path, ". Run from the top folder of the repository.", call. = FALSE)
  eval(parse(file = path), envir = new.env(parent = baseenv()))
}

# The share of the old employer offer that remains after one year of gradual adjustment.
cm_gradual_rate <- function() cm_settings()$gradual_employer_rate

cm_params <- function(...) {
  ov <- list(...)
  if (length(ov) && (is.null(names(ov)) || any(!nzchar(names(ov)))))
    stop("cm_params(): every override must be named.", call. = FALSE)
  if (anyDuplicated(names(ov))) stop("cm_params(): duplicated override names: ", paste(names(ov)[duplicated(names(ov))], collapse = ", "), call. = FALSE)
  prm <- cm_settings()
  if ("offer_persistence_r" %in% names(ov))
    stop("cm_params(): set employer_response = \"gradual\" instead of offer_persistence_r, so the yearly rate and offer_temp_mult change together.", call. = FALSE)
  # Overrides: checked against the settings, then applied.
  unknown <- setdiff(names(ov), names(prm))
  if (length(unknown)) stop("cm_params(): unknown parameter name(s): ", paste(unknown, collapse = ", "),
                            ". Known names: ", paste(names(prm), collapse = ", "), ".", call. = FALSE)
  for (n in names(ov)) prm[n] <- list(ov[[n]])
  # Employer response: the yearly rate and the temporary-policy multiplier of 1 always go together.
  if (!(is.character(prm$employer_response) && length(prm$employer_response) == 1L && prm$employer_response %in% c("full", "gradual")))
    stop("cm_params(): employer_response must be \"full\" or \"gradual\".", call. = FALSE)
  gr <- prm$gradual_employer_rate
  if (!is.numeric(gr) || !length(gr) %in% c(1L, 4L) || anyNA(gr) || any(gr < 0 | gr >= 1)) stop("cm_params(): gradual_employer_rate must be in [0, 1): one rate, or one for each firm size.", call. = FALSE)
  if (length(gr) == 4L && !setequal(names(gr), c("lt25", "s25_99", "s100_999", "s1000p"))) stop("cm_params(): a gradual_employer_rate for each firm size needs the names lt25, s25_99, s100_999 and s1000p.", call. = FALSE)
  prm["offer_persistence_r"] <- list(NULL)
  if (prm$employer_response == "gradual") {
    if ("offer_temp_mult" %in% names(ov)) stop("cm_params(): offer_temp_mult is always 1 with employer_response = \"gradual\".", call. = FALSE)
    prm$offer_persistence_r <- prm$gradual_employer_rate
    prm$offer_temp_mult[] <- 1
  }
  # With age knots set the single price sensitivity is not read, so setting it would be silently ignored.
  if (!is.null(prm$beta_age_knots)) {
    bad <- intersect(names(ov), "beta")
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
  num1 <- function(x, lo = -Inf, hi = Inf) is.numeric(x) && length(x) == 1L && is.finite(x) && x >= lo && x <= hi
  shares <- function(x, nm) is.numeric(x) && setequal(names(x), nm) && length(x) == length(nm) && all(is.finite(x)) && all(x > 0)
  stopifnot("beta_age_form must be linear or step" = prm$beta_age_form %in% c("linear", "step"),
            "beta_family_rule must be adult_mean or oldest_adult" = prm$beta_family_rule %in% c("adult_mean", "oldest_adult"),
            "beta_age_values must be positive, one for each knot (or step)" = is.null(prm$beta_age_knots) ||
              (is.numeric(prm$beta_age_values) && all(is.finite(prm$beta_age_values)) && all(prm$beta_age_values > 0) && !is.unsorted(prm$beta_age_knots, strictly = TRUE)),
            "mu needs a value in (0, 1] for UN, MCD, ESI, MKT and OFF" = shares(prm$mu, c("UN", "MCD", "ESI", "MKT", "OFF")) && all(prm$mu <= 1),
            "mu_family needs a value in (0, 1] for UN, PUB, ESI, MKT and OFF" = shares(prm$mu_family, c("UN", "PUB", "ESI", "MKT", "OFF")) && all(prm$mu_family <= 1),
            "tier_share_target needs B, S and G adding to 1" = shares(prm$tier_share_target, c("B", "S", "G")) && abs(sum(prm$tier_share_target) - 1) < 1e-6,
            "fam_ecd_dtype = \"mcd\" needs regularize_shifters = FALSE (the split Medicaid shifters have no place for dual children)" =
              !(identical(prm$fam_ecd_dtype, "mcd") && isTRUE(prm$regularize_shifters)),
            "real_plans must be TRUE, FALSE, prices or designs" = length(prm$real_plans) >= 1L && !anyNA(prm$real_plans),
            "spend_scale must be positive" = num1(prm$spend_scale) && prm$spend_scale > 0,
            "min_cell_n, family_draws and calib_maxit must be 1 or more" = num1(prm$min_cell_n, 1) && num1(prm$family_draws, 1) && num1(prm$calib_maxit, 1),
            "calib_tol and family_multiplier must be positive" = num1(prm$calib_tol) && prm$calib_tol > 0 && num1(prm$family_multiplier) && prm$family_multiplier > 0,
            "mcd_oop_share must be between 0 and 1" = num1(prm$mcd_oop_share, 0, 1),
            "affordability_pct must be between 0 and 100" = num1(prm$affordability_pct, 0, 100),
            "esi_plan needs D, c1 and M" = is.list(prm$esi_plan) && all(c("D", "c1", "M") %in% names(prm$esi_plan)) && num1(prm$esi_plan$D, 0) && num1(prm$esi_plan$c1, 0, 1) && num1(prm$esi_plan$M, 0),
            "un_w_kappa and un_w_cap must be finite numbers" = is.numeric(prm$un_w_kappa) && all(is.finite(prm$un_w_kappa)) && is.numeric(prm$un_w_cap) && !anyNA(prm$un_w_cap))
  # Normalize and validate offer_unmatched_priv_impute (accepts logical FALSE/TRUE or "none"/"dw_only"/"dw_and_p0")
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
            all(prm$proj_parts %in% c("pop", "price", "income")),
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
            is.logical(prm$ledger_ee1_tier), length(prm$ledger_ee1_tier) == 1, !is.na(prm$ledger_ee1_tier),
            is.numeric(prm$esi_ee1_contrib_ratio), length(prm$esi_ee1_contrib_ratio) == 1, is.finite(prm$esi_ee1_contrib_ratio),
            prm$esi_ee1_contrib_ratio > 0, prm$esi_ee1_contrib_ratio <= 1,
            is.numeric(prm$esi_ee1_prem_ratio), length(prm$esi_ee1_prem_ratio) == 1, is.finite(prm$esi_ee1_prem_ratio),
            prm$esi_ee1_prem_ratio > 0, prm$esi_ee1_prem_ratio <= 1,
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
            is.character(prm$po_employer_access), length(prm$po_employer_access) == 1, prm$po_employer_access %in% c("none", "small_group", "all_firms"))
  # "merged_65p" prices the buy-in at mbi_cost_65p, which has no default (no filed source), so it must be set.
  if (identical(prm$mbi_pool, "merged_65p") && is.na(prm$mbi_cost_65p))
    stop("cm_params(): mbi_pool = \"merged_65p\" needs mbi_cost_65p (no default; no filed source).", call. = FALSE)
  for (b in list(prm$beta, prm$log_cons_floor)) {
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

# Path to a population file; the default is the one in settings.R.
cm_base_file <- function(root = normalizePath("."), file = cm_settings()$base_file) {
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
# pass pov_scale = 1 / k_t (the guidelines' growth relative to income) through prm$pov_scale on top
# of the guideline year; the default 1 is bit-identical to before. (An options(hisim.pov_scale) side channel until .)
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

# Scenario grid arms. Fixed in every year (no indexing).
# low: the 2014 statutory percentages (26 USC 36B(b)(3)(A)(i)), index reset to 1, 400% cap; high: ARPA/IRA, identical to
# applicable_pct_schedules()$enhanced; mid: the midpoint of low and high at each point (below 133% too), flat from 400% to a 600% cap.
grid_schedules <- function() {
  hi <- applicable_pct_schedules()$enhanced
  lo <- list(below_fpl = 133, below_pct = 2.0, fpl = c(133, 150, 200, 250, 300, 400), pct = c(3.0, 4.0, 6.3, 8.05, 9.5, 9.5), max_fpl = 400)
  hi_at <- stats::approx(hi$fpl, hi$pct, xout = lo$fpl, rule = 2)$y
  mid <- list(below_fpl = 133, below_pct = (lo$below_pct + 0) / 2, fpl = lo$fpl, pct = (lo$pct + hi_at) / 2, max_fpl = 600)
  list(low = lo, mid = mid, high = hi)
}
