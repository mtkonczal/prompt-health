# =============================================================================
# D72 (2026-12-06): cm_params_from_env() resolves to the frozen s14 preset (HISIM_DEFAULTS unset), not the d72 cm_params() default.
# fit_joint.R
# Joint fit of beta (price sensitivity) and theta (cost per dollar of unpaid
# medical debt for the uninsured) to CBO 61734, permanent enhanced premium
# tax credits (references/cost_estimates/2025-09_61734_*):
#   coverage: +3.5 to +3.7M insured in each year 2027-2033 (2.0M in the
#             partial first year 2026). Steady-state target 3.6M, scaled to our
#             modeled population (273.3M vs CBO's 283.0M under 65): 3.48M.
#   premiums: benchmark premiums 7.6% lower on average 2026-2035, with 2026
#             only 2.4% lower (timing); steady state about -8.2%
#             ((10 x 7.6 - 2.4) / 9). Sensitivity: -7.6%.
# The model is a 2026 static base year with fully adjusted premiums, so it is
# compared with CBO's steady-state years. This is a calibration to two CBO
# moments, not a replication test; held-out scores test it afterwards.
#
# For each (beta, theta): recalibrate singles and families at base premiums,
# solve the base pool ratio R0, then solve the premium loop with enhanced PTCs.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_joint.R
#   2021 log-utility form (session 7):
#   HISIM_UTILITY_FORM=2021 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_joint.R u2021 [betas] [thetas]
#   HISIM_UTILITY_FORM=2021 ... fit_joint.R point beta theta
# Parallel, 3 workers, one thread each (about 30-40 minutes for 16 points).
# Progress: choice_model/output/fit_joint_progress.txt
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
Sys.setenv(OMP_NUM_THREADS = "1", VECLIB_MAXIMUM_THREADS = "1")
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
prog <- file.path(root, sprintf("choice_model/output/fit_joint_progress%s.txt", Sys.getenv("HISIM_PROGRESS_TAG")))
cat(format(Sys.time()), "start\n", file = prog)

prm0 <- cm_params_from_env(); sched <- applicable_pct_schedules()
p <- readRDS(cm_base_file_from_env(root))   # v4 default: CBO population (D4) + CMS marketplace calibration; HISIM_BASE_FILE overrides
plans <- build_plan_designs(p, prm0)
# Second pass (2026-11-25 evening): beta targets the household marketplace
# response, CBO 60437's +6.9M marketplace (2025-2034 average; employer
# offer changes, which drive most of CBO's -3.5M employer decline, are not
# modeled yet); theta targets premiums -8.2%; the base loss ratio R0 is
# compared with insurers' actual 1.03 (URR PUF, 2024 experience). Coverage
# targets are unscaled: base file v3 carries CBO's population (283.4M under 65).
target <- c(marketplace_change = 6.9, premium_pct = -8.2, R0 = 1.03, uninsured_change_cbo61734 = -3.6)   # v3 = CBO population, no scaling

args <- commandArgs(trailingOnly = TRUE)
grid <- if (length(args) && args[1] == "point") {
  data.table(beta = as.numeric(args[2]), theta = as.numeric(args[3]),
             spend_scale = if (length(args) >= 4) as.numeric(args[4]) else prm0$spend_scale)   # was 1 before session 6
} else if (length(args) && args[1] == "pairs") {
  # Session 9: explicit (beta, theta) pairs: pairs b1,b2,... t1,t2,...
  data.table(beta = as.numeric(strsplit(args[2], ",")[[1]]), theta = as.numeric(strsplit(args[3], ",")[[1]]),
             spend_scale = prm0$spend_scale)
} else if (length(args) && args[1] == "session5") {
  CJ(beta = c(1.1e-3, 1.5e-3), theta = c(0.03, 0.06, 0.10), spend_scale = c(1, 1 / 1.1253))   # second pass on v3
} else if (length(args) && args[1] == "u2021") {
  # Session 7: CBO's 2021 expected log utility (run with HISIM_UTILITY_FORM=2021).
  # beta is now the logit scale on log utility (about the 2019 beta x
  # consumption), so it is re-gridded; theta (debt cost inside the log) too.
  # Optional args 2 and 3: comma-separated beta and theta values.
  if (prm0$utility_form != "2021") stop("u2021 grid needs HISIM_UTILITY_FORM=2021", call. = FALSE)
  bv <- if (length(args) >= 2) as.numeric(strsplit(args[2], ",")[[1]]) else c(15, 25, 40)
  tv <- if (length(args) >= 3) as.numeric(strsplit(args[3], ",")[[1]]) else c(0.04, 0.08, 0.14)
  CJ(beta = bv, theta = tv, spend_scale = prm0$spend_scale)
} else CJ(beta = c(4.5e-4, 6.5e-4, 9e-4), theta = c(0.05, 0.08, 0.11, 0.14), spend_scale = 1 / 1.1253)
# Session 6 (base file v4, CMS-calibrated marketplace): spend_scale held at
# the owner's choice (1 / 1.1253). Selection rule: closest to CBO 61734's
# steady-state coverage (-3.6M uninsured) and premiums (-8.2%); the
# marketplace gain is reported against CBO 60437's +6.9M but not targeted,
# since that figure includes employer-offer switching the model lacks.
if (!"spend_scale" %in% names(grid)) grid[, spend_scale := prm0$spend_scale]

run_point <- function(k) {
  g <- grid[k]; t1 <- Sys.time()
  prm <- prm0; prm$beta <- g$beta; prm$un_debt_theta <- g$theta; prm$spend_scale <- g$spend_scale
  plans <- build_plan_designs(p, prm)      # plan AVs depend on the spending level (reporting only)
  res <- tryCatch({
    S <- setup_singles(p, prm, sched$current_law_2026, plans)
    F <- setup_families(p, prm, sched$current_law_2026, plans)
    b <- eval_both(S, F, prm, sched$current_law_2026, 1)
    st <- eval_both(S, F, prm, sched$enhanced, 1)
    lp <- solve_premiums(S, F, prm, sched$enhanced, b$R, verbose = FALSE, base = b)   # base: needed by silver-only loading (session 11); unused otherwise
    un <- function(e) sum(e$s_enr[group == "UN", predicted]) + sum(e$f_enr[group == "UN", predicted])
    mk <- function(e) sum(e$s_enr[group == "MKT", predicted]) + sum(e$f_enr[group == "MKT", predicted])
    es <- function(e) sum(e$s_enr[group == "ESI", predicted]) + sum(e$f_enr[group == "ESI", predicted])
    data.table(ok = TRUE, R0 = b$R, phi = lp$phi, premium_pct = 100 * (lp$phi - 1), loop_iter = lp$iterations,
               uninsured_change = un(lp) - un(b), uninsured_change_static = un(st) - un(b),
               marketplace_change = mk(lp) - mk(b), esi_change = es(lp) - es(b),
               fam_calib_iter = F$cal$iterations,
               phi_std = if (is.null(lp$phi_std)) NA_real_ else lp$phi_std,
               csr_load = if (is.null(lp$csr_load)) NA_real_ else lp$csr_load)
  }, error = function(e) data.table(ok = FALSE, error = conditionMessage(e)))
  secs <- as.numeric(difftime(Sys.time(), t1, units = "secs"))
  cat(sprintf("%s point %d/%d beta %.3g theta %.2f scale %.3f: %s, marketplace %+.2fM, uninsured %+.2fM, premiums %+.2f%%, R0 %.3f, %.0f s\n",
              format(Sys.time()), k, nrow(grid), g$beta, g$theta, g$spend_scale, if (isTRUE(res$ok)) "ok" else paste("FAILED", res$error),
              if (isTRUE(res$ok)) res$marketplace_change else NA, if (isTRUE(res$ok)) res$uninsured_change else NA,
              if (isTRUE(res$ok)) res$premium_pct else NA, if (isTRUE(res$ok)) res$R0 else NA, secs),
      file = prog, append = TRUE)
  cbind(g, utility_form = prm0$utility_form, res, seconds = secs)
}

t0 <- Sys.time()
out <- rbindlist(parallel::mclapply(seq_len(nrow(grid)), run_point, mc.cores = min(3L, nrow(grid)), mc.preschedule = FALSE), fill = TRUE)
cat(sprintf("Done in %.1f minutes\n", as.numeric(difftime(Sys.time(), t0, units = "mins"))))
print(out, digits = 4)
out[, `:=`(debt_full_fpl = prm0$un_debt_full_fpl, real_plans = isTRUE(prm0$real_plans), silver_load = isTRUE(prm0$silver_load),
           un_wealth = isTRUE(prm0$un_wealth), theta_w_cut = prm0$un_w_theta_cut, theta_w_low = prm0$un_w_theta_low)]
fn <- file.path(root, sprintf("choice_model/output/fit_joint_%s%s%s%s.csv", if (nrow(grid) == 1) "point_" else "grid_",
                               if (prm0$utility_form == "2021") "u2021_" else "", stamp,
                               if (prm0$un_debt_full_fpl != 400) sprintf("_debtfull%g", prm0$un_debt_full_fpl) else "",
                               if (isTRUE(prm0$real_plans)) paste0("_real", paste(prm0$real_plan_parts, collapse = "")) else "",
                               if (isTRUE(prm0$silver_load)) "_silverload" else "",
                               if (isTRUE(prm0$un_wealth)) sprintf("_w%g_%g", prm0$un_w_theta_cut, prm0$un_w_theta_low) else "",
                               Sys.getenv("HISIM_PROGRESS_TAG")))
fwrite(out, fn)
cat("Wrote", fn, "\nTargets:", paste(names(target), round(target, 3), collapse = ", "), "\n")
