# choice_model/diagnosis/rand_credit_rule.R: why does coverage fall when credits follow the public plan's price, where RAND finds a gain?
# Agreed plan, step 3. One look, offers fixed, CHOICE design (Medicare rates, exchange only). Diagnosis, not a score.
#   credits: current law (second-lowest silver) or tied to the public plan. rho 1 = private plans match the public price, so everyone's premium falls and no plan is special.
#   lambda 0.05 = buyers switch between the two plans almost freely, so the choice step can't hold them on the dearer private plan.
# Written before the run: if coverage still falls at rho 1 and at lambda 0.05, the plan-choice step isn't the cause. The likely cause is then smaller credits,
# which make plans cheaper than the benchmark (mostly bronze) cost more after credits, and losses should sit at incomes that get credits.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/rand_credit_rule.R
source("choice_model/breadth/common.R")
bc <- breadth_base(); tot <- list(); inc <- list()
for (x in list(c("current_law", 0, 0.25), c("po_benchmark", 0, 0.25), c("po_benchmark", 0, 0.05), c("po_benchmark", 1, 0.25), c("current_law", 1, 0.25), c("po_benchmark", 0.25, 0.25))) {
  po <- po_config(rates = "rates_100_100", rho = as.numeric(x[2]), lambda = as.numeric(x[3]), statute = x[1], off_exchange = FALSE)
  r <- tryCatch(score_policy(bc, list(label = x[1], sched_scen = sch$current_law_2026, po = po, offers = list(mode = "none")), include = c("state", "eval")), error = function(e) { cat("FAILED", x, conditionMessage(e), "\n"); NULL })
  if (is.null(r)) next
  id <- data.table(credits = x[1], rho = po$rho, lambda = po$lambda)
  tot[[length(tot) + 1]] <- cbind(id, breadth_row(r, "CHOICE", "rand", "fixed")[, .(insured, employer, marketplace, other_nongroup, benchmark_pct, credits_b, net_federal_b, converged, price_jump)])
  inc[[length(inc) + 1]] <- cbind(id, r$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority", .(band, group, base, change)])
}
tot <- rbindlist(tot); inc <- rbindlist(inc); fwrite(tot, "results/diagnosis/rand_credit_rule.csv"); fwrite(inc, "results/diagnosis/rand_credit_rule_by_income.csv")
print(tot); print(dcast(inc[group == "UN"], credits + rho + lambda ~ band, value.var = "change"))
