# =============================================================================
# acs_model_side.R
# MODEL SIDE ONLY for the planned ACS PUMS age-by-income test (D34; Reviewer2 ruling 5).
# Reads the trace unit file; reads no ACS file.
#
# Universe: modeled under-65 on-exchange marketplace people (trace members table; family people are
# covered members, with dollars not used here). Sides: base = current law CY2026, scen = enhanced
# CY2026, entrant = registered proportional entrant allocation (scen x unit entrant share).
# Income: ANNUAL FPL (pe_aca_magi_fpl_pct: tax-unit ACA MAGI over the 2025 HHS guideline, CY2025
# incomes) and, for reference, PROJECTED FPL (fpl_proj, the model's credit income). Threshold: >= 400.
# Ages: own age, bands child 0-18, 19-34, 35-49, 50-64; key share = 50-64 among all ages and among adults 19-64.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_model_side.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
units_rds <- "choice_model/output/trace_aca_ptc_terms_units.rds"
out_dir <- "results/aca_ptc_reconciliation/acs_test"
tr <- readRDS(units_rds)
units <- tr$units; members <- tr$members
m <- members[side %in% c("base", "scen", "entrant")]
m[units, on = c("type", "u"), `:=`(fpl_annual = i.fpl, fpl_proj = i.fpl_proj)]
m[, age_band := fcase(age <= 18, "a00_18", age <= 34, "a19_34", age <= 49, "a35_49", default = "a50_64")]
stopifnot(max(m$age) <= 64)

tab <- function(def) {
  f <- if (def == "annual") m$fpl_annual else m$fpl_proj
  x <- m[!is.na(f) & f >= 400]
  by_age <- x[, .(people = sum(people)), keyby = .(side, age_band)]
  by_age[, share_all_ages := people / sum(people), by = side]
  by_age[age_band != "a00_18", share_adults := people / sum(people), by = side]
  by_age[, `:=`(fpl_def = def, people_m = people / 1e6)][, people := NULL][]
}
ages <- rbind(tab("annual"), tab("projected"))
key <- ages[age_band == "a50_64", .(fpl_def, side, metric = "share_50_64_ge400", share_all_ages, share_adults, people_m)]
# Current law vs enhanced change by age band at >= 400% (annual and projected).
chg <- dcast(ages, fpl_def + age_band ~ side, value.var = "people_m")
chg[, decline_scen_to_base := 1 - base / scen]
tot <- ages[, .(people_m = sum(people_m)), by = .(fpl_def, side)]
model_side <- rbind(
  key[, .(kind = "endpoint_candidate", fpl_def, side, metric = "share_50_64_of_all_ages_ge400", value = share_all_ages)],
  key[, .(kind = "endpoint_candidate", fpl_def, side, metric = "share_50_64_of_adults_19_64_ge400", value = share_adults)],
  tot[, .(kind = "level", fpl_def, side, metric = "people_ge400_m", value = people_m)],
  chg[, .(kind = "change", fpl_def, side = "scen_to_base", metric = paste0("decline_", age_band), value = decline_scen_to_base)],
  ages[, .(kind = "age_distribution_ge400", fpl_def, side, metric = paste0("share_", age_band), value = share_all_ages)])
model_side[, units_rds_md5 := unname(tools::md5sum(units_rds))]
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(model_side, file.path(out_dir, "model_side.csv"))
print(model_side[kind != "age_distribution_ge400"], digits = 4)
