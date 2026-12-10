# Option A Tier 1. Run from the repository root, with no Tier 2 inputs.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

fast_gnl <- identical(Sys.getenv("TIER1_FAST_GNL"), "1")
if (fast_gnl) {
  source("choice_model/validation_v2/tier1_gnl.R")
  stopifnot(tier1_enable_gnl_kernel())
}

args <- commandArgs(TRUE)
if (!length(args) %in% 2:3) {
  stop("Usage: Rscript 01_fit_literature_elasticities.R OUTPUT_DIR MAX_EVAL [PRIOR_TRACE]")
}
out <- args[1]
budget <- as.integer(args[2])
stopifnot(is.finite(budget), budget > 0L, !dir.exists(out))
dir.create(out, recursive = TRUE)

phase2 <- "choice_model/config/rebaseline_phase2.R"
defaults <- cm_params_from_config(phase2)
people <- readRDS(cm_base_file(file = defaults$base_file))
firms <- readRDS(defaults$synthetic_firms_file)
sched <- applicable_pct_schedules()$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
targets <- fread("choice_model/validation_v2/tier1_target_spec.csv")[role == "fit"]
targets[, block := fcase(startsWith(moment, "offer"), "offer",
                          moment == "market_loss_ratio", "pool", default = "demand")]
targets[, scale := fifelse(block == "pool", abs(1.111043232309 - target), se)]
targets[, weight := 1 / .N, by = block]
stopifnot(all(is.finite(targets$scale)), all(targets$scale > 0),
          all(is.finite(targets$lower)), all(is.finite(targets$upper)))
target <- setNames(targets$target, targets$moment)
weight <- setNames(targets$weight / targets$scale^2, targets$moment)
pool_target <- target[["market_loss_ratio"]]
pool_tolerance <- 0.00005
lower <- c(beta = 1, theta = 0)
upper <- c(beta = 512, theta = 1)

evaluate <- function(beta_theta, with_offers = FALSE) {
  prm <- cm_params_from_config(phase2, beta_single_2021 = beta_theta[1],
                               beta_family_2021 = beta_theta[1],
                               un_debt_theta_2021 = beta_theta[2])
  prm$mu["MKT"] <- prm$mu_family["MKT"] <- 0.50
  plans <- build_plan_designs(people, prm)
  S <- setup_singles(people, prm, sched, plans)
  F <- setup_families(people, prm, sched, plans)
  base <- eval_both(S, F, prm, sched, 1)
  demand <- tier1_household_moments(S, F, prm, sched, base)
  signal <- if (with_offers) tier1_firm_signal(people, S, F, prm, sched, firms) else NULL
  list(demand = demand, signal = signal)
}

offer <- function(signal, kappa) tier1_offer_moments(signal, kappa, firms, crosswalk)
block_loss <- function(m) sum(weight[names(m)] * (m - target[names(m)])^2)
profile_offers <- function(signal) {
  # Optimize in thousandths per dollar to avoid numerical differentiation on
  # the very small natural scale. The coefficient has no imposed upper cap.
  fn <- function(z) block_loss(offer(signal, z / 1000))
  start <- 1000 * defaults$offer_kappa_size[c("lt25", "s100_999", "s1000p")]
  fit <- optim(start, fn, method = "L-BFGS-B", lower = rep(0, 3),
               control = list(ndeps = rep(1e-5, 3), maxit = 300))
  if (fit$convergence != 0L) stop("Offer slope optimization failed: ", fit$message)
  unname(fit$par) / 1000
}

trace <- data.table()
cache <- new.env(parent = emptyenv())
full <- new.env(parent = emptyenv())
demand_names <- targets[block != "offer", moment]
key_at <- function(x) paste(sprintf("%.10g", unname(x)), collapse = "/")
record <- function(x, demand) {
  row <- as.data.table(as.list(c(eval = nrow(trace) + 1L, beta = x[1], theta = x[2],
                                  loss = block_loss(demand), demand)))
  trace <<- rbindlist(list(trace, row))
  fwrite(trace, file.path(out, "tier1_trace.csv"))
  cache[[key_at(x)]] <- demand
  print(row[, .(eval, beta, theta, loss, market_loss_ratio, commcare_any_beta)])
  flush.console()
}
if (length(args) == 3L) {
  original <- fread(args[3])
  for (i in seq_len(nrow(original))) {
    row <- original[i]
    x <- c(row$beta, row$theta)
    demand <- setNames(unlist(row[, ..demand_names], use.names = FALSE), demand_names)
    record(x, demand)
  }
}

if (fast_gnl && length(args) == 3L) {
  x <- c(27, 0.10)
  stopifnot(max(abs(evaluate(x)$demand - cache[[key_at(x)]])) < 1e-8)
  cat("Compiled GNL reproduced the recorded Phase 2 moments.\n")
}

measure <- function(x) {
  key <- key_at(x)
  if (exists(key, cache, inherits = FALSE)) return(cache[[key]])
  cat(sprintf("Evaluating beta %.7f, theta %.7f\n", x[1], x[2]))
  flush.console()
  demand <- evaluate(unname(x))$demand
  stopifnot(all(is.finite(demand)))
  record(unname(x), demand)
  demand
}
measure_full <- function(x) {
  key <- key_at(x)
  if (exists(key, full, inherits = FALSE)) return(full[[key]])
  cat(sprintf("Evaluating employer responses at beta %.7f, theta %.7f\n", x[1], x[2]))
  flush.console()
  state <- evaluate(unname(x), with_offers = TRUE)
  stopifnot(max(abs(state$demand - measure(x)[names(state$demand)])) < 1e-9)
  state$kappa <- profile_offers(state$signal)
  state$m <- c(state$demand, offer(state$signal, state$kappa))[names(target)]
  stopifnot(all(is.finite(state$m)))
  full[[key]] <- state
  state
}

# Use log beta to span weak and strong responsiveness. Grid the debt
# coefficient in its admissible share range before a bounded local search.
decode <- function(z) c(exp(log(lower[1]) + z[1] * log(upper[1] / lower[1])), z[2])
encode <- function(x) c(log(x[1] / lower[1]) / log(upper[1] / lower[1]), x[2])
for (b in c(27, lower[1], 128, upper[1])) {
  for (t in c(0.10, 0, 1)) measure(c(b, t))
}
loss <- function(z) block_loss(measure(decode(z)))
# Try the pin first. Search for an unpinned compromise only if necessary.
pool_range <- range(trace$market_loss_ratio)
if (pool_range[1] <= pool_target + pool_tolerance && pool_range[2] >= pool_target - pool_tolerance) {
  pool_eq <- function(z) (measure(decode(z))[["market_loss_ratio"]] - pool_target) / pool_tolerance
  loss_at_pin <- function(z) {
    m <- measure(decode(z))
    block_loss(m[names(m) != "market_loss_ratio"])
  }
  start_near_pin <- trace[which.min(abs(market_loss_ratio - pool_target)), c(beta, theta)]
  pin <- nloptr::nloptr(encode(start_near_pin), loss_at_pin, lb = c(0, 0), ub = c(1, 1),
    eval_g_ineq = function(z) c(pool_eq(z) - 1, -pool_eq(z) - 1),
    opts = list(algorithm = "NLOPT_LN_COBYLA", maxeval = budget, xtol_rel = 0.001))
} else {
  pin <- list(message = "The evaluated pressure points and compromise search did not bracket the pin.")
}

if (any(abs(trace$market_loss_ratio - pool_target) <= pool_tolerance)) {
  fit <- list(message = "A pinned point was evaluated. The unconstrained fallback was skipped.")
} else {
  starting <- trace[which.min(loss), c(beta, theta)]
  fit <- nloptr::nloptr(encode(starting), loss, lb = c(0, 0), ub = c(1, 1),
                       opts = list(algorithm = "NLOPT_LN_SBPLX", maxeval = budget, xtol_rel = 0.004))
}

moment_cols <- names(target)
household_targets <- targets[block != "offer"]
passes <- Reduce(`&`, lapply(seq_len(nrow(household_targets)), function(i) {
  value <- trace[[household_targets$moment[i]]]
  value >= household_targets$lower[i] & value <= household_targets$upper[i]
}))
pinned <- abs(trace$market_loss_ratio - pool_target) <= pool_tolerance
best <- if (any(passes)) trace[passes][which.min(loss)] else if (any(pinned)) {
  trace[pinned][which.min(loss)]
} else trace[which.min(loss)]
x <- unlist(best[, .(beta, theta)], use.names = FALSE)
state <- measure_full(x)
offer_block <- state$m[targets[block == "offer", moment]]
if (block_loss(offer_block) > 1e-8) {
  stop("The employer objective is positive at the best household point. ",
       "A joint profile search is required before selecting a compromise.")
}
k <- state$kappa
m_at <- function(state, kappa) c(state$demand, offer(state$signal, kappa))[moment_cols]
center <- m_at(state, k)
parameter <- c("beta", "theta", "kappa_lt100", "kappa_100_999", "kappa_1000p")
step <- c(max(0.01 * x[1], 0.01), 0.01, rep(1e-6, 3))
derivative <- lapply(seq_along(step), function(i) {
  if (i <= 2L) {
    a <- b <- x
    a[i] <- max(lower[i], x[i] - step[i])
    b[i] <- min(upper[i], x[i] + step[i])
    return((m_at(measure_full(b), k) - m_at(measure_full(a), k)) / (b[i] - a[i]))
  }
  a <- b <- k
  j <- i - 2L
  a[j] <- max(0, k[j] - step[i])
  b[j] <- k[j] + step[i]
  (m_at(state, b) - m_at(state, a)) / (b[j] - a[j])
})
J <- do.call(cbind, derivative)
colnames(J) <- parameter
sensitivity <- sweep(J, 2, c(27, 0.10, rep(0.0001, 3)), "*")
sensitivity <- sweep(sensitivity, 1, sqrt(weight[moment_cols]), "*")
singular <- svd(sensitivity, nu = 0, nv = 0)$d
rank <- sum(singular > sqrt(.Machine$double.eps) * singular[1])
condition <- if (rank == ncol(J)) max(singular) / min(singular) else Inf
result <- targets[, .(moment, target, lower, upper, se, block, units)]
result[, `:=`(value = as.numeric(center), gap = as.numeric(center) - target,
              phase2 = as.numeric(measure(c(27, 0.10))[moment_cols]))]
result[, within_band := value >= lower & value <= upper]
fwrite(result, file.path(out, "tier1_elasticities.csv"))
fwrite(as.data.table(J, keep.rownames = "moment"), file.path(out, "tier1_jacobian.csv"))
fwrite(as.data.table(sensitivity, keep.rownames = "moment"), file.path(out, "tier1_scaled_sensitivity.csv"))
fwrite(as.data.table(as.list(c(setNames(x, parameter[1:2]), setNames(k, parameter[3:5]),
                                  loss = block_loss(center)))),
       file.path(out, "tier1_parameters.csv"))
writeLines(c(fit$message, pin$message, sprintf("Local rank %d of 5. Condition number %.8g.", rank, condition),
             sprintf("Evaluated pool range %.8f to %.8f before pin search.", pool_range[1], pool_range[2]),
             sprintf("All target bands clear: %s.", all(result$within_band))),
           file.path(out, "tier1_fit_status.log"))
print(result)
if (!all(result$within_band) || rank != 5L) quit(status = 2L)
