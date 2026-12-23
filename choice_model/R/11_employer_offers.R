# =============================================================================
# 11_employer_offers.R
# Employer offer response. A holder's willingness to pay is the disposable
# income charge that equates the with-offer and without-offer inclusive values.
# The 2019 model divides the inclusive value difference by its dollar scale.
# The 2021 model solves the same equation over health-state consumption.
#
# The Phase 2 candidate uses wage-percentile-weighted synthetic coworkers with
# explicit enterprise sizes and MEPS-IC establishment offer rates. Archived
# configurations use the original CPS wage-cell averages. For both approaches
# the logit probability reacts to the scenario-minus-baseline change in WTP.
# The household probabilities mix the kept and dropped offer states before
# premium equilibrium. Offers held by two family members drop independently.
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
  # v0.2.5 / v0.3: restamp the HIU scale from the members under the current prm before mem is dropped, so a variant can never
  # carry a scale built under other knots or income elasticity (fm_beta_hiu() reads hiu$beta_hiu when mem is absent).
  if (cm_beta_is_heterog(prm)) f$hiu[, `:=`(beta_hiu = fm_beta_hiu(fam, prm), beta_sig = cm_beta_sig(prm))]
  f$mem <- NULL
  f
}

# Variant names fXY: X = offer-1 state, Y = offer-2 state (1 = kept, 0 = dropped): f01 = offer 1 dropped, f10 = offer 2 dropped, f00 = both.
eo_setup <- function(S, F, prm) {
  list(d0 = eo_singles_no_offer(S$d, prm),
       f01 = eo_family_variant(F$fam, prm, TRUE, FALSE),
       f10 = eo_family_variant(F$fam, prm, FALSE, TRUE),
       f00 = eo_family_variant(F$fam, prm, TRUE, TRUE))
}

# Working mask for the expensive log utility evaluation. The unchanged
# availability matrix still governs probabilities. Rows with zero mixture
# weight contribute zero regardless of the placeholder utilities.
eo_active_rows <- function(A, active, prm) {
  if (!is.null(active) && identical(prm$utility_form, "2021")) A[!active, ] <- FALSE
  A
}

# ---- Composite-evaluator registry (Step 6 Wave 0) ---------------------------------------------
# A policy module whose plan enters the offer evaluators as a composite alternative registers its evaluators here from its own
# file, so the Wave 1 modules (buy-in, mBk, public option employer arm) never edit this file's dispatch. An entry is consulted
# only when its *_on test is TRUE for the state; every state the core model builds fails every test, so the default path is
# the code below the dispatch, unchanged.
# Entry fields:
#   s_on(S), f_on(F), mix_on(S, F): is the composite active on a singles state / a family state / the mixed evaluation;
#   s_eval(S, d, prm, sched, phi, no_offer, need_P, need_L, cv): replaces eo_s_eval() (same return structure);
#   f_eval(F, fam, prm, sched, phi, dropped, need_P, need_L, cv): replaces eo_f_eval();
#   mix(S, F, prm, sched, phi, V0, dv): replaces eval_both_offers();
#   gain_universe: TRUE once the module's evaluators are valid on eo_gain_universe() states. score_policy() reads it to lift
#     the offer_two_way refusals, so a module claims two-way support explicitly rather than by omission.
# Rebuilt empty on every source of this file; each module registers itself from its own file, which is sourced later (the
# public option at the end of R/28). Registry state is therefore a function of the files sourced, so a test's fake entry or a
# stale closure from older code cannot outlive a fresh source of choice_model/R. Re-sourcing this file alone drops the later
# files' entries: source the whole directory, as every runner and test does.
# Known second dispatch point: eval_both() (10_premium_loop.R:114) and the silver-load solve (10_premium_loop.R:247) still test
# S$po inline for the public option. They are outside the offer evaluators and were left as is in Wave 0; a module that needs
# its composite in the no-offer path must handle those two lines too.
eo_composite_registry <- new.env(parent = emptyenv())
eo_register_composite <- function(name, s_on = function(S) FALSE, f_on = function(F) FALSE, mix_on = function(S, F) FALSE,
                                  s_eval = NULL, f_eval = NULL, mix = NULL, gain_universe = FALSE) {
  stopifnot(is.character(name), length(name) == 1L, nzchar(name), is.function(s_on), is.function(f_on), is.function(mix_on),
            is.null(s_eval) || is.function(s_eval), is.null(f_eval) || is.function(f_eval), is.null(mix) || is.function(mix),
            is.logical(gain_universe), length(gain_universe) == 1L, !is.na(gain_universe))
  assign(name, list(name = name, s_on = s_on, f_on = f_on, mix_on = mix_on, s_eval = s_eval, f_eval = f_eval, mix = mix,
                    gain_universe = gain_universe), envir = eo_composite_registry)
  invisible(name)
}
eo_unregister_composite <- function(name) {
  if (exists(name, envir = eo_composite_registry, inherits = FALSE)) rm(list = name, envir = eo_composite_registry)
  invisible(name)
}
eo_composite_get <- function(name) if (exists(name, envir = eo_composite_registry, inherits = FALSE)) get(name, envir = eo_composite_registry) else NULL
# The active entry for one side ("s", "f" or "mix"), or NULL. Two active composites would need a joint evaluator that no module
# defines, so that is refused rather than resolved by registration order.
eo_composite_for <- function(side, S = NULL, F = NULL) {
  hit <- NULL
  for (nm in sort(ls(eo_composite_registry))) {
    r <- get(nm, envir = eo_composite_registry)
    on <- switch(side, s = r$s_on(S), f = r$f_on(F), mix = r$mix_on(S, F), stop("eo_composite_for: side must be s, f or mix.", call. = FALSE))
    if (!isTRUE(on)) next
    if (!is.null(hit)) stop("eo_composite_for: composites \"", hit$name, "\" and \"", nm, "\" are both active; they do not stack.", call. = FALSE)
    hit <- r
  }
  hit
}

# ---- Evaluations by offer state -------------------------------------------------------------
eo_s_eval <- function(S, d, prm, sched, phi, no_offer, need_P = TRUE, need_L = TRUE, cv = FALSE, active = NULL) {
  cmp <- eo_composite_for("s", S = S)
  if (!is.null(cmp)) return(cmp$s_eval(S, d, prm, sched, phi, no_offer, need_P, need_L, cv))
  sp <- cm_premiums(d, prm, sched, factor = phi)
  A <- cm_availability(d, prm, sp)
  if (no_offer) A[, "ESI"] <- FALSE
  shift <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  nst <- cm_nest_of(d)[cm_alts_of(d)]; mu_s <- cm_mu_of(d, prm)
  if (cv) return(eo_log_s_state(S, d, prm, sp, shift, A))
  Vs <- cm_base_utility(d, prm, sp, S$mom, eo_active_rows(A, active, prm)) + shift
  list(sp = sp,
       P = if (need_P) nl_probs(Vs, A, nst, mu_s, cm_choice_beta(prm)) else NULL,   # Route S scenario step: PAR-aware (the same constants when OFF)
       L = if (need_L) nl_logsum(Vs, A, nst, mu_s, cm_choice_beta(prm)) else NULL,
       Cl = if (need_P) cm_claims(S$sg, S$mom, sp) else NULL)
}

eo_f_eval <- function(F, fam, prm, sched, phi, dropped, need_P = TRUE, need_L = TRUE, cv = FALSE, active = NULL) {
  cmp <- eo_composite_for("f", F = F)
  if (!is.null(cmp)) return(cmp$f_eval(F, fam, prm, sched, phi, dropped, need_P, need_L, cv))
  fp <- fm_premiums(fam, prm, sched, factor = phi)
  A <- fm_availability(fam, prm, fp)
  A[fm_force_index(F, nrow(A))] <- TRUE         # observed alternative reachable, as in eval_both (scenario states: only where still reachable)
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE   # ... unless it needs a dropped offer
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE   # session 14 (O4), after the observed forcing
  A <- fm_pub_dominance(A, F, prm)                 # D87 Change 2, after forcing
  if (cv) return(eo_log_f_state(F, fam, prm, fp, A))
  V <- fm_base_utility(fam, prm, fp, F$mom, if (is.null(F$k)) eo_active_rows(A, active, prm) else NULL) + F$cal$shift
  fk <- NULL                                       # mBk (stage B): composite of the two variants on the UNDROPPED state only; NULL = as always
  if (!is.null(F$k)) {
    if (length(dropped) > 0 || is.null(fam$mem)) stop("eo_f_eval: mk_family_alt is not supported with offer-drop states.", call. = FALSE)
    fk <- p5_k_compose(F, V, A, prm, sched, phi); V <- fk$V; A <- fk$A
  }
  P <- if (need_P) gnl_probs(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL
  if (!is.null(fk) && need_P) fk <- p5_k_finish(fk, F, P)
  out <- list(fp = fp, P = P,
              L = if (need_L) gnl_logsum(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL,
              Cl = if (need_P) fm_claims(fam, F$ca, fp) else NULL)
  if (!is.null(fk)) out$fk <- fk                   # a new element ONLY when mBk is on
  out
}

eo_log_s_state <- function(S, d, prm, prem, shift, A) {
  list(C = cm_utility_cost(prem), costs = cm_log_costs(d, prm, prem, S$mom), weights = S$mom$P,
       income = d$income, scale = rep(1, nrow(d)), beta = cm_beta_single(d, prm), shift = mand_dep_utility(shift, d, prm, prem),
       A = A, nest = cm_nest_of(d)[cm_alts_of(d)], mu = cm_mu_of(d, prm))
}

eo_log_f_state <- function(F, fam, prm, prem, A) {
  list(C = cm_utility_cost(prem), costs = fm_log_costs(fam, prem, F$mom), weights = 1 / ncol(F$mom$UN$O),
       income = fam$hiu$income, scale = fm_log_scale(fam$hiu), beta = fm_beta_hiu(fam, prm),
       shift = F$cal$shift, A = A, alpha = F$alpha, mu = prm$mu_family)
}

# A CV transfer changes disposable consumption holding the policy terms, prices,
# available plans, and health-state costs fixed within each offer state.
eo_log_value <- function(st, rows, charge, floor, derivative = TRUE) {
  # Step 6 G5: a registered composite whose variants differ in OOP draws or shifters (mBk, R/21) carries its own value function on the
  # state; it values non-composite rows by calling this function on the state without $value. Every core and PO state lacks $value.
  if (!is.null(st$value)) return(st$value(st, rows, charge, floor, derivative))
  A <- st$A[rows, , drop = FALSE]
  V <- st$shift[rows, , drop = FALSE]
  if (derivative) D <- matrix(0, nrow(V), ncol(V))
  P <- if (is.matrix(st$weights)) st$weights[rows, , drop = FALSE] else st$weights
  cash <- st$income[rows] - charge
  eq <- st$scale[rows]
  threshold <- floor * eq
  for (a in names(st$costs)) {
    q <- st$public
    Aq <- if (a %in% colnames(q$A)) q$A[rows, a] else rep(FALSE, length(rows))
    i <- which(A[, a] | Aq)
    if (!length(i)) next
    r <- rows[i]
    weight <- if (is.matrix(P)) P[i, , drop = FALSE] else P
    net <- cash[i] - st$costs[[a]][r, , drop = FALSE]
    c0 <- net - st$C[r, a]
    c1 <- pmax(c0, threshold[i])
    bi <- cm_bsub(st$beta, r)
    V[i, a] <- V[i, a] + bi * rowSums(weight * log(c1 / eq[i]))
    j <- match(a, colnames(V))
    if (derivative) D[i, j] <- bi * rowSums(weight * (c0 > threshold[i]) / c1)
    if (any(Aq[i])) {
      c0q <- net - q$C[r, a]
      c1q <- pmax(c0q, threshold[i])
      Vq <- st$shift[r, a] + bi * rowSums(weight * log(c1q / eq[i]))
      mix <- po_compose(V[i, a], Vq, A[i, a], Aq[i], q$lambda, 1, q$s0[r], q$delta[r, a])
      V[i, a] <- mix$V
      A[i, a] <- mix$A
      if (derivative) D[i, j] <- (1 - mix$pi) * D[i, j] + mix$pi * bi * rowSums(weight * (c0q > threshold[i]) / c1q)
    }
  }
  if (is.null(st$alpha)) {
    L <- nl_logsum(V, A, st$nest, st$mu, 1)
    if (derivative) Q <- nl_probs(V, A, st$nest, st$mu, 1)
  } else {
    L <- gnl_logsum(V, A, st$alpha, st$mu, 1)
    if (derivative) Q <- gnl_probs(V, A, st$alpha, st$mu, 1)
  }
  list(L = L, marginal = if (derivative) rowSums(Q * D) else NULL)
}

# tol: NULL (legacy: 1e-8 dollars, or a 1e-7 bracket) or the dollar accuracy wanted (prm$offer_cv_tol).
eo_log_cv <- function(with, without, rows, floor, tol = NULL) {
  tol_gap <- if (is.null(tol)) 1e-8 else tol; tol_width <- if (is.null(tol)) 1e-7 else tol
  if (!length(rows)) return(numeric())
  target <- eo_log_value(without, rows, 0, floor, derivative = FALSE)$L
  init <- eo_log_value(with, rows, 0, floor)
  Y <- with$income[rows]
  delta <- init$L - target
  result <- numeric(length(rows))
  active <- which(abs(delta) > 1e-13)
  if (!length(active)) return(result)

  # Bracket the signed root before the vectorized Newton updates. Once the
  # charge reaches cash income all available alternatives are at the floor.
  # A target below this floor has no finite root. Record the exhaustion charge.
  lower <- pmin(-0.5 * Y, -1)
  upper <- pmax(Y, 0)
  top <- eo_log_value(with, rows[active], upper[active], floor, derivative = FALSE)$L
  capped <- top > target[active] + 1e-13
  result[active[capped]] <- upper[active[capped]]
  active <- active[!capped]
  if (!length(active)) return(result)
  expand <- active[delta[active] < 0]
  for (it in seq_len(40L)) {
    if (!length(expand)) break
    bottom <- eo_log_value(with, rows[expand], lower[expand], floor, derivative = FALSE)$L
    expand <- expand[bottom < target[expand]]
    lower[expand] <- 2 * lower[expand]
  }
  if (length(expand)) stop("Log-utility employer CV could not bracket a negative root.", call. = FALSE)
  # Zero is a valid endpoint on the side indicated by the initial gap.
  lower[delta > 0] <- 0
  upper[delta < 0] <- 0
  x <- pmax(lower, pmin(upper, delta / pmax(init$marginal, 1e-15)))
  for (it in seq_len(100L)) {
    v <- eo_log_value(with, rows[active], x[active], floor)
    gap <- v$L - target[active]
    done <- abs(gap) <= pmax(1e-13, tol_gap * v$marginal) |
      upper[active] - lower[active] < tol_width
    result[active[done]] <- x[active[done]]
    active <- active[!done]; gap <- gap[!done]; marginal <- v$marginal[!done]
    if (!length(active)) return(result)
    up <- active[gap > 0]; down <- active[gap < 0]
    lower[up] <- x[up]
    upper[down] <- x[down]
    newton <- x[active] + gap / pmax(marginal, 1e-15)
    width <- upper[active] - lower[active]
    use_newton <- newton > lower[active] & newton < upper[active] & newton != x[active]
    # After the warm-start steps force interval contraction when Newton
    # repeatedly hugs a bracket endpoint near a floor kink.
    if (it > 2L) use_newton <- use_newton &
      newton > lower[active] + 0.05 * width & newton < upper[active] - 0.05 * width
    x[active] <- ifelse(use_newton, newton, lower[active] + 0.5 * width)
  }
  stop("Log-utility employer CV did not converge for ", length(active), " workers.", call. = FALSE)
}

# WTP (annual dollars) of each holder for their own offer.
eo_wtp <- function(S, F, V0, prm, sched, phi, targets = NULL) {
  log_form <- identical(prm$utility_form, "2021")
  # A registered family composite owns its CV evaluation (Wave 0 hook); the inline mBk path below has none.
  if (log_form && !is.null(F$k) && is.null(eo_composite_for("f", F = F))) stop("Log-utility employer CV does not support the MediKids composite.", call. = FALSE)
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE, need_P = FALSE, cv = log_form)
  s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE, need_P = FALSE, cv = log_form)
  f11 <- eo_f_eval(F, F$fam, prm, sched, phi, character(0), need_P = FALSE, cv = log_form)
  f01 <- eo_f_eval(F, V0$f01, prm, sched, phi, "1", need_P = FALSE, cv = log_form)
  f10 <- eo_f_eval(F, V0$f10, prm, sched, phi, "2", need_P = FALSE, cv = log_form)
  if (!log_form) {
    return(list(s = (s1$L - s0$L) / prm$beta, f1 = (f11$L - f01$L) / prm$beta, f2 = (f11$L - f10$L) / prm$beta))
  }
  solve_cv <- function(with, without, offer, source) {
    ans <- numeric(length(offer))
    i <- if (is.null(targets)) which(offer) else targets$row[targets$src == source]
    ans[i] <- eo_log_cv(with, without, i, prm$log_cons_floor, tol = prm$offer_cv_tol)
    ans
  }
  list(s = solve_cv(s1, s0, S$d$elig_esi, "s"),
       f1 = solve_cv(f11, f01, F$fam$hiu$offer1, "f1"),
       f2 = solve_cv(f11, f10, F$fam$hiu$offer2, "f2"))
}

# ---- Holders, cells, base offer rates -----------------------------------------------------------
eo_size <- function(noemp) data.table::fcase(noemp %in% 1:3, "lt100", noemp %in% 4:5, "100_999", noemp == 6, "1000p", default = "unknown")
eo_raw_noemp_size <- function(noemp) data.table::fcase(noemp %in% 1:2, "lt25", noemp == 3L, "s25_99", noemp %in% 4:5, "s100_999", noemp == 6L, "s1000p", default = NA_character_)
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
  real1 <- hu$offer1 & !(isFALSE(prm$fam_imputed_offer_real) & hu$offer_imputed %in% TRUE)
  f1 <- data.table::data.table(src = "f1", row = which(real1), pid = hu$pid1[real1])
  f2 <- hu[offer2 == TRUE, .(src = "f2", row = which(hu$offer2), pid = pid2)]
  ff <- rbind(f1, f2)
  ff <- cbind(ff, mem[mrow(ff$pid), .(wgt, NOEMP, A_MJIND, WSAL_VAL, GESTFIPS)])
  h <- rbind(sh[, holder := NULL], ff)
  if ("PEIO1COW" %in% names(p)) h[, PEIO1COW := p$PEIO1COW[match(pid, p$pid)]]
  if ("PEMLR" %in% names(p)) h[, PEMLR := p$PEMLR[match(pid, p$pid)]]
  h[, raw_noemp_size := eo_raw_noemp_size(NOEMP)]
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

# Coworker aggregation matrix under prm$offer_wtp_weight_mode ("hisim2" = stored wage-percentile weighted M, default;
# "equal" = undo wtp_weight column scaling and row-normalize to recover equal-weighted coworker frequencies).
eo_firm_matrix <- function(firms, prm = NULL) {
  mode <- if (is.null(prm) || is.null(prm$offer_wtp_weight_mode)) "hisim2" else prm$offer_wtp_weight_mode
  if (identical(mode, "hisim2")) return(firms$M)
  if (!identical(mode, "equal")) stop("offer_wtp_weight_mode must be \"hisim2\" or \"equal\".", call. = FALSE)
  Me <- firms$M %*% Matrix::Diagonal(x = 1 / firms$workers$wtp_weight)
  rs <- Matrix::rowSums(Me)
  methods::as(Matrix::Diagonal(x = 1 / rs) %*% Me, "CsparseMatrix")
}

# Public-sector worker mask: matched firms$workers$private == FALSE (LJCW %in% 2:4),
# with fallback PEIO1COW %in% 1:3 (Federal/State/Local government) for unmatched workers.
eo_public_mask <- function(pids, firms, peio1cow = NULL) {
  out <- rep(FALSE, length(pids))
  if (!is.null(firms) && !is.null(firms$workers$private)) {
    j <- match(pids, firms$workers$pid)
    m <- !is.na(j)
    out[m] <- !(firms$workers$private[j[m]] %in% TRUE)
    if (!is.null(peio1cow)) out[!m] <- peio1cow[!m] %in% 1:3
    return(out)
  }
  if (!is.null(peio1cow)) out <- peio1cow %in% 1:3
  out
}

# v0.3.5 E1: Unmatched non-worker mask (PEIO1COW == 0 & PEMLR %in% 5:7, i.e. retired/disabled/other NILF).
# Strictly restricted to unmatched rows (!pid %in% firms$workers$pid); never touches matched synthetic-firm workers.
eo_nonworker_mask <- function(pids, firms, peio1cow, pemlr) {
  unmatched <- if (!is.null(firms) && !is.null(firms$workers$pid)) is.na(match(pids, firms$workers$pid)) else rep(TRUE, length(pids))
  unmatched & (peio1cow %in% 0L) & (pemlr %in% 5:7)
}

# v0.3.5 sensitivity: Unmatched self-employed mask (PEIO1COW 6 = incorporated, 7 = unincorporated).
# Strictly restricted to unmatched rows (!pid %in% firms$workers$pid).
eo_selfemp_mask <- function(pids, firms, peio1cow, mode = NULL) {
  if (is.null(mode)) return(rep(FALSE, length(pids)))
  unmatched <- if (!is.null(firms) && !is.null(firms$workers$pid)) is.na(match(pids, firms$workers$pid)) else rep(TRUE, length(pids))
  cows <- switch(mode, all = 6:7, inc = 6L, uninc = 7L, stop("offer_selfemp_freeze must be NULL, \"all\", \"inc\", or \"uninc\".", call. = FALSE))
  unmatched & (peio1cow %in% cows)
}

# Combined freeze mask across public, E1 nonworker, and self-employed switches.
eo_freeze_mask <- function(dt, firms, prm) {
  out <- rep(FALSE, nrow(dt))
  if (isTRUE(prm$offer_public_freeze) && !is.null(firms)) {
    if (!"PEIO1COW" %in% names(dt)) stop("eo_offer_response: PEIO1COW column required when offer_public_freeze = TRUE.", call. = FALSE)
    out <- out | eo_public_mask(dt$pid, firms, peio1cow = dt[["PEIO1COW"]])
  }
  if (isTRUE(prm$offer_nonworker_freeze)) {
    if (!all(c("PEIO1COW", "PEMLR") %in% names(dt))) stop("eo_offer_response: PEIO1COW and PEMLR columns required when offer_nonworker_freeze = TRUE.", call. = FALSE)
    out <- out | eo_nonworker_mask(dt$pid, firms, dt[["PEIO1COW"]], dt[["PEMLR"]])
  }
  if (!is.null(prm$offer_selfemp_freeze)) {
    if (!"PEIO1COW" %in% names(dt)) stop("eo_offer_response: PEIO1COW column required when offer_selfemp_freeze is set.", call. = FALSE)
    out <- out | eo_selfemp_mask(dt$pid, firms, dt[["PEIO1COW"]], prm$offer_selfemp_freeze)
  }
  out
}

eo_worker_r <- function(r_prm, size) {
  n <- length(size)
  if (is.null(r_prm)) return(numeric(n))
  if (length(r_prm) == 1L) return(rep(unname(as.numeric(r_prm)), n))
  out <- unname(r_prm[size])
  if (anyNA(out)) stop("eo_worker_r: NA persistence rate for unknown firm_size.", call. = FALSE)
  out
}

eo_row_key <- function(dt) {
  k <- paste(dt$src, dt$pid, sep = "|")
  if (anyDuplicated(k)) stop("eo_row_key: duplicate (src, pid) key detected.", call. = FALSE)
  k
}

eo_lookup_keyed <- function(vec, keys, label) {
  if (is.null(names(vec)) || length(vec) != length(keys) || !setequal(names(vec), keys))
    stop("eo_offer_response: ", label, " does not have identical keyed support to table rows.", call. = FALSE)
  out <- unname(vec[keys])
  if (anyNA(out)) stop("eo_offer_response: NA encountered in ", label, ".", call. = FALSE)
  out
}

# v0.3.5 E2: Donor imputation for unmatched private workers (PEIO1COW %in% 4:5) with known raw_noemp_size.
# Donors are matched private workers in the same table (holders or gainers separately) with known raw_noemp_size.
# Hierarchy: (raw_noemp_size, sgrp, wage) -> (raw_noemp_size, sgrp) -> (raw_noemp_size), min_n = prm$offer_min_cell_n.
# Unknown raw_noemp_size (NA) is excluded BEFORE fallback; recipients are never inserted into firms$M.
eo_impute_unmatched_priv <- function(dt, firms, prm, impute_p0 = FALSE) {
  mode <- if (is.null(prm$offer_unmatched_priv_impute)) "none" else prm$offer_unmatched_priv_impute
  if (identical(mode, "none") || is.null(firms)) return(dt)
  need <- c("pid", "PEIO1COW", "raw_noemp_size", "sgrp", "wage", "wgt", "dWbar", "P0")
  miss <- setdiff(need, names(dt))
  if (length(miss)) stop("eo_impute_unmatched_priv: missing required column(s): ", paste(miss, collapse = ", "), call. = FALSE)
  j <- match(dt$pid, firms$workers$pid)
  donors <- !is.na(j) & (firms$workers$private[j] %in% TRUE) & !is.na(dt$raw_noemp_size)
  recips <- is.na(j) & (dt$PEIO1COW %in% 4:5) & !is.na(dt$raw_noemp_size)
  if (!any(donors) || !any(recips)) return(dt)
  min_n <- if (is.null(prm$offer_min_cell_n)) 30L else prm$offer_min_cell_n
  levels <- list(c("raw_noemp_size", "sgrp", "wage"), c("raw_noemp_size", "sgrp"), c("raw_noemp_size"))
  done <- rep(FALSE, nrow(dt))
  for (lv in levels) {
    rem <- which(recips & !done)
    if (!length(rem)) break
    dn <- dt[donors, .(n_d = .N, dw_m = sum(wgt * dWbar) / sum(wgt), p0_m = sum(wgt * P0) / sum(wgt)), by = lv]
    dn <- dn[n_d >= min_n]
    if (!nrow(dn)) next
    m <- dn[dt[rem, lv, with = FALSE], on = lv]
    hit <- which(!is.na(m$n_d))
    if (!length(hit)) next
    idx <- rem[hit]
    data.table::set(dt, i = idx, j = "dWbar", value = m$dw_m[hit])
    if (isTRUE(impute_p0)) data.table::set(dt, i = idx, j = "P0", value = m$p0_m[hit])
    done[idx] <- TRUE
  }
  dt
}

# The matrix is indexed by the staged CPS worker ids. Held-constant people can
# serve as trait donors, but only workers with a computed WTP enter this average.
eo_firm_changes <- function(firms, pid, dw, prm = NULL) {
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Synthetic firms require the Matrix package.", call. = FALSE)
  worker <- firms$workers
  idx <- match(pid, worker$pid)
  use <- which(!is.na(idx))
  signal <- matrix(0, nrow(worker), 2L)
  signal[idx[use], 1L] <- dw[use]
  signal[idx[use], 2L] <- 1
  M <- eo_firm_matrix(firms, prm)
  mix <- as.matrix(M %*% signal)
  n <- c(8, 24, 48, 72)[worker$size_id]
  mix <- mix * n + signal
  out <- dw
  out[use] <- mix[idx[use], 1L] / mix[idx[use], 2L]
  out
}

eo_kappa <- function(prm, mode) {
  if (is.null(prm$synthetic_firms_file)) {
    return(if (mode == "temp") prm$offer_kappa_temp else prm$offer_kappa)
  }
  prm$offer_kappa_size * (if (mode == "temp") prm$offer_temp_mult else 1)
}

eo_worker_kappa <- function(kappa, size) {
  if (length(kappa) == 1L) return(kappa)
  unname(kappa[size])
}

eo_firm_rates <- function(h, firms) {
  if (!"raw_noemp_size" %in% names(h) && "NOEMP" %in% names(h)) h[, raw_noemp_size := eo_raw_noemp_size(NOEMP)]
  j <- match(h$pid, firms$workers$pid)
  h[, firm_size := data.table::fcase(NOEMP %in% 1:2, "lt25", NOEMP == 3L, "s25_99",
                         NOEMP %in% 4:5, "s100_999", NOEMP == 6L, "s1000p",
                         default = "lt25")]
  i <- which(!is.na(j))
  h[i, `:=`(firm_size = firms$workers$size[j[i]], P0 = firms$workers$P0[j[i]])]
  h
}

# ---- Shared offer-response helper (Opus B4: single implementation for 11_employer_offers.R & 26_medicare_buyin.R) ----
# Computes holder drop probabilities (d) and optional gainer probabilities (g) from (dW, dWn), applying:
#   - coworker pooling via firms$M (or legacy CPS cell means when firms is NULL),
#   - E2 unmatched private donor imputation (when offer_unmatched_priv_impute != "none"),
#   - optional fixed P0_override across persistence years,
#   - E4 Markov persistence recursion P_eff = P_prev + (1 - r) * (P* - P_prev) with cumulative d, g relative to P0,
#   - public, E1 nonworker, and self-employed freezes (P1 = P0, P_eff = P0, d = 0, g = 0).
# Returns list(holders, gainers, P_state, P0_state) with bit-identical results to v0.3 when all v0.3.5 switches are OFF.
eo_offer_response <- function(h, nh = NULL, dW_in, dWn_in = NULL, firms = NULL, prm, kappa, P_prev = NULL, P0_override = NULL) {
  hd <- data.table::copy(h)
  nhp <- if (is.null(nh)) NULL else data.table::copy(nh)
  if (!"raw_noemp_size" %in% names(hd) && "NOEMP" %in% names(hd)) hd[, raw_noemp_size := eo_raw_noemp_size(NOEMP)]
  if (!is.null(nhp) && !"raw_noemp_size" %in% names(nhp) && "NOEMP" %in% names(nhp)) nhp[, raw_noemp_size := eo_raw_noemp_size(NOEMP)]
  imp_mode <- if (is.null(prm$offer_unmatched_priv_impute)) "none" else prm$offer_unmatched_priv_impute
  r_prm <- prm$offer_persistence_r
  use_persist <- !is.null(r_prm) || !is.null(P_prev)
  if (is.null(firms) && use_persist) {
    stop("eo_offer_response: offer_persistence_r / P_prev requires synthetic_firms_file (not supported in legacy no-firms mode).", call. = FALSE)
  }

  if (!is.null(firms)) {
    if (!"firm_size" %in% names(hd)) hd <- eo_firm_rates(hd, firms)
    if (is.null(nhp)) {
      firm_dw <- eo_firm_changes(firms, hd$pid, dW_in, prm = prm)
      hd[, `:=`(dW = dW_in, dWbar = firm_dw)]
      if (!identical(imp_mode, "none")) {
        hd <- eo_impute_unmatched_priv(hd, firms, prm, impute_p0 = identical(imp_mode, "dw_and_p0") && is.null(P0_override))
      }
    } else {
      firm_dw <- eo_firm_changes(firms, c(hd$pid, nhp$pid), c(dW_in, dWn_in), prm = prm)
      hd[, `:=`(dW = dW_in, dWbar = utils::head(firm_dw, nrow(hd)))]
      if (!"P0" %in% names(nhp) || !"firm_size" %in% names(nhp)) {
        nhp[, P0 := hd$P0[match(cell, hd$cell)]]
        nhp[is.na(P0), P0 := stats::weighted.mean(hd$P0, hd$wgt)]
        nhp <- eo_firm_rates(nhp, firms)
      }
      nhp[, `:=`(dW = dWn_in, dWbar = utils::tail(firm_dw, nrow(nhp)))]
      if (!identical(imp_mode, "none")) {
        imp_p0 <- identical(imp_mode, "dw_and_p0") && is.null(P0_override)
        hd <- eo_impute_unmatched_priv(hd, firms, prm, impute_p0 = imp_p0)
        nhp <- eo_impute_unmatched_priv(nhp, firms, prm, impute_p0 = imp_p0)
      }
    }
  } else {
    hd[, dW := dW_in]
    cw <- hd[, .(dWbar = sum(wtp_w * dW) / sum(wtp_w)), by = cell]
    hd[cw, on = "cell", dWbar := i.dWbar]
    if (!is.null(nhp)) {
      dWg <- NULL
      if (!is.null(dWn_in)) {
        hs <- hd[, .(sh = sum(wtp_w * dW), wh = sum(wtp_w)), by = cell]
        nhx <- data.table::copy(nhp); nhx[, dWn := dWn_in]
        ns <- nhx[, .(sn = sum(wtp_w * dWn), wn = sum(wtp_w)), by = cell]
        m <- merge(hs, ns, by = "cell", all = TRUE)
        for (j in c("sh", "wh", "sn", "wn")) m[is.na(get(j)), (j) := 0]
        dWg <- if (prm$offer_gain_dw == "own_nonholders") m[, .(cell, d = ifelse(wn > 0, sn / wn, NA_real_))] else m[, .(cell, d = (sh + sn) / (wh + wn))]
      }
      cw_nh <- hd[, .(P0 = P0[1], dWbar = dWbar[1]), by = cell]
      if (!is.null(dWg)) cw_nh[, dWbar := dWg$d[match(cell, dWg$cell)]]
      nhp[, `:=`(P0 = cw_nh$P0[match(cell, cw_nh$cell)], dWbar = cw_nh$dWbar[match(cell, cw_nh$cell)])]
    }
  }

  has_nh <- !is.null(nhp) && nrow(nhp) > 0L
  if (!is.null(P0_override)) {
    if (!is.list(P0_override) || is.null(P0_override$h)) stop("eo_offer_response: P0_override must supply $h.", call. = FALSE)
    if (has_nh && is.null(P0_override$nh)) stop("eo_offer_response: P0_override must supply $nh when gainers are present.", call. = FALSE)
  }
  if (!is.null(P_prev)) {
    if (!is.list(P_prev) || is.null(P_prev$h)) stop("eo_offer_response: P_prev must supply $h.", call. = FALSE)
    if (has_nh && is.null(P_prev$nh)) stop("eo_offer_response: P_prev must supply $nh when gainers are present.", call. = FALSE)
  }

  key_h <- eo_row_key(hd)
  if (!is.null(P0_override)) hd[, P0 := eo_lookup_keyed(P0_override$h, key_h, "P0_override$h")]
  kh <- if (is.null(firms)) kappa else eo_worker_kappa(kappa, hd$firm_size)
  if (use_persist) {
    # Exact zero-shock guard under E4: avoid 1.11e-16 plogis(qlogis(P0)) round-trip drift when dWbar == 0
    # while still allowing decay from P_prev != P0 toward P* = P0 after policy expiry.
    hd[, P1 := ifelse(dWbar == 0, P0, stats::plogis(stats::qlogis(P0) + kh * dWbar))]
    p_prev_h <- if (!is.null(P_prev)) eo_lookup_keyed(P_prev$h, key_h, "P_prev$h") else hd$P0
    rh <- eo_worker_r(r_prm, hd$firm_size)
    hd[, `:=`(P_prev = p_prev_h, P_eff = p_prev_h + (1 - rh) * (P1 - p_prev_h))]
  } else {
    hd[, P1 := stats::plogis(stats::qlogis(P0) + kh * dWbar)]
    hd[, P_eff := P1]
  }
  hd[, d := pmax(0, 1 - P_eff / P0)]
  fz_h <- eo_freeze_mask(hd, firms, prm)
  if (any(fz_h)) hd[fz_h, `:=`(P1 = P0, P_eff = P0, d = 0)]
  if (use_persist && !all(is.finite(hd$P_eff) & hd$P_eff > 0 & hd$P_eff < 1)) {
    stop("eo_offer_response: non-finite or boundary P_eff encountered in holders.", call. = FALSE)
  }

  key_nh <- NULL
  if (!is.null(nhp)) {
    key_nh <- eo_row_key(nhp)
    if (!is.null(P0_override) && has_nh) nhp[, P0 := eo_lookup_keyed(P0_override$nh, key_nh, "P0_override$nh")]
    knh <- if (is.null(firms)) kappa else eo_worker_kappa(kappa, nhp$firm_size)
    if (use_persist) {
      nhp[, P1 := ifelse(dWbar == 0, P0, stats::plogis(stats::qlogis(P0) + knh * dWbar))]
      p_prev_nh <- if (!is.null(P_prev) && has_nh) eo_lookup_keyed(P_prev$nh, key_nh, "P_prev$nh") else nhp$P0
      rnh <- eo_worker_r(r_prm, nhp$firm_size)
      nhp[, `:=`(P_prev = p_prev_nh, P_eff = p_prev_nh + (1 - rnh) * (P1 - p_prev_nh))]
    } else {
      nhp[, P1 := stats::plogis(stats::qlogis(P0) + knh * dWbar)]
      nhp[, P_eff := P1]
    }
    nhp[, g := pmin(1, prm$offer_gain_scale * pmax(0, (P_eff - P0) / (1 - P0)))]
    if (is.null(firms)) nhp[is.na(g), g := 0]
    fz_nh <- eo_freeze_mask(nhp, firms, prm)
    if (any(fz_nh)) nhp[fz_nh, `:=`(P1 = P0, P_eff = P0, g = 0)]
    if (use_persist && has_nh && !all(is.finite(nhp$P_eff) & nhp$P_eff > 0 & nhp$P_eff < 1)) {
      stop("eo_offer_response: non-finite or boundary P_eff encountered in gainers.", call. = FALSE)
    }
  }

  P_state <- list(h = stats::setNames(hd$P_eff, key_h),
                  nh = if (is.null(nhp)) NULL else stats::setNames(nhp$P_eff, key_nh))
  P0_state <- list(h = stats::setNames(hd$P0, key_h),
                   nh = if (is.null(nhp)) NULL else stats::setNames(nhp$P0, key_nh))
  list(holders = hd[], gainers = if (is.null(nhp)) NULL else nhp[], P_state = P_state, P0_state = P0_state)
}

# Drop probability per holder given the change in WTP (scenario minus base).
eo_drop_probs <- function(h, dW_in, kappa, firm_dw = NULL, public_freeze = FALSE, firms = NULL) {
  h <- data.table::copy(h)
  if (!is.null(firm_dw)) {
    h[, `:=`(dW = dW_in, dWbar = firm_dw)]
    h[, P1 := stats::plogis(stats::qlogis(P0) + eo_worker_kappa(kappa, firm_size) * dWbar)]
    h[, d := pmax(0, 1 - P1 / P0)]
    if (isTRUE(public_freeze) && !is.null(firms)) {
      if (!"PEIO1COW" %in% names(h)) stop("eo_drop_probs: PEIO1COW column required when offer_public_freeze = TRUE.", call. = FALSE)
      pub <- eo_public_mask(h$pid, firms, peio1cow = h[["PEIO1COW"]])
      if (any(pub)) h[pub, `:=`(P1 = P0, d = 0)]
    }
    return(h[])
  }
  h[, dW := dW_in]
  cw <- h[, .(dWbar = sum(wtp_w * dW) / sum(wtp_w)), by = cell]
  h[cw, on = "cell", dWbar := i.dWbar]
  h[, P1 := stats::plogis(stats::qlogis(P0) + kappa * dWbar)]
  h[, d := pmax(0, 1 - P1 / P0)]
  if (isTRUE(public_freeze) && !is.null(firms)) {
    if (!"PEIO1COW" %in% names(h)) stop("eo_drop_probs: PEIO1COW column required when offer_public_freeze = TRUE.", call. = FALSE)
    pub <- eo_public_mask(h$pid, firms, peio1cow = h[["PEIO1COW"]])
    if (any(pub)) h[pub, `:=`(P1 = P0, d = 0)]
  }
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
  cmp <- eo_composite_for("mix", S = S, F = F)
  if (!is.null(cmp)) return(cmp$mix(S, F, prm, sched, phi, V0, dv))
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE, need_P = TRUE, need_L = FALSE, active = dv$ds < 1)
  sP <- s1$P; sclaims <- s1$P[, ng] * s1$Cl
  mand <- !is.null(s1$sp$pen); if (mand) { pen_s <- mand_expected(s1$P, s1$sp$pen); pen_f <- 0 }   # R/31_mandate.R
  if (any(dv$ds > 0)) {
    s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE, need_P = TRUE, need_L = FALSE, active = dv$ds > 0)
    sP <- (1 - dv$ds) * s1$P + dv$ds * s0$P
    sclaims <- (1 - dv$ds) * s1$P[, ng] * s1$Cl + dv$ds * s0$P[, ng] * s0$Cl
    if (mand) pen_s <- (1 - dv$ds) * pen_s + dv$ds * mand_expected(s0$P, s0$sp$pen)
  }
  states <- list(list(f = F$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)),
                 list(f = V0$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                 list(f = V0$f10, k = "2", w = (1 - dv$d1) * dv$d2),
                 list(f = V0$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
  fP <- 0; fclaims <- 0; fp <- NULL
  for (st in states) {
    if (!any(st$w > 0)) next
    e <- eo_f_eval(F, st$f, prm, sched, phi, st$k, need_P = TRUE, need_L = FALSE, active = st$w > 0)
    if (is.null(fp)) fp <- e$fp
    fP <- fP + st$w * e$P; fclaims <- fclaims + st$w * e$P * e$Cl
    if (mand) pen_f <- pen_f + st$w * mand_expected(e$P, e$fp$pen)
  }
  claims <- sum(sw * sclaims) + sum(fw * fclaims)
  prem1 <- sum(sw * sP[, ng] * s1$sp$gross1) + sum(fw * fP * fp$gross1)
  out <- list(sP = sP, fP = fP, sp = s1$sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
              s_enr = cm_enrollment(S$d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
  if (mand) out$pen_exp <- list(s = pen_s, f = pen_f)
  out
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
                        phi_base = 1, b0 = NULL, base_state = NULL, gain = NULL, P_prev = NULL, P0_override = NULL) {
  if (is.null(V0)) V0 <- eo_setup(S, F, prm)
  if (is.null(h)) stop("Pass holders from eo_holders().", call. = FALSE)
  w_base <- if (is.null(base_state)) eo_wtp(S, F, V0, prm, sched_base, phi_base) else eo_wtp(base_state$S, base_state$F, base_state$V0, prm, sched_base, phi_base)
  wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
  ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
  phi <- phi_base; hist <- list()
  nhp <- NULL
  wb_nh <- NULL
  firms <- if (!is.null(prm$synthetic_firms_file)) readRDS(prm$synthetic_firms_file)
  if (!is.null(firms)) h <- eo_firm_rates(data.table::copy(h), firms)
  if (passes == 0L) {
    lp <- solve_premiums(S, F, prm, sched_scen, R0, verbose = verbose, base = base, b0 = b0)
    lp$holders <- eo_drop_probs(h, numeric(nrow(h)), kappa,
                               if (!is.null(firms)) numeric(nrow(h)))
    lp$passes <- data.table::data.table()
    lp$V0 <- V0
    return(lp)
  }
  if (!is.null(gain)) {
    if (is.null(gain$nh$cell)) gain$nh <- eo_gain_cells(gain$nh, h, prm)
    if (prm$offer_gain_dw != "holders" || !is.null(firms)) {   # the non-offering workers' own WTP change: base from the base-state universe, scenario each pass
      gb <- if (is.null(gain$base)) gain else gain$base
      if (!identical(gb$nh$pid, gain$nh$pid)) stop("eo_scenario: base and scenario universes have different gainers.", call. = FALSE)
      w0 <- eo_wtp(gb$S, gb$F, gb$V0, prm, sched_base, phi_base, targets = gb$nh)
      wb_nh <- ifelse(gain$nh$src == "s", w0$s[gain$nh$row], ifelse(gain$nh$src == "f1", w0$f1[gain$nh$row], w0$f2[gain$nh$row]))
    }
  }
  use_tol <- !is.null(prm$offer_outer_tol)
  max_passes <- if (use_tol) prm$offer_outer_maxit else passes
  last_resp <- NULL; prev2_resp <- NULL; last_dv <- NULL; prev_dv <- NULL; prev_lp <- NULL; outer_gap <- NA_real_; outer_conv <- !use_tol
  diagnostic_only <- FALSE; cycle_diag <- NULL; po_warm <- NULL; cycle_hits <- 0L
  for (pass in seq_len(max_passes)) {
    if (verbose) cat("Offer pass", pass, "computing scenario willingness to pay\n")
    w_s <- eo_wtp(S, F, V0, prm, sched_scen, phi)
    ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
    dW <- numeric(nrow(h)); dW[ord] <- ws - wb
    dWn <- NULL
    if (!is.null(gain) && (!is.null(firms) || !is.null(wb_nh))) {
      w1 <- eo_wtp(gain$S, gain$F, gain$V0, prm, sched_scen, phi, targets = gain$nh)
      dWn <- ifelse(gain$nh$src == "s", w1$s[gain$nh$row], ifelse(gain$nh$src == "f1", w1$f1[gain$nh$row], w1$f2[gain$nh$row])) - wb_nh
    }
    resp <- eo_offer_response(h, if (is.null(gain)) NULL else gain$nh, dW, dWn, firms = firms, prm = prm, kappa = kappa,
                              P_prev = P_prev, P0_override = P0_override)
    hd <- resp$holders; nhp <- resp$gainers
    if (!is.null(last_resp)) {
      gap_d <- max(abs(hd$d - last_resp$holders$d))
      gap_ph <- max(abs(hd$P_eff - last_resp$holders$P_eff))
      gap_g <- if (is.null(nhp)) 0 else max(abs(nhp$g - last_resp$gainers$g))
      gap_pnh <- if (is.null(nhp)) 0 else max(abs(nhp$P_eff - last_resp$gainers$P_eff))
      outer_gap <- max(gap_d, gap_g, gap_ph, gap_pnh)
      if (use_tol && outer_gap < prm$offer_outer_tol) {
        # Commit the last price-solved state (last_resp, last_dv, lp, hist) so evaluation, dv, history,
        # holders/gainers, and P_state all belong to the exact same converged state (verified to < tol at final phi).
        outer_conv <- TRUE
        if (verbose) cat(sprintf("Offer outer loop converged at pass %d (gap %.2e < %.2e)\n", pass, outer_gap, prm$offer_outer_tol))
        break
      }
      # v0.3.10 N5 / B2: relative 2-cycle detection (gap2 < 1e-3 * outer_gap on 2 consecutive passes while outer_gap >= tol).
      if (use_tol && pass >= 4L && !is.null(prev2_resp) && outer_gap >= prm$offer_outer_tol) {
        g2_d <- max(abs(hd$d - prev2_resp$holders$d))
        g2_ph <- max(abs(hd$P_eff - prev2_resp$holders$P_eff))
        g2_g <- if (is.null(nhp)) 0 else max(abs(nhp$g - prev2_resp$gainers$g))
        g2_pnh <- if (is.null(nhp)) 0 else max(abs(nhp$P_eff - prev2_resp$gainers$P_eff))
        gap2 <- max(g2_d, g2_g, g2_ph, g2_pnh)
        if (gap2 < 1e-3 * outer_gap) cycle_hits <- cycle_hits + 1L else cycle_hits <- 0L
        if (cycle_hits >= 2L) {
          h_diff <- abs(hd$d - last_resp$holders$d)
          ih <- which(h_diff > 1e-4)
          mov_h <- if (length(ih)) data.table::data.table(
            pid = hd$pid[ih], src = hd$src[ih], row = hd$row[ih], wgt = hd$wgt[ih],
            d_A = last_resp$holders$d[ih], d_B = hd$d[ih], diff_d = h_diff[ih]
          ) else data.table::data.table(pid = integer(), src = character(), row = integer(), wgt = numeric(), d_A = numeric(), d_B = numeric(), diff_d = numeric())
          mov_g <- if (!is.null(nhp)) {
            g_diff <- abs(nhp$g - last_resp$gainers$g); ig <- which(g_diff > 1e-4)
            if (length(ig)) data.table::data.table(
              pid = nhp$pid[ig], src = nhp$src[ig], row = nhp$row[ig], wgt = nhp$wgt[ig],
              g_A = last_resp$gainers$g[ig], g_B = nhp$g[ig], diff_g = g_diff[ig]
            ) else data.table::data.table(pid = integer(), src = character(), row = integer(), wgt = numeric(), g_A = numeric(), g_B = numeric(), diff_g = numeric())
          } else NULL
          amp <- list(d_insured_m = NA_real_, d_esi_m = NA_real_, d_phi = NA_real_)
          if (!is.null(prev_lp) && !is.null(lp)) {
            unA <- lp$s_enr[group == "UN", predicted] + lp$f_enr[group == "UN", predicted]
            unB <- prev_lp$s_enr[group == "UN", predicted] + prev_lp$f_enr[group == "UN", predicted]
            esA <- lp$s_enr[group == "ESI", predicted] + lp$f_enr[group == "ESI", predicted]
            esB <- prev_lp$s_enr[group == "ESI", predicted] + prev_lp$f_enr[group == "ESI", predicted]
            amp <- list(d_insured_m = abs(unA - unB), d_esi_m = abs(esA - esB), d_phi = abs(lp$phi - prev_lp$phi))
          }
          cycle_diag <- list(detected = TRUE, pass = pass, outer_gap = outer_gap, gap2 = gap2,
                             n_holders_moving = nrow(mov_h), n_gainers_moving = if (is.null(mov_g)) 0L else nrow(mov_g),
                             holders_moving = mov_h, gainers_moving = mov_g, amplitude = amp,
                             prev_lp = prev_lp, prev_dv = prev_dv,
                             state_committed = "last_price_solved")
          if (!isTRUE(prm$offer_cycle_diag)) {
            stop(sprintf("eo_scenario: outer offer-price loop entered a 2-cycle at pass %d (gap %.2e >= tol %.2e, gap2 %.2e; %d holders, %d gainers moving >1e-4).",
                         pass, outer_gap, prm$offer_outer_tol, gap2, cycle_diag$n_holders_moving, cycle_diag$n_gainers_moving), call. = FALSE)
          }
          outer_conv <- FALSE
          diagnostic_only <- TRUE
          warning(sprintf("eo_scenario: diagnostic 2-cycle quarantined at pass %d (gap %.2e, gap2 %.2e; %d holders, %d gainers moving >1e-4).",
                          pass, outer_gap, gap2, cycle_diag$n_holders_moving, cycle_diag$n_gainers_moving), call. = FALSE)
          break
        }
      }
    }
    if (is.null(gain)) {
      dv <- eo_drop_vectors(hd, S, F); Su <- S; Fu <- F; V0u <- V0
    } else {
      dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain$S, gain$F); Su <- gain$S; Fu <- gain$F; V0u <- gain$V0
    }
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, V0u, dv)
    if (verbose) cat("Offer pass", pass, "solving the premium equilibrium\n")
    prev_lp <- if (pass > 1L) lp else NULL
    lp <- solve_premiums(Su, Fu, prm, sched_scen, R0, verbose = verbose, eval_fun = ef, base = base, b0 = b0, po_warm = po_warm)
    # Start the next pass from this solution: prices for the nested solver, and prices plus Jacobian for the joint solver. Keep both, since either may run next.
    warm <- c(if (isTRUE(prm$po_warm_start) && !is.null(lp$po)) list(phi_std = lp$phi_std, L = lp$csr_load, L_po = lp$po$L_po), lp$joint)
    if (length(warm)) po_warm <- warm
    hist[[pass]] <- data.table::data.table(pass = pass, phi_for_wtp = tier_factor(phi)[["S"]], phi = lp$phi,
                                           holders_m = sum(hd$wgt) / 1e6, offers_lost_m = sum(hd$wgt * hd$d) / 1e6,
                                           mean_dW = sum(hd$wtp_w * hd$dW) / sum(hd$wtp_w))
    if (!is.null(gain)) hist[[pass]][, gained_m := sum(nhp$wgt * nhp$g) / 1e6]
    prev2_resp <- last_resp; last_resp <- resp; prev_dv <- last_dv; last_dv <- dv
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  if (use_tol && !isTRUE(outer_conv) && !isTRUE(diagnostic_only)) {
    stop(sprintf("eo_scenario: outer offer-price loop did not converge within %d iterations (gap %.2e >= tol %.2e).",
                 max_passes, outer_gap, prm$offer_outer_tol), call. = FALSE)
  }
  lp$holders <- last_resp$holders; lp$passes <- data.table::rbindlist(hist)
  lp$V0 <- V0u   # the offer states the solution used (the gain universe's under two-way offers), aligned with lp$dv
  lp$P_state <- last_resp$P_state; lp$P0_state <- last_resp$P0_state
  lp$outer_gap <- outer_gap; lp$outer_converged <- outer_conv
  lp$diagnostic_only <- diagnostic_only; lp$cycle_diag <- cycle_diag
  if (!is.null(gain)) { lp$gainers <- last_resp$gainers; lp$dv <- last_dv }
  lp
}

# =============================================================================
# T2d: two-way offers (prm$offer_two_way; decisions choice_model/output/p4_t2d_decisions.md)
# =============================================================================
# pids of workers who could gain an offer: wage-and-salary workers 19-64 with no offer (no NOW_OWNGRP, no ESICOULD) who are modeled singles with no
# offer or family heads with no offer (held-constant persons stay as they are).
eo_gain_targets <- function(p, S, F) {
  ok <- p$A_AGE >= 19 & p$A_AGE <= 64 & p$WSAL_VAL > 0 & !(p$NOW_OWNGRP %in% 1 | p$ESICOULD %in% 1)
  mem <- F$fam$mem; imp <- F$fam$hiu$offer_imputed[mem$h] %in% TRUE   # HIUs whose first offer is IMPUTED (no head has one; usually a held-constant spouse's job) get no gainers: the imputed slot is not a head's offer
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
  # Keep the state's benchmark: a rebuild re-estimates state medians, which move with a projection year's weights (as proj_build(), build_scenario_state()).
  for (nm in c("bench_own", "bench_share")) data.table::set(d, j = nm, value = data.table::copy(S$d[[nm]]))
  for (nm in c("no_force_mcd", "no_force_mkt")) if (nm %in% names(S$d)) data.table::set(d, j = nm, value = S$d[[nm]])
  Sf <- S; Sf$sg <- sg; Sf$d <- d; Sf$prem0 <- NULL; Sf$A0 <- NULL
  fam <- build_families(p, prm, Sp = F$fam$Sp, gain_pids = gp)
  if (!identical(fam$mem$pid, F$fam$mem$pid) || !identical(fam$hiu$hiu_id, F$fam$hiu$hiu_id)) stop("eo_gain_universe: family rows differ from the state.", call. = FALSE)
  stopifnot(identical(fam$hiu$h, seq_len(nrow(fam$hiu))))
  stopifnot(identical(fam$mem$pub, F$fam$mem$pub))
  fam$mem[, obs_type := F$fam$mem$obs_type]; fam$hiu[, obs := F$fam$hiu$obs]
  data.table::set(fam$hiu, j = "base21", value = data.table::copy(F$fam$hiu$base21))
  h0 <- F$fam$hiu; h1 <- fam$hiu
  if (!identical(h1$pid1[h0$offer1], h0$pid1[h0$offer1]) || !identical(h1$pid2[h0$offer2], h0$pid2[h0$offer2])) stop("eo_gain_universe: existing holders changed slots.", call. = FALSE)
  chg <- which(h1$offer1 != h0$offer1 | h1$offer2 != h0$offer2)
  Ff <- F; Ff$fam <- fam; Ff$prem0 <- NULL; Ff$A0 <- NULL
  if (length(chg)) {
    im <- which(fam$mem$h %in% chg)
    ms <- data.table::copy(fam$mem[im]); ms[, h := match(h, chg)]
    hs <- data.table::copy(fam$hiu[chg]); hs[, h := seq_len(.N)]
    sub <- list(mem = ms, hiu = hs, Sp = fam$Sp[im, , drop = FALSE])
    mom_s <- fm_all_moments(sub, plans, prm); ca_s <- fm_claims_all(sub, plans, prm); tc_s <- fm_type_counts(sub, dual = !is.null(F$cal$dual), split_mcd = isTRUE(prm$regularize_shifters))
    mom <- F$mom
    for (k in names(mom)) {
      mom[[k]]$e[chg] <- mom_s[[k]]$e
      mom[[k]]$v[chg] <- mom_s[[k]]$v
      if (!is.null(mom_s[[k]]$O)) mom[[k]]$O[chg, ] <- mom_s[[k]]$O
    }
    ca <- F$ca; for (k in names(ca)) ca[[k]][chg] <- ca_s[[k]]
    tc <- F$tc; for (t in names(tc$N)) { tc$N[[t]][chg, ] <- tc_s$N[[t]]; tc$W[[t]][chg, ] <- tc_s$W[[t]] }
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
  if ("PEIO1COW" %in% names(p)) nh[, PEIO1COW := p$PEIO1COW[match(pid, p$pid)]]
  if ("PEMLR" %in% names(p)) nh[, PEMLR := p$PEMLR[match(pid, p$pid)]]
  nh[, raw_noemp_size := eo_raw_noemp_size(NOEMP)]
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

# Independent ledger component extraction & residual check for score_policy() results (no balancing plug; v0.3.10 B1).
eo_ledger_components <- function(res) {
  led <- res$ledger
  cy <- if (!is.null(led) && !is.null(led$cy)) led$cy else NULL
  sum_cy <- function(pat) {
    if (is.null(cy)) return(0)
    idx <- grep(pat, cy$line, ignore.case = TRUE)
    if (length(idx)) sum(as.numeric(cy$change_B[idx])) else 0
  }
  ptc_b <- if (!is.null(led$ptc$change$total_B)) as.numeric(led$ptc$change$total_B) else as.numeric(res$ptc$full$change_B)
  mcd_b <- if (!is.null(led$medicaid$change_B)) as.numeric(led$medicaid$change_B) else 0
  esi_b <- if (!is.null(led$esi$revenue_gain_B)) -as.numeric(led$esi$revenue_gain_B) else 0
  bhp_b <- if (!is.null(led$bhp_1332)) sum(as.numeric(led$bhp_1332$change)) else sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b <- if (!is.null(led$public_option)) sum(as.numeric(c(led$public_option$backstop_B, led$public_option$startup_B)), na.rm = TRUE) else sum_cy("^Public plan backstop|^Public plan start-up outlay")
  fmap_b <- if (!is.null(led$fmap100$adj_total_B)) as.numeric(led$fmap100$adj_total_B) else 0
  net_b <- as.numeric(led$net_change_B)
  resid_b <- net_b - (ptc_b + mcd_b + esi_b + bhp_b + po_b + fmap_b)
  list(ptc_B = ptc_b, mcd_fed_B = mcd_b, esi_excl_B = esi_b, bhp_1332_B = bhp_b,
       po_net_B = po_b, fmap100_B = fmap_b, net_fed_B = net_b, ledger_resid_B = resid_b)
}

# ---- v0.3.5 E4 / v0.3.10 N6: Fixed-cohort 2026$ persistence paths -----------------------------------------------
# Runs years t = 1..years carrying P_prev (from year t-1's converged P_eff) and P0_override (fixed from t=1)
# across years on a fixed 2026 cohort. For temporary policies (policy_years < years, e.g. policy_years = 3L),
# uses permanent kappa (offer_temp_mult = 1, offers$mode = "perm") for t <= policy_years and reverts to sched_base
# (and no elig_modifier / no po) for t > policy_years while keeping the offer loop active to track post-expiry decay.
# reuse_inforce (v0.3.10 N6): optional prior eo_persistence_path() result from the identical permanent policy;
# verifies identical base_cal fingerprint, prm, sched_scen, kappa, r, converged & non-diagnostic in-force years.
eo_persistence_path <- function(base_cal, scenario_spec, years = 10L, policy_years = Inf, outer_tol = 1e-8, verbose = FALSE, reuse_inforce = NULL) {
  stopifnot(inherits(base_cal, "base_cal"), is.numeric(years), length(years) == 1L, years >= 1L)
  if (is.null(scenario_spec$offers) || identical(scenario_spec$offers$mode, "none")) {
    stop("eo_persistence_path: scenario_spec$offers$mode must not be NULL or \"none\".", call. = FALSE)
  }
  years <- as.integer(years)
  bc <- base_cal
  if (!is.null(outer_tol)) bc$prm$offer_outer_tol <- outer_tol
  # Enforce offer_temp_mult = 1 on persistence paths (no double attenuation with discounted temp kappa)
  if (!is.null(bc$prm$offer_temp_mult)) bc$prm$offer_temp_mult[] <- 1
  mode_in <- if (!is.null(scenario_spec$offers$mode) && identical(scenario_spec$offers$mode, "kappa")) "kappa" else "perm"
  base_sig <- list(n_s = if (!is.null(bc$S$d)) nrow(bc$S$d) else NA_integer_,
                   n_f = if (!is.null(bc$F$fam$hiu)) nrow(bc$F$fam$hiu) else NA_integer_,
                   phi_base = bc$phi_base, b0_L = if (!is.null(bc$b0)) bc$b0$L else NA_real_,
                   b0_Rstd = if (!is.null(bc$b0)) bc$b0$Rstd else NA_real_)
  meta_sig <- list(base = base_sig, prm = bc$prm, sched_scen = scenario_spec$sched_scen, offers_mode = mode_in,
                   offers_kappa = scenario_spec$offers$kappa, po = scenario_spec$po,
                   has_elig_mod = !is.null(scenario_spec$elig_modifier))
  n_reuse <- 0L
  if (!is.null(reuse_inforce)) {
    if (!is.list(reuse_inforce) || is.null(reuse_inforce$meta) || is.null(reuse_inforce$years) || is.null(reuse_inforce$summary)) {
      stop("eo_persistence_path: reuse_inforce must be a valid eo_persistence_path() result with $meta.", call. = FALSE)
    }
    if (!is.null(scenario_spec$elig_modifier)) {
      stop("eo_persistence_path: reuse_inforce is only permitted when elig_modifier is NULL (to guarantee identical scenario eligibility).", call. = FALSE)
    }
    if (!identical(reuse_inforce$meta, meta_sig)) {
      stop("eo_persistence_path: reuse_inforce metadata (base_cal, prm, sched_scen, kappa, r, po) does not match.", call. = FALSE)
    }
    max_in <- if (is.finite(policy_years)) as.integer(floor(policy_years)) else years
    n_reuse <- min(max_in, length(reuse_inforce$years), years)
    if (n_reuse > 0L) {
      sm_r <- reuse_inforce$summary[seq_len(n_reuse)]
      if (!all(sm_r$in_force %in% TRUE) || !all(sm_r$outer_converged %in% TRUE) || any(sm_r$diagnostic_only %in% TRUE)) {
        stop("eo_persistence_path: reuse_inforce source years must all be in_force, converged, and non-diagnostic.", call. = FALSE)
      }
      if (is.null(reuse_inforce$years[[n_reuse]]$offers$P_state) || is.null(reuse_inforce$years[[1L]]$offers$P0_state)) {
        stop("eo_persistence_path: reuse_inforce source years lack keyed P_state / P0_state.", call. = FALSE)
      }
    }
  }
  P_prev <- NULL; P0_override <- NULL
  yr_res <- vector("list", years)
  rows <- vector("list", years)
  any_diag <- FALSE
  use_stable <- isTRUE(bc$prm$cov_stable_sum)
  sum_fn <- if (use_stable) neumaier_sum else sum
  for (t in seq_len(years)) {
    in_force <- t <= policy_years
    if (t <= n_reuse) {
      res <- reuse_inforce$years[[t]]
      P_prev <- res$offers$P_state
      if (is.null(P0_override)) P0_override <- res$offers$P0_state
      yr_res[[t]] <- res
      rows[[t]] <- data.table::copy(reuse_inforce$summary[t])
      if (isTRUE(rows[[t]]$diagnostic_only)) any_diag <- TRUE
      next
    }
    sp_t <- scenario_spec
    if (!in_force) {
      sp_t$sched_scen <- bc$sched_base
      sp_t$elig_modifier <- NULL
      sp_t$po <- NULL
    }
    sp_t$offers <- list(mode = mode_in, kappa = sp_t$offers$kappa, P_prev = P_prev, P0_override = P0_override)
    if (verbose) cat(sprintf("eo_persistence_path year %d/%d (in_force=%s)\n", t, years, in_force))
    res <- score_policy(bc, sp_t)
    P_prev <- res$offers$P_state
    if (is.null(P0_override)) P0_override <- res$offers$P0_state
    if (isTRUE(res$offers$diagnostic_only)) any_diag <- TRUE
    yr_res[[t]] <- res
    cov_tot <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
    cov_any <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL"]
    get_c <- function(g, tab = cov_tot) { v <- tab[group == g, change]; if (length(v)) v else 0 }
    cons_any <- sum_fn(c(get_c("UN", cov_any), get_c("MCD", cov_any), get_c("ESI", cov_any), get_c("MKT", cov_any), get_c("OFF", cov_any), -get_c("DUAL_ESI_MCD", cov_any)))
    gained_m <- if ("gained_m" %in% names(res$offers$passes)) res$offers$passes[.N, gained_m] else 0
    lc <- eo_ledger_components(res)
    rows[[t]] <- data.table::data.table(
      year = t, in_force = in_force,
      d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
      d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
      offers_lost_m = res$offers$offers_lost_m,
      offers_gained_m = gained_m,
      bench_pct = res$premiums$bench_pct,
      ptc_B = lc$ptc_B, mcd_fed_B = lc$mcd_fed_B, esi_excl_B = lc$esi_excl_B,
      bhp_1332_B = lc$bhp_1332_B, po_net_B = lc$po_net_B, fmap100_B = lc$fmap100_B,
      net_fed_B = lc$net_fed_B,
      outer_gap = res$offers$outer_gap,
      outer_passes = nrow(res$offers$passes),
      outer_converged = isTRUE(res$offers$outer_converged) && !any_diag,
      diagnostic_only = any_diag,
      prem_resid = if (!is.null(res$premiums$prem_resid)) as.numeric(res$premiums$prem_resid) else NA_real_,
      prem_discontinuous = isTRUE(res$premiums$prem_discontinuous),
      prem_jump_width = if (!is.null(res$premiums$prem_jump_width)) as.numeric(res$premiums$prem_jump_width) else NA_real_,
      cov_cons_m = sum_fn(cov_tot$change),
      cov_cons_any_m = cons_any,
      ledger_resid_B = lc$ledger_resid_B
    )
  }
  list(years = yr_res, summary = data.table::rbindlist(rows, fill = TRUE), meta = meta_sig)
}

# Exact 3-node Lagrange quadratic weights at evaluation points s_eval given distinct nodes s_nodes (length 3).
lagrange_quad_weights <- function(s_nodes, s_eval) {
  stopifnot(is.numeric(s_nodes), length(s_nodes) == 3L, all(is.finite(s_nodes)), length(unique(s_nodes)) == 3L)
  stopifnot(is.numeric(s_eval), all(is.finite(s_eval)))
  s1 <- s_nodes[1L]; s2 <- s_nodes[2L]; s3 <- s_nodes[3L]
  w1 <- ((s_eval - s2) * (s_eval - s3)) / ((s1 - s2) * (s1 - s3))
  w2 <- ((s_eval - s1) * (s_eval - s3)) / ((s2 - s1) * (s2 - s3))
  w3 <- ((s_eval - s1) * (s_eval - s2)) / ((s3 - s1) * (s3 - s2))
  cbind(w1 = w1, w2 = w2, w3 = w3)
}

# v0.3.10 N6: Option B "single-target persistence" for eo_scenario() / score_policy() (permanent policies).
# Solves finite-year nodes (default c(1L, 5L, 10L)) directly with offer_persistence_r = r^t, P_prev = NULL,
# offer_temp_mult = 1, permanent kappa. For scalar r in (0, 1), fits one quadratic in s_t = 1 - r^t across
# the three nodes using identical Lagrange weights for EVERY coverage and ledger component (preserving conservation
# and ledger identities identically without any balancing plug). Saves each node to save_dir immediately (B4).
eo_persistence_option_b <- function(base_cal, scenario_spec, years = 10L, nodes = c(1L, 5L, 10L), outer_tol = 1e-8, verbose = FALSE, r0_ref = NULL, save_dir = NULL, tag = "eo") {
  stopifnot(inherits(base_cal, "base_cal"), is.numeric(years), length(years) == 1L, years >= 1L)
  years <- as.integer(years); nodes <- sort(unique(as.integer(nodes)))
  r_base <- base_cal$prm$offer_persistence_r
  if (is.null(r_base)) stop("eo_persistence_option_b: base_cal$prm$offer_persistence_r must be set.", call. = FALSE)
  is_scalar_r <- length(r_base) == 1L && r_base > 0 && r_base < 1
  if (is_scalar_r && length(nodes) != 3L) stop("eo_persistence_option_b: quadratic interpolation requires exactly 3 nodes.", call. = FALSE)
  if (!is.null(save_dir)) dir.create(save_dir, recursive = TRUE, showWarnings = FALSE)
  mode_in <- if (!is.null(scenario_spec$offers$mode) && identical(scenario_spec$offers$mode, "kappa")) "kappa" else "perm"
  use_stable <- isTRUE(base_cal$prm$cov_stable_sum)
  sum_fn <- if (use_stable) neumaier_sum else sum
  node_res <- vector("list", length(nodes)); names(node_res) <- paste0("y", nodes)
  node_rows <- vector("list", length(nodes))
  for (i in seq_along(nodes)) {
    t <- nodes[i]
    bc_t <- base_cal
    if (!is.null(outer_tol)) bc_t$prm$offer_outer_tol <- outer_tol
    if (!is.null(bc_t$prm$offer_temp_mult)) bc_t$prm$offer_temp_mult[] <- 1
    bc_t$prm$offer_persistence_r <- r_base^t
    sp_t <- scenario_spec
    sp_t$offers <- list(mode = mode_in, kappa = sp_t$offers$kappa, P_prev = NULL, P0_override = NULL)
    if (verbose) cat(sprintf("eo_persistence_option_b node year %d (r^t = %s)\n", t, paste(format(r_base^t, digits = 6), collapse = ",")))
    t0 <- proc.time()[["elapsed"]]
    res <- score_policy(bc_t, sp_t)
    el <- proc.time()[["elapsed"]] - t0
    node_res[[i]] <- res
    cov_tot <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
    cov_any <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL"]
    get_c <- function(g, tab = cov_tot) { v <- tab[group == g, change]; if (length(v)) v else 0 }
    cons_any <- sum_fn(c(get_c("UN", cov_any), get_c("MCD", cov_any), get_c("ESI", cov_any), get_c("MKT", cov_any), get_c("OFF", cov_any), -get_c("DUAL_ESI_MCD", cov_any)))
    gained_m <- if ("gained_m" %in% names(res$offers$passes)) res$offers$passes[.N, gained_m] else 0
    lc <- eo_ledger_components(res)
    po_ok <- if (!is.null(res$public_option)) isTRUE(res$public_option$converged) && !isTRUE(res$public_option$any_cap_hit) else !isTRUE(res$premiums$any_cap_hit)
    row_i <- data.table::data.table(
      year = t, s = if (is_scalar_r) 1 - r_base^t else NA_real_, node_type = "solved",
      d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
      d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
      offers_lost_m = res$offers$offers_lost_m, offers_gained_m = gained_m,
      bench_pct = res$premiums$bench_pct,
      ptc_B = lc$ptc_B, mcd_fed_B = lc$mcd_fed_B, esi_excl_B = lc$esi_excl_B,
      bhp_1332_B = lc$bhp_1332_B, po_net_B = lc$po_net_B, fmap100_B = lc$fmap100_B,
      net_fed_B = lc$net_fed_B,
      outer_gap = res$offers$outer_gap, outer_passes = nrow(res$offers$passes),
      outer_converged = isTRUE(res$offers$outer_converged),
      inner_health_ok = po_ok,
      prem_resid = if (!is.null(res$premiums$prem_resid)) as.numeric(res$premiums$prem_resid) else NA_real_,
      prem_discontinuous = isTRUE(res$premiums$prem_discontinuous),
      prem_jump_width = if (!is.null(res$premiums$prem_jump_width)) as.numeric(res$premiums$prem_jump_width) else NA_real_,
      cov_cons_m = sum_fn(cov_tot$change), cov_cons_any_m = cons_any,
      ledger_resid_B = lc$ledger_resid_B,
      elapsed_s = el
    )
    node_rows[[i]] <- row_i
    if (!is.null(save_dir)) {
      saveRDS(list(node = t, res = res, row = row_i), file.path(save_dir, sprintf("%s_optb_y%d.rds", tag, t)))
      data.table::fwrite(data.table::rbindlist(node_rows[seq_len(i)]), file.path(save_dir, sprintf("%s_optb_nodes_partial.csv", tag)))
    }
  }
  nd <- data.table::rbindlist(node_rows)
  interp_cols <- c("d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m",
                   "offers_lost_m", "offers_gained_m", "bench_pct",
                   "ptc_B", "mcd_fed_B", "esi_excl_B", "bhp_1332_B", "po_net_B", "fmap100_B", "net_fed_B")
  solved_checks <- list(
    all_finite = all(vapply(interp_cols, function(cl) all(is.finite(nd[[cl]])), logical(1))),
    outer_converged = all(nd$outer_converged %in% TRUE),
    inner_health_ok = all(nd$inner_health_ok %in% TRUE),
    no_prem_jump = !any(nd$prem_discontinuous %in% TRUE),
    cov_cons_1e12 = all(is.finite(nd$cov_cons_m) & abs(nd$cov_cons_m) < 1e-12),
    cov_cons_any_1e12 = all(is.finite(nd$cov_cons_any_m) & abs(nd$cov_cons_any_m) < 1e-12),
    ledger_resid_1e9 = all(is.finite(nd$ledger_resid_B) & abs(nd$ledger_resid_B) < 1e-9)
  )
  if (!is_scalar_r) {
    return(list(nodes = node_res, node_table = nd, summary = nd, interpolated = FALSE, oos_r0 = NULL,
                checks_pass = all(unlist(solved_checks)), check_details = solved_checks))
  }
  s_nodes <- 1 - r_base^nodes
  yrs <- seq_len(years); s_all <- 1 - r_base^yrs
  W <- lagrange_quad_weights(s_nodes, s_all)
  M <- as.matrix(nd[, interp_cols, with = FALSE])
  out_mat <- W %*% M
  sm <- data.table::data.table(year = yrs, s = s_all,
                               node_type = ifelse(yrs %in% nodes, "solved", "interpolated_single_target"))
  for (j in seq_along(interp_cols)) sm[, (interp_cols[j]) := out_mat[, j]]
  # Exact conservation & ledger identity check on interpolated rows using identical Lagrange weights (no plug)
  sm[, `:=`(outer_gap = NA_real_, outer_passes = NA_integer_, outer_converged = NA, inner_health_ok = NA,
            prem_resid = NA_real_, prem_discontinuous = NA, prem_jump_width = NA_real_,
            cov_cons_m = -d_insured_m + d_mkt_m + d_esi_m + d_mcd_m + d_off_m,
            cov_cons_any_m = NA_real_,
            ledger_resid_B = net_fed_B - (ptc_B + mcd_fed_B + esi_excl_B + bhp_1332_B + po_net_B + fmap100_B),
            elapsed_s = NA_real_)]
  for (i in seq_along(nodes)) {
    k <- which(sm$year == nodes[i])
    sm[k, `:=`(outer_gap = nd$outer_gap[i], outer_passes = nd$outer_passes[i],
               outer_converged = nd$outer_converged[i], inner_health_ok = nd$inner_health_ok[i],
               prem_resid = nd$prem_resid[i], prem_discontinuous = nd$prem_discontinuous[i],
               prem_jump_width = nd$prem_jump_width[i],
               cov_cons_m = nd$cov_cons_m[i], cov_cons_any_m = nd$cov_cons_any_m[i],
               ledger_resid_B = nd$ledger_resid_B[i], elapsed_s = nd$elapsed_s[i])]
  }
  interp_checks <- list(
    interp_cov_cons_1e11 = all(is.finite(sm$cov_cons_m) & abs(sm$cov_cons_m) < 1e-11),
    interp_ledger_resid_1e9 = all(is.finite(sm$ledger_resid_B) & abs(sm$ledger_resid_B) < 1e-9)
  )
  all_checks <- c(solved_checks, interp_checks)
  oos_r0 <- NULL
  if (!is.null(r0_ref)) {
    w1 <- lagrange_quad_weights(s_nodes, 1)
    pred_s1 <- drop(w1 %*% M)
    names(pred_s1) <- interp_cols
    oos_r0 <- data.table::data.table(
      metric = c("offers_lost_m", "d_insured_m", "d_esi_m", "bench_pct", "net_fed_B"),
      quad_at_s1 = unname(pred_s1[c("offers_lost_m", "d_insured_m", "d_esi_m", "bench_pct", "net_fed_B")]),
      actual_r0 = c(r0_ref$offers_lost_m, r0_ref$d_insured_m, r0_ref$d_esi_m, r0_ref$bench_pct, r0_ref$net_fed_B)
    )
    oos_r0[, diff := quad_at_s1 - actual_r0]
  }
  list(nodes = node_res, node_table = nd, summary = sm[], interpolated = TRUE, s_nodes = s_nodes, oos_r0 = oos_r0,
       checks_pass = all(unlist(all_checks)), check_details = all_checks)
}
