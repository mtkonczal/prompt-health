# =============================================================================
# run_health_spending.R
# Standalone runner: add health spending distributions to the version 0 person
# file and save a datestamped copy. From the cracking_HISIM2 folder:
#   Rscript base_file/R/health_spending/run_health_spending.R [n_groups] [--refit]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
if (!dir.exists(file.path(root, "base_file"))) stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
args <- commandArgs(trailingOnly = TRUE)
n_groups <- if (length(args) && grepl("^[0-9]+$", args[1])) as.integer(args[1]) else 16L
source(file.path(root, "base_file/R/08_health_spending.R"))
p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v0.rds"))
p <- add_health_spending(p, root, n_groups = n_groups, refit = "--refit" %in% args)
out <- file.path(root, "data/processed/health_spending", sprintf("asec2026_persons_hs_g%d_%s.rds", n_groups, format(Sys.Date(), "%Y-%m-%d")))
saveRDS(p, out)
cat("Saved", out, "\n")
