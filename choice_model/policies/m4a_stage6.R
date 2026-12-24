# choice_model/policies/m4a_stage6.R: Medicare for America, stage 6: our employer results beside Avalere's estimate of Medicare Extra. No tuning. NOT A SCORE.
#   Rscript choice_model/policies/m4a_stage6.R        (after 12_m4a_stage5.R)
# Avalere: Center for American Progress, "Medicare Extra," July 23, 2019, Table 2 (people in 2031, millions, all ages, low-cost option). Different bill, year and population, so compare shares.
suppressPackageStartupMessages(library(data.table))
a <- data.table(source = "Avalere, Medicare Extra, 2031", preference = NA_character_, employers = "Price response", before_m = 154, choice_m = 18, small_m = 9, large_m = 5, after_m = 121, uninsured_covered_m = 35)
D <- fread("results/policies/m4a_stage5_sources.csv"); R <- fread("results/policies/m4a_stage5_cases.csv"); x <- merge(R[, .(preference, employers, before_m = employer_before_m, after_m = employer_after_m)], D, by = c("preference", "employers"), all.x = TRUE)
x[employers == "No firm drops", `:=`(choice_m = before_m - after_m, small_m = 0, large_m = 0)]; x[, `:=`(source = "PROMPT, Medicare for America, 2026", uninsured_covered_m = fread("results/policies/m4a_stage1_people.csv")[place == "UN", before])]
o <- rbind(a, x, use.names = TRUE, fill = TRUE); for (v in c("choice", "small", "large")) o[, paste0(v, "_pct") := 100 * get(paste0(v, "_m")) / before_m]; o[, total_pct := 100 * (before_m - after_m) / before_m]
stopifnot(o[-1, max(abs(before_m - choice_m - small_m - large_m - after_m))] < 1e-6); fwrite(o, "results/policies/m4a_stage6_avalere.csv"); print(o[, .(source, preference, employers, before_m, after_m, choice_pct, small_pct, large_pct, total_pct)], digits = 3)
