# =============================================================================
# 03_singles_data.R
# Build the single-person HIU choice data from the base file.
#
# Who is modeled: people under 65 in single-person HIUs who are not held
# constant. Held constant (CBO guide pp. 5-6, simulate_HIUs_cvrg_held_const.sas),
# as far as our base file can identify them:
#   - Medicare (all ages here are under 65, so Medicare means disability or ESRD)
#   - military, VA, other coverage
#   - employer coverage as a dependent (not the policyholder), including
#     nondependent children on a parent's plan and coverage from outside the home
#   - adults with both Medicaid and employer coverage
#   - people Medicaid-eligible through disability (PolicyEngine category SSI,
#     senior or disabled, working disabled buy-in, medically needy)
# Nondependent children (19-25 living with a parent) not on a parent's plan are
# modeled as singles. CBO also lets them join the parents' plan; that needs the
# multiperson model (spec s. 2) and is left out of this slice.
#
# Alternatives (Medicare is only an alternative for 65+ with an offer, so not here):
#   UN uninsured | MCD Medicaid | ESI employer single | mB mS mG marketplace |
#   oB oS oG outside the marketplace
# =============================================================================

cm_alts <- c("UN", "MCD", "ESI", "mB", "mS", "mG", "oB", "oS", "oG")
cm_nest <- c(UN = "UN", MCD = "MCD", ESI = "ESI", mB = "MKT", mS = "MKT", mG = "MKT", oB = "OFF", oS = "OFF", oG = "OFF")
cm_group <- c(UN = NA, MCD = "MCD", ESI = "ESI", mB = "MKT", mS = "MKT", mG = "MKT", oB = "OFF", oS = "OFF", oG = "OFF")
cm_tier <- c(UN = NA, MCD = NA, ESI = NA, mB = "B", mS = "S", mG = "G", oB = "B", oS = "S", oG = "G")

disability_medicaid_categories <- c("SSI_RECIPIENT", "SENIOR_OR_DISABLED", "WORKING_DISABLED_BUY_IN", "MEDICALLY_NEEDY")

# Benchmark premium for every person. PolicyEngine gives the tax unit's
# second-lowest-cost silver premium (pe_slcsp_tu) only for some units. Back out
# an age-21 base premium by state from one-person tax units that have it, then
# rate by the federal age curve. Where a one-person unit has PolicyEngine's own
# figure (which varies by rating area within state), use it.
# prem_scale (prm$prem_scale, default 1): THE one place the benchmark premium LEVEL is rescaled (historical
# vintage checks, e.g. CBO's 2024-vintage prices). pe_slcsp_tu is multiplied on the caller's copy of the
# person file, so the state base premium, singles' own benchmark and families' base premium all scale
# together and the benchmark share is unchanged; worker contributions and claims are not touched. This is
# exactly what the masked readRDS() of the retired analysis/t9_prelude.R did. p is modified by reference
# (both callers pass their own copy).
person_benchmark <- function(p, prem_scale = 1) {
  if (prem_scale != 1) p[, pe_slcsp_tu := pe_slcsp_tu * prem_scale]
  p[, ac := aca_age_curve(A_AGE)]
  base <- p[A_AGE <= 64 & tax_unit_size == 1 & pe_slcsp_tu > 0,
            .(base21 = matrixStats_wmedian(pe_slcsp_tu / ac, wgt), n = .N), by = GESTFIPS]
  if (nrow(base) < 51) stop("Benchmark base premium missing for some states.", call. = FALSE)
  p[base, base21 := i.base21, on = "GESTFIPS"]
  p[, bench_imputed := base21 * ac]
  p[, bench_own := bench_imputed]
  p[A_AGE <= 64 & tax_unit_size == 1 & pe_slcsp_tu > 0, bench_own := pe_slcsp_tu]
  if ("ra_bench21" %in% names(p)) {
    p[is.finite(ra_bench21), `:=`(base21 = ra_bench21 * prem_scale,
                                bench_imputed = ra_bench21 * prem_scale * ac,
                                bench_own = ra_bench21 * prem_scale * ac)]
  }
  # Share of the tax unit's benchmark: own over the sum across members under 65.
  p[, bench_share := {
    tot <- sum(base21[A_AGE <= 64] * ac[A_AGE <= 64])
    if (tot > 0) base21 * ac / tot else 1
  }, by = tu_id]
  p[A_AGE > 64, bench_share := NA_real_]
  p[tax_unit_size == 1, bench_share := 1]
  invisible(base)
}

matrixStats_wmedian <- function(x, w) {
  o <- order(x); x <- x[o]; w <- w[o]
  x[which(cumsum(w) >= sum(w) / 2)[1]]
}

# Adds ptc_reporter, fpl_proj and magi_proj by reference. Needs fpl, magi,
# lawful_present, NOW_MRKS, tax_unit_size, GESTFIPS.
project_ptc_income <- function(s, prm) {
  if (isTRUE(prm$mkt_proj_income) && all(c("fpl_proj_mkt", "mkt_sub_adj") %in% names(s))) {
    # Base file v4: CMS-calibrated projected income for marketplace enrollees
    # (NA for everyone else, who keep annual income).
    s[, ptc_reporter := prm$ptc_reporters_eligible & lawful_present == TRUE & !is.na(fpl_proj_mkt) & mkt_sub_adj == TRUE]
    s[, fpl_proj := data.table::fifelse(prm$ptc_reporters_eligible & !is.na(fpl_proj_mkt), fpl_proj_mkt, fpl)]
  } else {
    s[, ptc_reporter := prm$ptc_reporters_eligible & lawful_present == TRUE & NOW_MRKS == 1]
    s[, fpl_proj := fpl]
    s[ptc_reporter == TRUE, fpl_proj := pmin(pmax(fpl, 100), 400)]
  }
  s[, magi_proj := data.table::fifelse(fpl_proj == fpl, magi, fpl_proj / 100 * poverty_line(tax_unit_size, GESTFIPS, prm$pov_scale, prm$pov_guideline_year))]
  invisible(s)
}

# THE singles credit-eligibility rule (before the income test, which lives in the schedule), shared by build_singles()
# and the employer-offer module's no-offer variant (eo_singles_no_offer, which sets affordable_esi = FALSE):
#   (lawful, not Medicaid-eligible on the rules, >= 100% FPL, no affordable offer) or reports subsidized marketplace coverage;
#   session 14 (M4): and not flagged Medicaid/CHIP-eligible (prm$mcd_credit_bar), since a single flagged eligible cannot also take
#   a credit; NewPath Phase 2: and not ptc_barred (a person-level statutory bar, e.g. P.L. 119-21 s. 71119, which overrides every
#   route to the credit, reporters included; absent or FALSE = no bar, no effect on any output).
# Needs lawful_present, medicaid_chip_elig_rules, fpl_proj, affordable_esi, ptc_reporter, elig_mcd, ptc_barred on d.
cm_single_ptc_base_elig <- function(d, prm) {
  # MediKids (S. 5037, IRC 36B(c)(2)(D)): eligibility for the new group, without enrollment, does not bar the credit. The modifier sets ptc_mk_keep
  # on the newly eligible rows (credit = "enrolled_only"); absent or FALSE everywhere = the old rule, identical.
  keep <- if (is.null(d$ptc_mk_keep)) rep(FALSE, nrow(d)) else d$ptc_mk_keep %in% TRUE
  x <- (d$lawful_present == TRUE & (d$medicaid_chip_elig_rules == FALSE | keep) & d$fpl_proj >= 100 & !d$affordable_esi) | d$ptc_reporter == TRUE
  if (isTRUE(prm$mcd_credit_bar)) x <- x & (!d$elig_mcd | keep)
  x & !(d$ptc_barred %in% TRUE)
}

# gain_pids (Phase 4 T2d, R/11_employer_offers.R eo_gain_universe): pids that are given an offer in the 'full-offer universe'; NULL = as always.
build_singles <- function(p, prm, gain_pids = NULL, par_parents = NULL) {
  p <- data.table::copy(p)
  u_of <- if (!cm_esi_is_flat(prm)) cm_esi_u_of(p$pid, prm$esi_contrib_seed)   # T2b: ranks from the FULL person table
  base <- person_benchmark(p, prm$prem_scale)
  s <- p[hiu_size == 1 & A_AGE <= 64]
  if (isTRUE(prm$un_wealth)) cm_attach_wealth(s, prm$wealth_file)   # session 10: liq, networth (R/12_uninsured_wealth.R)

  # Employer coverage codes: NOW_OWNGRP 1 = policyholder; ESICOULD 1 = eligible.
  s[, esi_own := cov_esi_adj == 1 & NOW_OWNGRP == 1]
  s[, held_constant := cov_medicare_adj == 1 | cov_other_adj == 1 |
        (cov_esi_adj == 1 & NOW_OWNGRP != 1) |
        (cov_esi_adj == 1 & cov_medicaid_adj == 1) |
        pe_medicaid_category %in% disability_medicaid_categories]
  # Route S (R/21_nondep_par.R): on-plan nondependents whose parent is in the family choice set are modeled; NULL = as always.
  if (!is.null(par_parents)) s[, held_constant := held_constant & !par_release_flag(s, par_parents)]
  hc <- s[held_constant == TRUE]
  s <- s[held_constant == FALSE]

  s[, fpl := pe_aca_magi_fpl_pct]      # annual (CPS) income, % of poverty
  s[, magi := pe_aca_magi_2026]
  s[, income := pmax(pe_disposable_income_hiu, 0)]
  s[, mtr := pmin(pmax(data.table::fcoalesce(pe_fed_payroll_mtr_wages, 0), 0), 0.5)]

  # Eligibility.
  if (is.null(gain_pids)) s[, elig_esi := NOW_OWNGRP == 1 | ESICOULD == 1] else s[, elig_esi := NOW_OWNGRP == 1 | ESICOULD == 1 | pid %in% gain_pids]
  s[, elig_mcd := medicaid_chip_elig_hisim == TRUE]
  s[, elig_mkt := lawful_present == TRUE]
  # Worker contribution: the flat scalar, or (T2b, esi_contrib_mode != "flat") the worker's own firm-size value; the same value
  # feeds the utility cost and the affordability firewall below.
  ee_single <- prm$esi_ee_contrib_single
  if (!cm_esi_is_flat(prm)) { cm_esi_attach_singles(s, prm, u_of); ee_single <- s$esi_ee_s }
  s[, esi_cost_post := ee_single * (1 - mtr)]
  # Projected income for the credit (see ptc_reporters_eligible in 00_params.R).
  # Reporters of subsidized marketplace coverage with annual income outside
  # 100-400% FPL get the nearest boundary; everyone else keeps annual income.
  project_ptc_income(s, prm)
  # v0.3: fixed baseline projected FPL stamped before any offer-drop wage pass-through,
  # so beta(age, fpl) stays strictly invariant across with-offer and without-offer states.
  s[, fpl_proj_base := fpl_proj]
  if (isTRUE(prm$single_contrib_full)) s[, bench_share := 1]
  # Employer offer affordable (the "firewall"): no PTC for workers who can take it.
  s[, affordable_esi := elig_esi & ee_single <= prm$affordability_pct / 100 * pmax(magi_proj, 0)]
  # PTC eligibility before the income test, which lives in the schedule.
  # Rules: lawful, not Medicaid-eligible on the rules, >= 100% FPL, no affordable offer.
  # Or: reports subsidized marketplace coverage (overrides the three tests).
  if (!"ptc_barred" %in% names(s)) s[, ptc_barred := FALSE]
  s[, ptc_barred := ptc_barred %in% TRUE]
  s[, ptc_base_elig := cm_single_ptc_base_elig(s, prm)]

  # Observed base-year choice, adjusted coverage (cov_*_adj). Priority when a
  # person reports more than one: employer, Medicaid, marketplace, outside.
  s[, obs := data.table::fcase(esi_own, "ESI",
                               cov_medicaid_adj == 1, "MCD",
                               cov_marketplace_adj == 1 & elig_mkt, "MKT",
                               cov_marketplace_adj == 1 & !elig_mkt, "OFF",   # not lawfully present: cannot buy in the marketplace
                               cov_offmarket_adj == 1, "OFF",
                               default = "UN")]
  # Session 14 (O4): off-exchange dominance. A unit that can buy on the exchange
  # and has a positive credit at current law buys the same plan there, so its
  # off-marketplace observation is relabeled marketplace. This is the
  # credit-eligible margin of base_file v4's off->marketplace relabeling; it moves
  # the base-year outside count toward CBO's 3.1M and, with the availability rule
  # in cm_availability(), keeps newly credit-eligible units from buying off-exchange.
  if (isTRUE(prm$off_dominance)) {
    cl <- applicable_pct_schedules()$current_law_2026
    elig_cl <- s$ptc_base_elig & s$fpl_proj <= cl$max_fpl
    ptc_cl <- ptc_amount(elig_cl, s$fpl_proj, s$magi_proj, s$bench_own, s$bench_share, cl)
    s[obs == "OFF" & elig_mkt & ptc_cl > 0, obs := "MKT"]
  }

  # Shifter cells, CBO's bands (calc_U_nongroup_hiu1.sas): age <=30, 31-50, 51+;
  # income bands in percent of poverty.
  s[, age_band := cm_age_band(A_AGE, prm)]   # CBO's bands unless prm$shifter_age_cuts (v0.2.5)
  # Cell income: projected income for marketplace enrollees when cells_on_proj_income
  # (base file v4: CMS-measured income, as in CBO's targets), annual otherwise.
  s[, fpl_cell := if (isTRUE(prm$cells_on_proj_income)) fpl_proj else fpl]
  s[, fpl_band := data.table::fcase(fpl_cell < 100, "f_lt100", fpl_cell <= 138, "f_100_138", fpl_cell <= 250, "f_138_250",
                                    fpl_cell <= 400, "f_250_400", default = "f_gt400")]

  # Spending distribution (2026 dollars, typical private plan).
  P <- as.matrix(s[, paste0("hs_prob_", 1:16), with = FALSE])
  S <- as.matrix(s[, paste0("hs_spend_", 1:16), with = FALSE]) * prm$spend_scale
  if (anyNA(P) || anyNA(S)) stop("Missing health spending for some modeled singles.", call. = FALSE)

  if (!is.null(prm$mandate)) mand_attach_singles(s, prm$mandate)   # individual mandate (R/31_mandate.R); NULL = off

  list(d = s, P = P, S = S, held_constant = hc, bench_base = base)
}

# Plan designs from parameters, with the actuarial value each implies on the
# privately insured under-65 population (reported, not targeted; see 00_params.R).
build_plan_designs <- function(p, prm) {
  std <- p[A_AGE <= 64 & NOW_PRIV == 1]
  P <- as.matrix(std[, paste0("hs_prob_", 1:16), with = FALSE])
  S <- as.matrix(std[, paste0("hs_spend_", 1:16), with = FALSE]) * prm$spend_scale
  w <- std$wgt
  e <- prm$esi_plan
  out <- data.table::data.table(plan = c(names(prm$tier_ded), "ESI"),
                                D = c(unname(prm$tier_ded), e$D),
                                c1 = c(unname(prm$tier_c1), e$c1),
                                M = c(unname(prm$tier_moop), e$M))
  out[, av_our_pop := mapply(function(D, c1, M) plan_av(P, S, w, D, c1, M), D, c1, M)]
  if (isTRUE(prm$generosity)) out <- cm_generosity_m(out, prm)   # session 15: adds gen_m, gen_m_oop
  av_order <- out[match(c("B", "S", "S73", "G", "S87", "S94"), plan), av_our_pop]
  if (is.unsorted(av_order)) warning("Plan AVs on our population are not ordered bronze < silver < 73 < gold < 87 < 94.", call. = FALSE)
  out
}
