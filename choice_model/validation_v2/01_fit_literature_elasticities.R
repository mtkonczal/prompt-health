# D82a Phase 3 fit. Run from the repository root. No Tier 2 evidence is read.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
if (!length(args) %in% 1:2) stop("Usage: Rscript 01_fit_literature_elasticities.R OUTPUT_DIR [D28C70A_BETA_PROFILE]")
out <- args[1]
stopifnot(!dir.exists(out))
dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
stopifnot(startsWith(system2("shasum", c("-a", "256", "choice_model/validation_v2/child_income_limits_2026.csv"),
                            stdout = TRUE),
                     "df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8"))

phase2 <- "choice_model/config/rebaseline_phase2.R"
theta <- 0.025
defaults <- cm_params_from_config(phase2, un_debt_theta_2021 = theta, un_debt_theta = theta)
defaults$mu["MKT"] <- defaults$mu_family["MKT"] <- 0.50
people <- readRDS(cm_base_file(file = defaults$base_file))
plans <- build_plan_designs(people, defaults)
firms <- readRDS(defaults$synthetic_firms_file)
sched <- applicable_pct_schedules()$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
fitted <- spec[role == "fit"]
fitted[, block := fifelse(startsWith(moment, "offer_"), "offer", "household")]
fitted[, scale := fifelse(moment == "tebaldi_overall", upper - target, se)]
fitted[, weight := 1 / (.N * scale^2), by = block]
weights <- setNames(fitted$weight, fitted$moment)
targets <- setNames(fitted$target, fitted$moment)
stopifnot(abs(weighted.mean(age$target, age_w) - targets[["tebaldi_overall"]]) < 1e-12)
offer_names <- fitted[block == "offer", moment]
kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")

with_aggregate <- function(m) {
  young <- names(age_w)[1:2]
  old <- names(age_w)[4:5]
  c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
    tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) -
      abs(weighted.mean(m[old], age_w[old])))
}
loss <- function(m) sum(weights[names(m)] * (m - targets[names(m)])^2)
household_loss <- function(m) loss(m[fitted[block == "household", moment]])
household_margin <- function(m) {
  x <- m[fitted[block == "household", moment]]
  h <- fitted[block == "household"]
  c(x - h$lower, h$upper - x, m[["tebaldi_age_gradient"]])
}
household_pass <- function(m) {
  g <- household_margin(m)
  all(head(g, -1) >= 0) && tail(g, 1) > 0
}

evaluate <- function(beta, full = FALSE) {
  prm <- defaults
  prm$beta <- prm$beta_single_2021 <- prm$beta_family_2021 <- beta
  if (full) {
    bc <- calibrate_baseline(people, prm, sched, plans)
    S <- bc$S; F <- bc$F; e <- bc$base_eval
  } else {
    S <- setup_singles(people, prm, sched, plans)
    F <- setup_families(people, prm, sched, plans)
    e <- eval_both(S, F, prm, sched, 1)
  }
  m <- with_aggregate(tier1_household_moments(S, F, prm, sched, e))
  if (!full) return(m)
  list(m = m, signal = tier1_firm_signal(people, S, F, prm, sched, firms), bc = bc)
}

trace <- data.table()
cache <- new.env(parent = emptyenv())
live <- new.env(parent = emptyenv())
key <- function(b) sprintf("%.12g", b)
record <- function(b, m, source) {
  stopifnot(all(is.finite(m)))
  row <- as.data.table(c(list(beta = b, loss = household_loss(m), source = source,
                              household_pass = household_pass(m)), as.list(m)))
  trace <<- rbind(trace, row)
  fwrite(trace, file.path(out, "tier1_trace.csv"))
  cache[[key(b)]] <- m
  if (source == "live") live[[key(b)]] <- m
  message(sprintf("Beta %.6f, household loss %.8f, pass %s", b, row$loss, row$household_pass))
  m
}
measure <- function(b, require_live = FALSE) {
  entry <- if (require_live) live[[key(b)]] else cache[[key(b)]]
  if (!is.null(entry)) return(entry)
  record(b, evaluate(b), "live")
}
grid <- sort(c(seq(35, 85, 5), 57.58087))
if (length(args) == 2L) {
  prior <- fread(args[2])[arm == "B" & theta == 0.025]
  precomputed <- c("commcare_any_beta", names(age_w), "market_loss_ratio")
  stopifnot(nrow(prior) == length(grid), identical(sort(prior$beta), grid))
  for (i in seq_len(nrow(prior))) {
    record(prior$beta[i], with_aggregate(unlist(prior[i, ..precomputed])), "diagnostic")
  }
  reference <- cache[[key(57.58087)]]
  stopifnot(max(abs(measure(57.58087, require_live = TRUE) - reference)) < 1e-8)
}
by_grid <- vapply(grid, function(b) household_margin(measure(b)), numeric(5))
limits <- c(min(grid), max(grid))
for (i in seq_len(nrow(by_grid))) {
  g <- by_grid[i, ]
  limits <- c(limits, grid[g == 0])
  for (j in which(head(g, -1) * tail(g, -1) < 0)) {
    boundary <- uniroot(function(b) household_margin(measure(b, require_live = TRUE))[i],
                        grid[j + 0:1], tol = 0.002, check.conv = TRUE)
    limits <- c(limits, boundary$root)
  }
}
limits <- sort(unique(limits))
admissible <- vapply(seq_len(length(limits) - 1L), function(i) {
  household_pass(measure(mean(limits[i + 0:1]), require_live = TRUE))
}, logical(1))
for (b in limits) measure(b, require_live = TRUE)
if (any(admissible)) {
  for (i in which(admissible)) {
    optimize(function(b) household_loss(measure(b, require_live = TRUE)),
             limits[i + 0:1], tol = 0.01)
  }
} else {
  optimize(function(b) household_loss(measure(b, require_live = TRUE)), range(grid), tol = 0.01)
}
qualified <- trace[source == "live" & household_pass == TRUE]
best <- if (nrow(qualified)) qualified[which.min(loss)] else trace[source == "live"][which.min(loss)]
b <- best$beta
state <- evaluate(b, full = TRUE)
stopifnot(max(abs(state$m - live[[key(b)]])) < 1e-8)
offer <- function(s, k) tier1_offer_moments(s$signal, k, firms, crosswalk)
kfit <- optim(1000 * defaults$offer_kappa_size[c("lt25", "s100_999", "s1000p")],
              function(z) loss(offer(state, z / 1000)), method = "L-BFGS-B",
              lower = rep(0, 3), control = list(ndeps = rep(1e-5, 3), maxit = 300))
stopifnot(kfit$convergence == 0L)
k <- setNames(unname(kfit$par) / 1000, kappa_names)
offer_loss <- loss(offer(state, k))
m_at <- function(s, k) c(s$m, offer(s, k))
center <- m_at(state, k)
baseline <- evaluate(27)
h <- 0.01 * b
db <- (m_at(evaluate(b + h, full = TRUE), k) - m_at(evaluate(b - h, full = TRUE), k)) / (2 * h)
derivatives <- lapply(seq_along(k), function(i) {
  a <- z <- k
  a[i] <- max(0, a[i] - 1e-6)
  z[i] <- z[i] + 1e-6
  (m_at(state, z) - m_at(state, a)) / (z[i] - a[i])
})
J <- do.call(cbind, c(list(db), derivatives))
colnames(J) <- c("beta", kappa_names)
sensitivity <- sweep(J[names(weights), , drop = FALSE], 2, c(27, rep(0.0001, 3)), "*")
sensitivity <- sweep(sensitivity, 1, sqrt(weights), "*")
singular <- svd(sensitivity, nu = 0, nv = 0)$d
rank <- sum(singular > sqrt(.Machine$double.eps) * singular[1])
condition <- if (rank == 4L) max(singular) / min(singular) else Inf

bc <- state$bc
m <- c(center, worker_esi_takeup = worker_takeup(bc$S, bc$F, bc$base_eval, bc$prm),
       child_chip_crowdout = child_crowdout(bc, people, file.path(out, "tier1_child_coverage.csv")))
result <- spec[moment %in% names(m), .(moment, role, target, lower, upper, se, units)]
result[, `:=`(value = unname(m[moment]), delta_from_target = unname(m[moment]) - target,
              beta27_theta025 = unname(baseline[moment]))]
result[, within_band := fifelse(is.finite(lower) & is.finite(upper), value >= lower & value <= upper, NA)]
result[moment == "tebaldi_age_gradient", within_band := value > 0]
passes <- all(result[role %in% c("fit", "gate"), within_band]) && rank == 4L && offer_loss <= 1e-8
fwrite(result, file.path(out, "tier1_elasticities.csv"))
fwrite(as.data.table(J, keep.rownames = "moment"), file.path(out, "tier1_jacobian.csv"))
fwrite(as.data.table(sensitivity, keep.rownames = "moment"), file.path(out, "tier1_scaled_sensitivity.csv"))
fwrite(as.data.table(as.list(c(beta = b, theta = theta, k, loss = household_loss(center) + offer_loss))),
       file.path(out, "tier1_parameters.csv"))
writeLines(c("Scalar boundary and interval search completed at the preregistered tolerances.",
             sprintf("Local rank %d of 4. Condition number %.8g.", rank, condition),
             sprintf("Offer block loss %.12g.", offer_loss),
             sprintf("All amended Tier 1 gates clear: %s.", passes)), file.path(out, "tier1_fit_status.log"))
print(result)
if (!passes) quit(status = 2L)
