# Scores the 60437 vintage path runs (vintage60437_path.sh) against CBO 60437 (pre-registered addendum 2026-12-08).
# Scored, P1 only: (1) level, the nominal gross credit change (perm_offers d_ptc_full_nominal_b) summed over CY2028-34
# against CBO's $415B (FY2025-34) allocated to FY2028-34 by Table 2's deficit path and by its outlay path;
# (2) growth, P1's 2028-34 annual growth against CBO's (outlays to deficit, +-1.5 points). Everything else is reported.
suppressPackageStartupMessages(library(data.table))
out_dir <- "results/vintage60437/path"; dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
runs <- c(P1 = "v60437_P1_s089", P2 = "v60437_P2_s085", P3 = "v60437_P3_s092", P4 = "v60437_P4_d72")
# 60437 Table 2, FY2025-34, $B: deficit and direct-spending outlays (outlays include Medicaid and CHIP).
cbo_def <- data.table(year = 2025:2034, cbo_deficit_B = c(0.171, 23.329, 32.048, 34.248, 36.023, 37.799, 40.474, 41.525, 43.384, 46.044),
                      cbo_outlays_B = c(0.662, 26.642, 26.044, 27.355, 28.653, 30.243, 32.461, 32.287, 34.172, 36.319))
stopifnot(abs(cbo_def[, sum(cbo_deficit_B)] - 335.045) < 1e-6, abs(cbo_def[, sum(cbo_outlays_B)] - 274.838) < 1e-6)
# $415B gross PTC has no printed path by year, so it is allocated to FY2028-34 two ways (addendum 2026-12-08).
CBO_GROSS_DEF <- 415 * cbo_def[year >= 2028, sum(cbo_deficit_B)] / cbo_def[, sum(cbo_deficit_B)]
CBO_GROSS_OUT <- 415 * cbo_def[year >= 2028, sum(cbo_outlays_B)] / cbo_def[, sum(cbo_outlays_B)]
cagr <- function(a, b) 100 * ((b / a)^(1 / 6) - 1)
CBO_G <- c(outlays = cbo_def[, cagr(cbo_outlays_B[year == 2028], cbo_outlays_B[year == 2034])],
           deficit = cbo_def[, cagr(cbo_deficit_B[year == 2028], cbo_deficit_B[year == 2034])])
x <- rbindlist(lapply(names(runs), function(k) {
  f <- sprintf("choice_model/output/projection_aligned_%s.csv", runs[[k]])
  if (!file.exists(f)) return(NULL)
  d <- fread(f)[, run := k]; d
}))
wide <- dcast(x[scenario == "perm_offers" & measure %in% c("d_ptc_full_nominal_b", "d_insured", "d_employer", "d_marketplace", "d_medicaid", "d_outside", "bench_pct", "offers_lost_m", "R")],
              run + year ~ measure, value.var = "value")
bl <- dcast(x[scenario == "baseline" & measure %in% c("R", "level_MKT", "level_UN", "align_MKT", "idx_a", "idx_r", "idx_I")], run + year ~ measure, value.var = "value")
setnames(bl, setdiff(names(bl), c("run", "year")), paste0("base_", setdiff(names(bl), c("run", "year"))))
path <- merge(merge(wide, bl, by = c("run", "year")), cbo_def, by = "year", all.x = TRUE)
path[, `:=`(ratio_to_cbo_deficit = d_ptc_full_nominal_b / cbo_deficit_B, ratio_to_cbo_outlays = d_ptc_full_nominal_b / cbo_outlays_B)]
setorder(path, run, year)
fwrite(path, file.path(out_dir, "path_by_year.csv"))
sm <- path[, .(gross_2028_34_B = sum(d_ptc_full_nominal_b[year >= 2028]), gross_2026_34_B = sum(d_ptc_full_nominal_b),
               insured_avg_2028_34 = mean(d_insured[year >= 2028]),
               employer_avg_2026_34 = mean(d_employer), marketplace_avg_2026_34 = mean(d_marketplace),
               growth_2028_34_pct = cagr(d_ptc_full_nominal_b[year == 2028], d_ptc_full_nominal_b[year == 2034]),
               R_base_min = min(base_R), R_base_max = max(base_R)), by = run]
sm[, `:=`(ratio_def = gross_2028_34_B / CBO_GROSS_DEF, ratio_out = gross_2028_34_B / CBO_GROSS_OUT, ratio_2026_34_vs_415 = gross_2026_34_B / 415)]
fwrite(sm, file.path(out_dir, "summary.csv"))
# Verdicts (P1 scored; P2/P3 give the knob range; P4 is reported only).
p1 <- sm[run == "P1"]
verdict <- if (nrow(p1) && all(c("P2", "P3") %in% sm$run)) {
  rng <- sm[run %in% c("P1", "P2", "P3"), range(gross_2028_34_B)]
  ok <- function(cbo) abs(p1$gross_2028_34_B / cbo - 1) <= 0.10 && cbo >= rng[1] && cbo <= rng[2]
  far <- function(cbo) abs(p1$gross_2028_34_B / cbo - 1) > 0.10
  level <- if (ok(CBO_GROSS_DEF) && ok(CBO_GROSS_OUT)) "pass" else if (far(CBO_GROSS_DEF) && far(CBO_GROSS_OUT)) "fail" else "indeterminate"
  growth <- if (p1$growth_2028_34_pct >= min(CBO_G) - 1.5 && p1$growth_2028_34_pct <= max(CBO_G) + 1.5) "pass" else "fail"
  data.table(item = c("cbo_gross_deficit_alloc_B", "cbo_gross_outlay_alloc_B", "p1_gross_2028_34_B", "ratio_deficit_alloc", "ratio_outlay_alloc",
                      "knob_range_low_B", "knob_range_high_B", "level_verdict", "p1_growth_pct", "cbo_growth_outlays_pct", "cbo_growth_deficit_pct", "growth_verdict"),
             value = c(CBO_GROSS_DEF, CBO_GROSS_OUT, p1$gross_2028_34_B, p1$ratio_def, p1$ratio_out, rng, level,
                       p1$growth_2028_34_pct, CBO_G[["outlays"]], CBO_G[["deficit"]], growth))
} else NULL
print(path[, .(run, year, d_ptc_full_nominal_b, cbo_deficit_B, ratio_to_cbo_deficit, d_insured, d_employer, base_R, base_level_MKT)])
print(sm); print(verdict)
if (!is.null(verdict)) fwrite(verdict, file.path(out_dir, "verdict.csv"))
