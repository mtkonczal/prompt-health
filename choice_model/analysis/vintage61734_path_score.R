# Scores the d72 2026-35 path against CBO 61734 (Sep 2025, permanent ePTC extension).
# Pre-registered: docs/research/decisions/vintage61734_decisions.md and preregistrations/vintage61734_expectations.md.
# Run first (one R process): OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2035 \
#   baseline,perm_offers v61734_d72 --preset=d72
# Four scored items, window CY2028-35 (benchmark 2027-35): insured average, benchmark average, gross credit level, gross growth.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1)
# Optional argument: run tag (default the scored run). Other tags (the sec. 71301 arm, addendum 2026-12-08) write to a subfolder.
tag <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(tag)) tag <- "v61734_d72"
out_dir <- if (tag == "v61734_d72") "results/vintage61734" else file.path("results/vintage61734", tag)
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
f <- sprintf("choice_model/output/projection_aligned_%s.csv", tag)
x <- fread(f)
stopifnot(all(2026:2035 %in% x$year))
# 61734 Table 1 (FY, $B) and Table 2 (CY insured, M).
cbo <- data.table(year = 2026:2035,
                  cbo_outlays_B = c(24.639, 26.266, 24.098, 26.598, 28.304, 29.869, 31.999, 33.470, 34.745, 35.714),
                  cbo_deficit_B = c(23.417, 31.919, 30.382, 31.154, 32.814, 35.120, 38.754, 40.285, 42.044, 43.922),
                  cbo_insured = c(2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8))
stopifnot(abs(cbo[, sum(cbo_outlays_B)] - 295.702) < 1e-6, abs(cbo[, sum(cbo_deficit_B)] - 349.811) < 1e-6)
# Gross credit is not printed in 61734; inferred from its deficit with the gross-to-deficit ratios of the two vintages that print
# both (58313: 305.5 / 247.9; 60437: 415 / 335.045). Outlay-based inference dropped (ratio unstable across vintages; review).
CBO_GROSS_LO <- cbo[year >= 2028, sum(cbo_deficit_B)] * 305.5 / 247.9
CBO_GROSS_HI <- cbo[year >= 2028, sum(cbo_deficit_B)] * 415 / 335.045
CBO_INS <- cbo[year >= 2028, mean(cbo_insured)]
CBO_BENCH <- (10 * -7.6 - (-2.4)) / 9          # 2027-35 average implied by -7.6% (2026-35) and -2.4% (2026)
cagr <- function(a, b, n) 100 * ((b / a)^(1 / n) - 1)
CBO_G <- c(deficit = cbo[, cagr(cbo_deficit_B[year == 2028], cbo_deficit_B[year == 2035], 7)],
           outlays = cbo[, cagr(cbo_outlays_B[year == 2028], cbo_outlays_B[year == 2035], 7)])
pol <- dcast(x[scenario == "perm_offers" & measure %in% c("d_ptc_full_nominal_b", "d_insured", "d_employer", "d_marketplace", "d_medicaid",
                                                       "d_outside", "bench_pct", "offers_lost_m")], year ~ measure, value.var = "value")
bl <- dcast(x[scenario == "baseline" & measure %in% c("R", "level_MKT", "level_UN", "align_MKT", "align_MCD", "bench_factor")], year ~ measure, value.var = "value")
setnames(bl, setdiff(names(bl), "year"), paste0("base_", setdiff(names(bl), "year")))
path <- merge(merge(pol, bl, by = "year"), cbo, by = "year")
path[, `:=`(ratio_to_cbo_deficit = d_ptc_full_nominal_b / cbo_deficit_B, ratio_to_cbo_outlays = d_ptc_full_nominal_b / cbo_outlays_B)]
fwrite(path, file.path(out_dir, "path_by_year.csv"))
w <- path[year >= 2028]
ins <- w[, mean(d_insured)]; bench <- path[year >= 2027, mean(bench_pct)]
gross <- w[, sum(d_ptc_full_nominal_b)]; g <- path[, cagr(d_ptc_full_nominal_b[year == 2028], d_ptc_full_nominal_b[year == 2035], 7)]
within <- function(v, c) abs(v / c - 1) <= 0.10
level <- if (within(gross, CBO_GROSS_LO) && within(gross, CBO_GROSS_HI)) "pass" else
  if (!within(gross, CBO_GROSS_LO) && !within(gross, CBO_GROSS_HI)) "fail" else "indeterminate"
# Reported only: growth net of the base-level channel (elasticity 0.6 from the 60437 alignment arm).
g_net <- path[, cagr(d_ptc_full_nominal_b[year == 2028] / base_level_MKT[year == 2028]^0.6, d_ptc_full_nominal_b[year == 2035] / base_level_MKT[year == 2035]^0.6, 7)]
verdict <- data.table(
  item = c("insured_avg_2028_35", "cbo_insured_avg_2028_35", "insured_verdict",
           "bench_avg_2027_35_pct", "cbo_bench_avg_2027_35_pct", "bench_verdict",
           "gross_2028_35_B", "cbo_gross_58313_ratio_B", "cbo_gross_60437_ratio_B", "ratio_58313_based", "ratio_60437_based", "level_verdict",
           "growth_2028_35_pct", "cbo_growth_deficit_pct", "cbo_growth_outlays_pct", "growth_verdict", "growth_net_of_base_level_pct",
           "insured_avg_2026_35", "employer_avg_2028_35", "base_R_min", "base_R_max"),
  value = c(ins, CBO_INS, if (within(ins, CBO_INS)) "pass" else "fail",
            bench, CBO_BENCH, if (abs(bench - CBO_BENCH) <= 1.5) "pass" else "fail",
            gross, CBO_GROSS_LO, CBO_GROSS_HI, gross / CBO_GROSS_LO, gross / CBO_GROSS_HI, level,
            g, CBO_G[["deficit"]], CBO_G[["outlays"]], if (g >= min(CBO_G) - 1.5 && g <= max(CBO_G) + 1.5) "pass" else "fail", g_net,
            path[, mean(d_insured)], w[, mean(d_employer)], path[, min(base_R)], path[, max(base_R)]))
fwrite(verdict, file.path(out_dir, "verdict.csv"))
print(path[, .(year, gross = round(d_ptc_full_nominal_b, 1), cbo_def = cbo_deficit_B, cbo_out = cbo_outlays_B, ins = round(d_insured, 2), cbo_ins = cbo_insured,
               esi = round(d_employer, 2), mkt = round(d_marketplace, 2), mcd = round(d_medicaid, 2), bench = round(bench_pct, 2),
               R = round(base_R, 3), bMKT = round(base_level_MKT, 2))])
print(verdict)
