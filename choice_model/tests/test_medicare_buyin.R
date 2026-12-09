# =============================================================================
# test_medicare_buyin.R   (Wave 4; R/26_medicare_buyin.R)
#   1. cm_params(): mbi_* defaults OFF and validated.
#   2. oop_medicare(): hand-checked arithmetic for the three designs.
#   3. mbi_outer_solve(): 2-D convergence (inner uniroot nested in the outer secant) on a synthetic system with a closed-form
#      fixed point, and unraveling detection when no fixed point exists.
#   4. Full data (s14 baseline): OFF identity (no buy-in: singles and family probabilities IDENTICAL to base_cal$base_eval, ACA pool
#      components equal base_cal$b0), inert when priced out, PTC replication equals ledger_ptc_split(), reference ACA root at 1,
#      and a priced-in evaluation that is a valid probability system with positive take-up.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_medicare_buyin.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]
ok(!cm_params(mbi_price_ratio = c(hosp = 2, prof = 1.3, rx = 1))$mbi_source_prices,
   "an explicit Buy-In price ratio overrides the sourced default")

# ---- 1. params ----
p0 <- cm_params("s14")
ok(identical(p0$mbi_on, FALSE) && identical(p0$mbi_cobra_retiree, FALSE) && identical(p0$mbi_ptc_peg, "aca_silver"), "mbi_on, mbi_cobra_retiree default FALSE; mbi_ptc_peg defaults to aca_silver")
ok(inherits(try(cm_params("s14", mbi_design = "nope"), silent = TRUE), "try-error"), "invalid mbi_design rejected")
ok(inherits(try(cm_params("s14", mbi_pool = "nope"), silent = TRUE), "try-error"), "invalid mbi_pool rejected")
ok(inherits(try(cm_params("s14", mbi_ptc_peg = "nope"), silent = TRUE), "try-error"), "invalid mbi_ptc_peg rejected")

# ---- 2. oop_medicare hand checks ----
r <- p0$mbi_price_ratio
toy <- function(A, Bf, Bp, D, oth) list(A_inp = A * r[["hosp"]], B_fac = Bf * r[["hosp"]], B_prof = Bp * r[["prof"]], D_rx = D * r[["rx"]], other = oth)
s1 <- toy(3000, 1000, 2000, 4000, 500)            # Medicare-priced A 3000, B 3000, D 4000
pb <- cm_params("s14", mbi_design = "ffs_bare"); pg <- cm_params("s14", mbi_design = "ffs_medigap"); pm <- cm_params("s14", mbi_design = "ma_integrated")
xb <- oop_medicare(s1, pb); xg <- oop_medicare(s1, pg); xm <- oop_medicare(s1, pm)
oA <- 1736; oB <- 283 + 0.2 * (3000 - 283); oD <- 615 + 0.25 * (4000 - 615)
ok(abs(xb$oop - (oA + oB + oD + 500)) < 1e-8, sprintf("ffs_bare OOP = %.2f", oA + oB + oD + 500))
ok(abs(xb$claims - (10000 - oA - oB - oD)) < 1e-8 && abs(xb$cost - xb$claims * 1.03) < 1e-8, "ffs_bare claims and loaded cost")
ok(abs(xg$oop - (283 + oD + 500)) < 1e-8 && abs(xg$wrap - (oA + oB - 283)) < 1e-8, "ffs_medigap: enrollee pays B deductible + D + other; wrap pays A deductible + B coinsurance")
ok(abs(xg$claims - xb$claims) < 1e-8 && abs(xg$cost - (xg$claims * 1.03 + xg$wrap * 1.15)) < 1e-8, "ffs_medigap Medicare claims equal bare; cost loads the wrap at 15%")
ok(abs(xm$oop - xb$oop) < 1e-8 && abs(xm$cost - xm$claims * 1.09) < 1e-8, "ma_integrated below the MOOP equals FFS cost sharing; MA admin 9%")
s2 <- toy(50000, 10000, 30000, 20000, 0)          # A 50000, B 40000, D 20000: MOOP and Part D cap bind
xm2 <- oop_medicare(s2, pm); xb2 <- oop_medicare(s2, pb)
ok(abs(xm2$oop - (5421 + 2100)) < 1e-8, "ma_integrated: A+B capped at 5,421, D capped at 2,100")
ok(abs(xb2$oop - (1736 + 283 + 0.2 * (40000 - 283) + 2100)) < 1e-8, "ffs_bare: B coinsurance uncapped")
mat <- oop_medicare(lapply(s2, function(v) matrix(v, 2, 3)), pm)
ok(is.matrix(mat$oop) && identical(dim(mat$oop), c(2L, 3L)) && all(abs(mat$oop - xm2$oop) < 1e-8), "oop_medicare keeps matrix shape")

# ---- 3. 2-D convergence on a synthetic system ----
# inner: phi solves phi = 0.9 + 1e-5 P (uniroot); outer: AC(P, phi) = 8000 + 0.3 P + 2000 phi. Fixed point P* = 9800 / 0.68.
inner <- function(P) stats::uniroot(function(phi) 0.9 + 1e-5 * P - phi, c(0, 3), tol = 1e-12)$root
h_syn <- function(P) { ph <- inner(P); list(ac = 8000 + 0.3 * P + 2000 * ph, phi = ph) }
o <- mbi_outer_solve(h_syn, P0 = 12000, tol = 1e-6)
ok(o$converged && abs(o$P - 9800 / 0.68) < 1e-4 && abs(o$state$phi - (0.9 + 1e-5 * 9800 / 0.68)) < 1e-8,
   sprintf("2-D synthetic: P %.4f (exact %.4f) in %d steps", o$P, 9800 / 0.68, nrow(o$path) - 1L))
o2 <- mbi_outer_solve(function(P) list(ac = 1000 + 1.2 * P), P0 = 12000)
ok(!o2$converged && o2$unraveled, "no fixed point (AC slope > 1): flagged unraveled")
# Collapsed-enrollment unraveling (like Cell 06: h > 0 across viable pool, noisy h < 0 only when pool is empty)
o3 <- mbi_outer_solve(function(P) {
  enr <- if (P < 18000) max(5000, 1e6 * exp(-0.0003 * P)) else 50
  ac <- if (P < 18000) P + 1000 else 0.5 * P
  list(ac = ac, pool = c(persons = enr))
}, P0 = 10000)
ok(!o3$converged && o3$unraveled, "empty-pool noise below min_enr is not mistaken for a root: flagged unraveled")
# Discontinuous budget-cliff jump across h = 0 (like Cell 13)
o4 <- mbi_outer_solve(function(P) list(ac = if (P < 11496.6) P + 8.5 else P - 0.8), P0 = 11282)
ok(o4$converged && isTRUE(o4$discontinuous) && abs(o4$P - 11496.6) <= 1.0,
   sprintf("budget-cliff discontinuity: converged at P %.2f (discontinuous = TRUE) in %d steps", o4$P, nrow(o4$path) - 1L))

# ---- 4. full data ----
bf <- cm_base_file(normalizePath("."))
sched <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(bf), p0, sched, p_file = bf)
cat(sprintf("baseline calibrated (%.0f s)\n", proc.time()[["elapsed"]] - t0))
prm <- cm_params("s14", mbi_on = TRUE)
B <- mbi_setup(bc, prm, sched)
cat(sprintf("setup: eligible %.2fM, P_pop $%.0f, singles AV %.3f, family HIUs with an eligible member %d (%.0f s)\n",
            B$eligible_m, B$P_pop, B$av_singles, length(B$MF$kk), proc.time()[["elapsed"]] - t0))
ok(B$eligible_m > 20 && B$eligible_m < 42.2 && B$P_pop > 5000 && B$P_pop < 30000, "eligible persons and P_pop in a sane range")
# every HIU's buy-in variants are distinct coverage patterns (effective plan market/tier + member covers): no duplicated alternative in the GNL.
# Crucially, when nobody has cover "F" in a nongroup column, the effective plan key collapses to "none" (m*/o*) or "esi1"/"esi2" (SM1*/SM2*),
# so this check catches the v1 bug where mB..oG duplicated UN when all non-public members moved to the buy-in.
mh <- B$MF$sub$mem$h
eff_pkey <- function(a, cov_str) {
  has_F <- grepl("F", cov_str, fixed = TRUE)
  base_k <- if (a %in% c("UN", "PUB") || startsWith(a, "m") || startsWith(a, "o")) "none"
            else if (a %in% c("S1", "SPO1") || startsWith(a, "SM1")) "esi1"
            else if (a %in% c("S2", "SPO2") || startsWith(a, "SM2")) "esi2"
            else "esi12"
  ifelse(a %in% MBI_NG & has_F, a, base_k)
}
cov_mat <- sapply(MBI_VAR_COLS, function(a) tapply(B$MF$cov_var[[a]], mh, paste, collapse = ""))
pat <- sapply(seq_along(MBI_VAR_COLS), function(j) paste(eff_pkey(MBI_VAR_COLS[j], cov_mat[, j]), cov_mat[, j]))
dup <- sapply(seq_len(nrow(pat)), function(i) anyDuplicated(pat[i, B$MF$has[i, ]]) > 0)
ok(!any(dup), sprintf("family buy-in variants are distinct patterns in every HIU (%d HIUs)", nrow(pat)))
# Negative check: confirm that the v1 bug (keeping nongroup variants even when no member stays on "F") triggers duplicates here
has_v1_ng <- B$MF$has; has_v1_ng[, MBI_NG] <- B$MF$nB[, MBI_NG] > 0
dup_v1 <- sapply(seq_len(nrow(pat)), function(i) anyDuplicated(pat[i, has_v1_ng[i, ]]) > 0)
ok(any(dup_v1), sprintf("negative check: v1 nongroup-duplicate bug is caught on %d HIUs", sum(dup_v1)))
e0 <- mbi_eval(B, 1, 0, active = FALSE)
ok(identical(unname(e0$sP[, cm_alts]), unname(bc$base_eval$sP[, cm_alts])) && all(e0$sP[, "MBI"] == 0), "OFF: singles probabilities IDENTICAL to base_eval")
ok(identical(e0$fP, bc$base_eval$fP), "OFF: family probabilities IDENTICAL to base_eval")
ok(identical(e0$R, bc$base_eval$R) && abs(e0$Rstd - bc$b0$Rstd) < 1e-15 && abs(e0$L - bc$b0$L) < 1e-15, "OFF: ACA pool R, Rstd, L equal the base (b0)")
e9 <- mbi_eval(B, 1, 1e9, active = TRUE)
ok(identical(unname(e9$sP[, cm_alts]), unname(bc$base_eval$sP[, cm_alts])) && identical(e9$fP, bc$base_eval$fP), "priced out (P = 1e9): probabilities IDENTICAL to base")
liab <- ledger_liability(bc$S, bc$F)
pt <- mbi_ptc(B, e0, liab); lb <- ledger_ptc_split(bc$S, bc$F, bc$prm, bc$V0, sched, bc$factors_base, NULL, liab$s, liab$h)
ok(abs(pt$total_B - lb$total_B) < 1e-9 && abs(pt$revenue_B - lb$revenue_B) < 1e-9, sprintf("PTC replication equals ledger_ptc_split ($%.3fB)", lb$total_B))
ref <- mbi_reference(B)
ok(abs(ref$phi_std - 1) < 1e-6, sprintf("reference ACA root at the base: phi_std %.8f", ref$phi_std))
off <- mbi_solve(B = within(B, prm <- cm_params("s14")), ref = ref)
ok(identical(off$pool_mode, "off") && identical(off$fP, ref$fP), "mbi_on = FALSE: mbi_solve returns the reference unchanged")
e1 <- mbi_eval(B, ref$factors, B$P_pop, active = TRUE)
ok(max(abs(rowSums(e1$sP) - 1)) < 1e-10 && max(abs(rowSums(e1$fP) - 1)) < 1e-10, "priced in: probabilities sum to 1")
ok(e1$pool[["persons"]] > 0 && all(e1$Pi >= 0 & e1$Pi <= 1), sprintf("priced in at P_pop: take-up %.2fM (fw-weighted), AC $%.0f", e1$pool[["persons"]] / 1e6, e1$ac))
cv <- mbi_coverage(B, e1); cv0 <- mbi_coverage(B, e0)
ok(abs(sum(cv$total) - sum(cv0$total)) < 1e-8, "coverage adds up to the same modeled population")
B_peg <- B; B_peg$prm <- cm_params("s14", mbi_on = TRUE, mbi_ptc_peg = "mbi_premium")
e1_peg <- mbi_eval(B_peg, ref$factors, B_peg$P_pop, active = TRUE)
ok(max(abs(rowSums(e1_peg$sP) - 1)) < 1e-10 && max(abs(rowSums(e1_peg$fP) - 1)) < 1e-10, "mbi_premium peg at P_pop: probabilities sum to 1")
cv_peg <- mbi_coverage(B_peg, e1_peg)
ok(abs(sum(cv_peg$total) - sum(cv0$total)) < 1e-8, "mbi_premium peg: coverage adds up to the same modeled population")
idx_s <- B$MS$elig & e1$sp$elig_ptc & bc$S$d$magi_proj > 0 & (bc$S$d$bench_own * ref$factors[["S"]] > B$P_pop)
ok(any(idx_s) && all(e1_peg$ptc_mbi_s[idx_s] <= e1$ptc_mbi_s[idx_s] + 1e-9) && any(e1_peg$ptc_mbi_s[idx_s] < e1$ptc_mbi_s[idx_s] - 100),
   "mbi_premium peg cuts buy-in credit below silver peg for 55-64 singles whose silver benchmark exceeds P_pop")
ok(all(B$P_pop - e1_peg$ptc_mbi_s[idx_s] > 0), "mbi_premium peg: no zero-premium arbitrage for current-law singles with positive MAGI")
ok(all(e1_peg$fv$cred_mbi >= 0 & e1_peg$fv$cred_mbi <= e1_peg$fv$cred + 1e-9), "mbi_premium peg: family cred_mbi within [0, cred]")
B_noptc_a <- B; B_noptc_a$prm <- cm_params("s14", mbi_on = TRUE, mbi_ptc_elig = FALSE, mbi_ptc_peg = "aca_silver")
B_noptc_p <- B; B_noptc_p$prm <- cm_params("s14", mbi_on = TRUE, mbi_ptc_elig = FALSE, mbi_ptc_peg = "mbi_premium")
ea <- mbi_eval(B_noptc_a, ref$factors, B$P_pop, active = TRUE); ep <- mbi_eval(B_noptc_p, ref$factors, B$P_pop, active = TRUE)
ok(identical(ea$sP, ep$sP) && identical(ea$fP, ep$fP), "when mbi_ptc_elig = FALSE, mbi_premium and aca_silver pegs are bit-identical")
cat(sprintf("ALL PASS (%.0f s)\n", proc.time()[["elapsed"]] - t0))
