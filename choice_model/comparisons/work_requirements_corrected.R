# =============================================================================
# work_requirements_corrected.R: work requirements with the corrections for school, household income, SNAP, Indian Health, caregivers and the child rule.
# Eight cases: paperwork losses of 2%, 7%, 13% and 21%, with income counted by tax unit or by person. Under review; don't cite. Employers respond fully.
# Needs the raw Census file (Rscript get_data.R census).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/work_requirements_corrected.R [OUT_DIR]     about 20 minutes
# =============================================================================
suppressPackageStartupMessages({library(data.table); library(Matrix)}); setDTthreads(1L); options(width = 170)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(TRUE); out <- if (length(args)) args[1] else "results/v044"; dir.create(out, showWarnings = FALSE, recursive = TRUE)
bc <- policy_base(); cases <- CJ(household_income = c("tax_unit", "person"), paperwork_rate = c(0.02, 0.07, 0.13, 0.21), sorted = FALSE)
rows <- lapply(seq_len(nrow(cases)), function(i) {
  x <- cases[i]
  r <- run_policy(bc, "work_requirements", "full", school = "full_time", household_income = x$household_income, snap = TRUE, indian_health = TRUE,
                  caregivers = "household", child_rule = "caretakers", paperwork = "rate", paperwork_rate = x$paperwork_rate)$row
  stopifnot(isTRUE(r$converged), abs(r$coverage_sum_check) < 1e-6); invisible(gc()); cbind(x, r)
})
r <- rbindlist(rows, fill = TRUE); fwrite(r, file.path(out, "work_requirements_corrected.csv")); print(r[, .(household_income, paperwork_rate, insured_m, medicaid_m, net_federal_b)], digits = 4)
