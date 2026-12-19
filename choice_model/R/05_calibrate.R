# =============================================================================
# 05_calibrate.R
# Calibrate shifters (alternative-specific constants) so predicted base-year
# enrollment matches observed enrollment in each cell (spec s. 8). Units: dollars
# under the 2019 form; choice-index units under the 2021 log form (calibration L).
#
# Shifters: one per coverage group (MCD, ESI, MKT, OFF) per cell, applied to
# every alternative in the group, plus national tier offsets (bronze and gold
# relative to silver) shared by the marketplace and outside plans. Uninsured is
# the normalization (shifter 0). With one shifter per cell the base-year fit is
# exact by construction; under regularize_shifters (L), cells with little data
# are shrunk toward a prior and fit approximately. The base year is not a test of
# the model; policy responses are.
#
# Cells: age bands x income bands (CBO's age bands by default; Tebaldi's edges
# under prm$shifter_age_cuts, v0.2.5). A group's cell pools to the income
# band, then to the whole group, when it has fewer than min_cell_n observed
# choosers (unweighted), to avoid shifters driven by a handful of records.
#
# Algorithm: BLP-style contraction, delta += (log target - log predicted) / beta,
# with tier offsets stepped by mu / beta (within-nest sensitivity is beta / mu).
# =============================================================================

# Regularize low-information cells toward the weighted prior at the next
# available level. Effective sample size is Kish's n using observed weights.
cm_shifter_prior <- function(weight, cell) {
  sw <- tapply(weight, cell, sum)
  sw2 <- tapply(weight^2, cell, sum)
  n <- ifelse(sw2 > 0, sw^2 / sw2, 0)
  list(weight = c(sw), strength = c(0.1 * pmax(100 / pmax(n, 1) - 1, 0)))
}

cm_shifter_step <- function(r, delta, slope, prior) {
  if (is.null(prior)) return(list(step = r / slope, residual = r))
  k <- names(delta)
  band <- sub("\\|.*$", "", k)
  w <- prior$weight[k]
  w[!is.finite(w)] <- 0
  target <- if (!is.null(prior$center)) prior$center else vapply(seq_along(k), function(i) {
    other <- which(seq_along(k) != i & w > 0)
    siblings <- other[band[other] == band[i]]
    if (length(siblings)) other <- siblings
    if (length(other)) weighted.mean(delta[other], w[other]) else 0
  }, numeric(1))
  penalty <- prior$strength[k]
  penalty[!is.finite(penalty)] <- 0
  residual <- r - penalty * (delta - target)
  list(step = c(residual / (slope + penalty)), residual = c(residual))
}

# A pooled low-income taste cannot identify tastes at incomes with little
# statutory Medicaid experience. Use the memo's effective-sample threshold
# within the high-income support and a neutral prior outside that support.
# v0.2.5 (prereg item 5): shifter age bands. NULL cuts keep CBO's bands and labels exactly.
# v0.3 (W12): shifter_age_cuts_groups restricts custom cuts to named groups (NULL = all groups, bit-identical).
cm_age_band_labels <- function(cuts) c(sprintf("a_le%d", cuts[1]), sprintf("a_%d_%d", head(cuts, -1) + 1, cuts[-1]),
                                       sprintf("a_%dp", tail(cuts, 1) + 1))
cm_group_uses_cuts <- function(prm, group = NULL) {
  if (is.null(prm$shifter_age_cuts)) return(FALSE)
  if (is.null(prm$shifter_age_cuts_groups) || is.null(group)) return(TRUE)
  base_g <- if (group %in% c("MCD_elig", "MCD_rep")) "MCD" else group
  (group %in% prm$shifter_age_cuts_groups) || (base_g %in% prm$shifter_age_cuts_groups)
}
cm_age_levels_group <- function(prm, group = NULL) {
  if (cm_group_uses_cuts(prm, group)) cm_age_band_labels(prm$shifter_age_cuts) else c("a_le30", "a_31_50", "a_51p")
}
cm_age_levels <- function(prm) cm_age_levels_group(prm, NULL)
cm_age_band_group <- function(age, prm, group = NULL) {
  if (!cm_group_uses_cuts(prm, group)) return(data.table::fcase(age <= 30, "a_le30", age <= 50, "a_31_50", default = "a_51p"))
  cuts <- prm$shifter_age_cuts
  stopifnot(!is.unsorted(cuts))
  cm_age_band_labels(cuts)[findInterval(age, cuts, left.open = TRUE) + 1L]
}
cm_age_band <- function(age, prm) cm_age_band_group(age, prm, NULL)
# Cell keys: the FPL x age cell if it has min_cell_n observed choosers, else the FPL band, else "all" (unchanged rule).
# With shifter_pool_adjacent (and custom age cuts active for the group), a thin cell first takes the key of the more populated adjacent age
# band in the same FPL band when that band itself clears min_cell_n.
cm_pool_cells <- function(fpl, age, n_full, n_fpl, prm, group = NULL) {
  full <- paste(fpl, age, sep = "|")
  key <- unname(ifelse(unname(n_full[full]) >= prm$min_cell_n, full,
                       ifelse(unname(n_fpl[fpl]) >= prm$min_cell_n, fpl, "all")))
  if (isTRUE(prm$shifter_pool_adjacent) && cm_group_uses_cuts(prm, group)) {
    lv <- cm_age_band_labels(prm$shifter_age_cuts)
    thin <- which(!(unname(n_full[full]) >= prm$min_cell_n) %in% TRUE)
    if (length(thin)) {
      k <- match(age[thin], lv)
      nb <- function(j) {
        inside <- !is.na(j) & j >= 1 & j <= length(lv)
        lab <- ifelse(inside, paste(fpl[thin], lv[pmin(pmax(j, 1), length(lv))], sep = "|"), NA_character_)
        n <- unname(n_full[lab]); n[is.na(n) | !inside] <- -1
        list(lab = lab, n = n)
      }
      lo <- nb(k - 1L); hi <- nb(k + 1L)
      up <- hi$n > lo$n
      lab <- ifelse(up, hi$lab, lo$lab); n <- ifelse(up, hi$n, lo$n)
      use <- n >= prm$min_cell_n
      key[thin[use]] <- lab[use]
    }
  }
  key
}

cm_high_mcd_cells <- function(keys, high, age, observed_weight) {
  if (!any(high)) return(keys)
  coarse <- rep("high_income", sum(high))
  fine <- paste(coarse, age[high], sep = "|")
  n_eff <- function(cell) {
    w <- observed_weight[high]
    total <- tapply(w, cell, sum)
    squares <- tapply(w^2, cell, sum)
    c(total^2 / pmax(squares, 1))
  }
  n_fine <- n_eff(fine)
  n_coarse <- n_eff(coarse)
  keys[high] <- ifelse(n_fine[fine] >= 100, fine,
                        ifelse(n_coarse[coarse] >= 100, coarse, NA_character_))
  keys
}

cm_cal_groups <- function(d, split) {
  g <- cm_groups_of(d)
  if (split) c(g[g != "MCD"], "MCD_elig", "MCD_rep") else g
}

cm_rules_mcd <- function(d) d$medicaid_chip_elig_rules %in% TRUE

cm_cal_cols <- function(d, group) {
  cm_cols_of(d, if (group %in% c("MCD_elig", "MCD_rep")) "MCD" else group)
}

cm_cal_rows <- function(d, group) {
  if (group == "MCD_elig") cm_rules_mcd(d)
  else if (group == "MCD_rep") !cm_rules_mcd(d)
  else rep(TRUE, nrow(d))
}

cm_cal_obs <- function(d, group) {
  d$obs == if (group %in% c("MCD_elig", "MCD_rep")) "MCD" else group
}

cm_cell_map <- function(d, A, prm) {
  out <- list()
  for (g in cm_cal_groups(d, isTRUE(prm$regularize_shifters))) {
    cols <- cm_cal_cols(d, g)
    avail_g <- rowSums(A[, cols, drop = FALSE]) > 0 & cm_cal_rows(d, g)
    ab_g <- if (is.null(prm$shifter_age_cuts_groups)) d$age_band else cm_age_band_group(d$A_AGE, prm, g)
    full <- paste(d$fpl_band, ab_g, sep = "|")
    n_full <- c(tapply(cm_cal_obs(d, g) & avail_g, full, sum))      # c() drops tapply's array class
    n_fpl <- c(tapply(cm_cal_obs(d, g) & avail_g, d$fpl_band, sum))
    key <- cm_pool_cells(d$fpl_band, ab_g, n_full, n_fpl, prm, group = g)
    if (g == "MCD_elig") {
      key <- cm_high_mcd_cells(key, d$fpl >= 400, ab_g,
                               d$wgt * (cm_cal_obs(d, g) & avail_g))
    }
    # Every person keeps a cell key even where the group is unavailable in the
    # base year, so a policy that makes it available applies the right shifter.
    # (Before 2026-11-25 these keys were NA, which gave such people a shifter of 0.)
    if (g == "NDC") {                      # Route S: only rows with a PAR option (base classes on_plan, avail_all) carry an NDC cell (NA key: shifter 0)
      has <- d$par_row %in% c("on_plan", "avail_all")
      if (identical(prm$sg_par_cells, "cell_type")) {      # SENSITIVITY arm: cells x parent type, pooled with the same min_cell_n rule
        ty <- d$par_type; full2 <- paste(full, ty, sep = "|"); fpl2 <- paste(d$fpl_band, ty, sep = "|"); all2 <- paste("all", ty, sep = "|")
        n_full2 <- c(tapply(cm_cal_obs(d, g) & avail_g, full2, sum)); n_fpl2 <- c(tapply(cm_cal_obs(d, g) & avail_g, fpl2, sum))
        key <- unname(ifelse(unname(n_full2[full2]) >= prm$min_cell_n, full2, ifelse(unname(n_fpl2[fpl2]) >= prm$min_cell_n, fpl2, all2)))
      }
      key[!has] <- NA_character_
    }
    out[[g]] <- key
  }
  out
}

# Tier-offset normalization after a calibration step (prm$tau_norm; Step 2b consensus item 4). "S" (default) is the
# expression used since the tier offsets were built, so the default path is bit-identical. Shared with 09_family_calibrate.R.
cm_tau_normalize <- function(tau, prm) {
  nm <- if (is.null(prm$tau_norm)) "S" else prm$tau_norm
  switch(nm,
         S = tau - tau[["S"]],
         B = tau - tau[["B"]],
         sum0 = { s <- prm$tier_share_target[names(tau)]; tau - sum(s * tau) / sum(s) },
         stop("tau_norm must be \"S\", \"B\" or \"sum0\".", call. = FALSE))
}

cm_shift_matrix <- function(d, cells, delta, tau) {
  n <- nrow(d)
  alts <- cm_alts_of(d); grp <- cm_group_of(d); tier <- cm_tier_of(d)
  Sh <- matrix(0, n, length(alts), dimnames = list(NULL, alts))
  for (a in alts[-1]) {
    g <- grp[[a]]
    k <- cells[[g]]
    if (g == "MCD" && !is.null(delta$MCD_elig)) {
      v <- ifelse(cm_rules_mcd(d), delta$MCD_elig[cells$MCD_elig], delta$MCD_rep[cells$MCD_rep])
    } else {
      v <- delta[[g]][k]
    }
    v[is.na(v)] <- 0
    Sh[, a] <- v + (if (!is.na(tier[[a]])) tau[[tier[[a]]]] else 0)
  }
  Sh
}

cm_calibrate <- function(d, V0, A, prm, verbose = TRUE) {
  cells <- cm_cell_map(d, A, prm)
  w <- d$wgt
  groups <- names(cells)
  delta <- lapply(stats::setNames(groups, groups), function(g) {
    k <- sort(unique(stats::na.omit(cells[[g]])))
    stats::setNames(rep(0, length(k)), k)
  })
  tau <- c(B = 0, S = 0, G = 0)
  tgt <- lapply(stats::setNames(groups, groups), function(g) {
    t <- c(tapply(w * cm_cal_obs(d, g) * cm_cal_rows(d, g), factor(cells[[g]], levels = names(delta[[g]])), sum))
    t[is.na(t)] <- 0
    t
  })
  empty <- unlist(lapply(tgt, function(t) names(t)[t <= 0]))
  if (length(empty)) stop("Cells with zero target: ", paste(empty, collapse = ", "), call. = FALSE)
  # Route S assertions (R/21_nondep_par.R), BEFORE any iteration: target == feature under the observed alternatives (same function), per-cell existence.
  if (cm_par_on(d)) par_assert_targets(d, A, cells, delta, tgt)
  mkt_cols <- c("mB", "mS", "mG")
  # Newton-style step (see calibrate_shifters in 06_gnl.R): divide by beta * (1 - share).
  W_avail <- lapply(stats::setNames(groups, groups), function(g) {
    av <- rowSums(A[, cm_cal_cols(d, g), drop = FALSE]) > 0 & cm_cal_rows(d, g)
    c(tapply(w * av, factor(cells[[g]], levels = names(delta[[g]])), sum))
  })

  prior <- if (isTRUE(prm$regularize_shifters)) {
    lapply(stats::setNames(groups, groups), function(g)
      {
        p <- cm_shifter_prior(w * cm_cal_obs(d, g) * cm_cal_rows(d, g), cells[[g]])
        # A reporter-only cell can have observed participation of one, since
        # reporting itself makes Medicaid available. A weak prior avoids separation.
        if (g == "MCD_rep") {
          p$strength <- pmax(p$strength, 0.005)
          p$center <- 0
        }
        p
      })
  }
  by_group <- stats::setNames(numeric(length(groups) + 1L), c(groups, "tier"))
  for (it in seq_len(prm$calib_maxit)) {
    Pr <- nl_probs(V0 + cm_shift_matrix(d, cells, delta, tau), A, cm_nest_of(d)[cm_alts_of(d)], cm_mu_of(d, prm), cm_choice_beta(prm))
    worst <- 0
    for (g in groups) {
      if (g %in% c("MCD_elig", "MCD_rep")) {
        pred <- c(tapply(w * cm_cal_rows(d, g) * Pr[, "MCD"],
                         factor(cells[[g]], levels = names(delta[[g]])), sum))
      } else {
        pred <- cm_group_pred(Pr, d, g, w, cells[[g]], names(delta[[g]]))
      }
      r <- log(tgt[[g]]) - log(pred)
      adj <- cm_shifter_step(r, delta[[g]], cm_choice_beta(prm) * pmax(1 - pred / W_avail[[g]], 0.05), prior[[g]])
      delta[[g]] <- delta[[g]] + adj$step
      by_group[g] <- max(abs(adj$residual))
      worst <- max(worst, by_group[g])
    }
    tier_pred <- colSums(w * Pr[, mkt_cols]) / sum(w * Pr[, mkt_cols])
    r_t <- log(prm$tier_share_target) - log(tier_pred)
    tau <- tau + prm$mu[["MKT"]] * r_t / cm_choice_beta(prm)
    tau <- cm_tau_normalize(tau, prm)
    by_group["tier"] <- max(abs(r_t))
    worst <- max(worst, by_group["tier"])
    if (worst < prm$calib_tol) break
  }
  if (worst >= prm$calib_tol) stop(sprintf("Calibration did not converge: max residual %.2e after %d iterations (%s)",
                                             worst, it, paste(sprintf("%s %.2e", names(by_group), by_group), collapse = ", ")),
                                        call. = FALSE)
  if (verbose) cat(sprintf("Calibration converged in %d iterations (max |log ratio| %.1e)\n", it, worst))
  list(delta = delta, tau = tau, cells = cells, iterations = it, targets = tgt)
}

cm_predict <- function(d, V0, A, cal, prm) {
  nl_probs(V0 + cm_shift_matrix(d, cal$cells, cal$delta, cal$tau), A, cm_nest_of(d)[cm_alts_of(d)], cm_mu_of(d, prm), cm_choice_beta(prm))
}

# Weighted enrollment by coverage group (millions).
cm_enrollment <- function(d, Pr) {
  w <- d$wgt / 1e6
  out <- data.table::data.table(
    group = c("UN", "MCD", "ESI", "MKT", "OFF"),
    predicted = c(sum(w * Pr[, "UN"]), sum(w * Pr[, "MCD"]), sum(w * Pr[, "ESI"]),
                  sum(w * rowSums(Pr[, c("mB", "mS", "mG")])), sum(w * rowSums(Pr[, c("oB", "oS", "oG")]))),
    observed = c(sum(w * (d$obs == "UN")), sum(w * (d$obs == "MCD")), sum(w * (d$obs == "ESI")),
                 sum(w * (d$obs == "MKT")), sum(w * (d$obs == "OFF")))
  )
  # Route S (addendum 1): PAR mass on its OWN line beside ESI (not folded into ESI); observed = the on-plan nondependents (obs NDC)
  if (cm_par_on(d)) out <- rbind(out, data.table::data.table(group = "PAR", predicted = sum(w * Pr[, "PAR"]), observed = sum(w * (d$obs == "NDC"))))
  out
}
