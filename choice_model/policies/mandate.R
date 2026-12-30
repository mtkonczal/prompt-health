# choice_model/policies/mandate.R: restore the 2018 individual mandate penalty in 2026 (docs/specs/individual_mandate.md). DRAFT.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/mandate.R
source("choice_model/policies/common.R")
bc0 <- policy_base()                                             # without a mandate, to confirm the mandate columns change nothing
bz <- mandate_bronze_cap(bc0)
cat(sprintf("Average bronze premium (cap, per person a year): $%.0f\n", bz))
sP0 <- bc0$base_eval$sP; fP0 <- bc0$base_eval$fP; R0 <- bc0$R0; rm(bc0); invisible(gc())
bc <- policy_base(mandate = mandate_rules(bronze_cap = bz))
stopifnot(identical(bc$base_eval$sP, sP0), identical(bc$base_eval$fP, fP0), identical(bc$R0, R0)); cat("ok: the baseline is identical to the published baseline\n")
rm(sP0, fP0); invisible(gc())

d <- bc$S$d; hu <- bc$F$fam$hiu; cl <- sch$current_law_2026
rows <- list(); band <- list()
for (sh in c(1, 0.5)) {
  sc <- c(cl, list(mandate = sh)); ver <- if (sh == 1) "full penalty" else "half penalty"
  # Direct response: premiums and offers held at the baseline. This is what a comparison of people just above and below the cutoff measures.
  e <- eval_both(bc$S, bc$F, bc$prm, sc, bc$factors_base)
  ps <- e$sp$pen; owes <- ps > 0
  near <- d$GESTFIPS %in% mandate_rules()$nonexpansion & d$fpl >= 138 & d$fpl < 200 & d$A_AGE >= 26
  w <- d$wgt; drop <- bc$base_eval$sP[, "UN"] - e$sP[, "UN"]
  band[[ver]] <- rbind(
    data.table(version = ver, group = "singles 26-64 at 138-200% of poverty, non-expansion states: all", people_m = sum(w[near]) / 1e6, base_uninsured = weighted.mean(bc$base_eval$sP[near, "UN"], w[near]), coverage_gain_pts = 100 * weighted.mean(drop[near], w[near]), mean_penalty = weighted.mean(ps[near], w[near])),
    data.table(version = ver, group = "  of whom, owe a penalty if uninsured", people_m = sum(w[near & owes]) / 1e6, base_uninsured = weighted.mean(bc$base_eval$sP[near & owes, "UN"], w[near & owes]), coverage_gain_pts = 100 * weighted.mean(drop[near & owes], w[near & owes]), mean_penalty = weighted.mean(ps[near & owes], w[near & owes])),
    data.table(version = ver, group = "all singles who owe", people_m = sum(w[owes]) / 1e6, base_uninsured = weighted.mean(bc$base_eval$sP[owes, "UN"], w[owes]), coverage_gain_pts = 100 * weighted.mean(drop[owes], w[owes]), mean_penalty = weighted.mean(ps[owes], w[owes])),
    data.table(version = ver, group = "singles who are exempt", people_m = sum(w[!owes]) / 1e6, base_uninsured = weighted.mean(bc$base_eval$sP[!owes, "UN"], w[!owes]), coverage_gain_pts = 100 * weighted.mean(drop[!owes], w[!owes]), mean_penalty = 0))
  # Closest to Lurie, Sacks and Heim: everyone under 65, children included, at 138 to 143% of poverty in non-expansion states. They report
  # months of coverage in tax records and penalties mostly unpaid or exempt for reasons we can't see, so this is still not the same measure.
  mem <- bc$F$fam$mem; fp0 <- ledger_member_prob(bc$F, bc$base_eval$fP, "UN"); fp1 <- ledger_member_prob(bc$F, e$fP, "UN")
  all <- rbind(data.table(w = w, fpl = d$fpl, st = d$GESTFIPS, u0 = bc$base_eval$sP[, "UN"], u1 = e$sP[, "UN"], pen = ps),
               data.table(w = mem$wgt, fpl = hu$fpl[mem$h], st = mem$GESTFIPS, u0 = fp0, u1 = fp1, pen = (e$fp$pen[, "UN"] / hu$n_mod)[mem$h]))
  for (hi in c(143, 200)) { i <- all$st %in% mandate_rules()$nonexpansion & all$fpl >= 138 & all$fpl < hi
    band[[paste(ver, hi)]] <- data.table(version = ver, group = sprintf("everyone under 65 at 138-%d%% of poverty, non-expansion states", hi), people_m = all[i, sum(w)] / 1e6, base_uninsured = all[i, weighted.mean(u0, w)],
                                         coverage_gain_pts = 100 * all[i, weighted.mean(u0 - u1, w)], mean_penalty = all[i, weighted.mean(pen, w)]) }
  dep <- d$mand_dep & owes
  cat(sprintf("%s: %.2fM singles owe a penalty the filer pays; %.2fM others have income under $1,000\n", ver, sum(w[dep]) / 1e6, sum(w[owes & !dep & d$income < 1000]) / 1e6))
  for (md in c("none", "perm")) {
    t0 <- proc.time()[["elapsed"]]
    res <- tryCatch(score_policy(bc, list(label = paste("Mandate", ver, md), sched_scen = sc, offers = list(mode = md)), include = c("state", "eval")),
                    error = function(e) {   # only the known case below may fail, and only this way
                      if (sh != 0.5 || md != "perm" || !grepl("entered a 2-cycle", conditionMessage(e), fixed = TRUE)) stop(e)
                      cat("LEFT OUT ", ver, ", offers ", md, ": ", conditionMessage(e), "\n", sep = ""); NULL })
    if (is.null(res)) next
    rev <- mand_revenue(res$state$S, res$state$F, res$eval)
    r <- study_row(res, "Individual mandate", ver, if (md == "none") "fixed" else "respond"); r[, `:=`(penalties_b = rev[["revenue"]], penalties_separate_b = rev[["separate"]])]   # the net already counts penalties
    rows[[paste(ver, md)]] <- r
    fwrite(res$coverage[convention == "esi_priority" & unit_set == "all" & fpl_def == "fpl" & scope == "total" & group == "UN"], sprintf("results/policies/mandate_uninsured_by_income_%s_%s.csv", sub(" .*", "", ver), md))
    cat(sprintf("%s, offers %s: %.0fs\n", ver, md, proc.time()[["elapsed"]] - t0)); rm(res); invisible(gc())
  }
}
# In 0.4.3, half penalty with employers responding flipped between two states and was left out. In 0.4.4 it settles. If it flips again, it's left out and printed, and the limits aren't loosened.
study_save(rbindlist(rows), "mandate"); fwrite(rbindlist(band), "results/policies/mandate_direct_response.csv"); print(rbindlist(band), digits = 3)
