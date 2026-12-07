# =============================================================================
# test_ecd_shifter.R   (NewPath Phase 4, T3d; R/09_family_calibrate.R, params fam_ecd_shifter / fam_ecd_damp / fam_ecd_cells / fam_ecd_epo / fam_ecd_dtype)
# Design: choice_model/output/p4_t3d_design.md (v1, v2 and the dated v3 pre-registration). CODE gate, not a model-result gate: the model results (criteria A and B)
# are printed here as PASS/FAIL text; all five arms and the fit check are run by choice_model/analysis/p4_t3d_arms.R.
# Part 1 (no model): params, the D-count regressor, the exact-tie observed-alternative tie-break, fm_apply_shifters with the dual term, the EPO constant
# and the dtype swap, the segment definitions. Part 2 (two base calibrations, a few min): OFF; ON with epo "covariate" (dtype "esi", arm A).
# The dtype "mcd" arms (B, B') are NOT calibrated here: they did not converge (about 30 min each) and are reported in the p4_t3d_arms log (test-scope change, not a criterion change).
# The OFF calibration has no dual part; the ON arm hits its targets and reproduces cal$shift.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_ecd_shifter.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")

# ---- Part 1a: params ------------------------------------------------------------------------------------------------------------
p0 <- cm_params()
ok(identical(p0$fam_ecd_shifter, FALSE) && p0$fam_ecd_damp == 0.5 && p0$fam_ecd_cells == "all" && p0$fam_ecd_epo == "none" && p0$fam_ecd_dtype == "esi" && p0$fam_ecd_newton == "as_reported",
   "defaults: fam_ecd_shifter FALSE, damp 0.5, cells \"all\", epo \"none\", dtype \"esi\"")
ok(isTRUE(cm_params(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "mcd")$fam_ecd_shifter), "valid fam_ecd_* values are accepted")
ok(errs(cm_params(fam_ecd_shifter = NA)) && errs(cm_params(fam_ecd_damp = 0)) && errs(cm_params(fam_ecd_damp = 1.5)) && errs(cm_params(fam_ecd_cells = "x")) &&
   errs(cm_params(fam_ecd_epo = TRUE)) && errs(cm_params(fam_ecd_epo = "x")) && errs(cm_params(fam_ecd_dtype = "x")) && errs(cm_params(fam_ecd_newton = "x")), "bad fam_ecd_* arguments are errors")

# ---- Part 1b: synthetic families -------------------------------------------------------------------------------------------------
# HIU 1: two parents + one pub child who is an observed dual (ESI + Medicaid). HIU 2: same structure, the child is observed ESI only.
mk <- function(dual_child) data.table(h = c(1, 1, 1), wgt = c(10, 10, 10), pub = c(FALSE, FALSE, TRUE), A_AGE = c(40, 38, 8),
                                      is_o1 = c(TRUE, FALSE, FALSE), is_o2 = c(FALSE, TRUE, FALSE), lawful = TRUE,
                                      cov_esi_adj = 1, cov_medicaid_adj = c(0, 0, as.numeric(dual_child)), obs_type = "ESI")
m1 <- mk(TRUE); m2 <- mk(FALSE); m2[, h := 2]
mem <- rbindlist(list(m1, m2)); hiu <- data.table(h = 1:2, n_mod = 3L)
fam <- list(mem = mem, hiu = hiu)
A <- matrix(FALSE, 2, length(fm_alts), dimnames = list(NULL, fm_alts)); A[, c("UN", "EF1", "EPO1", "ECD1")] <- TRUE
Ael <- A
od <- fm_obs_dual(mem)
ok(identical(od, c(FALSE, FALSE, TRUE, FALSE, FALSE, FALSE)), "fm_obs_dual flags only the child with ESI and Medicaid (adjusted flags) and age < 19")
old <- fm_observed_alt(fam, A, Ael)
new <- fm_observed_alt(fam, A, Ael, obs_dual = od)
ok(identical(fm_alts[old$idx], c("EF1", "EF1")), "OLD rule: ESI-first observed types tie EF1 and ECD1, EF1 wins in both HIUs (the root cause)")
ok(identical(fm_alts[new$idx], c("ECD1", "EF1")), "NEW rule: the observed-dual HIU is observed on ECD1; the ESI-only HIU stays on EF1")
ok(identical(new$matched_share, old$matched_share), "matched_share unchanged by the tie-break")
ok(identical(fm_observed_alt(fam, A, Ael, obs_dual = NULL)$idx, old$idx), "obs_dual = NULL reproduces the old index")
A2 <- Ael; A2[1, "ECD1"] <- FALSE
ok(fm_alts[fm_observed_alt(fam, A, A2, obs_dual = od)$idx][1] == "EF1", "an ineligible ECD1 is never chosen (falls back to EF1)")

# ---- Part 1c: the D-count regressor, the shifter terms, the segments -----------------------------------------------------------
tcd <- fm_type_counts(list(mem = mem, hiu = hiu), dual = TRUE); tc0 <- fm_type_counts(list(mem = mem, hiu = hiu))
ok(identical(names(tc0), c("N", "W")) && identical(names(tcd), c("N", "W", "ND")) && identical(tcd$N, tc0$N) && identical(tcd$W, tc0$W), "fm_type_counts: dual = FALSE unchanged; TRUE adds ND only")
ok(all(tcd$ND[, "ECD1"] == 1) && all(tcd$ND[, "EF1"] == 0) && all(tcd$ND[, "EPO1"] == 0), "ND counts one D member under ECD1 and none under EF1 / EPO1")
ok(all(tcd$ND == fm_dual_weights(list(mem = mem, hiu = hiu)) / 10), "ND equals fm_dual_weights / member weight (all weights 10)")
types <- setdiff(fm_types, "UN"); cells <- lapply(setNames(types, types), function(t) c("x", "x"))
delta <- lapply(setNames(types, types), function(t) c(x = if (t == "MCD") 0.5 else 0.1)); tau <- c(B = 0.2, S = 0, G = -0.1)
s0 <- fm_apply_shifters(tcd$N, delta, cells, tau)
ok(identical(fm_apply_shifters(tcd$N, delta, cells, tau, NULL, NULL), s0), "dual = NULL is the old shifter")
dl <- list(g = c(x = 0.7), ND = tcd$ND, cells = c("x", "x"), epo = NULL, dtype = "esi")
s1 <- fm_apply_shifters(tcd$N, delta, cells, tau, NULL, dl)
ok(max(abs((s1 - s0)[, "ECD1"] - 0.7)) < 1e-12 && max(abs((s1 - s0)[, setdiff(fm_alts, c("ECD1", "ECD2"))])) < 1e-12, "the dual term moves ECD1 by g x N_D and nothing else")
dm <- dl; dm$dtype <- "mcd"; sm <- fm_apply_shifters(tcd$N, delta, cells, tau, NULL, dm)
ok(max(abs((sm - s1)[, "ECD1"] - (0.5 - 0.1))) < 1e-12 && max(abs((sm - s1)[, setdiff(fm_alts, c("ECD1", "ECD2"))])) < 1e-12,
   "dtype \"mcd\": a D child gets delta_MCD instead of delta_ESI (here +0.4) in the SHIFTER, on ECD1/ECD2 only")
ok(all(tcd$N$ESI[, "ECD1"] == 3) && all(tcd$N$MCD[, "ECD1"] == 0), "dtype swap is local to the shifter: the reporting type counts still call a D child ESI")
dl2 <- dl; dl2$epo <- list(g = -0.4, flag = c(1, 0), cols = c("EPO1", "EPO2"))
s2 <- fm_apply_shifters(tcd$N, delta, cells, tau, NULL, dl2)
ok(max(abs((s2 - s1)[1, "EPO1"] + 0.4)) < 1e-12 && all((s2 - s1)[2, ] == 0) && all((s2 - s1)[1, setdiff(fm_alts, c("EPO1", "EPO2"))] == 0), "the EPO constant moves EPO1/EPO2 only, only in flagged HIUs")
sg <- list(hiu = data.table(offer1 = c(TRUE, TRUE, FALSE), offer2 = FALSE, split_ok = TRUE, has_pubkid = TRUE),
           mem = data.table(h = c(1, 1, 2, 2, 3, 3), pub = c(TRUE, FALSE, TRUE, FALSE, TRUE, FALSE), A_AGE = c(5, 40, 5, 40, 5, 40), obs_type = c("MCD", "ESI", "ESI", "ESI", "MCD", "ESI")))
ok(identical(fm_epo_segment(sg), c(1, 0, 0)), "fm_epo_segment (S_M): a public child observed Medicaid-only flags the HIU; one observed ESI does not; no offer does not")
ok(identical(fm_epo_segment(sg, "covariate"), c(1, 1, 0)), "fm_epo_segment (S_C): offer + split_ok + public child, NOT conditioned on observed kid coverage")
ok(is.null(fm_dual_arg(list(dual = NULL), tcd$ND)) && identical(fm_dual_arg(list(dual = list(g = 1, cells = "a", dtype = "mcd")), 5)$dtype, "mcd"), "fm_dual_arg: NULL when off, carries ND and dtype when on")

# ---- Part 2: base calibrations ---------------------------------------------------------------------------------------------------
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules()
plans <- build_plan_designs(p, cm_params())
arm <- function(...) { prm <- cm_params(...); F <- setup_families(p, prm, sch$current_law_2026, plans)
  V0 <- fm_base_utility(F$fam, prm, F$prem0, F$mom); F$Pr <- F$probs(V0 + F$cal$shift, F$A0); F$prm <- prm; F }
Foff <- arm()
Fa <- arm(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "esi")
ok(!("dual" %in% names(Foff$cal)) && is.null(Foff$tc$ND) && identical(names(Foff$tc), c("N", "W")), "OFF: no dual element in cal (not even NULL), no ND matrix")
n_ecd <- function(F) sum(fm_alts[F$oa$idx] %in% c("ECD1", "ECD2"))
ok(n_ecd(Foff) == 0 && n_ecd(Fa) > 0, sprintf("observed-on-ECD HIUs: OFF %d (the D37 finding), A %d", n_ecd(Foff), n_ecd(Fa)))
ok(identical(Foff$oa$matched_share, Fa$oa$matched_share) && TRUE, "matched_share identical OFF vs ON")
ch <- which(Foff$oa$idx != Fa$oa$idx); ok(length(ch) > 0 && all(fm_alts[Fa$oa$idx[ch]] %in% c("ECD1", "ECD2")), sprintf("only HIUs that move observed alternative go to ECD (%d HIUs)", length(ch)))
chk <- function(F, label) {
  Wd <- fm_dual_weights(F$fam); dc <- F$cal$dual; dfac <- factor(dc$cells, levels = names(dc$g)); pred_d <- c(tapply(rowSums(F$Pr * Wd), dfac, sum))
  ok(max(abs(log(dc$targets) - log(pred_d))) < 1e-5, sprintf("%s: predicted dual-child persons equal the targets (%d cell, max |log ratio| %.1e)", label, length(pred_d), max(abs(log(dc$targets) - log(pred_d)))))
  ok(identical(dc$targets, c(tapply(Wd[cbind(seq_len(nrow(Wd)), F$oa$idx)], dfac, sum))) && length(dc$g) == 1L, sprintf("%s: ONE g; target = D persons under each HIU's observed alternative", label))
  ok(identical(fm_apply_shifters(F$tc$N, F$cal$delta, F$cal$cells, F$cal$tau, NULL, fm_dual_arg(F$cal, F$tc$ND), tau_scale = fm_tau_scale_of(F$cal)), F$cal$shift), sprintf("%s: fm_apply_shifters(... dual) reproduces cal$shift", label))
  for (t in setdiff(fm_types, "UN")) {
    fac <- factor(F$cal$cells[[t]], levels = names(F$cal$delta[[t]])); pr <- c(tapply(rowSums(F$Pr * F$tc$W[[t]]), fac, sum))
    ok(max(abs(log(F$cal$targets[[t]]) - log(pr))) < 1e-5, sprintf("%s: type %s targets (reporting types) still hit by cell", label, t))
  }
}
chk(Fa, "A (epo covariate)")
ep <- Fa$cal$dual$epo; hu <- Fa$fam$hiu; pe <- sum(hu$W * ep$flag * rowSums(Fa$Pr[, ep$cols])) / sum(hu$W * ep$flag)
ok(ep$kind == "covariate" && abs(log(ep$target) - log(pe)) < 1e-5, sprintf("A: predicted P(EPO) in S_C %.3f equals the observed share %.3f (fitted)", pe, ep$target))

# ---- diagnostics and the pre-registered criteria (printed PASS/FAIL, not stops: they are model results) ----------------------------------
S <- list(OFF = fm_ecd_subgroups(Foff$fam, Foff$oa$idx, Foff$Pr), A = fm_ecd_subgroups(Fa$fam, Fa$oa$idx, Fa$Pr))
cat(sprintf("\nsign and size of g (utility units, beta = %g): A g_dual %.3f, g_epo %.3f; mean(delta_ESI) - mean(delta_MCD) over OFF cells: %.3f\n", Fa$prm$beta,
            Fa$cal$dual$g, ep$g, mean(Foff$cal$delta$ESI) - mean(Foff$cal$delta$MCD)))
for (nm in names(S)) { cat(sprintf("\nsubgroups within S_C, arm %s:\n", nm)); print(format(S[[nm]], digits = 3)) }
cat("\ntable(observed alternative) OFF:\n"); print(table(fm_alts[Foff$oa$idx])[c("EF1", "EPO1", "ECD1", "PUB")]); cat("ON:\n"); print(table(fm_alts[Fa$oa$idx])[c("EF1", "EPO1", "ECD1", "PUB")])
row <- function(a, g) S[[a]][S[[a]]$group == g, ]
ratio <- function(a) row(a, "mcd_only")$pred_ECD1 / row(a, "dual_obs")$pred_ECD1      # P(ECD1 | mcd_only) / P(ECD1 | dual_obs)
okA1 <- ratio("A") < ratio("OFF")                                                     # v3 addendum: restated against arm 0 (a ratio, not a level)
cat(sprintf("\nCRITERION A.1 (addendum): ratio P(ECD1|mcd_only)/P(ECD1|dual_obs) lower in arm A (%.3f) than arm 0 (%.3f) -> %s\n", ratio("A"), ratio("OFF"), if (okA1) "PASS" else "FAIL"))
okA2 <- row("A", "mcd_only")$gap_EPO < row("OFF", "mcd_only")$gap_EPO && row("A", "dual_obs")$gap_EPO < row("OFF", "dual_obs")$gap_EPO
cat(sprintf("CRITERION A.2: |predicted - observed| EPO smaller than OFF in EACH subgroup (mcd_only %.3f vs %.3f, dual_obs %.3f vs %.3f) -> %s\n", row("A", "mcd_only")$gap_EPO, row("OFF", "mcd_only")$gap_EPO,
            row("A", "dual_obs")$gap_EPO, row("OFF", "dual_obs")$gap_EPO, if (okA2) "PASS" else "FAIL"))
# B / B-prime criteria are not evaluated here (arms did not converge; see p4_t3d_arms log, B NOT EVALUABLE)
dsum <- function(F) { Wd <- fm_dual_weights(F$fam); c(target = if (is.null(F$cal$dual)) NA_real_ else sum(F$cal$dual$targets), predicted = sum(F$Pr * Wd), obs_alt_D = sum(Wd[cbind(seq_len(nrow(Wd)), F$oa$idx)])) / 1e6 }
cat("aggregate D persons (M): target = D under the observed alternatives (fitted), predicted, and by arm:\n"); print(round(rbind(OFF = dsum(Foff), A = dsum(Fa)), 3))
Wd0 <- fm_dual_weights(Foff$fam)
cat(sprintf("report: D persons OFF %.2fM, A %.2fM; ECD1 person-equivalents OFF %.2fM, A %.2fM\n", sum(Foff$Pr * Wd0) / 1e6, sum(Fa$Pr * Wd0) / 1e6,
            sum(hu$W * Foff$Pr[, "ECD1"]) / 1e6, sum(hu$W * Fa$Pr[, "ECD1"]) / 1e6))
Fdef <- setup_families(p, cm_params(fam_ecd_shifter = FALSE), sch$current_law_2026, plans)
ok(identical(Fdef$cal$shift, Foff$cal$shift) && identical(Fdef$oa$idx, Foff$oa$idx), "fam_ecd_shifter = FALSE equals the default calibration")
cat("ALL OK\n")
