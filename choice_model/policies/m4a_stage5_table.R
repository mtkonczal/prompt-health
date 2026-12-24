# choice_model/policies/m4a_stage5_table.R: puts the stage 5 one-at-a-time runs beside the main cases. Run by choice_model/ops/run_m4a_stage5.sh.
suppressPackageStartupMessages(library(data.table)); f <- sprintf("choice_model/output/m4a_stage5_sens_%d.csv", 1:7); stopifnot(all(file.exists(f)), all(file.mtime(f) > file.mtime("choice_model/R/32_m4a.R")))
m <- fread("results/policies/m4a_stage5_cases.csv")[employers %in% c("No firm drops", "Drops if it saves anything")]; R <- rbind(cbind(setting = "Main", m), rbindlist(lapply(f, fread)), use.names = TRUE); R[, setting := factor(setting, unique(setting))]
stopifnot(R[, max(abs(plan_b - premium_b - contributions_b - excess_b - charge_b - tax_b - ended_b - net_federal_b))] < 1e-6)
# Headline: people under 65 only. The 8% paid on, and wage taxes from, workers 65 and over come out, because their coverage costs aren't in the total (both reviewers agreed).
under65 <- function(d) d[, net_federal_under65_b := net_federal_b + charge_65_b + tax_65_b]; under65(R); all <- under65(fread("results/policies/m4a_stage5_cases.csv")); fwrite(all, "results/policies/m4a_stage5_cases.csv")
E <- fread("results/policies/m4a_stage5_enrollment.csv"); E[all, on = .(preference, employers), net_federal_under65_b := net_federal_b + i.charge_65_b + i.tax_65_b]; stopifnot(E[sign_up == 1][all, on = .(preference, employers), max(abs(net_federal_under65_b - i.net_federal_under65_b))] < 1e-6); fwrite(E, "results/policies/m4a_stage5_enrollment.csv")
print(all[, .(preference, employers, employer_after_m, net_federal_b, net_federal_under65_b)], digits = 4); print(dcast(E, preference + employers ~ sign_up, value.var = "net_federal_under65_b"), digits = 3)
for (v in c("employer_after_m", "charge_b", "net_federal_under65_b")) { cat("\n", v, "\n"); print(dcast(R, setting ~ preference + employers, value.var = v), digits = 3) }
fwrite(R, "results/policies/m4a_stage5_sensitivity.csv")
