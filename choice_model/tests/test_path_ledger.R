# Unit test: path ledger prices (grid addendum 2026-12-08). No model run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_path_ledger.R
suppressPackageStartupMessages(library(data.table))
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
A1 <- LEDGER_A1_PATH; A2 <- LEDGER_A2_PATH
stopifnot(identical(rownames(A1$out), LEDGER_A1$group), identical(rownames(A2$enr), LEDGER_A1$group))
# Transcription: groups sum to the printed subtotals (rounding: within $2B and 0.2M).
stopifnot(all(abs(colSums(A1$out) - A1$subtotal) <= 2), all(abs(colSums(A2$enr) - A2$subtotal) <= 0.2))
# The year tables agree with the static FY2026 constants.
stopifnot(all(A1$out[, "2026" == as.character(A1$fy)] == LEDGER_A1$fed_outlay_fy2026_B),
          all(A2$enr[, A2$cy == 2026] == LEDGER_A1$enroll_cy2026_m), all(A2$enr[, A2$cy == 2025] == LEDGER_A1$enroll_cy2025_m))
# FY2026 per-enrollee table identical to the static one; the exclusion index is 1 in 2026 and rising.
stopifnot(identical(ledger_medicaid_per_enrollee_year(2026), ledger_medicaid_per_enrollee()))
stopifnot(ledger_esi_index(2026) == 1, all(diff(sapply(2026:2036, ledger_esi_index)) > 0))
stopifnot(abs(ledger_esi_index(2034) - (743 / (0.75 * 170.1 + 0.25 * 169.8)) / (471 / (0.75 * 166.5 + 0.25 * 165.5))) < 1e-12)
cat(sprintf("ESI index 2034 %.4f; ACA-adult per enrollee FY2026 $%.0f, FY2034 $%.0f\n", ledger_esi_index(2034),
            ledger_medicaid_per_enrollee_year(2026)$per_enrollee_fed[1], ledger_medicaid_per_enrollee_year(2034)$per_enrollee_fed[1]))
cat("test_path_ledger: all passed\n")
