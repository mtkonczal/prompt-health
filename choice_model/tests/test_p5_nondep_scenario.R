# =============================================================================
# test_p5_nondep_scenario.R   (MediKids Stage 2, Route S SCENARIO step; R/22_nondep_par_scenario.R)  DRAFT, never run.
# Part 1 (synthetic, seconds): replication of per-row objects by the transition index, flows, PAR line, federal cost with the 100 percent FMAP rule, conservation.
# Part 2 (real base file; calibrate_baseline with sg_par ON, then score_policy): zero-policy identity, eligibility-only identity (sg_par_p = "base"), one MediKids Stage 2
# scenario (assertions only; model results are printed, not graded).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_nondep_scenario.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")

# ---- Part 1a: replication ----------------------------------------------------------------------------------------------------------------
mk <- function(pid, wgt, nd, par_hiu, esi = 0, own = 0, med = 0, age = 20) data.table(pid = pid, wgt = wgt, nondep_child = nd, parent_hiu_id = par_hiu, cov_esi_adj = esi, NOW_OWNGRP = own,
        cov_medicaid_adj = med, cov_medicare_adj = 0, cov_other_adj = 0, pe_medicaid_category = "NONE", A_AGE = age, obs = ifelse(med == 1, "MCD", "UN"))
d1 <- rbind(mk(1, 100, TRUE, 10), mk(2, 50, TRUE, 10, esi = 1), mk(3, 80, FALSE, NA_real_), mk(4, 40, TRUE, 99), mk(5, 30, TRUE, 11), mk(6, 20, TRUE, 12))
pp <- data.table(hiu_id = c(10, 11, 12), P = c(0.6, 0.8, 0.3), alt = c("EF1", "UN", "EPO1"), obs_fam = c(TRUE, FALSE, TRUE))
sg1 <- list(d = d1, P = matrix(seq_len(12), 6), S = matrix(seq_len(12) * 10, 6)); sb <- par_split(sg1, pp)
S0 <- list(d = sb$d, sg = list(d = sb$d, P = sb$P, S = sb$S), mom = list(plan = list(ESI = list(e = seq(1, 6), v = seq(11, 16))), un = list(e = seq(21, 26), v = seq(31, 36)), gen_claims = NULL),
           cal = list(cells = list(MCD = letters[1:6], NDC = c("x", "x", NA, NA, NA, "y"))))
ps <- data.table(hiu_id = c(10, 11, 12), P = c(0.3, 0.9, 0.6))
sc <- par_scenario_rows(S0$d, pp[, .(hiu_id, P)], ps); S1 <- par_replicate_singles(S0, sc)
ok(nrow(S1$d) == 10L && nrow(S1$sg$P) == 10L && nrow(S1$sg$S) == 10L && length(S1$mom$plan$ESI$e) == 10L && length(S1$mom$un$v) == 10L && length(S1$cal$cells$MCD) == 10L, "replication: every per-row object has one entry per transition row")
ok(identical(S1$sg$P[, 1], S0$sg$P[sc$idx, 1]) && identical(S1$mom$plan$ESI$e, S0$mom$plan$ESI$e[sc$idx]) && identical(S1$cal$cells$NDC, S0$cal$cells$NDC[sc$idx]) && identical(S1$d$pid, S0$d$pid[sc$idx]), "replication: the copies carry the base row's spending, moments, cells and pid")
ok(abs(sum(S1$d$wgt) - sum(S0$d$wgt)) < 1e-9, "replication: total singles weight conserved")
ok(errs(par_replicate_singles(S0, list(d = sc$d, idx = sc$idx[-1]))), "replication: an index that does not cover the base rows is an error")
# roundoff guard (Stage 2 MN abort): a gainer whose parent has Pb = 0.993451 and a scenario row sum of 1 + 2e-16 must give non-negative sub-row weights that sum to wgt0, gain in [0, 1]
pbR <- data.table(hiu_id = c(10, 11, 12), P = c(0.6, 0.993451, 0.3)); psR <- data.table(hiu_id = c(10, 11, 12), P = c(0.6, 1 + 2e-16, 0.3))
ok(psR$P[2] > 1, "roundoff guard: the scenario probability of the test row is above 1")
scR <- par_scenario_rows(S0$d, pbR, psR); rr <- scR$d[scR$idx == 5L]
ok(all(scR$d$wgt >= 0) && !anyNA(scR$d$wgt) && abs(sum(rr$wgt) - rr$wgt0[1]) < 1e-9 * rr$wgt0[1], "roundoff guard: weights are non-negative and the two sub-rows of the gainer sum to its weight")
ok(all(rr$par_row %in% c("avail", "unavail")) && abs(rr$wgt[rr$par_row == "avail"] / rr$wgt0[1] - 1) < 1e-12, "roundoff guard: the gain is in [0, 1] (clamped to 1 here: avail weight = wgt0, unavail weight = 0)")

ok(errs(par_assert_no_stale(list(a = matrix(0, 6, 2), b = list(v = seq_len(10))), 6, 10)) && !errs(par_assert_no_stale(list(a = matrix(0, 10, 2), b = c(x = 1)), 6, 10)), "stale-object walk: a leaf still at the base row count stops; replicated leaves and named vectors pass")
# ---- Part 1b: flows, PAR line, apply wrapper ---------------------------------------------------------------------------------------------
n <- nrow(S1$d); sP <- matrix(0, n, 10, dimnames = list(NULL, cm_alts_par)); sP[, "UN"] <- 0.1; sP[, "MCD"] <- 0.4; sP[, "ESI"] <- 0.1; sP[, "mS"] <- 0.1; sP[, "oS"] <- 0.1; sP[, "PAR"] <- 0.2
ss <- list(S = S1, par = list(base_class = S0$d$par_row[sc$idx], applied = TRUE)); e <- list(sP = sP)
fl <- par_flows(ss, e)
ok(abs(fl$on_plan_m * 1e6 - 50) < 1e-6 && abs(sum(fl$from_on_plan_m) - fl$on_plan_m) < 1e-12 && abs(fl$par_to_mcd_m * 1e6 - 50 * 0.4) < 1e-6, "flows: the on-plan person's weight is split over destinations and sums back (PAR to MCD = weight x P(MCD))")
sPbad <- sP; sPbad[, "UN"] <- 0.2
ok(errs(par_flows(ss, list(sP = sPbad))), "flows: probabilities that do not sum to 1 stop the flow accounting")
base_cal0 <- list(S = list(d = S0$d), base_eval = list(sP = {m <- matrix(0, 6, 10, dimnames = list(NULL, cm_alts_par)); m[, "PAR"] <- 0.5; m}))
pl <- par_line(base_cal0, ss, e)
ok(abs(pl[["base"]] * 1e6 - 0.5 * sum(S0$d$wgt)) < 1e-6 && abs(pl[["scen"]] * 1e6 - 0.2 * sum(S1$d$wgt)) < 1e-6, "PAR line: predicted persons on PAR, base and scenario")

# ---- Part 1c: federal cost with the 100 percent FMAP rule -----------------------------------------------------------------------------
dd <- data.table(wgt = c(1e6, 1e6, 1e6), A_AGE = c(22, 22, 30), pe_medicaid_group = c("aca_expansion_adult", "not_eligible", "aca_expansion_adult"), pe_chip_eligible = FALSE, mk_fmap100_hisim = c(TRUE, TRUE, FALSE))
sPm <- matrix(0, 3, 10, dimnames = list(NULL, cm_alts_par)); sPm[, "MCD"] <- 1
b0 <- list(S = list(d = copy(dd)[, wgt := c(0, 0, 1e6)]), base_eval = list(sP = sPm))
ssf <- list(S = list(d = dd)); per <- ledger_medicaid_per_enrollee()
fc <- par_fed_cost(b0, ssf, list(sP = sPm), per = per)
tot_a <- per$per_enrollee_total_memo[per$group == "aca_adult"]; tot_o <- per$per_enrollee_total_memo[per$group == "adult_other"]; fed_a <- per$per_enrollee_fed[per$group == "aca_adult"]
ok(abs(fc$flagged_cost_B - (1e6 * tot_a + 1e6 * tot_o) / 1e9) < 1e-9 && abs(fc$flagged_mcd_m - 2) < 1e-12, "federal cost: flagged (newly eligible) persons are costed at 100 percent of the total per-enrollee cost, by group")
ok(abs(fc$change_B - (1e6 * tot_a + 1e6 * tot_o + 1e6 * fed_a - 1e6 * fed_a) / 1e9) < 1e-9 && abs(fc$unflagged_change_B) < 1e-9, "federal cost: the unflagged person (already enrolled, unchanged) adds nothing; change = the flagged cost")
ok(fc$flagged_cost_B > fc$flagged_cost_at_regular_fmap_B, "federal cost: 100 percent FMAP costs more than the regular federal share")
ok(errs(par_fed_cost(b0, list(S = list(d = dd[, mk_fmap100_hisim := NULL])), list(sP = sPm), per = per)), "federal cost: a missing flag column is an error")
cat("Part 1 done\n")
if (!file.exists(cm_base_file(normalizePath(".")))) { cat("no base file: Part 2 skipped\n"); quit(save = "no") }

# ---- Part 2: real base file -----------------------------------------------------------------------------------------------------------------
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params())
prm <- cm_params(sg_par = TRUE, sg_par_cells = "cell_type")                  # the headline arm after the E3 fail (addendum 1)
bc <- calibrate_baseline(p, prm, sch$current_law_2026, plans)                # also asserts P_parent through the scenario path == the F$prem0 / F$A0 version
tl <- bc$par$tally_m                                                         # reviewer item 8: exact check against the merged tally (millions, 3 decimals)
ok(abs(bc$par$on_plan_total_m - 8.054) < 5e-4 && abs(tl[["released"]] - 6.052) < 5e-4 && abs(tl[["held_parent_non_family_alt"]] - 0.176) < 5e-4 && abs(tl[["held_parent_outside_choice_set"]] - 1.398) < 5e-4 &&
   abs(tl[["held_other"]] - 0.388) < 5e-4 && abs(tl[["multiperson"]] - 0.040) < 5e-4, "base_cal$par tally equals the merged tally (8.054 = 6.052 + 0.176 + 1.398 + 0.388 + 0.040)")
bc_off <- calibrate_baseline(p, cm_params(), sch$current_law_2026, plans)
ok(is.null(bc_off$par) && !("par" %in% names(bc_off)), "OFF: base_cal has no par element")
ok(errs(score_policy(bc_off, list(label = "x", sched_scen = sch$current_law_2026, mcd_oop_1925 = 0))), "mcd_oop_1925 with sg_par OFF is an error")

# ---- zero policy in tiers, through force_full = TRUE (the fast path is bypassed) --------------------------------------------------------------------
carry <- function(ss) with(ss$par, { d <- ss$S$d; (base_class != "none" & d$par_row %in% c("avail", "on_plan_keep")) | (base_class == "none" & d$par_row %in% c("unavail", "none")) })
zero_tiers <- function(z, lab, tol_agg, exact_rows = TRUE, agg_check = TRUE) {
  ss <- z$state; k <- carry(ss); d <- ss$S$d
  ok(identical(ss$par$idx[k], seq_len(nrow(bc$S$d))), sprintf("%s: exactly one carrying copy per base row, in base order", lab))
  ok(identical(d$wgt[k], bc$S$d$wgt) && all(d$wgt[!k] == 0), sprintf("%s TIER A: weights of the base rows are identical() and every leaving / gain copy has weight exactly 0", lab))
  if (exact_rows) ok(identical(z$eval$sP[k, ], bc$base_eval$sP), sprintf("%s TIER A: per-row probabilities of the carrying copies are identical() to the base evaluation", lab))
  cv <- z$coverage; rel <- abs(cv$change) / pmax(abs(cv$base), 1e-9)
  mx <- max(rel[cv$base > 1e-6], 0); mxa <- max(abs(cv$change))
  cat(sprintf("%s TIER B/C: max |rel| coverage %.3e (max abs change %.3e million); PAR line %.12f vs %.12f; net change %.3e; R %.3e\n", lab, mx, mxa, z$stage2$par_line_m[["scen"]], z$stage2$par_line_m[["base"]],
              z$ledger$net_change_B, abs(z$diagnostics$R - z$diagnostics$R0)))
  if (agg_check) ok(mx <= tol_agg && abs(z$stage2$par_line_m[["scen"]] - z$stage2$par_line_m[["base"]]) <= tol_agg * max(z$stage2$par_line_m[["base"]], 1) && abs(z$ledger$net_change_B) <= tol_agg * 100, sprintf("%s: aggregates within %.0e", lab, tol_agg))   # solve: the restated tier C assertions above govern (addendum 4)
}
zf <- score_policy(bc, list(label = "zero fixed", sched_scen = sch$current_law_2026, premium_loop = "fixed", force_full = TRUE), include = c("state", "eval"))
ok(!zf$diagnostics$fast_path, "force_full ran the FULL path")
ok(max(abs(zf$state$par$pp_scen$P - zf$state$par$pp_base$P)) == 0, "ZERO POLICY: P_scen equals P_base exactly (same function, schedule and factor)")
zero_tiers(zf, "zero policy, premium_loop fixed", 1e-12)
zs <- score_policy(bc, list(label = "zero solve", sched_scen = sch$current_law_2026, premium_loop = "solve", force_full = TRUE), include = c("state", "eval"))
zo <- score_policy(bc_off, list(label = "zero OFF solve", sched_scen = sch$current_law_2026, premium_loop = "solve"))      # the OFF model's own zero-policy solve deviation (addendum 4)
dev_phi <- function(x) max(abs(1 - unlist(x$premiums$factors_scen) / unlist(x$premiums$factors_base)))
dv <- c(sg_par = dev_phi(zs), OFF = dev_phi(zo)); dc <- c(sg_par = max(abs(zs$coverage$change)), OFF = max(abs(zo$coverage$change))); dn <- c(sg_par = abs(zs$ledger$net_change_B), OFF = abs(zo$ledger$net_change_B))
dpl <- abs(zs$stage2$par_line_m[["scen"]] - zs$stage2$par_line_m[["base"]])
cat(sprintf("TIER C (solve), deviations from the base, sg_par vs OFF model: |1 - phi| %.3e vs %.3e; coverage max abs %.3e vs %.3e million; net %.3e vs %.3e B; PAR line %.3e million\n", dv[1], dv[2], dc[1], dc[2], dn[1], dn[2], dpl))
ok(dv[["sg_par"]] <= 1e-6 && dc[["sg_par"]] <= 1e-5 && dpl <= 1e-5 && dn[["sg_par"]] <= 1e-3, "zero policy, premium_loop solve, TIER C at solver scale: |1 - phi| <= 1e-6, coverage max abs <= 1e-5 million, PAR line within 1e-5 million, net within 1e-3 B")
ok(dv[["sg_par"]] <= 2 * dv[["OFF"]] && dc[["sg_par"]] <= 2 * dc[["OFF"]] && dn[["sg_par"]] <= 2 * dn[["OFF"]], "zero policy, premium_loop solve: the sg_par deviation does not exceed 2x the OFF model's own zero-policy solve deviation (phi, coverage, net)")
zero_tiers(zs, "zero policy, premium_loop solve", NA_real_, exact_rows = FALSE, agg_check = FALSE)   # structural checks only (weights identical, copies 0, one carrier per row); the numbers are asserted above
z0 <- score_policy(bc, list(label = "zero fast", sched_scen = sch$current_law_2026, premium_loop = "fixed"))
ok(z0$diagnostics$fast_path, "the fast path also runs (no eligibility change, no forced full state)")

# ---- eligibility-only identity (sg_par_p = "base": P fixed at base, so keep = 1 and gain = 0 under any eligibility change) ----------------------------
bcb <- bc; bcb$prm <- utils::modifyList(bc$prm, list(sg_par_p = "base"))     # sg_par_p is read only by the scenario step; the base calibration does not use it
mkm <- p5_medikids(age_lt = 26, stage2 = TRUE)
eb <- score_policy(bcb, list(label = "MediKids S2, P fixed", sched_scen = sch$current_law_2026, elig_modifier = mkm, mcd_oop_1925 = 0, premium_loop = "fixed"), include = "state")
kb <- carry(eb$state)
ok(identical(eb$state$S$d$wgt[kb], bc$S$d$wgt) && all(eb$state$S$d$wgt[!kb] == 0), "ELIGIBILITY-ONLY identity (sg_par_p = base): carrying copies keep the base weights and the other copies have weight 0")

# ---- MediKids Stage 2 scenario at m = 1, premium loop solved, P_scen headline (assertions only; model results are printed, not graded) -----------------
sc1 <- score_policy(bc, list(label = "MediKids Stage 2", sched_scen = sch$current_law_2026, elig_modifier = mkm, mcd_oop_1925 = 0), include = "state")
ok(abs(sum(sc1$state$S$d$wgt) - sum(bc$S$d$wgt)) < 1e-6 * sum(bc$S$d$wgt), "MediKids Stage 2: total singles weight conserved across the transition rows")
ok(abs(sum(sc1$stage2$flows$from_on_plan_m) - sc1$stage2$flows$on_plan_m) < 1e-9, "MediKids Stage 2: flows from the on-plan persons sum to their weight")
ok(!is.null(sc1$ledger$fmap100) && any(grepl("100% FMAP", sc1$ledger$cy$line)) && abs(sc1$ledger$net_change_B - sc1$ledger$cy$change_B[nrow(sc1$ledger$cy)]) < 1e-12, "MediKids Stage 2: ONE labeled FMAP line is in cy and net_change_B (the last cy row)")
fm <- sc1$ledger$fmap100
ok(abs(fm$headline$singles_total_B + fm$headline$families_total_B - fm$adj_total_B) < 1e-9 && abs(fm$headline$new_B + fm$headline$reclass_B - fm$adj_total_B) < 1e-9, "FMAP line: singles + families and new + reclassification both add to the total")
# ---- the ADOPTED branch of par_iterate_once (forced: par_iter_tol = -1 adopts the second pass whatever the move) -------------------------------------------------
ad <- score_policy(bc, list(label = "forced adoption", sched_scen = sch$current_law_2026, elig_modifier = mkm, mcd_oop_1925 = 0, par_iter_tol = -1), include = c("state", "eval"))
ok(isTRUE(ad$stage2$iteration$adopted), "ADOPTED branch: the second pass was adopted (forced)")
ok(identical(ad$state$par$chg_s0, sc1$state$par$chg_s0) && length(ad$state$par$chg_s0) == nrow(bc$S$d), "ADOPTED branch: the adopted state carries the unsplit mask chg_s0, equal to the first pass's")
ok(!is.null(ad$state$held_newly_eligible) && identical(ad$state$held_newly_eligible, sc1$state$held_newly_eligible), "ADOPTED branch: the adopted state carries held_newly_eligible")
ok(nrow(ad$eval$sP) == nrow(ad$state$S$d) && abs(sum(ad$state$S$d$wgt) - sum(bc$S$d$wgt)) < 1e-6 * sum(bc$S$d$wgt), "ADOPTED branch: e (second pass) has the adopted state's rows and the singles weight is conserved")
ok(abs(sum(ad$stage2$flows$from_on_plan_m) - ad$stage2$flows$on_plan_m) < 1e-9, "ADOPTED branch: flows computed on the adopted pair sum to the on-plan weight")
cvs <- ad$coverage[scope == "singles" & unit_set == "all" & convention == "esi_priority" & fpl_def == "fpl" & band == "ALL"]
ok(abs(sum(cvs$scen) - sum(ad$state$S$d$wgt) / 1e6) < 1e-6, "ADOPTED branch: coverage (singles, all, ALL bands, all groups incl. PAR) equals the adopted singles weight")
ok(abs(ad$ledger$net_change_B - ad$ledger$cy$change_B[nrow(ad$ledger$cy)]) < 1e-12 && !is.null(ad$ledger$fmap100), "ADOPTED branch: the ledger is built on the adopted pair (FMAP line present, net equals the last cy row)")
# ---- FMAP line by age x unit, and in Stage 1 runs (sg_par OFF) ------------------------------------------------------------------------------------------------
fa <- ad$ledger$fmap100
ok(abs(sum(fa$headline$by_age_unit$total_B) - fa$adj_total_B) < 1e-12 && abs(fa$adj_0_18_B + fa$adj_19_25_B + fa$adj_26p_B - fa$adj_total_B) < 1e-12 && grepl("0-25", fa$label), "FMAP line: by age x unit adds to the total; the label states the 0-25 range")
s1m <- score_policy(bc_off, list(label = "Stage 1 FMAP line", sched_scen = sch$current_law_2026, elig_modifier = p5_medikids(age_lt = 19L), premium_loop = "fixed"))
ok(!is.null(s1m$ledger$fmap100) && abs(s1m$ledger$fmap100$adj_19_25_B) < 1e-12 && s1m$ledger$fmap100$flagged_age_range[2] <= 18 && any(grepl("100% FMAP", s1m$ledger$cy$line)), "Stage 1 (sg_par OFF): the same FMAP line exists, covers ages 0-18 only (the 19-25 part is exactly 0)")
cat("scenario outcomes are NOT printed by this test (the scenario pre-registration is not written); assertions only\nALL OK\n")
