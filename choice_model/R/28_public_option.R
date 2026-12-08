# =============================================================================
# 28_public_option.R   (PROMPT; public option as a plan people choose; rulings: docs/research/decisions/public_option_design_rulings.md,
#                       design note: docs/research/designs/public_option_choice_design.md)
# Replaces the cost-multiplier modules (retired). The public plan is an ADDED plan: within each tier (B, S, G), on and off exchange, a
# composite of the private plan and the public plan with scale lambda. Default OFF: S$po / F$po are NULL in every state the rest of the
# model builds, eval_both() dispatches here only when S$po is set and the plan is active (po_active()), so the default path is untouched.
#
# Composite (log-sum-neutral normalization). For column a with private utility V_p and public utility V_q (dollars, shifters included):
#   V_p' = V_p + (lambda/beta) ln(1 - s0),   V_q' = V_q + (lambda/beta) ln(s0) + delta
#   V*   = (lambda/beta) ln( exp(beta V_p'/lambda) + exp(beta V_q'/lambda) ),   pi = P(public | a) = 1 / (1 + exp(beta (V_p' - V_q')/lambda))
# At equal price and delta = 0, V* = V_p exactly (so the nest log-sum is unchanged) and pi = s0. When only one variant is available the
# composite is that variant exactly (no normalization; delta stays on the public plan). V* enters nl_probs() in column a; the nests, mu
# and beta are untouched.
#
# Pricing (ruling 9, 13). r = pi_rate x util x (1 - l_priv) / (1 - l_po) x (1 + wedge)   [public-to-private price ratio, same tier and area]
#   m   = 1 - rho (1 - r)                         private claims multiplier (insurer response, through provider prices)
#   q   = r / m                                   public price / FINAL private price (<= 1)
# The private index phi is solved with private claims scaled by m, so the PRE-response private price is phi / m (at the current iterate of
# the market index) and the public price is r x phi / m. Tier factors: private c(B = phi, S = phi (1 + L)/(1 + L0), G = phi);
# public c(B = q phi, S = q phi (1 + L_po)/(1 + L0), G = q phi). L (private) and L_po (public) are silver CSR loads computed from the
# respective silver enrollment, iterated jointly (damped, flagged if not converged).
#
# Risk pool (central: full risk adjustment). The single pool balances on ALL nongroup enrollees, private and public, with risk measured on
# the common (private-price) basis: raw claims over premiums at factor 1. po$ra in [0, 1] weights the public enrollees in the pool: 1 = full
# risk adjustment (central), 0 = private enrollees only ("no risk adjustment for the private side").
#
# Benchmark (ruling 8). Credit benchmark per person from the private second-lowest silver S2 = bench_own x f_S (the model's benchmark),
# the lowest private silver Smin = ratio_Smin(state) x S2 and the public silver Spo:
#   "current_law"  : second-lowest of all silver plans = median(Spo, Smin, S2)
#   "po_benchmark" : the public silver plan wherever it is lower = min(Spo, S2)
# APPROXIMATION: the person file has no rating area, so Smin/S2 is the state mean of the rating-area ratio (unweighted; SBM states at the
# HealthCare.gov weighted mean), choice_model/data/exchange_py2026_state_po_inputs.csv.
# =============================================================================

# ---- 1. Configuration --------------------------------------------------------------------------------------------------------
# Provider-price ratio pi_rate: service-weighted ratio of public to private payment rates, both as multiples of Medicare.
# rates_<hospital>_<physician> are percents of Medicare. The private blended medical rate b (default 1.5; range 1.3-1.7) scales the private
# hospital and physician multiples proportionally (their 1.5-reference values are 1.68 and 1.25). UNSOURCED judgment, needs a source.
po_rate_presets <- list(rates_100_100 = c(hosp = 1.00, phys = 1.00), rates_125_110 = c(hosp = 1.25, phys = 1.10))
po_pi_rate <- function(rates, blended_private = 1.5, year_growth = 0) {
  pr <- if (is.character(rates)) po_rate_presets[[rates]] else rates
  if (is.null(pr)) stop("po: unknown rates preset ", rates, call. = FALSE)
  k <- blended_private / 1.5
  w <- c(hosp = 0.45, phys = 0.30, rx = 0.18, other = 0.07)           # service shares of under-65 nongroup claims (as the retired module; MEPS-HC / CBO WP 2020-08)
  pub <- c(hosp = pr[["hosp"]], phys = pr[["phys"]], rx = 0.95, other = 1.00)
  prv <- c(hosp = 1.68 * k, phys = 1.25 * k, rx = 1.00, other = 1.30)
  sum(w * pub / prv)
}

po_config <- function(rates = "rates_125_110", blended_private = 1.5, util = 1.05, l_priv = 0.17, l_po = 0.08, lambda = 0.25, delta = 0,
                      rho = 0.25, wedge = 0, ra = 1, statute = c("current_law", "po_benchmark"), avail = NULL, s0 = NULL,
                      q_override = NULL, pi_rate = NULL, tiers = c("B", "S", "G"), damp = 0.7, inner_maxit = 60L, price_equal = FALSE, data_dir = "choice_model/data", ...) {
  stopifnot(...length() == 0L, util > 0, l_priv >= 0, l_priv < 1, l_po >= 0, l_po < 1, lambda > 0, lambda <= 0.5, rho >= 0, rho <= 1,
            ra >= 0, ra <= 1, damp > 0, damp <= 1, all(tiers %in% c("B", "S", "G")))
  statute <- match.arg(statute)
  pi_r <- if (is.null(pi_rate)) po_pi_rate(rates, blended_private) else pi_rate
  r <- pi_r * util * (1 - l_priv) / (1 - l_po) * (1 + wedge)
  m <- 1 - rho * (1 - r)
  list(rates = rates, blended_private = blended_private, pi_rate = pi_r, util = util, l_priv = l_priv, l_po = l_po, lambda = lambda, delta = delta,
       rho = rho, wedge = wedge, ra = ra, statute = statute, avail = avail, s0 = s0, q_override = q_override, tiers = tiers, damp = damp, inner_maxit = inner_maxit, price_equal = price_equal,
       r = r, m = m, q = if (is.null(q_override)) r / m else q_override, data_dir = data_dir)
}

# State table (GESTFIPS -> ratio_Smin, s0, share_le2), built by data_build/po_state_inputs_2026.R.
po_state_table <- function(data_dir = "choice_model/data") {
  f <- file.path(data_dir, "exchange_py2026_state_po_inputs.csv")
  if (!file.exists(f)) stop("po: run choice_model/data_build/po_state_inputs_2026.R first.", call. = FALSE)
  data.table::fread(f)
}

# Row vectors for a person-level table with GESTFIPS (singles d or family hu): availability, s0, ratio_Smin.
po_rows <- function(x, po) {
  st <- po_state_table(po$data_dir); i <- match(as.integer(x$GESTFIPS), st$GESTFIPS)
  if (anyNA(i)) stop("po: state missing from the PO state table.", call. = FALSE)
  av <- if (is.null(po$avail)) rep(TRUE, nrow(x)) else if (is.function(po$avail)) as.logical(po$avail(x)) else rep(as.logical(po$avail), length.out = nrow(x))
  s0 <- if (is.null(po$s0)) st$s0[i] else rep(po$s0, length.out = nrow(x))
  list(avail = av, s0 = s0, rSmin = st$ratio_Smin[i])
}

# The plan is active when it is available somewhere at a finite price. Otherwise every function below is bypassed (the old code runs).
po_active <- function(po) !is.null(po) && is.finite(po$q) && any(po$rows_any)

# Attach the public option to a calibrated singles object (and families later). Returns copies; the base calibration is untouched.
po_attach_singles <- function(S, po, L0) {
  po <- c(po, list(L0 = L0)); rw <- po_rows(S$d, po); po$rows <- rw; po$rows_any <- any(rw$avail) && length(po$tiers) > 0L
  S$po <- po; S
}

# ---- 2. Composite ---------------------------------------------------------------------------------------------------------
# Vp, Vq: utilities (dollars, shifters included); Ap, Aq: availability; s0: n vector. Returns V* and pi (public share within the column).
po_compose <- function(Vp, Vq, Ap, Aq, lambda, beta, s0, delta) {
  both <- Ap & Aq
  a <- beta * (Vp + (lambda / beta) * log(1 - s0)) / lambda
  b <- beta * (Vq + (lambda / beta) * log(s0) + delta) / lambda
  mx <- pmax(a, b); lse <- mx + log(exp(a - mx) + exp(b - mx))
  Vstar <- Vp; Vstar[both] <- (lambda * lse / beta)[both]
  only_q <- Aq & !Ap; Vstar[only_q] <- (Vq + delta)[only_q]
  pi <- numeric(length(Vp)); pi[both] <- (1 / (1 + exp(a - b)))[both]; pi[only_q] <- 1
  list(V = Vstar, pi = pi, A = Ap | Aq)
}

# ---- 3. Singles evaluation -------------------------------------------------------------------------------------------------
PO_NG <- c("mB", "mS", "mG", "oB", "oS", "oG")
PO_TIER <- c(mB = "B", mS = "S", mG = "G", oB = "B", oS = "S", oG = "G")

# Public premium factors from the private factors fv = c(B, S, G) (final, with the silver load), the public silver load L_po and L0.
po_public_factors <- function(fv, po, L_po) {
  if (isTRUE(po$price_equal)) return(fv)    # TEST/neutrality switch: the public plan at exactly the private price in every tier
  c(B = po$q * fv[["B"]], S = po$q * fv[["B"]] * (1 + L_po) / (1 + po$L0), G = po$q * fv[["B"]])
}

# Credit benchmark (per person, dollars): see the header.
po_benchmark <- function(d, fv, fpo, po) {
  S2 <- d$bench_own * fv[["S"]]
  Spo <- d$bench_own * fpo[["S"]]
  Spo[!po$rows$avail | !("S" %in% po$tiers)] <- Inf
  if (identical(po$statute, "po_benchmark")) return(pmin(Spo, S2))
  pmin(pmax(Spo, po$rows$rSmin * S2), S2)
}

# One evaluation of singles (composite) and families (the existing path until F$po is built). Same return structure as eval_both() plus $po.
eval_both_po <- function(S, F, prm, sched, phi, L_po = NULL) {
  po <- S$po; d <- S$d; n <- nrow(d)
  fv <- tier_factor(phi)
  if (is.null(L_po)) L_po <- if (!is.null(attr(phi, "L_po"))) attr(phi, "L_po") else po$L0
  fpo <- po_public_factors(fv, po, L_po)
  bench <- po_benchmark(d, fv, fpo, po)
  sp <- cm_premiums(d, prm, sched, factor = fv, bench_vec = bench)
  sV <- cm_base_utility(d, prm, sp, S$mom); sA <- cm_availability(d, prm, sp)
  Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  # public premiums: same tier structure at the public factors; the credit does not depend on the plan, only on the benchmark
  rat <- tier_ratio(d$GESTFIPS, prm)
  gross_po <- tier_gross(d$bench_own, fpo, rat)
  net_po <- pmax(gross_po - sp$ptc, 0)
  Cq <- sp$C; Cq[, c("mB", "mS", "mG")] <- net_po; Cq[, c("oB", "oS", "oG")] <- gross_po
  spq <- sp; spq$C <- Cq
  sVq <- cm_base_utility(d, prm, spq, S$mom)
  over <- Cq >= prm$budget_frac * d$income & Cq > 0
  tier_ok <- PO_TIER %in% po$tiers
  Aq <- matrix(FALSE, n, length(PO_NG), dimnames = list(NULL, PO_NG))
  credit <- sp$ptc > 0
  for (j in seq_along(PO_NG)) {
    a <- PO_NG[j]; on <- substr(a, 1, 1) == "m"
    Aq[, a] <- po$rows$avail & tier_ok[j] & !over[, a] & (if (on) d$elig_mkt else !credit)   # off-exchange public plan only where no credit is paid (same unsubsidized price)
  }
  comp <- lapply(PO_NG, function(a) po_compose(sV[, a] + Sh[, a], sVq[, a] + Sh[, a], sA[, a], Aq[, a], po$lambda, prm$beta, po$rows$s0, po$delta))
  names(comp) <- PO_NG
  V <- sV + Sh; A <- sA
  for (a in PO_NG) { V[, a] <- comp[[a]]$V; A[, a] <- comp[[a]]$A }
  sP <- nl_probs(V, A, cm_nest_of(d)[cm_alts_of(d)], cm_mu_of(d, prm), prm$beta)
  Pi <- vapply(comp, function(x) x$pi, numeric(n))                      # n x 6, P(public | column)
  # F (families) unchanged here: the existing path
  fp <- fm_premiums(F$fam, prm, sched, factor = fv)
  fA <- fm_availability(F$fam, prm, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fV <- fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift
  fP <- F$probs(fV, fA)
  sw <- d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  m <- po$m
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(F$fam, F$ca, fp)
  wpri <- sP[, PO_NG] * (1 - Pi); wpub <- sP[, PO_NG] * Pi
  # pool (raw, common basis): private enrollees plus ra x public enrollees; private claims scaled by m (insurer response)
  claims <- m * (sum(sw * wpri * sCl) + po$ra * sum(sw * wpub * sCl)) + m * sum(fw * fP * fCl)
  claims_priv <- m * (sum(sw * wpri * sCl) + sum(fw * fP * fCl))         # private enrollees only (their CSR load, below)
  prem1 <- sum(sw * wpri * sp$gross1) + po$ra * sum(sw * wpub * sp$gross1) + sum(fw * fP * fp$gross1)
  out <- list(sP = sP, fP = fP, sp = sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
              s_enr = cm_enrollment(d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
  out$po <- list(claims_priv = claims_priv, Pi = Pi, wpri = wpri, wpub = wpub, sCl = sCl, fv = fv, fpo = fpo, L_po = L_po, bench = bench, Cq = Cq, Aq = Aq, gross_po = gross_po,
                 net_po = net_po, m = m, q = po$q, r = po$r)
  out
}

# Silver components with separate loads (generalizes silver_components(), 10_premium_loop.R:211-225). Singles only for now.
silver_components_po <- function(S, F, e) {
  po <- S$po; d <- S$d; n <- nrow(d); H <- nrow(F$fam$hiu); m <- po$m
  sw <- d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n)))
  f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  w <- e$po$wpri; wq <- e$po$wpub; ra <- po$ra; fP <- e$fP
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  std_priv <- m * (sum(sw * w * s_std) + sum(fw * fP * f_std))
  std <- std_priv + m * ra * sum(sw * wq * s_std)                         # pool standard claims: private + ra x public, common basis
  silver_prem <- sum(sw * w[, sil_s] * e$sp$gross1[, sil_s]) + sum(fw * fP[, sil_f] * e$fp$gross1[, sil_f])
  Rstd <- std / e$prem1
  L <- (e$po$claims_priv - std_priv) / silver_prem                        # private CSR load from PRIVATE silver enrollment only
  # public load (raw, unscaled by m or the price ratio; the ratio q multiplies the whole public silver factor)
  qs <- sum(sw * wq[, sil_s] * e$sp$gross1[, sil_s])
  L_po <- if (qs > 0) sum(sw * wq[, sil_s] * (e$po$sCl[, sil_s] - s_std[, sil_s])) / qs else po$L0
  list(Rstd = Rstd, L = L, L_po = L_po)
}

# Premium fixed point: ONE outer root on the market index phi_std; inner damped iteration on the pair (L, L_po). Flag if not converged.
solve_premiums_silver_po <- function(S, F, prm, sched, base = NULL, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = FALSE, b0 = NULL) {
  po <- S$po
  if (is.null(b0)) b0 <- silver_components(S, F, base)
  L <- b0$L; Lq <- po$L0; flag <- FALSE; last_gap <- 0
  fac <- function(phis, L) c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis)
  g <- function(phis) {
    done <- FALSE
    for (it in seq_len(po$inner_maxit)) {
      e <- eval_both_po(S, F, prm, sched, fac(phis, L), L_po = Lq); cp <- silver_components_po(S, F, e)
      gap <- max(abs(cp$L - L), abs(cp$L_po - Lq)); done <- gap < 1e-8
      L <<- L + po$damp * (cp$L - L); Lq <<- Lq + po$damp * (cp$L_po - Lq)
      if (done) break
    }
    last_gap <<- gap
    if (!done) { flag <<- TRUE; warning(sprintf("solve_premiums_silver_po: inner CSR load loop did not converge in %d iterations at phi_std=%.5f (gap %.2e).", po$inner_maxit, phis, gap), call. = FALSE) }
    if (verbose) cat(sprintf("  po silver loop: phi_std %.5f, load %.4f, public load %.4f -> Rstd/Rstd0 %.5f\n", phis, L, Lq, cp$Rstd / b0$Rstd))
    cp$Rstd / b0$Rstd - phis
  }
  glo <- g(lower); ghi <- g(upper)
  while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
  while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  if (sign(glo) == sign(ghi)) stop("Public option silver loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol)
  flag <- FALSE; g(r$root)
  f <- fac(r$root, L)
  e <- eval_both_po(S, F, prm, sched, f, L_po = Lq)
  e$phi <- f[["S"]]; e$phi_std <- r$root; e$csr_load <- L; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- r$iter
  e$po$L_po <- Lq; e$po$converged <- !flag; e$po$inner_gap <- last_gap
  e
}
