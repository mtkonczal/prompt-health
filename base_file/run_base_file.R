# =============================================================================
# run_base_file.R
# Build version 0 of a HISIM2-style base file from the Census Bureau's 2026
# CPS ASEC public-use files, and compare base-year coverage to CBO's targets.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript base_file/run_base_file.R
#
# Version 1 covers: person file with HISIM2 inputs, coverage at interview in
# CBO's categories, employer offers and firm size, and health insurance units.
# Not yet: tax units, taxes and MAGI, legal status, Medicaid/marketplace
# eligibility, health spending, reweighting. See base_file/README.md.
# =============================================================================

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
})

root <- normalizePath(".")
if (!dir.exists(file.path(root, "base_file"))) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
for (f in sort(list.files(file.path(root, "base_file/R"), pattern = "\\.R$", full.names = TRUE))) source(f)

raw_dirs <- sort(Sys.glob(file.path(root, "data/raw/census_asec/asec2026_*")))
if (length(raw_dirs) == 0) stop("No Census ASEC 2026 download found under data/raw/census_asec/", call. = FALSE)
raw_dir <- tail(raw_dirs, 1)
out_dir  <- file.path(root, "base_file/output")
data_dir <- file.path(root, "data/processed/base_file")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(data_dir, showWarnings = FALSE, recursive = TRUE)

cat("Reading", basename(raw_dir), "\n")
p <- read_asec(raw_dir, "26")
cat(sprintf("  %s person records, %s households, weighted population %.1f million\n",
            format(nrow(p), big.mark = ","), format(uniqueN(p$PH_SEQ), big.mark = ","), sum(p$wgt) / 1e6))

# ---- Coverage ---------------------------------------------------------------
p <- code_coverage(p)
cov_chk <- coverage_checks(p)
print(cov_chk)
if (any(cov_chk$failures > 0)) warning("Coverage consistency checks failed; see table above.", call. = FALSE)

# ---- Health insurance units --------------------------------------------------
p <- build_hius(p)
h <- summarize_hius(p)
u65 <- p[A_AGE <= 64]
cat(sprintf("\nHIUs: %s units; mean size %.2f; %s people in HIUs with no adult member\n",
            format(nrow(h), big.mark = ","), mean(h$size), format(sum(h$size[h$n_adults == 0]), big.mark = ",")))
cat("HIU size distribution (unweighted HIUs):\n"); print(table(pmin(h$size, 6)))
cat(sprintf("Nondependent children (19-25 living with a parent): %.1f million weighted\n",
            p[nondep_child == TRUE, sum(wgt)] / 1e6))
cat(sprintf("Minors with no parent present attached to another adult's HIU: %.2f million weighted (%.2f million foster children)\n",
            p[unparented_minor == TRUE, sum(wgt)] / 1e6, p[unparented_minor == TRUE & foster_child == TRUE, sum(wgt)] / 1e6))

# ---- Tax filing units (CBO's model, tax_units/) -------------------------------
cat("\nBuilding tax units with the R translation of CBO's model...\n")
tu <- attach_tax_units(p, raw_dir, 2026L, root)
p <- tu$p
cat(sprintf("Tax units: %s returns (%s non-dependent); filing status of non-dependent returns, millions of returns:\n",
            format(nrow(tu$units), big.mark = ","), format(tu$units[dpndnt_return == "No", .N], big.mark = ",")))
# fmwt (head's family weight) is already in millions in CBO's unit file.
print(tu$units[dpndnt_return == "No", .(returns_m = round(sum(fmwt), 1)), by = filing_status][order(-returns_m)])
tu_hiu <- tax_unit_hiu_crosswalk(p)
print(tu_hiu, digits = 3)

# ---- Legal status (07; translation of CBO's legal-status-model) -------------------
cat("\nImputing legal status...\n")
p <- add_legal_status(p, root, verbose = FALSE)
print(p[, .(people_m = round(sum(wgt) / 1e6, 2)), by = .(legal_status)][order(legal_status)])

# ---- Taxes, MAGI, eligibility (06; PolicyEngine-US, cached) -----------------------
cat("\nTaxes, MAGI, and Medicaid/CHIP/PTC eligibility (PolicyEngine-US)...\n")
p <- add_taxes_eligibility_cached(p, root)
stopifnot(all(p[legal_status == 3, pe_immigration_status] == "UNDOCUMENTED"))
pe_val <- validate_taxes_eligibility(p, out_dir)

# ---- Health spending distributions (08; MEPS) -------------------------------------
cat("\nHealth spending distributions (MEPS-HC, 16 groups)...\n")
# D1 decision (2026-11-25, owner sign-off): align MEPS to full NHEA personal
# health care (nhea_phc), scale CPS predictions to aligned MEPS by age/sex group
# (meps_by_group), then one level scalar to CBO's published under-65 mean of
# about $6,700 in 2015 (data paper p. 27). Before the scalar the mean is about
# $5,954; the scalar is about 1.13. The function's own defaults (bsp, none, no
# scalar) still reproduce the published-BSP result of $4,593.
p <- add_health_spending(p, root, verbose = FALSE,
                         alignment = "nhea_phc", calibrate = "meps_by_group",
                         level_target_2015 = 6700)
hs_meta <- attr(p, "hs_meta")
cat(sprintf("Health spending: alignment %s, calibrate %s, level scalar %.4f\n",
            hs_meta$alignment, hs_meta$calibrate, hs_meta$level_scalar))

# ---- Medicaid undercount adjustment (09) -----------------------------------------
cat("\nMedicaid undercount adjustment...\n")
dual_draw <- Sys.getenv("HISIM_DUAL_DRAW", "person")  # D37b: "hiu" builds the v5 variant
dual_seed <- as.integer(Sys.getenv("HISIM_DUAL_SEED", "20260506"))  # D37b noise benchmark; unset = the committed seed
adj <- adjust_medicaid(p, root, dual_draw = dual_draw, seed = dual_seed)
stopifnot(identical(as.integer(adj$seed), dual_seed))
p <- adj$p

# ---- Employer offers (workers ages 19-64) -------------------------------------
# Offer: holds ESI as policyholder, or reports an employer offer (ESIOFFER covers
# workers who are not policyholders, expanded universe). Eligible likewise.
workers <- p[A_AGE >= 19 & A_AGE <= 64 & PEMLR %in% c(1L, 2L) & PEIO1COW %in% c(1:5, 8:10)]
workers[, `:=`(offered = NOW_OWNGRP == 1 | ESIOFFER == 1,
               eligible = NOW_OWNGRP == 1 | ESICOULD == 1)]
offer_tab <- workers[, .(workers_m = sum(wgt) / 1e6,
                         offered_share = weighted.mean(offered, wgt),
                         eligible_share = weighted.mean(eligible, wgt),
                         takeup_if_eligible = weighted.mean(NOW_OWNGRP == 1, wgt * eligible)),
                     by = .(firm_size = factor(NOEMP, 0:6, c("NIU", "<10", "10-24", "25-99", "100-499", "500-999", "1000+")))][order(firm_size)]
cat("\nEmployer offers among employed wage and salary workers 19-64, by firm size:\n")
print(offer_tab, digits = 3)

# ---- Compare to CBO -----------------------------------------------------------
tfile <- file.path(root, "targets/coverage_targets_long.csv")
cmp <- dplyr::bind_rows(
  compare_to_cbo(cps_coverage_counts(p), tfile) |> dplyr::mutate(coverage = "reported"),
  compare_to_cbo(cps_coverage_counts(p, "_adj"), tfile) |> dplyr::mutate(coverage = "adjusted")
)
cat("\nCoverage, millions: CPS ASEC 2026 vs CBO July 2026 report, calendar 2026 (under 65)\n")
print(as.data.frame(cmp |> dplyr::filter(age_group == "under_65", !is.na(cbo)) |>
        dplyr::select(coverage, category, cps, cbo) |>
        tidyr::pivot_wider(names_from = coverage, values_from = cps) |>
        dplyr::mutate(dplyr::across(where(is.numeric), ~ round(.x, 1)))),
      row.names = FALSE)

# ---- Save ---------------------------------------------------------------------
stamp <- format(Sys.Date(), "%Y-%m-%d")
# Output tag: default "v2" (the committed build). HISIM_BASE_TAG writes a separate tagged
# build and tagged tables, leaving every v2 file untouched (D37b checks).
tag <- Sys.getenv("HISIM_BASE_TAG", "v2")
if (tag != "v2") { out_dir <- file.path(out_dir, tag); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE) }
# v2 (2026-11-25): D1 health-spending default. v1 files are kept for comparison.
saveRDS(p, file.path(data_dir, if (tag == "v2") "asec2026_persons_v2.rds" else paste0("asec2026_persons_v2_", tag, ".rds")))
saveRDS(h, file.path(data_dir, if (tag == "v2") "asec2026_hius_v2.rds" else paste0("asec2026_hius_v2_", tag, ".rds")))
saveRDS(tu$units, file.path(data_dir, if (tag == "v2") "asec2026_tax_units_v2.rds" else paste0("asec2026_tax_units_v2_", tag, ".rds")))
readr::write_csv(adj$summary, file.path(out_dir, "medicaid_adjustment_summary.csv"))
readr::write_csv(adj$rates, file.path(out_dir, "medicaid_adjustment_rates.csv"))
readr::write_csv(tu_hiu, file.path(out_dir, "tax_units_vs_hius.csv"))
readr::write_csv(cmp, file.path(out_dir, "coverage_vs_cbo_2026.csv"))
readr::write_csv(offer_tab, file.path(out_dir, "employer_offers_by_firm_size.csv"))
readr::write_csv(cov_chk, file.path(out_dir, "coverage_checks.csv"))
writeLines(c(
  paste("Built:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Source:", basename(raw_dir), "(", paste(readLines(file.path(raw_dir, "download_info.txt")), collapse = "; "), ")"),
  paste("Person records:", nrow(p)), paste("HIUs:", nrow(h)),
  paste("Health spending:", hs_meta$alignment, hs_meta$calibrate, "level scalar", round(hs_meta$level_scalar, 4)),
  paste("R:", R.version.string)
), file.path(out_dir, "build_info.txt"))
cat("\nSaved person and HIU files to", data_dir, "\nSaved comparison tables to", out_dir, "\n")
