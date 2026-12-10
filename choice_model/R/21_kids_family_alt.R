# =============================================================================
# R/21_kids_family_alt.R   (MediKids mBk, design p5_medikids_design.md v4; DRAFT, parse-checked only, never run)
# Scenario-only composite alternatives for HIUs with a newly eligible child. Default OFF: nothing here runs unless the scenario field mk_family_alt
# is TRUE, and eval_both / silver_components / p2_family_groups are the old code paths when F$k is NULL.
#
# For a k-eligible HIU, each scenario m{B,S,G} / o{B,S,G} column a is ONE composite of two variants (child covered by Medicaid = the scenario family
# object; child on the family's nongroup plan = fam_k, the scenario person file with the newly eligible children's flags reverted to the BASE):
#   W_M = beta * (V_a^M + shift_a^M), W_k = beta * (V_a^k + shift_a^k)
#   W*  = lambda * log(exp(W_M / lambda) + exp(W_k / lambda)),  pi_a = P(k | a) = 1 / (1 + exp((W_M - W_k) / lambda))
# V* = W* / beta enters gnl_probs in column a. fm_alts, alpha, mu_family and beta are untouched. If only one variant is available the composite is that
# variant EXACTLY (no log-sum). lambda (mk_lambda) is NOT identified and NOT fitted: pre-registered bracket {0.1 headline, 1}.
# Shifters of the k variant: fm_apply_shifters() with the BASE delta / cells / tau / segment on fam_k's type counts (no fitted parameter). The D count is
# zero in the m* / o* columns (cover D exists only in ECD1/ECD2, R/08_family_utility.R:54), so the dual terms of the shifter are zero there and the k
# shift is computed with dual = NULL on the six columns.
# STAGE A (this draft): state, evaluation (premium pool, enrollment, silver pool, coverage groups), refusals. NOT extended (stage B): proj_ptc_full,
# ledger, p2_ptc_own_mkt, p2_ecd_guardrail (ECD columns are not composites, so it is unchanged), 13_projection, 11 evaluators: score_policy REFUSES
# mk_family_alt = TRUE until they are (use build_scenario_state() and eval_both() directly).
# =============================================================================

FM_ALTS_K <- c("mB", "mS", "mG", "oB", "oS", "oG")

# Build F$k for a scenario state. fam = scenario family object; F0 / snap / base_cal = the base calibration and the base eligibility snapshot.
p5_build_fam_k <- function(fam, p_scen, snap, F0, base_cal, prm, seg, lambda, mask_k = FALSE) {
  if (!"mk_new" %in% names(p_scen)) stop("mk_family_alt needs the person column mk_new (set by the p5_medikids() modifier).", call. = FALSE)
  ii <- which(p_scen$mk_new %in% TRUE)
  if (!length(ii)) return(NULL)
  # fam_k reverts the newly eligible children to the BASE flags, so fm_premiums gives them the base credit under ANY credit setting. That is the bill's rule (IRC 36B(c)(2)(D): eligible, not enrolled,
  # keeps the credit) only when credit = "enrolled_only": stop unless every newly eligible child carries ptc_mk_keep.
  if (!"ptc_mk_keep" %in% names(p_scen) || !all(p_scen$ptc_mk_keep[ii] %in% TRUE))
    stop("mk_family_alt requires p5_medikids(credit = \"enrolled_only\") (every newly eligible child must carry ptc_mk_keep): the k variant gives the reverted children the base credit, consistent only with 36B(c)(2)(D). credit = \"bar\" is refused.", call. = FALSE)
  # fam_k: the scenario person file with EVERY newly eligible child (undocumented included) at the base flags (design v4.4)
  p_k <- data.table::copy(p_scen)
  data.table::set(p_k, i = ii, j = "medicaid_chip_elig_hisim", value = snap$medicaid_chip_elig_hisim[ii])
  data.table::set(p_k, i = ii, j = "medicaid_chip_elig_rules", value = snap$medicaid_chip_elig_rules[ii])
  fk <- build_families(p_k, prm, Sp = F0$fam$Sp)
  if (!identical(fk$mem$pid, fam$mem$pid) || !identical(fk$mem$h, fam$mem$h) || !identical(fk$hiu$hiu_id, fam$hiu$hiu_id))
    stop("fam_k differs from the scenario families in rows or HIU ids.", call. = FALSE)
  fk$mem[, obs_type := F0$fam$mem$obs_type]; fk$hiu[, obs := F0$fam$hiu$obs]
  kk <- sort(unique(fam$mem$h[fam$mem$pid %in% p_scen$pid[ii]]))           # k-eligible HIUs: ANY newly eligible child
  im <- which(fk$mem$h %in% kk)
  ms <- data.table::copy(fk$mem[im]); ms[, h := match(h, kk)]
  hs <- data.table::copy(fk$hiu[kk]); hs[, h := seq_len(.N)]
  sub <- list(mem = ms, hiu = hs, Sp = fk$Sp[im, , drop = FALSE])
  mom <- fm_all_moments(sub, base_cal$plans, prm); ca <- fm_claims_all(sub, base_cal$plans, prm); tc <- fm_type_counts(sub)
  seg_k <- if (is.null(seg)) NULL else list(d = seg$d, ex_num = seg$ex_num[kk], types = seg$types)
  cells_k <- lapply(F0$cal$cells, function(x) x[kk])
  shift <- fm_apply_shifters(tc$N, F0$cal$delta, cells_k, F0$cal$tau, seg_k, NULL, tau_scale = fm_tau_scale_of(F0$cal))      # base delta / cells / tau / segment on fam_k's counts; dual = NULL (see header)
  list(kk = kk, fam = sub, mom = mom, ca = ca, tc = tc, shift = shift, lambda = lambda, n_new_children = length(ii), mask_K = isTRUE(mask_k))
}

# Composite of the two variants for the six columns (see header). fV, fA: the scenario's family utility (with shifters) and availability AFTER forcing and
# off-dominance. mask_M / mask_K (test-only, logical Hk x 6 or NULL): force the M or the k variant unavailable; Vk_override (test-only, Hk x J): replaces V_k.
p5_k_compose <- function(F, fV, fA, prm, sched, phi, mask_M = NULL, mask_K = NULL, Vk_override = NULL) {
  K <- F$k; kk <- K$kk; lam <- K$lambda; beta <- cm_choice_beta(prm)
  if (is.null(mask_K) && isTRUE(K$mask_K)) mask_K <- matrix(TRUE, length(kk), length(FM_ALTS_K))   # test-only: scenario field mk_test_mask_k makes every k variant unavailable
  fp_k <- fm_premiums(K$fam, prm, sched, factor = phi)
  Ak <- fm_availability(K$fam, prm, fp_k)
  # forced observed alternative (design v4.3): an HIU observed on an m*/o* alternative has the k variant forced available (pi stays unrestricted)
  oidx <- F$oa$idx[kk]; frc <- fm_alts[oidx] %in% FM_ALTS_K
  if (any(frc)) Ak[cbind(which(frc), oidx[frc])] <- TRUE
  if (isTRUE(prm$off_dominance)) Ak[fp_k$ptc > 0 & K$fam$hiu$n_on == K$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  Vk <- fm_base_utility(K$fam, prm, fp_k, K$mom) + K$shift
  if (!is.null(Vk_override)) Vk <- Vk_override                 # test-only (equal-utility diagnostic)
  Pi <- matrix(0, nrow(fV), ncol(fV), dimnames = dimnames(fV)); Vn <- fV; An <- fA
  for (j in seq_along(FM_ALTS_K)) {
    a <- FM_ALTS_K[j]
    avM <- fA[kk, a]; avK <- Ak[, a]
    if (!is.null(mask_M)) avM <- avM & !mask_M[, j]
    if (!is.null(mask_K)) avK <- avK & !mask_K[, j]
    WM <- beta * fV[kk, a]; WK <- beta * Vk[, a]
    both <- which(avM & avK); onlyK <- which(avK & !avM)
    Wc <- rep(NA_real_, length(kk)); pi_a <- numeric(length(kk))
    if (length(both)) {
      m <- pmax(WM[both], WK[both])
      Wc[both] <- m + lam * log(exp((WM[both] - m) / lam) + exp((WK[both] - m) / lam))
      pi_a[both] <- 1 / (1 + exp((WM[both] - WK[both]) / lam))
    }
    if (length(onlyK)) { Wc[onlyK] <- WK[onlyK]; pi_a[onlyK] <- 1 }
    use <- which(!is.na(Wc))
    if (length(use)) Vn[kk[use], a] <- Wc[use] / beta          # rows with only the M variant (or none) keep the scenario value untouched
    An[kk, a] <- avM | avK
    Pi[kk, a] <- pi_a
  }
  list(V = Vn, A = An, Pi = Pi, kk = kk, fp = fp_k, Ak = Ak, Vk = Vk, n_forced_k = sum(frc), mask_used = !is.null(mask_M) || !is.null(mask_K))
}

# After the probabilities: the k-variant probability mass and the k-variant claims, gross premium and type weights, by HIU subset rows.
p5_k_finish <- function(fk, F, fP) {
  K <- F$k
  fk$Pk <- fP[fk$kk, , drop = FALSE] * fk$Pi[fk$kk, , drop = FALSE]
  fk$Cl <- fm_claims(K$fam, K$ca, fk$fp)
  fk$G1 <- fk$fp$gross1
  fk$tc <- K$tc
  fk
}

# Enrollment with the k part added (predicted persons by type, millions). fk NULL: the input unchanged.
p5_k_enr <- function(enr, fk) {
  if (is.null(fk)) return(enr)
  enr <- data.table::copy(enr)
  enr[, predicted := predicted + sapply(fm_types, function(t) sum(fk$Pk * fk$tc$W[[t]])) / 1e6]
  enr[]
}

# Cross-tab of the k variant's availability against the BASE availability A0 (design v8). cx = p5_k_compose() result, fA = the scenario M-variant availability.
# Cells are HIU x column cells of the six nongroup columns; "gained" = available for the k variant but not in the base, "lost" = the reverse. Groups: all k-eligible HIUs,
# HIUs where the M and k variants differ in availability, and the rest.
p5_k_avail_crosstab <- function(F, base_cal, cx, fA) {
  kk <- F$k$kk; A0 <- base_cal$F$A0[kk, FM_ALTS_K, drop = FALSE]; Ak <- cx$Ak[, FM_ALTS_K, drop = FALSE]; AM <- fA[kk, FM_ALTS_K, drop = FALSE]
  dMK <- rowSums(Ak != AM) > 0; gained <- Ak & !A0; lost <- A0 & !Ak
  one <- function(lab, i) data.frame(group = lab, hius = sum(i), cells = length(Ak[i, , drop = FALSE]), cells_equal_to_base = sum(Ak[i, ] == A0[i, ]),
                                     cells_gained_vs_base = sum(gained[i, ]), cells_lost_vs_base = sum(lost[i, ]), hius_with_gain = sum(rowSums(gained[i, , drop = FALSE]) > 0),
                                     hius_with_loss = sum(rowSums(lost[i, , drop = FALSE]) > 0), stringsAsFactors = FALSE)
  rbind(one("all k-eligible HIUs", rep(TRUE, length(kk))), one("M and k variants differ in availability", dMK), one("M and k variants agree", !dMK))
}

# Summary of the mBk composite in a scored scenario (a new score_policy element only when mBk is on): k-eligible HIUs and children, HIUs with the observed alternative forced to the k variant, and the
# probability-weighted mean share of the k variant by nongroup alternative, pi_a = sum(w * Pk_a) / sum(w * P_a) over k-eligible HIUs.
# Smallest mu over EVERY nest with positive alpha, per composite column (named; attr 'nests' = the nests read). Used by the validation in build_scenario_state AND by p5_mbk_summary.
p5_mk_mu_min <- function(prm, alpha) {
  al <- alpha[FM_ALTS_K, , drop = FALSE]; nz <- lapply(FM_ALTS_K, function(a) colnames(al)[al[a, ] > 0])
  out <- vapply(nz, function(n) min(prm$mu_family[n]), numeric(1)); names(out) <- FM_ALTS_K; attr(out, "nests") <- stats::setNames(nz, FM_ALTS_K); out
}

p5_mbk_summary <- function(ss, e, prm) {
  K <- ss$F$k; fk <- e$fk
  if (is.null(K) || is.null(fk)) return(list(on = FALSE))
  kk <- fk$kk; fw <- (ss$F$fam$hiu$W / ss$F$fam$hiu$n_mod)[kk]
  num <- colSums(fw * fk$Pk[, FM_ALTS_K, drop = FALSE]); den <- colSums(fw * e$fP[kk, FM_ALTS_K, drop = FALSE])
  list(on = TRUE, lambda = K$lambda, lambda_rel_max = max(K$lambda / p5_mk_mu_min(prm, ss$F$alpha)), n_k_eligible_hius = length(kk), n_new_children_rows = K$n_new_children,
       n_forced_k = fk$n_forced_k, mean_k_share_by_alt = num / den, mask_used = isTRUE(K$mask_K))
}
