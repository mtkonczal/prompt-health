# =============================================================================
# test_medikids_v02.R   (Step 6 G5: the mBk offer evaluator on calibration L; R/21_kids_family_alt.R registration, R/16_scenario.R
#                        two-way support and the new_mcd_rule bracket under regularized shifters; prereg
#                        docs/research/preregistrations/medikids_v02_score_decisions.md)
# Part 1 (no data): the registry holds mbk and po; mbk claims the gain universe; a state without F$k matches no entry.
# Part 2 (L config, real person file, base calibration, no refit; fixed premium factors and synthetic offer drops, so no premium solve):
#   1. L resolves ledger_dual_cost_share = 0.25, two-way offers, 2021 log utility.
#   2. mBk OFF: a state without F$k gives eo_f_eval / eval_both_offers results identical with and without the mbk entry registered.
#      Undropped, not cv: the registered evaluator is identical to the stage-A inline path of eo_f_eval().
#   3. offers on (four offer states): probabilities valid; HIUs without a newly eligible child are unchanged EXACTLY against mBk OFF;
#      the masked k variant (every k variant unavailable) reproduces mBk OFF (1e-12); with no drops the mixture equals eval_both()
#      with mBk (stage A, 1e-10); in a dropped state the k variant loses the same offer and has the same income as the M variant.
#   4. D87 gate scan: in every offer state, the mixture and the CV state, gated HIUs have no UN and no gated S1/S2/S12.
#   5. log CV: at zero charge the CV value function equals the utility-path log-sum (1e-9 relative), with and without mBk; offer values
#      with the k variant masked equal mBk OFF (1e-6 dollars).
#   6. HAND CHECK (independent of the evaluator code): one k-eligible HIU with offer 1. Its k variant is rebuilt from the BASE calibration's
#      family row (the child at its base flags), its M variant from the scenario row, through the core utility functions; the composite
#      log-sum by the formula; the offer-1 CV by uniroot on that hand value function. Compared with p5_k_f_eval (log-sum) and eo_wtp (CV).
#   7. consumers of the mixture: coverage groups conserve persons; silver components, credit outlay, own-marketplace credit, ledger and
#      the mBk summary run on the offer mixture.
#   8. two-way: score_policy is stopped at eo_scenario() (mock) after it builds the universe. F$k is rebuilt on the universe (gainers'
#      offers in both variants); gain$base is the BASE-world universe (no composite, base eligibility, same gainers).
#   9. new_mcd_rule on L (split MCD_elig / MCD_rep shifters): neutral and donor_cell change the family shifter by the hand-computed amount;
#      the rule's correction is kept for the universe; anchored_decay is refused.
# Part 3 (GATE_SCOPE=full only; long): score_policy K18 with offers (perm, two-way) on L; checks completion and conservation, prints no score.
# No score, take-up or cost number is printed by Parts 1 and 2 (exploratory disclosure rule, medikids prereg addendum).
#   bash <rslot wrapper> Rscript choice_model/tests/test_medikids_v02.R      (OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1)
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
t0 <- proc.time()[["elapsed"]]; tt <- function(m) cat(sprintf("[%4.0fs] %s\n", proc.time()[["elapsed"]] - t0, m))

# ---- Part 1: registry ------------------------------------------------------------------------------------------------------------------
ok(identical(sort(ls(eo_composite_registry)), c("mbk", "po")), "after a full source the registry holds mbk and po")
ok(isTRUE(eo_composite_get("mbk")$gain_universe), "mbk claims the gain universe")
ok(is.null(eo_composite_for("f", F = list())) && is.null(eo_composite_for("mix", S = list(), F = list())) && identical(eo_composite_for("f", F = list(k = list()))$name, "mbk"),
   "a family state without F$k matches no entry; with F$k it matches mbk")
ok(length(intersect(FM_ALTS_K, c("UN", "S1", "S2", "S12"))) == 0L, "the composite columns exclude the columns the D87 gate removes (UN, S1, S2, S12)")
mbk_entry <- as.list(eo_composite_get("mbk"))[c("s_on", "f_on", "mix_on", "s_eval", "f_eval", "mix", "gain_universe")]
with_no_mbk <- function(code) { eo_unregister_composite("mbk"); on.exit(do.call(eo_register_composite, c(list(name = "mbk"), mbk_entry))); force(code) }

# ---- Part 2: L, fixed factors -----------------------------------------------------------------------------------------------------------
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
ok(identical(prm$ledger_dual_cost_share, 0.25) && isTRUE(prm$offer_two_way) && identical(prm$utility_form, "2021") && isTRUE(prm$regularize_shifters),
   "L resolves ledger_dual_cost_share = 0.25 (prereg item 4 central), two-way offers, 2021 log utility, regularized shifters")
bf <- cm_base_file(file = prm$base_file); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf); prm <- bc$prm; tt("base calibrated")
mod <- p5_medikids(credit = "enrolled_only")
ss <- build_scenario_state(bc, mod, mk_family_alt = TRUE); tt("mBk state built")
S <- ss$S; FK <- ss$F; V0 <- ss$V0; fac <- bc$factors_base; kk <- FK$k$kk
FO <- FK; FO$k <- NULL                       # mBk OFF: the same scenario state without the composite
FM <- FK; FM$k$mask_K <- TRUE                # every k variant unavailable
ok(length(kk) > 0 && !is.null(FK$k$shift) && all(is.finite(FK$k$shift[, FM_ALTS_K])), sprintf("the k variant builds on L (split MCD shifter counts); %d k-eligible HIUs", length(kk)))
H <- nrow(FK$fam$hiu); nk <- setdiff(seq_len(H), kk)

# 2. mBk OFF identity
ok(identical(eo_f_eval(FO, V0$f01, prm, cl, fac, "1"), with_no_mbk(eo_f_eval(FO, V0$f01, prm, cl, fac, "1"))), "mBk OFF: eo_f_eval (offer 1 dropped) identical with and without the mbk entry")
set.seed(20261212L)
dv <- list(ds = ifelse(S$d$elig_esi, 0.2, 0), d1 = ifelse(FK$fam$hiu$offer1, 0.15, 0), d2 = ifelse(FK$fam$hiu$offer2, 0.1, 0))
eO <- eval_both_offers(S, FO, prm, cl, fac, V0, dv)
ok(identical(eO, with_no_mbk(eval_both_offers(S, FO, prm, cl, fac, V0, dv))), "mBk OFF: eval_both_offers identical with and without the mbk entry")
e_reg <- eo_f_eval(FK, FK$fam, prm, cl, fac, character(0)); e_inl <- with_no_mbk(eo_f_eval(FK, FK$fam, prm, cl, fac, character(0)))
ok(identical(e_reg, e_inl), "undropped, not cv: the registered mBk evaluator is identical to the stage-A inline path")
rm(e_reg, e_inl); tt("identities")

# 3. offer mixture
eK <- eval_both_offers(S, FK, prm, cl, fac, V0, dv); eM <- eval_both_offers(S, FM, prm, cl, fac, V0, dv)
ok(isTRUE(eK$fk$offer_mix) && max(abs(rowSums(eK$fP) - 1)) < 1e-10 && all(eK$fk$Pi >= 0 & eK$fk$Pi <= 1) && all(eK$fk$Pk <= eK$fP[kk, ] + 1e-15),
   "offers on: the mixture's probabilities sum to 1, 0 <= Pi <= 1, k mass within each column")
ok(identical(eK$fP[nk, ], eO$fP[nk, ]) && identical(eK$sP, eO$sP), sprintf("HIUs without a newly eligible child (%d) and singles: probabilities EXACTLY as mBk OFF", length(nk)))
ok(any(eK$fk$Pk > 0) && max(abs(eK$fP[kk, ] - eO$fP[kk, ])) > 1e-6, "k-eligible HIUs: the k variant carries mass and moves probabilities (non-vacuous)")
ok(max(abs(eM$fP - eO$fP)) < 1e-12 && abs(eM$R / eO$R - 1) < 1e-12 && all(eM$fk$Pk == 0) && max(abs(eM$f_enr$predicted - eO$f_enr$predicted)) < 1e-9,
   "masked k variant: the mixture equals mBk OFF (probabilities, R, enrollment; 1e-12)")
z <- list(ds = 0 * dv$ds, d1 = 0 * dv$d1, d2 = 0 * dv$d2)
eZ <- eval_both_offers(S, FK, prm, cl, fac, V0, z); eB <- eval_both(S, FK, prm, cl, fac)
ok(max(abs(eZ$fP - eB$fP)) < 1e-10 && abs(eZ$R / eB$R - 1) < 1e-10 && max(abs(eZ$fk$Pk - eB$fk$Pk)) < 1e-10 && abs(eZ$prem1 / eB$prem1 - 1) < 1e-10,
   "no drops: the offer mixture equals eval_both() with mBk (stage A; 1e-10)")
rm(eZ, eB)
Kd <- eo_family_variant(FK$k$fam, prm, TRUE, FALSE)
ok(!any(Kd$hiu$offer1) && max(abs(Kd$hiu$income - V0$f01$hiu$income[kk])) < 1e-6 && identical(Kd$hiu$offer2, V0$f01$hiu$offer2[kk]),
   "offer 1 dropped: the k variant loses offer 1 and has the M variant's income (wage pass-through) and offer 2")
# 3b. one-HIU check of the mixing in p5_k_eval_mix (G5 review): for one k-eligible HIU with drop weight in the dropped states, rebuild the mixture from
#     the four per-state evaluations: Pk = sum_s w_s * fP_s * Pi_s, fP = sum_s w_s * fP_s, and its claims = M part sum_s w_s * fP_s (1 - Pi_s) Cl_s plus
#     K part sum_s w_s * fP_s Pi_s ClK_s, checked through the change in total claims when only this HIU's offers can drop.
hu0 <- FK$fam$hiu; c2 <- kk[hu0$offer1[kk] & hu0$offer2[kk]]; h1 <- if (length(c2)) c2[1] else kk[hu0$offer1[kk]][1]; q1 <- match(h1, kk)
mix_w <- function(d1, d2) c(kept = (1 - d1) * (1 - d2), drop1 = d1 * (1 - d2), drop2 = (1 - d1) * d2, drop12 = d1 * d2)
sts <- list(kept = list(f = FK$fam, k = character(0)), drop1 = list(f = V0$f01, k = "1"), drop2 = list(f = V0$f10, k = "2"), drop12 = list(f = V0$f00, k = c("1", "2")))
ev1 <- lapply(sts, function(st) p5_k_f_eval(FK, st$f, prm, cl, fac, st$k, need_P = TRUE, need_L = FALSE))
w1 <- mix_w(dv$d1[h1], dv$d2[h1])
Pk_hand <- Reduce(`+`, lapply(names(sts), function(s) w1[[s]] * ev1[[s]]$P[h1, ] * ev1[[s]]$fk$Pi[h1, ]))
fP_hand <- Reduce(`+`, lapply(names(sts), function(s) w1[[s]] * ev1[[s]]$P[h1, ]))
cl_h <- function(w) sum(vapply(names(sts), function(s) { e <- ev1[[s]]; p <- e$P[h1, ]; pi <- e$fk$Pi[h1, ]
  w[[s]] * (sum(p * (1 - pi) * e$Cl[h1, ]) + sum(p * pi * e$fk$Cl[q1, ])) }, 0))
dvh <- list(ds = 0 * dv$ds, d1 = 0 * dv$d1, d2 = 0 * dv$d2); dvh$d1[h1] <- dv$d1[h1]; dvh$d2[h1] <- dv$d2[h1]
eH <- p5_k_eval_mix(S, FK, prm, cl, fac, V0, dvh); eH0 <- p5_k_eval_mix(S, FK, prm, cl, fac, V0, z)
fw1 <- hu0$W[h1] / hu0$n_mod[h1]
dcl_code <- (eH$claims - eH0$claims) / fw1; dcl_hand <- cl_h(w1) - cl_h(mix_w(0, 0))
ok(sum(w1[-1]) > 0 && max(abs(eK$fk$Pk[q1, ] - Pk_hand)) < 1e-12 && max(abs(eK$fP[h1, ] - fP_hand)) < 1e-12 && max(abs(eH$fk$Pk[q1, ] - Pk_hand)) < 1e-12 &&
     abs(dcl_code - dcl_hand) < 1e-3 + 1e-6 * abs(dcl_hand) && abs(dcl_hand) > 1e-2,
   sprintf("one-HIU mixture check (HIU %d, offers %s, dropped-state weight %.3f): Pk = sum w_s fP_s Pi_s and fP = sum w_s fP_s (1e-12); claims = M part + K part (diff %.1e dollars)",
           h1, if (hu0$offer2[h1]) "1 and 2" else "1 only", sum(w1[-1]), abs(dcl_code - dcl_hand)))
rm(ev1, eH, eH0); tt("mixture")

# 4. D87 gate scan
mem <- FK$fam$mem; gate <- c(rowsum(as.numeric(FK$pubdom_m & mem$pub), mem$h, reorder = TRUE)) > 0
ok(any(gate[kk]), sprintf("D87 scan is not vacuous: %d gated HIUs are k-eligible", sum(gate[kk])))
gscan <- function(P, A) all(P[gate, "UN"] == 0) && !any(A[gate, "UN"]) && all(vapply(c("1", "2", "12"), function(k) all(P[gate & A[, paste0("SPO", k)], paste0("S", k)] == 0) && !any(A[gate & A[, paste0("SPO", k)], paste0("S", k)]), logical(1)))
sc_ok <- TRUE
for (st in list(list(f = FK$fam, k = character(0)), list(f = V0$f01, k = "1"), list(f = V0$f10, k = "2"), list(f = V0$f00, k = c("1", "2")))) {
  e <- p5_k_f_eval(FK, st$f, prm, cl, fac, st$k, need_L = FALSE); sc_ok <- sc_ok && gscan(e$P, e$fk$A)
  cvst <- p5_k_f_eval(FK, st$f, prm, cl, fac, st$k, need_P = FALSE, cv = TRUE); sc_ok <- sc_ok && !any(cvst$A[gate, "UN"])
}
ok(sc_ok && all(eK$fP[gate, "UN"] == 0), "D87 scan: in all four offer states, the CV state and the mixture, gated HIUs have no UN and no gated S1/S2/S12")
rm(e, cvst); tt("gate scan")

# 5. log CV value function at zero charge equals the utility-path log-sum
set.seed(7L); rk <- sort(sample(kk, 300)); rn <- sort(sample(nk, 300)); rows <- c(rk, rn)
for (st in list(list(f = FK$fam, k = character(0), lab = "kept"), list(f = V0$f01, k = "1", lab = "offer 1 dropped"))) {
  for (FF in list(FK, FO)) {
    Lu <- eo_f_eval(FF, st$f, prm, cl, fac, st$k, need_P = FALSE, need_L = TRUE)$L[rows]
    Lc <- eo_log_value(eo_f_eval(FF, st$f, prm, cl, fac, st$k, need_P = FALSE, cv = TRUE), rows, 0, prm$log_cons_floor, derivative = FALSE)$L
    ok(max(abs(Lc / Lu - 1)) < 1e-9, sprintf("CV value at zero charge = utility log-sum (%s, %s; max rel diff %.1e)", st$lab, if (is.null(FF$k)) "mBk off" else "mBk on", max(abs(Lc / Lu - 1))))
  }
}
hk <- kk[FK$fam$hiu$offer1[kk]]; tg <- data.table(src = "f1", row = sort(sample(hk, min(60L, length(hk)))))
wK <- eo_wtp(S, FK, V0, prm, cl, fac, targets = tg)$f1[tg$row]; wM <- eo_wtp(S, FM, V0, prm, cl, fac, targets = tg)$f1[tg$row]; wO <- eo_wtp(S, FO, V0, prm, cl, fac, targets = tg)$f1[tg$row]
ok(all(is.finite(wK)) && max(abs(wM - wO)) < 1e-6 && any(abs(wK - wO) > 1e-3), sprintf("offer values (log CV, n %d k-eligible offer-1 holders): masked = mBk OFF (1e-6 dollars); mBk ON differs (non-vacuous)", nrow(tg)))
tt("log CV")

# 6. HAND CHECK: one k-eligible HIU, offer 1 only, not gated, whose k variant equals its BASE family row (no flag but the children's changed)
hb <- bc$F$fam$hiu; hK <- FK$k$fam$hiu; cmp_cols <- setdiff(intersect(names(hb), names(hK)), "h")
cand0 <- which(FK$fam$hiu$offer1[kk] & !FK$fam$hiu$offer2[kk] & !gate[kk] & FK$fam$hiu$n_mod[kk] >= 2)
same_base <- function(q) isTRUE(all.equal(as.list(hK[q, cmp_cols, with = FALSE]), as.list(hb[kk[q], cmp_cols, with = FALSE]), check.attributes = FALSE))
cand <- Filter(same_base, head(cand0, 200L))
ok(length(cand) > 0, sprintf("hand check: %d of the first %d candidate HIUs (offer 1 only, not gated) have a k variant equal to their base row", length(cand), min(200L, length(cand0))))
q <- cand[[1]]; h <- kk[q]
mom_row <- function(mom, i) lapply(mom, function(m) { i <- c(i, i); x <- m; x$e <- m$e[i]; x$v <- m$v[i]; if (!is.null(m$O)) x$O <- m$O[i, , drop = FALSE]; x })
# one HIU row, one offer state: availability (budget test, forced observed alternative, dropped offer, off-exchange dominance) and utility,
# with the charge c taken from income (availability held at c = 0, as the CV does)
# (the row is evaluated twice, as a two-row table, because some matrix code drops dimensions on one row; row 1 is kept)
hand_uv <- function(hrow, mom, shift_row, dropped, force_cols, c = 0, A = NULL) {
  f1 <- list(hiu = data.table::rbindlist(list(hrow, hrow))); fp <- fm_premiums(f1, prm, cl, factor = fac)
  if (is.null(A)) {
    A <- fm_availability(f1, prm, fp); A[, force_cols] <- TRUE
    for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
    if (isTRUE(prm$off_dominance) && fp$ptc[1] > 0 && hrow$n_on == hrow$n_off) A[, c("oB", "oS", "oG")] <- FALSE
  }
  f1$hiu[, income := income - c]
  V <- fm_base_utility(f1, prm, fp, mom, A) + rbind(shift_row, shift_row)
  list(V = V[1, , drop = FALSE], A = A[1, , drop = FALSE], A2 = A)
}
obs <- fm_alts[FK$oa$idx[h]]; fM <- if (is.null(FK$force) || FK$force[h]) obs else character(0); fK <- if (obs %in% FM_ALTS_K) obs else character(0)
lam <- FK$k$lambda
hand_L <- function(stt, c = 0, AM = NULL, AK = NULL) {     # stt: "kept" or "drop1"
  dr <- if (stt == "drop1") "1" else character(0)
  rowM <- if (stt == "drop1") V0$f01$hiu[h] else FK$fam$hiu[h]; rowK <- if (stt == "drop1") bc$V0$f01$hiu[h] else bc$F$fam$hiu[h]
  M <- hand_uv(rowM, mom_row(FK$mom, h), FK$cal$shift[h, , drop = FALSE], dr, fM, c, AM)
  K <- hand_uv(rowK, mom_row(bc$F$mom, h), bc$F$cal$shift[h, , drop = FALSE], dr, fK, c, AK)
  V <- M$V; A <- M$A
  for (a in FM_ALTS_K) {
    if (A[1, a] && K$A[1, a]) V[1, a] <- lam * log(exp(M$V[1, a] / lam - max(M$V[1, a], K$V[1, a]) / lam) + exp(K$V[1, a] / lam - max(M$V[1, a], K$V[1, a]) / lam)) + max(M$V[1, a], K$V[1, a])
    else if (K$A[1, a]) V[1, a] <- K$V[1, a]
    A[1, a] <- A[1, a] || K$A[1, a]
  }
  list(L = gnl_logsum(V, A, FK$alpha, prm$mu_family, 1), AM = M$A2, AK = K$A2, VK = K$V)
}
hk0 <- hand_L("kept"); hd0 <- hand_L("drop1")
Vk_code <- p5_k_f_eval(FK, FK$fam, prm, cl, fac, character(0), need_P = FALSE, need_L = FALSE)$fk$Vk
ok(max(abs(Vk_code[q, FM_ALTS_K] - hk0$VK[1, FM_ALTS_K])) < 1e-9 * max(abs(hk0$VK[1, FM_ALTS_K])), "hand check: the k variant's utilities equal the BASE calibration row's (child at base flags)")
Lk <- p5_k_f_eval(FK, FK$fam, prm, cl, fac, character(0), need_P = FALSE)$L[h]; Ld <- p5_k_f_eval(FK, V0$f01, prm, cl, fac, "1", need_P = FALSE)$L[h]
ok(abs(Lk / hk0$L - 1) < 1e-10 && abs(Ld / hd0$L - 1) < 1e-10, sprintf("hand check: composite log-sum by formula = p5_k_f_eval, offer kept and offer 1 dropped (rel diff %.1e, %.1e)", abs(Lk / hk0$L - 1), abs(Ld / hd0$L - 1)))
target <- hd0$L; Y <- FK$fam$hiu$income[h]
cv_hand <- stats::uniroot(function(c) hand_L("kept", c, hk0$AM, hk0$AK)$L - target, c(-0.5 * Y, 0.99 * Y), tol = 1e-9)$root
cv_code <- eo_wtp(S, FK, V0, prm, cl, fac, targets = data.table(src = "f1", row = h))$f1[h]
ok(abs(cv_hand - cv_code) < 1e-3, sprintf("hand check: offer-1 CV by uniroot on the hand value function = eo_wtp (diff %.1e dollars)", abs(cv_hand - cv_code)))
tt("hand check")

# 7. consumers of the mixture
cvK <- p2_coverage(S, FK, eK, ss$chg_s, ss$chg_h); cvO <- p2_coverage(S, FO, eO, ss$chg_s, ss$chg_h)
tot <- function(cv) cv[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL", sum(millions)]
ok(abs(tot(cvK) - tot(cvO)) < 1e-6, "coverage: persons conserved between mBk ON and OFF under offers")
sc <- silver_components(S, FK, eK); pf <- proj_ptc_full(S, FK, prm, V0, cl, fac, dv); own <- p2_ptc_own_mkt(S, FK, eK, fac)
ssx <- ss; eKx <- eK; eKx$factors <- fac; eKx$phi <- 1
led <- ledger_compute(bc, ssx, eKx, fac, dv, cl, pf); su <- p5_mbk_summary(ss, eK, prm)
ok(is.finite(sc$Rstd) && is.finite(sc$L) && is.finite(pf$B) && is.finite(own) && own <= pf$B + 1e-9 && is.list(led) && isTRUE(su$on) && all(is.finite(su$mean_k_share_by_alt)),
   "silver components, credit outlay, own-marketplace credit, ledger and mBk summary run on the offer mixture (finite)")
ok(abs(led$ptc$scen$total_B - pf$B) < 1e-9, "ledger PTC split total equals proj_ptc_full on the offer mixture")
rm(cvK, cvO, sc, pf, own, led, su, ssx, eKx, eM, eO); invisible(gc()); tt("consumers")

# 8. two-way: universe built by score_policy, captured at eo_scenario() (mock; no premium solve)
cap <- NULL; real_eo_scenario <- eo_scenario
eo_scenario <- function(S, F, prm, sched_base, sched_scen, R0, kappa, V0 = NULL, h = NULL, passes = 2, verbose = FALSE, base = NULL, phi_base = 1, b0 = NULL, base_state = NULL, gain = NULL, P_prev = NULL, P0_override = NULL, ...) {
  cap <<- list(S = S, F = F, gain = gain); stop("captured", call. = FALSE)
}
msg <- tryCatch({ score_policy(bc, list(sched_scen = cl, elig_modifier = mod, mk_family_alt = TRUE, offers = list(mode = "perm"))); "" }, error = function(e) conditionMessage(e))
eo_scenario <- real_eo_scenario
ok(identical(msg, "captured") && !is.null(cap$gain), "score_policy accepts mBk with offers under offer_two_way and builds the universe")
g <- cap$gain; Ku <- g$F$k; hu <- g$F$fam$hiu
gk <- unique(g$nh[src %in% c("f1", "f2"), row]); gk <- intersect(gk, kk)
ok(!is.null(Ku) && identical(Ku$kk, kk) && identical(Ku$fam$hiu$offer1, hu$offer1[kk]) && identical(Ku$fam$hiu$offer2, hu$offer2[kk]) && length(gk) > 0 &&
     any(Ku$fam$hiu$offer1 != FK$k$fam$hiu$offer1 | Ku$fam$hiu$offer2 != FK$k$fam$hiu$offer2),
   sprintf("universe: F$k rebuilt with the gainers' offers (%d k-eligible gainer HIUs); both variants have the same offer flags", length(gk)))
gb <- g$base
ok(!is.null(gb) && is.null(gb$F$k) && identical(gb$F$fam$mem$pub, bc$F$fam$mem$pub) && identical(gb$nh$pid, g$nh$pid),
   "gain$base is the BASE-world universe: no composite, base eligibility, the same gainers")
tg2 <- g$nh[src == "f1" & row %in% kk][seq_len(min(40L, sum(g$nh$src == "f1" & g$nh$row %in% kk)))]
w_scenU <- eo_wtp(g$S, g$F, g$V0, prm, cl, fac, targets = tg2)$f1[tg2$row]
w_base <- eo_wtp(gb$S, gb$F, gb$V0, prm, cl, fac, targets = tg2)$f1[tg2$row]
ok(nrow(tg2) > 0 && all(is.finite(w_scenU)) && all(is.finite(w_base)) && any(abs(w_scenU - w_base) > 1e-3),
   sprintf("gainers in k-eligible HIUs (n %d): base offer value from the base world differs from the scenario universe's at the base schedule (the program is excluded)", nrow(tg2)))
rm(cap, g, gb, Ku, hu); invisible(gc()); tt("two-way universe")

# 9. new_mcd_rule on L
ok(inherits(try(build_scenario_state(bc, mod, new_mcd_rule = "anchored_decay"), silent = TRUE), "try-error"), "anchored_decay is refused under split MCD shifters")
F0 <- bc$F; m0 <- F0$fam$mem; m1 <- FK$fam$mem
newk <- !m0$pub & m1$pub & (m1$medicaid_chip_elig_rules %in% TRUE)
n_new <- c(rowsum(as.numeric(newk), m1$h, reorder = TRUE))
seg0 <- F0$cal$segment; segterm <- if (!is.null(seg0) && "MCD_elig" %in% names(seg0$d)) seg0$d[["MCD_elig"]] * as.numeric(seg0$exposed) else 0 * n_new
own_d <- cm_cell_value(F0$cal$delta$MCD_elig, F0$cal$cells$MCD_elig)
hh <- which(n_new > 0)
ssN <- build_scenario_state(bc, mod, new_mcd_rule = "neutral"); tt("neutral state")
dN <- ssN$F$cal$shift[hh, "PUB"] - FK$cal$shift[hh, "PUB"]; hand_N <- -n_new[hh] * (own_d[hh] + segterm[hh])
ok(max(abs(dN - hand_N)) < 1e-8 && any(abs(hand_N) > 0) && max(abs(ssN$F$cal$rule_adj - (ssN$F$cal$shift - FK$cal$shift))) < 1e-8,
   sprintf("neutral: PUB shifter of %d HIUs with newly eligible children falls by their MCD_elig (and segment) terms, by hand; rule_adj kept", length(hh)))
ok(all(is.na(ssN$S$cal$cells$MCD_elig[!bc$S$d$elig_mcd & ssN$S$d$elig_mcd & cm_rules_mcd(ssN$S$d)])), "neutral: newly eligible singles have no MCD_elig cell (shifter 0)")
rm(ssN); invisible(gc())
ssD <- build_scenario_state(bc, mod, new_mcd_rule = "donor_cell"); tt("donor state")
dmap <- p5_donor_mcd(bc$S, F0, prm)$F
dk <- unname(dmap[paste(FK$fam$hiu$fpl_band, FK$fam$hiu$age_band, sep = "|")]); dval <- cm_cell_value(F0$cal$delta$MCD_elig, dk)
dD <- ssD$F$cal$shift[hh, "PUB"] - FK$cal$shift[hh, "PUB"]; hand_D <- n_new[hh] * (dval[hh] - own_d[hh])
ok(max(abs(dD - hand_D)) < 1e-8 && any(abs(hand_D) > 0) && any(!is.na(dk)) && all(stats::na.omit(dk) %in% names(F0$cal$delta$MCD_elig)),
   "donor_cell: PUB shifter moves by n_new x (donor MCD_elig delta - own MCD_elig delta), by hand; donor keys are MCD_elig cells")
rm(ssD); invisible(gc())
tt("new_mcd_rule")
cat(sprintf("part 2 done in %.0f s\n", proc.time()[["elapsed"]] - t0))

# ---- Part 3: full score_policy (GATE_SCOPE=full) ---------------------------------------------------------------------------------------------
if (identical(Sys.getenv("GATE_SCOPE"), "full")) {
  sc3 <- score_policy(bc, list(label = "K18 mBk offers", sched_scen = cl, elig_modifier = mod, mk_family_alt = TRUE, offers = list(mode = "perm")))
  cv3 <- sc3$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  ok(abs(sum(cv3$change)) < 1e-6 && isTRUE(sc3$mbk$on) && !is.null(sc3$offers) && is.finite(sc3$ledger$ptc$change$total_B),
     "Part 3: score_policy K18 with mBk, offers (perm, two-way) completes; persons conserved; mBk summary and offers present (no score printed)")
} else cat("Part 3 (full score_policy, long) skipped: set GATE_SCOPE=full\n")
cat("ALL PASSED: test_medikids_v02\n")
