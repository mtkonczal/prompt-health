# Builds choice_model/data/pl119_71301_cell_shares.csv: for each legal-status raking cell (CBO's region/country code x six age
# groups, the cells the person file carries as legal_cell_country / legal_cell_age), the share of lawfully present noncitizens who
# lose credit eligibility under P.L. 119-21 sec. 71301 (from 2027): INA nonimmigrants, refugees and asylees, against those plus
# LPRs, who keep it. Source: the OHSS controls the legal-status model already uses (base_file/R/legal_status/ls_ohss_controls.R):
# resident LPRs Jan 1 2025, resident nonimmigrants FY2024, refugee and asylee flows FY2024. OHSS publishes age and country margins
# separately, so each source's cell count is total x age share x country share (independence within source; owner ruling 2026-12-08).
# Run from the repository root: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/pl119_71301_shares.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1)
root <- normalizePath(".")
for (f in list.files("base_file/R/legal_status", pattern = "^ls_.*\\.R$", full.names = TRUE)) source(f)
o <- build_ohss_controls(root)
src <- c("LPR", "INA", "refugees", "affirmative_asylees", "defensive_asylees")
tot <- setNames(o$totals$total, o$totals$source)[src]
d <- o$dists[source %in% src]
age <- d[dim == "age", .(source, age = as.integer(category), p_age = percent / 100)]
cty <- d[dim == "region_country", .(source, country = as.integer(category), country_label = label, p_cty = percent / 100)]
x <- merge(age, cty, by = "source", allow.cartesian = TRUE)
x[, count := tot[source] * p_age * p_cty]
x[, barred := source != "LPR"]
out <- x[, .(country_label = country_label[1], count_all = sum(count), count_barred = sum(count[barred])), by = .(country, age)]
out[, share_barred := fifelse(count_all > 0, count_barred / count_all, 0)]
setorder(out, country, age)
stopifnot(abs(out[, sum(count_all)] - sum(tot)) < 1, abs(out[, sum(count_barred)] - sum(tot[-1])) < 1)
fwrite(out, "choice_model/data/pl119_71301_cell_shares.csv")
cat(sprintf("wrote %d cells; barred %.2fM of %.2fM (%.1f%%)\n", nrow(out), sum(tot[-1]) / 1e6, sum(tot) / 1e6, 100 * sum(tot[-1]) / sum(tot)))
print(out[, .(count_all_m = round(sum(count_all) / 1e6, 2), share = round(sum(count_barred) / sum(count_all), 3)), by = country_label])
print(out[, .(share = round(sum(count_barred) / sum(count_all), 3)), by = age])
