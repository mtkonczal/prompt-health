# =============================================================================
# choice_model/validation_v2/22_v0315_fit.R
# v0.3.15 candidate refit to the v0.3 literature targets (docs/prereg_v0315_refit.md).
# Reuses the solver, moments and stop rules of 20_v03_fit.R; only the model settings differ.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/22_v0315_fit.R check|b30|inf|b100 OUT_DIR
#   check  moments and kappas at the locked parameters; no fit
#   b30    clear fixes, 30% rule kept      inf    clear fixes, no cutoff
#   b100   clear fixes, a plan cannot cost all of income (the candidate; see the amendment)
# =============================================================================
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
a <- commandArgs(TRUE); stopifnot(length(a) == 2L, a[1] %in% c("check", "b30", "inf", "b100"))
arm <- a[1]; out <- a[2]; dir.create(out, recursive = TRUE, showWarnings = FALSE)

# Run the set-up and helpers of 20_v03_fit.R (everything above its first ladder rung). Its writes go to `scratch`.
src <- readLines("choice_model/validation_v2/20_v03_fit.R")
stop_at <- grep("^# ---- Helper: record one ladder rung", src); stopifnot(length(stop_at) == 1L)
scratch <- file.path(tempdir(), "v03"); dir.create(scratch)
src <- sub('^out_dir <- .*', 'out_dir <- scratch', src[seq_len(stop_at - 1L)])
src <- sub('^args <- commandArgs.*', 'args <- "ladder"', src)
eval(parse(text = src))
people_ref <- people

cfg_in <- "choice_model/config/v0315_fast.R"
# fam_imputed_offer_real stays TRUE: most imputed offers belong to a spouse the model holds constant (docs/prereg_v0315_refit.md, second amendment).
sw <- list(fam_split_dedupe = TRUE, ledger_liab_once = TRUE)
if (arm == "check") sw <- list()
if (arm == "inf") sw$budget_frac <- Inf
if (arm == "b100") sw$budget_frac <- 1
prm <- do.call(cm_params_from_config, c(list(cfg_in), sw))
k0 <- setNames(unname(prm$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)
x0 <- c(log(prm$beta_age_values), prm$beta_fpl_eta)
skel <- build_rung_skeleton(prm)
moments_dt <- function(m, label) data.table(arm = arm, at = label, moment = names(v03_targets(frozen_ref)), target = unname(v03_targets(frozen_ref)),
  se = unname(v03_se(frozen_ref)), model = unname(m[names(v03_targets(frozen_ref))]))[, z := (model - target) / se][]
m_old <- eval_hh_fast(skel, prm, frozen_ref, with_inc = TRUE)
tab <- moments_dt(m_old, "locked v0.3.10 parameters")

if (arm == "check") {
  locked <- fread("results/validation_v2/v03_fit/moments_table.csv")
  d_m <- max(abs(tab$model - locked$v03[match(tab$moment, locked$moment)]))
  bc <- calibrate_baseline(people, prm, cl26, skel$plans)
  kf <- tier1_fit_kappa(people, bc$S, bc$F, prm, cl26, firms, crosswalk, offer_spec, k0, mode = "holders_drop")
  cat(sprintf("largest moment difference %.2e; largest relative kappa difference %.2e\n", d_m, max(abs(kf$kappa / k0 - 1))))
  fwrite(tab, file.path(out, "moments_check.csv")); print(tab)
  stopifnot(d_m < 1e-6, max(abs(kf$kappa / k0 - 1)) < 1e-3); quit(status = 0L)
}

fit <- fit_hh_params(skel, prm, x0, lo = c(rep(log(5), 7), -0.5), hi = c(rep(log(150), 7), 1.5), frozen_ref, fit_eta = TRUE,
                     trace_file = file.path(out, paste0("trace_", arm, ".csv")))
bc <- calibrate_baseline(people, fit$prm, cl26, skel$plans)
mf <- v03_moments(bc$S, bc$F, fit$prm, cl26, bc$base_eval, frozen_ref, takeup = TRUE)
kf <- tier1_fit_kappa(people, bc$S, bc$F, fit$prm, cl26, firms, crosswalk, offer_spec, k0, mode = "holders_drop")
# L-BFGS-B can end with a line-search code when it starts almost at the answer. One restart from there; the gate below still needs code 0.
if (kf$convergence != 0L) {
  k1 <- kf$kappa; kf <- tier1_fit_kappa(people, bc$S, bc$F, fit$prm, cl26, firms, crosswalk, offer_spec, k1, mode = "holders_drop")
  cat(sprintf("kappa restart: code %d, largest relative change %.1e\n", kf$convergence, max(abs(kf$kappa / k1 - 1))))
}
tab <- rbind(tab, moments_dt(mf$m, "refit")); fwrite(tab, file.path(out, paste0("moments_", arm, ".csv")))
offers <- data.table(arm = arm, moment = offer_spec$moment, target = offer_spec$target, se = offer_spec$se, model = unname(kf$moments[offer_spec$moment]))
fwrite(offers, file.path(out, paste0("offers_", arm, ".csv")))
b <- exp(fit$x[1:7]); z <- v03_z(mf$m, frozen_ref); thin <- v03_thin_mkt_share(bc$S, bc$F, fit$prm)
gates <- c(solver = fit$stop_reason %in% c("converged", "converged_tol") && identical(kf$convergence, 0L),
  age_targets = max(abs(mf$m[V025_TB$moment] - V025_TB$target)) < 0.02, income_slope = abs(z[["tb_inc_slope"]]) < 0.5, commcare = abs(z[["commcare"]]) < 2,
  offers = max(abs(offers$model / offers$target - 1)) < 1e-4, bounds = !fit$on_bound && min(b) > 5 && max(b) < 150 && fit$x[8] > -0.5 && fit$x[8] < 1.5 && min(kf$kappa) > 0,
  jacobian = is.finite(fit$cond) && fit$cond < 1e4, thin_cells = all(thin < 0.10), fast_equals_full = max(abs(mf$m - fit$moments[names(mf$m)])) < 1e-8)
par <- data.table(arm = arm, parameter = c(paste0("beta_", V025_TB$knot), "eta", kappa_names), locked = c(exp(x0[1:7]), x0[8], k0), refit = c(b, fit$x[8], kf$kappa))
par[, pct_change := 100 * (refit / locked - 1)]
fwrite(par, file.path(out, paste0("parameters_", arm, ".csv")))
fwrite(data.table(arm = arm, gate = names(gates), pass = unname(gates)), file.path(out, paste0("gates_", arm, ".csv")))
print(tab); print(offers); print(par); print(gates); cat("stop:", fit$stop_reason, " evals:", fit$n_eval, " cond:", fit$cond, "\n")
if (!all(gates)) stop("Stop rule failed: ", paste(names(gates)[!gates], collapse = ", "))
kap <- c(lt25 = kf$kappa[[1]], s25_99 = kf$kappa[[1]], s100_999 = kf$kappa[[2]], s1000p = kf$kappa[[3]])
dput(c(sw, list(beta_age_values = unname(b), beta_fpl_eta = unname(fit$x[8]), offer_kappa_size = kap)), file.path(out, paste0("overrides_", arm, ".R")),
     control = c("keepNA", "keepInteger", "niceNames", "showAttributes", "digits17"))
