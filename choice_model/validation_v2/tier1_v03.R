# =============================================================================
# choice_model/validation_v2/tier1_v03.R
# PROMPT Core v0.3 Tier 1 moments (9 household moments + AFG holders_drop).
# Preregistration: docs/prereg_v03.md (Sections 2.2, 3.2, 6).
# Needs: choice_model/R/*.R, tier1_household.R, tier1_offer_crosswalk.R,
#        tier1_offer_experiment.R, tier1_v025.R.
# =============================================================================

# Tebaldi (2025, RES 92) Online Appendix Tables S2 & S3 (verified against PDF,
# docs/research/v03_sources.md lines 20-26):
# alpha_t(z) = a0 + a1 * fpl_pct, with premium in $000/yr (2014-17$)
# and income in % FPL (100-400, mean 214.2 from Table 2).
V03_TEBALDI_S23 <- list(
  `2014` = data.table::data.table(
    bin = 1:7,
    a0 = c(2.309, 1.769, 1.525, 1.536, 1.359, 1.321, 0.917),
    a1 = c(-0.00151, 0.000881, -0.0000874, 0.000886, 0.000781, -0.000109, 0.000142)
  ),
  `2015` = data.table::data.table(
    bin = 1:7,
    a0 = c(2.191, 1.820, 1.512, 1.799, 1.472, 1.036, 1.209),
    a1 = c(-0.00265, -0.00133, -0.00111, -0.000939, -0.00000543, 0.00102, -0.000408)
  ),
  `2016` = data.table::data.table(
    bin = 1:7,
    a0 = c(1.725, 1.357, 1.526, 1.560, 1.310, 1.169, 0.895),
    a1 = c(-0.00213, -0.00134, -0.00121, -0.00154, -0.000918, -0.000450, -0.000212)
  ),
  `2017` = data.table::data.table(
    bin = 1:7,
    a0 = c(1.361, 1.238, 1.029, 1.256, 1.236, 1.106, 0.807),
    a1 = c(0.000563, 0.00138, 0.000774, -0.00000953, -0.000400, 0.0000457, 0.000297)
  )
)

V03_EXPECTED_YR_SLOPES <- c(`2014` = 0.01374, `2015` = -0.08503, `2016` = -0.21072, `2017` = 0.04991)

v03_age_bin <- function(age) {
  out <- rep(NA_integer_, length(age))
  for (i in seq_len(nrow(V025_TB))) {
    out[age >= V025_TB$start[i] & age <= V025_TB$end[i]] <- i
  }
  out
}

# Build frozen baseline Tebaldi universe (masks, enrollment weights, base premiums/CSR)
# from the locked v0.2.5 baseline so the income-slope regression holds sample, weights,
# subsidies, and CSR tiers strictly fixed across candidate parameter evaluations.
v03_build_frozen_ref <- function(S, F, base, prm_ref = NULL) {
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  stopifnot(!is.unsorted(m$h), "hiu_member_type" %in% names(m))
  has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
  hc <- F$fam$held_constant
  if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]

  in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
  s_bin <- v03_age_bin(s$A_AGE)
  us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0 & !is.na(s_bin)
  s_idx <- which(us)
  s_w <- s$wgt[s_idx] * rowSums(base$sP[s_idx, tier1_market_s, drop = FALSE])

  m_bin <- v03_age_bin(m$A_AGE)
  uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h] & !is.na(m_bin)
  member_mkt <- vapply(tier1_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  m_idx <- which(uf)
  m_mkt_p <- Reduce(`+`, lapply(seq_along(tier1_market_f), function(j) {
    base$fP[m$h[m_idx], tier1_market_f[j]] * member_mkt[m_idx, j]
  }))
  m_w <- m$wgt[m_idx] * m_mkt_p
  n_mkt_mS <- c(rowsum(as.numeric(fm_member_cover(m, "mS") == "F"), m$h, reorder = TRUE))

  # Compute exact matched Tebaldi target slope by projecting published alpha_t(a, f)
  # onto log(fpl_proj) + age_bin FE on the identical weighted support across 2014-2017.
  fpl_all <- c(s$fpl_proj[s_idx], h$fpl_proj[m$h[m_idx]])
  bin_all <- c(s_bin[s_idx], m_bin[m_idx])
  w_all <- c(s_w, m_w)
  fit_tb <- function(mask) {
    vapply(names(V03_TEBALDI_S23), function(yr) {
      tb <- V03_TEBALDI_S23[[yr]]
      al <- tb$a0[bin_all] + tb$a1[bin_all] * fpl_all
      ok <- mask & is.finite(al) & al > 0 & w_all > 0
      fit <- stats::lm(log(al[ok]) ~ log(fpl_all[ok]) + factor(bin_all[ok]), weights = w_all[ok])
      unname(stats::coef(fit)[["log(fpl_all[ok])"]])
    }, numeric(1))
  }
  yr_slopes <- fit_tb(rep(TRUE, length(w_all)))
  stopifnot(max(abs(yr_slopes - V03_EXPECTED_YR_SLOPES[names(yr_slopes)])) < 5e-4)

  # Optional positive-alpha matched-support cross-check (exact same mask where model alpha > 0)
  yr_slopes_pos <- NULL; pos_base <- NULL; partial_floor_share <- NA_real_
  if (!is.null(prm_ref)) {
    sp0 <- base$sp; sp1 <- sp0; sp1$C[, "mS"] <- sp1$C[, "mS"] + V025_TB_SHOCK
    al_s <- -(cm_base_utility(S$d, prm_ref, sp1, S$mom)[s_idx, "mS"] -
              cm_base_utility(S$d, prm_ref, sp0, S$mom)[s_idx, "mS"]) / 0.120
    fp0 <- base$fp; fp1 <- fp0; fp1$C[, "mS"] <- fp1$C[, "mS"] + V025_TB_SHOCK * n_mkt_mS
    al_f <- (-(fm_base_utility(F$fam, prm_ref, fp1, F$mom)[, "mS"] -
               fm_base_utility(F$fam, prm_ref, fp0, F$mom)[, "mS"]) / (0.120 * pmax(n_mkt_mS, 1)))[m$h[m_idx]]
    al_all <- c(al_s, al_f)
    pos_base <- is.finite(al_all) & al_all > 0 & w_all > 0
    yr_slopes_pos <- fit_tb(pos_base)
    # Partial-floor share: share of weighted observations with >= 1 health state hitting log_cons_floor
    s_costs <- cm_log_costs(S$d, prm_ref, sp0, S$mom)$mS[s_idx, , drop = FALSE]
    s_hit <- rowSums((S$d$income[s_idx] - sp0$C[s_idx, "mS"] - s_costs) <= prm_ref$log_cons_floor) > 0
    f_costs <- fm_log_costs(F$fam, fp0, F$mom)$mS
    f_sc <- fm_log_scale(F$fam$hiu)
    f_hit_h <- rowSums((F$fam$hiu$income - fp0$C[, "mS"] - f_costs) <= prm_ref$log_cons_floor * f_sc) > 0
    hit_all <- c(s_hit, f_hit_h[m$h[m_idx]])
    partial_floor_share <- sum(w_all[hit_all]) / sum(w_all)
  }

  list(
    sp = base$sp,
    fp = base$fp,
    s_idx = s_idx,
    s_fpl = s$fpl_proj[s_idx],
    s_bin = s_bin[s_idx],
    s_w = s_w,
    m_idx = m_idx,
    m_h = m$h[m_idx],
    m_fpl = h$fpl_proj[m$h[m_idx]],
    m_bin = m_bin[m_idx],
    m_w = m_w,
    n_mkt_mS = n_mkt_mS,
    pos_base = pos_base,
    partial_floor_share = partial_floor_share,
    tb_yr_slopes = yr_slopes,
    tb_inc_target = mean(yr_slopes),
    tb_inc_se = stats::sd(yr_slopes) / sqrt(length(yr_slopes)),
    tb_inc_target_pos = if (!is.null(yr_slopes_pos)) mean(yr_slopes_pos) else NA_real_,
    tb_inc_se_pos = if (!is.null(yr_slopes_pos)) stats::sd(yr_slopes_pos) / sqrt(length(yr_slopes_pos)) else NA_real_
  )
}

# Model analogue of Tebaldi's income slope on the frozen baseline universe.
# Perturbs mS by +V025_TB_SHOCK ($120 in 2014-17$, $165.56 in 2026$) per covered
# Marketplace member, divides -Delta V by 0.120 * n_mkt (per $1,000 in 2014-17$),
# and runs identical age-FE WLS: log(alpha_tilde) ~ log(fpl_proj) + factor(age_bin).
v03_income_slope <- function(S, F, prm, frozen_ref, tb_shock = V025_TB_SHOCK) {
  sp0 <- frozen_ref$sp
  sp1 <- sp0; sp1$C[, "mS"] <- sp1$C[, "mS"] + tb_shock
  Vs0 <- cm_base_utility(S$d, prm, sp0, S$mom)[frozen_ref$s_idx, "mS"]
  Vs1 <- cm_base_utility(S$d, prm, sp1, S$mom)[frozen_ref$s_idx, "mS"]
  al_s <- -(Vs1 - Vs0) / 0.120

  fp0 <- frozen_ref$fp
  fp1 <- fp0; fp1$C[, "mS"] <- fp1$C[, "mS"] + tb_shock * frozen_ref$n_mkt_mS
  Vf0 <- fm_base_utility(F$fam, prm, fp0, F$mom)[, "mS"]
  Vf1 <- fm_base_utility(F$fam, prm, fp1, F$mom)[, "mS"]
  al_fh <- -(Vf1 - Vf0) / (0.120 * pmax(frozen_ref$n_mkt_mS, 1))
  al_f <- al_fh[frozen_ref$m_h]

  al <- c(al_s, al_f)
  fpl <- c(frozen_ref$s_fpl, frozen_ref$m_fpl)
  bin <- c(frozen_ref$s_bin, frozen_ref$m_bin)
  w <- c(frozen_ref$s_w, frozen_ref$m_w)

  pos <- is.finite(al) & al > 0 & w > 0
  zero_share <- if (sum(w) > 0) sum(w[!pos]) / sum(w) else 0
  fit <- stats::lm(log(al[pos]) ~ log(fpl[pos]) + factor(bin[pos]), weights = w[pos])
  slope <- unname(stats::coef(fit)[["log(fpl[pos])"]])
  attr(slope, "zero_floor_share") <- zero_share
  slope
}

v03_targets <- function(frozen_ref) {
  c(V025_TARGETS, tb_inc_slope = frozen_ref$tb_inc_target)
}

v03_se <- function(frozen_ref) {
  c(V025_SE, tb_inc_slope = frozen_ref$tb_inc_se)
}

# Full 9-moment Tier 1 household vector (7 Tebaldi ages + CommCare + matched Tebaldi income slope).
v03_moments <- function(S, F, prm, sched, base, frozen_ref, takeup = FALSE) {
  m8 <- v025_moments(S, F, prm, sched, base, takeup = takeup)
  inc <- v03_income_slope(S, F, prm, frozen_ref)
  zf <- attr(inc, "zero_floor_share")
  if (takeup) {
    m8$m <- c(m8$m, tb_inc_slope = as.numeric(inc))
    m8$zero_floor_share <- zf
    return(m8)
  }
  out <- c(m8, tb_inc_slope = as.numeric(inc))
  attr(out, "zero_floor_share") <- zf
  out
}

v03_z <- function(m, frozen_ref) {
  tgt <- v03_targets(frozen_ref)
  se <- v03_se(frozen_ref)
  (m[names(tgt)] - tgt) / se
}

v03_loss <- function(m, frozen_ref) sum(v03_z(m, frozen_ref)^2)

# ---- Employer-offer AFG holders_drop (prereg Section 2.2) ----
# Computes private-sector matched offer holders' 10% ESI premium shock signal
# using eo_firm_changes(..., prm = prm) and eo_firm_rates().
tier1_v03_holders_signal <- function(p, S, F, prm, sched, firms) {
  V0 <- eo_setup(S, F, prm)
  holders <- eo_holders(p, S, F, prm)
  dw_h <- tier1_offer_changes(S, F, V0, prm, sched, holders)
  firm_dw <- eo_firm_changes(firms, holders$pid, dw_h, prm = prm)
  h <- eo_firm_rates(data.table::copy(holders), firms)
  j <- match(h$pid, firms$workers$pid)
  h[, `:=`(
    dW = dw_h,
    dWbar = firm_dw,
    matched_firms = !is.na(j),
    private_firms = ifelse(!is.na(j), firms$workers$private[j] %in% TRUE, NA)
  )]
  # Universe diagnostics by size bin
  priv_matched <- h[matched_firms == TRUE & private_firms == TRUE]
  w_priv <- firms$workers[private == TRUE]
  diag <- merge(
    w_priv[, .(exp_offers_m = sum(wgt * P0) / 1e6, obs_offers_m = sum(wgt * offer) / 1e6, workers_m = sum(wgt) / 1e6), by = .(firm_size = size)],
    priv_matched[, .(matched_holders_m = sum(wgt) / 1e6, mean_P0 = stats::weighted.mean(P0, wgt),
                     mean_dWbar = stats::weighted.mean(dWbar, wgt),
                     pos_signal_share = sum(wgt[dWbar > 0]) / sum(wgt)), by = firm_size],
    by = "firm_size", all = TRUE
  )
  has_cow <- "PEIO1COW" %in% names(h)
  unm_pub_m <- if (has_cow) h[matched_firms == FALSE & PEIO1COW %in% 1:3, sum(wgt) / 1e6] else NA_real_
  unm_priv_m <- if (has_cow) h[matched_firms == FALSE & PEIO1COW %in% 4:5, sum(wgt) / 1e6] else NA_real_
  list(
    holders = h,
    priv_matched = priv_matched,
    unmatched_m = h[matched_firms == FALSE, sum(wgt) / 1e6],
    unmatched_private_m = unm_priv_m,
    unmatched_public_m = unm_pub_m,
    public_matched_m = h[matched_firms == TRUE & private_firms == FALSE, sum(wgt) / 1e6],
    diag = diag
  )
}

# AFG elasticities on private-sector matched offer holders using actual clipped drop d = max(0, 1 - P1/P0).
# When include_unmatched = TRUE, adds ONLY unmatched private wage-and-salary holders (PEIO1COW %in% 4:5).
tier1_v03_holders_elasticities <- function(hsig, kappa, crosswalk, price_change = 0.10, include_unmatched = FALSE) {
  sub <- if (isTRUE(include_unmatched)) {
    h <- hsig$holders
    if ("PEIO1COW" %in% names(h)) {
      h[(matched_firms == TRUE & private_firms == TRUE) | (matched_firms == FALSE & PEIO1COW %in% 4:5)]
    } else {
      h[matched_firms == TRUE & private_firms == TRUE]
    }
  } else {
    hsig$priv_matched
  }
  k_map <- c(lt25 = kappa[[1]], s25_99 = kappa[[1]], s100_999 = kappa[[2]], s1000p = kappa[[3]])
  k_i <- unname(k_map[sub$firm_size])
  P1 <- stats::plogis(stats::qlogis(sub$P0) + k_i * sub$dWbar)
  d <- pmax(0, 1 - P1 / sub$P0)
  idx <- match(sub$firm_size, rownames(crosswalk))
  stopifnot(!anyNA(idx))
  memb <- crosswalk[idx, , drop = FALSE]
  w <- sub$wgt
  denom <- colSums(memb * w)
  stopifnot(all(denom > 0))
  colSums(memb * (w * (-d))) / denom / price_change
}

# Cross-check sensitivity (prereg Section 2.2): corrected all-private-workers AFG formula.
# Fixes Defect 1 (unmatched private workers receive coworker M signal rather than 0) and
# Defect 2 (non-offering private workers receive counterfactual employer-premium shock
# weighted by their modeled ESI take-up probability and consistent single/family tier under the offer).
tier1_v03_all_workers_fixed_signal <- function(p, S, F, prm, sched, firms) {
  V0 <- eo_setup(S, F, prm)
  holders <- eo_holders(p, S, F, prm)
  plans <- build_plan_designs(p, prm)
  gain <- eo_gain_universe(S, F, p, prm, plans)
  dw_h <- tier1_offer_changes(S, F, V0, prm, sched, holders)
  dw_nh_ee <- tier1_offer_changes(gain$S, gain$F, gain$V0, prm, sched, gain$nh)
  e_g <- eval_both(gain$S, gain$F, prm, sched, 1)
  nh <- gain$nh
  p_take <- numeric(nrow(nh)); er_net <- numeric(nrow(nh))
  is_s <- nh$src == "s"
  if (any(is_s)) {
    rs <- nh$row[is_s]
    p_take[is_s] <- e_g$sP[rs, "ESI"]
    er_s <- if (cm_esi_is_flat(prm)) cm_esi_pt_er_flat(prm)$single else gain$S$d$esi_er_s[rs]
    er_net[is_s] <- cm_esi_pt_wage(er_s, prm, wages = gain$S$d$WSAL_VAL[rs]) * (1 - gain$S$d$mtr[rs])
  }
  for (k in 1:2) {
    ik <- nh$src == paste0("f", k)
    if (!any(ik)) next
    rf <- nh$row[ik]
    hu <- gain$F$fam$hiu
    mem <- gain$F$fam$mem
    wages_k <- mem$WSAL_VAL[match(hu[[paste0("pid", k)]][rf], mem$pid)]
    p_ef <- e_g$fP[rf, paste0("EF", k)] + e_g$fP[rf, paste0("ECD", k)]
    p_epo <- e_g$fP[rf, paste0("EPO", k)]
    s_alts <- c(paste0("S", k), "S12", paste0("SPO", k), "SPO12", paste0("SM", k, c("B", "S", "G")))
    p_slf <- rowSums(e_g$fP[rf, s_alts, drop = FALSE])
    # Match 08_family_utility.R:159-161 tier rule: EF/ECD use family iff n_mod >= 2; EPO uses family iff n_off >= 2
    p_fam_tier <- p_ef * (hu$n_mod[rf] >= 2L) + p_epo * (hu$n_off[rf] >= 2L)
    p_slf_tier <- p_slf + p_ef * (hu$n_mod[rf] < 2L) + p_epo * (hu$n_off[rf] < 2L)
    er_s <- if (cm_esi_is_flat(prm)) cm_esi_pt_er_flat(prm)$single else hu[[paste0("esi_er_s", k)]][rf]
    er_f <- if (cm_esi_is_flat(prm)) cm_esi_pt_er_flat(prm)$family else hu[[paste0("esi_er_f", k)]][rf]
    mtr_k <- hu[[paste0("mtr", k)]][rf]
    w_s <- cm_esi_pt_wage(er_s, prm, wages = wages_k) * (1 - mtr_k)
    w_f <- cm_esi_pt_wage(er_f, prm, wages = wages_k) * (1 - mtr_k)
    p_tot <- p_fam_tier + p_slf_tier
    p_take[ik] <- p_tot
    er_net[ik] <- ifelse(p_tot > 0, (p_fam_tier * w_f + p_slf_tier * w_s) / p_tot, 0)
  }
  dw_nh_fixed <- dw_nh_ee - 0.10 * p_take * er_net
  ids <- c(holders$pid, nh$pid)
  vals <- c(dw_h, dw_nh_fixed)
  worker <- firms$workers
  idx <- match(ids, worker$pid)
  use <- which(!is.na(idx))
  sig_mat <- matrix(0, nrow(worker), 2L)
  sig_mat[idx[use], 1L] <- vals[use]
  sig_mat[idx[use], 2L] <- 1
  M <- eo_firm_matrix(firms, prm)
  mix <- as.matrix(M %*% sig_mat)
  n_cow <- c(8, 24, 48, 72)[worker$size_id]
  mix <- mix * n_cow + sig_mat
  ifelse(mix[, 2L] > 0, mix[, 1L] / mix[, 2L], 0)
}

# Fit 3 AFG kappa parameters to target offer elasticities under "holders_drop", "legacy",
# "holders_plus_unmatched", or "all_workers_fixed".
tier1_fit_kappa <- function(p, S, F, prm, sched, firms, crosswalk, offer_spec,
                            k_init, mode = c("holders_drop", "legacy", "holders_plus_unmatched", "all_workers_fixed")) {
  mode <- match.arg(mode)
  kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
  if (mode == "legacy") {
    sig <- tier1_firm_signal(p, S, F, prm, sched, firms)
    eval_fn <- function(k) tier1_offer_moments(sig, stats::setNames(k, kappa_names), firms, crosswalk)[offer_spec$moment]
    extra <- NULL
  } else if (mode == "all_workers_fixed") {
    sig <- tier1_v03_all_workers_fixed_signal(p, S, F, prm, sched, firms)
    eval_fn <- function(k) tier1_offer_moments(sig, stats::setNames(k, kappa_names), firms, crosswalk)[offer_spec$moment]
    extra <- NULL
  } else {
    hsig <- tier1_v03_holders_signal(p, S, F, prm, sched, firms)
    inc_un <- (mode == "holders_plus_unmatched")
    eval_fn <- function(k) tier1_v03_holders_elasticities(hsig, stats::setNames(k, kappa_names), crosswalk, include_unmatched = inc_un)[offer_spec$moment]
    extra <- hsig
  }
  loss_fn <- function(k) sum(((eval_fn(k) - offer_spec$target) / offer_spec$se)^2)
  fit <- stats::optim(k_init, loss_fn, method = "L-BFGS-B", lower = rep(0, 3),
                      control = list(factr = 1e2, parscale = pmax(k_init, 1e-5)))
  k_new <- stats::setNames(fit$par, kappa_names)
  o_new <- eval_fn(k_new)
  list(kappa = k_new, moments = o_new, loss = loss_fn(k_new), convergence = fit$convergence, extra = extra)
}

# Thin/pooled-cell diagnostic for stop rule 5 (pooled MKT weight in 138-400% FPL < 10%).
# Compares actual calibrated cell key against own (fpl_band | age_band_MKT), catching BOTH
# FPL-band pooling and adjacent-age pooling.
v03_thin_mkt_share <- function(S, F, prm) {
  d <- S$d
  ab_s <- if (is.null(prm$shifter_age_cuts_groups)) d$age_band else cm_age_band_group(d$A_AGE, prm, "MKT")
  own_s <- paste(d$fpl_band, ab_s, sep = "|")
  s_u <- is.finite(d$fpl_proj) & d$fpl_proj >= 138 & d$fpl_proj <= 400
  s_pooled <- is.na(S$cal$cells$MKT) | S$cal$cells$MKT != own_s
  s_w <- d$wgt * (d$obs == "MKT")
  s_share <- sum(s_w[s_u & s_pooled]) / sum(s_w[s_u])

  hu <- F$fam$hiu; mem <- F$fam$mem
  ab_f <- if (is.null(prm$shifter_age_cuts_groups)) hu$age_band else cm_age_band_group(hu$head_age, prm, "MKT")
  own_f <- paste(hu$fpl_band, ab_f, sep = "|")
  f_u <- is.finite(hu$fpl_proj[mem$h]) & hu$fpl_proj[mem$h] >= 138 & hu$fpl_proj[mem$h] <= 400
  f_pooled <- is.na(F$cal$cells$MKT[mem$h]) | F$cal$cells$MKT[mem$h] != own_f[mem$h]
  f_w <- mem$wgt * (mem$obs_type == "MKT")
  f_share <- sum(f_w[f_u & f_pooled]) / sum(f_w[f_u])
  c(singles = s_share, families = f_share)
}
