# =============================================================================
# 09_family_calibrate.R
# Member-level shifters for families (2019 deck slide 25; spec s. 4):
#
#   shifter(HIU, alt) = sum_t N_t(alt) * delta_t[cell] + tau[tier(alt)]
#
# N_t(alt) is the number of the HIU's members who get coverage type t
# (ESI, MCD, MKT, OFF) under the alternative; uninsured is the reference (0).
# CBO's member types are finer (plan type, Medicaid prior/new eligibility,
# CHIP, nondependent children); we use coverage type x cell. Cells: the head's
# age band x income band, pooled to the income band, then to "all", when fewer
# than min_cell_n members are observed with that type.
#
# delta is calibrated so that predicted person-level enrollment by type and
# cell equals observed (adjusted CPS) enrollment; tau hits the national
# marketplace tier shares. Same contraction as the singles calibrator, with a
# Newton-style step: log error / (beta * nbar * (1 - share)), where nbar is the
# average number of type-t members in HIUs that have any.
# =============================================================================

# Observed alternative for each HIU: the alternative whose member coverage
# types best match the members' observed (adjusted CPS) types, by person
# weight; ties go to the earlier alternative in fm_alts (simpler first). Searched
# over eligibility (the budget constraint is ignored here); the chosen
# alternative is then made available. Calibration targets are the member type
# counts under each HIU's observed alternative, so they are always reachable.
# Returns the index, the share of person weight matched, and the updated A.
fm_observed_alt <- function(fam, A, A_elig) {
  mem <- fam$mem
  score <- sapply(fm_alts, function(a) {
    ty <- fm_member_type(a, fm_member_cover(mem, a))
    c(rowsum(mem$wgt * (ty == mem$obs_type), mem$h, reorder = TRUE))
  })
  score[!A_elig] <- -1
  idx <- max.col(score, ties.method = "first")
  matched <- score[cbind(seq_len(nrow(score)), idx)]
  forced <- sum(!A[cbind(seq_len(nrow(A)), idx)])
  A[cbind(seq_len(nrow(A)), idx)] <- TRUE
  list(idx = idx, matched_share = sum(matched) / sum(mem$wgt), forced = forced, A = A)
}

fm_member_cells <- function(fam, prm) {
  hu <- fam$hiu; mem <- fam$mem
  full <- paste(hu$fpl_band, hu$age_band, sep = "|")
  out <- list()
  for (t in setdiff(fm_types, "UN")) {
    n_full <- c(tapply(mem$obs_type == t, full[mem$h], sum)); n_fpl <- c(tapply(mem$obs_type == t, hu$fpl_band[mem$h], sum))
    out[[t]] <- unname(ifelse(unname(n_full[full]) >= prm$min_cell_n, full,
                              ifelse(unname(n_fpl[hu$fpl_band]) >= prm$min_cell_n, hu$fpl_band, "all")))
  }
  out
}

# Session 15 (t8c), switch HISIM_FAM_SEGMENT. HIUs "exposed to the glitch rule": at least one member
# is credit-eligible under the 2023 rule (family_glitch "0") but not under the pre-2023 rule ("1").
# Defined from the HIU's own data, so the flag is the same whichever rule the base is calibrated
# under. Works on copies (fm_ptc_eligibility modifies by reference).
fm_glitch_exposed <- function(fam, prm) {
  hc <- data.table::copy(fam$hiu); mc <- data.table::copy(fam$mem)
  p0 <- prm; p0$family_glitch <- "0"; p1 <- prm; p1$family_glitch <- "1"
  fm_ptc_eligibility(hc, mc, p0); n0 <- hc$n_ptc_elig
  fm_ptc_eligibility(hc, mc, p1); n1 <- hc$n_ptc_elig
  n0 > n1
}

calibrate_member_shifters <- function(fam, V0, A, tc, probs, prm, obs_idx, tol = 1e-6, maxit = 20000L, verbose = TRUE,
                                      damping = 1, trace_every = 0L) {
  hu <- fam$hiu; mem <- fam$mem
  types <- setdiff(fm_types, "UN")
  cells <- fm_member_cells(fam, prm)
  delta <- lapply(stats::setNames(types, types), function(t) { k <- sort(unique(cells[[t]])); stats::setNames(rep(0, length(k)), k) })
  fac <- function(t) factor(cells[[t]], levels = names(delta[[t]]))
  # Targets: member type counts under each HIU's observed alternative.
  obs_W <- lapply(stats::setNames(types, types), function(t) tc$W[[t]][cbind(seq_len(nrow(hu)), obs_idx)])
  tgt <- lapply(stats::setNames(types, types), function(t) {
    x <- c(tapply(obs_W[[t]], fac(t), sum)); x[is.na(x)] <- 0; x })
  empty <- unlist(lapply(types, function(t) { z <- names(tgt[[t]])[tgt[[t]] <= 0]; if (length(z)) paste(t, z) else NULL }))
  if (length(empty)) stop("Cells with zero target: ", paste(empty, collapse = ", "), call. = FALSE)
  # nbar: average number of type-t members among HIUs with any (observed); s: share of cell members.
  nbar <- lapply(stats::setNames(types, types), function(t) {
    n_t <- obs_W[[t]]; any_t <- n_t > 0
    hw <- hu$W / hu$n_mod                                        # average member weight in the HIU
    x <- c(tapply(n_t, fac(t), sum)) / c(tapply(hw * any_t, fac(t), sum)); x[!is.finite(x)] <- 1; pmax(x, 1) })
  Wcell <- lapply(stats::setNames(types, types), function(t) c(tapply(hu$W, fac(t), sum)))
  tiers <- names(prm$tier_share_target)
  tau <- stats::setNames(rep(0, length(tiers)), tiers)
  mkt_cols <- c("mB", "mS", "mG")

  shift <- function() {
    Sh <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
    for (t in types) Sh <- Sh + tc$N[[t]] * unname(delta[[t]][cells[[t]]])
    if (seg_on) for (t in seg_types) Sh <- Sh + tc$N[[t]] * (dseg[[t]] * ex_num)
    for (a in names(fm_tier)[!is.na(fm_tier)]) Sh[, a] <- Sh[, a] + tau[[fm_tier[[a]]]]
    Sh
  }
  # ---- segment intercepts (switch off: nothing below is created or read) ----
  seg_on <- isTRUE(prm$fam_segment)
  if (seg_on) {
    exposed <- fm_glitch_exposed(fam, prm); ex_num <- as.numeric(exposed)
    seg_types <- intersect(prm$fam_segment_types, types)
    dseg <- stats::setNames(rep(0, length(seg_types)), seg_types)
    seg_tgt <- sapply(seg_types, function(t) sum(obs_W[[t]][exposed]))
    if (any(seg_tgt <= 0)) stop("Segment target is zero for: ", paste(seg_types[seg_tgt <= 0], collapse = ", "), call. = FALSE)
    seg_W <- sum(hu$W[exposed])
    seg_nbar <- sapply(seg_types, function(t) max(sum(obs_W[[t]][exposed]) / sum((hu$W / hu$n_mod)[exposed & obs_W[[t]] > 0]), 1))
    if (verbose) cat(sprintf("Segment calibration: %d exposed HIUs, %.2fM persons\n", sum(exposed), sum(hu$W[exposed]) / 1e6))
  }
  worst_by <- c()
  for (it in seq_len(maxit)) {
    Pr <- probs(V0 + shift(), A)
    worst <- 0
    for (t in types) {
      pred <- c(tapply(rowSums(Pr * tc$W[[t]]), fac(t), sum))
      r <- log(tgt[[t]]) - log(pred)
      delta[[t]] <- delta[[t]] + damping * r / (prm$beta * nbar[[t]] * pmax(1 - pred / Wcell[[t]], 0.05))
      worst <- max(worst, abs(r))
      if (trace_every > 0 && it %% trace_every == 0) worst_by[t] <- max(abs(r))
    }
    if (seg_on) for (t in seg_types) {
      pr <- sum(rowSums(Pr * tc$W[[t]])[exposed]); r_s <- log(seg_tgt[[t]]) - log(pr)
      # damped Newton-style step; the shifter acts on exposed HIUs only
      dseg[[t]] <- dseg[[t]] + prm$fam_segment_damp * r_s / (prm$beta * seg_nbar[[t]] * pmax(1 - pr / seg_W, 0.05))
      worst <- max(worst, abs(r_s))
    }
    tp <- sapply(tiers, function(x) sum(Pr[, mkt_cols[fm_tier[mkt_cols] == x]] * tc$W$MKT[, mkt_cols[fm_tier[mkt_cols] == x]]))
    r_t <- log(prm$tier_share_target) - log(tp / sum(tp))
    tau <- tau + prm$mu_family[["MKT"]] * r_t / prm$beta
    tau <- tau - tau[["S"]]
    worst <- max(worst, abs(r_t))
    if (trace_every > 0 && it %% trace_every == 0)
      cat(sprintf("  iter %5d  max|log ratio| %.2e  by type: %s  tier %.1e\n", it, worst,
                  paste(sprintf("%s %.1e", names(worst_by), worst_by), collapse = ", "), max(abs(r_t))))
    if (worst < tol) break
  }
  if (worst >= tol) stop(sprintf("Calibration did not converge: max |log ratio| %.2e after %d iterations", worst, it), call. = FALSE)
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt, shift = shift(),
       segment = if (seg_on) list(d = dseg, exposed = exposed, targets = seg_tgt) else NULL)
}
