# =============================================================================
# 17_switches.R   (NewPath Phase 3 prep; design: choice_model/output/p3_switch_design.md, decisions D42 in PROGRESS_PLAN.md)
# Eligibility switches as MODIFIER FUNCTIONS for score_policy() / build_scenario_state() (R/16_scenario.R):
#   p3_switch_a(): end the ACA adult-expansion eligibility in a state set (stylized clean repeal, unlike 61377's mix of state responses)
#   p3_switch_b(): P.L. 119-21 sec. 71119 work-requirement denial: removes Medicaid eligibility AND sets ptc_barred (the PTC, and so CSR, only;
#                  unsubsidized purchase stays open, a modeling ASSUMPTION pending the statute check)
#   p3_compose(): apply several modifiers in order (state sets must be disjoint)
# A modifier is function(p) -> p. It edits a COPY of the person table: medicaid_chip_elig_rules and medicaid_chip_elig_hisim (both, so the
# contract "rules implies hisim" holds) and, for Switch B, ptc_barred. Nothing else is touched. Every modifier carries a describe(p) function
# (p3_switch_describe) returning COUNTS of affected people only; no coverage outcome is computed anywhere in this file.
#
# Identification [code, see the design note]: expansion adults are rows with pe_medicaid_eligible and pe_medicaid_category == "ADULT"
# (PolicyEngine's adult expansion group, 42 CFR 435.119; PARENT is evaluated first, so parents under their state's parent limit are PARENT
# and keep eligibility). The model flags are base_file/R/09_medicaid_adjust.R:78-79 (rules = pe_medicaid_eligible | pe_chip_eligible;
# hisim = rules | cov_medicaid == 1). Reporters-only adults (hisim TRUE, rules FALSE) are untouched by default (D42 (1), a stated bound).
# Medicaid+ESI dual adults are held constant by the model (07:21-25, 03:92-95) and so are flagged but not moved; their count is logged (D42 (3)).
# =============================================================================

# Standard FIPS codes of the 50 states and DC (GESTFIPS in the person file; the test checks this table against the file).
p3_state_fips <- function() c(AL = 1L, AK = 2L, AZ = 4L, AR = 5L, CA = 6L, CO = 8L, CT = 9L, DE = 10L, DC = 11L, FL = 12L, GA = 13L, HI = 15L,
  ID = 16L, IL = 17L, IN = 18L, IA = 19L, KS = 20L, KY = 21L, LA = 22L, ME = 23L, MD = 24L, MA = 25L, MI = 26L, MN = 27L, MS = 28L, MO = 29L,
  MT = 30L, NE = 31L, NV = 32L, NH = 33L, NJ = 34L, NM = 35L, NY = 36L, NC = 37L, ND = 38L, OH = 39L, OK = 40L, OR = 41L, PA = 42L, RI = 44L,
  SC = 45L, SD = 46L, TN = 47L, TX = 48L, UT = 49L, VT = 50L, VA = 51L, WA = 53L, WV = 54L, WI = 55L, WY = 56L)

# Expansion-group adults: PolicyEngine category ADULT and rule-eligible (age 19-64 by the category's own age range).
p3_expansion_adult <- function(p) p$pe_medicaid_eligible %in% TRUE & p$pe_medicaid_category %in% "ADULT"

# Rows PolicyEngine treats as work-requirement applicable adults: ADULT or SECTION_1115_MEC_ADULT, rule-eligible, age 19-64
# (policyengine_us is_medicaid_work_requirement_applicable_adult and work_requirements/age_range.yaml).
p3_applicable_adult <- function(p) p$pe_medicaid_eligible %in% TRUE & p$pe_medicaid_category %in% c("ADULT", "SECTION_1115_MEC_ADULT") & p$A_AGE >= 19 & p$A_AGE <= 64

# State sets. "all_expansion": every jurisdiction with at least one expansion-group adult in the person file, MINUS Wisconsin (limit 100% FPL, not an ACA
# expansion; D42 (2)): 41 jurisdictions in the current file (CBO 61377 p. 2 counts 40 states and DC; the DC-inclusive data-derived set is the model's).
# "all_adult_group": every jurisdiction with any applicable adult, Wisconsin included (used by Switch B, which follows PolicyEngine's category rule).
p3_expansion_states <- function(p, include_wi = FALSE) {
  s <- sort(unique(p$GESTFIPS[p3_expansion_adult(p)]))
  if (!include_wi) s <- setdiff(s, 55L)
  s
}
p3_resolve_states <- function(p, states, adult_fun, default_set) {
  fips <- p3_state_fips()
  if (is.character(states) && length(states) == 1 && states %in% c("all_expansion", "all_adult_group")) {
    return(if (states == "all_expansion") p3_expansion_states(p) else sort(unique(p$GESTFIPS[adult_fun(p)])))
  }
  if (!is.character(states) || !length(states) || !all(states %in% names(fips))) stop("states must be \"", default_set, "\" or a vector of two-letter state codes (50 states and DC).", call. = FALSE)
  f <- unname(fips[states]); have <- unique(p$GESTFIPS[adult_fun(p)])
  none <- setdiff(f, have)
  if (length(none)) stop("No eligible adults to remove in: ", paste(names(fips)[match(none, fips)], collapse = ", "), " (nothing to repeal there).", call. = FALSE)
  sort(unique(f))
}

# A draw with a fixed seed that leaves the caller's RNG stream untouched.
p3_with_seed <- function(seed, expr) {
  old <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  set.seed(seed); on.exit(if (is.null(old)) rm(".Random.seed", envir = globalenv()) else assign(".Random.seed", old, envir = globalenv()))
  force(expr)
}

p3_wsum_m <- function(p, i) sum(p$wgt[i]) / 1e6
# Medicaid+ESI dual adults the model holds constant (adjusted coverage: both employer and Medicaid; build_singles 03:94, fm_member_held_constant 07:24).
p3_held_dual <- function(p) p$cov_esi_adj %in% 1 & p$cov_medicaid_adj %in% 1 & p$A_AGE >= 19

# ---- Switch A -----------------------------------------------------------------------------------------------------
# states: "all_expansion" (default) or postal codes; target_adult_share: NULL (the full set; the primary run) or a share in (0, 1]: the states are
# shuffled with a fixed seed and taken in that order until the cumulative WEIGHTED expansion-adult mass is closest to share x the total (at least one
# state), for the share-stability diagnostic at a 61377-like scale (D42 (8); the share is of expansion ADULTS, not of states); include_reporters_only (default FALSE): the optional
# sensitivity that also removes eligibility from reporters-only adults 19-64 (hisim TRUE, rules FALSE) in the state set.
p3_switch_a <- function(states = "all_expansion", target_adult_share = NULL, seed = 20261128L, include_reporters_only = FALSE) {
  force(states); force(target_adult_share); force(seed); force(include_reporters_only)
  if (!is.null(target_adult_share) && !(is.numeric(target_adult_share) && length(target_adult_share) == 1 && target_adult_share > 0 && target_adult_share <= 1))
    stop("target_adult_share must be NULL or a number in (0, 1].", call. = FALSE)
  select <- function(p) {
    fips <- p3_resolve_states(p, states, p3_expansion_adult, "all_expansion")
    if (!is.null(target_adult_share)) {
      ea <- p3_expansion_adult(p); w <- vapply(fips, function(g) sum(p$wgt[ea & p$GESTFIPS == g]), numeric(1))
      ord <- p3_with_seed(seed, sample.int(length(fips)))
      cum <- cumsum(w[ord]); k <- which.min(abs(cum - target_adult_share * sum(w)))
      fips <- sort(fips[ord[seq_len(k)]])
    }
    in_s <- p$GESTFIPS %in% fips
    exp_i <- which(p3_expansion_adult(p) & in_s)
    rep_i <- if (include_reporters_only) which(p$medicaid_chip_elig_hisim %in% TRUE & !(p$medicaid_chip_elig_rules %in% TRUE) & p$A_AGE >= 19 & p$A_AGE <= 64 & in_s) else integer(0)
    list(states = fips, expansion = exp_i, reporters_only = rep_i)
  }
  f <- function(p) {
    sel <- select(p)
    i <- c(sel$expansion, sel$reporters_only)
    if (length(i)) p[i, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); i <- c(sel$expansion, sel$reporters_only); fips <- p3_state_fips()
    list(switch = "A", states_fips = sel$states, states = names(fips)[match(sel$states, fips)], n_states = length(sel$states),
         target_adult_share = target_adult_share, seed = seed, include_reporters_only = include_reporters_only,
         expansion_rows = length(sel$expansion), expansion_persons_m = p3_wsum_m(p, sel$expansion),
         reporters_only_rows = length(sel$reporters_only), reporters_only_persons_m = p3_wsum_m(p, sel$reporters_only),
         affected_rows = length(i), affected_persons_m = p3_wsum_m(p, i),
         affected_reporting_medicaid_m = p3_wsum_m(p, i[p$cov_medicaid[i] %in% 1]), affected_adj_medicaid_m = p3_wsum_m(p, i[p$cov_medicaid_adj[i] %in% 1]),
         held_constant_dual_adults_rows = sum(p3_held_dual(p)[i]), held_constant_dual_adults_m = p3_wsum_m(p, i[p3_held_dual(p)[i]]),
         note = "counts of affected people only; held-constant dual adults are flagged but not moved by the model")
  }
  f
}

# ---- Switch B -----------------------------------------------------------------------------------------------------
# Applicable adults (PolicyEngine's rule) in the state set who FAIL an observable activity screen and have no observable exemption are the
# NON-COMPLIERS. PRIMARY run: procedural_ratio = 1: an equal weighted mass of PROCEDURAL losers is drawn at random (fixed seed) from the
# compliant or exempt applicable adults (the 61837 p. 6 composition, 2.9M / 2.8M; the headcount is NOT scaled to CBO, D42 (7)). DIAGNOSTIC run:
# procedural_ratio = 0 (screen only). The denied lose eligibility (rules and hisim FALSE) and get ptc_barred = TRUE.
# Activity screen (D42 (4); thresholds are arguments): monthly hours = weekly hours x 52 / 12 >= 80, or monthly earnings (PEARNVAL / 12) >= 80 x the
# federal minimum wage ($7.25, so $580). Weekly hours: A_USLHRS if >= 0; if -4 ("Hours vary", an EMPLOYED code, never zero hours) the first positive of
# last week's hours A_HRS1 (x 52 / 12), else last year's usual weekly hours x weeks worked (HRSWK x WKSWORK / 12); with neither usable the person is
# treated as working (not denied on hours); if -1 ("Not in universe") the test is monthly earnings, or last year's HRSWK x WKSWORK / 12, or A_HRS1 x 52 / 12.
# HRSWK is usual weekly hours in the weeks worked LAST YEAR (universe WKSWORK > 0), A_HRS1 is hours LAST WEEK, so HRSWK is never annualized at 52 weeks. Observable exemptions: disability (PRDISFLG == 1 or PEMLR == 6), Medicare (cov_medicare), a parent of a child aged 13 or
# under in the tax unit (tu_id), a caretaker of a disabled dependent in the tax unit. NOT modeled: students, IHS/AI-AN, veterans, pregnancy/postpartum,
# medically frail, treatment programs, incarceration, hardship exceptions, monthly dynamics, state timing options, ex parte verification.
p3_switch_b <- function(states = "all_adult_group", procedural_ratio = 1, seed = 20261128L, min_hours = 80, min_wage = 7.25, dependent_age_limit = 13L) {
  force(states); force(procedural_ratio); force(seed)
  if (!(is.numeric(procedural_ratio) && length(procedural_ratio) == 1 && procedural_ratio >= 0)) stop("procedural_ratio must be a number >= 0 (0 = screen only).", call. = FALSE)
  screen <- function(p) {
    fips <- p3_resolve_states(p, states, p3_applicable_adult, "all_adult_group")
    app <- which(p3_applicable_adult(p) & p$GESTFIPS %in% fips)
    q <- p[app]
    u <- q$A_USLHRS; u[is.na(u)] <- -1
    z <- function(x) { x <- as.numeric(x); x[is.na(x)] <- 0; x }                          # missing treated as no usable hours
    a1 <- z(q$A_HRS1); hy <- z(q$HRSWK) * z(q$WKSWORK) / 12                               # monthly hours: last week x 52/12; last year's usual weekly hours x weeks worked/12
    mh <- rep(NA_real_, nrow(q))                                                          # monthly hours; NA = none usable
    mh[u >= 0] <- u[u >= 0] * 52 / 12
    i4 <- which(u == -4); mh[i4] <- ifelse(a1[i4] > 0, a1[i4] * 52 / 12, ifelse(hy[i4] > 0, hy[i4], NA_real_))   # -4: employed; no usable hours stays NA (not denied on hours)
    earn_m <- pmax(q$PEARNVAL, 0) / 12
    meets_income <- earn_m >= min_hours * min_wage
    hours_ok <- !is.na(mh) & mh >= min_hours
    ok <- ifelse(u >= 0, hours_ok | meets_income,
          ifelse(u == -4, ifelse(is.na(mh), TRUE, hours_ok | meets_income),
                 meets_income | hy >= min_hours | a1 * 52 / 12 >= min_hours))           # -1 and other codes: earnings, last year's hours, or last week's hours
    # exemptions observable in the file
    tu_kid <- p$tu_id[p$A_AGE <= dependent_age_limit]; tu_dis_dep <- p$tu_id[p$dep_child %in% TRUE & p$PRDISFLG %in% 1]
    exempt <- q$PRDISFLG %in% 1 | q$PEMLR %in% 6 | q$cov_medicare %in% 1 | (!(q$dep_child %in% TRUE) & q$tu_id %in% tu_kid) | q$tu_id %in% tu_dis_dep
    noncomp <- !ok & !exempt
    list(states = fips, app = app, noncomplier = app[noncomp], compliant_or_exempt = app[!noncomp], exempt = app[exempt], meets = app[ok])
  }
  select <- function(p) {
    sc <- screen(p); chosen <- integer(0)
    target <- procedural_ratio * sum(p$wgt[sc$noncomplier])
    if (target > 0 && length(sc$compliant_or_exempt)) {
      ci <- sc$compliant_or_exempt; ord <- ci[p3_with_seed(seed, sample.int(length(ci)))]
      cum <- cumsum(p$wgt[ord]); k <- which.min(abs(cum - target))
      chosen <- ord[seq_len(k)]
    }
    c(sc, list(procedural = chosen, denied = c(sc$noncomplier, chosen), target_m = target / 1e6))
  }
  f <- function(p) {
    sel <- select(p)
    if (!"ptc_barred" %in% names(p)) p[, ptc_barred := FALSE]
    if (length(sel$denied)) p[sel$denied, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE, ptc_barred = TRUE)]
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); fips <- p3_state_fips(); hd <- p3_held_dual(p)
    list(switch = "B", states_fips = sel$states, states = names(fips)[match(sel$states, fips)], n_states = length(sel$states),
         procedural_ratio = procedural_ratio, seed = seed,
         applicable_rows = length(sel$app), applicable_persons_m = p3_wsum_m(p, sel$app),
         noncomplier_rows = length(sel$noncomplier), noncomplier_persons_m = p3_wsum_m(p, sel$noncomplier),
         procedural_rows = length(sel$procedural), procedural_persons_m = p3_wsum_m(p, sel$procedural), procedural_target_m = sel$target_m,
         denied_rows = length(sel$denied), denied_persons_m = p3_wsum_m(p, sel$denied),
         exempt_rows = length(sel$exempt), exempt_persons_m = p3_wsum_m(p, sel$exempt),
         held_constant_dual_adults_rows = sum(hd[sel$denied]), held_constant_dual_adults_m = p3_wsum_m(p, sel$denied[hd[sel$denied]]),
         note = "counts of affected people only; the headcount is not scaled to CBO; held-constant dual adults are flagged but not moved by the model")
  }
  f
}

# ---- Composition and description -------------------------------------------------------------------------------------
p3_compose <- function(...) {
  mods <- list(...)
  f <- function(p) {
    sets <- lapply(mods, function(m) attr(m, "describe")(p)$states_fips)
    if (length(sets) > 1 && anyDuplicated(unlist(sets))) stop("p3_compose: the modifiers' state sets overlap (a person would be processed twice).", call. = FALSE)
    for (m in mods) p <- m(p); p
  }
  attr(f, "describe") <- function(p) {
    d <- lapply(mods, function(m) attr(m, "describe")(p))
    sets <- lapply(d, `[[`, "states_fips")
    if (length(sets) > 1 && anyDuplicated(unlist(sets))) stop("p3_compose: the modifiers' state sets overlap (a person would be processed twice).", call. = FALSE)
    d
  }
  f
}
p3_switch_describe <- function(modifier, p) {
  d <- attr(modifier, "describe"); if (is.null(d)) stop("Not a Phase 3 switch modifier.", call. = FALSE); d(p)
}
