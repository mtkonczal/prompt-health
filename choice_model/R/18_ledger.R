# =============================================================================
# 18_ledger.R
# ACCOUNTING ONLY. Nothing here changes a coverage number: every function reads the model objects and never modifies them (no `:=`, no
# `set*` on S, F or the evaluations, no random draws). score_policy() attaches the result as $ledger.
#
#   ledger_fiscal(cy_t, cy_prev)              (d) calendar-to-fiscal converter, 0.75 CY_t + 0.25 CY_{t-1}
#   ledger_ptc_split(...)                     (a) gross PTC split into refundable outlays and revenue reductions
#   ledger_medicaid(...)                      (b) federal Medicaid/CHIP outlays by eligibility group
#   ledger_esi_offset(...)                    (c) JCT-style ESI tax-exclusion offset, a SEPARATELY LABELED line
#   ledger_compute(...)                       all of the above for a scored scenario and its base
# Units: billions of dollars per year; deficit-increasing numbers are positive. Persons in millions.
#
# CONSTANTS AND SOURCES (every number below is in a local file; paths are relative to the repository root. The PDFs under references/ are
# git-ignored, so the text extracts are cited; PDF page numbers are those of the original document):
#   LEDGER_A1  CBO 62539 Table A-1 (references/text_extracts/2026-07_62539_federal_subsidies_2026-2036.txt, "Table A-1", printed p. 20):
#              FY2026 federal outlays by Medicaid/CHIP group, $B. Note c: medical services for full-benefit enrollees only.
#   LEDGER_A2  CBO 62539 Table A-2 (same file, printed p. 22, PDF p. 26): average monthly enrollment, millions, CY2025 and CY2026. Note d: full-benefit
#              enrollees only, people enrolled in two states counted once. SAME population definition as Table A-1 (A-1 note c), which is
#              why the pair is used: federal outlays per enrollee = A-1 outlays / A-2 enrollment, nothing mixed from another source.
#   LEDGER_FMAP  CBO 62539 p. 12 text (same file, "Enrollment and Federal Spending, by Eligibility Category"): federal share fixed at 90
#              percent for adults made eligible by the ACA; "about 60 percent" on average for other Medicaid; CHIP "roughly 70 percent".
#              (Superseded when prm$ledger_state_fmap = TRUE, as in calibration L: ledger_state_fmap() reads choice_model/data/state_fmap_2026.csv.)
#              STATE-SPECIFIC regular FMAPs are NOT in references/ or data/raw/ (no source), so none are used: A-1 outlays are already
#              federal dollars, so the per-enrollee federal figure needs no FMAP. The FMAPs here only back out total (federal + state)
#              spending as a memo. A state-targeted scenario (Switch A) is therefore costed at the NATIONAL average federal outlay per
#              enrollee of its group (flagged).
#   LEDGER_KFF KFF Employer Health Benefits Survey 2025, Summary of Findings (references/external/kff_ehbs_2025/
#              Employer-Health-Benefits-Survey-2025-Annual-Survey-Summary-of-Findings.pdf): p. 2 average annual premium, single $9,325 and
#              family $26,993; p. 4 average worker contribution, single $1,440 and family $6,850. Employer-paid = total - worker.
#   LEDGER_FICA  employer FICA 7.65 percent (the brief's rate; no local text in references/ states the statutory employer rate). In-repo
#              evidence for the EMPLOYEE side, which the employer side equals by statute: data/processed/base_file/asec2026_persons_v4.rds
#              pe_employee_payroll_tax_person / pe_wages = 0.0765 for earners under the Social Security wage cap (checked in
#              choice_model/tests/test_federal_ledger.R). The taxable-wage cap is NOT modeled for the employer side (flagged).
#   PTC split rule: CBO 53826 p. 17 (references/text_extracts/2018-05_53826_federal_subsidies_2018-2028.txt, "Outlays of $624 billion and a
#              reduction in revenues of $79 billion for premium tax credits ... because they are refundable, they can reduce individuals' tax
#              liability below zero, resulting in outlays") and CBO 60437 p. 4 ("some of the increased premium tax credit would offset
#              enrollees' tax liabilities", a $164 billion revenue decrease against $250 billion in outlays). RULE USED: for each tax unit the
#              credit first offsets income tax liability (a REVENUE reduction) and only the excess over liability is an OUTLAY. Liability =
#              pe_fed_income_tax_before_refundable (PolicyEngine, after nonrefundable credits, before EITC / refundable CTC / PTC).
#              ORDERING CAVEAT: the PTC is given first claim on the whole liability; where the EITC or refundable CTC is ordered ahead of
#              it the true revenue share is lower (not modeled; the person file has no credit ordering). Flagged.
# =============================================================================

LEDGER_A1 <- data.frame(
  group = c("aca_adult", "adult_other", "child", "disabled", "aged65", "chip"),
  label = c("Adults made eligible by the ACA", "Adults otherwise eligible", "Children in Medicaid", "Blind and disabled people", "Adults 65 or older", "CHIP"),
  fed_outlay_fy2026_B = c(153, 73, 88, 197, 131, 25),            # CBO 62539 Table A-1, FY2026 column (subtotal printed 668; the six rows sum to 667, rounding)
  enroll_cy2025_m = c(15.5, 14.0, 30.2, 7.5, 6.0, 7.3),           # CBO 62539 Table A-2, CY2025 column
  enroll_cy2026_m = c(15.3, 14.3, 29.9, 7.6, 6.2, 7.3),           # CBO 62539 Table A-2, CY2026 column
  fmap = c(0.90, 0.60, 0.60, 0.60, 0.60, 0.70),                   # CBO 62539 p. 12: 90 / about 60 / roughly 70
  stringsAsFactors = FALSE)
LEDGER_A1_SUBTOTAL_B <- 668                                        # printed subtotal, Table A-1 FY2026
LEDGER_KFF <- list(single_total = 9325, family_total = 26993, single_worker = 1440, family_worker = 6850)
LEDGER_ESI_GROWTH_2026 <- 1.06  # only for callers that pass no settings; scores use esi_prem_growth_2026 from settings.R
LEDGER_FICA_RATE <- 0.0765
LEDGER_OASDI_RATE <- 0.062      # Social Security (off-budget) payroll tax rate, each side
LEDGER_HI_RATE <- 0.0145        # Medicare Hospital Insurance (on-budget) payroll tax rate, each side
LEDGER_OASDI_CAP_2026 <- 184500 # 2026 OASDI taxable maximum (SSA projection / 2025 $176,100 indexed)
LEDGER_PE_OASDI_CAP_2025 <- 176100 # PolicyEngine run_pe.py tax-year (2025) OASDI taxable max
LEDGER_PE_MTR_STEP <- 100       # PolicyEngine run_pe.py forward wage step ($100)
LEDGER_MTR_CLIP <- c(0, 0.5)    # the model's own clip of pe_fed_payroll_mtr_wages (R/03_singles_data.R:115, R/07_family_data.R:41)
# Empirical MEPS-calibrated hs_mean ratio (ages 19-25 $7,863 / ages 19-64 $14,464) in asec2026_persons_v4.rds.
# Used when prm$ledger_age_19_25_ratio is set (default NA_real_ = OFF, bit-identical).
LEDGER_AGE_19_25_RATIO_MEPS <- 0.5437
# State CHIP separate-program share by state FIPS (used only when chip_reading = "state"):
#   0.00 = Medicaid-expansion CHIP only (AK 2, DC 11, HI 15, MD 24, MN 27, NE 31, NH 33, NM 35, OH 39, OK 40, RI 44, SC 45, SD 46, VT 50, WI 55)
#   1.00 = Separate CHIP only (CT 9, WA 53)
#   0.45 = Combination states (remaining 34 states; national combination-state separate-CHIP enrollment share proxy, MACPAC/CMS)
LEDGER_CHIP_SEP_SHARE <- stats::setNames(rep(0.45, 51L), c(
  "1","2","4","5","6","8","9","10","11","12","13","15","16","17","18","19","20","21","22","23",
  "24","25","26","27","28","29","30","31","32","33","34","35","36","37","38","39","40","41","42","44",
  "45","46","47","48","49","50","51","53","54","55","56"))
LEDGER_CHIP_SEP_SHARE[c("2","11","15","24","27","31","33","35","39","40","44","45","46","50","55")] <- 0
LEDGER_CHIP_SEP_SHARE[c("9","53")] <- 1

# ---- (d) calendar to fiscal --------------------------------------------------------------------------------------
# FY(t) runs October t-1 to September t: three months of calendar year t-1 and nine months of calendar year t.
# cy_t, cy_prev: numbers (or vectors of equal length) in the same units. A policy that starts on 1 January of year t has cy_prev = 0.
ledger_fiscal <- function(cy_t, cy_prev) {
  if (length(cy_t) != length(cy_prev)) stop("ledger_fiscal: cy_t and cy_prev must have the same length.", call. = FALSE)
  0.75 * cy_t + 0.25 * cy_prev
}

# ---- (a) PTC split -----------------------------------------------------------------------------------------------
# Revenue part of a credit: the credit up to the unit's income tax liability. Elementwise; credit and liability recycle like pmin().
ledger_rev_part <- function(cred, liab) pmin(cred, pmax(liab, 0))

# The two pieces of proj_ptc_full() (R/14_ptc_full.R) re-run with a liability argument. They are the SAME arithmetic, so that
# total = proj_ptc_full()$B to rounding, and the revenue part is the same sum with each alternative's credit capped at liability.
# Returns c(total, rev) in dollars, annual.
ledger_ptcf_s <- function(S, ev, wt, liab) {
  d <- S$d; sp <- ev$sp; mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  cred <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
  crev <- ledger_rev_part(cred, liab)
  if (!is.null(ev$Pi)) {                            # public option (R/28): the public plan's credit is capped at its own gross premium
    Pq <- ev$P[, mk] * ev$Pi[, 1:3]; Pp <- ev$P[, mk] - Pq; credq <- pmin(sp$ptc, ev$gross_po); crevq <- ledger_rev_part(credq, liab)
    return(c(total = sum(wt * d$wgt * rowSums(Pp * cred + Pq * credq)), rev = sum(wt * d$wgt * rowSums(Pp * crev + Pq * crevq))))
  }
  c(total = sum(wt * d$wgt * rowSums(ev$P[, mk] * cred)), rev = sum(wt * d$wgt * rowSums(ev$P[, mk] * crev)))
}

ledger_ptcf_f <- function(ev, fam, fac, wt, sched, liab) {
  mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  fv <- tier_factor(fac); fw <- fam$hiu$W / fam$hiu$n_mod; fp <- ev$fp; hu <- fam$hiu
  g_elig <- sweep(fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
  fk <- ev$fk                                       # MediKids family option: NULL = as always
  PM <- if (is.null(fk)) ev$P else ev$P * (1 - fk$Pi)
  po <- !is.null(ev$Pi); Pq <- if (po) ev$P * ev$Pi; if (po) PM <- ev$P - Pq        # public option (R/28)
  bS <- if (po && !is.null(ev$bfac)) ev$bfac else fv[["S"]]
  tot <- 0; rev <- 0
  for (j in 1:3) { cr <- pmin(fp$ptc, g_elig[, j]); w <- wt * fw * PM[, mk[j]]
    tot <- tot + w * cr; rev <- rev + w * ledger_rev_part(cr, liab)
    if (po) { crq <- pmin(fp$ptc, fp$gross1_elig[, mk[j]] * ev$fpo[[tn[j]]]); wq <- wt * fw * Pq[, mk[j]]
      tot <- tot + wq * crq; rev <- rev + wq * ledger_rev_part(crq, liab) } }
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * bS * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (j in 1:3) { cr <- pmin(ptc_k, fp$gross1_elig[, paste0("SM", k, tn[j])] * fv[[tn[j]]]); w <- wt * fw * PM[, paste0("SM", k, tn[j])]
      tot <- tot + w * cr; rev <- rev + w * ledger_rev_part(cr, liab)
      if (po) { crq <- pmin(ptc_k, fp$gross1_elig[, paste0("SM", k, tn[j])] * ev$fpo[[tn[j]]]); wq <- wt * fw * Pq[, paste0("SM", k, tn[j])]
        tot <- tot + wq * crq; rev <- rev + wq * ledger_rev_part(crq, liab) } }
  }
  totk <- 0; revk <- 0
  if (!is.null(fk)) {                               # credit of children on the family nongroup plan; revenue part capped at the HIU's liability
    kk <- fk$kk; wk <- if (length(wt) > 1) wt[kk] else wt; g_k <- sweep(fk$fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
    for (j in 1:3) { cr <- pmin(fk$fp$ptc, g_k[, j]); w <- wk * fw[kk] * fk$Pk[, mk[j]]
      totk <- totk + sum(w * cr); revk <- revk + sum(w * ledger_rev_part(cr, liab[kk])) }
  }
  c(total = sum(tot) + totk, rev = sum(rev) + revk)
}

# liab_s: income tax liability of each row of S$d; liab_h: of each HIU row of F$fam$hiu (dollars). Same structure as proj_ptc_full().
# One number per distinct pair of a and b. (ave() and interaction() with two groupings build every combination: billions on the full file.)
ledger_pair_id <- function(a, b) data.table::frankv(list(a, b), ties.method = "dense")
ledger_ptc_split <- function(S, F, prm, V0, sched, fac, dv = NULL, liab_s, liab_h) {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2
  s <- ledger_ptcf_s(S, eo_s_eval(S, S$d, prm, sched, fac, FALSE, need_L = FALSE, active = ds < 1), 1 - ds, liab_s)
  if (any(ds > 0)) s <- s + ledger_ptcf_s(S, eo_s_eval(S, V0$d0, prm, sched, fac, TRUE, need_L = FALSE, active = ds > 0), ds, liab_s)
  states <- list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
                 list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  f <- c(total = 0, rev = 0)
  for (st in states) {
    if (!any(st$w > 0)) next
    f <- f + ledger_ptcf_f(eo_f_eval(F, st$f, prm, sched, fac, st$k, need_L = FALSE, active = st$w > 0), st$f, fac, st$w, sched, liab_h)
  }
  tot <- (s[["total"]] + f[["total"]]) / 1e9; rev <- (s[["rev"]] + f[["rev"]]) / 1e9
  list(total_B = tot, revenue_B = rev, outlay_B = tot - rev, revenue_share = if (tot > 0) rev / tot else NA_real_)
}

# Income tax liability per unit, from the person rows of the unit (columns of the person file): singles by their own tax unit; HIUs by the
# SUM over the distinct tax units (tu_id) of their members (a HIU can hold more than one filing unit; the model's credit is at HIU level).
# Missing liability = 0 (counted). Does not modify its inputs.
ledger_liability <- function(S, F, once = FALSE) {
  need <- c("pe_fed_income_tax_before_refundable", "tu_id")
  if (!all(need %in% names(S$d)) || !all(need %in% names(F$fam$mem))) stop("ledger_liability: person-file columns missing: ", paste(need, collapse = ", "), call. = FALSE)
  ls <- S$d$pe_fed_income_tax_before_refundable
  m <- F$fam$mem
  if (isTRUE(once)) {      # credit-eligible units split their tax unit's liability equally; with no eligible unit, all its units do
    if (anyDuplicated(S$d$pid)) stop("ledger_liability: ledger_liab_once needs one row per single.", call. = FALSE)
    el <- c(S$d$ptc_base_elig %in% TRUE, stats::ave(as.numeric(m$ptc_elig_m %in% TRUE), m$h, FUN = max) > 0); tu <- c(S$d$tu_id, m$tu_id)
    # Each unit on the return counts once, however many people it has: split by unit, then among the unit's people on the return.
    unit <- c(-seq_len(nrow(S$d)), m$h); pair <- ledger_pair_id(tu, unit); first <- !duplicated(pair); rows <- tabulate(pair)[pair]
    n_el <- stats::ave(as.numeric(el & first), tu, FUN = sum)
    sh <- ifelse(n_el > 0, el / pmax(n_el, 1), 1 / stats::ave(as.numeric(first), tu, FUN = sum)) / rows
    z <- function(x) ifelse(is.na(x), 0, x)
    n_s <- length(ls); lh <- numeric(nrow(F$fam$hiu)); agg <- rowsum(z(m$pe_fed_income_tax_before_refundable) * sh[n_s + seq_len(nrow(m))], m$h)
    lh[as.integer(rownames(agg))] <- agg[, 1]
    return(list(s = pmax(z(ls) * sh[seq_len(n_s)], 0), h = pmax(lh, 0),
                n_na_s = sum(is.na(ls)), n_na_member = sum(is.na(m$pe_fed_income_tax_before_refundable))))
  }
  u <- !duplicated(data.frame(h = m$h, tu = m$tu_id))
  lh <- numeric(nrow(F$fam$hiu)); agg <- rowsum(m$pe_fed_income_tax_before_refundable[u], m$h[u], na.rm = TRUE)
  lh[as.integer(rownames(agg))] <- agg[, 1]
  list(s = pmax(ifelse(is.na(ls), 0, ls), 0), h = pmax(lh, 0), n_na_s = sum(is.na(ls)), n_na_member = sum(is.na(m$pe_fed_income_tax_before_refundable)))
}

# ---- (b) Medicaid / CHIP ----------------------------------------------------------------------------------------
# Federal outlay per enrollee by group. Numerator: Table A-1 FY2026 federal outlays. Denominator: Table A-2 average monthly enrollment on the
# SAME fiscal-year basis, i.e. ledger_fiscal(CY2026, CY2025) = 0.75 CY2026 + 0.25 CY2025. Dollars per person per year, 2026 fiscal-year dollars.
ledger_medicaid_per_enrollee <- function(a = LEDGER_A1) {
  enr <- ledger_fiscal(a$enroll_cy2026_m, a$enroll_cy2025_m)
  data.frame(group = a$group, label = a$label, fed_outlay_fy2026_B = a$fed_outlay_fy2026_B, enroll_fy2026_m = enr,
             per_enrollee_fed = a$fed_outlay_fy2026_B * 1e9 / (enr * 1e6), fmap = a$fmap,
             per_enrollee_total_memo = a$fed_outlay_fy2026_B * 1e9 / (enr * 1e6) / a$fmap, stringsAsFactors = FALSE)
}

# Eligibility group of a person (rows of the person file): age, pe_medicaid_group, pe_chip_eligible. Rule, in order:
#   age < 19: CHIP if pe_chip_eligible, else Children in Medicaid;
#   age >= 65: Adults 65 or older (any Medicaid group, since CBO's 65+ line holds all aged Medicaid adults);
#   pe_medicaid_group aged_disabled_ssi: Blind and disabled; aca_expansion_adult: ACA adults; anything else: Adults otherwise eligible.
# Medicaid enrollees whom PolicyEngine marks not_eligible (annual-income or reporting mismatch) fall in "adult_other" or "child" by age.
ledger_member_group <- function(age, grp, chip) {
  g <- ifelse(age < 19, ifelse(chip %in% TRUE, "chip", "child"),
       ifelse(age >= 65, "aged65", ifelse(grp %in% "aged_disabled_ssi", "disabled", ifelse(grp %in% "aca_expansion_adult", "aca_adult", "adult_other"))))
  factor(g, levels = LEDGER_A1$group)
}

# Probability that each family member is in the MCD type under the HIU choice distribution fP (= p3_member_prob() of the blind-run script).
# fk (the MediKids family option, stage B): NULL = as always. With fk, fP is the COMPOSITE probability: the M-variant part is fP * (1 - Pi) and the k-variant part is fk$Pk, whose members are those of F$k$fam$mem
# (rows of the k-eligible HIUs, in order), typed with the k variant's covers (a child on the plan is MKT or OFF, not MCD).
ledger_member_prob <- function(F, fP, type, fk = NULL) {
  mem <- F$fam$mem; acc <- numeric(nrow(mem))
  fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi)
  for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(mem, a)); acc <- acc + fPM[mem$h, a] * (ty == type) }
  if (!is.null(fk)) {
    km <- F$k$fam$mem; im <- which(mem$h %in% F$k$kk)
    stopifnot(identical(km$pid, mem$pid[im]))       # the k-variant member rows ARE the scenario members of the k-eligible HIUs, in order
    for (a in FM_ALTS_K) { ty <- fm_member_type(a, fm_member_cover(km, a)); acc[im] <- acc[im] + fk$Pk[km$h, a] * (ty == type) }
  }
  acc
}

# Medicaid/CHIP persons (millions) by group at one evaluation e of the modeled population PLUS the held-constant Medicaid enrollees at their
# observed status (held-constant persons never move: disabled, Medicare or other coverage). Modeled MCD = the esi_priority MCD type; the
# modeled DUAL_ESI_MCD memo persons are NOT costed (flagged; the any_source count adds them to coverage tables).
ledger_medicaid_persons <- function(S, F, e) {
  need <- c("A_AGE", "pe_medicaid_group", "pe_chip_eligible")
  if (!all(need %in% names(S$d)) || !all(need %in% names(F$fam$mem))) stop("ledger_medicaid_persons: person-file columns missing: ", paste(need, collapse = ", "), call. = FALSE)
  gs <- ledger_member_group(S$d$A_AGE, S$d$pe_medicaid_group, S$d$pe_chip_eligible)
  m <- F$fam$mem
  gf <- ledger_member_group(m$A_AGE, m$pe_medicaid_group, m$pe_chip_eligible)
  pf <- ledger_member_prob(F, e$fP, "MCD", e$fk)
  hs <- S$sg$held_constant; hf <- F$fam$held_constant
  hh <- rbind(data.frame(w = hs$wgt, mcd = hs$cov_medicaid_adj == 1, g = ledger_member_group(hs$A_AGE, hs$pe_medicaid_group, hs$pe_chip_eligible)),
              data.frame(w = hf$wgt, mcd = hf$cov_medicaid_adj == 1, g = ledger_member_group(hf$A_AGE, hf$pe_medicaid_group, hf$pe_chip_eligible)))
  sum_by <- function(w, g) { r <- tapply(w, g, sum); r[is.na(r)] <- 0; as.numeric(r[LEDGER_A1$group]) / 1e6 }
  modeled <- sum_by(c(S$d$wgt * e$sP[, "MCD"], m$wgt * pf), factor(c(as.character(gs), as.character(gf)), levels = LEDGER_A1$group))
  held <- sum_by(hh$w * hh$mcd, hh$g)
  list(modeled_m = stats::setNames(modeled, LEDGER_A1$group), held_m = stats::setNames(held, LEDGER_A1$group))
}

# Family member probability of dual ESI+Medicaid (cover "D": ECD1/ECD2). Used only when dual_cost_share > 0.
ledger_member_dual_prob <- function(F, fP, fk = NULL) {
  mem <- F$fam$mem; acc <- numeric(nrow(mem))
  fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi)
  for (a in c("ECD1", "ECD2")) {
    if (a %in% colnames(fPM)) acc <- acc + fPM[mem$h, a] * (fm_member_cover(mem, a) == "D")
  }
  acc
}

# Per-person Medicaid cost multiplier for MediKids Phase A 19-25 age adjustment.
# Returns 1 everywhere when age_19_25_ratio is NA (default OFF).
ledger_age_mult <- function(age, grp, age_19_25_ratio = NA_real_) {
  if (is.na(age_19_25_ratio)) return(rep(1, length(age)))
  ifelse(!is.na(age) & age >= 19 & age <= 25 & as.character(grp) %in% c("adult_other", "aca_adult"), age_19_25_ratio, 1)
}

# Federal Medicaid/CHIP outlay ($B per year) at an evaluation: persons by group x per-enrollee federal outlay.
# Default-OFF Phase A extensions:
#   age_19_25_ratio: NA_real_ (OFF, bit-identical) or numeric scaling 19-25 adult_other / aca_adult outlay.
#   dual_cost_share: 0 (OFF, bit-identical) or share in [0, 1] pricing family dual (cover D) children at dual_cost_share x per_enrollee_fed.
# Headcounts (persons_m, modeled_m, held_m) stay exact esi_priority MCD counts in every mode.
ledger_state_fmap <- function(year = 2026L) {
  rates <- utils::read.csv("choice_model/data/state_fmap_2026.csv")
  stopifnot(nrow(rates) == 51L, !anyDuplicated(rates$GESTFIPS), all(rates$fiscal_year == 2026L))
  # Hold the FY2026 structural rates fixed in projections. Do not carry the FY2026 disaster adjustment forward.
  if (year != 2026L) rates$medicaid_fmap <- rates$regular_fmap
  rates
}

ledger_medicaid_fed_price <- function(group, fips, per, fmap = NULL) {
  i <- match(group, per$group)
  if (is.null(fmap)) return(per$per_enrollee_fed[i])
  j <- match(fips, fmap$GESTFIPS)
  stopifnot(length(j) == length(i), !anyNA(j))
  rate <- ifelse(group == "aca_adult", 0.9, ifelse(group == "chip", fmap$chip_efmap[j], fmap$medicaid_fmap[j]))
  per$per_enrollee_total_memo[i] * rate
}

ledger_medicaid <- function(S, F, e, per = ledger_medicaid_per_enrollee(), age_19_25_ratio = NA_real_, dual_cost_share = 0, fmap = NULL) {
  pp <- ledger_medicaid_persons(S, F, e)
  persons <- pp$modeled_m + pp$held_m
  if (is.null(fmap) && is.na(age_19_25_ratio) && identical(as.numeric(dual_cost_share), 0)) {
    return(list(persons_m = persons, modeled_m = pp$modeled_m, held_m = pp$held_m,
                fed_B = persons * per$per_enrollee_fed / 1e3, total_B = sum(persons * per$per_enrollee_fed / 1e3)))
  }
  sum_by <- function(w, g) { r <- tapply(w, g, sum); r[is.na(r)] <- 0; as.numeric(r[LEDGER_A1$group]) / 1e6 }
  gs <- ledger_member_group(S$d$A_AGE, S$d$pe_medicaid_group, S$d$pe_chip_eligible)
  m <- F$fam$mem; gf <- ledger_member_group(m$A_AGE, m$pe_medicaid_group, m$pe_chip_eligible)
  pf <- ledger_member_prob(F, e$fP, "MCD", e$fk)
  ms <- ledger_age_mult(S$d$A_AGE, gs, age_19_25_ratio); mf <- ledger_age_mult(m$A_AGE, gf, age_19_25_ratio)
  hs <- S$sg$held_constant; hf <- F$fam$held_constant
  held_rows <- function(d) data.frame(w = d$wgt, mcd = d$cov_medicaid_adj == 1, age = d$A_AGE,
                                     g = ledger_member_group(d$A_AGE, d$pe_medicaid_group, d$pe_chip_eligible),
                                     fips = if (is.null(fmap)) rep(NA_integer_, nrow(d)) else d$GESTFIPS)
  hh <- rbind(held_rows(hs), held_rows(hf))
  mh <- ledger_age_mult(hh$age, hh$g, age_19_25_ratio)
  price_s <- ledger_medicaid_fed_price(gs, S$d$GESTFIPS, per, fmap)
  price_f <- ledger_medicaid_fed_price(gf, m$GESTFIPS, per, fmap)
  price_h <- ledger_medicaid_fed_price(hh$g, hh$fips, per, fmap)
  fed_B <- (sum_by(S$d$wgt * e$sP[, "MCD"] * ms * price_s, gs) + sum_by(m$wgt * pf * mf * price_f, gf) +
              sum_by(hh$w * hh$mcd * mh * price_h, hh$g)) / 1e3
  dual_m <- stats::setNames(rep(0, nrow(per)), LEDGER_A1$group)
  dual_fed_B <- stats::setNames(rep(0, nrow(per)), LEDGER_A1$group)
  if (dual_cost_share > 0) {
    pd <- ledger_member_dual_prob(F, e$fP, e$fk)
    dual_m <- stats::setNames(sum_by(m$wgt * pd, gf), LEDGER_A1$group)
    dual_fed_B <- stats::setNames(sum_by(m$wgt * pd * price_f, gf) * dual_cost_share / 1e3, LEDGER_A1$group)
    fed_B <- fed_B + dual_fed_B
  }
  list(persons_m = persons, modeled_m = pp$modeled_m, held_m = pp$held_m, fed_B = fed_B, total_B = sum(fed_B),
       dual_m = dual_m, dual_fed_B = dual_fed_B, dual_total_fed_B = sum(dual_fed_B),
       age_19_25_ratio = age_19_25_ratio, dual_cost_share = dual_cost_share)
}

# ---- (c) ESI tax-exclusion offset --------------------------------------------------------------------------------
# JCT convention: when employment-based insurance is dropped the employer
# keeps total compensation unchanged, so the employer premium reappears as taxable wages. The scored ledger applies that convention to
# changes in offers. Voluntary changes use the configured employer cash-out rate and a separate employee deduction. Base per ESI policy =
# employer-paid premium + worker (Sec. 125) contribution =
# the total premium, KFF 2025: $9,325 for a policy covering one person, $26,993 for one covering two or more (the survey has only these two).
# Tax per dollar moved = federal income + employee FICA marginal rate (the policyholder's pe_fed_payroll_mtr_wages, clipped to [0, 0.5] as the
# model does everywhere) + employer FICA 7.65 percent. EXPLICIT HANDLING of the two known gaps in base_file/policyengine/run_pe.py:307: (i) the
# MTR file has NO employer FICA, so 0.0765 is added here; (ii) dependent workers have MTR NA, which is replaced by 0.0765 (employee FICA only,
# no federal income tax) and counted. Total compensation is held constant exactly (W = P / 1.0765, see ledger_tax_rate). Simplifications flagged:
# no Social Security wage cap on the employer side; the marginal rate is applied to the whole move. KFF 2025 premiums are inflated by
# growth (scores pass esi_prem_growth_2026 from settings.R; the default is LEDGER_ESI_GROWTH_2026) so the ESI offset is in 2026 dollars like PTC and Medicaid. Self-only alternatives (S1, S2, S12, SPO1, SPO2,
# SPO12 and the SM* alternatives, fm_member_cover 08_family_utility.R:45-53) put each taker on his or her OWN self-only plan, so S12 and SPO12 are two
# self-only plans (2 x $9,325 x 1.06), not one family plan; E* alternatives (EF, EPO, ECD) are one plan covering all ESI members (single if one, family if more).
ledger_esi_base <- function(n_esi, kff = LEDGER_KFF, growth = LEDGER_ESI_GROWTH_2026, ee1_tier = FALSE, ee1_prem_ratio = 0.681) {
  if (!isTRUE(ee1_tier)) return(ifelse(n_esi <= 0, 0, ifelse(n_esi == 1, kff$single_total, kff$family_total)) * growth)
  ifelse(n_esi <= 0, 0, ifelse(n_esi == 1, kff$single_total, ifelse(n_esi == 2, kff$family_total * ee1_prem_ratio, kff$family_total))) * growth
}
# Tax per dollar of PREMIUM P moved (R1, exact total-compensation-constant JCT algebra): the employer's total cost P = W (1 + 0.0765), so the wage that
# replaces the premium is W = P / 1.0765, and tax = (marginal fed + employee FICA rate + employer FICA 0.0765) x W = (mtr + 0.0765) / 1.0765 x P.
# P is the employer-paid premium in the scored wage offset. The historical tax_B memo applies this rate to the full premium.
# NA mtr (dependent worker) = employee FICA only.
ledger_tax_rate <- function(mtr) (ifelse(is.na(mtr), LEDGER_FICA_RATE, pmin(pmax(mtr, LEDGER_MTR_CLIP[1]), LEDGER_MTR_CLIP[2])) + LEDGER_FICA_RATE) / (1 + LEDGER_FICA_RATE)

# MediKids Phase A: JCT-style on-budget (federal income + Medicare HI) vs off-budget (OASDI capped at LEDGER_OASDI_CAP_2026)
# tax rate per dollar of ESI premium moved, holding total compensation constant.
# Under the OASDI cap with mtr >= 0.0765, on_budget + off_budget equals ledger_tax_rate(mtr) identically.
ledger_tax_rate_split <- function(mtr, wages = NULL) {
  n <- length(mtr)
  oasdi_on <- if (is.null(wages)) rep(1, n) else ifelse(is.na(wages) | wages < LEDGER_OASDI_CAP_2026, 1, 0)
  ee_oasdi <- oasdi_on * LEDGER_OASDI_RATE; er_oasdi <- oasdi_on * LEDGER_OASDI_RATE
  ee_fica <- ee_oasdi + LEDGER_HI_RATE; er_fica <- er_oasdi + LEDGER_HI_RATE
  mtr_c <- pmin(pmax(mtr, LEDGER_MTR_CLIP[1]), LEDGER_MTR_CLIP[2])
  # PolicyEngine's rate carries the worker's Social Security tax up to the 2025 cap, not the 2026 one.
  in_rate <- if (is.null(wages)) rep(LEDGER_OASDI_RATE, n) else LEDGER_OASDI_RATE * ifelse(is.na(wages), 1, pmin(pmax((LEDGER_PE_OASDI_CAP_2025 - wages) / LEDGER_PE_MTR_STEP, 0), 1))
  fed_inc <- ifelse(is.na(mtr), 0, pmax(mtr_c - in_rate - LEDGER_HI_RATE, 0))
  denom <- 1 + er_fica
  on_b <- (fed_inc + LEDGER_HI_RATE + LEDGER_HI_RATE) / denom
  off_b <- (ee_oasdi + er_oasdi) / denom
  list(on_budget = on_b, off_budget = off_b, total = on_b + off_b)
}

# Per-policyholder room-based OASDI cap-crossing tax calculation.
# Evaluates annual per-policyholder employer premium `er` and employee Sec. 125 deduction `ee`
# BEFORE multiplying by probabilities or population weights.
# Separates PolicyEngine's 2025 embedded employee OASDI (run_pe.py: $176,100 cap, +$100 forward diff)
# from 2026 wage restoration room (cap $184,500), guaranteeing:
#   (a) below $176,000 without crossing $184,500, total tax == ledger_tax_rate(mtr) identically at ANY
#       mtr (including 0 <= mtr < 0.0765 and NA, removing the low-MTR floor distortion);
#   (b) workers at $176,000-$176,100 use exact forward-diff overlap fraction (176100 - wages) / 100;
#   (c) workers at $176,100-$184,500 do NOT get double-subtracted (embedded employee OASDI = 0), while
#       paying 2026 OASDI (both sides, 12.4%) on their remaining under-$184,500 room and 0 above $184,500;
#   (d) employee Sec. 125 deduction `ee` uses cap room first (exact for standalone voluntary declines),
#       and employer pass-through `er` uses remaining room max(room - W_ee_lo, 0) so combined OASDI-taxed
#       restored wages never exceed room = max(184500 - wages, 0).
# gain: TRUE for a worker newly offered the plan. Their pay falls by the plan's cost, so it is taxed from the lower pay back up to today's (cm_esi_pt_wage_cut()).
ledger_esi_tax_prorated <- function(er, ee, mtr, wages = NULL, gain = FALSE) {
  n <- max(length(er), length(ee), length(mtr), if (is.null(wages)) 0L else length(wages))
  if (n == 0L) {
    z <- numeric(0)
    return(list(er_on = z, er_off = z, er_tot = z, ee_on = z, ee_off = z, ee_tot = z, dr_on = z, dr_off = z,
                W_er_lo = z, W_er_hi = z, W_ee_lo = z, W_ee_hi = z))
  }
  er <- rep_len(as.numeric(er), n)
  ee <- rep_len(as.numeric(ee), n)
  mtr <- rep_len(as.numeric(mtr), n)
  wages <- if (is.null(wages)) rep(NA_real_, n) else rep_len(as.numeric(wages), n)

  r_oasdi <- LEDGER_OASDI_RATE
  r_hi    <- LEDGER_HI_RATE
  r_full  <- LEDGER_FICA_RATE
  cap     <- LEDGER_OASDI_CAP_2026

  miss_w <- is.na(wages)
  w0     <- ifelse(miss_w, 0, pmax(wages, 0))
  room   <- ifelse(miss_w, Inf, pmax(cap - w0, 0))
  gain   <- rep_len(gain %in% TRUE, n) & !miss_w
  if (any(gain)) room[gain] <- pmax(cap - (w0 - cm_esi_pt_wage_cut(er + ee, list(esi_passthrough_oasdi_cap = TRUE, esi_passthrough_fica = r_full), w0)), 0)[gain]

  # Embedded 2025 employee OASDI inside PolicyEngine pe_fed_payroll_mtr_wages (+$100 forward diff, $176,100 cap).
  # Subtract ONLY ee_oasdi_embedded to recover non-OASDI MTR (federal income + employee HI/Addl Med);
  # missing mtr (dependent worker) has 0 federal income tax and employee HI only (r_hi).
  ee_oasdi_embedded <- r_oasdi * ifelse(miss_w, 1, pmin(pmax((LEDGER_PE_OASDI_CAP_2025 - w0) / LEDGER_PE_MTR_STEP, 0), 1))
  mtr_c <- pmin(pmax(mtr, LEDGER_MTR_CLIP[1]), LEDGER_MTR_CLIP[2])
  # Below zero for a worker whose rate is under 6.2 percent (a refundable credit phasing in, say). Kept, so that on- plus off-budget tax equals
  # ledger_tax_rate(mtr); the on-budget part of such a worker's line is then a small loss.
  mtr_non_oasdi <- ifelse(is.na(mtr), r_hi, mtr_c - ee_oasdi_embedded)

  # On-budget wage tax rate (federal income + ee HI + er HI) applies across all restored wage dollars.
  # Off-budget wage tax rate (2 * 6.2% OASDI) applies only to restored wage dollars within 2026 room.
  on_w     <- mtr_non_oasdi + r_hi
  off_w_lo <- 2 * r_oasdi

  W_ee_lo <- pmin(ee, room)
  W_ee_hi <- pmax(ee - W_ee_lo, 0)
  ee_on   <- (W_ee_lo + W_ee_hi) * on_w
  ee_off  <- W_ee_lo * off_w_lo

  room_er      <- pmax(room - W_ee_lo, 0)
  er_oasdi_max <- room_er * (1 + r_full)
  W_er_lo      <- ifelse(er <= er_oasdi_max, er / (1 + r_full), room_er)
  W_er_hi      <- ifelse(er <= er_oasdi_max, 0, (er - er_oasdi_max) / (1 + r_hi))
  er_on        <- (W_er_lo + W_er_hi) * on_w
  er_off       <- W_er_lo * off_w_lo

  # dr: the plan itself goes away. The employer's total cost W (1 + t) + er + ee is held fixed, so taxable wages rise by (er + ee) / (1 + t).
  P       <- er + ee
  P_max   <- room * (1 + r_full)
  W_dr_lo <- ifelse(P <= P_max, P / (1 + r_full), room)
  W_dr_hi <- ifelse(P <= P_max, 0, (P - P_max) / (1 + r_hi))
  dr_on   <- (W_dr_lo + W_dr_hi) * on_w
  dr_off  <- W_dr_lo * off_w_lo

  list(er_on = er_on, er_off = er_off, er_tot = er_on + er_off, dr_on = dr_on, dr_off = dr_off,
       ee_on = ee_on, ee_off = ee_off, ee_tot = ee_on + ee_off,
       W_er_lo = W_er_lo, W_er_hi = W_er_hi, W_ee_lo = W_ee_lo, W_ee_hi = W_ee_hi)
}

ledger_holder_pids <- function(F) {
  m <- F$fam$mem; hu <- F$fam$hiu; nh <- nrow(hu)
  first <- m[!duplicated(m$h), c("h", "pid"), drop = FALSE]
  p_first <- first$pid[match(seq_len(nh), first$h)]
  pid1 <- if ("pid1" %in% names(hu)) ifelse(is.na(hu$pid1), p_first, hu$pid1) else p_first
  if ("pid2" %in% names(hu)) {
    pid2 <- ifelse(is.na(hu$pid2), pid1, hu$pid2)
  } else if ("is_o2" %in% names(m) && any(m$is_o2 %in% TRUE)) {
    o2 <- m[m$is_o2 %in% TRUE, , drop = FALSE]
    o2 <- o2[!duplicated(o2$h), c("h", "pid"), drop = FALSE]
    p2 <- o2$pid[match(seq_len(nh), o2$h)]
    pid2 <- ifelse(is.na(p2), pid1, p2)
  } else {
    pid2 <- pid1
  }
  list(pid1 = pid1, pid2 = pid2)
}

# Policyholder wages per unit (matching ledger_mtr policyholder lookup), for OASDI wage-base cap when budget_split is TRUE.
ledger_wages <- function(S, F) {
  has_s <- "pe_wages" %in% names(S$d); has_f <- "pe_wages" %in% names(F$fam$mem)
  ws <- if (has_s) S$d$pe_wages else rep(NA_real_, nrow(S$d))
  if (!has_f) return(list(s = ws, h = rep(NA_real_, nrow(F$fam$hiu)), h2 = rep(NA_real_, nrow(F$fam$hiu))))
  m <- F$fam$mem; pids <- ledger_holder_pids(F)
  hh <- cm_held_holder(F$fam$hiu)   # an imputed offer: the holder's own pay
  list(s = ws, h = ifelse(hh, if (any(hh)) F$fam$hiu$held_wage1 else NA_real_, m$pe_wages[match(pids$pid1, m$pid)]), h2 = m$pe_wages[match(pids$pid2, m$pid)])
}

# Expected ESI tax base ($B of premium) and tax ($B) of the modeled population at one evaluation e. Singles: P(ESI) x single premium.
# HIUs: sum over alternatives a of P_a x base(number of members whose type under a is ESI), unit weight W / n_mod (as ptcf_f_state).
ledger_esi_state <- function(S, F, e, mtr_s, mtr_h, growth = LEDGER_ESI_GROWTH_2026, budget_split = FALSE, wages_s = NULL, wages_h = NULL, ee1_tier = FALSE, ee1_prem_ratio = 0.681, ee1_contrib_ratio = 0.653, worker_growth = NULL, prorate = FALSE, holder2_mtr = FALSE, mtr_h2 = mtr_h, wages_h2 = wages_h) {
  ps <- e$sP[, "ESI"]; ws <- S$d$wgt
  tot1 <- ledger_esi_base(1, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio)
  base_s <- ws * ps * tot1
  gw_s <- if (is.null(worker_growth)) growth else unname(worker_growth[["single"]])
  gw_f <- if (is.null(worker_growth)) growth else unname(worker_growth[["family"]])
  ee1 <- pmin(LEDGER_KFF$single_worker * gw_s, LEDGER_KFF$single_total * growth)
  worker_s <- ws * ps * ee1
  worker_premium <- function(n) {
    s_w <- ee1
    f_w_full <- pmin(LEDGER_KFF$family_worker * gw_f, LEDGER_KFF$family_total * growth)
    f_w_ee1 <- pmin(LEDGER_KFF$family_worker * ee1_contrib_ratio * gw_f, LEDGER_KFF$family_total * ee1_prem_ratio * growth)
    family <- if (ee1_tier) ifelse(n == 2, f_w_ee1, f_w_full) else f_w_full
    ifelse(n == 0, 0, ifelse(n == 1, s_w, family))
  }
  mem <- F$fam$mem; hu <- F$fam$hiu; fw <- hu$W / hu$n_mod; nh <- nrow(hu); held <- cm_esi_held(hu)
  # Offer 1 taken by one person: a single plan, or a dependent on the plan of someone held constant.
  lives1 <- cm_esi_self_lives(hu); tot1_h <- ledger_esi_base(lives1, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio); ee1_h <- worker_premium(lives1)
  base_f <- worker_f <- n_exp <- numeric(nh)
  base_f1 <- worker_f1 <- base_f2 <- worker_f2 <- numeric(nh)
  has_po_esi <- !is.null(e[["po"]][["esi"]])
  q_esi <- if (has_po_esi) e$po$esi$q_esi else 1
  fpub <- if (has_po_esi) e$po$esi$f_pub else NULL
  # Guard PO employer-access S12/SPO12 split when holder2_mtr = TRUE (f_pub halves joint mass without identifying which holder qualified)
  if (isTRUE(holder2_mtr) && has_po_esi) {
    s12_po <- intersect(c("S12", "SPO12"), colnames(fpub))
    if (length(s12_po) && any(fpub[, s12_po, drop = FALSE] > 0)) {
      stop("ledger_esi_state: ledger_holder2_mtr = TRUE is not supported with PO employer-access S12/SPO12 split (f_pub does not identify which holder is eligible).", call. = FALSE)
    }
  }
  # Holder-2 MTR/wage attribution is strictly gated behind holder2_mtr = TRUE (E3a vs E3b separation, Opus C1)
  mh2 <- if (isTRUE(holder2_mtr)) mtr_h2 else mtr_h
  wh2 <- if (isTRUE(holder2_mtr)) wages_h2 else wages_h
  er_on <- er_off <- ee_on <- ee_off <- dr_on <- dr_off <- 0
  if (isTRUE(prorate)) {
    er1 <- pmax(tot1 - ee1, 0)
    new_s <- if (is.null(S$d$esi_gain)) FALSE else S$d$esi_gain; tx_s <- ledger_esi_tax_prorated(er1, ee1, mtr_s, wages_s, new_s)
    if (has_po_esi) {
      s_pub <- e$po$esi$s_pub
      wt_priv <- ws * (ps - s_pub); wt_pub <- ws * s_pub
      tx_sp <- ledger_esi_tax_prorated(q_esi * er1, q_esi * ee1, mtr_s, wages_s, new_s)
      er_on  <- er_on  + sum(wt_priv * tx_s$er_on  + wt_pub * tx_sp$er_on)
      er_off <- er_off + sum(wt_priv * tx_s$er_off + wt_pub * tx_sp$er_off)
      ee_on  <- ee_on  + sum(wt_priv * tx_s$ee_on  + wt_pub * tx_sp$ee_on)
      dr_on  <- dr_on  + sum(wt_priv * tx_s$dr_on  + wt_pub * tx_sp$dr_on)
      ee_off <- ee_off + sum(wt_priv * tx_s$ee_off + wt_pub * tx_sp$ee_off)
      dr_off <- dr_off + sum(wt_priv * tx_s$dr_off + wt_pub * tx_sp$dr_off)
    } else {
      wt_s <- ws * ps
      er_on  <- er_on  + sum(wt_s * tx_s$er_on)
      er_off <- er_off + sum(wt_s * tx_s$er_off)
      ee_on  <- ee_on  + sum(wt_s * tx_s$ee_on)
      dr_on  <- dr_on  + sum(wt_s * tx_s$dr_on)
      ee_off <- ee_off + sum(wt_s * tx_s$ee_off)
      dr_off <- dr_off + sum(wt_s * tx_s$dr_off)
    }
    er1_h <- pmax(tot1_h - ee1_h, 0)
    new_h <- lapply(c("gain_wage1", "gain_wage2"), function(v) if (is.null(hu[[v]])) FALSE else !is.na(hu[[v]]))
    new2 <- rep_len(new_h[[2]], nh); mh2 <- ifelse(new2, mtr_h2, mh2); wh2 <- ifelse(new2, if (is.null(wages_h2)) NA_real_ else wages_h2, if (is.null(wh2)) NA_real_ else wh2)   # a newly offered second worker: their own pay and rate
    tx_h1_s <- ledger_esi_tax_prorated(er1_h, ee1_h, mtr_h, wages_h, new_h[[1]])
    tx_h2_s <- ledger_esi_tax_prorated(er1, ee1, mh2, wh2, new_h[[2]])
    tx_h1_sp <- if (has_po_esi) ledger_esi_tax_prorated(q_esi * er1_h, q_esi * ee1_h, mtr_h, wages_h, new_h[[1]]) else NULL
    tx_h2_sp <- if (has_po_esi) ledger_esi_tax_prorated(q_esi * er1, q_esi * ee1, mh2, wh2, new_h[[2]]) else NULL
  }
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a)); n_a <- numeric(nh)
    agg <- rowsum(as.numeric(ty == "ESI"), mem$h); n_a[as.integer(rownames(agg))] <- agg[, 1]
    is_self <- substr(a, 1, 1) == "S"
    lives <- n_a + held * (n_a > 0)   # sets the tier of a plan that covers dependents
    b_a <- e$fP[, a] * (if (is_self) n_a * (if (grepl("2", a)) tot1 else tot1_h) else ledger_esi_base(lives, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio))
    w_a <- e$fP[, a] * (if (is_self) n_a * (if (grepl("2", a)) worker_premium(1) else ee1_h) else worker_premium(lives))
    base_f <- base_f + b_a; n_exp <- n_exp + e$fP[, a] * n_a; worker_f <- worker_f + w_a
    if (isTRUE(holder2_mtr) && !isTRUE(prorate) && any(n_a > 0)) {
      if (a %in% c("S12", "SPO12")) {
        n1 <- numeric(nh); n2 <- numeric(nh)
        is1 <- (ty == "ESI") & (mem$is_o1 %in% TRUE)
        is2 <- (ty == "ESI") & (mem$is_o2 %in% TRUE) & !is1
        agg1 <- rowsum(as.numeric(is1), mem$h); n1[as.integer(rownames(agg1))] <- agg1[, 1]
        agg2 <- rowsum(as.numeric(is2), mem$h); n2[as.integer(rownames(agg2))] <- agg2[, 1]
        base_f1 <- base_f1 + e$fP[, a] * n1 * tot1; worker_f1 <- worker_f1 + e$fP[, a] * n1 * worker_premium(1)
        base_f2 <- base_f2 + e$fP[, a] * n2 * tot1; worker_f2 <- worker_f2 + e$fP[, a] * n2 * worker_premium(1)
      } else if (a %in% c("S2", "SPO2", "SM2B", "SM2S", "SM2G", "EF2", "EPO2", "ECD2")) {
        base_f2 <- base_f2 + b_a; worker_f2 <- worker_f2 + w_a
      } else {
        base_f1 <- base_f1 + b_a; worker_f1 <- worker_f1 + w_a
      }
    }
    if (isTRUE(prorate) && any(n_a > 0)) {
      p_pub <- if (has_po_esi && a %in% PO_FESI && a %in% colnames(fpub)) fpub[, a] else numeric(nh)
      p_priv <- e$fP[, a] - p_pub
      if (a %in% c("S12", "SPO12")) {
        n1 <- numeric(nh); n2 <- numeric(nh)
        is1 <- (ty == "ESI") & (mem$is_o1 %in% TRUE)
        is2 <- (ty == "ESI") & (mem$is_o2 %in% TRUE) & !is1
        agg1 <- rowsum(as.numeric(is1), mem$h); n1[as.integer(rownames(agg1))] <- agg1[, 1]
        agg2 <- rowsum(as.numeric(is2), mem$h); n2[as.integer(rownames(agg2))] <- agg2[, 1]
        w1_pr <- fw * p_priv * n1; w2_pr <- fw * p_priv * n2
        er_on  <- er_on  + sum(w1_pr * tx_h1_s$er_on  + w2_pr * tx_h2_s$er_on)
        er_off <- er_off + sum(w1_pr * tx_h1_s$er_off + w2_pr * tx_h2_s$er_off)
        ee_on  <- ee_on  + sum(w1_pr * tx_h1_s$ee_on  + w2_pr * tx_h2_s$ee_on)
        dr_on  <- dr_on  + sum(w1_pr * tx_h1_s$dr_on  + w2_pr * tx_h2_s$dr_on)
        ee_off <- ee_off + sum(w1_pr * tx_h1_s$ee_off + w2_pr * tx_h2_s$ee_off)
        dr_off <- dr_off + sum(w1_pr * tx_h1_s$dr_off + w2_pr * tx_h2_s$dr_off)
        if (any(p_pub != 0)) {
          w1_pu <- fw * p_pub * n1; w2_pu <- fw * p_pub * n2
          er_on  <- er_on  + sum(w1_pu * tx_h1_sp$er_on  + w2_pu * tx_h2_sp$er_on)
          er_off <- er_off + sum(w1_pu * tx_h1_sp$er_off + w2_pu * tx_h2_sp$er_off)
          ee_on  <- ee_on  + sum(w1_pu * tx_h1_sp$ee_on  + w2_pu * tx_h2_sp$ee_on)
          dr_on  <- dr_on  + sum(w1_pu * tx_h1_sp$dr_on  + w2_pu * tx_h2_sp$dr_on)
          ee_off <- ee_off + sum(w1_pu * tx_h1_sp$ee_off + w2_pu * tx_h2_sp$ee_off)
          dr_off <- dr_off + sum(w1_pu * tx_h1_sp$dr_off + w2_pu * tx_h2_sp$dr_off)
        }
      } else if (is_self) {
        is_h2 <- a %in% c("S2", "SPO2", "SM2B", "SM2S", "SM2G")
        tx_pr <- if (is_h2) tx_h2_s else tx_h1_s
        w_pr <- fw * p_priv * n_a
        er_on  <- er_on  + sum(w_pr * tx_pr$er_on)
        er_off <- er_off + sum(w_pr * tx_pr$er_off)
        ee_on  <- ee_on  + sum(w_pr * tx_pr$ee_on)
        dr_on  <- dr_on  + sum(w_pr * tx_pr$dr_on)
        ee_off <- ee_off + sum(w_pr * tx_pr$ee_off)
        dr_off <- dr_off + sum(w_pr * tx_pr$dr_off)
        if (any(p_pub != 0)) {
          tx_pu <- if (is_h2) tx_h2_sp else tx_h1_sp
          w_pu <- fw * p_pub * n_a
          er_on  <- er_on  + sum(w_pu * tx_pu$er_on)
          er_off <- er_off + sum(w_pu * tx_pu$er_off)
          ee_on  <- ee_on  + sum(w_pu * tx_pu$ee_on)
          dr_on  <- dr_on  + sum(w_pu * tx_pu$dr_on)
          ee_off <- ee_off + sum(w_pu * tx_pu$ee_off)
          dr_off <- dr_off + sum(w_pu * tx_pu$dr_off)
        }
      } else {
        is_h2 <- a %in% c("EF2", "EPO2", "ECD2")
        mh <- if (is_h2) mh2 else mtr_h
        wh <- if (is_h2) wh2 else wages_h
        tot_a <- ledger_esi_base(lives, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio)
        ee_a <- worker_premium(lives); er_a <- pmax(tot_a - ee_a, 0)
        tx_pr <- ledger_esi_tax_prorated(er_a, ee_a, mh, wh, new_h[[1 + is_h2]])
        w_pr <- fw * p_priv
        er_on  <- er_on  + sum(w_pr * tx_pr$er_on)
        er_off <- er_off + sum(w_pr * tx_pr$er_off)
        ee_on  <- ee_on  + sum(w_pr * tx_pr$ee_on)
        dr_on  <- dr_on  + sum(w_pr * tx_pr$dr_on)
        ee_off <- ee_off + sum(w_pr * tx_pr$ee_off)
        dr_off <- dr_off + sum(w_pr * tx_pr$dr_off)
        if (any(p_pub != 0)) {
          tx_pu <- ledger_esi_tax_prorated(q_esi * er_a, q_esi * ee_a, mh, wh, new_h[[1 + is_h2]])
          w_pu <- fw * p_pub
          er_on  <- er_on  + sum(w_pu * tx_pu$er_on)
          er_off <- er_off + sum(w_pu * tx_pu$er_off)
          ee_on  <- ee_on  + sum(w_pu * tx_pu$ee_on)
          dr_on  <- dr_on  + sum(w_pu * tx_pu$dr_on)
          ee_off <- ee_off + sum(w_pu * tx_pu$ee_off)
          dr_off <- dr_off + sum(w_pu * tx_pu$dr_off)
        }
      }
    }
  }
  # A holder the model holds constant keeps the plan when the people modeled here leave it, until the employer drops it (e$offer1_lost).
  hh <- cm_held_holder(hu)
  if (any(hh)) {
    on1 <- numeric(nh)
    for (a in fm_alts) on1 <- on1 + e$fP[, a] * (rowsum(as.numeric(fm_member_type(a, fm_member_cover(mem, a)) == "ESI"), mem$h)[as.character(seq_len(nh)), 1] > 0)
    stay <- ifelse(hh, pmax(1 - (if (is.null(e$offer1_lost)) 0 else e$offer1_lost) - on1, 0), 0); n <- pmax(held, 1)
    tot_k <- ledger_esi_base(n, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio); ee_k <- worker_premium(n)
    pub <- if (has_po_esi && !is.null(e$po$esi$f_pi)) e$po$esi$f_pi[, "EF1"] else 0; cut <- 1 - (1 - q_esi) * pub   # the share of these firms that buy the public plan, at its price
    base_f <- base_f + stay * cut * tot_k; worker_f <- worker_f + stay * cut * ee_k; base_f1 <- base_f1 + stay * cut * tot_k; worker_f1 <- worker_f1 + stay * cut * ee_k
    if (isTRUE(prorate)) {
      for (q in unique(c(1, q_esi))) { tx_k <- ledger_esi_tax_prorated(q * pmax(tot_k - ee_k, 0), q * ee_k, mtr_h, wages_h); w_k <- fw * stay * (if (q_esi == 1) 1 else if (q == 1) 1 - pub else pub)
      er_on <- er_on + sum(w_k * tx_k$er_on); er_off <- er_off + sum(w_k * tx_k$er_off); ee_on <- ee_on + sum(w_k * tx_k$ee_on)
      dr_on <- dr_on + sum(w_k * tx_k$dr_on); ee_off <- ee_off + sum(w_k * tx_k$ee_off); dr_off <- dr_off + sum(w_k * tx_k$dr_off) }
    }
  }
  base_h <- fw * base_f
  worker_h <- fw * worker_f
  if (has_po_esi) {   # public option employer arm: public employer coverage at its own premium, q_esi x the private premium
    # (total and worker share alike, as the worker sees it); no wage pass-through of the employer's saving is modeled
    sv <- 1 - q_esi; ps_pub <- ws * e$po$esi$s_pub
    base_s <- base_s - sv * ps_pub * tot1
    worker_s <- worker_s - sv * ps_pub * ee1
    pb <- pw <- pb1 <- pw1 <- pb2 <- pw2 <- numeric(nh)
    for (a in intersect(PO_FESI, colnames(fpub))) {   # f_pub = P x pi_E x share; S12/SPO12 share 1/2 when one holder is eligible = one self-only plan
      ty <- fm_member_type(a, fm_member_cover(mem, a)); n_a <- numeric(nh)
      agg <- rowsum(as.numeric(ty == "ESI"), mem$h); n_a[as.integer(rownames(agg))] <- agg[, 1]
      lives <- n_a + held * (n_a > 0)
      pba <- fpub[, a] * (if (substr(a, 1, 1) == "S") n_a * (if (grepl("2", a)) tot1 else tot1_h) else ledger_esi_base(lives, growth = growth, ee1_tier = ee1_tier, ee1_prem_ratio = ee1_prem_ratio))
      pwa <- fpub[, a] * (if (substr(a, 1, 1) == "S") n_a * (if (grepl("2", a)) worker_premium(1) else ee1_h) else worker_premium(lives))
      pb <- pb + pba; pw <- pw + pwa
      if (isTRUE(holder2_mtr) && !isTRUE(prorate)) {
        if (a %in% c("S2", "SPO2", "SM2B", "SM2S", "SM2G", "EF2", "EPO2", "ECD2")) { pb2 <- pb2 + pba; pw2 <- pw2 + pwa }
        else { pb1 <- pb1 + pba; pw1 <- pw1 + pwa }
      }
    }
    base_h <- base_h - sv * fw * pb; worker_h <- worker_h - sv * fw * pw
    if (isTRUE(holder2_mtr) && !isTRUE(prorate)) {
      base_f1 <- base_f1 - sv * pb1; worker_f1 <- worker_f1 - sv * pw1
      base_f2 <- base_f2 - sv * pb2; worker_f2 <- worker_f2 - sv * pw2
    }
  }
  if (isTRUE(prorate)) {
    tp_on  <- c(employer = er_on / 1e9,  employee = ee_on / 1e9)
    tp_off <- c(employer = er_off / 1e9, employee = ee_off / 1e9)
    tp_tot <- tp_on + tp_off
    if (!isTRUE(budget_split)) {
      return(list(base_B = (sum(base_s) + sum(base_h)) / 1e9, tax_B = sum(tp_tot),
                  tax_parts_B = rbind(total = tp_tot), tax_drop_B = c(total = (dr_on + dr_off) / 1e9),
                  esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6))
    }
    return(list(base_B = (sum(base_s) + sum(base_h)) / 1e9, tax_B = sum(tp_tot),
                tax_on_budget_B = sum(tp_on), tax_off_budget_B = sum(tp_off),
                tax_parts_B = rbind(total = tp_tot, on_budget = tp_on, off_budget = tp_off),
                tax_drop_B = c(total = dr_on + dr_off, on_budget = dr_on, off_budget = dr_off) / 1e9,
                esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6))
  }
  # E3a non-prorated holder-2 MTR attribution (ledger_holder2_mtr = TRUE, prorate = FALSE)
  if (isTRUE(holder2_mtr)) {
    base_h1 <- fw * base_f1; worker_h1 <- fw * worker_f1
    base_h2 <- fw * base_f2; worker_h2 <- fw * worker_f2
    tax_parts2 <- function(rate_s, rate_h1, rate_h2, fica_s, fica_h1, fica_h2) {
      c(employer = (sum((base_s - worker_s) * rate_s) + sum((base_h1 - worker_h1) * rate_h1) + sum((base_h2 - worker_h2) * rate_h2)) / 1e9,
        employee = (sum(worker_s * rate_s * (1 + fica_s)) + sum(worker_h1 * rate_h1 * (1 + fica_h1)) + sum(worker_h2 * rate_h2 * (1 + fica_h2))) / 1e9)
    }
    if (!isTRUE(budget_split)) {
      rs <- ledger_tax_rate(mtr_s); rh1 <- ledger_tax_rate(mtr_h); rh2 <- ledger_tax_rate(mh2)
      return(list(base_B = (sum(base_s) + sum(base_h)) / 1e9,
                  tax_B = (sum(base_s * rs) + sum(base_h1 * rh1) + sum(base_h2 * rh2)) / 1e9,
                  tax_drop_B = c(total = (sum(base_s * rs) + sum(base_h1 * rh1) + sum(base_h2 * rh2)) / 1e9),
                  tax_parts_B = rbind(total = tax_parts2(rs, rh1, rh2, LEDGER_FICA_RATE, LEDGER_FICA_RATE, LEDGER_FICA_RATE)),
                  esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6))
    }
    rs <- ledger_tax_rate_split(mtr_s, wages_s); rh1 <- ledger_tax_rate_split(mtr_h, wages_h); rh2 <- ledger_tax_rate_split(mh2, wh2)
    on_B <- (sum(base_s * rs$on_budget) + sum(base_h1 * rh1$on_budget) + sum(base_h2 * rh2$on_budget)) / 1e9
    off_B <- (sum(base_s * rs$off_budget) + sum(base_h1 * rh1$off_budget) + sum(base_h2 * rh2$off_budget)) / 1e9
    fs <- ifelse(rs$off_budget > 0, LEDGER_FICA_RATE, LEDGER_HI_RATE)
    fh1 <- ifelse(rh1$off_budget > 0, LEDGER_FICA_RATE, LEDGER_HI_RATE)
    fh2 <- ifelse(rh2$off_budget > 0, LEDGER_FICA_RATE, LEDGER_HI_RATE)
    return(list(base_B = (sum(base_s) + sum(base_h)) / 1e9, tax_B = on_B + off_B,
                tax_on_budget_B = on_B, tax_off_budget_B = off_B,
                tax_drop_B = c(total = on_B + off_B, on_budget = on_B, off_budget = off_B),
                tax_parts_B = rbind(total = tax_parts2(rs$total, rh1$total, rh2$total, fs, fh1, fh2),
                                    on_budget = tax_parts2(rs$on_budget, rh1$on_budget, rh2$on_budget, fs, fh1, fh2),
                                    off_budget = tax_parts2(rs$off_budget, rh1$off_budget, rh2$off_budget, fs, fh1, fh2)),
                esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6))
  }
  # Declining a plan that is still offered ends a salary deduction, which restores taxable wages dollar for dollar (dropped plans: tax_drop_B).
  # Only the employer premium uses the constant-compensation FICA adjustment.
  tax_parts <- function(rate_s, rate_h, employer_fica_s, employer_fica_h) {
    c(employer = (sum((base_s - worker_s) * rate_s) + sum((base_h - worker_h) * rate_h)) / 1e9,
      employee = (sum(worker_s * rate_s * (1 + employer_fica_s)) + sum(worker_h * rate_h * (1 + employer_fica_h))) / 1e9)
  }
  if (!isTRUE(budget_split)) {
    rs <- ledger_tax_rate(mtr_s); rh <- ledger_tax_rate(mtr_h)
    tax_s <- base_s * rs; tax_h <- base_h * rh
    return(list(base_B = (sum(base_s) + sum(base_h)) / 1e9, tax_B = (sum(tax_s) + sum(tax_h)) / 1e9,
                tax_drop_B = c(total = (sum(tax_s) + sum(tax_h)) / 1e9),
                tax_parts_B = rbind(total = tax_parts(rs, rh, LEDGER_FICA_RATE, LEDGER_FICA_RATE)),
                esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6))
  }
  rs <- ledger_tax_rate_split(mtr_s, wages_s); rh <- ledger_tax_rate_split(mtr_h, wages_h)
  on_B <- (sum(base_s * rs$on_budget) + sum(base_h * rh$on_budget)) / 1e9
  off_B <- (sum(base_s * rs$off_budget) + sum(base_h * rh$off_budget)) / 1e9
  fica_s <- ifelse(rs$off_budget > 0, LEDGER_FICA_RATE, LEDGER_HI_RATE)
  fica_h <- ifelse(rh$off_budget > 0, LEDGER_FICA_RATE, LEDGER_HI_RATE)
  list(base_B = (sum(base_s) + sum(base_h)) / 1e9, tax_B = on_B + off_B,
       tax_on_budget_B = on_B, tax_off_budget_B = off_B,
                tax_drop_B = c(total = on_B + off_B, on_budget = on_B, off_budget = off_B),
                tax_parts_B = rbind(total = tax_parts(rs$total, rh$total, fica_s, fica_h),
                                    on_budget = tax_parts(rs$on_budget, rh$on_budget, fica_s, fica_h),
                                    off_budget = tax_parts(rs$off_budget, rh$off_budget, fica_s, fica_h)),
       esi_persons_m = (sum(ws * ps) + sum(fw * n_exp)) / 1e6)
}

# Tax revenue from less employer coverage. Two different things happen:
#  - A worker declines a plan that is still offered: their own pre-tax premium becomes taxable pay, dollar for dollar.
#  - An employer drops the plan: its total cost is held fixed, so taxable pay rises by the whole premium over 1 + the employer payroll tax rate.
# tax_parts_B values both premiums by the first rule for the worker's share; tax_drop_B values the whole premium by the second.
ledger_esi_change <- function(base, fixed_offers, scenario, decline_passthrough = 0) {
  if (is.null(decline_passthrough)) decline_passthrough <- 0
  voluntary <- base$tax_parts_B - fixed_offers$tax_parts_B
  offers <- fixed_offers$tax_parts_B - scenario$tax_parts_B
  offers[, "employee"] <- (fixed_offers$tax_drop_B - scenario$tax_drop_B)[rownames(offers)] - offers[, "employer"]
  voluntary[, "employer"] <- decline_passthrough * voluntary[, "employer"]
  list(gain = rowSums(voluntary + offers), voluntary = voluntary, offers = offers)
}

ledger_fixed_offer_eval <- function(S, F, prm, sched, fac, e, dv) {
  if (is.null(dv)) return(e)
  if (!is.null(e$po)) return(eval_both_po(S, F, prm, sched, fac, e$po$L_po))
  eval_both(S, F, prm, sched, fac)
}

# Policyholder marginal rate per unit: singles their own; HIUs the first offer holder's (hiu$pid1), else the first member. Person-file columns
# of the member rows; NA stays NA (ledger_tax_rate handles it). Returns the raw pe_fed_payroll_mtr_wages.
ledger_mtr <- function(S, F) {
  if (!"pe_fed_payroll_mtr_wages" %in% names(S$d) || !"pe_fed_payroll_mtr_wages" %in% names(F$fam$mem)) stop("ledger_mtr: pe_fed_payroll_mtr_wages missing.", call. = FALSE)
  m <- F$fam$mem; pids <- ledger_holder_pids(F); own <- m$pe_fed_payroll_mtr_wages[match(pids$pid1, m$pid)]
  hh <- cm_held_holder(F$fam$hiu); if (any(hh)) own <- ifelse(hh, data.table::fcoalesce(F$fam$hiu$held_mtr1, own), own)   # an imputed offer: the holder's own rate
  list(s = S$d$pe_fed_payroll_mtr_wages, h = own,
       h2 = m$pe_fed_payroll_mtr_wages[match(pids$pid2, m$pid)])
}

# ---- all lines for a scored scenario ----------------------------------------------------------------------------
# base_cal, ss (scenario state), e (scenario evaluation), fac (scenario premium factors), dv (offer drop vectors or NULL), sched_scen.
# ptc_full_scen: proj_ptc_full() result of the scenario (for the add-back check). Returns the $ledger list.
# THE ledger line (reviewer items; followup): "100% FMAP adjustment, newly eligible" = flagged MCD mass x (total per-enrollee cost - federal per-enrollee outlay), over singles AND
# family members, added to net_B (P2 headline = mk_fmap100_hisim; P1 = mk_fmap100_rules and P3 = mk_fmap100_p3 as labeled sensitivities). Available to EVERY scenario whose
# persons carry the wrapper flags, so the total is split
# by AGE (0-18, 19-25, 26+) x UNIT (singles, families) and adj_0_18_B / adj_19_25_B are returned separately; the label states the age range the line covers.
# The ordinary Medicaid change line already costs the scenario MCD persons at the federal per-enrollee outlay, so the adjustment is the EXTRA federal cost of the 100 percent share.
#   new enrollment   = (MCD_scen - MCD_base) x (total - fed) on flagged persons  (P2: all of it)
#   reclassification = MCD_base x (total - fed) on flagged persons (zero under P2 by construction, material under P1)
# Group: each person's own ledger group (ledger_member_group); both groups' per-enrollee costs are printed beside, with two uniform-group sensitivities. Group-average pricing likely
# OVERSTATES the cost of 19-25 year olds (19-25 spend below the 19-64 average; not verified here).
ledger_fmap100 <- function(base_cal, ss, e, per = ledger_medicaid_per_enrollee(), flags = c(P2 = "mk_fmap100_hisim", P1 = "mk_fmap100_rules", P3 = "mk_fmap100_p3"), chip_reading = c("a", "b", "state"), age_19_25_ratio = NA_real_, dual_cost_share = 0, fmap = NULL) {
  chip_reading <- match.arg(chip_reading)
  S <- ss$S; F <- ss$F; Sb <- base_cal$S; Fb <- base_cal$F; m <- F$fam$mem; mb <- Fb$fam$mem
  if (!flags[["P2"]] %in% names(S$d) || !flags[["P2"]] %in% names(m)) stop("ledger_fmap100: the wrapper flag columns are missing on singles or family members.", call. = FALSE)
  if (chip_reading %in% c("b", "state") && !("mk_fmap100_chip" %in% names(m) && "mk_fmap100_chip" %in% names(S$d))) stop("ledger_fmap100: chip_reading = \"", chip_reading, "\" needs the mk_fmap100_chip column (p5_medikids).", call. = FALSE)
  grp <- function(dd) as.character(ledger_member_group(dd$A_AGE, dd$pe_medicaid_group, dd$pe_chip_eligible))
  tot_of <- function(g) per$per_enrollee_total_memo[match(g, per$group)]
  agegrp <- function(a) ifelse(a <= 18, "0-18", ifelse(a <= 25, "19-25", "26+"))
  # MCD persons per row: singles by weight x P(MCD); family members by weight x member probability (the model's esi_priority MCD type)
  s1 <- S$d$wgt * e$sP[, "MCD"]; s0 <- Sb$d$wgt * base_cal$base_eval$sP[, "MCD"]
  f1 <- m$wgt * ledger_member_prob(F, e$fP, "MCD", e$fk); f0 <- mb$wgt * ledger_member_prob(Fb, base_cal$base_eval$fP, "MCD")
  # Dual (cover D) child mass for Phase A wraparound pricing (0 when dual_cost_share == 0)
  d1 <- if (dual_cost_share > 0) m$wgt * ledger_member_dual_prob(F, e$fP, e$fk) else NULL
  d0 <- if (dual_cost_share > 0) mb$wgt * ledger_member_dual_prob(Fb, base_cal$base_eval$fP) else NULL
  s0_row <- s0[match(S$d$pid, Sb$d$pid)]
  gs <- grp(S$d); gf <- grp(m); as_ <- agegrp(S$d$A_AGE); af <- agegrp(m$A_AGE)
  chip_w <- function(dd) {
    if (chip_reading == "a") return(rep(0, nrow(dd)))
    if (chip_reading == "b") return(as.numeric(dd[["mk_fmap100_chip"]] %in% TRUE))
    sh <- if ("GESTFIPS" %in% names(dd)) unname(LEDGER_CHIP_SEP_SHARE[as.character(dd$GESTFIPS)]) else rep(0.45, nrow(dd))
    sh[is.na(sh)] <- 0.45
    ifelse(dd[["mk_fmap100_chip"]] %in% TRUE, sh, 0)
  }
  cws <- chip_w(S$d); cwf <- chip_w(m)
  one <- function(flag, gs_over = NULL, gf_over = NULL) {
    ws_f <- pmax(as.numeric(S$d[[flag]] %in% TRUE), cws)
    wf_f <- pmax(as.numeric(m[[flag]] %in% TRUE), cwf)
    g_s <- if (is.null(gs_over)) gs else rep(gs_over, length(gs)); g_f <- if (is.null(gf_over)) gf else rep(gf_over, length(gf))
    ms_a <- ledger_age_mult(S$d$A_AGE, g_s, age_19_25_ratio)
    mf_a <- ledger_age_mult(m$A_AGE, g_f, age_19_25_ratio)
    cell <- function(x1, x0, wf, g, fips, a, ag, am, dd1 = NULL, dd0 = NULL) {
      i <- wf > 0 & a == ag
      gap <- (tot_of(g) - ledger_medicaid_fed_price(g, fips, per, fmap)) * am
      nw <- sum((x1 - x0)[i] * wf[i] * gap[i], na.rm = TRUE)
      rc <- sum(x0[i] * wf[i] * gap[i], na.rm = TRUE)
      if (!is.null(dd1) && dual_cost_share > 0) {
        nw <- nw + sum((dd1 - dd0)[i] * wf[i] * dual_cost_share * gap[i], na.rm = TRUE)
        rc <- rc + sum(dd0[i] * wf[i] * dual_cost_share * gap[i], na.rm = TRUE)
      }
      c(new = nw, reclass = rc, mcd = sum(x1[i] * wf[i]))
    }
    rows <- do.call(rbind, lapply(c("0-18", "19-25", "26+"), function(ag) {
      cs <- cell(s1, s0_row, ws_f, g_s, S$d$GESTFIPS, as_, ag, ms_a)
      cf <- cell(f1, f0, wf_f, g_f, m$GESTFIPS, af, ag, mf_a, d1, d0)
      data.frame(age = ag, unit = c("singles", "families"), new_B = c(cs[["new"]], cf[["new"]]) / 1e9, reclass_B = c(cs[["reclass"]], cf[["reclass"]]) / 1e9,
                 flagged_mcd_m = c(cs[["mcd"]], cf[["mcd"]]) / 1e6, stringsAsFactors = FALSE) }))
    rows$total_B <- rows$new_B + rows$reclass_B
    list(new_B = sum(rows$new_B), reclass_B = sum(rows$reclass_B), total_B = sum(rows$total_B), flagged_mcd_m = sum(rows$flagged_mcd_m), by_age_unit = rows,
         singles_total_B = sum(rows$total_B[rows$unit == "singles"]), families_total_B = sum(rows$total_B[rows$unit == "families"]),
         adj_0_18_B = sum(rows$total_B[rows$age == "0-18"]), adj_19_25_B = sum(rows$total_B[rows$age == "19-25"]), adj_26p_B = sum(rows$total_B[rows$age == "26+"]))
  }
  head <- one(flags[["P2"]])
  fl_age <- c(S$d$A_AGE[S$d[[flags[["P2"]]]] %in% TRUE], m$A_AGE[m[[flags[["P2"]]]] %in% TRUE]); rng <- if (length(fl_age)) range(fl_age) else c(NA_integer_, NA_integer_)
  ne <- function(dd, x, f, g) { i <- f & dd$A_AGE >= 19 & dd$A_AGE <= 25; tapply(x[i], factor(g[i], levels = per$group), sum) / 1e6 }
  byg <- ne(S$d, s1, S$d[[flags[["P2"]]]] %in% TRUE, gs) + ne(m, f1, m[[flags[["P2"]]]] %in% TRUE, gf); byg[is.na(byg)] <- 0
  has <- function(fl) fl %in% names(S$d) && fl %in% names(m)
  list(adj_total_B = head$total_B, adj_0_18_B = head$adj_0_18_B, adj_19_25_B = head$adj_19_25_B, adj_26p_B = head$adj_26p_B, headline = head, flag = flags[["P2"]], flagged_age_range = rng,
       sens = list(P1 = if (has(flags[["P1"]])) one(flags[["P1"]]) else NULL, P3 = if (has(flags[["P3"]])) one(flags[["P3"]]) else NULL,
                   uniform_aca_adult = one(flags[["P2"]], "aca_adult", "aca_adult"), uniform_adult_other = one(flags[["P2"]], "adult_other", "adult_other")),
       newly_eligible_19_25_mcd_by_group_m = byg,
       per_enrollee_cost = per[per$group %in% c("aca_adult", "adult_other"), c("group", "per_enrollee_fed", "per_enrollee_total_memo", "fmap")],
       headline_group_rule = "each person's own ledger group (ledger_member_group); newly eligible adults without the ACA-expansion PolicyEngine group fall in adult_other; uniform-group arms beside",
       cy_label = sprintf("100%% FMAP adjustment, newly eligible (P2 headline; covers ages %s-%s)", rng[1], rng[2]),
       label = sprintf("100%% FMAP adjustment, newly eligible: the line covers ages %s-%s of the flagged rows; P2 headline, P1/P3 sensitivities; group-average pricing likely overstates 19-25 cost (not verified)", rng[1], rng[2]))
}

# BHP enrollment is anchored to administrative totals and repriced with a fixed
# CPS adult cohort. This estimates the PTC component of the payment. CSR, county,
# enrollment and Treasury rating adjustments require a separate model.
# The credit is worked out per tax return, as in 26 CFR 1.36B-3: one income, and one required contribution shared, by rated premium, among the
# people who would be on the Marketplace plan. Children on Medicaid or CHIP and people with job coverage aren't on it, so they carry no share.
# Rows: singles, then family members. donor: adults 19-64 at 138-200% of poverty, lawfully present, with no job coverage or affordable offer.
# They count whether or not they report Medicaid, because surveys record BHP as public coverage.
ledger_bhp_people <- function(S, F) {
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu; i <- m$h; ns <- nrow(s); nm <- nrow(m); yes <- function(v, n) if (is.null(v)) logical(n) else v %in% TRUE
  x <- data.table::data.table(tu = c(s$tu_id, m$tu_id), age = c(s$A_AGE, m$A_AGE), legal = c(s$lawful_present, m$lawful) %in% TRUE, pub = c(yes(s$elig_mcd, ns), yes(m$pub, nm)),
    job = c(s$cov_esi_adj %in% 1 | yes(s$affordable_esi, ns),
            m$cov_esi_adj %in% 1 | yes(m$job_ok_ret, nm)),
    bench = c(s$bench_own, h$base21[i] * m$rate_w), fpl = c(s$fpl_proj, m$fpl_ret), magi = c(s$magi_proj, m$magi_ret), projected = !is.na(c(s$fpl_proj_mkt, m$fpl_proj_mkt)))
  # One income per return: the projected income if anyone on the return has one (they never differ within a return), otherwise annual income.
  x[, `:=`(fpl = fpl[which.max(projected)], magi = magi[which.max(projected)]), by = tu]
  x[, donor := age >= 19 & age <= 64 & fpl >= 138 & fpl <= 200 & legal & !job]
  x[, on_plan := donor | (legal & !job & !pub)]
  x[, share := { tot <- sum(bench[on_plan]); if (tot > 0) bench / tot else 1 }, by = tu]
  x[]
}

# people: the donors, always from the baseline population. A state in which every worker who might gain an offer already has one would drop donors.
ledger_bhp_1332 <- function(S, F, e, fac, sched, year = 2026L, people = ledger_bhp_people(S, F)) {
  bhp <- utils::read.csv("choice_model/data/bhp_enrollment_2026.csv")
  reinsurance <- utils::read.csv("choice_model/data/section1332_reinsurance_2026.csv")
  silver <- tier_factor(fac)[["S"]]
  factors <- function(rows, n) {
    if (is.null(e$po)) return(rep(silver, n))
    silver * po_bench_ratio(e$po$bench_ratio, rows$rSmin, rows$avail, S$po, rows$exit)
  }
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu; i <- m$h; ns <- nrow(s)
  sf <- factors(S$po$rows, nrow(s)); ff <- factors(F$po$rows, nrow(h))
  x <- people; stopifnot(nrow(x) == ns + nrow(m))
  is_s <- x$donor[seq_len(ns)]; is_f <- x$donor[-seq_len(ns)]
  credit <- ptc_amount(x$donor, x$fpl, x$magi, x$bench * c(sf, ff[i]), x$share, sched)
  credit_s <- credit[seq_len(ns)]; credit_f <- credit[-seq_len(ns)]
  avg <- function(x, w) if (sum(w) > 0) sum(x * w) / sum(w) else NA_real_
  credit <- vapply(bhp$GESTFIPS, function(st) {
    si <- which(is_s & s$GESTFIPS == st); fi <- which(is_f & m$GESTFIPS == st)
    avg(c(credit_s[si], credit_f[fi]), c(s$wgt[si], m$wgt[fi]))
  }, numeric(1))
  if (anyNA(credit)) stop("BHP proxy has no priceable donors in ", paste(bhp$state[is.na(credit)], collapse = ", "), call. = FALSE)
  months <- if (year == 2026L) bhp$first_year_months else 12
  bhp_B <- sum(0.95 * bhp$persons * months / 12 * credit) / 1e9
  # First-order sensitivity to the benchmark. Hold reinsurance and waiver enrollment fixed.
  state_fips <- unname(p3_state_fips()[reinsurance$state])
  stopifnot(!anyNA(state_fips))
  state_factors <- vapply(state_fips, function(st) {
    si <- s$GESTFIPS == st; fi <- m$GESTFIPS == st
    avg(c(sf[si], ff[i[fi]]), c(s$wgt[si], m$wgt[fi]))
  }, numeric(1))
  if (anyNA(state_factors)) stop("No benchmark for a reinsurance state.", call. = FALSE)
  waiver_B <- sum(reinsurance$award_dollars * state_factors) / 1e9
  if (year == 2026L) waiver_B <- waiver_B + sum(bhp$first_half_waiver_dollars) / 1e9
  c(bhp = bhp_B, section1332 = waiver_B)
}

ledger_compute <- function(base_cal, ss, e, fac, dv, sched_scen, ptc_full_scen = NULL) {
  prm <- base_cal$prm; S <- ss$S; F <- ss$F; V0 <- ss$V0
  Sb <- base_cal$S; Fb <- base_cal$F
  notes <- character(0)
  # (a)
  ptc <- NULL
  if (!is.null(V0) && !is.null(base_cal$V0)) {
    once <- isTRUE(prm$ledger_liab_once); ls <- ledger_liability(S, F, once); lb <- ledger_liability(Sb, Fb, once)
    scen <- ledger_ptc_split(S, F, prm, V0, sched_scen, fac, dv, ls$s, ls$h)
    base <- ledger_ptc_split(Sb, Fb, prm, base_cal$V0, base_cal$sched_base, base_cal$factors_base, NULL, lb$s, lb$h)
    chk <- c(scen = if (is.null(ptc_full_scen)) NA_real_ else scen$total_B - ptc_full_scen$B, base = base$total_B - base_cal$base_ptc_full$B)
    ptc <- list(base = base, scen = scen, change = list(total_B = scen$total_B - base$total_B, revenue_B = scen$revenue_B - base$revenue_B, outlay_B = scen$outlay_B - base$outlay_B),
                addback_diff_B = chk, n_missing_liability_member_rows = ls$n_na_member)
    ptc$change$revenue_share <- if (ptc$change$total_B != 0) ptc$change$revenue_B / ptc$change$total_B else NA_real_
  } else notes <- c(notes, "PTC split needs the kept- and dropped-offer states (V0), PTC lines omitted.")
  # (b)
  per <- ledger_medicaid_per_enrollee()
  age_r <- if (!is.null(prm$ledger_age_19_25_ratio)) prm$ledger_age_19_25_ratio else NA_real_
  dual_s <- if (!is.null(prm$ledger_dual_cost_share)) prm$ledger_dual_cost_share else 0
  chip_r <- if (!is.null(prm$ledger_chip_reading)) prm$ledger_chip_reading else "a"
  bsplit <- isTRUE(prm$ledger_esi_budget_split)
  fmap <- if (isTRUE(prm$ledger_state_fmap)) ledger_state_fmap() else NULL
  mb <- ledger_medicaid(Sb, Fb, base_cal$base_eval, per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)
  ms <- ledger_medicaid(S, F, e, per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)
  medicaid <- list(per_enrollee = per, base = mb, scen = ms, change_B = ms$total_B - mb$total_B,
                   by_group = data.frame(group = per$group, label = per$label, per_enrollee_fed = per$per_enrollee_fed, base_m = mb$persons_m, scen_m = ms$persons_m,
                                         change_m = ms$persons_m - mb$persons_m, base_B = mb$fed_B, scen_B = ms$fed_B, change_B = ms$fed_B - mb$fed_B, stringsAsFactors = FALSE))
  # (c)
  esi_g <- if (!is.null(prm$esi_prem_growth_2026)) prm$esi_prem_growth_2026 else LEDGER_ESI_GROWTH_2026
  mt_s <- ledger_mtr(S, F)
  tax <- function(S, F, e, mt = ledger_mtr(S, F)) ledger_esi_tax_state(S, F, e, prm, esi_g, mt, bsplit)
  eb <- tax(Sb, Fb, base_cal$base_eval)
  es <- tax(S, F, e, mt_s)
  # Under two-way offers the scored state admits new offers. Hold offers fixed
  # on the original scenario state, before any of those offers were added.
  original <- ss$esi_fixed_offers
  if (is.null(original)) original <- ss
  en <- if (is.null(dv)) es else tax(original$S, original$F,
    ledger_fixed_offer_eval(original$S, original$F, prm, sched_scen, fac, e, dv))
  gain <- ledger_esi_change(eb, en, es, prm$esi_decline_passthrough)
  esi <- list(base = eb, scen = es, d_base_B = es$base_B - eb$base_B, d_persons_m = es$esi_persons_m - eb$esi_persons_m,
              revenue_gain_B = gain$gain[["total"]],
              voluntary_employer_gain_B = gain$voluntary["total", "employer"],
              voluntary_employee_gain_B = gain$voluntary["total", "employee"],
              offer_change_gain_B = sum(gain$offers["total", ]),
              n_na_mtr_units = sum(is.na(mt_s$s)) + sum(is.na(mt_s$h)),
              note = "Employee deductions use national KFF premium contributions and assume pretax treatment.",
              label = "ESI tax-exclusion offset: employee pretax deductions and taxable employer pass-through; revenue gain lowers net cost")
  po_esi_lbl <- "public employer plan priced at its own premium (q_esi x private); no wage pass-through"
  if (!is.null(e[["po"]][["esi"]])) esi$po_employer_label <- po_esi_lbl   # only when the public option employer arm is on
  if (bsplit) {
    esi$on_budget_gain_B <- gain$gain[["on_budget"]]
    esi$off_budget_gain_B <- gain$gain[["off_budget"]]
  }
  # net (deficit-increasing positive): PTC gross change + Medicaid/CHIP change - ESI revenue gain
  net_B <- (if (is.null(ptc)) NA_real_ else ptc$change$total_B) + medicaid$change_B - esi$revenue_gain_B
  fm100 <- if ("mk_fmap100_hisim" %in% names(S$d)) ledger_fmap100(base_cal, ss, e, per = per, chip_reading = chip_r, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap) else NULL
  if (!is.null(fm100)) net_B <- net_B + fm100$adj_total_B
  pol <- if (!is.null(e$po)) po_ledger(S, F, e) else NULL        # public option (R/28): backstop and start-up outlay enter the net; receipts and cost are memo lines
  if (!is.null(pol)) net_B <- net_B + pol$backstop_B + pol$startup_B
  state_program <- NULL
  if (isTRUE(prm$ledger_bhp_1332)) {
    ppl <- ledger_bhp_people(Sb, Fb)
    base <- ledger_bhp_1332(Sb, Fb, base_cal$base_eval, base_cal$factors_base, base_cal$sched_base, people = ppl)
    scen <- ledger_bhp_1332(S, F, e, fac, sched_scen, people = ppl)
    state_program <- list(base = base, scen = scen, change = scen - base)
    net_B <- net_B + sum(state_program$change)
  }
  mandate_B <- if (mand_on(sched_scen)) mand_revenue(S, F, e)[["revenue"]] else NULL      # individual mandate penalties (R/31_mandate.R), a receipt
  if (!is.null(mandate_B)) net_B <- net_B - mandate_B
  cy <- data.frame(line = c("PTC outlays", "PTC revenue reductions", "PTC gross", "Medicaid/CHIP federal", "ESI exclusion offset (labeled; revenue gain shown negative)", "Net federal cost"),
                   base_B = c(if (is.null(ptc)) c(NA, NA, NA) else c(ptc$base$outlay_B, ptc$base$revenue_B, ptc$base$total_B), NA_real_, NA_real_, NA_real_),
                   scen_B = c(if (is.null(ptc)) c(NA, NA, NA) else c(ptc$scen$outlay_B, ptc$scen$revenue_B, ptc$scen$total_B), NA_real_, NA_real_, NA_real_),
                   change_B = c(if (is.null(ptc)) c(NA, NA, NA) else c(ptc$change$outlay_B, ptc$change$revenue_B, ptc$change$total_B), medicaid$change_B, -esi$revenue_gain_B, net_B),
                   stringsAsFactors = FALSE)
  if (!is.null(e[["po"]][["esi"]])) cy$line[5] <- paste0(cy$line[5], "; ", po_esi_lbl)
  if (!is.null(fm100)) cy <- rbind(cy[seq_len(nrow(cy) - 1L), ], data.frame(line = fm100$cy_label, base_B = NA_real_, scen_B = NA_real_, change_B = fm100$adj_total_B, stringsAsFactors = FALSE), cy[nrow(cy), ])
  if (!is.null(state_program)) cy <- rbind(cy[seq_len(nrow(cy) - 1L), ],
    data.frame(line = c("Basic Health Program PTC component", "Section 1332 pass-through proxy"),
               base_B = unname(state_program$base), scen_B = unname(state_program$scen), change_B = unname(state_program$change)), cy[nrow(cy), ])
  if (!is.null(mandate_B)) cy <- rbind(cy[seq_len(nrow(cy) - 1L), ],
    data.frame(line = "Individual mandate penalties (receipts shown negative)", base_B = 0, scen_B = -mandate_B, change_B = -mandate_B), cy[nrow(cy), ])
  if (!is.null(pol)) cy <- rbind(cy[seq_len(nrow(cy) - 1L), ],
    data.frame(line = c("Public plan premium receipts (memo, not in net)", "Public plan cost (memo, not in net)", "Public plan backstop", "Public plan start-up outlay"),
               base_B = NA_real_, scen_B = NA_real_, change_B = c(pol$receipts_B, pol$cost_B, pol$backstop_B, pol$startup_B), stringsAsFactors = FALSE), cy[nrow(cy), ])
  fy <- data.frame(line = cy$line, cy_change_B = cy$change_B,
                   fy_first_year_B = ledger_fiscal(cy$change_B, 0 * cy$change_B),     # policy starts 1 January of the model year: CY(t-1) effect 0
                   fy_steady_state_B = ledger_fiscal(cy$change_B, cy$change_B),       # CY(t-1) effect equal to CY(t): flat path
                   stringsAsFactors = FALSE)
  # R3: Medicaid/CHIP and the ESI offset are CHANGE-ONLY lines in $cy (levels NA). The Medicaid levels live in $medicaid$by_group and are NOT comparable to
  # CBO Table A-1 (the base file drops single-HIU 65+ people at R/03_singles_data.R:100 and has 4.3M disabled against CBO's 7.6M); a zero ESI base would
  # wrongly imply no baseline exclusion. Duals: a child who leaves dual coverage for Medicaid alone goes from ledger_dual_cost_share (0.25) of the per-enrollee outlay to all of it
  # (CBO's per-enrollee figure averages all enrollees, a dual child's Medicaid cost is lower): treat the Medicaid change as an upper bound.
  led_out <- list(cy = cy, fy = fy, ptc = ptc, medicaid = medicaid, esi = esi, net_change_B = net_B, notes = notes,
       conventions = "billions of dollars per year; deficit-increasing positive; change = scenario minus base (current law 2026); Medicaid/CHIP change moves with the modeled MCD persons only; ESI offset is a separately labeled line, not folded into PTC or Medicaid")
  if (bsplit) led_out$on_budget_net_change_B <- net_B + esi$off_budget_gain_B
  if (!is.null(fm100)) led_out$fmap100 <- fm100
  if (!is.null(pol)) led_out$public_option <- pol
  if (!is.null(state_program)) led_out$bhp_1332 <- state_program
  led_out
}


# ---- (e) path ledger ----------------
# Year-indexed prices for run_projection.R --ledger (default OFF). Accounting only; the static functions above are unchanged.
# LEDGER_A1_PATH: CBO 62539 Table A-1 (references/text_extracts/2026-07_62539_federal_subsidies_2026-2036.txt, printed pp. 20-21), federal
#   outlays by Medicaid/CHIP group and the JCT tax exclusion for employment-based coverage, $B by FISCAL year 2026-2036; Medicaid subtotal printed.
# LEDGER_A2_PATH: CBO 62539 Table A-2 (same file, printed p. 22), average monthly enrollment, millions, by CALENDAR year 2025-2036; Medicaid
#   subtotal and employment-based coverage printed. Groups in LEDGER_A1 order.
LEDGER_A1_PATH <- list(
  fy = 2026:2036,
  out = rbind(aca_adult   = c(153, 148, 145, 134, 132, 131, 132, 137, 141, 145, 150),
              adult_other = c( 73,  75,  76,  75,  77,  79,  83,  86,  90,  94,  98),
              child       = c( 88,  91,  93,  95,  99, 105, 109, 113, 116, 119, 124),
              disabled    = c(197, 206, 215, 223, 233, 242, 253, 265, 278, 290, 303),
              aged65      = c(131, 139, 146, 152, 158, 164, 171, 178, 186, 194, 202),
              chip        = c( 25,  26,  27,  28,  24,  15,  15,  15,  15,  15,  15)),
  subtotal = c(668, 685, 702, 708, 723, 737, 763, 796, 826, 858, 892),
  esi_exclusion = c(471, 508, 540, 572, 603, 636, 670, 705, 743, 784, 827))
LEDGER_A2_PATH <- list(
  cy = 2025:2036,
  enr = rbind(aca_adult   = c(15.5, 15.3, 13.8, 12.6, 11.1, 10.5, 10.1,  9.9,  9.8,  9.7,  9.6,  9.4),
              adult_other = c(14.0, 14.3, 14.0, 13.7, 13.3, 13.1, 13.0, 13.0, 13.0, 13.0, 12.9, 12.9),
              child       = c(30.2, 29.9, 29.3, 28.8, 28.6, 29.1, 29.8, 29.6, 29.3, 28.9, 28.6, 28.3),
              disabled    = c( 7.5,  7.6,  7.7,  7.8,  7.9,  7.9,  8.0,  8.1,  8.1,  8.2,  8.3,  8.3),
              aged65      = c( 6.0,  6.2,  6.3,  6.4,  6.5,  6.5,  6.6,  6.6,  6.7,  6.7,  6.8,  6.9),
              chip        = c( 7.3,  7.3,  7.2,  7.1,  6.8,  5.5,  3.6,  3.5,  3.4,  3.3,  3.2,  3.1)),
  subtotal = c(80.5, 80.5, 78.4, 76.5, 74.3, 72.7, 71.1, 70.7, 70.4, 69.9, 69.4, 69.0),
  esi = c(165.5, 166.5, 167.2, 168.1, 168.4, 168.9, 169.2, 169.5, 169.8, 170.1, 170.5, 170.7))

# Federal outlay per enrollee by group for fiscal year fy, built exactly as ledger_medicaid_per_enrollee() (which is the fy = 2026 case).
ledger_medicaid_per_enrollee_year <- function(fy) {
  if (length(fy) != 1 || !fy %in% LEDGER_A1_PATH$fy) stop("ledger_medicaid_per_enrollee_year: fy must be one of 2026-2036.", call. = FALSE)
  a <- LEDGER_A1
  i <- match(fy, LEDGER_A1_PATH$fy); j <- match(fy, LEDGER_A2_PATH$cy)
  a$fed_outlay_fy2026_B <- unname(LEDGER_A1_PATH$out[a$group, i])          # column name kept so the static helper can be reused
  a$enroll_cy2026_m <- unname(LEDGER_A2_PATH$enr[a$group, j]); a$enroll_cy2025_m <- unname(LEDGER_A2_PATH$enr[a$group, j - 1])
  ledger_medicaid_per_enrollee(a)
}

# Exclusion-value index: JCT tax exclusion per ESI enrollee (fiscal-year enrollment basis), fiscal year fy over FY2026.
ledger_esi_index <- function(fy) {
  if (length(fy) != 1 || !fy %in% LEDGER_A1_PATH$fy) stop("ledger_esi_index: fy must be one of 2026-2036.", call. = FALSE)
  per <- function(y) { j <- match(y, LEDGER_A2_PATH$cy)
    LEDGER_A1_PATH$esi_exclusion[match(y, LEDGER_A1_PATH$fy)] / ledger_fiscal(LEDGER_A2_PATH$esi[j], LEDGER_A2_PATH$esi[j - 1]) }
  per(fy) / per(2026)
}

ledger_esi_tax_state <- function(S, F, e, prm, growth, mt, budget_split = FALSE, prorate = isTRUE(prm$ledger_oasdi_cap_prorate), holder2_mtr = isTRUE(prm$ledger_holder2_mtr)) {
  wages <- if (isTRUE(budget_split) || isTRUE(prorate)) ledger_wages(S, F) else list(s = NULL, h = NULL, h2 = NULL)
  prem_ratio <- if (is.null(prm$esi_ee1_prem_ratio)) 0.681 else prm$esi_ee1_prem_ratio
  contrib_ratio <- if (is.null(prm$esi_ee1_contrib_ratio)) 0.653 else prm$esi_ee1_contrib_ratio
  wg <- if (is.null(prm$esi_contrib_growth_2026)) NULL else prm$esi_contrib_growth_2026 * (growth / prm$esi_prem_growth_2026)
  mtr_h2 <- if (!is.null(mt$h2)) mt$h2 else mt$h
  wages_h2 <- if (!is.null(wages$h2)) wages$h2 else wages$h
  ledger_esi_state(S, F, e, mt$s, mt$h, growth = growth, budget_split = budget_split,
                   wages_s = wages$s, wages_h = wages$h, ee1_tier = isTRUE(prm$esi_ee1_tier) || isTRUE(prm$ledger_ee1_tier),
                   ee1_prem_ratio = prem_ratio, ee1_contrib_ratio = contrib_ratio, worker_growth = wg,
                   prorate = prorate, holder2_mtr = holder2_mtr, mtr_h2 = mtr_h2, wages_h2 = wages_h2)
}

# Path ledger lines for one policy evaluation e against the year's baseline evaluation eb on the same S, F (calendar year yr priced at FY yr).
# Returns nominal $B. Positive ESI gains are increases in revenue. e_nd holds employer offers fixed at scenario prices.
# income_index: I_t, nominal income relative to 2026. Wages and the OASDI cap on file are 2026-income dollars, so the year's nominal premium is
# deflated by I_t, taxed against them, and the revenue is returned to nominal dollars: wages and the cap both grow at I_t (an assumption;
# SSA indexes the cap to average wages). The default 1 leaves them at 2026 levels.
# esi_index: employer premium in year yr over 2026, nominal. NULL (default) = ledger_esi_index(), JCT's exclusion value per enrollee, a tax
# amount that also moves with tax rates. run_projection.R --esi_path=model passes H_t, the premium path the choice model itself uses.
ledger_path_lines <- function(S, F, eb, e, yr, prm, mt = ledger_mtr(S, F), e_nd = e, income_index = 1, esi_index = NULL) {
  if (is.null(esi_index)) esi_index <- ledger_esi_index(yr)
  stopifnot(length(esi_index) == 1L, is.finite(esi_index), esi_index > 0)
  per <- ledger_medicaid_per_enrollee_year(yr)
  age_r <- if (!is.null(prm$ledger_age_19_25_ratio)) prm$ledger_age_19_25_ratio else NA_real_
  dual_s <- if (!is.null(prm$ledger_dual_cost_share)) prm$ledger_dual_cost_share else 0
  fmap <- if (isTRUE(prm$ledger_state_fmap)) ledger_state_fmap(yr) else NULL
  med <- ledger_medicaid(S, F, e, per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)$total_B -
         ledger_medicaid(S, F, eb, per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)$total_B
  g <- (if (!is.null(prm$esi_prem_growth_2026)) prm$esi_prem_growth_2026 else LEDGER_ESI_GROWTH_2026) * esi_index / income_index
  bsplit <- isTRUE(prm$ledger_esi_budget_split)
  tb <- ledger_esi_tax_state(S, F, eb, prm, g, mt, budget_split = bsplit)
  ts <- ledger_esi_tax_state(S, F, e, prm, g, mt, budget_split = bsplit)
  tn <- if (identical(e_nd, e)) ts else ledger_esi_tax_state(S, F, e_nd, prm, g, mt, budget_split = bsplit)
  gain <- lapply(ledger_esi_change(tb, tn, ts, prm$esi_decline_passthrough), function(x) x * income_index)
  out <- list(medicaid_change_B = med, esi_revenue_gain_B = gain$gain[["total"]], esi_index = esi_index,
              esi_voluntary_employer_gain_B = gain$voluntary["total", "employer"],
              esi_voluntary_employee_gain_B = gain$voluntary["total", "employee"],
              esi_offer_change_gain_B = sum(gain$offers["total", ]))
  if (bsplit) {
    out$esi_on_budget_gain_B <- gain$gain[["on_budget"]]
    out$esi_off_budget_gain_B <- gain$gain[["off_budget"]]
  }
  out
}
