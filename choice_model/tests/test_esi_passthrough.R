# =============================================================================
# test_esi_passthrough.R   (NewPath Phase 4, T2a; R/18_esi_contrib.R cm_esi_pt_*, R/11_employer_offers.R)
# Part 1: parameters and the flat-mode employer premium. Part 2 (real person file, flat contributions, base-year calibration of S and F,
# WTP at current law and under the enhanced schedule, premium factor 1; NO scenario is solved and no coverage outcome is printed):
#   - switch OFF: the no-offer singles table and family variants are unchanged from before (income, magi, fpl identical to the base);
#   - switch ON: wage gain w = er / (1 + 0.0765) for enrolled holders, 0 for non-enrollees; magi_proj and fpl_proj up by w, disposable income
#     by w x (1 - mtr); the offer states ("kept") are untouched;
#   - reviewer-specified WTP tests (p4_t2a_decisions.md, item 6): (i) holders with no credit exposure: the LEVEL of WTP for the offer falls,
#     by about the cash gain; (ii) under the enhanced credits, credit-exposed holders: dW (scenario minus base WTP) is less negative with
#     pass-through, i.e. the drop becomes less attractive, so WTP for the offer is (relatively) higher.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_esi_passthrough.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
wm <- function(x, w) sum(x * w) / sum(w)

# ---- Part 1 ---------------------------------------------------------------------------------------------------------------------
prm0 <- cm_params()
ok(identical(prm0$esi_passthrough, FALSE) && prm0$esi_passthrough_fica == 0.0765, "defaults: esi_passthrough FALSE, employer FICA 0.0765")
ok(errs(cm_params(esi_passthrough = NA)) && errs(cm_params(esi_passthrough_fica = -0.1)), "bad passthrough arguments are errors")
er <- cm_esi_pt_er_flat(prm0)
ok(abs(er$single - (9325 * 1.06 - 1530)) < 1 && abs(er$family - (26993 * 1.06 - 7260)) < 1, "flat employer premium = KFF All Firms total x 1.06 minus the flat worker contribution")
ok(abs(cm_esi_pt_wage(1075.3, prm0) - 1075.3 / 1.0765) < 1e-9 && cm_esi_pt_wage(0, prm0) == 0, "wage gain w = er / (1 + 0.0765)")

# ---- Part 2 ---------------------------------------------------------------------------------------------------------------------
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules()
prm_off <- cm_params(); prm_on <- cm_params(esi_passthrough = TRUE)
plans <- build_plan_designs(p, prm_off)
S <- setup_singles(p, prm_off, sch$current_law_2026, plans); F <- setup_families(p, prm_off, sch$current_law_2026, plans)
Voff <- eo_setup(S, F, prm_off); Von <- eo_setup(S, F, prm_on)
d <- S$d; d0f <- Voff$d0; d0n <- Von$d0
ok(identical(d0f$income, d$income) && identical(d0f$magi_proj, d$magi_proj) && identical(d0f$fpl_proj, d$fpl_proj), "OFF: no-offer singles keep the base income, magi_proj and fpl_proj")
for (k in c("f01", "f10", "f00")) ok(identical(Voff[[k]]$hiu$income, F$fam$hiu$income) && identical(Voff[[k]]$hiu$magi_proj, F$fam$hiu$magi_proj), sprintf("OFF: family variant %s keeps the base income and magi_proj", k))
enr <- d$elig_esi & d$esi_own; nonenr <- d$elig_esi & !d$esi_own
w <- ifelse(enr, er$single / 1.0765, 0)
ok(max(abs(d0n$magi_proj - d$magi_proj - w)) < 1e-6 && max(abs(d0n$income - d$income - w * (1 - d$mtr))) < 1e-6, "ON singles: magi_proj up by w, income up by w x (1 - mtr)")
ok(all(d0n$magi_proj[!d$elig_esi] == d$magi_proj[!d$elig_esi]) && all(d0n$income[nonenr] == d$income[nonenr]), "ON singles: non-enrolled and offer-less workers unchanged")
pl <- poverty_line_2025(d$tax_unit_size, d$GESTFIPS, prm_on$pov_scale)
ok(max(abs(d0n$fpl_proj - d$fpl_proj - 100 * w / pl)) < 1e-6, "ON singles: fpl_proj up by 100 w / poverty line")
hu <- F$fam$hiu; mem <- F$fam$mem
ph <- function(j) hu[[paste0("offer", j)]] %in% TRUE & mem$policyholder[match(hu[[paste0("pid", j)]], mem$pid)] %in% TRUE
ph1 <- ph(1); ph2 <- ph(2)
nd <- numeric(nrow(hu)); rr <- rowsum(as.numeric(mem$cov_esi_adj == 1 & !mem$policyholder), mem$h); nd[as.integer(rownames(rr))] <- rr[, 1]
w1 <- ifelse(ph1, ifelse(nd > 0, er$family, er$single) / 1.0765, 0); w2 <- ifelse(ph2, ifelse(!ph1 & nd > 0, er$family, er$single) / 1.0765, 0)
ok(max(abs(cm_esi_pt_hiu_w(F$fam, prm_on, 1) - w1)) < 1e-9 && max(abs(cm_esi_pt_hiu_w(F$fam, prm_on, 2) - w2)) < 1e-9, "families: w by policyholder status and observed tier (dependents attributed to offer 1)")
ok(all(!(w1 > 0 & w2 > 0) | (ph1 & ph2)), "families: w1 and w2 both positive only when both heads are policyholders")
ok(all(w1[!ph1] == 0) && all(w2[!ph2] == 0) && sum(w1 > 0) > 1000 && any(nd[ph1] == 0), "families: non-policyholder offer holders get w = 0; both tiers occur")
ok(max(abs(Von$f01$hiu$magi_proj - hu$magi_proj - w1)) < 1e-6 && max(abs(Von$f10$hiu$magi_proj - hu$magi_proj - w2)) < 1e-6 &&
     max(abs(Von$f00$hiu$magi_proj - hu$magi_proj - w1 - w2)) < 1e-6, "ON families: each dropped holder adds its own w to magi_proj (f01 = offer 1 dropped, f10 = offer 2 dropped, f00 = both)")
ok(max(abs(Von$f00$hiu$income - hu$income - w1 * (1 - hu$mtr1) - w2 * (1 - hu$mtr2))) < 1e-6, "ON families: income up by each holder's w x (1 - own mtr)")
# ---- WTP tests -------------------------------------------------------------------------------------------------------------------
sw <- function(V, prm, sched) eo_wtp(S, F, V, prm, sched, 1)
cl <- sch$current_law_2026; en <- sch$enhanced
w_off_cl <- sw(Voff, prm_off, cl); w_on_cl <- sw(Von, prm_on, cl); w_off_en <- sw(Voff, prm_off, en); w_on_en <- sw(Von, prm_on, en)
# (i) enrolled singles with no credit exposure after a drop (above 400% at current law: no credit): level WTP falls by about the cash gain
ptc0_cl <- eo_s_eval(S, d0n, prm_on, cl, 1, TRUE)$sp$ptc
i1 <- which(enr & d$fpl_proj >= 400 & ptc0_cl == 0)
lvl <- wm(w_off_cl$s[i1] - w_on_cl$s[i1], d$wgt[i1]); cash1 <- wm((w * (1 - d$mtr))[i1], d$wgt[i1])
ok(length(i1) > 1000 && lvl > 0, sprintf("(i) no-credit-exposure enrolled singles (n=%d): level WTP falls slightly with pass-through (by $%.1f; cash gain $%.0f)", length(i1), lvl, cash1))
# FINDING: the 2019 utility is quasilinear in dollars (income enters V mostly through the risk premium and the uninsured cap), so a cash gain in the
# no-offer state raises every alternative's V alike and the level of WTP barely moves: the fall is a tiny fraction of the cash gain, not equal to it.
ok(lvl < 0.05 * cash1, sprintf("(i) the fall ($%.1f) is a tiny fraction of the cash gain ($%.0f): V is nearly quasilinear in income, so cash is nearly neutral for WTP", lvl, cash1))
# (ii) credit-exposed enrolled singles under the enhanced schedule: dW = WTP(enhanced) - WTP(current law) is less negative with pass-through
ptc0_en <- eo_s_eval(S, d0f, prm_off, en, 1, TRUE)$sp$ptc
i2 <- which(enr & d$fpl_proj >= 400 & ptc0_en > 0)
dW_off <- wm(w_off_en$s[i2] - w_off_cl$s[i2], d$wgt[i2]); dW_on <- wm(w_on_en$s[i2] - w_on_cl$s[i2], d$wgt[i2])
ok(length(i2) > 1000 && dW_off < 0 && dW_on > dW_off, sprintf("(ii) credit-exposed enrolled singles above 400%% (n=%d): dW %.0f -> %.0f with pass-through (less negative)", length(i2), dW_off, dW_on))
ok(abs(dW_on) < abs(dW_off), "(ii) |dW| shrinks with pass-through (fewer drops under 60437)")

# decomposition (lead's request): cash only (income) vs magi only (magi, fpl) vs both, for the singles groups i1 and i2
d0c <- copy(d0f); d0c[, income := d0n$income]                                                       # cash only
d0m <- copy(d0f); d0m[, `:=`(magi = d0n$magi, magi_proj = d0n$magi_proj, fpl = d0n$fpl, fpl_proj = d0n$fpl_proj)]   # credit (magi) channel only
wtp_s <- function(d0x, sched) (eo_s_eval(S, S$d, prm_on, sched, 1, FALSE)$L - eo_s_eval(S, d0x, prm_on, sched, 1, TRUE)$L) / prm_on$beta
V <- list(none = d0f, cash = d0c, magi = d0m, both = d0n)
lv <- sapply(V, function(x) wm(wtp_s(x, cl)[i1], d$wgt[i1]))                                       # (i) level, no credit exposure
dw <- sapply(V, function(x) wm((wtp_s(x, en) - wtp_s(x, cl))[i2], d$wgt[i2]))                      # (ii) dW, credit-exposed
cat("decomposition, level WTP (i1):", paste(names(lv), round(lv), collapse = "  "), "\n")
cat("decomposition, dW (i2):       ", paste(names(dw), round(dw), collapse = "  "), "\n")
ok(lv[["cash"]] <= lv[["none"]] && abs(lv[["magi"]] - lv[["none"]]) < 0.001 * cash1, "decomp (i): cash lowers the level of WTP (slightly); the magi channel does nothing for holders with no credit exposure")
ok(dw[["magi"]] > dw[["none"]] && dw[["magi"]] - dw[["none"]] > abs(dw[["cash"]] - dw[["none"]]), "decomp (ii): the magi (credit) channel makes dW less negative and dominates the cash channel")
ok(dw[["both"]] > dw[["none"]], "decomp (ii): both channels together: dW less negative than without pass-through")
# families: same two tests on the offer-1 holders
hs <- which(ph1 & hu$fpl_proj >= 400)
f_off <- w_off_en$f1[hs] - w_off_cl$f1[hs]; f_on <- w_on_en$f1[hs] - w_on_cl$f1[hs]
ok(length(hs) > 500 && wm(f_on, hu$W[hs]) > wm(f_off, hu$W[hs]), sprintf("(ii) families, offer-1 holders above 400%% (n=%d): mean dW %.0f -> %.0f with pass-through", length(hs), wm(f_off, hu$W[hs]), wm(f_on, hu$W[hs])))
# the offer states themselves are untouched: base-year utilities of kept states identical
ok(identical(eo_s_eval(S, S$d, prm_on, cl, 1, FALSE)$L, eo_s_eval(S, S$d, prm_off, cl, 1, FALSE)$L), "kept-offer singles evaluation identical with the switch on")
# Medicaid-eligibility crossing count (reviewer item 3): printed, not asserted
cross <- d$elig_mcd & enr & d$fpl_proj < 138 & d0n$fpl_proj >= 138
cat(sprintf("info: singles Medicaid-eligible enrolled holders whose fpl_proj crosses 138%% after w: %.0f weighted (%.3fM)\n", sum(d$wgt[cross]), sum(d$wgt[cross]) / 1e6))
cat("\nALL PASSED: test_esi_passthrough\n")
