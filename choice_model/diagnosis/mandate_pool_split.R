# choice_model/diagnosis/mandate_pool_split.R: follow-up to core check (b), asked for by both reviewers. Splits the pool change into health risk with everyone priced
# in the same silver plan, movement between metal tiers, and the silver cost-sharing load. Baseline prices, offers held. Net flows, so joiners and leavers are still combined.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/mandate_pool_split.R
source("choice_model/breadth/common.R")
bc0 <- breadth_base(); bz <- weighted.mean(tier_mult(bc0$S$d$bench_own, tier_ratio(bc0$S$d$GESTFIPS, bc0$prm, bc0$S$d))[, "B"], bc0$S$d$wgt); rm(bc0); invisible(gc())
bc <- breadth_base(mandate = mandate_rules(bronze_cap = bz)); S <- bc$S; F <- bc$F; hu <- F$fam$hiu; H <- nrow(hu); n <- nrow(S$d); b <- bc$base_eval; ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
s1 <- cm_claims(S$sg, S$mom, list(csr = rep("S", n)))[, "mS"]; p1 <- b$sp$gross1[, "mS"]; w <- S$d$wgt
pool <- function(e) { q <- w * rowSums(e$sP[, ng]); k <- silver_components(S, F, e); c(risk = sum(q * s1) / sum(q * p1), Rstd = k$Rstd, L = k$L) }
r0 <- pool(b); out <- list()
for (pol in c("mandate", "enhanced credits")) {
  e <- eval_both(S, F, bc$prm, if (pol == "mandate") c(sch$current_law_2026, list(mandate = 1)) else sch$enhanced, bc$factors_base); r <- pool(e)
  up <- pmax(rowSums((e$sP - b$sP)[, ng]), 0) * w; dn <- pmax(-rowSums((e$sP - b$sP)[, ng]), 0) * w; ix <- function(q) sum(q * s1) / sum(q * p1) / r0[["risk"]] - 1
  out[[pol]] <- data.table(policy = pol, singles_joining_m = sum(up) / 1e6, joiner_cost_vs_pool_pct = 100 * ix(up), singles_leaving_m = sum(dn) / 1e6, singles_risk_pct = 100 * (r[["risk"]] / r0[["risk"]] - 1),
                           pool_index_pct = 100 * (r[["Rstd"]] / r0[["Rstd"]] - 1), silver_load_base = r0[["L"]], silver_load_new = r[["L"]], silver_price_pct = 100 * (r[["Rstd"]] / r0[["Rstd"]] * (1 + r[["L"]]) / (1 + r0[["L"]]) - 1))
}
out <- rbindlist(out); fwrite(out, "results/diagnosis/mandate_pool_split.csv"); print(out)
