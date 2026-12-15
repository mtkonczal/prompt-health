# v0.2.1 Rule 2 (docs/prereg_v021_remove_cbo_fits.md): beta refit at a fixed theta, with offer_temp_mult = m_s.
# Same household search, targets, weights, gates and selection rule as 13_d89_beta_refit.R (D89, itself copied from
# D82a); theta is an argument instead of 0.025, and the D82a grid extends to 10..300 if it holds no passing beta (as in
# 10_explore_theta_map.R). Offer slopes are held at L's values and graded on their AFG bands, as D89 did.
# Runs used by the preregistration: theta = 0 (fallback, candidate v0.2.1 L), theta = 1 (sensitivity) and theta = 0.25
# (profile shape only). Profile check for criterion 1: sum of squared standardized residuals = 2 x household loss
# (two household moments); if it is <= 3.84 at theta = 0, theta = 0 lies inside the 95% interval and the joint fit is
# rejected. The gate-constrained minimum here bounds the unconstrained profile from above, so the test is conservative
# in the direction of rejecting the joint fit only when the data cannot exclude theta = 0.
# Writes OUTPUT_DIR/v02_literature_candidate.R (beta, theta and offer_temp_mult changed); never touches the locked file.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/15_v021_theta_fit.R OUTPUT_DIR THETA [CONFIG]
# CONFIG defaults to the committed L config; once v0.2.1 L is installed, pass the v0.2.0 config
# (git show v0.2.0:choice_model/config/v02_literature.R > FILE) so the start state and control are unchanged.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
if (!length(args) %in% 2:3) stop("Usage: Rscript 15_v021_theta_fit.R OUTPUT_DIR THETA [CONFIG]")
out <- args[1]
theta <- as.numeric(args[2])
stopifnot(is.finite(theta), theta >= 0, theta <= 1, !dir.exists(out))
dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
code_files <- c(sort(Sys.glob("choice_model/R/*.R")), sort(Sys.glob("choice_model/validation_v2/tier1_*.R")),
                "choice_model/validation_v2/tier1_gnl.cpp")
digest <- substr(system(paste("cat", paste(shQuote(code_files), collapse = " "), "| shasum -a 256"), intern = TRUE), 1, 64)

config <- if (length(args) == 3L) args[3] else "choice_model/config/v02_literature.R"
l_beta <- 58.0942365471909
# Rule 1 (preregistered, final): m_s = 1 - exp(-(r + delta_s) T), r = 0.122, BDS delta_s, T = 3.
m_s <- c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309)
locked <- cm_params_from_config(config)
stopifnot(locked$beta_single_2021 == l_beta, locked$un_debt_theta_2021 == 0.025, locked$un_debt_theta == 0.025,
          identical(locked$offer_temp_mult, 0.4))
defaults <- cm_params_from_config(config, un_debt_theta_2021 = theta, un_debt_theta = theta, offer_temp_mult = m_s)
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
stopifnot(sum(fitted$block == "household") == 2L)   # so sum of squared z = 2 x household loss
kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
k_held <- setNames(unname(defaults$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)

# Copied unchanged from 13_d89_beta_refit.R.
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
evaluate <- function(beta, full = FALSE, th = theta) {
  prm <- defaults
  prm$beta <- prm$beta_single_2021 <- prm$beta_family_2021 <- beta
  prm$un_debt_theta_2021 <- prm$un_debt_theta <- th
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

# Control: at theta = 0.025 and L's beta the household moments must reproduce the D89 selection (offer_temp_mult and
# the relaxed guard must not touch Tier 1).
d89 <- fread("results/validation_v2/d89_refit/tier1_elasticities.csv")
d89 <- setNames(d89$value, d89$moment)
ctl <- evaluate(l_beta, th = 0.025)
ctl_diff <- max(abs(ctl[c("commcare_any_beta", "tebaldi_overall")] - d89[c("commcare_any_beta", "tebaldi_overall")]))
message(sprintf("Control at theta 0.025, beta %.15g: max abs difference from D89 %.3g", l_beta, ctl_diff))
stopifnot(ctl_diff < 1e-8)

trace <- data.table()
live <- new.env(parent = emptyenv())
key <- function(b) sprintf("%.12g", b)
record <- function(b, m) {
  stopifnot(all(is.finite(m)))
  row <- as.data.table(c(list(theta = theta, beta = b, loss = household_loss(m), sum_z2 = 2 * household_loss(m),
                              household_pass = household_pass(m)), as.list(m)))
  trace <<- rbind(trace, row)
  fwrite(trace, file.path(out, "tier1_trace.csv"))
  live[[key(b)]] <- m
  message(sprintf("%s theta %g beta %.6f, household loss %.8f, CommCare %.6f, Tebaldi %.6f, pass %s",
                  format(Sys.time(), "%H:%M:%S"), theta, b, row$loss, m[["commcare_any_beta"]],
                  m[["tebaldi_overall"]], row$household_pass))
  m
}
measure <- function(b) {
  entry <- live[[key(b)]]
  if (!is.null(entry)) return(entry)
  record(b, evaluate(b))
}

# D89 search (lines copied), run on the D82a grid and, only if no passing beta is found, on the extended grid.
run_search <- function(grid) {
  by_grid <- vapply(grid, function(b) household_margin(measure(b)), numeric(5))
  limits <- c(min(grid), max(grid))
  for (i in seq_len(nrow(by_grid))) {
    g <- by_grid[i, ]
    limits <- c(limits, grid[g == 0])
    for (j in which(head(g, -1) * tail(g, -1) < 0)) {
      boundary <- uniroot(function(b) household_margin(measure(b))[i],
                          grid[j + 0:1], tol = 0.002, check.conv = TRUE)
      limits <- c(limits, boundary$root)
    }
  }
  limits <- sort(unique(limits))
  admissible <- vapply(seq_len(length(limits) - 1L), function(i) {
    household_pass(measure(mean(limits[i + 0:1])))
  }, logical(1))
  for (b in limits) measure(b)
  if (any(admissible)) {
    for (i in which(admissible)) optimize(function(b) household_loss(measure(b)), limits[i + 0:1], tol = 0.01)
  } else {
    optimize(function(b) household_loss(measure(b)), range(grid), tol = 0.01)
  }
}
grid0 <- sort(c(seq(35, 85, 5), 57.58087))
grid_ext <- sort(unique(c(seq(10, 30, 5), grid0, seq(90, 300, 15))))
run_search(grid0)
extended <- !nrow(trace[household_pass == TRUE])
if (extended) {
  message(sprintf("theta %g: no passing beta on the D82a grid; extending to 10..300", theta))
  run_search(grid_ext)
}
qualified <- trace[household_pass == TRUE]
if (!nrow(qualified)) {
  writeLines(c(sprintf("Code digest %s", digest), sprintf("theta %g: no beta in 10..300 passes the household gates.", theta),
               sprintf("Lowest household loss %.8g at beta %.6g.", min(trace$loss), trace[which.min(loss), beta])),
             file.path(out, "tier1_fit_status.log"))
  message("No passing beta at theta ", theta, "; that is the result for this theta.")
  quit(status = 3L)
}
best <- qualified[which.min(loss)]
b <- as.numeric(sprintf("%.15g", best$beta))
message(sprintf("Selected beta %.15g (search value %.17g)", b, best$beta))
state <- evaluate(b, full = TRUE)
if (key(b) %in% ls(live)) stopifnot(max(abs(state$m - live[[key(b)]])) < 1e-8)
offer <- function(s, k) tier1_offer_moments(s$signal, k, firms, crosswalk)
center <- c(state$m, offer(state, k_held))
offer_loss <- loss(offer(state, k_held))

# Local Jacobian in beta and the held slopes (D89 steps and scaling), plus theta for the information-only 2x2
# household (beta, theta) condition number. theta is stepped forward only (theta >= 0), step 0.01; columns scaled by
# 27 (D89 beta scale) and 1 (theta's admissible range).
m_at <- function(s, k) c(s$m, offer(s, k))
h <- 0.01 * b
db <- (m_at(evaluate(b + h, full = TRUE), k_held) - m_at(evaluate(b - h, full = TRUE), k_held)) / (2 * h)
th_step <- if (theta + 0.01 <= 1) 0.01 else -0.01
dth <- (evaluate(b, th = theta + th_step) - state$m) / th_step
derivatives <- lapply(seq_along(k_held), function(i) {
  a <- z <- k_held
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
hh <- fitted[block == "household", moment]
J2 <- cbind(beta = db[hh] * 27, theta = dth[hh] * 1) * sqrt(weights[hh])
sv2 <- svd(J2, nu = 0, nv = 0)$d
condition2 <- max(sv2) / min(sv2)

bc <- state$bc
m <- c(center, worker_esi_takeup = worker_takeup(bc$S, bc$F, bc$base_eval, bc$prm),
       child_chip_crowdout = child_crowdout(bc, people, file.path(out, "tier1_child_coverage.csv")))
result <- spec[moment %in% names(m), .(moment, role, target, lower, upper, se, units)]
result[, `:=`(value = unname(m[moment]), delta_from_target = unname(m[moment]) - target)]
result[, within_band := fifelse(is.finite(lower) & is.finite(upper), value >= lower & value <= upper, NA)]
result[moment == "tebaldi_age_gradient", within_band := value > 0]
passes <- all(result[role %in% c("fit", "gate"), within_band]) && rank == 4L && household_pass(state$m)
fwrite(result, file.path(out, "tier1_elasticities.csv"))
fwrite(as.data.table(J, keep.rownames = "moment"), file.path(out, "tier1_jacobian.csv"))
fwrite(data.table(moment = hh, d_beta = db[hh], d_theta = dth[hh]), file.path(out, "household_jacobian_beta_theta.csv"))
fwrite(as.data.table(as.list(c(theta = theta, beta = b, k_held, household_loss = household_loss(center),
                               sum_z2 = 2 * household_loss(center), offer_loss = offer_loss,
                               R0 = bc$R0))), file.path(out, "tier1_parameters.csv"))
writeLines(c(sprintf("Code digest %s", digest),
             sprintf("Control at theta 0.025, beta %.15g: max abs difference from D89 %.3g.", l_beta, ctl_diff),
             sprintf("theta %g. Selected beta %.15g; %d live evaluations; extended grid %s.", theta, b, nrow(trace), extended),
             sprintf("Household loss %.10g; sum of squared standardized residuals %.10g (criterion 1 bound 3.84).",
                     household_loss(center), 2 * household_loss(center)),
             sprintf("Local rank %d of 4. Condition number (beta and slopes) %.8g.", rank, condition),
             sprintf("Household (beta, theta) scaled condition number %.8g (information only; preregistered limit 30).", condition2),
             sprintf("Offer block loss at held slopes %.12g.", offer_loss),
             sprintf("All Tier 1 gates clear: %s.", passes)), file.path(out, "tier1_fit_status.log"))
print(result, digits = 10)

# Candidate config: the locked file with beta, both theta fields and offer_temp_mult changed.
txt <- paste(readLines(config), collapse = "\n")
subs <- list(c("beta_single_2021 = 58.0942365471909", sprintf("beta_single_2021 = %.15g", b)),
             c("beta_family_2021 = 58.0942365471909", sprintf("beta_family_2021 = %.15g", b)),
             c("un_debt_theta_2021 = 0.025", sprintf("un_debt_theta_2021 = %.15g", theta)),
             c("un_debt_theta = 0.025", sprintf("un_debt_theta = %.15g", theta)),
             c("s1000p = 0.00047538497908204)))",
               "s1000p = 0.00047538497908204), offer_temp_mult = c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309)))"))
for (s in subs) {
  stopifnot(lengths(regmatches(txt, gregexpr(s[1], txt, fixed = TRUE))) == 1L)
  txt <- sub(s[1], s[2], txt, fixed = TRUE)
}
cand_file <- file.path(out, "v02_literature_candidate.R")
writeLines(txt, cand_file)
cand <- cm_params_from_config(cand_file)
chk <- defaults; chk$beta <- chk$beta_single_2021 <- chk$beta_family_2021 <- b
stopifnot(identical(cand, chk))
message("Candidate config written: ", cand_file, "; gates clear: ", passes)
if (!passes) quit(status = 2L)
