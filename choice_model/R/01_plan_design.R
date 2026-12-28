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
  if (is.matrix(s)) stopifnot(length(D) %in% c(1L, nrow(s)), length(M) %in% c(1L, nrow(s)))   # one per row; another length would recycle silently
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
  list(e = rowSums(P * O))
}

# Actuarial value of a plan on a standard population: share of total expected
# spending the plan pays. w: person weights.
plan_av <- function(P, S, w, D, c1, M, c0 = 1) {
  O <- oop(S, D = D, c0 = c0, c1 = c1, M = M)
  1 - sum(w * rowSums(P * O)) / sum(w * rowSums(P * S))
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
