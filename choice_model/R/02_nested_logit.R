# =============================================================================
# 02_nested_logit.R
# Nested logit probabilities for single-person HIUs (spec s. 5;
# simulate_single_person_HIUs.sas:160-288), computed in log space.
#
#   x_n = exp(beta * V_n)
#   S_m = sum_{n in m} x_n^(1/mu_m)
#   P(m) = S_m^mu_m / sum_m' S_m'^mu_m'
#   P(n | m) = x_n^(1/mu_m) / S_m
#
# V: n x J utilities (dollars). avail: n x J logical. nest: length-J nest name
# per alternative. mu: named vector of dissimilarities by nest. Unavailable
# alternatives get probability 0. Every row needs one available alternative.
# =============================================================================

logsumexp_rows <- function(A) {
  # Row maxima with max.col (C code). apply(A, 1, max) was an R-level loop over
  # rows and dominated run time in the family calibration (2026-11-25).
  m <- A[cbind(seq_len(nrow(A)), max.col(A, ties.method = "first"))]
  m[!is.finite(m)] <- 0
  m + log(rowSums(exp(A - m)))
}

nl_probs <- function(V, avail, nest, mu, beta) {
  stopifnot(identical(dim(V), dim(avail)), length(nest) == ncol(V), all(nest %in% names(mu)))
  if (any(rowSums(avail) == 0)) stop("Some rows have no available alternative.", call. = FALSE)
  nests <- unique(nest)
  n <- nrow(V)
  logI <- matrix(-Inf, n, length(nests), dimnames = list(NULL, nests))   # mu_m * log S_m
  logS <- matrix(-Inf, n, length(nests), dimnames = list(NULL, nests))
  for (m in nests) {
    j <- which(nest == m)
    A <- beta * V[, j, drop = FALSE] / mu[[m]]
    A[!avail[, j, drop = FALSE]] <- -Inf
    has <- rowSums(avail[, j, drop = FALSE]) > 0
    ls <- rep(-Inf, n)
    if (any(has)) ls[has] <- logsumexp_rows(A[has, , drop = FALSE])
    logS[, m] <- ls
    logI[, m] <- mu[[m]] * ls
  }
  denom <- logsumexp_rows(logI)
  P <- matrix(0, n, ncol(V), dimnames = dimnames(V))
  for (m in nests) {
    j <- which(nest == m)
    lpm <- logI[, m] - denom
    for (jj in j) {
      lp <- lpm + beta * V[, jj] / mu[[m]] - logS[, m]
      P[, jj] <- ifelse(avail[, jj], exp(lp), 0)
    }
  }
  P
}

# v0.2.5: index into a logit scale that is a scalar (every config before beta(age)) or one value per row.
cm_bsub <- function(b, idx) if (length(b) == 1L) b else b[idx]
