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
  for (g in c("MCD", "ESI", "MKT", "OFF")) {
    cols <- names(cm_group)[cm_group %in% g]
    avail_g <- rowSums(A[, cols, drop = FALSE]) > 0
    full <- paste(d$fpl_band, d$age_band, sep = "|")
    n_full <- c(tapply(d$obs == g & avail_g, full, sum))      # c() drops tapply's array class
    n_fpl <- c(tapply(d$obs == g & avail_g, d$fpl_band, sum))
    key <- unname(ifelse(unname(n_full[full]) >= prm$min_cell_n, full,
                         ifelse(unname(n_fpl[d$fpl_band]) >= prm$min_cell_n, d$fpl_band, "all")))
    # Every person keeps a cell key even where the group is unavailable in the
    # base year, so a policy that makes it available applies the right shifter.
    # (Before 2026-11-25 these keys were NA, which gave such people a shifter of 0.)
    out[[g]] <- key
  }
  out
}

cm_shift_matrix <- function(d, cells, delta, tau) {
  n <- nrow(d)
  Sh <- matrix(0, n, length(cm_alts), dimnames = list(NULL, cm_alts))
  for (a in cm_alts[-1]) {
    g <- cm_group[[a]]
    k <- cells[[g]]
    v <- delta[[g]][k]
    v[is.na(v)] <- 0
    Sh[, a] <- v + (if (!is.na(cm_tier[[a]])) tau[[cm_tier[[a]]]] else 0)
  }
  Sh
}

cm_calibrate <- function(d, V0, A, prm, verbose = TRUE) {
  cells <- cm_cell_map(d, A, prm)
  w <- d$wgt
  groups <- c("MCD", "ESI", "MKT", "OFF")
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
  mkt_cols <- c("mB", "mS", "mG")
  # Newton-style step (see calibrate_shifters in 06_gnl.R): divide by beta * (1 - share).
  W_avail <- lapply(stats::setNames(groups, groups), function(g) {
    av <- rowSums(A[, names(cm_group)[cm_group %in% g], drop = FALSE]) > 0
    c(tapply(w * av, factor(cells[[g]], levels = names(delta[[g]])), sum))
  })

  for (it in seq_len(prm$calib_maxit)) {
    Pr <- nl_probs(V0 + cm_shift_matrix(d, cells, delta, tau), A, cm_nest[cm_alts], prm$mu, prm$beta)
    worst <- 0
    for (g in groups) {
      cols <- names(cm_group)[cm_group %in% g]
      pg <- rowSums(Pr[, cols, drop = FALSE])
      pred <- c(tapply(w * pg, factor(cells[[g]], levels = names(delta[[g]])), sum))
      r <- log(tgt[[g]]) - log(pred)
      delta[[g]] <- delta[[g]] + r / (prm$beta * pmax(1 - pred / W_avail[[g]], 0.05))
      worst <- max(worst, abs(r))
    }
    tier_pred <- colSums(w * Pr[, mkt_cols]) / sum(w * Pr[, mkt_cols])
    r_t <- log(prm$tier_share_target) - log(tier_pred)
    tau <- tau + prm$mu[["MKT"]] * r_t / prm$beta
    tau <- tau - tau[["S"]]
    worst <- max(worst, abs(r_t))
    if (worst < prm$calib_tol) break
  }
  if (worst >= prm$calib_tol) stop(sprintf("Calibration did not converge: max |log ratio| %.2e after %d iterations", worst, it), call. = FALSE)
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt)
}

cm_predict <- function(d, V0, A, cal, prm) {
  nl_probs(V0 + cm_shift_matrix(d, cal$cells, cal$delta, cal$tau), A, cm_nest[cm_alts], prm$mu, prm$beta)
}

# Weighted enrollment by coverage group (millions).
cm_enrollment <- function(d, Pr) {
  w <- d$wgt / 1e6
  data.table::data.table(
    group = c("UN", "MCD", "ESI", "MKT", "OFF"),
    predicted = c(sum(w * Pr[, "UN"]), sum(w * Pr[, "MCD"]), sum(w * Pr[, "ESI"]),
                  sum(w * rowSums(Pr[, c("mB", "mS", "mG")])), sum(w * rowSums(Pr[, c("oB", "oS", "oG")]))),
    observed = c(sum(w * (d$obs == "UN")), sum(w * (d$obs == "MCD")), sum(w * (d$obs == "ESI")),
                 sum(w * (d$obs == "MKT")), sum(w * (d$obs == "OFF")))
  )
}
