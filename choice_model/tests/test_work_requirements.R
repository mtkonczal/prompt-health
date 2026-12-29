# test_work_requirements.R: work requirements and Medicaid redeterminations (R/17_switches.R): who is subject, exempt or removed. Part 1 by hand, Part 2 counts on the population file.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_work_requirements.R
source("choice_model/tests/helpers.R")

# ---- Part 1a: expansion states on a hand-built table ------------------------------------------------------------------------------------
mk <- function(...) { d <- data.table(...)
  for (nm in c("cov_medicaid", "cov_esi_adj", "cov_medicaid_adj", "cov_medicare")) if (!nm %in% names(d)) data.table::set(d, j = nm, value = 0L)
  if (!"wgt" %in% names(d)) data.table::set(d, j = "wgt", value = 100); d }
pa <- mk(pid = 1:9, GESTFIPS = c(39L, 55L, 39L, 39L, 39L, 39L, 6L, 39L, 13L), A_AGE = c(30L, 30L, 35L, 8L, 40L, 45L, 28L, 66L, 30L),
         pe_medicaid_eligible = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE),
         pe_medicaid_category = c("ADULT", "ADULT", "PARENT", "OLDER_CHILD", "ADULT", "NONE", "ADULT", "NONE", "NONE"),
         medicaid_chip_elig_rules = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, FALSE, FALSE),
         medicaid_chip_elig_hisim = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE),
         cov_medicaid = c(0L, 0L, 0L, 0L, 1L, 1L, 0L, 0L, 0L))
# rows: 1 ADULT in OH; 2 ADULT in WI; 3 PARENT in OH; 4 child in OH; 5 ADULT in OH who reports Medicaid; 6 reporter-only adult in OH;
#       7 ADULT in CA; 8 age 66 in OH; 9 uninsured in GA (a state with no adult group)
ok(identical(p3_expansion_states(pa), c(6L, 39L)) && identical(p3_expansion_states(pa, include_wi = TRUE), c(6L, 39L, 55L)), "switch A: the data-derived expansion set excludes Wisconsin by default (CA, OH here)")

# ---- Part 1b: Switch B on a hand-built table -------------------------------------------------------------------------------------------
pb <- mk(pid = 1:14, GESTFIPS = 39L, A_AGE = c(30L, 30L, 30L, 30L, 30L, 30L, 30L, 19L, 64L, 65L, 30L, 30L, 5L, 30L),
         pe_medicaid_eligible = TRUE, pe_medicaid_category = c(rep("ADULT", 10), "PARENT", "ADULT", "OLDER_CHILD", "ADULT"),
         medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE,
         A_USLHRS = c(40L, 10L, -4L, -1L, -1L, -1L, -1L, 10L, -1L, 10L, 10L, -1L, 0L, 10L), A_HRS1 = 0L, HRSWK = 0L, WKSWORK = 0L,
         PEARNVAL = c(30000, 3000, 0, 0, 0, 0, 0, 2000, 0, 0, 0, 0, 0, 3000),
         PRDISFLG = c(2L, 2L, 2L, 2L, 1L, 2L, 2L, 2L, 2L, 2L, 2L, 2L, 2L, 2L), PEMLR = c(1L, 7L, 1L, 7L, 7L, 6L, 7L, 7L, 7L, 7L, 7L, 7L, 0L, 7L),
         tu_id = c(1:6, 7L, 8:11, 12L, 12L, 14L), dep_child = FALSE)
# rows: 1 works 40h (compliant); 2 10h, $250 a month (non-complier); 3 hours vary, no usable hours (treated as working); 4 not in universe, no earnings (non-complier);
#       5 as 4 but disabled (exempt); 6 as 4 but PEMLR 6 (exempt); 7 as 4 but parent of a 5-year-old in the tax unit (row 13, tu 12 is not 7: see below);
#       8 age 19, 10h, $167 a month (non-complier); 9 age 64, not in universe, no earnings (non-complier); 10 age 65 (not applicable); 11 PARENT category (not applicable);
#       12 ADULT parent of the child in row 13 (tax unit 12; exempt); 13 child; 14 like row 2 (non-complier)
pb[7, tu_id := 12L]                                           # row 7 shares tax unit 12 with the 5-year-old child (row 13): exempt as a parent of a child aged 13 or under
pb[12, tu_id := 12L]
msw <- p3_switch_b(procedural_ratio = 0)
dsc <- p3_switch_describe(msw, pb)
# non-compliers expected: rows 2, 4, 8, 9, 14 (row 9: age 64, -1 hours and no earnings); exempt: 5, 6, 7, 12 (12: parent in tu 12; 12 is also -1 hours)
ok(dsc$applicable_rows == 11L, "switch B: applicable adults = ADULT category, rule-eligible, age 19-64 (rows 1-9, 12 and 14: 11 rows; not the 65-year-old, the PARENT or the child)")
ok(dsc$noncomplier_rows == 5L && dsc$denied_rows == 5L && dsc$procedural_rows == 0L, "switch B screen only (ratio 0): 5 non-compliers, nobody else denied")
ob <- msw(data.table::copy(pb))
den <- which(!ob$medicaid_chip_elig_hisim)
ok(identical(den, c(2L, 4L, 8L, 9L, 14L)) && all(ob$ptc_barred[den]) && !any(ob$ptc_barred[-den]) && !any(ob$medicaid_chip_elig_rules & !ob$medicaid_chip_elig_hisim),
   "switch B screen only: denied rows get hisim and rules FALSE and ptc_barred TRUE; everyone else untouched (hours vary with no usable hours and all exempt rows are not denied)")
mp <- p3_switch_b(procedural_ratio = 1, seed = 11L)
dp <- p3_switch_describe(mp, pb)
oc <- mp(data.table::copy(pb)); den1 <- which(!oc$medicaid_chip_elig_hisim)
drawn <- setdiff(den1, c(2L, 4L, 8L, 9L, 14L))
ok(dp$noncomplier_rows == 5L && dp$procedural_rows == 5L && dp$denied_rows == 10L && isTRUE(all.equal(dp$procedural_persons_m, dp$noncomplier_persons_m)) && length(drawn) == 5L && all(drawn %in% c(1L, 3L, 5L, 6L, 7L, 12L)),
   "switch B primary (ratio 1): an equal weighted mass of procedural losers (5 rows of weight 100) is drawn from the compliant or exempt applicable adults only")
ok(!any(den1 %in% c(10L, 11L, 13L)) && all(oc$ptc_barred[den1]) && identical(den1, which(!mp(data.table::copy(pb))$medicaid_chip_elig_hisim)), "switch B: never denies the non-applicable (age 65, PARENT, child); a fixed seed gives the same draw")
set.seed(3); r1 <- runif(1); set.seed(3); invisible(mp(data.table::copy(pb))); ok(runif(1) == r1, "switch B: the caller's RNG stream is untouched by the draw")
ok(p3_switch_describe(p3_switch_b(procedural_ratio = 0.5, seed = 11L), pb)$procedural_rows %in% c(2L, 3L), "switch B accepts fractional ratios (target 250 persons: 2 or 3 rows of 100)")
ok(errs(p3_switch_b(procedural_ratio = -1)), "switch B: a negative ratio errors")
# Corrections (all off by default). Same table plus the columns they read. Fail today: rows 2, 4, 8, 9, 14. Row 15 is an adult dependent with a younger sibling (row 16) in tax unit 20;
# row 17 is a disabled non-applicable person living with row 14.
pc <- rbind(pb, pb[c(2, 13, 10)]); pc[, pid := .I]; pc[, `:=`(PH_SEQ = pid, status_on_tax_return = "head", par1_pid = NA_integer_, par2_pid = NA_integer_, A_ENRLW = 2L, A_FTPT = 0L, UC_VAL = 0, NOW_IHSFLG = 2L, pe_medicaid_magi_tu = 0, pe_medicaid_income_level = 0, cov_marketplace_adj = 0L)]
pc[15:16, `:=`(tu_id = 20, PH_SEQ = 20L, status_on_tax_return = "qualifying child")]; pc[17, `:=`(PRDISFLG = 1L, tu_id = 21, PH_SEQ = 14L)]
pc[c(1, 2, 4, 8), `:=`(A_ENRLW = 1L, A_FTPT = c(1L, 1L, 2L, 1L))]     # full time: 1 (already complies), 2 and 8; part time: 4
pc[14, tu_id := pc$tu_id[2]]                                          # a relative of the student in row 2
pc[c(2, 9), pe_medicaid_magi_tu := c(6959, 6960)]                      # the income line is $6,960 a year
pc[c(2, 14), pe_medicaid_income_level := c(0.4360, 0.4362)]
pc[13, par1_pid := 4L]                                                # row 13, a 5-year-old, is row 4's child in another tax unit
lost <- function(...) which(!p3_switch_b(seed = 11L, ...)(data.table::copy(pc))$medicaid_chip_elig_hisim)
fails <- function(...) lost(procedural_ratio = 0, ...)
ok(identical(fails(), c(2L, 4L, 8L, 9L, 14L)) && identical(fails(school = "full_time"), c(4L, 9L, 14L)) && identical(fails(school = "any"), c(9L, 14L)), "corrections, school: only the students comply, not their relatives; part time counts only under any")
ok(identical(fails(household_income = "tax_unit"), c(2L, 4L, 8L, 14L)) && identical(fails(household_income = "person"), c(2L, 4L, 8L, 9L)), "corrections, household income: $580 a month passes and a dollar a year less doesn't; the person's own household is read separately")
ok(identical(fails(caregivers = "parents"), c(2L, 8L, 9L, 14L)) && identical(fails(caregivers = "household"), c(2L, 8L, 9L)), "corrections, caregivers: a parent in another tax unit, then anyone living with a disabled person; living with yourself doesn't count")
ok(identical(fails(child_rule = "caretakers"), c(2L, 4L, 8L, 9L, 14L, 15L)) && identical(fails(child_rule = "caretakers", school = "full_time"), c(4L, 9L, 14L, 15L)), "corrections, child rule: the adult dependent with a sibling fails; parents (rows 7 and 12) stay exempt")
sw <- data.table::copy(pc); sw[2, A_USLHRS := 30L]; sw[9, A_AGE := 60L]
# Subject: 3, 11 and 14 (30, no exemption) and 9 (60, no child). Exempt: 1 and 8 students, 2 at 30 hours, 5 and 6 disabled, 4, 7, 12 and 15 with a 5-year-old; 10 and 17 are 65.
ok(identical(which(p3_snap_work_rule(sw)), c(3L, 9L, 11L, 14L)), "corrections, SNAP work rule: exempt with a disability, a young child, full-time school, 30 hours or the pay")
base <- lost(); gone <- setdiff(base, lost(school = "full_time", paperwork = "today"))
ok(identical(gone, intersect(base, c(2L, 8L))) && !length(setdiff(lost(school = "full_time", paperwork = "today"), base)), "corrections, paperwork = today: only the students change")
ok(identical(base, lost(paperwork = "today")) && identical(p3_switch_b(seed = 11L)(data.table::copy(pb)), p3_switch_b(seed = 11L, paperwork = "today")(data.table::copy(pb))), "corrections: with every switch off, both paperwork rules give today's answer")
ok(p3_switch_describe(p3_switch_b(seed = 11L, school = "full_time"), pc)$procedural_rows == 3L, "corrections, paperwork = ratio: three failures, three paperwork losses")
sh <- data.table::copy(sw); sh[3, `:=`(A_USLHRS = -4L, A_HRS1 = 35L, PEARNVAL = 0)]     # rows 3 and 11: varying hours, 35 last week and 35 for half of last year
sh[11, `:=`(A_USLHRS = -4L, A_HRS1 = -1L, HRSWK = 35, WKSWORK = 26, PEARNVAL = 0)]; base_sh <- p3_snap_work_rule(sh)
ok(!base_sh[3] && base_sh[11], "corrections, SNAP work rule: hours that vary count last week's, else last year's average")
sh <- data.table::copy(sw); sh[3, `:=`(A_ENRLW = 1L, A_FTPT = 2L, PEARNVAL = 0, A_USLHRS = 0L)]
ok(p3_snap_work_rule(sh)[3] && !p3_snap_work_rule(sh, "any")[3], "corrections, SNAP work rule: part-time students follow the school setting")
ih <- data.table::copy(pc); f0 <- which(!p3_switch_b(procedural_ratio = 0)(data.table::copy(ih))$medicaid_chip_elig_hisim); ih[f0[1], NOW_IHSFLG := 1L]
s1 <- environment(p3_switch_b(procedural_ratio = 0, indian_health = TRUE))$select(ih); s2 <- environment(p3_switch_b(procedural_ratio = 0, school = "full_time"))$select(pc); s0 <- environment(p3_switch_b(procedural_ratio = 0))$select(pc)
ok(identical(s1$noncomplier, setdiff(s0$noncomplier, f0[1])) && f0[1] %in% s1$exempt && !(f0[1] %in% s1$meets), "corrections, Indian Health Service: only that person is excluded, and counts as exempt, not as meeting the rule")
ok(length(s2$restored) > 0 && all(s2$restored %in% s2$meets) && !any(s2$noncomplier %in% union(s2$meets, s2$exempt)) && setequal(union(s2$meets, s2$exempt), s2$compliant_or_exempt), "corrections: meets and exempt describe the corrected screen")
ok(identical(p3_frail(data.table::data.table(HEA = c(1:5, 1L, 1L)), data.table::data.table(DIS_HP = c(0L, 2L, 2L, 2L, 2L, 1L, 2L), RSNNOTW = c(0L, 2:5, 0L, 1L))), rep(c(FALSE, TRUE), c(4, 3))), "corrections, frailty: poor health, a work-limiting condition, or not working because ill or disabled; fair health and other reasons don't count")
# A flat rate: 100 people who qualify (1 to 60 on Medicaid) and 20 who fail (101 to 120, not working).
rt <- pc[rep(1, 120)]; rt[, `:=`(pid = .I, PH_SEQ = .I, tu_id = .I, cov_medicaid_adj = as.integer(.I <= 60))]; rt[101:120, `:=`(A_USLHRS = -1L, PEARNVAL = 0, A_ENRLW = 2L)]
flat <- function(rate, d = rt, ...) which(!p3_switch_b(seed = 11L, paperwork = "rate", paperwork_rate = rate, ...)(data.table::copy(d))$medicaid_chip_elig_hisim)
r0 <- flat(0); r1 <- flat(0.1); r2 <- flat(0.3); r3 <- flat(1)
ok(identical(r0, 101:120) && sum(r1 <= 60) == 6L && sum(r1 > 60 & r1 <= 100) == 4L && sum(r2 <= 60) == 18L && sum(r2 > 60 & r2 <= 100) == 12L && length(r3) == 120L, "paperwork rate: 0% loses only failures, 10% and 30% hit exactly that share of people on and off Medicaid who qualify, 100% loses everyone")
ok(all(r0 %in% r1) && all(r1 %in% r2) && all(r2 %in% r3), "paperwork rate: a higher rate only adds people")
more <- data.table::copy(rt); more[101:110, `:=`(A_ENRLW = 1L, A_FTPT = 1L)]; q <- p3_switch_describe(p3_switch_b(seed = 11L, school = "full_time", paperwork = "rate", paperwork_rate = 0.1), more)
ok(q$noncomplier_rows == 10L && q$procedural_rows == 11L && identical(flat(0, more, school = "full_time"), 111:120), "paperwork rate: people a correction restores join the group at risk, and losses follow that group, not the number of failures")
ok(errs(p3_switch_b(paperwork = "rate")) && errs(p3_switch_b(paperwork = "rate", paperwork_rate = 7)) && errs(p3_switch_b(paperwork_rate = 0.07)), "paperwork rate: missing, over 1, or given without paperwork = rate errors")
cb <- data.table::copy(pc); cb[c(2, 4), cov_marketplace_adj := 1L]; cb[4, cov_medicaid_adj := 1L]; oc <- p3_switch_b(procedural_ratio = 0, credit_bar = "not_marketplace")(data.table::copy(cb))
ok(identical(which(oc$ptc_barred), c(4L, 8L, 9L, 14L)) && identical(which(!oc$medicaid_chip_elig_hisim), c(2L, 4L, 8L, 9L, 14L)), "credit bar bound: a denied person with Marketplace coverage and no Medicaid keeps the credit; everyone still loses Medicaid")
ok(errs(p3_switch_b(school = "half_time")) && errs(p3_switch_b(snap = NA)) && errs(p3_switch_b(indian_health = "yes")) && errs(p3_switch_b(frailty = 1)) && errs(p3_switch_b(household_income = TRUE)), "corrections: unknown values error")
hb <- data.table::copy(pb); hb[4, `:=`(cov_esi_adj = 1L, cov_medicaid_adj = 1L)]
ok(p3_switch_describe(msw, hb)$held_constant_dual_adults_rows == 1L, "switch B describe(): held-constant dual adults among the denied are counted")
# Switch B hours screen (HRSWK is last YEAR's usual weekly hours in the weeks worked; A_HRS1 is LAST WEEK's hours)
hh <- mk(pid = 1:10, GESTFIPS = 39L, A_AGE = 30L, pe_medicaid_eligible = TRUE, pe_medicaid_category = "ADULT", medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE,
         A_USLHRS = c(-1L, -1L, -1L, -4L, -4L, -4L, -1L, -1L, -1L, -1L), A_HRS1 = c(0L, 0L, 40L, 10L, 0L, 0L, 0L, 0L, 0L, 0L), HRSWK = c(40L, 40L, 0L, 40L, 40L, 40L, 0L, 0L, 0L, 0L),
         WKSWORK = c(2L, 52L, 0L, 52L, 52L, 2L, 0L, 0L, 0L, 0L), PEARNVAL = c(600, 0, 0, 0, 0, 0, 0, 0, 0, 0), PRDISFLG = 2L, PEMLR = 7L,
         tu_id = c(1:6, 7L, 7L, 7L, 7L), dep_child = FALSE)
# 1: -1, 40 h x 2 weeks, $600 a year: non-complier; 2: -1, 40 h x 52 weeks: compliant; 3: -1, last week 40 h: compliant;
# 4: -4, last week 10 h (A_HRS1 takes precedence over HRSWK): non-complier; 5: -4, no last-week hours, 40 h x 52: compliant; 6: -4, 40 h x 2 weeks, no earnings: non-complier;
# 7-10: tax unit 7 = parent (7), adult dependent aged 25 with dep_child TRUE (8), a sibling aged 5 (9) and a non-dependent adult (10); all -1, no earnings, no hours
hh[8, `:=`(A_AGE = 25L, dep_child = TRUE)]; hh[9, `:=`(A_AGE = 5L, pe_medicaid_category = "OLDER_CHILD")]
dhh <- p3_switch_describe(p3_switch_b(procedural_ratio = 0), hh); ohh <- p3_switch_b(procedural_ratio = 0)(data.table::copy(hh))
ok(identical(which(!ohh$medicaid_chip_elig_hisim), c(1L, 4L, 6L, 8L)),
   "switch B hours: -1 with HRSWK 40 and WKSWORK 2 and $600 is a non-complier; HRSWK is weighted by weeks worked; A_HRS1 first under -4; an adult dependent is not exempted by a younger sibling in the tax unit; a non-dependent adult is")

# ---- Part 2: the real person file (structure and counts of affected people only) -----------------------------------------------------------------
root <- normalizePath("."); bf <- cm_base_file(root)
if (!file.exists(bf)) stop("Base person file not found: ", bf, call. = FALSE)
p <- readRDS(bf)
ok(setequal(unique(p$GESTFIPS), unname(p3_state_fips())), "the FIPS table covers exactly the GESTFIPS values in the person file (50 states and DC)")
es <- p3_expansion_states(p)
ok(length(es) == 41L && 11L %in% es && !55L %in% es && !any(c(1L, 12L, 13L, 20L, 28L, 45L, 47L, 48L, 56L) %in% es), "default Switch A set: 41 jurisdictions incl. DC, excluding Wisconsin and the nine states with no adult group")
u <- p[A_AGE <= 64]
ea <- p3_expansion_adult(u)
ok(abs(sum(u$wgt[ea]) / 1e6 - 19.03) < 0.01 && all(u$A_AGE[ea] >= 19), "expansion adults: 19.03M under 65 in the population file, all aged 19 or older")
dB0 <- p3_switch_describe(p3_switch_b(procedural_ratio = 0), p); dB1 <- p3_switch_describe(p3_switch_b(procedural_ratio = 1), p)
ok(dB0$noncomplier_rows == dB1$noncomplier_rows && dB1$procedural_rows > 0 && abs(dB1$procedural_persons_m - dB1$noncomplier_persons_m) < 0.02 * dB1$noncomplier_persons_m + 1e-6 &&
     dB1$denied_rows == dB1$noncomplier_rows + dB1$procedural_rows,
   sprintf("Switch B counts: %d applicable adults (%.2fM); screen-only %d non-compliers (%.2fM); primary adds %d procedural (%.2fM, equal mass within 2%%); no scaling to CBO",
           dB0$applicable_rows, dB0$applicable_persons_m, dB0$noncomplier_rows, dB0$noncomplier_persons_m, dB1$procedural_rows, dB1$procedural_persons_m))
who <- function(...) { q <- p3_switch_b(...)(data.table::copy(p)); which(!(q$medicaid_chip_elig_hisim %in% TRUE) & p$medicaid_chip_elig_hisim %in% TRUE) }
w0 <- who(); wa <- who(school = "full_time", paperwork = "today"); back <- setdiff(w0, wa)
ok(length(back) > 0 && !length(setdiff(wa, w0)) && all(p$A_ENRLW[back] == 1 & p$A_FTPT[back] == 1),
   sprintf("corrections on the population file, school: %d full-time students come back (%.2fM) and nobody else changes when paperwork losses are held", length(back), sum(p$wgt[back]) / 1e6))
d <- p3_switch_describe(p3_switch_b(school = "full_time", household_income = "tax_unit", caregivers = "household", child_rule = "caretakers"), p)
z <- lapply(c(0.02, 0.07, 0.13, 0.21), function(x) { a <- environment(p3_switch_b(school = "full_time", household_income = "tax_unit", paperwork = "rate", paperwork_rate = x))$select(p); on <- p$cov_medicaid_adj %in% 1
  list(rate = sum(p$wgt[a$procedural] * on[a$procedural]) / sum(p$wgt[a$compliant_or_exempt] * on[a$compliant_or_exempt]), who = a$procedural) })
ok(max(abs(vapply(z, `[[`, 0, "rate") - c(0.02, 0.07, 0.13, 0.21))) < 0.001 && all(vapply(1:3, function(i) all(z[[i]]$who %in% z[[i + 1]]$who), NA)), "paperwork rate on the population file: 2%, 7%, 13% and 21% of people on Medicaid who qualify, each inside the next")
ok(abs(d$procedural_persons_m - d$noncomplier_persons_m) < 0.02 && d$denied_rows == d$noncomplier_rows + d$procedural_rows && d$noncomplier_rows == dB1$noncomplier_rows - d$restored_rows + d$added_rows, "corrections on the population file: failures = today's, less restored, plus added; one paperwork loss per failure")
ok(dB1$held_constant_dual_adults_rows >= 0, sprintf("held-constant Medicaid+ESI dual adults among the affected are logged (%d rows, %.2fM)", dB1$held_constant_dual_adults_rows, dB1$held_constant_dual_adults_m))

# ---- Part 2b: the scenario-state contract and counts of MODELED affected people (no outcome) -----------------------------------------------------
prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
bc <- base_2026(); prm <- bc$prm
S0 <- bc$S; F0 <- bc$F; mem0 <- F0$fam$mem
modeled_pid <- c(S0$d$pid, mem0$pid)
check <- function(mod, label) {
  pc <- data.table::copy(p); po <- mod(pc)
  chg <- which(po$medicaid_chip_elig_hisim != p$medicaid_chip_elig_hisim | po$medicaid_chip_elig_rules != p$medicaid_chip_elig_rules | (if ("ptc_barred" %in% names(po)) po$ptc_barred else FALSE) %in% TRUE)
  ss <- build_scenario_state(bc, mod)
  exp_disp <- sum(p$pid[which(p$medicaid_chip_elig_hisim != po$medicaid_chip_elig_hisim)] %in% modeled_pid)
  ok(!ss$fast_path && ss$n_displaced_singles + ss$n_displaced_members == exp_disp && length(chg) > 0,
     sprintf("%s: build_scenario_state accepts it (contract passes); the modeled displaced people (%d singles, %d family members) equal the modeled rows whose flag changed (%d of %d changed rows)",
             label, ss$n_displaced_singles, ss$n_displaced_members, exp_disp, length(chg)))
  ss
}
ssB <- check(p3_switch_b(procedural_ratio = 1), "Switch B primary")
nbar_exp <- {pc <- data.table::copy(p); po <- p3_switch_b(procedural_ratio = 1)(pc); sum(po$ptc_barred %in% TRUE & p$pid %in% modeled_pid)}
nbar_ss <- sum(ssB$S$d$ptc_barred) + sum(ssB$F$fam$mem$ptc_barred)
ok(nbar_ss == nbar_exp && nbar_exp > 0, sprintf("Switch B: the barred modeled people in the scenario state (%d) equal the barred modeled rows of the modifier", nbar_ss))
rm(ssB); invisible(gc())
cat("All switch tests passed.\n")
