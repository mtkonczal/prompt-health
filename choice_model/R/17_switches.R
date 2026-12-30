# =============================================================================
# 17_switches.R
# Eligibility switches as MODIFIER FUNCTIONS for score_policy() / build_scenario_state() (R/16_scenario.R):
#   p3_switch_b(): P.L. 119-21 sec. 71119 work-requirement denial: removes Medicaid eligibility AND sets ptc_barred (the PTC, and so CSR, only;
#                  unsubsidized purchase stays open, a modeling ASSUMPTION pending the statute check)
# A modifier is function(p) -> p. It changes the table it is given, so pass a copy unless the table was just read. It edits medicaid_chip_elig_rules and medicaid_chip_elig_hisim (both, so the
# contract "rules implies hisim" holds) and, for Switch B, ptc_barred. Nothing else is touched. Every modifier carries a describe(p) function
# (p3_switch_describe) returning COUNTS of affected people only; no coverage outcome is computed anywhere in this file.
#
# Identification [code, see the design note]: expansion adults are rows with pe_medicaid_eligible and pe_medicaid_category == "ADULT"
# (PolicyEngine's adult expansion group, 42 CFR 435.119; PARENT is evaluated first, so parents under their state's parent limit are PARENT
# and keep eligibility). The model flags are base_file/R/09_medicaid_adjust.R:78-79 (rules = pe_medicaid_eligible | pe_chip_eligible;
# hisim = rules | cov_medicaid == 1). Reporters-only adults (hisim TRUE, rules FALSE) are untouched by default.
# Medicaid+ESI dual adults are held constant by the model (07:21-25, 03:92-95) and so are flagged but not moved; their count is logged.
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
# expansion): 41 jurisdictions in the current file (CBO 61377 p. 2 counts 40 states and DC; the DC-inclusive data-derived set is the model's).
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

# One uniform per person, drawn for the whole file in pid order. A lottery that ranks people by it keeps the same winners when the pool changes a little.
p3_person_u <- function(pid, seed) { u <- numeric(length(pid)); u[order(pid)] <- p3_with_seed(seed, stats::runif(length(pid))); u }
p3_wsum_m <- function(p, i) sum(p$wgt[i]) / 1e6
# Medicaid+ESI dual adults the model holds constant (adjusted coverage: both employer and Medicaid; build_singles 03:94, fm_member_held_constant 07:24).
p3_held_dual <- function(p) p$cov_esi_adj %in% 1 & p$cov_medicaid_adj %in% 1 & p$A_AGE >= 19


# Columns the population file lacks, read from the raw survey file and matched to p's rows.
p3_raw_columns <- function(p, cols, option, file = "data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv") {
  if (!file.exists(file)) stop(option, " = TRUE needs the raw survey file: ", file, call. = FALSE)
  r <- data.table::fread(file, select = c("PH_SEQ", "PPPOS", cols)); m <- match(paste(p$PH_SEQ, p$PPPOS), paste(r$PH_SEQ, r$PPPOS))
  if (anyNA(m)) stop(option, " = TRUE: ", sum(is.na(m)), " people aren't in the raw survey file.", call. = FALSE)
  r[m, cols, with = FALSE]
}
# Lives in a unit that got SNAP at any time last year.
p3_snap_unit <- function(p) p3_raw_columns(p, "SPM_SNAPSUB", "snap")$SPM_SNAPSUB > 0
# Health signs of medical frailty: a health problem or disability that prevents or limits work (DIS_HP), didn't work last year because ill or disabled (RSNNOTW), or
# poor health (HEA). The survey has no diagnoses, so this can miss frail people and count people a state wouldn't.
p3_frail <- function(p, raw = p3_raw_columns(p, c("DIS_HP", "RSNNOTW"), "frailty")) raw$DIS_HP %in% 1 | raw$RSNNOTW %in% 1 | p$HEA %in% 5
# Subject to a SNAP work rule: 7 U.S.C. 2015(d) at ages 16 to 59, or the time limit in 2015(o) as amended by P.L. 119-21 sec. 10102 at 60 to 64. Exempt from both:
# disability, a child under 6, school at least half time, 30 hours a week or the equivalent pay, unemployed and drawing benefits. Exempt from the time limit only: a child
# under 14, Indian Health Service coverage. Care of an incapacitated person isn't observed. school and child_rule follow the settings of p3_switch_b(): the survey can't see
# half time, so "any" counts part-time students and the others count full-time students only. Hours that vary use last week's, else last year's average, as in the main screen.
p3_snap_work_rule <- function(p, school = "full_time", child_rule = "tax_unit") {
  own <- if (child_rule == "caretakers") p$status_on_tax_return %in% c("head", "spouse") else TRUE
  kid <- function(age) (p$tu_id %in% p$tu_id[p$A_AGE <= age] & own) | p$pid %in% unlist(p[A_AGE <= age, .(par1_pid, par2_pid)])
  hrs <- p$A_USLHRS; v <- which(hrs == -4); last <- p$HRSWK[v] * p$WKSWORK[v] / 52; hrs[v] <- ifelse(p$A_HRS1[v] %in% 1:168, p$A_HRS1[v], ifelse(last %in% NA, 0, last))
  exempt <- p$PRDISFLG %in% 1 | p$PEMLR %in% 6 | kid(5) | (p$A_ENRLW %in% 1 & (school == "any" | p$A_FTPT %in% 1)) | hrs >= 30 | p$PEARNVAL >= 30 * 7.25 * 52 | (p$PEMLR %in% 3:4 & p$UC_VAL > 0)
  !(exempt %in% TRUE) & ((p$A_AGE >= 16 & p$A_AGE <= 59) | (p$A_AGE >= 60 & p$A_AGE <= 64 & !kid(13) & !(p$NOW_IHSFLG %in% 1)))
}

# ---- Switch B -----------------------------------------------------------------------------------------------------
# Applicable adults (PolicyEngine's rule) in the state set who FAIL an observable activity screen and have no observable exemption are the
# NON-COMPLIERS. PRIMARY run: procedural_ratio = 1: an equal weighted mass of PROCEDURAL losers is drawn at random (fixed seed) from the
# compliant or exempt applicable adults (the 61837 p. 6 composition, 2.9M / 2.8M; the headcount is NOT scaled to CBO). DIAGNOSTIC run:
# procedural_ratio = 0 (screen only). The denied lose eligibility (rules and hisim FALSE) and get ptc_barred = TRUE.
# Activity screen: monthly hours = weekly hours x 52 / 12 >= 80, or monthly earnings (PEARNVAL / 12) >= 80 x the
# federal minimum wage ($7.25, so $580). Weekly hours: A_USLHRS if >= 0; if -4 ("Hours vary", an EMPLOYED code, never zero hours) the first positive of
# last week's hours A_HRS1 (x 52 / 12), else last year's usual weekly hours x weeks worked (HRSWK x WKSWORK / 12); with neither usable the person is
# treated as working (not denied on hours); if -1 ("Not in universe") the test is monthly earnings, or last year's HRSWK x WKSWORK / 12, or A_HRS1 x 52 / 12.
# HRSWK is usual weekly hours in the weeks worked LAST YEAR (universe WKSWORK > 0), A_HRS1 is hours LAST WEEK, so HRSWK is never annualized at 52 weeks. Observable exemptions: disability (PRDISFLG == 1 or PEMLR == 6), Medicare (cov_medicare), a parent of a child aged 13 or
# under in the tax unit (tu_id), a caretaker of a disabled dependent in the tax unit. NOT modeled (but see the corrections below): students, IHS/AI-AN, veterans, pregnancy/postpartum,
# medically frail, treatment programs, incarceration, hardship exceptions, monthly dynamics, state timing options, ex parte verification.
#
# Corrections, all off by default (P.L. 119-21 sec. 71119; 42 CFR 435.550 to 435.558, 91 FR 33348). Each changes who fails the screen:
#   school            "full_time": enrolled full time in high school or college complies; "any": part time too (the survey can't see half time; asked to age 54).
#   household_income  "tax_unit": tax-unit Medicaid income (pe_medicaid_magi_tu, nominal 2025 dollars, like PEARNVAL) of at least $580 a month complies. Too
#                     generous for people claimed by someone whose Medicaid household they aren't in. "person": their own Medicaid household
#                     (42 CFR 435.603). The file holds that income as a share of the 2026 guideline, so $6,960 is divided by the same guideline (one person, by state),
#                     which undoes the division: the dollars are the same as in "tax_unit". A lower bound, since a larger household needs a smaller share.
#   snap              TRUE: people in a SNAP unit who are subject to a SNAP work rule are excluded. Receipt is any time last year, so this is an upper bound.
#                     Reads the raw survey file, which isn't part of the public download.
#   indian_health     TRUE: people with Indian Health Service coverage are excluded. The legal test is wider (tribal members and others), so this is a lower bound.
#   frailty           TRUE: people with health signs of medical frailty (p3_frail above) are excluded. A sensitivity. Reads the raw survey file.
#   caregivers        "parents": parents of a child aged 13 or under anywhere in the household; "household": also anyone living with a disabled person
#                     (caregiving isn't observed, so an upper bound).
#   child_rule        "caretakers": an adult claimed as a dependent is no longer exempt because of a child who isn't theirs. This adds failures.
#   credit_bar        "not_marketplace": people who lose eligibility, aren't on Medicaid and have Marketplace coverage in the base file keep their credits.
#                     The law is unclear for them, so this is the other bound, not a correction.
# paperwork: "ratio" (default) draws one paperwork loss per failure, so it moves with the switches. "today" keeps the people drawn with every switch off,
# less any who now fail the screen; people the switches restore face no paperwork loss. "rate" loses the share paperwork_rate of everyone who qualifies (meets
# the screen or is exempt), whatever the number of failures, drawn separately among people on and off Medicaid so each group's rate is right.
# Everyone has one fixed random rank, so draws don't reshuffle, and a higher rate only adds people. Evidence supports about 2% to 21%, with no central case.
p3_switch_b <- function(states = "all_adult_group", procedural_ratio = 1, seed = 20261128L, min_hours = 80, min_wage = 7.25, dependent_age_limit = 13L,
                        school = c("none", "full_time", "any"), household_income = c("none", "tax_unit", "person"), snap = FALSE, indian_health = FALSE, frailty = FALSE, caregivers = c("none", "parents", "household"),
                        child_rule = c("tax_unit", "caretakers"), paperwork = c("ratio", "today", "rate"), paperwork_rate = NULL, credit_bar = c("all", "not_marketplace")) {
  school <- match.arg(school); household_income <- match.arg(household_income); caregivers <- match.arg(caregivers); child_rule <- match.arg(child_rule); paperwork <- match.arg(paperwork); credit_bar <- match.arg(credit_bar)
  if (!isTRUE(snap) && !isFALSE(snap)) stop("snap must be TRUE or FALSE.", call. = FALSE)
  if (!isTRUE(indian_health) && !isFALSE(indian_health)) stop("indian_health must be TRUE or FALSE.", call. = FALSE)
  if (!isTRUE(frailty) && !isFALSE(frailty)) stop("frailty must be TRUE or FALSE.", call. = FALSE)
  if (paperwork == "rate" && !(is.numeric(paperwork_rate) && length(paperwork_rate) == 1 && is.finite(paperwork_rate) && paperwork_rate >= 0 && paperwork_rate <= 1)) stop("paperwork = \"rate\" needs paperwork_rate, a number from 0 to 1.", call. = FALSE)
  if (paperwork != "rate" && !is.null(paperwork_rate)) stop("paperwork_rate needs paperwork = \"rate\".", call. = FALSE)
  corrected <- school != "none" || household_income != "none" || snap || indian_health || frailty || caregivers != "none" || child_rule != "tax_unit"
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
  # The corrections, applied to today's screen: who no longer fails, and who fails now.
  correct <- function(p, sc) {
    if (!corrected) return(c(sc, list(restored = integer(0), added = integer(0))))
    i <- sc$app; q <- p[i]; ok <- rep(FALSE, length(i)); dis <- p$PRDISFLG %in% 1 | p$PEMLR %in% 6
    own_kid <- function(age) q$pid %in% unlist(p[A_AGE <= age, .(par1_pid, par2_pid)])                       # parent of a child in the household
    if (school != "none") ok <- ok | (q$A_ENRLW %in% 1 & (school == "any" | q$A_FTPT %in% 1))
    if (household_income == "tax_unit") ok <- ok | (q$pe_medicaid_magi_tu / 12 >= min_hours * min_wage) %in% TRUE
    if (household_income == "person") ok <- ok | (q$pe_medicaid_income_level >= 12 * min_hours * min_wage / c(19950, 18360, 15960)[match(q$GESTFIPS, c(2L, 15L), nomatch = 3L)]) %in% TRUE   # 2026 guidelines: Alaska, Hawaii, other states
    complies <- ok
    if (snap) ok <- ok | (p3_snap_unit(p)[i] & p3_snap_work_rule(p, school, child_rule)[i])
    if (indian_health) ok <- ok | q$NOW_IHSFLG %in% 1
    if (frailty) ok <- ok | p3_frail(p)[i]
    if (caregivers != "none") ok <- ok | own_kid(dependent_age_limit)
    if (caregivers == "household") { n_dis <- tapply(dis, p$PH_SEQ, sum); ok <- ok | n_dis[as.character(q$PH_SEQ)] > dis[i] }
    added <- integer(0)
    if (child_rule == "caretakers") {
      only_kid <- !(i %in% sc$meets) & !dis[i] & !(q$cov_medicare %in% 1) & i %in% sc$exempt & !(q$tu_id %in% p$tu_id[p$dep_child %in% TRUE & p$PRDISFLG %in% 1])
      added <- i[only_kid & !(q$status_on_tax_return %in% c("head", "spouse")) & !own_kid(dependent_age_limit) & !ok]
    }
    fails <- sort(c(i[i %in% sc$noncomplier & !ok], added))
    list(states = sc$states, app = i, noncomplier = fails, compliant_or_exempt = setdiff(i, fails), exempt = sort(union(setdiff(sc$exempt, added), i[ok & !complies])), meets = sort(union(sc$meets, i[complies])),
         restored = setdiff(sc$noncomplier, fails), added = added)
  }
  take <- function(p, ord, target) if (target > 0 && length(ord)) ord[seq_len(which.min(abs(c(0, cumsum(p$wgt[ord])) - target)) - 1L)] else integer(0)
  select <- function(p) {
    sc0 <- screen(p); ci <- sc0$compliant_or_exempt; target <- procedural_ratio * sum(p$wgt[sc0$noncomplier])
    rank <- p3_person_u(p$pid, seed); ord <- ci[order(rank[ci])]
    chosen <- take(p, ord, target); sc <- correct(p, sc0)
    if (corrected && paperwork == "today") chosen <- setdiff(chosen, sc$noncomplier)
    if (paperwork == "rate" || (corrected && paperwork == "ratio")) {
      # Everyone keeps their own rank, including people the corrections add to the pool.
      pool <- sc$compliant_or_exempt[order(rank[sc$compliant_or_exempt])]
      if (paperwork == "ratio") {
        target <- procedural_ratio * sum(p$wgt[sc$noncomplier]); chosen <- take(p, pool, target)
      } else {
        on <- p$cov_medicaid_adj[pool] %in% 1; target <- paperwork_rate * sum(p$wgt[pool])
        chosen <- c(take(p, pool[on], paperwork_rate * sum(p$wgt[pool[on]])), take(p, pool[!on], paperwork_rate * sum(p$wgt[pool[!on]])))
      }
    }
    c(sc, list(procedural = chosen, denied = c(sc$noncomplier, chosen), target_m = target / 1e6))
  }
  keep_credit <- function(p, i) if (credit_bar == "all") integer(0) else i[!(p$cov_medicaid_adj[i] %in% 1) & p$cov_marketplace_adj[i] %in% 1]
  f <- function(p) {
    sel <- select(p)
    if (!"ptc_barred" %in% names(p)) p[, ptc_barred := FALSE]
    if (length(sel$denied)) p[sel$denied, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
    if (length(b <- setdiff(sel$denied, keep_credit(p, sel$denied)))) p[b, ptc_barred := TRUE]
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); fips <- p3_state_fips(); hd <- p3_held_dual(p)
    list(switch = "B", states_fips = sel$states, states = names(fips)[match(sel$states, fips)], n_states = length(sel$states),
         procedural_ratio = procedural_ratio, seed = seed,
         corrections = list(school = school, household_income = household_income, snap = snap, indian_health = indian_health, frailty = frailty, caregivers = caregivers, child_rule = child_rule, paperwork = paperwork, paperwork_rate = paperwork_rate, credit_bar = credit_bar),
         keeps_credit_rows = length(keep_credit(p, sel$denied)), keeps_credit_persons_m = p3_wsum_m(p, keep_credit(p, sel$denied)),
         restored_rows = length(sel$restored), restored_persons_m = p3_wsum_m(p, sel$restored), added_rows = length(sel$added), added_persons_m = p3_wsum_m(p, sel$added),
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

# ---- Description -------------------------------------------------------------------------------------
p3_switch_describe <- function(modifier, p) {
  d <- attr(modifier, "describe"); if (is.null(d)) stop("Not an eligibility change from this file.", call. = FALSE); d(p)
}

# End the Medicaid expansion in every state that has one. People the model holds constant are not affected. Used by comparisons, not a policy score.
p3_end_expansion <- function(p) {
  i <- which(p3_expansion_adult(p) & p$GESTFIPS %in% p3_expansion_states(p))
  p[i, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
  p
}
