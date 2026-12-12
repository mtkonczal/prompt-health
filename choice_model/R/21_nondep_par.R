# =============================================================================
# 21_nondep_par.R   (NewPath Phase 5, MediKids Stage 2, Route S; design: choice_model/output/p5_medikids_stage2_design.md, v2 + "Route S pre-registration")
# A nondependent 19-25 (own single HIU, parent in the family choice set) gets ONE extra singles alternative PAR "on a parent's family plan" (marginal premium 0),
# available with weight P_parent via available / unavailable sub-rows. Everything is gated by prm$sg_par (default FALSE). When OFF, a singles table has no
# `par_row` column and every helper below returns the existing constants, so every existing function is numerically the old function.
# Replication-mode departure from CBO's double copy (hisim2_spec/01_household_choice.md:38-40,145-153): there is no family copy; see the design doc.
# Typing rule (T3d lesson): the PAR member type is "NDC" in the shifter, the target AND the prediction. It is mapped to ESI only in REPORTING (cm_enrollment, p2_coverage).
# =============================================================================

cm_alts_par  <- c(cm_alts, "PAR")
cm_nest_par  <- c(cm_nest, PAR = "NDC")
cm_group_par <- c(cm_group, PAR = "NDC")
cm_tier_par  <- c(cm_tier, PAR = NA_character_)
cm_par_on     <- function(d) "par_row" %in% names(d)
cm_alts_of    <- function(d) if (cm_par_on(d)) cm_alts_par else cm_alts
cm_nest_of    <- function(d) if (cm_par_on(d)) cm_nest_par else cm_nest
cm_group_of   <- function(d) if (cm_par_on(d)) cm_group_par else cm_group
cm_tier_of    <- function(d) if (cm_par_on(d)) cm_tier_par else cm_tier
cm_groups_of  <- function(d) if (cm_par_on(d)) c("MCD", "ESI", "MKT", "OFF", "NDC") else c("MCD", "ESI", "MKT", "OFF")
cm_mu_of      <- function(d, prm) if (cm_par_on(d)) c(prm$mu, NDC = 1) else prm$mu
cm_cols_of    <- function(d, g) { gr <- cm_group_of(d); names(gr)[gr %in% g] }

# THE group feature: predicted weighted mass of group g by cell. cm_calibrate() and the assertions below both call it, so target and prediction cannot be typed differently.
cm_group_pred <- function(Pm, d, g, w, key, levs) c(tapply(w * rowSums(Pm[, cm_cols_of(d, g), drop = FALSE]), factor(key, levels = levs), sum))

par_alts_fam <- c("EF1", "EF2", "EPO1", "EPO2", "ECD1", "ECD2")

# P_parent by family HIU: the parent HIU's probability of a family employer alternative (EF*/EPO*/ECD*), from a families object F (setup_families output).
# Columns: P (predicted probability), alt (observed alternative), obs_fam (parent OBSERVED on EF*/EPO*/ECD*: the BASE availability rule, addendum 1).
# sched = NULL: the base-year premiums stored in F (base calibration). sched given (scenario state): premiums at that schedule and factor phi, availability with the
# observed alternatives forced as in eval_both (R/10_premium_loop.R:108-116). Returns data.table(hiu_id, P).
par_parent_prob <- function(F, prm, sched = NULL, phi = 1) {
  fam <- F$fam
  prem <- if (is.null(sched)) F$prem0 else fm_premiums(fam, prm, sched, factor = phi)
  A <- if (is.null(sched)) F$A0 else { a <- fm_availability(fam, prm, prem); a[fm_force_index(F, nrow(a))] <- TRUE; fm_pub_dominance(a, F, prm) }   # D87: F$A0 already carries it
  Pr <- F$probs(fm_base_utility(fam, prm, prem, F$mom) + F$cal$shift, A)
  alt <- fm_alts[F$oa$idx]                                     # observed alternatives are base-year data: never re-derived in a scenario (R/16_scenario.R:32)
  data.table::data.table(hiu_id = fam$hiu$hiu_id, P = rowSums(Pr[, intersect(par_alts_fam, colnames(Pr)), drop = FALSE]), alt = alt, obs_fam = alt %in% par_alts_fam)
}

# Rows of build_singles() that Route S releases from the hold: a nondependent (flag from base_file/R/03_hiu.R:88) in a SINGLE HIU, covered as an ESI non-policyholder
# (a parent's plan), whose parent HIU is in the family choice set, and not held for any OTHER reason (Medicare, other coverage, ESI + Medicaid, disability Medicaid).
par_release_flag <- function(s, par_parents) {
  nd <- s$nondep_child %in% TRUE
  onp <- s$cov_esi_adj %in% 1 & !(s$NOW_OWNGRP %in% 1)
  other_hold <- s$cov_medicare_adj %in% 1 | s$cov_other_adj %in% 1 | (s$cov_esi_adj %in% 1 & s$cov_medicaid_adj %in% 1) | s$pe_medicaid_category %in% disability_medicaid_categories
  nd & onp & !other_hold & s$parent_hiu_id %in% par_parents$hiu_id[par_parents$obs_fam %in% TRUE]   # addendum 2: the parent must be OBSERVED on EF*/EPO*/ECD*; otherwise the row stays held constant
}

# BASE singles with a PAR option (addendum 1 of the pre-registration): NO split in the base. A nondependent has the PAR option iff the parent HIU is OBSERVED on
# EF*/EPO*/ECD* (the same rule as for on-plan rows, whose observed alternative is forced available). Row classes (par_row):
#   "on_plan"    released on-plan nondependent: obs = "NDC", PAR available (forced)
#   "avail_all"  nondependent not on the plan, parent observed on a family employer alternative: PAR available
#   "none"       everything else (no PAR option)
# Scenario sub-rows (par_scenario_rows below) split these by transition probabilities conditional on the base state. par_type: the parent's observed alternative type,
# "EF" or "EPO_ECD" (or "OTHER" for a parent observed elsewhere), used only by the sg_par_cells = "cell_type" arm.
par_split <- function(sg, par_parents) {
  d <- data.table::copy(sg$d); n <- nrow(d)
  nd <- d$nondep_child %in% TRUE & d$parent_hiu_id %in% par_parents$hiu_id
  m <- match(d$parent_hiu_id, par_parents$hiu_id)
  of <- par_parents$obs_fam[m] %in% TRUE; alt <- par_parents$alt[m]
  onp <- nd & d$cov_esi_adj %in% 1 & !(d$NOW_OWNGRP %in% 1)
  cl <- ifelse(onp, "on_plan", ifelse(nd & of, "avail_all", "none"))
  data.table::set(d, j = "wgt0", value = d$wgt)
  data.table::set(d, j = "par_P", value = par_parents$P[m])                      # the BASE P_parent (the scenario transition probabilities need it)
  data.table::set(d, j = "par_type", value = ifelse(is.na(alt), NA_character_, ifelse(grepl("^EF", alt), "EF", ifelse(grepl("^(EPO|ECD)", alt), "EPO_ECD", "OTHER"))))
  data.table::set(d, j = "par_row", value = cl)
  data.table::set(d, j = "par_avail", value = cl %in% c("on_plan", "avail_all"))
  data.table::set(d, j = "obs", value = ifelse(cl == "on_plan", "NDC", d$obs))
  sg$d <- d; sg$par <- list(n_rows = n, by_class_M = tapply(d$wgt, d$par_row, sum) / 1e6)
  if (anyDuplicated(d$pid)) stop("par: pid is not unique in the singles table", call. = FALSE)
  par_assert_conservation(d, NULL)
  sg
}

# SCENARIO rows (addendum 1): transition probabilities CONDITIONAL on the base state, from the base and scenario parent probabilities (par_parent_prob):
#   rows with a PAR option in the base (on_plan, avail_all; the parent is observed on family ESI):  keep = min(P_scen / P_base, 1)  (P_base = 0: keep = 1)
#       on_plan   -> "on_plan_keep" (PAR available, weight w * keep)  +  "on_plan_leave" (PAR not available, weight w * (1 - keep); obs NDC is NOT forced: no_force_ndc)
#       avail_all -> "avail" (w * keep) + "unavail" (w * (1 - keep))
#   nondependents with the parent in the set and no PAR option in the base (parent observed elsewhere):  gain = max(P_scen - P_base, 0) / (1 - P_base)  (P_base = 1: 0)
#       none      -> "avail" (w * gain) + "unavail" (w * (1 - gain))
# Zero policy (P_scen == P_base): keep = 1, gain = 0 exactly, so the weights and the available rows equal the base (zero-weight copies only). Returns the new table and the
# base-row index, to replay the base cells (par_replay_cells), the spending rows and any per-row matrix.
par_scenario_rows <- function(d, pp_base, pp_scen) {
  n <- nrow(d); mb <- match(d$parent_hiu_id, pp_base$hiu_id); ms <- match(d$parent_hiu_id, pp_scen$hiu_id)
  Pb <- pp_base$P[mb]; Ps <- pp_scen$P[ms]
  nd <- d$nondep_child %in% TRUE & !is.na(mb)
  if (anyNA(Ps[nd])) stop("par_scenario_rows: a parent HIU is missing from the scenario P_parent table.", call. = FALSE)
  Ps <- pmin(Ps, 1)                                              # a probability row sum can exceed 1 by roundoff (~1e-16); with Pb near 1 the gain below would exceed 1 and give a negative sub-row weight
  keepers <- d$par_row %in% c("on_plan", "avail_all"); gainers <- d$par_row == "none" & nd
  k <- ifelse(Pb > 0, pmin(Ps / Pb, 1), 1); g <- pmin(ifelse(1 - Pb > 0, pmax(Ps - Pb, 0) / (1 - Pb), 0), 1)
  pa <- ifelse(keepers, k, ifelse(gainers, g, NA_real_)); sp <- !is.na(pa)
  idx <- rep(seq_len(n), times = ifelse(sp, 2L, 1L)); first <- !duplicated(idx)
  d2 <- d[idx]; pa2 <- pa[idx]; sp2 <- sp[idx]; base_cl <- d$par_row[idx]
  cl <- ifelse(!sp2, "none", ifelse(base_cl == "on_plan", ifelse(first, "on_plan_keep", "on_plan_leave"), ifelse(first, "avail", "unavail")))
  w <- ifelse(!sp2, d2$wgt0, ifelse(first, d2$wgt0 * pa2, d2$wgt0 * (1 - pa2)))
  data.table::set(d2, j = "par_row", value = ifelse(!sp2 & base_cl %in% c("on_plan", "avail_all"), base_cl, cl))
  data.table::set(d2, j = "par_avail", value = d2$par_row %in% c("on_plan", "on_plan_keep", "avail", "avail_all"))
  data.table::set(d2, j = "wgt", value = w)
  data.table::set(d2, j = "no_force_ndc", value = d2$par_row == "on_plan_leave")
  par_assert_conservation(d2, NULL)
  list(d = d2, idx = idx)
}
par_replay_cells <- function(cells, idx) lapply(cells, function(k) k[idx])

# Medicaid cost-sharing share for the bill as written (addendum 1, item 4): under S. 5037 the cost-sharing exemption (SSA 1916) reaches ALL Medicaid enrollees 19-25,
# existing ones included. Used only when the (not yet built) scenario step marks rows with mk_oop_1925; the base calibration never sets it, so base moments are unchanged.
# sg_mcd_oop_1925: NA (default, no change), 0 (headline), 0.02 (sensitivity).
cm_mcd_share <- function(d, prm, share = NA_real_) if (is.null(d$mk_oop_1925) || is.na(share)) prm$mcd_oop_share else ifelse(d$mk_oop_1925 %in% TRUE, share, prm$mcd_oop_share)   # share: scenario_spec$mcd_oop_1925

# ASSERTION 1 (sub-row weight conservation): each person's rows sum to its original weight; the total is unchanged; weights are non-negative.
# d_orig: the table before the split (compared by pid and total), or NULL (check against wgt0 inside d only).
par_assert_conservation <- function(d, d_orig = NULL, tol = 1e-8) {
  if (any(d$wgt < 0) || anyNA(d$wgt)) stop("par: negative or missing row weight", call. = FALSE)
  by <- d[, .(w = sum(wgt), w0 = wgt0[1], k = .N), by = pid]
  if (max(abs(by$w - by$w0) / pmax(by$w0, 1)) > tol) stop("par: sub-row weights do not sum to the person weight", call. = FALSE)
  if (anyDuplicated(d[par_row %in% c("avail", "unavail"), .(pid, par_row)])) stop("par: duplicate sub-row", call. = FALSE)
  if (!is.null(d_orig) && nrow(d_orig) > 0L) {
    if (anyDuplicated(d_orig$pid)) stop("par: pid is not unique before the split", call. = FALSE)
    if (abs(sum(d$wgt) - sum(d_orig$wgt)) > tol * sum(d_orig$wgt)) stop("par: total weight changed by the split", call. = FALSE)
    if (!setequal(by$pid, d_orig$pid)) stop("par: persons added or lost by the split", call. = FALSE)
  }
  invisible(TRUE)
}

# ASSERTION 2 (target == prediction under the observed alternatives, the SAME feature function): the degenerate "choice" matrix that puts every row on its observed
# alternative (the silver column for the MKT / OFF nests) is passed through cm_group_pred(), the function cm_calibrate() uses for its predictions; the result must
# equal the calibration targets cell by cell for EVERY group (so a typing mismatch like T3d arm B stops here, before any iteration), and the NDC target must equal the
# on-plan weight. ASSERTION 3 (per-cell existence): every target is > 0 and strictly below the weight that can reach the group (available rows), and every
# observed alternative is available.
par_assert_targets <- function(d, A, cells, delta, tgt, tol = 1e-9) {
  w <- d$wgt; alts <- cm_alts_of(d); gr <- cm_group_of(d); tier <- cm_tier_of(d)
  Pm <- matrix(0, nrow(d), length(alts), dimnames = list(NULL, alts))
  for (g in cm_groups_of(d)) {
    cols <- cm_cols_of(d, g); col1 <- if (g %in% c("MKT", "OFF")) cols[tier[cols] %in% "S"] else cols
    if (length(col1) != 1L) stop("par: observed-alternative column for group ", g, " is not unique", call. = FALSE)
    Pm[d$obs == g, col1] <- 1
  }
  Pm[d$obs == "UN", "UN"] <- 1
  if (any(rowSums(Pm) != 1)) stop("par: some row has no observed alternative", call. = FALSE)
  # availability is checked at the GROUP level (cm_availability forces a group only when no column of it is available, so the silver column used for the one-hot can be
  # budget-removed while the group, and so the observed choice, is still available)
  # Scope: the NEW group NDC must have every observed alternative available (stop). For the pre-existing groups an observed-but-unavailable row is existing behavior
  # (off-exchange dominance removes the outside options AFTER the forcing, R/04_utility.R cm_availability; the base calibration works at the cell level), so it is
  # reported, not stopped.
  for (g in cm_groups_of(d)) {
    i <- d$obs == g; bad <- i & rowSums(A[, cm_cols_of(d, g), drop = FALSE]) == 0
    if (g == "NDC" && any(bad)) stop("par: an observed NDC alternative is not available (forcing failed)", call. = FALSE)
    if (g != "NDC" && any(bad)) message(sprintf("par: group %s has %d observed row(s), %.4fM persons, with no available alternative of the group (existing behavior, not a stop)", g, sum(bad), sum(d$wgt[bad]) / 1e6))
  }
  if (any(d$obs == "UN" & !A[, "UN"])) stop("par: UN observed but not available", call. = FALSE)
  for (g in cm_groups_of(d)) {
    lv <- names(delta[[g]]); pr <- cm_group_pred(Pm, d, g, w, cells[[g]], lv); pr[is.na(pr)] <- 0
    if (max(abs(pr - tgt[[g]]) / pmax(tgt[[g]], 1)) > tol) stop("par: target != prediction under the observed alternatives for group ", g, " (typing mismatch)", call. = FALSE)
    av <- rowSums(A[, cm_cols_of(d, g), drop = FALSE]) > 0
    wa <- c(tapply(w * av, factor(cells[[g]], levels = lv), sum))
    bad <- !(tgt[[g]] > 0 & tgt[[g]] < wa)
    if (any(bad)) stop("par: target not strictly inside the reachable range for group ", g, ", cell(s) ", paste(lv[bad], collapse = ", "), call. = FALSE)
  }
  if ("NDC" %in% cm_groups_of(d) && abs(sum(tgt$NDC) - sum(w[d$par_row == "on_plan"])) > tol * sum(tgt$NDC)) stop("par: NDC target != on-plan weight", call. = FALSE)
  invisible(TRUE)
}

# Reporting map (NOT used by the shifter, target or prediction): PAR is dependent employer coverage, reported with ESI.
par_report_matrix <- function(sP) if ("PAR" %in% colnames(sP)) { s <- sP[, setdiff(colnames(sP), "PAR"), drop = FALSE]; s[, "ESI"] <- s[, "ESI"] + sP[, "PAR"]; s } else sP

# Non-fitted checks (pre-registered): predicted P(on a parent's plan) among nondependents whose parent is observed on EF*/EPO*/ECD*, by the nondependent's own age
# group and by the parent's observed alternative type. d: the singles table with par_row; Pr: predicted probabilities (cm_predict); parent_alt: data.table(hiu_id, alt) of
# the parents' observed alternatives (fm_alts[F$oa$idx]). Persons, not rows: both sub-rows count.
par_nonfitted <- function(d, Pr, parent_alt) {
  k <- d$par_row %in% c("on_plan", "avail_all")
  alt <- parent_alt$alt[match(d$parent_hiu_id, parent_alt$hiu_id)]
  k <- k & alt %in% par_alts_fam
  age <- ifelse(d$A_AGE <= 21, "19-21", "22-25"); typ <- sub("[12]$", "", alt)
  pr <- function(g) tapply(d$wgt[k] * Pr[k, "PAR"], g[k], sum) / tapply(d$wgt[k], g[k], sum)
  list(by_age = pr(age), by_parent_type = pr(typ), n_persons_M = sum(d$wgt[k]) / 1e6)
}

# Singles builder for Route S: hold released for on-plan nondependents whose parent is in the family choice set, then the sub-row split. par_parents = par_parent_prob(F, prm).
build_singles_par <- function(p, prm, par_parents, gain_pids = NULL) par_split(build_singles(p, prm, gain_pids, par_parents), par_parents)
