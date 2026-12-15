# v0.2.5 Tier 1 fit (docs/prereg_v025_age_beta.md, steps 1-2). Household moments: Tebaldi's seven bins on his universe
# and CommCare, both in 2026 CPI-U dollars (tier1_v025.R), shifter age cells at Tebaldi's edges with adjacent pooling.
#   MODE scalar: step 1, one beta (single = family), 1-D minimum distance over the 8 moments.
#   MODE knots:  step 2, continuous piecewise-linear beta(age), 7 knots at Tebaldi's bin midpoints (primary).
#   MODE step:   sensitivity, beta constant within Tebaldi's bins.
# Minimum distance: sum of squared standardized residuals, Tebaldi SEs from Table 3, CommCare SE 7.4468 pp. theta = 0,
# mu = 0.5 and offer_temp_mult as locked. Offer slopes are then refit to the three AFG targets at the selected beta.
# Writes OUTPUT_DIR/{trace,moments,parameters,offers}.csv, status.log and v02_literature_candidate.R; never touches the
# locked config.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/17_v025_fit.R OUTPUT_DIR MODE [SCALAR_DIR]
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R")) source(file.path("choice_model", "validation_v2", f))

args <- commandArgs(TRUE)
stopifnot(length(args) %in% 2:3)
out <- args[1]; mode <- args[2]
stopifnot(mode %in% c("scalar", "knots", "step"), !dir.exists(out))
if (mode != "scalar") stopifnot(length(args) == 3L)
dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
# Start state: the v0.2.4 L config. Once v0.2.5 L is installed, pass the v0.2.4 file (git show aa261b3:choice_model/config/v02_literature.R)
# in V025_START_CONFIG so the control and the starting overrides are unchanged.
config <- Sys.getenv("V025_START_CONFIG", "choice_model/config/v02_literature.R")
locked <- cm_params_from_config(config)
stopifnot(locked$beta_single_2021 == 58.500831016448, locked$un_debt_theta_2021 == 0, is.null(locked$beta_age_knots))
people <- readRDS(cm_base_file(file = locked$base_file))
plans <- build_plan_designs(people, locked)
firms <- readRDS(locked$synthetic_firms_file)
sched <- applicable_pct_schedules()$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
offer_spec <- spec[startsWith(moment, "offer_")]
kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
k_held <- setNames(unname(locked$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)
t_start <- Sys.time()
stamp <- function() format(Sys.time(), "%H:%M:%S")

household <- function(prm) {
  S <- setup_singles(people, prm, sched, plans)
  F <- setup_families(people, prm, sched, plans)
  e <- eval_both(S, F, prm, sched, 1)
  v025_moments(S, F, prm, sched, e)
}

# Control: locked L (CBO cells, scalar beta) at the nominal shocks reproduces step 0a's Tebaldi-universe column and the
# locked CommCare moment, so the v0.2.5 code with its switches off is the v0.2.4 model.
s0 <- fread("choice_model/output/v025_step0/step0a_tebaldi_estimand.csv")[variant == "tebaldi_universe_120"]
ctl <- local({
  S <- setup_singles(people, locked, sched, plans); F <- setup_families(people, locked, sched, plans)
  e <- eval_both(S, F, locked, sched, 1)
  v025_moments(S, F, locked, sched, e, tb_shock = 120, fhs_shock = 468)
})
ctl_tb <- max(abs(ctl[V025_TB$moment] - s0$change_percent[match(sub("tb_", "", V025_TB$moment), s0$bin)]))
ctl_cc <- abs(ctl[["commcare"]] - (-26.9998199307651))
message(sprintf("%s control: Tebaldi universe %.3g, CommCare %.3g", stamp(), ctl_tb, ctl_cc))
stopifnot(ctl_tb < 1e-8, ctl_cc < 1e-6)

base_prm <- locked
base_prm$shifter_age_cuts <- V025_CUTS
base_prm$shifter_pool_adjacent <- TRUE
make_prm <- function(x) {
  p <- base_prm
  if (mode == "scalar") {
    p$beta <- p$beta_single_2021 <- p$beta_family_2021 <- exp(x)
  } else {
    p$beta_age_knots <- V025_TB$knot
    p$beta_age_values <- exp(x)
    p$beta_age_form <- if (mode == "step") "step" else "linear"
  }
  p
}
trace <- data.table()
cache <- new.env(parent = emptyenv())
measure <- function(x) {
  key <- paste(sprintf("%.10f", x), collapse = ",")
  if (!is.null(cache[[key]])) return(cache[[key]])
  m <- household(make_prm(x))
  stopifnot(all(is.finite(m)))
  cache[[key]] <- m
  trace <<- rbind(trace, as.data.table(c(list(eval = nrow(trace) + 1L, loss = v025_loss(m)),
                                         as.list(setNames(exp(x), paste0("beta_", seq_along(x)))), as.list(m))))
  fwrite(trace, file.path(out, "trace.csv"))
  message(sprintf("%s eval %d loss %.5f  beta %s", stamp(), nrow(trace), v025_loss(m), paste(sprintf("%.2f", exp(x)), collapse = " ")))
  m
}

if (mode == "scalar") {
  opt <- optimize(function(lb) v025_loss(measure(lb)), log(c(10, 150)), tol = 1e-4)
  x <- opt$minimum
  stop_reason <- "1-D optimum"
} else {
  sc <- fread(file.path(args[3], "parameters.csv"))
  b_s <- sc$beta_1
  m_s <- unlist(fread(file.path(args[3], "moments.csv"))[, V025_TB$moment, with = FALSE])
  # Start: per-bin response elasticity in beta of about 0.5 under shifter recalibration (v0.2.1 refit trace).
  x <- log(b_s) + 2 * log(V025_TB$target / m_s)
  lo <- log(0.2 * b_s); hi <- log(5 * b_s)
  x <- pmin(pmax(x, lo + 0.05), hi - 0.05)
  resid <- function(m) v025_z(m)
  jac <- function(x, m) {
    h <- 0.03
    J <- vapply(seq_along(x), function(k) { xk <- x; xk[k] <- xk[k] + h; (resid(measure(xk)) - resid(m)) / h }, numeric(8))
    J
  }
  m <- measure(x); r <- resid(m); J <- jac(x, m); lambda <- 1e-3; stop_reason <- "iteration limit"
  for (it in 1:25) {
    step <- -solve(crossprod(J) + lambda * diag(diag(crossprod(J))), crossprod(J, r))[, 1]
    x_new <- pmin(pmax(x + step, lo), hi)
    m_new <- measure(x_new); r_new <- resid(m_new)
    if (sum(r_new^2) < sum(r^2)) {
      dx <- x_new - x; dr <- r_new - r
      J <- J + outer(drop(dr - J %*% dx), dx) / sum(dx^2)    # Broyden update
      improve <- sum(r^2) - sum(r_new^2)
      x <- x_new; m <- m_new; r <- r_new; lambda <- max(lambda / 10, 1e-6)
      message(sprintf("%s iter %d accepted, loss %.6f, max |Tebaldi gap| %.4f pp", stamp(), it, sum(r^2),
                      max(abs(m[V025_TB$moment] - V025_TB$target))))
      if (max(abs(m[V025_TB$moment] - V025_TB$target)) < 0.01 || improve < 1e-6) { stop_reason <- "converged"; break }
    } else {
      lambda <- lambda * 10
      if (lambda > 1e3) { J <- jac(x, m); lambda <- 1e-3 }
      if (it %% 8 == 0) J <- jac(x, m)
    }
  }
  if (any(x <= lo + 1e-9 | x >= hi - 1e-9)) stop_reason <- paste(stop_reason, "; KNOT AT BOUND (stop rule)")
}

prm <- make_prm(x)
m_hh <- measure(x)
# Local Jacobian at the solution in log beta (scaled by SEs) for the preregistered condition-number check.
Jfin <- if (mode == "scalar") NULL else vapply(seq_along(x), function(k) { xk <- x; xk[k] <- xk[k] + 0.02; (v025_z(measure(xk)) - v025_z(m_hh)) / 0.02 }, numeric(8))
cond <- if (is.null(Jfin)) NA_real_ else { d <- svd(Jfin, nu = 0, nv = 0)$d; max(d) / min(d) }

# Full baseline at the selected beta, AFG offer slopes refit to their targets (nonnegative), diagnostics.
message(sprintf("%s full baseline calibration", stamp()))
bc <- calibrate_baseline(people, prm, sched, plans)
m_full <- v025_moments(bc$S, bc$F, prm, sched, bc$base_eval, takeup = TRUE)
signal <- tier1_firm_signal(people, bc$S, bc$F, prm, sched, firms)
offer_at <- function(k) tier1_offer_moments(signal, setNames(k, kappa_names), firms, crosswalk)[offer_spec$moment]
offer_loss <- function(k) sum(((offer_at(k) - offer_spec$target) / offer_spec$se)^2)
o_held <- offer_at(k_held)
stopifnot(!anyNA(o_held))
fitk <- optim(k_held, offer_loss, method = "L-BFGS-B", lower = rep(0, 3), control = list(factr = 1e3, parscale = k_held))
k_new <- setNames(fitk$par, kappa_names)
o_new <- offer_at(k_new)
wt <- worker_takeup(bc$S, bc$F, bc$base_eval, prm)

moments <- as.data.table(as.list(c(m_full$m)))
fwrite(moments, file.path(out, "moments.csv"))
tab <- data.table(moment = names(V025_TARGETS), target = V025_TARGETS, se = V025_SE, household_eval = m_hh[names(V025_TARGETS)],
                  full_baseline = m_full$m[names(V025_TARGETS)])
tab[, `:=`(gap_pp = full_baseline - target, z = (full_baseline - target) / se)]
tab[match(V025_TB$moment, moment), `:=`(takeup_q = m_full$q, base_enrollment = m_full$base_enrollment)]
fwrite(tab, file.path(out, "moments_table.csv"))
fwrite(data.table(moment = offer_spec$moment, target = offer_spec$target, lower = offer_spec$lower, upper = offer_spec$upper,
                  at_held = o_held, at_refit = o_new), file.path(out, "offers.csv"))
pars <- as.data.table(as.list(c(setNames(exp(x), paste0("beta_", seq_along(x))), k_new, loss = v025_loss(m_full$m),
                               cond = cond, R0 = bc$R0, worker_esi_takeup = wt)))
if (mode != "scalar") pars[, knots := paste(V025_TB$knot, collapse = ",")]
fwrite(pars, file.path(out, "parameters.csv"))
young <- c("tb_26_31", "tb_32_37"); old <- c("tb_56_61", "tb_62_64")
w <- m_full$base_enrollment
ratio <- weighted.mean(m_full$m[young], w[young]) / weighted.mean(m_full$m[old], w[old])
writeLines(c(sprintf("Mode %s; stop: %s; %d household evaluations; %.1f min.", mode, stop_reason, nrow(trace),
                     as.numeric(difftime(Sys.time(), t_start, units = "mins"))),
             sprintf("Control (v0.2.5 code, switches off) vs step 0a and locked CommCare: %.3g, %.3g.", ctl_tb, ctl_cc),
             sprintf("beta: %s", paste(sprintf("%.4f", exp(x)), collapse = ", ")),
             sprintf("Loss (sum z^2, 8 moments) at full baseline %.6f; household eval %.6f; max |household - full| %.3g pp.",
                     v025_loss(m_full$m), v025_loss(m_hh), max(abs(m_full$m - m_hh[names(m_full$m)]))),
             sprintf("Young/old ratio %.3f (Tebaldi 2.002). Jacobian condition number %.4g (stop above 1e4).", ratio, cond),
             sprintf("Offer slopes refit: %s (held %s); offer loss %.3g -> %.3g.", paste(signif(k_new, 6), collapse = ", "),
                     paste(signif(k_held, 6), collapse = ", "), offer_loss(k_held), offer_loss(k_new)),
             sprintf("R0 %.4f. Worker ESI take-up %.4f.", bc$R0, wt)), file.path(out, "status.log"))
print(tab, digits = 6)

# Candidate config: locked overrides plus the v0.2.5 fields.
cfg <- eval(parse(config))
ov <- cfg$overrides
ov$shifter_age_cuts <- V025_CUTS
ov$shifter_pool_adjacent <- TRUE
ov$offer_kappa_size <- c(lt25 = k_new[[1]], s25_99 = k_new[[1]], s100_999 = k_new[[2]], s1000p = k_new[[3]])
if (mode == "scalar") {
  ov$beta_single_2021 <- ov$beta_family_2021 <- exp(x)
} else {
  ov$beta_single_2021 <- NULL; ov$beta_family_2021 <- NULL   # inert with knots, and refused by cm_params() (W14)
  ov$beta_age_knots <- V025_TB$knot
  ov$beta_age_values <- unname(exp(x))
  ov$beta_age_form <- if (mode == "step") "step" else "linear"
  ov$beta_family_rule <- "adult_mean"
}
cfg$overrides <- ov
dput(cfg, file.path(out, "v02_literature_candidate.R"), control = c("keepNA", "keepInteger", "niceNames", "showAttributes", "digits17"))
stopifnot(is.list(cm_params_from_config(file.path(out, "v02_literature_candidate.R"))))
message(sprintf("%s done: %s", stamp(), stop_reason))
