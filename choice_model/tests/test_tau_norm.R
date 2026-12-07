# =============================================================================
# test_tau_norm.R   (Step 2b consensus item 4: tier-offset normalization and family tau scaling; default OFF)
# Switches: cm_params(tau_norm = "S" | "B" | "sum0", fam_tau_scale = "hiu" | "member").
#   D72 (2026-12-06): the default preset d72 has fam_tau_scale "member"; s14 (frozen) keeps "hiu". The live checks below run on
#   s14 explicitly (the "hiu" path), as before D72.
#   1. Defaults: tau_norm "S"; fam_tau_scale "member" in d72 / p4 and "hiu" in s14 / p2 / p4s14; cm_tau_normalize() under "S" is the old expression
#      tau - tau[["S"]] (identical); fm_apply_shifters() default equals tau_scale = "hiu" (identical).
#   2. Validation: unknown values refused. (fam_tau_scale = "member" with mbi_on = TRUE is accepted since D72: tests/test_mbi_member.R.)
#   3. Singles algebra: moving a constant c from tau to the MKT and OFF deltas leaves the singles shifter matrix unchanged
#      (within 1e-8), so tau_norm is a pure normalization for singles. Live (default base file, s14): singles calibrated
#      under S, B, sum0 satisfy their normalization and give the same base probabilities (within 1e-6: calibration
#      tolerance is a log ratio of 1e-7, so the three fixed points agree to that order, not to 1e-8).
#   4. Families "member": calibrates, records cal$tau_scale, and fm_apply_shifters(..., "member") reproduces cal$shift;
#      the default calibration has no tau_scale element.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_tau_norm.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]

# ---- 1. Defaults ----
ok(identical(cm_params()$tau_norm, "S") && identical(cm_params()$fam_tau_scale, "member"), "default (d72): tau_norm \"S\", fam_tau_scale \"member\"")
ok(identical(cm_params("p4")$fam_tau_scale, "member") && identical(cm_params("p4s14")$fam_tau_scale, "hiu") && identical(cm_params("p2")$fam_tau_scale, "hiu"),
   "p4 \"member\"; p4s14 and p2 \"hiu\"")
prm <- cm_params("s14")
ok(identical(prm$tau_norm, "S") && identical(prm$fam_tau_scale, "hiu"), "s14 (frozen): tau_norm \"S\", fam_tau_scale \"hiu\"")
set.seed(20261206)
for (i in 1:20) {
  tau <- stats::setNames(stats::rnorm(3, 0, 1000), c("B", "S", "G"))
  if (!identical(cm_tau_normalize(tau, prm), tau - tau[["S"]])) stop("FAIL: default normalization differs from tau - tau[[\"S\"]]", call. = FALSE)
}
cat("PASS: default cm_tau_normalize() identical to tau - tau[[\"S\"]] (20 random vectors)\n")
ok(identical(cm_tau_normalize(c(B = 1, S = 2, G = 3), list(tier_share_target = prm$tier_share_target)), c(B = -1, S = 0, G = 1)),
   "missing tau_norm field (old cm_params objects) behaves as \"S\"")
tb <- cm_tau_normalize(c(B = 5, S = 2, G = -3), cm_params("s14", tau_norm = "B")); ok(tb[["B"]] == 0 && isTRUE(all.equal(unname(tb), c(0, -3, -8))), "tau_norm \"B\": bronze 0")
ts <- cm_tau_normalize(c(B = 5, S = 2, G = -3), cm_params("s14", tau_norm = "sum0")); ok(abs(sum(prm$tier_share_target * ts)) < 1e-12, "tau_norm \"sum0\": share-weighted sum 0")

# ---- 2. Validation ----
ok(inherits(tryCatch(cm_params(tau_norm = "G"), error = function(e) e), "error"), "tau_norm \"G\" refused")
ok(inherits(tryCatch(cm_params(fam_tau_scale = "person"), error = function(e) e), "error"), "fam_tau_scale \"person\" refused")
ok(!inherits(tryCatch(cm_params(fam_tau_scale = "member", mbi_on = TRUE), error = function(e) e), "error"), "fam_tau_scale \"member\" with mbi_on accepted (D72)")

# ---- 3-4. Live (default base file, s14) ----
p <- readRDS(cm_base_file(root)); sched <- applicable_pct_schedules()$current_law_2026
plans <- build_plan_designs(p, prm)
S0 <- setup_singles(p, prm, sched, plans)

# algebra: c moved from tau to the MKT and OFF deltas
cst <- 123.456
dl <- S0$cal$delta; for (g in c("MKT", "OFF")) dl[[g]] <- dl[[g]] - cst
Sh0 <- cm_shift_matrix(S0$d, S0$cal$cells, S0$cal$delta, S0$cal$tau)
Sh1 <- cm_shift_matrix(S0$d, S0$cal$cells, dl, S0$cal$tau + cst)
ok(max(abs(Sh0 - Sh1)) < 1e-8, sprintf("singles: tau + c with MKT/OFF delta - c leaves the shifter matrix unchanged (max %.1e)", max(abs(Sh0 - Sh1))))

V0s <- cm_base_utility(S0$d, prm, S0$prem0, S0$mom)
P0 <- cm_predict(S0$d, V0s, S0$A0, S0$cal, prm)
for (nm in c("B", "sum0")) {
  pr <- cm_params("s14", tau_norm = nm)
  S1 <- setup_singles(p, pr, sched, plans)
  tv <- S1$cal$tau
  ok(if (nm == "B") tv[["B"]] == 0 else abs(sum(prm$tier_share_target * tv)) < 1e-9, sprintf("singles calibrated under %s satisfy the normalization", nm))
  P1 <- cm_predict(S1$d, V0s, S1$A0, S1$cal, pr)
  ok(max(abs(P1 - P0)) < 1e-6, sprintf("singles base probabilities under %s match S (max |dP| %.1e)", nm, max(abs(P1 - P0))))
  ok(isTRUE(all.equal(unname(tv - tv[["S"]]), unname(S0$cal$tau), tolerance = 1e-4)), sprintf("singles tau under %s equals the S tau up to a constant", nm))
}

F0 <- setup_families(p, prm, sched, plans)
ok(is.null(F0$cal$tau_scale), "s14 (\"hiu\") family calibration has no tau_scale element")
ok(identical(fm_apply_shifters(F0$tc$N, F0$cal$delta, F0$cal$cells, F0$cal$tau), fm_apply_shifters(F0$tc$N, F0$cal$delta, F0$cal$cells, F0$cal$tau, tau_scale = "hiu")),
   "fm_apply_shifters() default identical to tau_scale = \"hiu\"")
pm <- cm_params("s14", fam_tau_scale = "member")
F1 <- setup_families(p, pm, sched, plans)
ok(identical(F1$cal$tau_scale, "member") && identical(fm_tau_scale_of(F1$cal), "member"), "member calibration records cal$tau_scale")
ok(identical(fm_apply_shifters(F1$tc$N, F1$cal$delta, F1$cal$cells, F1$cal$tau, tau_scale = fm_tau_scale_of(F1$cal)), F1$cal$shift),
   "fm_apply_shifters(member) reproduces the calibrated family shift matrix")
cat(sprintf("  family tau: hiu B %.1f G %.1f | member B %.1f G %.1f (per member)\n", F0$cal$tau[["B"]], F0$cal$tau[["G"]], F1$cal$tau[["B"]], F1$cal$tau[["G"]]))
cat(sprintf("ALL PASS test_tau_norm (%.0f s)\n", proc.time()[["elapsed"]] - t0))
