# =============================================================================
# 26_medicare_buyin.R   (PROMPT; Wave 4, 2026-12-02)
# Medicare Buy-In at 55 (ages mbi_min_age..64) as a standalone scenario layer on a calibrated s14 baseline. Default OFF: nothing in the
# core model calls this file, and every entry point returns the reference state unchanged unless prm$mbi_on is TRUE.
#
#   1. Service split: choice_model/data/meps_55_64_service_shares.csv (MEPS-HC 2023-24, ages 55-64, by spending group g; built by
#      choice_model/data_build/meps_55_64_service_shares.R). Spending in state g is split into A_inp, B_fac, B_prof, D_rx, other.
#   2. oop_medicare(): Medicare cost sharing on Medicare-priced spending (commercial / mbi_price_ratio), three designs (00_params.R).
#      Returns per-state OOP (the 2021 form's state costs), Medicare claims and wrap claims.
#   3. COBRA / retiree ESI repricing (mbi_cobra_retiree), applied to the reference AND the scenario; shifters are not recalibrated.
#   4. Choice set. Singles: a new alternative MBI in the MKT nest (shifter = the person's Marketplace shifter + mbi_delta).
#      Families: for each HIU with an eligible member, every column where an eligible member is uninsured (U) or on the family's
#      nongroup plan (m*, o*, SM*) gets an MBI variant in which those members take the buy-in and everyone else keeps the column's
#      coverage (so UN -> MBI + rest uninsured, S2 -> ESI_2 + MBI_1, mB -> MBI_1 + MKT rest, SM1S -> ESI + MBI + MKT rest). The variant
#      enters the column as a log-sum composite with scale mbi_lambda (the mBk pattern, R/21_kids_family_alt.R); fm_alts, alpha,
#      mu_family and beta are untouched. Variant shifter: the moved members count as Marketplace members (+ mbi_delta each).
#   5. Two pools. ACA single risk pool (MKT + OFF, silver-only CSR loading, anchored at base_cal$b0, as solve_premiums_silver) and the
#      buy-in pool. standalone_55_64: premium P = loaded average cost of buy-in enrollees, solved jointly (outer secant on P, inner
#      ACA root at each P). pooled_65p: P fixed at the loaded average cost of all eligible persons; the selection loss is federal.
#   6. mbi_ledger(): PTC (ACA plans and buy-in, outlay / revenue split, units with vs without an eligible member), Medicaid, ESI
#      exclusion offset (on-/off-budget), buy-in receipts vs outlays, retiree-ESI crowd-out memo.
# 2019 utility form only. No employer-offer response (households only). CY2026 steady state, not a fiscal-year path.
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
  out <- list(oop = oAB + oD + Scat$other, claims = claims, wrap = wrap, cost = claims * (1 + adm) + wrap * (1 + prm$mbi_wrap_load))
  if (is.matrix(Scat$A_inp)) out <- lapply(out, function(x) { dim(x) <- dim(Scat$A_inp); x })
  out
}

# Category split of a spending matrix whose column (or, for draws, state index st) is the spending group.
mbi_split <- function(S, shares, st = NULL) {
  stats::setNames(lapply(MBI_CATS, function(cc) {
    if (is.null(st)) sweep(S, 2, shares[, cc], "*") else { x <- S * shares[st, cc]; dim(x) <- dim(S); x }
  }), MBI_CATS)
}

# Actuarial value of a design on a set of persons (P, S: n x 16), weights w: 1 - E[OOP] / E[commercial-priced spending].
mbi_av <- function(P, S, w, shares, prm, ratios = NULL) {
  mc <- oop_medicare(mbi_split(S, shares), prm, ratios)
  1 - sum(w * rowSums(P * mc$oop)) / sum(w * rowSums(P * S))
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
  mc <- oop_medicare(mbi_split(S$sg$S, shares), prm, mbi_member_price_ratios(d, rates))
  mo <- oop_moments(S$sg$P, mc$oop)
  list(elig = elig, e = mo$e, v = mo$v, cost = rowSums(S$sg$P * mc$cost), claims = rowSums(S$sg$P * mc$claims), wrap = rowSums(S$sg$P * mc$wrap),
       O = if (identical(prm$utility_form, "2021")) mc$oop else NULL)
}

# ---- 4b. Families setup ---------------------------------------------------------------------------------------------------
# HIU OOP draw matrix for a coverage assignment (the arithmetic of fm_oop_moments, 08_family_utility.R), with cover "B" (buy-in) members
# priced by the Medicare engine (Omc: member x draw OOP) instead.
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
  if (any(isU)) O <- O + rowsum(uninsured_cost(Sp, fam$hiu$fpl[h], fam$hiu$income[h], prm_core, liq = fam$hiu$liq[h], nw = fam$hiu$networth[h]) * isU, h, reorder = TRUE)
  if (any(isB)) O <- O + rowsum(Omc * isB, h, reorder = TRUE)
  O
}
mbi_mom <- function(O) { e <- rowMeans(O); list(e = e, v = pmax(rowMeans(O^2) - e^2, 0) * ncol(O) / (ncol(O) - 1)) }

mbi_fam_setup <- function(F, prm_core, prm, shares, plans, rates = NULL) {
  mem <- F$fam$mem; hu <- F$fam$hiu
  elig_m <- mem$A_AGE >= prm$mbi_min_age & mem$A_AGE <= 64 & mem$lawful
  kk <- sort(unique(mem$h[elig_m]))
  if (!length(kk)) return(NULL)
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
  # variant moments (policy-independent), keyed like fm_all_moments()
  pl <- function(x) plans[plan == x]; esi <- pl("ESI"); mom <- list(); ca <- list()
  for (a in c("UN", "PUB", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12")) mom[[a]] <- mbi_mom(mbi_fm_O(sub, cov_var[[a]], esi, prm_core, esi, Omc))
  for (t in c("B", "S", "G", "S73", "S87", "S94")) {
    mom[[paste0("m", t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[["mS"]], pl(t), prm_core, NULL, Omc))
    ca[[paste0("m", t)]] <- fm_plan_claims(sub, cov_var[["mS"]], pl(t), prm_core)
    for (k in 1:2) {
      a <- paste0("SM", k, "S")
      mom[[paste0("SM", k, t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[[a]], pl(t), prm_core, esi, Omc))
      ca[[paste0("SM", k, t)]] <- fm_plan_claims(sub, cov_var[[a]], pl(t), prm_core)
    }
  }
  for (t in c("B", "S", "G")) {
    mom[[paste0("o", t)]] <- mbi_mom(mbi_fm_O(sub, cov_var[["oS"]], pl(t), prm_core, NULL, Omc))
    ca[[paste0("o", t)]] <- fm_plan_claims(sub, cov_var[["oS"]], pl(t), prm_core)
  }
  list(kk = kk, sub = sub, eB = eB, nB = nB, nBe = nBe, wB = wB, rF = rF, rFe = rFe, rUe = rUe, cost = cB, claims = clB, wrap = wrB,
       dshift = dsh, has = has, Wt = Wt, mom = mom, ca = ca, isB = isB_l, cov_var = cov_var,
       elig_w = sum(ms$wgt[eB]), elig_cost = sum(ms$wgt[eB] * cost_m[eB]))
}

# ---- 4c. Variant premiums, utilities and pool pieces at one evaluation ------------------------------------------------
mbi_fam_variant <- function(MF, fp, A_struct, shift_kk, prm_core, prm, sched, fac, P_mbi) {
  kk <- MF$kk; hu <- MF$sub$hiu; H <- length(kk)
  fv <- tier_factor(fac); b21 <- hu$base21; rat <- tier_ratio(hu$GESTFIPS, prm_core, hu)
  elig_h <- hu$ptc_base_elig & hu$fpl_proj <= sched$max_fpl
  ptcf <- function(el, rate) ptc_amount(el & rate > 0, hu$fpl_proj, hu$magi_proj, b21 * fv[["S"]] * rate, 1, sched)
  csrf <- function(el, ptc) data.table::fcase(el & ptc > 0 & hu$fpl_proj <= 150, "S94", el & ptc > 0 & hu$fpl_proj <= 200, "S87",
                                              el & ptc > 0 & hu$fpl_proj <= 250, "S73", default = "S")
  ev <- function(m) -(m$e + prm_core$rho / 2 * m$v)
  pick <- function(prefix, csr, what = c("mom", "ca")) {
    what <- match.arg(what); e <- numeric(H); v <- numeric(H)
    for (t in unique(csr)) { i <- csr == t; x <- MF[[what]][[paste0(prefix, t)]]
      if (what == "mom") { e[i] <- x$e[i]; v[i] <- x$v[i] } else e[i] <- x[i] }
    if (what == "mom") list(e = e, v = v) else e
  }
  J <- length(MBI_VAR_COLS)
  C <- V <- Cl <- Cl_std <- G1 <- cred <- cred_mbi <- matrix(0, H, J, dimnames = list(NULL, MBI_VAR_COLS))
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
      mo <- pick(pre, csr); V[, a] <- -(mo$e + prm_core$rho / 2 * mo$v)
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
        V[, a] <- ev(MF$mom[[a]]); Cl[, a] <- MF$ca[[a]]; Cl_std[, a] <- MF$ca[[a]]
        G1[, a] <- tier_mult(b21 * (hu$rate_off - rF), rat)[, t]
      } else {
        C[, a] <- fp$C[kk, a] + pmax(mbi_prem - used, 0)
        V[, a] <- ev(MF$mom[[a]])
      }
      cred[, a] <- used; cred_mbi[, a] <- used
    }
  }
  # utility with shifters: the column's calibrated shift for the HIU plus the change from moving members to the buy-in
  Vv <- V - C + shift_kk + MF$dshift
  # availability: structural (no budget test) x has a variant x budget test on the variant premium
  Av <- A_struct[, MBI_VAR_COLS, drop = FALSE] & MF$has & !(C >= prm_core$budget_frac * hu$income & C > 0)
  list(C = C, V = Vv, A = Av, Cl = Cl, Cl_std = Cl_std, G1 = G1, cred = cred, cred_mbi = cred_mbi)
}

# ---- 4d. One evaluation of singles and families at ACA factors fac and buy-in premium P_mbi -----------------------------
# B: the run object from mbi_setup(). active = FALSE: no buy-in anywhere (the reference); the result is then the core model's own
# evaluation (eval_both) at fac, plus the COBRA / retiree repricing when that switch is on.
mbi_eval <- function(B, fac, P_mbi, active = TRUE) {
  bc <- B$base_cal; S <- bc$S; F <- bc$F; pc <- bc$prm; prm <- B$prm; sched <- B$sched
  d <- S$d; beta <- pc$beta
  # singles
  sp <- mbi_reprice_singles(cm_premiums(d, pc, sched, factor = fac), d, pc, prm)
  Vs <- cm_base_utility(d, pc, sp, S$mom) + (Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau))
  As <- cm_availability(d, pc, sp)
  ptc_mbi_s <- if (!isTRUE(prm$mbi_ptc_elig)) numeric(nrow(d)) else if (identical(prm$mbi_ptc_peg, "mbi_premium")) {
    ptc_amount(sp$elig_ptc, d$fpl_proj, d$magi_proj, rep(P_mbi, nrow(d)), d$bench_share, sched)
  } else pmin(sp$ptc, P_mbi)
  C_mbi <- P_mbi - ptc_mbi_s
  V_mbi <- -(B$MS$e + pc$rho / 2 * B$MS$v) - C_mbi + Sh[, "mS"] + prm$mbi_delta
  A_mbi <- active & B$MS$elig & !(C_mbi >= pc$budget_frac * d$income & C_mbi > 0)
  nst <- c(cm_nest_of(d)[cm_alts_of(d)], MBI = "MKT")
  sP <- nl_probs(cbind(Vs, MBI = V_mbi), cbind(As, MBI = A_mbi), nst, cm_mu_of(d, pc), beta)
  # families
  fam <- F$fam; H <- nrow(fam$hiu)
  fp <- mbi_reprice_fam(fm_premiums(fam, pc, sched, factor = fac), fam, pc, prm)
  fA <- fm_availability(fam, pc, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(pc$off_dominance)) fA[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, pc)                                # D87 Change 2, after forcing
  fV <- fm_base_utility(fam, pc, fp, F$mom) + F$cal$shift
  Pi <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts)); fv_out <- NULL
  MF <- B$MF
  if (active && !is.null(MF)) {
    kk <- MF$kk
    A_struct <- fm_availability(MF$sub, pc, list(C = 0 * fp$C[kk, , drop = FALSE], ptc = fp$ptc[kk]))
    fv_out <- mbi_fam_variant(MF, fp, A_struct, F$cal$shift[kk, MBI_VAR_COLS, drop = FALSE], pc, prm, sched, fac, P_mbi)
    lam <- prm$mbi_lambda
    for (a in MBI_VAR_COLS) {
      avM <- fA[kk, a]; avB <- fv_out$A[, a]
      WM <- beta * fV[kk, a]; WB <- beta * fv_out$V[, a]
      both <- which(avM & avB); onlyB <- which(avB & !avM)
      if (length(both)) {
        m <- pmax(WM[both], WB[both])
        fV[kk[both], a] <- (m + lam * log(exp((WM[both] - m) / lam) + exp((WB[both] - m) / lam))) / beta
        Pi[kk[both], a] <- 1 / (1 + exp((WM[both] - WB[both]) / lam))
      }
      if (length(onlyB)) { fV[kk[onlyB], a] <- fv_out$V[onlyB, a]; Pi[kk[onlyB], a] <- 1 }
      fA[kk, a] <- avM | avB
    }
    fA <- fm_pub_dominance(fA, F, pc)   # D87: the MBI composite rebuilds UN and S1/S2/S12 from A_struct (no gate), so re-apply it
  }
  fP <- F$probs(fV, fA)
  fPM <- fP * (1 - Pi)
  # ACA single risk pool (MKT + OFF): claims, standard claims, factor-1 premiums, silver premiums (eval_both / silver_components arithmetic)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG"); sw <- d$wgt; fw <- fam$hiu$W / fam$hiu$n_mod; n <- nrow(d)
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(fam, F$ca, fp)
  s_std <- cm_claims(S$sg, S$mom, list(csr = rep("S", n)))
  f_std <- fm_claims(fam, F$ca, list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H))))
  claims <- sum(sw * sP[, ng] * sCl) + sum(fw * fPM * fCl)
  prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fPM * fp$gross1)
  std <- sum(sw * sP[, ng] * s_std) + sum(fw * fPM * f_std)
  sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
  silver <- sum(sw * sP[, sil_s] * sp$gross1[, sil_s]) + sum(fw * fPM[, sil_f] * fp$gross1[, sil_f])
  fPB <- NULL
  if (!is.null(fv_out)) {
    kk <- MF$kk; fPB <- fP[kk, MBI_VAR_COLS, drop = FALSE] * Pi[kk, MBI_VAR_COLS, drop = FALSE]; fwk <- fw[kk]
    claims <- claims + sum(fwk * fPB[, MBI_NG] * fv_out$Cl[, MBI_NG])
    prem1 <- prem1 + sum(fwk * fPB[, MBI_NG] * fv_out$G1[, MBI_NG])
    std <- std + sum(fwk * fPB[, MBI_NG] * fv_out$Cl_std[, MBI_NG])
    silver <- silver + sum(fwk * fPB[, c("mS", "oS", "SM1S", "SM2S")] * fv_out$G1[, c("mS", "oS", "SM1S", "SM2S")])
  }
  # buy-in pool: persons (fw-weighted counts, as the family dollars), loaded cost, claims, wrap
  pool <- c(persons = sum(sw * sP[, "MBI"]), cost = sum(sw * sP[, "MBI"] * B$MS$cost), claims = sum(sw * sP[, "MBI"] * B$MS$claims),
            wrap = sum(sw * sP[, "MBI"] * B$MS$wrap))
  if (!is.null(fPB)) pool <- pool + c(sum(fwk * fPB * MF$nB), sum(fwk * fPB * MF$cost), sum(fwk * fPB * MF$claims), sum(fwk * fPB * MF$wrap))
  list(sP = sP, fP = fP, fPM = fPM, fPB = fPB, Pi = Pi, sp = sp, fp = fp, fv = fv_out, ptc_mbi_s = ptc_mbi_s,
       R = claims / prem1, Rstd = std / prem1, L = (claims - std) / silver, claims = claims, prem1 = prem1,
       pool = pool, ac = if (pool[["persons"]] > 0) pool[["cost"]] / pool[["persons"]] else NA_real_, P_mbi = P_mbi, fac = fac, active = active)
}

# ---- 5. Solvers ---------------------------------------------------------------------------------------------------------------
# Inner: ACA silver-loading root at a fixed buy-in premium (solve_premiums_silver logic, anchored at base_cal$b0). start: warm start for phi_std.
mbi_solve_aca <- function(B, P_mbi, active = TRUE, start = NULL, L_start = NULL, tol = 1e-7, verbose = FALSE) {
  b0 <- B$base_cal$b0
  if (is.null(b0)) stop("mbi_solve_aca: base_cal$b0 is NULL (silver_load must be on, as in s14).", call. = FALSE)
  L <- if (is.null(L_start)) b0$L else L_start
  fac <- function(phis, L) c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis)
  g <- function(phis) {
    for (it in 1:40) { e <- mbi_eval(B, fac(phis, L), P_mbi, active); gap <- abs(e$L - L); L <<- e$L; if (gap < 1e-9) break }
    if (gap >= 1e-9) warning(sprintf("mbi_solve_aca: CSR load loop gap %.2e at phi_std %.5f", gap, phis), call. = FALSE)
    if (verbose) cat(sprintf("    aca: phi_std %.6f L %.5f -> Rstd/Rstd0 %.6f\n", phis, L, e$Rstd / b0$Rstd))
    e$Rstd / b0$Rstd - phis
  }
  c0 <- if (is.null(start)) 1 else start
  lo <- c0 - 0.03; hi <- c0 + 0.03
  glo <- g(lo); ghi <- g(hi)
  while (glo < 0 && lo > 0.2) { lo <- lo - 0.1; glo <- g(lo) }
  while (ghi > 0 && hi < 2.5) { hi <- hi + 0.1; ghi <- g(hi) }
  if (sign(glo) == sign(ghi)) stop("mbi_solve_aca: no root bracketed.", call. = FALSE)
  r <- stats::uniroot(g, c(lo, hi), f.lower = glo, f.upper = ghi, tol = tol)
  g(r$root)
  f <- fac(r$root, L)
  e <- mbi_eval(B, f, P_mbi, active)
  e$phi_std <- r$root; e$csr_load <- L; e$factors <- f; e$aca_iter <- r$iter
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
# base_cal: calibrate_baseline() under s14 (2019 form, silver_load). prm: cm_params() carrying the mbi_* switches (the core fields must equal
# base_cal$prm's, which is checked). sched: schedule of the scenario and the reference (current law).
mbi_setup <- function(base_cal, prm, sched, root = ".") {
  pc <- base_cal$prm
  if (!identical(pc$utility_form, "2019")) stop("Medicare Buy-In module: 2019 utility form only.", call. = FALSE)
  if (!is.null(base_cal$F$k) || cm_par_on(base_cal$S$d)) stop("Medicare Buy-In module: mBk and Route S must be off.", call. = FALSE)
  core <- setdiff(names(pc), grep("^mbi_", names(pc), value = TRUE))
  if (!identical(pc[core], prm[core])) stop("mbi_setup: prm must match base_cal$prm outside the mbi_* fields.", call. = FALSE)
  shares <- mbi_shares(root)
  rates <- if (isTRUE(prm$mbi_source_prices)) provider_price_ratios(root) else NULL
  MS <- mbi_singles_setup(base_cal$S, prm, shares, rates)
  MF <- mbi_fam_setup(base_cal$F, pc, prm, shares, base_cal$plans, rates)
  # population-average loaded cost of everyone eligible (person weights): the pooled_65p premium and the outer starting value
  ws <- base_cal$S$d$wgt[MS$elig]
  P_pop <- (sum(ws * MS$cost[MS$elig]) + (if (is.null(MF)) 0 else MF$elig_cost)) / (sum(ws) + (if (is.null(MF)) 0 else MF$elig_w))
  av <- mbi_av(base_cal$S$sg$P[MS$elig, , drop = FALSE], base_cal$S$sg$S[MS$elig, , drop = FALSE], ws, shares, prm,
               mbi_member_price_ratios(base_cal$S$d[MS$elig, ], rates))
  list(base_cal = base_cal, prm = prm, sched = sched, shares = shares, MS = MS, MF = MF, P_pop = P_pop, av_singles = av,
       eligible_m = (sum(ws) + (if (is.null(MF)) 0 else MF$elig_w)) / 1e6)
}

# Reference (no buy-in, repricing as set) and scenario equilibria.
mbi_reference <- function(B, verbose = FALSE) mbi_solve_aca(B, 0, active = FALSE, verbose = verbose)

mbi_solve <- function(B, ref = NULL, verbose = FALSE) {
  prm <- B$prm
  if (!isTRUE(prm$mbi_on)) { r <- if (is.null(ref)) mbi_reference(B) else ref; r$pool_mode <- "off"; return(r) }
  st0 <- if (is.null(ref)) 1 else ref$phi_std
  if (identical(prm$mbi_pool, "pooled_65p")) {
    e <- mbi_solve_aca(B, B$P_pop, TRUE, start = st0, verbose = verbose)
    e$outer <- list(P = B$P_pop, converged = TRUE, unraveled = FALSE, discontinuous = FALSE, path = data.frame(iter = 0, P = B$P_pop, AC = e$ac, h = NA_real_))
    e$pool_mode <- "pooled_65p"; return(e)
  }
  warm <- st0; Lw <- NULL
  h_fun <- function(P) {
    e <- mbi_solve_aca(B, P, TRUE, start = warm, L_start = Lw, verbose = FALSE)
    warm <<- e$phi_std; Lw <<- e$csr_load
    e
  }
  o <- mbi_outer_solve(h_fun, B$P_pop, verbose = verbose)
  e <- o$state; e$outer <- o[c("P", "converged", "unraveled", "discontinuous", "path")]; e$pool_mode <- "standalone_55_64"
  if (!o$converged) warning("mbi_solve: buy-in premium did not converge (unraveled = ", o$unraveled, ").", call. = FALSE)
  e
}

# ---- 7. Coverage and ledger -------------------------------------------------------------------------------------------------------
# Member-level probability of each type (UN, MCD, ESI, MKT, OFF, MBI) for families; singles by row. Returns persons (millions) by type for
# all modeled persons and by age band (under mbi_min_age, mbi_min_age-64).
mbi_coverage <- function(B, e) {
  bc <- B$base_cal; S <- bc$S; F <- bc$F; d <- S$d; mem <- F$fam$mem; prm <- B$prm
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
  agg <- function(w, M, g) { out <- rowsum(w * M, g); out / 1e6 }
  rs <- agg(d$wgt, sm, band(d$A_AGE)); rf <- agg(mem$wgt, pm, band(mem$A_AGE))
  tot <- rbind(rs, rf); tot <- rowsum(tot, rownames(tot))
  list(by_band = tot, total = colSums(tot), singles = colSums(rs), families = colSums(rf))
}

# PTC (dollars): per unit credit x probability, with revenue part capped at liability. Returns totals in $B and the split by units with /
# without an eligible member, and the part attributed to buy-in premiums.
mbi_ptc <- function(B, e, liab) {
  bc <- B$base_cal; S <- bc$S; F <- bc$F; d <- S$d; sp <- e$sp; fp <- e$fp; hu <- F$fam$hiu; sched <- B$sched
  fv <- tier_factor(e$fac); fw <- hu$W / hu$n_mod; mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")
  # singles
  cs <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
  s_cr <- rowSums(e$sP[, mk] * cs) + (if ("MBI" %in% colnames(e$sP)) e$sP[, "MBI"] * e$ptc_mbi_s else 0)
  s_mbi <- if ("MBI" %in% colnames(e$sP)) e$sP[, "MBI"] * e$ptc_mbi_s else 0 * s_cr
  s_rev <- rowSums(e$sP[, mk] * ledger_rev_part(cs, liab$s)) + (if ("MBI" %in% colnames(e$sP)) e$sP[, "MBI"] * ledger_rev_part(e$ptc_mbi_s, liab$s) else 0)
  # families, original-variant mass (ledger_ptcf_f arithmetic, per HIU)
  g_el <- sweep(fp$gross1_elig[, mk], 2, unlist(fv[tn]), "*")
  f_cr <- numeric(nrow(hu)); f_rev <- numeric(nrow(hu))
  for (j in 1:3) { cr <- pmin(fp$ptc, g_el[, j]); f_cr <- f_cr + e$fPM[, mk[j]] * cr; f_rev <- f_rev + e$fPM[, mk[j]] * ledger_rev_part(cr, liab$h) }
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (j in 1:3) { a <- paste0("SM", k, tn[j]); cr <- pmin(ptc_k, fp$gross1_elig[, a] * fv[[tn[j]]])
      f_cr <- f_cr + e$fPM[, a] * cr; f_rev <- f_rev + e$fPM[, a] * ledger_rev_part(cr, liab$h) }
  }
  f_mbi <- numeric(nrow(hu))
  if (!is.null(e$fPB)) {
    kk <- B$MF$kk
    f_cr[kk] <- f_cr[kk] + rowSums(e$fPB * e$fv$cred)
    f_rev[kk] <- f_rev[kk] + rowSums(e$fPB * ledger_rev_part(e$fv$cred, liab$h[kk]))
    f_mbi[kk] <- rowSums(e$fPB * e$fv$cred_mbi)
  }
  s_el <- B$MS$elig; f_el <- seq_len(nrow(hu)) %in% (if (is.null(B$MF)) integer(0) else B$MF$kk)
  tot <- (sum(d$wgt * s_cr) + sum(fw * f_cr)) / 1e9; rev <- (sum(d$wgt * s_rev) + sum(fw * f_rev)) / 1e9
  list(total_B = tot, revenue_B = rev, outlay_B = tot - rev,
       on_mbi_B = (sum(d$wgt * s_mbi) + sum(fw * f_mbi)) / 1e9,
       units_with_eligible_B = (sum(d$wgt[s_el] * s_cr[s_el]) + sum(fw[f_el] * f_cr[f_el])) / 1e9,
       units_without_eligible_B = (sum(d$wgt[!s_el] * s_cr[!s_el]) + sum(fw[!f_el] * f_cr[!f_el])) / 1e9)
}

mbi_ledger <- function(B, e, ref) {
  bc <- B$base_cal; S <- bc$S; F <- bc$F; pc <- bc$prm; prm <- B$prm
  liab <- ledger_liability(S, F); mt <- ledger_mtr(S, F)
  std <- function(x) list(sP = x$sP[, cm_alts, drop = FALSE], fP = x$fP, fk = NULL)
  p1 <- mbi_ptc(B, e, liab); p0 <- mbi_ptc(B, ref, liab)
  per <- ledger_medicaid_per_enrollee()
  m1 <- ledger_medicaid(S, F, std(e), per); m0 <- ledger_medicaid(S, F, std(ref), per)
  tax <- function(x) ledger_esi_tax_state(S, F, std(x), pc, pc$esi_prem_growth_2026, mt, budget_split = TRUE)
  x1 <- tax(e); x0 <- tax(ref)
  esi <- ledger_esi_change(x0, x1, x1, pc$esi_decline_passthrough)
  pool <- e$pool; receipts <- e$P_mbi * pool[["persons"]] / 1e9; outlays <- pool[["cost"]] / 1e9
  mbi_net <- outlays - receipts
  esi_gain <- esi$gain[["total"]]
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
               d_persons_m = x1$esi_persons_m - x0$esi_persons_m),
    mbi = list(premium = e$P_mbi, persons_fw_m = pool[["persons"]] / 1e6, receipts_B = receipts, outlays_B = outlays, claims_B = pool[["claims"]] / 1e9, wrap_B = pool[["wrap"]] / 1e9,
               net_federal_B = mbi_net, ac = e$ac),
    net_federal_B = (p1$total_B - p0$total_B) + (m1$total_B - m0$total_B) - esi_gain + mbi_net,
    on_budget_net_B = (p1$total_B - p0$total_B) + (m1$total_B - m0$total_B) - esi$gain[["on_budget"]] + mbi_net,
    retiree_memo = list(d_esi_persons_m = d_ret, employer_saving_B_memo = -d_ret * 1e6 * mbi_full_prem(1, pc) * (1 - prm$mbi_retiree_share) / 1e9,
                        note = "memo only: retiree ESI persons leaving ESI x full single premium x (1 - retiree share); not in net federal"),
    coverage = list(scen = cv1, ref = cv0, change_total = cv1$total - cv0$total, change_by_band = cv1$by_band - cv0$by_band))
}

