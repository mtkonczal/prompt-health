# =============================================================================
# 10_premium_loop.R
# Nongroup premium loop (CBO's premium-balancing step; not released, spec
# s. 1 step 3d and s. 7) and setup helpers for running singles and families
# together.
#
# Single risk pool: marketplace and outside-marketplace plans (ACA single
# risk pool rule, 45 CFR 156.80), one national pool. ASSUMPTION: CBO balances
# by market; state pools are a later refinement.
#
# Insurer claims for an enrollee (or a family's plan members) under a tier:
#   claims = E[spending of plan members] - E[plan out-of-pocket]
# Silver with cost-sharing reductions uses the CSR plan's out-of-pocket, so
# the insurer bears the reduction (CSRs are unfunded since 2017; insurers
# load the cost onto silver premiums). Spending does not vary by plan
# (HISIM2 holds the spending distribution fixed across options).
#
# Premiums: every nongroup premium is base premium x factor phi. Balance
# requires premiums x (1 - load) = claims. Anchoring the base year at phi = 1
# with observed premiums gives (1 - load) = R0 = claims0 / premiums0, so in a
# scenario phi solves  phi = R(phi) / R0,  R(phi) = sum P(phi) x claims /
# sum P(phi) x base premium. The loading cancels. Solved by damped iteration.
# =============================================================================

# Singles: insurer claims per person for each nongroup alternative (n x 6),
# given the scenario's CSR level for marketplace silver.
cm_claims <- function(sg, mom, prem) {
  Es <- rowSums(sg$P * sg$S)
  cl <- if (!is.null(mom$gen_claims)) function(t) mom$gen_claims[[t]] else function(t) Es - mom$plan[[t]]$e   # session 15: induced spending
  ms <- numeric(length(Es))
  for (t in unique(prem$csr)) { i <- prem$csr == t; ms[i] <- cl(t)[i] }
  cbind(mB = cl("B"), mS = ms, mG = cl("G"), oB = cl("B"), oS = cl("S"), oG = cl("G"))
}

# Families: E[plan members' spending] - E[plan OOP] for one coverage pattern and plan.
fm_plan_claims <- function(fam, cover, plan, prm) {
  mem <- fam$mem; isF <- cover == "F"
  tot <- rowsum(fam$Sp * isF, mem$h, reorder = TRUE)
  nF <- c(rowsum(as.numeric(isF), mem$h, reorder = TRUE))
  mult <- ifelse(nF >= 2, prm$family_multiplier, 1)
  gm <- if (is.null(plan$gen_m)) 1 else plan$gen_m     # session 15: induced spending (1 when off)
  rowMeans(tot * gm) - rowMeans(oop(tot * gm, D = plan$D * mult, c0 = 1, c1 = plan$c1, M = plan$M * mult))
}

fm_claims_all <- function(fam, plans, prm) {
  pl <- function(x) plans[plan == x]
  out <- list()
  cvm <- fm_member_cover(fam$mem, "mB"); cvo <- fm_member_cover(fam$mem, "oB")
  for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("m", t)]] <- fm_plan_claims(fam, cvm, pl(t), prm)
  for (t in c("B", "S", "G")) out[[paste0("o", t)]] <- fm_plan_claims(fam, cvo, pl(t), prm)
  for (k in 1:2) {
    cvk <- fm_member_cover(fam$mem, paste0("SM", k, "S"))
    for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("SM", k, t)]] <- fm_plan_claims(fam, cvk, pl(t), prm)
  }
  out
}

# Families: H x J claims matrix for the scenario (0 for non-nongroup alternatives).
fm_claims <- function(fam, ca, prem) {
  H <- nrow(fam$hiu)
  Cl <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  pick <- function(prefix, csr) { v <- numeric(H); for (t in unique(csr)) { i <- csr == t; v[i] <- ca[[paste0(prefix, t)]][i] }; v }
  Cl[, "mB"] <- ca$mB; Cl[, "mS"] <- pick("m", prem$csr); Cl[, "mG"] <- ca$mG
  Cl[, "oB"] <- ca$oB; Cl[, "oS"] <- ca$oS; Cl[, "oG"] <- ca$oG
  for (k in 1:2) {
    Cl[, paste0("SM", k, "B")] <- ca[[paste0("SM", k, "B")]]
    Cl[, paste0("SM", k, "S")] <- pick(paste0("SM", k), prem$csr_sm[[k]])
    Cl[, paste0("SM", k, "G")] <- ca[[paste0("SM", k, "G")]]
  }
  Cl
}

# ---- Setup: calibrated singles and families at base-year premiums -------------------------
setup_singles <- function(p, prm, sched, plans, par_parents = NULL) {
  sg <- if (is.null(par_parents)) build_singles(p, prm) else build_singles_par(p, prm, par_parents); d <- sg$d   # Route S: NULL = as always
  mom <- cm_oop_moments(d, sg$P, sg$S, plans, prm)
  prem0 <- cm_premiums(d, prm, sched)
  V0 <- cm_base_utility(d, prm, prem0, mom); A0 <- cm_availability(d, prm, prem0)
  cal <- cm_calibrate(d, V0, A0, prm, verbose = FALSE)
  list(sg = sg, d = d, mom = mom, cal = cal, prem0 = prem0, A0 = A0)
}

setup_families <- function(p, prm, sched, plans) {
  fam <- build_families(p, prm)
  need_dual <- isTRUE(prm$fam_ecd_shifter) || (!is.null(prm$ecd_cal_mode) && !identical(prm$ecd_cal_mode, "off"))
  mom <- fm_all_moments(fam, plans, prm); tc <- fm_type_counts(fam, dual = need_dual, split_mcd = isTRUE(prm$regularize_shifters))
  prem0 <- fm_premiums(fam, prm, sched)
  V0 <- fm_base_utility(fam, prm, prem0, mom); A0 <- fm_availability(fam, prm, prem0)
  prem_free <- prem0; prem_free$C[] <- 0
  od <- if (isTRUE(prm$fam_ecd_shifter)) fm_obs_dual(fam$mem) else NULL            # Phase 4 T3d (NULL = as always)
  oa <- fm_observed_alt(fam, A0, fm_availability(fam, prm, prem_free), obs_dual = od, tie2 = isTRUE(prm$fam_obs_tie2)); A0 <- oa$A   # D87 tie2
  pubdom_m <- if (isTRUE(prm$fam_pub_dominance)) fm_pubdom_members(fam$mem, oa$idx) else NULL      # D87 Change 2 (NULL = as always)
  A0 <- fm_pub_dominance(A0, list(fam = fam, pubdom_m = pubdom_m), prm)
  alpha <- fm_alpha(fam, A0)
  probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, cm_choice_beta(prm))
  cal <- calibrate_member_shifters(fam, V0, A0, tc, probs, prm, obs_idx = oa$idx, verbose = FALSE, obs_dual = od)
  out <- list(fam = fam, mom = mom, tc = tc, oa = oa, alpha = alpha, probs = probs, cal = cal, prem0 = prem0, A0 = A0,
       ca = fm_claims_all(fam, plans, prm))
  if (!is.null(pubdom_m)) out$pubdom_m <- pubdom_m      # added ONLY when the switch is on, so an OFF state has exactly the old element set
  out
}

# Matrix index of the HIU x alternative cells forced available (each HIU's observed alternative). F$force (scenario
# states, R/16_scenario.R) is a logical per HIU: FALSE where the observed alternative is no longer reachable under the
# scenario's eligibility, so it is not forced. NULL (every base-year and projection state) = all HIUs, as always.
fm_force_index <- function(F, n) {
  ix <- cbind(seq_len(n), F$oa$idx)
  if (!is.null(F$force)) ix <- ix[F$force, , drop = FALSE]
  ix
}

# ---- One evaluation of both models at a premium factor --------------------------------------
eval_both <- function(S, F, prm, sched, phi) {
  if (!is.null(S$po) && po_active(S$po)) return(eval_both_po(S, F, prm, sched, phi))   # public option (R/28_public_option.R); S$po is NULL in every other state
  sp <- cm_premiums(S$d, prm, sched, factor = phi)
  sA <- cm_availability(S$d, prm, sp)
  sV <- cm_base_utility(S$d, prm, sp, S$mom, sA)
  sP <- cm_predict(S$d, sV, sA, S$cal, prm)
  fp <- fm_premiums(F$fam, prm, sched, factor = phi)
  fA <- fm_availability(F$fam, prm, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, prm)                            # D87 Change 2, after forcing (before p5_k_compose reads fA)
  fV <- fm_base_utility(F$fam, prm, fp, F$mom, if (is.null(F$k)) fA else NULL) + F$cal$shift
  fk <- NULL                                                    # mBk (design v4): composite of the two variants on k-eligible HIUs; NULL = as always
  if (!is.null(F$k)) { fk <- p5_k_compose(F, fV, fA, prm, sched, phi); fV <- fk$V; fA <- fk$A }
  fP <- F$probs(fV, fA)
  if (!is.null(fk)) fk <- p5_k_finish(fk, F, fP)
  fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi)               # M-variant part of the probability (fP itself when mBk is off)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod          # families: HIU dollars x average member weight
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(F$fam, F$ca, fp)
  claims <- sum(sw * sP[, ng] * sCl) + sum(fw * fPM * fCl) + (if (is.null(fk)) 0 else sum(fw[fk$kk] * fk$Pk * fk$Cl))
  prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fPM * fp$gross1) + (if (is.null(fk)) 0 else sum(fw[fk$kk] * fk$Pk * fk$G1))
  out <- list(sP = sP, fP = fP, sp = sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
       s_enr = cm_enrollment(S$d, sP), f_enr = p5_k_enr(fm_enrollment(F$fam, fPM, F$tc), fk))
  if (!is.null(fk)) out$fk <- fk                                 # a new element ONLY when mBk is on
  out
}

# ---- Fixed point ----------------------------------------------------------------------------
# Solve phi = R(phi) / R0 as a 1-D root: g(phi) = R(phi) / R0 - phi. Bracketed
# with uniroot (damped iteration failed to converge at one grid point on
# 2026-11-25). The bracket widens if needed; errors if no root is found.
# eval_fun: the evaluation to iterate (default eval_both); the employer offer
# module passes eval_both_offers with the scenario's offer drops (session 9).
# base: the base-year evaluation (eval_both at the base schedule, factor 1);
# needed only when prm$silver_load is TRUE, which hands off to
# solve_premiums_silver().
# b0 (projection years, session 12): the base year's silver_components(),
# passed instead of base when the anchor is an earlier year's base evaluation.
solve_premiums <- function(S, F, prm, sched, R0, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = TRUE, eval_fun = eval_both, base = NULL, b0 = NULL, po_warm = NULL, ...) {
  tol_use <- if (!is.null(prm$prem_root_tol)) prm$prem_root_tol else tol
  if (isTRUE(prm$silver_load)) {
    if (is.null(base) && is.null(b0)) stop("Silver-only CSR loading needs the base evaluation: pass base = eval_both(...).", call. = FALSE)
    return(solve_premiums_silver(S, F, prm, sched, base, tol = tol_use, lower = lower, upper = upper, verbose = verbose, eval_fun = eval_fun, b0 = b0, po_warm = po_warm))
  }
  g <- function(phi) {
    e <- eval_fun(S, F, prm, sched, phi)
    if (verbose) cat(sprintf("  premium loop: phi %.5f -> R/R0 %.5f\n", phi, e$R / R0))
    e$R / R0 - phi
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
  while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("Premium loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol_use)
  e <- eval_fun(S, F, prm, sched, r$root)
  e$phi <- r$root; e$iterations <- r$iter; e$prem_resid <- e$R / R0 - r$root; e
}

# ---- Silver-only CSR loading (owner decision D11; built session 9, 2026-11-26) ----------------
# The default loop scales every nongroup premium by one factor, so the cost of
# cost-sharing reductions (CSRs, unfunded since 2017) is spread over all tiers.
# Insurers actually load it on silver ("silver loading"), and the benchmark is
# silver. Here, following session 8's definitions (analysis/premium_gap.R, 2e):
#   index rate:  phi_std = Rstd(f) / Rstd0, Rstd = standard claims / premiums at factor 1
#   silver load: L = CSR cost / silver premiums at factor 1 (on- and off-marketplace silver)
#   factors:     bronze and gold phi_std; silver phi_std * (1 + L) / (1 + L0)
# Base year: f = 1 for every tier (observed premiums, whatever load they carry).
# The reported phi is the silver (benchmark) factor; phi_std and L are kept.
# factor: one number (all tiers), c(B, S, G) (named; tier-specific), or an
# unnamed vector of per-unit factors (one per person or HIU, all tiers alike;
# premium_gap.R's state-pool counterfactual). The per-unit case was rejected
# from session 9 until session 10 (fix suggested by the wealth session).
tier_factor <- function(factor) {
  if (length(factor) == 1) return(c(B = factor, S = factor, G = factor))
  if (is.null(names(factor))) return(list(B = factor, S = factor, G = factor))
  stopifnot(all(c("B", "S", "G") %in% names(factor)))
  factor[c("B", "S", "G")]
}

# Gross premiums by tier, n x 3 (B, S, G): (base x tier factor x rate) x tier
# ratio, the multiplication order used before tier factors existed.
# ratio: c(B, S, G) (national) or an n x 3 matrix (state ratios, real_plans).
tier_gross <- function(base, fv, ratio, rate = 1) {
  rt <- function(t) if (is.matrix(ratio)) ratio[, t] else ratio[[t]]
  out <- vapply(c("B", "S", "G"), function(t) (base * fv[[t]] * rate) * rt(t), numeric(length(base)))
  if (!is.matrix(out)) out <- matrix(out, nrow = length(base), dimnames = list(NULL, c("B", "S", "G")))
  out
}

# Tier price ratios to the benchmark for people in states `fips`: the national
# c(B, S, G) vector (default; same object as before, so default arithmetic is
# unchanged) or, with real plan prices (prm$tier_ratio_state, session 10), an
# n x 3 matrix of state ratios.
tier_ratio <- function(fips, prm, rows = NULL) {
  local <- !is.null(rows$RatingAreaId) && any(!is.na(rows$RatingAreaId))
  if (is.null(prm$tier_ratio_state)) {
    if (!local) return(prm$tier_prem_ratio)
    out <- matrix(rep(prm$tier_prem_ratio, each = length(fips)), length(fips),
                  dimnames = list(NULL, c("B", "S", "G")))
  } else {
    st <- prm$tier_ratio_state
    i <- match(as.integer(fips), st$GESTFIPS)
    if (anyNA(i)) stop("tier_ratio: state missing from the real-plan table.", call. = FALSE)
    out <- cbind(B = st$B[i], S = st$S[i], G = st$G[i])
  }
  if (local) {
    for (t in c("B", "S", "G")) {
      rt <- rows[[paste0("ra_ratio_", tolower(t))]]
      out[is.finite(rt), t] <- rt[is.finite(rt)]
    }
  }
  out
}

# Base premiums times tier ratios, n x 3: outer() for the national vector (as
# before), elementwise rows for a state matrix.
tier_mult <- function(x, ratio) if (is.matrix(ratio)) x * ratio else outer(x, ratio)

silver_components <- function(S, F, e) {
  n <- nrow(S$d); H <- nrow(F$fam$hiu)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n)))
  f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  fk <- e$fk                                                   # mBk (design v4): NULL = as always
  fPM <- if (is.null(fk)) e$fP else e$fP * (1 - fk$Pi)
  Hk <- if (is.null(fk)) 0L else length(fk$kk)
  f_std_k <- if (is.null(fk)) NULL else fm_claims(F$k$fam, F$k$ca, list(csr = rep("S", Hk), csr_sm = list(rep("S", Hk), rep("S", Hk))))
  std <- sum(sw * e$sP[, ng] * s_std) + sum(fw * fPM * f_std) + (if (is.null(fk)) 0 else sum(fw[fk$kk] * fk$Pk * f_std_k))
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  silver_prem <- sum(sw * e$sP[, sil_s] * e$sp$gross1[, sil_s]) + sum(fw * fPM[, sil_f] * e$fp$gross1[, sil_f]) + (if (is.null(fk)) 0 else sum(fw[fk$kk] * fk$Pk[, sil_f] * fk$G1[, sil_f]))
  list(Rstd = std / e$prem1, L = (e$claims - std) / silver_prem)
}

# ---- Joint solver (prm$prem_solver == "joint", v0.3.15) -----------------------------------------
# Finds x with r(x) = x - G(x) = 0 for all prices at once by Broyden's method, instead of a bracketing root around an inner fixed
# point. r_of(x) returns list(r = residuals, ...) and the whole list is kept, so the state returned is the one evaluated at x.
# Budget cliffs make G jump by about 1e-5 to 1e-4 as single households cross a threshold. So the Jacobian is updated only on steps
# larger than small_step (on smaller ones a jump would be read as a slope), and after four evaluations in a row without improvement (or
# maxit) the best point is accepted, and marked stalled, when its residual is at most stall_tol. Otherwise returns NULL and callers fall back to the nested solver.
joint_solve <- function(r_of, x, B = NULL, tol = 1e-7, maxit = 30L, step_max = 0.25, small_step = 3e-4, stall_tol = 1e-5) {
  k <- length(x); if (is.null(B)) B <- diag(k)
  size <- function(z) if (is.null(z) || !all(is.finite(z$r))) Inf else max(abs(z$r))
  cur <- r_of(x); n <- 1L; idle <- 0L; shrink <- 1
  if (!is.finite(size(cur))) return(NULL)
  best <- list(x = x, state = cur)
  while (size(best$state) > tol && n < maxit && idle < 4L) {
    dx <- -shrink * as.vector(B %*% cur$r); dx <- dx / max(1, abs(dx) / step_max)
    nw <- r_of(x + dx); n <- n + 1L
    if (!is.finite(size(nw))) return(NULL)
    if (max(abs(dx)) > small_step) {
      Bdr <- as.vector(B %*% (nw$r - cur$r)); den <- sum(dx * Bdr)
      B <- if (is.finite(den) && abs(den) > 1e-3 * sum(dx^2)) B + (dx - Bdr) %*% (t(dx) %*% B) / den else diag(k)
    }
    if (size(nw) < size(best$state)) { best <- list(x = x + dx, state = nw); idle <- 0L; shrink <- 1 } else idle <- idle + 1L
    # A large overshoot is not followed: the next step starts from the best point, with the updated Jacobian and half the step.
    if (size(nw) <= 2 * size(cur)) { x <- x + dx; cur <- nw } else { x <- best$x; cur <- best$state; shrink <- shrink / 2 }
  }
  resid <- size(best$state)
  if (resid > max(tol, stall_tol)) { message(sprintf("joint_solve: no solution within the limit, best residual %.1e (limit %.0e).", resid, max(tol, stall_tol))); return(NULL) }
  if (resid > tol) message(sprintf("joint_solve: stopped beside a jump, residual %.1e (tolerance %.0e).", resid, tol))
  list(x = best$x, B = B, state = best$state, evals = n, resid = resid, stalled = resid > tol)
}
# Prices a trial step may not cross: index rate and silver-load factors near or below zero. Outside, r_of() returns NULL and the caller uses the nested solver.
joint_domain_ok <- function(phi_std, loads) isTRUE(phi_std > 0.1 && all(1 + loads > 0.1))
prem_joint_on <- function(prm) identical(prm$prem_solver, "joint")

solve_premiums_silver <- function(S, F, prm, sched, base, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = TRUE, eval_fun = eval_both, b0 = NULL, po_warm = NULL) {
  tol_use <- if (!is.null(prm$prem_root_tol)) prm$prem_root_tol else tol
  if (!is.null(S$po) && po_active(S$po))   # public option: separate private / public silver loads (R/28)
    return(solve_premiums_silver_po(S, F, prm, sched, base, tol = tol_use, lower = lower, upper = upper, verbose = verbose, b0 = b0,
                                    eval_fun = if (identical(eval_fun, eval_both)) NULL else eval_fun, po_warm = po_warm))
  if (is.null(b0)) b0 <- silver_components(S, F, base)
  inner_tol <- if (!is.null(prm$prem_inner_tol)) prm$prem_inner_tol else 1e-8
  inner_maxit <- if (!is.null(prm$prem_inner_tol)) 80L else 30L
  strict_inner <- !is.null(prm$prem_inner_tol)
  L <- b0$L; last <- NULL; any_cap_hit <- FALSE
  fac <- function(phis, L) c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis)
  if (prem_joint_on(prm)) {
    j <- joint_solve(function(x) {
      if (!joint_domain_ok(x[1], x[2])) return(NULL)
      e <- eval_fun(S, F, prm, sched, fac(x[1], x[2])); cp <- silver_components(S, F, e)
      list(e = e, r = x - c(cp$Rstd / b0$Rstd, cp$L))
    }, x = if (is.null(po_warm$x)) c(1, b0$L) else po_warm$x, B = po_warm$B, tol = prm$prem_joint_tol, stall_tol = prm$prem_joint_stall_tol)
    if (!is.null(j)) {
      e <- j$state$e; f <- fac(j$x[1], j$x[2])
      e$phi <- f[["S"]]; e$phi_std <- j$x[1]; e$csr_load <- j$x[2]; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- j$evals
      e$prem_resid <- -j$state$r[1]; e$inner_gap <- abs(j$state$r[2]); e$any_cap_hit <- FALSE
      e$prem_discontinuous <- j$stalled; e$prem_jump_width <- if (j$stalled) j$resid else NA_real_; e$joint <- j[c("x", "B", "evals", "resid")]
      return(e)
    }
    message("solve_premiums_silver: joint solver stalled; using the nested solver.")
  }
  g <- function(phis) {
    done <- FALSE
    for (it in seq_len(inner_maxit)) {     # inner fixed point for the silver load at this index rate
      e <- eval_fun(S, F, prm, sched, fac(phis, L)); cp <- silver_components(S, F, e)
      gap <- abs(cp$L - L); done <- gap < inner_tol; L <<- cp$L
      if (done) break
    }
    if (!done) {
      any_cap_hit <<- TRUE
      msg <- sprintf("solve_premiums_silver: inner CSR load loop did not converge in %d iterations at phi_std=%.5f (gap %.2e).", inner_maxit, phis, gap)
      if (strict_inner) stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
    }
    if (verbose) cat(sprintf("  silver loop: phi_std %.5f, load %.4f (base %.4f) -> Rstd/Rstd0 %.5f\n", phis, L, b0$L, cp$Rstd / b0$Rstd))
    cp$Rstd / b0$Rstd - phis
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
  while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("Silver loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol_use)
  phi_pick <- r$root
  g(phi_pick)                              # settle L at the root
  f <- fac(phi_pick, L)
  e <- eval_fun(S, F, prm, sched, f)
  cp_final <- silver_components(S, F, e)
  res_root <- cp_final$Rstd / b0$Rstd - phi_pick
  inner_gap_final <- abs(cp_final$L - L)
  prem_disc <- FALSE; prem_jump_width <- NA_real_
  if (strict_inner) {
    if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol) {
      stop(sprintf("solve_premiums_silver: post-root inner_gap check failed (inner_gap=%.2e >= %.2e).", inner_gap_final, inner_tol), call. = FALSE)
    }
    if (!is.finite(res_root)) {
      stop("solve_premiums_silver: post-root residual is non-finite.", call. = FALSE)
    }
    if (abs(res_root) > 1e-6) {
      eps <- max(4 * r$estim.prec, 1e-8)
      g_m <- g(r$root - eps); g_p <- g(r$root + eps)
      if (is.finite(r$estim.prec) && r$estim.prec <= max(10 * tol_use, 1e-9) &&
          is.finite(g_m) && is.finite(g_p) && (g_m * g_p <= 0) && abs(res_root) < 1e-2 && abs(g_p - g_m) < 1e-2) {
        prem_disc <- TRUE; prem_jump_width <- abs(g_p - g_m)
        cand_phi <- c(r$root - eps, r$root, r$root + eps)
        cand_g <- c(g_m, res_root, g_p)
        phi_pick <- cand_phi[which.min(abs(cand_g))]
        g(phi_pick)
        f <- fac(phi_pick, L)
        e <- eval_fun(S, F, prm, sched, f)
        cp_final <- silver_components(S, F, e)
        res_root <- cp_final$Rstd / b0$Rstd - phi_pick
        inner_gap_final <- abs(cp_final$L - L)
        if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol || !is.finite(res_root) || abs(res_root) >= 1e-2) {
          stop(sprintf("solve_premiums_silver: post-jump check failed (prem_resid=%.2e, inner_gap=%.2e >= %.2e).", res_root, inner_gap_final, inner_tol), call. = FALSE)
        }
        warning(sprintf("solve_premiums_silver: bracketed discrete jump at phi_std=%.8f (prem_resid=%.2e, jump=%.2e, estim.prec=%.2e).",
                        phi_pick, res_root, prem_jump_width, r$estim.prec), call. = FALSE)
      } else {
        stop(sprintf("solve_premiums_silver: post-root residual check failed (prem_resid=%.2e, inner_gap=%.2e, estim.prec=%.2e).",
                     res_root, inner_gap_final, r$estim.prec), call. = FALSE)
      }
    }
  }
  e$phi <- f[["S"]]; e$phi_std <- phi_pick; e$csr_load <- L; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- r$iter
  e$prem_resid <- res_root; e$inner_gap <- inner_gap_final; e$any_cap_hit <- any_cap_hit
  e$prem_discontinuous <- prem_disc; e$prem_jump_width <- prem_jump_width
  e
}
