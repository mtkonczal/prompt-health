# =============================================================================
# run_reweight.R
# Base file v3 = v2 reweighted to CBO's population (R/10_reweight.R).
#   Rscript base_file/run_reweight.R
# Reads data/processed/base_file/asec2026_persons_v2.rds; writes _v3.rds and
# base_file/output/reweight_checks.csv. Weights only; nothing else changes.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "base_file/R"), pattern = "\\.R$", full.names = TRUE))) source(f)
proj <- Sys.glob(file.path(root, "data/raw/cbo_demographic_projections_2026-01_*/unzipped/57059-2026-01-Demographic-Projections"))[1]
tag <- Sys.getenv("HISIM_BASE_TAG", "v2")   # D37b: "v2" = committed chain; any other tag = separate tagged chain
tg <- if (tag == "v2") "" else paste0("_", tag)
dual_draw <- Sys.getenv("HISIM_DUAL_DRAW", "person")
out_tag <- if (tag == "v2") file.path(root, "base_file/output") else file.path(root, "base_file/output", tag)
dir.create(out_tag, showWarnings = FALSE, recursive = TRUE)
p2 <- readRDS(file.path(root, paste0("data/processed/base_file/asec2026_persons_v2", tg, ".rds")))
p3 <- reweight_to_cbo(p2, proj)
# Re-run the Medicaid undercount adjustment (R/09) on the new weights: its
# adult targets were CBO's coverage rates times the CPS population; with the
# CBO population they become CBO's levels. Deterministic (fixed seed).
dual_seed <- as.integer(Sys.getenv("HISIM_DUAL_SEED", "20260506"))  # D37b noise benchmark; this call sets the final file
adj <- adjust_medicaid(p3, root, verbose = FALSE, dual_draw = dual_draw, seed = dual_seed)
stopifnot(identical(as.integer(adj$seed), dual_seed))
p3 <- adj$p
fwrite(cbind(adj$rates, seed = adj$seed, dual_draw = dual_draw), file.path(out_tag, "medicaid_adjustment_rates_v3.csv"))
fwrite(adj$summary, file.path(out_tag, "medicaid_adjustment_summary_v3.csv"))

M <- function(x) round(sum(x) / 1e6, 2)
chk <- p3[, .(census_m = M(wgt_census), cbo_civ_m = M(wgt_cbo_civ), cbo_ss_area_m = M(wgt)),
          by = .(age = fcase(A_AGE < 19, "0-18", A_AGE < 65, "19-64", default = "65+"))][order(age)]
chk <- rbind(chk, data.table(age = "under 65", census_m = M(p3[A_AGE < 65, wgt_census]), cbo_civ_m = M(p3[A_AGE < 65, wgt_cbo_civ]),
                             cbo_ss_area_m = M(p3[A_AGE < 65, wgt])))
cat("Population by stage, millions:\n"); print(chk)
cat(sprintf("Stage-2 ratios (SS area / CBO-adjusted CPS) by 5-year age x sex: min %.3f, median %.3f, max %.3f\n",
            min(attr(p3, "reweight_meta")$stage2$r2), median(attr(p3, "reweight_meta")$stage2$r2), max(attr(p3, "reweight_meta")$stage2$r2)))
cat(sprintf("Undocumented (legal_status 3): %.2fM -> %.2fM (CBO 13.1M in 2023)\n", M(p3[legal_status == 3, wgt_census]), M(p3[legal_status == 3, wgt])))

tfile <- file.path(root, "targets/coverage_targets_long.csv")
cmp <- compare_to_cbo(cps_coverage_counts(p3, "_adj"), tfile)
cmp2 <- compare_to_cbo(cps_coverage_counts(p2, "_adj"), tfile)
out <- merge(as.data.table(cmp2)[age_group == "under_65" & !is.na(cbo), .(category, cbo, v2 = cps)],
             as.data.table(cmp)[age_group == "under_65" & !is.na(cbo), .(category, v3 = cps)], by = "category")
cat("\nCoverage under 65, millions (adjusted CPS coverage), CBO July 2026 vs v2 and v3 (CBO weights, Medicaid adjustment re-run):\n"); print(out[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 1) else z)])
saveRDS(p3, file.path(root, paste0("data/processed/base_file/asec2026_persons_v3", tg, ".rds")))
fwrite(rbind(chk[, .(measure = paste("population", age), census = census_m, cbo_civ = cbo_civ_m, v3 = cbo_ss_area_m)],
             out[, .(measure = paste("coverage", category), census = v2, cbo_civ = NA, v3 = v3)], fill = TRUE),
       file.path(out_tag, "reweight_checks.csv"))
cat("\nSaved data/processed/base_file/asec2026_persons_v3.rds\n")
