# =============================================================================
# moments.R: the published estimates the model is calibrated to, and the model's own version of each.
#   Tebaldi (2025), seven age groups: how much Marketplace enrollment falls when premiums rise $120 a year (2014-17 dollars)
#   Tebaldi (2025), by income: how price sensitivity changes with income
#   Finkelstein, Hendren and Shepard (2019): enrollment after a $39 a month premium increase in Massachusetts' CommCare
#   Abraham, Feldman and Graven (2014): employer offers after a 10% increase in the after-tax price, by firm size
# Shocks are restated in 2026 dollars with the CPI-U. Needs choice_model/R/. The fit itself is in fit.R.
# =============================================================================


lit_market_s <- c("mB", "mS", "mG")
lit_market_f <- c(lit_market_s, grep("^SM[12]", fm_alts, value = TRUE))

lit_market_experiment <- function(S, F, sched) {
  ages <- c(26, 32, 38, 56, 62)
  ends <- c(31, 37, 43, 61, 64)
  bands <- function(age, fhs) {
    band <- vapply(seq_along(ages), function(i) age >= ages[i] & age <= ends[i],
                   logical(length(age)))
    colnames(band) <- paste("tebaldi", ages, ends, sep = "_")
    cbind(commcare_any_beta = fhs, band)
  }
  s <- S$d
  m <- F$fam$mem
  h <- F$fam$hiu
  s_eligible <- s$A_AGE >= 19 & s$A_AGE <= 64 & s$fpl < 200 &
    s$ptc_base_elig & s$fpl_proj <= sched$max_fpl
  f_eligible <- m$A_AGE >= 19 & m$A_AGE <= 64 & h$fpl[m$h] < 200 &
    m$ptc_elig_m & h$fpl_proj[m$h] <= sched$max_fpl
  stopifnot(!anyNA(s_eligible), !anyNA(f_eligible), !is.unsorted(m$h))
  s_bands <- bands(s$A_AGE, s_eligible)
  f_bands <- bands(m$A_AGE, f_eligible)
  mkt <- vapply(lit_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  list(s_weights = s_bands * s$wgt,
       f_weights = lapply(seq_along(lit_market_f), function(j) {
         rowsum(f_bands * m$wgt * mkt[, j], m$h, reorder = FALSE)
       }),
       fhs_s = 468 * s_eligible,
       fhs_f = 468 * rowsum(mkt * f_eligible, m$h, reorder = FALSE),
       tebaldi_s = 120,
       tebaldi_f = 120 * rowsum(mkt * 1, m$h, reorder = FALSE))
}

lit_choice_after_charge <- function(S, F, prm, base, sA, fA, s_charge, f_charge) {
  sp <- base$sp
  fp <- base$fp
  sp$C <- sp$C + s_charge
  fp$C <- fp$C + f_charge
  list(sP = cm_predict(S$d, cm_base_utility(S$d, prm, sp, S$mom, sA), sA, S$cal, prm),
       fP = F$probs(fm_base_utility(F$fam, prm, fp, F$mom, fA) + F$cal$shift, fA))
}

lit_esi_f_cost <- function(fp) {
  cost <- fp$C
  cost[, c(lit_market_s, "oB", "oS", "oG")] <- 0
  for (k in 1:2) cost[, paste0("SM", k, c("B", "S", "G"))] <- fp$C[, paste0("S", k)]
  cost
}

# ---- Household moments: age and CommCare ----

#   Tebaldi (2025) Table 3 row 3, seven bins, on Tebaldi's universe: Marketplace members 26-64, benchmark PTC > 0,
#   138-400% FPL projected income, HIU with no dependent (hiu_member_type 3). Shock: $120/yr per covered Marketplace
#   member in 2014-17 dollars, at 2026 CPI-U (first-half 2026 index over the 2014-17 annual mean; the d28c70a method).
#   CommCare (Finkelstein, Hendren and Shepard 2019): the existing design (eligible adults < 200% FPL, $39/month per
#   adult), with the 2011 charge restated in 2026 CPI-U dollars (2011 annual CPI-U 224.939; FHS prices are FY2011).
LIT_CPI_2026H1 <- 330.724
LIT_TB_SHOCK <- 120 * LIT_CPI_2026H1 / mean(c(236.736, 237.017, 240.007, 245.120))   # 165.555
LIT_FHS_SHOCK <- 468 * LIT_CPI_2026H1 / 224.939                                      # 688.09 per year
LIT_TB <- data.table::data.table(
  moment = paste0("tb_", c("26_31", "32_37", "38_43", "44_49", "50_55", "56_61", "62_64")),
  start = c(26, 32, 38, 44, 50, 56, 62), end = c(31, 37, 43, 49, 55, 61, 64),
  target = c(-7.434, -6.822, -6.552, -5.690, -4.860, -3.832, -3.137),
  se = c(0.203, 0.224, 0.215, 0.136, 0.108, 0.097, 0.078),
  knot = c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63))
LIT_TARGETS <- c(setNames(LIT_TB$target, LIT_TB$moment), commcare = -25.5319149)
LIT_SE <- c(setNames(LIT_TB$se, LIT_TB$moment), commcare = 7.44680851)
LIT_CUTS <- c(25, 31, 37, 43, 49, 55, 61)

lit_age_moments <- function(S, F, prm, sched, base, takeup = FALSE, tb_shock = LIT_TB_SHOCK, fhs_shock = LIT_FHS_SHOCK) {
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  stopifnot(!is.unsorted(m$h), "hiu_member_type" %in% names(m))
  sA <- cm_availability(s, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, prm)
  # Dependents among modeled members and held-constant members of the same HIU: Tebaldi excludes any HIU
  # with a dependent, whatever that dependent's coverage.
  has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
  hc <- F$fam$held_constant
  if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
  in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
  us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
  uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]   # member credit-eligible
  member_mkt <- vapply(lit_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  bins <- function(age, w, keep) vapply(seq_len(nrow(LIT_TB)), function(i) w * keep * (age >= LIT_TB$start[i] & age <= LIT_TB$end[i]),
                                        numeric(length(age)))
  # Columns: seven Tebaldi bins, then CommCare (existing design's eligibility column).
  design <- lit_market_experiment(S, F, sched)
  sw <- cbind(bins(s$A_AGE, s$wgt, us), commcare = design$s_weights[, "commcare_any_beta"])
  fw0 <- bins(m$A_AGE, m$wgt, uf)
  fw <- lapply(seq_along(lit_market_f), function(j) cbind(rowsum(fw0 * member_mkt[, j], m$h, reorder = FALSE),
                                                              design$f_weights[[j]][, "commcare_any_beta"]))
  enrolled <- function(e) colSums(sw * rowSums(e$sP[, lit_market_s, drop = FALSE])) +
    Reduce(`+`, lapply(seq_along(lit_market_f), function(j) colSums(fw[[j]] * e$fP[, lit_market_f[j]])))
  shock <- function(s_amt, f_amt) {
    s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
    s_charge[, lit_market_s] <- s_amt; f_charge[, lit_market_f] <- f_amt
    lit_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  }
  b0 <- enrolled(base)
  stopifnot(all(b0 > 0))
  n_mkt <- rowsum(member_mkt * 1, m$h, reorder = FALSE)
  e_tb <- enrolled(shock(tb_shock, tb_shock * n_mkt))
  e_fhs <- enrolled(shock(design$fhs_s * fhs_shock / 468, design$fhs_f * fhs_shock / 468))
  out <- c(setNames(unname(100 * (e_tb[1:7] / b0[1:7] - 1)), LIT_TB$moment), commcare = unname(100 * (e_fhs[8] / b0[8] - 1)))
  if (!takeup) return(out)
  pm <- rowSums(base$sP[, lit_market_s, drop = FALSE]); po <- rowSums(base$sP[, c("oB", "oS", "oG"), drop = FALSE])
  pu <- base$sP[, "UN"]
  fcov <- function(code, alts) Reduce(`+`, lapply(alts, function(a) base$fP[m$h, a] * (fm_member_cover(m, a) == code)))
  fm_ <- fcov("F", lit_market_f); fo <- fcov("F", c("oB", "oS", "oG")); fu <- fcov("U", fm_alts)
  sb <- bins(s$A_AGE, s$wgt, us); fb <- bins(m$A_AGE, m$wgt, uf)
  q <- (colSums(sb * pm) + colSums(fb * fm_)) / (colSums(sb * (pm + po + pu)) + colSums(fb * (fm_ + fo + fu)))
  list(m = out, q = setNames(q, LIT_TB$moment), base_enrollment = setNames(b0[1:7], LIT_TB$moment))
}

# ---- Income slope ----

# Tebaldi (2025, RES 92) Online Appendix Tables S2 & S3 (verified against PDF,
# docs/evidence/v03_sources.md):
# alpha_t(z) = a0 + a1 * fpl_pct, with premium in $000/yr (2014-17$)
# and income in % FPL (100-400, mean 214.2 from Table 2).
LIT_TEBALDI_S23 <- list(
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

# A fingerprint of the population file: these change, a little, when it is rebuilt (0.4.4). Before that they were 0.01374, -0.08503, -0.21072, 0.04991.
LIT_EXPECTED_YR_SLOPES <- c(`2014` = 0.01349, `2015` = -0.08303, `2016` = -0.2106, `2017` = 0.04978)

lit_age_bin <- function(age) {
  out <- rep(NA_integer_, length(age))
  for (i in seq_len(nrow(LIT_TB))) {
    out[age >= LIT_TB$start[i] & age <= LIT_TB$end[i]] <- i
  }
  out
}

# The income slope is measured on one fixed set of Marketplace enrollees with fixed weights and silver premiums after credits, so it responds
# only to the parameters. The set (income_slope_sample.csv) was drawn once from an earlier calibration of this model: credit recipients at
# 138-400% of poverty, no dependents, weighted by their predicted enrollment. The target is Tebaldi's published income slope for that same set, averaged over 2014 to 2017.
lit_income_sample <- function(S, F, base, file = "choice_model/calibration/income_slope_sample.csv") {
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  x <- data.table::fread(file); one <- x[kind == "single"]; fam <- x[kind == "member"]
  s_idx <- match(one$pid, s$pid); m_idx <- match(fam$pid, m$pid)
  if (anyNA(s_idx) || anyNA(m_idx)) stop("income_slope_sample.csv doesn't match this population file: some of its people are missing.", call. = FALSE)
  s_bin <- lit_age_bin(s$A_AGE); m_bin <- lit_age_bin(m$A_AGE)
  fpl <- c(s$fpl_proj[s_idx], h$fpl_proj[m$h[m_idx]]); bin <- c(s_bin[s_idx], m_bin[m_idx]); w <- c(one$weight, fam$weight)
  slopes <- vapply(LIT_TEBALDI_S23, function(tb) {
    al <- tb$a0[bin] + tb$a1[bin] * fpl; ok <- is.finite(al) & al > 0 & w > 0
    unname(stats::coef(stats::lm(log(al[ok]) ~ log(fpl[ok]) + factor(bin[ok]), weights = w[ok]))[[2]])
  }, numeric(1))
  stopifnot(max(abs(slopes - LIT_EXPECTED_YR_SLOPES[names(slopes)])) < 5e-4)
  sp <- base$sp; fp <- base$fp; sp$C[s_idx, "mS"] <- one$silver_premium; fp$C[m$h[m_idx], "mS"] <- fam$silver_premium
  list(sp = sp, fp = fp, s_idx = s_idx, s_fpl = s$fpl_proj[s_idx], s_bin = s_bin[s_idx], s_w = one$weight,
       m_idx = m_idx, m_h = m$h[m_idx], m_fpl = h$fpl_proj[m$h[m_idx]], m_bin = m_bin[m_idx], m_w = fam$weight,
       n_mkt_mS = c(rowsum(as.numeric(fm_member_cover(m, "mS") == "F"), m$h, reorder = TRUE)),
       tb_inc_target = mean(slopes), tb_inc_se = stats::sd(slopes) / sqrt(length(slopes)))
}

# Model analogue of Tebaldi's income slope on the frozen baseline universe.
# Perturbs mS by +LIT_TB_SHOCK ($120 in 2014-17$, $165.56 in 2026$) per covered
# Marketplace member, divides -Delta V by 0.120 * n_mkt (per $1,000 in 2014-17$),
# and runs identical age-FE WLS: log(alpha_tilde) ~ log(fpl_proj) + factor(age_bin).
lit_income_slope <- function(S, F, prm, ref, tb_shock = LIT_TB_SHOCK) {
  sp0 <- ref$sp
  sp1 <- sp0; sp1$C[, "mS"] <- sp1$C[, "mS"] + tb_shock
  Vs0 <- cm_base_utility(S$d, prm, sp0, S$mom)[ref$s_idx, "mS"]
  Vs1 <- cm_base_utility(S$d, prm, sp1, S$mom)[ref$s_idx, "mS"]
  al_s <- -(Vs1 - Vs0) / 0.120

  fp0 <- ref$fp
  fp1 <- fp0; fp1$C[, "mS"] <- fp1$C[, "mS"] + tb_shock * ref$n_mkt_mS
  Vf0 <- fm_base_utility(F$fam, prm, fp0, F$mom)[, "mS"]
  Vf1 <- fm_base_utility(F$fam, prm, fp1, F$mom)[, "mS"]
  al_fh <- -(Vf1 - Vf0) / (0.120 * pmax(ref$n_mkt_mS, 1))
  al_f <- al_fh[ref$m_h]

  al <- c(al_s, al_f)
  fpl <- c(ref$s_fpl, ref$m_fpl)
  bin <- c(ref$s_bin, ref$m_bin)
  w <- c(ref$s_w, ref$m_w)

  pos <- is.finite(al) & al > 0 & w > 0
  zero_share <- if (sum(w) > 0) sum(w[!pos]) / sum(w) else 0
  fit <- stats::lm(log(al[pos]) ~ log(fpl[pos]) + factor(bin[pos]), weights = w[pos])
  slope <- unname(stats::coef(fit)[["log(fpl[pos])"]])
  attr(slope, "zero_floor_share") <- zero_share
  slope
}

lit_targets <- function(ref) {
  c(LIT_TARGETS, tb_inc_slope = ref$tb_inc_target)
}

lit_se <- function(ref) {
  c(LIT_SE, tb_inc_slope = ref$tb_inc_se)
}

# The nine household moments (7 Tebaldi ages + CommCare + matched Tebaldi income slope).
lit_moments <- function(S, F, prm, sched, base, ref, takeup = FALSE) {
  m8 <- lit_age_moments(S, F, prm, sched, base, takeup = takeup)
  inc <- lit_income_slope(S, F, prm, ref)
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

lit_z <- function(m, ref) {
  tgt <- lit_targets(ref)
  se <- lit_se(ref)
  (m[names(tgt)] - tgt) / se
}

# ---- Employer offers ----

# Fractional membership in the employer study's size strata. SUSB employment
# weights split only model bins crossed by a study cutoff.
lit_offer_crosswalk <- function(file = "choice_model/data/susb_2022_firm_size.csv") {
  x <- data.table::fread(file); n <- function(a, b) x[lo >= a & hi <= b & is.finite(hi), sum(employees)]
  share_25_49 <- n(25, 49) / n(25, 99); share_500_999 <- n(500, 999) / n(100, 999)
  rbind(
    lt25 = c(offer_0_49 = 1, offer_50_499 = 0, offer_500_plus = 0),
    s25_99 = c(share_25_49, 1 - share_25_49, 0),
    s100_999 = c(0, 1 - share_500_999, share_500_999),
    s1000p = c(0, 0, 1)
  )
}

# In CV states, change only after-tax utility inputs. Gross ESI and wage pass-
# through, PTC, and the budget/eligibility decisions used to build the states
# stay at the baseline values.
lit_offer_changes <- function(S, F, V0, prm, sched, targets) {
  states <- list(
    s = list(with = eo_s_eval(S, S$d, prm, sched, 1, FALSE, cv = TRUE),
             without = eo_s_eval(S, V0$d0, prm, sched, 1, TRUE, cv = TRUE)),
    f1 = list(without = eo_f_eval(F, V0$f01, prm, sched, 1, "1", cv = TRUE)),
    f2 = list(without = eo_f_eval(F, V0$f10, prm, sched, 1, "2", cv = TRUE))
  )
  family <- eo_f_eval(F, F$fam, prm, sched, 1, character(), cv = TRUE)
  states$f1$with <- family
  states$f2$with <- family
  solve <- function(source) {
    rows <- targets$row[targets$src == source]
    with <- states[[source]]$with
    without <- states[[source]]$without
    base_cv <- eo_log_cv(with, without, rows, prm$log_cons_floor)

    if (source == "s") {
      cost <- with$C * 0
      cost[, "ESI"] <- with$C[, "ESI"]
      gross_wage <- cm_esi_pt_singles_w(S$d, prm)
      expect_wage <- gross_wage * (1 - S$d$mtr)
    } else {
      cost <- lit_esi_f_cost(with)
      k <- as.integer(substring(source, 2))
      gross_wage <- cm_esi_pt_hiu_w(F$fam, prm, k)
      expect_wage <- gross_wage * (1 - F$fam$hiu[[paste0("mtr", k)]])
    }
    net_wage <- without$income - with$income
    stopifnot(max(abs(net_wage - expect_wage)) < 1e-7)
    with$C <- with$C + 0.1 * cost
    without$income <- without$income + 0.1 * expect_wage
    if (source != "s") without$C <- without$C + 0.1 * lit_esi_f_cost(without)

    # A family without one offer can still use its other offer. Only test
    # monotonicity of no-offer utility for workers without that alternative.
    no_other <- if (source == "s") rep(TRUE, length(rows)) else {
      !F$fam$hiu[[if (source == "f1") "offer2" else "offer1"]][rows]
    }
    original <- states[[source]]
    value <- function(st, i) eo_log_value(st, i, 0, prm$log_cons_floor, derivative = FALSE)$L
    before <- value(original$with, rows)
    after <- value(with, rows)
    stopifnot(all(after <= before + 1e-10))
    positive <- which(no_other & expect_wage[rows] > 0)
    if (length(positive)) {
      i <- rows[positive]
      stopifnot(all(value(without, i) >= value(original$without, i) - 1e-10))
    }
    eo_log_cv(with, without, rows, prm$log_cons_floor) - base_cv
  }
  change <- numeric(nrow(targets))
  for (source in names(states)) change[targets$src == source] <- solve(source)
  stopifnot(all(is.finite(change)), any(change < 0))
  change
}

# People who hold an employer plan at a private firm: how much a 10% higher after-tax price cuts their offers
# Computes private-sector matched offer holders' 10% ESI premium shock signal
# using eo_firm_changes(..., prm = prm) and eo_firm_rates().
lit_offer_holders_signal <- function(p, S, F, prm, sched, firms) {
  V0 <- eo_setup(S, F, prm)
  holders <- eo_holders(p, S, F, prm)
  dw_h <- lit_offer_changes(S, F, V0, prm, sched, holders)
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
lit_offer_holders_elasticities <- function(hsig, kappa, crosswalk, price_change = 0.10, include_unmatched = FALSE) {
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

# Fit the three employer slopes to the three offer elasticities.
lit_fit_kappa <- function(p, S, F, prm, sched, firms, crosswalk, offer_spec, k_init) {
  sig <- lit_offer_holders_signal(p, S, F, prm, sched, firms); nm <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
  at <- function(k) lit_offer_holders_elasticities(sig, stats::setNames(k, nm), crosswalk)[offer_spec$moment]
  loss <- function(k) sum(((at(k) - offer_spec$target) / offer_spec$se)^2)
  run <- function(k) stats::optim(k, loss, method = "L-BFGS-B", lower = rep(0, 3), control = list(factr = 1e2, parscale = pmax(k, 1e-5)))
  fit <- run(k_init); if (fit$convergence != 0L) fit <- run(fit$par)   # the optimizer can stop with a line-search code when it starts almost at the answer
  k <- stats::setNames(fit$par, nm)
  list(kappa = k, moments = at(k), loss = loss(k), convergence = fit$convergence)
}

# Thin/pooled-cell diagnostic for stop rule 5 (pooled MKT weight in 138-400% FPL < 10%).
# Compares actual calibrated cell key against own (fpl_band | age_band_MKT), catching BOTH
# FPL-band pooling and adjacent-age pooling.
lit_pooled_share <- function(S, F, prm) {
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

# ---- Everything at once ----
lit_kappa <- function(prm) stats::setNames(unname(prm$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), c("kappa_lt100", "kappa_100_999", "kappa_1000p"))

# The twelve calibration moments at a calibrated baseline (policy_base()): seven age groups, CommCare, the income slope, three firm sizes.
literature_moments <- function(bc) {
  people <- readRDS(bc$p_file); cl <- applicable_pct_schedules()$current_law_2026; firms <- readRDS(bc$prm$synthetic_firms_file)
  hh <- lit_moments(bc$S, bc$F, bc$prm, cl, bc$base_eval, lit_income_sample(bc$S, bc$F, bc$base_eval))
  c(hh, lit_offer_holders_elasticities(lit_offer_holders_signal(people, bc$S, bc$F, bc$prm, cl, firms), lit_kappa(bc$prm), lit_offer_crosswalk()))
}
