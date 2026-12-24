# choice_model/breadth/08_m4a_stage1.R: Medicare for America stage 1, full population. Accounting check, NOT A SCORE. Stops if people or dollars don't add up.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/08_m4a_stage1.R
source("choice_model/breadth/common.R"); bc <- breadth_base(); S <- bc$S; F <- bc$F; b <- bc$base_eval; ok <- function(x, m) { if (!isTRUE(x)) stop("FAILED: ", m, call. = FALSE); cat("ok:", m, "\n") }
x <- m4a_people(bc); p <- readRDS(bc$p_file); col <- function(y) y[, sapply(.SD, sum) / 1e6, .SDcols = intersect(c(M4A_PLACES, "PUB"), names(y))]
ok(nrow(x) == p[A_AGE <= 64, .N] && abs(sum(x$w) - p[A_AGE <= 64, sum(wgt)]) < 1, sprintf("all %.2fM people under 65 are here once", sum(x$w) / 1e6)); ok(m4a_gap(x) < 1e-6, "before: each person's places sum to their weight")
# The modeled part must equal the model's own coverage table (held-constant people are not in it).
cv <- p2_coverage(S, F, b)[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]; mc <- col(x[held == FALSE])
ok(all(abs(mc[cv$group] - cv$millions) < 1e-6), "the modeled part matches the model's coverage table")
off <- m4a_assign(x, on = FALSE); ok(identical(off[, M4A_PLACES, with = FALSE], x[, M4A_PLACES, with = FALSE]) && sum(off$PUB) == 0, "policy off: the baseline comes back exactly")
on <- m4a_assign(x); ok(m4a_gap(on) < 1e-6, "after: each person's places sum to their weight"); ok(identical(on[, .(ESI, PAR, MIL, IHS)], x[, .(ESI, PAR, MIL, IHS)]), "employer, military and tribal coverage don't move")
tab <- data.table(place = c(M4A_PLACES, "PUB"), before = c(col(x), PUB = 0), after = col(on)); tab[, change := after - before]; ok(abs(sum(tab$change)) < 1e-6, "coverage changes sum to zero")
ok(all(col(on)[M4A_MOVES] == 0) && abs(sum(on$PUB) - sum(as.matrix(x[, M4A_MOVES, with = FALSE]))) < 1e-3, "programs that end are empty and the public plan has exactly their people"); print(tab, digits = 4)
d <- m4a_dollars(bc, x, on); d0 <- m4a_dollars(bc, x, off); ok(all(d0$ends == 0 & d0$no_rule_yet == 0), "policy off: no dollars end"); L <- function(k, v = "before") d[line == k][[v]]
# Each line against a total computed another way.
one <- c(B = 1, S = 1, G = 1); s0 <- eo_s_eval(S, S$d, bc$prm, bc$sched_base, one, FALSE, need_L = FALSE); f0 <- eo_f_eval(F, F$fam, bc$prm, bc$sched_base, one, character(0), need_L = FALSE)
cr <- (sum(ptcf_s_state(S, s0, 1)) + sum(ptcf_f_state(f0, F$fam, one, 1, bc$sched_base))) / 1e9; ok(abs(cr - L("Marketplace credits")) < 1e-6, sprintf("credits match a household-by-household sum ($%.1fB)", cr))
per <- ledger_medicaid_per_enrollee(); fm <- if (isTRUE(bc$prm$ledger_state_fmap)) ledger_state_fmap() else NULL; mb <- ledger_medicaid(S, F, b, per, fmap = fm)
o <- rbindlist(list(S$sg$held_constant, F$fam$held_constant), use.names = TRUE, fill = TRUE)[A_AGE > 64 & cov_medicaid_adj == 1]; og <- as.character(ledger_member_group(o$A_AGE, o$pe_medicaid_group, o$pe_chip_eligible))
old_f <- sum(o$wgt * ledger_medicaid_fed_price(og, o$GESTFIPS, per, fm)) / 1e9; old_t <- sum(o$wgt * per$per_enrollee_total_memo[match(og, per$group)]) / 1e9; all_t <- sum(mb$persons_m * per$per_enrollee_total_memo) / 1e3
ok(abs(mb$total_B - old_f - L("Medicaid and CHIP, federal")) < 1e-6, sprintf("federal Medicaid matches the ledger ($%.1fB, less $%.1fB for people 65 and over)", mb$total_B, old_f))
ok(abs(all_t - old_t - L("Medicaid and CHIP, federal") - L("Medicaid and CHIP, state")) < 1e-6, "federal plus state Medicaid matches enrollment times total cost per person")
# Dollars must follow people: everyone whose Medicaid ends is on the public plan, and the rest have another plan.
held_m <- x[held == TRUE & cov_medicaid_adj == 1]; sec <- held_m[ESI + MIL + IHS > 0, sum(w)] / 1e6; ok(abs(sec - attr(d, "second_m")) < 1e-9, sprintf("%.2fM people keep another plan and lose Medicaid as second coverage", sec))
hp <- ledger_medicaid_fed_price(as.character(ledger_member_group(held_m$A_AGE, held_m$pe_medicaid_group, held_m$pe_chip_eligible)), held_m$GESTFIPS, per, fm); ht <- per$per_enrollee_total_memo[match(as.character(ledger_member_group(held_m$A_AGE, held_m$pe_medicaid_group, held_m$pe_chip_eligible)), per$group)]
keep <- held_m[, cov_esi_adj %in% 1 | cov_esi_out %in% 1 | (cov_other_adj %in% 1 & !cov_medicare_adj %in% 1)]   # from the raw flags, not the assigned place
ok(abs(sum((held_m$w * hp)[keep]) / 1e9 - L("Medicaid and CHIP, federal", "no_rule_yet")) < 1e-6 && abs(sum((held_m$w * (ht - hp))[keep]) / 1e9 - L("Medicaid and CHIP, state", "no_rule_yet")) < 1e-6, "second-coverage dollars match a sum from the raw coverage flags")
wv <- (sum(read.csv("choice_model/data/section1332_reinsurance_2026.csv")$award_dollars) + sum(read.csv("choice_model/data/bhp_enrollment_2026.csv")$first_half_waiver_dollars)) / 1e9; bw <- ledger_bhp_1332(S, F, b, bc$factors_base, bc$sched_base)
ok(abs(wv - bw[["section1332"]]) < 1e-6, sprintf("waiver payments match the award files ($%.1fB); the Basic Health Program part ($%.1fB) is a model estimate", wv, bw[["bhp"]]))
ok(all(d[grepl("Marketplace|Basic Health", line), stays] == 0) && L("Employer plan premiums, modeled enrollees only", "ends") == 0, "Marketplace money ends and employer premiums stay"); ok(all(abs(d[grepl("Medicaid", line), stays]) < 1e-9), "no Medicaid dollar is left unexplained")
half <- m4a_dollars(bc, x, m4a_assign(x, join_un = 0.5)); ok(isTRUE(all.equal(half$ends, d$ends)), "enrolling fewer uninsured people doesn't change which programs end"); print(d, digits = 5)
cat(sprintf("Employer tax revenue forgone, unchanged in case 1: $%.1fB\n", attr(d, "esi_tax_B"))); ov <- m4a_overlaps(x); print(ov, digits = 3)
cat(sprintf("Not priced: %.2fM held-constant people on employer coverage; %.2fM people under 65 with Medicare, %.2fM of them on employer coverage\n", x[held == TRUE, sum(ESI)] / 1e6, x[held == TRUE & cov_medicare_adj == 1, sum(w)] / 1e6, x[held == TRUE & cov_medicare_adj == 1, sum(ESI)] / 1e6))
fwrite(tab, "results/breadth/m4a_stage1_people.csv"); fwrite(d, "results/breadth/m4a_stage1_dollars.csv"); fwrite(ov, "results/breadth/m4a_stage1_overlaps.csv"); cat("ALL CHECKS PASSED\n")
