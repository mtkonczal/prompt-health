# Check the vectorized solver against an independent scalar root per worker.
data.table::setDTthreads(1)
for (f in c("02_nested_logit", "06_gnl", "11_employer_offers"))
  source(file.path("choice_model/R", paste0(f, ".R")))

set.seed(20261209)
n <- 500L
k <- 16L
alts <- c("UN", "ESI", "MKT")
income <- runif(n, 25000, 120000)
costs <- setNames(lapply(c(35000, 9000, 11000), function(cap) {
  matrix(runif(n * k, 0, cap), n, k)
}), alts)
weights <- matrix(rexp(n * k), n)
weights <- weights / rowSums(weights)
premium <- cbind(UN = 0, ESI = runif(n, 500, 5500), MKT = runif(n, 1500, 6500))
mu <- c(UN = 1, ESI = 0.6, MKT = 0.7)
availability <- matrix(TRUE, n, length(alts), dimnames = list(NULL, alts))
shift <- matrix(rnorm(n * length(alts)), n, dimnames = list(NULL, alts))
floor <- 1000

for (family in c(FALSE, TRUE)) {
  st <- list(income = income, C = premium, costs = costs, weights = weights,
             scale = if (family) sqrt(sample(2:6, n, TRUE)) else rep(1, n),
             beta = if (family) 31 else 27, A = availability, shift = shift, nest = alts, mu = mu)
  if (family) st$alpha <- rbind(UN = c(1, 0, 0), ESI = c(0, 1, 0), MKT = c(0, 0.25, 0.75))
  if (family) colnames(st$alpha) <- alts
  dropped <- st
  dropped$A[, "ESI"] <- FALSE
  # Offer loss can lower Marketplace premiums and raise cash wages.
  dropped$C[, "MKT"] <- dropped$C[, "MKT"] * 0.6
  dropped$income <- income + runif(n, 0, 3500)

  scalar <- function(state, i, charge) {
    v <- vapply(alts, function(a) {
      c <- (state$income[i] - charge - state$C[i, a] - costs[[a]][i, ]) / state$scale[i]
      sum(weights[i, ] * log(pmax(floor, c))) * state$beta + shift[i, a]
    }, numeric(1))
    v[!state$A[i, ]] <- -Inf
    if (!family) return(log(sum(exp(v))))
    sum_nest <- colSums(exp((v + log(state$alpha)) / rep(mu, each = length(alts))))
    log(sum(sum_nest^mu))
  }
  expected <- vapply(seq_len(n), function(i) {
    target <- scalar(dropped, i, 0)
    uniroot(function(x) scalar(st, i, x) - target, c(-income[i], income[i]), tol = 1e-9)$root
  }, numeric(1))
  actual <- eo_log_cv(st, dropped, seq_len(n), floor)
  err <- max(abs(expected - actual))
  stopifnot(err < 1e-6, any(actual > 0), any(actual < 0))
  cat(sprintf("%s: 500 CV roots, maximum error %.3g dollars\n", if (family) "Families" else "Singles", err))
}

# A household can start at the floor with no local marginal utility and still
# have a finite negative CV once it receives a large enough cash transfer.
one <- list(income = 600, C = matrix(0, 1L, 1L, dimnames = list(NULL, "UN")),
            costs = list(UN = matrix(0, 1L, 16L)), weights = 1 / 16,
            scale = 1, beta = 27, A = matrix(TRUE, 1L, 1L, dimnames = list(NULL, "UN")),
            shift = matrix(0, 1L, 1L, dimnames = list(NULL, "UN")), nest = "UN", mu = c(UN = 1))
richer <- one
richer$income <- 1800
stopifnot(abs(eo_log_cv(one, richer, 1L, floor) + 1200) < 1e-7)
poorer <- one
poorer$shift[,] <- -1
stopifnot(eo_log_cv(one, poorer, 1L, floor) == one$income)
cat("CV floor checks passed\n")
