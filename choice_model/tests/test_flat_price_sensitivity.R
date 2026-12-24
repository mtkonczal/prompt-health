# test_flat_price_sensitivity.R: with one price sensitivity at every age, each part of the model that reads it must match the single-number version exactly.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_flat_price_sensitivity.R
source("choice_model/tests/helpers.R")
source("choice_model/calibration/moments.R"); source("choice_model/calibration/gnl_kernel.R"); invisible(use_gnl_kernel())
L <- cm_params()
people <- readRDS(cm_base_file(file = L$base_file)); plans <- build_plan_designs(people, L)
firms <- readRDS(L$synthetic_firms_file); sched <- applicable_pct_schedules()$current_law_2026
b <- 30
flat <- L; flat$beta_age_values <- rep(b, length(L$beta_age_knots))
scal <- L; scal$beta_age_knots <- NULL; scal$beta_age_values <- NULL; scal$beta <- b
run <- function(p) {
  bc <- calibrate_baseline(people, p, sched, plans)
  list(m = lit_age_moments(bc$S, bc$F, p, sched, bc$base_eval), sig = lit_offer_holders_signal(people, bc$S, bc$F, p, sched, firms)$priv_matched$dWbar,
       fshift = bc$F$cal$shift, sP = bc$base_eval$sP, fP = bc$base_eval$fP)
}
a <- run(scal); f <- run(flat)
d <- c(moments = max(abs(a$m - f$m)), signal = max(abs(a$sig - f$sig)), fshift = max(abs(a$fshift - f$fshift)),
       sP = max(abs(a$sP - f$sP)), fP = max(abs(a$fP - f$fP)))
print(signif(d, 3))
if (any(d != 0)) stop("FAIL: flat age knots do not reproduce the scalar scale exactly")
cat("ok   flat knots reproduce the scalar run exactly (moments, firm signal, family shifters, base probabilities)\n")
# A variant stamped under one setting is refused under another.
F1 <- setup_families(people, flat, sched, plans); f01 <- eo_family_variant(F1$fam, flat, TRUE, FALSE)
other <- flat; other$beta_family_rule <- "oldest_adult"
if (!inherits(try(fm_beta_hiu(f01, other), silent = TRUE), "try-error")) stop("FAIL: stale beta_hiu accepted")
cat("ok   a member-less variant stamped under other age-scale settings is refused\n")
