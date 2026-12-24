# choice_model/policies/choice_recursive.R: does the gradual-response shortcut (r^t, one solve per year) match the year-by-year path for the CHOICE Act?
# Plan: docs/evidence/agreed_plan.md, step 2. CHOICE at rho 0.25, years 1 to 10. Limits set before the run, at each solved year (1, 5, 10):
# 0.02M insured, 0.05M employer, $0.25B net federal cost. Compares with the shortcut rows in results/policies/generic_to_choice.csv. Run it alone or beside one other R process.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/choice_recursive.R
source("choice_model/policies/common.R")
bc <- policy_base(); bc$prm <- policy_employers(bc$prm, "year1")
po <- po_config(rates = "rates_100_100", rho = 0.25, off_exchange = FALSE)
path <- eo_persistence_path(bc, list(label = "choice", sched_scen = sch$current_law_2026, po = po, offers = list(mode = "perm")), years = 10L, outer_tol = 1e-5, verbose = TRUE)$summary
fwrite(path, "results/policies/choice_recursive_path.csv")
short <- fread("results/policies/generic_to_choice.csv")[policy == "choice" & rho == 0.25 & lambda == 0.25 & offers %in% c("y1", "y5", "y10")][, year := as.integer(sub("y", "", offers))]; stopifnot(nrow(short) == 3L)
m <- merge(path[, .(year, d_insured_m, d_esi_m, net_fed_B, outer_converged, prem_discontinuous)], short[, .(year, insured, employer, net_federal_b)], by = "year")
m[, `:=`(gap_insured = d_insured_m - insured, gap_employer = d_esi_m - employer, gap_net = net_fed_B - net_federal_b)]
m[, pass := outer_converged & !prem_discontinuous & abs(gap_insured) < 0.02 & abs(gap_employer) < 0.05 & abs(gap_net) < 0.25]
fwrite(m, "results/policies/choice_recursive_check.csv"); print(m)
