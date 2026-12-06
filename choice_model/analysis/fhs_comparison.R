# =============================================================================
# fhs_comparison.R
# Compare the singles model's price response with Finkelstein, Hendren and
# Shepard (2019, AER 109(4), abstract): in Massachusetts CommCare (adults below
# 300% FPL, subsidized), take-up falls about 25% for each $40 increase in
# monthly enrollee premiums.
#
# Model analogue: singles eligible for a premium tax credit with projected
# income 100-300% FPL. Raise their net marketplace premium (all tiers) by $40
# a month; report the percent drop in their marketplace enrollment. Also report
# the enhanced-PTC reduction in uninsured singles (the CBO bridge: 1.4M-1.9M).
# beta varies; mu = 0.5 and rho = 2e-4 (the grid showed both matter little).
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fhs_comparison.R
# Sequential, about 1 minute per beta. Writes choice_model/output/fhs_comparison_<stamp>.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
prm0 <- cm_params_from_env(); sched <- applicable_pct_schedules()
p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v2.rds"))
sg <- build_singles(p, prm0); d <- sg$d
plans <- build_plan_designs(p, prm0)
mom <- cm_oop_moments(d, sg$P, sg$S, plans, prm0)
prem0 <- cm_premiums(d, prm0, sched$current_law_2026)
grp <- prem0$elig_ptc & d$fpl_proj >= 100 & d$fpl_proj <= 300
cat(sprintf("FHS-like group: %.2fM singles credit-eligible at 100-300%% FPL\n", sum(d$wgt[grp]) / 1e6))
prem40 <- prem0; prem40$C[grp, c("mB", "mS", "mG")] <- prem40$C[grp, c("mB", "mS", "mG")] + 480
prem2 <- cm_premiums(d, prm0, sched$enhanced)
A0 <- cm_availability(d, prm0, prem0); A2 <- cm_availability(d, prm0, prem2)
mkt <- c("mB", "mS", "mG")

out <- rbindlist(lapply(c(4e-4, 6e-4, 8e-4, 1.2e-3, 1.8e-3, 2.4e-3), function(b) {
  prm <- prm0; prm$beta <- b
  V0 <- cm_base_utility(d, prm, prem0, mom)
  cal <- cm_calibrate(d, V0, A0, prm, verbose = FALSE)
  P0 <- cm_predict(d, V0, A0, cal, prm)
  P40 <- cm_predict(d, cm_base_utility(d, prm, prem40, mom), A0, cal, prm)
  P2 <- cm_predict(d, cm_base_utility(d, prm, prem2, mom), A2, cal, prm)
  w <- d$wgt
  base_g <- sum(w[grp] * rowSums(P0[grp, mkt])); new_g <- sum(w[grp] * rowSums(P40[grp, mkt]))
  r <- data.table(beta = b, iterations = cal$iterations,
                  fhs_group_mkt_base_m = base_g / 1e6,
                  fhs_group_takeup_base = base_g / sum(w[grp]),
                  pct_drop_per_40_month = 100 * (base_g - new_g) / base_g,
                  eptc_uninsured_change_m = (sum(w * P2[, "UN"]) - sum(w * P0[, "UN"])) / 1e6,
                  eptc_mkt_change_m = (sum(w * rowSums(P2[, mkt])) - sum(w * rowSums(P0[, mkt]))) / 1e6)
  cat(sprintf("beta %.1e: FHS-group drop %.1f%% per $40/month; enhanced PTC uninsured %+.2fM (%d iterations)\n",
              b, r$pct_drop_per_40_month, r$eptc_uninsured_change_m, r$iterations))
  r
}))
print(out, digits = 3)
fwrite(out, file.path(root, sprintf("choice_model/output/fhs_comparison_%s.csv", stamp)))
