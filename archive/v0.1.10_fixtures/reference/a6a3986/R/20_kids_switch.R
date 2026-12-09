# =============================================================================
# DRAFT v2 (after review; not in the repo, NOT RUN, not even parsed: no R process was allowed while this was written).
# p5_kids_all(): eligibility modifier "every child 0-18 is Medicaid/CHIP eligible", the mirror image of p3_switch_a (R/17_switches.R:68-95).
# Proposed home: choice_model/R/17_switches.R (below p3_switch_b), or a new R/20_kids_switch.R. Design: choice_model/output/p5_kids_design.md (v1, v2).
# Same contract as every modifier: function(p) -> p, edits medicaid_chip_elig_rules and medicaid_chip_elig_hisim ONLY (both, so
# "rules implies hisim" holds), carries describe(p) for p3_switch_describe(). No coverage outcome is computed here.
# Depends on: p3_state_fips, p3_wsum_m (17_switches.R), p2_band (16_scenario.R), fm_member_held_constant (07_family_data.R:17-22),
#             disability_medicaid_categories (03_singles_data.R:29).
#
# NEWLY ELIGIBLE (flipped): child (A_AGE <= age_max) in the state set and FPL scope, rules FALSE and hisim FALSE, minus the exclusions below.
# NOT flipped (counted only): already eligible by rules; "reporters-only" children (hisim TRUE, rules FALSE; the model already treats them as
#   eligible, as Switch A leaves reporters-only adults alone, D42 (1)); excluded undocumented / barred-LPR children; rows out of scope.
# IMMIGRANT STATUS. pe_immigration_status is merged into the person file (base_file/R/06_taxes_eligibility.R:306-314; asserted at
#   base_file/run_base_file.R:73-74). It is derived from legal_status: 1 and 2-with-citizenship = CITIZEN, 2 and not citizen = LEGAL_PERMANENT_RESIDENT
#   (ALL lawful noncitizens are coded LPR, 06:113-114), 3 = UNDOCUMENTED. lawful_present = legal_status_final %in% 1:2 (07_legal_status.R:101), so
#   !lawful_present equals UNDOCUMENTED row for row; there is no separate fallback concept. The draft therefore REQUIRES pe_immigration_status.
#   DEFAULT POLICY: lpr_bar = "override" sets lawfully present noncitizen children eligible even where PolicyEngine's 5-year bar (years_since_us_entry,
#   passed at 06:237) made them ineligible, i.e. the CHIPRA/ICHIA state option applied in every state. [OWNER 2] Arm lpr_bar = "keep" leaves the bar.
#   Whether PolicyEngine already applies the option in some states is NOT verified here.
# =============================================================================

# Years since entry, a copy of base_file/R/06_taxes_eligibility.R:134-142 (not sourced by choice_model; share the function if adopted).
p5_years_since_entry <- function(peinusyr, year = 2026) {
  start <- data.table::fcase(peinusyr == 1L, 1945, peinusyr == 2L, 1955, peinusyr == 3L, 1962, peinusyr == 4L, 1967, peinusyr == 5L, 1972, peinusyr == 6L, 1977,
                             peinusyr >= 7L & peinusyr <= 28L, 1980 + 2 * (peinusyr - 7) + 0.5, peinusyr == 29L, 2025, default = NA_real_)
  out <- floor(year - start); out[is.na(out)] <- 0; out
}

# Held-constant rows as the MODEL defines them: family HIUs (hiu_size >= 2) by fm_member_held_constant (R/07_family_data.R:17-22, which reads
# cov_esi_out = NOW_OUTGRP, base_file/R/02_coverage.R:31); singles by the build_singles rule (R/03_singles_data.R:105-110, which differs:
# ESI as a non-policyholder holds a single, and the Medicaid+ESI dual hold has no age limit). Missing columns are an error, not FALSE.
p5_held_constant <- function(p) {
  need <- c("hiu_size", "A_AGE", "cov_medicare_adj", "cov_other_adj", "cov_esi_out", "cov_esi_adj", "cov_medicaid_adj", "NOW_OWNGRP", "pe_medicaid_category")
  miss <- setdiff(need, names(p)); if (length(miss)) stop("p5_held_constant: person table lacks ", paste(miss, collapse = ", "), call. = FALSE)
  fam <- fm_member_held_constant(p)
  sing <- p$cov_medicare_adj %in% 1 | p$cov_other_adj %in% 1 | (p$cov_esi_adj %in% 1 & !(p$NOW_OWNGRP %in% 1)) |
    (p$cov_esi_adj %in% 1 & p$cov_medicaid_adj %in% 1) | p$pe_medicaid_category %in% disability_medicaid_categories
  ifelse(p$hiu_size == 1, sing, fam) %in% TRUE
}

# Arguments (all defaults are the proposal; each non-default is an [OWNER] choice):
#   states        "all" (default) or postal codes.                                                         [OWNER 1: all states, no income limit]
#   age_max       18L (children 0-18, so A_AGE <= 18).
#   fpl_max       NULL (default: no income limit) or an annual-MAGI FPL percent cap (pe_aca_magi_fpl_pct); rows with NA FPL are OUT of scope then. [OWNER 1]
#   undocumented  "keep_pe" (default: undocumented children stay as PolicyEngine has them, ineligible) or "include" (upper bound).  [OWNER 2]
#   lpr_bar       "override" (default, see above) or "keep" (LPR children with fewer than 5 years since entry stay ineligible).      [OWNER 2]
#   (No take-up argument by design: take-up is implicit in the base-calibrated MCD shifters, so scaling by 90.2 percent would double count.)
p5_kids_all <- function(states = "all", age_max = 18L, fpl_max = NULL, undocumented = "keep_pe", lpr_bar = "override") {
  force(states); force(age_max); force(fpl_max); force(undocumented); force(lpr_bar)
  if (!undocumented %in% c("keep_pe", "include")) stop("undocumented must be \"keep_pe\" or \"include\".", call. = FALSE)
  if (!lpr_bar %in% c("override", "keep")) stop("lpr_bar must be \"override\" or \"keep\".", call. = FALSE)
  if (!is.null(fpl_max) && !(is.numeric(fpl_max) && length(fpl_max) == 1 && fpl_max > 0)) stop("fpl_max must be NULL or a positive number.", call. = FALSE)
  if (!(is.numeric(age_max) && length(age_max) == 1 && age_max >= 0 && age_max <= 25)) stop("age_max must be a single number in [0, 25].", call. = FALSE)
  fips_tab <- p3_state_fips()
  if (!(identical(states, "all") || (is.character(states) && length(states) >= 1 && all(states %in% names(fips_tab)))))
    stop("states must be \"all\" or a vector of two-letter state codes (50 states and DC).", call. = FALSE)

  # One place that classifies every row, so the modifier and describe() can never disagree.
  classify <- function(p) {
    for (nm in c("A_AGE", "GESTFIPS", "wgt", "medicaid_chip_elig_rules", "medicaid_chip_elig_hisim", "pe_immigration_status"))
      if (!nm %in% names(p)) stop("p5_kids_all: person table lacks column ", nm, call. = FALSE)
    fips <- if (identical(states, "all")) sort(unique(p$GESTFIPS)) else sort(unname(fips_tab[states]))
    na_age <- is.na(p$A_AGE)
    kid <- !na_age & p$A_AGE <= age_max
    in_s <- p$GESTFIPS %in% fips
    fpl <- if ("pe_aca_magi_fpl_pct" %in% names(p)) p$pe_aca_magi_fpl_pct else rep(NA_real_, nrow(p))
    na_fpl <- is.na(fpl)
    capped <- !is.null(fpl_max)
    in_f <- if (!capped) rep(TRUE, nrow(p)) else (!na_fpl & fpl <= fpl_max)
    scope <- kid & in_s & in_f
    # Rows NOT in scope, one reason each: unknown age; child in another state; child with NA FPL under an income cap; child above the cap.
    # Adults (age above age_max) are not children and are not counted here.
    oos <- list(na_age = na_age, other_state = kid & !in_s, na_fpl_capped = kid & in_s & capped & na_fpl, above_fpl_max = kid & in_s & capped & !na_fpl & !in_f)
    rules <- p$medicaid_chip_elig_rules %in% TRUE; hisim <- p$medicaid_chip_elig_hisim %in% TRUE
    st <- p$pe_immigration_status
    undoc <- st %in% "UNDOCUMENTED"
    # LPR child inside PolicyEngine's 5-year window (needs the CPS entry-year and citizenship columns; an error when lpr_bar = "keep" and they are absent).
    have_ent <- all(c("PEINUSYR", "PRCITSHP") %in% names(p))
    lpr5 <- if (have_ent) (st %in% "LEGAL_PERMANENT_RESIDENT") & p$PRCITSHP %in% 5L & p5_years_since_entry(p$PEINUSYR) < 5 else rep(FALSE, nrow(p))
    if (lpr_bar == "keep" && !have_ent) stop("p5_kids_all: lpr_bar = \"keep\" needs PEINUSYR and PRCITSHP in the person table.", call. = FALSE)
    already <- scope & rules
    rep_only <- scope & !rules & hisim
    cand <- scope & !rules & !hisim
    excl_ud <- cand & undoc & undocumented == "keep_pe"
    excl_lpr <- cand & !excl_ud & lpr5 & lpr_bar == "keep"
    new0 <- cand & !excl_ud & !excl_lpr
    list(fips = fips, kid = kid, scope = scope, oos = oos, already = already, rep_only = rep_only, cand = cand, excl_ud = excl_ud, excl_lpr = excl_lpr,
         new0 = new0, flip = new0, lpr5 = lpr5, have_ent = have_ent, fpl = fpl)
  }

  f <- function(p) {
    cl <- classify(p)
    i <- which(cl$flip)
    if (length(i)) p[i, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]
    p
  }

  attr(f, "describe") <- function(p) {
    cl <- classify(p)
    m <- function(i) p3_wsum_m(p, i)
    held <- p5_held_constant(p)
    i <- which(cl$flip); w <- p$wgt
    st <- tapply(w[i], p$GESTFIPS[i], sum); st <- if (length(st)) stats::setNames(as.numeric(st) / 1e6, names(fips_tab)[match(as.integer(names(st)), fips_tab)]) else numeric(0)
    bd <- tapply(w[i], p2_band(cl$fpl[i]), sum); bd <- if (length(bd)) stats::setNames(as.numeric(bd) / 1e6, names(bd)) else numeric(0)
    sb <- if (length(i)) { x <- data.frame(state = names(fips_tab)[match(p$GESTFIPS[i], fips_tab)], band = p2_band(cl$fpl[i]), w = w[i])
                           x <- stats::aggregate(w ~ state + band, data = x, FUN = sum); x$persons_m <- x$w / 1e6; x$w <- NULL; x } else NULL
    oo <- vapply(cl$oos, function(z) sum(z), numeric(1)); oom <- vapply(cl$oos, function(z) m(z), numeric(1))
    list(switch = "P5_kids", states = if (identical(states, "all")) "all" else states, n_states = length(cl$fips), age_max = age_max, fpl_max = fpl_max,
         undocumented = undocumented, lpr_bar = lpr_bar,
         children_in_scope_rows = sum(cl$scope), children_in_scope_m = m(cl$scope),
         children_out_of_scope_rows = oo, children_out_of_scope_m = oom,   # named: na_age, other_state, na_fpl_capped, above_fpl_max
         already_eligible_rows = sum(cl$already), already_eligible_m = m(cl$already),
         reporters_only_untouched_rows = sum(cl$rep_only), reporters_only_untouched_m = m(cl$rep_only),
         undocumented_excluded_rows = sum(cl$excl_ud), undocumented_excluded_m = m(cl$excl_ud),
         # LPR children inside the 5-year window among the candidates, flipped (override) or not (keep): the size of the OWNER 2 choice
         lpr_5yr_candidate_rows = sum(cl$cand & cl$lpr5 & !cl$excl_ud), lpr_5yr_candidate_m = m(cl$cand & cl$lpr5 & !cl$excl_ud), lpr_5yr_identifiable = cl$have_ent,
         lpr_5yr_excluded_rows = sum(cl$excl_lpr), lpr_5yr_excluded_m = m(cl$excl_lpr),
         newly_eligible_rows = sum(cl$new0), newly_eligible_m = m(cl$new0),
         affected_rows = length(i), affected_persons_m = m(cl$flip),
         affected_held_constant_rows = sum(cl$flip & held), affected_held_constant_m = m(cl$flip & held),
         by_state_m = st, by_fpl_band_m = bd, by_state_band = sb,
         note = "counts of affected children only; held-constant children are flagged but not moved by the model; no coverage outcome is computed")
  }
  f
}

# =============================================================================
# MediKids Stage 1 modifier, S. 5037 as written.
# Default-OFF: nothing calls it unless a scenario names it.
# Stage 1 = children 0-18 (A_AGE < 19), no income test, all states, undocumented INCLUDED, five-year bar waived (bill s. 2(e), new SSA 1903(v)(6) and
# PRWORA 402(b)(2)(H)). Sensitivity arms (fpl_max, states, undocumented = "keep_pe", lpr_bar = "keep") stay in p5_kids_all(), not here: they are not the bill.
# age_lt: EXCLUSIVE upper age (19 = Stage 1, 26 = the bill's full text). p5_kids_all takes the INCLUSIVE age_max, so age_max = age_lt - 1.
# Adds person columns (rows, pid and order unchanged; extra columns are ignored by the snapshot in R/16_scenario.R):
#   mk_new              newly eligible (hisim flag FALSE in the base, TRUE after the switch)
#   mk_fmap100_rules    in the new group and rules flag FALSE in the base: the 100 percent FMAP PROXY for "would not have been eligible under the State
#                       plan as of Jan 1 2025" (1905(ll)(2)); includes reporters-only. PolicyEngine's flag is 2026 rules, not Jan 1 2025 (flagged).
#   mk_fmap100_hisim    the same with the hisim flag: only the flipped rows (reporters-only treated as already eligible). The two bracket the ambiguity.
#   ptc_mk_keep         credit = "enrolled_only" only: new members keep PTC eligibility (IRC 36B(c)(2)(D)); read by cm_single_ptc_base_elig (singles) -
#                       see apply_patch_mk.py. NO effect on family HIUs (see p5_medikids_design.md section 2).
# =============================================================================
# Age is the CPS age at the March survey (A_AGE), not age on the coverage date; a child can be 18 at survey and 19 during the year. Same convention as p5_kids_all.
p5_medikids <- function(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "bar", stage2 = FALSE) {
  force(age_lt); force(undocumented); force(lpr_bar); force(credit); force(stage2)
  if (age_lt > 19 && !isTRUE(stage2)) stop("p5_medikids: age_lt > 19 needs stage2 = TRUE (the ECD cover and n_kids still hard-code 19; R/08_family_utility.R:46, R/07_family_data.R).", call. = FALSE)
  if (!(is.numeric(age_lt) && length(age_lt) == 1 && age_lt >= 1 && age_lt <= 26)) stop("age_lt must be a single number in [1, 26].", call. = FALSE)
  if (!credit %in% c("bar", "enrolled_only")) stop("credit must be \"bar\" (today's rule) or \"enrolled_only\" (IRC 36B(c)(2)(D)).", call. = FALSE)
  inner <- p5_kids_all(states = "all", age_max = as.integer(age_lt) - 1L, fpl_max = NULL, undocumented = undocumented, lpr_bar = lpr_bar)
  f <- function(p) {
    for (nm in c("A_AGE", "medicaid_chip_elig_rules", "medicaid_chip_elig_hisim"))
      if (!nm %in% names(p)) stop("p5_medikids: person table lacks column ", nm, call. = FALSE)
    base_h <- p$medicaid_chip_elig_hisim %in% TRUE; base_r <- p$medicaid_chip_elig_rules %in% TRUE
    kid <- !is.na(p$A_AGE) & p$A_AGE < age_lt
    p <- inner(p)
    new <- (p$medicaid_chip_elig_hisim %in% TRUE) & !base_h
    data.table::set(p, j = "mk_new", value = new)
    # Group (X) members the 100 percent FMAP could apply to: kid & (newly eligible | eligible in the base on either flag). Proxies for "would not have been eligible
    # under the State plan as of Jan 1 2025" (1905(ll)(2)):
    #   P2 (HEADLINE)  hisim flag FALSE in the base: the flipped rows only = mk_new.
    #   P1 (sensitivity) rules flag FALSE in the base: newly eligible plus ALL reporters-only children.
    #   P3             P2 plus reporters-only children who are UNDOCUMENTED: state-funded coverage plausibly taken over federally. Reported as its own line.
    undoc <- p$pe_immigration_status %in% "UNDOCUMENTED"
    data.table::set(p, j = "mk_fmap100_hisim", value = kid & new)                                  # P2
    data.table::set(p, j = "mk_fmap100_rules", value = kid & !base_r & (new | base_h))             # P1
    data.table::set(p, j = "mk_fmap100_p3", value = kid & ((new) | (base_h & !base_r & undoc)))    # P3
    # separate-CHIP reading (b): existing separate-CHIP enrollees (eligible in the base, pe_chip_eligible) would be "not eligible under the State plan under this title", priced at 100 percent: an UPPER bound (the
    # state CHIP program type is not in references/); used only by ledger_fmap100(chip_reading = "b"). Absent pe_chip_eligible = FALSE.
    data.table::set(p, j = "mk_fmap100_chip", value = kid & base_h & (if ("pe_chip_eligible" %in% names(p)) p$pe_chip_eligible %in% TRUE else FALSE))
    data.table::set(p, j = "ptc_mk_keep", value = new & credit == "enrolled_only")
    data.table::set(p, j = "mk_oop_1925", value = isTRUE(stage2) & !is.na(p$A_AGE) & p$A_AGE >= 19 & p$A_AGE < age_lt)   # Route S: Medicaid cost-sharing exemption mark (read only through cm_mcd_share, with scenario_spec$mcd_oop_1925)
    p
  }
  attr(f, "describe") <- function(p) {
    d <- attr(inner, "describe")(p)
    m <- function(i) sum(p$wgt[i]) / 1e6
    kid <- !is.na(p$A_AGE) & p$A_AGE < age_lt; base_h <- p$medicaid_chip_elig_hisim %in% TRUE; base_r <- p$medicaid_chip_elig_rules %in% TRUE
    # newly eligible = the INNER flip itself (so lpr_bar = "keep" and undocumented = "keep_pe" exclusions are honored; no re-derivation)
    pc <- inner(data.table::copy(p)); new <- (pc$medicaid_chip_elig_hisim %in% TRUE) & !base_h
    stopifnot(sum(new) == d$affected_rows)
    undoc <- p$pe_immigration_status %in% "UNDOCUMENTED"
    flag1 <- function(nm) if (nm %in% names(p)) p[[nm]] %in% 1 else rep(NA, nrow(p))
    esi <- flag1("cov_esi_adj"); ng <- flag1("cov_marketplace_adj") | flag1("cov_offmarket_adj") | flag1("cov_nongroup_adj")
    anycov <- flag1("cov_esi_adj") | flag1("cov_medicaid_adj") | flag1("cov_medicare_adj") | flag1("cov_marketplace_adj") | flag1("cov_offmarket_adj") | flag1("cov_nongroup_adj") | flag1("cov_other_adj")
    unins_flag <- !anycov                              # FLAG RULE: none of the cov_*_adj flags is 1 (printed beside the official count)
    # OFFICIAL: the base file's own column, uninsured = NOW_COV == 2 (base_file/R/02_coverage.R:45), when present; else the flag rule.
    unins <- if ("uninsured" %in% names(p)) p$uninsured %in% 1 else unins_flag
    esi_out <- flag1("cov_esi_out")
    chip <- if ("pe_chip_eligible" %in% names(p)) p$pe_chip_eligible %in% TRUE else rep(NA, nrow(p))
    st <- p$pe_immigration_status; st[is.na(st)] <- "NA"
    ro <- kid & !base_r & base_h                       # reporters-only children
    ro_tab <- tapply(p$wgt[ro], st[ro], sum) / 1e6
    band <- function(i) { fp <- p$pe_aca_magi_fpl_pct; c(le400 = m(i & !is.na(fp) & fp <= 400), gt400 = m(i & !is.na(fp) & fp > 400), na = m(i & is.na(fp))) }
    c(d, list(stage = if (age_lt <= 19) "Stage 1 (children 0-18)" else paste0("age_lt = ", age_lt), credit = credit, age_lt = age_lt,
              fmap100_P2_hisim_m = m(new), fmap100_P1_rules_m = m(kid & !base_r & (new | base_h)), fmap100_P3_m = m(new | (kid & base_h & !base_r & undoc)),
              reporters_only_m = m(ro), reporters_only_by_immigration_status_m = ro_tab,
              reporters_only_undocumented_m = m(ro & undoc),
              new_undocumented_m = m(new & undoc),
              new_with_base_esi_m = if (anyNA(esi)) NA_real_ else m(new & esi),
              # the forced-M exit is mechanical for ALL nongroup (08_family_utility.R:57-58 mB..mG AND oB..oG), so size on observed nongroup, any income
              new_observed_nongroup_m = if (anyNA(ng)) NA_real_ else m(new & ng),
              new_observed_nongroup_by_fpl_m = if (anyNA(ng)) NA else band(new & ng),
              # B1 population: every uninsured child 0-18 (definition above), newly vs previously eligible (previously = eligible on the hisim flag in the base)
              uninsured_kids_newly_eligible_m = m(new & unins), uninsured_kids_previously_eligible_m = m(kid & base_h & unins),
              uninsured_kids_not_in_group_m = m(kid & !new & !base_h & unins),
              b1_denominator = "PRE-REGISTERED B1 base: the FLAG rule (uninsured_kids_*_flagrule): model-consistent, because children with cov_medicaid_adj = 1 are already MCD in the model; the CPS-reported uninsured column is printed beside it",
              uninsured_cps_vs_flagrule_reason = "CPS-reported uninsured (NOW_COV == 2) minus the flag rule = children CPS reports uninsured but the base-file Medicaid adjustment marks cov_medicaid_adj = 1 (checked 2026-11-30: all of the gap, none with another adj flag)",
              uninsured_definition = if ("uninsured" %in% names(p)) "official: uninsured column (NOW_COV == 2)" else "flag rule (no uninsured column found)",
              # flag-rule counts beside the official ones, and the check on cov_esi_out (ESI through someone outside the household)
              flagrule_uninsured_kids_newly_eligible_m = m(new & unins_flag), flagrule_uninsured_kids_previously_eligible_m = m(kid & base_h & unins_flag),
              flagrule_uninsured_not_official_kids_m = m(kid & unins_flag & !unins), official_not_flagrule_kids_m = m(kid & unins & !unins_flag),
              flagrule_uninsured_with_cov_esi_out_kids_m = if (anyNA(esi_out)) NA_real_ else m(kid & unins_flag & esi_out),
              official_uninsured_with_cov_esi_out_kids_m = if (anyNA(esi_out)) NA_real_ else m(kid & unins & esi_out),
              # separate-CHIP reading: pe_chip_eligible is the only CHIP marker in the person file; program type (M-CHIP / separate / combination): not found in references/
              previously_eligible_chip_m = if (anyNA(chip)) NA_real_ else m(kid & base_h & chip),
              newly_eligible_chip_flag_m = if (anyNA(chip)) NA_real_ else m(new & chip)))
  }
  f
}
