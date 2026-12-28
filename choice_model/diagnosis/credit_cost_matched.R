# choice_model/diagnosis/credit_cost_matched.R: core check (c). Credit per new Marketplace enrollee against CBO 60437 Table 3, at similar premium levels. Reads saved tables, runs no model.
# CBO hasn't published premium dollars behind its June 2024 baseline. Proxy: KFF's 2024 benchmark ($477 a month) grown at CBO's September 2023 rates (59273, Figure 8; 2034 = 2033's rate).
# Those rates assume the enhanced credits expire, so the proxy is a little high for a permanent extension.
#   Rscript choice_model/diagnosis/credit_cost_matched.R
suppressPackageStartupMessages(library(data.table))
g23 <- c(4.9, 9.2, 9.3, 5, 5, 4.7, 4.4, 4.6, 4.9, 4.9) / 100                       # 2025-2034
g26 <- c(1.33, 3.8, 4.52, 6.21, 4.46, 4.05, 3.53, 5.2, 4.91, 3.9) / 100              # 2027-2036, CBO 62539 Figure 18
lev <- data.table(measure = "Average benchmark premium, $ a month", cbo_2025_2034 = mean(477 * cumprod(1 + g23)), model_2026 = 625, model_2027_2036 = mean(625 * cumprod(1 + g26)))
# results/v0315_stage4/ is a frozen record: read it only for tables that haven't been rerun since.
saved <- function(f) { p <- file.path("results/v041", f); if (!file.exists(p)) p <- file.path("results/v0315_stage4", f); fread(p) }
perm <- saved("permanent_credits_2026_2036.csv")[year == 2026]; sp <- saved("credit_cost_split_2026.csv")[fpl == "All"]
new_2027_2036 <- round(saved("cbo_60437_comparison.csv")[measure == "Credit per new enrollee ($)", model_full])   # from cbo_60437.R
full <- 1000 * (perm$ptc_b - sp$same_people) / perm$marketplace_m                   # offers respond: the case comparable to CBO, which loses 3.5M from employer coverage
r <- fread("results/diagnosis/credit_per_new_enrollee.csv"); k <- function(b, v) r[band == b][[v]]
cbo <- c(lo_m = 3.4, lo = 7510, hi_m = 3.5, hi = 1000 * (58.1 + 29.0 + 17.1 + 8.9) / 35, all = 5370)   # Table 3; above 400% = ten-year cost over ten years of 3.5M
s <- cbo[["lo_m"]] / (cbo[["lo_m"]] + cbo[["hi_m"]]); lo <- k("below 400", "credit_per_new"); hi <- k("400 and above", "credit_per_new"); fx <- k("all", "credit_per_new")
out <- rbind(lev, data.table(measure = c("Credit per new enrollee, employer offers respond", "Credit per new enrollee, offers fixed", "  below 400% of poverty", "  400% and above", "Share of new enrollees at 400% and above, offers fixed (%)",
  "Gap with offers fixed: from the income mix", "  from credits below 400%", "  from credits at 400% and above"), cbo_2025_2034 = c(5370, 5370, cbo[["lo"]], cbo[["hi"]], 100 * (1 - s), NA, NA, NA),
  model_2026 = c(full, fx, lo, hi, k("400 and above", "share_new_pct"), fx - (s * lo + (1 - s) * hi), s * (lo - cbo[["lo"]]), (1 - s) * (hi - cbo[["hi"]])), model_2027_2036 = c(new_2027_2036, NA, NA, NA, NA, NA, NA, NA)))
fwrite(out, "results/diagnosis/credit_cost_matched.csv"); print(out, digits = 4)
