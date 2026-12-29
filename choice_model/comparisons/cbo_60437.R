# cbo_60437.R: permanent credits beside CBO's June 2024 letter (publication 60437), which splits added credit cost by enrollee type.
# CBO: averages over 2025-2034, June 2024 baseline. Model: calendar 2027-2036. Reads saved tables; runs no model.
#   Rscript choice_model/comparisons/cbo_60437.R
suppressPackageStartupMessages(library(data.table)); D <- "results/v044/"   # results/v0315_stage4/ is a frozen record
# The 2026 credit split comes from credit_cost_split.R; until that is rerun, the saved v0.3.15 split is read.
sp <- paste0(D, "credit_cost_split_2026.csv"); if (!file.exists(sp)) sp <- "results/v0315_stage4/credit_cost_split_2026.csv"
full <- fread(paste0(D, "permanent_credits_2026_2036.csv"))[year >= 2027]; grad <- fread(paste0(D, "permanent_credits_gradual_2026_2036.csv"))[year >= 2027]
r <- fread(sp)[fpl == "All"]; tot26 <- fread(paste0(D, "permanent_credits_2026_2036.csv"))[year == 2026, ptc_b]
# The new-enrollee share is solved for 2026 with full employer response only (offer changes counted as new) and held for all years.
share <- 1 - r$same_people / tot26; s <- function(x) x[, .(mkt = mean(marketplace_m), esi = mean(employer_m), ptc = sum(ptc_b))]; f <- s(full); g <- s(grad)
out <- data.table(measure = c("Marketplace gain, yearly average (M)", "Employer coverage change, yearly average (M)", "Added credits, ten years ($B)", "Share of added credits from new enrollees (%)", "Credit per new enrollee ($)"),
  model_full = c(f$mkt, f$esi, f$ptc, 100 * share, 1000 * share * f$ptc / (10 * f$mkt)), model_gradual = c(g$mkt, g$esi, g$ptc, NA, NA),
  cbo_60437 = c(6.9, -3.5, 415, 89, 5370))
print(out, digits = 4); fwrite(out, paste0(D, "cbo_60437_comparison.csv"))
