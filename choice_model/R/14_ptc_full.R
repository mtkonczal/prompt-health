# =============================================================================
# 14_ptc_full.R   (session 15, task t4 part A)
# Complete premium tax credit (PTC) outlay for a scored state, to be used next
# to proj_ptc() (R/13_projection.R), which it leaves unchanged.
#
# proj_ptc() sums credits over the marketplace choices of singles and of the
# families' own marketplace alternatives, at the undropped offer state only.
# It omits (i) the worker-ESI + family-marketplace alternatives (SM1*, SM2*:
# a worker with an offer whose family buys marketplace coverage, credit on the
# family's own benchmark), and (ii) the offer-dropped states, in which people
# who lose an employer offer become credit-eligible. In the base year these
# omissions understate the enhanced-credit change by about 26% ($37.0B vs
# $49.8B, session 15 task 2).
#
# proj_ptc_full() mixes the offer states with the drop vectors dv (NULL: no
# drops, e.g. current law without an offer response) and computes credit
# dollars as sum over tiers of P x min(credit, gross premium). The code is the
# task-2 decomposition (analysis/t2_cost_match.R) as a function; it returns
# billions of dollars (annual, 2026 income units, like proj_ptc()).
# NewPath Phase 1: this is now the DEFAULT reported credit outlay in run_projection.R (ptc_full_* columns); proj_ptc()
# stays available as the own-marketplace-only figure (ptc_ownmkt_only_* columns).
# =============================================================================
ptcf_s_state <- function(S, ev, wt) {
  d <- S$d; sp <- ev$sp; mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  cred <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
  if (!is.null(ev$Pi)) {                            # public option: the same credit buys the public plan at its own gross premium
    Pq <- ev$P[, mk] * ev$Pi[, 1:3]; credq <- pmin(sp$ptc, ev$gross_po)
    return(wt * d$wgt * rowSums((ev$P[, mk] - Pq) * cred + Pq * credq))
  }
  wt * d$wgt * rowSums(ev$P[, mk] * cred)
}

ptcf_f_state <- function(ev, fam, fac, wt, sched) {
  mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  fv <- tier_factor(fac); fw <- fam$hiu$W / fam$hiu$n_mod; fp <- ev$fp; hu <- fam$hiu
  g_elig <- sweep(fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
  fk <- ev$fk                                       # mBk (stage B): NULL = as always. PM = the M-variant part of the probability (ev$P itself when off)
  PM <- if (is.null(fk)) ev$P else ev$P * (1 - fk$Pi)
  po <- !is.null(ev$Pi); Pq <- if (po) ev$P * ev$Pi; if (po) PM <- ev$P - Pq        # public option (R/28): public part of each column, credit at the public gross premium
  bS <- if (po && !is.null(ev$bfac)) ev$bfac else fv[["S"]]                         # statute: benchmark factor (HIU vector under po_benchmark)
  acc <- 0
  for (j in 1:3) { acc <- acc + wt * fw * PM[, mk[j]] * pmin(fp$ptc, g_elig[, j])
    if (po) acc <- acc + wt * fw * Pq[, mk[j]] * pmin(fp$ptc, fp$gross1_elig[, mk[j]] * ev$fpo[[tn[j]]]) }
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * bS * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (j in 1:3) { acc <- acc + wt * fw * PM[, paste0("SM", k, tn[j])] * pmin(ptc_k, fp$gross1_elig[, paste0("SM", k, tn[j])] * fv[[tn[j]]])
      if (po) acc <- acc + wt * fw * Pq[, paste0("SM", k, tn[j])] * pmin(ptc_k, fp$gross1_elig[, paste0("SM", k, tn[j])] * ev$fpo[[tn[j]]]) }
  }
  if (!is.null(fk)) {                               # credit of children ON the family nongroup plan (36B(c)(2)(D)); fp_k$ptc is zero above max_fpl by construction
    kk <- fk$kk; wk <- if (length(wt) > 1) wt[kk] else wt
    g_k <- sweep(fk$fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
    for (j in 1:3) acc[kk] <- acc[kk] + wk * fw[kk] * fk$Pk[, mk[j]] * pmin(fk$fp$ptc, g_k[, j])
  }
  acc
}

# S, F: year-t model objects (aligned); V0: eo_setup(S, F, prm); sched: credit
# schedule; fac: premium factor(s); dv: eo_drop_vectors() or NULL. Returns $B.
proj_ptc_full <- function(S, F, prm, V0, sched, fac, dv = NULL) {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2
  s <- sum(ptcf_s_state(S, eo_s_eval(S, S$d, prm, sched, fac, FALSE, need_L = FALSE, active = ds < 1), 1 - ds))
  if (any(ds > 0) && nrow(V0$d0) != nrow(S$d)) stop("proj_ptc_full: V0$d0 is not aligned with S$d (row counts differ).", call. = FALSE)   # Route S: split rows
  if (any(ds > 0)) s <- s + sum(ptcf_s_state(S, eo_s_eval(S, V0$d0, prm, sched, fac, TRUE, need_L = FALSE, active = ds > 0), ds))
  states <- list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
                 list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  f <- 0
  for (st in states) {
    if (!any(st$w > 0)) next
    f <- f + sum(ptcf_f_state(eo_f_eval(F, st$f, prm, sched, fac, st$k, need_L = FALSE, active = st$w > 0), st$f, fac, st$w, sched))
  }
  list(B = (s + f) / 1e9, singles_B = s / 1e9, families_B = f / 1e9)
}
