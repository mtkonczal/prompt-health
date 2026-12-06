# t6: base pool loss ratio R0 as a function of the generosity parameters (eps, AV_ref), spend_scale 1.
# Scope "claims" leaves utility, and so the calibrated base probabilities, unchanged, so one setup serves
# every cell: only insurer claims are recomputed. Also splits claims by alternative group.
#   HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t6_r0_grid.R [theta]
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(trailingOnly = TRUE)
prm <- cm_params_from_env(); if (length(args)) prm$un_debt_theta <- as.numeric(args[1])
sch <- applicable_pct_schedules(); p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans); F <- setup_families(p, prm, sch$current_law_2026, plans)
b0 <- eval_both(S, F, prm, sch$current_law_2026, 1)
cat(sprintf("spend_scale %.4f theta %.4f: R0 (no generosity) %.4f\n", prm$spend_scale, prm$un_debt_theta, b0$R))
res <- list()
cfgs <- c(lapply(c(0.1, 0.2, 0.3, 0.4), function(e) list(form = "price", par = e)), lapply(c(0.2, 0.3, 0.4, 0.5), function(e) list(form = "av", par = e)))
for (cf in cfgs) for (avr in c(NA, 0.75, 0.85, 0.90)) {
  q <- prm; q$generosity <- TRUE; q$gen_form <- cf$form; q$gen_eps <- cf$par; q$gen_eta <- cf$par; q$gen_av_ref <- avr
  pl <- build_plan_designs(p, q)
  S2 <- S; S2$mom <- cm_oop_moments(S$d, S$sg$P, S$sg$S, pl, q)
  F2 <- F; F2$ca <- fm_claims_all(F$fam, pl, q)
  b <- eval_both(S2, F2, q, sch$current_law_2026, 1)
  res[[length(res) + 1]] <- data.table(form = cf$form, eps = cf$par, av_ref = if (is.na(avr)) attr(pl, "gen_av_ref") else avr, R0 = b$R,
                                       m_B = pl[plan == "B", gen_m], m_S = pl[plan == "S", gen_m], m_S73 = pl[plan == "S73", gen_m],
                                       m_S87 = pl[plan == "S87", gen_m], m_S94 = pl[plan == "S94", gen_m], m_G = pl[plan == "G", gen_m])
  cat(sprintf("%s %.1f av_ref %.3f: R0 %.4f\n", cf$form, cf$par, res[[length(res)]]$av_ref, b$R))
}
out <- rbindlist(res); out[, `:=`(spend_scale = prm$spend_scale, theta = prm$un_debt_theta, R0_no_gen = b0$R)]
fwrite(out, sprintf("choice_model/output/s15_t6_r0_grid_ss%.3f_th%.3f.csv", prm$spend_scale, prm$un_debt_theta))
