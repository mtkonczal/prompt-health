# =============================================================================
# 12_uninsured_wealth.R
# Session 10 (2026-11-26): wealth for CBO's 2021 uninsured cost structure.
# Switch prm$un_wealth (default off); the cost itself is
# uninsured_cost() in R/04_utility.R, parameters in R/00_params.R.
#
# Wealth comes from base_file/run_wealth_impute.R: SCF 2022 net worth and
# liquid assets (2025 dollars) hot-decked onto every HIU of base file v4 by
# predictive mean matching (method and validation in base_file/R/12_wealth.R
# and choice_model/README.md, "Wealth-based uninsured cost"). Every member of
# an HIU carries the HIU's wealth; a family's cap and theta(w) apply to each
# uninsured member separately (as the income cap always has). Flagged: a
# family-level cap would be closer to CBO's household budget logic.
# prm$wealth_file sets the file (path relative to the project root); no environment read.
# =============================================================================

cm_wealth_file <- function(f = "data/processed/base_file/asec2026_hiu_wealth_v4.rds") {
  if (!file.exists(f)) stop("Wealth file ", f, " not found: run Rscript base_file/run_wealth_impute.R", call. = FALSE)
  f
}

# Adds liq and networth (by reference) to a data.table carrying hiu_id.
cm_attach_wealth <- function(x, file = "data/processed/base_file/asec2026_hiu_wealth_v4.rds") {
  w <- readRDS(cm_wealth_file(file))
  i <- match(x$hiu_id, w$hiu_id)
  if (anyNA(i)) stop(sprintf("%d units have no imputed wealth (base file and wealth file out of step).", sum(is.na(i))), call. = FALSE)
  data.table::set(x, j = "liq", value = w$liq[i])
  data.table::set(x, j = "networth", value = w$networth[i])
  invisible(x)
}
