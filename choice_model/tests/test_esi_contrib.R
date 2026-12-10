# =============================================================================
# test_esi_contrib.R   (NewPath Phase 4, T2b; R/18_esi_contrib.R, data choice_model/data/kff_ehbs_2025_esi_contrib.csv)
# Part 1: pure function checks (no data). Part 2: build_singles() / build_families() on the real person file (no calibration, NO coverage
# outcome is computed or printed): flat bit-identity of the flat mode with the default, per-offer columns, employer + worker == total,
# family Small worker share > Large, seed reproducibility, offer-1 / offer-2 columns, firewall definition.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_esi_contrib.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }

# ---- Part 1 ---------------------------------------------------------------------------------------------------------------------
prm0 <- cm_params()
ok(identical(prm0$esi_contrib_mode, "flat") && prm0$esi_prem_growth_2026 == 1.06 && identical(prm0$esi_contrib_seed, 20261129L), "defaults: mode flat, growth 1.06, seed 20261129")
ok(errs(cm_params(esi_contrib_mode = "bogus")) && errs(cm_params(esi_prem_growth_2026 = 0)), "bad mode and non-positive growth are errors")
kff <- cm_esi_kff_table(prm0); mn <- cm_esi_means(kff)
pub <- kff[item == "employer_published"]
ok(all(mn$total - mn$worker - pub[match(paste(mn$firm_class, mn$tier), paste(firm_class, tier)), value] %in% c(0, 1)), "CSV: Fig 6.7 employer = total - worker within $1 rounding")
ok(isTRUE(all.equal(mn[firm_class == "Small" & tier == "family", worker] / mn[firm_class == "Small" & tier == "family", total], 8889 / 26054)), "CSV: Small family worker 8,889 of 26,054 (Fig 6.7)")
ok(identical(cm_esi_kff_class(c(1L, 3L, 4L, 5L, 6L, NA, 0L)), c("Small", "Small", "Large", "Large", "Large", "All", "All")), "size map: NOEMP 1-3 Small; 4-6 Large; NA and 0 All")
# bin quantile: mean is pinned to Fig 6.7 (up to the clamp, which is not applied here), monotone in u, within-bin uniform
n <- 4e5; u <- (seq_len(n) - 0.5) / n
for (cl in c("Small", "Large", "All")) for (tr in c("single", "family")) {
  b <- kff[figure == (if (tr == "single") "6.13" else "6.14") & firm_class == cl & item == "bin_share_pct"][order(lo)]
  x <- cm_esi_bin_quantile(u, b$lo, b$hi, b$value, mn[firm_class == cl & tier == tr, worker])
  ok(abs(mean(x) / mn[firm_class == cl & tier == tr, worker] - 1) < 2e-3 && !is.unsorted(x) && min(x) == 0, sprintf("bin quantile %s %s: mean pinned to Fig 6.7, monotone, floor 0", cl, tr))
}
# size_mean: no RNG, exact numbers; employer + worker == total exactly
pm <- cm_params(esi_contrib_mode = "size_mean")
set.seed(7); s0 <- .Random.seed
ct <- cm_esi_contrib(pm, c(1L, 5L, 6L, NA), c(0.1, 0.5, 0.9, 0.3))
ok(identical(.Random.seed, s0), "size_mean uses no RNG")
ok(isTRUE(all.equal(ct$f_ee, c(8889, 6227, 6227, 6850) * 1.06)) && isTRUE(all.equal(ct$s_ee, c(1354, 1468, 1468, 1440) * 1.06)) &&
   isTRUE(all.equal(ct$f_tot, c(26054, 27280, 27280, 26993) * 1.06)), "size_mean: Fig 6.7 means x 1.06 (Small, Large, Large, All)")
ok(all(ct$f_tot - ct$f_ee > 0) && all(ct$s_tot - ct$s_ee > 0), "employer share positive")
pb <- cm_params(esi_contrib_mode = "size_bins")
u1 <- cm_esi_u_of(c(5, 3, 9, 1), 20261129L); u2 <- cm_esi_u_of(c(9, 1, 3, 5, 7), 20261129L)
ok(identical(u1(c(1, 3, 5, 9)), u2(c(1, 3, 5, 9))) == FALSE, "ranks depend on the pid set (documented: draws are over the full person table)")
ok(identical(cm_esi_u_of(c(5, 3, 9, 1), 20261129L)(c(1, 3, 5, 9)), u1(c(1, 3, 5, 9))) && !identical(cm_esi_u_of(c(5, 3, 9, 1), 1L)(c(1, 3, 5, 9)), u1(c(1, 3, 5, 9))), "seed reproducibility: same seed same ranks, other seed other ranks")
ok(errs(cm_esi_contrib(cm_params(), 1L, 0.5), "flat uses the scalars"), "cm_esi_contrib refuses flat")
cb <- cm_esi_contrib(pb, rep(1L, 3), c(0.001, 0.5, 0.999999))
ok(all(cb$f_ee <= cb$f_tot + 1e-9) && all(cb$f_ee >= 0) && cb$s_ee[1] == 0, "size_bins: clamped to [0, total]; lowest rank pays $0 on the single scale")
ok(cb$f_ee[1] < cb$f_ee[2] && cb$f_ee[2] < cb$f_ee[3] && cb$s_ee[1] < cb$s_ee[2] && cb$s_ee[2] < cb$s_ee[3], "size_bins: one common rank orders both tiers")
# guards
inp_ok <- tryCatch({ proj_hom_static_ok(list(prm = pm, prm26 = pm, ix = list(r = 1))) }, error = function(e) conditionMessage(e))
ok(any(grepl("esi_contrib_mode", inp_ok, fixed = TRUE)), "fast projection guard names esi_contrib_mode when it is not flat")

# ---- Part 2: real person file ----------------------------------------------------------------------------------------------------
root <- normalizePath("."); p <- readRDS(cm_base_file(root))
small <- p[seq_len(10L)]
ratio <- unique(small[, .(year = 2027L, g = pmin(A_AGE %/% 5L, 17L), A_SEX, ratio = 1)])
scaled <- proj_inputs(small, pm, applicable_pct_schedules(),
                      data.table(year = 2027L, r = 1.2, a = 1, k = 1), list(ratio = ratio))
next_ct <- cm_esi_contrib(scaled$prm, c(1L, 5L, 6L, NA), c(0.1, 0.5, 0.9, 0.3))
ok(isTRUE(all.equal(next_ct, lapply(ct, function(x) 1.2 * x), tolerance = 1e-12)),
   "projected size-specific contributions and total premiums scale by the premium index")

bs <- function(prm) { S <- build_singles(p, prm); F <- build_families(p, prm); list(d = S$d, hiu = F$hiu, mem = F$mem) }
A <- bs(prm0); B <- bs(cm_params(esi_contrib_mode = "flat"))
ok(identical(A$d, B$d) && identical(A$hiu, B$hiu), "flat explicit == default: singles and family HIU tables identical")
ok(!any(grepl("^esi_(tot|ee|er)_", c(names(A$d), names(A$hiu)))), "flat attaches no esi_* columns")
M <- bs(pm)
ok(all(c("esi_tot_s", "esi_ee_s", "esi_er_s") %in% names(M$d)) && all(c(outer(c("tot", "ee", "er"), c("s1", "f1", "s2", "f2"), function(a, b) paste0("esi_", a, "_", b))) %in% names(M$hiu)), "size_mean attaches the singles and the offer-1 / offer-2 columns")
ok(max(abs(M$d$esi_tot_s - M$d$esi_ee_s - M$d$esi_er_s)) < 1e-9 && all(M$d$esi_er_s >= 0), "singles: employer + worker == total, employer >= 0")
for (k in 1:2) for (tr in c("s", "f")) {
  nm <- function(x) M$hiu[[paste0("esi_", x, "_", tr, k)]]
  ok(max(abs(nm("tot") - nm("ee") - nm("er"))) < 1e-9, sprintf("families offer %d tier %s: employer + worker == total", k, tr))
  ok(all(nm("tot")[!M$hiu[[paste0("offer", k)]]] == 0), sprintf("families offer %d tier %s: zero where no offer", k, tr))
}
# size class of each offer holder: Small holders pay more family-tier worker dollars than Large holders, in dollars and in share
sz1 <- cm_esi_kff_class(M$mem$NOEMP[match(M$hiu$pid1, M$mem$pid)])
w <- M$hiu$W; o1 <- M$hiu$offer1
sh <- function(cl) { i <- o1 & sz1 == cl; sum(w[i] * M$hiu$esi_ee_f1[i]) / sum(w[i] * M$hiu$esi_tot_f1[i]) }
ok(sh("Small") > sh("Large") + 0.05, sprintf("family tier worker share: Small %.3f > Large %.3f", sh("Small"), sh("Large")))
ok(all(M$hiu$esi_ee_f1[o1 & sz1 == "Small"] == 8889 * 1.06) && all(M$hiu$esi_ee_f1[o1 & sz1 == "Large"] == 6227 * 1.06), "size_mean family offer 1 equals the Fig 6.7 Small and Large means x 1.06")
# offers 1 and 2 are taken from each holder's own firm
two <- which(M$hiu$offer1 & M$hiu$offer2)
sz2 <- cm_esi_kff_class(M$mem$NOEMP[match(M$hiu$pid2, M$mem$pid)])
diff_sz <- two[sz1[two] != sz2[two]]
ok(length(two) > 0 && length(diff_sz) > 0 && all(M$hiu$esi_ee_f1[diff_sz] != M$hiu$esi_ee_f2[diff_sz]), sprintf("two-offer HIUs with offers at different size classes carry different offer-1 and offer-2 values (%d of %d)", length(diff_sz), length(two)))
# firewall definition, from the stored columns
cut <- M$hiu$magi_proj; cut <- pmax(cut, 0) * pm$affordability_pct / 100
ok(identical(M$hiu$affordable_family, (M$hiu$offer1 & M$hiu$esi_ee_f1 <= cut) | (M$hiu$offer2 & M$hiu$esi_ee_f2 <= cut)), "affordable_family == (offer1 & ee_fam1 <= cut) | (offer2 & ee_fam2 <= cut)")
ok(identical(M$hiu$self_aff1, M$hiu$offer1 & M$hiu$esi_ee_s1 <= cut) && identical(M$hiu$self_aff2, M$hiu$offer2 & M$hiu$esi_ee_s2 <= cut), "self_aff1 / self_aff2 use the single-tier contribution of their own offer")
ok(identical(M$d$affordable_esi, M$d$elig_esi & M$d$esi_ee_s <= pm$affordability_pct / 100 * pmax(M$d$magi_proj, 0)), "singles firewall uses the worker's own contribution")
ok(isTRUE(all.equal(M$d$esi_cost_post, M$d$esi_ee_s * (1 - M$d$mtr))), "singles utility cost uses the worker's own contribution")
# seed reproducibility on the real file, and size_bins differs from size_mean only through the worker draw
G1 <- bs(pb); G2 <- bs(pb); G3 <- bs(cm_params(esi_contrib_mode = "size_bins", esi_contrib_seed = 99L))
ok(identical(G1$d, G2$d) && identical(G1$hiu, G2$hiu), "size_bins reproducible: two builds identical")
ok(!identical(G1$d$esi_ee_s, G3$d$esi_ee_s), "size_bins: another seed changes the draws")
ok(identical(G1$d$esi_tot_s, M$d$esi_tot_s) && identical(G1$hiu$esi_tot_f1, M$hiu$esi_tot_f1), "totals do not depend on the mode (size_bins == size_mean)")
ok(all(G1$d$esi_ee_s <= G1$d$esi_tot_s + 1e-9) && all(G1$hiu$esi_ee_f1 <= G1$hiu$esi_tot_f1 + 1e-9) && all(G1$d$esi_er_s >= 0), "size_bins: worker <= total, employer >= 0")
# the SAME worker has the same rank on both tiers: both quantile functions are monotone in one u, so sorting holders by the single-tier
# draw never leaves a family-tier draw below an earlier one, except inside ties of the single draw (the $0 point mass, the clamp)
sm <- o1 & sz1 == "Small"
dd <- data.table(s = G1$hiu$esi_ee_s1[sm], f = G1$hiu$esi_ee_f1[sm])[, .(fmin = min(f), fmax = max(f)), by = s][order(s)]
ok(all(dd$fmin[-1] >= dd$fmax[-nrow(dd)] - 1e-9), "size_bins: one common rank per pid across tiers (family draw is monotone in the single draw, ties aside)")
cat("\nALL PASSED\n")
