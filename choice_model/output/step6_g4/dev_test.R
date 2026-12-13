# =============================================================================
# test_po_v02.R   (Step 6 G4: public option on calibration L; R/28_public_option.R employer access and gain-universe claim,
#                  R/15_transition.R take-up ramp; prereg docs/research/preregistrations/public_option_v02_score_decisions.md
#                  and its December 12 addendum)
# Part 1 (no data): ramp weights; ramp OFF returns the static path identically; ramp year 3 equals the static result; the
#   public-share warning; employer pricing off the small-group ratios with the blend recorded; the registry claims the gain universe.
# Part 2 (L config, real person file, base calibration, no refit; fixed premium factors and synthetic offer drops, so no solve):
#   1. neutrality: with the employer variant at the private price the evaluation equals access "none" (1e-9) and the public
#      employer share is s0;
#   2. rows the access rule excludes (large firms under small_group, no offer) are unchanged EXACTLY; eligible rows gain ESI take-up;
#   3. all_firms reaches a superset of small_group; persons are conserved across arms; public ESI persons <= ESI persons;
#   4. offer values (log CV) rise for eligible holders and are unchanged for ineligible holders;
#   5. firm outcomes are conserved: keep private + buy public + drop = holders, buy = 0 at ineligible firms.
# Part 3 (L, score_policy with two-way offers): the refusal is lifted; an unaffordable plan reproduces the no-option score (1e-6);
#   the small_group score runs and reports buying firms.
#   bash <rslot wrapper> Rscript choice_model/tests/test_po_v02.R      (OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1)
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
t0 <- proc.time()[["elapsed"]]

# ---- Part 1: no data -----------------------------------------------------------------------------------------------------------
ok(isTRUE(all.equal(po_ramp_weight(0:4, 0.4), c(0, 0.4, 0.7, 1, 1), tolerance = 0)) && all(po_ramp_weight(1:5, 1) == 1), "ramp weights 0.40, 0.70, 1.00 by program year; 1 throughout at po_inertia_y1 = 1")
st <- data.table(year = 2027:2031, d_insured_m = c(1.1, 2.0, 2.0, 2.1, 2.2), public_m = c(5, 9, 9, 9.5, 10), public_share_ng = c(0.30, 0.40, 0.40, 0.41, 0.42))
ok(identical(po_ramp_apply(st, cm_params(), start_year = 2028L), st), "ramp OFF (po_inertia_y1 = 1): the static path is returned identically")
pr <- cm_params(po_inertia_y1 = 0.4)
rp <- po_ramp_apply(st, pr, start_year = 2028L)
ok(rp[year == 2030, d_insured_m] == st[year == 2030, d_insured_m] && rp[year == 2030, public_m] == st[year == 2030, public_m] && rp[year == 2031, public_m] == st[year == 2031, public_m],
   "ramp year 3 (and later) equals the static result exactly")
ok(abs(rp[year == 2028, public_m] - 0.4 * 9) < 1e-12 && abs(rp[year == 2029, d_insured_m] - 0.7 * 2.0) < 1e-12 && rp[year == 2027, public_m] == 0, "ramp year 1 = 0.40 x static, year 2 = 0.70 x static, zero before the start year")
ok(identical(rp$public_share_ng, st$public_share_ng) && all(c("program_year", "ramp_w") %in% names(rp)), "the share column is carried, not scaled; program year and weight recorded")
w <- NULL; invisible(withCallingHandlers(po_ramp_apply(copy(st)[, public_share_ng := c(0.3, 0.55, 0.4, 0.4, 0.4)], pr, 2028L), warning = function(x) { w <<- conditionMessage(x); invokeRestart("muffleWarning") }))
ok(!is.null(w) && grepl("50", w), "a public share of nongroup above 50 percent warns")
w <- NULL; invisible(withCallingHandlers(po_ramp_apply(st, pr, 2028L), warning = function(x) { w <<- conditionMessage(x); invokeRestart("muffleWarning") }))
ok(is.null(w), "no warning at or below 50 percent")
ok(identical(po_ramp_years(data.table(d_insured_m = 2), 2028L)$year, 2028:2030), "a one-row steady state expands to program years 1-3")
pc <- po_config()
ok(abs(pc$pi_rate - po_pi_rate("rates_125_110", 1.5)) < 1e-15, "marketplace pricing unchanged by the employer fields")
pe <- 0.241 * 1.25 / 1.85 + 0.209 * 1.25 / 3.07 + 0.30 * 1.10 / 1.31 + 0.18 * 0.95 + 0.07 / 1.30
ok(abs(pc$pi_rate_esi - pe) < 1e-12 && abs(pc$q_esi - pe * 1.05 * 0.83 / 0.92) < 1e-12 && pc$q_esi < pc$q, sprintf("employer price ratio off the small_group_esi row (pi %.4f, q_esi %.4f < q %.4f)", pc$pi_rate_esi, pc$q_esi, pc$q))
ok(identical(pc$esi_blend$market, "small_group_esi") && pc$esi_blend$inpatient_hospital == 1.85 && pc$esi_blend$professional == 1.31, "the blend of small-group ratios is recorded in the config")
ok(isTRUE(eo_composite_get("po")$gain_universe), "the public option claims the gain universe (offer_two_way refusal lifted)")

# ---- Part 2: L, fixed factors -------------------------------------------------------------------------------------------------
root <- normalizePath("."); cfgL <- file.path(root, "choice_model/config/v02_literature.R")
prmN <- cm_params_from_config(cfgL); prmS <- cm_params_from_config(cfgL, po_employer_access = "small_group"); prmA <- cm_params_from_config(cfgL, po_employer_access = "all_firms")
ok(identical(prmN$po_employer_access, "none") && isTRUE(prmN$offer_two_way) && identical(prmN$utility_form, "2021"), "L: access none by default, two-way offers, log utility")
people <- readRDS(cm_base_file(file = prmN$base_file)); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026
bc <- readRDS("/private/tmp/claude-501/s/329958064705/scratchpad/g4/bcL.rds")
S <- bc$S; F <- bc$F; L0 <- bc$b0$L; V0 <- bc$V0; fac <- bc$factors_base
att <- function(cfg) list(S = po_attach_singles(S, cfg, L0), F = po_attach_families(F, cfg, L0))
set.seed(20261212L)
dv <- list(ds = ifelse(S$d$elig_esi, 0.2, 0), d1 = ifelse(F$fam$hiu$offer1, 0.15, 0), d2 = ifelse(F$fam$hiu$offer2, 0.1, 0))
a <- att(po_config())
mix <- function(prm, x = a) po_eval_mix(x$S, x$F, prm, cl, fac, NULL, V0, dv)
eN <- mix(prmN); eS <- mix(prmS); eA <- mix(prmA)
ok(is.null(eN$po$esi) && !is.null(eS$po$esi) && identical(eS$po$esi$access, "small_group"), "access none carries no employer arm; small_group does")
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
okF <- (hu$offer1 & nz(hu$pid1)) | (hu$offer2 & nz(hu$pid2))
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
# 5. firm outcomes conserved
h <- bc$holders; hd <- copy(h); hd[, d := ifelse(src == "s", dv$ds[row], ifelse(src == "f1", dv$d1[row], dv$d2[row]))]
fo <- po_esi_firms(eS, hd, prmS)
ok(abs(fo$summary$keep_private_m + fo$summary$buy_public_m + fo$summary$drop_m - fo$summary$holders_m) < 1e-9 && fo$summary$buy_public_m > 0, sprintf("firm outcomes conserved: keep %.3fM + buy %.3fM + drop %.3fM = holders %.3fM", fo$summary$keep_private_m, fo$summary$buy_public_m, fo$summary$drop_m, fo$summary$holders_m))
ok(all(fo$holders$buy[!fo$holders$eligible] == 0) && all(fo$holders$buy >= 0 & fo$holders$buy <= 1 - fo$holders$d + 1e-12), "buy share zero at ineligible firms and within the kept share")
cat(sprintf("part 2 done in %.0f s\n", proc.time()[["elapsed"]] - t0))

# ---- Part 3: score_policy on L with two-way offers -------------------------------------------------------------------------
spec <- list(label = "po", sched_scen = cl, offers = list(mode = "perm"))
bcS <- bc; bcS$prm <- prmS
t1 <- system.time(r0 <- score_policy(bc, spec))
t2 <- system.time(ru <- score_policy(bc, c(spec, list(po = po_config(q_override = 1e6, rho = 0)))))
cat(sprintf("MEASURED score_policy on L: no option %.0fs, unaffordable plan %.0fs\n", t1[["elapsed"]], t2[["elapsed"]]))
cmp <- merge(r0$coverage[, .(scope, fpl_def, unit_set, convention, band, group, a = scen)], ru$coverage[, .(scope, fpl_def, unit_set, convention, band, group, b = scen)], by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"))
cat(sprintf("   max coverage diff %.2e M, benchmark diff %.2e pp, offers lost diff %.2e M\n", max(abs(cmp$a - cmp$b)), abs(r0$premiums$bench_pct - ru$premiums$bench_pct), abs(r0$offers$offers_lost_m - ru$offers$offers_lost_m)))
# the no-option score solves with solve_premiums(), the plan's with solve_premiums_silver_po() (root tolerance 1e-5 each), so equality is to solver tolerance
ok(max(abs(cmp$a - cmp$b)) < 0.005 && abs(r0$premiums$bench_pct - ru$premiums$bench_pct) < 0.01 && abs(r0$offers$offers_lost_m - ru$offers$offers_lost_m) < 0.005,
   "two-way offers, unaffordable plan: coverage (5k persons), benchmark (0.01 pp) and offers lost equal the no-option score")
t3 <- system.time(rs <- score_policy(bcS, c(spec, list(po = po_config())), include = "eval"))
fs <- po_esi_firms(rs$eval, rs$eval$holders, prmS)
ok(is.list(rs$public_option) && fs$summary$buy_public_m > 0 && is.finite(rs$premiums$bench_pct), sprintf("small_group score runs on L in %.0fs: benchmark %+.2f%%, offers lost %.3fM, firms buying %.3fM of %.3fM holders",
   t3[["elapsed"]], rs$premiums$bench_pct, rs$offers$offers_lost_m, fs$summary$buy_public_m, fs$summary$holders_m))
cat(sprintf("done in %.0f s\nALL PASSED: test_po_v02\n", proc.time()[["elapsed"]] - t0))
