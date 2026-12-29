# Build the pre-expiration base. The 2025 ASEC reports 2024 annual income
# and coverage at interview in 2025. Use only 2025 program and OEP inputs.
#
# Not built the same way as the 2026 file. Keep this in mind when comparing years:
# Census weights (no reweight to CBO's population), reported coverage with no
# Medicaid undercount adjustment (cov_*_adj starts equal to cov_*), and observed
# citizens coded not lawfully present are set back to lawfully present.
library(data.table)
setDTthreads(1)
root <- normalizePath(".")
for (f in sort(list.files("base_file/R", pattern = "\\.R$", full.names = TRUE))) source(f)
args <- commandArgs(TRUE)
trim <- if (length(args)) as.numeric(args[1]) else 0
stopifnot(trim %in% c(0, 2.3e6))
raw <- file.path(root, "data/raw/census_asec/asec2025_2026-11-24")
dest <- file.path(root, "data/processed/base_file")
out <- file.path(dest, if (trim == 0) "asec2025_persons_v6.rds" else "asec2025_persons_v6_trim.rds")

p <- attach_tax_units(build_hius(code_coverage(read_asec(raw, "25"))), raw, 2025L, root)$p
p <- add_legal_status(p, root, survey_year = 2025L)
# OHSS raking can deflate tagged statuses. Preserve observed citizenship in
# the published CPS field when the imputation assigns an unlawful status.
citizen_correction <- p[PRCITSHP %in% 1:4 & legal_status == 3L, pid]
p[pid %in% citizen_correction, `:=`(legal_status = 2L, lawful_present = TRUE, p_lawful = 1,
                                   legal_status_method = "reported_citizenship")]
cat(sprintf("Preserved observed citizenship for %d records in %d households.
",
            length(citizen_correction), p[pid %in% citizen_correction, uniqueN(PH_SEQ)]))
# The legacy income reader expects pppub26.csv. Give it a local alias of the
# actual 2025 file while keeping the cached 2026 runner and its inputs intact.
staging <- tempfile("asec25-policyengine-")
dir.create(file.path(staging, "csv"), recursive = TRUE)
stopifnot(file.symlink(file.path(raw, "csv/pppub25.csv"), file.path(staging, "csv/pppub26.csv")))
pe_dir <- file.path(dest, "policyengine_2025")
pe_file <- file.path(pe_dir, "asec2025_inputs_with_taxes.rds")
# Use the five-year immigration bar in the 2025 coverage year. Keep the
# protected 2026 helper and its cached inputs intact.
years_since_entry <- pe_years_since_entry
pe_years_since_entry <- function(peinusyr, year = 2025L) years_since_entry(peinusyr, year)
run_pe <- function(people) {
  add_taxes_eligibility(people, root, raw_dir = staging, work_dir = pe_dir,
                        script = file.path(root, "base_file/policyengine/run_pe_2025.py"))
}
cache_changed <- TRUE
if (file.exists(pe_file)) {
  ready <- readRDS(pe_file)
  stopifnot(identical(ready$pid, p$pid), identical(ready$wgt, p$wgt))
  changed <- p$pid[p$legal_status != ready$legal_status]
  stopifnot(all(changed %in% citizen_correction))
  cache_changed <- length(changed) > 0L
  if (cache_changed) {
    hh <- p[pid %in% changed, unique(PH_SEQ)]
    # All tax, household and HIU entities affected by the correction are
    # contained in the selected households. Preserve the other PE results.
    corrected <- run_pe(p[PH_SEQ %in% hh])
    i <- match(corrected$pid, ready$pid)
    stopifnot(!anyNA(i), setequal(names(ready), names(corrected)))
    for (col in setdiff(names(corrected), "pid")) set(ready, i, col, corrected[[col]])
  }
  p <- ready
} else {
  p <- run_pe(p)
}
stopifnot(all(p[PRCITSHP %in% 1:4, lawful_present]),
          all(p[PRCITSHP %in% 1:4, pe_immigration_status == "CITIZEN"]))
if (cache_changed) {
  pe_tmp <- tempfile("asec2025-taxes-", pe_dir, fileext = ".rds")
  saveRDS(p, pe_tmp)
  stopifnot(file.rename(pe_tmp, pe_file))
}
unlink(staging, recursive = TRUE)
# 62539 publishes 2025 age-specific Medicaid component totals but does not
# publish the cross-category age-specific controls required by adjust_medicaid.
# Preserve reported coverage outside the CMS nongroup adjustment.
coverage <- c("cov_medicaid", "cov_esi", "cov_nongroup", "cov_marketplace", "cov_offmarket",
              "cov_other", "cov_medicare", "uninsured")
p[, (paste0(coverage, "_adj")) := .SD, .SDcols = coverage]
p[, `:=`(medicaid_chip_elig_rules = pe_medicaid_eligible | pe_chip_eligible,
         medicaid_chip_elig_hisim = pe_medicaid_eligible | pe_chip_eligible | cov_medicaid == 1)]
p <- add_health_spending(p, root, alignment = "nhea_phc", calibrate = "meps_by_group",
                        model_year = 2025L, asec_dir = raw, write_checks = FALSE)
m <- adjust_marketplace(p, root, level = "cms", year = 2025L, improper_enr_trim = trim)
p <- m$p
setattr(p, "v6_meta", list(survey_year = 2025L, income_year = 2024L, coverage_year = 2025L,
                          oep_year = 2025L, improper_enr_trim = trim, mkt_targets = m$summary,
                          citizen_status_corrections = length(citizen_correction)))
tmp <- tempfile("asec2025-", dest, fileext = ".rds")
saveRDS(p, tmp)
stopifnot(file.rename(tmp, out))
cat("Wrote", out, "\n")
