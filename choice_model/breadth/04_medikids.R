# choice_model/breadth/04_medikids.R: MediKids Act, S. 5037, under 26 (docs/specs/medikids.md). DRAFT.
# Counts people and applies published sign-up rates; no family choice model. Offers and Marketplace premiums are held fixed. The baseline
# is solved only to value the credits of young people who leave the Marketplace.
# Left out: more sign-up among people already eligible, and the reading that gives separate CHIP programs the 100% federal share.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/04_medikids.R
source("choice_model/breadth/common.R")
bc <- breadth_base(); p <- as.data.table(readRDS(bc$p_file))
# Credit lost per Marketplace member under 26 who leaves: a single person's own credit; in a family, that member's share of the benchmark
# (the family's required contribution doesn't change), if the family gets a credit.
e <- bc$base_eval; d <- bc$S$d; mem <- bc$F$fam$mem; hu <- bc$F$fam$hiu; mk <- c("mB", "mS", "mG")
cr <- rbind(data.table(A_AGE = d$A_AGE, el = d$elig_mcd, w = d$wgt * rowSums(e$sP[, mk]), v = e$sp$ptc),
            data.table(A_AGE = mem$A_AGE, el = mem$pub, w = mem$wgt * mem$on_plan * rowSums(e$fP[, mk])[mem$h], v = pmin(hu$base21[mem$h] * mem$rate_w * mem$ptc_elig_m, e$fp$ptc[mem$h])))
cr <- cr[A_AGE < 26 & !el, .(v = weighted.mean(v, w)), by = .(age = fifelse(A_AGE < 19, "0-18", "19-25"))]; print(cr)
k <- p[A_AGE < 26 & !(medicaid_chip_elig_hisim %in% TRUE)]
k[, src := fcase(cov_esi_adj == 1, "employer", cov_medicaid_adj == 1 | cov_medicare_adj == 1 | cov_other_adj == 1, "other", cov_marketplace_adj == 1, "marketplace", cov_offmarket_adj == 1, "other_nongroup", default = "uninsured")]
k[, age := fifelse(A_AGE < 19, "0-18", "19-25")]
n <- k[, .(m = sum(wgt) / 1e6), by = .(age, src)]; print(dcast(n, src ~ age, value.var = "m"), digits = 3)
# Sign-up assumptions. joiners per uninsured eligible person; crowd = share of all new enrollees who leave private coverage.
#   low:  Gresenz et al. 2012 (PMC3513615), children at 200-400% of poverty: 4.2 of every 100 newly eligible enroll, crowd-out 46%.
#   main: 65% of the uninsured (Urban HIPSM 2020, 60 to 70% for the uninsured eligible), crowd-out 50% (Lo Sasso and Buchmueller, as cited by Gresenz).
#   high: 73% (HIPSM, newly eligible under the ACA), crowd-out 60% (Gruber and Simon 2008, as cited by Gresenz).
A <- list(low = c(per100 = 4.2, crowd = 0.46), main = c(rate = 0.65, crowd = 0.50), high = c(rate = 0.73, crowd = 0.60))
per <- ledger_medicaid_per_enrollee(); tot <- setNames(per$per_enrollee_total_memo, per$group)   # federal and state cost of an average enrollee; the bill's federal share is 100%
cost <- c(`0-18` = tot[["child"]], `19-25` = tot[["adult_other"]] * LEDGER_AGE_19_25_RATIO_MEPS)    # young adults cost about 54% of the average adult (MEPS)
cat(sprintf("Cost per enrollee: $%.0f under 19, $%.0f at 19 to 25\n", cost[[1]], cost[[2]]))
kid_prem <- (LEDGER_KFF$family_total - LEDGER_KFF$single_total) * LEDGER_ESI_GROWTH_2026 / 2.5     # family tier less single, spread over an assumed 2.5 dependents
rows <- list()
for (v in names(A)) for (ages in list("0-18", c("0-18", "19-25"))) {
  x <- n[age %in% ages]; a <- A[[v]]; un <- x[src == "uninsured", .(m = sum(m)), by = age]; pv <- x[src %in% c("employer", "marketplace", "other_nongroup")]
  join_un <- if (v == "low") a[["per100"]] / 100 * x[, .(m = sum(m)), by = age]$m[match(un$age, x[, unique(age)])] * (1 - a[["crowd"]]) else a[["rate"]] * un$m
  names(join_un) <- un$age; leave <- join_un * a[["crowd"]] / (1 - a[["crowd"]])                    # by age
  pv <- merge(pv, data.table(age = names(leave), leave = leave), by = "age"); pv[, out := leave * m / sum(m), by = age]
  stopifnot(all(pv$out <= pv$m + 1e-9), all(join_un <= un$m + 1e-9))
  o <- function(s) -sum(pv[src == s, out]); enr <- join_un + leave
  outlay <- sum(enr * cost[names(enr)]) / 1e3; credits <- -pv[src == "marketplace", sum(out * cr$v[match(age, cr$age)])] / 1e3
  rows[[length(rows) + 1]] <- data.table(policy = "MediKids", version = paste0(v, ", ", if (length(ages) == 1) "0 to 18" else "under 26"), offers = "fixed", insured = sum(join_un), employer = o("employer"),
    medicaid = sum(enr), marketplace = o("marketplace"), other_nongroup = o("other_nongroup"), new_plan = 0, benchmark_pct = NA_real_, credits_b = credits, medicaid_b = outlay,
    net_federal_b = outlay + credits, sum_check = sum(enr) + o("employer") + o("marketplace") + o("other_nongroup") - sum(join_un), offers_lost_m = 0, converged = TRUE,
    tax_gain_upper_b = -o("employer") * kid_prem * 0.30 / 1e3)   # if every departure cut the employer premium, at an assumed 30% tax rate; not in the net
}
breadth_save(rbindlist(rows), "medikids")
# Automatic enrollment at birth, shown apart: by year ten about eight birth years are in. From only the uninsured staying in to nobody opting out.
b <- k[A_AGE < 8, .(m = sum(wgt) / 1e6), by = src]
nb <- data.table(case = c("only the uninsured stay in", "nobody opts out"), enroll_m = c(b[src == "uninsured", m], sum(b$m))); nb[, cost_b := enroll_m * cost[["0-18"]] / 1e3]
fwrite(nb, "results/breadth/medikids_newborns.csv"); print(nb, digits = 3)
