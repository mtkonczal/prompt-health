suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
t0 <- proc.time()[["elapsed"]]; tt <- function(m) cat(sprintf("[%5.0fs] %s\n", proc.time()[["elapsed"]] - t0, m))
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
cat("ledger_dual_cost_share:", prm$ledger_dual_cost_share, " offer_gain_dw:", prm$offer_gain_dw, " regularize:", prm$regularize_shifters, "\n")
bf <- cm_base_file(file = prm$base_file); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf); tt("base calibrated")
cat("family delta types:", paste(names(bc$F$cal$delta), collapse = ","), "\n")
cat("singles delta types:", paste(names(bc$S$cal$delta), collapse = ","), "  singles cells:", paste(names(bc$S$cal$cells), collapse = ","), "\n")
cat("family cells:", paste(names(bc$F$cal$cells), collapse = ","), "\n")
cat("family tc types:", paste(names(bc$F$tc$N), collapse = ","), " dual:", !is.null(bc$F$cal$dual), " tau_scale:", fm_tau_scale_of(bc$F$cal), " seg:", !is.null(bc$F$cal$segment), "\n")
cat("pubdom_m present:", !is.null(bc$F$pubdom_m), " fam_pub_dominance:", prm$fam_pub_dominance, "\n")
mod <- p5_medikids(credit = "enrolled_only")
ss <- build_scenario_state(bc, mod, mk_family_alt = TRUE); tt("mBk state built")
cat("kk HIUs:", length(ss$F$k$kk), " of", nrow(ss$F$fam$hiu), "; struct:", ss$n_struct_hiu, "; new children rows:", ss$F$k$n_new_children, "\n")
cat("F$k names:", paste(names(ss$F$k), collapse = ","), "\n")
for (r in c("neutral", "donor_cell")) {
  x <- tryCatch({ s2 <- build_scenario_state(bc, mod, mk_family_alt = TRUE, new_mcd_rule = r)
    sprintf("family shift max |diff| vs base_cell: %.3g; singles shift cells MCD changed: %s", max(abs(s2$F$cal$shift - ss$F$cal$shift)), !identical(s2$S$cal, ss$S$cal)) },
    error = function(e) paste("ERROR:", conditionMessage(e)))
  cat("new_mcd_rule", r, ":", x, "\n"); tt(r)
}
# k-variant member covers in six columns: newly eligible children reverted
cat("bc holders:", nrow(bc$holders), "\n")
tt("done")
