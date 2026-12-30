# test_public_option_employers.R: employers buying the public option (R/28_public_option.R): pricing, who may buy, and budget lines. GATE_SCOPE=full adds one complete policy run (about 1.7 hours).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_public_option_employers.R
source("choice_model/tests/helpers.R")
t0 <- proc.time()[["elapsed"]]

# ---- Part 1: no data -----------------------------------------------------------------------------------------------------------
pc <- po_config()
ok(abs(pc$pi_rate - po_pi_rate("rates_125_110", 1.5)) < 1e-15, "marketplace pricing unchanged by the employer fields")
pe <- 0.241 * 1.25 / 1.85 + 0.209 * 1.25 / 3.07 + 0.30 * 1.10 / 1.31 + 0.18 * 0.95 + 0.07 / 1.30
ok(abs(pc$pi_rate_esi - pe) < 1e-12 && abs(pc$q_esi - pe * 1.05 * 0.83 / 0.92) < 1e-12 && pc$q_esi < pc$q, sprintf("employer price ratio off the small_group_esi row (pi %.4f, q_esi %.4f < q %.4f)", pc$pi_rate_esi, pc$q_esi, pc$q))
ok(identical(pc$esi_blend$market, "small_group_esi") && pc$esi_blend$inpatient_hospital == 1.85 && pc$esi_blend$professional == 1.31, "the blend of small-group ratios is recorded in the config")
Cx <- matrix(100 * seq_along(PO_FESI), 3, length(PO_FESI), byrow = TRUE, dimnames = list(NULL, PO_FESI)); Ax <- Cx > 0
fc <- po_esi_fam_cols(Cx, Ax, list(e1 = c(TRUE, FALSE, TRUE), e2 = c(FALSE, TRUE, TRUE)), 0.7)
ok(all(abs(fc$C[, "S12"] - c(0.7 * Cx[1, "S1"] + Cx[1, "S2"], Cx[2, "S1"] + 0.7 * Cx[2, "S2"], 0.7 * (Cx[3, "S1"] + Cx[3, "S2"]))) < 1e-9) &&
   identical(unname(fc$share[, "S12"]), c(0.5, 0.5, 1)) && identical(unname(fc$share[, "SPO12"]), c(0.5, 0.5, 1)) && all(fc$share[, setdiff(PO_FESI, c("S12", "SPO12"))] == 1) &&
   identical(unname(fc$A[, "EF1"]), c(TRUE, FALSE, TRUE)) && identical(unname(fc$A[, "EPO2"]), c(FALSE, TRUE, TRUE)) && fc$C[2, "EF1"] == Cx[2, "EF1"] && fc$C[1, "EF1"] == 0.7 * Cx[1, "EF1"],
   "family employer columns: S12/SPO12 priced holder by holder with public share 1/2 when one holder is eligible; EFk/EPOk follow offer k")
ok(isTRUE(eo_composite_get("po")$gain_universe), "the public option claims the gain universe (offer_two_way refusal lifted)")

# ---- Part 2: L, fixed factors -------------------------------------------------------------------------------------------------
root <- normalizePath(".")
prmN <- cm_params(); prmS <- cm_params(po_employer_access = "small_group"); prmA <- cm_params(po_employer_access = "all_firms")
ok(identical(prmN$po_employer_access, "none") && isTRUE(prmN$offer_two_way), "L: access none by default, two-way offers, log utility")
people <- readRDS(cm_base_file(file = prmN$base_file)); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026
bc <- base_2026()
S <- bc$S; F <- bc$F; L0 <- bc$b0$L; V0 <- bc$V0; fac <- bc$factors_base
att <- function(cfg) list(S = po_attach_singles(S, cfg, L0), F = po_attach_families(F, cfg, L0))
set.seed(20261212L)
dv <- list(ds = ifelse(S$d$elig_esi, 0.2, 0), d1 = ifelse(F$fam$hiu$offer1, 0.15, 0), d2 = ifelse(F$fam$hiu$offer2, 0.1, 0))
a <- att(po_config())
mix <- function(prm, x = a) po_eval_mix(x$S, x$F, prm, cl, fac, NULL, V0, dv)
eN <- mix(prmN); eS <- mix(prmS); eA <- mix(prmA)
ok(is.null(eN$po$esi) && !is.null(eS$po$esi) && identical(eS$po$esi$access, "small_group"), "access none carries no employer arm; small_group does")
# off_exchange = FALSE (S. 3599): nobody holds the public plan off the exchange, some hold it on the exchange. The default sells both.
offx <- c("oB", "oS", "oG"); onx <- c("mB", "mS", "mG"); eX <- mix(prmN, att(po_config(off_exchange = FALSE)))
ok(max(eX$po$wpub[, offx], eX$po$fwpub[, offx]) == 0 && sum(eX$po$wpub[, onx]) > 0 && sum(eX$po$fwpub[, onx]) > 0, "exchange-only public plan: held on the exchange, never off it (singles and families)")
ok(max(eN$po$wpub[, offx]) > 0 && max(eN$po$fwpub[, offx]) > 0 && max(abs(rowSums(eX$sP) - 1), abs(rowSums(eX$fP) - 1)) < 1e-9, "the default still sells it off the exchange; exchange-only probabilities sum to one")
ok(inherits(try(po_config(off_exchange = NA), silent = TRUE), "try-error"), "off_exchange must be TRUE or FALSE")
# 1. neutrality: the employer variant at the private price (q_esi = 1, delta = 0) leaves every probability unchanged (the composite is
#    log-sum neutral at equal price) and the public share is s0. (An available but very expensive variant is NOT the base: the
#    normalization lowers the private side by (lambda/beta) ln(1 - s0); the base is reached by unavailability, test 2.)
au <- att(po_config(q_esi_override = 1))
eU <- mix(prmS, au)
ok(max(abs(eU$sP - eN$sP)) < 1e-9 && max(abs(eU$fP - eN$fP)) < 1e-9 && abs(eU$R / eN$R - 1) < 1e-9, "employer variant at the private price: equals access none (1e-9)")
eli <- eU$po$esi$s_pi > 0
ok(any(eli) && max(abs(eU$po$esi$s_pi[eli] - au$S$po$rows$s0[eli])) < 1e-9, "at the private price the public employer share is s0")
# 2. ineligible rows unchanged, eligible rows gain
d <- S$d; okS <- d$elig_esi & d$NOEMP %in% 1:3; offS <- d$elig_esi & !(d$NOEMP %in% 1:3)
ok(identical(eS$sP[!okS, ], eN$sP[!okS, ]), sprintf("singles not at a small firm (%d rows): probabilities EXACTLY unchanged", sum(!okS)))
ok(all(eS$po$esi$s_pub[!okS] == 0) && any(eS$po$esi$s_pub[okS] > 0), "public employer enrollment only at small firms")
ok(all(eS$sP[okS, "ESI"] >= eN$sP[okS, "ESI"] - 1e-12) && sum(d$wgt[okS] * (eS$sP[okS, "ESI"] - eN$sP[okS, "ESI"])) > 0, "small-firm singles: ESI take-up does not fall and rises in total (cheaper employer variant)")
mem <- F$fam$mem; hu <- F$fam$hiu; nz <- function(p) mem$NOEMP[match(p, mem$pid)] %in% 1:3
nz1 <- ifelse(cm_held_holder(hu), hu$held_noemp1 %in% 1:3, nz(hu$pid1))   # an imputed offer: the real holder's firm
okF <- (hu$offer1 & nz1) | (hu$offer2 & nz(hu$pid2))
ok(identical(eS$fP[!okF, ], eN$fP[!okF, ]), sprintf("families with no small-firm offer (%d HIUs): probabilities EXACTLY unchanged", sum(!okF)))
# 3. all_firms superset, conservation
pers <- function(e) c(s = sum(d$wgt * e$sP), f = sum(e$fP * Reduce(`+`, F$tc$W[c("ESI", "MCD", "MKT", "OFF", "UN")])))
ok(max(abs(pers(eS) - pers(eN))) < 1e-6 * sum(pers(eN)) && max(abs(pers(eA) - pers(eN))) < 1e-6 * sum(pers(eN)), "persons conserved across access arms")
esi_pub <- function(e) po_esi_persons(S, F, e)
esi_all <- function(e) sum(d$wgt * e$sP[, "ESI"]) + sum(e$fP * F$tc$W$ESI)
pS <- esi_pub(eS); pA <- esi_pub(eA)
ok(pS > 0 && pA >= pS && pA <= esi_all(eA) + 1e-6, sprintf("public employer persons: small_group %.3fM <= all_firms %.3fM <= ESI persons %.3fM", pS / 1e6, pA / 1e6, esi_all(eA) / 1e6))
ok(all(eA$po$esi$s_pub[offS] >= 0) && any(eA$po$esi$s_pub[offS] > 0) && all(eS$po$esi$s_pub[offS] == 0), "all_firms reaches large-firm singles; small_group does not")
cat(sprintf("info (fixed factors, synthetic drops): ESI persons none %.3fM, small_group %.3fM (public %.3fM), all_firms %.3fM (public %.3fM)\n",
            esi_all(eN) / 1e6, esi_all(eS) / 1e6, pS / 1e6, esi_all(eA) / 1e6, pA / 1e6))
# 4. offer values (log CV) on a sample of singles holders
hs <- which(d$elig_esi); smp <- c(head(hs[okS[hs]], 150), head(hs[offS[hs]], 50))
tg <- data.table(src = "s", row = smp)
wv <- function(prm) eo_wtp(a$S, a$F, V0, prm, cl, fac, targets = tg)$s[smp]
wN <- wv(prmN); wS <- wv(prmS); el <- okS[smp]
ok(all(wS[el] >= wN[el] - 1e-6) && mean(wS[el] - wN[el]) > 0 && max(abs(wS[!el] - wN[!el])) < 1e-9, sprintf("offer value rises at small firms (mean +$%.0f) and is unchanged at large firms", mean(wS[el] - wN[el])))
# family holders: offer 1 at a small firm with no second offer (EF1/EPO1/ECD1/S1/SPO1); two offers, exactly one at a small firm (S12/SPO12
# half share); no small-firm offer (unchanged)
z1 <- hu$offer1 & nz1; z2 <- hu$offer2 & nz(hu$pid2)
f_one <- head(which(z1 & !hu$offer2), 80); f_mix <- head(which(hu$offer1 & hu$offer2 & xor(z1, z2)), 60); f_off <- head(which(hu$offer1 & !okF), 40)
tf <- data.table(src = "f1", row = c(f_one, f_mix, f_off))
wf <- function(prm) eo_wtp(a$S, a$F, V0, prm, cl, fac, targets = tf)$f1[tf$row]
fN <- wf(prmN); fS <- wf(prmS); i1 <- seq_along(f_one); im <- length(f_one) + seq_along(f_mix); io <- length(f_one) + length(f_mix) + seq_along(f_off)
ok(length(f_one) > 0 && length(f_mix) > 0 && length(f_off) > 0 && all(is.finite(fS)) && all(fS[i1] >= fN[i1] - 1e-6) && mean(fS[i1] - fN[i1]) > 0 && max(abs(fS[io] - fN[io])) < 1e-9,
   sprintf("family holders (log CV): offer value rises at a small-firm single offer (mean +$%.0f, n %d), unchanged with no small-firm offer (n %d); mixed two-offer families mean %+.0f (n %d)",
           mean(fS[i1] - fN[i1]), length(i1), length(io), mean(fS[im] - fN[im]), length(im)))
mx <- which(hu$offer1 & hu$offer2 & xor(z1, z2)); fpb <- eS$po$esi$f_pub
ok(all(fpb[mx, c("S12", "SPO12")] <= 0.5 * eS$fP[mx, c("S12", "SPO12")] + 1e-12) && sum(fpb[mx, c("S12", "SPO12")]) > 0, "mixed two-offer families: public employer share of S12/SPO12 at most 1/2 (one eligible holder switches)")
# 5. firm outcomes conserved
h <- bc$holders; hd <- copy(h); hd[, d := ifelse(src == "s", dv$ds[row], ifelse(src == "f1", dv$d1[row], dv$d2[row]))]
fo <- po_esi_firms(eS, hd, prmS)
ok(abs(fo$summary$keep_private_m + fo$summary$buy_public_m + fo$summary$drop_m - fo$summary$holders_m) < 1e-9 && fo$summary$buy_public_m > 0, sprintf("firm outcomes conserved: keep %.3fM + buy %.3fM + drop %.3fM = holders %.3fM", fo$summary$keep_private_m, fo$summary$buy_public_m, fo$summary$drop_m, fo$summary$holders_m))
ok(all(fo$holders$buy[!fo$holders$eligible] == 0) && all(fo$holders$buy >= 0 & fo$holders$buy <= 1 - fo$holders$d + 1e-12), "buy share zero at ineligible firms and within the kept share")

# 6. gain universe at fixed factors (replaces the old unaffordable-plan score_policy check): an unaffordable nongroup plan and the employer
#    variant at the private price leave holder and gainer offer values and the two-way evaluation exactly at their no-plan values
p <- p2_person_file(bc)
gN <- eo_gain_universe(S, F, copy(p), prmS, bc$plans)
xu <- att(po_config(q_override = 1e6, rho = 0, q_esi_override = 1))
gU <- eo_gain_universe(xu$S, xu$F, copy(p), prmS, bc$plans)
ok(!is.null(gU$S$po) && !is.null(gU$F$po) && identical(gU$nh$pid, gN$nh$pid) && nrow(gN$nh) > 0, sprintf("gain universe carries the plan; same %d gainers as the no-plan universe", nrow(gN$nh)))
nh <- gN$nh
gi <- c(head(which(nh$src == "s" & nh$NOEMP %in% 1:3), 60), head(which(nh$src == "s" & !(nh$NOEMP %in% 1:3)), 30), head(which(nh$src == "f1"), 40), head(which(nh$src == "f2"), 30))
gt <- nh[gi, .(src, row)]
pick <- function(w, t) ifelse(t$src == "s", w$s[t$row], ifelse(t$src == "f1", w$f1[t$row], w$f2[t$row]))
ht <- rbind(tg, tf[c(i1, im)])
for (pp in list(list(n = "none", p = prmN), list(n = "small_group", p = prmS))) {
  dg <- max(abs(pick(eo_wtp(gU$S, gU$F, gU$V0, pp$p, cl, fac, targets = gt), gt) - pick(eo_wtp(gN$S, gN$F, gN$V0, pp$p, cl, fac, targets = gt), gt)))
  dh <- max(abs(pick(eo_wtp(gU$S, gU$F, gU$V0, pp$p, cl, fac, targets = ht), ht) - pick(eo_wtp(gN$S, gN$F, gN$V0, pp$p, cl, fac, targets = ht), ht)))
  ok(dg < 1e-9 && dh < 1e-9, sprintf("gain universe, %s: unaffordable plan, employer variant at the private price: gainer (n %d) and holder (n %d) offer values equal the no-plan values (max diff %.1e, %.1e)", pp$n, nrow(gt), nrow(ht), dg, dh))
}
hdg <- rbind(hd[, .(src, row, d)], nh[, .(src, row, d = 0.7)])   # holders drop with the synthetic d, gainers present with g = 0.3
dvg <- eo_drop_vectors(hdg, gN$S, gN$F)
eGU <- po_eval_mix(gU$S, gU$F, prmS, cl, fac, NULL, gU$V0, dvg); eGN <- eval_both_offers(gN$S, gN$F, prmS, cl, fac, gN$V0, dvg)
ok(max(abs(eGU$sP - eGN$sP)) < 1e-9 && max(abs(eGU$fP - eGN$fP)) < 1e-9 && abs(eGU$R / eGN$R - 1) < 1e-9, "gain universe with gain drop vectors: po_eval_mix equals the no-plan evaluation (1e-9)")
# 7. gainers' base offer value, through the REAL eo_scenario() ( replaces a source-text grep). score_policy() with
#    two-way offers runs to eo_scenario()'s first premium solve (solve_premiums mocked to capture eo_scenario()'s frame); the gainers' base offer
#    value it uses (wb_nh) equals the no-plan universe's value. The projection's inputs (proj_po_offer_inputs, run_projection.R po_offers) match:
#    the same kappa (eo_kappa, size-specific) and the same universe and no-plan base. The plan's universe is shown beside.
bcS <- bc; bcS$prm <- prmS
cap <- NULL; real_solve <- solve_premiums
solve_premiums <- function(...) { fr <- parent.frame(); cap <<- mget(c("wb_nh", "gain", "kappa", "phi_base", "sched_base"), envir = fr); stop("captured", call. = FALSE) }
msg <- tryCatch({ score_policy(bcS, list(label = "po_eo", sched_scen = cl, offers = list(mode = "perm"), po = po_config())); "" }, error = function(e) conditionMessage(e))
solve_premiums <- real_solve
gP <- cap$gain; gb <- gP$base   # eo_scenario() adds the gainers' cell column to its local gain$nh, so gainers are compared by pid
ok(identical(msg, "captured") && !is.null(gP$S$po) && !is.null(gb) && is.null(gb$S$po) && is.null(gb$F$po) && identical(gb$nh$pid, gP$nh$pid) && identical(gP$nh$pid, gN$nh$pid),
   "score_policy (public option, two-way offers) reaches eo_scenario()'s premium solve; gain$base is the plan's universe without the plan, same gainers")
iw <- match(paste(gt$src, gt$row), paste(gP$nh$src, gP$nh$row))
wNP <- pick(eo_wtp(gN$S, gN$F, gN$V0, prmS, cap$sched_base, cap$phi_base, targets = gt), gt)
wOld <- pick(eo_wtp(gP$S, gP$F, gP$V0, prmS, cap$sched_base, cap$phi_base, targets = gt), gt)
ok(!anyNA(iw) && max(abs(cap$wb_nh[iw] - wNP)) < 1e-9,
   sprintf("eo_scenario()'s gainers' base offer value equals the no-plan value (n %d, max diff %.1e); the plan's universe (the base with the plan) differs by mean %+.0f dollars", nrow(gt), max(abs(cap$wb_nh[iw] - wNP)), mean(wOld - wNP)))
poi <- proj_po_offer_inputs(a$S, a$F, copy(p), prmS, bc$plans)
ok(identical(poi$kappa, cap$kappa) && identical(poi$kappa, eo_kappa(prmS, "perm")) && length(poi$kappa) == 4L && identical(poi$gain$nh[, .(src, row, pid)], gP$nh[, .(src, row, pid)]) &&
     is.null(poi$gain$base$S$po) && identical(poi$gain$base$nh$pid, gb$nh$pid) && max(abs(poi$gain$F$cal$shift - gP$F$cal$shift)) == 0,
   "projection inputs for po_offers: kappa = eo_kappa(prm, \"perm\") (size-specific, as score_policy), same gain universe and no-plan base")
rm(cap, gP, gb, poi); invisible(gc())
# 8. exclusion line: public employer coverage at q_esi x the private premium. At q_esi = 1 the saving factor (1 - q_esi)
#    is 0, so that check is trivial; the binding checks are the exact recompute for singles and the bound for families.
mt <- ledger_mtr(S, F); g26 <- prmS$esi_prem_growth_2026
tx <- function(e) ledger_esi_tax_state(S, F, e, prmS, g26, mt)
strip <- function(e) { e$po$esi <- NULL; e }
nofam <- function(e) { e$po$esi$f_pub[] <- 0; e$po$esi$f_pi[] <- 0; e }   # f_pi: holders held constant who keep a plan the firm now buys from the public option
tS <- tx(eS); tS0 <- tx(strip(eS)); tSs <- tx(nofam(eS)); tU <- tx(eU); tU0 <- tx(strip(eU))
x <- eS$po$esi; sv <- 1 - x$q_esi
b1 <- ledger_esi_base(1, growth = g26, ee1_tier = isTRUE(prmS$esi_ee1_tier), ee1_prem_ratio = if (is.null(prmS$esi_ee1_prem_ratio)) 0.70 else prmS$esi_ee1_prem_ratio)
bF <- ledger_esi_base(3, growth = g26, ee1_tier = isTRUE(prmS$esi_ee1_tier), ee1_prem_ratio = if (is.null(prmS$esi_ee1_prem_ratio)) 0.70 else prmS$esi_ee1_prem_ratio)
ok(abs(tU$base_B - tU0$base_B) < 1e-9 && max(abs(tU$tax_parts_B - tU0$tax_parts_B)) < 1e-9 && abs(tS$esi_persons_m - tS0$esi_persons_m) < 1e-12,
   "exclusion line: no change at the private price (q_esi = 1, trivially: saving factor 0); ESI persons unchanged by the repricing")
sav_s <- tS0$base_B - tSs$base_B; exp_s <- sv * sum(d$wgt * x$s_pub) * b1 / 1e9
ok(sv > 0 && exp_s > 0 && abs(sav_s - exp_s) < 1e-9 * max(1, exp_s), sprintf("exclusion line, singles: premium base saving = (1 - q_esi) x public employer singles x single premium, exactly (%.4f $B; diff %.1e)", exp_s, abs(sav_s - exp_s)))
fwh <- hu$W / hu$n_mod; Bh <- pmax((hu$n_mod + cm_esi_held(hu)) * b1, bF)
sav_f <- tSs$base_B - tS$base_B; ub_f <- sv * sum(fwh * rowSums(x$f_pub[, intersect(PO_FESI, colnames(x$f_pub)), drop = FALSE]) * Bh + fwh * cm_held_holder(hu) * x$f_pi[, "EF1"] * Bh) / 1e9
ok(sav_f > 0 && sav_f <= ub_f + 1e-9 && tS$tax_parts_B[1, "employee"] < tS0$tax_parts_B[1, "employee"],
   sprintf("exclusion line, families: saving %.4f $B positive and within the bound (1 - q_esi) x public employer probability x max(people on the plan x single, family premium), holders held constant included = %.4f $B", sav_f, ub_f))
cat(sprintf("part 2 done in %.0f s\n", proc.time()[["elapsed"]] - t0))

# ---- Part 3 (slow tier, GATE_SCOPE=full): small_group score_policy with two-way offers ---------------------------------
if (identical(Sys.getenv("GATE_SCOPE"), "full")) {
  bcS <- bc; bcS$prm <- prmS
  t3 <- system.time(rs <- score_policy(bcS, list(label = "po_eo", sched_scen = cl, offers = list(mode = "perm"), po = po_config()), include = c("state", "eval")))
  fs <- po_esi_firms(rs$eval, rs$eval$holders, prmS); pub <- po_esi_persons(rs$state$S, rs$state$F, rs$eval)
  ok(is.list(rs$public_option) && fs$summary$buy_public_m > 0 && pub > 0 && is.finite(rs$premiums$bench_pct) && grepl("no wage pass-through", rs$ledger$esi$po_employer_label),
     sprintf("small_group score runs in %.0fs: public employer persons %.3fM, benchmark %+.2f%%, offers lost %.3fM, firms buying %.3fM of %.3fM holders",
             t3[["elapsed"]], pub / 1e6, rs$premiums$bench_pct, rs$offers$offers_lost_m, fs$summary$buy_public_m, fs$summary$holders_m))
} else cat("Part 3 (small_group score_policy, about 1.7 hours) skipped: set GATE_SCOPE=full\n")
cat(sprintf("done in %.0f s\nALL PASSED: test_public_option_employers\n", proc.time()[["elapsed"]] - t0))
