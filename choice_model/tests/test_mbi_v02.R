# =============================================================================
# test_mbi_v02.R   (Step 6 G3: R/26_medicare_buyin.R on calibration L, docs/research/designs/step6_policy_modules_design.md Debate 4)
#   1. merged_65p: refused without mbi_cost_65p (cm_params and mbi_setup); with it the buy-in premium is mbi_cost_65p.
#   2. 2021 log utility: the family draw-cost arithmetic of the buy-in variants (mbi_fm_O, un_wealth at HIU level) reproduces the core
#      model's draw matrices exactly for every base coverage pattern.
#   3. An unavailable buy-in gives the base: mbi_eval(active = FALSE) and priced out (P = 1e9) are IDENTICAL to base_eval on L.
#   4. Priced in (P = P_pop): valid probabilities, positive take-up, coverage conserved, no buy-in below mbi_min_age, D87 scan (gated
#      HIUs keep UN and the gated S1/S2/S12 at zero after the composite).
#   5. Employer offers (offers = "perm", two-way universe): base WTP and priced-out WTP IDENTICAL to eo_wtp(); the composite CV solver
#      agrees with eo_log_cv() where no variant exists; the offer-state mixture with the buy-in off or priced out is IDENTICAL to
#      eval_both_offers(); one priced-in offer pass leaves WTP unchanged (dW = 0 exactly) for holders with no buy-in-eligible member,
#      and a priced-in evaluation on those offer states is valid and conserves coverage; the ledger against the base-offer reference.
#   4b. Hand check from the raw CSV inputs: one single's and one family's buy-in Medicare OOP and net premium. 5 also hand-checks the
#      buy-in-only branch of the family CV solver when an offer holder has such a column.
# Off is identical by construction (nothing in the core calls R/26); check_v02_fixture.R checks the L fingerprint.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_mbi_v02.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
err_of <- function(expr) tryCatch({ force(expr); "" }, error = function(e) conditionMessage(e))
t0 <- proc.time()[["elapsed"]]
el <- function() proc.time()[["elapsed"]] - t0
config <- "choice_model/config/v02_literature.R"
cl26 <- applicable_pct_schedules()$current_law_2026

# ---- 1. merged_65p parameters ----
ok(grepl("mbi_cost_65p", err_of(cm_params_from_config(config, mbi_pool = "merged_65p"))), "merged_65p without mbi_cost_65p is refused by cm_params")
pmg <- cm_params_from_config(config, mbi_on = TRUE, mbi_pool = "merged_65p", mbi_cost_65p = 15924)
ok(identical(pmg$mbi_pool, "merged_65p") && mbi_fixed_premium(list(prm = pmg)) == 15924, "merged_65p with mbi_cost_65p: the buy-in premium is mbi_cost_65p")
ok(is.na(mbi_fixed_premium(list(prm = cm_params_from_config(config, mbi_on = TRUE)))), "standalone pool: no fixed premium")
ok(grepl("mbi_cost_65p", err_of(mbi_fixed_premium(list(prm = within(pmg, mbi_cost_65p <- NA_real_))))), "merged_65p with mbi_cost_65p NA stops at the solver")

# ---- L baseline ----
pc <- cm_params_from_config(config)
bf <- cm_base_file(file = pc$base_file)
bc <- calibrate_baseline(readRDS(bf), pc, cl26, p_file = bf)
ok(identical(pc$utility_form, "2021") && isTRUE(pc$offer_two_way) && isTRUE(pc$un_wealth), sprintf("L calibrated: 2021 form, two-way offers, un_wealth (%.0f s)", el()))
pm <- cm_params_from_config(config, mbi_on = TRUE)
ok(grepl("mbi_cost_65p", err_of(mbi_setup(bc, within(pm, { mbi_pool <- "merged_65p"; mbi_cost_65p <- NA_real_ }), cl26))), "mbi_setup refuses merged_65p without mbi_cost_65p")
B <- mbi_setup(bc, pm, cl26)
MF <- B$MF; kk <- MF$kk
cat(sprintf("setup: eligible %.2fM, P_pop $%.0f, singles AV %.3f, AV 55-64 %.3f, family HIUs with an eligible member %d (%.0f s)\n",
            B$eligible_m, B$P_pop, B$av_singles, mbi_av_5564(bc, pm), length(kk), el()))

# ---- 2. 2021 draw-cost arithmetic ----
pl <- function(x) bc$plans[plan == x]; esi <- pl("ESI")
identical <- function(x, y) base::identical(unname(x), unname(y))   # values and dims; rowsum() row names differ
same <- c()
for (a in c("UN", "PUB", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12")) same[a] <- identical(mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, a), esi, pc, esi, MF$Omc), bc$F$mom[[a]]$O[kk, , drop = FALSE])
for (t in c("B", "S", "G")) {
  same[paste0("m", t)] <- identical(mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, "mS"), pl(t), pc, NULL, MF$Omc), bc$F$mom[[paste0("m", t)]]$O[kk, , drop = FALSE])
  same[paste0("o", t)] <- identical(mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, "oS"), pl(t), pc, NULL, MF$Omc), bc$F$mom[[paste0("o", t)]]$O[kk, , drop = FALSE])
  same[paste0("SM1", t)] <- identical(mbi_fm_O(MF$sub, fm_member_cover(MF$sub$mem, "SM1S"), pl(t), pc, esi, MF$Omc), bc$F$mom[[paste0("SM1", t)]]$O[kk, , drop = FALSE])
}
rm(identical)
ok(all(same), sprintf("variant draw costs without buy-in members are IDENTICAL to the core draw matrices (%d patterns, un_wealth HIU-level uninsured cost)", length(same)))
ok(!is.null(MF$mom$UN$O) && !is.null(B$MS$O), "2021 form: draw matrices kept for the buy-in variants and the singles' Medicare OOP")

# ---- 3. unavailable buy-in = base ----
be <- bc$base_eval
e0 <- mbi_eval(B, 1, 0, active = FALSE)
ok(identical(unname(e0$sP[, cm_alts]), unname(be$sP[, cm_alts])) && all(e0$sP[, "MBI"] == 0) && identical(e0$fP, be$fP) && identical(e0$R, be$R),
   "OFF (active = FALSE): probabilities and R IDENTICAL to base_eval on L")
e9 <- mbi_eval(B, 1, 1e9, active = TRUE)
ok(identical(unname(e9$sP[, cm_alts]), unname(be$sP[, cm_alts])) && identical(e9$fP, be$fP), "priced out (P = 1e9): probabilities IDENTICAL to base_eval on L")

# ---- 4. priced in ----
e1 <- mbi_eval(B, 1, B$P_pop, active = TRUE)
ok(max(abs(rowSums(e1$sP) - 1)) < 1e-10 && max(abs(rowSums(e1$fP) - 1)) < 1e-10 && all(e1$Pi >= 0 & e1$Pi <= 1), "priced in: probabilities sum to 1, composite shares in [0, 1]")
cv1 <- mbi_coverage(B, e1); cv0 <- mbi_coverage(B, e0)
ok(e1$pool[["persons"]] > 0 && cv1$total[["MBI"]] > 0, sprintf("priced in at P_pop $%.0f: take-up %.2fM persons (%.2fM fw-weighted), AC $%.0f", B$P_pop, cv1$total[["MBI"]], e1$pool[["persons"]] / 1e6, e1$ac))
ok(max(abs(rowSums(cv1$by_band) - rowSums(cv0$by_band))) < 1e-8 && all(cv1$by_band[rownames(cv1$by_band) != "55_64", "MBI"] == 0),
   "coverage conserved by age band; no buy-in below mbi_min_age")
ok(abs(cv1$singles[["MBI"]] * 1e6 - sum(bc$S$d$wgt * e1$sP[, "MBI"])) < 1e-6, "singles pool persons equal singles buy-in coverage")
mem <- bc$F$fam$mem
gate <- c(rowsum(as.numeric(bc$F$pubdom_m & mem$pub), mem$h, reorder = TRUE)) > 0
ok(any(gate[kk]), sprintf("D87 scan is not vacuous: %d gated HIUs have a buy-in-eligible member", sum(gate[kk])))
sk <- vapply(c("1", "2", "12"), function(k) all(e1$fP[gate & e1$fA[, paste0("SPO", k)], paste0("S", k)] == 0), logical(1))
ok(all(e1$fP[gate, "UN"] == 0) && all(sk) && !any(e1$fA[gate, "UN"]), "D87 scan: gated HIUs have zero UN and zero gated S1/S2/S12 after the buy-in composite")

# ---- 4b. independent hand check of a buy-in variant: Medicare OOP and net premium from the raw inputs ----
# Reads the share and price CSVs directly and applies the Part A/B/D rules one person and one spending state at a time (no call to
# oop_medicare(), mbi_split() or the setup builders); compares with what mbi_setup() and mbi_eval() built.
ok(isTRUE(pm$mbi_source_prices) && identical(pm$mbi_ptc_peg, "aca_silver") && !isTRUE(pm$mbi_cobra_retiree),
   "hand check assumptions: source price ratios, credit pegged to the ACA silver benchmark, no COBRA/retiree repricing")
sh_csv <- utils::read.csv("choice_model/data/meps_55_64_service_shares.csv"); rt_csv <- utils::read.csv("choice_model/data/provider_price_ratios.csv")
cs <- pm$mbi_cost_share
mkt_of <- function(esi, off) if (isTRUE(esi == 1)) "commercial_esi" else if (isTRUE(off == 1)) "off_marketplace" else "marketplace"
hand_oop <- function(s, g, mkt, design, util = 1) {      # s: commercial-priced spending of spending group g
  r <- rt_csv[rt_csv$market == mkt, ]; x <- sh_csv[sh_csv$g == g, ]; u <- if (design == "ma_integrated") util else 1
  A <- u * s * x$share_A_inp / r$inpatient_hospital
  Bp <- u * s * (x$share_B_fac / r$outpatient_hospital + x$share_B_prof / r$professional)
  D <- u * s * x$share_D_rx / r$rx_assumption
  pA <- min(A, cs[["a_ded"]])
  pB <- if (Bp <= cs[["b_ded"]]) Bp else cs[["b_ded"]] + cs[["b_coins"]] * (Bp - cs[["b_ded"]])
  pD <- min(if (D <= cs[["d_ded"]]) D else cs[["d_ded"]] + cs[["d_coins"]] * (D - cs[["d_ded"]]), cs[["d_cap"]])
  ab <- switch(design, ffs_bare = pA + pB, ffs_medigap = min(Bp, cs[["b_ded"]]), ma_integrated = min(pA + pB, pm$mbi_ma_moop))
  ab + pD + s * x$share_other
}
d <- bc$S$d; Pp <- B$P_pop
ptc_core <- cm_premiums(d, pc, cl26, factor = 1)$ptc                 # core credit, before any buy-in
sv <- apply(bc$S$sg$S, 1, function(z) length(unique(z)))
i1 <- which(d$A_AGE >= 55 & d$A_AGE <= 64 & d$lawful_present & ptc_core > 0 & ptc_core < Pp & sv >= 8)[1]
mk1 <- mkt_of(d$cov_esi_adj[i1], d$cov_offmarket_adj[i1])
O_hand <- vapply(1:16, function(g) hand_oop(bc$S$sg$S[i1, g], g, mk1, pm$mbi_design), numeric(1))
C_hand <- Pp - min(ptc_core[i1], Pp)
C_mod <- mbi_s_premiums(B, d, 1, Pp)$C_mbi[i1]
ok(!is.na(i1) && B$MS$elig[i1] && max(abs(B$MS$O[i1, ] - O_hand)) < 1e-8 && abs(B$MS$e[i1] - sum(bc$S$sg$P[i1, ] * O_hand)) < 1e-8 &&
   abs(C_mod - C_hand) < 1e-8 && abs(e1$ptc_mbi_s[i1] - min(ptc_core[i1], Pp)) < 1e-8,
   sprintf("hand check, single %d (%s prices, %s): Medicare OOP in all 16 states and E[OOP] $%.2f match; net premium $%.2f = P $%.0f - credit $%.2f",
           i1, mk1, pm$mbi_design, sum(bc$S$sg$P[i1, ] * O_hand), C_hand, Pp, min(ptc_core[i1], Pp)))
rt1 <- mbi_member_price_ratios(d[i1], provider_price_ratios())
dd <- c()
for (des in c("ffs_bare", "ma_integrated")) for (u in c(1, 1.1)) {
  if (des == "ffs_bare" && u != 1) next
  pz <- within(pm, { mbi_design <- des; mbi_ma_util <- u })
  mo <- oop_medicare(mbi_split(bc$S$sg$S[i1, , drop = FALSE], mbi_shares()), pz, rt1)$oop
  dd[paste(des, u)] <- max(abs(mo - vapply(1:16, function(g) hand_oop(bc$S$sg$S[i1, g], g, mk1, des, u), numeric(1))))
}
ok(all(dd < 1e-8), sprintf("hand check, same single: oop_medicare() matches by hand under ffs_bare and ma_integrated (mbi_ma_util 1.0 and 1.1); max |diff| %.1e", max(dd)))
# one family variant: an HIU whose members are all eligible and none credit-eligible, column UN (every member on the buy-in)
mem <- bc$F$fam$mem; el_m <- mem$A_AGE >= 55 & mem$A_AGE <= 64 & mem$lawful
hs_all <- which(c(rowsum(as.numeric(!el_m | mem$ptc_elig_m %in% TRUE), mem$h, reorder = TRUE)) == 0 & c(rowsum(rep(1, nrow(mem)), mem$h, reorder = TRUE)) >= 2)
hf <- hs_all[1]; jf <- match(hf, kk); mi <- which(mem$h == hf)
Sm1 <- as.matrix(mem[mi, paste0("hs_spend_", 1:16), with = FALSE]) * pc$spend_scale; Sp1 <- bc$F$fam$Sp[mi, , drop = FALSE]
Of_hand <- vapply(seq_len(ncol(Sp1)), function(r) sum(vapply(seq_along(mi), function(m) {
  g <- match(Sp1[m, r], Sm1[m, ]); hand_oop(Sp1[m, r], g, mkt_of(mem$cov_esi_adj[mi[m]], mem$cov_offmarket_adj[mi[m]]), pm$mbi_design) }, numeric(1))), numeric(1))
Cf_hand <- fm_premiums(bc$F$fam, pc, cl26, factor = 1)$C[hf, "UN"] + Pp * length(mi)
ok(length(hs_all) > 0 && !is.na(jf) && max(abs(B$MF$mom$UN$O[jf, ] - Of_hand)) < 1e-8 && abs(e1$fv$C[jf, "UN"] - Cf_hand) < 1e-8,
   sprintf("hand check, family HIU %d (%d members, column UN): summed Medicare OOP in all %d draws matches; net premium $%.0f = %d x P (no credit)",
           hf, length(mi), ncol(Sp1), Cf_hand, length(mi)))
# Non-tautological MBI ledger checks (offers=none + cross-impl vs core ledger_compute at active=FALSE, fac=1.05)
# Note: cross-impl runs with offers = NULL (dv = NULL); the active-offer dv0 split is verified below by the
# decomposition identity (b) and zero-offer dv0 check.
lg_none <- mbi_ledger(B, mbi_eval(B, 1, B$P_pop, active = TRUE), mbi_eval(B, 1, 0, active = FALSE))
ok(abs(lg_none$esi$offer_change_gain_B) < 1e-12,
   sprintf("ledger (offers=none): offer_change_gain_B = %.1e (exact 0)", lg_none$esi$offer_change_gain_B))
# Cross-implementation check vs core ledger_compute() at buy-in inactive and perturbed fac = 1.05
# Note: mbi_ledger() always uses budget_split = TRUE (OASDI wage-base cap for on/off-budget split),
# so we compare against ledger_compute() with ledger_esi_budget_split = TRUE on the same basis.
# Runs with offers = NULL (dv = NULL); the active-offer dv0 split is verified below by identity (b) and zero-offer dv0 check.
e_core_105 <- eval_both(bc$S, bc$F, pc, cl26, 1.05)
ss_core <- list(S = bc$S, F = bc$F, V0 = bc$V0)
bc_split <- bc; bc_split$prm$ledger_esi_budget_split <- TRUE
lc_105 <- ledger_compute(bc_split, ss_core, e_core_105, tier_factor(1.05), NULL, cl26)
e_mbi_105 <- mbi_eval(B, tier_factor(1.05), 0, active = FALSE)
e_mbi_100 <- mbi_eval(B, tier_factor(1), 0, active = FALSE)
lm_105 <- mbi_ledger(B, e_mbi_105, e_mbi_100)
d_ptc <- abs(lm_105$ptc$change_B - lc_105$ptc$change$total_B)
d_mcd <- abs(lm_105$medicaid_change_B - lc_105$medicaid$change_B)
d_esi <- abs(lm_105$esi$revenue_gain_B - lc_105$esi$revenue_gain_B)
d_bhp <- abs(sum(lm_105$bhp_1332$change) - sum(lc_105$bhp_1332$change))
d_net <- abs(lm_105$net_federal_B - lc_105$net_change_B)
ok(max(d_ptc, d_mcd, d_esi, d_bhp, d_net) < 1e-9,
   sprintf("cross-impl vs ledger_compute() at active=FALSE, fac=1.05: max |diff| %.2e (PTC %.1e, MCD %.1e, ESI %.1e, BHP %.1e, Net %.1e)",
           max(d_ptc, d_mcd, d_esi, d_bhp, d_net), d_ptc, d_mcd, d_esi, d_bhp, d_net))
rm(e9, e0, e1, cv0, cv1, B, MF, d, lg_none, e_core_105, ss_core, lc_105, e_mbi_105, e_mbi_100, lm_105); invisible(gc())

# ---- 5. employer offers ----
Bo <- mbi_setup(bc, pm, cl26, offers = "perm")
O <- Bo$offers; h <- O$h
cat(sprintf("offer setup: %d holders, %d gainers, kappa by size %s (%.0f s)\n", nrow(h), nrow(O$gain$nh), paste(signif(O$kappa, 3), collapse = "/"), el()))
we <- eo_wtp(bc$S, bc$F, bc$V0, pc, cl26, 1)
ok(identical(O$wb, c(we$s[h[src == "s", row]], we$f1[h[src == "f1", row]], we$f2[h[src == "f2", row]])), "base WTP (buy-in off) IDENTICAL to eo_wtp()")
w9 <- mbi_wtp(Bo, O$Xh, 1, 1e9, TRUE)
ok(identical(w9, we), "priced-out WTP (P = 1e9) IDENTICAL to eo_wtp()")
Xh <- O$Xh
f11 <- mbi_cv_f_state(Bo, Xh, Xh$F$fam, character(0), 1, 0, FALSE); f01 <- mbi_cv_f_state(Bo, Xh, Xh$V0$f01, "1", 1, 0, FALSE)
rr <- utils::head(which(Xh$F$fam$hiu$offer1), 400L)
dcv <- max(abs(mbi_log_cv_f(f11, f01, rr, pc$log_cons_floor) - eo_log_cv(f11, f01, rr, pc$log_cons_floor)))
ok(dcv < 1e-4, sprintf("composite CV solver equals eo_log_cv() where no variant exists (%d HIUs, max |diff| $%.2e)", length(rr), dcv))
f11a <- mbi_cv_f_state(Bo, Xh, Xh$F$fam, character(0), 1, Bo$P_pop, TRUE)
rc <- f11a$cmp$rows
ok(length(rc) > 0 && all(mbi_log_value_f(f11a, rc, 0, pc$log_cons_floor) >= mbi_log_value_f(f11, rc, 0, pc$log_cons_floor) - 1e-9),
   sprintf("adding the buy-in never lowers a family's inclusive value (%d HIUs with a variant)", length(rc)))
# hand check, one family with the buy-in composite: the log-sum written out column by column, and the CV by uniroot on it
f01a <- mbi_cv_f_state(Bo, Xh, Xh$V0$f01, "1", 1, Bo$P_pop, TRUE)
hand_L <- function(st, r, x) {
  cm <- st$cmp; j <- match(r, cm$kk); cash <- st$income[r] - x; eq <- st$scale[r]; thr <- pc$log_cons_floor * eq
  u <- function(O, C) cm_bsub(st$beta, r) * mean(log(pmax(cash - O - C, thr) / eq))   # v0.2.5: per-HIU scale
  V <- st$shift[r, ]
  for (a in fm_alts) {
    if (cm$A0[r, a]) V[a] <- V[a] + u(st$costs[[a]][r, ], st$C[r, a])
    if (a %in% MBI_VAR_COLS && cm$avB[j, a]) {
      VB <- cm$sh[j, a] + u(cm$O[[a]][j, ], cm$C[j, a])
      V[a] <- if (cm$A0[r, a]) { m <- max(V[a], VB); m + cm$lam * log(exp((V[a] - m) / cm$lam) + exp((VB - m) / cm$lam)) } else VB
    }
  }
  gnl_logsum(matrix(V, 1, dimnames = list(NULL, names(V))), st$A[r, , drop = FALSE], st$alpha, st$mu, 1)
}
cand <- rc[Xh$F$fam$hiu$offer1[rc] & rowSums(f11a$cmp$avB[match(rc, f11a$cmp$kk), , drop = FALSE] & f11a$cmp$A0[rc, MBI_VAR_COLS, drop = FALSE]) > 0]
r1 <- cand[1]
dL <- abs(hand_L(f11a, r1, 0) - mbi_log_value_f(f11a, r1, 0, pc$log_cons_floor))
Y1 <- f11a$income[r1]
x_hand <- stats::uniroot(function(x) hand_L(f11a, r1, x) - hand_L(f01a, r1, 0), c(-Y1, 0.999 * Y1), tol = 1e-10)$root
x_cv <- mbi_log_cv_f(f11a, f01a, r1, pc$log_cons_floor)
ok(length(cand) > 0 && dL < 1e-9 && abs(x_cv - x_hand) < 1e-4,
   sprintf("hand-checked family %d (composite in %d columns): log-sum |diff| %.1e, CV $%.2f vs hand $%.2f", r1,
           sum(f11a$cmp$avB[match(r1, f11a$cmp$kk), ] & f11a$cmp$A0[r1, MBI_VAR_COLS]), dL, x_cv, x_hand))
# the buy-in-only branch: a column whose base alternative is unavailable and only its buy-in variant is (V = VB, no composite)
onlyB <- function(st) { cm <- st$cmp; r <- cm$rows; r[rowSums(cm$avB[match(r, cm$kk), , drop = FALSE] & !cm$A0[r, MBI_VAR_COLS, drop = FALSE]) > 0] }
cand2 <- intersect(which(Xh$F$fam$hiu$offer1), union(onlyB(f11a), onlyB(f01a)))
if (length(cand2)) {
  r2 <- cand2[1]; Y2 <- f11a$income[r2]
  dL2 <- max(abs(c(hand_L(f11a, r2, 0) - mbi_log_value_f(f11a, r2, 0, pc$log_cons_floor), hand_L(f01a, r2, 0) - mbi_log_value_f(f01a, r2, 0, pc$log_cons_floor),
                   hand_L(f11a, r2, 0.2 * Y2) - mbi_log_value_f(f11a, r2, 0.2 * Y2, pc$log_cons_floor))))
  x2_hand <- stats::uniroot(function(x) hand_L(f11a, r2, x) - hand_L(f01a, r2, 0), c(-Y2, 0.999 * Y2), tol = 1e-10)$root
  x2_cv <- mbi_log_cv_f(f11a, f01a, r2, pc$log_cons_floor)
  nb <- function(st) { j <- match(r2, st$cmp$kk); sum(st$cmp$avB[j, ] & !st$cmp$A0[r2, MBI_VAR_COLS]) }
  ok(dL2 < 1e-9 && abs(x2_cv - x2_hand) < 1e-4,
     sprintf("hand-checked family %d, buy-in-only columns (%d with offer, %d without): log-sum |diff| %.1e, CV $%.2f vs hand $%.2f (%d candidate HIUs)",
             r2, nb(f11a), nb(f01a), dL2, x2_cv, x2_hand, length(cand2)))
} else cat("NOTE: no offer-1 holder has a buy-in-only column at P_pop; the buy-in-only branch is not covered here\n")
rm(f11, f01, f11a, f01a); invisible(gc())
# a nontrivial offer-state mixture on the evaluation (universe) state
X <- O$X; dv <- O$dv0
hs <- which(X$S$d$elig_esi); dv$ds[hs] <- 0.3
dv$d1[X$F$fam$hiu$offer1] <- 0.25; dv$d2[X$F$fam$hiu$offer2] <- 0.5
xb <- eval_both_offers(X$S, X$F, pc, cl26, 1, X$V0, dv)
m0 <- mbi_eval(Bo, 1, 0, active = FALSE, dv = dv); m9 <- mbi_eval(Bo, 1, 1e9, active = TRUE, dv = dv)
ok(identical(unname(m0$sP[, cm_alts]), unname(xb$sP)) && identical(m0$fP, xb$fP) && identical(m0$R, xb$R), "offer mixture, buy-in off: IDENTICAL to eval_both_offers()")
ok(identical(unname(m9$sP[, cm_alts]), unname(xb$sP)) && identical(m9$fP, xb$fP) && identical(m9$R, xb$R), "offer mixture, priced out: IDENTICAL to eval_both_offers()")
rm(xb, m9); invisible(gc())
od <- mbi_offer_dv(Bo, 1, Bo$P_pop)
hd <- od$holders
aff <- ifelse(hd$src == "s", Xh$MS$elig[hd$row], hd$row %in% Xh$MF$kk)
ok(all(hd$dW[!aff] == 0) && any(hd$dW[aff] != 0), sprintf("priced-in WTP: unchanged (dW = 0 exactly) for %d holders with no eligible member; changed for some of %d affected", sum(!aff), sum(aff)))
ok(all(is.finite(hd$d) & hd$d >= 0 & hd$d <= 1) && all(is.finite(od$gainers$g) & od$gainers$g >= 0 & od$gainers$g <= 1), "drop and gain probabilities in [0, 1]")
cat(sprintf("MEASURED one offer pass at P_pop, phi 1: offers lost %.3fM, gained %.3fM, mean dW (affected holders) $%.0f\n",
            od$summary$offers_lost_m, od$summary$gained_m, stats::weighted.mean(hd$dW[aff], hd$wtp_w[aff])))
# The ledger reference is mbi_reference()'s state at factor 1: buy-in off at the base offer state O$dv0, not at the scenario drops od$dv,
# so the ESI and coverage changes include the offer drops the buy-in causes.
eo1 <- mbi_eval(Bo, 1, Bo$P_pop, active = TRUE, dv = od$dv); ref0 <- mbi_eval(Bo, 1, 0, active = FALSE, dv = O$dv0)
ok(max(abs(rowSums(eo1$sP) - 1)) < 1e-10 && max(abs(rowSums(eo1$fP) - 1)) < 1e-10 && eo1$pool[["persons"]] > 0, "priced in with offer drops: valid probabilities, positive take-up")
c1 <- mbi_coverage(Bo, eo1); c0 <- mbi_coverage(Bo, ref0)
ok(abs(sum(c1$total) - sum(c0$total)) < 1e-8, "priced in with offer drops: coverage conserved")
# Non-tautological MBI ledger checks (offers=perm decomposition + covered AV + zero-offer dv0 check)
lg <- mbi_ledger(Bo, eo1, ref0)
bhp_chg <- if (!is.null(lg$bhp_1332)) sum(lg$bhp_1332$change) else 0
esi_decomp <- lg$esi$voluntary_employer_gain_B + lg$esi$voluntary_employee_gain_B + lg$esi$offer_change_gain_B
ok(is.finite(lg$ptc$change_B) && is.finite(lg$mbi$net_federal_B) && is.finite(lg$esi$revenue_gain_B) &&
   is.finite(lg$esi$offer_change_gain_B) && is.finite(lg$net_federal_B) && is.finite(lg$on_budget_net_B) &&
   abs(lg$esi$revenue_gain_B - esi_decomp) < 1e-10 &&
   abs((lg$net_federal_B - lg$on_budget_net_B) - (-lg$esi$off_budget_gain_B)) < 1e-10,
   sprintf("ledger (offers=perm): ESI gain %+.2fB = vol_er(%+.2f) + vol_ee(%+.2f) + offers(%+.2f); BHP/1332 %+.2fB; net %+.2fB",
   lg$esi$revenue_gain_B, lg$esi$voluntary_employer_gain_B, lg$esi$voluntary_employee_gain_B, lg$esi$offer_change_gain_B, bhp_chg, lg$net_federal_B))

# Covered-benefit AV check against v0.2.4 consensus table (mbi_ma_util = 1.0)
av_cov <- vapply(c("ffs_bare", "ffs_medigap", "ma_integrated"), function(dz) {
  mbi_av_5564(bc, cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE, mbi_design = dz, mbi_ma_util = 1.0, mbi_av_basis = "covered"))
}, numeric(1))
av_exp <- c(ffs_bare = 0.791, ffs_medigap = 0.918, ma_integrated = 0.824)
ok(max(abs(av_cov - av_exp)) < 6e-4,
   sprintf("covered AV 55-64 matches v0.2.4 consensus: bare=%.3f (0.791), medigap=%.3f (0.918), ma=%.3f (0.824)",
           av_cov[["ffs_bare"]], av_cov[["ffs_medigap"]], av_cov[["ma_integrated"]]))

# Zero-offer check on active-offer object Bo: offers held fixed at dv0 gives offer_change_gain_B == 0 identically
eo_fix <- mbi_eval(Bo, 1, Bo$P_pop, active = TRUE, dv = O$dv0)
lg_fix <- mbi_ledger(Bo, eo_fix, ref0)
ok(abs(lg_fix$esi$offer_change_gain_B) < 1e-12,
   sprintf("ledger at fixed offers (dv0): offer_change_gain_B = %.1e (exact 0)", lg_fix$esi$offer_change_gain_B))
cat(sprintf("ALL PASS test_mbi_v02 (%.0f s)\n", el()))
