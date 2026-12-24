# test_public_option_report.R: public option reporting: who joins, the split of the tax exclusion change, and changes by income all add up to the totals.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_public_option_report.R
source("choice_model/tests/helpers.R")
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules(); sched <- sch$enhanced
bc <- base_2026(); bc$prm$prem_joint_stall_tol <- 1e-4; prm <- bc$prm   # a public plan plus enhanced credits needs this limit, as in policies/choice_act.R
run <- function(...) score_policy(bc, c(list(label = "x", sched_scen = sched), list(...)), include = c("state", "eval"))
rr <- run(); rp <- run(po = po_config()); rof <- run(offers = list(mode = "perm"), po = po_config()); rbo <- run(offers = list(mode = "perm"))
S <- rp$state$S; F <- rp$state$F; d <- S$d; tc <- F$tc; er <- rr$eval; ep <- rp$eval
mt <- ledger_mtr(S, F)

# ---- 1. leakage vs an independent tabulation ----
rep1 <- po_report(S, F, ep, er)
sw <- d$wgt; ex_s <- sum(sw * pmax(er$sP[, "ESI"] - ep$sP[, "ESI"], 0))
ex_f <- 0
for (h in seq_len(nrow(F$fam$hiu))) { a_ <- 0; for (a in colnames(ep$fP)) a_ <- a_ + (er$fP[h, a] - ep$fP[h, a]) * tc$W$ESI[h, a]; ex_f <- ex_f + max(a_, 0) }
ok(abs(rep1[["po_leave_esi_offered_m"]] - (ex_s + ex_f) / 1e6) < 1e-9, sprintf("persons leaving a still-offered ESI plan match the direct tabulation (%.3fM)", rep1[["po_leave_esi_offered_m"]]))
ok(sum(rep1[c("po_leave_esi_to_public_m", "po_leave_esi_to_private_m", "po_leave_esi_to_uninsured_m")]) <= rep1[["po_leave_esi_offered_m"]] + 1e-9, "ESI destinations do not exceed the leavers")
mc_s <- sum(sw * pmax(er$sP[, "MCD"] - ep$sP[, "MCD"], 0))
ok(rep1[["po_leave_mcd_m"]] >= mc_s / 1e6 - 1e-9 && rep1[["po_leave_mcd_to_public_m"]] <= rep1[["po_leave_mcd_m"]] + 1e-12, "Medicaid leavers include the singles tabulation; destination to public bounded by leavers")

# ---- 2. exclusion split ----
l_ref <- rr$ledger; l_po <- rp$ledger
xs <- po_exclusion_split(S, F, ep, er, ep, er, 2026, prm, mt)
led_diff <- -(l_po$esi$revenue_gain_B - l_ref$esi$revenue_gain_B)
ok(abs(xs[["total"]] - led_diff) < 1e-9, sprintf("exclusion change vs pairing equals the ledger difference (%.3f B)", xs[["total"]]))
ok(abs(xs[["decline"]] - xs[["total"]]) < 1e-12 && abs(xs[["drops"]]) < 1e-12 && abs(xs[["decline"]] + xs[["drops"]] - xs[["total"]]) < 1e-12, "no-offer arm: decline = total, drops = 0")
ok(xs[["decline_employer"]] == 0 && l_po$esi$voluntary_employer_gain_B == 0,
   "voluntary ESI declines book no employer-funded cash-out at the default")
ok(abs(xs[["decline"]] + l_po$esi$voluntary_employee_gain_B - l_ref$esi$voluntary_employee_gain_B) < 1e-9,
   "voluntary ESI declines retain the tax effect of employee pretax deductions")

# ---- 3. offers arm ----
ss <- rof$state; eo <- rof$eval
# As in the ledger, "offers fixed" means the state before any new offers were added.
ok(!is.null(rof$state$esi_fixed_offers) && !is.null(rbo$state$esi_fixed_offers), "both runs with offer responses kept the state from before new offers")
o1 <- rof$state$esi_fixed_offers; o0 <- rbo$state$esi_fixed_offers
e_nd <- eval_both_po(o1$S, o1$F, prm, sched, eo$factors, eo$po$L_po); e0_nd <- eval_both(o0$S, o0$F, prm, sched, rbo$eval$factors)
xo <- po_exclusion_split(ss$S, ss$F, eo, rbo$eval, e_nd, e0_nd, 2026, prm, ledger_mtr(ss$S, ss$F))
ok(abs(xo[["decline"]] + xo[["drops"]] - xo[["total"]]) < 1e-12, "offers arm: decline part + drop part = total exclusion change")
ok(abs(xo[["total"]] - (-(rof$ledger$esi$revenue_gain_B - rbo$ledger$esi$revenue_gain_B))) < 1e-9, sprintf("offers arm total equals the ledger difference against enhanced with offers (%.3f B; decline %.3f, drops %.3f)", xo[["total"]], xo[["decline"]], xo[["drops"]]))
vol <- function(r) r$ledger$esi$voluntary_employer_gain_B + r$ledger$esi$voluntary_employee_gain_B
ok(abs(xo[["decline"]] + vol(rof) - vol(rbo)) < 1e-9, "decline part equals the ledger's own line for workers who turn down an offer they still have")

# ---- 4. enrollment and insured change ----
pl <- po_ledger(S, F, ep)
x <- ep$po; fam_p <- 0
for (h in seq_len(nrow(F$fam$hiu))) for (a in colnames(x$fwpub)) fam_p <- fam_p + x$fwpub[h, a] * (tc$W$MKT[h, a] + tc$W$OFF[h, a])
pers_direct <- (sum(sw * rowSums(x$wpub)) + fam_p) / 1e6
ok(abs(rep1[["po_public_on_m"]] + rep1[["po_public_off_m"]] - pers_direct) < 1e-9 && abs(pl$public_persons_m - pers_direct) < 1e-9, sprintf("public report and ledger match the direct person count (%.3fM)", pers_direct))
dins <- sum(rep1[grep("^po_dins_", names(rep1))])
direct <- (sum(sw * (er$sP[, "UN"] - ep$sP[, "UN"])) + sum(rowSums((er$fP - ep$fP) * tc$W$UN))) / 1e6
ok(abs(dins - direct) < 1e-9, sprintf("insured change by FPL band and credit status sums to the direct change (%.3fM)", dins))

# ---- 5. diagnostics and the PTC decomposition ----
ctx <- po_ctx(S, F, ep$factors, ep$po$L_po)
ctx$po$delta <- 0
f0 <- po_f_eval(F, F$fam, prm, sched, ctx)
ctx$po$delta <- 0.3   # family utilities already include price sensitivity, so this is in log-odds units
f1 <- po_f_eval(F, F$fam, prm, sched, ctx)
# Use interior probabilities so rounding at the tails cannot dominate the log-odds comparison.
both <- f0$Pi > 1e-5 & f0$Pi < 1 - 1e-5 & f1$Pi > 1e-5 & f1$Pi < 1 - 1e-5
ng <- tc$N$MKT + tc$N$OFF
ok(any(both & ng > 1) && max(abs(qlogis(f1$Pi[both]) - qlogis(f0$Pi[both]) - 0.3 * ng[both] / ctx$po$lambda)) < 1e-8,
   "the public preference shifts within-tier log odds per family member covered")

ok(all(is.finite(rep1[c("po_pubshare_tier_B", "po_pubshare_tier_S", "po_pubshare_tier_G")])) && all(rep1[grep("^po_pubshare", names(rep1))] >= 0 & rep1[grep("^po_pubshare", names(rep1))] <= 1, na.rm = TRUE), "public shares are finite and in [0, 1]")
ok(rep1[["po_bench_eff_pct_vs_pair"]] < 0 && rep1[["po_private_silver_pct_vs_pair"]] < 0, sprintf("effective benchmark %.2f%% and private silver %.2f%% below the pairing", rep1[["po_bench_eff_pct_vs_pair"]], rep1[["po_private_silver_pct_vs_pair"]]))
dc <- po_decompose(S, F, er, ep, sched, prm)
ok(abs(dc$start - l_ref$ptc$scen$total_B) < 1e-6 && abs(dc$end - l_po$ptc$scen$total_B) < 1e-6, sprintf("decomposition starts at the pairing PTC (%.3f) and ends at the po PTC (%.3f)", dc$start, dc$end))
ok(abs(sum(dc$forward) - (dc$end - dc$start)) < 1e-6 && abs(sum(dc$reverse) - (dc$end - dc$start)) < 1e-6, "forward and reverse pieces both sum to the total PTC change (zero residual)")
cat("test_public_option_report: all passed\n")
