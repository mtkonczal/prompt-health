# =============================================================================
# p3_blind_run_selftest.R: tests the runner's helper functions on SYNTHETIC toy data only (no person file, no calibration, no scenario).
#   Rscript choice_model/analysis/p3_blind_run_selftest.R      (from the repository root)
# Covers: grade_A and grade_B boundaries, the robustness label, pooled-band and "excluding 50-100" arithmetic, the conservation check,
# the count-gate comparison, run specs, and the person-level marketplace split on a hand-built mixed family (one barred adult with an
# eligible spouse, an offer holder with the family in SM1, a public child) and singles.
# =============================================================================
Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/p3_blind_run.R")
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
near <- function(a, b, tol = 1e-12) isTRUE(all.equal(unname(a), unname(b), tolerance = tol))
errs <- function(expr) inherits(tryCatch(expr, error = function(e) e), "error")

# ---- grade_A: boundaries ---------------------------------------------------------------------------------------------------
ok(all(vapply(c(0.38, 0.45, 0.56), grade_A, "") == "PASS"), "grade_A: 0.38, 0.45 and 0.56 are PASS (inclusive ends)")
ok(all(vapply(c(0.32, 0.3799, 0.5601, 0.62), grade_A, "") == "PARTIAL"), "grade_A: 0.32, 0.3799, 0.5601 and 0.62 are PARTIAL")
ok(all(vapply(c(0, 0.3199, 0.6201, 0.9), grade_A, "") == "FAIL"), "grade_A: 0, 0.3199, 0.6201 and 0.9 are FAIL")
ok(errs(grade_A(NA_real_)) && errs(grade_A(c(0.4, 0.5))), "grade_A: NA or a vector errors")

# ---- grade_B: three binary tests ---------------------------------------------------------------------------------------------
b1 <- grade_B(0, 0.02, 1, 0.85)
ok(b1$grade == "PASS" && b1$test1_denied_subsidized_zero && b1[[2]] && b1[[3]] && near(b1$margins[["test2"]], 0.01) && near(b1$margins[["test3"]], 0.05), "grade_B: all three tests pass -> PASS, margins right")
ok(grade_B(1e-9, 0.03, 1, 0.80)$grade == "PASS", "grade_B: the thresholds are inclusive (1e-9, 0.03, 0.80)")
ok(grade_B(2e-9, 0.0, 1, 0.9)$grade == "FAIL" && grade_B(0, 0.0301, 1, 0.9)$grade == "FAIL" && grade_B(0, 0, 1, 0.7999)$grade == "FAIL", "grade_B: any single failure -> FAIL")
ok(near(grade_B(0, -0.5, 2, 0.9, dMKT_unsub_denied_m = 0.3)$dMKT_unsub_denied_over_L, 0.15) && grade_B(0, -0.5, 2, 0.9)$grade == "PASS", "grade_B: negative net unsubsidized (spillover) passes test 2; the denied ratio is reported beside it")
ok(errs(grade_B(0, 0.1, 0, 0.9)) && errs(grade_B(NA_real_, 0.1, 1, 0.9)), "grade_B: L <= 0 or NA errors")

# ---- robustness label (protocol section 5) ----------------------------------------------------------------------------------
ok(p3_robustness("A", "PASS", rep("PASS", 4)) == "PASS (ROBUST)" && p3_robustness("A", "PASS", c("PASS", "PARTIAL", "PASS", "PASS")) == "PASS (robust to partial)" &&
     p3_robustness("A", "PASS", c("PASS", "FAIL", "PASS", "PASS")) == "PASS (FRAGILE)", "robustness A: PASS headline -> ROBUST / robust to partial / FRAGILE")
ok(p3_robustness("A", "PARTIAL", c("PASS", "PARTIAL", "PASS", "PASS")) == "PARTIAL" && p3_robustness("A", "PARTIAL", c("FAIL", "PASS", "PASS", "PASS")) == "PARTIAL (FRAGILE)" &&
     p3_robustness("A", "FAIL", rep("PASS", 4)) == "FAIL", "robustness A: PARTIAL stays PARTIAL unless any FAIL (FRAGILE); FAIL stays FAIL")
ok(p3_robustness("B", "PASS", rep("PASS", 4)) == "PASS (ROBUST)" && p3_robustness("B", "PASS", c("PASS", "FAIL", "PASS", "PASS")) == "PASS (FRAGILE)" && p3_robustness("B", "FAIL", rep("PASS", 4)) == "FAIL",
   "robustness B: binary labels")
ok(errs(p3_robustness("A", "PASS", rep("PASS", 3))), "robustness: needs exactly four bracket grades")

# ---- statistics: pooled and excluded bands -----------------------------------------------------------------------------------
# Synthetic coverage table. Band loss L_b = 1..5; uninsured share u_b = .1..., marketplace .2 L, ESI .1 L, OFF the remainder. ALL = sum of bands.
Lb <- c(1, 2, 3, 4, 5); ub <- c(0.1, 0.2, 0.3, 0.4, 0.5); names(Lb) <- names(ub) <- P3_BANDS
mkcov <- function(perturb = 0) {
  rows <- list()
  for (us in c("all", "changed_only", "unchanged_spillover")) for (cv in c("esi_priority", "any_source")) {
    sc <- if (us == "unchanged_spillover") 0 else 1   # all of the change sits in the changed units (toy)
    for (b in c(P3_BANDS, "ALL")) {
      Lx <- if (b == "ALL") sum(Lb) else Lb[[b]]; ux <- if (b == "ALL") sum(ub * Lb) / sum(Lb) else ub[[b]]
      ch <- c(MCD = -Lx, UN = ux * Lx, MKT = 0.2 * Lx, ESI = 0.1 * Lx, OFF = (1 - ux - 0.3) * Lx)
      if (cv == "any_source") ch <- c(ch, DUAL_ESI_MCD = 0)
      ch <- ch * sc
      if (b == "ALL" && us == "all" && cv == "esi_priority") ch[["OFF"]] <- ch[["OFF"]] + perturb
      rows[[length(rows) + 1]] <- data.table(scope = "total", fpl_def = "fpl", unit_set = us, convention = cv, band = b, group = names(ch), base = 10, scen = 10 + ch, change = ch, primary = TRUE)
    }
  }
  rbindlist(rows)
}
cov0 <- mkcov()
st <- p3_stats_table(cov0, held_dual_m = 1, run = "toy")
g <- function(stat, band = "ALL", unit_set = "all", convention = "esi_priority") p3_stat(st, stat, unit_set, convention, band)
ok(near(g("L"), 15) && near(g("dUN"), 5.5) && near(g("s_UN"), 5.5 / 15), "stats: ALL band L = 15, dUN = 5.5, s_UN = 5.5/15")
ok(near(g("s_UN", "pooled_50_200"), 2.9 / 9) && !near(g("s_UN", "pooled_50_200"), mean(ub[2:4])), "stats: pooled 50-200 is the ratio of summed band changes (2.9/9), not the mean of band ratios (0.3)")
ok(near(g("L", "pooled_50_200"), 9) && near(g("s_MKT", "pooled_50_200"), 0.2) && near(g("s_ESI", "pooled_50_200"), 0.1), "stats: pooled 50-200 loss and the other shares")
ok(near(g("L", "ALL_minus_50_100"), 13) && near(g("dUN", "ALL_minus_50_100"), 5.5 - 0.4) && near(g("s_UN", "ALL_minus_50_100"), 5.1 / 13), "stats: ALL minus the 50-100 band removes it from numerator and denominator (5.1/13)")
ok(near(g("s_UN", "0-50"), 0.1) && near(g("s_UN", "200+"), 0.5), "stats: single bands")
ok(near(g("s_UN") + g("s_MKT") + g("s_ESI") + g("s_OFF"), 1), "stats: shares sum to 1 under conservation")
ok(near(p3_stat(st, "s_UN_any", "all", "any_source", "ALL"), 5.5 / (15 + 1)), "stats: s_UN_any = dUN(any) / (L(any) + held-constant duals) = 5.5/16")
ok(near(p3_stat(st, "L", "unchanged_spillover", "esi_priority", "ALL"), 0), "stats: unit sets are computed separately")
ok(all(abs(p3_conservation(cov0)$residual) < 1e-12) && any(abs(p3_conservation(mkcov(1e-3))$residual) > 5e-4), "conservation: passes on a conserving table, flags a perturbed one")

# ---- run specs and count gate comparison ------------------------------------------------------------------------------------
sA <- p3_run_spec("A"); sB <- p3_run_spec("B"); s3 <- p3_run_spec("B_S3"); s4 <- p3_run_spec("A_S4"); s1 <- p3_run_spec("A_S1"); s2 <- p3_run_spec("B_S2")
ok(sA$headline && sB$headline && !s3$headline && sA$switch == "A" && sB$switch == "B" && s3$premium_loop == "fixed" && s4$params == "configA" && s1$shifter_rule == "donor_cell" && s2$shifter_rule == "neutral" &&
     sA$shifter_rule == "base_cell" && sA$premium_loop == "solve" && sA$params == "s14", "run specs: names map to the protocol's changes only")
ok(identical(deparse(p3_run_spec("A_diag35")$modifier), "p3_switch_a(target_adult_share = 0.35)") && identical(deparse(p3_run_spec("A_reporters")$modifier), "p3_switch_a(include_reporters_only = TRUE)") &&
     identical(deparse(p3_run_spec("B_screen")$modifier), "p3_switch_b(procedural_ratio = 0)") && identical(deparse(sB$modifier), "p3_switch_b(procedural_ratio = 1)"), "run specs: the switch calls (diag35, reporters, screen, headline B)")
ok(errs(p3_run_spec("A_S5")), "run specs: unknown run errors")
dd <- list(n_states = 41L, expansion_rows = 7353L, expansion_persons_m = 19.2431, held_constant_dual_adults_rows = 536L, held_constant_dual_adults_m = 1.3349)
ok(all(p3_check_counts(dd, P3_GATE_A)$ok), "count gate: matching counts pass (millions within 0.01)")
dd$expansion_rows <- 7352L; dd2 <- dd; dd2$expansion_rows <- 7353L; dd2$expansion_persons_m <- 19.26
ok(!p3_check_counts(dd, P3_GATE_A)$ok[2] && !p3_check_counts(dd2, P3_GATE_A)$ok[3], "count gate: one row off, or 0.02M off, fails")

# ---- marketplace split on a hand-built mixed family --------------------------------------------------------------------------
cl <- applicable_pct_schedules()$current_law_2026
mem <- data.table(pid = c(101L, 102L, 103L, 201L, 202L), h = c(1L, 1L, 1L, 2L, 2L), wgt = c(100, 100, 50, 100, 100),
                  pub = c(FALSE, FALSE, TRUE, FALSE, FALSE), lawful = TRUE, A_AGE = c(40L, 38L, 10L, 45L, 44L),
                  is_o1 = c(FALSE, FALSE, FALSE, TRUE, FALSE), is_o2 = FALSE,
                  ptc_elig_m = c(FALSE, TRUE, FALSE, FALSE, TRUE), ptc_barred = c(TRUE, FALSE, FALSE, FALSE, FALSE))
hiu <- data.table(h = 1:2, fpl_proj = c(200, 200), magi_proj = c(30000, 30000), base21 = c(8000, 8000),
                  elig_x1 = c(TRUE, TRUE), elig_x2 = c(FALSE, FALSE), rate_elig_x1 = c(1, 1), rate_elig_x2 = c(0, 0))
fam <- list(mem = mem, hiu = hiu)
fP <- matrix(0, 2, length(fm_alts), dimnames = list(NULL, fm_alts))
fP[1, "mS"] <- 0.6; fP[1, "UN"] <- 0.4
fP[2, "SM1S"] <- 0.5; fP[2, "mS"] <- 0.2; fP[2, "UN"] <- 0.3
Fz <- list(fam = fam, tc = fm_type_counts(fam))
sd <- data.table(pid = c(1L, 2L), wgt = c(1000, 2000), ptc_barred = c(FALSE, TRUE))
sP <- matrix(0, 2, 3, dimnames = list(NULL, c("mB", "mS", "mG"))); sP[, "mS"] <- c(0.3, 0.5)
Sz <- list(d = sd)
ez <- list(sP = sP, sp = list(ptc = c(100, 0)), fP = fP, fp = list(ptc = c(5000, 0)))
den <- c(101L, 2L)                      # the barred family adult and the barred single
sp <- p3_mkt_split(Sz, Fz, ez, 1, cl, den)
# By hand (millions): family HIU1 mS 0.6: adult 101 (barred) unsub 60, adult 102 (eligible, HIU credit > 0) sub 60; the public child 103 is Medicaid, not marketplace.
# HIU2 mS 0.2: both adults marketplace, HIU credit 0 -> unsub 40. HIU2 SM1S 0.5: taker 201 on ESI, spouse 202 marketplace and subsidized (ptc_k > 0): sub 50.
# Singles: pid 1 sub 300; pid 2 (denied) mS 0.5 x 2000 = 1000, ptc 0 -> unsub.
ok(near(p3_split_total(sp, "all", "sub"), (60 + 50 + 300) / 1e6) && near(p3_split_total(sp, "all", "unsub"), (60 + 40 + 1000) / 1e6), "split: subsidized 410 and unsubsidized 1100 persons (hand computation, mixed family and SM1)")
ok(near(p3_split_total(sp, "denied", "sub"), 0) && near(p3_split_total(sp, "denied", "unsub"), (60 + 1000) / 1e6), "split: the denied persons (barred adult, barred single) are never subsidized; the mixed family's eligible spouse is not denied")
ok(near(sum(sp$millions[sp$comp == "family_SM" & sp$pop == "all"]), 50 / 1e6) && near(sum(sp$millions[sp$comp == "family_own" & sp$pop == "all"]), 160 / 1e6) && near(sum(sp$millions[sp$comp == "single_own" & sp$pop == "all"]), 1300 / 1e6), "split: components (SM 50, own family 160, own singles 1300 persons)")
tcm <- sum(rowSums(fP * Fz$tc$W$MKT)) / 1e6 + sum(sP * sd$wgt) / 1e6
ok(near(p3_split_total(sp, "all"), tcm), "split: the person total equals the coverage-table convention (rowSums(fP * tc$W$MKT) plus singles)")
mp <- p3_member_prob(Fz, fP, "MKT")
ok(near(mp, c(0.6, 0.6, 0, 0.2, 0.2 + 0.5), 1e-12), "member MKT probabilities: HIU2's spouse is marketplace under mS and SM1S, the taker only under mS")
bad <- Fz; bad$fam$hiu <- data.table::copy(hiu)[, h := c(2L, 1L)]
ok(errs(p3_mkt_split(Sz, bad, ez, 1, cl, den)), "split: misaligned HIU rows error instead of guessing")

# ---- latest-CSV rule and robustness from saved CSVs (temporary synthetic files) -----------------------------------------------------
td <- tempfile("p3csv"); dir.create(td)
wr <- function(run, s_UN, stamp = "20261201_000000") { dt <- data.table(run = run, stat = c("s_UN", "L"), unit_set = "all", convention = "esi_priority", band = "ALL", value = c(s_UN, 1), label = NA_character_)
  fwrite(dt, file.path(td, sprintf("p3_blind_%s_%s.csv", run, stamp))) }
for (r in c("A", "A_S1", "A_S2", "A_S3", "A_S4")) wr(r, 0.45)
rb <- p3_robustness_from_csvs("A", td)
ok(rb$label == "PASS (ROBUST)" && length(rb$paths) == 5, "robustness from CSVs: five saved runs, label ROBUST, paths returned")
wr("A_S2", 0.2, "20261202_000000")
ok(errs(p3_latest_csv("A_S2", td)) && errs(p3_robustness_from_csvs("A", td)), "p3_latest_csv: two CSVs for one run is an error (never picked silently)")
ok(errs(p3_latest_csv("B", td)), "p3_latest_csv: no CSV is an error")
ok(isTRUE(grade_B(3e-9, 0, 1, 0.9)$grade == "FAIL") && !grade_B(3e-9, 0, 1, 0.9)$test1_denied_subsidized_zero, "grade_B: a nonzero denied subsidy is a graded test-1 FAIL, not an error")
cat("All p3_blind_run self-tests passed (synthetic data only; no scenario was run).\n")
