# =============================================================================
# run_marketplace_adjust.R
# Base file v4 = v3 with marketplace coverage calibrated to CMS 2026 data
# (R/11_marketplace_adjust.R): CBO's baseline marketplace level, CMS's mix by
# state group, age and (projected) income.
#   Rscript base_file/run_marketplace_adjust.R [cbo|cms]
# Reads data/processed/base_file/asec2026_persons_v3.rds. Writes
#   data/processed/base_file/asec2026_persons_v4.rds        (level "cbo", default)
#   data/processed/base_file/asec2026_persons_v4_cmslevel.rds (level "cms", sensitivity)
# and base_file/output/marketplace_adjustment_*.csv. Deterministic (fixed seeds).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "base_file/R"), pattern = "\\.R$", full.names = TRUE))) source(f)
tag <- Sys.getenv("HISIM_BASE_TAG", "v2"); tg <- if (tag == "v2") "" else paste0("_", tag)
out_tag <- if (tag == "v2") file.path(root, "base_file/output") else file.path(root, "base_file/output", tag)
dir.create(out_tag, showWarnings = FALSE, recursive = TRUE)
args <- commandArgs(trailingOnly = TRUE)
level <- if (length(args)) args[1] else "cbo"
sfx <- if (level == "cbo") "" else "_cmslevel"

p3 <- readRDS(file.path(root, paste0("data/processed/base_file/asec2026_persons_v3", tg, ".rds")))
p4 <- data.table::copy(p3)
adj <- adjust_marketplace(p4, root, level = level)
p4 <- adj$p

out <- out_tag
fwrite(adj$summary, file.path(out, sprintf("marketplace_adjustment_summary%s.csv", sfx)))
fwrite(adj$income, file.path(out, sprintf("marketplace_adjustment_income%s.csv", sfx)))
fwrite(rbind(adj$age[, .(dim = "age", key = age_band, model_m, model_share, cms_share)],
             adj$group[, .(dim = "state_group", key = state_group, model_m, model_share, cms_share)]),
       file.path(out, sprintf("marketplace_adjustment_age_group%s.csv", sfx)))
fwrite(adj$relabel_rates, file.path(out, sprintf("marketplace_adjustment_rates%s.csv", sfx)))
fwrite(adj$shift, file.path(out, sprintf("marketplace_adjustment_income_shift%s.csv", sfx)))

# Coverage totals vs CBO (must be unchanged except the marketplace split).
tfile <- file.path(root, "targets/coverage_targets_long.csv")
c3 <- as.data.table(compare_to_cbo(cps_coverage_counts(p3, "_adj"), tfile))[age_group == "under_65" & !is.na(cbo), .(category, cbo, v3 = cps)]
c4 <- as.data.table(compare_to_cbo(cps_coverage_counts(p4, "_adj"), tfile))[age_group == "under_65" & !is.na(cbo), .(category, v4 = cps)]
cmp <- merge(c3, c4, by = "category")
cat("\nCoverage under 65, millions, CBO July 2026 vs v3 and v4:\n"); print(cmp[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 2) else z)])
M <- function(x) round(sum(x) / 1e6, 2)
split <- rbind(p3[A_AGE <= 64, .(file = "v3", marketplace = M(wgt * cov_marketplace_adj), offmarket = M(wgt * cov_offmarket_adj))],
               p4[A_AGE <= 64, .(file = paste0("v4", sfx), marketplace = M(wgt * cov_marketplace_adj), offmarket = M(wgt * cov_offmarket_adj))])
cat("\nNongroup split under 65 (CBO 2026, all ages: marketplace 16.89, outside 3.12, BHP 0.97):\n"); print(split)
stopifnot(abs(cmp[category == "nongroup_and_bhp", v4 - v3]) < 1e-6, abs(cmp[category == "uninsured", v4 - v3]) < 1e-6,
          abs(cmp[category == "employment_based", v4 - v3]) < 1e-6, abs(cmp[category == "medicaid_chip", v4 - v3]) < 1e-6)
attr(p4, "marketplace_adjust") <- list(level = level, target = adj$target, seed = adj$seed, built = format(Sys.time()))
fn <- file.path(root, sprintf("data/processed/base_file/asec2026_persons_v4%s%s.rds", sfx, tg))
saveRDS(p4, fn)
cat("\nSaved", fn, "\n")
