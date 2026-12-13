PO_ACT_S1 <- FALSE
po_s_eval <- function(S, d, prm, sched, ctx, no_offer = FALSE, need_P = TRUE, need_L = FALSE, cv = FALSE, active = NULL) {
  po <- ctx$po; n <- nrow(d)
  sp <- cm_premiums(d, prm, sched, factor = ctx$fv, bench_vec = ctx$bench)
  sA <- cm_availability(d, prm, sp)
  if (no_offer) sA[, "ESI"] <- FALSE
  if (any(po$rows$exit)) sA[po$rows$exit, c("mS", "oS")] <- FALSE        # exit bound: no private silver in these markets
  Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  rat <- tier_ratio(d$GESTFIPS, prm, d)
  gross_po <- tier_gross(d$bench_own, ctx$fpo, rat)
  net_po <- pmax(gross_po - sp$ptc, 0)
  Cq <- sp$C; Cq[, c("mB", "mS", "mG")] <- net_po; Cq[, c("oB", "oS", "oG")] <- gross_po
  spq <- sp; spq$C <- Cq
  over <- Cq >= prm$budget_frac * d$income & Cq > 0
  tier_ok <- PO_TIER %in% po$tiers
  Aq <- matrix(FALSE, n, length(PO_NG), dimnames = list(NULL, PO_NG))
  credit <- sp$ptc > 0
  for (j in seq_along(PO_NG)) {
    a <- PO_NG[j]; on <- substr(a, 1, 1) == "m"
    Aq[, a] <- po$rows$avail & tier_ok[j] & !over[, a] & (if (on) d$elig_mkt else !credit)   # off-exchange public plan only where no credit is paid (same unsubsidized price)
  }
  esi <- po_esi_on(prm)                            # employer arm (G4): the ESI column gets a public variant at eligible firms
  if (esi) {
    AqE <- po$rows$avail & sA[, "ESI"] & po_esi_firm_ok(d$NOEMP, prm)
    spq$C[, "ESI"] <- po$q_esi * sp$C[, "ESI"]
  }
  if (cv) {
    state <- eo_log_s_state(S, d, prm, sp, Sh, sA)
    state$public <- list(C = Cq, A = Aq, lambda = po$lambda, s0 = po$rows$s0,
                         delta = matrix(po$delta, n, length(PO_NG), dimnames = list(NULL, PO_NG)))
    if (esi) state$public <- list(C = spq$C, A = cbind(Aq, ESI = AqE), lambda = po$lambda, s0 = po$rows$s0,
                                  delta = matrix(po$delta, n, length(PO_NG) + 1L, dimnames = list(NULL, c(PO_NG, "ESI"))))
    return(state)
  }
  AqU <- matrix(FALSE, n, ncol(sA), dimnames = dimnames(sA)); AqU[, PO_NG] <- Aq; if (esi) AqU[, "ESI"] <- AqE
  sV <- cm_base_utility(d, prm, sp, S$mom, eo_active_rows(sA, active, prm))
  sVq <- cm_base_utility(d, prm, spq, S$mom, eo_active_rows(AqU, active, prm))
  comp <- lapply(PO_NG, function(a) po_compose(sV[, a] + Sh[, a], sVq[, a] + Sh[, a], sA[, a], Aq[, a], po$lambda, cm_choice_beta(prm), po$rows$s0, po$delta))
  names(comp) <- PO_NG
  V <- sV + Sh; A <- sA
  for (a in PO_NG) { V[, a] <- comp[[a]]$V; A[, a] <- comp[[a]]$A }
  PiE <- NULL
  if (esi) {
    cE <- po_compose(sV[, "ESI"] + Sh[, "ESI"], sVq[, "ESI"] + Sh[, "ESI"], sA[, "ESI"], AqE, po$lambda, cm_choice_beta(prm), po$rows$s0, po$delta)
    V[, "ESI"] <- cE$V; A[, "ESI"] <- cE$A; PiE <- cE$pi
  }
  nst <- cm_nest_of(d)[cm_alts_of(d)]; mu_s <- cm_mu_of(d, prm)
  list(sp = sp, Cq = Cq, gross_po = gross_po, net_po = net_po, Aq = Aq, PiE = PiE,
       P = if (need_P) nl_probs(V, A, nst, mu_s, cm_choice_beta(prm)) else NULL,
       Pi = if (need_P) vapply(comp, function(x) x$pi, numeric(n)) else NULL,       # n x 6, P(public | column)
       L = if (need_L) nl_logsum(V, A, nst, mu_s, cm_choice_beta(prm)) else NULL,
       Cl = if (need_P) cm_claims(S$sg, S$mom, sp) else NULL)
}

# One family state (fam is F$fam or an offer-drop variant; dropped = offers dropped). Same role as eo_f_eval() (11_employer_offers.R:147).
po_f_eval <- function(F, fam, prm, sched, ctx, dropped = character(0), need_P = TRUE, need_L = FALSE, cv = FALSE, active = NULL) {
  po <- ctx$po; hu <- fam$hiu; H <- nrow(hu); on <- !is.null(F$po)
  fp <- fm_premiums(fam, prm, sched, factor = ctx$fv, bench_fac = ctx$bfac)
  A <- fm_availability(fam, prm, fp); A[fm_force_index(F, nrow(A))] <- TRUE
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
  if (on && any(F$po$rows$exit)) A[F$po$rows$exit, c("mS", "oS", "SM1S", "SM2S")] <- FALSE   # exit bound (after the observed-alternative forcing: the plan is gone)
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & hu$n_on == hu$n_off, c("oB", "oS", "oG")] <- FALSE
  A <- fm_pub_dominance(A, F, prm)                 # D87 Change 2, after forcing
  if (!cv) V <- fm_base_utility(fam, prm, fp, F$mom, eo_active_rows(A, active, prm)) + F$cal$shift
  fpq <- NULL; Pi <- NULL; Aq <- NULL
  if (on) {
    fpq <- fm_premiums(fam, prm, sched, factor = ctx$fpo, bench_fac = ctx$bfac)       # public premiums; the credit is the same (shared benchmark)
    Aq <- fm_availability(fam, prm, fpq)
    tier_ok <- PO_FTIER %in% po$tiers; credit <- fp$ptc > 0
    for (j in seq_along(PO_FNG)) { a <- PO_FNG[j]; off <- substr(a, 1, 1) == "o"
      Aq[, a] <- Aq[, a] & F$po$rows$avail & tier_ok[j] & (if (off) !credit else TRUE) }
    Aq[, setdiff(colnames(Aq), PO_FNG)] <- FALSE
    for (k in dropped) Aq[, eo_alts_offer[[k]]] <- FALSE
    ng_members <- F$tc$N$MKT + F$tc$N$OFF
    esi <- po_esi_on(prm); fpu <- fpq; dmat <- po$delta * ng_members
    if (esi) {                                     # employer arm (G4): public variants of the employer columns at eligible firms
      ek <- po_esi_fam_ok(F, fam, prm); ce <- po_esi_fam_cols(fp$C, A, ek, po$q_esi)
      for (k in dropped) ce$A[, intersect(eo_alts_offer[[k]], PO_FESI)] <- FALSE
      fpu$C[, PO_FESI] <- ce$C; Aq[, PO_FESI] <- ce$A; dmat[, PO_FESI] <- po$delta * F$tc$N$ESI[, PO_FESI]
    }
    if (cv) {
      state <- eo_log_f_state(F, fam, prm, fp, A)
      state$public <- list(C = fpu$C, A = Aq, lambda = po$lambda, s0 = F$po$rows$s0,
                           delta = dmat)
      return(state)
    }
    Vq <- fm_base_utility(fam, prm, fpu, F$mom, eo_active_rows(Aq, active, prm)) + F$cal$shift
    comp <- lapply(PO_FNG, function(a) po_compose(V[, a], Vq[, a], A[, a], Aq[, a], po$lambda, cm_choice_beta(prm), F$po$rows$s0, po$delta * ng_members[, a]))
    names(comp) <- PO_FNG
    for (a in PO_FNG) { V[, a] <- comp[[a]]$V; A[, a] <- comp[[a]]$A }
    Pi <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
    for (a in PO_FNG) Pi[, a] <- comp[[a]]$pi
    if (esi) {                                     # kept out of Pi: Pi is the nongroup split every pool and ledger function reads
      PiE <- Pi * 0; EshE <- PiE
      for (a in PO_FESI) { cE <- po_compose(V[, a], Vq[, a], A[, a], Aq[, a], po$lambda, cm_choice_beta(prm), F$po$rows$s0, dmat[, a])
        V[, a] <- cE$V; A[, a] <- cE$A; PiE[, a] <- cE$pi; EshE[, a] <- cE$pi * ce$share[, a] }
    }
  }
  P <- if (need_P) gnl_probs(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL
  out <- list(fp = fp, fpq = fpq, Aq = Aq, P = P, Pi = Pi, fpo = ctx$fpo, bfac = ctx$bfac, L = if (need_L) gnl_logsum(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL,
       Cl = if (need_P) fm_claims(fam, F$ca, fp) else NULL)
  if (on && esi) { out$PiE <- PiE; out$EshE <- EshE }   # P(public variant | column) and the public share of the column's ESI persons
  out
}

# Evaluation of the whole model at private factors phi (and the public silver load), with optional offer drops dv / variants V0.
# Same return structure as eval_both() / eval_both_offers() plus $po (public and private weights, claims by weight, benchmark).
po_eval_mix <- function(S, F, prm, sched, phi, L_po = NULL, V0 = NULL, dv = NULL) {
  po <- S$po; ctx <- po_ctx(S, F, phi, L_po); d <- S$d; hu <- F$fam$hiu; H <- nrow(hu); n <- nrow(d)
  ds <- if (is.null(dv)) 0 * d$wgt else dv$ds; d1 <- if (is.null(dv)) numeric(H) else dv$d1; d2 <- if (is.null(dv)) numeric(H) else dv$d2
  sw <- d$wgt; fw <- hu$W / hu$n_mod
  s1 <- po_s_eval(S, d, prm, sched, ctx, FALSE, active = if (PO_ACT_S1) ds < 1 else NULL)
  sP <- s1$P; wpri <- s1$P[, PO_NG] * (1 - s1$Pi); wpub <- s1$P[, PO_NG] * s1$Pi
  sCp <- wpri * s1$Cl; sCq <- wpub * s1$Cl
  if (any(ds > 0)) {
    s0 <- po_s_eval(S, V0$d0, prm, sched, ctx, TRUE, active = ds > 0)
    sP <- (1 - ds) * s1$P + ds * s0$P
    wpri <- (1 - ds) * wpri + ds * (s0$P[, PO_NG] * (1 - s0$Pi)); wpub <- (1 - ds) * wpub + ds * (s0$P[, PO_NG] * s0$Pi)
    sCp <- (1 - ds) * sCp + ds * (s0$P[, PO_NG] * (1 - s0$Pi) * s0$Cl); sCq <- (1 - ds) * sCq + ds * (s0$P[, PO_NG] * s0$Pi * s0$Cl)
  }
  states <- if (is.null(V0)) list(list(f = F$fam, k = character(0), w = rep(1, H))) else
    list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
         list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  fP <- 0; fwpri <- 0; fwpub <- 0; fCp <- 0; fCq <- 0; fp1 <- NULL; fpq1 <- NULL; fE <- 0; fPiE1 <- NULL
  for (st in states) {
    if (!any(st$w > 0)) next
    e <- po_f_eval(F, st$f, prm, sched, ctx, st$k, active = if (is.null(fp1) && !PO_ACT_S1) NULL else st$w > 0)
    if (is.null(fp1)) { fp1 <- e$fp; fpq1 <- e$fpq; fPiE1 <- e$PiE }
    Pp <- if (is.null(e$Pi)) e$P else e$P * (1 - e$Pi); Pq <- if (is.null(e$Pi)) 0 * e$P else e$P * e$Pi
    fP <- fP + st$w * e$P; fwpri <- fwpri + st$w * Pp; fwpub <- fwpub + st$w * Pq
    fCp <- fCp + st$w * Pp * e$Cl; fCq <- fCq + st$w * Pq * e$Cl
    if (!is.null(e$EshE)) fE <- fE + st$w * e$P * e$EshE
  }
  m <- po$m
  claims_priv <- m * (sum(sw * sCp) + sum(fw * fCp))
  claims <- claims_priv + m * (sum(sw * sCq) + sum(fw * fCq))
  prem1 <- sum(sw * wpri * s1$sp$gross1) + sum(fw * fwpri * fp1$gross1) + (sum(sw * wpub * s1$sp$gross1) + sum(fw * fwpub * fp1$gross1))
  rawC <- c(pri = sum(sw * sCp) + sum(fw * fCp), pub = sum(sw * sCq) + sum(fw * fCq))               # raw claims by plan (no m)
  rawP <- c(pri = sum(sw * wpri * s1$sp$gross1) + sum(fw * fwpri * fp1$gross1), pub = sum(sw * wpub * s1$sp$gross1) + sum(fw * fwpub * fp1$gross1))   # at factor 1
  out <- list(sP = sP, fP = fP, sp = s1$sp, fp = fp1, R = claims / prem1, claims = claims, prem1 = prem1,
              s_enr = cm_enrollment(d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
  out$po <- list(claims_priv = claims_priv, wpri = wpri, wpub = wpub, fwpri = fwpri, fwpub = fwpub, sCp = sCp, sCq = sCq, fCp = fCp, fCq = fCq,
                 fv = ctx$fv, fpo = ctx$fpo, L_po = ctx$L_po, bench = ctx$bench, bench_ratio = ctx$x, gross_po = s1$gross_po, net_po = s1$net_po,
                 Cq = s1$Cq, fpq = fpq1, rawC = rawC, rawP = rawP, m = m, q = po$q, r = po$r, Pi = ifelse(sP[, PO_NG] > 0, wpub / pmax(sP[, PO_NG], 1e-300), 0))
  if (!is.null(s1$PiE)) {   # employer arm (G4): public employer enrollment (singles: probability; families: probability x public share of the column's ESI persons),
                            # and the kept-offer composite shares the firm outcomes use (po_esi_firms). The offer-dropped singles state has no ESI.
    out$po$esi <- list(access = po_esi_access(prm), q_esi = po$q_esi, s_pub = (1 - ds) * s1$P[, "ESI"] * s1$PiE, f_pub = if (is.numeric(fE) && length(fE) > 1) fE else 0 * fP,
                       s_pi = s1$PiE, f_pi = fPiE1)
  }
  out
}

# Persons (weighted) in the public employer plan, from an evaluation with the employer arm on.
