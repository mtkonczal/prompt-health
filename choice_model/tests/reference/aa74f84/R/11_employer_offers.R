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
  nests <- colnames(alpha); la <- log(alpha)
  logI <- matrix(-Inf, nrow(V), length(nests))
  for (k in seq_along(nests)) {
    m <- nests[k]
    Lm <- sweep(beta * V, 2, la[, m], "+") / mu[[m]]
    Lm[!avail] <- -Inf
    Lm[, !is.finite(la[, m])] <- -Inf
    has <- rowSums(is.finite(Lm)) > 0
    ls <- rep(-Inf, nrow(V))
    if (any(has)) ls[has] <- logsumexp_rows(Lm[has, , drop = FALSE])
    logI[, k] <- mu[[m]] * ls
  }
  logsumexp_rows(logI)
}

# ---- Offer-state variants of the data (built once) ----------------------------------------
eo_singles_no_offer <- function(d, prm) {
  d0 <- data.table::copy(d)
  d0[, `:=`(elig_esi = FALSE, affordable_esi = FALSE)]
  # Same rule as build_singles(), with the firewall gone.
  d0[, ptc_base_elig := (lawful_present == TRUE & medicaid_chip_elig_rules == FALSE & fpl_proj >= 100) | ptc_reporter == TRUE]
  if (isTRUE(prm$mcd_credit_bar)) d0[, ptc_base_elig := ptc_base_elig & !elig_mcd]   # session 14 (M4)
  d0
}

eo_family_variant <- function(fam, prm, drop1, drop2) {
  f <- fam
  f$hiu <- data.table::copy(fam$hiu); f$mem <- data.table::copy(fam$mem)
  if (drop1) f$hiu[, offer1 := FALSE]
  if (drop2) f$hiu[, offer2 := FALSE]
  fm_ptc_eligibility(f$hiu, f$mem, prm)
  f
}

eo_setup <- function(S, F, prm) {
  if (!identical(prm$utility_form, "2019")) stop("Employer offer module: 2019 utility form only (WTP needs dollar utilities).", call. = FALSE)
  list(d0 = eo_singles_no_offer(S$d, prm),
       f01 = eo_family_variant(F$fam, prm, TRUE, FALSE),
       f10 = eo_family_variant(F$fam, prm, FALSE, TRUE),
       f00 = eo_family_variant(F$fam, prm, TRUE, TRUE))
}

# ---- Evaluations by offer state -------------------------------------------------------------
eo_s_eval <- function(S, d, prm, sched, phi, no_offer) {
  sp <- cm_premiums(d, prm, sched, factor = phi)
  A <- cm_availability(d, prm, sp)
  if (no_offer) A[, "ESI"] <- FALSE
  Vs <- cm_base_utility(d, prm, sp, S$mom) + cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  list(sp = sp, P = nl_probs(Vs, A, cm_nest[cm_alts], prm$mu, prm$beta),
       L = nl_logsum(Vs, A, cm_nest[cm_alts], prm$mu, prm$beta), Cl = cm_claims(S$sg, S$mom, sp))
}

eo_f_eval <- function(F, fam, prm, sched, phi, dropped) {
  fp <- fm_premiums(fam, prm, sched, factor = phi)
  A <- fm_availability(fam, prm, fp)
  A[cbind(seq_len(nrow(A)), F$oa$idx)] <- TRUE         # observed alternative reachable, as in eval_both
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE   # ... unless it needs a dropped offer
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE   # session 14 (O4), after the observed forcing
  V <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
  list(fp = fp, P = gnl_probs(V, A, F$alpha, prm$mu_family, prm$beta),
       L = gnl_logsum(V, A, F$alpha, prm$mu_family, prm$beta), Cl = fm_claims(fam, F$ca, fp))
}

# WTP (annual dollars) of each holder for its own offer at a policy and premium factor.
eo_wtp <- function(S, F, V0, prm, sched, phi) {
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE); s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE)
  f11 <- eo_f_eval(F, F$fam, prm, sched, phi, character(0))
  f01 <- eo_f_eval(F, V0$f01, prm, sched, phi, "1"); f10 <- eo_f_eval(F, V0$f10, prm, sched, phi, "2")
  list(s = (s1$L - s0$L) / prm$beta, f1 = (f11$L - f01$L) / prm$beta, f2 = (f11$L - f10$L) / prm$beta)
}

# ---- Holders, cells, base offer rates -----------------------------------------------------------
eo_size <- function(noemp) data.table::fcase(noemp %in% 1:3, "lt100", noemp %in% 4:5, "100_999", noemp == 6, "1000p", default = "unknown")
eo_wage <- function(w) data.table::fcase(w < 30000, "w_lt30k", w < 70000, "w_30_70k", default = "w_70kp")
eo_sgrp <- function(fips) data.table::fifelse(fips %in% c(1L, 12L, 13L, 20L, 28L, 45L, 47L, 48L, 55L, 56L), "nonexp", "exp")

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
  levels <- list(c("size", "ind", "wage", "sgrp"), c("size", "wage", "sgrp"), c("size"))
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
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE)
  sP <- s1$P; sclaims <- s1$P[, ng] * s1$Cl
  if (any(dv$ds > 0)) {
    s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE)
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
    e <- eo_f_eval(F, st$f, prm, sched, phi, st$k)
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
eo_scenario <- function(S, F, prm, sched_base, sched_scen, R0, kappa, V0 = NULL, h = NULL, passes = 2, verbose = FALSE, base = NULL,
                        phi_base = 1, b0 = NULL) {
  if (is.null(V0)) V0 <- eo_setup(S, F, prm)
  if (is.null(h)) stop("Pass holders from eo_holders().", call. = FALSE)
  w_base <- eo_wtp(S, F, V0, prm, sched_base, phi_base)
  wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
  ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
  phi <- phi_base; hist <- list()
  for (pass in seq_len(passes)) {
    w_s <- eo_wtp(S, F, V0, prm, sched_scen, phi)
    ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
    dW <- numeric(nrow(h)); dW[ord] <- ws - wb
    hd <- eo_drop_probs(h, dW, kappa)
    dv <- eo_drop_vectors(hd, S, F)
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, V0, dv)
    lp <- solve_premiums(S, F, prm, sched_scen, R0, verbose = verbose, eval_fun = ef, base = base, b0 = b0)
    hist[[pass]] <- data.table::data.table(pass = pass, phi_for_wtp = tier_factor(phi)[["S"]], phi = lp$phi,
                                           holders_m = sum(hd$wgt) / 1e6, offers_lost_m = sum(hd$wgt * hd$d) / 1e6,
                                           mean_dW = sum(hd$wtp_w * hd$dW) / sum(hd$wtp_w))
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  lp$holders <- hd; lp$passes <- data.table::rbindlist(hist); lp$V0 <- V0
  lp
}
