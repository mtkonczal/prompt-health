# =============================================================================
# 28_public_option.R: a public option as a plan people choose.
# The public plan is an ADDED plan: within each tier (B, S, G), on and off exchange, a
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
# Pricing. r = pi_rate x util x (1 - l_priv) / (1 - l_po) x (1 + wedge)   [public-to-private price ratio, same tier and area]
#   m   = 1 - rho (1 - r)                         private claims multiplier (insurer response, through provider prices)
#   q   = r / m                                   public price / FINAL private price (<= 1)
# The private index phi is solved with private claims scaled by m, so the PRE-response private price is phi / m (at the current iterate of
# the market index) and the public price is r x phi / m. Tier factors: private c(B = phi, S = phi (1 + L)/(1 + L0), G = phi);
# public c(B = q phi, S = q phi (1 + L_po)/(1 + L0), G = q phi). L (private) and L_po (public) are silver CSR loads computed from the
# respective silver enrollment, iterated jointly (damped, flagged if not converged).
#
# Risk pool (full risk adjustment). The single pool balances on ALL nongroup enrollees, private and public, with risk measured on the common
# basis: raw claims over premiums at factor 1. (A private-only pool, the old `ra` switch, was removed after review: it priced the public plan off the
# wrong pool. Partial risk adjustment enters only as the price `wedge`.)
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
# rates_<hospital>_<physician> are percents of Medicare. The reference private hospital and professional prices come from the
# Marketplace segment of Hanson et al. (2024). The blended_private sensitivity scales those ratios, with 1.5 as the neutral setting.
po_rate_presets <- list(rates_100_100 = c(hosp = 1.00, phys = 1.00), rates_125_110 = c(hosp = 1.25, phys = 1.10))
# Rate-growth path (ruling 14): public rates are Medicare-linked, so they drift against commercial rates after the start year. Annual growth, from the
# coordinator brief (CBO / MedPAC-style projections; ASSUMPTIONS, not verified here): hospitals Medicare 2.3% vs commercial 4.2%, physicians 0.3% vs 2.9%.
po_rate_growth <- list(hosp = c(public = 0.023, private = 0.042), phys = c(public = 0.003, private = 0.029))
# market: the provider_price_ratios.csv row the private prices come from ("marketplace" for the nongroup plan; the employer arm,
# prices off "small_group_esi").
po_pi_rate <- function(rates, blended_private = 1.5, years_since = 0, market = "marketplace") {
  pr <- if (is.character(rates)) po_rate_presets[[rates]] else rates
  if (is.null(pr)) stop("po: unknown rates preset ", rates, call. = FALSE)
  k <- blended_private / 1.5
  # Split the 45% hospital share using the EDGE inpatient-to-outpatient spending mix.
  w <- c(inpatient = 0.241, outpatient = 0.209, phys = 0.30, rx = 0.18, other = 0.07)
  drift <- function(g) ((1 + g[["public"]]) / (1 + g[["private"]]))^years_since     # relative drift of the public rate against the commercial rate
  hosp <- pr[["hosp"]] * drift(po_rate_growth$hosp)
  pub <- c(inpatient = hosp, outpatient = hosp, phys = pr[["phys"]] * drift(po_rate_growth$phys), rx = 0.95, other = 1.00)
  mkt <- provider_price_ratios()
  mkt <- mkt[mkt$market == market, , drop = FALSE]
  stopifnot(nrow(mkt) == 1L)
  prv <- c(inpatient = mkt$inpatient_hospital * k, outpatient = mkt$outpatient_hospital * k,
           phys = mkt$professional * k, rx = mkt$rx_assumption, other = 1.30)
  sum(w * pub / prv)
}

# off_exchange: FALSE sells the public plan only on the exchange (S. 3599). TRUE (default, the earlier design) also sells it off the exchange,
# where the model treats the same plan as a second product.
po_config <- function(rates = "rates_125_110", blended_private = 1.5, util = 1.05, l_priv = 0.17, l_po = 0.08, lambda = 0.25, delta = 0,
                      rho = 0.25, wedge = 0, startup_B = 0, statute = c("current_law", "po_benchmark"), avail = NULL, s0 = NULL,
                      q_override = NULL, pi_rate = NULL, years_since = 0, tiers = c("B", "S", "G"), damp = 0.7, inner_maxit = 60L, inner_tol = 1e-8, price_equal = FALSE, exit_bound = FALSE, off_exchange = TRUE, data_dir = "choice_model/data",
                      esi_market = "small_group_esi", q_esi_override = NULL, ...) {
  stopifnot(...length() == 0L, util > 0, l_priv >= 0, l_priv < 1, l_po >= 0, l_po < 1, lambda > 0, lambda <= 0.5, rho >= 0, rho <= 1,
            is.logical(off_exchange), length(off_exchange) == 1L, !is.na(off_exchange), damp > 0, damp <= 1, all(tiers %in% c("B", "S", "G")))
  statute <- match.arg(statute)
  if (exit_bound && !"S" %in% tiers) stop("po: exit_bound needs the silver tier.", call. = FALSE)
  pi_r <- if (is.null(pi_rate)) po_pi_rate(rates, blended_private, years_since) else pi_rate
  r <- pi_r * util * (1 - l_priv) / (1 - l_po) * (1 + wedge)
  m <- 1 - rho * (1 - r)
  # Employer arm (read only when cm_params()$po_employer_access != "none"): the public plan sold to a firm, priced off the
  # esi_market row with the same rates, service weights, utilization and loads. No private ESI price response is modeled (m = 1), so
  # q_esi = r_esi. The ratios used are recorded in esi_blend.
  pi_e <- po_pi_rate(rates, blended_private, years_since, market = esi_market)
  r_e <- pi_e * util * (1 - l_priv) / (1 - l_po) * (1 + wedge)
  eb <- provider_price_ratios(); eb <- eb[eb$market == esi_market, c("market", "inpatient_hospital", "outpatient_hospital", "professional", "rx_assumption")]
  list(rates = rates, blended_private = blended_private, pi_rate = pi_r, util = util, l_priv = l_priv, l_po = l_po, lambda = lambda, delta = delta,
       years_since = years_since, rho = rho, wedge = wedge, startup_B = startup_B, statute = statute, avail = avail, s0 = s0, q_override = q_override, tiers = tiers, exit_bound = exit_bound, off_exchange = off_exchange, damp = damp, inner_maxit = inner_maxit, inner_tol = inner_tol, price_equal = price_equal,
       r = r, m = m, q = if (is.null(q_override)) r / m else q_override, data_dir = data_dir,
       esi_market = esi_market, esi_blend = as.list(eb), pi_rate_esi = pi_e, q_esi = if (is.null(q_esi_override)) r_e else q_esi_override)
}

# ---- 1b. Employer access ------------------------
# cm_params()$po_employer_access: "none" (nongroup-only plan; every function below is bypassed), "small_group" (offers held at firms
# under 100 workers, CPS NOEMP 1-3, the narrowest firm-size cut the person file and synthetic firms carry) or "all_firms" (every
# offer). At an eligible firm the employer plan has a public variant: same plan design and OOP, the worker contribution times q_esi.
# Within each employer column the private and public variants form a composite with the plan's lambda, s0 and delta (po_compose),
# so the offer value (log CV), the drop and gain probabilities and take-up all see it. A firm buys the public plan with the composite
# share pi_E of its kept offer: keep private (1 - d)(1 - pi_E), buy public (1 - d) pi_E, drop d (po_esi_firms).
PO_FESI <- c("EF1", "EF2", "EPO1", "EPO2", "ECD1", "ECD2", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12")   # family employer columns (SMk excluded: the taker keeps private ESI)
PO_FESI_K <- c(EF1 = 1, EF2 = 2, EPO1 = 1, EPO2 = 2, ECD1 = 1, ECD2 = 2, S1 = 1, S2 = 2, S12 = 12, SPO1 = 1, SPO2 = 2, SPO12 = 12)
po_esi_access <- function(prm) if (is.null(prm$po_employer_access)) "none" else prm$po_employer_access
po_esi_on <- function(prm) !identical(po_esi_access(prm), "none")
po_esi_firm_ok <- function(noemp, prm) switch(po_esi_access(prm), all_firms = rep(TRUE, length(noemp)), small_group = noemp %in% 1:3,
                                              stop("po: unknown po_employer_access.", call. = FALSE))
# Family offer-k eligibility (fam may be an offer-drop variant without mem; members come from F).
po_esi_fam_ok <- function(F, fam, prm) {
  mem <- F$fam$mem; hu <- fam$hiu; av <- F$po$rows$avail
  real1 <- !(isFALSE(prm$fam_imputed_offer_real) & hu$offer_imputed %in% TRUE)
  list(e1 = av & hu$offer1 & real1 & po_esi_firm_ok(ifelse(cm_held_holder(hu), if (is.null(hu$held_noemp1)) NA else hu$held_noemp1, mem$NOEMP[match(hu$pid1, mem$pid)]), prm),
       e2 = av & hu$offer2 & po_esi_firm_ok(mem$NOEMP[match(hu$pid2, mem$pid)], prm))
}
# Public-variant costs and availability of the family employer columns. C: private cost matrix; A: private availability.
# hu, prm: needed only when some workers are newly offered a plan (hu$gain_wage1/2): the pay they give up isn't proportional to the premium at the Social Security cap.
po_esi_fam_cols <- function(C, A, ek, q, hu = NULL, prm = NULL) {
  q1 <- ifelse(ek$e1, q, 1); q2 <- ifelse(ek$e2, q, 1)
  CE <- C[, PO_FESI, drop = FALSE]; AE <- A[, PO_FESI, drop = FALSE]; share <- matrix(1, nrow(C), length(PO_FESI), dimnames = list(NULL, PO_FESI))
  for (a in PO_FESI) {
    k <- PO_FESI_K[[a]]
    if (k == 1) { CE[, a] <- q1 * C[, a]; AE[, a] <- A[, a] & ek$e1 }
    else if (k == 2) { CE[, a] <- q2 * C[, a]; AE[, a] <- A[, a] & ek$e2 }
    else { CE[, a] <- q1 * C[, "S1"] + q2 * C[, "S2"]; AE[, a] <- A[, a] & (ek$e1 | ek$e2); share[, a] <- (ek$e1 + ek$e2) / 2 }   # both holders self-only: each eligible one switches
  }
  gain <- if (is.null(hu$gain_wage1)) integer(0) else which(!is.na(hu$gain_wage1) | !is.na(hu$gain_wage2))
  if (length(gain)) CE[gain, ] <- fm_esi_costs(hu, prm, q1, q2)[gain, PO_FESI]
  list(C = CE, A = AE, share = share)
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
  # Exit-bound sensitivity (ruling 13): where there are two or fewer private issuers the private silver exits and the public plan is the only silver.
  # The rating area is not on the person files, so a row is in such a market with probability share_le2 of its state, by a fixed low-discrepancy sequence (deterministic).
  ex <- if (isTRUE(po$exit_bound)) av & (((seq_len(nrow(x)) * 0.6180339887498949) %% 1) < st$share_le2[i]) else rep(FALSE, nrow(x))
  rSmin <- st$ratio_Smin[i]
  if (!is.null(x$ra_issuers)) {
    local <- is.finite(x$ra_issuers)
    if (is.null(po$s0)) s0[local] <- 1 / (x$ra_issuers[local] + 1)
    if (isTRUE(po$exit_bound)) ex[local] <- av[local] & x$ra_issuers[local] <= 2
    rSmin[local] <- x$ra_ratio_s[local]
  }
  list(avail = av, s0 = s0, rSmin = rSmin, exit = ex)
}

# The plan is active when it is available somewhere at a finite price. Otherwise every function below is bypassed (the old code runs).
po_active <- function(po) !is.null(po) && is.finite(po$q) && any(po$rows_any)

# Attach the public option to the calibrated singles object (and the families object when F is given). Returns copies; the base
# calibration is untouched. With F omitted only singles carry the plan (tests / singles-only runs).
po_attach_singles <- function(S, po, L0) {
  po <- c(po, list(L0 = L0)); rw <- po_rows(S$d, po); po$rows <- rw; po$rows_any <- any(rw$avail) && length(po$tiers) > 0L
  S$po <- po; S
}
po_attach_families <- function(F, po, L0) {
  po <- c(po, list(L0 = L0)); rw <- po_rows(F$fam$hiu, po); po$rows <- rw; po$rows_any <- any(rw$avail) && length(po$tiers) > 0L
  F$po <- list(rows = rw, cfg = po); F
}

# ---- 2. Composite ---------------------------------------------------------------------------------------------------------
# Vp, Vq: utilities (dollars, shifters included); Ap, Aq: availability; s0: n vector. Returns V* and pi (public share within the column).
po_compose <- function(Vp, Vq, Ap, Aq, lambda, beta, s0, delta) {
  both <- Ap & Aq
  a <- beta * (Vp + (lambda / beta) * log(1 - s0)) / lambda
  b <- beta * (Vq + (lambda / beta) * log(s0) + delta) / lambda
  mx <- pmax(a, b); lse <- mx + log(exp(a - mx) + exp(b - mx))
  Vstar <- Vp; Vstar[both] <- (lambda * lse / beta)[both]
  only_q <- Aq & !Ap; Vstar[only_q] <- (Vq + (lambda / beta) * log(s0) + delta)[only_q]   # the limit of the composite as the private plan drops out (keeps the ln s0 term)
  pi <- numeric(length(Vp)); pi[both] <- (1 / (1 + exp(a - b)))[both]; pi[only_q] <- 1
  list(V = Vstar, pi = pi, A = Ap | Aq)
}

# ---- 3. Singles evaluation -------------------------------------------------------------------------------------------------
PO_NG <- c("mB", "mS", "mG", "oB", "oS", "oG")
PO_TIER <- c(mB = "B", mS = "S", mG = "G", oB = "B", oS = "S", oG = "G")
# Solve-local price-invariant cache (active only inside solve_premiums_silver_po() via on.exit(), never attached to base_cal).
.po_active_cache <- new.env(parent = emptyenv())
.po_active_cache$env <- NULL

# Public premium factors from the private factors fv = c(B, S, G) (final, with the silver load), the public silver load L_po and L0.
po_public_factors <- function(fv, po, L_po) {
  if (isTRUE(po$price_equal)) return(fv)    # TEST/neutrality switch: the public plan at exactly the private price in every tier
  c(B = po$q * fv[["B"]], S = po$q * fv[["B"]] * (1 + L_po) / (1 + po$L0), G = po$q * fv[["B"]])
}

# Credit benchmark as a multiple of the private second-lowest silver S2, from the public/private silver factor ratio x = fpo_S / fv_S:
# see the header. rSmin: lowest/second-lowest private silver by state; avail: rows where the public plan is offered.
po_bench_ratio <- function(x, rSmin, avail, po, exit = NULL) {
  r <- rep(1, length(rSmin))
  if ("S" %in% po$tiers) r <- if (identical(po$statute, "po_benchmark")) rep(min(x, 1), length(rSmin)) else pmin(pmax(x, rSmin), 1)
  if (!is.null(exit)) r[exit] <- x                                  # the public silver is the only silver: it is the benchmark whatever its price
  r[!avail] <- 1
  r
}
po_benchmark <- function(d, fv, fpo, po) d$bench_own * fv[["S"]] * po_bench_ratio(fpo[["S"]] / fv[["S"]], po$rows$rSmin, po$rows$avail, po, po$rows$exit)

# Per-evaluation context from the private factors (final, with the silver load) and the public silver load: public factors, benchmark.
PO_FNG <- c("mB", "mS", "mG", "oB", "oS", "oG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
PO_FTIER <- c(mB = "B", mS = "S", mG = "G", oB = "B", oS = "S", oG = "G", SM1B = "B", SM1S = "S", SM1G = "G", SM2B = "B", SM2S = "S", SM2G = "G")
po_ctx <- function(S, F, phi, L_po = NULL) {     # S or F may be NULL (the offer-state evaluators see one side only)
  po <- if (!is.null(S)) S$po else F$po$cfg; fv <- tier_factor(phi)
  if (is.null(L_po)) L_po <- if (!is.null(attr(phi, "L_po"))) attr(phi, "L_po") else po$L0
  fpo <- po_public_factors(fv, po, L_po); x <- fpo[["S"]] / fv[["S"]]
  list(po = po, fv = fv, fpo = fpo, x = x, L_po = L_po, bench = if (!is.null(S)) po_benchmark(S$d, fv, fpo, po),
       bfac = if (!is.null(F) && !is.null(F$po)) fv[["S"]] * po_bench_ratio(x, F$po$rows$rSmin, F$po$rows$avail, po, F$po$rows$exit) else NULL)
}

# One singles state (offer kept or dropped: d is S$d or V0$d0). Same role as eo_s_eval() (11_employer_offers.R:135) with the composite.
po_s_eval <- function(S, d, prm, sched, ctx, no_offer = FALSE, need_P = TRUE, need_L = FALSE, cv = FALSE, active = NULL) {
  po <- ctx$po; n <- nrow(d)
  cache <- if (!cv && isTRUE(prm$po_fast_cache)) .po_active_cache$env else NULL
  esi <- po_esi_on(prm)
  ckey <- if (!is.null(cache)) paste0("s_", if (no_offer) "drop" else "kept", "_", n, "_", if (esi) "e1" else "e0") else NULL
  centry <- if (!is.null(cache)) cache[[ckey]] else NULL
  sp <- cm_premiums(d, prm, sched, factor = ctx$fv, bench_vec = ctx$bench)
  sA <- cm_availability(d, prm, sp)
  if (no_offer) sA[, "ESI"] <- FALSE
  if (any(po$rows$exit)) sA[po$rows$exit, c("mS", "oS")] <- FALSE        # exit bound: no private silver in these markets
  Sh <- if (!is.null(centry)) centry$Sh else cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  rat <- if (!is.null(centry)) centry$rat else tier_ratio(d$GESTFIPS, prm, d)
  gross_po <- tier_gross(d$bench_own, ctx$fpo, rat)
  net_po <- pmax(gross_po - sp$ptc, 0)
  Cq <- sp$C; Cq[, c("mB", "mS", "mG")] <- net_po; Cq[, c("oB", "oS", "oG")] <- gross_po
  spq <- sp; spq$C <- Cq
  over <- if (is.finite(prm$budget_frac)) {
    Cq >= cm_budget_cut(prm, d$pid) * d$income & Cq > 0
  } else {
    matrix(FALSE, nrow(Cq), ncol(Cq), dimnames = dimnames(Cq))
  }
  tier_ok <- PO_TIER %in% po$tiers
  Aq <- matrix(FALSE, n, length(PO_NG), dimnames = list(NULL, PO_NG))
  credit <- isTRUE(prm$off_dominance) & sp$ptc > 0
  for (j in seq_along(PO_NG)) {
    a <- PO_NG[j]; on <- substr(a, 1, 1) == "m"
    Aq[, a] <- po$rows$avail & tier_ok[j] & !over[, a] & (if (on) d$elig_mkt else po$off_exchange & !credit)   # off-exchange public plan (if sold there) only where no credit is paid (same unsubsidized price)
  }
  if (esi) {
    AqE <- po$rows$avail & sA[, "ESI"] & po_esi_firm_ok(d$NOEMP, prm)
    spq$C[, "ESI"] <- po$q_esi * sp$C[, "ESI"]
    if (any(d$esi_gain %in% TRUE)) { g <- which(d$esi_gain); spq$C[g, "ESI"] <- cm_esi_cost_single(d, prm, po$q_esi)[g] }
  }
  if (cv) {
    state <- eo_log_s_state(S, d, prm, sp, Sh, sA)
    state$public <- list(C = Cq, A = Aq, lambda = po$lambda, s0 = po$rows$s0,
                         delta = matrix(po$delta, n, length(PO_NG), dimnames = list(NULL, PO_NG)))
    if (esi) state$public <- list(C = spq$C, A = cbind(Aq, ESI = AqE), lambda = po$lambda, s0 = po$rows$s0,
                                  delta = matrix(po$delta, n, length(PO_NG) + 1L, dimnames = list(NULL, c(PO_NG, "ESI"))))
    return(state)
  }
  if (!is.null(cache)) {
    static_cols <- setdiff(cm_alts, c(PO_NG, if (esi) "ESI" else character(0)))
    if (is.null(centry)) {
      A_stat <- matrix(FALSE, n, ncol(sA), dimnames = dimnames(sA))
      A_stat[, static_cols] <- TRUE
      V_stat <- cm_base_utility(d, prm, sp, S$mom, A_stat)
      centry <- list(Sh = Sh, rat = rat, V_stat = V_stat, static_cols = static_cols)
      cache[[ckey]] <- centry
    }
    A_dyn <- sA; A_dyn[, static_cols] <- FALSE
    if (!is.null(active)) A_dyn[!active, ] <- FALSE
    sV <- cm_base_utility(d, prm, sp, S$mom, A_dyn)
    sV[, static_cols] <- centry$V_stat[, static_cols]
    Aq_dyn <- matrix(FALSE, n, ncol(sA), dimnames = dimnames(sA))
    Aq_dyn[, PO_NG] <- Aq
    if (esi) Aq_dyn[, "ESI"] <- AqE
    if (!is.null(active)) Aq_dyn[!active, ] <- FALSE
    sVq <- cm_base_utility(d, prm, spq, S$mom, Aq_dyn)
  } else {
    if (!is.null(cache) && is.null(centry)) {
      cache[[ckey]] <- list(Sh = Sh, rat = rat)
    }
    sV <- cm_base_utility(d, prm, sp, S$mom)
    sVq <- cm_base_utility(d, prm, spq, S$mom)
  }
  comp <- lapply(PO_NG, function(a) po_compose(sV[, a] + Sh[, a], sVq[, a] + Sh[, a], sA[, a], Aq[, a], po$lambda, 1, po$rows$s0, po$delta))
  names(comp) <- PO_NG
  V <- sV + Sh; A <- sA
  for (a in PO_NG) { V[, a] <- comp[[a]]$V; A[, a] <- comp[[a]]$A }
  PiE <- NULL
  if (esi) {
    cE <- po_compose(sV[, "ESI"] + Sh[, "ESI"], sVq[, "ESI"] + Sh[, "ESI"], sA[, "ESI"], AqE, po$lambda, 1, po$rows$s0, po$delta)
    V[, "ESI"] <- cE$V; A[, "ESI"] <- cE$A; PiE <- cE$pi
  }
  nst <- cm_nest[cm_alts]; mu_s <- prm$mu
  list(sp = sp, Cq = Cq, gross_po = gross_po, net_po = net_po, Aq = Aq, PiE = PiE,
       P = if (need_P) nl_probs(V, A, nst, mu_s) else NULL,
       Pi = if (need_P) vapply(comp, function(x) x$pi, numeric(n)) else NULL,       # n x 6, P(public | column)
       L = if (need_L) nl_logsum(V, A, nst, mu_s) else NULL,
       Cl = if (need_P) cm_claims(S$sg, S$mom, sp) else NULL)
}

# One family state (fam is F$fam or an offer-drop variant; dropped = offers dropped). Same role as eo_f_eval() (11_employer_offers.R:147).
po_f_eval <- function(F, fam, prm, sched, ctx, dropped = character(0), need_P = TRUE, need_L = FALSE, cv = FALSE, active = NULL) {
  po <- ctx$po; hu <- fam$hiu; H <- nrow(hu); on <- !is.null(F$po)
  cache <- if (!cv && isTRUE(prm$po_fast_cache)) .po_active_cache$env else NULL
  esi <- po_esi_on(prm)
  ckey <- if (!is.null(cache)) paste0("f_", paste(sort(dropped), collapse = ""), "_", H, "_", if (esi) "e1" else "e0") else NULL
  centry <- if (!is.null(cache)) cache[[ckey]] else NULL
  fp <- fm_premiums(fam, prm, sched, factor = ctx$fv, bench_fac = ctx$bfac)
  A <- fm_availability(fam, prm, fp); A[fm_force_index(F, nrow(A))] <- TRUE
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
  if (on && any(F$po$rows$exit)) A[F$po$rows$exit, c("mS", "oS", "SM1S", "SM2S")] <- FALSE   # exit bound (after the observed-alternative forcing: the plan is gone)
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & hu$n_on == hu$n_off, c("oB", "oS", "oG")] <- FALSE
  A <- fm_pub_dominance(A, F, prm)                 # coverage-priority rule, after forcing
  if (!cv) {
    if (!is.null(cache)) {
      static_cols <- setdiff(fm_alts, c(PO_FNG, if (esi) PO_FESI else character(0)))
      if (is.null(centry)) {
        A_stat <- matrix(FALSE, H, length(fm_alts), dimnames = list(NULL, fm_alts))
        A_stat[, static_cols] <- TRUE
        V_stat <- fm_base_utility(fam, prm, fp, F$mom, A_stat)
        centry <- list(V_stat = V_stat, static_cols = static_cols)
        cache[[ckey]] <- centry
      }
      A_dyn <- A; A_dyn[, static_cols] <- FALSE
      if (!is.null(active)) A_dyn[!active, ] <- FALSE
      Vb <- fm_base_utility(fam, prm, fp, F$mom, A_dyn)
      Vb[, static_cols] <- centry$V_stat[, static_cols]
      V <- Vb + F$cal$shift
    } else {
      V <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
    }
  }
  fpq <- NULL; Pi <- NULL; Aq <- NULL
  if (on) {
    fpq <- fm_premiums(fam, prm, sched, factor = ctx$fpo, bench_fac = ctx$bfac)       # public premiums; the credit is the same (shared benchmark)
    Aq <- fm_availability(fam, prm, fpq)
    tier_ok <- PO_FTIER %in% po$tiers; credit <- isTRUE(prm$off_dominance) & fp$ptc > 0 & hu$n_on == hu$n_off   # same rule as private outside plans above: closed only if everyone could use the credit
    for (j in seq_along(PO_FNG)) { a <- PO_FNG[j]; off <- substr(a, 1, 1) == "o"
      Aq[, a] <- Aq[, a] & F$po$rows$avail & tier_ok[j] & (if (off) po$off_exchange & !credit else TRUE) }
    Aq[, setdiff(colnames(Aq), PO_FNG)] <- FALSE
    for (k in dropped) Aq[, eo_alts_offer[[k]]] <- FALSE
    ng_members <- F$tc$N$MKT + F$tc$N$OFF
    fpu <- fpq; dmat <- po$delta * ng_members
    if (esi) {                                     # employer arm: public variants of the employer columns at eligible firms
      ek <- po_esi_fam_ok(F, fam, prm); ce <- po_esi_fam_cols(fp$C, A, ek, po$q_esi, fam$hiu, prm)
      for (k in dropped) ce$A[, intersect(eo_alts_offer[[k]], PO_FESI)] <- FALSE
      fpu$C[, PO_FESI] <- ce$C; Aq[, PO_FESI] <- ce$A; dmat[, PO_FESI] <- po$delta * F$tc$N$ESI[, PO_FESI] * ce$share[, PO_FESI]   # share: 1/2 where one of two workers can get the public plan
    }
    if (cv) {
      state <- eo_log_f_state(F, fam, prm, fp, A)
      state$public <- list(C = fpu$C, A = Aq, lambda = po$lambda, s0 = F$po$rows$s0,
                           delta = dmat)
      return(state)
    }
    if (!is.null(cache)) {
      Aq_dyn <- Aq
      if (!is.null(active)) Aq_dyn[!active, ] <- FALSE
      Vq <- fm_base_utility(fam, prm, fpu, F$mom, Aq_dyn) + F$cal$shift
    } else {
      Vq <- fm_base_utility(fam, prm, fpu, F$mom) + F$cal$shift
    }
    comp <- lapply(PO_FNG, function(a) po_compose(V[, a], Vq[, a], A[, a], Aq[, a], po$lambda, 1, F$po$rows$s0, po$delta * ng_members[, a]))
    names(comp) <- PO_FNG
    for (a in PO_FNG) { V[, a] <- comp[[a]]$V; A[, a] <- comp[[a]]$A }
    Pi <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
    for (a in PO_FNG) Pi[, a] <- comp[[a]]$pi
    if (esi) {                                     # kept out of Pi: Pi is the nongroup split every pool and ledger function reads
      PiE <- Pi * 0; EshE <- PiE
      for (a in PO_FESI) { cE <- po_compose(V[, a], Vq[, a], A[, a], Aq[, a], po$lambda, 1, F$po$rows$s0, dmat[, a])
        V[, a] <- cE$V; A[, a] <- cE$A; PiE[, a] <- cE$pi; EshE[, a] <- cE$pi * ce$share[, a] }
    }
  }
  P <- if (need_P) gnl_probs(V, A, F$alpha, prm$mu_family) else NULL
  out <- list(fp = fp, fpq = fpq, Aq = Aq, P = P, Pi = Pi, fpo = ctx$fpo, bfac = ctx$bfac, L = if (need_L) gnl_logsum(V, A, F$alpha, prm$mu_family) else NULL,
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
  no_esi_arm <- !po_esi_on(prm)
  s1 <- po_s_eval(S, d, prm, sched, ctx, FALSE, active = if (no_esi_arm) (1 - ds) > 0 else NULL)
  sP <- s1$P; wpri <- s1$P[, PO_NG] * (1 - s1$Pi); wpub <- s1$P[, PO_NG] * s1$Pi
  sCp <- wpri * s1$Cl; sCq <- wpub * s1$Cl
  if (any(ds > 0)) {
    s0 <- po_s_eval(S, V0$d0, prm, sched, ctx, TRUE, active = if (no_esi_arm) ds > 0 else NULL)
    sP <- (1 - ds) * s1$P + ds * s0$P
    wpri <- (1 - ds) * wpri + ds * (s0$P[, PO_NG] * (1 - s0$Pi)); wpub <- (1 - ds) * wpub + ds * (s0$P[, PO_NG] * s0$Pi)
    sCp <- (1 - ds) * sCp + ds * (s0$P[, PO_NG] * (1 - s0$Pi) * s0$Cl); sCq <- (1 - ds) * sCq + ds * (s0$P[, PO_NG] * s0$Pi * s0$Cl)
  }
  states <- if (is.null(V0)) list(list(f = F$fam, k = character(0), w = rep(1, H))) else
    list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
         list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  fP <- 0; fwpri <- 0; fwpub <- 0; fCp <- 0; fCq <- 0; fp1 <- NULL; fpq1 <- NULL; fE <- 0; fPiE1 <- NULL
  for (st in states) {
    if (!any(st$w > 0) && !is.null(fp1)) next   # the first state, with every offer kept, is always evaluated: its prices and shares are used below
    e <- po_f_eval(F, st$f, prm, sched, ctx, st$k, active = if (no_esi_arm && any(st$w > 0)) st$w > 0 else NULL)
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
              s_enr = cm_enrollment(d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc), offer1_lost = d1)
  out$po <- list(claims_priv = claims_priv, wpri = wpri, wpub = wpub, fwpri = fwpri, fwpub = fwpub, sCp = sCp, sCq = sCq, fCp = fCp, fCq = fCq,
                 fv = ctx$fv, fpo = ctx$fpo, L_po = ctx$L_po, bench = ctx$bench, bench_ratio = ctx$x, gross_po = s1$gross_po, net_po = s1$net_po,
                 Cq = s1$Cq, fpq = fpq1, rawC = rawC, rawP = rawP, m = m, q = po$q, r = po$r, Pi = ifelse(sP[, PO_NG] > 0, wpub / pmax(sP[, PO_NG], 1e-300), 0))
  if (!is.null(s1$PiE)) {   # employer arm: public employer enrollment (singles: probability; families: probability x public share of the column's ESI persons),
                            # and the kept-offer composite shares the firm outcomes use (po_esi_firms). The offer-dropped singles state has no ESI.
    out$po$esi <- list(access = po_esi_access(prm), q_esi = po$q_esi, s_pub = (1 - ds) * s1$P[, "ESI"] * s1$PiE, f_pub = if (is.numeric(fE) && length(fE) > 1) fE else 0 * fP,
                       s_pi = s1$PiE, f_pi = fPiE1)
  }
  out
}

# Persons (weighted) in the public employer plan, from an evaluation with the employer arm on.
po_esi_persons <- function(S, F, e) {
  x <- e$po$esi; if (is.null(x)) return(0)
  sum(S$d$wgt * x$s_pub) + sum(x$f_pub[, PO_FESI, drop = FALSE] * F$tc$W$ESI[, PO_FESI, drop = FALSE])
}

# Firm outcomes for offer holders: keep the private plan, buy the public plan, drop. holders: eo_holders() rows with the drop
# probability d (eo_scenario()$holders). pi_E is the composite public share of the holder's kept offer: the ESI column for singles,
# the employer family column EFk for family offer k (defined whenever the offer is kept, whatever the family enrolls in).
# Returns millions of holders (CPS weights) and the per-holder table.
po_esi_firms <- function(e, holders, prm) {
  x <- e$po$esi; h <- data.table::copy(holders)
  if (is.null(x)) stop("po_esi_firms: the evaluation has no employer arm (po_employer_access is \"none\").", call. = FALSE)
  pi <- numeric(nrow(h))
  i <- h$src == "s"; pi[i] <- x$s_pi[h$row[i]]
  for (k in 1:2) { i <- h$src == paste0("f", k); if (any(i) && !is.null(x$f_pi)) pi[i] <- x$f_pi[h$row[i], paste0("EF", k)] }
  h[, `:=`(eligible = po_esi_firm_ok(NOEMP, prm), pi_E = pi)]
  h[, `:=`(keep = (1 - d) * (1 - pi_E), buy = (1 - d) * pi_E)]
  list(summary = h[, .(holders_m = sum(wgt) / 1e6, keep_private_m = sum(wgt * keep) / 1e6, buy_public_m = sum(wgt * buy) / 1e6, drop_m = sum(wgt * d) / 1e6,
                       buy_public_eligible_m = sum(wgt * buy * eligible) / 1e6, eligible_holders_m = sum(wgt * eligible) / 1e6)],
       holders = h[])
}
eval_both_po <- function(S, F, prm, sched, phi, L_po = NULL) po_eval_mix(S, F, prm, sched, phi, L_po)

# Silver components with separate loads (generalizes silver_components(), 10_premium_loop.R:211-225).
silver_components_po <- function(S, F, e, cache = NULL) {
  po <- S$po; d <- S$d; n <- nrow(d); H <- nrow(F$fam$hiu); m <- po$m
  sw <- d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s_std <- if (!is.null(cache) && !is.null(cache$s_std) && nrow(cache$s_std) == n) cache$s_std else cm_claims(S$sg, S$mom, list(csr = rep("S", n)))
  f_std <- if (!is.null(cache) && !is.null(cache$f_std) && nrow(cache$f_std) == H) cache$f_std else fm_claims(F$fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  w <- e$po$wpri; wq <- e$po$wpub; fw_p <- e$po$fwpri; fw_q <- e$po$fwpub
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  std_priv <- m * (sum(sw * w * s_std) + sum(fw * fw_p * f_std))
  std <- std_priv + m * (sum(sw * wq * s_std) + sum(fw * fw_q * f_std))          # pool standard claims: private + public, common basis
  silver_prem <- sum(sw * w[, sil_s] * e$sp$gross1[, sil_s]) + sum(fw * fw_p[, sil_f] * e$fp$gross1[, sil_f])
  Rstd <- std / e$prem1
  # private CSR load from PRIVATE silver enrollment only, on UNSCALED claims: claims_priv and std_priv carry the multiplier m, and phi already carries it,
  # so dividing by m keeps the CSR part of private silver at m once, not m squared (review fix C)
  L <- (e$po$claims_priv - std_priv) / (m * silver_prem)
  # public load (raw, unscaled by m or the price ratio; the ratio q multiplies the whole public silver factor)
  qs <- sum(sw * wq[, sil_s] * e$sp$gross1[, sil_s]) + sum(fw * fw_q[, sil_f] * e$fp$gross1[, sil_f])
  qx <- sum(sw * (e$po$sCq[, sil_s] - wq[, sil_s] * s_std[, sil_s])) + sum(fw * (e$po$fCq[, sil_f] - fw_q[, sil_f] * f_std[, sil_f]))
  L_po <- if (qs > 0) qx / qs else po$L0
  list(Rstd = Rstd, L = L, L_po = L_po)
}

# Premium fixed point: ONE outer root on the market index phi_std; inner iteration on the pair (L, L_po).
# prm$po_solver == "damped": plain damped Picard up to po$inner_maxit.
# prm$po_solver == "anderson": safeguarded 2-D Type-II Anderson acceleration (m = 2 differences) with damped fallback.
solve_premiums_silver_po <- function(S, F, prm, sched, base = NULL, tol = 1e-5, lower = 0.6, upper = 1.15, verbose = FALSE, b0 = NULL, eval_fun = NULL, po_warm = NULL) {
  po <- S$po
  if (is.null(eval_fun)) eval_fun <- function(S, F, prm, sched, phi) eval_both_po(S, F, prm, sched, phi)
  if (is.null(b0)) b0 <- silver_components(S, F, base)
  tol_use <- if (!is.null(prm$prem_root_tol)) prm$prem_root_tol else tol
  inner_tol <- if (!is.null(prm$prem_inner_tol)) prm$prem_inner_tol else po$inner_tol
  strict_inner <- !is.null(prm$prem_inner_tol)
  solver <- if (is.null(prm$po_solver)) "damped" else prm$po_solver
  cache <- NULL
  if (isTRUE(prm$po_fast_cache)) {
    cache <- new.env(parent = emptyenv())
    n_s <- nrow(S$d); H_f <- nrow(F$fam$hiu)
    cache$s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n_s)))
    cache$f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", H_f), csr_sm = list(rep("S", H_f), rep("S", H_f))))
    prev_cache <- .po_active_cache$env
    .po_active_cache$env <- cache
    on.exit(.po_active_cache$env <- prev_cache, add = TRUE)
  }
  use_warm <- isTRUE(prm$po_warm_start) && !is.null(po_warm) &&
    is.numeric(po_warm$L) && is.finite(po_warm$L) && is.numeric(po_warm$L_po) && is.finite(po_warm$L_po)
  L <- if (use_warm) po_warm$L else b0$L
  Lq <- if (use_warm) po_warm$L_po else po$L0
  if (use_warm && is.numeric(po_warm$phi_std) && is.finite(po_warm$phi_std)) {
    lower <- max(0.2, po_warm$phi_std - 0.03)
    upper <- min(2.0, po_warm$phi_std + 0.03)
  }
  flag <- FALSE; any_cap_hit <- FALSE; last_gap <- 0; last_it <- 0L
  fac <- function(phis, L, Lq) { f <- c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis); attr(f, "L_po") <- Lq; f }   # the public silver load travels with the factors; b0$L anchor never moves
  if (prem_joint_on(prm)) {
    x0 <- if (!is.null(po_warm$x)) po_warm$x else if (use_warm && is.numeric(po_warm$phi_std) && is.finite(po_warm$phi_std)) c(po_warm$phi_std, L, Lq) else c(1, b0$L, po$L0)
    j <- joint_solve(function(x) {
      if (!joint_domain_ok(x[1], x[2:3])) return(NULL)
      e <- eval_fun(S, F, prm, sched, fac(x[1], x[2], x[3])); cp <- silver_components_po(S, F, e, cache = cache)
      list(e = e, r = x - c(cp$Rstd / b0$Rstd, cp$L, cp$L_po))
    }, x = x0, B = po_warm$B, tol = prm$prem_joint_tol, stall_tol = prm$prem_joint_stall_tol)
    if (!is.null(j)) {
      e <- j$state$e; f <- fac(j$x[1], j$x[2], j$x[3])
      e$phi <- f[["S"]]; e$phi_std <- j$x[1]; e$csr_load <- j$x[2]; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- j$evals
      e$prem_resid <- -j$state$r[1]; e$any_cap_hit <- FALSE; e$prem_discontinuous <- j$stalled; e$prem_jump_width <- if (j$stalled) j$resid else NA_real_
      e$po$L_po <- j$x[3]; e$po$converged <- TRUE   # a solve stopped at a jump is within prem_joint_stall_tol; prem_discontinuous flags it
      e$po$inner_gap <- max(abs(j$state$r[2:3])); e$po$any_cap_hit <- FALSE
      e$po$inner_iter <- j$evals; e$joint <- j[c("x", "B", "evals", "resid")]
      return(e)
    }
    message("solve_premiums_silver_po: joint solver stalled; using the nested solver.")
  }
  g <- function(phis) {
    done <- FALSE
    if (identical(solver, "anderson")) {
      maxit <- if (strict_inner) max(as.integer(po$inner_maxit), 200L) else max(as.integer(po$inner_maxit), 120L)
      m_hist <- 2L
      X_hist <- matrix(numeric(0), 2L, 0L)
      F_hist <- matrix(numeric(0), 2L, 0L)
      prev_gap <- Inf; last_aa <- FALSE
      for (it in seq_len(maxit)) {
        e <- eval_fun(S, F, prm, sched, fac(phis, L, Lq)); cp <- silver_components_po(S, F, e, cache = cache)
        x <- c(L, Lq); r <- c(cp$L - L, cp$L_po - Lq)
        gap <- max(abs(r)); last_it <<- it
        if (gap < inner_tol) { done <- TRUE; break }
        x_damp <- x + po$damp * r
        if (last_aa && gap > 2 * prev_gap) {
          X_hist <- matrix(x, 2L, 1L); F_hist <- matrix(r, 2L, 1L)
          x_next <- x_damp; last_aa <- FALSE
        } else {
          X_hist <- cbind(X_hist, x); F_hist <- cbind(F_hist, r)
          if (ncol(X_hist) > m_hist + 1L) {
            keep <- seq.int(ncol(X_hist) - m_hist, ncol(X_hist))
            X_hist <- X_hist[, keep, drop = FALSE]; F_hist <- F_hist[, keep, drop = FALSE]
          }
          x_next <- x_damp; last_aa <- FALSE
          if (ncol(X_hist) >= 2L) {
            k <- ncol(X_hist) - 1L
            dF <- F_hist[, seq_len(k) + 1L, drop = FALSE] - F_hist[, seq_len(k), drop = FALSE]
            dX <- X_hist[, seq_len(k) + 1L, drop = FALSE] - X_hist[, seq_len(k), drop = FALSE]
            sv <- tryCatch(svd(dF), error = function(err) NULL)
            if (!is.null(sv) && length(sv$d) > 0L && sv$d[1L] > 1e-14) {
              rk <- sum(sv$d > 1e-8 * sv$d[1L])
              if (rk > 0L && (sv$d[1L] / sv$d[rk]) < 1e6) {
                idx <- seq_len(rk)
                gam <- drop(sv$v[, idx, drop = FALSE] %*% ((t(sv$u[, idx, drop = FALSE]) %*% r) / sv$d[idx]))
                x_aa <- drop((x - dX %*% gam) + po$damp * (r - dF %*% gam))
                if (all(is.finite(x_aa)) && all(x_aa >= -0.5 & x_aa <= 2.0) && max(abs(x_aa - x)) <= max(10 * gap, 0.05)) {
                  x_next <- x_aa; last_aa <- TRUE
                }
              }
            }
          }
        }
        prev_gap <- gap
        L <<- x_next[1L]; Lq <<- x_next[2L]
      }
      last_gap <<- gap
      if (!done) {
        flag <<- TRUE; any_cap_hit <<- TRUE
        msg <- sprintf("solve_premiums_silver_po: inner CSR load loop (anderson) did not converge in %d iterations at phi_std=%.5f (gap %.2e).", maxit, phis, gap)
        if (strict_inner) stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
      }
    } else {
      for (it in seq_len(po$inner_maxit)) {
        e <- eval_fun(S, F, prm, sched, fac(phis, L, Lq)); cp <- silver_components_po(S, F, e, cache = cache)
        gap <- max(abs(cp$L - L), abs(cp$L_po - Lq)); done <- gap < inner_tol
        L <<- L + po$damp * (cp$L - L); Lq <<- Lq + po$damp * (cp$L_po - Lq)
        if (done) break
      }
      last_gap <<- gap; last_it <<- it
      if (!done) {
        flag <<- TRUE; any_cap_hit <<- TRUE
        msg <- sprintf("solve_premiums_silver_po: inner CSR load loop did not converge in %d iterations at phi_std=%.5f (gap %.2e).", po$inner_maxit, phis, gap)
        if (strict_inner) stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
      }
    }
    if (verbose) cat(sprintf("  po silver loop: phi_std %.5f, load %.4f, public load %.4f -> Rstd/Rstd0 %.5f\n", phis, L, Lq, cp$Rstd / b0$Rstd))
    cp$Rstd / b0$Rstd - phis
  }
  glo <- g(lower); ghi <- g(upper)
  if (use_warm) {
    step_exp <- 0.1
    while (glo < 0 && lower > 0.2) { lower <- max(0.2, lower - step_exp); glo <- g(lower); step_exp <- 0.2 }
    step_exp <- 0.1
    while (ghi > 0 && upper < 2) { upper <- min(2.0, upper + step_exp); ghi <- g(upper); step_exp <- 0.2 }
  } else {
    while (glo < 0 && lower > 0.2) { lower <- lower - 0.2; glo <- g(lower) }
    while (ghi > 0 && upper < 2) { upper <- upper + 0.2; ghi <- g(upper) }
  }
  if (sign(glo) == sign(ghi)) stop("Public option silver loop: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lower, upper), f.lower = glo, f.upper = ghi, tol = tol_use)
  phi_pick <- r$root
  flag <- FALSE; g(phi_pick)
  f <- fac(phi_pick, L, Lq)
  e <- eval_fun(S, F, prm, sched, f)
  cp_final <- silver_components_po(S, F, e, cache = cache)
  res_root <- cp_final$Rstd / b0$Rstd - phi_pick
  inner_gap_final <- max(abs(cp_final$L - L), abs(cp_final$L_po - Lq))
  prem_disc <- FALSE; prem_jump_width <- NA_real_
  if (strict_inner) {
    if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol) {
      stop(sprintf("solve_premiums_silver_po: post-root inner_gap check failed (inner_gap=%.2e >= %.2e).", inner_gap_final, inner_tol), call. = FALSE)
    }
    if (!is.finite(res_root)) {
      stop("solve_premiums_silver_po: post-root residual is non-finite.", call. = FALSE)
    }
    if (abs(res_root) > 1e-6) {
      for (eps in c(max(4 * r$estim.prec, 1e-8), 1e-7, 1e-6)) { g_m <- g(r$root - eps); g_p <- g(r$root + eps); if (is.finite(g_m) && is.finite(g_p) && g_m * g_p <= 0) break }   # as in solve_premiums_silver()
      if (is.finite(r$estim.prec) && r$estim.prec <= max(10 * tol_use, 1e-9) &&
          is.finite(g_m) && is.finite(g_p) && (g_m * g_p <= 0) && abs(res_root) < 1e-2 && abs(g_p - g_m) < 1e-2) {
        prem_disc <- TRUE; prem_jump_width <- abs(g_p - g_m)
        cand_phi <- c(r$root - eps, r$root, r$root + eps)
        cand_g <- c(g_m, res_root, g_p)
        phi_pick <- cand_phi[which.min(abs(cand_g))]
        flag <- FALSE; g(phi_pick)
        f <- fac(phi_pick, L, Lq)
        e <- eval_fun(S, F, prm, sched, f)
        cp_final <- silver_components_po(S, F, e, cache = cache)
        res_root <- cp_final$Rstd / b0$Rstd - phi_pick
        inner_gap_final <- max(abs(cp_final$L - L), abs(cp_final$L_po - Lq))
        if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol || !is.finite(res_root) || abs(res_root) >= 1e-2) {
          stop(sprintf("solve_premiums_silver_po: post-jump check failed (prem_resid=%.2e, inner_gap=%.2e >= %.2e).", res_root, inner_gap_final, inner_tol), call. = FALSE)
        }
        warning(sprintf("solve_premiums_silver_po: bracketed discrete jump at phi_std=%.8f (prem_resid=%.2e, jump=%.2e, estim.prec=%.2e).",
                        phi_pick, res_root, prem_jump_width, r$estim.prec), call. = FALSE)
      } else {
        stop(sprintf("solve_premiums_silver_po: post-root residual check failed (prem_resid=%.2e, inner_gap=%.2e, estim.prec=%.2e).",
                     res_root, inner_gap_final, r$estim.prec), call. = FALSE)
      }
    }
  }
  e$phi <- f[["S"]]; e$phi_std <- phi_pick; e$csr_load <- L; e$csr_load_base <- b0$L; e$factors <- f; e$iterations <- r$iter
  e$prem_resid <- res_root; e$any_cap_hit <- any_cap_hit
  e$prem_discontinuous <- prem_disc; e$prem_jump_width <- prem_jump_width
  e$po$L_po <- Lq; e$po$converged <- if (identical(solver, "anderson")) (!flag && !any_cap_hit) else !flag; e$po$inner_gap <- inner_gap_final
  e$po$any_cap_hit <- any_cap_hit
  if (identical(solver, "anderson")) e$po$inner_iter <- last_it
  e
}

# ---- 4. Per-run diagnostics ------------------------------------------------------------------------------------------
# Public share by tier and FPL band (units: singles persons plus family HIU weights), public/private final price ratio by tier, both
# silver loads and the convergence flag. e: result of solve_premiums_silver_po().
po_run_table <- function(S, F, e) {
  d <- S$d; hu <- F$fam$hiu; fw <- hu$W / hu$n_mod; sw <- d$wgt
  band <- function(x) data.table::fcase(is.na(x), "NA", x < 138, "0-138", x < 200, "138-200", x <= 400, "200-400", x <= 600, "400-600", default = "600+")
  bs <- band(d$fpl); bf <- band(hu$fpl)
  tiers <- c("B", "S", "G")
  rows <- list()
  for (side in c("on", "off")) for (t in tiers) {
    sc <- paste0(if (side == "on") "m" else "o", t)
    fc <- c(sc, if (side == "on") paste0("SM", 1:2, t))
    tot_s <- sw * e$sP[, sc]; pub_s <- sw * e$po$wpub[, sc]
    tot_f <- fw * rowSums(e$fP[, fc, drop = FALSE]); pub_f <- fw * rowSums(e$po$fwpub[, fc, drop = FALSE])
    for (b in c("0-138", "138-200", "200-400", "400-600", "600+")) {
      tt <- sum(tot_s[bs == b]) + sum(tot_f[bf == b]); pp <- sum(pub_s[bs == b]) + sum(pub_f[bf == b])
      rows[[length(rows) + 1L]] <- data.table::data.table(side = side, tier = t, fpl_band = b, enrollment_units_m = tt / 1e6, public_units_m = pp / 1e6, public_share = if (tt > 0) pp / tt else NA_real_)
    }
  }
  shares <- data.table::rbindlist(rows)
  fv <- e$po$fv; fpo <- e$po$fpo
  ratio <- data.table::data.table(tier = tiers, public_over_private_final = unname(fpo[tiers] / fv[tiers]),
                                  note = c("", "includes the silver-load ratio (1 + L_po)/(1 + L_priv)", ""))
  list(shares = shares, price_ratio = ratio, loads = c(L_private = e$csr_load, L_public = e$po$L_po, L_base = e$csr_load_base),
       converged = e$po$converged, phi_S = e$phi, phi_std = e$phi_std, r = e$po$r, m = e$po$m, q = e$po$q, bench_ratio = e$po$bench_ratio)
}

# OFF-exchange change decomposed by origin and by credit eligibility, singles. ref, e: solved evaluations without and with the plan.
# Each row's change in off-exchange probability is attributed to the groups whose probability fell, proportionally to their fall.
po_off_decomp <- function(S, ref, e) {
  d <- S$d; w <- d$wgt / 1e6
  g <- function(x) cbind(UN = x$sP[, "UN"], ESI = x$sP[, "ESI"], MCD = x$sP[, "MCD"], MKT = rowSums(x$sP[, c("mB", "mS", "mG")]), OFF = rowSums(x$sP[, c("oB", "oS", "oG")]))
  dd <- g(e) - g(ref)
  credit <- ref$sp$ptc > 0
  up <- pmax(dd[, "OFF"], 0)
  src <- pmax(-dd[, c("UN", "ESI", "MCD", "MKT")], 0); ss <- rowSums(src); ss[ss == 0] <- 1
  out <- data.table::rbindlist(lapply(c(FALSE, TRUE), function(cr) {
    i <- credit == cr
    data.table::data.table(credit_eligible_in_ref = cr, d_off_m = sum(w[i] * dd[i, "OFF"]), gross_off_increase_m = sum(w[i] * up[i]),
                           from_UN = sum(w[i] * up[i] * src[i, "UN"] / ss[i]), from_ESI = sum(w[i] * up[i] * src[i, "ESI"] / ss[i]),
                           from_MCD = sum(w[i] * up[i] * src[i, "MCD"] / ss[i]), from_MKT = sum(w[i] * up[i] * src[i, "MKT"] / ss[i]))
  }))
  list(table = out, public_off_credit_recipients_m = sum(w[credit & TRUE] * rowSums(e$po$wpub[credit, c("oB", "oS", "oG")])) )
}

# ---- Ledger lines for the public plan (annual, billions; deficit-increasing positive) --------------------------------------------
# Receipts: public gross premiums (what enrollees pay plus the credit; the credit itself is in the PTC lines, so receipts are a memo line).
# Cost: the plan's cost at the ratio price, receipts / (1 + wedge): with full risk adjustment the plan is paid for pool-average risk, so cost = receipts at
#   wedge = 0. A negative wedge (price below the ratio price) is the partial-risk-adjustment case and creates a shortfall.
# Backstop: the Treasury covers any shortfall, max(cost - receipts, 0). Start-up outlay: separate and zero by default (cfg$startup_B).
# SELF-FINANCING IS AN ASSUMPTION OF THE PRICING RULE, NOT A MODEL RESULT: under full risk adjustment the backstop is zero by construction, because ratio
# pricing sets the public price at cost for pool-average risk, so cost = receipts.
# Diagnostic (not an input): relative risk of the public pool on STANDARD claims (every enrollee priced at standard silver, no CSR) per gross premium dollar,
# over the whole nongroup pool and over the private pool.
po_ledger <- function(S, F, e, startup_B = NULL) {
  po <- S$po; x <- e$po; sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  fpo <- x$fpo
  rs <- sum(sw * rowSums(x$wpub * cbind(x$gross_po, x$gross_po)))
  rf <- sum(fw * rowSums(x$fwpub[, PO_FNG, drop = FALSE] * sweep(e$fp$gross1[, PO_FNG, drop = FALSE], 2, unlist(fpo[PO_FTIER]), "*")))
  receipts <- (rs + rf) / 1e9
  H <- nrow(F$fam$hiu)
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", nrow(S$d))))
  f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  Cp <- sum(sw * x$wpri * s_std) + sum(fw * x$fwpri * f_std); Cq <- sum(sw * x$wpub * s_std) + sum(fw * x$fwpub * f_std)
  Pp <- x$rawP[["pri"]]; Pq <- x$rawP[["pub"]]
  rel_pool <- if (Pq > 0) (Cq / Pq) / ((Cp + Cq) / (Pp + Pq)) else NA_real_
  rel_priv <- if (Pq > 0) (Cq / Pq) / (Cp / Pp) else NA_real_
  cost <- receipts / (1 + po$wedge)
  list(receipts_B = receipts, cost_B = cost, backstop_B = max(cost - receipts, 0), startup_B = if (is.null(startup_B)) po$startup_B else startup_B,
       relative_risk_public = rel_pool, relative_risk_public_vs_private = rel_priv,
       public_persons_m = (sum(sw * rowSums(x$wpub)) + sum(x$fwpub * (F$tc$W$MKT + F$tc$W$OFF))) / 1e6)
}

# Own-marketplace credit outlay (billions) with the plan: private enrollees' credit is capped at the private gross premium, public enrollees' at the public gross
# premium. Same arithmetic as proj_ptc() / p2_ptc_own_mkt() (own marketplace alternatives only: no SM1/SM2, no offer-dropped states).
po_ptc_own <- function(S, F, e) {
  x <- e$po; mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  cred <- sapply(tn, function(t) pmin(e$sp$ptc, e$sp$gross[, t])); credq <- pmin(e$sp$ptc, x$gross_po)
  s <- sum(S$d$wgt * rowSums(x$wpri[, mk] * cred + x$wpub[, mk] * credq))
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod; fv <- x$fv
  f <- 0
  for (j in 1:3) f <- f + sum(fw * (x$fwpri[, mk[j]] * pmin(e$fp$ptc, e$fp$gross1_elig[, mk[j]] * fv[[tn[j]]]) +
                                    x$fwpub[, mk[j]] * pmin(e$fp$ptc, e$fp$gross1_elig[, mk[j]] * x$fpo[[tn[j]]])))
  (s + f) / 1e9
}

# ---- Per-year reporting ------------------------------------------------------------------
# Person counts by coverage group for one evaluation: singles in persons (weight x probability), HIUs in persons (alternative probability x member counts, F$tc$W).
# A state with the plan splits the nongroup groups into public and private through e$po (wpub, wpri, fwpub, fwpri); a state without it has no public rows.
po_group_persons <- function(S, F, e) {
  pub <- !is.null(e$po); P <- e$sP; mk <- c("mB", "mS", "mG"); ok <- c("oB", "oS", "oG"); tc <- F$tc; sw <- S$d$wgt
  zero <- 0 * P[, "UN"]
  wpri <- if (pub) e$po$wpri else P[, PO_NG]
  s <- list(esi = P[, "ESI"], public_on = if (pub) rowSums(e$po$wpub[, mk]) else zero, public_off = if (pub) rowSums(e$po$wpub[, ok]) else zero,
            private_nongroup = rowSums(wpri[, c(mk, ok)]), uninsured = P[, "UN"], medicaid = P[, "MCD"])
  Pp <- if (pub) e$po$fwpri else e$fP; Pq <- if (pub) e$po$fwpub else 0 * e$fP
  pers <- function(M, W) rowSums(M * W)
  f <- list(esi = pers(e$fP, tc$W$ESI), public_on = pers(Pq, tc$W$MKT), public_off = pers(Pq, tc$W$OFF),
            private_nongroup = pers(Pp, tc$W$MKT) + pers(Pp, tc$W$OFF), uninsured = pers(e$fP, tc$W$UN), medicaid = pers(e$fP, tc$W$MCD))
  list(s = lapply(s, function(z) z * sw), f = f)
}

# Leavers from one source group (esi or medicaid), by destination, allocated in proportion to the positive changes of the other groups in the same row
# Returns persons (millions): leavers, to the public plan, to private nongroup, to uninsured, to the other of esi/medicaid.
po_leakage <- function(g1, g0, from) {
  dests <- setdiff(c("public_on", "public_off", "private_nongroup", "uninsured", "esi", "medicaid"), from)
  one <- function(a1, a0) {
    leave <- pmax(a0[[from]] - a1[[from]], 0); pos <- sapply(dests, function(k) pmax(a1[[k]] - a0[[k]], 0)); tot <- rowSums(pos); tot[tot == 0] <- Inf
    dd <- sweep(pos, 1, tot, "/") * leave
    c(leavers = sum(leave), to_public = sum(dd[, c("public_on", "public_off")]), to_private = sum(dd[, "private_nongroup"]), to_uninsured = sum(dd[, "uninsured"]))
  }
  (one(g1$s, g0$s) + one(g1$f, g0$f)) / 1e6
}

# Insured change (persons, millions) by FPL band and credit status of the scenario state, against a paired state. FPL: annual MAGI FPL of the unit.
po_insured_by_fpl <- function(S, F, e1, e0) {
  g1 <- po_group_persons(S, F, e1); g0 <- po_group_persons(S, F, e0)
  fb <- function(x) as.character(cut(x, c(-Inf, 138, 250, 400, Inf), c("lt138", "138_250", "250_400", "400plus"), right = FALSE))
  rows <- c(g0$s$uninsured - g1$s$uninsured, g0$f$uninsured - g1$f$uninsured)
  band <- c(fb(S$d$fpl), fb(F$fam$hiu$fpl)); cred <- c(e1$sp$ptc > 0, e1$fp$ptc > 0)
  tab <- tapply(rows, list(band, ifelse(cred, "credit", "nocredit")), sum)
  out <- numeric(0)
  for (b in c("lt138", "138_250", "250_400", "400plus")) for (k in c("credit", "nocredit")) out[paste0(b, "_", k)] <- if (b %in% rownames(tab) && k %in% colnames(tab) && !is.na(tab[b, k])) tab[b, k] / 1e6 else 0
  out
}

# The employer exclusion line change against a paired no-option state, split into the DECLINE part (workers whose employer still offers: both states
# evaluated with the offer drops removed, at their own premium factors) and the OFFER-DROP part (the remainder). Signed as a cost change (negative = saving).
# e1, e0: the scenario and pairing evaluations; e1_nd, e0_nd: the same states with no offer drops (= e1, e0 in a no-offer arm).
# income_index: as in ledger_path_lines().
po_exclusion_split <- function(S, F, e1, e0, e1_nd, e0_nd, yr, prm, mt, income_index = 1, esi_index = NULL) {   # esi_index: see ledger_path_lines()
  if (is.null(esi_index)) esi_index <- ledger_esi_index(yr)
  growth <- prm$esi_prem_growth_2026 * esi_index / income_index
  tax <- function(e) ledger_esi_tax_state(S, F, e, prm, growth, mt, budget_split = isTRUE(prm$ledger_esi_budget_split))
  t1 <- tax(e1); t0 <- tax(e0)
  n1 <- if (identical(e1, e1_nd)) t1 else tax(e1_nd)
  n0 <- if (identical(e0, e0_nd)) t0 else tax(e0_nd)
  # Signed as deficit cost. Separate comparisons remove the pairing's own offer response.
  gain <- ledger_esi_change(n0, n1, t1, prm$esi_decline_passthrough)
  declines <- gain$voluntary["total", ]
  drops <- n0$tax_drop_B[["total"]] - t0$tax_drop_B[["total"]] - sum(gain$offers["total", ])
  income_index * c(total = drops - sum(declines), decline = -sum(declines), drops = drops, decline_employer = -declines[["employer"]])
}

# Every reporting measure of one po scenario against its pairing, for run_projection.R (persons in millions).
po_report <- function(S, F, e1, e0, e1_nd = e1, e0_nd = e0) {
  g1 <- po_group_persons(S, F, e1_nd); g0 <- po_group_persons(S, F, e0_nd)
  esi <- po_leakage(g1, g0, "esi"); mcd <- po_leakage(po_group_persons(S, F, e1), po_group_persons(S, F, e0), "medicaid")
  gp <- po_group_persons(S, F, e1)
  c(po_leave_esi_offered_m = esi[["leavers"]], po_leave_esi_to_public_m = esi[["to_public"]], po_leave_esi_to_private_m = esi[["to_private"]], po_leave_esi_to_uninsured_m = esi[["to_uninsured"]],
    po_leave_mcd_m = mcd[["leavers"]], po_leave_mcd_to_public_m = mcd[["to_public"]],
    po_public_on_m = (sum(gp$s$public_on) + sum(gp$f$public_on)) / 1e6, po_public_off_m = (sum(gp$s$public_off) + sum(gp$f$public_off)) / 1e6,
    setNames(po_insured_by_fpl(S, F, e1, e0), paste0("po_dins_", names(po_insured_by_fpl(S, F, e1, e0)), "_m")),
    po_diagnostics(S, F, e1, e0))
}

po_bench_enrollee_ratio <- function(S, F, e) {
  po <- S$po
  ratio <- function(rows) po_bench_ratio(e$po$bench_ratio, rows$rSmin, rows$avail, po, rows$exit)
  singles <- S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG"), drop = FALSE])
  families <- rowSums(e$fP * F$tc$W$MKT)
  weighted.mean(c(ratio(po$rows), ratio(F$po$rows)), c(singles, families))
}

# Per-run diagnostics of a po state against its pairing: public share of nongroup persons by tier and FPL band, public-to-private final price ratio by tier,
# effective benchmark (enrollee-weighted statute ratio times the private silver factor) and private silver factor, both in percent against the pairing.
po_diagnostics <- function(S, F, e1, e0) {
  x <- e1$po; tc <- F$tc; sw <- S$d$wgt; mk <- c("mB", "mS", "mG"); ok_ <- c("oB", "oS", "oG")
  fac <- function(e) if (is.null(e$factors)) e$phi else e$factors
  out <- numeric(0)
  for (t in c("B", "S", "G")) {
    cs <- c(mk, ok_)[c("B", "S", "G")[rep(1:3, 2)] == t]; cf <- PO_FNG[PO_FTIER == t]
    pub <- sum(sw * rowSums(x$wpub[, cs, drop = FALSE])) + sum(rowSums(x$fwpub[, cf, drop = FALSE] * (tc$W$MKT + tc$W$OFF)[, cf, drop = FALSE]))
    pri <- sum(sw * rowSums(x$wpri[, cs, drop = FALSE])) + sum(rowSums(x$fwpri[, cf, drop = FALSE] * (tc$W$MKT + tc$W$OFF)[, cf, drop = FALSE]))
    out[paste0("po_pubshare_tier_", t)] <- pub / (pub + pri); out[paste0("po_price_ratio_tier_", t)] <- x$fpo[[t]] / x$fv[[t]]
  }
  fb <- function(z) as.character(cut(z, c(-Inf, 138, 250, 400, Inf), c("lt138", "138_250", "250_400", "400plus"), right = FALSE))
  pubS <- sw * rowSums(x$wpub[, c(mk, ok_)]); priS <- sw * rowSums(x$wpri[, c(mk, ok_)])
  pubF <- rowSums(x$fwpub * (tc$W$MKT + tc$W$OFF)); priF <- rowSums(x$fwpri * (tc$W$MKT + tc$W$OFF))
  band <- c(fb(S$d$fpl), fb(F$fam$hiu$fpl)); pb <- tapply(c(pubS, pubF), band, sum); rv <- tapply(c(priS, priF), band, sum)
  for (b in c("lt138", "138_250", "250_400", "400plus")) out[paste0("po_pubshare_fpl_", b)] <- if (b %in% names(pb)) pb[[b]] / (pb[[b]] + rv[[b]]) else NA_real_
  eff1 <- tier_factor(fac(e1))[["S"]] * po_bench_enrollee_ratio(S, F, e1); eff0 <- tier_factor(fac(e0))[["S"]]
  out["po_bench_eff_pct_vs_pair"] <- 100 * (eff1 / eff0 - 1); out["po_private_silver_pct_vs_pair"] <- 100 * (tier_factor(fac(e1))[["S"]] / eff0 - 1)
  out
}

# ---- PTC decomposition of a po state against its pairing (po_decomp.R generalized to any year and pairing; reporting only) -------------------------
# Steps (cumulative, on FROZEN evaluations; a score cannot hold choices fixed): a benchmark rule (credits at the plan's benchmark ratio, private prices and choices as in
# the pairing), b private price response (private premium factors move to the po equilibrium), c plan mix (public share within each column, credit capped at the public gross premium),
# d enrollment (column totals move to the po equilibrium). Pieces telescope from the pairing's PTC to the po state's PTC in either order.
# S, F: the po state (carries S$po); er, ep: pairing and po evaluations; sched: credit schedule of both; fac_r, fac_p: premium factors of each evaluation. Returns $B (model dollars, billions).
po_decompose <- function(S, F, er, ep, sched, prm) {
  x <- ep$po; po <- S$po
  fac <- function(e) if (is.null(e$factors)) e$phi else e$factors
  fvR <- fac(er); fvP <- fac(ep)
  ratS <- po_bench_ratio(x$bench_ratio, po$rows$rSmin, po$rows$avail, po, po$rows$exit)
  ratF <- po_bench_ratio(x$bench_ratio, F$po$rows$rSmin, F$po$rows$avail, po, F$po$rows$exit)
  gross_po <- tier_gross(S$d$bench_own, x$fpo, tier_ratio(S$d$GESTFIPS, prm, S$d))
  PiF <- ep$po$fwpub / pmax(ep$fP, 1e-300); PiF[ep$fP <= 0] <- 0; PiS <- x$Pi
  mkev <- function(fl) {
    facv <- if (fl$fac) fvP else fvR; fvS <- tier_factor(facv)[["S"]]
    sp <- cm_premiums(S$d, prm, sched, factor = facv, bench_vec = S$d$bench_own * fvS * (if (fl$bench) ratS else 1))
    bf <- if (fl$bench) fvS * ratF else NULL
    fp <- fm_premiums(F$fam, prm, sched, factor = facv, bench_fac = bf)
    Ps <- if (fl$ch) ep$sP else er$sP; Pf <- if (fl$ch) ep$fP else er$fP
    list(s = list(sp = sp, P = Ps, Pi = if (fl$pi) PiS else 0 * PiS, gross_po = gross_po),
         f = list(fp = fp, P = Pf, Pi = if (fl$pi) PiF else 0 * PiF, fpo = x$fpo, bfac = bf, fac = facv))
  }
  ptc <- function(fl) { e <- mkev(fl); (sum(ptcf_s_state(S, e$s, 1)) + sum(ptcf_f_state(e$f, F$fam, e$f$fac, 1, sched))) / 1e9 }
  steps <- c(a = "bench", b = "fac", c = "pi", d = "ch")
  seqpieces <- function(ord) {
    fl <- list(bench = FALSE, fac = FALSE, pi = FALSE, ch = FALSE); prev <- ptc(fl); out <- numeric(0)
    for (k in ord) { fl[[steps[[k]]]] <- TRUE; cur <- ptc(fl); out[k] <- cur - prev; prev <- cur }
    list(pieces = out, end = prev)
  }
  f0 <- ptc(list(bench = FALSE, fac = FALSE, pi = FALSE, ch = FALSE))
  fw <- seqpieces(c("a", "b", "c", "d")); rv <- seqpieces(c("d", "c", "b", "a"))
  list(start = f0, end = fw$end, forward = fw$pieces[c("a", "b", "c", "d")], reverse = rv$pieces[c("a", "b", "c", "d")], end_reverse = rv$end)
}

# ---- Offer-evaluator registration ----------------------------------------------
# These were the inline S$po / F$po dispatches in eo_s_eval(), eo_f_eval() and eval_both_offers() before; the tests, argument
# order and stop message are the old ones, so PO results are unchanged.
# Gain universe: claimed. eo_gain_universe() copies the scenario state with $po attached and keeps its singles and HIU rows
# (it stops otherwise), so po$rows stay aligned; the evaluators read the universe's offer flags (elig_esi, offer1/2) and NOEMP, so
# gainers get the employer arm too. With offer_gain_dw = "holders", score_policy() sets gain$base to the universe with $po removed
# (p2_gain_base_noplan, 16_scenario.R), so a gainer's base offer value is measured without the plan, as the holders' is.
eo_register_composite("po",
  s_on = function(S) !is.null(S$po) && po_active(S$po),
  f_on = function(F) !is.null(F$po) && po_active(F$po$cfg),
  mix_on = function(S, F) !is.null(S$po) && po_active(S$po),
  s_eval = function(S, d, prm, sched, phi, no_offer, need_P, need_L, cv) po_s_eval(S, d, prm, sched, po_ctx(S, NULL, phi), no_offer, need_P, need_L, cv),
  f_eval = function(F, fam, prm, sched, phi, dropped, need_P, need_L, cv) {
    if (!is.null(F$k)) stop("public option: mk_family_alt (mBk) is not supported.", call. = FALSE)
    po_f_eval(F, fam, prm, sched, po_ctx(NULL, F, phi), dropped, need_P, need_L, cv)
  },
  mix = function(S, F, prm, sched, phi, V0, dv) po_eval_mix(S, F, prm, sched, phi, NULL, V0, dv),
  gain_universe = TRUE)
