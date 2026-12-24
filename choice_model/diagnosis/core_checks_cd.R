# choice_model/diagnosis/core_checks_cd.R: agreed plan step 5, checks (c) and (d). Locked v0.3.15. Diagnosis, not a score.
# (c) Permanent credits: new Marketplace enrollees and credit each, by income, offers held fixed, 2026. Set beside CBO 60437 Table 3 (average 2025-2034, June 2024 baseline).
#     Credits here are the whole change less what current enrollees gain at the old choices, as in 25_v0315_credit_cost_split.R.
# (d) "Unwinding" backcast: it ends ACA expansion for adults on Medicaid. KFF surveyed people dropped in 2023-24. Splits the model's result by income and by whether a job offer is on hand.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/core_checks_cd.R
source("choice_model/breadth/common.R"); bc <- breadth_base(); S <- bc$S; F <- bc$F; hu <- F$fam$hiu; mem <- F$fam$mem; b <- bc$base_eval
# ---- c ----
r <- score_policy(bc, list(label = "credits", sched_scen = sch$enhanced, offers = list(mode = "none")), include = c("state", "eval")); e <- r$eval; mk <- c("mB", "mS", "mG")
bin <- function(x) cut(x, c(-Inf, 150, 200, 300, 400, 500, 600, 750, Inf), right = FALSE, labels = c("<150", "150-200", "200-300", "300-400", "400-500", "500-600", "600-750", "750+"))
mp <- function(fP) ledger_member_prob(F, fP, "MKT")
enr <- rbind(data.table(fpl = S$d$fpl_proj, base = S$d$wgt * rowSums(b$sP[, mk]), new = S$d$wgt * rowSums((e$sP - b$sP)[, mk])),
             data.table(fpl = hu$fpl_proj[mem$h], base = mem$wgt * mp(b$fP), new = mem$wgt * (mp(e$fP) - mp(b$fP))))
one <- c(B = 1, S = 1, G = 1); fac <- e$factors[c("B", "S", "G")]; attributes(fac) <- list(names = c("B", "S", "G")); prm <- bc$prm
es <- function(s, f) eo_s_eval(S, S$d, prm, s, f, FALSE, need_L = FALSE); ef <- function(s, f) eo_f_eval(F, F$fam, prm, s, f, character(0), need_L = FALSE)
s0 <- es(sch$current_law_2026, one); f0 <- ef(sch$current_law_2026, one); s1 <- es(sch$enhanced, fac); f1 <- ef(sch$enhanced, fac); swp <- function(a, z) { a$P <- z$P; a }
B <- c(ptcf_s_state(S, swp(s1, s0), 1), ptcf_f_state(swp(f1, f0), F$fam, fac, 1, sch$enhanced)); C <- c(ptcf_s_state(S, s1, 1), ptcf_f_state(f1, F$fam, fac, 1, sch$enhanced))
cr <- data.table(fpl = c(S$d$fpl_proj, hu$fpl_proj), new_credits = C - B); scale <- if (max(enr$fpl, na.rm = TRUE) < 100) 100 else 1
tab <- merge(enr[, .(base_m = sum(base) / 1e6, new_m = sum(new) / 1e6), keyby = .(band = bin(fpl * scale))], cr[, .(new_credits_b = sum(new_credits) / 1e9), keyby = .(band = bin(fpl * scale))], all = TRUE)
tab <- rbind(tab, tab[band %in% c("<150", "150-200", "200-300", "300-400"), .(band = "below 400", base_m = sum(base_m), new_m = sum(new_m), new_credits_b = sum(new_credits_b))],
             tab[!band %in% c("<150", "150-200", "200-300", "300-400"), .(band = "400 and above", base_m = sum(base_m), new_m = sum(new_m), new_credits_b = sum(new_credits_b))], tab[, .(band = "all", base_m = sum(base_m), new_m = sum(new_m), new_credits_b = sum(new_credits_b))])
tab[, credit_per_new := 1000 * new_credits_b / new_m][, share_new_pct := 100 * new_m / new_m[band == "all"]]; fwrite(tab, "results/diagnosis/credit_per_new_enrollee.csv"); print(tab)
rm(r, e, s0, s1, f0, f1); invisible(gc())
# ---- d ----
p <- readRDS(bc$p_file); repeal <- p3_switch_a(); cf <- repeal(copy(p))
t <- p[which(A_AGE >= 19 & A_AGE <= 64 & cov_medicaid_adj %in% 1 & medicaid_chip_elig_hisim %in% TRUE & !cf$medicaid_chip_elig_hisim), .(pid, wgt, fpl = pe_aca_magi_fpl_pct, own = NOW_OWNGRP == 1 | ESICOULD == 1, lawful = lawful_present %in% c(1, TRUE), work = WSAL_VAL > 0)]
ss <- build_scenario_state(bc, elig_modifier = repeal); e <- solve_premiums(ss$S, ss$F, prm, bc$sched_base, bc$R0, verbose = FALSE, base = b, b0 = bc$b0)
S2 <- ss$S; F2 <- ss$F; m2 <- F2$fam$mem; g <- function(k) ledger_member_prob(F2, e$fP, k); off_h <- F2$fam$hiu$offer1 | F2$fam$hiu$offer2
d <- rbind(data.table(pid = S2$d$pid, UN = e$sP[, "UN"], ESI = e$sP[, "ESI"], MKT = rowSums(e$sP[, mk]), OFF = rowSums(e$sP[, c("oB", "oS", "oG")]), MCD = e$sP[, "MCD"], offer = S2$d$elig_esi %in% TRUE),
           data.table(pid = m2$pid, UN = g("UN"), ESI = g("ESI"), MKT = g("MKT"), OFF = g("OFF"), MCD = g("MCD"), offer = off_h[m2$h]))
d <- merge(d, t, by = "pid"); d[, band := fcase(fpl < 100, "1. under 100", fpl < 138, "2. 100-138", fpl < 200, "3. 138-200", default = "4. 200+")]
sm <- function(x) x[, .(people_m = sum(wgt * (1 - MCD)) / 1e6, uninsured = 100 * sum(wgt * UN) / sum(wgt * (1 - MCD)), employer = 100 * sum(wgt * ESI) / sum(wgt * (1 - MCD)), marketplace = 100 * sum(wgt * MKT) / sum(wgt * (1 - MCD)),
                        offer_pct = 100 * weighted.mean(offer, wgt), work_pct = 100 * weighted.mean(work, wgt), lawful_pct = 100 * weighted.mean(lawful, wgt))]
o <- rbind(cbind(group = "all", sm(d)), d[, sm(.SD), keyby = .(group = band)], cbind(group = "100 and above", sm(d[fpl >= 100])), cbind(group = "offer on hand", sm(d[offer == TRUE])), cbind(group = "no offer", sm(d[offer == FALSE])), cbind(group = "100+, offer on hand", sm(d[offer == TRUE & fpl >= 100])))
fwrite(o, "results/diagnosis/medicaid_exit_destinations.csv"); print(o)
