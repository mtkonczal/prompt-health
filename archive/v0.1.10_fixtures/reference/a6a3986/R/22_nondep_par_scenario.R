# =============================================================================
# 22_nondep_par_scenario.R   (MediKids Stage 2, Route S SCENARIO step; design: p5_medikids_stage2_design.md "Route S scenario step design", reviewer changes 1-8)
# DRAFT, never run. All functions act only on singles tables that carry par_row (sg_par ON); nothing here is called when sg_par is OFF.
# =============================================================================

# Replicate every per-row object of a state's singles side with the index returned by par_scenario_rows().
par_rep_obj <- function(x, n0, idx) {
  if (is.matrix(x) && nrow(x) == n0) return(x[idx, , drop = FALSE])
  if (is.data.frame(x) && nrow(x) == n0) return(x[idx, ])
  if (is.list(x) && !is.data.frame(x)) return(lapply(x, par_rep_obj, n0 = n0, idx = idx))
  if (is.atomic(x) && is.null(dim(x)) && is.null(names(x)) && length(x) == n0) return(x[idx])
  x
}
# Reviewer item 2: after the replication walk the state RECURSIVELY and stop on any leaf that still has the base row count n0 (when n1 != n0): a missed per-row object.
par_assert_no_stale <- function(x, n0, n1, path = "S") {
  if (n0 == n1) return(invisible(TRUE))
  if (is.matrix(x) || is.data.frame(x)) { if (nrow(x) == n0) stop("par: stale per-row object (", nrow(x), " rows = base rows) at ", path, call. = FALSE); return(invisible(TRUE)) }
  if (is.list(x)) { for (k in seq_along(x)) par_assert_no_stale(x[[k]], n0, n1, paste0(path, "$", if (is.null(names(x)) || !nzchar(names(x)[k])) k else names(x)[k])); return(invisible(TRUE)) }
  if (is.atomic(x) && is.null(dim(x)) && is.null(names(x)) && length(x) == n0) stop("par: stale per-row vector (length = base rows) at ", path, call. = FALSE)
  invisible(TRUE)
}
par_replicate_singles <- function(S, sc) {
  n0 <- nrow(S$d); idx <- sc$idx
  S$prem0 <- NULL; S$A0 <- NULL      # the base state (fast path) still carries the base-row prem0 / A0; evaluations recompute them per call, as the full path does
  if (n0 != length(unique(idx)) || max(idx) != n0) stop("par_replicate_singles: the index does not cover the base rows.", call. = FALSE)
  S$sg$P <- S$sg$P[idx, , drop = FALSE]; S$sg$S <- S$sg$S[idx, , drop = FALSE]
  S$mom <- par_rep_obj(S$mom, n0, idx)
  S$cal$cells <- par_replay_cells(S$cal$cells, idx)
  S$d <- sc$d; S$sg$d <- sc$d
  for (m in c("P", "S")) if (nrow(S$sg[[m]]) != nrow(S$d)) stop("par_replicate_singles: per-row matrix not aligned.", call. = FALSE)
  par_assert_no_stale(S, n0, nrow(S$d))
  S
}

# Called by score_policy AFTER build_scenario_state (it needs the scenario schedule). pp_scen = NULL: computed here (HEADLINE: the scenario families at the scenario schedule and
# premium factor 1; sg_par_p = "base": pp_base). The UNSPLIT state is kept (ss$par$unsplit) for the one-pass iteration and the unsplit unit-set mask chg_s0 (reviewer item 1).
# NOTE: n_changed_singles and n_displaced_singles in the state are counts of BASE (pre-split) rows.
par_apply_scenario <- function(ss, base_cal, sched_scen, prm, pp_scen = NULL) {
  if (!cm_par_on(ss$S$d)) return(ss)
  if (isTRUE(ss$par$applied)) stop("par_apply_scenario: already applied to this state.", call. = FALSE)
  pp_base <- base_cal$par$pp_base
  if (is.null(pp_base)) stop("par_apply_scenario: base_cal has no par$pp_base (calibrate_baseline with sg_par ON).", call. = FALSE)
  if (is.null(pp_scen)) pp_scen <- if (identical(prm$sg_par_p, "base")) pp_base else par_parent_prob(ss$F, prm, sched_scen, 1)
  d0 <- ss$S$d; n0 <- nrow(d0); w0 <- sum(d0$wgt); unsplit <- list(S = ss$S, chg_s = ss$chg_s, V0 = ss$V0)
  sc <- par_scenario_rows(d0, pp_base, pp_scen)
  if (any(tabulate(sc$idx, n0)[d0$par_row == "on_plan"] != 2L)) stop("par_apply_scenario: an on-plan row was not split into keep and leave copies.", call. = FALSE)   # reviewer item 8
  ss$S <- par_replicate_singles(ss$S, sc)
  if (!is.null(ss$chg_s)) ss$chg_s <- ss$chg_s[sc$idx]
  if (!is.null(ss$V0) && !is.null(ss$V0$d0)) {                       # the no-offer singles copy is aligned with S$d wherever V0$d0 is used (reviewer item 2)
    if (nrow(ss$V0$d0) != n0) stop("par_apply_scenario: V0$d0 does not have the base row count.", call. = FALSE)
    ss$V0$d0 <- ss$V0$d0[sc$idx]
    if (nrow(ss$V0$d0) != nrow(ss$S$d)) stop("par_apply_scenario: V0$d0 is not aligned with S$d.", call. = FALSE)
  }
  if (abs(sum(ss$S$d$wgt) - w0) > 1e-8 * w0) stop("par_apply_scenario: total singles weight changed.", call. = FALSE)
  ss$par <- list(pp_base = pp_base, pp_scen = pp_scen, idx = sc$idx, base_class = d0$par_row[sc$idx], applied = TRUE, p_rule = prm$sg_par_p, chg_s0 = unsplit$chg_s, unsplit = unsplit)
  ss
}

# Flows of the base on-plan persons to the scenario alternatives (millions): rows on_plan_keep + on_plan_leave; destinations sum to the on-plan weight.
par_flows <- function(ss, e) {
  d <- ss$S$d; sP <- e$sP; w <- d$wgt / 1e6
  dest <- cbind(UN = sP[, "UN"], MCD = sP[, "MCD"], ESI = sP[, "ESI"], PAR = sP[, "PAR"], MKT = rowSums(sP[, c("mB", "mS", "mG")]), OFF = rowSums(sP[, c("oB", "oS", "oG")]))
  onp <- d$par_row %in% c("on_plan_keep", "on_plan_leave")
  fl <- colSums(w[onp] * dest[onp, , drop = FALSE])
  if (abs(sum(fl) - sum(w[onp])) > 1e-9 * max(sum(w[onp]), 1)) stop("par_flows: flows do not sum to the on-plan weight.", call. = FALSE)
  notp <- !onp
  list(on_plan_m = sum(w[onp]), from_on_plan_m = fl, par_to_mcd_m = fl[["MCD"]], par_stay_m = fl[["PAR"]], par_inflow_from_not_on_plan_m = sum(w[notp] * dest[notp, "PAR"]))
}

# PAR line (own line beside ESI): predicted PAR persons, base vs scenario (millions).
par_line <- function(base_cal, ss, e) c(base = sum(base_cal$S$d$wgt * base_cal$base_eval$sP[, "PAR"]) / 1e6, scen = sum(ss$S$d$wgt * e$sP[, "PAR"]) / 1e6)

# One pass of P_scen recomputed at the SOLVED premium factors (reviewer item 7, pre-declared): the transition rows are rebuilt from the unsplit state with P_parent at `fac`,
# the premium loop is solved once more on them, and the PAR -> MCD flow is compared with the first pass. ADOPTED only if the flow moves by more than 2 percent;
# the report (both flows, relative move, adopted) is always returned. Not used with premium_loop = "fixed" (the factors are the base's, P unchanged).
par_iterate_once <- function(ss, base_cal, e, sched_scen, prm, fac, R0, be, tol_rel = 0.02) {
  if (!(is.numeric(tol_rel) && length(tol_rel) == 1 && is.finite(tol_rel))) stop("par_iterate_once: tol_rel must be one finite number (a negative value forces adoption; test only).", call. = FALSE)
  fl1 <- par_flows(ss, e)$par_to_mcd_m
  ssu <- ss; ssu$S <- ss$par$unsplit$S; ssu$chg_s <- ss$par$unsplit$chg_s; ssu$V0 <- ss$par$unsplit$V0; ssu$par <- list(applied = FALSE)
  pp2 <- par_parent_prob(ss$F, prm, sched_scen, fac)
  ss2 <- par_apply_scenario(ssu, base_cal, sched_scen, prm, pp_scen = pp2)
  e2 <- solve_premiums(ss2$S, ss2$F, prm, sched_scen, R0, verbose = FALSE, base = be, b0 = base_cal$b0)
  fl2 <- par_flows(ss2, e2)$par_to_mcd_m
  mv <- if (fl1 > 0) abs(fl2 - fl1) / fl1 else abs(fl2 - fl1)
  list(report = list(par_to_mcd_pass1_m = fl1, par_to_mcd_pass2_m = fl2, rel_move = mv, tol_rel = tol_rel, adopted = mv > tol_rel,
                     max_abs_dP = max(abs(pp2$P - ss$par$pp_scen$P))), ss = ss2, e = e2, adopted = mv > tol_rel)
}

# Singles-only DIAGNOSTIC of the same quantity (kept for the unit test and for a cross-check of the singles part of ledger_fmap100); NOT a ledger line.
par_fed_cost <- function(base_cal, ss, e, flag_col = "mk_fmap100_hisim", per = ledger_medicaid_per_enrollee()) {
  d <- ss$S$d; if (is.null(d[[flag_col]])) stop("par_fed_cost: scenario singles lack column ", flag_col, call. = FALSE)
  gm <- function(dd) as.character(ledger_member_group(dd$A_AGE, dd$pe_medicaid_group, dd$pe_chip_eligible))
  fed_of <- function(g) per$per_enrollee_fed[match(g, per$group)]; tot_of <- function(g) per$per_enrollee_total_memo[match(g, per$group)]
  g1 <- gm(d); flag <- d[[flag_col]] %in% TRUE; mcd1 <- d$wgt * e$sP[, "MCD"]
  Sb <- base_cal$S$d; mcd0 <- Sb$wgt * base_cal$base_eval$sP[, "MCD"]; g0 <- gm(Sb)
  cost1 <- sum(mcd1 * ifelse(flag, tot_of(g1), fed_of(g1)), na.rm = TRUE) / 1e9; cost0 <- sum(mcd0 * fed_of(g0), na.rm = TRUE) / 1e9
  list(flag = flag_col, flagged_mcd_m = sum(mcd1[flag]) / 1e6, flagged_cost_B = sum(mcd1[flag] * tot_of(g1)[flag], na.rm = TRUE) / 1e9,
       flagged_cost_at_regular_fmap_B = sum(mcd1[flag] * fed_of(g1)[flag], na.rm = TRUE) / 1e9, unflagged_change_B = cost1 - cost0 - sum(mcd1[flag] * tot_of(g1)[flag], na.rm = TRUE) / 1e9,
       change_B = cost1 - cost0, flagged_by_group_m = tapply(mcd1[flag], g1[flag], sum) / 1e6,
       note = "DIAGNOSTIC, singles only; the ledger line is ledger_fmap100")
}

# Held omission tallies at BASE (calibrate_baseline, sg_par ON): the on-plan nondependents by where they sit (reconciliation of addendum 3, item 4).
par_omission_base <- function(p, pp_base) {
  s0 <- p[hiu_size == 1 & A_AGE <= 64]; pp_all <- data.table::copy(pp_base)[, obs_fam := TRUE]
  rel_all <- par_release_flag(s0, pp_all); rel_d <- par_release_flag(s0, pp_base)
  yy <- p[!is.na(A_AGE) & A_AGE >= 19 & A_AGE <= 25 & nondep_child %in% TRUE & !(cov_medicare_adj %in% 1) & !(cov_other_adj %in% 1) & cov_esi_adj %in% 1 & !(NOW_OWNGRP %in% 1)]
  yy[, cls := data.table::fcase(hiu_size > 1, "multiperson", pid %in% s0$pid[rel_d], "released", pid %in% s0$pid[rel_all & !rel_d], "held_parent_non_family_alt",
                                !(parent_hiu_id %in% pp_base$hiu_id), "held_parent_outside_choice_set", default = "held_other")]
  tl <- yy[, .(persons_m = sum(wgt) / 1e6), by = cls]
  list(tally_m = stats::setNames(tl$persons_m, tl$cls), on_plan_total_m = sum(tl$persons_m), omission_other_alt_m = sum(yy$wgt[yy$cls == "held_parent_non_family_alt"]) / 1e6)
}

# Held-constant persons the scenario makes newly eligible (hisim flag flipped) but the model does not move (reporting), by age group and observed coverage label.
par_held_newly_eligible <- function(p_scen, hisim_base, S0, F0) {
  flip <- (p_scen$medicaid_chip_elig_hisim %in% TRUE) & !hisim_base
  held <- p_scen$pid %in% c(S0$sg$held_constant$pid, F0$fam$held_constant$pid)
  i <- flip & held
  ag <- data.table::fcase(p_scen$A_AGE < 19, "0-18", p_scen$A_AGE <= 25, "19-25", default = "26+")
  cv <- data.table::fcase(p_scen$cov_medicare_adj %in% 1, "Medicare", p_scen$cov_other_adj %in% 1, "Other", p_scen$cov_esi_adj %in% 1 & p_scen$cov_medicaid_adj %in% 1, "ESI + Medicaid",
                          p_scen$cov_esi_adj %in% 1, "ESI", p_scen$cov_medicaid_adj %in% 1, "Medicaid (disability category)", default = "other")
  list(total_m = sum(p_scen$wgt[i]) / 1e6, by_age_coverage_m = round(tapply(p_scen$wgt[i], list(ag[i], cv[i]), sum) / 1e6, 4))
}
