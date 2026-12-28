# choice_model/diagnosis/m4a_payroll_rule.R: Medicare for America, 8% of payroll against the cost of offering. Feasibility check for the build plan, not a score.
# The bill charges 8% of the whole firm's wages (H.R. 10924 sec. 125(b)(2), (e)(1)): part-time, uncovered, young and 65+ workers count too.
# Private employers with 100+ workers, pooled. We observe no whole firms, so this says where the group stands, not how many firms are on each side.
# main: size (NOEMP), class (LJCW) and pay (ERN_VAL) all describe the longest job held in 2025, and contributions are KFF 2025, so jobs and years line up.
# alt: current-job class and pay from all jobs, as in the previous version. Coverage is an own-name employer plan at the interview (early 2026) in both.
# Employer contributions: KFF 2025 Figure 6.7, Large firms, total less worker, by single or family plan.
# An earlier version used the model's synthetic firms. They give a worker with an offer only coworkers with offers, which drops the uncovered payroll.
#   Rscript choice_model/diagnosis/m4a_payroll_rule.R
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
source("choice_model/R/00_params.R")
k <- fread("choice_model/data/kff_ehbs_2025_esi_contrib.csv", colClasses = list(character = "figure"))[figure == "6.7" & firm_class == "Large" & item %in% c("total", "worker")]
er <- function(t) k[tier == t & item == "total", value] - k[tier == t & item == "worker", value]; single <- er("single"); family <- er("family")
p <- as.data.table(readRDS(cm_base_file(file = cm_params()$base_file)))[, .(PH_SEQ, A_LINENO, wgt, WSAL_VAL, PEIO1COW, NOEMP, HRSWK, cov = cov_esi_own == 1, fam = NOW_GRPFTYP == 1)]
x <- fread("data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv", select = c("PH_SEQ", "A_LINENO", "LJCW", "ERN_VAL")); stopifnot(!anyDuplicated(x, by = c("PH_SEQ", "A_LINENO")))
p <- merge(p, x, by = c("PH_SEQ", "A_LINENO")); p[, cost := fifelse(cov, fifelse(fam, family, single), 0)]
one <- function(d, pay, label) d[, .(universe = label, workers_m = sum(wgt) / 1e6, covered_m = sum(wgt * cov) / 1e6, payroll_b = sum(wgt * get(pay)) / 1e9, charge_b = 0.08 * sum(wgt * get(pay)) / 1e9,
  contributions_b = sum(wgt * cost) / 1e9, uncovered_payroll_pct = 100 * sum(wgt * get(pay) * !cov) / sum(wgt * get(pay)))]
r <- rbind(one(p[LJCW == 1 & NOEMP %in% 4:6 & ERN_VAL > 0], "ERN_VAL", "main: longest job"), one(p[PEIO1COW %in% 4:5 & NOEMP %in% 4:6 & WSAL_VAL > 0], "WSAL_VAL", "alt: current class, all jobs"),
           one(p[LJCW == 1 & NOEMP == 6 & ERN_VAL > 0], "ERN_VAL", "main, 1000+ workers"), one(p[LJCW == 1 & NOEMP %in% 4:5 & ERN_VAL > 0], "ERN_VAL", "main, 100 to 999 workers"))
r[, break_even_price_cut_pct := 100 * (1 - charge_b / contributions_b)]
for (s in c(1, 0.85, 0.75, 0.7)) r[, (sprintf("charge_pct_of_cost_at_%g", s)) := 100 * charge_b / (s * contributions_b)]
fwrite(r, "results/diagnosis/m4a_payroll_rule.csv"); print(t(r))
