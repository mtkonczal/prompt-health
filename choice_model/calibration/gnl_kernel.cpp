#include <Rcpp.h>
#include <cmath>
#include <vector>

// Evaluation order is local to each HIU. The choice formula and the
// availability, allocation and dissimilarity inputs match 06_gnl.R.
// [[Rcpp::export]]
Rcpp::NumericMatrix tier1_gnl_kernel(
    Rcpp::NumericMatrix utility, Rcpp::LogicalMatrix available,
    Rcpp::NumericMatrix log_alpha, Rcpp::NumericVector mu, double beta) {
  const int rows = utility.nrow();
  const int alternatives = utility.ncol();
  const int nests = log_alpha.ncol();
  if (available.nrow() != rows || available.ncol() != alternatives) Rcpp::stop("Availability and utility have different shapes.");
  if (log_alpha.nrow() != alternatives || mu.size() != nests) Rcpp::stop("Nest inputs have the wrong shape.");
  for (int k = 0; k < nests; ++k) {
    if (!std::isfinite(mu[k]) || mu[k] <= 0) Rcpp::stop("Every mu must be positive.");
    for (int j = 0; j < alternatives; ++j) {
      if (std::isnan(log_alpha(j, k)) || log_alpha(j, k) == R_PosInf) Rcpp::stop("Every alpha must be zero or positive.");
    }
  }
  Rcpp::NumericMatrix probability(rows, alternatives);

  std::vector<std::vector<int>> active(nests);
  for (int k = 0; k < nests; ++k) {
    for (int j = 0; j < alternatives; ++j) {
      if (std::isfinite(log_alpha(j, k))) active[k].push_back(j);
    }
  }

  std::vector<double> terms(nests * alternatives);
  std::vector<double> log_sum(nests);
  std::vector<double> log_weight(nests);
  for (int h = 0; h < rows; ++h) {
    if ((h & 4095) == 0) Rcpp::checkUserInterrupt();
    // NA_LOGICAL reads as true in C++, and a NaN utility would drop out of the maximum unnoticed.
    for (int j = 0; j < alternatives; ++j) {
      if (available(h, j) == NA_LOGICAL) Rcpp::stop("Availability has a missing value.");
      if (available(h, j) && std::isnan(utility(h, j))) Rcpp::stop("An available alternative has no utility.");
    }
    double largest = R_NegInf;
    for (int k = 0; k < nests; ++k) {
      const double inv_mu = 1.0 / mu[k];
      double maximum = R_NegInf;
      for (const int j : active[k]) {
        const double log_term = available(h, j)
            ? (beta * utility(h, j) + log_alpha(j, k)) * inv_mu
            : R_NegInf;
        terms[k * alternatives + j] = log_term;
        if (log_term > maximum) maximum = log_term;
      }
      double total = 0.0;
      if (std::isfinite(maximum)) {
        for (const int j : active[k]) {
          total += std::exp(terms[k * alternatives + j] - maximum);
        }
      }
      log_sum[k] = total > 0 ? maximum + std::log(total) : R_NegInf;
      log_weight[k] = log_sum[k] * mu[k];
      if (log_weight[k] > largest) largest = log_weight[k];
    }
    if (!std::isfinite(largest)) Rcpp::stop("No available alternative in an active nest.");
    double total = 0.0;
    for (int k = 0; k < nests; ++k) total += std::exp(log_weight[k] - largest);
    const double log_denom = largest + std::log(total);
    for (int k = 0; k < nests; ++k) {
      if (!std::isfinite(log_sum[k])) continue;
      const double adjustment = log_weight[k] - log_denom - log_sum[k];
      for (const int j : active[k]) {
        probability(h, j) += std::exp(terms[k * alternatives + j] + adjustment);
      }
    }
  }
  return probability;
}
