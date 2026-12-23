#!/usr/bin/env Rscript
# =============================================================================
# 24_v0315_ten_year.R: tables for the v0.3.15 ten-year baseline and permanent credits, beside CBO.
# Reads run_projection.R output (choice_model/output/projection_aligned_*.csv; commands in docs/v0315_stage4.md); runs no model.
#   Rscript choice_model/validation_v2/24_v0315_ten_year.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); options(width = 220)
source("choice_model/R/13_projection.R")
rd <- function(tag) unique(fread(sprintf("choice_model/output/projection_aligned_%s.csv", tag))[, .(year, scenario, measure, value)])
wide <- function(x, s) dcast(x[scenario == s], year ~ measure, value.var = "value")
late <- rd("v0315cand_mp_late")
m <- rbind(rd("v0315cand_modelpath")[year < 2033], late[year > 2032])        # ledger's employer premiums on the model's own path
j <- rbind(rd("v0315cand")[year < 2033], rd("v0315cand_jct_late"))            # ... on JCT's exclusion value per enrollee
stopifnot(setequal(m$year, 2026:2036), setequal(j$year, 2026:2036))
b <- wide(m, "baseline"); p <- wide(m, "perm_offers"); pj <- wide(j, "perm_offers")
# The five groups leave out held-constant people with only Medicare or military coverage (net of people the held group counts twice). The policy moves
# people only among the five, so its changes must sum to zero and that remainder must be the same with and without it.
b[, medicare_military_net := pop_u65 - (level_ESI + level_MCD + level_MKT + level_OFF + level_UN)]
stopifnot(max(abs(p[, d_employer + d_medicaid + d_marketplace + d_outside - d_insured])) < 1e-6, b[, all(medicare_military_net > 1 & medicare_military_net < 1.5)])

# 2032 was solved at the default tolerances and again at the looser ones that 2033-2036 need.
tol <- merge(rd("v0315cand")[year == 2032], late[year == 2032], by = c("year", "scenario", "measure"))[!grepl("^led_esi|^net_", measure)]
tol[, diff := value.y - value.x]; cat("2032, looser minus default tolerances, largest differences:\n"); print(tol[order(-abs(diff))][1:6])

# CBO 62539 Table A-1: premium tax credit outlays plus revenue reductions, $B, by fiscal year. Its columns start at 2025.
a1 <- suppressMessages(readxl::read_excel("references/baselines/2026-07_62539_federal_subsidies_2026-2036_data.xlsx", sheet = "Table A-1", col_names = FALSE))
yr <- unlist(a1[which(a1[[3]] == "2026")[1], ]); col <- match(as.character(2026:2036), yr); stopifnot(!anyNA(col))
row <- function(k) as.numeric(unlist(a1[grep(k, a1[[1]], fixed = TRUE)[1], col]))
cbo_ptc <- row("Outlays for the premium tax credit") + row("Revenue reductions from the premium tax credit")
cbo <- proj_cbo_baseline("targets/coverage_targets_long.csv")[order(year)]
# Fiscal year t = a quarter of calendar t - 1 and three quarters of calendar t.
fy <- function(v) 0.25 * data.table::shift(v) + 0.75 * v
base <- data.table(year = b$year, ESI = b$level_ESI, medicaid = b$level_MCD_any_source, marketplace = b$level_MKT, other_nongroup = b$level_OFF, uninsured = b$level_UN, medicare_military_net = b$medicare_military_net,
                   cbo_ESI = cbo$ESI, cbo_medicaid = cbo$MCD, cbo_marketplace = cbo$MKT, cbo_other_nongroup = cbo$OFF, cbo_uninsured = cbo$UN,
                   ptc_cy_b = b$ptc_full_outlay_nominal_b, ptc_fy_b = fy(b$ptc_full_outlay_nominal_b), cbo_ptc_fy_b = cbo_ptc)

# CBO 61734 (September 2025) Tables 1 and 2: permanent extension, fiscal-year deficit and calendar-year insured.
c61 <- data.table(year = 2026:2035, cbo_net_fy_b = c(23.417, 31.919, 30.382, 31.154, 32.814, 35.120, 38.754, 40.285, 42.044, 43.922), cbo_insured_m = c(2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8))
pol <- data.table(year = p$year, insured_m = p$d_insured, marketplace_m = p$d_marketplace, employer_m = p$d_employer, medicaid_m = p$d_medicaid, bench_pct = p$bench_pct,
                  ptc_b = p$d_ptc_full_nominal_b, medicaid_b = p$led_medicaid_change_nominal_b, esi_revenue_b = p$led_esi_revenue_gain_nominal_b, net_cy_b = p$net_federal_nominal_b,
                  net_cy_jct_path_b = pj$net_federal_nominal_b, net_fy_b = fy(p$net_federal_nominal_b))
pol <- merge(pol, c61, by = "year", all.x = TRUE)
dir.create("results/v0315_stage4", showWarnings = FALSE)
fwrite(base, "results/v0315_stage4/baseline_2026_2036.csv"); fwrite(pol, "results/v0315_stage4/permanent_credits_2026_2036.csv"); print(base, digits = 4); print(pol, digits = 4)
s <- function(v, y) sum(v[pol$year %in% y])

# ---- Permanent credits with gradual employer response (--persist) ----
g <- wide(rd("v0315cand_gradual"), "perm_offers"); stopifnot(setequal(g$year, 2026:2036), max(abs(g[, d_employer + d_medicaid + d_marketplace + d_outside - d_insured])) < 1e-6)
grad <- merge(g[, .(year, insured_m = d_insured, marketplace_m = d_marketplace, employer_m = d_employer, offers_lost_m, bench_pct, ptc_b = d_ptc_full_nominal_b,
                    esi_revenue_b = led_esi_revenue_gain_nominal_b, net_cy_b = net_federal_nominal_b, net_fy_b = fy(net_federal_nominal_b))], c61, by = "year", all.x = TRUE)
fwrite(grad, "results/v0315_stage4/permanent_credits_gradual_2026_2036.csv"); print(grad, digits = 4)
cat(sprintf("Gradual employer response, FY2027-35 net cost: %.0f (ratio to CBO %.2f)\n", s(grad$net_fy_b, 2027:2035), s(grad$net_fy_b, 2027:2035) / s(pol$cbo_net_fy_b, 2027:2035)))
cat(sprintf("FY2027-35 net cost: model %.0f, CBO %.0f (ratio %.2f). CY2027-36: model path %.0f, JCT path %.0f\n", s(pol$net_fy_b, 2027:2035), s(pol$cbo_net_fy_b, 2027:2035),
            s(pol$net_fy_b, 2027:2035) / s(pol$cbo_net_fy_b, 2027:2035), s(pol$net_cy_b, 2027:2036), s(pol$net_cy_jct_path_b, 2027:2036)))
cat(sprintf("FY2027-35 baseline credits: model %.0f, CBO %.0f\n", s(base$ptc_fy_b, 2027:2035), s(base$cbo_ptc_fy_b, 2027:2035)))

# ---- Public option, 2028 start, full employer response: exploratory (no decision rules were written before it ran) ----
po <- wide(rd("v0315cand_po"), "po_offers"); stopifnot(setequal(po$year, 2028:2036), all(po$po_converged == 1), max(abs(po[, d_employer + d_medicaid + d_marketplace + d_outside - d_insured])) < 1e-6)
fwrite(po[, .(year, insured_m = d_insured, marketplace_m = d_marketplace, employer_m = d_employer, medicaid_m = d_medicaid, other_nongroup_m = d_outside, bench_pct, public_plan_m = po_public_persons_m,
              ptc_b = d_ptc_full_nominal_b, esi_revenue_b = led_esi_revenue_gain_nominal_b, backstop_b = po_backstop_nominal_b, net_cy_b = net_federal_nominal_b)], "results/v0315_stage4/public_option_exploratory_2028_2036.csv")
