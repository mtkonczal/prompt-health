# =============================================================================
# Measured wall time 2026-11-29: 2.1 min (2:03 total incl. startup), thread-pinned, one R process (log: choice_model/output/test_p5_kids_2026-11-29.log).
# Test for p5_kids_all (R/20_kids_switch.R) and the new_mcd_rule scenario field (R/16_scenario.R). In the run_gates.sh test list.
# Gate budget under 10 min: one calibration, one real-file scenario-state build for the kids switch (ss1), two for the new_mcd_rule arms. score_policy-level
# checks (known-list, validation, offer_two_way refusal, undocumented = include state) are NOT here. Pattern as in choice_model/tests/test_switches.R.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_kids.R
# Part 1: hand-built table (no data). Part 2: the scenario-state contract on the real person file (about 1.5 min calibration), counts only.
# NO coverage outcome is computed or printed: assertions concern which people the switch touches.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
.t_start <- proc.time()[["elapsed"]]
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
# if the draft lives in its own file instead of 17_switches.R, source it here:
if (!exists("p5_kids_all")) source("choice_model/R/20_kids_switch.R")
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }

# ---- Part 1: hand-built table ---------------------------------------------------------------------------------------------------
# rows (wgt 100 each):
#  1 child 8, OH, not eligible, citizen, FPL 450, HIU 10 (size 3)  -> newly eligible
#  2 child 17, OH, not eligible, citizen, FPL 300, HIU 10          -> newly eligible
#  3 adult 40, OH, not eligible, HIU 10                            -> untouched (adult; not a child, so not counted out of scope)
#  4 child 5, OH, already eligible by rules, FPL 90                -> already eligible, untouched
#  5 child 12, TX, reporters-only (hisim TRUE, rules FALSE)        -> counted, untouched
#  6 child 9, TX, not eligible, UNDOCUMENTED, FPL 250              -> excluded under keep_pe, flipped under include
#  7 child 19, OH, not eligible                                    -> age 19 is not a child (adult row)
#  8 child 3, CA, not eligible, citizen, FPL 600, HIU 20           -> newly eligible (CA)
#  9 child 2, OH, FPL 150, Medicare, HIU 15 (size 2)               -> flipped but held constant by the FAMILY rule (cov_medicare_adj)
# 10 child 6, OH, LPR noncitizen entered 2025 (PEINUSYR 29), FPL 200 -> flipped under lpr_bar "override"; excluded under "keep"
# 11 child, age NA, OH                                             -> out of scope (na_age)
# 12 child 4, OH, single HIU (size 1), ESI as a non-policyholder   -> flipped but held constant by the SINGLES rule (NOW_OWNGRP != 1), which fm_member_held_constant would NOT hold
pa <- data.table(pid = 1:12, hiu_id = c(10L, 10L, 10L, 11L, 12L, 13L, 14L, 20L, 15L, 16L, 17L, 18L),
  hiu_size = c(3L, 3L, 3L, 2L, 2L, 2L, 2L, 2L, 2L, 2L, 2L, 1L),
  GESTFIPS = c(39L, 39L, 39L, 39L, 48L, 48L, 39L, 6L, 39L, 39L, 39L, 39L), A_AGE = c(8L, 17L, 40L, 5L, 12L, 9L, 19L, 3L, 2L, 6L, NA, 4L), wgt = 100,
  pe_medicaid_eligible = c(F, F, F, T, F, F, F, F, F, F, F, F),
  pe_medicaid_category = c("NONE", "NONE", "NONE", "OLDER_CHILD", "NONE", "NONE", "NONE", "NONE", "NONE", "NONE", "NONE", "NONE"),
  medicaid_chip_elig_rules = c(F, F, F, T, F, F, F, F, F, F, F, F), medicaid_chip_elig_hisim = c(F, F, F, T, T, F, F, F, F, F, F, F),
  lawful_present = c(T, T, T, T, T, F, T, T, T, T, T, T),
  pe_immigration_status = c("CITIZEN", "CITIZEN", "CITIZEN", "CITIZEN", "CITIZEN", "UNDOCUMENTED", "CITIZEN", "CITIZEN", "CITIZEN", "LEGAL_PERMANENT_RESIDENT", "CITIZEN", "CITIZEN"),
  PRCITSHP = c(1L, 1L, 1L, 1L, 1L, 5L, 1L, 1L, 1L, 5L, 1L, 1L), PEINUSYR = c(0L, 0L, 0L, 0L, 0L, 20L, 0L, 0L, 0L, 29L, 0L, 0L),
  pe_aca_magi_fpl_pct = c(450, 300, 450, 90, 120, 250, 200, 600, 150, 200, 100, 100),
  cov_medicare_adj = c(0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 1L, 0L, 0L, 0L), cov_other_adj = 0L, cov_esi_out = 0L,
  cov_esi_adj = c(0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 1L), cov_medicaid_adj = c(0L, 0L, 0L, 1L, 1L, 0L, 0L, 0L, 0L, 0L, 0L, 0L),
  NOW_OWNGRP = c(0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 2L))
ok("pe_immigration_status" %in% names(pa), "the person table carries pe_immigration_status (base_file/R/06_taxes_eligibility.R:306; run_base_file.R:73-74)")
ok(identical(pa$pe_immigration_status == "UNDOCUMENTED", !pa$lawful_present), "!lawful_present equals UNDOCUMENTED row for row on the hand-built table (the real-file version of this check is in Part 2)")

m0 <- p5_kids_all()
o <- m0(data.table::copy(pa))
ok(identical(o$medicaid_chip_elig_hisim, c(T, T, F, T, T, F, F, T, T, T, F, T)) && identical(o$medicaid_chip_elig_rules, c(T, T, F, T, F, F, F, T, T, T, F, T)),
   "default: newly eligible children (rows 1, 2, 8, 9, 10, 12) flip both flags; adults, NA age, undocumented (keep_pe) and reporters-only rows are unchanged; the LPR child within 5 years flips (override)")
ok(identical(pa$medicaid_chip_elig_hisim[1], FALSE), "the modifier edits only the copy it is given")
ok(!any(o$medicaid_chip_elig_rules & !o$medicaid_chip_elig_hisim), "contract: rules is never TRUE where hisim is FALSE")
ok(identical(o[, setdiff(names(o), c("medicaid_chip_elig_rules", "medicaid_chip_elig_hisim")), with = FALSE], pa[, setdiff(names(pa), c("medicaid_chip_elig_rules", "medicaid_chip_elig_hisim")), with = FALSE]),
   "nothing but the two eligibility flags is touched")
oi <- p5_kids_all(undocumented = "include")(data.table::copy(pa))
ok(oi$medicaid_chip_elig_hisim[6] && oi$medicaid_chip_elig_rules[6] && !oi$medicaid_chip_elig_hisim[3], "undocumented = include: the undocumented child flips, adults still do not")
ok2 <- p5_kids_all(lpr_bar = "keep")(data.table::copy(pa))
ok(!ok2$medicaid_chip_elig_hisim[10] && ok2$medicaid_chip_elig_hisim[1] && !ok2$medicaid_chip_elig_hisim[6], "lpr_bar = keep: the LPR child inside the 5-year window stays ineligible; citizens still flip")
oo <- p5_kids_all(states = "OH")(data.table::copy(pa))
ok(oo$medicaid_chip_elig_hisim[1] && !oo$medicaid_chip_elig_hisim[8] && !oo$medicaid_chip_elig_hisim[6], "states = OH: CA and TX children keep their flags")
of <- p5_kids_all(fpl_max = 400)(data.table::copy(pa))
ok(!of$medicaid_chip_elig_hisim[1] && of$medicaid_chip_elig_hisim[2] && !of$medicaid_chip_elig_hisim[8], "fpl_max = 400: the 450% and 600% children stay ineligible, the 300% child flips")
oa <- p5_kids_all(age_max = 17L)(data.table::copy(pa))
ok(identical(oa$medicaid_chip_elig_hisim, o$medicaid_chip_elig_hisim), "age_max = 17 gives the same flags on this table (no 18-year-old in it)")

d <- p3_switch_describe(m0, pa)
ok(d$affected_rows == sum(o$medicaid_chip_elig_hisim != pa$medicaid_chip_elig_hisim | o$medicaid_chip_elig_rules != pa$medicaid_chip_elig_rules) && d$affected_rows == 6L &&
   isTRUE(all.equal(d$affected_persons_m, 600 / 1e6)), "describe(): affected rows (6, 600 persons) equal the rows whose flags changed")
ok(d$already_eligible_rows == 1L && d$reporters_only_untouched_rows == 1L && d$undocumented_excluded_rows == 1L && d$newly_eligible_rows == 6L,
   "describe(): 1 already eligible, 1 reporters-only, 1 undocumented excluded, 6 newly eligible")
ok(unname(d$children_out_of_scope_rows["na_age"]) == 1L && unname(d$children_out_of_scope_rows["other_state"]) == 0L, "describe(): the NA-age row is counted out of scope, no other-state rows for states = all")
dO <- p3_switch_describe(p5_kids_all(states = "OH", fpl_max = 400), pa)
ok(unname(dO$children_out_of_scope_rows["other_state"]) == 3L && unname(dO$children_out_of_scope_rows["above_fpl_max"]) == 1L && unname(dO$children_out_of_scope_rows["na_age"]) == 1L,
   "describe(states = OH, fpl_max = 400): out of scope = 3 children in TX/CA (rows 5, 6, 8), 1 above the cap (row 1), 1 NA age")
ok(d$lpr_5yr_candidate_rows == 1L && isTRUE(d$lpr_5yr_identifiable) && p3_switch_describe(p5_kids_all(lpr_bar = "keep"), pa)$lpr_5yr_excluded_rows == 1L,
   "describe(): the LPR 5-year candidate is counted under override and excluded under keep")
ok(d$affected_held_constant_rows == 2L, "describe(): two flipped children are held constant (row 9 by the family rule, row 12 by the singles rule that differs from the family rule)")
ok(isTRUE(all.equal(sum(d$by_state_m), d$affected_persons_m)) && isTRUE(all.equal(sum(d$by_fpl_band_m), d$affected_persons_m)) && isTRUE(all.equal(sum(d$by_state_band$persons_m), d$affected_persons_m)),
   "describe(): the by-state, by-band and state-by-band tables each sum to the affected persons")
pb <- data.table::copy(pa)[, pe_immigration_status := NULL]
ok(errs(p3_switch_describe(p5_kids_all(), pb), "pe_immigration_status"), "without pe_immigration_status the modifier stops (no silent fallback)")

ok(errs(p5_kids_all(states = "ZZ"), "two-letter") && errs(p5_kids_all(undocumented = "x"), "keep_pe") && errs(p5_kids_all(lpr_bar = "x"), "override") && errs(p5_kids_all(fpl_max = -1)), "argument validation")
ok(errs(p5_kids_all()(data.table::copy(pa)[, A_AGE := NULL]), "A_AGE"), "a missing required column is an error, not a silent no-op")

# ---- Part 2: the scenario-state contract on the real person file ---------------------------------------------------------------
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE)
stopifnot(length(bf) == 1L)
p <- readRDS(bf)
prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
cat("calibrating the base (one time)...\n")
bc <- calibrate_baseline(p, prm, cl, p_file = bf)
S0 <- bc$S; F0 <- bc$F; modeled_pid <- c(S0$d$pid, F0$fam$mem$pid)
check <- function(mod, label) {
  pc <- data.table::copy(p); po <- mod(pc)
  chg <- which(po$medicaid_chip_elig_hisim != p$medicaid_chip_elig_hisim | po$medicaid_chip_elig_rules != p$medicaid_chip_elig_rules)
  ok(length(chg) > 0 && all(p$A_AGE[chg] <= 18L), sprintf("%s: %d rows change, all children", label, length(chg)))
  ok(!any(po$medicaid_chip_elig_rules & !po$medicaid_chip_elig_hisim), sprintf("%s: rules implies hisim on the real file", label))
  dd <- p3_switch_describe(mod, p)
  ok(dd$affected_rows == length(chg), sprintf("%s: describe() affected rows (%d) equal the rows whose flags changed", label, dd$affected_rows))
  ss <- build_scenario_state(bc, mod)    # accepts the modifier: row set, pid order and held-constant membership unchanged
  n_mod_changed <- sum(p$pid[chg] %in% modeled_pid)
  ok(!ss$fast_path && n_mod_changed > 0, sprintf("%s: build_scenario_state accepts it; %d of the %d changed rows are modeled (the rest are held constant)", label, n_mod_changed, length(chg)))
  ok(ss$n_displaced_singles + ss$n_displaced_members == 0L, sprintf("%s: nobody is displaced (a pure eligibility GAIN: shifter_rule has no effect on gains, see design section 4)", label))
  # structural changes appear on the changed modeled rows only
  ok(ss$n_changed_singles + ss$n_changed_hiu > 0, sprintf("%s: changed singles/HIUs = %d / %d", label, ss$n_changed_singles, ss$n_changed_hiu))
  ss
}
ok("pe_immigration_status" %in% names(p) && all(c("PEINUSYR", "PRCITSHP", "hiu_size") %in% names(p)), "the real person file carries pe_immigration_status, PEINUSYR, PRCITSHP and hiu_size")
ok(identical(p$pe_immigration_status == "UNDOCUMENTED", !(p$lawful_present %in% TRUE)), "real file: !lawful_present equals UNDOCUMENTED row for row (base_file/R/07_legal_status.R:101)")
ss1 <- check(p5_kids_all(), "kids, all states, keep_pe")   # kept: reused below as the no-field state (ss_none)
# (the undocumented = "include" scenario-state check, ss2, runs only in the runner self-test: it costs a second state build)
# the count gate numbers, printed for the pre-registration (counts only)
d1 <- p3_switch_describe(p5_kids_all(), p); d2 <- p3_switch_describe(p5_kids_all(undocumented = "include"), p)
ok(d2$affected_rows == d1$affected_rows + d1$undocumented_excluded_rows, "include adds exactly the undocumented children that keep_pe excluded")
cat(sprintf("COUNT GATE (informational): children in scope %.2fM; already eligible %.2fM; reporters-only %.2fM; undocumented excluded %.2fM; newly eligible %.2fM (%.2fM held constant)\n",
            d1$children_in_scope_m, d1$already_eligible_m, d1$reporters_only_untouched_m, d1$undocumented_excluded_m, d1$affected_persons_m, d1$affected_held_constant_m))

# ---- Part 3: new_mcd_rule (R/16_scenario.R patch; scenario field, default "base_cell") ---------------------------------------------
# Contract: OFF (base_cell) is the same state as a call without the field and never builds Nn; neutral / donor_cell change ONLY the MCD shifter of newly
# eligible members of cover type MCD, by exactly the amounts the rule defines; displaced-only modifiers are untouched by the rule.
mod <- p5_kids_all()
fl_pid <- p$pid[p$medicaid_chip_elig_hisim %in% FALSE & mod(data.table::copy(p))$medicaid_chip_elig_hisim %in% TRUE]    # newly eligible pids (all ages <= 18 by construction)
ok(length(fl_pid) > 0 && all(p$A_AGE[match(fl_pid, p$pid)] <= 18L), sprintf("Part 3: %d newly eligible children in the person file", length(fl_pid)))
# (a) argument validation, before any heavy work
ok(errs(build_scenario_state(bc, mod, new_mcd_rule = "bogus"), "must be"), "new_mcd_rule: an unknown value is an error in build_scenario_state ('must be base_cell, neutral or donor_cell')")
ok(errs(build_scenario_state(bc, mod, new_mcd_rule = "neutral", displaced_income = list(rule = "cps_runrate")), "displaced_income"),
   "new_mcd_rule != base_cell together with displaced_income != none is refused (base vs scenario band asymmetry, see the patch comment)")
# (the score_policy known-list / validation / offer_two_way refusals need a full score_policy run: runner self-test only)
# (b) OFF is identical to no field, and does not compute Nn (counted through fm_member_type, which only the Nn block calls extra on a pure gain)
cnt_calls <- function(expr) { orig <- fm_member_type; n <- 0L; assign("fm_member_type", function(...) { n <<- n + 1L; orig(...) }, envir = globalenv())
  on.exit(assign("fm_member_type", orig, envir = globalenv())); force(expr); n }
ss_none <- ss1   # the state built by check() above: build_scenario_state(bc, mod), no field
ss_off <- NULL;  c_off  <- cnt_calls(ss_off  <- build_scenario_state(bc, mod, new_mcd_rule = "base_cell"))
ok(identical(ss_none$F$cal$shift, ss_off$F$cal$shift) && identical(ss_none$S$cal, ss_off$S$cal) && identical(ss_none$F$tc, ss_off$F$tc),
   "OFF: new_mcd_rule = base_cell gives the identical state (family shifter matrix, singles calibration, type counts) as a call without the field")
ss_neu <- NULL; c_neu <- cnt_calls(ss_neu <- build_scenario_state(bc, mod, new_mcd_rule = "neutral"))
ok(c_neu > c_off, sprintf("OFF builds no Nn: fm_member_type calls %d (base_cell) < %d (neutral)", c_off, c_neu))
# (c) neutral: the family shifter matrix differs from OFF exactly by -Nn * (base MCD delta of the HIU's cell + segment term), nowhere else
F0 <- bc$F; mem1 <- ss_off$F$fam$mem
nn_matrix <- function(F, flipped) {            # independent recomputation of the count of newly eligible members of type MCD, per HIU and alternative
  mem <- F$fam$mem; N <- matrix(0, nrow(F$fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts)); isnew <- mem$pid %in% flipped
  for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(mem, a)); r <- rowsum(as.numeric(ty == "MCD" & isnew), mem$h, reorder = TRUE); N[as.integer(rownames(r)), a] <- r[, 1] }
  N }
Nn_t <- nn_matrix(ss_off$F, fl_pid)
ok(sum(Nn_t) > 0, sprintf("Part 3: %.0f newly eligible member-alternative slots of type MCD in the test's own count", sum(Nn_t)))
cv <- unname(F0$cal$delta[["MCD"]][F0$cal$cells[["MCD"]]])
seg0 <- F0$cal$segment
segterm <- if (!is.null(seg0) && "MCD" %in% names(seg0$d)) unname(seg0$d[["MCD"]]) * as.numeric(seg0$exposed) else 0
d_neu <- ss_neu$F$cal$shift - ss_off$F$cal$shift
exp_neu <- -Nn_t * (cv + segterm)
ok(max(abs(d_neu - exp_neu)) < 1e-9 && all(d_neu[Nn_t == 0] == 0), "neutral: shifter matrix changes by exactly -Nn x (MCD delta + segment term) and is bit-equal where no newly eligible MCD member sits")
ok(identical(ss_neu$F$tc, ss_off$F$tc) && identical(ss_neu$F$mom, ss_off$F$mom) && identical(ss_neu$F$fam$mem$pub, ss_off$F$fam$mem$pub),
   "neutral: type counts, moments and eligibility are unchanged (only the shifter matrix moves)")
# singles: the MCD cell key of newly eligible singles is NA (shifter 0); all other keys and all other groups are as OFF
new_s <- !bc$S$d$elig_mcd & ss_off$S$d$elig_mcd
kn <- ss_neu$S$cal$cells[["MCD"]]; ko <- ss_off$S$cal$cells[["MCD"]]
ok(all(is.na(kn[new_s])) && identical(kn[!new_s], ko[!new_s]) && identical(ss_neu$S$cal$cells[c("ESI", "MKT", "OFF")], ss_off$S$cal$cells[c("ESI", "MKT", "OFF")]) && identical(ss_neu$S$cal$delta, ss_off$S$cal$delta),
   sprintf("neutral, singles (%d newly eligible): MCD key NA only on them; every other key, group and delta as OFF", sum(new_s)))
rm(ss_neu); invisible(gc())
# (d) donor_cell: shift differs from OFF by exactly Nn x (donor delta - own-cell delta), donor restricted to rule-eligible observed children
ss_don <- build_scenario_state(bc, mod, new_mcd_rule = "donor_cell")
dn <- p5_donor_mcd(bc$S, bc$F, bc$prm)
dkm <- unname(dn$F[paste(ss_off$F$fam$hiu$fpl_band, ss_off$F$fam$hiu$age_band, sep = "|")]); dvm <- unname(F0$cal$delta[["MCD"]][dkm]); dvm[is.na(dvm)] <- 0
d_don <- ss_don$F$cal$shift - ss_off$F$cal$shift
ok(max(abs(d_don - Nn_t * (dvm - cv))) < 1e-9 && all(d_don[Nn_t == 0] == 0), "donor_cell: shifter matrix changes by exactly Nn x (donor delta - own-cell delta), nowhere else (the segment term is kept, as for displaced members)")
ok(all(names(dn$F) %in% outer(c("f_lt100", "f_100_138", "f_138_250", "f_250_400", "f_gt400"), c("a_le30", "a_31_50", "a_51p"), paste, sep = "|")) &&
   all(dn$F[!is.na(dn$F)] %in% c(names(F0$cal$delta[["MCD"]]))), "donor map: one key per (band, age band) cell, each a calibrated MCD cell or NA (= neutral)")
# hand-checked: a cell whose OWN support (observed rule-eligible children on MCD) is >= min_cell_n maps to itself
m0 <- F0$fam$mem; hu0 <- F0$fam$hiu
sup <- c(tapply((m0$obs_type %in% "MCD") & (m0$A_AGE %in% 0:18) & (m0$medicaid_chip_elig_rules %in% TRUE), paste(hu0$fpl_band[m0$h], hu0$age_band[m0$h], sep = "|"), sum))
big <- names(sup)[sup >= bc$prm$min_cell_n & names(sup) %in% names(F0$cal$delta[["MCD"]])]
ok(length(big) > 0 && all(unname(dn$F[big]) == big), sprintf("donor map: the %d cells with own support >= min_cell_n (%d) map to themselves", length(big), bc$prm$min_cell_n))
kd <- ss_don$S$cal$cells[["MCD"]]
ok(identical(kd[!new_s], ko[!new_s]) && identical(ss_don$F$tc, ss_off$F$tc), "donor_cell, singles: keys differ from OFF only on newly eligible singles; type counts unchanged")
rm(ss_don); invisible(gc())
# (d2) singles path, which the kids modifier never reaches (0 newly eligible singles there): a TEST-ONLY modifier flips about 50 currently ineligible,
# non-held-constant ADULT singles (rules = hisim = TRUE). Not a policy: it exists only to exercise the singles keys of new_mcd_rule.
sing_pid <- p$pid[(p$hiu_size %in% 1L) & (p$A_AGE >= 19L) & !(p$medicaid_chip_elig_hisim %in% TRUE) & !p5_held_constant(p) & p$pid %in% bc$S$d$pid]
sing_pid <- utils::head(sort(sing_pid), 50L)
mod_s <- function(pc) { pc[pc$pid %in% sing_pid, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]; pc }
ss_s0 <- build_scenario_state(bc, mod_s); ss_sn <- build_scenario_state(bc, mod_s, new_mcd_rule = "neutral"); ss_sd <- build_scenario_state(bc, mod_s, new_mcd_rule = "donor_cell")
new_s2 <- !bc$S$d$elig_mcd & ss_s0$S$d$elig_mcd
ok(sum(new_s2) > 0, sprintf("singles test modifier: %d of %d chosen adult singles are newly eligible in the singles state (cannot pass vacuously)", sum(new_s2), length(sing_pid)))
k0 <- ss_s0$S$cal$cells[["MCD"]]; kn2 <- ss_sn$S$cal$cells[["MCD"]]; kd2 <- ss_sd$S$cal$cells[["MCD"]]
ok(all(is.na(kn2[new_s2])) && identical(unname(kn2[!new_s2]), unname(k0[!new_s2])) && identical(ss_sn$S$cal$cells[c("ESI", "MKT", "OFF")], ss_s0$S$cal$cells[c("ESI", "MKT", "OFF")]),
   "singles, neutral: the MCD keys of the flipped singles are NA, all other keys and groups identical to OFF")
exp_d <- unname(dn$S[paste(bc$S$d$fpl_band[new_s2], bc$S$d$age_band[new_s2], sep = "|")])     # the BASE band, as in the code
ok(identical(unname(kd2[new_s2]), exp_d) && identical(unname(kd2[!new_s2]), unname(k0[!new_s2])),
   "singles, donor_cell: the flipped singles' keys equal p5_donor_mcd()$S at the BASE band; all other keys identical to OFF")
rm(ss_s0, ss_sn, ss_sd); invisible(gc())
# (e) a displaced-only modifier is untouched by the rule (no newly eligible members): Switch A state under neutral = under base_cell
mA <- p3_switch_a()
ssA0 <- build_scenario_state(bc, mA); ssA1 <- build_scenario_state(bc, mA, new_mcd_rule = "neutral")
ok(identical(ssA0$F$cal$shift, ssA1$F$cal$shift) && identical(ssA0$S$cal, ssA1$S$cal), "Switch A (displaced only): new_mcd_rule = neutral changes nothing (no newly eligible members)")
rm(ssA0, ssA1); invisible(gc())
ok(TRUE, "NOT tested here (score_policy runs, minutes each; runner self-test): known-list acceptance, score_policy validation, the offer_two_way refusal, undocumented = include state")

cat(sprintf("All p5 kids switch tests passed. Wall time %.1f min (thread-pinned, one R process).\n", (proc.time()[["elapsed"]] - .t_start) / 60))
