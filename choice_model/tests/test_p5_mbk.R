# =============================================================================
# DRAFT test (parse-checked only, NEVER RUN) for mBk stage A (R/21_kids_family_alt.R + the patch in apply_patch_mbk.py). Design: p5_medikids_design.md v4.
# T1 OFF identity (field FALSE = no F$k, same state), T3 k variant unavailable = bit-identical to OFF, T4 probabilities sum to 1 / zero where unavailable,
# T5 persons conserved, P1 probability invariant (base probabilities reproduced), P2 equal-utility diagnostic, refusals. No policy coverage outcome is printed.
# Header TODO when moved to tests/: record measured wall time here.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_mbk.R
# =============================================================================
.t_start <- proc.time()[["elapsed"]]
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
cat("calibrating the base (one time)...\n")
bc <- calibrate_baseline(p, prm, cl, p_file = bf); prm <- bc$prm; sched <- bc$sched_base
mod <- p5_medikids(credit = "enrolled_only")

# ---- refusals and validation (before any heavy work) ----
ok(errs(build_scenario_state(bc, mod, mk_family_alt = "yes"), "mk_family_alt must be"), "mk_family_alt must be TRUE or FALSE")
ok(errs(build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_lambda = 0), "mk_lambda"), "mk_lambda must be in (0, 1]")
ok(errs(build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_lambda = 1), "must not exceed mu") && errs(build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_lambda = 0.5 + 1e-6), "must not exceed mu"),
   "mk_lambda above mu of the nest (0.5) stops: lambda_rel = lambda / mu must be <= 1 (nested-logit consistency)")
# generalized validation: mu is read for EVERY nest with positive alpha, not only the own nest. Lower mu of the PUB nest (which the m*/o* columns also load on) below the own-nest mu: the old own-nest check would pass lambda = 0.4, the generalized one must stop.
ok(any(bc$F$alpha[FM_ALTS_K, "PUB"] > 0) && any(bc$F$alpha[FM_ALTS_K, "UN"] > 0), "the composite columns carry positive alpha on the PUB and UN nests (so those nests are read)")
bc_mu <- bc; bc_mu$prm$mu_family[["PUB"]] <- 0.3
ok(errs(build_scenario_state(bc_mu, mod, mk_family_alt = TRUE, mk_lambda = 0.4), "PUB"), "validation reads mu of every allocated nest: lambda 0.4 stops when mu_PUB = 0.3 although mu_MKT = mu_OFF = 0.5")
ok(errs(build_scenario_state(bc, mod, mk_family_alt = TRUE, alpha_rule = "scenario"), "alpha_rule"), "mk_family_alt refuses alpha_rule = scenario")
ok(errs(build_scenario_state(bc, mod, mk_family_alt = TRUE, displaced_income = list(rule = "cps_runrate")), "displaced_income"), "mk_family_alt refuses displaced_income != none")
# Step 6 G5 registered the mBk offer evaluator (R/21, test_medikids_v02.R); the stage-B refusal now holds only without that entry.
mbk_e <- as.list(eo_composite_get("mbk"))[c("s_on", "f_on", "mix_on", "s_eval", "f_eval", "mix", "gain_universe")]; eo_unregister_composite("mbk")
ok(errs(score_policy(bc, list(sched_scen = cl, elig_modifier = mod, mk_family_alt = TRUE, offers = list(mode = "perm"))), "offer response"), "without the G5 mbk entry, score_policy refuses mk_family_alt with offers")
do.call(eo_register_composite, c(list(name = "mbk"), mbk_e))
ok(errs(build_scenario_state(bc, p5_kids_all(), mk_family_alt = TRUE), "mk_new"), "mk_family_alt needs the mk_new column (p5_medikids modifier)")

# ---- T1: OFF identity ----
invisible(gc(reset = TRUE)); t_off <- system.time(ss_off <- build_scenario_state(bc, mod))[["elapsed"]]; g_off <- gc(); ss_off2 <- build_scenario_state(bc, mod, mk_family_alt = FALSE)
ok(is.null(ss_off$F$k) && is.null(ss_off2$F$k) && identical(ss_off$F$cal$shift, ss_off2$F$cal$shift) && identical(ss_off$F$tc, ss_off2$F$tc), "T1: field FALSE (explicit or absent) gives no F$k and the identical state")
e_off <- eval_both(ss_off$S, ss_off$F, prm, sched, 1)
ok(is.null(e_off$fk) && !"fk" %in% names(e_off), "T1: eval_both returns no fk element when mBk is off")

# ---- state with mBk on ----
invisible(gc(reset = TRUE)); t_on <- system.time(ss_on <- build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_lambda = 0.1))[["elapsed"]]; g_on <- gc()
cat(sprintf("     state build: OFF %.1f s, max R memory used %.0f MB; ON %.1f s (fam_k step %.1f s), max R memory used %.0f MB; object.size(F$k) %.0f MB\n", t_off, g_off[nrow(g_off), 7] + g_off[1, 7], t_on, ss_on$timing_s$fam_k, g_on[nrow(g_on), 7] + g_on[1, 7], as.numeric(object.size(ss_on$F$k)) / 1e6))
K <- ss_on$F$k
ok(!is.null(K) && length(K$kk) > 0 && identical(ss_on$F$cal$shift, ss_off$F$cal$shift), sprintf("state: F$k built for %d k-eligible HIUs; the scenario shifter matrix is unchanged", length(K$kk)))
F1 <- ss_on$F
fam_inputs <- function(F, phi) {       # the same prelude as eval_both
  fp <- fm_premiums(F$fam, prm, sched, factor = phi)
  fA <- fm_availability(F$fam, prm, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  list(fp = fp, fA = fA, fV = fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift)
}
inp <- fam_inputs(F1, 1)
kk <- K$kk; nK <- length(kk); cols <- FM_ALTS_K

# ---- T3: the k variant unavailable everywhere = bit-identical to the OFF inputs ----
c3 <- p5_k_compose(F1, inp$fV, inp$fA, prm, sched, 1, mask_K = matrix(TRUE, nK, length(cols)))
ok(identical(c3$V, inp$fV) && identical(c3$A, inp$fA) && all(c3$Pi == 0), "T3: k variant unavailable gives bit-identical V and availability (pi = 0)")

# ---- T4: probabilities ----
c4 <- p5_k_compose(F1, inp$fV, inp$fA, prm, sched, 1)
P4 <- F1$probs(c4$V, c4$A)
ok(max(abs(rowSums(P4) - 1)) < 1e-10 && all(P4[!c4$A] == 0), "T4: probabilities sum to 1 and are zero where unavailable (composite path)")
ok(all(c4$Pi >= 0 & c4$Pi <= 1) && sum(c4$Pi[kk, cols] > 0) > 0, "T4: pi in [0, 1] and positive somewhere (non-vacuous)")
cat(sprintf("     k-eligible HIUs %d; HIUs with the observed alternative forced to the k variant %d\n", nK, c4$n_forced_k))

# ---- T5: persons conserved through the premium-weighted evaluation ----
e_on <- eval_both(ss_on$S, ss_on$F, prm, sched, 1)
ok(!is.null(e_on$fk) && abs(sum(e_on$f_enr$predicted) - sum(e_off$f_enr$predicted)) < 1e-6, sprintf("T5: modeled family persons conserved with mBk on (%.6f vs %.6f million)", sum(e_on$f_enr$predicted), sum(e_off$f_enr$predicted)))
ok(abs(sum(e_on$fk$Pk) + sum((e_on$fP * (1 - e_on$fk$Pi))[kk, ]) - sum(e_on$fP[kk, ])) < 1e-9, "T5: k part plus M part of the probability equals the composite probability on k-eligible HIUs")

# ---- P1: with every M variant that involves a newly eligible child unavailable, BASE probabilities are reproduced (HIUs with no employer offer) ----
# the invariant holds only where the newly eligible children are the ONLY pub members: HIUs with an employer offer change meaning (EPO/ECD/SPO/SM*), and HIUs with a
# pre-existing eligible member keep a valid PUB and M cover for that member, which masking the M variant would remove
hk <- K$fam$hiu; nooff <- which(!(hk$offer1 | hk$offer2) & bc$F$fam$hiu$n_pub[K$kk] == 0)
ok(length(nooff) > 0, sprintf("P1: %d k-eligible HIUs without an employer offer and without a pre-existing eligible member (non-vacuous)", length(nooff)))
mskM <- matrix(FALSE, nK, length(cols)); mskM[nooff, ] <- TRUE
fA1 <- inp$fA; fA1[kk[nooff], "PUB"] <- FALSE
c1 <- p5_k_compose(F1, inp$fV, fA1, prm, sched, 1, mask_M = mskM)
P1 <- F1$probs(c1$V, c1$A); be <- bc$base_eval
rows <- kk[nooff]
ok(max(abs(P1[rows, ] - be$fP[rows, ])) < 1e-8, sprintf("P1: the extended path reproduces the base probabilities of every alternative (max abs diff %.2e over %d HIUs)", max(abs(P1[rows, ] - be$fP[rows, ])), length(rows)))

# ---- P2: equal-utility diagnostic: the composite inflation is lambda * ln 2 in index units; compare the share with the column-adding design ----
share <- function(P, rows, cc) { w <- (ss_on$F$fam$hiu$W / ss_on$F$fam$hiu$n_mod)[rows]; sum(w * rowSums(P[rows, cc, drop = FALSE])) / sum(w) }   # weighted mean probability of the group
# Rows where the M and k variants are available in the SAME columns, so the change is the composite inflation and not an availability extension
ce0 <- p5_k_compose(F1, inp$fV, inp$fA, prm, sched, 1, Vk_override = inp$fV[kk, , drop = FALSE])
same_av <- apply(inp$fA[kk, cols, drop = FALSE] == ce0$Ak[, cols, drop = FALSE], 1, all); rows_eq <- kk[same_av]
cat(sprintf("     P2 rows with identical availability of the two variants: %d of %d k-eligible HIUs\n", length(rows_eq), nK))
P0 <- F1$probs(inp$fV, inp$fA); base_share <- share(P0, rows_eq, cols); infl <- numeric(0)
for (lam in c(0.1, 0.5)) {   # the two ends of the pre-registered bracket lambda_rel in {0.2, 1}
  Fl <- F1; Fl$k$lambda <- lam
  ce <- p5_k_compose(Fl, inp$fV, inp$fA, prm, sched, 1, Vk_override = inp$fV[kk, , drop = FALSE])
  both <- which(inp$fA[kk, "mB"] & ce$Ak[, "mB"])
  d <- (ce$V[kk[both], "mB"] - inp$fV[kk[both], "mB"]) * prm$beta
  ok(length(both) > 0 && max(abs(d - lam * log(2))) < 1e-9, sprintf("P2: lambda %.1f: equal utilities give an index inflation of lambda*ln2 = %.4f (%d HIUs)", lam, lam * log(2), length(both)))
  infl[as.character(lam)] <- share(F1$probs(ce$V, ce$A), rows_eq, cols) - base_share
  cat(sprintf("     lambda %.1f on the index scale = %.2f of the nest scale mu_MKT = %.2f; implied within-nest weight factor 2^(lambda/mu) = %.2f (column-adding = 2)\n", lam, lam / prm$mu_family[["MKT"]], prm$mu_family[["MKT"]], 2^(lam / prm$mu_family[["MKT"]])))
}
alpha_x <- rbind(F1$alpha, F1$alpha[cols, , drop = FALSE]); rownames(alpha_x) <- c(rownames(F1$alpha), paste0(cols, "k"))
fVx <- cbind(inp$fV, inp$fV[, cols]); colnames(fVx) <- c(colnames(inp$fV), paste0(cols, "k"))
fAx <- cbind(inp$fA, inp$fA[, cols]); colnames(fAx) <- colnames(fVx); fAx[-rows_eq, paste0(cols, "k")] <- FALSE
Px <- gnl_probs(fVx, fAx, alpha_x, prm$mu_family, prm$beta); infl_cols <- share(Px, rows_eq, c(cols, paste0(cols, "k"))) - base_share
cat(sprintf("     P2 diagnostic (mean probability of the six nongroup columns on those HIUs, equal utilities, change vs one column): composite lambda 0.1: %+.4f; lambda 0.5: %+.4f; column-adding: %+.4f\n", infl[["0.1"]], infl[["0.5"]], infl_cols))
ok(infl[["0.1"]] >= -1e-12 && infl[["0.1"]] < infl[["0.5"]], "P2: the composite inflation is non-negative and smaller at lambda 0.1 than at lambda 0.5")
# lambda = mu is the column-adding equivalent INSIDE a nest of scale mu (weight factor 2^(lambda/mu) = 2); an alternative with weight in the UN nest (mu = 1) is not duplicated exactly, so the match is approximate
ok(abs(infl[["0.5"]] - infl_cols) < 0.1 * abs(infl_cols), sprintf("P2: lambda_rel = 1 (lambda = mu) matches column-adding within 10 percent: composite %+.6f vs duplicate columns %+.6f", infl[["0.5"]], infl_cols))

# ---- availability cross-tab against the BASE A0 (design v8) ----
cx_all <- p5_k_compose(F1, inp$fV, inp$fA, prm, sched, 1)
xt <- p5_k_avail_crosstab(F1, bc, cx_all, inp$fA)
cat("     k-variant availability vs BASE A0 (HIU x nongroup-column cells):\n"); print(xt, row.names = FALSE)
# ---- empty change set: with no newly eligible child's flags actually changed, the k variant's availability equals the base A0 exactly (all six columns) ----
pn <- mod(data.table::copy(p))$pid[mod(data.table::copy(p))$mk_new %in% TRUE]
p_s <- data.table::copy(p); data.table::set(p_s, j = "mk_new", value = p_s$pid %in% utils::head(sort(pn), 2000L)); data.table::set(p_s, j = "ptc_mk_keep", value = p_s$mk_new)   # the as-written credit rule (p5_build_fam_k requires it)
snap0 <- list(medicaid_chip_elig_hisim = p$medicaid_chip_elig_hisim %in% TRUE, medicaid_chip_elig_rules = p$medicaid_chip_elig_rules %in% TRUE)
seg0 <- bc$F$cal$segment; seg_b <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
K0 <- p5_build_fam_k(bc$F$fam, p_s, snap0, bc$F, bc, prm, seg_b, 0.1)
Fb <- bc$F; Fb$k <- K0
fp_b <- fm_premiums(bc$F$fam, prm, sched, factor = 1); Vb <- fm_base_utility(bc$F$fam, prm, fp_b, bc$F$mom) + bc$F$cal$shift
cb <- p5_k_compose(Fb, Vb, bc$F$A0, prm, sched, 1)
ok(length(K0$kk) > 0 && identical(unname(cb$Ak[, FM_ALTS_K]), unname(bc$F$A0[K0$kk, FM_ALTS_K])),
   sprintf("empty change set: k availability equals the base A0 exactly on all six nongroup columns (%d HIUs)", length(K0$kk)))
cat(sprintf("All p5 mBk stage A tests passed. Wall time %.1f min (thread-pinned, one R process).\n", (proc.time()[["elapsed"]] - .t_start) / 60))
