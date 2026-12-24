# =============================================================================
# fit.R: recalibrate the household and employer settings to the published estimates in moments.R.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/calibration/fit.R check          about 2 minutes: how well the current settings fit
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/calibration/fit.R fit OUT_DIR    refit; writes tables and new_settings.R to OUT_DIR
# Eight household parameters (price sensitivity at seven ages and how it varies with income) are fit to nine moments, then three employer
# slopes to three offer elasticities. Nothing here uses CBO, Urban or RAND. A refit changes results: it needs the project owner's approval and a
# CHANGELOG entry (AGENTS.md). new_settings.R holds only the three fitted settings: put
# those values into choice_model/settings.R by hand, and leave the rest of that file alone.
# =============================================================================
suppressPackageStartupMessages({library(data.table); library(Matrix)}); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/calibration/moments.R"); source("choice_model/calibration/gnl_kernel.R"); stopifnot(use_gnl_kernel())
a <- commandArgs(TRUE); stopifnot(length(a) >= 1L, a[1] %in% c("check", "fit"), a[1] == "check" || length(a) == 2L)
prm <- cm_params(); people <- readRDS(cm_base_file(file = prm$base_file)); firms <- readRDS(prm$synthetic_firms_file)
cl26 <- applicable_pct_schedules()$current_law_2026; crosswalk <- lit_offer_crosswalk()
offer_spec <- fread("choice_model/calibration/offer_targets.csv")
stamp <- function() format(Sys.time(), "%H:%M:%S")

# ---- Household fit: damped Gauss-Newton with Broyden updates ----
fit_setup <- function(prm_base) {
  plans <- build_plan_designs(people, prm_base)
  S0 <- setup_singles(people, prm_base, cl26, plans)
  F0 <- setup_families(people, prm_base, cl26, plans)
  list(plans = plans, S0 = S0, F0 = F0)
}

fit_moments <- function(skel, prm, ref, with_inc = TRUE) {
  S <- skel$S0; F <- skel$F0
  V0s <- cm_base_utility(S$d, prm, S$prem0, S$mom)
  S$cal <- cm_calibrate(S$d, V0s, S$A0, prm, verbose = FALSE)
  V0f <- fm_base_utility(F$fam, prm, F$prem0, F$mom)
  od <- if (isTRUE(prm$fam_ecd_shifter)) fm_obs_dual(F$fam$mem) else NULL
  F$cal <- calibrate_member_shifters(F$fam, V0f, F$A0, F$tc, F$probs, prm, obs_idx = F$oa$idx, verbose = FALSE, obs_dual = od)
  e <- eval_both(S, F, prm, cl26, 1)
  if (with_inc) lit_moments(S, F, prm, cl26, e, ref) else lit_age_moments(S, F, prm, cl26, e)
}

# ---- Damped Gauss-Newton / LM solver with Broyden updates ----
fit_hh_params <- function(skel, prm_template, x_init, lo, hi, ref, fit_eta = TRUE,
                          max_iter = 25L, trace_file = NULL) {
  make_prm <- function(x) {
    p <- prm_template
    p$beta_age_knots <- LIT_TB$knot
    p$beta_age_values <- unname(exp(x[1:7]))
    p$beta_age_form <- "linear"
    p$beta_family_rule <- "adult_mean"
    p$beta_fpl_eta <- if (fit_eta) unname(x[8]) else 0
    p
  }
  resid <- function(m) lit_z(m, ref)
  loss_of <- function(m) sum(resid(m)^2)
  n_m <- if (fit_eta) 9L else 8L
  n_p <- length(x_init)
  step_h <- if (fit_eta) c(rep(0.03, 7L), 0.03) else rep(0.03, 7L)

  trace <- data.table()
  cache <- new.env(parent = emptyenv())
  measure <- function(x) {
    key <- paste(sprintf("%.10f", x), collapse = ",")
    if (!is.null(cache[[key]])) return(cache[[key]])
    m <- fit_moments(skel, make_prm(x), ref, with_inc = fit_eta)
    stopifnot(all(is.finite(m)))
    cache[[key]] <- m
    rec <- c(list(eval = nrow(trace) + 1L, loss = loss_of(m)),
             as.list(setNames(exp(x[1:7]), paste0("beta_", 1:7))),
             if (fit_eta) list(eta = x[8]) else list(),
             as.list(m))
    trace <<- rbind(trace, as.data.table(rec))
    if (!is.null(trace_file)) fwrite(trace, trace_file)
    message(sprintf("  [%s] eval %2d loss=%.5f beta=%s%s",
                    stamp(), nrow(trace), loss_of(m),
                    paste(sprintf("%.2f", exp(x[1:7])), collapse = ","),
                    if (fit_eta) sprintf(" eta=%.4f inc=%.4f", x[8], m[["tb_inc_slope"]]) else ""))
    m
  }

  jac <- function(x, m, h_vec = step_h) {
    vapply(seq_len(n_p), function(k) {
      xk <- x; xk[k] <- xk[k] + h_vec[k]
      (resid(measure(xk)) - resid(m)) / h_vec[k]
    }, numeric(n_m))
  }

  x <- pmin(pmax(x_init, lo + 1e-4), hi - 1e-4)
  m <- measure(x); r <- resid(m); J <- jac(x, m)
  lambda <- 1e-3; stop_reason <- "iteration_limit"

  for (it in seq_len(max_iter)) {
    JtJ <- crossprod(J)
    d_jtj <- pmax(diag(JtJ), 1e-6)
    step <- tryCatch(-solve(JtJ + lambda * diag(d_jtj), crossprod(J, r))[, 1], error = function(e) rep(0, n_p))
    # Cap per-iteration step size for stability
    max_s <- if (fit_eta) c(rep(0.5, 7L), 0.4) else rep(0.5, 7L)
    sc <- max(abs(step) / max_s)
    if (sc > 1) step <- step / sc
    x_new <- pmin(pmax(x + step, lo), hi)
    m_new <- measure(x_new); r_new <- resid(m_new)
    if (sum(r_new^2) < sum(r^2)) {
      dx <- x_new - x; dr <- r_new - r
      if (sum(dx^2) > 1e-16) J <- J + outer(drop(dr - J %*% dx), dx) / sum(dx^2)
      improve <- sum(r^2) - sum(r_new^2)
      x <- x_new; m <- m_new; r <- r_new
      lambda <- max(lambda / 10, 1e-6)
      tb_gap <- max(abs(m[LIT_TB$moment] - LIT_TB$target))
      inc_z <- if (fit_eta) abs(lit_z(m, ref)[["tb_inc_slope"]]) else 0
      message(sprintf("  [%s] iter %2d ACC loss=%.6f max|tb_gap|=%.4f pp%s",
                      stamp(), it, sum(r^2), tb_gap,
                      if (fit_eta) sprintf(" |inc_z|=%.4f", inc_z) else ""))
      if (tb_gap < 0.01 && inc_z < 0.05) { stop_reason <- "converged"; break }
      if (improve < 1e-6 && tb_gap < 0.02 && inc_z < 0.15) { stop_reason <- "converged_tol"; break }
    } else {
      lambda <- lambda * 10
      if (lambda > 1e3) { J <- jac(x, m); lambda <- 1e-3 }
      if (it %% 6L == 0L) J <- jac(x, m)
    }
  }
  on_bound <- any(x <= lo + 1e-6 | x >= hi - 1e-6)
  if (on_bound) stop_reason <- paste0(stop_reason, ";ON_BOUND")

  # Exact finite-difference Jacobian at solution
  h_fin <- rep(0.02, n_p)
  Jfin <- jac(x, m, h_vec = h_fin)
  sv <- svd(Jfin, nu = 0, nv = 0)$d
  cond <- max(sv) / min(sv)
  cov_p <- tryCatch(solve(crossprod(Jfin)), error = function(e) matrix(NA_real_, n_p, n_p))
  corr_p <- tryCatch(stats::cov2cor(cov_p), error = function(e) matrix(NA_real_, n_p, n_p))
  pnames <- c(paste0("log_beta_", 1:7), if (fit_eta) "eta")
  rownames(corr_p) <- colnames(corr_p) <- pnames
  rownames(Jfin) <- names(resid(m)); colnames(Jfin) <- pnames

  list(x = x, prm = make_prm(x), moments = m, loss = sum(r^2), stop_reason = stop_reason,
       on_bound = on_bound, cond = cond, J = Jfin, corr = corr_p, n_eval = nrow(trace))
}

skel <- fit_setup(prm); bc <- calibrate_baseline(people, prm, cl26, skel$plans); ref <- lit_income_sample(bc$S, bc$F, bc$base_eval)
moments_table <- function(m, k) rbind(data.table(moment = names(lit_targets(ref)), target = unname(lit_targets(ref)), se = unname(lit_se(ref)), model = unname(m[names(lit_targets(ref))])),
                                      offer_spec[, .(moment, target, se, model = unname(k[moment]))])[, z := (model - target) / se][]
if (a[1] == "check") {
  bc$p_file <- cm_base_file(file = prm$base_file); m <- literature_moments(bc); tab <- moments_table(m, m); print(tab, digits = 5)
  fast <- fit_moments(skel, prm, ref); stopifnot(max(abs(fast - m[names(fast)])) < 1e-8)   # the fit's shortcut equals the full calculation
  cat(sprintf("Largest miss: %.2f standard errors\n", tab[, max(abs(z))])); quit(save = "no", status = as.integer(tab[, max(abs(z))] > 0.5))
}

out <- a[2]; dir.create(out, recursive = TRUE, showWarnings = FALSE); x0 <- c(log(prm$beta_age_values), prm$beta_fpl_eta)
fit <- fit_hh_params(skel, prm, x0, lo = c(rep(log(5), 7), -0.5), hi = c(rep(log(150), 7), 1.5), ref, trace_file = file.path(out, "trace.csv"))
bc <- calibrate_baseline(people, fit$prm, cl26, skel$plans); m <- lit_moments(bc$S, bc$F, fit$prm, cl26, bc$base_eval, ref)
kf <- lit_fit_kappa(people, bc$S, bc$F, fit$prm, cl26, firms, crosswalk, offer_spec, lit_kappa(prm))
tab <- moments_table(m, kf$moments); b <- exp(fit$x[1:7]); z <- lit_z(m, ref); offers <- tab[moment %in% offer_spec$moment]
gates <- c(solver = fit$stop_reason %in% c("converged", "converged_tol") && identical(kf$convergence, 0L),
  age_targets = max(abs(m[LIT_TB$moment] - LIT_TB$target)) < 0.02, income_slope = abs(z[["tb_inc_slope"]]) < 0.5, commcare = abs(z[["commcare"]]) < 2,
  offers = max(abs(offers$model / offers$target - 1)) < 1e-4, bounds = !fit$on_bound && min(b) > 5 && max(b) < 150 && fit$x[8] > -0.5 && fit$x[8] < 1.5 && min(kf$kappa) > 0,
  jacobian = is.finite(fit$cond) && fit$cond < 1e4, thin_cells = all(lit_pooled_share(bc$S, bc$F, fit$prm) < 0.10), fast_equals_full = max(abs(m - fit$moments[names(m)])) < 1e-8)
par <- data.table(parameter = c(paste0("beta_", LIT_TB$knot), "eta", names(kf$kappa)), now = c(exp(x0[1:7]), x0[8], lit_kappa(prm)), refit = c(b, fit$x[8], kf$kappa))[, pct_change := 100 * (refit / now - 1)][]
fwrite(tab, file.path(out, "moments.csv")); fwrite(par, file.path(out, "parameters.csv")); fwrite(data.table(gate = names(gates), pass = unname(gates)), file.path(out, "gates.csv"))
print(tab, digits = 5); print(par, digits = 5); print(gates); cat("stop:", fit$stop_reason, " evaluations:", fit$n_eval, "\n")
if (!all(gates)) stop("Don't use this fit. It fails: ", paste(names(gates)[!gates], collapse = ", "), call. = FALSE)
dput(list(beta_age_values = unname(b), beta_fpl_eta = unname(fit$x[8]), offer_kappa_size = c(lt25 = kf$kappa[[1]], s25_99 = kf$kappa[[1]], s100_999 = kf$kappa[[2]], s1000p = kf$kappa[[3]])),
     file.path(out, "new_settings.R"), control = c("keepNA", "keepInteger", "niceNames", "showAttributes", "digits17"))
