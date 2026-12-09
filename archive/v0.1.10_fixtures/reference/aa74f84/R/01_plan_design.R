# =============================================================================
# 01_plan_design.R
# Out-of-pocket function, expected OOP and its variance over the 16 health
# states, actuarial-value solver, ACA age curve, and premium tax credit.
# =============================================================================

# One out-of-pocket function used everywhere (spec s. 12), so the two formulas
# CBO's released code mixes (spec s. 10, problem 2) cannot both appear here.
# s: spending (vector or matrix). D: deductible. c0: pre-deductible share paid
# by the enrollee. c1: coinsurance after the deductible. M: out-of-pocket max.
# With c0 > 0 the kink is where c0 * s reaches D (continuous, CBO's utility code).
# With c0 = 0 services below D are free and the deductible is owed in full above
# it (the jump CBO's code produces; spec s. 10, problem 4).
oop <- function(s, D, c0 = 1, c1, M) {
  stopifnot(all(c(D, M) >= 0), c0 >= 0, c0 <= 1, c1 >= 0, c1 <= 1)
  if (c0 > 0) {
    kink <- D / c0
    out <- ifelse(s <= kink, c0 * s, pmin(D + (s - kink) * c1, M))
  } else {
    out <- ifelse(s <= D, 0, pmin(D + (s - D) * c1, M))
  }
  out <- pmin(out, M)
  if (is.matrix(s)) dim(out) <- dim(s)
  out
}

# Mean and variance of a function of spending over the discrete health states.
# P, S: n x 16 matrices of probabilities and spending amounts.
oop_moments <- function(P, O) {
  e <- rowSums(P * O)
  v <- pmax(rowSums(P * O^2) - e^2, 0)
  list(e = e, v = v)
}

# Actuarial value of a plan on a standard population: share of total expected
# spending the plan pays. w: person weights.
plan_av <- function(P, S, w, D, c1, M, c0 = 1) {
  O <- oop(S, D = D, c0 = c0, c1 = c1, M = M)
  1 - sum(w * rowSums(P * O)) / sum(w * rowSums(P * S))
}

# Deductible that gives the target AV, holding c1 and M fixed. Fails loudly if
# the target is outside what the design can reach.
solve_deductible <- function(P, S, w, av, c1, M) {
  f <- function(D) plan_av(P, S, w, D, c1, M) - av
  lo <- f(0); hi <- f(M)
  if (lo < 0 || hi > 0) {
    stop(sprintf("AV %.2f not reachable with c1 = %.2f, M = %.0f (AV range %.3f to %.3f)",
                 av, c1, M, hi + av, lo + av), call. = FALSE)
  }
  stats::uniroot(f, c(0, M), tol = 0.01)$root
}

# Session 15 (task 6): plan-generosity spending multiplier, only called when
# prm$generosity (HISIM_GENEROSITY=1). Adds to the plan table:
#   gen_m     = ((1 - AV_k) / (1 - AV_ref))^(-gen_eps): total spending under plan k
#               relative to the reference spending, used for insurer claims;
#   gen_m_oop = gen_m if gen_scope == "both", else 1: the multiplier applied to
#               spending inside the consumer's OOP moments.
# Alternative form gen_form = "av": gen_m = (AV_k / AV_ref)^gen_eta.
# AV_k is av_our_pop (the plan's AV on privately insured under-65 at reference
# spending); AV_ref defaults to the ESI design's AV on the same population.
cm_generosity_m <- function(plans, prm) {
  av_ref <- if (is.na(prm$gen_av_ref)) plans[plan == "ESI", av_our_pop] else prm$gen_av_ref
  stopifnot(av_ref > 0, av_ref < 1, prm$gen_eps >= 0)
  if (identical(prm$gen_form, "csr")) {
    # Session 15 (t8d): induced demand factor of each plan = metal IDF x CSR IDF (CMS 2021 technical
    # paper, App. A). The IDF at the reference AV is interpolated linearly in AV_k (our population)
    # through the six plan nodes, flat beyond the ends. Every plan, CSR or not, is on one scale.
    stopifnot(length(prm$gen_csr_idf) == 3, all(prm$gen_csr_idf > 0))
    metal <- c(B = 1.00, S = 1.03, G = 1.08, S73 = 1.03, S87 = 1.03, S94 = 1.03)
    csr <- c(B = 1, S = 1, G = 1, S73 = prm$gen_csr_idf[1], S87 = prm$gen_csr_idf[2], S94 = prm$gen_csr_idf[3])
    nd <- plans[plan != "ESI"]
    idf_k <- (metal * csr)[nd$plan]
    o <- order(nd$av_our_pop)
    idf_ref <- stats::approx(nd$av_our_pop[o], idf_k[o], xout = av_ref, rule = 2, ties = "ordered")$y
    plans[, gen_m := unname((metal * csr)[plan] / idf_ref)]
    plans[plan == "ESI", gen_m := stats::approx(nd$av_our_pop[o], idf_k[o], xout = av_our_pop, rule = 2, ties = "ordered")$y / idf_ref]
  } else
  plans[, gen_m := if (identical(prm$gen_form, "av")) (av_our_pop / av_ref)^prm$gen_eta else ((1 - av_our_pop) / (1 - av_ref))^(-prm$gen_eps)]
  plans[, gen_m_oop := if (identical(prm$gen_scope, "both")) gen_m else 1]
  attr(plans, "gen_av_ref") <- av_ref
  plans
}

# Federal default age curve for individual-market rating (CMS, applies from
# 2018). Ratio to the age-21 premium.
aca_age_curve <- function(age) {
  tab <- c(`0` = 0.765, `15` = 0.833, `16` = 0.859, `17` = 0.885, `18` = 0.913, `19` = 0.941, `20` = 0.970,
           `21` = 1.000, `22` = 1.000, `23` = 1.000, `24` = 1.000, `25` = 1.004, `26` = 1.024, `27` = 1.048,
           `28` = 1.087, `29` = 1.119, `30` = 1.135, `31` = 1.159, `32` = 1.183, `33` = 1.198, `34` = 1.214,
           `35` = 1.222, `36` = 1.230, `37` = 1.238, `38` = 1.246, `39` = 1.262, `40` = 1.278, `41` = 1.302,
           `42` = 1.325, `43` = 1.357, `44` = 1.397, `45` = 1.444, `46` = 1.500, `47` = 1.563, `48` = 1.635,
           `49` = 1.706, `50` = 1.786, `51` = 1.865, `52` = 1.952, `53` = 2.040, `54` = 2.135, `55` = 2.230,
           `56` = 2.333, `57` = 2.437, `58` = 2.548, `59` = 2.603, `60` = 2.714, `61` = 2.810, `62` = 2.873,
           `63` = 2.952, `64` = 3.000)
  a <- pmin(pmax(as.integer(age), 0L), 64L)
  a[a < 15] <- 0L
  unname(tab[as.character(a)])
}

# Applicable percentage at income fpl (percent of poverty), from a schedule in
# applicable_pct_schedules(). NA above the schedule's income limit.
applicable_pct <- function(fpl, sched) {
  stopifnot(!is.unsorted(sched$fpl, strictly = TRUE))
  out <- stats::approx(sched$fpl, sched$pct, xout = fpl, method = "linear", rule = 2)$y
  if (!is.null(sched$below_fpl)) out[fpl < sched$below_fpl] <- sched$below_pct
  out[fpl > sched$max_fpl] <- NA_real_
  out
}

# Premium tax credit for one person's own coverage.
# bench: the person's benchmark premium. magi: tax-unit MAGI. share: the person's
# share of the tax unit's benchmark (1 when the person is the whole unit), so
# the unit's required contribution is split across members by benchmark.
ptc_amount <- function(eligible, fpl, magi, bench, share, sched) {
  ap <- applicable_pct(fpl, sched)
  contrib <- ap / 100 * pmax(magi, 0) * share
  out <- pmax(bench - contrib, 0)
  out[!eligible | is.na(ap)] <- 0
  out
}
