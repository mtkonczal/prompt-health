# v0.2.5 preregistered sensitivities (docs/prereg_v025_age_beta.md item 3-4; docs/v025_decisions.md W13). Reported, never
# selected. Same household moments, weights and cells as the primary fit (17_v025_fit.R); offer slopes held at v0.2.5 L.
#   MODE step:       beta constant within Tebaldi's seven bins (7 parameters, refit).
#   MODE monotone:   seven knots constrained non-increasing in age (7 parameters, refit).
#   MODE quadratic:  ln beta(a) = c0 + c1 (a - 45) + c2 (a - 45)^2 on ages 26..64, flat outside (3 parameters, refit).
#   MODE rules:      no refit; at the primary knots, the oldest-adult family rule, and CommCare under a FY2011 CPI-U basis.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/18_v025_sensitivities.R OUTPUT_DIR MODE PRIMARY_DIR
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_gnl.R", "tier1_v025.R")) source(file.path("choice_model", "validation_v2", f))
args <- commandArgs(TRUE)
stopifnot(length(args) == 3L)
out <- args[1]; mode <- args[2]; primary_dir <- args[3]
stopifnot(mode %in% c("step", "monotone", "quadratic", "rules"), !dir.exists(out))
dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
L <- cm_params_from_config("choice_model/config/v02_literature.R")
stopifnot(!is.null(L$beta_age_knots))
pri <- fread(file.path(primary_dir, "parameters.csv"))
b_pri <- unlist(pri[, paste0("beta_", 1:7), with = FALSE])
stopifnot(max(abs(b_pri - L$beta_age_values)) < 1e-6)   # primary run = installed L
people <- readRDS(cm_base_file(file = L$base_file))
plans <- build_plan_designs(people, L)
sched <- applicable_pct_schedules()$current_law_2026
stamp <- function() format(Sys.time(), "%H:%M:%S")
household <- function(p, ...) {
  S <- setup_singles(people, p, sched, plans); F <- setup_families(people, p, sched, plans)
  e <- eval_both(S, F, p, sched, 1)
  v025_moments(S, F, p, sched, e, ...)
}
young <- c("tb_26_31", "tb_32_37"); old <- c("tb_56_61", "tb_62_64")

if (mode == "rules") {
  base <- household(L, takeup = TRUE)
  p2 <- L; p2$beta_family_rule <- "oldest_adult"
  m2 <- household(p2)
  # FHS charge at the MA FY2011 (Jul 2010 - Jun 2011) CPI-U average instead of the 2011 annual average (W10).
  fy <- mean(c(218.011, 218.312, 218.439, 218.711, 218.803, 219.179, 220.223, 221.309, 223.467, 224.906, 225.964, 225.722))
  m3 <- household(L, fhs_shock = 468 * V025_CPI_2026H1 / fy)
  w <- base$base_enrollment
  rt <- function(m) weighted.mean(m[young], w[young]) / weighted.mean(m[old], w[old])
  res <- data.table(moment = names(V025_TARGETS), target = V025_TARGETS, primary = base$m[names(V025_TARGETS)],
                    oldest_adult_rule = m2[names(V025_TARGETS)], fhs_fy2011_cpi = m3[names(V025_TARGETS)])
  fwrite(res, file.path(out, "rules.csv"))
  writeLines(c(sprintf("Primary loss %.4f ratio %.3f; oldest-adult loss %.4f ratio %.3f; FY2011 CPI CommCare %.3f (primary %.3f, FY index %.3f).",
                       v025_loss(base$m), rt(base$m), v025_loss(m2), rt(m2), m3[["commcare"]], base$m[["commcare"]], fy)),
             file.path(out, "status.log"))
  print(res, digits = 5); quit(save = "no")
}

ages <- 26:64
to_prm <- function(x) {
  p <- L
  if (mode == "step") { p$beta_age_values <- exp(x); p$beta_age_form <- "step" }
  if (mode == "monotone") p$beta_age_values <- exp(x[1] - cumsum(c(0, exp(x[-1]))))
  if (mode == "quadratic") { u <- (ages - 45) / 10; p$beta_age_knots <- ages; p$beta_age_values <- exp(x[1] + x[2] * u + x[3] * u^2) }
  p
}
x <- switch(mode,
  step = log(b_pri),
  monotone = { iso <- rev(cummax(rev(b_pri)))   # start: primary knots pushed to the nearest non-increasing profile from above
               iso <- pmax(iso, rev(cummin(rev(iso)))); d <- pmax(-diff(log(iso)), 1e-3); c(log(iso[1]), log(d)) },
  quadratic = { u <- (V025_TB$knot - 45) / 10; unname(coef(lm(log(b_pri) ~ u + I(u^2)))) })
trace <- data.table(); cache <- new.env(parent = emptyenv())
measure <- function(x) {
  key <- paste(sprintf("%.10f", x), collapse = ",")
  if (!is.null(cache[[key]])) return(cache[[key]])
  # A candidate the solver cannot evaluate (scale underflow, shifter calibration failure) is a rejected step, not a crash.
  m <- tryCatch(household(to_prm(x)), error = function(e) { message("  rejected: ", conditionMessage(e)); setNames(rep(1e6, length(V025_TARGETS)), names(V025_TARGETS)) })
  cache[[key]] <- m
  trace <<- rbind(trace, as.data.table(c(list(eval = nrow(trace) + 1L, loss = v025_loss(m)), as.list(setNames(x, paste0("x", seq_along(x)))), as.list(m))))
  fwrite(trace, file.path(out, "trace.csv"))
  message(sprintf("%s eval %d loss %.5f", stamp(), nrow(trace), v025_loss(m)))
  m
}
jac <- function(x, m) vapply(seq_along(x), function(k) { xk <- x; xk[k] <- xk[k] + 0.03; (v025_z(measure(xk)) - v025_z(m)) / 0.03 }, numeric(8))
m <- measure(x); r <- v025_z(m); J <- jac(x, m); lambda <- 1e-3
for (it in 1:25) {
  step <- -solve(crossprod(J) + lambda * diag(diag(crossprod(J)) + 1e-12), crossprod(J, r))[, 1]
  if (max(abs(step)) > 0.25) step <- step * 0.25 / max(abs(step))   # trust region in log units
  x_new <- x + step; m_new <- measure(x_new); r_new <- v025_z(m_new)
  if (sum(r_new^2) < sum(r^2)) {
    dx <- x_new - x; J <- J + outer(drop((r_new - r) - J %*% dx), dx) / sum(dx^2)
    improve <- sum(r^2) - sum(r_new^2); x <- x_new; m <- m_new; r <- r_new; lambda <- max(lambda / 10, 1e-6)
    message(sprintf("%s iter %d loss %.6f", stamp(), it, sum(r^2)))
    if (improve < 1e-4 * max(1, sum(r^2)) || sum(r^2) < 0.2) break
  } else {
    lambda <- lambda * 10
    if (lambda > 1e3) { J <- jac(x, m); lambda <- 1e-3 }
  }
}
p <- to_prm(x)
full <- household(p, takeup = TRUE)
w <- full$base_enrollment
res <- data.table(moment = names(V025_TARGETS), target = V025_TARGETS, se = V025_SE, value = full$m[names(V025_TARGETS)])
res[, z := (value - target) / se]
fwrite(res, file.path(out, "moments.csv"))
fwrite(data.table(age = 26:64, beta = cm_beta_age(26:64, p, NA_real_), beta_primary = cm_beta_age(26:64, L, NA_real_)), file.path(out, "beta_profile.csv"))
writeLines(c(sprintf("Mode %s; %d evaluations; loss %.5f (primary %.5f); young/old ratio %.3f.", mode, nrow(trace), v025_loss(full$m),
                     pri$loss, weighted.mean(full$m[young], w[young]) / weighted.mean(full$m[old], w[old])),
             sprintf("Max |Tebaldi gap| %.4f pp; CommCare %.3f.", max(abs(full$m[V025_TB$moment] - V025_TB$target)), full$m[["commcare"]]),
             sprintf("beta at knots: %s", paste(sprintf("%.2f", cm_beta_age(V025_TB$knot, p, NA_real_)), collapse = ", "))),
           file.path(out, "status.log"))
print(res, digits = 5)
