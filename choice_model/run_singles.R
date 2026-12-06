# =============================================================================
# run_singles.R
# First end-to-end slice of HISIM2: coverage choice for single-person HIUs
# under 65, 2019 utility form, calibrated to base-year (CPS ASEC 2026) coverage.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript choice_model/run_singles.R
#
# Reads cm_base_file() (v4 by default; HISIM_BASE_FILE overrides), current cm_params_from_env() defaults
# (real plans, silver load flag, beta/theta/spend_scale). Static: no premium feedback. Writes dated CSVs to
# choice_model/output/ and the fitted model to data/processed/choice_model/.
# =============================================================================

suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
if (!dir.exists(file.path(root, "choice_model"))) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")  # base-file tag appended below once known
out_dir <- file.path(root, "choice_model/output"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
mdl_dir <- file.path(root, "data/processed/choice_model"); dir.create(mdl_dir, showWarnings = FALSE, recursive = TRUE)

prm <- cm_params_from_env()
sched <- applicable_pct_schedules()
base_file <- cm_base_file_from_env(root)   # v4 default; HISIM_BASE_FILE overrides (same as validation/validate.R)
p <- readRDS(base_file)
stamp <- paste0(stamp, "_", sub("[.]rds$", "", basename(base_file)))
cat(sprintf("Parameters: beta %.3g, theta %.3f, spend_scale %.4f, utility form %s, real plans %s\n", prm$beta, prm$un_debt_theta, prm$spend_scale, prm$utility_form, isTRUE(prm$real_plans)))
cat(sprintf("Base file: %s (%s records)\n", basename(base_file), format(nrow(p), big.mark = ",")))
cat(sprintf("Health spending: %s / %s, level scalar %s\n", attr(p, "hs_meta")$alignment, attr(p, "hs_meta")$calibrate,
            format(attr(p, "hs_meta")$level_scalar)))

# ---- Data ----------------------------------------------------------------------
sg <- build_singles(p, prm)
d <- sg$d
cat(sprintf("\nSingle-person HIUs under 65: modeled %.1fM (%s records); held constant %.1fM\n",
            sum(d$wgt) / 1e6, format(nrow(d), big.mark = ","), sum(sg$held_constant$wgt) / 1e6))
cat("Benchmark check: state-imputed benchmark / PolicyEngine's (one-person tax units that have it; the rest use the imputed value), quantiles:\n")
print(round(quantile(sg$d[tax_unit_size == 1 & pe_slcsp_tu > 0, bench_imputed / pe_slcsp_tu], c(.05, .25, .5, .75, .95)), 3))
cat(sprintf("Share of modeled singles using the imputed benchmark: %.1f%%\n", 100 * sg$d[, weighted.mean(!(tax_unit_size == 1 & pe_slcsp_tu > 0), wgt)]))
cat(sprintf("Median own benchmark, age 40 equivalent: $%.0f per year\n", median(d$bench_own / aca_age_curve(d$A_AGE)) * aca_age_curve(40)))

# ---- Plan designs ------------------------------------------------------------------
plans <- build_plan_designs(p, prm)
cat("\nPlan designs (representative; AV is what each implies on our privately insured under-65 population):\n")
print(plans[, .(plan, deductible = D, coins = c1, oop_max = M, av_our_pop = round(av_our_pop, 3))])

# ---- Utility, availability, calibration ------------------------------------------------
mom <- cm_oop_moments(d, sg$P, sg$S, plans, prm)
prem0 <- cm_premiums(d, prm, sched$current_law_2026)
V0 <- cm_base_utility(d, prm, prem0, mom)
A0 <- cm_availability(d, prm, prem0)
cat("\nObserved choices forced available (eligibility or budget would have excluded them), records:\n"); print(attr(A0, "forced"))
cat(sprintf("PTC eligible (current law) %.1fM; with PTC > 0 %.1fM; PolicyEngine pe_ptc_eligible %.1fM\n",
            sum(d$wgt * prem0$elig_ptc) / 1e6, sum(d$wgt * (prem0$ptc > 0)) / 1e6, sum(d$wgt * d$pe_ptc_eligible) / 1e6))
cat(sprintf("Subsidy reporters treated as eligible (ptc_reporters_eligible = %s): %.2fM, of whom %.2fM fail the rules (projected income moved: %.2fM below 100%%, %.2fM above 400%%)\n",
            prm$ptc_reporters_eligible, sum(d$wgt * d$ptc_reporter) / 1e6,
            d[ptc_reporter == TRUE & !(lawful_present & !medicaid_chip_elig_rules & fpl >= 100 & fpl <= 400 & !affordable_esi), sum(wgt)] / 1e6,
            d[ptc_reporter == TRUE & fpl < 100, sum(wgt)] / 1e6, d[ptc_reporter == TRUE & fpl > 400, sum(wgt)] / 1e6))
cat("Observed marketplace singles by income band and credit eligibility (millions):\n")
d[, ptc_elig_base := prem0$elig_ptc]
print(dcast(d[obs == "MKT", .(M = round(sum(wgt) / 1e6, 2)), by = .(fpl_band, eligible = ptc_elig_base)],
            fpl_band ~ eligible, value.var = "M", fill = 0))

cal <- cm_calibrate(d, V0, A0, prm)
Pr0 <- cm_predict(d, V0, A0, cal, prm)
enr0 <- cm_enrollment(d, Pr0)
cat("\nBase-year fit, millions (exact by construction):\n"); print(enr0, digits = 4)
mk <- colSums(d$wgt * Pr0[, c("mB", "mS", "mG")]); cat("Marketplace tier shares:", round(mk / sum(mk), 3), "\n")

shifters <- rbind(
  rbindlist(lapply(names(cal$delta), function(g) data.table(group = g, cell = names(cal$delta[[g]]),
                                                             shifter = round(cal$delta[[g]]), target_m = round(cal$targets[[g]] / 1e6, 3)))),
  data.table(group = "tier", cell = names(cal$tau), shifter = round(cal$tau), target_m = NA_real_)
)
cat("\nShifters, dollars per year (uninsured = 0):\n"); print(shifters, nrows = 200)

# ---- Diagnostics: responses ----------------------------------------------------------
simulate <- function(prem, A = NULL) {
  V <- cm_base_utility(d, prm, prem, mom)
  if (is.null(A)) A <- cm_availability(d, prm, prem)
  cm_enrollment(d, cm_predict(d, V, A, cal, prm))
}
delta_tab <- function(enr, label) enr[, .(scenario = label, group, base = enr0$predicted, scenario_m = predicted,
                                          change_m = predicted - enr0$predicted,
                                          pct = 100 * (predicted - enr0$predicted) / enr0$predicted)]

# (1) $100 a month more for every marketplace plan, net of credits, same availability.
prem1 <- prem0; prem1$C[, c("mB", "mS", "mG")] <- prem1$C[, c("mB", "mS", "mG")] + 1200
r1 <- delta_tab(simulate(prem1, A0), "marketplace_plus_100_per_month")

# (2) Enhanced premium tax credits (ARPA/IRA schedule) restored in 2026,
#     shifters and gross premiums held fixed (no premium feedback yet).
prem2 <- cm_premiums(d, prm, sched$enhanced)
r2 <- delta_tab(simulate(prem2), "enhanced_ptc_restored")
cat(sprintf("\nEnhanced PTC: eligible %.1fM (current law %.1fM); mean PTC among recipients $%.0f (current law $%.0f)\n",
            sum(d$wgt * prem2$elig_ptc) / 1e6, sum(d$wgt * prem0$elig_ptc) / 1e6,
            weighted.mean(prem2$ptc[prem2$ptc > 0], d$wgt[prem2$ptc > 0]),
            weighted.mean(prem0$ptc[prem0$ptc > 0], d$wgt[prem0$ptc > 0])))
resp <- rbind(r1, r2)
cat("\nResponses, single-person HIUs under 65, millions:\n"); print(resp, digits = 3)

# Semi-elasticity of marketplace enrollment with respect to the net premium.
semi <- r1[group == "MKT", pct] / 12   # percent per $100 per year
cat(sprintf("\nMarketplace semi-elasticity: %.1f%% per $100 per year of net premium (%.1f%% per $10 per month)\n", semi, semi * 1.2))

# ---- Save --------------------------------------------------------------------------------
fwrite(plans, file.path(out_dir, sprintf("singles_plan_designs_%s.csv", stamp)))
fwrite(enr0, file.path(out_dir, sprintf("singles_base_fit_%s.csv", stamp)))
fwrite(shifters, file.path(out_dir, sprintf("singles_shifters_%s.csv", stamp)))
fwrite(resp, file.path(out_dir, sprintf("singles_responses_%s.csv", stamp)))
saveRDS(list(params = prm, plans = plans, calibration = cal, base_file = basename(base_file), built = Sys.time()),
        file.path(mdl_dir, sprintf("singles_model_%s.rds", stamp)))
cat("\nWrote outputs with stamp", stamp, "to", out_dir, "\n")
