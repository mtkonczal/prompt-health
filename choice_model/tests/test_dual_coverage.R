# test_dual_coverage.R: children covered by both an employer plan and Medicaid: how they are counted, how ties are broken, and whether calibration hits their targets.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_dual_coverage.R
source("choice_model/tests/helpers.R")

# ---- Part 1a: params ------------------------------------------------------------------------------------------------------------
p0 <- cm_params(fam_ecd_shifter = FALSE)
ok(isTRUE(cm_params(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "mcd", regularize_shifters = FALSE)$fam_ecd_shifter) && errs(cm_params(fam_ecd_dtype = "mcd", regularize_shifters = TRUE)), "valid fam_ecd_* values are accepted")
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

# ---- Part 2: the model's own baseline, and the same baseline without the separate shifter for children with both kinds of coverage ----
bc <- base_2026(); p <- readRDS(bc$p_file); F1 <- bc$F; P1 <- bc$base_eval$fP
F0 <- setup_families(p, cm_params(fam_ecd_shifter = FALSE), applicable_pct_schedules()$current_law_2026, bc$plans)
ok(!("dual" %in% names(F0$cal)) && is.null(F0$tc$ND), "off: no dual shifter and no count of dual children")
n_ecd <- function(F) sum(fm_alts[F$oa$idx] %in% c("ECD1", "ECD2"))
moved <- which(F0$oa$idx != F1$oa$idx)
ok(n_ecd(F0) == 0 && n_ecd(F1) > 0 && length(moved) > 0 && all(fm_alts[F1$oa$idx[moved]] %in% c("ECD1", "ECD2")), sprintf("on: %d families are observed with a child on both; no other family's observed choice changes", n_ecd(F1)))
ok(identical(F0$oa$matched_share, F1$oa$matched_share), "the share of families matched to an observed choice doesn't change")
# Every coverage group, cell by cell, against the condition in docs/methods.md, worked out here from the raw weights. Cells with an effective sample of 100
# or more hit their target. Smaller cells stop short of it: log(target / predicted) = penalty x (shifter - weighted mean of the income band's other cells).
check_fit <- function(F, P, label) {
  c1 <- F$cal; exact <- 0L; shrunk <- 0L
  for (t in names(c1$targets)) {
    k <- names(c1$delta[[t]]); cell <- factor(c1$cells[[t]], levels = k); d <- unname(c1$delta[[t]])
    obs <- F$tc$W[[t]][cbind(seq_len(nrow(P)), F$oa$idx)]
    tgt <- c(tapply(obs, cell, sum)); n_eff <- tgt^2 / c(tapply(obs^2, cell, sum)); miss <- unname(log(tgt) - log(c(tapply(rowSums(P * F$tc$W[[t]]), cell, sum))))
    penalty <- unname(0.1 * pmax(100 / pmax(n_eff, 1) - 1, 0)); band <- sub("[|].*", "", k)
    if (t == "MCD_rep") { penalty <- pmax(penalty, 0.005); center <- rep(0, length(k)) } else center <- vapply(seq_along(k), function(i) {
      o <- setdiff(which(band == band[i]), i); if (!length(o)) o <- setdiff(seq_along(k), i); sum(tgt[o] * d[o]) / sum(tgt[o]) }, 0)
    g <- max(abs(miss - penalty * (d - center))); e <- penalty == 0; exact <- exact + sum(e); shrunk <- shrunk + sum(!e)
    ok(identical(unname(c1$targets[[t]]), unname(tgt)) && g < 1e-5 && all(abs(miss[e]) < 1e-5), sprintf("%s: %s solves its condition in all %d cells, %d of them exactly on target (gap %.1e)", label, t, length(k), sum(e), g))
  }
  ok(exact >= 20 && shrunk > 0, sprintf("%s: %d cells on target and %d shrunk, so both cases are tested", label, exact, shrunk))
  dc <- c1$dual; W <- fm_dual_weights(F$fam); cell <- factor(dc$cells, levels = names(dc$g)); fitted <- c(tapply(rowSums(P * W), cell, sum))
  ok(length(dc$g) == 1L && identical(dc$targets, c(tapply(W[cbind(seq_len(nrow(W)), F$oa$idx)], cell, sum))), sprintf("%s: one dual shifter, and its target is the number of such children observed", label))
  ok(max(abs(log(dc$targets) - log(fitted))) < 1e-5, sprintf("%s: the dual target is hit (%.2fM children)", label, sum(fitted) / 1e6))
  s <- c1$segment; seg <- if (is.null(s)) NULL else list(d = s$d, ex_num = as.numeric(s$exposed), types = names(s$d))
  ok(identical(fm_apply_shifters(F$tc$N, c1$delta, c1$cells, c1$tau, seg, fm_dual_arg(c1, F$tc$ND), tau_scale = fm_tau_scale_of(c1)), c1$shift), sprintf("%s: the shifter matrix is exactly the sum of its parts", label))
}
check_fit(F1, P1, "baseline")

# ---- Part 3: the optional setting that also fits the share of families with everyone on the employer plan ----
prm_e <- cm_params(fam_ecd_epo = "covariate"); Fe <- setup_families(p, prm_e, applicable_pct_schedules()$current_law_2026, bc$plans)
Pe <- Fe$probs(fm_base_utility(Fe$fam, prm_e, Fe$prem0, Fe$mom) + Fe$cal$shift, Fe$A0)
check_fit(Fe, Pe, "with the covariate")
ep <- Fe$cal$dual$epo; hw <- Fe$fam$hiu$W * ep$flag; pe <- sum(hw * rowSums(Pe[, ep$cols])) / sum(hw)
ok(ep$kind == "covariate" && abs(log(ep$target) - log(pe)) < 1e-5, sprintf("the predicted share %.3f equals the observed share %.3f", pe, ep$target))
cat("ALL OK\n")
