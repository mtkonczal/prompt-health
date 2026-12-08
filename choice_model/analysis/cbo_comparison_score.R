# =============================================================================
# cbo_comparison_score.R: finish line item 3, net federal cost and S.3385 2028 coverage against CBO (61734, S.3385).
# Registration: docs/research/decisions/cbo_comparison_decisions.md, docs/research/preregistrations/cbo_comparison_expectations.md
# Input: choice_model/output/projection_aligned_<tag>.csv from
#   run_projection.R aligned 2026:2035 baseline,perm_offers,s3385_offers <tag> --preset=d72 --ledger
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/cbo_comparison_score.R [tag]   (default v_item3)
# Output: results/cbo_comparison/ (items.csv, path.csv)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
tag <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(tag)) tag <- "v_item3"
d <- fread(sprintf("choice_model/output/projection_aligned_%s.csv", tag))
# run_projection.R appends to an existing CSV; duplicates would be silently aggregated by dcast.
stopifnot(!anyDuplicated(d[, .(year, scenario, measure)]))
out_dir <- "results/cbo_comparison"; dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
need <- c("d_insured", "d_marketplace", "d_medicaid", "d_outside", "d_employer", "bench_pct", "d_ptc_full_nominal_b", "led_medicaid_change_nominal_b",
          "led_esi_revenue_gain_nominal_b", "net_federal_nominal_b")
w <- dcast(d[scenario %in% c("perm_offers", "s3385_offers") & measure %in% need], scenario + year ~ measure, value.var = "value")
stopifnot(setequal(w[scenario == "perm_offers", year], 2026:2035), setequal(w[scenario == "s3385_offers", year], 2026:2028))
# FY t = 0.75 CY t + 0.25 CY t-1 (ledger_fiscal); CY with no policy = 0.
fy <- function(sc, years) { x <- w[scenario == sc, .(year, v = net_federal_nominal_b)]
  v <- function(y) { r <- x[year == y, v]; if (length(r)) r else 0 }
  sum(vapply(years, function(t) 0.75 * v(t) + 0.25 * v(t - 1), 0)) }
cbo61734 <- c(23417, 31919, 30382, 31154, 32814, 35120, 38754, 40285, 42044, 43922) / 1e3; names(cbo61734) <- 2026:2035
cbo3385 <- c(16768, 30440, 29566, 6328, 316, -653, 177, -32, -9, -3) / 1e3; names(cbo3385) <- 2026:2035
s28 <- w[scenario == "s3385_offers" & year == 2028]
n5 <- sum(w[scenario == "s3385_offers" & year %in% 2027:2028, net_federal_nominal_b])
cA <- sum(cbo3385[as.character(2027:2035)])          # comparator A: FY2027-35 as printed
cB <- cA - cbo3385[["2026"]] / 3                     # comparator B: less the CY2026 quarter in FY2027 (FY2026 = 0.75 CY2026)
it <- data.table(
  item = c("1 61734 net FY2028-35 ($B)", "2 S.3385 insured 2028 (M)", "3 S.3385 marketplace 2028 (M)", "4 S.3385 benchmark 2028 (%)",
           "5A S.3385 net CY2027-28 vs FY2027-35 ($B)", "5B S.3385 net CY2027-28 vs FY2027-35 less CY2026 quarter ($B)"),
  model = c(fy("perm_offers", 2028:2035), s28$d_insured, s28$d_marketplace, s28$bench_pct, n5, n5),
  cbo = c(sum(cbo61734[as.character(2028:2035)]), 4.0, 6.2, -9.0, cA, cB),
  lo = c(0.9, 0.9, 0.9, NA, 0.85, 0.85), hi = c(1.1, 1.1, 1.1, NA, 1.15, 1.15))
it[, ratio := model / cbo]
it[, verdict := ifelse(is.na(lo), ifelse(abs(model - cbo) <= 1.5, "PASS", "FAIL"), ifelse(ratio >= lo & ratio <= hi, "PASS", "FAIL"))]
# Item 5: PASS if within both bands, FAIL if outside both, INDETERMINATE otherwise.
v5 <- it[5:6, verdict]
it[5:6, verdict := if (all(v5 == "PASS")) "PASS" else if (all(v5 == "FAIL")) "FAIL" else "INDETERMINATE"]
print(it, digits = 4)
rep <- data.table(
  item = c("61734 net FY2026-35 ($B)", "S.3385 net CY2026-28 vs FY2026-35 ($B)", "S.3385 Medicaid 2028 (M)", "S.3385 outside nongroup 2028 (M)", "S.3385 employer 2028 (M, fitted)",
           "61734 net/gross CY2028-35 (cbo = deficit / inferred gross, assumed)", "S.3385 net/gross CY2027-28 (model)"),
  model = c(fy("perm_offers", 2026:2035), sum(w[scenario == "s3385_offers", net_federal_nominal_b]), s28$d_medicaid, s28$d_outside, s28$d_employer,
            w[scenario == "perm_offers" & year >= 2028, sum(net_federal_nominal_b) / sum(d_ptc_full_nominal_b)],
            w[scenario == "s3385_offers" & year %in% 2027:2028, sum(net_federal_nominal_b) / sum(d_ptc_full_nominal_b)]),
  cbo = c(sum(cbo61734), sum(cbo3385), 0.4, -0.5, -2.1, 1 / 1.2355, NA))
rep[, ratio := model / cbo]; print(rep, digits = 4)
p <- w[, .(scenario, year, d_insured, d_marketplace, d_employer, bench_pct, gross = d_ptc_full_nominal_b, medicaid = led_medicaid_change_nominal_b,
           esi_gain = led_esi_revenue_gain_nominal_b, net = net_federal_nominal_b)]
p[, cbo_deficit_fy := ifelse(scenario == "perm_offers", cbo61734[as.character(year)], cbo3385[as.character(year)])]
print(p, digits = 4)
fwrite(rbind(it[, .(type = "scored", item, model, cbo, ratio, verdict)], rep[, .(type = "reported", item, model, cbo, ratio, verdict = NA_character_)]), file.path(out_dir, "items.csv"))
fwrite(p, file.path(out_dir, "path.csv"))
