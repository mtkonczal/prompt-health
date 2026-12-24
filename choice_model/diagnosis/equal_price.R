# choice_model/diagnosis/equal_price.R: why does a public plan priced like private plans still change results? (docs/research/breadth_consensus/agreed_plan.md, step 1)
# Diagnosis, not a score. Exchange only, Medicare rates label, rho = 0, offers fixed, as in the CHOICE check row.
#   A. premiums held at baseline: tests the choice step alone. Should be zero.
#   B. premiums solved, separate silver loads for private and public plans (the model as it is).
#   C. premiums solved, one silver load pooled over both plans. If B's effect comes from the split loads, C is near zero.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/equal_price.R
source("choice_model/breadth/common.R")
bc <- breadth_base(); po <- po_config(rates = "rates_100_100", rho = 0, price_equal = TRUE, off_exchange = FALSE)
sched <- sch$current_law_2026
S <- po_attach_singles(bc$S, po, bc$b0$L); F <- po_attach_families(bc$F, po, bc$b0$L)
f0 <- if (length(bc$factors_base) == 3) bc$factors_base else tier_factor(bc$factors_base); attr(f0, "L_po") <- bc$b0$L
uninsured <- function(e) sum(S$d$wgt * e$sP[, "UN"]) / 1e6 + { x <- e$f_enr; x[x$group == "UN", ]$predicted }
eA <- eval_both_po(S, F, bc$prm, sched, f0); base <- eval_both(bc$S, bc$F, bc$prm, sched, bc$factors_base)
out <- list(data.table(case = "A. premiums held at baseline", insured = uninsured(base) - uninsured(eA), benchmark_pct = 0, credits_b = NA_real_, net_federal_b = NA_real_, load_private = bc$b0$L, load_public = NA_real_))
split_loads <- silver_components_po
pooled <- function(S, F, e, cache = NULL) {
  o <- split_loads(S, F, e, cache); fw <- F$fam$hiu$W / F$fam$hiu$n_mod; ss <- c("mS", "oS"); sf <- c("mS", "oS", "SM1S", "SM2S")
  prem <- function(w, f) sum(S$d$wgt * w[, ss] * e$sp$gross1[, ss]) + sum(fw * f[, sf] * e$fp$gross1[, sf])
  a <- prem(e$po$wpri, e$po$fwpri); b <- prem(e$po$wpub, e$po$fwpub); L <- (o$L * a + o$L_po * b) / (a + b)
  list(Rstd = o$Rstd, L = L, L_po = L)
}
for (k in c("B. solved, separate silver loads", "C. solved, one pooled silver load")) {
  silver_components_po <- if (startsWith(k, "B")) split_loads else pooled
  r <- score_policy(bc, list(label = k, sched_scen = sched, po = po, offers = list(mode = "none")), include = c("state", "eval")); b <- breadth_row(r, "check", k, "fixed")
  out[[length(out) + 1]] <- data.table(case = k, insured = b$insured, benchmark_pct = b$benchmark_pct, credits_b = b$credits_b, net_federal_b = b$net_federal_b, load_private = r$eval$csr_load, load_public = r$eval$po$L_po)
}
out <- rbindlist(out); out[, load_baseline := bc$b0$L]; fwrite(out, "results/diagnosis/equal_price.csv"); print(out)
