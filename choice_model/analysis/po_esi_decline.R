# EXPLORATORY diagnostic (not a reported score; no parameter is changed by it). Stop rule: closes once the table exists.
# Who leaves a still-offered ESI plan (no offer response), where they go, what the employer contributes, and the compensation shift behind the ESI exclusion line.
# Pair A: enhanced credits + central public option vs enhanced alone (2026, d72).  Pair B: enhanced alone vs base current law (so the PO increment is visible).
# Method: per row, leave = max(-dP(ESI), 0) (persons; HIU rows via member ESI counts, tc$W); destinations are allocated in proportion to the positive changes in the
# destination groups of the same row (public on-exchange, public off-exchange, private nongroup, uninsured, Medicaid/other). FPL band: annual MAGI FPL of the unit.
# HIU age band: age of the oldest member. Employer contribution = KFF total premium (ledger_esi_base) minus the model's flat employee contribution.
# Compensation shift = change in the ESI premium base of the ledger (ledger_esi_state), average marginal rate = tax change / base change (the ledger's own rate).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_esi_decline.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules(); sched <- sch$enhanced
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, sch$current_law_2026)
run <- function(po = NULL) score_policy(bc, c(list(label = "x", sched_scen = sched), if (!is.null(po)) list(po = po)), include = c("state", "eval"))
rr <- run(); rp <- run(po_config())
S <- rp$state$S; F <- rp$state$F; stopifnot(identical(S$d$pid, rr$state$S$d$pid), identical(S$d$pid, bc$S$d$pid))
d <- S$d; hu <- F$fam$hiu; mem <- F$fam$mem; tc <- F$tc; H <- nrow(hu); fw <- hu$W / hu$n_mod
fpl_band <- function(x) as.character(cut(x, c(-Inf, 138, 250, 400, Inf), c("<138", "138-250", "250-400", "400+"), right = FALSE))
age_band <- function(x) as.character(cut(x, c(-Inf, 35, 55, Inf), c("<35", "35-54", "55-64"), right = FALSE))
hage <- tapply(mem$A_AGE, mem$h, max)[as.character(seq_len(H))]
bs <- fpl_band(d$fpl); as_ <- age_band(d$A_AGE); bf <- fpl_band(hu$fpl); af <- age_band(as.numeric(hage))
mk <- c("mB", "mS", "mG"); ok <- c("oB", "oS", "oG")
growth <- if (!is.null(prm$esi_prem_growth_2026)) prm$esi_prem_growth_2026 else LEDGER_ESI_GROWTH_2026
ee1_t <- isTRUE(prm$esi_ee1_tier); ee1_r <- if (!is.null(prm$esi_ee1_prem_ratio)) prm$esi_ee1_prem_ratio else 0.70
emp_s <- ledger_esi_base(1, growth = growth, ee1_tier = ee1_t, ee1_prem_ratio = ee1_r) - prm$esi_ee_contrib_single
emp_f <- ledger_esi_base(3, growth = growth, ee1_tier = ee1_t, ee1_prem_ratio = ee1_r) - prm$esi_ee_contrib_family   # family premium (3+ ESI members): the model's family tier
mt <- ledger_mtr(S, F); tr_s <- ledger_tax_rate(mt$s); tr_h <- ledger_tax_rate(mt$h)
dests <- c("public_on", "public_off", "private_nongroup", "uninsured", "medicaid")
# per-state objects: singles destination probabilities by group; HIU destination PERSON weights by group
sgrp <- function(e, pub) {
  P <- e$sP; zero <- 0 * P[, "UN"]
  wpub <- if (pub) e$po$wpub else NULL; wpri <- if (pub) e$po$wpri else P[, PO_NG]
  list(esi = P[, "ESI"], public_on = if (pub) rowSums(wpub[, mk]) else zero, public_off = if (pub) rowSums(wpub[, ok]) else zero,
       private_nongroup = rowSums(wpri[, c(mk, ok)]), uninsured = P[, "UN"], medicaid = P[, "MCD"])
}
fgrp <- function(e, pub) {
  Pp <- if (pub) e$po$fwpri else e$fP; Pq <- if (pub) e$po$fwpub else 0 * e$fP
  pers <- function(M, W) rowSums(M * W)
  list(esi = pers(e$fP, tc$W$ESI), public_on = pers(Pq, tc$W$MKT), public_off = pers(Pq, tc$W$OFF),
       private_nongroup = pers(Pp, tc$W$MKT) + pers(Pp, tc$W$OFF), uninsured = pers(e$fP, tc$W$UN), medicaid = pers(e$fP, tc$W$MCD))
}
has_esi <- (tc$W$ESI > 0) * 1                                    # alternatives with any ESI member (policyholder indicator)
alloc <- function(g1, g0, w) {                                   # leave and destination persons per row (rows already in persons for HIUs)
  leave <- pmax(g0$esi - g1$esi, 0); pos <- sapply(dests, function(k) pmax(g1[[k]] - g0[[k]], 0)); tot <- rowSums(pos); tot[tot == 0] <- Inf
  list(leave = leave, dest = sweep(pos, 1, tot, "/") * leave, w = w)
}
# ESI premium base per unit (the ledger's arithmetic) for a state
base_s <- function(e) ledger_esi_base(1, growth = growth, ee1_tier = ee1_t, ee1_prem_ratio = ee1_r) * e$sP[, "ESI"]
base_f <- function(e) {
  b <- numeric(H)
  for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(mem, a)); n_a <- numeric(H); agg <- rowsum(as.numeric(ty == "ESI"), mem$h); n_a[as.integer(rownames(agg))] <- agg[, 1]
    b <- b + e$fP[, a] * (if (substr(a, 1, 1) == "S") n_a * ledger_esi_base(1, growth = growth, ee1_tier = ee1_t, ee1_prem_ratio = ee1_r) else ledger_esi_base(n_a, growth = growth, ee1_tier = ee1_t, ee1_prem_ratio = ee1_r)) }
  b
}
pair <- function(label, e1, e0, pub1) {
  g1s <- sgrp(e1, pub1); g0s <- sgrp(e0, FALSE); g1f <- fgrp(e1, pub1); g0f <- fgrp(e0, FALSE)
  as_s <- alloc(g1s, g0s, d$wgt); as_f <- alloc(g1f, g0f, rep(1, H))           # HIU quantities are already person weights
  # policyholders: singles = persons; HIUs = unit weight x fall in the probability of an alternative with an ESI member
  ph_f <- fw * pmax(rowSums((e0$fP - e1$fP) * has_esi), 0)
  # public gross premium per row (mean over the row's public enrollment), singles and HIUs
  pg_s <- if (pub1) rowSums(e1$po$wpub * cbind(e1$po$gross_po, e1$po$gross_po)) / pmax(rowSums(e1$po$wpub), 1e-300) else 0 * d$wgt
  pg_f <- if (pub1) rowSums(e1$po$fwpub[, PO_FNG, drop = FALSE] * sweep(e1$fp$gross1[, PO_FNG, drop = FALSE], 2, unlist(e1$po$fpo[PO_FTIER]), "*")) / pmax(rowSums(e1$po$fwpub), 1e-300) else 0 * fw
  # compensation shift ($): premium base lost per row, tax at the row's rate
  sh_s <- d$wgt * (base_s(e0) - base_s(e1)); sh_f <- fw * (base_f(e0) - base_f(e1))
  mk_rows <- function(unit, a, fb, ab, ph, emp, pg, sh, tr, wscale) rbindlist(lapply(dests, function(k) {
    p <- a$dest[, k] * wscale; share <- ifelse(a$leave > 0, a$dest[, k] / pmax(a$leave, 1e-300), 0)
    dt <- data.table(comparison = label, unit = unit, destination = k, fpl_band = fb, age_band = ab, persons = p, policyholders = ph * share, emp = emp, pg = pg,
                     shift = sh * share, tax = sh * share * tr)
    dt[, .(persons_m = sum(persons) / 1e6, policyholders_m = sum(policyholders) / 1e6, employer_contribution_mean = weighted.mean(emp, persons + 1e-12), public_gross_mean = if (k %in% c("public_on", "public_off")) weighted.mean(pg, persons + 1e-12) else NA_real_,
           comp_shift_B = sum(shift) / 1e9, tax_B = sum(tax) / 1e9), by = .(comparison, unit, destination, fpl_band, age_band)]
  }))
  rbind(mk_rows("singles", as_s, bs, as_, d$wgt * as_s$leave, emp_s, pg_s, sh_s, tr_s, d$wgt),
        mk_rows("families", as_f, bf, af, ph_f, emp_f, pg_f, sh_f, tr_h, rep(1, H)))
}
A <- pair("central_PO_vs_enhanced_alone", rp$eval, rr$eval, TRUE)
B <- pair("enhanced_alone_vs_base_current_law", rr$eval, bc$base_eval, FALSE)
tab <- rbind(A, B)
# policyholders column for singles: leave x weight x destination share, so singles' policyholders equal persons
tab[unit == "singles", policyholders_m := persons_m]
# Booked ESI gains use the parameterized cash-out rate. The gross leaver table uses the historical full-premium convention.
chk <- function(e1, e0) {
  b1 <- ledger_esi_tax_state(S, F, e1, prm, growth, mt); b0 <- ledger_esi_tax_state(S, F, e0, prm, growth, mt)
  gain <- ledger_esi_change(b0, b1, b1, prm$esi_decline_passthrough)$gain[["total"]]
  c(base_shift_B = b0$base_B - b1$base_B, tax_change_B = gain, revenue_per_premium_dollar = gain / (b0$base_B - b1$base_B))
}
cA <- chk(rp$eval, rr$eval); cB <- chk(rr$eval, bc$base_eval)
cat(sprintf("ledger check, central PO vs enhanced alone: premium base shift %.2f B, revenue gain %.2f B (ledger comparison %.2f B), revenue per premium dollar %.3f\n", cA[[1]], cA[[2]], rp$ledger$esi$revenue_gain_B - rr$ledger$esi$revenue_gain_B, cA[[3]]))
cat(sprintf("ledger check, enhanced alone vs base: premium base shift %.2f B, revenue gain %.2f B, revenue per premium dollar %.3f\n", cB[[1]], cB[[2]], cB[[3]]))
cat(sprintf("gross leaver tally (this table, net of entrants not netted): shift sum A %.2f B, B %.2f B\n", sum(A$comp_shift_B), sum(B$comp_shift_B)))
fwrite(tab, "choice_model/output/po_esi_decline_exploratory.csv")
show <- function(x, by) { r <- x[, .(persons_m = sum(persons_m), policyholders_m = sum(policyholders_m), employer_contribution = weighted.mean(employer_contribution_mean, persons_m + 1e-12),
                                      public_gross = weighted.mean(public_gross_mean, persons_m + 1e-12, na.rm = TRUE), comp_shift_B = sum(comp_shift_B), tax_B = sum(tax_B)), by = by]
  r[, avg_rate := tax_B / comp_shift_B]; print(r[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 3) else z)]) }
for (cmp in unique(tab$comparison)) { cat("\n====", cmp, "\n-- by destination\n"); show(tab[comparison == cmp], "destination")
  cat("-- by FPL band\n"); show(tab[comparison == cmp], "fpl_band"); cat("-- by age band\n"); show(tab[comparison == cmp], "age_band")
  cat("-- destination x FPL band (persons, M)\n"); print(dcast(tab[comparison == cmp, .(p = sum(persons_m)), by = .(destination, fpl_band)], destination ~ fpl_band, value.var = "p"))
  cat("-- destination x age band (persons, M)\n"); print(dcast(tab[comparison == cmp, .(p = sum(persons_m)), by = .(destination, age_band)], destination ~ age_band, value.var = "p")) }
# item 5: credit eligibility of leavers (persons), scenario states; and affordable-offer firewall check
chk5 <- function(e1, e0, lab) {
  leave_s <- d$wgt * pmax(e0$sP[, "ESI"] - e1$sP[, "ESI"], 0); credit_s <- e1$sp$ptc > 0
  aff_credit_s <- sum(d$wgt[d$affordable_esi %in% TRUE & credit_s])
  leave_f <- fw * pmax(rowSums((e0$fP - e1$fP) * has_esi), 0); credit_f <- e1$fp$ptc > 0
  aff_credit_f <- if ("affordable_family" %in% names(hu)) sum(fw[hu$affordable_family %in% TRUE & credit_f]) else NA_real_
  rep_s <- d$ptc_reporter %in% TRUE; rep_h <- if ("ptc_reporter" %in% names(hu)) hu$ptc_reporter %in% TRUE else rep(NA, H)
  cat(sprintf("   firewall: singles with an affordable offer, a credit and NOT a reported-subsidy (ptc_reporter) unit: %.6fM; with ptc_reporter: %.3fM (the base rule keeps reporters eligible, R/03_singles_data.R:95); leavers who are reporters %.3fM; HIUs with an affordable family offer, a credit, not reporter: %.6fM\n",
              sum(d$wgt[d$affordable_esi %in% TRUE & credit_s & !rep_s]) / 1e6, sum(d$wgt[d$affordable_esi %in% TRUE & credit_s & rep_s]) / 1e6, sum(leave_s[rep_s]) / 1e6,
              if ("affordable_family" %in% names(hu)) sum(fw[hu$affordable_family %in% TRUE & credit_f & !(rep_h %in% TRUE)]) / 1e6 else NA_real_))
  cat(sprintf("%s: leavers singles %.3fM, of which credit-eligible (offer unaffordable under the base rules) %.3fM, with an affordable offer %.3fM; HIU policyholders leaving %.3fM, credit-eligible %.3fM; units with an AFFORDABLE offer and a credit: singles %.6fM, HIUs %.6fM\n",
              lab, sum(leave_s) / 1e6, sum(leave_s[credit_s]) / 1e6, sum(leave_s[d$affordable_esi %in% TRUE]) / 1e6, sum(leave_f) / 1e6, sum(leave_f[credit_f]) / 1e6, aff_credit_s / 1e6, aff_credit_f / 1e6)) }
cat("\n"); chk5(rp$eval, rr$eval, "central PO vs enhanced alone"); chk5(rr$eval, bc$base_eval, "enhanced alone vs base")
x <- rp$eval; po_off_credit <- sum(d$wgt[x$sp$ptc > 0] * rowSums(x$po$wpub[x$sp$ptc > 0, ok]))
cat(sprintf("public off-exchange enrollment of singles with a credit in the scenario: %.6fM\n", po_off_credit / 1e6))
