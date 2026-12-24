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
ok(abs(sum(u$wgt[ea]) / 1e6 - 19.55) < 0.01 && all(u$A_AGE[ea] >= 19), "expansion adults: 19.55M under 65 in the file (design note section 1), all aged 19 or older")
dB0 <- p3_switch_describe(p3_switch_b(procedural_ratio = 0), p); dB1 <- p3_switch_describe(p3_switch_b(procedural_ratio = 1), p)
ok(dB0$noncomplier_rows == dB1$noncomplier_rows && dB1$procedural_rows > 0 && abs(dB1$procedural_persons_m - dB1$noncomplier_persons_m) < 0.02 * dB1$noncomplier_persons_m + 1e-6 &&
     dB1$denied_rows == dB1$noncomplier_rows + dB1$procedural_rows,
   sprintf("Switch B counts: %d applicable adults (%.2fM); screen-only %d non-compliers (%.2fM); primary adds %d procedural (%.2fM, equal mass within 2%%); no scaling to CBO",
           dB0$applicable_rows, dB0$applicable_persons_m, dB0$noncomplier_rows, dB0$noncomplier_persons_m, dB1$procedural_rows, dB1$procedural_persons_m))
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
