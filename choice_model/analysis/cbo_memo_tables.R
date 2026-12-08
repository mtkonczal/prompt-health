# =============================================================================
# cbo_memo_tables.R: tables for the CBO-style memo (docs/research/results/cbo_style_memo_permanent_eptc.md).
# Presentation only: converts registered runs to CBO's fiscal-year table layout. Nothing is re-estimated.
# Inputs: choice_model/output/projection_aligned_v_item3.csv (item 3 run, perm_offers and s3385_offers, --ledger)
#         results/grid/grid_path_ledger_2026_34.csv, results/grid/grid_static_totals.csv (grid run)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/cbo_memo_tables.R
# Output: results/cbo_memo/ (budget_fy.csv, coverage_cy.csv)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
d <- fread("choice_model/output/projection_aligned_v_item3.csv")
stopifnot(!anyDuplicated(d[, .(year, scenario, measure)]))
out_dir <- "results/cbo_memo"; dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

lines <- c(gross = "d_ptc_full_nominal_b", medicaid = "led_medicaid_change_nominal_b", esi_gain = "led_esi_revenue_gain_nominal_b",
           net = "net_federal_nominal_b")
cov <- c(insured = "d_insured", marketplace = "d_marketplace", medicaid = "d_medicaid", outside = "d_outside", employer = "d_employer",
         bench_pct = "bench_pct")

# Fiscal years by the ledger's convention (ledger_fiscal): FY t = 0.75 CY t + 0.25 CY t-1; a calendar year without the policy is 0.
# CBO's fiscal year starts October 1, so FY2026 holds October-December 2025, before the policy in either estimate.
to_fy <- function(cy, fy_years) { v <- function(y) { r <- cy[year == y, value]; if (length(r)) r else 0 }
  vapply(fy_years, function(t) 0.75 * v(t) + 0.25 * v(t - 1), 0) }

fy_years <- 2026:2035
bud <- rbindlist(lapply(c("perm_offers", "s3385_offers"), function(sc) rbindlist(lapply(names(lines), function(ln) {
  cy <- d[scenario == sc & measure == lines[[ln]], .(year, value)]
  v <- to_fy(cy, fy_years)
  data.table(scenario = sc, line = ln, fy = c(as.character(fy_years), "2026-2030", "2026-2035"), value_b = c(v, sum(v[1:5]), sum(v)))
}))))
# Identity: gross + Medicaid - exclusion revenue gain = net, in every cell.
chk <- dcast(bud, scenario + fy ~ line, value.var = "value_b")
stopifnot(chk[, max(abs(gross + medicaid - esi_gain - net))] < 1e-9)
print(dcast(bud, scenario + line ~ fy, value.var = "value_b")[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 1) else x)])
fwrite(bud, file.path(out_dir, "budget_fy.csv"))

cv <- d[scenario %in% c("perm_offers", "s3385_offers") & measure %in% cov]
cv[, line := names(cov)[match(measure, cov)]]
cvw <- dcast(cv, scenario + year ~ line, value.var = "value")
setcolorder(cvw, c("scenario", "year", names(cov)))
print(cvw, digits = 3)
fwrite(cvw, file.path(out_dir, "coverage_cy.csv"))

# Grid arms (registered at b304bec / 358a4f7): 2026 static and calendar 2026-34 net, for the alternative-designs table.
gl <- fread("results/grid/grid_path_ledger_2026_34.csv")
print(gl[, .(net_2026_34 = sum(net), gross_2026_34 = sum(gross)), by = arm], digits = 4)
