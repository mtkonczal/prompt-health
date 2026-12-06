# =============================================================================
# test_p5_nondep.R   (NewPath Phase 5, MediKids Stage 2 Route S; R/21_nondep_par.R; design: choice_model/output/p5_medikids_stage2_design.md)
# CODE gate, not a model-result gate. Part 1 (no model, seconds): params and OFF identity of the helpers, the sub-row split and its weight conservation, the
# reweight, the target / existence assertions on synthetic data (including a deliberate T3d-style typing mismatch that MUST stop). Part 2 (real base file, one base
# family setup plus two singles setups, a few minutes): person-weight conservation OFF vs ON, calibration hits targets, the pre-registered non-fitted checks printed
# as PASS/FAIL (model results, not stops).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_nondep.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")

# ---- Part 1a: params and OFF identity of the helpers --------------------------------------------------------------------------------
p0 <- cm_params()
ok(identical(p0$sg_par, FALSE) && identical(p0$sg_par_p, "scenario"), "defaults: sg_par FALSE, sg_par_p \"scenario\"")
ok(isTRUE(cm_params(sg_par = TRUE, sg_par_p = "base")$sg_par), "valid sg_par values are accepted")
ok(errs(cm_params(sg_par = NA)) && errs(cm_params(sg_par = "yes")) && errs(cm_params(sg_par_p = "x")) && errs(cm_params(sg_par_p = TRUE)), "bad sg_par arguments are errors")
d_off <- data.table(pid = 1:2, wgt = c(10, 20))
ok(identical(cm_alts_of(d_off), cm_alts) && identical(cm_nest_of(d_off), cm_nest) && identical(cm_group_of(d_off), cm_group) && identical(cm_tier_of(d_off), cm_tier) &&
   identical(cm_groups_of(d_off), c("MCD", "ESI", "MKT", "OFF")) && identical(cm_mu_of(d_off, p0), p0$mu), "OFF: a table without par_row gets exactly the old alternatives, nests, groups, tiers, mu")
ok(!cm_par_on(d_off) && identical(par_report_matrix(matrix(1, 2, 2, dimnames = list(NULL, c("UN", "ESI")))), matrix(1, 2, 2, dimnames = list(NULL, c("UN", "ESI")))), "OFF: reporting map leaves a matrix without PAR unchanged")
dd <- copy(d_off)[, par_row := "none"]
ok(cm_par_on(dd) && identical(cm_alts_of(dd), c(cm_alts, "PAR")) && cm_nest_of(dd)[["PAR"]] == "NDC" && cm_group_of(dd)[["PAR"]] == "NDC" && is.na(cm_tier_of(dd)[["PAR"]]) &&
   identical(cm_cols_of(dd, "NDC"), "PAR") && cm_mu_of(dd, p0)[["NDC"]] == 1, "ON: PAR is alternative 10, own nest NDC (mu 1), own group, no tier")
ok(identical(cm_cols_of(d_off, "MKT"), c("mB", "mS", "mG")) && identical(cm_cols_of(dd, "MKT"), c("mB", "mS", "mG")), "cm_cols_of reproduces the old group columns")

# ---- Part 1b: BASE rule (no split), SCENARIO transition rows, zero-policy identity ------------------------------------------------------------------------
mk <- function(pid, wgt, nd, par_hiu, esi = 0, own = 0, med = 0, age = 20) data.table(pid = pid, wgt = wgt, nondep_child = nd, parent_hiu_id = par_hiu, cov_esi_adj = esi, NOW_OWNGRP = own,
        cov_medicaid_adj = med, cov_medicare_adj = 0, cov_other_adj = 0, pe_medicaid_category = "NONE", A_AGE = age, obs = ifelse(med == 1, "MCD", "UN"))
d1 <- rbind(mk(1, 100, TRUE, 10),                    # nondependent, parent observed on EF1: PAR available in the base
            mk(2, 50, TRUE, 10, esi = 1, own = 0),   # on-plan: obs NDC
            mk(3, 80, FALSE, NA_real_),              # not a nondependent
            mk(4, 40, TRUE, 99),                     # parent not in the set: no option
            mk(5, 30, TRUE, 11),                     # parent in the set but observed on UN: no option in the base (gain branch in a scenario)
            mk(6, 20, TRUE, 12))                     # parent observed on EPO1
sg1 <- list(d = d1, P = matrix(seq_len(nrow(d1) * 2), nrow(d1)), S = matrix(seq_len(nrow(d1) * 2) * 10, nrow(d1)))
pp <- data.table(hiu_id = c(10, 11, 12), P = c(0.6, 0.8, 0.3), alt = c("EF1", "UN", "EPO1"), obs_fam = c(TRUE, FALSE, TRUE))
sp <- par_split(sg1, pp); d2 <- sp$d
ok(nrow(d2) == 6L && identical(d2$par_row, c("avail_all", "on_plan", "none", "none", "none", "avail_all")), "base: NO split; PAR option iff the parent is OBSERVED on EF*/EPO*/ECD* (on-plan rows included); classes as specified")
ok(identical(d2$wgt, d1$wgt) && identical(d2$par_type, c("EF", "EF", NA, NA, "OTHER", "EPO_ECD")) && identical(d2$par_avail, c(TRUE, TRUE, FALSE, FALSE, FALSE, TRUE)) && sum(d2$obs == "NDC") == 1L && d2$obs[2] == "NDC",
   "base: weights unchanged; parent type EF / EPO_ECD / OTHER; only the on-plan row is observed on NDC")
pb <- data.table(hiu_id = c(10, 11, 12), P = c(0.6, 0.8, 0.3))
ps <- data.table(hiu_id = c(10, 11, 12), P = c(0.3, 0.9, 0.6))
sc <- par_scenario_rows(d2, pb, ps); e <- sc$d
ok(nrow(e) == 10L && identical(e$par_row, c("avail", "unavail", "on_plan_keep", "on_plan_leave", "none", "none", "avail", "unavail", "avail", "unavail")), "scenario: avail_all, on_plan and (parent in set, no base option) rows are split; the others are not")
ok(isTRUE(all.equal(e$wgt, c(50, 50, 25, 25, 80, 40, 15, 15, 20, 0))) && abs(sum(e$wgt) - sum(d1$wgt)) < 1e-9,
   "scenario weights: keep = min(P_scen/P_base, 1) (0.5; 1 where P rises), gain = max(P_scen - P_base, 0)/(1 - P_base) (0.5); persons conserved")
ok(identical(e$no_force_ndc, e$par_row == "on_plan_leave") && !any(e$par_avail[e$par_row %in% c("unavail", "on_plan_leave")]) && all(e$par_avail[e$par_row %in% c("avail", "on_plan_keep")]), "scenario: leaving rows are not forced back and have no PAR; kept and gained rows have PAR")
ok(identical(sc$idx, c(1L, 1L, 2L, 2L, 3L, 4L, 5L, 5L, 6L, 6L)), "scenario: base-row index returned (for replaying cells and spending rows)")
z <- par_scenario_rows(d2, pb, pb)$d
ok(identical(z$wgt[z$par_avail], c(100, 50, 0, 20)) && all(z$wgt[z$par_row %in% c("unavail", "on_plan_leave") & z$pid %in% c(1, 2, 6)] == 0) && abs(sum(z$wgt) - sum(d1$wgt)) < 1e-9,
   "ZERO POLICY: scenario = base probabilities gives exactly the base weights on every available row (keep = 1), zero weight on the leaving copies; persons conserved")
ok(z$wgt[z$par_row == "avail" & z$pid == 5] == 0 && z$wgt[z$par_row == "unavail" & z$pid == 5] == 30, "ZERO POLICY: a nondependent with no base option gains nothing (gain = 0): all weight stays on the unavailable row")
ok(errs(par_scenario_rows(d2, pb, ps[hiu_id != 10])), "scenario: a parent HIU missing from the scenario table is an error")
ok(is.na(cm_params()$sg_mcd_oop_1925) && cm_params()$sg_par_oop == 1 && identical(cm_params()$sg_par_cells, "cell") && errs(cm_params(sg_par_oop = 0)) && errs(cm_params(sg_par_cells = "x")) && errs(cm_params(sg_mcd_oop_1925 = 2)),
   "addendum params: sg_par_oop 1, sg_par_cells \"cell\", sg_mcd_oop_1925 NA; invalid values are errors")
dm <- data.table(mk_oop_1925 = c(TRUE, FALSE)); pm <- cm_params()
ok(identical(cm_mcd_share(data.table(a = 1:2), pm, 0), pm$mcd_oop_share) && identical(cm_mcd_share(dm, pm), pm$mcd_oop_share) && identical(cm_mcd_share(dm, pm, 0), c(0, pm$mcd_oop_share)) && errs(cm_params(sg_mcd_oop_1925 = 0)),
   "Medicaid cost sharing: scalar unless the scenario marks rows AND a share is passed (scenario_spec$mcd_oop_1925); then 0 on marked rows only; the base parameter must stay NA")
bad <- copy(d2)[1, wgt := wgt + 5]
ok(errs(par_assert_conservation(bad, NULL)), "conservation assertion stops when sub-rows do not sum to the person weight")
ok(errs(par_assert_conservation(rbind(d2, d2[1]), NULL)), "conservation assertion stops on a duplicate sub-row / person")
fl <- par_release_flag(rbind(mk(1, 1, TRUE, 10, esi = 1), mk(2, 1, TRUE, 10, esi = 1, own = 1), mk(3, 1, TRUE, 10, esi = 1, med = 1), mk(4, 1, TRUE, 99, esi = 1), mk(5, 1, FALSE, NA, esi = 1), mk(6, 1, TRUE, 11, esi = 1)), pp)
ok(identical(fl, c(TRUE, FALSE, FALSE, FALSE, FALSE, FALSE)), "release: only an on-plan nondependent whose parent is OBSERVED on a family employer alternative, with no other hold (policyholder, ESI + Medicaid, parent not in set, parent observed elsewhere, not a nondependent: stay held)")

# ---- Part 1c: the target / existence assertions, on a small hand-built calibration problem ---------------------------------------------
sy <- data.table(pid = 1:12, wgt = rep(10, 12), wgt0 = 10, par_row = rep(c("none", "avail", "on_plan"), 4), par_avail = rep(c(FALSE, TRUE, TRUE), 4),
                 obs = rep(c("UN", "MCD", "NDC"), 4), elig = TRUE)
sy[, `:=`(par_P = 0.5)]
Asy <- cbind(UN = TRUE, MCD = TRUE, ESI = TRUE, mB = TRUE, mS = TRUE, mG = TRUE, oB = TRUE, oS = TRUE, oG = TRUE, PAR = sy$par_avail)
key <- list(MCD = rep("all", 12), ESI = rep("all", 12), MKT = rep("all", 12), OFF = rep("all", 12), NDC = ifelse(sy$par_row == "none", NA_character_, "all"))
dl <- lapply(setNames(cm_groups_of(sy), cm_groups_of(sy)), function(g) c(all = 0))
tg <- list(MCD = c(all = 40), ESI = c(all = 0.1), MKT = c(all = 0.1), OFF = c(all = 0.1), NDC = c(all = 40))
ok(errs(par_assert_targets(sy, Asy, key, dl, tg)), "assertion stops when targets do not match any observed alternative (ESI target 0.1 with no ESI row)")
sy2 <- copy(sy)[, obs := ifelse(par_row == "none", "ESI", obs)]; sy2[par_row == "avail", obs := "MCD"]
tg2 <- list(MCD = c(all = 40), ESI = c(all = 40), MKT = c(all = 0.5), OFF = c(all = 0.5), NDC = c(all = 40))
ok(errs(par_assert_targets(sy2, Asy, key, dl, tg2)), "assertion stops on a MKT target of 0.5 that no observed alternative produces (target != prediction under the observed alternatives)")
# a clean problem: every group has an observed row, every observed alternative is available, targets strictly inside the reachable range
sy3 <- copy(sy)
sy3[, obs := ifelse(par_row == "none", rep_len(c("UN", "ESI", "MKT", "OFF"), .N), ifelse(par_row == "on_plan", "NDC", "MCD"))]
A3 <- Asy
tg3 <- list(); for (g in cm_groups_of(sy3)) tg3[[g]] <- setNames(sum(sy3$wgt[sy3$obs == g]), "all")
ok(!errs(par_assert_targets(sy3, A3, key, dl, tg3)), "clean synthetic problem passes all three assertions (feature == target for every group, per-cell existence, observed alternatives available)")
# the NDC target must equal the on-plan weight
tg4 <- tg3; tg4$NDC <- tg4$NDC + 1
ok(errs(par_assert_targets(sy3, A3, key, dl, tg4)), "assertion stops when the NDC target differs from the on-plan weight (typing mismatch)")
# observed alternative must be available
A5 <- A3; A5[sy3$obs == "NDC", "PAR"] <- FALSE
ok(errs(par_assert_targets(sy3, A5, key, dl, tg3)), "assertion stops when an observed alternative is not available")

# ---- Part 1d: the PAR alternative in the singles matrices (shifter, nests) -----------------------------------------------------------
dsh <- copy(sy3)[, `:=`(fpl_band = "f_lt100", age_band = "a_le30")]
Sh <- cm_shift_matrix(dsh, list(MCD = rep("all", 12), ESI = rep("all", 12), MKT = rep("all", 12), OFF = rep("all", 12), NDC = key$NDC), list(MCD = c(all = 1), ESI = c(all = 2), MKT = c(all = 3), OFF = c(all = 4), NDC = c(all = 5)), c(B = 0, S = 0, G = 0))
ok(ncol(Sh) == 10L && all(Sh[sy3$par_row != "none", "PAR"] == 5) && all(Sh[sy3$par_row == "none", "PAR"] == 0) && all(Sh[, "MCD"] == 1) && all(Sh[, "ESI"] == 2), "shifter matrix: PAR gets delta_NDC only in rows with a PAR option (NA cell: 0); other columns as before")

cat("Part 1 done\n")
if (!file.exists(cm_base_file(normalizePath(".")))) { cat("no base file: Part 2 skipped\n"); quit(save = "no") }

# ---- Part 2: real base file ------------------------------------------------------------------------------------------------------------------------
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules()
plans <- build_plan_designs(p, cm_params())
F <- setup_families(p, cm_params(), sch$current_law_2026, plans)
pp_base <- par_parent_prob(F, cm_params())
ok(nrow(pp_base) == nrow(F$fam$hiu) && all(pp_base$P >= 0 & pp_base$P <= 1 + 1e-12), "P_parent: one value per family HIU, in [0, 1]")
S0 <- setup_singles(p, cm_params(), sch$current_law_2026, plans)
prmS <- cm_params(sg_par = TRUE); S1 <- setup_singles(p, prmS, sch$current_law_2026, plans, pp_base)
ok(!cm_par_on(S0$d) && is.null(S0$cal$delta$NDC), "OFF: the singles table has no par_row and the calibration no NDC shifter")
w0 <- sum(S0$d$wgt) + sum(S0$sg$held_constant$wgt); w1 <- sum(S1$d$wgt) + sum(S1$sg$held_constant$wgt)
ok(abs(w0 - w1) < 1e-6 * w0, sprintf("person weight conserved OFF vs ON, modeled + held (%.3fM vs %.3fM)", w0 / 1e6, w1 / 1e6))
onp <- sum(S1$d$wgt[S1$d$par_row == "on_plan"]) / 1e6
ok(onp > 0, sprintf("released on-plan nondependents: %.3fM (the count gate says 8.054M on a parent's plan, 1.412M of them with a parent outside the choice set)", onp))
ok(abs(sum(S1$cal$targets$NDC) / 1e6 - onp) < 1e-9 && all(S1$d$par_row %in% c("on_plan", "avail_all", "none")) && nrow(S1$d) == nrow(unique(S1$d, by = "pid")), "NDC targets sum to the on-plan weight; base rows are one per person (no split)")
Pr1 <- cm_predict(S1$d, cm_base_utility(S1$d, prmS, S1$prem0, S1$mom), S1$A0, S1$cal, prmS)
for (g in cm_groups_of(S1$d)) {
  pr <- cm_group_pred(Pr1, S1$d, g, S1$d$wgt, S1$cal$cells[[g]], names(S1$cal$delta[[g]]))
  ok(max(abs(log(S1$cal$targets[[g]]) - log(pr))) < 1e-5, sprintf("ON: group %s predicted equals its targets by cell (max |log ratio| %.1e)", g, max(abs(log(S1$cal$targets[[g]]) - log(pr)))))
}
ok(max(abs(rowSums(Pr1) - 1)) < 1e-9, "ON: probabilities sum to 1 in every row (so each sub-row, hence each person, is counted once)")

# ---- the non-fitted checks (pre-registered; PASS / FAIL are model results, printed, not stops) ----------------------------------------------------
pa <- data.table(hiu_id = F$fam$hiu$hiu_id, alt = fm_alts[F$oa$idx])
nf <- par_nonfitted(S1$d, Pr1, pa)
cat(sprintf("\nnon-fitted checks on %.3fM nondependents with a parent observed on EF*/EPO*/ECD* (observed: 19-21 0.774, 22-25 0.686; parent EF 0.753, EPO 0.449):\n", nf$n_persons_M)); print(round(nf$by_age, 3)); print(round(nf$by_parent_type, 3))
gapAge <- nf$by_age[["19-21"]] - nf$by_age[["22-25"]]; gapPar <- nf$by_parent_type[["EF"]] - nf$by_parent_type[["EPO"]]
okAge <- gapAge >= 0.044; okPar <- gapPar >= 0.15                      # addendum 1: graded on the GAP (half the observed 0.088 and 0.304)
cat(sprintf("CHECK E2 age gap (pred 19-21 minus 22-25 = %.3f >= 0.044; observed 0.088): %s\n", gapAge, if (okAge) "PASS" else "FAIL"))
cat(sprintf("CHECK E3 parent-type gap (pred EF minus EPO = %.3f >= 0.15; observed 0.304): %s%s\n", gapPar, if (okPar) "PASS" else "FAIL", if (okPar) "" else "  (pre-declared consequence: the cell_type arm becomes the HEADLINE)"))
cat("ALL OK\n")
