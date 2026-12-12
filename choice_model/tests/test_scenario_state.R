# =============================================================================
# test_scenario_state.R   (NewPath Phase 2; design: choice_model/output/p2_design.md section 6, tests 1-10 and 12;
# test 11, other shifter rules, waits for the owner's decision)
# Real data. One base calibration (about 1.5 min), then scenario states for small and large eligibility changes.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_scenario_state.R
# Prints MEASURED lines (runtime, object sizes). Takes about 10-15 min because the fast-path identity tests rerun the
# employer-offer scenarios (permanent and temporary) directly and through score_policy().
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
sum1 <- function(M) max(abs(rowSums(M) - 1)) < 1e-9   # rows are probability distributions
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }
# ---- Dual-coverage reporting: a tiny HIU checked by hand (no data) ------------------------------------------------------------------------------
{
  mem <- data.table(h = c(1L, 1L, 1L), pub = c(FALSE, FALSE, TRUE), A_AGE = c(40L, 38L, 10L), lawful = TRUE, is_o1 = c(TRUE, FALSE, FALSE), is_o2 = FALSE, wgt = c(100, 200, 300))
  tfam <- list(mem = mem, hiu = data.table(h = 1L))
  tF <- list(fam = tfam, tc = fm_type_counts(tfam))
  P <- matrix(0, 1, length(fm_alts), dimnames = list(NULL, fm_alts)); P[1, "ECD1"] <- 0.6; P[1, "EPO1"] <- 0.4       # 60% on the family plan with the child dual, 40% EPO
  g <- p2_family_groups(tF, P)
  # ECD1: all three members ESI, the child also Medicaid (D). EPO1: parents ESI, the child Medicaid only (M).
  ok(isTRUE(all.equal(unname(g$esi_priority[1, c("ESI", "MCD", "UN", "MKT", "OFF")]), c(0.6 * 600 + 0.4 * 300, 0.4 * 300, 0, 0, 0) / 1e6)),
     "dual tiny HIU: esi_priority counts the dual child as ESI only (ESI 480, MCD 120 persons)")
  ok(isTRUE(all.equal(unname(g$any_source[1, c("ESI", "MCD", "UN", "MKT", "OFF", "DUAL_ESI_MCD")]), c(480, 120 + 0.6 * 300, 0, 0, 0, 0.6 * 300) / 1e6)) &&
       isTRUE(all.equal(unname(sum(g$any_source[1, c("ESI", "MCD", "UN", "MKT", "OFF")]) - g$any_source[1, "DUAL_ESI_MCD"]), 600 / 1e6)),
     "dual tiny HIU: any_source counts the dual child in ESI and in MCD (MCD 300, dual 180); ESI + MCD + MKT + OFF + UN - dual = 600 persons")
}

root <- normalizePath("."); bf <- cm_base_file(root)
if (!file.exists(bf)) { cat("SKIP: person file not found:", bf, "\n"); quit(status = 0) }
prm <- cm_params(); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026; enh <- sch$enhanced
p <- readRDS(bf)
cat("calibrating the base (one time)...\n")
bc <- calibrate_baseline(p, prm, cl)
cat(sprintf("MEASURED calibrate_baseline: %s\n", paste(sprintf("%s %.1fs", names(bc$timing_s), unlist(bc$timing_s)), collapse = ", ")))
F0 <- bc$F; S0 <- bc$S; mem0 <- F0$fam$mem; hiu0 <- F0$fam$hiu; tc0 <- F0$tc
ok(inherits(bc, "base_cal") && all(c("prm", "S", "F", "V0", "base_eval", "R0", "b0", "holders", "plans") %in% names(bc)), "base_cal has the designed contents")
ok(identical(bc$base_eval$R, bc$R0) && !is.null(bc$b0), "R0 and b0 (silver components) are stored")
ok(identical(fm_apply_shifters(F0$tc$N, F0$cal$delta, F0$cal$cells, F0$cal$tau, if (is.null(F0$cal$segment)) NULL else list(d = F0$cal$segment$d, ex_num = as.numeric(F0$cal$segment$exposed), types = names(F0$cal$segment$d)), tau_scale = fm_tau_scale_of(F0$cal)), F0$cal$shift),
   "fm_apply_shifters() reproduces the calibrated shift matrix exactly")

# ---- helper: independent recomputation of the HIU columns from member rows -----------------------------------------------
check_hiu_cols <- function(fam) {
  m <- fam$mem; h <- fam$hiu
  ex <- m[, .(n_pub = sum(pub), n_on = sum(on_plan), n_off = sum(off_plan), rate_on = sum(rate_w * on_plan), rate_off = sum(rate_w * off_plan),
              has_pubkid = any(pub & A_AGE < 19), n_mod = .N), by = h][order(h)]
  all(ex$n_pub == h$n_pub) && all(ex$n_on == h$n_on) && all(ex$n_off == h$n_off) && isTRUE(all.equal(ex$rate_on, h$rate_on, tolerance = 0)) &&
    isTRUE(all.equal(ex$rate_off, h$rate_off, tolerance = 0)) && all(ex$has_pubkid == h$has_pubkid) &&
    all((h$n_pub > 0 & h$n_pub < h$n_mod) == h$split_ok)
}
ok(check_hiu_cols(F0$fam), "sanity: the HIU-column check holds on the base family data")

# ---- Test 1: pub flip (removal), 60 HIUs, row-wise path ----------------------------------------------------------------------
tgt_h <- head(mem0[pub == TRUE & A_AGE < 19, unique(h)], 60)
kid_rows <- mem0[h %in% tgt_h & pub == TRUE & A_AGE < 19]
kid_pids <- kid_rows$pid
mod1 <- function(x) { x[pid %in% kid_pids, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x }
t1 <- system.time(ss <- build_scenario_state(bc, mod1))
cat(sprintf("MEASURED build_scenario_state, %d changed HIUs of %d: %.1fs total (%s)\n", ss$n_changed_hiu, nrow(hiu0), t1[["elapsed"]],
            paste(sprintf("%s %.1fs", names(ss$timing_s), unlist(ss$timing_s)), collapse = ", ")))
F1 <- ss$F; mem1 <- F1$fam$mem; hiu1 <- F1$fam$hiu; tc1 <- F1$tc
ok(!ss$fast_path && setequal(ss$changed_hiu, tgt_h) && ss$n_changed_singles == 0L, "test 1: exactly the HIUs with a changed member are marked changed; no singles change")
ok(all(!mem1$pub[mem1$pid %in% kid_pids]) && identical(mem1$pub[!mem1$pid %in% kid_pids], mem0$pub[!mem0$pid %in% kid_pids]), "test 1: mem$pub is FALSE for the removed children and unchanged for everyone else")
ok(identical(mem1$on_plan, mem1$lawful & !mem1$pub) && identical(mem1$off_plan, !mem1$pub), "test 1: on_plan and off_plan follow the scenario flags")
kr <- data.table::copy(mem1)[A_AGE < 21 & !pub, kr := data.table::frank(-A_AGE, ties.method = "first"), by = h]
exp_rw <- data.table::fifelse(mem1$A_AGE < 21 & !mem1$pub & kr$kr > 3 & !is.na(kr$kr), 0, mem1$ac)
ok(identical(mem1$rate_w, exp_rw), "test 1: kid_rank / rate_w recomputed (removed children enter the three-oldest rating rule)")
ok(check_hiu_cols(F1$fam), "test 1: n_pub, n_on, n_off, rate_on, rate_off, has_pubkid and split_ok match a from-scratch computation on all HIUs")
nrem <- kid_rows[, .(n = .N, nl = sum(lawful), nu = sum(!lawful)), by = h][order(h)]
mS <- "mS"; ix <- nrem$h
ok(all(tc1$N$MCD[ix, mS] == tc0$N$MCD[ix, mS] - nrem$n) && all(tc1$N$MKT[ix, mS] == tc0$N$MKT[ix, mS] + nrem$nl) && all(tc1$N$UN[ix, mS] == tc0$N$UN[ix, mS] + nrem$nu),
   "test 1: type counts under the marketplace alternative: Medicaid members become marketplace (lawful) or uninsured (not lawful)")
seg0 <- F0$cal$segment; D <- F0$cal$delta; ce <- F0$cal$cells
expd <- -nrem$n * unname(D$MCD[ce$MCD[ix]]) + nrem$nl * unname(D$MKT[ce$MKT[ix]])
if (!is.null(seg0)) for (t in names(seg0$d)) { dn <- c(MCD = -nrem$n, MKT = nrem$nl)[t]; if (!is.na(dn[1])) expd <- expd + (if (t == "MCD") -nrem$n else if (t == "MKT") nrem$nl else 0) * seg0$d[[t]] * as.numeric(seg0$exposed[ix]) }
ok(isTRUE(all.equal(F1$cal$shift[ix, mS] - F0$cal$shift[ix, mS], expd, tolerance = 1e-9)), "test 1: shift[h, mS] changes by n_rem * (delta_MKT[cell] - delta_MCD[cell]) (base cells, base deltas, by hand)")
oth <- setdiff(seq_len(nrow(hiu0)), tgt_h)
ok(identical(F1$cal$shift[oth, ], F0$cal$shift[oth, ]) && identical(F1$mom$mS$e[oth], F0$mom$mS$e[oth]) && identical(tc1$W$MCD[oth, ], tc0$W$MCD[oth, ]), "test 1: rows of unchanged HIUs are bit-identical to the base")
pf <- fm_premiums(F1$fam, prm, cl); Av <- fm_availability(F1$fam, prm, pf)
ok(all(!Av[hiu1$n_pub == 0, "PUB"]) && all(!Av[hiu1$n_pub == 0, "EPO1"]), "test 1: PUB and EPO are unavailable where no member is public-eligible any more")

# ---- Test 4: row-wise assembly equals a full rebuild, tolerance 0 -----------------------------------------------------------------
t4 <- system.time({
  pS <- mod1(data.table::copy(p)); full <- build_families(pS, prm, Sp = F0$fam$Sp)
  mom_f <- fm_all_moments(full, bc$plans, prm); ca_f <- fm_claims_all(full, bc$plans, prm); tc_f <- fm_type_counts(full)
  seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
  sh_f <- fm_apply_shifters(tc_f$N, F0$cal$delta, F0$cal$cells, F0$cal$tau, seg, tau_scale = fm_tau_scale_of(F0$cal)) })
cat(sprintf("MEASURED full family rebuild + moments + claims + type counts (reference for test 4): %.1fs\n", t4[["elapsed"]]))
ok(identical(F1$mom, mom_f) && identical(F1$ca, ca_f) && identical(F1$tc, tc_f) && identical(F1$cal$shift, sh_f), "test 4: row-wise assembly equals a full rebuild exactly (moments, claims, type counts, shifters; tolerance 0)")
rm(full, mom_f, ca_f, tc_f, sh_f); invisible(gc())

# ---- Test 10: offer variants come from the scenario state ---------------------------------------------------------------------
ok(identical(ss$V0$f00$hiu$n_pub, hiu1$n_pub) && identical(ss$V0$f10$hiu$n_on, hiu1$n_on) && !identical(ss$V0$f10$hiu$n_pub, hiu0$n_pub) && identical(ss$V0$f01$hiu$rate_on, hiu1$rate_on),
   "test 10: eo_setup() variants carry the scenario's n_pub, n_on and rate_on (not the base's)")
# MEMORY CUT: variants no longer carry mem; the slim fm_ptc_eligibility input gives the same hiu as the full deep copy did (checked on the base state, all three variants)
ok(is.null(ss$V0$f01$mem) && is.null(bc$V0$f10$mem), "memory cut: offer-state variants carry no member table")
ok(all(vapply(list(c(TRUE, FALSE, "f01"), c(FALSE, TRUE, "f10"), c(TRUE, TRUE, "f00")), function(a) {
  hh <- data.table::copy(F0$fam$hiu); mm <- data.table::copy(F0$fam$mem)
  if (a[1] == "TRUE") hh[, offer1 := FALSE]; if (a[2] == "TRUE") hh[, offer2 := FALSE]
  fm_ptc_eligibility(hh, mm, prm); identical(hh, bc$V0[[a[3]]]$hiu) }, NA)), "memory cut: slim variants have exactly the hiu a full deep copy of mem gives (f01, f10, f00; bit-identical)")

# ---- Memory cut: base_cal without p_base (re-read from p_file when a modifier needs it) -----------------------------------------------------------
bcf <- bc; bcf$p_base <- NULL; bcf$p_file <- bf
ssPf <- build_scenario_state(bcf, mod1)
ok(identical(ssPf$F$mom, ss$F$mom) && identical(ssPf$F$cal$shift, ss$F$cal$shift) && identical(ssPf$F$tc, ss$F$tc) && identical(ssPf$S$d$ptc_base_elig, ss$S$d$ptc_base_elig) && ssPf$n_changed_hiu == ss$n_changed_hiu,
   "memory cut: a base_cal without p_base (p_file re-read) gives the same scenario state")
ok(build_scenario_state(bcf, function(x) x)$fast_path && errs({ b2 <- bcf; b2$p_file <- NULL; build_scenario_state(b2, mod1) }, "neither p_base nor p_file"), "memory cut: identity modifier is the fast path with p_file; no p_base and no p_file is an error")
rm(bcf, ssPf); invisible(gc())

# ---- Test 7: conservation and probabilities ---------------------------------------------------------------------------------------
ok(all(vapply(fm_alts, function(a) isTRUE(all.equal(Reduce(`+`, lapply(fm_types, function(t) tc1$W[[t]][, a])), hiu1$W, tolerance = 1e-9)), NA)), "test 7: for every alternative the member weights by coverage type sum to the HIU's person weight")
ev <- eval_both(ss$S, F1, prm, cl, 1)
ok(sum1(ev$sP) && sum1(ev$fP), "test 7: choice probabilities sum to 1 (singles and families)")
ok(isTRUE(all.equal(sum(ev$f_enr$predicted), sum(F1$fam$mem$wgt) / 1e6, tolerance = 1e-9)), "test 7: predicted family enrollment sums to the modeled persons")

# ---- Test 2: zero silent "M" after removing all Medicaid eligibility ---------------------------------------------------------------
modAll <- function(x) { x[, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x }
gc0 <- gc(reset = TRUE)
t2 <- system.time(ssA <- build_scenario_state(bc, modAll))
gc1 <- gc()
cat(sprintf("MEASURED memory of the ALL-eligibility-removed scenario state (8915 of 25956 HIUs rebuilt): resident Ncells+Vcells grew %.0f MB; peak during the build %.0f MB above the start\n",
            sum(gc1[, 2]) - sum(gc0[, 2]), sum(gc1[, ncol(gc1)]) - sum(gc0[, 2])))
cat(sprintf("MEASURED build_scenario_state, ALL Medicaid eligibility removed (%d of %d HIUs changed, %d singles): %.1fs\n", ssA$n_changed_hiu, nrow(hiu0), ssA$n_changed_singles, t2[["elapsed"]]))
FA <- ssA$F; SA <- ssA$S
ok(!any(vapply(fm_alts, function(a) any(fm_member_cover(FA$fam$mem, a) == "M"), NA)) && all(FA$tc$N$MCD == 0) && all(FA$tc$W$MCD == 0), "test 2: no member is ever covered \"M\" in any alternative; Medicaid type counts are zero")
AvA <- fm_availability(FA$fam, prm, fm_premiums(FA$fam, prm, cl))
pub_alts <- match(c("PUB", "EPO1", "EPO2", "ECD1", "ECD2", "SPO1", "SPO2", "SPO12"), fm_alts); obs_pub <- hiu0$n_pub > 0 & F0$oa$idx %in% pub_alts
ok(!any(AvA[, "PUB"]) && sum(obs_pub) > 0 && !any(FA$force[obs_pub]), sprintf("test 2: PUB unavailable; the observed public alternative of %d HIUs is not forced back", sum(obs_pub)))
evA <- eval_both(SA, FA, prm, cl, 1)
ok(evA$f_enr[group == "MCD", predicted] == 0, "test 2: predicted family Medicaid enrollment is exactly 0 (no silent \"M\" retention)")
ok(sum(SA$d$wgt * evA$sP[, "MCD"] * S0$d$elig_mcd) == 0, "test 2: predicted singles Medicaid enrollment is 0 for every single who was Medicaid-eligible in the base")
forced_through <- sum(SA$d$wgt[SA$d$obs == "MCD" & !S0$d$elig_mcd]) / 1e6
cat(sprintf("NOTE singles observed on Medicaid but NOT eligible in the base stay forced available (base data inconsistency, not a policy outcome): %.2fM persons\n", forced_through))
rm(ssA, FA, SA, evA, AvA); invisible(gc())

# ---- Test 3: singles forcing ------------------------------------------------------------------------------------------------------
sm <- S0$d[obs == "MCD" & elig_mcd == TRUE, pid]; sm <- head(sm, 80)
ssS <- build_scenario_state(bc, function(x) { x[pid %in% sm, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x })
rows <- which(ssS$S$d$pid %in% sm)
spS <- cm_premiums(ssS$S$d, prm, cl); AS <- cm_availability(ssS$S$d, prm, spS)
sp0 <- cm_premiums(S0$d, prm, cl); A0 <- cm_availability(S0$d, prm, sp0)
PS <- cm_predict(ssS$S$d, cm_base_utility(ssS$S$d, prm, spS, ssS$S$mom), AS, ssS$S$cal, prm)
ok(length(rows) == 80 && all(A0[rows, "MCD"]) && !any(AS[rows, "MCD"]) && all(PS[rows, "MCD"] == 0), "test 3: singles observed on Medicaid who lose eligibility: MCD is available in the base, unavailable in the scenario, probability 0")
ok(sum1(PS) && ssS$n_changed_singles >= 80L && ssS$n_changed_hiu == 0L, "test 3: probabilities sum to 1; singles-only change leaves the family state untouched")
ok(identical(ssS$F$tc, F0$tc) && identical(ssS$F$mom, F0$mom), "test 3: with no family change F is the base family state")
rm(ssS, spS, AS, sp0, A0, PS); invisible(gc())

# ---- Test 8: Medicaid gain ------------------------------------------------------------------------------------------------------------
g_h <- head(mem0[A_AGE < 19 & !pub & lawful & h %in% hiu0$h[hiu0$n_mod >= 2 & hiu0$n_pub == 0], unique(h)], 40)
gk <- mem0[h %in% g_h & A_AGE < 19 & !pub & lawful][!duplicated(h)]
ssG <- build_scenario_state(bc, function(x) { x[pid %in% gk$pid, `:=`(medicaid_chip_elig_hisim = TRUE, medicaid_chip_elig_rules = TRUE)]; x })
FG <- ssG$F; ig <- gk$h
ok(all(FG$fam$mem$pub[FG$fam$mem$pid %in% gk$pid]) && all(FG$tc$N$MCD[ig, "mS"] == tc0$N$MCD[ig, "mS"] + 1) && all(FG$tc$N$MKT[ig, "mS"] == tc0$N$MKT[ig, "mS"] - 1), "test 8: newly eligible children become public members: Medicaid count +1, marketplace count -1")
AvG <- fm_availability(FG$fam, prm, fm_premiums(FG$fam, prm, cl))
ok(all(AvG[ig, "PUB"]) && check_hiu_cols(FG$fam), "test 8: PUB becomes available for those HIUs; HIU columns recomputed consistently")
rm(ssG, FG, AvG); invisible(gc())

# ---- Test 9: statutory credit bar (ptc_barred) --------------------------------------------------------------------------------------
bs <- head(S0$d[ptc_base_elig == TRUE & lawful_present == TRUE, pid], 200)
bh <- head(hiu0$h[hiu0$n_ptc_elig > 0], 40); bm <- mem0$pid[mem0$h %in% bh]
ssB <- build_scenario_state(bc, function(x) { x[pid %in% c(bs, bm), ptc_barred := TRUE]; x })
dB <- ssB$S$d; rB <- which(dB$pid %in% bs)
spB <- cm_premiums(dB, prm, enh); AB <- cm_availability(dB, prm, spB)
ok(!any(dB$ptc_base_elig[rB]) && all(spB$ptc[rB] == 0), "test 9: barred singles have no credit under the enhanced schedule (the bar overrides every route)")
ok(any(AB[rB, "mS"]), "test 9: barred singles can still buy full-price marketplace coverage (mS available for some)")
ok(ssB$n_struct_hiu == 0L && ssB$n_changed_hiu == 40L && identical(ssB$F$tc, F0$tc) && identical(ssB$F$mom, F0$mom) && identical(ssB$F$ca, F0$ca) && identical(ssB$F$cal$shift, F0$cal$shift),
   "test 9: bar-only HIUs: only credit eligibility is rebuilt (moments, claims, type counts and shifters are the base objects)")
ok(all(ssB$F$fam$hiu$n_ptc_elig[bh] == 0) && all(!ssB$F$fam$hiu$ptc_base_elig[bh]) && all(fm_premiums(ssB$F$fam, prm, enh)$ptc[bh] == 0), "test 9: barred families have n_ptc_elig 0 and no credit")

# ---- Test 5 and 6: fast path ----------------------------------------------------------------------------------------------------------------
ss0 <- build_scenario_state(bc, NULL); ssI <- build_scenario_state(bc, function(x) x)
ssT <- build_scenario_state(bc, function(x) { x[pid %in% kid_pids, medicaid_chip_elig_hisim := FALSE]; x[pid %in% kid_pids, medicaid_chip_elig_hisim := TRUE]; x })
ok(ss0$fast_path && identical(ss0$S, bc$S) && identical(ss0$F, bc$F) && ssI$fast_path && identical(ssI$F, bc$F) && ssT$fast_path && identical(ssT$S, bc$S),
   "tests 5 and 6: no modifier, an identity modifier, and a modifier that sets then restores the flags all return the base state by reference")
rm(ssB, dB, spB, AB); invisible(gc())
b <- bc$base_eval; V0d <- eo_setup(S0, F0, prm); hd <- eo_holders(p, S0, F0, prm)
sc_hh <- score_policy(bc, list(label = "perm_hh", sched_scen = enh), include = "eval")
e_hh <- solve_premiums(S0, F0, prm, enh, b$R, verbose = FALSE, base = b)
ok(identical(sc_hh$eval$sP, e_hh$sP) && identical(sc_hh$eval$fP, e_hh$fP) && identical(sc_hh$eval$factors, e_hh$factors) && sc_hh$diagnostics$fast_path,
   "test 5: score_policy (household loop, enhanced credits) equals the existing solve_premiums path exactly")
fac_hh <- if (!is.null(e_hh$factors)) e_hh$factors else tier_factor(e_hh$phi)
ok(identical(sc_hh$ptc$full$scen_B, proj_ptc_full(S0, F0, prm, V0d, enh, fac_hh, NULL)$B), "test 5: complete PTC outlay equals proj_ptc_full() exactly")
rm(ss0, ssI, ssT); invisible(gc())
for (md in c("perm", "temp")) {
  kap <- if (md == "perm") prm$offer_kappa else prm$offer_kappa_temp
  t5 <- system.time(sc <- score_policy(bc, list(label = md, sched_scen = enh, offers = list(mode = md)), include = "eval"))
  e <- eo_scenario(S0, F0, prm, cl, enh, b$R, kap, V0 = V0d, h = hd, base = b)
  dv <- eo_drop_vectors(e$holders, S0, F0); fac <- if (!is.null(e$factors)) e$factors else tier_factor(e$phi)
  ok(identical(sc$eval$sP, e$sP) && identical(sc$eval$fP, e$fP) && identical(sc$eval$factors, e$factors) && identical(sc$offers$offers_lost_m, e$passes[.N, offers_lost_m]),
     sprintf("test 5: score_policy, %s offers equals the existing eo_scenario path exactly (offers lost %.3fM, benchmark %+.2f%%) [%.0fs]", md, sc$offers$offers_lost_m, sc$premiums$bench_pct, t5[["elapsed"]]))
  ok(identical(sc$ptc$full$scen_B, proj_ptc_full(S0, F0, prm, V0d, enh, fac, dv)$B), sprintf("test 5: %s offers: complete PTC outlay equals proj_ptc_full() exactly (change %.3fB)", md, sc$ptc$full$change_B))
  # D66 (a6a3986): 03_singles_data.R off_dominance bench_share fix (+0.478B complete / +0.353B own-mkt) and 08_family_utility.R PTC cap (-0.008B own-mkt)
  # shifted the Phase 1 snapshot from 49.768B / 36.962B to 50.246B / 37.307B.
  # D72 (2026-12-06): the default preset is d72 (per-member family tier constants + the D72 refit): 48.551B / 35.506B
  # (s14 keeps 50.246B / 37.307B; Step 2c S row and results/d72_refit_2026-12/confirmation_scorecard.csv dPTC_B 48.551).
  # D87 (2026-12-12): the d72 default turns on fam_obs_tie2 and fam_pub_dominance (family Medicaid/CHIP fix): 48.551B / 35.506B -> 49.028B / 35.711B.
  if (md == "perm") ok(abs(sc$ptc$full$change_B - 49.028) < 0.01 && abs(sc$ptc$own_mkt_only$change_B - 35.711) < 0.01,
                       sprintf("test 5: permanent offers base-year credit change %.3fB complete vs %.3fB own-marketplace-only (D87 d72: 49.03 vs 35.71; D72 d72 before D87: 48.55 vs 35.51; D66/a6a3986 s14: 50.25 vs 37.31; Phase 1: 49.77 vs 36.96)", sc$ptc$full$change_B, sc$ptc$own_mkt_only$change_B))
  if (md == "perm") sc_perm <- sc
  rm(sc, e, dv); invisible(gc())
}
rm(sc_hh, e_hh, V0d, hd); invisible(gc())

# ---- Test 12: API -------------------------------------------------------------------------------------------------------------------------------
ok(errs(score_policy(bc, list(sched_scen = enh, foo = 1)), "unknown scenario_spec") && errs(score_policy(bc, list(label = "x")), "sched_scen is required") &&
     errs(score_policy(bc, list(sched_scen = enh, shifter_rule = "bogus")), "shifter_rule") && errs(score_policy(bc, list(sched_scen = enh, alpha_rule = "bogus")), "alpha_rule") &&
     errs(score_policy(bc, list(sched_scen = enh, year = 2030L)), "2026 only") && errs(score_policy(bc, list(sched_scen = enh, offers = list(mode = "x"))), "offers$mode"), "test 12: unknown or unimplemented spec values error")
ok(all(c("spec", "coverage", "premiums", "offers", "ptc", "diagnostics") %in% names(sc_perm)) && all(c("full", "own_mkt_only") %in% names(sc_perm$ptc)) &&
     all(c("fast_path", "n_changed_hiu", "R", "R0", "timing_s") %in% names(sc_perm$diagnostics)) && inherits(sc_perm, "policy_score"), "test 12: return structure")
cv <- sc_perm$coverage
ok(all(c("scope", "fpl_def", "unit_set", "convention", "band", "group", "base", "scen", "change", "primary") %in% names(cv)) && setequal(unique(cv$convention), c("any_source", "esi_priority")) && setequal(unique(cv$fpl_def), c("fpl_cell", "fpl")) &&
     all(c("0-50", "50-100", "100-138", "138-200", "200+", "ALL") %in% unique(cv$band)) && all(cv$primary == (cv$fpl_def == "fpl")) && setequal(unique(cv$unit_set), c("all", "changed_only", "unchanged_spillover")),
   "test 12: coverage has annual fpl (primary) and fpl_cell bands and the unit_set split")
cva <- cv[unit_set == "all" & convention == "esi_priority"]
chk <- cva[band != "ALL", .(s = sum(scen)), by = .(scope, fpl_def, group)][cva[band == "ALL", .(scope, fpl_def, group, a = scen)], on = .(scope, fpl_def, group)]
ok(all(abs(chk$s - chk$a) < 1e-9) && abs(cva[scope == "total" & band == "ALL" & fpl_def == "fpl" & group == "UN", scen] - sc_perm$eval$s_enr[group == "UN", predicted] - sc_perm$eval$f_enr[group == "UN", predicted]) < 1e-9,
   "test 12: bands sum to ALL; total coverage reconciles with the evaluation's enrollment")
# DUAL-COVERAGE REPORTING: the old convention is unchanged (equals the evaluation's enrollment for every group); any_source adds the cover-D children to MCD
tot_ev <- function(g) sc_perm$eval$s_enr[group == g, predicted] + sc_perm$eval$f_enr[group == g, predicted]
ok(all(vapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(g) abs(cv[convention == "esi_priority" & unit_set == "all" & scope == "total" & fpl_def == "fpl" & band == "ALL" & group == g, scen] - tot_ev(g)) < 1e-9, NA)),
   "dual reporting: the esi_priority convention reproduces the evaluation's enrollment for every group (old convention unchanged)")
anyT <- function(g, col = "scen", def = "fpl") cv[convention == "any_source" & unit_set == "all" & scope == "total" & fpl_def == def & band == "ALL" & group == g, get(col)]
persons_m <- (sum(S0$d$wgt) + sum(F0$fam$mem$wgt)) / 1e6
ok(abs(anyT("MCD") - anyT("DUAL_ESI_MCD") - tot_ev("MCD")) < 1e-9 && abs(anyT("ESI") - tot_ev("ESI")) < 1e-9 && anyT("DUAL_ESI_MCD") > 0 &&
     abs(anyT("UN") + anyT("MCD") + anyT("ESI") + anyT("MKT") + anyT("OFF") - anyT("DUAL_ESI_MCD") - persons_m) < 1e-9,
   "dual reporting: any_source MCD = esi_priority MCD + dual; ESI unchanged; ESI + MCD + MKT + OFF + UN - dual = modeled persons")
ok(abs(anyT("MCD", def = "fpl_cell") - anyT("MCD")) < 1e-9 && cv[convention == "esi_priority", !"DUAL_ESI_MCD" %in% group], "dual reporting: the memo group exists only under any_source; both income measures agree on totals")
Wd0 <- fm_dual_weights(F0$fam)
ok(isTRUE(all.equal(sum(Wd0[, "ECD1"]), sum(mem0$wgt[mem0$pub & mem0$A_AGE < 19]))) && all(Wd0[, setdiff(fm_alts, c("ECD1", "ECD2"))] == 0) && identical(Wd0[, "ECD1"], Wd0[, "ECD2"]),
   "dual reporting: D weights exist only under ECD1 / ECD2 and equal the weight of public-eligible children (hand check on the real data)")
ok(cv[unit_set == "changed_only", all(scen == 0 & base == 0)] && all(c("persons_m", "medicaid_m") %in% names(sc_perm$held_constant)) && is.character(sc_perm$coverage_note) &&
     all(c("singles_units", "singles_over_budget_units", "families_units") %in% names(sc_perm$diagnostics$forced)), "test 12: fast path has no changed units; held-constant counts, the coverage note and the forced-choice counts are returned")
sc_fx <- score_policy(bc, list(sched_scen = cl, premium_loop = "fixed"))
ok(all(sc_fx$coverage$change == 0) && sc_fx$ptc$full$change_B == 0 && identical(sc_fx$diagnostics$forced, sc_fx$diagnostics$forced_base), "test 12: current law at base premium factors reproduces the base coverage, PTC and forced-choice counts exactly (change 0)")

# ---- Eligibility scenario end to end: STRUCTURE and MEASUREMENT only (no coverage outcome is computed or printed; Phase 3 is blind) ------------------
t12 <- system.time(scM <- score_policy(bc, list(label = "structure_check", sched_scen = cl, elig_modifier = mod1), include = "state"))
tmM <- scM$diagnostics$timing_s; tmM <- tmM[names(tmM) != "state"]
cat(sprintf("MEASURED score_policy, %d changed HIUs, current law, household loop: %.1fs (%s)\n", scM$diagnostics$n_changed_hiu, t12[["elapsed"]], paste(sprintf("%s %.1fs", names(tmM), unlist(tmM)), collapse = ", ")))
cvM <- scM$coverage
ok(!scM$diagnostics$fast_path && scM$diagnostics$n_changed_hiu == 60L && scM$diagnostics$n_displaced_members > 0 && all(c("changed_only", "unchanged_spillover") %in% cvM$unit_set), "end to end: structure (changed units counted, displaced members counted, unit sets present)")
ok(all(abs(dcast(cvM[scope == "total" & band == "ALL" & fpl_def == "fpl" & convention == "any_source"], group ~ unit_set, value.var = "scen")[, all - changed_only - unchanged_spillover]) < 1e-9), "end to end: changed_only plus unchanged_spillover equals all (scenario coverage)")

# ---- ECD exposure guardrail (structure and hand counts only; no value is printed) ---------------------------------------------------------------------
ad_h <- head(mem0[pub == TRUE & A_AGE >= 19, unique(h)], 50); ad_pids <- mem0[h %in% ad_h & pub == TRUE & A_AGE >= 19, pid]
scG <- score_policy(bc, list(label = "guardrail_structure", sched_scen = cl, elig_modifier = function(x) { x[pid %in% ad_pids, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x }))
gd <- scG$diagnostics$ecd_guardrail
dn <- tabulate(mem0$h[mem0$pid %in% ad_pids], nbins = nrow(hiu0))                        # displaced adults per HIU: they become non-public members, so n_off rises by dn in the SCENARIO table
exp_h <- hiu0$has_pubkid & hiu0$offer1 & (hiu0$n_off + dn) >= 2
ok(gd$displaced_adults_unweighted == length(ad_pids) && isTRUE(all.equal(gd$displaced_adults_m, sum(mem0$wgt[mem0$pid %in% ad_pids]) / 1e6)) &&
     gd$in_exposed_hiu_unweighted == sum(mem0$pid %in% ad_pids & exp_h[mem0$h]) && gd$share_in_exposed_hiu >= 0 && gd$share_in_exposed_hiu <= 1 &&
     (is.na(gd$ecd1_prob_displaced_adults) || (gd$ecd1_prob_displaced_adults >= 0 && gd$ecd1_prob_displaced_adults <= 1)),
   "ECD guardrail: counts of displaced adults and of those in has_pubkid & offer1 & n_off >= 2 HIUs match a hand count; probabilities are valid")
gd0 <- sc_fx$diagnostics$ecd_guardrail
ok(gd0$displaced_adults_unweighted == 0L && gd0$displaced_adults_m == 0 && is.na(gd0$share_in_exposed_hiu) && is.na(gd0$ecd1_prob_displaced_adults), "ECD guardrail: no displaced adults in the fast path (counts 0, ratios NA)")
rm(scG); invisible(gc())

# ---- Test 11: shifter rules (neutral, donor_cell) and alpha_rule scenario; structure only --------------------------------------------
ssN <- build_scenario_state(bc, mod1, "neutral"); ssD <- build_scenario_state(bc, mod1, "donor_cell")
sh0 <- ss$F$cal$shift
ok(identical(ssN$F$cal$shift[oth, ], F0$cal$shift[oth, ]) && identical(ssD$F$cal$shift[oth, ], F0$cal$shift[oth, ]), "test 11: both sensitivity rules leave unchanged HIUs bit-identical to the base")
ok(isTRUE(all.equal(ssN$F$cal$shift[ix, "mS"] - sh0[ix, "mS"], -nrem$nl * unname(D$MKT[ce$MKT[ix]]), tolerance = 1e-9)), "test 11: neutral: displaced lawful members' marketplace shifter is removed (mS), by hand")
ok(isTRUE(all.equal(ssN$F$cal$shift[ix, "oS"] - sh0[ix, "oS"], -nrem$n * unname(D$OFF[ce$OFF[ix]]), tolerance = 1e-9)), "test 11: neutral: displaced members' outside-marketplace shifter is removed (oS), by hand")
dkM <- unname(bc$donor$F$MKT[paste(hiu0$fpl_band, hiu0$age_band, sep = "|")]); dvM <- unname(D$MKT[dkM]); dvM[is.na(dvM)] <- 0
ok(isTRUE(all.equal(ssD$F$cal$shift[ix, "mS"] - sh0[ix, "mS"], nrem$nl * (dvM[ix] - unname(D$MKT[ce$MKT[ix]])), tolerance = 1e-9)), "test 11: donor_cell: displaced members take the donor cell's marketplace shifter (mS), by hand")
ok(all(stats::na.omit(unlist(bc$donor$F)) %in% unique(unlist(lapply(D, names)))) && all(stats::na.omit(unlist(bc$donor$S)) %in% unique(unlist(lapply(S0$cal$delta, names)))), "test 11: every donor key is a calibrated cell")
ok(identical(ssN$F$cal$shift[, "EF1"], sh0[, "EF1"]) && identical(ssD$F$cal$shift[, "EF1"], sh0[, "EF1"]) && identical(ssN$F$cal$shift[, "EPO1"], sh0[, "EPO1"]) && identical(ssD$F$cal$shift[, "S1"], sh0[, "S1"]),
   "test 11: ESI shifters are never touched by the rules (EF1, EPO1, S1 identical to base_cell)")
ok(identical(ssN$F$tc, ss$F$tc) && identical(ssN$F$mom, ss$F$mom) && identical(ssD$F$ca, ss$F$ca), "test 11: the rules change only the shifter matrix (type counts, moments, claims identical across rules)")
# singles
msd <- function(x) { x[pid %in% sm, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x }
ssSn <- build_scenario_state(bc, msd, "neutral"); ssSd <- build_scenario_state(bc, msd, "donor_cell")
shS0 <- cm_shift_matrix(S0$d, S0$cal$cells, S0$cal$delta, S0$cal$tau)
shSn <- cm_shift_matrix(ssSn$S$d, ssSn$S$cal$cells, ssSn$S$cal$delta, ssSn$S$cal$tau); shSd <- cm_shift_matrix(ssSd$S$d, ssSd$S$cal$cells, ssSd$S$cal$delta, ssSd$S$cal$tau)
ok(all(shSn[rows, "mS"] == S0$cal$tau[["S"]]) && all(shSn[rows, "oS"] == S0$cal$tau[["S"]]) && all(shSn[rows, "ESI"] == shS0[rows, "ESI"]) && identical(shSn[-rows, ], shS0[-rows, ]),
   "test 11: singles neutral: displaced singles' MKT and OFF shifters are 0 (tau only), ESI untouched, everyone else identical")
dkS <- unname(bc$donor$S$MKT[paste(S0$d$fpl_band[rows], S0$d$age_band[rows], sep = "|")]); dvS <- unname(S0$cal$delta$MKT[dkS]); dvS[is.na(dvS)] <- 0
ok(isTRUE(all.equal(shSd[rows, "mS"], dvS + S0$cal$tau[["S"]], tolerance = 1e-12)) && identical(shSd[-rows, ], shS0[-rows, ]), "test 11: singles donor_cell: displaced singles take the donor cell's MKT shifter")
ok(errs(build_scenario_state(bc, mod1, "donor"), "shifter_rule") && errs(build_scenario_state(bc, mod1, "base_cell", "x"), "alpha_rule"), "test 11: invalid rules error")
# alpha_rule scenario: finite, rows are distributions, fallback works, probabilities valid
ssAl <- build_scenario_state(bc, mod1, "base_cell", "scenario")
ok(all(is.finite(ssAl$F$alpha)) && isTRUE(all.equal(rowSums(ssAl$F$alpha), rowSums(F0$alpha), tolerance = 1e-9)) && identical(ssAl$F$mom, ss$F$mom) && identical(ssAl$F$cal$shift, sh0), "test 11: alpha_rule scenario: alpha finite, rows as distributions, nothing else changes")
smc <- c("SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
A_no <- matrix(TRUE, nrow(hiu0), length(fm_alts), dimnames = list(NULL, fm_alts)); A_no[, smc] <- FALSE      # no HIU has an SMk alternative: den == 0 for that block
al_nofb <- suppressWarnings(fm_alpha(F0$fam, A_no)); al_fb <- fm_alpha(F0$fam, A_no, fallback = F0$alpha)
ok(any(!is.finite(al_nofb[smc, ])) && all(is.finite(al_fb)) && identical(al_fb[smc, ], F0$alpha[smc, ]), "test 11: fm_alpha: an alternative block available to no HIU is undefined without a fallback and takes the base values with one")
ok(identical(fm_alpha(F0$fam, F0$A0), F0$alpha), "test 11: fm_alpha without a fallback reproduces the base alpha exactly")   # D87: from A0 (after the Change 2 rule; equals oa$A with the flag off)
evAl <- eval_both(ssAl$S, ssAl$F, prm, cl, 1)
ok(sum1(evAl$fP), "test 11: probabilities sum to 1 under the scenario alpha")
rm(ssN, ssD, ssAl, ssSn, ssSd, evAl); invisible(gc())

# ---- Modifier contract (design decision d) -----------------------------------------------------------------------------------------------------
ok(errs(build_scenario_state(bc, function(x) { x[pid %in% kid_pids, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = TRUE)]; x }), "rules must imply") &&
     errs(build_scenario_state(bc, function(x) x[rev(seq_len(.N))]), "same rows") && errs(build_scenario_state(bc, function(x) x[-1]), "same rows"),
   "modifier contract: rules TRUE where the model flag is FALSE, a changed row set, and a changed order all error")

sz <- function(x) round(as.numeric(utils::object.size(x)) / 1e6, 1)
g_end <- gc()
cat(sprintf("MEASURED object sizes (MB): base_cal %.1f; F$tc %.1f; F$mom %.1f; F$cal$shift %.1f; fam$Sp %.1f; fam$mem %.1f; fam$hiu %.1f; S$d %.1f; scenario state (S+F+V0; object.size does not de-duplicate objects shared with the base, so this overstates the increment) %.1f\n",
            sz(bc), sz(F0$tc), sz(F0$mom), sz(F0$cal$shift), sz(F0$fam$Sp), sz(F0$fam$mem), sz(F0$fam$hiu), sz(S0$d), sz(scM$state[c("S", "F", "V0")])))
g <- gc(); cat(sprintf("MEASURED gc() at the end: %.0f MB used, peak since the last reset %.0f MB (Ncells+Vcells)\n", sum(g[, 2]), sum(g[, ncol(g)])))
cat("All scenario-state tests passed.\n")
