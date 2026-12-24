# choice_model/diagnosis/choice_silver_load.R: how much do separate silver loads move CHOICE's own score? Follows equal_price.R. Diagnosis, not a score.
# CHOICE (Medicare rates, exchange only), offers fixed, rho 0 and 0.25: the model's separate private and public loads against one load pooled over both.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/choice_silver_load.R
source("choice_model/breadth/common.R")
bc <- breadth_base(); split_loads <- silver_components_po
pooled <- function(S, F, e, cache = NULL) {
  o <- split_loads(S, F, e, cache); fw <- F$fam$hiu$W / F$fam$hiu$n_mod; ss <- c("mS", "oS"); sf <- c("mS", "oS", "SM1S", "SM2S")
  prem <- function(w, f) sum(S$d$wgt * w[, ss] * e$sp$gross1[, ss]) + sum(fw * f[, sf] * e$fp$gross1[, sf])
  a <- prem(e$po$wpri, e$po$fwpri); b <- prem(e$po$wpub, e$po$fwpub); L <- (o$L * a + o$L_po * b) / (a + b); list(Rstd = o$Rstd, L = L, L_po = L)
}
out <- list()
for (rho in c(0.25, 0)) for (k in c("separate", "pooled")) {
  silver_components_po <- if (k == "separate") split_loads else pooled
  r <- score_policy(bc, list(label = k, sched_scen = sch$current_law_2026, po = po_config(rates = "rates_100_100", rho = rho, off_exchange = FALSE), offers = list(mode = "none")), include = c("state", "eval"))
  b <- breadth_row(r, "CHOICE", k, "fixed")
  out[[length(out) + 1]] <- b[, .(rho, load = k, insured, employer, benchmark_pct, credits_b, net_federal_b, converged, price_jump)][, `:=`(load_private = r$eval$csr_load, load_public = r$eval$po$L_po)]
}
out <- rbindlist(out); fwrite(out, "results/diagnosis/choice_silver_load.csv"); print(out)
