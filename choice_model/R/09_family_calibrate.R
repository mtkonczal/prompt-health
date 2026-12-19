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
#
# Phase 4 T3d: obs_dual (member-level logical, observed ESI and Medicaid and age < 19; NULL = as always, bit-identical) breaks TIES in the type score.
# EF1 and ECD1 (and EF2/ECD2) have identical member types (cover D counts as ESI), so the old rule always chose the earlier one, EF. Among the eligible
# alternatives EXACTLY tied on the type score, the one with the highest dual score wins (weight of D members who are observed duals, minus weight of D
# members who are not), then the earlier alternative. The type score and matched_share are unchanged.
#
# D87 (tie2 = TRUE; design docs/research/designs/d86_family_medicaid_fix_design.md, Change 1): a SECOND score ranks alternatives exactly
# tied on the type score, before obs_dual and before order in fm_alts. It is the full match score with two added equivalences: a
# public-eligible member observed with nongroup coverage (MKT or OFF) matches MCD, and an observed OFF member matches a MKT type
# (one way only: two-way matching flipped old mB/oB ties in mixed-status HIUs to oB, moving 0.077M of the 2025 MKT target to OFF). Why: a public-eligible nongroup reporter gets obs_type OFF (on_plan = lawful & !pub, 07_family_data.R) and no alternative can
# give a public-eligible member OFF, so an HIU of such members scored 0 everywhere and fell to UN, the first alternative; likewise
# lawful off-exchange reporters whose off alternatives off_dominance removed. Non-tied matches and matched_share are unchanged.
# tie2 = FALSE reproduces the old index exactly.
fm_observed_alt <- function(fam, A, A_elig, obs_dual = NULL, tie2 = FALSE) {
  mem <- fam$mem
  score <- sapply(fm_alts, function(a) {
    ty <- fm_member_type(a, fm_member_cover(mem, a))
    c(rowsum(mem$wgt * (ty == mem$obs_type), mem$h, reorder = TRUE))
  })
  score[!A_elig] <- -1
  idx <- max.col(score, ties.method = "first")
  if (isTRUE(tie2) || !is.null(obs_dual)) {
    mx <- apply(score, 1, max)
    cand <- score == mx & A_elig                      # exact ties only (alternatives giving the same members the same types sum the same weights in the same order)
    if (isTRUE(tie2)) {
      nongroup <- mem$obs_type %in% c("MKT", "OFF")
      s2 <- sapply(fm_alts, function(a) {
        ty <- fm_member_type(a, fm_member_cover(mem, a))
        hit <- ty == mem$obs_type | (mem$pub & nongroup & ty == "MCD") | (mem$obs_type == "OFF" & ty == "MKT")
        c(rowsum(mem$wgt * hit, mem$h, reorder = TRUE))
      })
      s2[!cand] <- -Inf
      cand <- cand & s2 == apply(s2, 1, max)
    }
    if (!is.null(obs_dual)) {
      stopifnot(length(obs_dual) == nrow(mem))
      sgn <- ifelse(obs_dual, 1, -1)
      dsc <- sapply(fm_alts, function(a) c(rowsum(mem$wgt * (fm_member_cover(mem, a) == "D") * sgn, mem$h, reorder = TRUE)))
      dsc[!cand] <- -Inf
      idx <- max.col(dsc, ties.method = "first")
    } else {
      idx <- max.col(cand * 1, ties.method = "first")
    }
  }
  matched <- score[cbind(seq_len(nrow(score)), idx)]
  forced <- sum(!A[cbind(seq_len(nrow(A)), idx)])
  A[cbind(seq_len(nrow(A)), idx)] <- TRUE
  list(idx = idx, matched_share = sum(matched) / sum(mem$wgt), forced = forced, A = A)
}

# Phase 4 T3d helpers (only called when fam_ecd_shifter is TRUE).
# Observed dual child: member-level flag from the adjusted coverage flags (the base-file imputation, D37b).
fm_obs_dual <- function(mem) (mem$cov_esi_adj == 1 & mem$cov_medicaid_adj == 1 & mem$A_AGE < 19) %in% TRUE
# Cells of the dual shifter g. "all" (default): one cell. "band": the income band, pooled to "all" when fewer than min_cell_n dual members are under the
# observed alternatives in the band (the same quantity the calibration target sums; nd_obs = D member counts under each HIU's observed alternative).
fm_dual_cells <- function(fam, prm, nd_obs) {
  hu <- fam$hiu
  if (identical(prm$fam_ecd_cells, "all")) return(rep("all", nrow(hu)))
  n_fpl <- c(tapply(nd_obs, hu$fpl_band, sum))
  unname(ifelse(unname(n_fpl[hu$fpl_band]) >= prm$min_cell_n, hu$fpl_band, "all"))
}
# HIUs whose public children are observed Medicaid-only: an offer, a split decision, a public child, and no public child observed with employer coverage.
# kind "segment" = S_M (above); "covariate" = S_C: an offer, a split decision and a public child, with NO condition on observed kid coverage.
fm_epo_segment <- function(fam, kind = "segment") {
  hu <- fam$hiu; mem <- fam$mem
  if (identical(kind, "covariate")) return(as.numeric((hu$offer1 | hu$offer2) & hu$split_ok & hu$has_pubkid))
  esi_kid <- c(rowsum(as.numeric(mem$pub & mem$A_AGE < 19 & mem$obs_type == "ESI"), mem$h, reorder = TRUE)) > 0
  as.numeric((hu$offer1 | hu$offer2) & hu$split_ok & hu$has_pubkid & !esi_kid)
}
# Reporting only (T3d diagnostics): in HIUs with an offer, split_ok and a public child, the W-weighted mean predicted probability of EF1, EPO1 and ECD1
# by OBSERVED alternative (rows), plus the HIU-equivalents in millions (weight_M). Pr: H x J probabilities.
fm_ecd_report <- function(hiu, obs_idx, Pr) {
  g <- (hiu$offer1 | hiu$offer2) & hiu$split_ok & hiu$has_pubkid; by <- fm_alts[obs_idx][g]; W <- hiu$W[g]
  out <- sapply(c("EF1", "EPO1", "ECD1"), function(a) tapply(W * Pr[g, a], by, sum) / tapply(W, by, sum))
  cbind(out, weight_M = tapply(W, by, sum) / 1e6)
}
# Reporting only (T3d tests): within S_C (offer, split_ok, public child), by subgroup defined from the DATA, not from the arm: "mcd_only" = S_M (public kids observed
# Medicaid-only), "dual_obs" = at least one member is an observed dual child, "other". Columns: HIU-equivalents (M), mean predicted P(ECD1), P(EPO1 or EPO2), the
# observed-alternative share on ECD1/ECD2 and on EPO1/EPO2 (under this arm's observed alternatives), and |predicted - observed| EPO.
fm_ecd_subgroups <- function(fam, obs_idx, Pr) {
  hu <- fam$hiu; mem <- fam$mem; W <- hu$W
  sc <- fm_epo_segment(fam, "covariate") > 0
  dual_h <- c(rowsum(as.numeric(fm_obs_dual(mem)), mem$h, reorder = TRUE)) > 0
  grp <- ifelse(fm_epo_segment(fam, "segment") > 0, "mcd_only", ifelse(dual_h, "dual_obs", "other")); grp[!sc] <- NA
  oa <- fm_alts[obs_idx]; pe <- Pr[, "EPO1"] + Pr[, "EPO2"]
  do.call(rbind, lapply(c("mcd_only", "dual_obs", "other"), function(g) { i <- which(grp == g); w <- W[i]
    o_epo <- sum(w * (oa[i] %in% c("EPO1", "EPO2"))) / sum(w); p_epo <- sum(w * pe[i]) / sum(w)
    data.frame(group = g, weight_M = sum(w) / 1e6, pred_ECD1 = sum(w * Pr[i, "ECD1"]) / sum(w), pred_EPO = p_epo, obs_ECD = sum(w * (oa[i] %in% c("ECD1", "ECD2"))) / sum(w),
               obs_EPO = o_epo, gap_EPO = abs(p_epo - o_epo)) }))
}
# The argument fm_apply_shifters() takes from a calibration (cal) and a D-count matrix (NULL when the switch is off).
fm_dual_arg <- function(cal, ND) if (is.null(cal$dual)) NULL else list(g = cal$dual$g, ND = ND, cells = cal$dual$cells, epo = cal$dual$epo, dtype = cal$dual$dtype)

fm_member_cells <- function(fam, prm) {
  hu <- fam$hiu; mem <- fam$mem
  out <- list()
  types <- setdiff(fm_types, "UN")
  if (isTRUE(prm$regularize_shifters)) types <- c(setdiff(types, "MCD"), "MCD_elig", "MCD_rep")
  for (t in types) {
    ab_t <- if (is.null(prm$shifter_age_cuts_groups)) hu$age_band else cm_age_band_group(hu$head_age, prm, t)
    full <- paste(hu$fpl_band, ab_t, sep = "|")
    eligible <- mem$medicaid_chip_elig_rules %in% TRUE
    obs <- switch(t, MCD_elig = mem$obs_type == "MCD" & eligible,
                  MCD_rep = mem$obs_type == "MCD" & !eligible, mem$obs_type == t)
    n_full <- c(tapply(obs, full[mem$h], sum)); n_fpl <- c(tapply(obs, hu$fpl_band[mem$h], sum))
    key <- cm_pool_cells(hu$fpl_band, ab_t, n_full, n_fpl, prm, group = t)
    if (t == "MCD_elig") {
      n <- c(rowsum(mem$wgt * obs, mem$h, reorder = TRUE))
      key <- cm_high_mcd_cells(key, hu$fpl >= 400, ab_t, n)
    }
    out[[t]] <- key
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

# The shifter matrix of the module header: shift(HIU, alt) = sum_t N_t(alt) * delta_t[cell_t] + segment + tau(tier).
# One code path for calibration (calibrate_member_shifters' shift()) and for scenario states (R/16_scenario.R,
# which applies the BASE delta, cells, tau and segment terms to a scenario's member counts tcN).
#   tcN: tc$N, list by type of H x J member counts; delta: list by type of named cell vectors; cells: list by type of
#   per-HIU cell keys; tau: named tier offsets; seg: NULL, or list(d = named type intercepts, ex_num = 0/1 per HIU, types).
# Operation order is the one the in-calibration closure always used (bit-identical).
# tau_scale (prm$fam_tau_scale, Step 2b consensus item 4): "hiu" (default) adds tau once per HIU, as always; "member"
# multiplies it by the alternative's nongroup member count (N_MKT on m* and SM*, N_OFF on o*). A calibration made with
# "member" records cal$tau_scale; every caller passes fm_tau_scale_of(cal) so scenario states use the same form.
fm_tau_scale_of <- function(cal) if (is.null(cal$tau_scale)) "hiu" else cal$tau_scale
fm_tau_count_type <- function(a) if (a %in% c("oB", "oS", "oG")) "OFF" else "MKT"

cm_cell_value <- function(delta, keys) {
  x <- unname(delta[keys])
  x[is.na(x)] <- 0
  x
}

fm_apply_shifters <- function(tcN, delta, cells, tau, seg = NULL, dual = NULL, tau_scale = "hiu") {
  types <- names(delta)
  # Phase 4 T3d option B (dual$dtype "mcd"): a D child counts as a MEDICAID member in the shifter (shifter counts only; the reporting type is unchanged)
  if (!is.null(dual) && identical(dual$dtype, "mcd")) { tcN[["ESI"]] <- tcN[["ESI"]] - dual$ND; tcN[["MCD"]] <- tcN[["MCD"]] + dual$ND }
  Sh <- matrix(0, nrow(tcN[[types[1]]]), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (t in types) Sh <- Sh + tcN[[t]] * cm_cell_value(delta[[t]], cells[[t]])
  if (!is.null(seg)) for (t in seg$types) Sh <- Sh + tcN[[t]] * (seg$d[[t]] * seg$ex_num)
  if (!is.null(dual)) {            # Phase 4 T3d: N_D(alt) x g[cell], and an EPO constant in the Medicaid-only-kids segment
    Sh <- Sh + dual$ND * unname(dual$g[dual$cells])
    if (!is.null(dual$epo)) for (a in dual$epo$cols) Sh[, a] <- Sh[, a] + dual$epo$flag * dual$epo$g
  }
  if (identical(tau_scale, "hiu")) {
    for (a in names(fm_tier)[!is.na(fm_tier)]) Sh[, a] <- Sh[, a] + tau[[fm_tier[[a]]]]
  } else if (identical(tau_scale, "member")) {
    for (a in names(fm_tier)[!is.na(fm_tier)]) Sh[, a] <- Sh[, a] + tau[[fm_tier[[a]]]] * tcN[[fm_tau_count_type(a)]][, a]
  } else stop("fam_tau_scale must be \"hiu\" or \"member\".", call. = FALSE)
  Sh
}

# Step 2 (D69). Merge zero-target member cells up the fm_member_cells() hierarchy ("band|age" -> "band" -> "all").
#   cells: list by type of per-HIU cell keys; obs_W: list by type of per-HIU member weights under the observed alternative.
# A zero-target key is merged with its FPL-band siblings into the band-level key (the band is then calibrated as one cell);
# a band whose keys ALL have zero target goes to "all". Repeats until no non-"all" key is empty. Returns NULL when no cell
# was empty on entry (caller changes nothing), else list(cells, note). An empty "all" is left for the caller's stop().
fm_pool_zero_cells <- function(cells, obs_W, types) {
  tg <- function(t) c(tapply(obs_W[[t]], cells[[t]], sum))
  zk <- function(t) {
    x <- tg(t)
    zero <- names(x)[x <= 0]
    if (t == "MCD_elig") zero else setdiff(zero, "all")
  }
  if (!any(vapply(types, function(t) length(zk(t)) > 0L, logical(1)))) return(NULL)
  note <- character(0)
  for (t in types) {
    for (it in 1:10) {
      z <- zk(t); if (!length(z)) break
      for (k in z) {
        b <- sub("[|].*$", "", k)
        keys <- cells[[t]]
        fam_b <- !is.na(keys) & (keys == b | startsWith(keys, paste0(b, "|")))
        band_tgt <- sum(obs_W[[t]][fam_b])
        to <- if (band_tgt > 0) b else if (t == "MCD_elig") NA_character_ else "all"
        if (is.na(to) || any(cells[[t]][fam_b] != to))
          note <- c(note, sprintf("%s %s -> %s (%d HIUs)", t, k, to, sum(fam_b)))
        cells[[t]][fam_b] <- to
      }
    }
  }
  list(cells = cells, note = paste(unique(note), collapse = "; "))
}

calibrate_member_shifters <- function(fam, V0, A, tc, probs, prm, obs_idx, tol = 1e-6, maxit = 20000L, verbose = TRUE,
                                      damping = 1, trace_every = 0L, obs_dual = NULL) {
  hu <- fam$hiu; mem <- fam$mem
  cells <- fm_member_cells(fam, prm)
  types <- names(cells)
  delta <- lapply(stats::setNames(types, types), function(t) { k <- sort(unique(cells[[t]])); stats::setNames(rep(0, length(k)), k) })
  cidx <- lapply(stats::setNames(types, types), function(t) match(cells[[t]], names(delta[[t]])))
  fac <- function(t) factor(cells[[t]], levels = names(delta[[t]]))
  # Targets: member type counts under each HIU's observed alternative.
  obs_W <- lapply(stats::setNames(types, types), function(t) tc$W[[t]][cbind(seq_len(nrow(hu)), obs_idx)])
  tgt <- lapply(stats::setNames(types, types), function(t) {
    x <- c(tapply(obs_W[[t]], fac(t), sum)); x[is.na(x)] <- 0; x })
  # Step 2 (D69): fm_member_cells() sizes cells on RAW member types, but targets use the MAPPED observed alternative
  # (off_dominance etc.), so a residual cell can pass min_cell_n yet carry zero target (v5: "OFF f_250_400"). Merge such
  # cells up the hierarchy (see fm_pool_zero_cells). No-op whenever no cell is empty (v4 / s14: bit-identical); the stop() below
  # still catches an empty "all".
  pooled <- fm_pool_zero_cells(cells, obs_W, types)
  if (!is.null(pooled)) {
    message("Pooled zero-target member cells: ", pooled$note)
    cells <- pooled$cells
    delta <- lapply(stats::setNames(types, types), function(t) { k <- sort(unique(cells[[t]])); stats::setNames(rep(0, length(k)), k) })
    cidx <- lapply(stats::setNames(types, types), function(t) match(cells[[t]], names(delta[[t]])))
    tgt <- lapply(stats::setNames(types, types), function(t) {
      x <- c(tapply(obs_W[[t]], fac(t), sum)); x[is.na(x)] <- 0; x })
  }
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
  tau_scale <- if (is.null(prm$fam_tau_scale)) "hiu" else prm$fam_tau_scale
  if (identical(tau_scale, "member")) {   # Newton step for a per-member tau: divide by the observed mean MKT member count among HIUs with any
    nbar_tau <- { n_t <- obs_W$MKT; hw <- hu$W / hu$n_mod; max(sum(n_t) / sum(hw * (n_t > 0)), 1) }
  }

  shift <- function() fm_apply_shifters(tc$N, delta, cells, tau, if (seg_on) list(d = dseg, ex_num = ex_num, types = seg_types) else NULL,
                                        if (dual_on) list(g = gdual, ND = tc$ND, cells = dcells,
                                                          epo = if (epo_on) list(g = gepo, flag = eflag, cols = epo_cols) else NULL, dtype = prm$fam_ecd_dtype) else NULL,
                                        tau_scale = tau_scale)
  # ---- ECD dual-child shifter (Phase 4 T3d OR MediKids Phase B ecd_cal_mode; switch off: nothing below is created or read) ----
  ecd_mode <- if (!is.null(prm$ecd_cal_mode)) prm$ecd_cal_mode else "off"
  if (isTRUE(prm$fam_ecd_shifter) && !identical(ecd_mode, "off")) stop("Cannot set both fam_ecd_shifter = TRUE and ecd_cal_mode != \"off\".", call. = FALSE)
  dual_on <- isTRUE(prm$fam_ecd_shifter) || !identical(ecd_mode, "off")
  dual_update <- isTRUE(prm$fam_ecd_shifter) || identical(ecd_mode, "target")
  epo_on <- FALSE; newton_c <- FALSE
  if (isTRUE(prm$fam_ecd_shifter)) {
    if (is.null(tc$ND) || is.null(obs_dual)) stop("fam_ecd_shifter needs tc$ND (fm_type_counts(dual = TRUE)) and obs_dual.", call. = FALSE)
    Wd <- fm_dual_weights(fam)                                         # persons in cover D, H x J
    ii <- cbind(seq_len(nrow(hu)), obs_idx)
    obs_Wd <- Wd[ii]                                                   # dual persons under each HIU's observed alternative (always reachable)
    dcells <- fm_dual_cells(fam, prm, tc$ND[ii])
    dfac <- factor(dcells, levels = sort(unique(dcells)))
    gdual <- stats::setNames(rep(0, nlevels(dfac)), levels(dfac))
    dtgt <- c(tapply(obs_Wd, dfac, sum)); dtgt[is.na(dtgt)] <- 0
    if (any(dtgt <= 0)) stop("Dual cells with zero target: ", paste(names(dtgt)[dtgt <= 0], collapse = ", "), call. = FALSE)
    d_nbar <- { hw <- hu$W / hu$n_mod; x <- c(tapply(obs_Wd, dfac, sum)) / c(tapply(hw * (obs_Wd > 0), dfac, sum)); x[!is.finite(x)] <- 1; pmax(x, 1) }
    d_Wcell <- c(tapply(hu$W, dfac, sum))
    # T3d addendum 2: with dtype "mcd" and newton "consistent", nbar counts a D child as MCD (the shifter typing) and the step share uses the shifter-typed prediction.
    # Wcell (HIU weight per cell) does not involve member types. Residuals and targets stay in the reporting types. Default "as_reported": nothing changes.
    newton_c <- identical(prm$fam_ecd_dtype, "mcd") && identical(prm$fam_ecd_newton, "consistent")
    if (newton_c) {
      obs_Wc <- obs_W; obs_Wc$ESI <- pmax(obs_W$ESI - obs_Wd, 0); obs_Wc$MCD <- obs_W$MCD + obs_Wd
      nbar <- lapply(stats::setNames(types, types), function(t) {
        n_t <- obs_Wc[[t]]; any_t <- n_t > 0; hw <- hu$W / hu$n_mod
        x <- c(tapply(n_t, fac(t), sum)) / c(tapply(hw * any_t, fac(t), sum)); x[!is.finite(x)] <- 1; pmax(x, 1) })
    }
    # EPO constant in the Medicaid-only-kids segment: target = observed-alternative share on EPO1/EPO2 there (<1, so reachable)
    epo_cols <- c("EPO1", "EPO2"); gepo <- 0; eflag <- NULL; epo_on <- !identical(prm$fam_ecd_epo, "none")
    if (epo_on) {
      eflag <- fm_epo_segment(fam, prm$fam_ecd_epo); eW <- sum(hu$W * eflag)
      if (eW <= 0) stop("fam_ecd_epo: the segment is empty.", call. = FALSE)
      etgt <- sum(hu$W * eflag * (fm_alts[obs_idx] %in% epo_cols)) / eW
      if (!(etgt > 0 && etgt < 1)) stop(sprintf("fam_ecd_epo: observed EPO share %.3f in the segment is not in (0, 1).", etgt), call. = FALSE)
    }
    if (verbose) cat(sprintf("Dual (ECD) calibration: %d cells, %.2fM dual-child persons under the observed alternatives, %d HIUs observed on ECD%s\n",
                             nlevels(dfac), sum(obs_Wd) / 1e6, sum(fm_alts[obs_idx] %in% c("ECD1", "ECD2")),
                             if (epo_on) sprintf("; EPO %s segment %.2fM HIU-equivalents, observed EPO share %.3f", prm$fam_ecd_epo, eW / 1e6, etgt) else ""))
  } else if (!identical(ecd_mode, "off")) {
    if (is.null(tc$ND)) stop("ecd_cal_mode != \"off\" needs tc$ND (fm_type_counts(dual = TRUE)).", call. = FALSE)
    dcells <- rep("all", nrow(hu))
    dfac <- factor(dcells, levels = "all")
    if (identical(ecd_mode, "target")) {
      Wd <- fm_dual_weights(fam)
      gdual <- c(all = 0)
      dtgt <- c(all = prm$ecd_target_dual_m * 1e6)
      d_nbar <- c(all = 1.6)
      d_Wcell <- c(all = sum(hu$W))
      if (verbose) cat(sprintf("Phase B ECD target calibration: target %.2fM dual-child persons (single scalar g_dual)\n", prm$ecd_target_dual_m))
    } else {
      gdual <- c(all = -abs(prm$ecd_penalty))
      dtgt <- NULL
      if (verbose) cat(sprintf("Phase B ECD fixed penalty: %.0f $/dual child on ECD1/ECD2\n", gdual[["all"]]))
    }
  }
  # ---- segment intercepts (switch off: nothing below is created or read) ----
  seg_on <- isTRUE(prm$fam_segment)
  if (seg_on) {
    exposed <- fm_glitch_exposed(fam, prm); ex_num <- as.numeric(exposed)
    seg_wanted <- prm$fam_segment_types
    if (isTRUE(prm$regularize_shifters)) seg_wanted[seg_wanted == "MCD"] <- "MCD_elig"
    seg_types <- intersect(seg_wanted, types)
    dseg <- stats::setNames(rep(0, length(seg_types)), seg_types)
    seg_tgt <- sapply(seg_types, function(t) sum(obs_W[[t]][exposed]))
    if (any(seg_tgt <= 0)) stop("Segment target is zero for: ", paste(seg_types[seg_tgt <= 0], collapse = ", "), call. = FALSE)
    seg_W <- sum(hu$W[exposed])
    seg_nbar <- sapply(seg_types, function(t) max(sum(obs_W[[t]][exposed]) / sum((hu$W / hu$n_mod)[exposed & obs_W[[t]] > 0]), 1))
    if (verbose) cat(sprintf("Segment calibration: %d exposed HIUs, %.2fM persons\n", sum(exposed), sum(hu$W[exposed]) / 1e6))
  }
  tier_alts <- names(fm_tier)[!is.na(fm_tier)]
  mkt_tier_cols <- lapply(stats::setNames(tiers, tiers), function(x) mkt_cols[fm_tier[mkt_cols] == x])
  shift_fast <- function() {
    if (dual_on && identical(prm$fam_ecd_dtype, "mcd")) return(shift())
    Sh <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
    for (t in types) Sh <- Sh + tc$N[[t]] * cm_cell_value(delta[[t]], cidx[[t]])
    if (seg_on) for (t in seg_types) Sh <- Sh + tc$N[[t]] * (dseg[[t]] * ex_num)
    if (dual_on) {
      Sh <- Sh + tc$ND * unname(gdual[dcells])
      if (epo_on) for (a in epo_cols) Sh[, a] <- Sh[, a] + eflag * gepo
    }
    if (identical(tau_scale, "hiu")) {
      for (a in tier_alts) Sh[, a] <- Sh[, a] + tau[[fm_tier[[a]]]]
    } else {
      for (a in tier_alts) Sh[, a] <- Sh[, a] + tau[[fm_tier[[a]]]] * tc$N[[fm_tau_count_type(a)]][, a]
    }
    Sh
  }
  prior <- if (isTRUE(prm$regularize_shifters)) {
    lapply(stats::setNames(types, types), function(t) {
      p <- cm_shifter_prior(obs_W[[t]], cells[[t]])
      if (t == "MCD_rep") {
        p$strength <- pmax(p$strength, 0.005)
        p$center <- 0
      }
      p
    })
  }
  worst_by <- c(); r_mcd <- r_mcd_prev <- NULL
  for (it in seq_len(maxit)) {
    Pr <- probs(V0 + shift_fast(), A)
    worst <- 0
    for (t in types) {
      masses <- rowSums(Pr * tc$W[[t]])
      keep <- !is.na(cidx[[t]])
      pred <- stats::setNames(c(rowsum(masses[keep], cidx[[t]][keep], reorder = TRUE)), names(delta[[t]]))
      r <- log(tgt[[t]]) - log(pred)
      pred_j <- pred                                           # share used in the step; the reporting-type prediction unless newton "consistent" (T3d addendum 2)
      if (newton_c && t %in% c("ESI", "MCD")) { pd_t <- stats::setNames(c(rowsum(rowSums(Pr * Wd), cidx[[t]], reorder = TRUE)), names(delta[[t]])); pred_j <- if (t == "ESI") pred - pd_t else pred + pd_t }
      if (is.null(prior)) {
        delta[[t]] <- delta[[t]] + damping * r / (cm_choice_beta(prm) * nbar[[t]] * pmax(1 - pred_j / Wcell[[t]], 0.05))
        worst <- max(worst, abs(r))
      } else {
        adj <- cm_shifter_step(r, delta[[t]], cm_choice_beta(prm) * nbar[[t]] * pmax(1 - pred_j / Wcell[[t]], 0.05), prior[[t]])
        delta[[t]] <- delta[[t]] + damping * adj$step
        worst <- max(worst, abs(adj$residual))
      }
      if (t == "MCD") { r_mcd_prev <- r_mcd; r_mcd <- r }       # T3d addendum 2b: last two MCD residuals by cell, printed only on non-convergence (diagnostic; no effect on the iteration)
      if (trace_every > 0 && it %% trace_every == 0) worst_by[t] <- max(abs(r))
    }
    if (seg_on) for (t in seg_types) {
      pr <- sum(rowSums(Pr * tc$W[[t]])[exposed]); r_s <- log(seg_tgt[[t]]) - log(pr)
      # damped Newton-style step; the shifter acts on exposed HIUs only
      dseg[[t]] <- dseg[[t]] + prm$fam_segment_damp * r_s / (cm_choice_beta(prm) * seg_nbar[[t]] * pmax(1 - pr / seg_W, 0.05))
      worst <- max(worst, abs(r_s))
    }
    if (dual_update) {
      pd <- c(tapply(rowSums(Pr * Wd), dfac, sum)); r_d <- log(dtgt) - log(pd)
      gdual <- gdual + prm$fam_ecd_damp * r_d / (cm_choice_beta(prm) * d_nbar * pmax(1 - pd / d_Wcell, 0.05))
      worst <- max(worst, abs(r_d))
      if (epo_on) {
        pe <- sum(hu$W * eflag * rowSums(Pr[, epo_cols, drop = FALSE])) / eW; r_e <- log(etgt) - log(pe)
        gepo <- gepo + prm$fam_ecd_damp * r_e / (cm_choice_beta(prm) * pmax(1 - pe, 0.05))
        worst <- max(worst, abs(r_e))
      }
    }
    tp <- vapply(tiers, function(x) sum(Pr[, mkt_tier_cols[[x]]] * tc$W$MKT[, mkt_tier_cols[[x]]]), numeric(1))
    r_t <- log(prm$tier_share_target) - log(tp / sum(tp))
    tau <- if (identical(tau_scale, "member")) tau + prm$mu_family[["MKT"]] * r_t / (cm_choice_beta(prm) * nbar_tau) else tau + prm$mu_family[["MKT"]] * r_t / cm_choice_beta(prm)
    tau <- cm_tau_normalize(tau, prm)
    worst <- max(worst, abs(r_t))
    if (trace_every > 0 && it %% trace_every == 0)
      cat(sprintf("  iter %5d  max|log ratio| %.2e  by type: %s  tier %.1e\n", it, worst,
                  paste(sprintf("%s %.1e", names(worst_by), worst_by), collapse = ", "), max(abs(r_t))))
    if (worst < tol) break
  }
  if (worst >= tol) {
    dg <- if (!is.null(r_mcd_prev)) sprintf("\nMCD log residual by cell at iterations %d and %d (sign flip = 2-cycle): %s", it - 1L, it,
            paste(sprintf("%s: %+.2e -> %+.2e%s", names(r_mcd), r_mcd_prev, r_mcd, ifelse(sign(r_mcd_prev) != sign(r_mcd), " FLIP", "")), collapse = "; ")) else ""
    stop(sprintf("Calibration did not converge: max |log ratio| %.2e after %d iterations%s", worst, it, dg), call. = FALSE)
  }
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  cal <- list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt, shift = shift(),
              segment = if (seg_on) list(d = dseg, exposed = exposed, targets = seg_tgt) else NULL)
  # added ONLY when the switch is on, so an OFF calibration has exactly the old element set
  if (identical(tau_scale, "member")) cal$tau_scale <- "member"
  if (dual_on) cal$dual <- list(g = gdual, cells = dcells, targets = dtgt, dtype = prm$fam_ecd_dtype,
                                epo = if (epo_on) list(g = gepo, flag = eflag, cols = epo_cols, target = etgt, kind = prm$fam_ecd_epo) else NULL)
  cal
}
