# =============================================================================
# 05_calibrate.R
# Calibrate shifters (alternative-specific constants, in dollars) so predicted
# base-year enrollment matches observed enrollment in each cell (spec s. 8).
#
# Shifters: one per coverage group (MCD, ESI, MKT, OFF) per cell, applied to
# every alternative in the group, plus national tier offsets (bronze and gold
# relative to silver) shared by the marketplace and outside plans. Uninsured is
# the normalization (shifter 0). With one shifter per cell the base-year fit is
# exact by construction: the base year is not a test of the model; policy
# responses are.
#
# Cells: CBO's age bands x income bands. A group's cell pools to the income
# band, then to the whole group, when it has fewer than min_cell_n observed
# choosers (unweighted), to avoid shifters driven by a handful of records.
#
# Algorithm: BLP-style contraction, delta += (log target - log predicted) / beta,
# with tier offsets stepped by mu / beta (within-nest sensitivity is beta / mu).
# =============================================================================

cm_cell_map <- function(d, A, prm) {
  out <- list()
  for (g in cm_groups_of(d)) {
    cols <- cm_cols_of(d, g)
    avail_g <- rowSums(A[, cols, drop = FALSE]) > 0
    full <- paste(d$fpl_band, d$age_band, sep = "|")
    n_full <- c(tapply(d$obs == g & avail_g, full, sum))      # c() drops tapply's array class
    n_fpl <- c(tapply(d$obs == g & avail_g, d$fpl_band, sum))
    key <- unname(ifelse(unname(n_full[full]) >= prm$min_cell_n, full,
                         ifelse(unname(n_fpl[d$fpl_band]) >= prm$min_cell_n, d$fpl_band, "all")))
    # Every person keeps a cell key even where the group is unavailable in the
    # base year, so a policy that makes it available applies the right shifter.
    # (Before 2026-11-25 these keys were NA, which gave such people a shifter of 0.)
    if (g == "NDC") {                      # Route S: only rows with a PAR option (base classes on_plan, avail_all) carry an NDC cell (NA key: shifter 0)
      has <- d$par_row %in% c("on_plan", "avail_all")
      if (identical(prm$sg_par_cells, "cell_type")) {      # SENSITIVITY arm: cells x parent type, pooled with the same min_cell_n rule
        ty <- d$par_type; full2 <- paste(full, ty, sep = "|"); fpl2 <- paste(d$fpl_band, ty, sep = "|"); all2 <- paste("all", ty, sep = "|")
        n_full2 <- c(tapply(d$obs == g & avail_g, full2, sum)); n_fpl2 <- c(tapply(d$obs == g & avail_g, fpl2, sum))
        key <- unname(ifelse(unname(n_full2[full2]) >= prm$min_cell_n, full2, ifelse(unname(n_fpl2[fpl2]) >= prm$min_cell_n, fpl2, all2)))
      }
      key[!has] <- NA_character_
    }
    out[[g]] <- key
  }
  out
}

# Tier-offset normalization after a calibration step (prm$tau_norm; Step 2b consensus item 4). "S" (default) is the
# expression used since the tier offsets were built, so the default path is bit-identical. Shared with 09_family_calibrate.R.
cm_tau_normalize <- function(tau, prm) {
  nm <- if (is.null(prm$tau_norm)) "S" else prm$tau_norm
  switch(nm,
         S = tau - tau[["S"]],
         B = tau - tau[["B"]],
         sum0 = { s <- prm$tier_share_target[names(tau)]; tau - sum(s * tau) / sum(s) },
         stop("tau_norm must be \"S\", \"B\" or \"sum0\".", call. = FALSE))
}

cm_shift_matrix <- function(d, cells, delta, tau) {
  n <- nrow(d)
  alts <- cm_alts_of(d); grp <- cm_group_of(d); tier <- cm_tier_of(d)
  Sh <- matrix(0, n, length(alts), dimnames = list(NULL, alts))
  for (a in alts[-1]) {
    g <- grp[[a]]
    k <- cells[[g]]
    v <- delta[[g]][k]
    v[is.na(v)] <- 0
    Sh[, a] <- v + (if (!is.na(tier[[a]])) tau[[tier[[a]]]] else 0)
  }
  Sh
}

cm_calibrate <- function(d, V0, A, prm, verbose = TRUE) {
  cells <- cm_cell_map(d, A, prm)
  w <- d$wgt
  groups <- cm_groups_of(d)
  delta <- lapply(stats::setNames(groups, groups), function(g) {
    k <- sort(unique(stats::na.omit(cells[[g]])))
    stats::setNames(rep(0, length(k)), k)
  })
  tau <- c(B = 0, S = 0, G = 0)
  tgt <- lapply(stats::setNames(groups, groups), function(g) {
    t <- c(tapply(w * (d$obs == g), factor(cells[[g]], levels = names(delta[[g]])), sum))
    t[is.na(t)] <- 0
    t
  })
  empty <- unlist(lapply(tgt, function(t) names(t)[t <= 0]))
  if (length(empty)) stop("Cells with zero target: ", paste(empty, collapse = ", "), call. = FALSE)
  # Route S assertions (R/21_nondep_par.R), BEFORE any iteration: target == feature under the observed alternatives (same function), per-cell existence.
  if (cm_par_on(d)) par_assert_targets(d, A, cells, delta, tgt)
  mkt_cols <- c("mB", "mS", "mG")
  # Newton-style step (see calibrate_shifters in 06_gnl.R): divide by beta * (1 - share).
  W_avail <- lapply(stats::setNames(groups, groups), function(g) {
    av <- rowSums(A[, cm_cols_of(d, g), drop = FALSE]) > 0
    c(tapply(w * av, factor(cells[[g]], levels = names(delta[[g]])), sum))
  })

  for (it in seq_len(prm$calib_maxit)) {
    Pr <- nl_probs(V0 + cm_shift_matrix(d, cells, delta, tau), A, cm_nest_of(d)[cm_alts_of(d)], cm_mu_of(d, prm), prm$beta)
    worst <- 0
    for (g in groups) {
      pred <- cm_group_pred(Pr, d, g, w, cells[[g]], names(delta[[g]]))
      r <- log(tgt[[g]]) - log(pred)
      delta[[g]] <- delta[[g]] + r / (prm$beta * pmax(1 - pred / W_avail[[g]], 0.05))
      worst <- max(worst, abs(r))
    }
    tier_pred <- colSums(w * Pr[, mkt_cols]) / sum(w * Pr[, mkt_cols])
    r_t <- log(prm$tier_share_target) - log(tier_pred)
    tau <- tau + prm$mu[["MKT"]] * r_t / prm$beta
    tau <- cm_tau_normalize(tau, prm)
    worst <- max(worst, abs(r_t))
    if (worst < prm$calib_tol) break
  }
  if (worst >= prm$calib_tol) stop(sprintf("Calibration did not converge: max |log ratio| %.2e after %d iterations", worst, it), call. = FALSE)
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt)
}

cm_predict <- function(d, V0, A, cal, prm) {
  nl_probs(V0 + cm_shift_matrix(d, cal$cells, cal$delta, cal$tau), A, cm_nest_of(d)[cm_alts_of(d)], cm_mu_of(d, prm), prm$beta)
}

# Weighted enrollment by coverage group (millions).
cm_enrollment <- function(d, Pr) {
  w <- d$wgt / 1e6
  out <- data.table::data.table(
    group = c("UN", "MCD", "ESI", "MKT", "OFF"),
    predicted = c(sum(w * Pr[, "UN"]), sum(w * Pr[, "MCD"]), sum(w * Pr[, "ESI"]),
                  sum(w * rowSums(Pr[, c("mB", "mS", "mG")])), sum(w * rowSums(Pr[, c("oB", "oS", "oG")]))),
    observed = c(sum(w * (d$obs == "UN")), sum(w * (d$obs == "MCD")), sum(w * (d$obs == "ESI")),
                 sum(w * (d$obs == "MKT")), sum(w * (d$obs == "OFF")))
  )
  # Route S (addendum 1): PAR mass on its OWN line beside ESI (not folded into ESI); observed = the on-plan nondependents (obs NDC)
  if (cm_par_on(d)) out <- rbind(out, data.table::data.table(group = "PAR", predicted = sum(w * Pr[, "PAR"]), observed = sum(w * (d$obs == "NDC"))))
  out
}
