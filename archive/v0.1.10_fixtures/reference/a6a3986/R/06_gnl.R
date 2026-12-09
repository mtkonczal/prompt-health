# =============================================================================
# 06_gnl.R
# Generalized nested logit (Wen and Koppelman 2001) for multiperson HIUs, as
# CBO codes it (simulate_multi_person_HIUs.sas:188-650; spec s. 5):
#
#   term_nm = (alpha_nm * x_n)^(1/mu_m),  x_n = exp(beta * V_n)
#   S_m     = sum_n term_nm
#   P_n     = sum_m [ S_m^mu_m / sum_m' S_m'^mu_m' ] * term_nm / S_m
#
# V: H x J utilities (dollars). avail: H x J logical. alpha: J x M allocation
# matrix with nest names as column names (0 = alternative not in that nest).
# mu: named vector of dissimilarities by nest. Computed in log space.
# With every alpha in {0, 1} and each alternative in one nest, this is the
# nested logit (tested in tests/test_core.R).
# =============================================================================

gnl_probs <- function(V, avail, alpha, mu, beta) {
  stopifnot(identical(dim(V), dim(avail)), nrow(alpha) == ncol(V), all(colnames(alpha) %in% names(mu)))
  if (any(rowSums(avail) == 0)) stop("Some rows have no available alternative.", call. = FALSE)
  H <- nrow(V); J <- ncol(V); nests <- colnames(alpha); M <- length(nests)
  bV <- beta * V
  bV[!avail] <- -Inf
  la <- log(alpha)                                   # -Inf where alpha = 0
  active <- lapply(seq_len(M), function(k) which(alpha[, k] > 0))
  L <- vector("list", M)
  logS <- matrix(-Inf, H, M, dimnames = list(NULL, nests))
  mu_v <- unname(mu[nests])
  for (k in seq_len(M)) {
    jm <- active[[k]]
    if (!length(jm)) next
    inv_mu <- 1 / mu_v[k]
    Lm <- (bV[, jm, drop = FALSE] + rep(la[jm, k], each = H)) * inv_mu
    logS[, k] <- if (length(jm) == 1L) Lm[, 1L] else logsumexp_rows(Lm)
    L[[k]] <- Lm
  }
  logI <- logS * rep(mu_v, each = H)
  denom <- logsumexp_rows(logI)
  P <- matrix(0, H, J, dimnames = dimnames(V))
  for (k in seq_len(M)) {
    jm <- active[[k]]
    if (!length(jm)) next
    ok <- is.finite(logS[, k])
    if (!any(ok)) next
    w <- logI[, k] - denom - logS[, k]
    w[!ok] <- -Inf
    P[, jm] <- P[, jm] + exp(L[[k]] + w)
  }
  P
}

# Step size: a group shifter moves its log share by about beta * (1 - share),
# so the update divides the log error by beta * (1 - share) (floored at 0.05)
# rather than beta. Same fixed point, far fewer iterations when a group's
# share is large (employer coverage covers up to 90% of some cells).
#
# Calibrate shifters for a generic alternative set (used by the family model;
# the singles model keeps its own cm_calibrate, which this generalizes).
#   alt_group: length-J group per alternative (NA = reference, no shifter)
#   alt_tier:  length-J tier per alternative (NA = no tier offset)
#   cells:     named list, one character vector of length H per group (NA where
#              the group is unavailable)
#   obs_group: length-H observed group ("UN" or a group name)
#   W:         length-H weight (people represented)
#   probs:     function(V, A) returning H x J probabilities
calibrate_shifters <- function(V0, A, W, obs_group, alt_group, alt_tier, cells, probs, beta,
                               tier_target, tier_step, tier_groups = c("MKT"), tol = 1e-7, maxit = 8000L,
                               verbose = TRUE) {
  groups <- names(cells)
  delta <- lapply(stats::setNames(groups, groups), function(g) {
    k <- sort(unique(stats::na.omit(cells[[g]])))
    stats::setNames(rep(0, length(k)), k)
  })
  tiers <- names(tier_target)
  tau <- stats::setNames(rep(0, length(tiers)), tiers)
  tgt <- lapply(stats::setNames(groups, groups), function(g) {
    t <- c(tapply(W * (obs_group == g), factor(cells[[g]], levels = names(delta[[g]])), sum))
    t[is.na(t)] <- 0
    t
  })
  empty <- unlist(lapply(groups, function(g) { z <- names(tgt[[g]])[tgt[[g]] <= 0]; if (length(z)) paste(g, z) else NULL }))
  if (length(empty)) stop("Cells with zero target: ", paste(empty, collapse = ", "), call. = FALSE)
  tier_cols <- which(alt_group %in% tier_groups & !is.na(alt_tier))
  W_avail <- lapply(stats::setNames(groups, groups), function(g) {
    av <- rowSums(A[, which(alt_group %in% g), drop = FALSE]) > 0
    c(tapply(W * av, factor(cells[[g]], levels = names(delta[[g]])), sum))
  })

  shift <- function() {
    Sh <- matrix(0, nrow(V0), ncol(V0))
    for (j in seq_along(alt_group)) {
      g <- alt_group[j]
      if (is.na(g)) next
      v <- delta[[g]][cells[[g]]]; v[is.na(v)] <- 0
      Sh[, j] <- v + (if (!is.na(alt_tier[j])) tau[[alt_tier[j]]] else 0)
    }
    Sh
  }
  for (it in seq_len(maxit)) {
    Pr <- probs(V0 + shift(), A)
    worst <- 0
    for (g in groups) {
      pg <- rowSums(Pr[, which(alt_group %in% g), drop = FALSE])
      pred <- c(tapply(W * pg, factor(cells[[g]], levels = names(delta[[g]])), sum))
      r <- log(tgt[[g]]) - log(pred)
      delta[[g]] <- delta[[g]] + r / (beta * pmax(1 - pred / W_avail[[g]], 0.05))
      worst <- max(worst, abs(r))
    }
    tp <- sapply(tiers, function(t) sum(W * rowSums(Pr[, intersect(tier_cols, which(alt_tier == t)), drop = FALSE])))
    r_t <- log(tier_target) - log(tp / sum(tp))
    tau <- tau + tier_step * r_t
    tau <- tau - tau[[tiers[2]]]                       # middle tier (silver) is the reference
    worst <- max(worst, abs(r_t))
    if (worst < tol) break
  }
  if (worst >= tol) stop(sprintf("Calibration did not converge: max |log ratio| %.2e after %d iterations", worst, it), call. = FALSE)
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt, shift = shift())
}
