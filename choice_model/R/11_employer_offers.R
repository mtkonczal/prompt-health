# =============================================================================
# 11_employer_offers.R
# Employer offer response (session 9, 2026-11-26): a public-data version of
# HISIM2's firm module (hisim2_spec/02_employer_offers.md), 2019 utility form.
#
# WHAT CBO DOES (spec ss. 1-3). Each synthetic firm (a CPS worker plus
# coworkers sampled from confidential tax data) offers if its objective
#   Omega = beta_k * (beta_wtp * avg WTP + tax benefit) + intercepts + disturbance
# beats not offering. WTP for an offer is the change in the household's
# expected maximum utility (GEV log-sum) with and without the offer, divided by
# the marginal utility of income; the firm averages it over coworkers with
# weights (1/3 + 1/3 * wage percentile). Dropping an offer also removes the
# affordability firewall, so workers can get premium tax credits, which is
# why richer marketplace subsidies lower WTP for employer coverage.
#
# WHAT WE DO, AND WHY (all departures flagged).
# 1. WTP: exactly CBO's log-sum definition on our household models. In the
#    2019 linear form utility is in dollars, so WTP = (L_with - L_without) /
#    beta, shifters included (CBO includes ASCs in calibration and
#    simulation). For a single, "without" removes the ESI alternative and the
#    firewall; for a family, offer k's alternatives (EF, EPO, ECD, S, SPO, SM
#    with index k, and S12/SPO12) and the firewall for holder k. Not available
#    for the 2021 form (needs a marginal utility of income); stops.
# 2. Synthetic firms: CBO's coworker sampling uses confidential IRS data. We
#    use coworker CELLS instead: firm size class (CPS NOEMP: <100, 100-999,
#    1000+; NOEMP 1 <10, 2 10-49, 3 50-99, 4 100-499, 5 500-999, 6 1000+) x
#    major industry (A_MJIND) x wage band (annual wages <$30k, $30-70k,
#    $70k+) x state group (ACA expansion or not). A cell is a "firm type"
#    whose workers share coworkers' WTP. Cells with fewer than
#    `offer_min_cell_n` holders pool to size x wage x state group, then size.
#    (T2c, prm$offer_mix: "firm_avg" drops the wage band, keeping industry; "size_state" keeps size x state group only.)
# 3. The decision: the logit version of CBO's objective with the base-year
#    offer rate P0 of the cell (share of wage-and-salary workers 19-64 who hold
#    or are eligible for their employer's plan, the model's offer concept) as
#    the intercept. A policy that changes coworkers' average WTP by dW moves
#    the offer probability to P1 = logistic(logit(P0) + kappa * dW). kappa
#    (per dollar of annual WTP per worker) plays the role of beta_k * beta_wtp
#    and is calibrated (no published value exists). One kappa for all sizes
#    (CBO has three); the tax-benefit term and the employer mandate do not
#    change with the subsidy schedule, so they sit in the intercept.
# 4. Who loses an offer: a holder in a cell whose offer probability falls
#    keeps the offer with probability P1 / P0, i.e. drops with
#    d = 1 - P1 / P0. Offer gains (dW > 0) are not modeled (no premium or
#    contribution data for non-offering firms); for richer subsidies dW < 0
#    almost everywhere.
# 5. Outcomes: each household's choice probabilities are the mixture over
#    offer states (singles: kept / dropped; families with two offers: four
#    states, drops independent across the two holders), and the premium loop
#    runs on the mixture, so offer-driven entrants enter the risk pool.
# 6. Static, permanent policy, no switching costs: the response is a
#    long-run one, comparable to CBO 60437 (permanent extension). CBO expects
#    fewer offer changes for temporary extensions such as S. 3385.
# Not modeled: held-constant workers (e.g. ESI plus Medicaid, 65+) and ESI
# dependents held constant (nondependent children on a parent's plan) keep
# their coverage; wages rising when offers are dropped (CBO assumes total
# compensation is unchanged); the 4980H(b) penalty's small change.
# =============================================================================

eo_alts_offer <- list(
  `1` = c("EF1", "EPO1", "ECD1", "S1", "S12", "SPO1", "SPO12", "SM1B", "SM1S", "SM1G"),
  `2` = c("EF2", "EPO2", "ECD2", "S2", "S12", "SPO2", "SPO12", "SM2B", "SM2S", "SM2G"))

# Log of the nested-logit denominator (expected maximum utility in utils, up to
# a constant): log sum_m S_m^mu_m with S_m = sum_{n in m} exp(beta V_n / mu_m).
nl_logsum <- function(V, avail, nest, mu, beta) {
  nests <- unique(nest)
  logI <- matrix(-Inf, nrow(V), length(nests))
  for (k in seq_along(nests)) {
    j <- which(nest == nests[k])
    A <- beta * V[, j, drop = FALSE] / mu[[nests[k]]]
    A[!avail[, j, drop = FALSE]] <- -Inf
    has <- rowSums(avail[, j, drop = FALSE]) > 0
    ls <- rep(-Inf, nrow(V))
    if (any(has)) ls[has] <- logsumexp_rows(A[has, , drop = FALSE])
    logI[, k] <- mu[[nests[k]]] * ls
  }
  logsumexp_rows(logI)
}

# Same for the GNL: log sum_m S_m^mu_m, S_m = sum_n (alpha_nm exp(beta V_n))^(1/mu_m).
gnl_logsum <- function(V, avail, alpha, mu, beta) {
  H <- nrow(V); nests <- colnames(alpha); M <- length(nests)
  bV <- beta * V
  bV[!avail] <- -Inf
  la <- log(alpha)
  mu_v <- unname(mu[nests])
  logI <- matrix(-Inf, H, M)
  for (k in seq_len(M)) {
    jm <- which(alpha[, k] > 0)
    if (!length(jm)) next
    Lm <- (bV[, jm, drop = FALSE] + rep(la[jm, k], each = H)) * (1 / mu_v[k])
    ls <- if (length(jm) == 1L) Lm[, 1L] else logsumexp_rows(Lm)
    logI[, k] <- mu_v[k] * ls
  }
  logsumexp_rows(logI)
}

# ---- Offer-state variants of the data (built once) ----------------------------------------
eo_singles_no_offer <- function(d, prm) {
  d0 <- data.table::copy(d)
  d0[, `:=`(elig_esi = FALSE, affordable_esi = FALSE)]
  # T2a (esi_passthrough): the dropped offer's employer premium becomes wage, from the ORIGINAL table d (offer flags before the drop).
  if (cm_esi_pt_on(prm)) cm_esi_pt_apply_singles(d, d0, prm)
  # Same rule as build_singles(), with the firewall gone.
  d0[, ptc_base_elig := cm_single_ptc_base_elig(d0, prm)]   # the shared rule (03_singles_data.R): M4 bar and ptc_barred included
  d0
}

eo_family_variant <- function(fam, prm, drop1, drop2) {
  f <- fam
  f$hiu <- data.table::copy(fam$hiu)
  # MEMORY (NewPath Phase 3 prep): fm_ptc_eligibility() writes mem$ptc_elig_m by reference, which used to need a full deep copy of mem
  # (117 MB per variant). It reads only these six member columns; after it has run nothing reads a variant's mem (eo_f_eval, fm_premiums,
  # fm_availability, fm_base_utility, fm_claims and proj_ptc_full use the variant's hiu; member-level objects come from the state's own F),
  # so the variant carries hiu only and mem is dropped. Same hiu values as before (bit-identical).
  m <- fam$mem[, c("h", "on_plan", "is_o1", "is_o2", "rate_w", "ptc_barred"), with = FALSE]
  if (cm_esi_pt_on(prm)) cm_esi_pt_apply_hiu(f$hiu, fam, prm, drop1, drop2)   # T2a: before the offer flags change (w uses the original offers)
  if (drop1) f$hiu[, offer1 := FALSE]
  if (drop2) f$hiu[, offer2 := FALSE]
  fm_ptc_eligibility(f$hiu, m, prm)
  f$mem <- NULL
  f
}

# Variant names fXY: X = offer-1 state, Y = offer-2 state (1 = kept, 0 = dropped): f01 = offer 1 dropped, f10 = offer 2 dropped, f00 = both.
eo_setup <- function(S, F, prm) {
  if (!identical(prm$utility_form, "2019")) stop("Employer offer module: 2019 utility form only (WTP needs dollar utilities).", call. = FALSE)
  list(d0 = eo_singles_no_offer(S$d, prm),
       f01 = eo_family_variant(F$fam, prm, TRUE, FALSE),
       f10 = eo_family_variant(F$fam, prm, FALSE, TRUE),
       f00 = eo_family_variant(F$fam, prm, TRUE, TRUE))
}

# ---- Evaluations by offer state -------------------------------------------------------------
eo_s_eval <- function(S, d, prm, sched, phi, no_offer, need_P = TRUE, need_L = TRUE) {
  if (!is.null(S$po) && po_active(S$po)) return(po_s_eval(S, d, prm, sched, po_ctx(S, NULL, phi), no_offer, need_P, need_L))   # public option (R/28); S$po is NULL otherwise
  sp <- cm_premiums(d, prm, sched, factor = phi)
  A <- cm_availability(d, prm, sp)
  if (no_offer) A[, "ESI"] <- FALSE
  Vs <- cm_base_utility(d, prm, sp, S$mom) + cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  nst <- cm_nest_of(d)[cm_alts_of(d)]; mu_s <- cm_mu_of(d, prm)
  list(sp = sp,
       P = if (need_P) nl_probs(Vs, A, nst, mu_s, prm$beta) else NULL,   # Route S scenario step: PAR-aware (the same constants when OFF)
       L = if (need_L) nl_logsum(Vs, A, nst, mu_s, prm$beta) else NULL,
       Cl = if (need_P) cm_claims(S$sg, S$mom, sp) else NULL)
}

eo_f_eval <- function(F, fam, prm, sched, phi, dropped, need_P = TRUE, need_L = TRUE) {
  if (!is.null(F$po) && po_active(F$po$cfg)) {                                                                       # public option (R/28); F$po is NULL otherwise
    if (!is.null(F$k)) stop("public option: mk_family_alt (mBk) is not supported.", call. = FALSE)
    return(po_f_eval(F, fam, prm, sched, po_ctx(NULL, F, phi), dropped, need_P, need_L))
  }
  fp <- fm_premiums(fam, prm, sched, factor = phi)
  A <- fm_availability(fam, prm, fp)
  A[fm_force_index(F, nrow(A))] <- TRUE         # observed alternative reachable, as in eval_both (scenario states: only where still reachable)
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE   # ... unless it needs a dropped offer
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE   # session 14 (O4), after the observed forcing
  V <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
  fk <- NULL                                       # mBk (stage B): composite of the two variants on the UNDROPPED state only; NULL = as always
  if (!is.null(F$k)) {
    if (length(dropped) > 0 || is.null(fam$mem)) stop("eo_f_eval: mk_family_alt is not supported with offer-drop states.", call. = FALSE)
    fk <- p5_k_compose(F, V, A, prm, sched, phi); V <- fk$V; A <- fk$A
  }
  P <- if (need_P) gnl_probs(V, A, F$alpha, prm$mu_family, prm$beta) else NULL
  if (!is.null(fk) && need_P) fk <- p5_k_finish(fk, F, P)
  out <- list(fp = fp, P = P,
              L = if (need_L) gnl_logsum(V, A, F$alpha, prm$mu_family, prm$beta) else NULL,
              Cl = if (need_P) fm_claims(fam, F$ca, fp) else NULL)
  if (!is.null(fk)) out$fk <- fk                   # a new element ONLY when mBk is on
  out
}

# WTP (annual dollars) of each holder for its own offer at a policy and premium factor.
eo_wtp <- function(S, F, V0, prm, sched, phi) {
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE, need_P = FALSE, need_L = TRUE)
  s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE, need_P = FALSE, need_L = TRUE)
  f11 <- eo_f_eval(F, F$fam, prm, sched, phi, character(0), need_P = FALSE, need_L = TRUE)
  f01 <- eo_f_eval(F, V0$f01, prm, sched, phi, "1", need_P = FALSE, need_L = TRUE)
  f10 <- eo_f_eval(F, V0$f10, prm, sched, phi, "2", need_P = FALSE, need_L = TRUE)
  list(s = (s1$L - s0$L) / prm$beta, f1 = (f11$L - f01$L) / prm$beta, f2 = (f11$L - f10$L) / prm$beta)
}

# ---- Holders, cells, base offer rates -----------------------------------------------------------
eo_size <- function(noemp) data.table::fcase(noemp %in% 1:3, "lt100", noemp %in% 4:5, "100_999", noemp == 6, "1000p", default = "unknown")
eo_wage <- function(w) data.table::fcase(w < 30000, "w_lt30k", w < 70000, "w_30_70k", default = "w_70kp")
eo_sgrp <- function(fips) data.table::fifelse(fips %in% c(1L, 12L, 13L, 20L, 28L, 45L, 47L, 48L, 55L, 56L), "nonexp", "exp")

# Pooling hierarchy of firm types (T2c offer_mix); shared by eo_holders() and the T2d gain cells.
eo_levels <- function(prm) switch(prm$offer_mix,
  own_cell = list(c("size", "ind", "wage", "sgrp"), c("size", "wage", "sgrp"), c("size")),
  firm_avg = list(c("size", "ind", "sgrp"), c("size", "sgrp"), c("size")),
  size_state = list(c("size", "sgrp"), c("size")))

eo_holders <- function(p, S, F, prm) {
  # Wage percentile among wage-and-salary workers 19-64 (CPS weights), for CBO's WTP weight.
  wk <- p[A_AGE >= 19 & A_AGE <= 64 & WSAL_VAL > 0]
  data.table::setorder(wk, WSAL_VAL)
  wk[, pct := (cumsum(wgt) - wgt / 2) / sum(wgt)]
  pct_of <- function(w) { out <- stats::approx(wk$WSAL_VAL, wk$pct, xout = w, rule = 2, ties = "mean")$y; out[w <= 0] <- 0; out }
  addkeys <- function(x) x[, `:=`(size = eo_size(NOEMP), ind = A_MJIND, wage = eo_wage(WSAL_VAL), sgrp = eo_sgrp(GESTFIPS))]
  sh <- S$d[, .(src = "s", row = .I, pid, wgt, NOEMP, A_MJIND, WSAL_VAL, GESTFIPS, holder = elig_esi)][holder == TRUE]
  hu <- F$fam$hiu; mem <- F$fam$mem
  mrow <- function(pids) match(pids, mem$pid)
  f1 <- hu[offer1 == TRUE, .(src = "f1", row = which(hu$offer1), pid = pid1)]
  f2 <- hu[offer2 == TRUE, .(src = "f2", row = which(hu$offer2), pid = pid2)]
  ff <- rbind(f1, f2)
  ff <- cbind(ff, mem[mrow(ff$pid), .(wgt, NOEMP, A_MJIND, WSAL_VAL, GESTFIPS)])
  h <- rbind(sh[, holder := NULL], ff)
  addkeys(h)
  h[, wtp_w := wgt * (1 / 3 + 1 / 3 * pct_of(WSAL_VAL))]       # CBO's weight (calc:251), percentile on a 0-1 scale
  # Base offer rate by cell, among wage-and-salary workers 19-64.
  addkeys(wk)
  wk[, offer := NOW_OWNGRP == 1 | ESICOULD == 1]
  # T2c (offer_mix): the pooling hierarchy of firm types. own_cell = the original three levels (bit-identical default).
  levels <- eo_levels(prm)
  h[, cell := NA_character_]; h[, P0 := NA_real_]
  for (lv in levels) {
    nh <- h[, .N, by = lv]; nw <- wk[, .(n_w = .N, P0c = sum(wgt * offer) / sum(wgt)), by = lv]
    cand <- merge(h[is.na(cell), c("src", "row", lv), with = FALSE], merge(nh, nw, by = lv, all.x = TRUE), by = lv, all.x = TRUE)
    ok <- cand[N >= prm$offer_min_cell_n & !is.na(n_w) & n_w >= prm$offer_min_cell_n]
    ok[, cellv := do.call(paste, c(.SD, sep = "|")), .SDcols = lv]
    h[ok, on = .(src, row), `:=`(cell = i.cellv, P0 = i.P0c)]
  }
  h[is.na(cell), `:=`(cell = "all", P0 = wk[, sum(wgt * offer) / sum(wgt)])]
  h[, P0 := pmin(pmax(P0, 0.02), 0.98)]
  h[]
}

# Drop probability per holder given the change in WTP (scenario minus base).
eo_drop_probs <- function(h, dW, kappa) {
  h <- data.table::copy(h)
  h[, dW := dW]
  cw <- h[, .(dWbar = sum(wtp_w * dW) / sum(wtp_w)), by = cell]
  h[cw, on = "cell", dWbar := i.dWbar]
  h[, P1 := stats::plogis(stats::qlogis(P0) + kappa * dWbar)]
  h[, d := pmax(0, 1 - P1 / P0)]
  h[]
}

eo_drop_vectors <- function(h, S, F) {
  ds <- numeric(nrow(S$d)); d1 <- numeric(nrow(F$fam$hiu)); d2 <- d1
  ds[h[src == "s", row]] <- h[src == "s", d]
  d1[h[src == "f1", row]] <- h[src == "f1", d]
  d2[h[src == "f2", row]] <- h[src == "f2", d]
  list(ds = ds, d1 = d1, d2 = d2)
}

# ---- eval_both with offer drops (same output as eval_both) ----------------------------------------
eval_both_offers <- function(S, F, prm, sched, phi, V0, dv) {
  if (!is.null(S$po) && po_active(S$po)) return(po_eval_mix(S, F, prm, sched, phi, NULL, V0, dv))   # public option (R/28)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE, need_P = TRUE, need_L = FALSE)
  sP <- s1$P; sclaims <- s1$P[, ng] * s1$Cl
  if (any(dv$ds > 0)) {
    s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE, need_P = TRUE, need_L = FALSE)
    sP <- (1 - dv$ds) * s1$P + dv$ds * s0$P
    sclaims <- (1 - dv$ds) * s1$P[, ng] * s1$Cl + dv$ds * s0$P[, ng] * s0$Cl
  }
  states <- list(list(f = F$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)),
                 list(f = V0$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                 list(f = V0$f10, k = "2", w = (1 - dv$d1) * dv$d2),
                 list(f = V0$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
  fP <- 0; fclaims <- 0; fp <- NULL
  for (st in states) {
    if (!any(st$w > 0)) next
    e <- eo_f_eval(F, st$f, prm, sched, phi, st$k, need_P = TRUE, need_L = FALSE)
    if (is.null(fp)) fp <- e$fp
    fP <- fP + st$w * e$P; fclaims <- fclaims + st$w * e$P * e$Cl
  }
  claims <- sum(sw * sclaims) + sum(fw * fclaims)
  prem1 <- sum(sw * sP[, ng] * s1$sp$gross1) + sum(fw * fP * fp$gross1)
  list(sP = sP, fP = fP, sp = s1$sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
       s_enr = cm_enrollment(S$d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
}

# ---- Scenario with offer response ------------------------------------------------------------------
# Base (current law, phi = 1, no drops) vs scenario schedule: WTP change at
# phi, drops, premium loop with drops; `passes` > 1 recomputes WTP at the
# solved premium factor and re-solves.
# phi_base, b0 (projection years, session 12): the base premium factor(s) of
# the year (c(B, S, G) under silver loading) and the base year's silver
# components; defaults are the 2026 behavior. After pass 1, WTP is recomputed
# at the solved premium factors: the tier factors lp$factors under silver
# loading. (Fix, session 12, reported by session 9 in d4dbb19: until then pass
# 2 used the scalar benchmark factor lp$phi for every tier, which made bronze
# and gold too cheap; kappa was refit after the fix, D18.)
# base_state (NewPath Phase 2): NULL = the base WTP is computed on the S, F, V0 passed in (as always, for schedule-only
# scenarios). For an ELIGIBILITY scenario score_policy() passes list(S, F, V0) of the BASE calibration state, so the change in an
# offer's value is measured against the base world and includes the eligibility change (e.g. a worker whose family loses
# Medicaid values the employer plan more), not only the schedule change. [EMPIRICAL MEANING]
eo_scenario <- function(S, F, prm, sched_base, sched_scen, R0, kappa, V0 = NULL, h = NULL, passes = 2, verbose = FALSE, base = NULL,
                        phi_base = 1, b0 = NULL, base_state = NULL, gain = NULL) {
  if (is.null(V0)) V0 <- eo_setup(S, F, prm)
  if (is.null(h)) stop("Pass holders from eo_holders().", call. = FALSE)
  w_base <- if (is.null(base_state)) eo_wtp(S, F, V0, prm, sched_base, phi_base) else eo_wtp(base_state$S, base_state$F, base_state$V0, prm, sched_base, phi_base)
  wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
  ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
  phi <- phi_base; hist <- list()
  wb_nh <- NULL
  if (!is.null(gain)) {
    if (is.null(gain$nh$cell)) gain$nh <- eo_gain_cells(gain$nh, h, prm)
    if (prm$offer_gain_dw != "holders") {   # the non-offering workers' own WTP change: base from the base-state universe, scenario each pass
      gb <- if (is.null(gain$base)) gain else gain$base
      if (!identical(gb$nh$pid, gain$nh$pid)) stop("eo_scenario: base and scenario universes have different gainers.", call. = FALSE)
      w0 <- eo_wtp(gb$S, gb$F, gb$V0, prm, sched_base, phi_base)
      wb_nh <- ifelse(gain$nh$src == "s", w0$s[gain$nh$row], ifelse(gain$nh$src == "f1", w0$f1[gain$nh$row], w0$f2[gain$nh$row]))
    }
  }
  for (pass in seq_len(passes)) {
    w_s <- eo_wtp(S, F, V0, prm, sched_scen, phi)
    ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
    dW <- numeric(nrow(h)); dW[ord] <- ws - wb
    hd <- eo_drop_probs(h, dW, kappa)
    if (is.null(gain)) {
      dv <- eo_drop_vectors(hd, S, F); Su <- S; Fu <- F; V0u <- V0
    } else {   # T2d: the premium loop and the evaluation run on the full-offer universe; holders drop with d, gainers are present with probability g
      dWg <- NULL
      if (!is.null(wb_nh)) {
        w1 <- eo_wtp(gain$S, gain$F, gain$V0, prm, sched_scen, phi)
        dWn <- ifelse(gain$nh$src == "s", w1$s[gain$nh$row], ifelse(gain$nh$src == "f1", w1$f1[gain$nh$row], w1$f2[gain$nh$row])) - wb_nh
        hs <- hd[, .(sh = sum(wtp_w * dW), wh = sum(wtp_w)), by = cell]
        nhx <- data.table::copy(gain$nh); nhx[, dWn := dWn]   # a COLUMN: inside j with by = cell a loose vector would be recycled against the group
        ns <- nhx[, .(sn = sum(wtp_w * dWn), wn = sum(wtp_w)), by = cell]
        m <- merge(hs, ns, by = "cell", all = TRUE); for (j in c("sh", "wh", "sn", "wn")) m[is.na(get(j)), (j) := 0]
        dWg <- if (prm$offer_gain_dw == "own_nonholders") m[, .(cell, d = ifelse(wn > 0, sn / wn, NA_real_))] else m[, .(cell, d = (sh + sn) / (wh + wn))]
      }
      nhp <- eo_gain_probs(hd, gain$nh, kappa, prm, dWg)
      dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain$S, gain$F); Su <- gain$S; Fu <- gain$F; V0u <- gain$V0
    }
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, V0u, dv)
    lp <- solve_premiums(Su, Fu, prm, sched_scen, R0, verbose = verbose, eval_fun = ef, base = base, b0 = b0)
    hist[[pass]] <- data.table::data.table(pass = pass, phi_for_wtp = tier_factor(phi)[["S"]], phi = lp$phi,
                                           holders_m = sum(hd$wgt) / 1e6, offers_lost_m = sum(hd$wgt * hd$d) / 1e6,
                                           mean_dW = sum(hd$wtp_w * hd$dW) / sum(hd$wtp_w))
    if (!is.null(gain)) hist[[pass]][, gained_m := sum(nhp$wgt * nhp$g) / 1e6]
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  lp$holders <- hd; lp$passes <- data.table::rbindlist(hist); lp$V0 <- V0
  if (!is.null(gain)) { lp$gainers <- nhp; lp$dv <- dv }
  lp
}

# =============================================================================
# T2d: two-way offers (prm$offer_two_way; decisions choice_model/output/p4_t2d_decisions.md)
# =============================================================================
# pids of workers who could gain an offer: wage-and-salary workers 19-64 with no offer (no NOW_OWNGRP, no ESICOULD) who are modeled singles with no
# offer or family heads with no offer (held-constant persons stay as they are).
eo_gain_targets <- function(p, S, F) {
  ok <- p$A_AGE >= 19 & p$A_AGE <= 64 & p$WSAL_VAL > 0 & !(p$NOW_OWNGRP %in% 1 | p$ESICOULD %in% 1)
  mem <- F$fam$mem; imp <- F$fam$hiu$offer_imputed[mem$h] %in% TRUE   # HIUs whose first offer is IMPUTED (child's own job coverage) get no gainers: the imputed slot is not a real offer
  unique(intersect(p$pid[ok], c(S$d$pid[!(S$d$elig_esi %in% TRUE)], mem$pid[mem$is_head & !(mem$offer %in% TRUE) & !imp])))
}

# The full-offer universe: the same person file with the potential gainers' offers present. Base calibration (cells, delta, tau, segment, observed
# alternative, nest allocation) is reused; moments, claims, type counts and the shifter matrix are recomputed only for HIUs whose offer structure
# changed (as build_scenario_state() does for eligibility). `p` must be the person file of the state (S, F), i.e. the scenario's after any
# elig_modifier. Returns list(S, F, V0, nh) with nh = the gainers table (src s / f1 / f2, row in the universe tables, pid, weight and cell keys).
eo_gain_universe <- function(S, F, p, prm, plans) {
  gp <- eo_gain_targets(p, S, F)
  if (cm_par_on(S$d)) stop("eo_gain_universe: not built for sg_par singles tables (pid alignment).", call. = FALSE)
  sg <- build_singles(p, prm, gain_pids = gp); d <- sg$d
  if (!identical(d$pid, S$d$pid)) stop("eo_gain_universe: singles rows differ from the state.", call. = FALSE)
  # the universe must carry the state's eligibility (a scenario state is rebuilt from the same modified person file)
  stopifnot(identical(d$elig_mcd, S$d$elig_mcd), identical(d$elig_mkt, S$d$elig_mkt), identical(d$ptc_barred, S$d$ptc_barred))
  d[, obs := S$d$obs]
  for (nm in c("no_force_mcd", "no_force_mkt")) if (nm %in% names(S$d)) data.table::set(d, j = nm, value = S$d[[nm]])
  Sf <- S; Sf$sg <- sg; Sf$d <- d; Sf$prem0 <- NULL; Sf$A0 <- NULL
  fam <- build_families(p, prm, Sp = F$fam$Sp, gain_pids = gp)
  if (!identical(fam$mem$pid, F$fam$mem$pid) || !identical(fam$hiu$hiu_id, F$fam$hiu$hiu_id)) stop("eo_gain_universe: family rows differ from the state.", call. = FALSE)
  stopifnot(identical(fam$hiu$h, seq_len(nrow(fam$hiu))))
  stopifnot(identical(fam$mem$pub, F$fam$mem$pub))
  fam$mem[, obs_type := F$fam$mem$obs_type]; fam$hiu[, obs := F$fam$hiu$obs]
  h0 <- F$fam$hiu; h1 <- fam$hiu
  if (!identical(h1$pid1[h0$offer1], h0$pid1[h0$offer1]) || !identical(h1$pid2[h0$offer2], h0$pid2[h0$offer2])) stop("eo_gain_universe: existing holders changed slots.", call. = FALSE)
  chg <- which(h1$offer1 != h0$offer1 | h1$offer2 != h0$offer2)
  Ff <- F; Ff$fam <- fam; Ff$prem0 <- NULL; Ff$A0 <- NULL
  if (length(chg)) {
    im <- which(fam$mem$h %in% chg)
    ms <- data.table::copy(fam$mem[im]); ms[, h := match(h, chg)]
    hs <- data.table::copy(fam$hiu[chg]); hs[, h := seq_len(.N)]
    sub <- list(mem = ms, hiu = hs, Sp = fam$Sp[im, , drop = FALSE])
    mom_s <- fm_all_moments(sub, plans, prm); ca_s <- fm_claims_all(sub, plans, prm); tc_s <- fm_type_counts(sub, dual = !is.null(F$cal$dual))
    mom <- F$mom; for (k in names(mom)) { mom[[k]]$e[chg] <- mom_s[[k]]$e; mom[[k]]$v[chg] <- mom_s[[k]]$v }
    ca <- F$ca; for (k in names(ca)) ca[[k]][chg] <- ca_s[[k]]
    tc <- F$tc; for (t in fm_types) { tc$N[[t]][chg, ] <- tc_s$N[[t]]; tc$W[[t]][chg, ] <- tc_s$W[[t]] }
    if (!is.null(tc_s$ND)) tc$ND[chg, ] <- tc_s$ND
    seg0 <- F$cal$segment
    seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
    Ff$mom <- mom; Ff$ca <- ca; Ff$tc <- tc; Ff$cal$shift <- fm_apply_shifters(tc$N, F$cal$delta, F$cal$cells, F$cal$tau, seg, fm_dual_arg(F$cal, tc$ND), tau_scale = fm_tau_scale_of(F$cal))
  }
  V0 <- eo_setup(Sf, Ff, prm)
  gs <- which(d$elig_esi %in% TRUE & !(S$d$elig_esi %in% TRUE)); f1 <- which(h1$offer1 & !h0$offer1); f2 <- which(h1$offer2 & !h0$offer2)
  nh <- rbind(data.table::data.table(src = "s", row = gs, pid = d$pid[gs]), data.table::data.table(src = "f1", row = f1, pid = h1$pid1[f1]),
              data.table::data.table(src = "f2", row = f2, pid = h1$pid2[f2]))
  nh <- cbind(nh, p[match(nh$pid, p$pid), .(wgt, NOEMP, A_MJIND, WSAL_VAL, GESTFIPS)])
  nh[, `:=`(size = eo_size(NOEMP), ind = A_MJIND, wage = eo_wage(WSAL_VAL), sgrp = eo_sgrp(GESTFIPS))]
  wk <- p[A_AGE >= 19 & A_AGE <= 64 & WSAL_VAL > 0]; data.table::setorder(wk, WSAL_VAL); wk[, pct := (cumsum(wgt) - wgt / 2) / sum(wgt)]   # as in eo_holders()
  pct_of <- function(w) { out <- stats::approx(wk$WSAL_VAL, wk$pct, xout = w, rule = 2, ties = "mean")$y; out[w <= 0] <- 0; out }
  nh[, wtp_w := wgt * (1 / 3 + 1 / 3 * pct_of(WSAL_VAL))]
  list(S = Sf, F = Ff, V0 = V0, nh = nh, n_struct_hiu = length(chg))
}

# Cells of the gainers: the first level of the pooling hierarchy (eo_levels) whose key string is a cell that exists among the holders; else "all" if
# present, else NA (g = 0).
eo_gain_cells <- function(nh, h, prm) {
  hc <- unique(h$cell); nh <- data.table::copy(nh); nh[, cell := NA_character_]
  for (lv in eo_levels(prm)) { v <- do.call(paste, c(nh[, lv, with = FALSE], sep = "|")); i <- is.na(nh$cell) & v %in% hc; nh[i, cell := v[i]] }
  nh[is.na(cell) & "all" %in% hc, cell := "all"]
  nh[]
}

# Gain probability of each gainer: among a cell's non-offering workers, g = scale x max(0, (P1 - P0) / (1 - P0)); hd = eo_drop_probs() output.
eo_gain_probs <- function(hd, nh, kappa, prm, dWg = NULL) {   # dWg: NULL (holders' dWbar) or data.table(cell, d) of the WTP change driving the gains
  cw <- hd[, .(P0 = P0[1], dWbar = dWbar[1]), by = cell]
  if (!is.null(dWg)) cw[, dWbar := dWg$d[match(cell, dWg$cell)]]
  cw[, g := prm$offer_gain_scale * pmax(0, (stats::plogis(stats::qlogis(P0) + kappa * dWbar) - P0) / (1 - P0))][is.na(g), g := 0]
  nh <- data.table::copy(nh); nh[, g := cw$g[match(cell, cw$cell)]][is.na(g), g := 0]
  nh[]
}
