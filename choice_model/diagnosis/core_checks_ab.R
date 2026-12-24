# choice_model/diagnosis/core_checks_ab.R: agreed plan step 5, checks (a) and (b). Locked v0.3.15. Diagnosis, not a score.
# (a) Imputed offers: a family has employer coverage but no head with an offer (usually a held-constant spouse's job), so the model hangs the offer on the
#     first head and lets that head's employer decide whether to drop it. Count them, then stop them from being dropped and see how far scores move.
#     "Frozen" is a bound, not a fix: the real employer could still drop.
# (b) Mandate: is the premium effect small because the people it adds cost about as much as those already enrolled? Compares standard-silver claims per dollar of
#     premium at factor 1 (so age rating is already netted out) for current enrollees and the net change. Penalty full, premiums and offers held.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/core_checks_ab.R a|b
part <- commandArgs(TRUE)[1]; stopifnot(part %in% c("a", "b"))
source("choice_model/breadth/common.R")
if (part == "a") {
  bc <- breadth_base(); hu <- bc$F$fam$hiu; h <- bc$holders; imp <- h$src == "f1" & hu$offer_imputed[h$row] %in% TRUE
  emp <- eo_freeze_mask(eo_firm_rates(copy(h), readRDS(bc$prm$synthetic_firms_file)), readRDS(bc$prm$synthetic_firms_file), bc$prm)
  mem_m <- function(rows) sum(hu$W[rows]) / 1e6
  cnt <- data.table(item = c("families with an imputed offer (M)", "people in those families (M)", "imputed offer holders (M)", "  of whom can already not be dropped (public, nonworker)", "all offer holders (M)"),
                    value = c(sum((hu$W / hu$n_mod)[hu$offer_imputed %in% TRUE]) / 1e6, mem_m(which(hu$offer_imputed %in% TRUE)), sum(h$wgt[imp]) / 1e6, sum(h$wgt[imp & emp]) / 1e6, sum(h$wgt) / 1e6))
  print(cnt); fwrite(cnt, "results/diagnosis/imputed_offers_count.csv")
  out <- list()
  for (pol in c("enhanced credits", "CHOICE, rho 0.25")) for (k in c("as is", "imputed offers frozen")) {
    b <- bc; if (k != "as is") b$holders <- h[!imp]
    sp <- list(label = pol, sched_scen = if (pol == "enhanced credits") sch$enhanced else sch$current_law_2026, offers = list(mode = "perm"))
    if (pol != "enhanced credits") sp$po <- po_config(rates = "rates_100_100", rho = 0.25, off_exchange = FALSE)
    r <- breadth_row(score_policy(b, sp), pol, k, "full"); out[[length(out) + 1]] <- r
    fwrite(rbindlist(out), "results/diagnosis/imputed_offers_effect.csv"); print(r[, .(policy, version, insured, employer, net_federal_b, offers_lost_m, converged)])
  }
} else {
  bc0 <- breadth_base(); bz <- weighted.mean(tier_mult(bc0$S$d$bench_own, tier_ratio(bc0$S$d$GESTFIPS, bc0$prm, bc0$S$d))[, "B"], bc0$S$d$wgt); rm(bc0); invisible(gc())
  bc <- breadth_base(mandate = mandate_rules(bronze_cap = bz)); S <- bc$S; F <- bc$F; hu <- F$fam$hiu; H <- nrow(hu); n <- nrow(S$d); ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n))); f_std <- fm_claims(F$fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H)))); sw <- S$d$wgt; fw <- hu$W / hu$n_mod
  b <- bc$base_eval; one <- function(sP, fP) c(claims = sum(sw * sP[, ng] * s_std) + sum(fw * fP * f_std), prem = sum(sw * sP[, ng] * b$sp$gross1[, ng]) + sum(fw * fP * b$fp$gross1))
  row <- function(label, x, m) data.table(group = label, people_m = m, claims_b = x[["claims"]] / 1e9, premium_b = x[["prem"]] / 1e9, claims_per_premium = x[["claims"]] / x[["prem"]])
  out <- list(row("current enrollees, singles and families", one(b$sP, b$fP), NA_real_)); s_only <- function(sP, w = rep(1, n)) { P <- sP[, ng] * w; c(claims = sum(sw * P * s_std), prem = sum(sw * P * b$sp$gross1[, ng])) }
  out[[2]] <- row("  singles only", s_only(b$sP), sum(sw * rowSums(b$sP[, ng])) / 1e6)
  for (pol in c("full penalty", "enhanced credits")) {
    e <- eval_both(S, F, bc$prm, if (pol == "full penalty") c(sch$current_law_2026, list(mandate = 1)) else sch$enhanced, bc$factors_base)
    x <- one(e$sP - b$sP, e$fP - b$fP); y <- s_only(e$sP - b$sP); out[[length(out) + 1]] <- row(paste0("net added by ", pol), x, NA_real_)
    out[[length(out) + 1]] <- row("  singles only", y, sum(sw * rowSums((e$sP - b$sP)[, ng])) / 1e6)
    for (a in list(c(0, 34), c(35, 49), c(50, 64))) { i <- as.numeric(S$d$A_AGE >= a[1] & S$d$A_AGE <= a[2]); out[[length(out) + 1]] <- row(sprintf("  singles %d-%d", a[1], a[2]), s_only(e$sP - b$sP, i), sum(sw * i * rowSums((e$sP - b$sP)[, ng])) / 1e6) }
  }
  out <- rbindlist(out); out[, vs_current := claims_per_premium / claims_per_premium[1] - 1]; fwrite(out, "results/diagnosis/mandate_pool_cost.csv"); print(out)
}
