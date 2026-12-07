# =============================================================================
# D72 (2026-12-06): cm_params_from_env() resolves to the frozen s14 preset (HISIM_DEFAULTS unset), not the d72 cm_params() default.
# fit_offers.R
# Employer offer response (R/11_employer_offers.R): consistency check,
# profile, and calibration of kappa to CBO 60437 (permanent enhanced credits,
# 2025-2034 average): employment-based coverage -3.5M, "driven primarily by a
# reduction in offers". Held-out comparisons from the same letter: insured
# +3.4M, marketplace +6.9M, Medicaid/CHIP +0.5M, outside marketplace -0.5M.
# Defaults: base file v4, 2019 form, P2 (beta 6.5e-4, theta 0.08), spend_scale
# 1/1.1253.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_offers.R profile 3e-4
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_offers.R fit [target_esi [kappa_lo kappa_hi]]
#   ... fit_offers.R points 1e-4 3e-4 6e-4     (several kappas, one row each)
# Session 11 (joint refit): HISIM_FIT_BETA and HISIM_FIT_THETA override the
# default beta and theta (household utility is recalibrated at them);
# HISIM_PROGRESS_TAG suffixes the progress file and output names.
# Progress: choice_model/output/fit_offers_progress<tag>.txt
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) args[1] else "profile"
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
ptag <- Sys.getenv("HISIM_PROGRESS_TAG")
prog <- file.path(root, sprintf("choice_model/output/fit_offers_progress%s.txt", ptag))
logp <- function(...) { msg <- sprintf(...); cat(format(Sys.time(), "%H:%M:%S"), msg, "\n", file = prog, append = TRUE); cat(msg, "\n") }
cat(format(Sys.time()), "start", mode, paste(args[-1], collapse = " "), "\n", file = prog)

prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
if (nzchar(Sys.getenv("HISIM_FIT_BETA"))) prm$beta <- as.numeric(Sys.getenv("HISIM_FIT_BETA"))
if (nzchar(Sys.getenv("HISIM_FIT_THETA"))) prm$un_debt_theta <- as.numeric(Sys.getenv("HISIM_FIT_THETA"))
logp("beta %.4g, theta %.4f, spend_scale %.4f; real plans %s, silver-only loading %s, wealth-based uninsured cost %s",
     prm$beta, prm$un_debt_theta, prm$spend_scale, isTRUE(prm$real_plans), isTRUE(prm$silver_load), isTRUE(prm$un_wealth))
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
t0 <- Sys.time()
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
logp("setup and base: %.0f s, R0 %.4f", as.numeric(difftime(Sys.time(), t0, units = "secs")), b$R)

V0 <- eo_setup(S, F, prm)
h <- eo_holders(p, S, F, prm)
zero <- list(ds = numeric(nrow(S$d)), d1 = numeric(nrow(F$fam$hiu)), d2 = numeric(nrow(F$fam$hiu)))
t1 <- Sys.time()
bz <- eval_both_offers(S, F, prm, sch$current_law_2026, 1, V0, zero)
logp("eval_both_offers (no drops): %.1f s; R %.6f vs eval_both %.6f; max |P diff| singles %.2e, families %.2e",
     as.numeric(difftime(Sys.time(), t1, units = "secs")), bz$R, b$R, max(abs(bz$sP - b$sP)), max(abs(bz$fP - b$fP)))
stopifnot(abs(bz$R - b$R) < 1e-10, max(abs(bz$fP - b$fP)) < 1e-10, max(abs(bz$sP - b$sP)) < 1e-10)
logp("holders: %.1fM (singles %.1fM, family offer 1 %.1fM, offer 2 %.1fM), %d cells (%.0f%% of holders in full cells)",
     sum(h$wgt) / 1e6, h[src == "s", sum(wgt)] / 1e6, h[src == "f1", sum(wgt)] / 1e6, h[src == "f2", sum(wgt)] / 1e6,
     uniqueN(h$cell), 100 * h[lengths(regmatches(cell, gregexpr("|", cell, fixed = TRUE))) == 3, sum(wgt)] / sum(h$wgt))

tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
run_kappa <- function(kappa) {
  t2 <- Sys.time()
  e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, kappa, V0 = V0, h = h, passes = 2, base = b)   # base: silver-only loading (session 11)
  out <- data.table(beta = prm$beta, theta = prm$un_debt_theta, R0 = b$R, kappa = kappa, phi = e$phi, premium_pct = 100 * (e$phi - 1),
                    employer = tot(e, "ESI") - tot(b, "ESI"), marketplace = tot(e, "MKT") - tot(b, "MKT"),
                    medicaid = tot(e, "MCD") - tot(b, "MCD"), outside = tot(e, "OFF") - tot(b, "OFF"),
                    insured = -(tot(e, "UN") - tot(b, "UN")),
                    offers_lost_m = e$passes[.N, offers_lost_m], holders_m = e$passes[.N, holders_m],
                    mean_dW = e$passes[.N, mean_dW], phi_pass1 = e$passes[1, phi],
                    seconds = as.numeric(difftime(Sys.time(), t2, units = "secs")))
  logp("kappa %.2e: employer %+.2fM, marketplace %+.2fM, Medicaid %+.2fM, outside %+.2fM, insured %+.2fM, premiums %+.2f%%, offers lost %.2fM, mean dWTP $%.0f, %.0f s",
       kappa, out$employer, out$marketplace, out$medicaid, out$outside, out$insured, out$premium_pct, out$offers_lost_m, out$mean_dW, out$seconds)
  attr(out, "holders") <- e$holders
  out
}

if (mode == "profile") {
  r <- run_kappa(if (length(args) >= 2) as.numeric(args[2]) else 3e-4)
  hd <- attr(r, "holders")
  print(r)
  cat("\nWTP change by wage band and state group (holder-weighted), offer-drop probability:\n")
  print(hd[, .(holders_m = round(sum(wgt) / 1e6, 2), mean_dW = round(sum(wtp_w * dW) / sum(wtp_w)), mean_drop = round(sum(wgt * d) / sum(wgt), 4)),
           keyby = .(wage, sgrp)])
  print(hd[, .(holders_m = round(sum(wgt) / 1e6, 2), mean_dW = round(sum(wtp_w * dW) / sum(wtp_w)), mean_drop = round(sum(wgt * d) / sum(wgt), 4)), keyby = size])
  fwrite(r, file.path(root, sprintf("choice_model/output/fit_offers_profile_%s%s.csv", stamp, ptag)))
} else if (mode == "points") {
  res <- rbindlist(lapply(as.numeric(args[-1]), run_kappa))
  print(res); fwrite(res, file.path(root, sprintf("choice_model/output/fit_offers_points_%s%s.csv", stamp, ptag)))
} else if (mode == "fit") {
  target <- if (length(args) >= 2) as.numeric(args[2]) else -3.5
  cache <- list()
  g <- function(lk) { r <- run_kappa(exp(lk)); cache[[length(cache) + 1]] <<- r; r$employer - target }
  br <- if (length(args) >= 4) as.numeric(args[3:4]) else c(5e-5, 2e-3)   # session 11: optional bracket (kappa_lo kappa_hi)
  rt <- stats::uniroot(g, log(br), tol = 0.02, extendInt = "downX")
  res <- rbindlist(cache)
  logp("fit: kappa %.3e (target employer %.2fM)", exp(rt$root), target)
  print(res); fwrite(res, file.path(root, sprintf("choice_model/output/fit_offers_fit_%s%s.csv", stamp, ptag)))
}
logp("done in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
