# choice_model/breadth/07_choice_recursive.R: does the gradual-response shortcut (r^t, one solve per year) match the year-by-year path for CHOICE on v0.3.15?
# Plan: docs/research/breadth_consensus/agreed_plan.md, step 2. CHOICE at rho 0.25, years 1 to 10. Limits set before the run, at each solved year (1, 5, 10):
# 0.02M insured, 0.05M employer, $0.25B net federal cost. Needs the shortcut rows from 06_generic_to_choice.R. Run it alone or beside one other R process.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/07_choice_recursive.R
source("choice_model/breadth/common.R")
bc <- breadth_base(); bc$prm$offer_persistence_r <- cm_params_from_config("choice_model/config/v0315_persistence.R")$offer_persistence_r
po <- po_config(rates = "rates_100_100", rho = 0.25, off_exchange = FALSE)
path <- eo_persistence_path(bc, list(label = "choice", sched_scen = sch$current_law_2026, po = po, offers = list(mode = "perm")), years = 10L, outer_tol = 1e-5, verbose = TRUE)$summary
fwrite(path, "results/breadth/choice_recursive_path.csv")
short <- rbindlist(lapply(c(1, 5, 10), function(y) cbind(year = y, fread(sprintf("choice_model/output/generic_to_choice/choice_rho0.25_lambda0.25_y%d.csv", y)))))
m <- merge(path[, .(year, d_insured_m, d_esi_m, net_fed_B, outer_converged, prem_discontinuous)], short[, .(year, insured, employer, net_federal_b)], by = "year")
m[, `:=`(gap_insured = d_insured_m - insured, gap_employer = d_esi_m - employer, gap_net = net_fed_B - net_federal_b)]
m[, pass := outer_converged & !prem_discontinuous & abs(gap_insured) < 0.02 & abs(gap_employer) < 0.05 & abs(gap_net) < 0.25]
fwrite(m, "results/breadth/choice_recursive_check.csv"); print(m)
