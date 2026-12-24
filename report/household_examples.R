# report/household_examples.R: three example buyers for the slides, before and after enhanced credits. Writes report/household_examples.csv,
# and report/credit_schedule.csv, the share of income a buyer pays for the benchmark plan at each income.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript report/household_examples.R     (needs the population file)
# Premium: median 2026 benchmark for single-person tax units, restated to age 21 and moved along the federal age curve. Poverty line: 2025, $15,650, as 2026 credits use.
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
p <- as.data.table(readRDS("data/processed/base_file/asec2026_persons_v6_areas.rds")); sch <- applicable_pct_schedules()
b <- p[A_AGE >= 21 & A_AGE < 65 & is.finite(pe_slcsp_tu) & pe_slcsp_tu > 0]; b[, n := .N, by = .(PH_SEQ, taxunit_ID)]
b <- b[n == 1][, b21 := pe_slcsp_tu / aca_age_curve(A_AGE)][order(b21)]; m <- b[which(cumsum(wgt) >= sum(wgt) / 2)[1], b21]
pay <- function(s, fpl, income, bench) { a <- applicable_pct(fpl, s) / 100; stopifnot(all(is.na(a) | (a >= 0.01 & a <= 0.1))); fifelse(is.na(a), bench, pmin(bench, a * income)) }
g <- data.table(age = c(27, 60, 60), fpl = c(200, 390, 410))[, income := fpl / 100 * 15650][, benchmark := m * aca_age_curve(age)]
g[, current_law := pay(sch$current_law_2026, fpl, income, benchmark)][, enhanced := pay(sch$enhanced, fpl, income, benchmark)]
fwrite(g, "report/household_examples.csv"); print(g)
s <- data.table(fpl = 100:600)[, `:=`(current_law = applicable_pct(fpl, sch$current_law_2026), enhanced = applicable_pct(fpl, sch$enhanced))]
fwrite(s, "report/credit_schedule.csv"); print(s[fpl %in% c(100, 150, 200, 300, 400, 401, 600)])
