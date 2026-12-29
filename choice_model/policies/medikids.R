# choice_model/policies/medikids.R: MediKids Act, S. 5037, under 26 (docs/specs/medikids.md). DRAFT.
# Counts people and applies published sign-up rates; no family choice model. Offers and Marketplace premiums are held fixed. The baseline
# is solved only to value the credits and tax breaks of young people who leave private coverage.
# Left out: more sign-up among people already eligible, and the reading that gives separate CHIP programs the 100% federal share.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/medikids.R
source("choice_model/policies/common.R")
bc <- policy_base(); p <- as.data.table(readRDS(bc$p_file))
# The three sign-up cases, and how each is counted, are in choice_model/R/40_policies.R (MEDIKIDS_CASES, policy_medikids()).
rows <- list()
for (v in names(MEDIKIDS_CASES)) for (top in c(18, 25)) {
  x <- policy_medikids(bc, "fixed", case = v, max_age = top); r <- x$row; cost <- x$res$cost_per_enrollee; cy <- x$res$ledger$cy
  cat(sprintf("%s, to age %d: credit lost per Marketplace leaver, then tax gained per employer leaver, $\n", v, top)); print(rbind(credit = x$res$per_leaver$credit, tax = x$res$per_leaver$tax), digits = 4)
  rows[[length(rows) + 1]] <- r[, .(policy = "MediKids", version = paste0(v, ", ", if (top == 18) "0 to 18" else "under 26"), offers = "fixed", insured = insured_m, employer = employer_m, medicaid = medicaid_m,
    marketplace = marketplace_m, other_nongroup = other_nongroup_m, new_plan = 0, benchmark_pct = NA_real_, credits_b, medicaid_b, employer_tax_b = cy$change_B[3], net_federal_b,
    sum_check = coverage_sum_check, offers_lost_m = 0, converged = TRUE)]
}
study_save(rbindlist(rows), "medikids")
k <- p[A_AGE < 8 & !(medicaid_chip_elig_hisim %in% TRUE)]
k[, src := fcase(cov_esi_adj == 1, "employer", cov_medicaid_adj == 1 | cov_medicare_adj == 1 | cov_other_adj == 1, "other", cov_marketplace_adj == 1, "marketplace", cov_offmarket_adj == 1, "other_nongroup", default = "uninsured")]
# Automatic enrollment at birth, shown apart: by year ten about eight birth years are in. From only the uninsured staying in to nobody opting out.
b <- k[, .(m = sum(wgt) / 1e6), by = src]
nb <- data.table(case = c("only the uninsured stay in", "nobody opts out"), enroll_m = c(b[src == "uninsured", m], sum(b$m))); nb[, cost_b := enroll_m * cost[["0-18"]] / 1e3]
fwrite(nb, "results/policies/medikids_newborns.csv"); print(nb, digits = 3)
