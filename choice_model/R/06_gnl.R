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

gnl_probs <- function(V, avail, alpha, mu, beta = 1) {
  stopifnot(identical(dim(V), dim(avail)), nrow(alpha) == ncol(V), all(colnames(alpha) %in% names(mu)),
            all(is.finite(alpha)), all(alpha >= 0), all(is.finite(mu[colnames(alpha)])), all(mu[colnames(alpha)] > 0), !anyNA(avail))
  if (anyNA(V) && anyNA(V[avail])) stop("gnl_probs: an available alternative has no utility.", call. = FALSE)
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
