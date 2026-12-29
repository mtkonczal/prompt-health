# =============================================================================
# 04_utility.R
# Utility of each alternative for single-person households: expected log utility over health states,
#   V_n = sum_s p(s) ln( max(Y - C_n - OOP_n(s), floor) ) + shifter_n
# C_n is the post-tax, post-credit premium. OOP_n(s) for the uninsured is paid(s) + theta * debt(s). A dollar of premium
# costs 1 / consumption, so people with higher incomes respond less to the same change. Shifters are in log points.
# =============================================================================

# Expected log consumption over discrete states.
# P: n x K probabilities (rows sum to 1); O: n x K cost in each state;
# Y, C: length n (income and premium, recycled down rows); floor: scalar.
log_eu <- function(P, O, Y, C, floor, scale = 1) {
  rowSums(P * log(pmax((Y - C - O) / scale, floor)))
}


# age-specific logit scale on the 2021 log index. Tebaldi (2025, RES 92, p. 599)
# estimates a separate premium coefficient in each of seven age bins; one scalar beta cannot reproduce his age gradient.
# prm$beta_age_knots NULL (every earlier config) keeps the scalar. Otherwise beta(age) is continuous piecewise-linear
# through (beta_age_knots, beta_age_values), flat outside the knots; beta_age_form = "step" holds it constant within
# Tebaldi's bins (sensitivity). Returns one value per age, or the scalar itself when there are no knots (so every
# earlier config computes exactly as before).
CM_TEBALDI_UPPER <- c(31, 37, 43, 49, 55, 61)   # upper ages of Tebaldi's first six bins; the seventh is 62-64
cm_beta_fpl_on <- function(prm) !is.null(prm$beta_fpl_eta) && is.finite(prm$beta_fpl_eta) && prm$beta_fpl_eta != 0
cm_beta_is_heterog <- function(prm) !is.null(prm$beta_age_knots) || cm_beta_fpl_on(prm)
cm_beta_fpl_mult <- function(fpl, prm) {
  if (!cm_beta_fpl_on(prm)) return(1)
  f <- as.numeric(fpl)
  if (any(!is.finite(f))) stop("cm_beta_fpl_mult(): non-finite fpl_proj_base encountered (", sum(!is.finite(f)), " rows).", call. = FALSE)
  (pmin(pmax(f, prm$beta_fpl_lo), prm$beta_fpl_hi) / prm$beta_fpl_ref)^prm$beta_fpl_eta
}
cm_beta_age <- function(age, prm, scalar) {
  if (is.null(prm$beta_age_knots)) return(scalar)
  k <- prm$beta_age_knots; v <- prm$beta_age_values
  stopifnot(length(k) == length(v), !is.unsorted(k), all(is.finite(v)), all(v > 0))
  if (identical(prm$beta_age_form, "step")) {
    stopifnot(length(v) == length(CM_TEBALDI_UPPER) + 1L)
    return(v[findInterval(age, CM_TEBALDI_UPPER, left.open = TRUE) + 1L])
  }
  stats::approx(k, v, xout = age, rule = 2, ties = "ordered")$y
}
cm_beta_single <- function(d, prm) {
  b <- cm_beta_age(d$A_AGE, prm, prm$beta)
  if (!cm_beta_fpl_on(prm)) return(b)
  if (!"fpl_proj_base" %in% names(d)) stop("cm_beta_single(): fpl_proj_base required when beta_fpl_eta != 0 (no silent fallback to fpl_proj).", call. = FALSE)
  b * cm_beta_fpl_mult(d$fpl_proj_base, prm)
}
# Price sensitivity belongs to the person: it uses 2026 income relative to poverty and stays there when a projection year or a policy rebuilds the
# table (docs/methods.md, projections). Call after every rebuild. to, from: singles tables, or family hiu tables, with the same rows in the same order.
cm_keep_beta <- function(to, from) {
  stopifnot(nrow(to) == nrow(from))
  for (nm in intersect(c("fpl_proj_base", "beta_hiu", "beta_sig"), names(from))) data.table::set(to, j = nm, value = data.table::copy(from[[nm]]))
  invisible(to)
}
# Signature of the heterogeneous scale settings, stamped on hiu with beta_hiu so a member-less variant can be checked against prm.
cm_beta_sig <- function(prm) {
  if (!cm_beta_is_heterog(prm)) return(NA_character_)
  base_sig <- if (is.null(prm$beta_age_knots)) sprintf("scalar=%.12g", prm$beta) else
    paste(c(sprintf("%.10g", prm$beta_age_knots), sprintf("%.12g", prm$beta_age_values), prm$beta_age_form, prm$beta_family_rule), collapse = "|")
  if (!cm_beta_fpl_on(prm)) return(base_sig)
  paste(c(base_sig, sprintf("eta=%.12g", prm$beta_fpl_eta), sprintf("ref=%.10g", prm$beta_fpl_ref),
          sprintf("lo=%.10g", prm$beta_fpl_lo), sprintf("hi=%.10g", prm$beta_fpl_hi)), collapse = "|")
}
# Human-readable scale for logs.
cm_beta_label <- function(prm) {
  base_lbl <- if (is.null(prm$beta_age_knots)) sprintf("beta %.4f", prm$beta) else
    sprintf("beta(age) %s at ages %s (%s)", paste(sprintf("%.2f", prm$beta_age_values), collapse = ","),
            paste(prm$beta_age_knots, collapse = ","), prm$beta_age_form)
  if (!cm_beta_fpl_on(prm)) return(base_lbl)
  sprintf("%s, eta=%.4f ([%.0f,%.0f]/%.1f)", base_lbl, prm$beta_fpl_eta, prm$beta_fpl_lo, prm$beta_fpl_hi, prm$beta_fpl_ref)
}
# HIU scale: mean of member beta(age) over modeled members 19+; beta(26) for HIUs with no member 19+.
# beta_family_rule = "oldest_adult" is the sensitivity. Multiplied by HIU income factor when beta_fpl_eta != 0.
fm_beta_hiu <- function(fam, prm) {
  H <- nrow(fam$hiu)
  if (!cm_beta_is_heterog(prm)) return(prm$beta)
  mem <- fam$mem
  if (is.null(mem)) {
    # Offer and policy variants carry hiu only (eo_family_variant() drops mem): use the scale build_families() stored.
    # NA (families built without heterogeneous scale) or a missing column is an error, never a silent default.
    b <- fam$hiu$beta_hiu; sig <- fam$hiu$beta_sig
    if (is.null(b) || length(b) != H || anyNA(b))
      stop("fm_beta_hiu(): a family state without members needs hiu$beta_hiu from build_families() under the same scale settings.", call. = FALSE)
    if (is.null(sig) || !all(sig == cm_beta_sig(prm)))
      stop("fm_beta_hiu(): hiu$beta_hiu was stamped under different scale settings than prm.", call. = FALSE)
    return(b)
  }
  if (is.null(prm$beta_age_knots)) {
    out <- rep(prm$beta, H)
  } else {
    stopifnot(all(mem$h >= 1L & mem$h <= H))
    adult <- mem$A_AGE >= 19
    b <- cm_beta_age(mem$A_AGE, prm, NA_real_)
    out <- rep(cm_beta_age(26, prm, NA_real_), H)
    if (identical(prm$beta_family_rule, "oldest_adult")) {
      a <- mem$A_AGE; a[!adult] <- -Inf
      top <- tapply(a, mem$h, max)
      has <- is.finite(top)
      out[as.integer(names(top))[has]] <- cm_beta_age(top[has], prm, NA_real_)
    } else {
      num <- tapply(b * adult, mem$h, sum); den <- tapply(adult, mem$h, sum)
      has <- den > 0
      out[as.integer(names(num))[has]] <- (num / den)[has]
    }
  }
  if (!cm_beta_fpl_on(prm)) return(out)
  if (!"fpl_proj_base" %in% names(fam$hiu)) stop("fm_beta_hiu(): fpl_proj_base required when beta_fpl_eta != 0 (no silent fallback to fpl_proj).", call. = FALSE)
  out * cm_beta_fpl_mult(fam$hiu$fpl_proj_base, prm)
}

log_choice_utility <- function(P, costs, Y, C, floor, scale, beta, A = NULL) {
  V <- matrix(0, length(Y), length(costs), dimnames = list(NULL, names(costs)))
  scale <- rep_len(scale, length(Y))
  beta <- rep_len(beta, length(Y))                 # scalar, or one scale per row (by age)
  for (a in names(costs)) {
    i <- if (is.null(A)) seq_along(Y) else which(A[, a])
    if (!length(i)) next
    weight <- if (is.matrix(P)) P[i, , drop = FALSE] else P
    V[i, a] <- beta[i] * log_eu(weight, costs[[a]][i, , drop = FALSE], Y[i], C[i, a], floor, scale[i])
  }
  V
}

# Policy-dependent premiums. Returns n x J matrix of net premiums plus the PTC
# and CSR level used, so scenarios can change only this piece.
# factor: nongroup premium factor from the premium loop (10_premium_loop.R);
# 1 = base-year premiums. Scales every nongroup gross premium and the benchmark.
cm_premiums <- function(d, prm, sched, factor = 1, bench_vec = NULL) {   # bench_vec: public-option module only (R/28), the per-person credit benchmark; NULL = as always
  # Projected income (fpl_proj, magi_proj): equals annual income except for
  # reporters of subsidized coverage outside 100-400% FPL (03_singles_data.R).
  # factor: one number (all tiers) or c(B, S, G).
  fv <- tier_factor(factor)
  elig_ptc <- d$ptc_base_elig & d$fpl_proj <= sched$max_fpl
  ptc <- ptc_amount(elig_ptc, d$fpl_proj, d$magi_proj, if (is.null(bench_vec)) d$bench_own * fv[["S"]] else bench_vec, d$bench_share, sched)
  rat <- tier_ratio(d$GESTFIPS, prm, d)                                 # national c(B, S, G) or state matrix (real_plans)
  g1 <- tier_mult(d$bench_own, rat)                                  # B, S, G at factor 1
  # Scale the benchmark first, then apply the tier ratio: same floating-point
  # order this way, so a zero required contribution still gives a
  # net premium of exactly 0 (the budget test in cm_availability uses C > 0).
  gross <- tier_gross(d$bench_own, fv, rat)
  net_on <- pmax(gross - ptc, 0)
  # CSR silver variant: only for PTC recipients, by income (ACA s. 1402).
  csr <- data.table::fcase(elig_ptc & ptc > 0 & d$fpl_proj <= 150, "S94",
                           elig_ptc & ptc > 0 & d$fpl_proj <= 200, "S87",
                           elig_ptc & ptc > 0 & d$fpl_proj <= 250, "S73",
                           default = "S")
  C <- cbind(UN = 0, MCD = 0, ESI = d$esi_cost_post,
             mB = net_on[, "B"], mS = net_on[, "S"], mG = net_on[, "G"],
             oB = gross[, "B"], oS = gross[, "S"], oG = gross[, "G"])
  # Gross (pre-credit) nongroup premium by alternative, at factor 1, for the pool.
  G1 <- cbind(mB = g1[, "B"], mS = g1[, "S"], mG = g1[, "G"], oB = g1[, "B"], oS = g1[, "S"], oG = g1[, "G"])
  out <- list(C = C, ptc = ptc, elig_ptc = elig_ptc, csr = csr, gross = gross, gross1 = G1)
  if (mand_on(sched)) {
    out$pen <- mand_pen_singles(d, prm, sched, g1[, "B"], ptc_amount(elig_ptc, d$fpl_proj, d$magi_proj, d$bench_own, d$bench_share, sched))
    out$pen_dep <- d$mand_dep & out$pen > 0; out$pen_rules <- prm$mandate; out$pen_share <- sched$mandate
  }
  out
}

# Policy-independent OOP moments, n x J matrices of E[OOP].
cm_oop_moments <- function(d, P, S, plans, prm) {
  mom_plan <- function(pl) {
    r <- plans[plan == pl]
    oop_moments(P, oop(S, D = r$D, c0 = 1, c1 = r$c1, M = r$M))
  }
  m <- lapply(stats::setNames(plans$plan, plans$plan), mom_plan)
  # Uninsured (00_params.R): charity-scaled bills, OOP cap, unpaid debt at theta.
  O_un <- uninsured_cost(S, d$fpl, d$income, prm, liq = d$liq, nw = d$networth)   # liq, nw NULL unless un_wealth
  O_mcd <- prm$mcd_oop_share * S
  out <- list(plan = m, un = oop_moments(P, O_un), mcd = oop_moments(P, O_mcd))
  # Premiums enter inside the log, so utility needs the cost in every health state, not just its mean.
  out$P <- P
  out$O <- c(lapply(stats::setNames(plans$plan, plans$plan), function(pl) {
    r <- plans[plan == pl]; oop(S, D = r$D, c0 = 1, c1 = r$c1, M = r$M) }), list(UN = O_un, MCD = O_mcd))
  out
}

# Cost of being uninsured in each health state (00_params.R):
#   paid = min(kappa(fpl) * s, cap); debt = c(fpl) * (s - paid); cost = paid + theta * debt.
# (Before 2026-11-25 evening, debt was billed - paid with billed = kappa * s,
# which is zero whenever the cap does not bind.)
# S: n x 16 spending; fpl, income: length n (recycled down rows).
# Session 10 switch prm$un_wealth: CBO's 2021
# wealth structure. The cap adds liquid assets (liq), theta steps up with net
# worth (nw); both length n, from cm_attach_wealth() (R/12_uninsured_wealth.R).
uninsured_cost <- function(S, fpl, income, prm, part = c("cost", "paid", "debt"), liq = NULL, nw = NULL) {
  part <- match.arg(part)
  wl <- isTRUE(prm$un_wealth)
  if (wl && (is.null(liq) || is.null(nw) || anyNA(liq) || anyNA(nw)))
    stop("un_wealth needs liquid assets and net worth for every unit (cm_attach_wealth).", call. = FALSE)
  # kappa is fitted to MEPS on base-file spending; dividing by spend_scale keeps
  # what the uninsured pay unchanged when the spending level is rescaled.
  kp <- if (wl) prm$un_w_kappa else prm$un_kappa
  kap <- pmin(1, (kp[["k0"]] + kp[["k1"]] * pmax(fpl, 0) / 100) / prm$spend_scale)
  cap <- if (wl) prm$un_w_cap[["c0"]] + prm$un_w_cap[["c1"]] * pmax(income, 0) + prm$un_w_cap[["c2"]] * pmax(liq, 0) else
    prm$un_cap[["c0"]] + prm$un_cap[["c1"]] * pmax(income, 0)
  billed <- kap * S
  paid <- pmin(billed, cap)
  debt <- pmin(1, pmax(fpl, 0) / prm$un_debt_full_fpl) * (S - paid)   # c(fpl) recycles down rows
  theta <- if (wl) prm$un_debt_theta * ifelse(nw < prm$un_w_theta_cut, prm$un_w_theta_low, 1) else prm$un_debt_theta
  switch(part, paid = paid, debt = debt, cost = paid + theta * debt)   # theta (length n) recycles down rows
}


# Out-of-pocket cost of each alternative in each health state. Marketplace silver uses the person's cost-sharing-reduction variant.
cm_log_costs <- function(d, prm, prem, mom) {
  if (is.null(mom$O)) stop("cm_log_costs: the moments carry no state costs (build them with cm_oop_moments()).", call. = FALSE)
  n <- nrow(d); P <- mom$P
  O_ms <- matrix(0, n, ncol(P))
  for (pl in unique(prem$csr)) { i <- prem$csr == pl; O_ms[i, ] <- mom$O[[pl]][i, ] }
  state_cost <- list(UN = mom$O$UN, MCD = mom$O$MCD, ESI = mom$O$ESI, mB = mom$O$B, mS = O_ms, mG = mom$O$G,
                     oB = mom$O$B, oS = mom$O$S, oG = mom$O$G)
  state_cost[cm_alts]
}

cm_base_utility <- function(d, prm, prem, mom, A = NULL) {
  V <- log_choice_utility(mom$P, cm_log_costs(d, prm, prem, mom), d$income, cm_utility_cost(prem),
                          prm$log_cons_floor, 1, cm_beta_single(d, prm), A)
  mand_dep_utility(V, d, prm, prem)
}

# The unit's budget cutoff as a share of income: prm$budget_frac, or a fixed draw between it and prm$budget_frac_hi.
cm_budget_cut <- function(prm, id) {
  if (is.null(prm$budget_frac_hi)) return(prm$budget_frac)
  prm$budget_frac + (prm$budget_frac_hi - prm$budget_frac) * ((as.numeric(id) * 0.6180339887498949) %% 1)
}

# Availability: eligibility, then the budget constraint. The uninsured
# alternative is always available, and so is the observed base-year choice
# (so the base data are consistent with the model; the count forced is reported).
cm_availability <- function(d, prm, prem) {
  A <- cbind(UN = TRUE, MCD = d$elig_mcd, ESI = d$elig_esi,
             mB = d$elig_mkt, mS = d$elig_mkt, mG = d$elig_mkt,
             oB = TRUE, oS = TRUE, oG = TRUE)
  A_el <- A                                                   # eligibility only, before the budget test (forced-over-budget count)
  if (is.finite(prm$budget_frac)) {
    over_budget <- prem$C >= cm_budget_cut(prm, d$pid) * d$income & prem$C > 0
    A <- A & !over_budget
  }
  A[, "UN"] <- TRUE
  obs_cols <- lapply(cm_alts, function(a) d$obs == cm_group[[a]] & !is.na(cm_group[[a]]))
  obs_alt <- do.call(cbind, obs_cols); colnames(obs_alt) <- cm_alts
  # For a nest (MKT, OFF) the observed choice is the nest; keep silver available.
  forced <- integer(0); forced_ob <- integer(0); forced_rows <- logical(nrow(A)); forced_ob_rows <- logical(nrow(A))
  for (g in cm_groups) {
    cols <- cm_cols_of(g)
    i <- d$obs == g & rowSums(A[, cols, drop = FALSE]) == 0
    # Scenario states (R/16_scenario.R): an eligibility the scenario REMOVED is not forced back through the observed
    # base-year choice (no_force_* columns; absent in every base-year and projection state: no effect there).
    if (g == "MCD" && !is.null(d$no_force_mcd)) i <- i & !d$no_force_mcd
    if (g == "MKT" && !is.null(d$no_force_mkt)) i <- i & !d$no_force_mkt
    forced[g] <- sum(i)
    ob <- i & rowSums(A_el[, cols, drop = FALSE]) > 0          # forced although eligible: the budget test removed it
    forced_ob[g] <- sum(ob); forced_rows <- forced_rows | i; forced_ob_rows <- forced_ob_rows | ob
    keep <- if (g %in% c("MKT", "OFF")) cols[cm_tier[cols] == "S"] else cols
    A[i, keep] <- TRUE
  }
  # off-exchange dominance, applied after the observed-choice
  # forcing so a unit observed off-exchange that gains a credit in the scenario
  # loses the off-exchange options (it buys the same plan on the exchange).
  if (isTRUE(prm$off_dominance)) A[prem$ptc > 0 & d$elig_mkt, c("oB", "oS", "oG")] <- FALSE
  attr(A, "forced") <- forced; attr(A, "forced_over_budget") <- forced_ob
  attr(A, "forced_rows") <- forced_rows; attr(A, "forced_over_budget_rows") <- forced_ob_rows
  A
}
