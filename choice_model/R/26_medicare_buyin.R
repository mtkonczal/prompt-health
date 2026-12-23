# =============================================================================
# 26_medicare_buyin.R   (PROMPT; Wave 4, 2026-12-02; Step 6 G3, 2026-12-12: 2021 log utility, employer offers, merged 65+ pool)
# Medicare Buy-In at 55 (ages mbi_min_age..64) as a standalone scenario layer on a calibrated baseline. Default OFF: nothing in the
# core model calls this file, and every entry point returns the reference state unchanged unless prm$mbi_on is TRUE.
#
#   1. Service split: choice_model/data/meps_55_64_service_shares.csv (MEPS-HC 2023-24, ages 55-64, by spending group g; built by
#      choice_model/data_build/meps_55_64_service_shares.R). Spending in state g is split into A_inp, B_fac, B_prof, D_rx, other.
#      Eligible people under 55 (mbi_min_age < 55, arm S50) get the 55-64 shares of their spending group: a stated assumption
#      (medicare_buyin_v02_score_decisions.md, addendum of 2026-12-12), not an estimate.
#   2. oop_medicare(): Medicare cost sharing on Medicare-priced spending (commercial / mbi_price_ratio), three designs (00_params.R).
#      Returns per-state OOP (the 2021 form's state costs), Medicare claims and wrap claims.
#   3. COBRA / retiree ESI repricing (mbi_cobra_retiree), applied to the reference AND the scenario; shifters are not recalibrated.
#   4. Choice set. Singles: a new alternative MBI in the MKT nest (shifter = the person's Marketplace shifter + mbi_delta).
#      Families: for each HIU with an eligible member, every column where an eligible member is uninsured (U) or on the family's
#      nongroup plan (m*, o*, SM*) gets an MBI variant in which those members take the buy-in and everyone else keeps the column's
#      coverage (so UN -> MBI + rest uninsured, S2 -> ESI_2 + MBI_1, mB -> MBI_1 + MKT rest, SM1S -> ESI + MBI + MKT rest). The variant
#      enters the column as a log-sum composite with scale mbi_lambda (the mBk pattern, R/21_kids_family_alt.R); fm_alts, alpha,
#      mu_family and beta are untouched. Variant shifter: the moved members count as Marketplace members (+ mbi_delta each).
#   5. Utility. 2019 form: -E[OOP] - rho/2 Var[OOP] - premium (dollars; choice index = beta x dollars). 2021 form (G3): expected log
#      consumption over the same health states / family draws as the core model (cm_log_utility, fm_log_utility), with the buy-in
#      members' OOP from the Medicare engine and the uninsured cost at HIU level under un_wealth, exactly as fm_oop_moments(). Under
#      2021 the choice index is the utility itself (cm_choice_beta() = 1), so mbi_delta and mbi_lambda are in choice-index units.
#   6. Pools. ACA single risk pool (MKT + OFF, silver-only CSR loading, anchored at base_cal$b0, as solve_premiums_silver) and the
#      buy-in pool. standalone_55_64: premium P = loaded average cost of buy-in enrollees, solved jointly (outer secant on P, inner
#      ACA root at each P). pooled_65p: P fixed at the loaded average cost of all eligible persons; the selection loss is federal.
#      merged_65p (G3): P fixed at mbi_cost_65p, the loaded cost per Medicare beneficiary 65+ of the same benefit (no default: no
#      filed source). The 65+ pool is taken as large against the buy-in (about 60M against a few million), so the enrollees' own
#      cost does not move P; their cost minus their premiums is a federal gain or loss, as under pooled_65p.
#   7. Employer offers (G3; 2021 form only; mbi_setup(offers = "perm" or "temp")). The eo_scenario() logic of R/11 applied to the
#      buy-in states: each holder's willingness to pay for the offer (log-utility CV) with the buy-in available, minus the base
#      WTP, gives drop (and, under offer_two_way, gain) probabilities through the R/11 functions (eo_drop_probs, eo_firm_changes,
#      eo_gain_probs, eo_drop_vectors); the buy-in pool and the ACA pool are then solved on the offer-state mixture; two passes.
#      Why this file and not the R/11 composite registry: the registry's CV path (eo_log_value) values a column composite only in
#      the public-option form (same OOP draws, a different premium). A family buy-in variant has different OOP draws and its own
#      shifter, so registered evaluators could not give the holders' WTP exactly; and no core entry point (score_policy,
#      eo_scenario, eval_both_offers) ever receives a buy-in state, because the buy-in has its own solver. Nothing is registered.
#      Singles' WTP uses eo_log_cv() itself (the buy-in is one more column); families with a buy-in variant use mbi_log_cv_f()
#      (same value function with the composite, bisection root); every other holder goes through eo_log_cv() unchanged.
#   8. mbi_ledger(): PTC (ACA plans and buy-in, outlay / revenue split, units with vs without an eligible member), Medicaid, ESI
#      exclusion offset (on-/off-budget), buy-in receipts vs outlays, retiree-ESI crowd-out memo.
# CY2026 steady state, not a fiscal-year path.
# =============================================================================

MBI_CATS <- c("A_inp", "B_fac", "B_prof", "D_rx", "other")
MBI_NG <- c("mB", "mS", "mG", "oB", "oS", "oG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
MBI_VAR_COLS <- c("UN", "PUB", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12", MBI_NG)
MBI_TYPES <- c("UN", "MCD", "ESI", "MKT", "OFF", "MBI")

mbi_shares <- function(root = ".") {
  f <- file.path(root, "choice_model/data/meps_55_64_service_shares.csv")
  if (!file.exists(f)) stop("mbi_shares: run choice_model/data_build/meps_55_64_service_shares.R first.", call. = FALSE)
  x <- data.table::fread(f)
  stopifnot(nrow(x) == 16, identical(as.integer(x$g), 1:16))
  m <- as.matrix(x[, paste0("share_", MBI_CATS), with = FALSE]); colnames(m) <- MBI_CATS
  stopifnot(all(abs(rowSums(m) - 1) < 1e-9), all(m >= 0))
  m
}

# ---- 2. Medicare OOP engine -------------------------------------------------------------------------------------------
# Scat: named list (MBI_CATS) of equal-dimension matrices (or vectors) of spending at COMMERCIAL prices. prm: cm_params() with mbi_*.
# Medicare-priced spending: A = A_inp / hosp, B = B_fac / hosp + B_prof / prof, D = D_rx / rx (times mbi_ma_util under MA); other is not
# covered and is paid in full at its own price. Part A: one benefit period (the deductible; day-61+ coinsurance not modeled). Part B:
# deductible then mbi_cost_share b_coins, uncapped. Part D: deductible, d_coins, capped at d_cap. Designs:
#   ffs_bare      enrollee pays A + B + D cost sharing + other
#   ffs_medigap   a Plan-G-style wrap pays the Part A deductible and the Part B coinsurance; the enrollee pays the Part B deductible, D, other
#   ma_integrated A + B cost sharing capped at mbi_ma_moop; D separately capped; other in full
# Returns list(oop, claims = Medicare (or MA plan) claims, wrap = wrap claims, cost = claims x (1 + admin) + wrap x (1 + mbi_wrap_load)).
provider_price_ratios <- function(root = ".") {
  rates <- utils::read.csv(file.path(root, "choice_model/data/provider_price_ratios.csv"))
  stopifnot(!anyDuplicated(rates$market), all(c("marketplace", "off_marketplace", "small_group_esi", "commercial_esi") %in% rates$market),
            all(as.matrix(rates[c("inpatient_hospital", "outpatient_hospital", "professional", "rx_assumption")]) > 0))
  rates
}

mbi_member_price_ratios <- function(d, rates) {
  if (is.null(rates)) return(NULL)
  # A buy-in option is available before the person's counterfactual choice is known.
  # Use observed coverage as the commercial price reference, with Marketplace for the uninsured.
  market <- ifelse(d$cov_esi_adj %in% 1, "commercial_esi",
                   ifelse(d$cov_offmarket_adj %in% 1, "off_marketplace", "marketplace"))
  r <- rates[match(market, rates$market), ]
  list(inp = r$inpatient_hospital, fac = r$outpatient_hospital, prof = r$professional, rx = r$rx_assumption)
}

oop_medicare <- function(Scat, prm, ratios = NULL) {
  stopifnot(all(MBI_CATS %in% names(Scat)))
  r <- prm$mbi_price_ratio; cs <- prm$mbi_cost_share; des <- prm$mbi_design
  if (is.null(ratios)) ratios <- list(inp = r[["hosp"]], fac = r[["hosp"]], prof = r[["prof"]], rx = r[["rx"]])
  u <- if (identical(des, "ma_integrated")) prm$mbi_ma_util else 1
  A <- Scat$A_inp / ratios$inp * u
  B <- (Scat$B_fac / ratios$fac + Scat$B_prof / ratios$prof) * u
  D <- Scat$D_rx / ratios$rx * u
  oA <- pmin(A, cs[["a_ded"]])
  bd <- pmin(B, cs[["b_ded"]])
  oB <- bd + cs[["b_coins"]] * pmax(B - cs[["b_ded"]], 0)
  oD <- pmin(ifelse(D <= cs[["d_ded"]], D, cs[["d_ded"]] + cs[["d_coins"]] * (D - cs[["d_ded"]])), cs[["d_cap"]])
  wrap <- 0 * A
  oAB <- switch(des,
                ffs_bare = oA + oB,
                ffs_medigap = { wrap <- oA + oB - bd; bd },
                ma_integrated = pmin(oA + oB, prm$mbi_ma_moop),
                stop("oop_medicare: unknown mbi_design ", des, call. = FALSE))
  claims <- A + B + D - oAB - oD - wrap
  adm <- if (identical(des, "ma_integrated")) prm$mbi_admin[["ma"]] else prm$mbi_admin[["ffs"]]
  out <- list(oop = oAB + oD + Scat$other, claims = claims, wrap = wrap, cost = claims * (1 + adm) + wrap * (1 + prm$mbi_wrap_load),
              covered_spend = A + B + D, covered_oop = oAB + oD)
  if (is.matrix(Scat$A_inp)) out <- lapply(out, function(x) { dim(x) <- dim(Scat$A_inp); x })
  out
}

# Category split of a spending matrix whose column (or, for draws, state index st) is the spending group.
mbi_split <- function(S, shares, st = NULL) {
  stats::setNames(lapply(MBI_CATS, function(cc) {
    if (is.null(st)) sweep(S, 2, shares[, cc], "*") else { x <- S * shares[st, cc]; dim(x) <- dim(S); x }
  }), MBI_CATS)
}

# Actuarial value of a design on a set of persons (P, S: n x 16), weights w.
# basis = "mixed" (legacy v0.2): 1 - E[OOP_medicare + other] / E[commercial-priced spending].
# basis = "covered" (v0.3): 1 - E[covered Medicare OOP] / E[covered Medicare-priced spending].
mbi_av <- function(P, S, w, shares, prm, ratios = NULL, basis = if (!is.null(prm$mbi_av_basis)) prm$mbi_av_basis else "mixed") {
  basis <- match.arg(basis, c("mixed", "covered"))
  mc <- oop_medicare(mbi_split(S, shares), prm, ratios)
  if (identical(basis, "covered")) {
    return(1 - sum(w * rowSums(P * mc$covered_oop)) / sum(w * rowSums(P * mc$covered_spend)))
  }
  1 - sum(w * rowSums(P * mc$oop)) / sum(w * rowSums(P * S))
}

# AV of the design in prm on every eligible person aged 55-64 (singles and family members, person weights), the population of the
# preregistered comparator rule (medicare_buyin_v02_score_decisions.md). Exact expectations over the 16 spending states.
mbi_av_5564 <- function(base_cal, prm, root = ".", basis = if (!is.null(prm$mbi_av_basis)) prm$mbi_av_basis else "mixed") {
  basis <- match.arg(basis, c("mixed", "covered"))
  pc <- base_cal$prm; shares <- mbi_shares(root)
  rates <- if (isTRUE(prm$mbi_source_prices)) provider_price_ratios(root) else NULL
  d <- base_cal$S$d; i <- which(d$A_AGE >= 55 & d$A_AGE <= 64 & d$lawful_present == TRUE)
  P <- base_cal$S$sg$P[i, , drop = FALSE]; S <- base_cal$S$sg$S[i, , drop = FALSE]
  mc <- oop_medicare(mbi_split(S, shares), prm, mbi_member_price_ratios(d[i], rates))
  mem <- base_cal$F$fam$mem; j <- which(mem$A_AGE >= 55 & mem$A_AGE <= 64 & mem$lawful)
  Sm <- as.matrix(mem[j, paste0("hs_spend_", 1:16), with = FALSE]) * pc$spend_scale
  Pm <- as.matrix(mem[j, paste0("hs_prob_", 1:16), with = FALSE])
  mm <- oop_medicare(mbi_split(Sm, shares), prm, mbi_member_price_ratios(mem[j], rates))
  if (identical(basis, "covered")) {
    oop <- sum(d$wgt[i] * rowSums(P * mc$covered_oop)) + sum(mem$wgt[j] * rowSums(Pm * mm$covered_oop))
    spend <- sum(d$wgt[i] * rowSums(P * mc$covered_spend)) + sum(mem$wgt[j] * rowSums(Pm * mm$covered_spend))
    return(1 - oop / spend)
  }
  oop <- sum(d$wgt[i] * rowSums(P * mc$oop)) + sum(mem$wgt[j] * rowSums(Pm * mm$oop))
  spend <- sum(d$wgt[i] * rowSums(P * S)) + sum(mem$wgt[j] * rowSums(Pm * Sm))
  1 - oop / spend
}

# ---- 3. COBRA / retiree repricing ------------------------------------------------------------------------------------
mbi_full_prem <- function(n, prm_core) ledger_esi_base(n, growth = prm_core$esi_prem_growth_2026, ee1_tier = isTRUE(prm_core$esi_ee1_tier),
                                                       ee1_prem_ratio = prm_core$esi_ee1_prem_ratio)
mbi_price_mult <- function(cobra, retiree, prm) ifelse(cobra, prm$mbi_cobra_mult, ifelse(retiree, prm$mbi_retiree_share, NA_real_))
mbi_flags <- function(x, prm) {
  ok <- x$NOW_OWNGRP == 1 & x$A_AGE >= prm$mbi_min_age & x$A_AGE <= 64 & !is.na(x$PEMLR)
  list(cobra = ok & x$PEMLR %in% 3:4, retiree = ok & x$PEMLR == 5)
}

mbi_reprice_singles <- function(sp, d, prm_core, prm) {
  if (!isTRUE(prm$mbi_cobra_retiree)) return(sp)
  fl <- mbi_flags(d, prm); i <- which(d$esi_own & (fl$cobra | fl$retiree))
  if (length(i)) sp$C[i, "ESI"] <- mbi_price_mult(fl$cobra[i], fl$retiree[i], prm) * mbi_full_prem(1, prm_core)   # after tax: no (1 - mtr)
  sp
}

mbi_reprice_fam <- function(fp, fam, prm_core, prm) {
  if (!isTRUE(prm$mbi_cobra_retiree)) return(fp)
  hu <- fam$hiu; mem <- fam$mem; fl <- mbi_flags(mem, prm)
  ee <- cm_esi_ee_fam(hu, prm_core)
  cf <- if (isTRUE(prm_core$esi_ee1_tier)) function(n, k) ifelse(n >= 3, ee[[paste0("f", k)]], ifelse(n == 2, ee[[paste0("f", k)]] * prm_core$esi_ee1_contrib_ratio, ee[[paste0("s", k)]]))
        else function(n, k) ifelse(n >= 2, ee[[paste0("f", k)]], ee[[paste0("s", k)]])
  C <- fp$C
  for (k in 1:2) {
    pid_k <- hu[[paste0("pid", k)]]; j <- match(pid_k, mem$pid)
    mult <- ifelse(is.na(j), NA_real_, mbi_price_mult(fl$cobra[j], fl$retiree[j], prm))
    i <- which(!is.na(mult))
    if (!length(i)) next
    mtr <- hu[[paste0("mtr", k)]][i]; m <- mult[i]; Hn <- nrow(hu)
    s_old <- rep_len(ee[[paste0("s", k)]], Hn)[i] * (1 - mtr)
    s_new <- m * mbi_full_prem(1, prm_core)
    f_old <- function(nfull) rep_len(cf(nfull, k), Hn)[i] * (1 - mtr)      # cf on the full HIU vectors, then subset
    f_new <- function(n) m * mbi_full_prem(n, prm_core)
    C[i, paste0("EF", k)]  <- C[i, paste0("EF", k)]  - f_old(hu$n_mod) + f_new(hu$n_mod[i])
    C[i, paste0("EPO", k)] <- C[i, paste0("EPO", k)] - f_old(hu$n_off) + f_new(hu$n_off[i])
    C[i, paste0("ECD", k)] <- C[i, paste0("ECD", k)] - f_old(hu$n_mod) + f_new(hu$n_mod[i])
    for (a in c(paste0("S", k), paste0("SPO", k), "S12", "SPO12", paste0("SM", k, c("B", "S", "G")))) C[i, a] <- C[i, a] - s_old + s_new
  }
  fp$C <- C
  fp
}

# ---- 4a. Singles setup (policy-independent for a design) ------------------------------------------------------------
mbi_singles_setup <- function(S, prm, shares, rates = NULL) {
  d <- S$d
  elig <- d$A_AGE >= prm$mbi_min_age & d$A_AGE <= 64 & d$lawful_present == TRUE
  if (isTRUE(prm$mbi_bar_medicaid)) elig <- elig & !d$elig_mcd   # S. 5700: people eligible for Medicaid cannot join
  mc <- oop_medicare(mbi_split(S$sg$S, shares), prm, mbi_member_price_ratios(d, rates))
  mo <- oop_moments(S$sg$P, mc$oop)
  list(elig = elig, e = mo$e, v = mo$v, cost = rowSums(S$sg$P * mc$cost), claims = rowSums(S$sg$P * mc$claims), wrap = rowSums(S$sg$P * mc$wrap),
       O = if (identical(prm$utility_form, "2021")) mc$oop else NULL)
}

# ---- 4b. Families setup ---------------------------------------------------------------------------------------------------
# HIU OOP draw matrix for a coverage assignment (the arithmetic of fm_oop_moments, 08_family_utility.R, in the same order), with cover
# "B" (buy-in) members priced by the Medicare engine (Omc: member x draw OOP) instead. Under the 2021 form with un_wealth the uninsured
# cost is charged on the HIU's summed uninsured spending (one budget, one stock of liquid assets per draw), as in fm_oop_moments().
mbi_fm_O <- function(fam, cover, plan, prm_core, esi_single, Omc) {
  mem <- fam$mem; Sp <- fam$Sp; h <- mem$h
  isF <- cover == "F"; isS <- cover == "S"; isMD <- cover %in% c("M", "D"); isU <- cover == "U"; isB <- cover == "B"
  O <- matrix(0, nrow(fam$hiu), ncol(Sp))
  if (any(isF)) {
    nF <- c(rowsum(as.numeric(isF), h, reorder = TRUE)); mult <- ifelse(nF >= 2, prm_core$family_multiplier, 1)
    gmo <- if (is.null(plan$gen_m_oop)) 1 else plan$gen_m_oop
    O <- O + oop(rowsum(Sp * isF, h, reorder = TRUE) * gmo, D = plan$D * mult, c0 = 1, c1 = plan$c1, M = plan$M * mult)
  }
  if (any(isS)) O <- O + rowsum(oop(Sp * (if (is.null(esi_single$gen_m_oop)) 1 else esi_single$gen_m_oop), D = esi_single$D, c0 = 1, c1 = esi_single$c1, M = esi_single$M) * isS, h, reorder = TRUE)
  O <- O + prm_core$mcd_oop_share * rowsum(Sp * isMD, h, reorder = TRUE)
  if (any(isU)) {
    hu <- fam$hiu
    if (identical(prm_core$utility_form, "2021") && isTRUE(prm_core$un_wealth)) {
      O <- O + uninsured_cost(rowsum(Sp * isU, h, reorder = TRUE), hu$fpl, hu$income, prm_core, liq = hu$liq, nw = hu$networth)
    } else {
      O <- O + rowsum(uninsured_cost(Sp, hu$fpl[h], hu$income[h], prm_core, liq = hu$liq[h], nw = hu$networth[h]) * isU, h, reorder = TRUE)
    }
  }
  if (any(isB)) O <- O + rowsum(Omc * isB, h, reorder = TRUE)
  O
}
# Moments of a draw matrix; keep_O (2021 form) also keeps the draws, which the log utility needs.
mbi_mom <- function(O, keep_O = FALSE) {
  e <- rowMeans(O); out <- list(e = e, v = pmax(rowMeans(O^2) - e^2, 0) * ncol(O) / (ncol(O) - 1))
  if (keep_O) out$O <- O
  out
}

mbi_fam_setup <- function(F, prm_core, prm, shares, plans, rates = NULL) {
  mem <- F$fam$mem; hu <- F$fam$hiu
  elig_m <- mem$A_AGE >= prm$mbi_min_age & mem$A_AGE <= 64 & mem$lawful
  if (isTRUE(prm$mbi_bar_medicaid)) elig_m <- elig_m & !mem$pub
  kk <- sort(unique(mem$h[elig_m]))
  if (!length(kk)) return(NULL)
  keep_O <- identical(prm_core$utility_form, "2021")
  im <- which(mem$h %in% kk)
  ms <- data.table::copy(mem[im]); ms[, h := match(h, kk)]
  hs <- data.table::copy(hu[kk]); hs[, h := seq_len(.N)]
  sub <- list(mem = ms, hiu = hs, Sp = F$fam$Sp[im, , drop = FALSE])
  eB <- elig_m[im]
  # spending state of every member draw (Sp holds hs_spend_g x spend_scale exactly; build_families())
  Sm <- as.matrix(ms[, paste0("hs_spend_", 1:16), with = FALSE]) * prm_core$spend_scale
  Pm <- as.matrix(ms[, paste0("hs_prob_", 1:16), with = FALSE])
  st <- matrix(0L, nrow(Sm), ncol(sub$Sp))
  for (r in seq_len(ncol(sub$Sp))) {
    eq <- Sm == sub$Sp[, r]
    if (any(rowSums(eq) == 0)) stop("mbi_fam_setup: could not recover the spending state of a family draw.", call. = FALSE)
    st[, r] <- max.col(eq, ties.method = "first")
  }
  ratios <- mbi_member_price_ratios(ms, rates)
  Omc <- oop_medicare(mbi_split(sub$Sp, shares, st), prm, ratios)$oop
  mx <- oop_medicare(mbi_split(Sm, shares), prm, ratios)             # exact expectations per member over the 16 states (pool)
  cost_m <- rowSums(Pm * mx$cost); claims_m <- rowSums(Pm * mx$claims); wrap_m <- rowSums(Pm * mx$wrap)
  H <- nrow(hs); J <- length(MBI_VAR_COLS); h <- ms$h
  mk <- function() matrix(0, H, J, dimnames = list(NULL, MBI_VAR_COLS))
  nB <- nBe <- wB <- rF <- rFe <- rUe <- cB <- clB <- wrB <- dsh <- mk(); keep <- mk() > 0
  isB_l <- list(); cov_var <- list()
  Wt <- lapply(stats::setNames(MBI_TYPES, MBI_TYPES), function(t) mk())
  # shifter value of a member of type t in its HIU: delta_t[cell] (+ segment term); UN = 0
  cal <- F$cal; seg0 <- cal$segment
  tau_member <- identical(fm_tau_scale_of(cal), "member")
  val_t <- function(t) {
    if (t == "UN") return(numeric(H))
    v <- unname(cal$delta[[t]][cal$cells[[t]][kk]]); v[is.na(v)] <- 0
    if (!is.null(seg0) && t %in% names(seg0$d)) v <- v + seg0$d[[t]] * as.numeric(seg0$exposed)[kk]
    v
  }
  vals <- lapply(stats::setNames(fm_types, fm_types), val_t)
  for (a in MBI_VAR_COLS) {
    cv <- fm_member_cover(ms, a); ty <- fm_member_type(a, cv)
    isB <- eB & (cv == "U" | (cv == "F" & a %in% MBI_NG))
    cvv <- cv; cvv[isB] <- "B"; isB_l[[a]] <- isB; cov_var[[a]] <- cvv
    agg <- function(x) c(rowsum(as.numeric(x), h, reorder = TRUE))
    # One variant per distinct coverage pattern (Wave 4 fix, v2): a nongroup column keeps a variant only if someone stays on its plan
    # (otherwise "all eligible on the buy-in" would repeat in mB..oG and UN), and PUB / SPO columns only if someone is on Medicaid
    # (otherwise they repeat UN / S). Without this the GNL saw the same pattern up to seven times (v1 batch, disclosed).
    keep[, a] <- if (a %in% MBI_NG) agg(cvv == "F") > 0 else if (a %in% c("PUB", "SPO1", "SPO2", "SPO12")) agg(cvv == "M") > 0 else TRUE
    nB[, a] <- agg(isB); nBe[, a] <- agg(isB & ms$ptc_elig_m); wB[, a] <- agg(ms$wgt * isB)
    rF[, a] <- agg(ms$rate_w * (isB & cv == "F")); rFe[, a] <- agg(ms$rate_w * (isB & cv == "F" & ms$ptc_elig_m))
    rUe[, a] <- agg(ms$rate_w * (isB & cv == "U" & ms$ptc_elig_m))
    cB[, a] <- agg(cost_m * isB); clB[, a] <- agg(claims_m * isB); wrB[, a] <- agg(wrap_m * isB)
    # shifter change: each moved member leaves its type and counts as a Marketplace member, plus mbi_delta
    dsh[, a] <- prm$mbi_delta * nB[, a]
    for (t in fm_types) { n_t <- agg(isB & ty == t); if (any(n_t > 0)) dsh[, a] <- dsh[, a] + n_t * (vals[["MKT"]] - vals[[t]]) }
    # D72, fam_tau_scale = "member" (fm_apply_shifters): tau enters tiered columns times the nongroup member count (N_MKT on m*/SM*,
    # N_OFF on o*). A moved member counts as a Marketplace member (as for delta above), so N_MKT rises by the moved members of
    # every other type and N_OFF falls by the moved OFF members. Under "hiu" (tau once per HIU) the count does not enter: no term.
    if (tau_member && !is.na(fm_tier[[a]])) {
      tv <- cal$tau[[fm_tier[[a]]]]
      dsh[, a] <- dsh[, a] + if (identical(fm_tau_count_type(a), "OFF")) -tv * agg(isB & ty == "OFF") else tv * agg(isB & ty != "MKT")
    }
    tyv <- ifelse(isB, "MBI", ty)
    for (t in MBI_TYPES) Wt[[t]][, a] <- agg(ms$wgt * (tyv == t))
  }
  has <- nB > 0 & keep
  # variant moments (policy-independent), keyed like fm_all_moments(); under 2021 also the draw matrices
  pl <- function(x) plans[plan == x]; esi <- pl("ESI"); mom <- list(); ca <- list()
  for (a in c("UN", "PUB", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12")) mom[[a]] <- mbi_mom(mbi_fm_O(sub, cov_var[[a]], esi, prm_core, esi, Omc), keep_O)
  for (t in c("B", "S", "G", "S73", "S87", "S94")) {
    mom[[paste0("m", t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[["mS"]], pl(t), prm_core, NULL, Omc), keep_O)
    ca[[paste0("m", t)]] <- fm_plan_claims(sub, cov_var[["mS"]], pl(t), prm_core)
    for (k in 1:2) {
      a <- paste0("SM", k, "S")
      mom[[paste0("SM", k, t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[[a]], pl(t), prm_core, esi, Omc), keep_O)
      ca[[paste0("SM", k, t)]] <- fm_plan_claims(sub, cov_var[[a]], pl(t), prm_core)
    }
  }
  for (t in c("B", "S", "G")) {
    mom[[paste0("o", t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[["oS"]], pl(t), prm_core, NULL, Omc), keep_O)
    ca[[paste0("o", t)]] <- fm_plan_claims(sub, cov_var[["oS"]], pl(t), prm_core)
  }
  list(kk = kk, sub = sub, eB = eB, nB = nB, nBe = nBe, wB = wB, rF = rF, rFe = rFe, rUe = rUe, cost = cB, claims = clB, wrap = wrB,
       dshift = dsh, has = has, Wt = Wt, mom = mom, ca = ca, isB = isB_l, cov_var = cov_var, Omc = Omc,
       elig_w = sum(ms$wgt[eB]), elig_cost = sum(ms$wgt[eB] * cost_m[eB]))
}

# Credit-eligible buy-in members in each dropped-offer state. Losing an offer can make members eligible for the credit, so the kept-offer
# counts (nBe, rFe, rUe) are wrong there (swarm 1A.3). V0: the offer-drop variants of the state MF was built on. Returns MF with $el_drop,
# keyed "1", "2", "12" by the offers dropped.
mbi_attach_drop_elig <- function(MF, V0, prm_core) {
  if (is.null(MF)) return(NULL)
  ms <- MF$sub$mem; h <- ms$h
  agg <- function(x) c(rowsum(as.numeric(x), h, reorder = TRUE))
  MF$el_drop <- lapply(list(`1` = V0$f01, `2` = V0$f10, `12` = V0$f00), function(f) {
    hs <- data.table::copy(f$hiu[MF$kk]); n0 <- hs$n_ptc_elig; hs[, h := seq_len(.N)]
    m <- ms[, c("h", "on_plan", "is_o1", "is_o2", "rate_w", "ptc_barred"), with = FALSE]
    fm_ptc_eligibility(hs, m, prm_core)
    if (!isTRUE(all.equal(as.numeric(hs$n_ptc_elig), as.numeric(n0)))) stop("mbi_attach_drop_elig: member eligibility does not match the offer-drop variant.", call. = FALSE)
    el <- m$ptc_elig_m
    out <- list(nBe = MF$nBe, rFe = MF$rFe, rUe = MF$rUe)
    for (a in MBI_VAR_COLS) {
      isB <- MF$isB[[a]]; cv <- fm_member_cover(ms, a)
      out$nBe[, a] <- agg(isB & el); out$rFe[, a] <- agg(ms$rate_w * (isB & cv == "F" & el)); out$rUe[, a] <- agg(ms$rate_w * (isB & cv == "U" & el))
    }
    out
  })
  MF
}

# ---- 4c. Variant premiums, utilities and pool pieces at one evaluation ------------------------------------------------
# hu: the HIU rows kk of the evaluated offer state (renumbered h), MF$sub$hiu for the state the setup was built on. Offer-drop states
# change the credit eligibility columns of hiu (fm_ptc_eligibility), so they pass their own rows. keep_O: also return the draw matrix
# of every column (2021 form; the log CV needs it).
mbi_fam_variant <- function(MF, fp, A_struct, shift_kk, prm_core, prm, sched, fac, P_mbi, hu = MF$sub$hiu, keep_O = FALSE) {
  kk <- MF$kk; H <- length(kk)
  fv <- tier_factor(fac); b21 <- hu$base21; rat <- tier_ratio(hu$GESTFIPS, prm_core, hu)
  elig_h <- hu$ptc_base_elig & hu$fpl_proj <= sched$max_fpl
  ptcf <- function(el, rate) ptc_amount(el & rate > 0, hu$fpl_proj, hu$magi_proj, b21 * fv[["S"]] * rate, 1, sched)
  csrf <- function(el, ptc) data.table::fcase(el & ptc > 0 & hu$fpl_proj <= 150, "S94", el & ptc > 0 & hu$fpl_proj <= 200, "S87",
                                              el & ptc > 0 & hu$fpl_proj <= 250, "S73", default = "S")
  ev <- function(m) -(m$e + prm_core$rho / 2 * m$v)
  log_form <- identical(prm_core$utility_form, "2021")
  if (log_form) {
    R <- ncol(MF$mom$UN$O); sc <- fm_log_scale(hu)
    bh <- fm_beta_hiu(list(hiu = hu, mem = MF$sub$mem), prm_core)   # v0.2.5: HIU scale (kk rows share MF$sub's member numbering)
    lu <- function(O, Ca) bh * log_eu(1 / R, O, hu$income, Ca, prm_core$log_cons_floor, sc)   # fm_log_utility()
  }
  pick <- function(prefix, csr, what = c("mom", "ca", "O")) {
    what <- match.arg(what)
    if (what == "O") {
      O <- matrix(0, H, R)
      for (t in unique(csr)) { i <- csr == t; O[i, ] <- MF$mom[[paste0(prefix, t)]]$O[i, ] }
      return(O)
    }
    e <- numeric(H); v <- numeric(H)
    for (t in unique(csr)) { i <- csr == t; x <- MF[[if (what == "ca") "ca" else "mom"]][[paste0(prefix, t)]]
      if (what == "mom") { e[i] <- x$e[i]; v[i] <- x$v[i] } else e[i] <- x[i] }
    if (what == "mom") list(e = e, v = v) else e
  }
  J <- length(MBI_VAR_COLS)
  C <- V <- Cl <- Cl_std <- G1 <- cred <- cred_mbi <- matrix(0, H, J, dimnames = list(NULL, MBI_VAR_COLS))
  Ol <- list()
  rate_on_x <- list(hu$rate_on_x1, hu$rate_on_x2); rate_el_x <- list(hu$rate_elig_x1, hu$rate_elig_x2); el_x <- list(hu$elig_x1, hu$elig_x2)
  peg_mbi <- identical(prm$mbi_ptc_peg, "mbi_premium")
  for (a in MBI_VAR_COLS) {
    nB <- MF$nB[, a]; nBe <- MF$nBe[, a]; rF <- MF$rF[, a]; rFe <- MF$rFe[, a]; rUe <- MF$rUe[, a]
    mbi_prem <- P_mbi * nB; mbi_prem_e <- P_mbi * nBe
    fam_ng <- substr(a, 1, 1) == "m" || substr(a, 1, 2) == "SM"
    t <- if (a %in% MBI_NG) substr(a, nchar(a), nchar(a)) else NA_character_
    if (fam_ng) {
      k <- if (substr(a, 1, 2) == "SM") as.integer(substr(a, 3, 3)) else 0L
      r_on <- if (k == 0) hu$rate_on else rate_on_x[[k]]; r_el <- if (k == 0) hu$rate_elig else rate_el_x[[k]]
      el <- if (k == 0) elig_h else (el_x[[k]] & hu$fpl_proj <= sched$max_fpl)
      g_mkt <- tier_gross(b21, fv, rat, r_on - rF)[, t]; g_el <- tier_gross(b21, fv, rat, r_el - rFe)[, t]
      if (isTRUE(prm$mbi_ptc_elig)) {
        if (peg_mbi) {
          bench <- b21 * fv[["S"]] * pmax(r_el - rFe, 0) + mbi_prem_e
          ptc <- ptc_amount(el & bench > 0, hu$fpl_proj, hu$magi_proj, bench, 1, sched)
        } else {
          ptc <- ptcf(el, r_el + rUe)
        }
        cap <- g_el + mbi_prem_e
      } else {
        ptc <- ptcf(el, r_el - rFe); cap <- g_el
      }
      used <- pmin(ptc, cap)
      esi_part <- if (k == 0) 0 else fp$C[kk, paste0("S", k)]
      C[, a] <- esi_part + pmax(g_mkt + mbi_prem - used, 0)
      csr <- if (t == "S") csrf(el, ptc) else rep(t, H)
      pre <- if (k == 0) "m" else paste0("SM", k)
      if (log_form) { Oa <- pick(pre, csr, "O"); V[, a] <- lu(Oa, C[, a]); if (keep_O) Ol[[a]] <- Oa }
      else { mo <- pick(pre, csr); V[, a] <- -(mo$e + prm_core$rho / 2 * mo$v) }
      Cl[, a] <- pick(pre, csr, "ca"); Cl_std[, a] <- MF$ca[[paste0(pre, t)]]
      G1[, a] <- tier_mult(b21 * (r_on - rF), rat)[, t]
      cred[, a] <- used; cred_mbi[, a] <- ifelse(cap > 0, used * mbi_prem_e / cap, 0)
    } else {
      ptc <- if (!isTRUE(prm$mbi_ptc_elig)) {
        numeric(H)
      } else if (peg_mbi) {
        ptc_amount(elig_h & nBe > 0, hu$fpl_proj, hu$magi_proj, mbi_prem_e, 1, sched)
      } else {
        ptcf(elig_h, rFe + rUe)
      }
      used <- pmin(ptc, mbi_prem_e)
      if (substr(a, 1, 1) == "o") {
        g_off <- tier_gross(b21, fv, rat, hu$rate_off - rF)[, t]
        C[, a] <- pmax(g_off + mbi_prem - used, 0)
        Cl[, a] <- MF$ca[[a]]; Cl_std[, a] <- MF$ca[[a]]
        G1[, a] <- tier_mult(b21 * (hu$rate_off - rF), rat)[, t]
      } else {
        C[, a] <- fp$C[kk, a] + pmax(mbi_prem - used, 0)
      }
      if (log_form) { V[, a] <- lu(MF$mom[[a]]$O, C[, a]); if (keep_O) Ol[[a]] <- MF$mom[[a]]$O } else V[, a] <- ev(MF$mom[[a]])
      cred[, a] <- used; cred_mbi[, a] <- used
    }
  }
  # utility with shifters: the column's calibrated shift for the HIU plus the change from moving members to the buy-in
  sh <- shift_kk + MF$dshift
  Vv <- if (log_form) V + sh else V - C + shift_kk + MF$dshift
  # availability: structural (no budget test) x has a variant x budget test on the variant premium
  over_v <- if (is.finite(prm_core$budget_frac)) (C >= cm_budget_cut(prm_core, hu$hiu_id) * hu$income & C > 0) else FALSE
  Av <- A_struct[, MBI_VAR_COLS, drop = FALSE] & MF$has & !over_v
  out <- list(C = C, V = Vv, A = Av, Cl = Cl, Cl_std = Cl_std, G1 = G1, cred = cred, cred_mbi = cred_mbi)
  if (keep_O) { out$O <- Ol; out$sh <- sh }
  out
}

# ---- 4d. One evaluation of singles and families at ACA factors fac and buy-in premium P_mbi -----------------------------
# Singles in one offer state (d = S$d, or V0$d0 with no_offer = TRUE).
mbi_s_premiums <- function(B, d, fac, P_mbi) {
  pc <- B$base_cal$prm; prm <- B$prm; sched <- B$sched
  sp <- mbi_reprice_singles(cm_premiums(d, pc, sched, factor = fac), d, pc, prm)
  ptc_mbi_s <- if (!isTRUE(prm$mbi_ptc_elig)) numeric(nrow(d)) else if (identical(prm$mbi_ptc_peg, "mbi_premium")) {
    ptc_amount(sp$elig_ptc, d$fpl_proj, d$magi_proj, rep(P_mbi, nrow(d)), d$bench_share, sched)
  } else pmin(sp$ptc, P_mbi)
  list(sp = sp, ptc_mbi_s = ptc_mbi_s, C_mbi = P_mbi - ptc_mbi_s)
}
mbi_s_state <- function(B, d, no_offer, fac, P_mbi, active) {
  S <- B$S; pc <- B$base_cal$prm; prm <- B$prm
  x <- mbi_s_premiums(B, d, fac, P_mbi); sp <- x$sp; C_mbi <- x$C_mbi
  As <- cm_availability(d, pc, sp)
  if (no_offer) As[, "ESI"] <- FALSE
  Vs <- cm_base_utility(d, pc, sp, S$mom, As) + (Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau))
  V_mbi <- if (identical(pc$utility_form, "2021")) {
    cm_beta_single(d, pc) * log_eu(S$mom$P, B$MS$O, d$income, C_mbi, pc$log_cons_floor) + Sh[, "mS"] + prm$mbi_delta   # cm_log_utility()
  } else -(B$MS$e + pc$rho / 2 * B$MS$v) - C_mbi + Sh[, "mS"] + prm$mbi_delta
  over_s <- if (is.finite(pc$budget_frac)) (C_mbi >= cm_budget_cut(pc, d$pid) * d$income & C_mbi > 0) else FALSE
  A_mbi <- active & B$MS$elig & !over_s
  nst <- c(cm_nest_of(d)[cm_alts_of(d)], MBI = "MKT")
  sP <- nl_probs(cbind(Vs, MBI = V_mbi), cbind(As, MBI = A_mbi), nst, cm_mu_of(d, pc), cm_choice_beta(pc))
  list(sP = sP, sp = sp, ptc_mbi_s = x$ptc_mbi_s, Cl = cm_claims(S$sg, S$mom, sp), d = d)
}

# Families in one offer state (fam = F$fam, or an offer-drop variant V0$f01 / f10 / f00 with the dropped offers). The order of the
# availability steps is eo_f_eval()'s (eval_both()'s when nothing is dropped).
mbi_f_premiums <- function(B, fam, dropped, fac) {
  F <- B$F; pc <- B$base_cal$prm
  fp <- mbi_reprice_fam(fm_premiums(fam, pc, B$sched, factor = fac), list(hiu = fam$hiu, mem = F$fam$mem), pc, B$prm)
  fA <- fm_availability(fam, pc, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  for (k in dropped) fA[, eo_alts_offer[[k]]] <- FALSE
  if (isTRUE(pc$off_dominance)) fA[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, pc)                                # D87 Change 2, after forcing
  list(fp = fp, fA = fA)
}
mbi_f_variant_at <- function(B, fam, dropped, fp, fac, P_mbi, keep_O = FALSE) {
  MF <- B$MF; F <- B$F; pc <- B$base_cal$prm; kk <- MF$kk
  hs <- if (!length(dropped)) MF$sub$hiu else { x <- fam$hiu[kk]; x[, h := seq_len(.N)]; x }
  A_struct <- fm_availability(list(mem = MF$sub$mem, hiu = hs, Sp = MF$sub$Sp), pc, list(C = 0 * fp$C[kk, , drop = FALSE], ptc = fp$ptc[kk]))
  for (k in dropped) A_struct[, eo_alts_offer[[k]]] <- FALSE
  if (length(dropped)) {
    el <- MF$el_drop[[paste(dropped, collapse = "")]]
    if (is.null(el)) stop("mbi_f_variant_at: no credit eligibility for the dropped-offer state.", call. = FALSE)
    MF[names(el)] <- el
  }
  mbi_fam_variant(MF, fp, A_struct, F$cal$shift[kk, MBI_VAR_COLS, drop = FALSE], pc, B$prm, B$sched, fac, P_mbi, hu = hs, keep_O = keep_O)
}
mbi_f_state <- function(B, fam, dropped, fac, P_mbi, active) {
  F <- B$F; pc <- B$base_cal$prm; prm <- B$prm; cb <- cm_choice_beta(pc); H <- nrow(fam$hiu)
  pa <- mbi_f_premiums(B, fam, dropped, fac); fp <- pa$fp; fA <- pa$fA
  fV <- fm_base_utility(fam, pc, fp, F$mom, fA) + F$cal$shift
  Pi <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts)); fv_out <- NULL
  MF <- B$MF
  if (active && !is.null(MF)) {
    kk <- MF$kk
    fv_out <- mbi_f_variant_at(B, fam, dropped, fp, fac, P_mbi)
    lam <- prm$mbi_lambda
    for (a in MBI_VAR_COLS) {
      avM <- fA[kk, a]; avB <- fv_out$A[, a]
      WM <- cb * fV[kk, a]; WB <- cb * fv_out$V[, a]
      both <- which(avM & avB); onlyB <- which(avB & !avM)
      if (length(both)) {
        m <- pmax(WM[both], WB[both])
        fV[kk[both], a] <- (m + lam * log(exp((WM[both] - m) / lam) + exp((WB[both] - m) / lam))) / cb
        Pi[kk[both], a] <- 1 / (1 + exp((WM[both] - WB[both]) / lam))
      }
      if (length(onlyB)) { fV[kk[onlyB], a] <- fv_out$V[onlyB, a]; Pi[kk[onlyB], a] <- 1 }
      fA[kk, a] <- avM | avB
    }
    fA <- fm_pub_dominance(fA, F, pc)   # D87: the MBI composite rebuilds UN and S1/S2/S12 from A_struct (no gate), so re-apply it
  }
  fP <- F$probs(fV, fA)
  fPB <- if (is.null(fv_out)) NULL else fP[MF$kk, MBI_VAR_COLS, drop = FALSE] * Pi[MF$kk, MBI_VAR_COLS, drop = FALSE]
  if (isTRUE(prm$mbi_stable_sum)) {
    fPM <- fP
    if (!is.null(fPB)) fPM[MF$kk, MBI_VAR_COLS] <- fP[MF$kk, MBI_VAR_COLS, drop = FALSE] - fPB
  } else {
    fPM <- fP * (1 - Pi)
  }
  list(fp = fp, fA = fA, fP = fP, fPM = fPM, Pi = Pi, fPB = fPB, fv = fv_out, Cl = fm_claims(fam, F$ca, fp), hu = fam$hiu)
}

# B: the run object from mbi_setup(). active = FALSE: no buy-in anywhere (the reference); the result is then the core model's own
# evaluation (eval_both, or eval_both_offers with dv) at fac, plus the COBRA / retiree repricing when that switch is on.
# dv: offer-drop vectors (eo_drop_vectors()) on B's state; NULL when the offer response is off. With dv the singles and families are
# mixed over the offer states exactly as eval_both_offers() mixes them.
mbi_eval <- function(B, fac, P_mbi, active = TRUE, dv = NULL) {
  S <- B$S; F <- B$F; d <- S$d; fam <- F$fam; H <- nrow(fam$hiu); n <- nrow(d)
  if (!is.null(B$offers) && is.null(dv)) stop("mbi_eval: the offer response is on; pass the offer-drop vectors dv.", call. = FALSE)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG"); sw <- d$wgt; fw <- fam$hiu$W / fam$hiu$n_mod
  MF <- B$MF
  s1 <- mbi_s_state(B, d, FALSE, fac, P_mbi, active)
  s_st <- list(list(w = if (is.null(dv)) 1 else 1 - dv$ds, x = s1))
  if (!is.null(dv) && any(dv$ds > 0)) s_st[[2]] <- list(w = dv$ds, x = mbi_s_state(B, B$V0$d0, TRUE, fac, P_mbi, active))
  f_def <- if (is.null(dv)) list(list(f = fam, k = character(0), w = 1)) else
    list(list(f = fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)), list(f = B$V0$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
         list(f = B$V0$f10, k = "2", w = (1 - dv$d1) * dv$d2), list(f = B$V0$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
  f_st <- list()
  for (st in f_def) if (any(st$w > 0)) f_st[[length(f_st) + 1L]] <- list(w = st$w, x = mbi_f_state(B, st$f, st$k, fac, P_mbi, active))
  f1 <- f_st[[1]]$x; sp <- s1$sp; fp <- f1$fp
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n)))
  f_std <- fm_claims(fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  if (is.null(dv)) {
    # ACA single risk pool (MKT + OFF): claims, standard claims, factor-1 premiums, silver premiums (eval_both / silver_components arithmetic)
    sP <- s1$sP; fP <- f1$fP; fPM <- f1$fPM; fPB <- f1$fPB
    claims <- sum(sw * sP[, ng] * s1$Cl) + sum(fw * fPM * f1$Cl)
    prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fPM * fp$gross1)
    std <- sum(sw * sP[, ng] * s_std) + sum(fw * fPM * f_std)
    silver <- sum(sw * sP[, sil_s] * sp$gross1[, sil_s]) + sum(fw * fPM[, sil_f] * fp$gross1[, sil_f])
    if (!is.null(f1$fv)) {
      fwk <- fw[MF$kk]; fv_out <- f1$fv
      claims <- claims + sum(fwk * fPB[, MBI_NG] * fv_out$Cl[, MBI_NG])
      prem1 <- prem1 + sum(fwk * fPB[, MBI_NG] * fv_out$G1[, MBI_NG])
      std <- std + sum(fwk * fPB[, MBI_NG] * fv_out$Cl_std[, MBI_NG])
      silver <- silver + sum(fwk * fPB[, sil_f] * fv_out$G1[, sil_f])
    }
  } else {
    # eval_both_offers() arithmetic, plus the buy-in variants of each family offer state
    sP <- s1$sP; sclaims <- s1$sP[, ng] * s1$Cl
    if (length(s_st) > 1L) {
      s0 <- s_st[[2]]$x; ds <- dv$ds
      sP <- (1 - ds) * s1$sP + ds * s0$sP
      sclaims <- (1 - ds) * s1$sP[, ng] * s1$Cl + ds * s0$sP[, ng] * s0$Cl
    }
    fP <- 0; fPM <- 0; fclaims <- 0; fPB <- NULL; vx <- c(Cl = 0, G1 = 0, std = 0, sil = 0)
    for (st in f_st) {
      x <- st$x; w <- st$w
      fP <- fP + w * x$fP; fPM <- fPM + w * x$fPM; fclaims <- fclaims + w * x$fPM * x$Cl
      if (!is.null(x$fPB)) {
        fwk <- fw[MF$kk]; pb <- w[MF$kk] * x$fPB
        fPB <- if (is.null(fPB)) pb else fPB + pb
        vx <- vx + c(sum(fwk * pb[, MBI_NG] * x$fv$Cl[, MBI_NG]), sum(fwk * pb[, MBI_NG] * x$fv$G1[, MBI_NG]),
                     sum(fwk * pb[, MBI_NG] * x$fv$Cl_std[, MBI_NG]), sum(fwk * pb[, sil_f] * x$fv$G1[, sil_f]))
      }
    }
    claims <- sum(sw * sclaims) + sum(fw * fclaims)
    prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fPM * fp$gross1)
    std <- sum(sw * sP[, ng] * s_std) + sum(fw * fPM * f_std)
    silver <- sum(sw * sP[, sil_s] * sp$gross1[, sil_s]) + sum(fw * fPM[, sil_f] * fp$gross1[, sil_f])
    if (!is.null(fPB)) { claims <- claims + vx[["Cl"]]; prem1 <- prem1 + vx[["G1"]]; std <- std + vx[["std"]]; silver <- silver + vx[["sil"]] }
  }
  # buy-in pool: persons (fw-weighted counts, as the family dollars), loaded cost, claims, wrap
  pool <- c(persons = sum(sw * sP[, "MBI"]), cost = sum(sw * sP[, "MBI"] * B$MS$cost), claims = sum(sw * sP[, "MBI"] * B$MS$claims),
            wrap = sum(sw * sP[, "MBI"] * B$MS$wrap))
  if (!is.null(fPB)) { fwk <- fw[MF$kk]; pool <- pool + c(sum(fwk * fPB * MF$nB), sum(fwk * fPB * MF$cost), sum(fwk * fPB * MF$claims), sum(fwk * fPB * MF$wrap)) }
  states <- list(s = lapply(s_st, function(z) list(w = z$w, sP = z$x$sP, sp = z$x$sp, ptc_mbi_s = z$x$ptc_mbi_s)),
                 f = lapply(f_st, function(z) list(w = z$w, fPM = z$x$fPM, fPB = z$x$fPB, fp = z$x$fp, cred = z$x$fv$cred, cred_mbi = z$x$fv$cred_mbi, hu = z$x$hu)))
  list(sP = sP, fP = fP, fPM = fPM, fPB = fPB, Pi = f1$Pi, fA = f1$fA, sp = sp, fp = fp, fv = f1$fv, ptc_mbi_s = s1$ptc_mbi_s, states = states,
       R = claims / prem1, Rstd = std / prem1, L = (claims - std) / silver, claims = claims, prem1 = prem1,
       pool = pool, ac = if (pool[["persons"]] > 0) pool[["cost"]] / pool[["persons"]] else NA_real_, P_mbi = P_mbi, fac = fac, active = active, dv = dv)
}

# ---- 4e. Employer-offer response (2021 form) ----------------------------------------------------------------------------
# Log-utility CV states on B's offer-state objects X (list(S, F, V0, MS, MF)): eo_log_s_state() / eo_log_f_state() of R/11 with the
# buy-in added. Singles: one more column MBI in the MKT nest (eo_log_value() handles it as any column). Families: the final availability
# (composite and D87 re-applied, as mbi_f_state) and, in $cmp, what the composite needs at any disposable income: the variant premium,
# draws, shifter and availability of every buy-in column. active = FALSE: the plain R/11 states (with the COBRA / retiree repricing).
mbi_cv_s_state <- function(B, X, d, no_offer, fac, P_mbi, active) {
  pc <- B$base_cal$prm; Bx <- mbi_on_state(B, X)
  x <- mbi_s_premiums(Bx, d, fac, P_mbi)
  A <- cm_availability(d, pc, x$sp)
  if (no_offer) A[, "ESI"] <- FALSE
  Sh <- cm_shift_matrix(d, X$S$cal$cells, X$S$cal$delta, X$S$cal$tau)
  st <- eo_log_s_state(X$S, d, pc, x$sp, Sh, A)
  if (!active) return(st)
  over_s <- if (is.finite(pc$budget_frac)) (x$C_mbi >= cm_budget_cut(pc, d$pid) * d$income & x$C_mbi > 0) else FALSE
  A_mbi <- X$MS$elig & !over_s
  st$C <- cbind(st$C, MBI = x$C_mbi); st$costs$MBI <- X$MS$O; st$A <- cbind(st$A, MBI = A_mbi)
  st$shift <- cbind(st$shift, MBI = Sh[, "mS"] + B$prm$mbi_delta); st$nest <- c(st$nest, MBI = "MKT")
  st
}
mbi_cv_f_state <- function(B, X, fam, dropped, fac, P_mbi, active) {
  pc <- B$base_cal$prm; Bx <- mbi_on_state(B, X)
  pa <- mbi_f_premiums(Bx, fam, dropped, fac)
  st <- eo_log_f_state(X$F, fam, pc, pa$fp, pa$fA)
  if (!active || is.null(X$MF)) return(st)
  MF <- X$MF; kk <- MF$kk
  fv <- mbi_f_variant_at(Bx, fam, dropped, pa$fp, fac, P_mbi, keep_O = TRUE)
  A <- pa$fA
  for (a in MBI_VAR_COLS) A[kk, a] <- pa$fA[kk, a] | fv$A[, a]
  st$A <- fm_pub_dominance(A, X$F, pc)
  st$cmp <- list(kk = kk, A0 = pa$fA, avB = fv$A, C = fv$C, O = fv$O, sh = fv$sh, lam = B$prm$mbi_lambda,
                 rows = kk[rowSums(fv$A) > 0])        # HIUs where some variant is available: only these need the composite
  st
}
mbi_on_state <- function(B, X) { B$S <- X$S; B$F <- X$F; B$V0 <- X$V0; B$MS <- X$MS; B$MF <- X$MF; B }

# GNL log-sum of a family CV state with the buy-in composite at disposable income income - charge (rows: HIU indices). The plain part
# is eo_log_value()'s arithmetic; a column with an available variant takes the composite (choice index, cm_choice_beta() = 1).
# derivative = TRUE: list(L, marginal), marginal = minus the derivative in the charge (the value hook of eo_log_value(), R/11).
mbi_log_value_f <- function(st, rows, charge, floor, derivative = FALSE) {
  cm <- st$cmp
  A0 <- (if (is.null(cm)) st$A else cm$A0)[rows, , drop = FALSE]
  V <- st$shift[rows, , drop = FALSE]
  cash <- st$income[rows] - charge; eq <- st$scale[rows]; thr <- floor * eq
  lv <- function(cost, C, i) cm_bsub(st$beta, rows[i]) * rowSums(st$weights * log(pmax(cash[i] - cost - C, thr[i]) / eq[i]))
  dv <- function(cost, C, i) { c0 <- cash[i] - cost - C; cm_bsub(st$beta, rows[i]) * rowSums(st$weights * (c0 > thr[i]) / pmax(c0, thr[i])) }
  D <- if (derivative) matrix(0, nrow(V), ncol(V), dimnames = dimnames(V)) else NULL
  for (a in names(st$costs)) {
    i <- which(A0[, a]); if (!length(i)) next
    V[i, a] <- V[i, a] + lv(st$costs[[a]][rows[i], , drop = FALSE], st$C[rows[i], a], i)
    if (derivative) D[i, a] <- dv(st$costs[[a]][rows[i], , drop = FALSE], st$C[rows[i], a], i)
  }
  if (!is.null(cm)) {
    loc <- match(rows, cm$kk); inn <- which(!is.na(loc))
    for (a in MBI_VAR_COLS) {
      i <- inn[cm$avB[loc[inn], a]]; if (!length(i)) next
      VB <- cm$sh[loc[i], a] + lv(cm$O[[a]][loc[i], , drop = FALSE], cm$C[loc[i], a], i)
      m0 <- A0[i, a]; both <- which(m0); onlyB <- which(!m0)
      DB <- if (derivative) dv(cm$O[[a]][loc[i], , drop = FALSE], cm$C[loc[i], a], i) else NULL
      if (derivative && length(both)) {
        pB <- stats::plogis((VB[both] - V[i[both], a]) / cm$lam)
        D[i[both], a] <- (1 - pB) * D[i[both], a] + pB * DB[both]
      }
      if (derivative && length(onlyB)) D[i[onlyB], a] <- DB[onlyB]
      if (length(both)) {
        WM <- V[i[both], a]; WB <- VB[both]; m <- pmax(WM, WB)
        V[i[both], a] <- m + cm$lam * log(exp((WM - m) / cm$lam) + exp((WB - m) / cm$lam))
      }
      if (length(onlyB)) V[i[onlyB], a] <- VB[onlyB]
    }
  }
  A <- st$A[rows, , drop = FALSE]; L <- gnl_logsum(V, A, st$alpha, st$mu, 1)
  if (!derivative) return(L)
  list(L = L, marginal = rowSums(gnl_probs(V, A, st$alpha, st$mu, 1) * D))
}

# CV of an offer for family rows with the composite: the charge x with L_with(x) = L_without(0), by bracketing as eo_log_cv() and
# then bisection to a bracket width of 1e-7 dollars (no derivative needed through the composite). Same cap at cash income.
mbi_log_cv_f <- function(with, without, rows, floor) {
  if (!length(rows)) return(numeric())
  target <- mbi_log_value_f(without, rows, 0, floor)
  f <- function(j, x) mbi_log_value_f(with, rows[j], x, floor) - target[j]
  Y <- with$income[rows]; res <- numeric(length(rows))
  g0 <- f(seq_along(rows), 0)
  lower <- pmin(-0.5 * Y, -1); upper <- pmax(Y, 0)
  pos <- which(g0 > 1e-13); neg <- which(g0 < -1e-13)
  if (length(pos)) {
    cap <- f(pos, upper[pos]) > 1e-13
    res[pos[cap]] <- upper[pos[cap]]; pos <- pos[!cap]; lower[pos] <- 0
  }
  if (length(neg)) {
    upper[neg] <- 0; ex <- neg
    for (it in seq_len(40L)) { if (!length(ex)) break; ex <- ex[f(ex, lower[ex]) < 0]; lower[ex] <- 2 * lower[ex] }
    if (length(ex)) stop("mbi_log_cv_f: could not bracket a negative root.", call. = FALSE)
  }
  act <- c(pos, neg)
  for (it in seq_len(200L)) {
    act <- act[upper[act] - lower[act] >= 1e-7]
    if (!length(act)) break
    mid <- 0.5 * (lower[act] + upper[act]); g <- f(act, mid)
    up <- g > 0; lower[act[up]] <- mid[up]; upper[act[!up]] <- mid[!up]
  }
  act <- act[upper[act] - lower[act] >= 1e-7]
  if (length(act)) stop("mbi_log_cv_f: bisection did not converge for ", length(act), " HIUs.", call. = FALSE)
  i <- c(pos, neg); res[i] <- 0.5 * (lower[i] + upper[i])
  res
}

# WTP (annual dollars) of each offer holder for their own offer on the offer states X, with the buy-in at (fac, P_mbi) when active
# (eo_wtp() of R/11, log form). targets: NULL (every holder of X) or a gainers table (src, row), as in eo_wtp().
mbi_wtp <- function(B, X, fac, P_mbi, active = TRUE, targets = NULL) {
  pc <- B$base_cal$prm; floor <- pc$log_cons_floor
  s1 <- mbi_cv_s_state(B, X, X$S$d, FALSE, fac, P_mbi, active); s0 <- mbi_cv_s_state(B, X, X$V0$d0, TRUE, fac, P_mbi, active)
  f11 <- mbi_cv_f_state(B, X, X$F$fam, character(0), fac, P_mbi, active)
  f01 <- mbi_cv_f_state(B, X, X$V0$f01, "1", fac, P_mbi, active); f10 <- mbi_cv_f_state(B, X, X$V0$f10, "2", fac, P_mbi, active)
  rows_of <- function(offer, source) if (is.null(targets)) which(offer) else targets$row[targets$src == source]
  s_rows <- rows_of(X$S$d$elig_esi, "s")
  ws <- numeric(nrow(X$S$d)); ws[s_rows] <- eo_log_cv(s1, s0, s_rows, floor, tol = pc$offer_cv_tol)
  solve_f <- function(with, without, offer, source) {
    ans <- numeric(length(offer)); i <- rows_of(offer, source)
    cmp_rows <- unique(c(with$cmp$rows, without$cmp$rows))
    ic <- i[i %in% cmp_rows]; ip <- i[!i %in% cmp_rows]
    ans[ip] <- eo_log_cv(with, without, ip, floor, tol = pc$offer_cv_tol)   # no buy-in variant available in either state: the R/11 solver, unchanged
    if (is.null(pc$offer_cv_tol)) ans[ic] <- mbi_log_cv_f(with, without, ic, floor) else {   # same root by R/11's safeguarded Newton
      hook <- function(st) { st$value <- function(st, rows, charge, floor, derivative) {
        v <- mbi_log_value_f(st, rows, charge, floor, derivative); if (derivative) v else list(L = v) }; st }
      ans[ic] <- eo_log_cv(hook(with), hook(without), ic, floor, tol = pc$offer_cv_tol)
    }
    ans
  }
  list(s = ws, f1 = solve_f(f11, f01, X$F$fam$hiu$offer1, "f1"), f2 = solve_f(f11, f10, X$F$fam$hiu$offer2, "f2"))
}

# One offer pass at (fac, P_mbi): scenario WTP minus base WTP, drop and gain probabilities and the drop vectors on B's evaluation state.
# Calls the shared eo_offer_response() helper (R/11_employer_offers.R; Opus B4) so 11_employer_offers.R and 26_medicare_buyin.R execute
# identical holder/gainer, freeze, imputation, and persistence logic.
mbi_offer_dv <- function(B, fac, P_mbi, active = TRUE, P_prev = NULL, P0_override = NULL) {
  O <- B$offers; h <- O$h; prm <- B$base_cal$prm; kappa <- O$kappa; firms <- O$firms; gain <- O$gain
  w_s <- mbi_wtp(B, O$Xh, fac, P_mbi, active)
  ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
  dW <- numeric(nrow(h)); dW[O$ord] <- ws - O$wb
  dWn <- NULL
  if (!is.null(gain) && (!is.null(firms) || !is.null(O$wb_nh))) {
    w1 <- mbi_wtp(B, O$X, fac, P_mbi, active, targets = gain$nh)
    dWn <- ifelse(gain$nh$src == "s", w1$s[gain$nh$row], ifelse(gain$nh$src == "f1", w1$f1[gain$nh$row], w1$f2[gain$nh$row])) - O$wb_nh
  }
  resp <- eo_offer_response(h, if (is.null(gain)) NULL else gain$nh, dW, dWn, firms = firms, prm = prm, kappa = kappa,
                            P_prev = P_prev, P0_override = P0_override)
  hd <- resp$holders; nhp <- resp$gainers
  if (is.null(gain)) {
    dv <- eo_drop_vectors(hd, B$S, B$F)
  } else {
    dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), B$S, B$F)
  }
  list(dv = dv, holders = hd, gainers = nhp, P_state = resp$P_state, P0_state = resp$P0_state,
       summary = data.table::data.table(holders_m = sum(hd$wgt) / 1e6, offers_lost_m = sum(hd$wgt * hd$d) / 1e6,
                                        gained_m = if (is.null(nhp)) 0 else sum(nhp$wgt * nhp$g) / 1e6,
                                        mean_dW = sum(hd$wtp_w * hd$dW) / sum(hd$wtp_w)))
}

# ---- 5. Solvers ---------------------------------------------------------------------------------------------------------------
# Inner: ACA silver-loading root at a fixed buy-in premium (solve_premiums_silver logic, anchored at base_cal$b0). start: warm start for phi_std.
mbi_solve_aca <- function(B, P_mbi, active = TRUE, start = NULL, L_start = NULL, tol = 1e-7, verbose = FALSE, dv = NULL) {
  b0 <- B$base_cal$b0
  if (is.null(b0)) stop("mbi_solve_aca: base_cal$b0 is NULL (silver_load must be on, as in s14).", call. = FALSE)
  pc <- B$base_cal$prm
  tol_use <- if (!is.null(pc$prem_root_tol)) pc$prem_root_tol else tol
  inner_tol <- if (!is.null(pc$prem_inner_tol)) pc$prem_inner_tol else 1e-9
  inner_maxit <- if (!is.null(pc$prem_inner_tol)) 80L else 40L
  strict_inner <- !is.null(pc$prem_inner_tol)
  L <- if (is.null(L_start)) b0$L else L_start
  any_cap_hit <- FALSE
  fac <- function(phis, L) c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis)
  if (prem_joint_on(pc)) {
    j <- joint_solve(function(x) { if (!joint_domain_ok(x[1], x[2])) return(NULL); e <- mbi_eval(B, fac(x[1], x[2]), P_mbi, active, dv); list(e = e, r = x - c(e$Rstd / b0$Rstd, e$L)) },
                     x = c(if (is.null(start)) 1 else start, L), tol = pc$prem_joint_tol, stall_tol = pc$prem_joint_stall_tol)
    if (!is.null(j)) return(mbi_joint_finish(j, fac(j$x[1], j$x[2])))
    message("mbi_solve_aca: joint solver stalled; using the nested solver.")
  }
  g <- function(phis) {
    done <- FALSE
    for (it in seq_len(inner_maxit)) { e <- mbi_eval(B, fac(phis, L), P_mbi, active, dv); gap <- abs(e$L - L); L <<- e$L; if (gap < inner_tol) { done <- TRUE; break } }
    if (!done) {
      any_cap_hit <<- TRUE
      msg <- sprintf("mbi_solve_aca: CSR load loop gap %.2e >= %.2e after %d iters at phi_std %.5f", gap, inner_tol, inner_maxit, phis)
      if (strict_inner) stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
    }
    if (verbose) cat(sprintf("    aca: phi_std %.6f L %.5f -> Rstd/Rstd0 %.6f\n", phis, L, e$Rstd / b0$Rstd))
    e$Rstd / b0$Rstd - phis
  }
  c0 <- if (is.null(start)) 1 else start
  lo <- c0 - 0.03; hi <- c0 + 0.03
  glo <- g(lo); ghi <- g(hi)
  while (glo < 0 && lo > 0.2) { lo <- lo - 0.1; glo <- g(lo) }
  while (ghi > 0 && hi < 2.5) { hi <- hi + 0.1; ghi <- g(hi) }
  if (sign(glo) == sign(ghi)) stop("mbi_solve_aca: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lo, hi), f.lower = glo, f.upper = ghi, tol = tol_use)
  phi_pick <- r$root
  g(phi_pick)
  f <- fac(phi_pick, L)
  e <- mbi_eval(B, f, P_mbi, active, dv)
  res_root <- e$Rstd / b0$Rstd - phi_pick
  inner_gap_final <- abs(e$L - L)
  aca_disc <- FALSE; prem_jump_width <- NA_real_
  if (strict_inner) {
    if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol) {
      stop(sprintf("mbi_solve_aca: post-root inner_gap check failed (inner_gap=%.2e >= %.2e).", inner_gap_final, inner_tol), call. = FALSE)
    }
    if (!is.finite(res_root)) {
      stop("mbi_solve_aca: post-root residual is non-finite.", call. = FALSE)
    }
    if (abs(res_root) > 1e-6) {
      eps <- max(4 * r$estim.prec, 1e-8)
      g_m <- g(r$root - eps); g_p <- g(r$root + eps)
      if (is.finite(r$estim.prec) && r$estim.prec <= max(10 * tol_use, 1e-9) &&
          is.finite(g_m) && is.finite(g_p) && (g_m * g_p <= 0) && abs(res_root) < 1e-2 && abs(g_p - g_m) < 1e-2) {
        aca_disc <- TRUE; prem_jump_width <- abs(g_p - g_m)
        cand_phi <- c(r$root - eps, r$root, r$root + eps)
        cand_g <- c(g_m, res_root, g_p)
        phi_pick <- cand_phi[which.min(abs(cand_g))]
        g(phi_pick)
        f <- fac(phi_pick, L)
        e <- mbi_eval(B, f, P_mbi, active, dv)
        res_root <- e$Rstd / b0$Rstd - phi_pick
        inner_gap_final <- abs(e$L - L)
        if (!is.finite(inner_gap_final) || inner_gap_final >= inner_tol || !is.finite(res_root) || abs(res_root) >= 1e-2) {
          stop(sprintf("mbi_solve_aca: post-jump check failed (prem_resid=%.2e, inner_gap=%.2e >= %.2e).", res_root, inner_gap_final, inner_tol), call. = FALSE)
        }
        warning(sprintf("mbi_solve_aca: bracketed discrete jump at phi_std=%.8f (prem_resid=%.2e, jump=%.2e, estim.prec=%.2e).",
                        phi_pick, res_root, prem_jump_width, r$estim.prec), call. = FALSE)
      } else {
        stop(sprintf("mbi_solve_aca: post-root residual check failed (prem_resid=%.2e, inner_gap=%.2e, estim.prec=%.2e).",
                     res_root, inner_gap_final, r$estim.prec), call. = FALSE)
      }
    }
  }
  e$phi_std <- phi_pick; e$csr_load <- L; e$factors <- f; e$aca_iter <- r$iter
  e$prem_resid <- res_root; e$inner_gap <- inner_gap_final; e$any_cap_hit <- any_cap_hit
  e$aca_discontinuous <- aca_disc; e$prem_jump_width <- prem_jump_width
  e
}

# Result fields of a joint solution, as mbi_solve_aca() reports them.
mbi_joint_finish <- function(j, f) {
  e <- j$state$e; e$phi_std <- j$x[1]; e$csr_load <- j$x[2]; e$factors <- f; e$aca_iter <- j$evals
  e$prem_resid <- -j$state$r[1]; e$inner_gap <- abs(j$state$r[2]); e$any_cap_hit <- FALSE
  e$aca_discontinuous <- j$stalled; e$prem_jump_width <- if (j$stalled) j$resid else NA_real_; e$joint <- j[c("x", "B", "evals", "resid")]
  e
}

# Standalone pool, joint solver: phi_std, the silver load and the buy-in premium (as a multiple of P0) together. NULL if it stalls or
# the pool empties (fewer than min_enr persons) or the premium ends more than max_move times above or below its start P0: with adverse
# selection there can be a second, high-premium root, and only the bracketing search in mbi_solve_pool() decides whether a pool unravels.
# A solve stopped at a jump is refused when the buy-in premium misses average cost by tol_h dollars or more (the nested solver's tolerance).
mbi_solve_pool_joint <- function(B, dv, st0, P0, warm = NULL, min_enr = 1000, max_move = 1.5, tol_h = 0.5) {
  b0 <- B$base_cal$b0; pc <- B$base_cal$prm
  fac <- function(x) c(B = x[1], S = x[1] * (1 + x[2]) / (1 + b0$L), G = x[1])
  j <- joint_solve(function(x) {
    if (x[3] <= 0 || !joint_domain_ok(x[1], x[2])) return(NULL)
    e <- mbi_eval(B, fac(x), x[3] * B$P_pop, TRUE, dv)
    if (!(e$pool[["persons"]] >= min_enr)) return(NULL)
    list(e = e, r = x - c(e$Rstd / b0$Rstd, e$L, e$ac / B$P_pop))
  }, x = if (is.null(warm$x)) c(st0, b0$L, P0 / B$P_pop) else warm$x, B = warm$B, tol = pc$prem_joint_tol, stall_tol = pc$prem_joint_stall_tol)
  if (is.null(j)) return(NULL)
  e <- mbi_joint_finish(j, fac(j$x)); P <- j$x[3] * B$P_pop
  if (P > max_move * P0 || P < P0 / max_move || abs(e$ac - P) >= tol_h) return(NULL)
  e$aca_discontinuous <- max(abs(j$state$r[1:2])) > pc$prem_joint_tol   # Marketplace prices only; the buy-in premium has its own flag
  e$outer <- list(P = P, converged = TRUE, unraveled = FALSE, discontinuous = abs(j$state$r[3]) > pc$prem_joint_tol, path = data.frame(iter = j$evals, P = P, AC = e$ac, h = e$ac - P))
  e$pool_mode <- "standalone_55_64"
  e
}

# Outer: buy-in premium fixed point P = AC(P) on h(P) = AC(P) - P using secant + safeguarded bracketing (secant-bisection once a sign change
# is found). h_fun(P) returns list(ac = AC at the inner equilibrium, ...); if `pool` with `persons` is present, points with enrollment below
# min_enr are treated as collapsed (empty pool) rather than valid roots.
# Unraveling: if h(P) stays positive across the viable bracket up to max_mult x P0 (or until enrollment collapses below min_enr), returns
# converged = FALSE, unraveled = TRUE. Discontinuity: if a viable sign change shrinks to hi - lo <= tol_P (budget-cliff jump across zero),
# returns converged = TRUE, discontinuous = TRUE at the endpoint with smaller |h|.
mbi_outer_solve <- function(h_fun, P0, tol = 0.5, maxit = 40L, max_mult = 5, min_enr = 1000, tol_P = 1.0, verbose = FALSE) {
  path <- data.frame(iter = integer(0), P = numeric(0), AC = numeric(0), h = numeric(0))
  get_enr <- function(st) if (!is.null(st$pool) && "persons" %in% names(st$pool)) unname(st$pool[["persons"]]) else NA_real_
  viable <- function(st, hP) is.finite(hP) && (is.na(get_enr(st)) || get_enr(st) >= min_enr)
  # Track the tightest sign-change bracket among viable evaluations
  br_lo <- NA_real_; h_lo <- NA_real_; st_lo <- NULL
  br_hi <- NA_real_; h_hi <- NA_real_; st_hi <- NULL
  pts <- list()
  record <- function(it, P, st) {
    hP <- st$ac - P
    path[nrow(path) + 1L, ] <<- c(it, P, st$ac, hP)
    if (verbose) cat(sprintf("  mbi outer %2d: P %.2f AC %.2f h %.3f\n", it, P, st$ac, hP))
    if (viable(st, hP)) {
      pts[[length(pts) + 1L]] <<- list(P = P, h = hP, st = st)
      # Update tightest bracket across all viable points seen so far
      ord <- order(vapply(pts, `[[`, numeric(1), "P"))
      sp <- pts[ord]
      best_w <- Inf
      for (i in seq_len(length(sp) - 1L)) {
        if (sp[[i]]$h * sp[[i + 1L]]$h < 0) {
          w <- sp[[i + 1L]]$P - sp[[i]]$P
          if (w < best_w) {
            best_w <- w
            br_lo <<- sp[[i]]$P; h_lo <<- sp[[i]]$h; st_lo <<- sp[[i]]$st
            br_hi <<- sp[[i + 1L]]$P; h_hi <<- sp[[i + 1L]]$h; st_hi <<- sp[[i + 1L]]$st
          }
        }
      }
    }
    hP
  }
  P <- P0; last <- h_fun(P); hP <- record(0L, P, last)
  if (!viable(last, hP)) return(list(P = P, converged = FALSE, unraveled = TRUE, discontinuous = FALSE, path = path, state = last))
  if (abs(hP) < tol) return(list(P = P, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = path, state = last))
  Pp <- NA_real_; hp <- NA_real_; scanned <- FALSE; prev_w <- Inf
  it <- 0L
  while (it < maxit) {
    it <- it + 1L
    if (!is.na(br_lo) && !is.na(br_hi)) {
      cur_w <- br_hi - br_lo
      if (cur_w <= tol_P) {
        pick_lo <- abs(h_lo) <= abs(h_hi)
        return(list(P = if (pick_lo) br_lo else br_hi, converged = TRUE, unraveled = FALSE, discontinuous = TRUE,
                    path = path, state = if (pick_lo) st_lo else st_hi))
      }
      # Safeguarded secant inside the bracket, forcing bisection whenever the previous bracket step did not halve the width
      P_sec <- br_lo - h_lo * cur_w / (h_hi - h_lo)
      margin <- 0.05 * cur_w
      use_sec <- (cur_w <= 0.5 * prev_w) && is.finite(P_sec) && P_sec > br_lo + margin && P_sec < br_hi - margin
      Pn <- if (use_sec) P_sec else 0.5 * (br_lo + br_hi)
      prev_w <- cur_w
    } else {
      Pn <- if (is.na(Pp) || hP == hp) P + hP else P - hP * (P - Pp) / (hP - hp)
      if (!is.finite(Pn) || Pn <= 0 || abs(Pn - P) > 0.5 * P) Pn <- P + 0.5 * hP
      # If unbracketed after 8 steps or jumping above max_mult * P0, run a fixed grid scan to distinguish a missed root from true unraveling
      if (!scanned && (it >= 8L || Pn > max_mult * P0)) {
        scanned <- TRUE
        grid_P <- unique(c(seq(0.35 * P0, P0, length.out = 4L), seq(P0, max_mult * P0, length.out = 9L)))
        for (Pg in grid_P) {
          if (any(abs(vapply(pts, `[[`, numeric(1), "P") - Pg) < 1e-3)) next
          it <- it + 1L
          st_g <- h_fun(Pg); hg <- record(it, Pg, st_g)
          if (viable(st_g, hg) && abs(hg) < tol) return(list(P = Pg, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = path, state = st_g))
          if (!is.na(br_lo)) break
          if (!viable(st_g, hg) && Pg > P0) break   # pool collapsed above P0 with no sign change
        }
        if (is.na(br_lo)) {
          all_pos <- length(pts) > 0L && all(vapply(pts, `[[`, numeric(1), "h") > 0)
          return(list(P = P, converged = FALSE, unraveled = all_pos, discontinuous = FALSE, path = path, state = last))
        }
        next
      }
      if (Pn > max_mult * P0) return(list(P = Pn, converged = FALSE, unraveled = TRUE, discontinuous = FALSE, path = path, state = last))
    }
    Pp <- P; hp <- hP; P <- Pn
    last <- h_fun(P); hP <- record(it, P, last)
    if (viable(last, hP) && abs(hP) < tol) return(list(P = P, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = path, state = last))
    if (!viable(last, hP) && is.na(br_lo)) return(list(P = P, converged = FALSE, unraveled = TRUE, discontinuous = FALSE, path = path, state = last))
  }
  list(P = P, converged = viable(last, hP) && abs(hP) < tol, unraveled = FALSE, discontinuous = FALSE, path = path, state = last)
}

# ---- 6. Setup and scenario solve -------------------------------------------------------------------------------------------
# base_cal: calibrate_baseline() (silver_load on). prm: cm_params() carrying the mbi_* switches (the core fields must equal base_cal$prm's,
# which is checked). sched: schedule of the scenario and the reference (current law). offers: "none" (no offer response, the Wave 4
# behavior) or "perm" / "temp" (employer offers respond, kappa = eo_kappa(); 2021 form only; under offer_two_way the evaluation runs on
# the full-offer universe of eo_gain_universe(), as score_policy() does).
mbi_setup <- function(base_cal, prm, sched, root = ".", offers = c("none", "perm", "temp")) {
  offers <- match.arg(offers)
  pc <- base_cal$prm
  if (!pc$utility_form %in% c("2019", "2021")) stop("Medicare Buy-In module: unknown utility form.", call. = FALSE)
  if (!is.null(base_cal$F$k) || cm_par_on(base_cal$S$d)) stop("Medicare Buy-In module: mBk and Route S must be off.", call. = FALSE)
  core <- setdiff(names(pc), grep("^mbi_", names(pc), value = TRUE))
  if (!identical(pc[core], prm[core])) stop("mbi_setup: prm must match base_cal$prm outside the mbi_* fields.", call. = FALSE)
  if (identical(prm$mbi_pool, "merged_65p") && !(is.numeric(prm$mbi_cost_65p) && is.finite(prm$mbi_cost_65p) && prm$mbi_cost_65p > 0))
    stop("mbi_setup: mbi_pool = \"merged_65p\" needs mbi_cost_65p (no default; no filed source).", call. = FALSE)
  shares <- mbi_shares(root)
  rates <- if (isTRUE(prm$mbi_source_prices)) provider_price_ratios(root) else NULL
  MS <- mbi_singles_setup(base_cal$S, prm, shares, rates)
  MF <- mbi_fam_setup(base_cal$F, pc, prm, shares, base_cal$plans, rates)
  # population-average loaded cost of everyone eligible (person weights): the pooled_65p premium and the outer starting value
  ws <- base_cal$S$d$wgt[MS$elig]
  P_pop <- (sum(ws * MS$cost[MS$elig]) + (if (is.null(MF)) 0 else MF$elig_cost)) / (sum(ws) + (if (is.null(MF)) 0 else MF$elig_w))
  av <- mbi_av(base_cal$S$sg$P[MS$elig, , drop = FALSE], base_cal$S$sg$S[MS$elig, , drop = FALSE], ws, shares, prm,
               mbi_member_price_ratios(base_cal$S$d[MS$elig, ], rates))
  B <- list(base_cal = base_cal, prm = prm, sched = sched, shares = shares, MS = MS, MF = MF, P_pop = P_pop, av_singles = av,
            eligible_m = (sum(ws) + (if (is.null(MF)) 0 else MF$elig_w)) / 1e6,
            S = base_cal$S, F = base_cal$F, V0 = base_cal$V0, offers = NULL)
  if (offers == "none") return(B)
  # ---- employer-offer response ----
  if (!identical(pc$utility_form, "2021")) stop("mbi_setup: the offer response is built for the 2021 log form only.", call. = FALSE)
  if (is.null(base_cal$V0) || is.null(base_cal$holders)) stop("mbi_setup: the offer response needs base_cal$V0 and base_cal$holders.", call. = FALSE)
  MF <- mbi_attach_drop_elig(MF, base_cal$V0, pc)
  Xh <- list(S = base_cal$S, F = base_cal$F, V0 = base_cal$V0, MS = MS, MF = MF)       # holders' WTP: the fixed-offer state
  X <- Xh; gain <- NULL
  if (isTRUE(pc$offer_two_way)) {
    gain <- eo_gain_universe(base_cal$S, base_cal$F, p2_person_file(base_cal), pc, base_cal$plans)
    X <- list(S = gain$S, F = gain$F, V0 = gain$V0, MS = mbi_singles_setup(gain$S, prm, shares, rates),
              MF = mbi_attach_drop_elig(mbi_fam_setup(gain$F, pc, prm, shares, base_cal$plans, rates), gain$V0, pc))
  }
  h <- base_cal$holders
  firms <- if (!is.null(pc$synthetic_firms_file)) readRDS(pc$synthetic_firms_file)
  if (!is.null(firms)) h <- eo_firm_rates(data.table::copy(h), firms)
  if (!is.null(gain) && is.null(gain$nh$cell)) gain$nh <- eo_gain_cells(gain$nh, h, pc)
  B0 <- B
  O <- list(mode = offers, kappa = eo_kappa(pc, offers), h = h, firms = firms, gain = gain, X = X, Xh = Xh, passes = 2L,
            ord = c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2")))
  # base WTP (no buy-in, phi = 1, the reference schedule): holders on the fixed-offer state, gainers on the universe
  wb <- mbi_wtp(B0, Xh, 1, 0, active = FALSE)
  O$wb <- c(wb$s[h[src == "s", row]], wb$f1[h[src == "f1", row]], wb$f2[h[src == "f2", row]])
  O$wb_nh <- NULL
  if (!is.null(gain) && (pc$offer_gain_dw != "holders" || !is.null(firms))) {
    w0 <- mbi_wtp(B0, X, 1, 0, active = FALSE, targets = gain$nh)
    O$wb_nh <- ifelse(gain$nh$src == "s", w0$s[gain$nh$row], ifelse(gain$nh$src == "f1", w0$f1[gain$nh$row], w0$f2[gain$nh$row]))
  }
  # reference offer states: every holder keeps the offer, no gainer gains one
  O$dv0 <- eo_drop_vectors(rbind(h[, .(src, row, d = 0)], if (is.null(gain)) NULL else gain$nh[, .(src, row, d = 1)]), X$S, X$F)
  B <- mbi_on_state(B, X); B$offers <- O
  B
}

# Premium of a fixed-premium pool (pooled_65p, merged_65p); NA for the standalone pool.
mbi_fixed_premium <- function(B) {
  switch(B$prm$mbi_pool,
         pooled_65p = B$P_pop,
         merged_65p = { x <- B$prm$mbi_cost_65p
                        if (!(is.numeric(x) && is.finite(x) && x > 0)) stop("mbi_solve: mbi_pool = \"merged_65p\" needs mbi_cost_65p.", call. = FALSE)
                        x },
         NA_real_)
}

# Reference (no buy-in, repricing as set; with the offer response: every offer kept, none gained) and scenario equilibria.
mbi_reference <- function(B, verbose = FALSE) mbi_solve_aca(B, 0, active = FALSE, verbose = verbose, dv = B$offers$dv0)

# Pools at fixed offer states dv (NULL: no offer response). P0: starting premium of the standalone pool.
mbi_solve_pool <- function(B, dv, st0, P0 = B$P_pop, verbose = FALSE, joint = NULL) {
  Pf <- mbi_fixed_premium(B)
  if (!is.na(Pf)) {
    e <- mbi_solve_aca(B, Pf, TRUE, start = st0, verbose = verbose, dv = dv)
    e$outer <- list(P = Pf, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = data.frame(iter = 0, P = Pf, AC = e$ac, h = NA_real_))
    e$pool_mode <- B$prm$mbi_pool; return(e)
  }
  if (prem_joint_on(B$base_cal$prm)) {
    e <- mbi_solve_pool_joint(B, dv, st0, P0, warm = joint)
    if (!is.null(e)) return(e)
    message("mbi_solve_pool: joint solver stalled; using the bracketing search on the buy-in premium.")
  }
  warm <- st0; Lw <- NULL
  h_fun <- function(P) {
    e <- mbi_solve_aca(B, P, TRUE, start = warm, L_start = Lw, verbose = FALSE, dv = dv)
    warm <<- e$phi_std; Lw <<- e$csr_load
    e
  }
  o <- mbi_outer_solve(h_fun, P0, verbose = verbose)
  e <- o$state; e$outer <- o[c("P", "converged", "unraveled", "discontinuous", "path")]; e$pool_mode <- "standalone_55_64"
  if (!o$converged) warning("mbi_solve: buy-in premium did not converge (unraveled = ", o$unraveled, ").", call. = FALSE)
  e
}

# Offer response: legacy two passes when offer_outer_tol is NULL, or joint convergence on max(|d_new-d_old|, |g_new-g_old|) < tol
# up to offer_outer_maxit when set. Supports active = FALSE (post-expiry persistence decay) and P_prev / P0_override.
mbi_solve <- function(B, ref = NULL, verbose = FALSE, active = TRUE, P_prev = NULL, P0_override = NULL) {
  prm <- B$prm; pc <- B$base_cal$prm
  if (!isTRUE(prm$mbi_on)) { r <- if (is.null(ref)) mbi_reference(B) else ref; r$pool_mode <- "off"; return(r) }
  st0 <- if (is.null(ref)) 1 else ref$phi_std
  if (is.null(B$offers)) {
    if (!isTRUE(active)) { r <- mbi_solve_aca(B, 0, active = FALSE, start = st0, verbose = verbose); r$pool_mode <- "off"; return(r) }
    return(mbi_solve_pool(B, NULL, st0, verbose = verbose))
  }
  fac <- 1; Pf <- mbi_fixed_premium(B); P <- if (!isTRUE(active)) 0 else if (is.na(Pf)) B$P_pop else Pf; hist <- list()
  use_tol <- !is.null(pc$offer_outer_tol)
  max_passes <- if (use_tol) pc$offer_outer_maxit else B$offers$passes
  last_od <- NULL; prev2_od <- NULL; prev_e <- NULL; outer_gap <- NA_real_; outer_conv <- !use_tol
  diagnostic_only <- FALSE; cycle_diag <- NULL; cycle_hits <- 0L; e <- NULL
  for (pass in seq_len(max_passes)) {
    if (verbose) cat("Buy-in offer pass", pass, ": willingness to pay\n")
    od <- mbi_offer_dv(B, fac, P, active = active, P_prev = P_prev, P0_override = P0_override)
    if (!is.null(last_od)) {
      gap_d <- max(abs(od$holders$d - last_od$holders$d))
      gap_ph <- max(abs(od$holders$P_eff - last_od$holders$P_eff))
      gap_g <- if (is.null(od$gainers)) 0 else max(abs(od$gainers$g - last_od$gainers$g))
      gap_pnh <- if (is.null(od$gainers)) 0 else max(abs(od$gainers$P_eff - last_od$gainers$P_eff))
      outer_gap <- max(gap_d, gap_g, gap_ph, gap_pnh)
      if (use_tol && outer_gap < pc$offer_outer_tol) {
        # Commit the last price-solved state (last_od, e, hist) so evaluation, dv, history,
        # holders/gainers, and P_state all correspond to the exact same converged state.
        outer_conv <- TRUE
        if (verbose) cat(sprintf("Buy-in offer outer loop converged at pass %d (gap %.2e < %.2e)\n", pass, outer_gap, pc$offer_outer_tol))
        break
      }
      # v0.3.10 N5 / B2: relative 2-cycle detection (gap2 < 1e-3 * outer_gap on 2 consecutive passes while outer_gap >= tol).
      if (use_tol && pass >= 4L && !is.null(prev2_od) && outer_gap >= pc$offer_outer_tol) {
        g2_d <- max(abs(od$holders$d - prev2_od$holders$d))
        g2_ph <- max(abs(od$holders$P_eff - prev2_od$holders$P_eff))
        g2_g <- if (is.null(od$gainers)) 0 else max(abs(od$gainers$g - prev2_od$gainers$g))
        g2_pnh <- if (is.null(od$gainers)) 0 else max(abs(od$gainers$P_eff - prev2_od$gainers$P_eff))
        gap2 <- max(g2_d, g2_g, g2_ph, g2_pnh)
        if (gap2 < 1e-3 * outer_gap) cycle_hits <- cycle_hits + 1L else cycle_hits <- 0L
        if (cycle_hits >= 2L) {
          h_diff <- abs(od$holders$d - last_od$holders$d); ih <- which(h_diff > 1e-4)
          mov_h <- if (length(ih)) data.table::data.table(
            pid = od$holders$pid[ih], src = od$holders$src[ih], row = od$holders$row[ih], wgt = od$holders$wgt[ih],
            d_A = last_od$holders$d[ih], d_B = od$holders$d[ih], diff_d = h_diff[ih]
          ) else data.table::data.table(pid = integer(), src = character(), row = integer(), wgt = numeric(), d_A = numeric(), d_B = numeric(), diff_d = numeric())
          amp <- list(d_insured_m = NA_real_, d_esi_m = NA_real_, d_net_fed_B = NA_real_)
          if (!is.null(prev_e) && !is.null(ref)) {
            lA <- mbi_ledger(B, e, ref); lB <- mbi_ledger(B, prev_e, ref)
            amp <- list(d_insured_m = abs((-lA$coverage$change_total[["UN"]]) - (-lB$coverage$change_total[["UN"]])),
                        d_esi_m = abs(lA$coverage$change_total[["ESI"]] - lB$coverage$change_total[["ESI"]]),
                        d_net_fed_B = abs(lA$net_federal_B - lB$net_federal_B))
          }
          cycle_diag <- list(detected = TRUE, pass = pass, outer_gap = outer_gap, gap2 = gap2,
                             n_holders_moving = nrow(mov_h), holders_moving = mov_h, amplitude = amp,
                             state_committed = "last_price_solved")
          if (!isTRUE(pc$offer_cycle_diag)) {
            stop(sprintf("mbi_solve: outer offer-price loop entered a 2-cycle at pass %d (gap %.2e >= tol %.2e, gap2 %.2e).",
                         pass, outer_gap, pc$offer_outer_tol, gap2), call. = FALSE)
          }
          outer_conv <- FALSE; diagnostic_only <- TRUE
          warning(sprintf("mbi_solve: diagnostic 2-cycle quarantined at pass %d (gap %.2e, gap2 %.2e).", pass, outer_gap, gap2), call. = FALSE)
          break
        }
      }
    }
    prev_e <- if (pass > 1L) e else NULL
    if (isTRUE(active)) {
      # Start each standalone buy-in pool solve from P (within a single node's outer loop; across nodes, mbi_persistence_option_b starts from P_pop per Opus E3).
      e <- mbi_solve_pool(B, od$dv, st0, P, verbose, joint = if (length(e$joint$x) == 3L) e$joint)
    } else {
      e <- mbi_solve_aca(B, 0, active = FALSE, start = st0, verbose = verbose, dv = od$dv)
      e$outer <- list(P = 0, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = data.frame(iter = 0, P = 0, AC = NA_real_, h = NA_real_))
      e$pool_mode <- "off"
    }
    hist[[pass]] <- cbind(data.table::data.table(pass = pass, phi_for_wtp = tier_factor(fac)[["S"]], P_for_wtp = P, phi = e$factors[["S"]], P_mbi = e$P_mbi), od$summary)
    prev2_od <- last_od; last_od <- od
    fac <- e$factors; P <- e$P_mbi; st0 <- e$phi_std
  }
  if (use_tol && !isTRUE(outer_conv) && !isTRUE(diagnostic_only)) {
    stop(sprintf("mbi_solve: outer offer-price loop did not converge within %d iterations (gap %.2e >= tol %.2e).",
                 max_passes, outer_gap, pc$offer_outer_tol), call. = FALSE)
  }
  e$offers <- list(mode = B$offers$mode, kappa = B$offers$kappa, passes = data.table::rbindlist(hist), holders = last_od$holders, gainers = last_od$gainers, dv = last_od$dv,
                   P_state = last_od$P_state, P0_state = last_od$P0_state, outer_gap = outer_gap, outer_converged = outer_conv,
                   diagnostic_only = diagnostic_only, cycle_diag = cycle_diag)
  e
}

# Fixed-cohort 2026$ persistence path for Medicare Buy-In (years t = 1..years; mirrors eo_persistence_path()).
mbi_persistence_path <- function(base_cal, prm, sched, years = 10L, policy_years = Inf, outer_tol = 1e-8, root = ".", verbose = FALSE) {
  stopifnot(inherits(base_cal, "base_cal"), is.numeric(years), length(years) == 1L, years >= 1L)
  years <- as.integer(years)
  bc <- base_cal; p_run <- prm
  if (!is.null(outer_tol)) { bc$prm$offer_outer_tol <- outer_tol; p_run$offer_outer_tol <- outer_tol }
  if (!is.null(bc$prm$offer_temp_mult)) { bc$prm$offer_temp_mult[] <- 1; p_run$offer_temp_mult[] <- 1 }
  B <- mbi_setup(bc, p_run, sched, root = root, offers = "perm")
  ref <- mbi_reference(B, verbose = FALSE)
  P_prev <- NULL; P0_override <- NULL
  yr_res <- vector("list", years); rows <- vector("list", years)
  any_diag <- FALSE
  sum_fn <- if (isTRUE(p_run$mbi_stable_sum)) neumaier_sum else sum
  for (t in seq_len(years)) {
    in_force <- t <= policy_years
    if (verbose) cat(sprintf("mbi_persistence_path year %d/%d (in_force=%s)\n", t, years, in_force))
    e <- mbi_solve(B, ref = ref, verbose = verbose, active = in_force, P_prev = P_prev, P0_override = P0_override)
    led <- mbi_ledger(B, e, ref)
    P_prev <- e$offers$P_state
    if (is.null(P0_override)) P0_override <- e$offers$P0_state
    if (isTRUE(e$offers$diagnostic_only)) any_diag <- TRUE
    yr_res[[t]] <- list(eval = e, ledger = led)
    ch <- led$coverage$change_total
    bhp_b <- if (!is.null(led$bhp_1332)) sum(led$bhp_1332$change) else 0
    led_resid <- led$net_federal_B - (led$ptc$change_B + led$medicaid_change_B - led$esi$revenue_gain_B + led$mbi$net_federal_B + bhp_b)
    rows[[t]] <- data.table::data.table(
      year = t, in_force = in_force,
      d_insured_m = -ch[["UN"]], d_mkt_m = ch[["MKT"]], d_esi_m = ch[["ESI"]],
      d_mcd_m = ch[["MCD"]], d_off_m = ch[["OFF"]], d_mbi_m = ch[["MBI"]],
      offers_lost_m = e$offers$passes[.N, offers_lost_m],
      offers_gained_m = e$offers$passes[.N, gained_m],
      bench_pct = 100 * (unname(e$factors[["S"]]) / unname(ref$factors[["S"]]) - 1),
      P_mbi = e$P_mbi, ac_minus_P = e$ac - e$P_mbi,
      discontinuous = isTRUE(e$outer$discontinuous),
      aca_discontinuous = isTRUE(e$aca_discontinuous),
      prem_resid = if (!is.null(e$prem_resid)) as.numeric(e$prem_resid) else NA_real_,
      prem_jump_width = if (!is.null(e$prem_jump_width)) as.numeric(e$prem_jump_width) else NA_real_,
      pool_converged = isTRUE(e$outer$converged) && !isTRUE(e$outer$unraveled),
      ptc_B = led$ptc$change_B, mcd_fed_B = led$medicaid_change_B,
      esi_excl_B = -led$esi$revenue_gain_B, mbi_net_B = led$mbi$net_federal_B,
      bhp_1332_B = bhp_b, net_fed_B = led$net_federal_B,
      outer_gap = e$offers$outer_gap, outer_passes = nrow(e$offers$passes),
      outer_converged = isTRUE(e$offers$outer_converged) && !any_diag,
      diagnostic_only = any_diag,
      cov_cons_m = sum_fn(unname(ch)),
      ledger_resid_B = led_resid
    )
  }
  list(B = B, ref = ref, years = yr_res, summary = data.table::rbindlist(rows))
}

# v0.3.10 N6: Option B "single-target persistence" for Medicare Buy-In.
# Solves finite-year nodes (default c(1L, 5L, 10L)) directly with offer_persistence_r = r^t synchronized on
# BOTH base_cal$prm and prm, P_prev = NULL, offer_temp_mult = 1, starting every node from P_pop (per Opus E3).
# B4: saves each node immediately to save_dir (if given) and returns pass/fail flags without discarding solves.
mbi_persistence_option_b <- function(base_cal, prm, sched, years = 10L, nodes = c(1L, 5L, 10L), outer_tol = 1e-8, root = ".", verbose = FALSE, r0_ref = NULL, save_dir = NULL) {
  stopifnot(inherits(base_cal, "base_cal"), is.numeric(years), length(years) == 1L, years >= 1L)
  years <- as.integer(years); nodes <- sort(unique(as.integer(nodes)))
  r_base <- base_cal$prm$offer_persistence_r
  if (is.null(r_base)) r_base <- prm$offer_persistence_r
  if (is.null(r_base)) stop("mbi_persistence_option_b: offer_persistence_r must be set.", call. = FALSE)
  is_scalar_r <- length(r_base) == 1L && r_base > 0 && r_base < 1
  if (is_scalar_r && length(nodes) != 3L) stop("mbi_persistence_option_b: quadratic interpolation requires exactly 3 nodes.", call. = FALSE)
  if (!is.null(save_dir)) dir.create(save_dir, recursive = TRUE, showWarnings = FALSE)
  sum_fn <- if (isTRUE(prm$mbi_stable_sum)) neumaier_sum else sum
  node_res <- vector("list", length(nodes)); names(node_res) <- paste0("y", nodes)
  node_rows <- vector("list", length(nodes))
  # Build B and ref once with node 1's synchronized prm (B$offers holds firms/h/wb; offer_persistence_r is updated on BOTH objects per node).
  bc0 <- base_cal; p0 <- prm
  if (!is.null(outer_tol)) { bc0$prm$offer_outer_tol <- outer_tol; p0$offer_outer_tol <- outer_tol }
  if (!is.null(bc0$prm$offer_temp_mult)) { bc0$prm$offer_temp_mult[] <- 1; p0$offer_temp_mult[] <- 1 }
  bc0$prm$offer_persistence_r <- r_base^nodes[1L]; p0$offer_persistence_r <- r_base^nodes[1L]
  B <- mbi_setup(bc0, p0, sched, root = root, offers = "perm")
  ref <- mbi_reference(B, verbose = FALSE)
  for (i in seq_along(nodes)) {
    t <- nodes[i]
    B$base_cal$prm$offer_persistence_r <- r_base^t
    B$prm$offer_persistence_r <- r_base^t
    if (verbose) cat(sprintf("mbi_persistence_option_b node year %d (r^t = %s)\n", t, paste(format(r_base^t, digits = 6), collapse = ",")))
    t0 <- proc.time()[["elapsed"]]
    e <- mbi_solve(B, ref = ref, verbose = verbose, active = TRUE, P_prev = NULL, P0_override = NULL)
    led <- mbi_ledger(B, e, ref)
    el <- proc.time()[["elapsed"]] - t0
    node_res[[i]] <- list(eval = e, ledger = led)
    ch <- led$coverage$change_total
    bhp_b <- if (!is.null(led$bhp_1332)) sum(led$bhp_1332$change) else 0
    led_resid <- led$net_federal_B - (led$ptc$change_B + led$medicaid_change_B - led$esi$revenue_gain_B + led$mbi$net_federal_B + bhp_b)
    row_i <- data.table::data.table(
      year = t, s = if (is_scalar_r) 1 - r_base^t else NA_real_, node_type = "solved",
      d_insured_m = -ch[["UN"]], d_mkt_m = ch[["MKT"]], d_esi_m = ch[["ESI"]],
      d_mcd_m = ch[["MCD"]], d_off_m = ch[["OFF"]], d_mbi_m = ch[["MBI"]],
      offers_lost_m = e$offers$passes[.N, offers_lost_m],
      offers_gained_m = e$offers$passes[.N, gained_m],
      bench_pct = 100 * (unname(e$factors[["S"]]) / unname(ref$factors[["S"]]) - 1),
      P_mbi = e$P_mbi, ac_minus_P = e$ac - e$P_mbi,
      discontinuous = isTRUE(e$outer$discontinuous),
      aca_discontinuous = isTRUE(e$aca_discontinuous),
      prem_resid = if (!is.null(e$prem_resid)) as.numeric(e$prem_resid) else NA_real_,
      prem_jump_width = if (!is.null(e$prem_jump_width)) as.numeric(e$prem_jump_width) else NA_real_,
      pool_converged = isTRUE(e$outer$converged) && !isTRUE(e$outer$unraveled),
      ptc_B = led$ptc$change_B, mcd_fed_B = led$medicaid_change_B,
      esi_excl_B = -led$esi$revenue_gain_B, mbi_net_B = led$mbi$net_federal_B,
      bhp_1332_B = bhp_b, net_fed_B = led$net_federal_B,
      outer_gap = e$offers$outer_gap, outer_passes = nrow(e$offers$passes),
      outer_converged = isTRUE(e$offers$outer_converged),
      any_cap_hit = isTRUE(e$any_cap_hit),
      cov_cons_m = sum_fn(unname(ch)),
      ledger_resid_B = led_resid,
      elapsed_s = el
    )
    node_rows[[i]] <- row_i
    if (!is.null(save_dir)) {
      saveRDS(list(node = t, eval = e, ledger = led, row = row_i), file.path(save_dir, sprintf("mbi_optb_y%d.rds", t)))
      data.table::fwrite(data.table::rbindlist(node_rows[seq_len(i)]), file.path(save_dir, "mbi_optb_nodes_partial.csv"))
    }
  }
  nd <- data.table::rbindlist(node_rows)
  interp_cols <- c("d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m", "d_mbi_m",
                   "offers_lost_m", "offers_gained_m", "bench_pct", "P_mbi",
                   "ptc_B", "mcd_fed_B", "esi_excl_B", "mbi_net_B", "bhp_1332_B", "net_fed_B")
  solved_checks <- list(
    all_finite = all(vapply(interp_cols, function(cl) all(is.finite(nd[[cl]])), logical(1))),
    outer_converged = all(nd$outer_converged %in% TRUE),
    pool_converged = all(nd$pool_converged %in% TRUE),
    no_cap_hit = !any(nd$any_cap_hit %in% TRUE),
    no_aca_jump = !any(nd$aca_discontinuous %in% TRUE),
    cov_cons_1e12 = all(is.finite(nd$cov_cons_m) & abs(nd$cov_cons_m) < 1e-12),
    ledger_resid_1e9 = all(is.finite(nd$ledger_resid_B) & abs(nd$ledger_resid_B) < 1e-9)
  )
  if (!is_scalar_r) {
    return(list(B = B, ref = ref, nodes = node_res, node_table = nd, summary = nd, interpolated = FALSE, oos_r0 = NULL,
                checks_pass = all(unlist(solved_checks)), check_details = solved_checks))
  }
  s_nodes <- 1 - r_base^nodes
  yrs <- seq_len(years); s_all <- 1 - r_base^yrs
  W <- lagrange_quad_weights(s_nodes, s_all)
  M <- as.matrix(nd[, interp_cols, with = FALSE])
  out_mat <- W %*% M
  sm <- data.table::data.table(year = yrs, s = s_all,
                               node_type = ifelse(yrs %in% nodes, "solved", "interpolated_single_target"))
  for (j in seq_along(interp_cols)) sm[, (interp_cols[j]) := out_mat[, j]]
  sm[, `:=`(ac_minus_P = NA_real_, discontinuous = NA, aca_discontinuous = NA, prem_resid = NA_real_, prem_jump_width = NA_real_,
            pool_converged = NA,
            outer_gap = NA_real_, outer_passes = NA_integer_, outer_converged = NA, any_cap_hit = NA,
            cov_cons_m = -d_insured_m + d_mkt_m + d_esi_m + d_mcd_m + d_off_m + d_mbi_m,
            ledger_resid_B = net_fed_B - (ptc_B + mcd_fed_B + esi_excl_B + mbi_net_B + bhp_1332_B),
            elapsed_s = NA_real_)]
  for (i in seq_along(nodes)) {
    k <- which(sm$year == nodes[i])
    sm[k, `:=`(ac_minus_P = nd$ac_minus_P[i], discontinuous = nd$discontinuous[i],
               aca_discontinuous = nd$aca_discontinuous[i], prem_resid = nd$prem_resid[i],
               prem_jump_width = nd$prem_jump_width[i],
               pool_converged = nd$pool_converged[i],
               outer_gap = nd$outer_gap[i], outer_passes = nd$outer_passes[i],
               outer_converged = nd$outer_converged[i], any_cap_hit = nd$any_cap_hit[i],
               cov_cons_m = nd$cov_cons_m[i], ledger_resid_B = nd$ledger_resid_B[i],
               elapsed_s = nd$elapsed_s[i])]
  }
  interp_checks <- list(
    interp_cov_cons_1e11 = all(is.finite(sm$cov_cons_m) & abs(sm$cov_cons_m) < 1e-11),
    interp_ledger_resid_1e9 = all(is.finite(sm$ledger_resid_B) & abs(sm$ledger_resid_B) < 1e-9)
  )
  all_checks <- c(solved_checks, interp_checks)
  oos_r0 <- NULL
  if (!is.null(r0_ref)) {
    w1 <- lagrange_quad_weights(s_nodes, 1)
    pred_s1 <- drop(w1 %*% M); names(pred_s1) <- interp_cols
    oos_r0 <- data.table::data.table(
      metric = c("offers_lost_m", "d_insured_m", "d_esi_m", "d_mbi_m", "bench_pct", "net_fed_B"),
      quad_at_s1 = unname(pred_s1[c("offers_lost_m", "d_insured_m", "d_esi_m", "d_mbi_m", "bench_pct", "net_fed_B")]),
      actual_r0 = c(r0_ref$offers_lost_m, r0_ref$d_insured_m, r0_ref$d_esi_m, r0_ref$d_mbi_m, r0_ref$bench_pct, r0_ref$net_fed_B)
    )
    oos_r0[, diff := quad_at_s1 - actual_r0]
  }
  list(B = B, ref = ref, nodes = node_res, node_table = nd, summary = sm[], interpolated = TRUE, s_nodes = s_nodes, oos_r0 = oos_r0,
       checks_pass = all(unlist(all_checks)), check_details = all_checks)
}

# ---- 7. Coverage and ledger -------------------------------------------------------------------------------------------------------
# Neumaier compensated column summation over blocks (eliminates O(N * eps) drift in rowsum() without any residual plug).
mbi_stable_colsums <- function(M, block = 256L) {
  n <- nrow(M); k <- ncol(M)
  if (n == 0L) return(stats::setNames(numeric(k), colnames(M)))
  s <- numeric(k); c_err <- numeric(k)
  starts <- seq.int(1L, n, by = block)
  for (st in starts) {
    en <- min(st + block - 1L, n)
    x <- colSums(M[st:en, , drop = FALSE])
    t <- s + x
    hi <- abs(s) >= abs(x)
    c_err <- c_err + ifelse(hi, (s - t) + x, (x - t) + s)
    s <- t
  }
  stats::setNames(s + c_err, colnames(M))
}

# Member-level probability of each type (UN, MCD, ESI, MKT, OFF, MBI) for families; singles by row. Returns persons (millions) by type for
# all modeled persons and by age band (under mbi_min_age, mbi_min_age-64).
mbi_coverage <- function(B, e) {
  S <- B$S; F <- B$F; d <- S$d; mem <- F$fam$mem; prm <- B$prm
  band <- function(age) ifelse(age >= prm$mbi_min_age, "55_64", "lt55")
  sP <- e$sP
  sm <- cbind(UN = sP[, "UN"], MCD = sP[, "MCD"], ESI = sP[, "ESI"], MKT = rowSums(sP[, c("mB", "mS", "mG")]), OFF = rowSums(sP[, c("oB", "oS", "oG")]),
              MBI = if ("MBI" %in% colnames(sP)) sP[, "MBI"] else 0)
  pm <- matrix(0, nrow(mem), length(MBI_TYPES), dimnames = list(NULL, MBI_TYPES))
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a)); pa <- e$fPM[mem$h, a]
    for (t in fm_types) pm[, t] <- pm[, t] + pa * (ty == t)
  }
  if (!is.null(e$fPB)) {
    MF <- B$MF; im <- which(mem$h %in% MF$kk); hs <- MF$sub$mem$h
    for (a in MBI_VAR_COLS) {
      cv <- fm_member_cover(MF$sub$mem, a); ty <- ifelse(MF$isB[[a]], "MBI", fm_member_type(a, cv)); pa <- e$fPB[hs, a]
      for (t in MBI_TYPES) pm[im, t] <- pm[im, t] + pa * (ty == t)
    }
    # non-variant columns of the kk HIUs: their whole mass is in fPM already (Pi = 0 there)
  }
  if (isTRUE(prm$mbi_stable_sum)) {
    agg <- function(w, M, g) {
      bnames <- sort(unique(g))
      out <- matrix(0, length(bnames), ncol(M), dimnames = list(bnames, colnames(M)))
      for (b in bnames) {
        idx <- which(g == b)
        out[b, ] <- mbi_stable_colsums(w[idx] * M[idx, , drop = FALSE]) / 1e6
      }
      out
    }
    rs <- agg(d$wgt, sm, band(d$A_AGE)); rf <- agg(mem$wgt, pm, band(mem$A_AGE))
    bnames <- sort(unique(c(rownames(rs), rownames(rf))))
    tot <- matrix(0, length(bnames), ncol(sm), dimnames = list(bnames, colnames(sm)))
    for (b in bnames) tot[b, ] <- (if (b %in% rownames(rs)) rs[b, ] else 0) + (if (b %in% rownames(rf)) rf[b, ] else 0)
  } else {
    agg <- function(w, M, g) { out <- rowsum(w * M, g); out / 1e6 }
    rs <- agg(d$wgt, sm, band(d$A_AGE)); rf <- agg(mem$wgt, pm, band(mem$A_AGE))
    tot <- rbind(rs, rf); tot <- rowsum(tot, rownames(tot))
  }
  list(by_band = tot, total = colSums(tot), singles = colSums(rs), families = colSums(rf))
}

# PTC (dollars): per unit credit x probability, with revenue part capped at liability. Returns totals in $B and the split by units with /
# without an eligible member, and the part attributed to buy-in premiums. Summed over the offer states of e (one state, weight 1,
# without the offer response); each state uses its own premiums and credit-eligibility columns.
mbi_ptc <- function(B, e, liab) {
  S <- B$S; F <- B$F; d <- S$d; hu0 <- F$fam$hiu; sched <- B$sched
  fv <- tier_factor(e$fac); fw <- hu0$W / hu0$n_mod; mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  s_cr <- 0; s_rev <- 0; s_mbi <- 0
  for (st in e$states$s) {
    sp <- st$sp; sP <- st$sP
    cs <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
    s_cr <- s_cr + st$w * (rowSums(sP[, mk] * cs) + sP[, "MBI"] * st$ptc_mbi_s)
    s_mbi <- s_mbi + st$w * (sP[, "MBI"] * st$ptc_mbi_s)
    s_rev <- s_rev + st$w * (rowSums(sP[, mk] * ledger_rev_part(cs, liab$s)) + sP[, "MBI"] * ledger_rev_part(st$ptc_mbi_s, liab$s))
  }
  f_cr <- 0; f_rev <- 0; f_mbi <- 0
  for (st in e$states$f) {
    fp <- st$fp; hu <- st$hu; fPM <- st$fPM; H <- nrow(hu)
    # families, original-variant mass (ledger_ptcf_f arithmetic, per HIU)
    g_el <- sweep(fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
    cr_h <- numeric(H); rev_h <- numeric(H); mbi_h <- numeric(H)
    for (j in 1:3) { cr <- pmin(fp$ptc, g_el[, j]); cr_h <- cr_h + fPM[, mk[j]] * cr; rev_h <- rev_h + fPM[, mk[j]] * ledger_rev_part(cr, liab$h) }
    for (k in 1:2) {
      el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
      ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]], 1, sched)
      for (j in 1:3) { a <- paste0("SM", k, tn[j]); cr <- pmin(ptc_k, fp$gross1_elig[, a] * fv[[tn[j]]])
        cr_h <- cr_h + fPM[, a] * cr; rev_h <- rev_h + fPM[, a] * ledger_rev_part(cr, liab$h) }
    }
    if (!is.null(st$fPB)) {
      kk <- B$MF$kk
      cr_h[kk] <- cr_h[kk] + rowSums(st$fPB * st$cred)
      rev_h[kk] <- rev_h[kk] + rowSums(st$fPB * ledger_rev_part(st$cred, liab$h[kk]))
      mbi_h[kk] <- rowSums(st$fPB * st$cred_mbi)
    }
    f_cr <- f_cr + st$w * cr_h; f_rev <- f_rev + st$w * rev_h; f_mbi <- f_mbi + st$w * mbi_h
  }
  n <- nrow(d); H0 <- nrow(hu0)
  s_cr <- rep_len(s_cr, n); s_rev <- rep_len(s_rev, n); s_mbi <- rep_len(s_mbi, n); f_cr <- rep_len(f_cr, H0); f_rev <- rep_len(f_rev, H0); f_mbi <- rep_len(f_mbi, H0)
  s_el <- B$MS$elig; f_el <- seq_len(H0) %in% (if (is.null(B$MF)) integer(0) else B$MF$kk)
  tot <- (sum(d$wgt * s_cr) + sum(fw * f_cr)) / 1e9; rev <- (sum(d$wgt * s_rev) + sum(fw * f_rev)) / 1e9
  list(total_B = tot, revenue_B = rev, outlay_B = tot - rev,
       on_mbi_B = (sum(d$wgt * s_mbi) + sum(fw * f_mbi)) / 1e9,
       units_with_eligible_B = (sum(d$wgt[s_el] * s_cr[s_el]) + sum(fw[f_el] * f_cr[f_el])) / 1e9,
       units_without_eligible_B = (sum(d$wgt[!s_el] * s_cr[!s_el]) + sum(fw[!f_el] * f_cr[!f_el])) / 1e9)
}

mbi_ledger <- function(B, e, ref) {
  S <- B$S; F <- B$F; pc <- B$base_cal$prm; prm <- B$prm
  liab <- ledger_liability(S, F, isTRUE(pc$ledger_liab_once)); mt <- ledger_mtr(S, F)
  std <- function(x) list(sP = x$sP[, cm_alts, drop = FALSE], fP = x$fP, fk = NULL)
  p1 <- mbi_ptc(B, e, liab); p0 <- mbi_ptc(B, ref, liab)
  per <- ledger_medicaid_per_enrollee()
  age_r <- if (!is.null(pc$ledger_age_19_25_ratio)) pc$ledger_age_19_25_ratio else NA_real_
  dual_s <- if (!is.null(pc$ledger_dual_cost_share)) pc$ledger_dual_cost_share else 0
  fmap <- if (isTRUE(pc$ledger_state_fmap)) ledger_state_fmap() else NULL
  m1 <- ledger_medicaid(S, F, std(e), per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)
  m0 <- ledger_medicaid(S, F, std(ref), per, age_19_25_ratio = age_r, dual_cost_share = dual_s, fmap = fmap)
  tax <- function(x) ledger_esi_tax_state(S, F, std(x), pc, pc$esi_prem_growth_2026, mt, budget_split = TRUE)
  x1 <- tax(e); x0 <- tax(ref)
  # Offer/voluntary split (v0.3): when offers respond, evaluate the fixed-offer counterfactual at solved scenario
  # prices (e$fac, e$P_mbi) holding employer offers at B$offers$dv0, matching ledger_compute() in 18_ledger.R.
  e_fixed <- if (is.null(B$offers)) e else mbi_eval(B, e$fac, e$P_mbi, active = isTRUE(e$active), dv = B$offers$dv0)
  x_fixed <- if (is.null(B$offers)) x1 else tax(e_fixed)
  esi <- ledger_esi_change(x0, x_fixed, x1, pc$esi_decline_passthrough)
  pool <- e$pool; receipts <- e$P_mbi * pool[["persons"]] / 1e9; outlays <- pool[["cost"]] / 1e9
  mbi_net <- outlays - receipts
  esi_gain <- esi$gain[["total"]]
  bhp_1332 <- NULL; bhp_change_B <- 0
  if (isTRUE(pc$ledger_bhp_1332)) {
    bhp_base <- ledger_bhp_1332(S, F, std(ref), ref$fac, B$sched)
    bhp_scen <- ledger_bhp_1332(S, F, std(e), e$fac, B$sched)
    bhp_1332 <- list(base = bhp_base, scen = bhp_scen, change = bhp_scen - bhp_base)
    bhp_change_B <- sum(bhp_1332$change)
  }
  # retiree-ESI crowd-out memo: ESI persons among units whose policyholder is a flagged retiree
  fl_s <- mbi_flags(S$d, prm); fl_m <- mbi_flags(F$fam$mem, prm)
  ret_h <- unique(F$fam$mem$h[fl_m$retiree & F$fam$mem$policyholder])
  cv1 <- mbi_coverage(B, e); cv0 <- mbi_coverage(B, ref)
  esi_ret <- function(x) {
    s <- sum(S$d$wgt[fl_s$retiree & S$d$esi_own] * x$sP[fl_s$retiree & S$d$esi_own, "ESI"])
    f <- 0; for (a in fm_alts) { n_a <- F$tc$W$ESI[ret_h, a]; f <- f + sum(x$fP[ret_h, a] * n_a) }
    (s + f) / 1e6
  }
  d_ret <- esi_ret(e) - esi_ret(ref)
  list(
    ptc = list(scen = p1, ref = p0, change_B = p1$total_B - p0$total_B, outlay_change_B = p1$outlay_B - p0$outlay_B, revenue_change_B = p1$revenue_B - p0$revenue_B,
               on_mbi_B = p1$on_mbi_B, secondary_without_eligible_B = p1$units_without_eligible_B - p0$units_without_eligible_B,
               with_eligible_change_B = p1$units_with_eligible_B - p0$units_with_eligible_B),
    medicaid_change_B = m1$total_B - m0$total_B,
    esi = list(revenue_gain_B = esi_gain, on_budget_gain_B = esi$gain[["on_budget"]], off_budget_gain_B = esi$gain[["off_budget"]],
               voluntary_employer_gain_B = esi$voluntary["total", "employer"], voluntary_employee_gain_B = esi$voluntary["total", "employee"],
               offer_change_gain_B = sum(esi$offers["total", ]),
               d_persons_m = x1$esi_persons_m - x0$esi_persons_m,
               note = "Employee deductions use national KFF premium contributions and assume pretax treatment; fixed-offer counterfactual evaluated at solved scenario prices."),
    bhp_1332 = bhp_1332,
    mbi = list(premium = e$P_mbi, persons_fw_m = pool[["persons"]] / 1e6, receipts_B = receipts, outlays_B = outlays, claims_B = pool[["claims"]] / 1e9, wrap_B = pool[["wrap"]] / 1e9,
               net_federal_B = mbi_net, ac = e$ac),
    net_federal_B = (p1$total_B - p0$total_B) + (m1$total_B - m0$total_B) - esi_gain + mbi_net + bhp_change_B,
    on_budget_net_B = (p1$total_B - p0$total_B) + (m1$total_B - m0$total_B) - esi$gain[["on_budget"]] + mbi_net + bhp_change_B,
    retiree_memo = list(d_esi_persons_m = d_ret, employer_saving_B_memo = -d_ret * 1e6 * mbi_full_prem(1, pc) * (1 - prm$mbi_retiree_share) / 1e9,
                        note = "memo only: retiree ESI persons leaving ESI x full single premium x (1 - retiree share); not in net federal"),
    coverage = list(scen = cv1, ref = cv0, change_total = cv1$total - cv0$total, change_by_band = cv1$by_band - cv0$by_band))
}
