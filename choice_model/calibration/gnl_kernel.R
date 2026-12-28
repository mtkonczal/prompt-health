# Optional faster evaluation of the same GNL probabilities (compiled C++) during a fit.
use_gnl_kernel <- function() {
  if (!requireNamespace("Rcpp", quietly = TRUE)) return(invisible(FALSE))
  code <- new.env(parent = globalenv())
  Rcpp::sourceCpp("choice_model/calibration/gnl_kernel.cpp", env = code)
  reference <- gnl_probs
  faster <- function(V, avail, alpha, mu, beta = 1) {
    stopifnot(identical(dim(V), dim(avail)), nrow(alpha) == ncol(V),
              all(colnames(alpha) %in% names(mu)), all(is.finite(alpha)), all(alpha >= 0))
    p <- code$tier1_gnl_kernel(V, avail, log(alpha), unname(mu[colnames(alpha)]), beta)
    dimnames(p) <- dimnames(V)
    p
  }
  set.seed(20261210L)
  v <- matrix(rnorm(600), 100, 6)
  a <- matrix(runif(600) > 0.33, 100, 6)
  a[, 1] <- TRUE
  nest <- cbind(UN = c(1, 0, 0, 0, 0, 0), MKT = c(0, 1, 0.5, 1, 0, 0), ESI = c(0, 0, 0.5, 0, 1, 1))
  mu <- c(UN = 1, MKT = 0.50, ESI = 0.70)
  for (beta in c(1, 27, 512)) {
    stopifnot(max(abs(reference(v, a, nest, mu, beta) - faster(v, a, nest, mu, beta))) < 1e-12)
  }
  assign("gnl_probs", faster, envir = globalenv())
  invisible(TRUE)
}
