# =============================================================================
# acs_model_side_thresholds.R
# MODEL SIDE ONLY (ACS age-by-income test prep, D34). Appends labeled rows to
# results/aca_ptc_reconciliation/acs_test/model_side.csv. Reads the trace unit file; no ACS file.
# Universe available in the trace: MARKETPLACE alternatives only (singles mB/mS/mG; family own plans and
# split ESI + marketplace members). Off-exchange alternatives (oB/oS/oG) are NOT stored in the trace
# file, so these rows are labeled coverage = "marketplace_only".
# For annual FPL thresholds 350, 400, 450 (>=), under 65: (A1) enhanced-stock share aged 50-64;
# (A2) net change enhanced minus current law by own-age band (0-18, 19-34, 35-49, 50-64), people,
# and the 50-64 share of the net change.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_model_side_thresholds.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
units_rds <- "choice_model/output/trace_aca_ptc_terms_units.rds"
out_csv <- "results/aca_ptc_reconciliation/acs_test/model_side.csv"
tr <- readRDS(units_rds)
m <- tr$members[side %in% c("base", "scen")]
m[tr$units, on = c("type", "u"), fpl_annual := i.fpl]
m[, age_band := fcase(age <= 18, "a00_18", age <= 34, "a19_34", age <= 49, "a35_49", default = "a50_64")]
stopifnot(max(m$age) <= 64)
md5 <- unname(tools::md5sum(units_rds))
rows <- rbindlist(lapply(c(350, 400, 450), function(th) {
  x <- m[!is.na(fpl_annual) & fpl_annual >= th, .(people = sum(people)), keyby = .(side, age_band)]
  w <- dcast(x, age_band ~ side, value.var = "people", fill = 0)
  w[, net := scen - base]
  lab <- paste0("ge", th, "_annual")
  rbind(
    data.table(kind = "A1_marketplace_only", fpl_def = lab, side = "scen", metric = "share_50_64_of_all_ages", value = w[age_band == "a50_64", scen] / w[, sum(scen)]),
    data.table(kind = "A1_marketplace_only", fpl_def = lab, side = "scen", metric = "people_m_all_ages", value = w[, sum(scen)] / 1e6),
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = paste0("net_people_m_", w$age_band), value = w$net / 1e6),
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = "net_people_m_all_ages", value = w[, sum(net)] / 1e6),
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = "share_50_64_of_net_change", value = w[age_band == "a50_64", net] / w[, sum(net)]))
}))
rows[, units_rds_md5 := md5]
old <- fread(out_csv)
old <- old[!grepl("_marketplace_only$", kind)]                 # idempotent re-run
fwrite(rbind(old, rows, fill = TRUE), out_csv)
print(rows[, .(kind, fpl_def, metric, value = round(value, 4))])
