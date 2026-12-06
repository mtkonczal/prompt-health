# =============================================================================
# oep_2025_2026_change.R
# The enhanced premium tax credits expired after 2025. CMS open-enrollment
# plan selections for 2025 and 2026 (state-level PUFs, 50 states + DC) show
# what happened, by income and age (counts by FPL band and age band): the real-world counterpart of the model's
# "enhanced -> current law" comparison. First-year data: auto re-enrollment
# and inertia mute the change relative to a steady state (CBO: 2026 coverage
# effect 2.0M vs 3.6M later; effectuated enrollment fell further, about 13%,
# after non-payment). FPL_OTHR (unknown income) kept separately; some
# state-based exchanges report income bands differently (see PUF definitions).
#   Rscript choice_model/validation/oep_2025_2026_change.R
# Writes choice_model/output/oep_2025_2026_change.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
num <- function(x) suppressWarnings(as.numeric(gsub("[$,%]", "", x)))
rd <- function(y) {
  x <- fread(Sys.glob(sprintf("data/raw/cms_oep_%d_2026-11-25/unzipped/%d OEP State-Level Public Use File.csv", y, y)), encoding = "UTF-8", header = TRUE)
  setnames(x, sub("^﻿", "", names(x)))
  x <- x[State_Abrvtn %in% c(state.abb, "DC")]
  if ("Pltfrm" %in% names(x)) x <- x[!duplicated(State_Abrvtn)]
  x[, year := y]; x
}
cols_fpl <- c("FPL_LT100", "FPL_100_138", "FPL_138_150", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500", "FPL_OTHR")
cols_age <- c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64", "Age_GE65")
out <- rbindlist(lapply(c(2025, 2026), function(y) {
  x <- rd(y); n <- num(x$Cnsmr)
  cf <- intersect(c(cols_fpl, cols_age), names(x))
  data.table(year = y, group = c("total", cf),
             people = c(sum(n, na.rm = TRUE), sapply(cf, function(cc) sum(num(x[[cc]]), na.rm = TRUE))))   # columns are counts
}))
w <- dcast(out, group ~ year, value.var = "people")
setnames(w, c("2025", "2026"), c("y2025", "y2026"))
w[, `:=`(y2025_m = round(y2025 / 1e6, 3), y2026_m = round(y2026 / 1e6, 3), pct_change = round(100 * (y2026 / y2025 - 1), 1))]
ord <- c("total", cols_fpl, cols_age)
w <- w[order(match(group, ord))]
print(w[, .(group, y2025_m, y2026_m, pct_change)])
fwrite(w[, .(group, y2025_m, y2026_m, pct_change)], "choice_model/output/oep_2025_2026_change.csv")
