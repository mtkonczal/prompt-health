# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# MediKids Stage 2 COUNT (reviewer request): nondependents (19-25, flag nondep_child) whose PARENT HIU is observed on a family employer alternative
# (EF*/EPO*/ECD*) in the family base calibration, by the nondependent's OWN coverage, split on the parent plan vs NOT. Counts only; one base family
# setup (as the tests do) gives the parents' observed alternatives; no scenario, no score.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage2_obsalt_counts.R
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
root <- normalizePath("."); p <- data.table::as.data.table(readRDS(cm_base_file(root))); sch <- applicable_pct_schedules()
prm <- cm_params("s14"); plans <- build_plan_designs(p, prm)
F <- setup_families(p, prm, sch$current_law_2026, plans)
alt_of_hiu <- data.table::data.table(hiu_id = F$fam$hiu$hiu_id, alt = fm_alts[F$oa$idx])
cat("family HIUs in the choice set:", nrow(alt_of_hiu), "; observed-alternative table:\n"); print(sort(table(alt_of_hiu$alt), decreasing = TRUE))
y <- p[!is.na(A_AGE) & A_AGE >= 19 & A_AGE <= 25 & nondep_child %in% TRUE]
y[, alt := alt_of_hiu$alt[match(parent_hiu_id, alt_of_hiu$hiu_id)]]
fam_alts_on <- c("EF1", "EF2", "EPO1", "EPO2", "ECD1", "ECD2")
y[, parent_obs := data.table::fcase(is.na(alt), "parent HIU not in family choice set (held constant or dropped)", alt %in% fam_alts_on, "parent observed on family employer alt (EF/EPO/ECD)", default = "parent observed on another alternative")]
y[, cov := data.table::fcase(cov_medicare_adj %in% 1, "Medicare", cov_other_adj %in% 1, "Other (military/VA/other)", cov_esi_adj %in% 1 & NOW_OWNGRP %in% 1, "ESI policyholder",
                              cov_esi_adj %in% 1, "ON PARENT PLAN (ESI non-policyholder)", cov_medicaid_adj %in% 1, "Medicaid/CHIP", cov_marketplace_adj %in% 1, "Marketplace",
                              cov_nongroup_adj %in% 1 | cov_offmarket_adj %in% 1, "Off-marketplace nongroup", default = "Uninsured")]
cat(sprintf("\nnondependents 19-25 (flag): %.3fM persons, %d rows\n", sum(y$wgt) / 1e6, nrow(y)))
cat("\n(1) by parent's observed alternative class x own coverage (persons, M)\n"); print(round(xtabs(wgt ~ parent_obs + cov, y) / 1e6, 3))
k <- y[parent_obs == "parent observed on family employer alt (EF/EPO/ECD)"]
cat(sprintf("\n(2) parent observed on EF*/EPO*/ECD*: %.3fM nondependents; ON the parent plan %.3fM; NOT on the parent plan %.3fM\n", sum(k$wgt) / 1e6, sum(k$wgt[k$cov == "ON PARENT PLAN (ESI non-policyholder)"]) / 1e6, sum(k$wgt[k$cov != "ON PARENT PLAN (ESI non-policyholder)"]) / 1e6))
cat("NOT on the parent plan, by own coverage (M):\n"); print(round(tapply(k$wgt[k$cov != "ON PARENT PLAN (ESI non-policyholder)"], k$cov[k$cov != "ON PARENT PLAN (ESI non-policyholder)"], sum) / 1e6, 3))
cat("\n(3) among nondependents with parent on EF*/EPO*/ECD*: share ON the parent plan by own age (not a fit, a descriptive moment)\n")
k[, ageg := ifelse(A_AGE <= 21, "19-21", "22-25")]
print(round(tapply(k$wgt * (k$cov == "ON PARENT PLAN (ESI non-policyholder)"), k$ageg, sum) / tapply(k$wgt, k$ageg, sum), 3))
cat("by parent's observed alternative type:\n"); k[, alt2 := sub("[12]$", "", alt)]
print(round(tapply(k$wgt * (k$cov == "ON PARENT PLAN (ESI non-policyholder)"), k$alt2, sum) / tapply(k$wgt, k$alt2, sum), 3)); print(round(tapply(k$wgt, k$alt2, sum) / 1e6, 3))
cat("\n(4) on-plan nondependents (8.054M by cov label) by parent's observed class (M)\n")
print(round(tapply(y$wgt[y$cov == "ON PARENT PLAN (ESI non-policyholder)"], y$parent_obs[y$cov == "ON PARENT PLAN (ESI non-policyholder)"], sum) / 1e6, 3))
cat("\nDONE (counts only)\n")
