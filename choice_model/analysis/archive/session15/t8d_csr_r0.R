# t8d: R0 at spend_scale 1 under the consistent CSR rule (HISIM_GEN_FORM=csr) and sensitivities.
# Claims scope: one setup, only insurer claims recomputed (as t6_r0_grid.R / t7b_r0_variants.R).
#   HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t8d_csr_r0.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); sch <- applicable_pct_schedules(); p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans); F <- setup_families(p, prm, sch$current_law_2026, plans)
cat(sprintf("spend_scale %.4f theta %.4f\n", prm$spend_scale, prm$un_debt_theta))
run <- function(label, idf = c(1, 1.12, 1.12), avr = NA, off = FALSE) {
  q <- prm; q$generosity <- !off; q$gen_form <- "csr"; q$gen_csr_idf <- idf; q$gen_av_ref <- avr
  pl <- build_plan_designs(p, q)
  S2 <- S; F2 <- F
  if (!off) { S2$mom <- cm_oop_moments(S$d, S$sg$P, S$sg$S, pl, q); F2$ca <- fm_claims_all(F$fam, pl, q) }
  b <- eval_both(S2, F2, q, sch$current_law_2026, 1)
  m <- if (off) rep(1, 7) else pl$gen_m
  cat(sprintf("%-34s R0 %.4f | m: %s\n", label, b$R, paste(sprintf("%s %.3f", pl$plan, m), collapse = " ")))
  data.table(label = label, R0 = b$R, avr = if (off) NA else attr(pl, "gen_av_ref"), t(setNames(m, paste0("m_", pl$plan))))
}
res <- rbindlist(list(
  run("no generosity", off = TRUE),
  run("csr: IDFs 1, 1.12, 1.12; AVref ESI"),
  run("csr: IDFs 1, 1, 1 (EDGE); AVref ESI", idf = c(1, 1, 1)),
  run("csr: AVref 0.80", avr = 0.80), run("csr: AVref 0.85", avr = 0.85), run("csr: AVref 0.90", avr = 0.90)), fill = TRUE)
fwrite(res, "choice_model/output/s15_t8d_r0.csv")
