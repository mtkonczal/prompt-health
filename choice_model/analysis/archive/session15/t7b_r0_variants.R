# t7b: cheap R0 search for CSR-handling variants of the generosity multiplier (claims scope: one setup,
# only insurer claims recomputed, as in t6_r0_grid.R). spend_scale 1, theta 0.024.
#   HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t7b_r0_variants.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); prm$un_debt_theta <- 0.024
sch <- applicable_pct_schedules(); p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans); F <- setup_families(p, prm, sch$current_law_2026, plans)
csr_k <- c("S73", "S87", "S94")
mk <- function(variant, eps, avr) {
  q <- prm; q$generosity <- TRUE; q$gen_eps <- eps; q$gen_av_ref <- avr
  pl <- build_plan_designs(p, q)
  mS <- pl[plan == "S", gen_m]
  if (variant == "csr1") pl[plan %in% csr_k, `:=`(gen_m = 1, gen_m_oop = 1)]
  if (variant == "csrrel") for (i in 1:3) pl[plan == csr_k[i], `:=`(gen_m = mS * c(1.03, 1.08, 1.15)[i], gen_m_oop = 1)]
  list(q = q, pl = pl)
}
res <- list()
for (v in c("full", "csr1", "csrrel")) for (eps in c(0.2, 0.3)) for (avr in c(0.80, 0.84, 0.88, 0.90, 0.92)) {
  z <- mk(v, eps, avr); S2 <- S; S2$mom <- cm_oop_moments(S$d, S$sg$P, S$sg$S, z$pl, z$q)
  F2 <- F; F2$ca <- fm_claims_all(F$fam, z$pl, z$q)
  b <- eval_both(S2, F2, z$q, sch$current_law_2026, 1)
  res[[length(res) + 1]] <- data.table(variant = v, eps = eps, av_ref = avr, R0 = b$R, m_B = z$pl[plan == "B", gen_m], m_S = z$pl[plan == "S", gen_m],
                                       m_S73 = z$pl[plan == "S73", gen_m], m_S87 = z$pl[plan == "S87", gen_m], m_S94 = z$pl[plan == "S94", gen_m], m_G = z$pl[plan == "G", gen_m])
  cat(sprintf("%s eps %.1f av_ref %.2f: R0 %.4f\n", v, eps, avr, b$R))
}
fwrite(rbindlist(res), "choice_model/output/s15_t7b_r0_variants.csv")
