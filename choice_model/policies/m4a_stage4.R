# choice_model/policies/m4a_stage4.R: Medicare for America, stage 4: whole firms checked against published offers, eligibility, coverage and payroll by firm size. NOT A SCORE.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/m4a_stage4.R
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in list.files("choice_model/R", "\\.R$", full.names = TRUE)) source(f)
t0 <- proc.time()[["elapsed"]]; tick <- function(m) cat(sprintf("[%s: %.0fs]\n", m, proc.time()[["elapsed"]] - t0))
p <- as.data.table(readRDS("data/processed/base_file/asec2026_persons_v6_areas.rds")); x <- fread("data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv", select = c("PH_SEQ", "A_LINENO", "LJCW", "ERN_VAL", "WEMIND"))
w <- m4a_workers(p, x, growth = M4A_WAGE_GROWTH); tick("workers"); R <- m4a_firm_rho(w); tick("rho"); f <- m4a_firm_draw(w, R$rho); tg <- m4a_firm_targets(); ic <- tg$ic
print(data.table(size = M4A_GROUP_NAMES, rho = R$rho, target = R$goal, model = R$got, low_wage_workers = sapply(1:3, function(g) w[private & grp == g, weighted.mean(low, wgt)])), digits = 3)
w[, half_low := m4a_firm_mean(f, low * 1) >= 0.5]; w[, firm_pay := m4a_firm_mean(f, pay)]
# Published values for a group of sizes, weighted by employees; eligibility and enrollment are shares of all workers at offering firms.
pub <- function(sz, sc) { d <- dcast(ic[size %in% sz & scope == sc], size ~ measure, value.var = "value"); d[, .(workers_m = sum(employees) / 1e6, offer = sum(employees * offer_pct) / sum(employees), eligible = sum(employees * offer_pct * eligible_pct_if_offered) / sum(employees * offer_pct), enrolled = sum(employees * offer_pct * eligible_pct_if_offered * takeup_pct_if_eligible) / sum(employees * offer_pct) / 100)] }
mod <- function(d) d[, .(workers_m = sum(wgt) / 1e6, offer = 100 * weighted.mean(offers, wgt), eligible = 100 * sum(wgt * own) / sum(wgt * offers), enrolled = 100 * sum(wgt * cov) / sum(wgt * offers))]
row <- function(name, sz, sc, d) { a <- pub(sz, sc); b <- mod(d); sb <- tg$susb; data.table(group = name, workers = sc, published_workers_m = a$workers_m, model_workers_m = b$workers_m, published_offer = a$offer, model_offer = b$offer, published_eligible = a$eligible, model_eligible = b$eligible, published_enrolled = a$enrolled, model_enrolled = b$enrolled,
  published_payroll_share = if (sc == "all") 100 * sb[size %in% sz, sum(payroll)] / sb[, sum(payroll)] else NA_real_, model_payroll_share = if (sc == "all") 100 * d[, sum(wgt * pay)] / w[private == TRUE, sum(wgt * pay)] else NA_real_) }
v <- w[private == TRUE]; T <- rbindlist(c(lapply(1:3, function(g) row(M4A_GROUP_NAMES[g], M4A_SIZES[M4A_GROUP == g], "all", v[grp == g])), lapply(1:5, function(s) row(M4A_SIZES[s], M4A_SIZES[s], "all", v[sz == s])),
  unlist(lapply(1:3, function(g) lapply(c("low_wage_half", "other"), function(sc) row(M4A_GROUP_NAMES[g], M4A_SIZES[M4A_GROUP == g], sc, v[grp == g & half_low == (sc == "low_wage_half")]))), recursive = FALSE)))
print(T[, 1:6], digits = 3); print(T[, c(1, 2, 7:12)], digits = 3)
main <- T[1:3]; chk <- main[, .(group, offer = abs(model_offer - published_offer), eligible = abs(model_eligible - published_eligible), payroll = abs(model_payroll_share - published_payroll_share), enrolled = abs(model_enrolled - published_enrolled))]; print(chk, digits = 2)
cat(sprintf("Private pay in the model $%.0fB a year in 2026 dollars; Census counted $%.0fB in 2022.\n", v[, sum(wgt * pay)] / 1e9, tg$susb[, sum(payroll)] / 1e9))
R2 <- m4a_firm_rho(w, "establishment"); f2 <- m4a_firm_draw(w, R2$rho); cat(sprintf("Between-firm share of the variance of log pay, 100 to 999 and 1,000 or more: main %s; strong clustering %s (rho %s)\n", paste(round(m4a_between(w, f), 2), collapse = ", "), paste(round(m4a_between(w, f2), 2), collapse = ", "), paste(round(R2$rho, 2), collapse = ", ")))
# Large firms today: 8% of all pay against what they pay for coverage is stage 5's job. Here: how many workers are at firms that count as large.
w[, `:=`(big = n >= 100, rich = n * firm_pay > 2e6)]; print(w[private == TRUE, .(workers_m = sum(wgt) / 1e6, covered_m = sum(wgt * cov) / 1e6), keyby = .(hundred_or_more = big, payroll_over_2m = rich)], digits = 3)
fwrite(T, "results/policies/m4a_stage4_firms.csv"); fwrite(rbind(data.table(case = "Main", size = M4A_GROUP_NAMES, rho = R$rho, target = R$goal, model = R$got), data.table(case = "Strong clustering", size = M4A_GROUP_NAMES, rho = R2$rho, target = R2$goal, model = R2$got)), "results/policies/m4a_stage4_rho.csv"); tick("done")
pass <- chk[, all(offer < 5 & eligible < 5 & payroll < 5)]; cat(if (pass) "STOP RULE: passes on offers, eligibility and payroll\n" else "STOP RULE: FAILS\n"); cat(sprintf("Coverage among workers at offering firms misses by up to %.1f points\n", max(chk$enrolled)))
