# =============================================================================
# R/21_kids_family_alt.R   (MediKids mBk, design p5_medikids_design.md v4; offer evaluator Step 6 G5, tested on L in tests/test_medikids_v02.R)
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
# mk_family_alt = TRUE until they are (use build_scenario_state() and eval_both() directly). [Stage B extended the ledger and credit lines; Step 6 G5
# (end of this file) registers the offer evaluators, so score_policy accepts mBk with an offer response and with offer_two_way. 13_projection is
# still not extended.]
# =============================================================================

FM_ALTS_K <- c("mB", "mS", "mG", "oB", "oS", "oG")

# Build F$k for a scenario state. fam = scenario family object; F0 / snap / base_cal = the base calibration and the base eligibility snapshot.
# gain_pids (G5): NULL = as always; under offer_two_way, the gainers of the full-offer universe (eo_gain_targets()), so fam_k carries the same
# offer structure as the universe's families (p5_k_gain_universe()).
p5_build_fam_k <- function(fam, p_scen, snap, F0, base_cal, prm, seg, lambda, mask_k = FALSE, gain_pids = NULL) {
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
  fk <- if (is.null(gain_pids)) build_families(p_k, prm, Sp = F0$fam$Sp) else build_families(p_k, prm, Sp = F0$fam$Sp, gain_pids = gain_pids)
  if (!identical(fk$mem$pid, fam$mem$pid) || !identical(fk$mem$h, fam$mem$h) || !identical(fk$hiu$hiu_id, fam$hiu$hiu_id))
    stop("fam_k differs from the scenario families in rows or HIU ids.", call. = FALSE)
  fk$mem[, obs_type := F0$fam$mem$obs_type]; fk$hiu[, obs := F0$fam$hiu$obs]
  kk <- sort(unique(fam$mem$h[fam$mem$pid %in% p_scen$pid[ii]]))           # k-eligible HIUs: ANY newly eligible child
  im <- which(fk$mem$h %in% kk)
  ms <- data.table::copy(fk$mem[im]); ms[, h := match(h, kk)]
  hs <- data.table::copy(fk$hiu[kk]); hs[, h := seq_len(.N)]
  sub <- list(mem = ms, hiu = hs, Sp = fk$Sp[im, , drop = FALSE])
  # split_mcd as in build_scenario_state (G5): under regularize_shifters (L) the calibrated MCD types are MCD_elig / MCD_rep, so the k variant's counts
  # must carry them or fm_apply_shifters() has no counts for those types (it stopped on L before G5). FALSE (d72, s14) = the old call exactly.
  mom <- fm_all_moments(sub, base_cal$plans, prm); ca <- fm_claims_all(sub, base_cal$plans, prm); tc <- fm_type_counts(sub, split_mcd = isTRUE(prm$regularize_shifters))
  seg_k <- if (is.null(seg)) NULL else list(d = seg$d, ex_num = seg$ex_num[kk], types = seg$types)
  cells_k <- lapply(F0$cal$cells, function(x) x[kk])
  shift <- fm_apply_shifters(tc$N, F0$cal$delta, cells_k, F0$cal$tau, seg_k, NULL, tau_scale = fm_tau_scale_of(F0$cal))      # base delta / cells / tau / segment on fam_k's counts; dual = NULL (see header)
  list(kk = kk, fam = sub, mom = mom, ca = ca, tc = tc, shift = shift, lambda = lambda, n_new_children = length(ii), mask_K = isTRUE(mask_k))
}

# Availability of the k variant (k-eligible HIU rows): budget test on its own premiums, the observed alternative forced (design v4.3: an HIU observed on
# an m*/o* alternative has the k variant forced available, pi stays unrestricted), then off-exchange dominance. The D87 gate (fm_pub_dominance) removes
# UN and S1/S2/S12 only; the composite writes the six nongroup columns only, so the gate applied to the M variant before the composite still holds after it
# (scan in test_medikids_v02.R). Shared by p5_k_compose() and the log-CV state p5_k_log_state().
p5_k_avail <- function(F, Kf, fp_k, prm) {
  Ak <- fm_availability(Kf, prm, fp_k)
  oidx <- F$oa$idx[F$k$kk]; frc <- fm_alts[oidx] %in% FM_ALTS_K
  if (any(frc)) Ak[cbind(which(frc), oidx[frc])] <- TRUE
  if (isTRUE(prm$off_dominance)) Ak[fp_k$ptc > 0 & Kf$hiu$n_on == Kf$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  list(Ak = Ak, frc = frc)
}

# Composite of the two variants for the six columns (see header). fV, fA: the scenario's family utility (with shifters) and availability AFTER forcing and
# off-dominance. mask_M / mask_K (test-only, logical Hk x 6 or NULL): force the M or the k variant unavailable; Vk_override (test-only, Hk x J): replaces V_k.
# kfam (G5): NULL = K$fam (the undropped state, as always); else the k variant's offer-drop variant (eo_family_variant() of K$fam), so the k variant
# sees the same offer state as the M variant.
p5_k_compose <- function(F, fV, fA, prm, sched, phi, mask_M = NULL, mask_K = NULL, Vk_override = NULL, kfam = NULL) {
  K <- F$k; kk <- K$kk; lam <- K$lambda; beta <- cm_choice_beta(prm)
  Kf <- if (is.null(kfam)) K$fam else kfam
  if (is.null(mask_K) && isTRUE(K$mask_K)) mask_K <- matrix(TRUE, length(kk), length(FM_ALTS_K))   # test-only: scenario field mk_test_mask_k makes every k variant unavailable
  fp_k <- fm_premiums(Kf, prm, sched, factor = phi)
  ka <- p5_k_avail(F, Kf, fp_k, prm); Ak <- ka$Ak; frc <- ka$frc
  Vk <- fm_base_utility(Kf, prm, fp_k, K$mom) + K$shift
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
p5_k_finish <- function(fk, F, fP, kfam = NULL) {
  K <- F$k
  fk$Pk <- fP[fk$kk, , drop = FALSE] * fk$Pi[fk$kk, , drop = FALSE]
  fk$Cl <- fm_claims(if (is.null(kfam)) K$fam else kfam, K$ca, fk$fp)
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

# =============================================================================
# Step 6 G5: the mBk offer evaluator (registered at the end of this file through the composite registry of R/11_employer_offers.R)
# =============================================================================
# With an employer offer response the family side is evaluated in four offer states (both offers kept, offer 1 dropped, offer 2 dropped, both
# dropped; eo_setup() variants). In each state the k variant gets the same offer state: its family object is eo_family_variant() of K$fam with the
# same drops, so its credit eligibility (the affordability firewall), wage pass-through income and budget test follow the dropped offer exactly as the
# M variant's do. The composite is the stage-A composite (p5_k_compose) in every state. Pieces:
#   p5_k_f_eval():    replaces eo_f_eval() for a state with F$k. Undropped and not cv: the stage-A inline path of eo_f_eval() line for line
#                     (bit-identical), so offers-off mBk runs are unchanged by the registration.
#   p5_k_log_state(), p5_k_log_value(): the log-utility CV (2021 form). The state is eo_log_f_state() plus the k variant's costs, premiums,
#                     availability and shifters; eo_log_value() hands it to p5_k_log_value() (one-line hook in R/11), which values non-k rows with
#                     eo_log_value() itself and k rows with the composite. Derivative: (1 - pi) dV_M + pi dV_K.
#   p5_k_eval_mix():  replaces eval_both_offers(). Mixes the four states as eval_both_offers() does, keeping the M and k parts apart for claims and
#                     premiums; returns a mixed fk whose Pk is the mixture of the states' k mass and whose Pi = Pk / fP, so every consumer that reads
#                     fP * (1 - Pi) and fk$Pk (coverage, ledger member probabilities, silver components, own-marketplace credit) gets the mixture.
#                     fk$fp and fk$G1 are the first evaluated state's (normally the undropped one), as eval_both_offers() takes fp.
#   p5_k_gain_universe(): under offer_two_way, rebuilds F$k on the full-offer universe (gainers' offers present), so the k variant of a gainer's
#                     HIU has the offer the M variant has.
p5_k_f_eval <- function(F, fam, prm, sched, phi, dropped = character(0), need_P = TRUE, need_L = TRUE, cv = FALSE, active = NULL) {
  if (is.null(F$k)) stop("p5_k_f_eval: the state has no mBk composite (F$k).", call. = FALSE)
  fp <- fm_premiums(fam, prm, sched, factor = phi)
  A <- fm_availability(fam, prm, fp)
  A[fm_force_index(F, nrow(A))] <- TRUE         # observed alternative reachable, as in eo_f_eval
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  A <- fm_pub_dominance(A, F, prm)                 # D87 Change 2, after forcing (before the composite reads A)
  kfam <- if (length(dropped)) eo_family_variant(F$k$fam, prm, "1" %in% dropped, "2" %in% dropped) else NULL
  if (cv) return(p5_k_log_state(F, fam, prm, fp, A, sched, phi, kfam))
  # active (p5_k_eval_mix only): rows with zero weight in this offer state get placeholder utilities, as eo_f_eval's eo_active_rows(); NULL = the
  # stage-A call (full utility), so the registry path equals the old inline path exactly.
  V <- fm_base_utility(fam, prm, fp, F$mom, if (is.null(active)) NULL else eo_active_rows(A, active, prm)) + F$cal$shift
  fk <- p5_k_compose(F, V, A, prm, sched, phi, kfam = kfam); V <- fk$V; A <- fk$A
  P <- if (need_P) gnl_probs(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL
  if (need_P) fk <- p5_k_finish(fk, F, P, kfam)
  out <- list(fp = fp, P = P,
              L = if (need_L) gnl_logsum(V, A, F$alpha, prm$mu_family, cm_choice_beta(prm)) else NULL,
              Cl = if (need_P) fm_claims(fam, F$ca, fp) else NULL)
  out$fk <- fk
  out
}

p5_k_log_state <- function(F, fam, prm, fp, A, sched, phi, kfam = NULL) {
  if (!identical(prm$utility_form, "2021")) stop("p5_k_log_state: the log-utility CV is the 2021 form only.", call. = FALSE)
  st <- eo_log_f_state(F, fam, prm, fp, A)
  K <- F$k; Kf <- if (is.null(kfam)) K$fam else kfam
  fp_k <- fm_premiums(Kf, prm, sched, factor = phi)
  Ak <- p5_k_avail(F, Kf, fp_k, prm)$Ak
  if (isTRUE(K$mask_K)) Ak[, FM_ALTS_K] <- FALSE   # test-only mask, as p5_k_compose
  st$k <- list(kk = K$kk, A = Ak, C = fp_k$C, costs = fm_log_costs(Kf, fp_k, K$mom)[FM_ALTS_K], shift = K$shift, income = Kf$hiu$income,
               scale = fm_log_scale(Kf$hiu), lambda = K$lambda)
  st$value <- p5_k_log_value
  st
}

# Same value and derivative as eo_log_value() (R/11) for every row; on k-eligible rows the six nongroup columns are the composite of the M and k
# variants (stage-A formula with beta = cm_choice_beta() = 1 under the 2021 form).
p5_k_log_value <- function(st, rows, charge, floor, derivative = TRUE) {
  stopifnot(is.null(st$public))                   # the public option's employer composite (st$public, eo_log_value) is not built into the k rows; score_policy refuses po with mBk
  K <- st$k; ch <- rep_len(charge, length(rows))
  pos <- match(rows, K$kk); ik <- which(!is.na(pos)); io <- which(is.na(pos))
  Lout <- numeric(length(rows)); Mout <- if (derivative) numeric(length(rows)) else NULL
  st0 <- st; st0$value <- NULL; st0$k <- NULL
  if (length(io)) { v <- eo_log_value(st0, rows[io], ch[io], floor, derivative); Lout[io] <- v$L; if (derivative) Mout[io] <- v$marginal }
  if (!length(ik)) return(list(L = Lout, marginal = Mout))
  r <- rows[ik]; q <- pos[ik]; n <- length(r)
  A <- st$A[r, , drop = FALSE]; V <- st$shift[r, , drop = FALSE]; D <- matrix(0, n, ncol(V))
  W <- st$weights; if (is.matrix(W)) stop("p5_k_log_value: family states carry scalar draw weights.", call. = FALSE)
  term <- function(cash, cost, C, eq, b) {        # beta * E log(c / eq) and its derivative in cash, as eo_log_value
    c0 <- (cash - cost) - C; thr <- floor * eq; c1 <- pmax(c0, thr)
    list(v = b * rowSums(W * log(c1 / eq)), d = b * rowSums(W * (c0 > thr) / c1))
  }
  cashM <- st$income[r] - ch[ik]; eqM <- st$scale[r]
  for (a in names(st$costs)) {
    i <- which(A[, a]); if (!length(i)) next
    t1 <- term(cashM[i], st$costs[[a]][r[i], , drop = FALSE], st$C[r[i], a], eqM[i], cm_bsub(st$beta, r[i]))
    V[i, a] <- V[i, a] + t1$v; D[i, match(a, colnames(V))] <- t1$d
  }
  cashK <- K$income[q] - ch[ik]; eqK <- K$scale[q]; lam <- K$lambda
  for (a in FM_ALTS_K) {
    j <- match(a, colnames(V)); avM <- A[, a]; avK <- K$A[q, a]
    VK <- K$shift[q, a]; DK <- numeric(n)
    i <- which(avK)
    if (length(i)) { t1 <- term(cashK[i], K$costs[[a]][q[i], , drop = FALSE], K$C[q[i], a], eqK[i], cm_bsub(st$beta, r[i])); VK[i] <- VK[i] + t1$v; DK[i] <- t1$d }
    both <- which(avM & avK); onlyK <- which(avK & !avM)
    if (length(both)) {
      VM <- V[both, a]; m <- pmax(VM, VK[both])
      pi_a <- 1 / (1 + exp((VM - VK[both]) / lam))
      V[both, a] <- m + lam * log(exp((VM - m) / lam) + exp((VK[both] - m) / lam))
      D[both, j] <- (1 - pi_a) * D[both, j] + pi_a * DK[both]
    }
    if (length(onlyK)) { V[onlyK, a] <- VK[onlyK]; D[onlyK, j] <- DK[onlyK] }
    A[, a] <- avM | avK
  }
  Lout[ik] <- gnl_logsum(V, A, st$alpha, st$mu, 1)
  if (derivative) Mout[ik] <- rowSums(gnl_probs(V, A, st$alpha, st$mu, 1) * D)
  list(L = Lout, marginal = Mout)
}

p5_k_eval_mix <- function(S, F, prm, sched, phi, V0, dv) {
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  # singles: eval_both_offers() exactly (mBk is a family composite)
  s1 <- eo_s_eval(S, S$d, prm, sched, phi, FALSE, need_P = TRUE, need_L = FALSE, active = dv$ds < 1)
  sP <- s1$P; sclaims <- s1$P[, ng] * s1$Cl
  if (any(dv$ds > 0)) {
    s0 <- eo_s_eval(S, V0$d0, prm, sched, phi, TRUE, need_P = TRUE, need_L = FALSE, active = dv$ds > 0)
    sP <- (1 - dv$ds) * s1$P + dv$ds * s0$P
    sclaims <- (1 - dv$ds) * s1$P[, ng] * s1$Cl + dv$ds * s0$P[, ng] * s0$Cl
  }
  states <- list(list(f = F$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)),
                 list(f = V0$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                 list(f = V0$f10, k = "2", w = (1 - dv$d1) * dv$d2),
                 list(f = V0$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
  kk <- F$k$kk
  fP <- 0; fPM <- 0; fclM <- 0; Pk <- 0; clK <- 0; fp <- NULL; fk1 <- NULL
  for (st in states) {
    if (!any(st$w > 0)) next
    e <- p5_k_f_eval(F, st$f, prm, sched, phi, st$k, need_P = TRUE, need_L = FALSE, active = st$w > 0)
    if (is.null(fp)) { fp <- e$fp; fk1 <- e$fk }
    PM <- e$P * (1 - e$fk$Pi)
    fP <- fP + st$w * e$P; fPM <- fPM + st$w * PM; fclM <- fclM + st$w * PM * e$Cl
    wk <- st$w[kk]; Pk <- Pk + wk * e$fk$Pk; clK <- clK + wk * e$fk$Pk * e$fk$Cl
  }
  Pi <- matrix(0, nrow(fP), ncol(fP), dimnames = dimnames(fP))
  den <- fP[kk, , drop = FALSE]; Pi[kk, ] <- ifelse(den > 0, pmin(Pk / den, 1), 0)
  claims <- sum(sw * sclaims) + sum(fw * fclM) + sum(fw[kk] * clK)
  prem1 <- sum(sw * sP[, ng] * s1$sp$gross1) + sum(fw * fPM * fp$gross1) + sum(fw[kk] * Pk * fk1$G1)
  fk <- list(kk = kk, Pi = Pi, Pk = Pk, fp = fk1$fp, G1 = fk1$G1, tc = F$k$tc, n_forced_k = fk1$n_forced_k, mask_used = fk1$mask_used, offer_mix = TRUE)
  list(sP = sP, fP = fP, sp = s1$sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
       s_enr = cm_enrollment(S$d, sP), f_enr = p5_k_enr(fm_enrollment(F$fam, fPM, F$tc), fk), fk = fk)
}

# F$k on the full-offer universe (offer_two_way). gain = eo_gain_universe() of the scenario state (S, F); p_s = the scenario person file it was built
# from; snap = the BASE eligibility flags (medicaid_chip_elig_hisim, medicaid_chip_elig_rules) taken before the modifier ran. The universe's families
# carry the gainers' offers; fam_k is rebuilt with the same gainers so the two variants of a gainer's HIU have the same offer structure.
p5_k_gain_universe <- function(K, gain, p_s, snap, S, F, base_cal, prm) {
  gp <- eo_gain_targets(p_s, S, F)                 # the same gainers eo_gain_universe() used
  seg0 <- base_cal$F$cal$segment
  seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
  Kn <- p5_build_fam_k(gain$F$fam, p_s, snap, base_cal$F, base_cal, prm, seg, K$lambda, K$mask_K, gain_pids = gp)
  if (is.null(Kn) || !identical(Kn$kk, K$kk) || Kn$n_new_children != K$n_new_children) stop("p5_k_gain_universe: the universe's k-eligible HIUs differ from the state's.", call. = FALSE)
  Kn
}

# ---- Offer-evaluator registration (Step 6 G5; registry in R/11_employer_offers.R) ----------------------------------------------------------
# Family side only (mBk changes no singles state). gain_universe: claimed. score_policy() rebuilds F$k on the universe (p5_k_gain_universe) and,
# for mBk runs, sets gain$base to the BASE-world universe (no MediKids eligibility, no composite), so a gainer's base offer value excludes the
# program, as the holders' base value (base_state) does.
eo_register_composite("mbk",
  f_on = function(F) !is.null(F$k),
  mix_on = function(S, F) !is.null(F$k),
  f_eval = function(F, fam, prm, sched, phi, dropped, need_P, need_L, cv) p5_k_f_eval(F, fam, prm, sched, phi, dropped, need_P, need_L, cv),
  mix = function(S, F, prm, sched, phi, V0, dv) p5_k_eval_mix(S, F, prm, sched, phi, V0, dv),
  gain_universe = TRUE)
