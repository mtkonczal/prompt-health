# v0.2.5 Tier 1 household moments (docs/prereg_v025_age_beta.md, items 1-2). Needs tier1_household.R.
#   Tebaldi (2025) Table 3 row 3, seven bins, on Tebaldi's universe: Marketplace members 26-64, benchmark PTC > 0,
#   138-400% FPL projected income, HIU with no dependent (hiu_member_type 3). Shock: $120/yr per covered Marketplace
#   member in 2014-17 dollars, at 2026 CPI-U (first-half 2026 index over the 2014-17 annual mean; the d28c70a method).
#   CommCare (Finkelstein, Hendren and Shepard 2019): the existing design (eligible adults < 200% FPL, $39/month per
#   adult), with the 2011 charge restated in 2026 CPI-U dollars (2011 annual CPI-U 224.939; FHS prices are FY2011).
V025_CPI_2026H1 <- 330.724
V025_TB_SHOCK <- 120 * V025_CPI_2026H1 / mean(c(236.736, 237.017, 240.007, 245.120))   # 165.555
V025_FHS_SHOCK <- 468 * V025_CPI_2026H1 / 224.939                                      # 688.09 per year
V025_TB <- data.table::data.table(
  moment = paste0("tb_", c("26_31", "32_37", "38_43", "44_49", "50_55", "56_61", "62_64")),
  start = c(26, 32, 38, 44, 50, 56, 62), end = c(31, 37, 43, 49, 55, 61, 64),
  target = c(-7.434, -6.822, -6.552, -5.690, -4.860, -3.832, -3.137),
  se = c(0.203, 0.224, 0.215, 0.136, 0.108, 0.097, 0.078),
  knot = c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63))
V025_TARGETS <- c(setNames(V025_TB$target, V025_TB$moment), commcare = -25.5319149)
V025_SE <- c(setNames(V025_TB$se, V025_TB$moment), commcare = 7.44680851)
V025_CUTS <- c(25, 31, 37, 43, 49, 55, 61)

v025_moments <- function(S, F, prm, sched, base, takeup = FALSE, tb_shock = V025_TB_SHOCK, fhs_shock = V025_FHS_SHOCK) {
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  stopifnot(!is.unsorted(m$h), "hiu_member_type" %in% names(m))
  sA <- cm_availability(s, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, prm)
  # Dependents among modeled members and held-constant members of the same HIU (W12): Tebaldi excludes any HIU
  # with a dependent, whatever that dependent's coverage.
  has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
  hc <- F$fam$held_constant
  if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
  in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
  us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
  uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]   # member credit-eligible (W12)
  member_mkt <- vapply(tier1_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  bins <- function(age, w, keep) vapply(seq_len(nrow(V025_TB)), function(i) w * keep * (age >= V025_TB$start[i] & age <= V025_TB$end[i]),
                                        numeric(length(age)))
  # Columns: seven Tebaldi bins, then CommCare (existing design's eligibility column).
  design <- tier1_market_experiment(S, F, sched)
  sw <- cbind(bins(s$A_AGE, s$wgt, us), commcare = design$s_weights[, "commcare_any_beta"])
  fw0 <- bins(m$A_AGE, m$wgt, uf)
  fw <- lapply(seq_along(tier1_market_f), function(j) cbind(rowsum(fw0 * member_mkt[, j], m$h, reorder = FALSE),
                                                              design$f_weights[[j]][, "commcare_any_beta"]))
  enrolled <- function(e) colSums(sw * rowSums(e$sP[, tier1_market_s, drop = FALSE])) +
    Reduce(`+`, lapply(seq_along(tier1_market_f), function(j) colSums(fw[[j]] * e$fP[, tier1_market_f[j]])))
  shock <- function(s_amt, f_amt) {
    s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
    s_charge[, tier1_market_s] <- s_amt; f_charge[, tier1_market_f] <- f_amt
    tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  }
  b0 <- enrolled(base)
  stopifnot(all(b0 > 0))
  n_mkt <- rowsum(member_mkt * 1, m$h, reorder = FALSE)
  e_tb <- enrolled(shock(tb_shock, tb_shock * n_mkt))
  e_fhs <- enrolled(shock(design$fhs_s * fhs_shock / 468, design$fhs_f * fhs_shock / 468))
  out <- c(setNames(unname(100 * (e_tb[1:7] / b0[1:7] - 1)), V025_TB$moment), commcare = unname(100 * (e_fhs[8] / b0[8] - 1)))
  if (!takeup) return(out)
  pm <- rowSums(base$sP[, tier1_market_s, drop = FALSE]); po <- rowSums(base$sP[, c("oB", "oS", "oG"), drop = FALSE])
  pu <- base$sP[, "UN"]
  fcov <- function(code, alts) Reduce(`+`, lapply(alts, function(a) base$fP[m$h, a] * (fm_member_cover(m, a) == code)))
  fm_ <- fcov("F", tier1_market_f); fo <- fcov("F", c("oB", "oS", "oG")); fu <- fcov("U", fm_alts)
  sb <- bins(s$A_AGE, s$wgt, us); fb <- bins(m$A_AGE, m$wgt, uf)
  q <- (colSums(sb * pm) + colSums(fb * fm_)) / (colSums(sb * (pm + po + pu)) + colSums(fb * (fm_ + fo + fu)))
  list(m = out, q = setNames(q, V025_TB$moment), base_enrollment = setNames(b0[1:7], V025_TB$moment))
}

v025_z <- function(m) (m - V025_TARGETS[names(m)]) / V025_SE[names(m)]
v025_loss <- function(m) sum(v025_z(m)^2)

# Pure Silver net-premium shock matrix for family alternatives (v0.3.5 fix for 21_v03_heldout.R:60).
# For mS, C[, "mS"] is pure net Silver premium. For SM1S / SM2S, C[, "SMkS"] = C[, "Sk"] + net_k[, "S"]
# (08_family_utility.R:161,179-180), so shocking pct * pmax(C[, "SMkS"] - C[, "Sk"], 0) shocks ONLY
# the Silver marketplace leg and leaves the self-only ESI leg C[, "Sk"] untouched (zero shock when net Silver == 0).
v025_silver_net_charge <- function(C_f, pct = 0.01) {
  out <- C_f * 0
  if ("mS" %in% colnames(C_f)) out[, "mS"] <- pct * pmax(C_f[, "mS"], 0)
  for (k in 1:2) {
    sm <- paste0("SM", k, "S"); sk <- paste0("S", k)
    if (sm %in% colnames(C_f) && sk %in% colnames(C_f)) {
      out[, sm] <- pct * pmax(C_f[, sm] - C_f[, sk], 0)
    }
  }
  out
}
