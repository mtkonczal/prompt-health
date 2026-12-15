# v0.2.5 slow identity test (docs/v025_decisions.md W5/W14): with all seven age knots equal to a scalar beta, every path
# that reads the logit scale (household choice, shifter calibration, employer compensating variation and the firm offer
# signal) must reproduce the scalar run exactly. A member-less family state that fell back to a different scale (the W5
# bug) breaks this identity, which a constant scale cannot otherwise reveal.
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R", "tier1_gnl.R", "tier1_v025.R"))
  source(file.path("choice_model", "validation_v2", f))
stopifnot(tier1_enable_gnl_kernel())
L <- cm_params_from_config("choice_model/config/v02_literature.R")
people <- readRDS(cm_base_file(file = L$base_file)); plans <- build_plan_designs(people, L)
firms <- readRDS(L$synthetic_firms_file); sched <- applicable_pct_schedules()$current_law_2026
b <- 30
flat <- L; flat$beta_age_values <- rep(b, length(L$beta_age_knots))
scal <- L; scal$beta_age_knots <- NULL; scal$beta_age_values <- NULL; scal$beta_single_2021 <- scal$beta_family_2021 <- scal$beta <- b
run <- function(p) {
  bc <- calibrate_baseline(people, p, sched, plans)
  list(m = v025_moments(bc$S, bc$F, p, sched, bc$base_eval), sig = tier1_firm_signal(people, bc$S, bc$F, p, sched, firms),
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
