# =============================================================================
# test_mbi_member.R   (D72: Medicare buy-in under per-member family tier constants, fam_tau_scale = "member")
# R/26_medicare_buyin.R mbi_fam_setup(): a family buy-in variant moves eligible members to the buy-in; their shifter change
# (MF$dshift) counts each moved member as a Marketplace member. Under "member", tau enters tiered columns times the nongroup member
# count (fm_apply_shifters), so the moved members also change the tau term. Checks, on the default base file:
#   1. "hiu" path (s14): MF$dshift is IDENTICAL to the pre-D72 formula (mbi_delta x nB + sum_t n_t (delta_MKT - delta_t)), written
#      out here in the same operation order.
#   2. Coherence, "hiu" and "member": for every buy-in column, dshift - mbi_delta x nB equals the change in fm_apply_shifters()
#      between the variant's member counts (moved members typed MKT) and the base counts (within 1e-9).
#   3. "member": zero take-up reproduces the base: mbi_eval(active = FALSE) and priced-out (P = 1e9) probabilities IDENTICAL to
#      base_eval; and the member tau term is nonzero somewhere (the test is not vacuous).
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_mbi_member.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]
bf <- cm_base_file(root); sched <- applicable_pct_schedules()$current_law_2026

# member counts of type t under column a for the buy-in subset, base and variant (moved members typed MKT)
counts <- function(MF, F) {
  ms <- MF$sub$mem; h <- ms$h; H <- nrow(MF$sub$hiu)
  z <- function() matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  Nb <- Nv <- lapply(stats::setNames(fm_types, fm_types), function(t) z())
  agg <- function(x) c(rowsum(as.numeric(x), h, reorder = TRUE))
  for (a in MBI_VAR_COLS) {
    ty <- fm_member_type(a, fm_member_cover(ms, a)); isB <- MF$isB[[a]]
    for (t in fm_types) { Nb[[t]][, a] <- agg(ty == t); Nv[[t]][, a] <- agg(ty == t & !isB) + if (t == "MKT") agg(isB) else 0 }
  }
  list(Nb = Nb, Nv = Nv)
}
coherence <- function(B, F, label) {
  MF <- B$MF; cal <- F$cal; kk <- MF$kk; seg0 <- cal$segment
  cells <- lapply(cal$cells, function(x) x[kk])
  seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed)[kk], types = names(seg0$d))
  cn <- counts(MF, F); sc <- fm_tau_scale_of(cal)
  dS <- fm_apply_shifters(cn$Nv, cal$delta, cells, cal$tau, seg, NULL, tau_scale = sc) - fm_apply_shifters(cn$Nb, cal$delta, cells, cal$tau, seg, NULL, tau_scale = sc)
  ex <- MF$dshift - B$prm$mbi_delta * MF$nB
  dev <- max(abs(dS[, MBI_VAR_COLS] - ex[, MBI_VAR_COLS]))
  ok(dev < 1e-9, sprintf("%s: dshift - mbi_delta x nB equals the fm_apply_shifters change of the variant counts (max |dev| %.2e)", label, dev))
  invisible(ex)
}

# ---- 1-2. hiu (s14) ----
bc <- calibrate_baseline(readRDS(bf), cm_params("s14"), sched, p_file = bf)
B <- mbi_setup(bc, cm_params("s14", mbi_on = TRUE), sched)
MF <- B$MF; cal <- bc$F$cal; ms <- MF$sub$mem; kk <- MF$kk; seg0 <- cal$segment
vals <- lapply(stats::setNames(fm_types, fm_types), function(t) {
  if (t == "UN") return(numeric(length(kk)))
  v <- unname(cal$delta[[t]][cal$cells[[t]][kk]]); v[is.na(v)] <- 0
  if (!is.null(seg0) && t %in% names(seg0$d)) v <- v + seg0$d[[t]] * as.numeric(seg0$exposed)[kk]
  v })
old <- MF$dshift; old[] <- 0
for (a in MBI_VAR_COLS) {
  ty <- fm_member_type(a, fm_member_cover(ms, a)); isB <- MF$isB[[a]]; agg <- function(x) c(rowsum(as.numeric(x), ms$h, reorder = TRUE))
  old[, a] <- B$prm$mbi_delta * MF$nB[, a]
  for (t in fm_types) { n_t <- agg(isB & ty == t); if (any(n_t > 0)) old[, a] <- old[, a] + n_t * (vals[["MKT"]] - vals[[t]]) }
}
ok(identical(old, MF$dshift), "hiu (s14): dshift IDENTICAL to the pre-D72 formula")
coherence(B, bc$F, "hiu (s14)")
rm(bc, B, MF); invisible(gc())

# ---- 2-3. member ----
pm <- cm_params("s14", fam_tau_scale = "member")
bc <- calibrate_baseline(readRDS(bf), pm, sched, p_file = bf)
ok(identical(fm_tau_scale_of(bc$F$cal), "member"), "member calibration recorded")
B <- mbi_setup(bc, cm_params("s14", fam_tau_scale = "member", mbi_on = TRUE), sched)
ex <- coherence(B, bc$F, "member")
cal <- bc$F$cal; ms <- B$MF$sub$mem
tau_part <- vapply(intersect(MBI_VAR_COLS, names(fm_tier)[!is.na(fm_tier)]), function(a) {
  ty <- fm_member_type(a, fm_member_cover(ms, a)); isB <- B$MF$isB[[a]]
  n <- if (identical(fm_tau_count_type(a), "OFF")) -sum(isB & ty == "OFF") else sum(isB & ty != "MKT"); abs(cal$tau[[fm_tier[[a]]]]) * abs(n) }, numeric(1))
ok(sum(tau_part) > 0, sprintf("member: the tau term is active (moved nongroup-count changes on tiered columns: %d columns)", sum(tau_part > 0)))
e0 <- mbi_eval(B, 1, 0, active = FALSE)
ok(identical(unname(e0$sP[, cm_alts]), unname(bc$base_eval$sP[, cm_alts])) && identical(e0$fP, bc$base_eval$fP), "member, buy-in OFF: probabilities IDENTICAL to base_eval")
e9 <- mbi_eval(B, 1, 1e9, active = TRUE)
ok(identical(unname(e9$sP[, cm_alts]), unname(bc$base_eval$sP[, cm_alts])) && identical(e9$fP, bc$base_eval$fP), "member, priced out (P = 1e9, zero take-up): probabilities IDENTICAL to base")
ok(!inherits(tryCatch(cm_params(fam_tau_scale = "member", mbi_on = TRUE), error = function(e) e), "error"), "member with mbi_on is accepted (refusal lifted)")
cat(sprintf("ALL PASS test_mbi_member (%.0f s)\n", proc.time()[["elapsed"]] - t0))
