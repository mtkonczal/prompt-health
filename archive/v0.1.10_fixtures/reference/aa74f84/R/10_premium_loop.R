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
setup_singles <- function(p, prm, sched, plans) {
  sg <- build_singles(p, prm); d <- sg$d
  mom <- cm_oop_moments(d, sg$P, sg$S, plans, prm)
  prem0 <- cm_premiums(d, prm, sched)
  V0 <- cm_base_utility(d, prm, prem0, mom); A0 <- cm_availability(d, prm, prem0)
  cal <- cm_calibrate(d, V0, A0, prm, verbose = FALSE)
  list(sg = sg, d = d, mom = mom, cal = cal, prem0 = prem0, A0 = A0)
}

setup_families <- function(p, prm, sched, plans) {
  fam <- build_families(p, prm)
  mom <- fm_all_moments(fam, plans, prm); tc <- fm_type_counts(fam)
  prem0 <- fm_premiums(fam, prm, sched)
  V0 <- fm_base_utility(fam, prm, prem0, mom); A0 <- fm_availability(fam, prm, prem0)
  prem_free <- prem0; prem_free$C[] <- 0
  oa <- fm_observed_alt(fam, A0, fm_availability(fam, prm, prem_free)); A0 <- oa$A
  alpha <- fm_alpha(fam, A0)
  probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, prm$beta)
  cal <- calibrate_member_shifters(fam, V0, A0, tc, probs, prm, obs_idx = oa$idx, verbose = FALSE)
  list(fam = fam, mom = mom, tc = tc, oa = oa, alpha = alpha, probs = probs, cal = cal, prem0 = prem0, A0 = A0,
       ca = fm_claims_all(fam, plans, prm))
}

# ---- One evaluation of both models at a premium factor --------------------------------------
eval_both <- function(S, F, prm, sched, phi) {
  sp <- cm_premiums(S$d, prm, sched, factor = phi)
  sV <- cm_base_utility(S$d, prm, sp, S$mom); sA <- cm_availability(S$d, prm, sp)
  sP <- cm_predict(S$d, sV, sA, S$cal, prm)
  fp <- fm_premiums(F$fam, prm, sched, factor = phi)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod          # families: HIU dollars x average member weight
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(F$fam, F$ca, fp)
  claims <- sum(sw * sP[, ng] * sCl) + sum(fw * fP * fCl)
  prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fP * fp$gross1)
  list(sP = sP, fP = fP, sp = sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
       s_enr = cm_enrollment(S$d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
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
solve_premiums <- function(S, F, prm, sched, R0, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = TRUE, eval_fun = eval_both, base = NULL, b0 = NULL, ...) {
  if (isTRUE(prm$silver_load)) {
    if (is.null(base) && is.null(b0)) stop("Silver-only CSR loading needs the base evaluation: pass base = eval_both(...).", call. = FALSE)
    return(solve_premiums_silver(S, F, prm, sched, base, tol = tol, lower = lower, upper = upper, verbose = verbose, eval_fun = eval_fun, b0 = b0))
  }
  cache <- new.env()
  g <- function(phi) {
    e <- eval_fun(S, F, prm, sched, phi)
    assign(sprintf("%.10f", phi), e, envir = cache)
    if (verbose) cat(sprintf("  premium loop: phi %.5f -> R/R0 %.5f\n", phi, e$R / R0))
    e$R / R0 - phi
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
  while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("Premium loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol)
  e <- eval_fun(S, F, prm, sched, r$root)
  e$phi <- r$root; e$iterations <- r$iter; e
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
tier_ratio <- function(fips, prm) {
  if (is.null(prm$tier_ratio_state)) return(prm$tier_prem_ratio)
  st <- prm$tier_ratio_state
  i <- match(as.integer(fips), st$GESTFIPS)
  if (anyNA(i)) stop("tier_ratio: state missing from the real-plan table.", call. = FALSE)
  out <- cbind(B = st$B[i], S = st$S[i], G = st$G[i])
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
  std <- sum(sw * e$sP[, ng] * s_std) + sum(fw * e$fP * f_std)
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  silver_prem <- sum(sw * e$sP[, sil_s] * e$sp$gross1[, sil_s]) + sum(fw * e$fP[, sil_f] * e$fp$gross1[, sil_f])
  list(Rstd = std / e$prem1, L = (e$claims - std) / silver_prem)
}

solve_premiums_silver <- function(S, F, prm, sched, base, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = TRUE, eval_fun = eval_both, b0 = NULL) {
  if (is.null(b0)) b0 <- silver_components(S, F, base)
  L <- b0$L; last <- NULL
  fac <- function(phis, L) c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis)
  g <- function(phis) {
    for (it in 1:30) {                     # inner fixed point for the silver load at this index rate
      e <- eval_fun(S, F, prm, sched, fac(phis, L)); cp <- silver_components(S, F, e)
      done <- abs(cp$L - L) < 1e-8; L <<- cp$L
      if (done) break
    }
    if (verbose) cat(sprintf("  silver loop: phi_std %.5f, load %.4f (base %.4f) -> Rstd/Rstd0 %.5f\n", phis, L, b0$L, cp$Rstd / b0$Rstd))
    cp$Rstd / b0$Rstd - phis
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
  while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("Silver loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol)
  g(r$root)                                # settle L at the root
  f <- fac(r$root, L)
  e <- eval_fun(S, F, prm, sched, f)
  e$phi <- f[["S"]]; e$phi_std <- r$root; e$csr_load <- L; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- r$iter
  e
}
