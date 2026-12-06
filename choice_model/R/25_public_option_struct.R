# =============================================================================
# 25_public_option_struct.R
# Tier-2 Structural Public Option module for PROMPT (Public Reform Outlay Microsimulation & Premium Testbed).
#
# Key structural upgrades over Tier-1 (24_public_option_rf.R):
#   1. Separates on-exchange Marketplace (`MKT`: mB/mS/mG, SM1*/SM2*) from
#      unsubsidized off-exchange nongroup (`OFF`: oB/oS/oG). Only on-exchange
#      plans carry the Public Option cost multiplier m_po; off-exchange plans
#      remain at private commercial rates (fac_off = 1.0), eliminating Tier-1's
#      spurious -5.1M to -9.1M ESI -> OFF crowd-out artifact.
#   2. Adds a configurable network/stigma utility shifter `delta_po` ($/yr per
#      Marketplace-covered person, 2019 linear form; e.g., $0, -$300, -$600/yr).
#   3. Solves the endogenous on-exchange risk-pool + silver-only CSR loading
#      fixed point (with optional permanent employer-offer drops via exact
#      log-sum WTP) and computes full net federal deficit accounting (PTC
#      outlay/revenue split + Medicaid spillover + JCT-style ESI tax-exclusion
#      offset via `18_ledger.R`).
#
# Does NOT modify any existing choice_model/R/ files.
# =============================================================================

# ---- 1. Structural PO parameter constructor ----------------------------------
po_struct_params <- function(preset = c("mahoney_125_110", "mahoney_100_100", "custom"),
                             delta_po = 0,
                             fac_off = 1.0,
                             ...) {
  base_po <- po_params(preset = preset, ...)
  base_po$delta_po <- delta_po   # $/yr per MKT-covered person (negative = narrow network / stigma)
  base_po$fac_off  <- fac_off    # off-exchange private commercial premium factor (1.0 = unscaled)
  base_po
}

# ---- 2. Split on-exchange (PO) vs off-exchange (private) premiums ------------
po_struct_cm_premiums <- function(d, prm, sched, fac_mkt, fac_off = 1.0) {
  pm <- cm_premiums(d, prm, sched, factor = fac_mkt)
  poff <- cm_premiums(d, prm, sched, factor = fac_off)
  pm$C[, c("oB", "oS", "oG")] <- poff$C[, c("oB", "oS", "oG")]
  pm$fac_mkt <- fac_mkt
  pm$fac_off <- fac_off
  pm
}

po_struct_fm_premiums <- function(fam, prm, sched, fac_mkt, fac_off = 1.0) {
  pm <- fm_premiums(fam, prm, sched, factor = fac_mkt)
  poff <- fm_premiums(fam, prm, sched, factor = fac_off)
  pm$C[, c("oB", "oS", "oG")] <- poff$C[, c("oB", "oS", "oG")]
  pm$fac_mkt <- fac_mkt
  pm$fac_off <- fac_off
  pm
}

# Number of Marketplace-covered members per HIU for each family alternative
# (used to scale delta_po per covered person across mB/mS/mG and SM1*/SM2*).
po_struct_mkt_counts <- function(fam) {
  H <- nrow(fam$hiu)
  mem <- fam$mem
  mkt_alts <- c("mB", "mS", "mG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
  M <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in mkt_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a))
    agg <- rowsum(as.numeric(ty == "MKT"), mem$h)
    M[as.integer(rownames(agg)), a] <- agg[, 1]
  }
  M
}

# ---- 3. Single-state evaluations (singles & families) with delta_po ----------
po_struct_s_eval <- function(S, d, prm, sched, fac_mkt, po, drop = FALSE, need_P = TRUE, need_L = FALSE) {
  sp <- po_struct_cm_premiums(d, prm, sched, fac_mkt, fac_off = po$fac_off)
  sV <- cm_base_utility(d, prm, sp, S$mom)
  if (po$delta_po != 0) {
    sV[, c("mB", "mS", "mG")] <- sV[, c("mB", "mS", "mG")] + po$delta_po
  }
  sA <- cm_availability(d, prm, sp)
  if (drop) {
    sA[, "ESI"] <- FALSE
    sA[, "UN"] <- TRUE
  }
  Vsh <- sV + cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  nst <- cm_nest_of(d)[cm_alts_of(d)]; mu_s <- cm_mu_of(d, prm)
  out <- list(sp = sp, A = sA)
  if (need_P) out$P <- nl_probs(Vsh, sA, nst, mu_s, prm$beta)
  if (need_L) out$L <- nl_logsum(Vsh, sA, nst, mu_s, prm$beta)
  out
}

po_struct_f_eval <- function(F, fam, prm, sched, fac_mkt, po, mkt_cnt, drop_k = character(0), need_P = TRUE, need_L = FALSE) {
  fp <- po_struct_fm_premiums(fam, prm, sched, fac_mkt, fac_off = po$fac_off)
  fA <- fm_availability(fam, prm, fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (length(drop_k) > 0L) {
    for (k in drop_k) fA[, eo_alts_offer[[k]]] <- FALSE
    fA[, "UN"] <- TRUE
  }
  if (isTRUE(prm$off_dominance)) {
    fA[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  fV <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
  if (po$delta_po != 0) {
    fV <- fV + po$delta_po * mkt_cnt
  }
  out <- list(fp = fp, A = fA)
  if (need_P) out$P <- F$probs(fV, fA)
  if (need_L) out$L <- gnl_logsum(fV, fA, F$alpha, prm$mu_family, prm$beta)
  out
}

# ---- 4. Combined evaluation (with optional offer-drop mixture dv) ------------
po_struct_eval_both <- function(S, F, prm, sched, fac_mkt, po, mkt_cnt, V0 = NULL, dv = NULL) {
  mkt_s <- c("mB", "mS", "mG")
  mkt_f <- c("mB", "mS", "mG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
  sil_s <- "mS"
  sil_f <- c("mS", "SM1S", "SM2S")
  sw <- S$d$wgt
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod

  if (is.null(dv)) {
    se <- po_struct_s_eval(S, S$d, prm, sched, fac_mkt, po, drop = FALSE, need_P = TRUE)
    fe <- po_struct_f_eval(F, F$fam, prm, sched, fac_mkt, po, mkt_cnt, drop_k = character(0), need_P = TRUE)
    sP <- se$P; fP <- fe$P
    sCl <- cm_claims(S$sg, S$mom, se$sp)[, mkt_s, drop = FALSE]
    fCl <- fm_claims(F$fam, F$ca, fe$fp)[, mkt_f, drop = FALSE]
    s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", nrow(S$d))))[, mkt_s, drop = FALSE]
    f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", nrow(F$fam$hiu)),
                                         csr_sm = list(rep("S", nrow(F$fam$hiu)), rep("S", nrow(F$fam$hiu)))))[, mkt_f, drop = FALSE]
    claims_mkt <- sum(sw * sP[, mkt_s] * sCl) + sum(fw * fP[, mkt_f] * fCl)
    std_mkt    <- sum(sw * sP[, mkt_s] * s_std) + sum(fw * fP[, mkt_f] * f_std)
    prem1_mkt  <- sum(sw * sP[, mkt_s] * se$sp$gross1[, mkt_s]) + sum(fw * fP[, mkt_f] * fe$fp$gross1[, mkt_f])
    sil_prem   <- sum(sw * sP[, sil_s] * se$sp$gross1[, sil_s]) + sum(fw * fP[, sil_f] * fe$fp$gross1[, sil_f])
    sp_out <- se$sp; fp_out <- fe$fp
  } else {
    ds <- dv$ds; d1 <- dv$d1; d2 <- dv$d2
    se1 <- po_struct_s_eval(S, S$d, prm, sched, fac_mkt, po, drop = FALSE, need_P = TRUE)
    se0 <- po_struct_s_eval(S, V0$d0, prm, sched, fac_mkt, po, drop = TRUE, need_P = TRUE)
    sP <- (1 - ds) * se1$P + ds * se0$P
    s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", nrow(S$d))))[, mkt_s, drop = FALSE]
    sCl1 <- cm_claims(S$sg, S$mom, se1$sp)[, mkt_s, drop = FALSE]
    sCl0 <- cm_claims(S$sg, S$mom, se0$sp)[, mkt_s, drop = FALSE]
    claims_s <- sum(sw * (1 - ds) * se1$P[, mkt_s] * sCl1) + sum(sw * ds * se0$P[, mkt_s] * sCl0)
    std_s    <- sum(sw * sP[, mkt_s] * s_std)
    prem1_s  <- sum(sw * sP[, mkt_s] * se1$sp$gross1[, mkt_s])
    sil_s_p  <- sum(sw * sP[, sil_s] * se1$sp$gross1[, sil_s])

    states <- list(
      list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)),
      list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
      list(f = V0$f10, k = "2", w = (1 - d1) * d2),
      list(f = V0$f00, k = c("1", "2"), w = d1 * d2)
    )
    fP <- matrix(0, nrow(F$fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts))
    f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", nrow(F$fam$hiu)),
                                         csr_sm = list(rep("S", nrow(F$fam$hiu)), rep("S", nrow(F$fam$hiu)))))[, mkt_f, drop = FALSE]
    claims_f <- 0; std_f <- 0; prem1_f <- 0; sil_f_p <- 0
    fp_out <- NULL
    for (st in states) {
      if (!any(st$w > 0)) next
      fe <- po_struct_f_eval(F, st$f, prm, sched, fac_mkt, po, mkt_cnt, drop_k = st$k, need_P = TRUE)
      if (length(st$k) == 0L) fp_out <- fe$fp
      fP <- fP + st$w * fe$P
      fCl <- fm_claims(st$f, F$ca, fe$fp)[, mkt_f, drop = FALSE]
      claims_f <- claims_f + sum(fw * st$w * fe$P[, mkt_f] * fCl)
      std_f    <- std_f    + sum(fw * st$w * fe$P[, mkt_f] * f_std)
      prem1_f  <- prem1_f  + sum(fw * st$w * fe$P[, mkt_f] * fe$fp$gross1[, mkt_f])
      sil_f_p  <- sil_f_p  + sum(fw * st$w * fe$P[, sil_f] * fe$fp$gross1[, sil_f])
    }
    claims_mkt <- claims_s + claims_f
    std_mkt    <- std_s + std_f
    prem1_mkt  <- prem1_s + prem1_f
    sil_prem   <- sil_s_p + sil_f_p
    sp_out <- se1$sp
  }

  list(
    sP = sP, fP = fP, sp = sp_out, fp = fp_out,
    R = claims_mkt / prem1_mkt,
    Rstd = std_mkt / prem1_mkt,
    L = (claims_mkt - std_mkt) / sil_prem,
    claims = claims_mkt, prem1 = prem1_mkt,
    s_enr = cm_enrollment(S$d, sP),
    f_enr = fm_enrollment(F$fam, fP, F$tc)
  )
}

# ---- 5. On-exchange silver-loading equilibrium solver ------------------------
po_struct_solve_premiums <- function(S, F, prm, sched, b0_mkt, po, mkt_cnt,
                                     V0 = NULL, dv = NULL, tol = 1e-5,
                                     lower = 0.35, upper = 1.25, verbose = FALSE) {
  cm <- po_cost_multiplier(po)
  m_po <- cm$m_po
  Rstd0_eff <- b0_mkt$Rstd / m_po
  L <- b0_mkt$L
  fac <- function(phis, Lval) c(B = phis, S = phis * (1 + Lval) / (1 + b0_mkt$L), G = phis)

  g <- function(phis) {
    for (it in 1:30) {
      e <- po_struct_eval_both(S, F, prm, sched, fac(phis, L), po, mkt_cnt, V0 = V0, dv = dv)
      done <- abs(e$L - L) < 1e-8
      L <<- e$L
      if (done) break
    }
    if (verbose) cat(sprintf("  tier2 silver loop: phi_std %.5f, L %.4f -> Rstd/Rstd0_eff %.5f\n", phis, L, e$Rstd / Rstd0_eff))
    e$Rstd / Rstd0_eff - phis
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.15) { lower <- lower - 0.15; glo <- g(lower) }
  while (ghi > 0 && upper < 2.0)  { upper <- upper + 0.20; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("po_struct_solve_premiums: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol)
  g(r$root)
  f <- fac(r$root, L)
  e <- po_struct_eval_both(S, F, prm, sched, f, po, mkt_cnt, V0 = V0, dv = dv)
  e$phi <- f[["S"]]; e$phi_std <- r$root; e$csr_load <- L; e$csr_load_base <- b0_mkt$L
  e$factors <- f; e$iterations <- r$iter; e$cost <- cm
  e
}

# ---- 6. Exact Tier-2 WTP & Employer-Offer Scenario Solver --------------------
po_struct_wtp <- function(S, F, V0, prm, sched, fac_mkt, po, mkt_cnt) {
  s1 <- po_struct_s_eval(S, S$d, prm, sched, fac_mkt, po, drop = FALSE, need_P = FALSE, need_L = TRUE)$L
  s0 <- po_struct_s_eval(S, V0$d0, prm, sched, fac_mkt, po, drop = TRUE, need_P = FALSE, need_L = TRUE)$L
  f_all <- po_struct_f_eval(F, F$fam, prm, sched, fac_mkt, po, mkt_cnt, drop_k = character(0), need_P = FALSE, need_L = TRUE)$L
  f_no1 <- po_struct_f_eval(F, V0$f01, prm, sched, fac_mkt, po, mkt_cnt, drop_k = "1", need_P = FALSE, need_L = TRUE)$L
  f_no2 <- po_struct_f_eval(F, V0$f10, prm, sched, fac_mkt, po, mkt_cnt, drop_k = "2", need_P = FALSE, need_L = TRUE)$L
  list(s = (s1 - s0) / prm$beta, f1 = (f_all - f_no1) / prm$beta, f2 = (f_all - f_no2) / prm$beta)
}

# Exact Tier-2 PTC split (outlay vs revenue) consistent with po_struct_eval_both()
po_struct_ptc_split <- function(S, F, prm, V0, sched, fac_mkt, po, mkt_cnt, dv, liab_s, liab_h) {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2

  se1 <- po_struct_s_eval(S, S$d, prm, sched, fac_mkt, po, drop = FALSE, need_P = TRUE)
  s <- ledger_ptcf_s(S, se1, 1 - ds, liab_s)
  if (any(ds > 0)) {
    se0 <- po_struct_s_eval(S, V0$d0, prm, sched, fac_mkt, po, drop = TRUE, need_P = TRUE)
    s <- s + ledger_ptcf_s(S, se0, ds, liab_s)
  }

  states <- list(
    list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)),
    list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
    list(f = V0$f10, k = "2", w = (1 - d1) * d2),
    list(f = V0$f00, k = c("1", "2"), w = d1 * d2)
  )
  f <- c(total = 0, rev = 0)
  for (st in states) {
    if (!any(st$w > 0)) next
    fe <- po_struct_f_eval(F, st$f, prm, sched, fac_mkt, po, mkt_cnt, drop_k = st$k, need_P = TRUE)
    f <- f + ledger_ptcf_f(fe, st$f, fac_mkt, st$w, sched, liab_h)
  }
  tot <- (s[["total"]] + f[["total"]]) / 1e9
  rev <- (s[["rev"]] + f[["rev"]]) / 1e9
  list(total_B = tot, revenue_B = rev, outlay_B = tot - rev,
       revenue_share = if (tot > 0) rev / tot else NA_real_)
}

# ---- 7. Top-level Tier-2 Structural PO runner with full net-deficit ledger ---
po_struct_run <- function(base_cal, sched_scen, po, kappa = 0, passes = 2, verbose = FALSE) {
  S <- base_cal$S; F <- base_cal$F; prm <- base_cal$prm; V0 <- base_cal$V0
  sched_base <- base_cal$sched_base
  mkt_cnt <- po_struct_mkt_counts(F$fam)

  # Base on-exchange (MKT) risk-pool anchor (no PO, delta_po = 0, factor = 1)
  po_zero <- po_struct_params("custom", po_blended_rate = 1.50, mkt_blended_rate = 1.50,
                              priv_admin_load = 0.13, po_admin_load = 0.13,
                              util_mult = 1.0, bench_passthrough = 1.0, delta_po = 0, fac_off = 1.0)
  b0_mkt <- po_struct_eval_both(S, F, prm, sched_base, 1.0, po_zero, mkt_cnt)

  dv <- NULL
  holders_out <- NULL
  if (kappa > 0) {
    h <- base_cal$holders
    wb_obj <- po_struct_wtp(S, F, V0, prm, sched_base, 1.0, po_zero, mkt_cnt)
    wb <- c(wb_obj$s[h[src == "s", row]], wb_obj$f1[h[src == "f1", row]], wb_obj$f2[h[src == "f2", row]])
    ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
    phi <- 1.0
    for (pass in seq_len(passes)) {
      ws_obj <- po_struct_wtp(S, F, V0, prm, sched_scen, phi, po, mkt_cnt)
      ws <- c(ws_obj$s[h[src == "s", row]], ws_obj$f1[h[src == "f1", row]], ws_obj$f2[h[src == "f2", row]])
      dW <- numeric(nrow(h)); dW[ord] <- ws - wb
      hd <- eo_drop_probs(h, dW, kappa)
      dv <- eo_drop_vectors(hd, S, F)
      res <- po_struct_solve_premiums(S, F, prm, sched_scen, b0_mkt, po, mkt_cnt, V0 = V0, dv = dv, verbose = verbose)
      phi <- res$factors
      holders_out <- hd
    }
  } else {
    res <- po_struct_solve_premiums(S, F, prm, sched_scen, b0_mkt, po, mkt_cnt, V0 = V0, dv = NULL, verbose = verbose)
  }

  # Exact Tier-2 PTC split + ledger_compute() for Medicaid & ESI tax-exclusion offset
  liab <- ledger_liability(S, F)
  ptc_scen <- po_struct_ptc_split(S, F, prm, V0, sched_scen, res$factors, po, mkt_cnt, dv, liab$s, liab$h)
  ptc_base <- po_struct_ptc_split(S, F, prm, V0, sched_base, base_cal$factors_base, po_zero, mkt_cnt, NULL, liab$s, liab$h)

  ss <- list(S = S, F = F, V0 = V0)
  led <- ledger_compute(base_cal, ss, res, res$factors, dv, sched_scen)
  # Replace PTC lines in net calculation with exact Tier-2 PTC split (which includes delta_po & fac_off=1.0)
  d_ptc_tot <- ptc_scen$total_B - ptc_base$total_B
  d_mcd     <- led$medicaid$change_B
  esi_gain  <- led$esi$revenue_gain_B
  net_def_B <- d_ptc_tot + d_mcd - esi_gain

  enr_s <- stats::setNames(res$s_enr$predicted, res$s_enr$group)
  enr_f <- stats::setNames(res$f_enr$predicted, res$f_enr$group)
  enr_tot <- stats::setNames(enr_s + enr_f[names(enr_s)], names(enr_s))

  list(
    eval = res,
    cost = res$cost,
    phi = res$phi,
    phi_std = res$phi_std,
    csr_load = res$csr_load,
    enr = enr_tot,
    ptc_B = ptc_scen$total_B,
    ptc_outlay_B = ptc_scen$outlay_B,
    ptc_rev_B = ptc_scen$revenue_B,
    d_ptc_vs_cl_B = d_ptc_tot,
    d_mcd_vs_cl_B = d_mcd,
    esi_rev_gain_vs_cl_B = esi_gain,
    net_deficit_vs_cl_B = net_def_B,
    offers_lost_m = if (is.null(holders_out)) 0 else sum(holders_out$wgt * holders_out$d) / 1e6
  )
}
