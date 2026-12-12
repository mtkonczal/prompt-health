# D87 TEST (design docs/research/designs/d86_family_medicaid_fix_design.md, "The test", item 6): Tier 1 moments on the fixed code
# at L's locked values (beta 58.62, theta 0.025, offer slopes and nest parameters from choice_model/config/v02_literature.R), with the
# D87 flags off and on. No refit, no search. Flags off must reproduce the locked record (results/validation_v2/tier1_elasticities.csv)
# before the flags-on values mean anything. If any amended Tier 1 gate fails with the flags on, stop and go to the owner.
# After D89 the default mode stops (it asserts the old beta); use --installed-l REFIT_DIR for new L.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/12_d87_tier1_check.R
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R")) source(file.path("choice_model", "validation_v2", f))
stopifnot(tier1_enable_gnl_kernel())
stopifnot(system2("shasum", c("-a", "256", "-c", "choice_model/config/v02_literature.sha256"), stdout = FALSE) == 0L)
# D89: --installed-l REFIT_DIR runs the flags-on check at the installed refit config and compares with REFIT_DIR.
installed_l <- identical(commandArgs(TRUE)[1], "--installed-l")
stopifnot(!installed_l || length(commandArgs(TRUE)) == 2L)
out_dir <- "choice_model/output/d87_check"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

config <- "choice_model/config/v02_literature.R"
sched <- applicable_pct_schedules()$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
# Same aggregation as 01_fit_literature_elasticities.R (with_aggregate), copied unchanged.
with_aggregate <- function(m) {
  young <- names(age_w)[1:2]; old <- names(age_w)[4:5]
  c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
    tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) - abs(weighted.mean(m[old], age_w[old])))
}

run <- function(flags_on, pubdom = flags_on, label = if (flags_on) "on" else "off") {
  prm <- cm_params_from_config(config, fam_obs_tie2 = flags_on, fam_pub_dominance = pubdom)
  stopifnot(installed_l || prm$beta_family_2021 == 58.6222265538123, prm$un_debt_theta_2021 == 0.025, prm$mu_family[["MKT"]] == 0.5)
  people <- readRDS(cm_base_file(file = prm$base_file))
  plans <- build_plan_designs(people, prm)
  firms <- readRDS(prm$synthetic_firms_file)
  bc <- calibrate_baseline(people, prm, sched, plans)
  m <- with_aggregate(tier1_household_moments(bc$S, bc$F, prm, sched, bc$base_eval))
  k <- setNames(unname(prm$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), c("kappa_lt100", "kappa_100_999", "kappa_1000p"))
  off <- tier1_offer_moments(tier1_firm_signal(people, bc$S, bc$F, prm, sched, firms), k, firms, crosswalk)
  data.table(moment = names(c(m, off)), value = unname(c(m, off)), flags = label)
}
if (installed_l) {   # D89: Tier 1 at the installed (refit) L config, flags on; compared with the refit's own final evaluation
  r <- run(TRUE, label = "installed_l")
  fit <- fread(file.path(commandArgs(TRUE)[2], "tier1_elasticities.csv"))[, .(moment, role, lower, upper, refit = value)]
  w <- merge(fit, dcast(r, moment ~ flags, value.var = "value"), by = "moment")
  w[, matches_refit := abs(installed_l - refit) < 1e-8]
  fwrite(w, file.path(out_dir, "tier1_check_installed_l.csv"))
  print(w, digits = 10)
  cat(sprintf("Installed L reproduces the D89 refit on every reported moment: %s\n", all(w$matches_refit)))
  quit(status = if (all(w$matches_refit)) 0L else 2L)
}
if ("--change1-only" %in% commandArgs(TRUE)) {   # decomposition after the flags-on stop: Change 1 alone
  r1 <- run(TRUE, pubdom = FALSE, label = "change1")
  print(merge(fread(file.path(out_dir, "tier1_check.csv"))[, .(moment, role, lower, upper, locked, on)], dcast(r1, moment ~ flags, value.var = "value"), by = "moment"), digits = 8)
  fwrite(r1, file.path(out_dir, "tier1_check_change1.csv"))
  quit(status = 0)
}
res <- rbind(run(FALSE), run(TRUE))
locked <- fread("results/validation_v2/tier1_elasticities.csv")[, .(moment, role, lower, upper, locked = value)]
w <- dcast(res, moment ~ flags, value.var = "value")
w <- merge(locked, w, by = "moment")
w[, off_matches_locked := abs(off - locked) < 1e-6]
w[, within_band_on := fifelse(is.finite(lower) & is.finite(upper), on >= lower & on <= upper, NA)]
w[moment == "tebaldi_age_gradient", within_band_on := on > 0]
fwrite(w, file.path(out_dir, "tier1_check.csv"))
print(w, digits = 8)
gates <- w[role %in% c("fit", "gate")]
cat(sprintf("Flags off reproduce the locked record on fit and gate moments: %s\n", all(gates$off_matches_locked)))
cat(sprintf("All amended Tier 1 gates clear with the D87 flags on: %s\n", all(gates$within_band_on)))
