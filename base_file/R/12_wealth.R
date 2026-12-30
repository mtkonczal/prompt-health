# =============================================================================
# 12_wealth.R
# Impute household net worth and liquid assets onto the CPS base file from the
# 2022 Survey of Consumer Finances (session 10, 2026-11-26). Functions only;
# run by base_file/run_wealth_impute.R. Nothing in the base file changes: the
# result is a separate HIU-level file the choice model reads only when the
# wealth-based uninsured cost is switched on (HISIM_UN_WEALTH=1).
#
# WHY
# CBO's 2021 uninsured cost (2021 deck, slides 23, 25-26) caps out-of-pocket
# payments "at a dollar value that increases with income and wealth" and
# costs unpaid medical debt at theta(w), which "increases discretely with the
# HIU's wealth". CBO says wealth is imputed onto the CPS; the method and
# source are not published.
#
# SOURCE
# SCF 2022 summary extract (data/raw/scf_2022_<date>/rscfp2022.dta): 4,595
# households x 5 implicates. Wealth concepts kept from the donor:
#   networth  net worth (assets minus debts), can be negative;
#   liq       liquid assets: transaction accounts (checking, savings, money
#             market, call accounts, prepaid cards);
#   fin_nr    financial assets outside retirement accounts:
#             fin - retqliq (liq, CDs, funds, stocks, bonds, savings bonds,
#             cash-value life insurance, annuities, trusts, other).
# Dollars: the extract states everything in 2022 dollars (income is 2021
# income converted). Moved to 2025 dollars, the CPS ASEC 2026 income year, by
# CPI-U annual averages (BLS CUUR0000SA0, 292.655 -> 321.943, x 1.1001).
# ASSUMPTION: real wealth held at its 2022 level. Household net worth rose
# faster than prices over 2022-2025 (equities), so the upper tail is
# somewhat understated; the low and middle of the distribution, which matter
# for the uninsured, move much less.
#
# UNIT
# The SCF unit is the primary economic unit (PEU): the economically dominant
# single person or couple in a household and everyone financially dependent
# on them. The model's health insurance unit (HIU: head, spouse, dependent
# children) is close to it. HIUs that do not contain the household reference
# person (adult children at home, other relatives, roommates) have no SCF
# counterpart; they are imputed from SCF PEUs with the same characteristics
# and coded as not owning their home. Flagged: their wealth is an
# extrapolation.
#
# METHOD: predictive mean matching (PMM) hot deck, two outcomes
# 0. Align measurement. The two surveys report income components very
#    differently: 69% of CPS households report interest or dividends vs 23%
#    in the SCF; median income $72k vs $85k (2025 $). Dollar predictors fitted
#    on the SCF would then overstate CPS wealth (first run: CPS median net
#    worth $378k vs SCF $232k). So CPS income and interest-plus-dividends are
#    rank-aligned to the SCF: each CPS value is replaced by the SCF quantile
#    at its weighted percentile among CPS HIUs that contain the household
#    reference person (mid-rank for ties, so CPS zeros stay zero). The same
#    monotone map is applied to all HIUs. Business and Social Security /
#    retirement income are not used: their reporting differs too much
#    (any business income: CPS 8%, SCF 23%) to align with a monotone map.
# 1. On SCF (all implicates, weight WGT; the extract's WGT already sums to
#    the household count over all five implicates), weighted OLS of
#    asinh(networth / 1000) and asinh(liq / 1000) on:
#      age of the (older) head: natural spline, 4 df, interacted with couple;
#      couple; number of dependent children (0, 1, 2, 3+); education of the
#      older head (4 classes); race and Hispanic origin (4 classes);
#      homeowner; asinh(money income excluding capital gains / 1000), and
#      its interaction with homeownership; asinh(interest and dividend
#      income / 1000) and an indicator for any; wage share of income.
# 2. Predict both outcomes for every SCF record and every CPS HIU.
# 3. Within homeowner strata, standardize the two predictions and for each
#    CPS HIU take the k = 20 SCF records nearest in that plane (Euclidean).
#    Draw one with probability proportional to its SCF weight. The HIU takes
#    the donor's networth, liq and fin_nr together, so the joint distribution
#    of the three is the SCF's.
# Deterministic (seed 20261126). The k draws keep the conditional spread of
# wealth, which regression predictions would collapse.
#
# Measurement differences (flagged): CPS income is the HIU's money income;
# SCF income is the PEU's, including some items the CPS misses. Capital
# gains are dropped from SCF income because the CPS money-income concept
# excludes them. Rank alignment assumes the two surveys order households the
# same way on each predictor; it fixes the marginal, not misreporting.
# =============================================================================

wealth_cpi_factor <- function(root) {
  f <- latest_raw(root, "data/raw/bls_cpiu_*/cuur0000sa0_2021_2026.csv")
  x <- data.table::fread(f)[period == "M13"]
  as.numeric(x[year == 2025, value]) / as.numeric(x[year == 2022, value])
}

# Covariate design shared by both surveys. d must carry: age, couple (0/1),
# kids, educ (1-4), race (1-4), owner (0/1), inc, intdiv, wageinc (dollars,
# 2025; CPS inc and intdiv rank-aligned to the SCF first).
wealth_design <- function(d, knots = NULL) {
  a <- pmin(pmax(d$age, 18), 85)
  ns <- if (is.null(knots)) splines::ns(a, df = 4) else
    splines::ns(a, knots = knots$knots, Boundary.knots = knots$boundary)
  X <- cbind(1, ns, ns * d$couple, d$couple,
             kid1 = d$kids == 1, kid2 = d$kids == 2, kid3 = d$kids >= 3,
             ed2 = d$educ == 2, ed3 = d$educ == 3, ed4 = d$educ == 4,
             r2 = d$race == 2, r3 = d$race == 3, r4 = d$race == 4,
             owner = d$owner,
             linc = asinh(d$inc / 1000), linc_own = asinh(d$inc / 1000) * d$owner,
             lint = asinh(pmax(d$intdiv, 0) / 1000), anyint = d$intdiv > 0,
             wshare = pmin(pmax(d$wageinc / pmax(d$inc, 1), 0), 1))
  storage.mode(X) <- "double"
  list(X = X, knots = list(knots = attr(ns, "knots"), boundary = attr(ns, "Boundary.knots")))
}

wealth_scf_donors <- function(root) {
  f <- latest_raw(root, "data/raw/scf_2022_*/rscfp2022.dta")
  x <- data.table::as.data.table(haven::zap_labels(haven::read_dta(f, col_select = c(
    "yy1", "y1", "wgt", "age", "married", "kids", "edcl", "racecl4", "housecl", "income", "kginc",
    "wageinc", "bussefarminc", "intdivinc", "ssretinc", "networth", "liq", "fin", "retqliq", "homeeq"))))
  k <- wealth_cpi_factor(root)
  x[, `:=`(w = wgt, couple = as.integer(married == 1), educ = edcl, race = racecl4,
           owner = as.integer(housecl == 1),
           inc = (income - kginc) * k, intdiv = intdivinc * k, bus = as.integer(bussefarminc != 0),
           ssret = ssretinc * k, wageinc = wageinc * k,
           networth = networth * k, liq = liq * k, fin_nr = (fin - retqliq) * k, homeeq = homeeq * k)]
  data.table::setorder(x, yy1, y1)
  x[]
}

# HIU-level covariates from the person-level base file. H_TENURE comes from the
# CPS ASEC household file (not carried on the base file).
wealth_cps_hius <- function(p, root, household_file = NULL) {
  if (is.null(household_file)) {
    household_file <- latest_raw(root, "data/raw/census_asec/asec2026_*/csv/hhpub26.csv")
  }
  hh <- data.table::fread(household_file, select = c("H_SEQ", "H_TENURE"))
  q <- p[, .(hiu_id, pid, PH_SEQ, hiu_member_type, PERRP, A_AGE, A_HGA, PRDTRACE, PEHSPNON, wgt,
             PTOTVAL, WSAL_VAL, SEMP_VAL, FRSE_VAL, INT_VAL, DIV_VAL, SS_VAL, RINT_VAL1, RINT_VAL2, SUR_VAL1, SUR_VAL2)]
  q[hh, on = c(PH_SEQ = "H_SEQ"), H_TENURE := i.H_TENURE]
  num0 <- function(z) data.table::fcoalesce(as.numeric(z), 0)
  # Only the household reference person's unit owns the home. is_ref_person also marks heads of subfamilies, who live in someone else's.
  heads <- q[hiu_member_type %in% c(1L, 2L)][order(hiu_id, -A_AGE, pid)]
  h1 <- heads[!duplicated(hiu_id)]
  agg <- q[, .(n = .N, n_heads = sum(hiu_member_type %in% c(1L, 2L)), kids = sum(hiu_member_type == 3L),
               has_ref = any(PERRP %in% c(40L, 41L)), tenure = H_TENURE[1],
               inc = sum(num0(PTOTVAL)), wageinc = sum(num0(WSAL_VAL)),
               bus = as.integer(any(num0(SEMP_VAL) != 0 | num0(FRSE_VAL) != 0)),
               intdiv = sum(num0(INT_VAL) + num0(DIV_VAL)),
               ssret = sum(num0(SS_VAL) + num0(RINT_VAL1) + num0(RINT_VAL2) + num0(SUR_VAL1) + num0(SUR_VAL2))),
           by = hiu_id]
  agg[h1, on = "hiu_id", `:=`(age = i.A_AGE, hga = i.A_HGA, prdtrace = i.PRDTRACE, hisp = i.PEHSPNON, w = i.wgt)]
  agg[, `:=`(couple = as.integer(n_heads >= 2),
             educ = data.table::fcase(hga <= 38, 1L, hga == 39, 2L, hga <= 42, 3L, default = 4L),
             race = data.table::fcase(hisp == 1, 3L, prdtrace == 1, 1L, prdtrace == 2, 2L, default = 4L),
             owner = as.integer(has_ref & tenure == 1))]
  data.table::setorder(agg, hiu_id)   # draws are made in this order, so the caller's row order doesn't matter
  agg[]
}

# Rank alignment: map x (CPS dollars) to the SCF quantile at x's weighted
# mid-rank percentile in the reference CPS distribution (xr, wr).
wealth_rank_align <- function(x, xr, wr, xs, ws) {
  F <- function(v) {            # weighted mid-rank CDF of the reference CPS distribution
    o <- order(xr); xo <- xr[o]; cw <- cumsum(wr[o]) / sum(wr)
    lo <- c(0, cw)[findInterval(v, xo, left.open = TRUE) + 1]     # P(X < v)
    hi <- c(0, cw)[findInterval(v, xo) + 1]                       # P(X <= v)
    (lo + hi) / 2
  }
  os <- order(xs); xso <- xs[os]; cs <- cumsum(ws[os]) / sum(ws)
  p <- F(x)
  xso[pmin(findInterval(p, cs, left.open = TRUE) + 1, length(xso))]
}

wealth_fit <- function(don) {
  ds <- wealth_design(don)
  fit1 <- function(y) stats::lm.wfit(ds$X, y, w = don$w)
  list(knots = ds$knots,
       nw = fit1(asinh(don$networth / 1000)), liq = fit1(asinh(don$liq / 1000)),
       X = ds$X)
}

wealth_predict <- function(fit, d) {
  X <- wealth_design(d, fit$knots)$X
  b1 <- fit$nw$coefficients; b2 <- fit$liq$coefficients
  b1[is.na(b1)] <- 0; b2[is.na(b2)] <- 0
  cbind(nw = drop(X %*% b1), liq = drop(X %*% b2))
}

# PMM hot deck: for each recipient, k nearest donors (same owner stratum) in the
# standardized plane of the two predictions; one drawn with prob ~ donor weight.
wealth_pmm <- function(don, rec, pd, pr, k = 20L, seed = 20261126L, chunk = 2000L) {
  # Fix the generator and put the caller's back afterwards.
  had <- exists(".Random.seed", envir = globalenv(), inherits = FALSE); old <- if (had) get(".Random.seed", envir = globalenv()); kind <- RNGkind()
  on.exit({ do.call(RNGkind, as.list(kind)); if (had) assign(".Random.seed", old, envir = globalenv()) else suppressWarnings(rm(".Random.seed", envir = globalenv())) })
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  # Weighted, because the SCF samples wealthy households far more often.
  sc <- apply(pd, 2, function(v) sqrt(stats::weighted.mean((v - stats::weighted.mean(v, don$w))^2, don$w)))
  pd <- sweep(pd, 2, sc, "/"); pr <- sweep(pr, 2, sc, "/")
  pick <- integer(nrow(rec))
  for (o in c(0L, 1L)) {
    di <- which(don$owner == o); ri <- which(rec$owner == o)
    D1 <- pd[di, 1]; D2 <- pd[di, 2]; wd <- don$w[di]
    for (s in split(ri, ceiling(seq_along(ri) / chunk))) {
      dist <- outer(pr[s, 1], D1, "-")^2 + outer(pr[s, 2], D2, "-")^2
      for (j in seq_along(s)) {
        nn <- order(dist[j, ])[seq_len(k)]
        pick[s[j]] <- di[nn[sample.int(k, 1L, prob = wd[nn])]]
      }
    }
  }
  pick
}

# Weighted quantile.
wealth_wq <- function(x, w, q) { o <- order(x); x <- x[o]; w <- cumsum(w[o]) / sum(w); sapply(q, function(qq) x[which(w >= qq)[1]]) }

wealth_summary <- function(d, by) {
  d[, .(pop_m = sum(w) / 1e6,
        nw_p25 = wealth_wq(networth, w, 0.25), nw_p50 = wealth_wq(networth, w, 0.50), nw_p75 = wealth_wq(networth, w, 0.75),
        nw_p90 = wealth_wq(networth, w, 0.90), nw_mean = sum(w * networth) / sum(w),
        nw_le0 = sum(w * (networth <= 0)) / sum(w), nw_lt10k = sum(w * (networth < 1e4)) / sum(w),
        nw_ge100k = sum(w * (networth >= 1e5)) / sum(w),
        liq_p25 = wealth_wq(liq, w, 0.25), liq_p50 = wealth_wq(liq, w, 0.50), liq_p75 = wealth_wq(liq, w, 0.75),
        liq_lt2k = sum(w * (liq < 2000)) / sum(w)), by = by]
}
