# =============================================================================
# run_legal_status_checks.R
# Standalone run of the legal-status imputation on the saved v0 person file,
# with validation output. Does not modify the person file.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript base_file/R/legal_status/run_legal_status_checks.R
#
# Writes:
#   base_file/output/legal_status_checks.csv        counts vs benchmarks
#   base_file/output/legal_status_ohss_margins.csv  OHSS margins, tagged, net
# =============================================================================

suppressPackageStartupMessages(library(data.table))

root <- normalizePath(".")
if (!dir.exists(file.path(root, "base_file"))) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
source(file.path(root, "base_file/R/07_legal_status.R"))
source(file.path(root, "base_file/R/legal_status/ls_checks.R"))

p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v0.rds"))
p <- add_legal_status(p, root)

chk <- legal_status_checks(p, root)
options(width = 200)
cat("\nLegal-status checks (millions unless noted)\n")
print(chk[, .(section, measure = substr(measure, 1, 70), age_group, value_m, benchmark_m, benchmark_year)], nrows = 500)

info <- attr(p, "legal_status_info")
out_dir <- file.path(root, "base_file/output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
fwrite(chk, file.path(out_dir, "legal_status_checks.csv"))
fwrite(info$margins, file.path(out_dir, "legal_status_ohss_margins.csv"))
cat("\nSaved legal_status_checks.csv and legal_status_ohss_margins.csv to", out_dir, "\n")
cat("Run date:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "; seed:", info$seed, "\n")
