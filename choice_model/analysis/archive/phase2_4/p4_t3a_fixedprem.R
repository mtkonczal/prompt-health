# T3a 200+ check: Switch A arms with premium_loop = "fixed" (base premium factors) vs "solve". Code = main (git archive), data = repo root.
src <- Sys.getenv("SRC"); Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files(file.path(src, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source(file.path(src, "choice_model/analysis/p3_blind_run.R"))
root <- normalizePath("."); bf <- cm_base_file(root); cl <- applicable_pct_schedules()$current_law_2026; prm <- p3_params("s14")
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf)
for (pl in c("fixed", "solve")) for (rule in c("none", "cps_runrate", "donor_map")) {
  out <- suppressWarnings(score_policy(bc, list(label = rule, sched_scen = cl, elig_modifier = p3_switch_a(), shifter_rule = "base_cell", alpha_rule = "base",
          offers = list(mode = "none"), premium_loop = pl, displaced_income = rule, displaced_band = c(50, 100), displaced_seed = 20261129L)))
  st <- p3_stats_table(out$coverage, 0, rule); g <- function(s, b = "ALL") p3_stat(st, s, "all", "esi_priority", b)
  cat(sprintf("premium_loop %-5s %-11s s_UN %.4f | 200+: s_UN %.4f L %.3f dUN %.3f dESI %.3f dMKT %.3f dOFF %.3f | bench %+.2f%%\n", pl, rule, g("s_UN"),
      g("s_UN", "200+"), g("L", "200+"), g("dUN", "200+"), g("dESI", "200+"), g("dMKT", "200+"), g("dOFF", "200+"), out$premiums$bench_pct))
}
