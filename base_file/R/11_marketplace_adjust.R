# =============================================================================
# 11_marketplace_adjust.R
# Calibrate base-year marketplace coverage to CMS enrollment data by income,
# age and state group (session 6, 2026-11-25). Functions only; run by
# base_file/run_marketplace_adjust.R (v3 -> v4).
#
# THE PROBLEM
# After the Medicaid adjustment and reweighting (v3), under-65 nongroup
# coverage matches CBO (20.5M vs 20.7M), but the CPS splits it 12.5M
# marketplace / 8.0M outside the marketplace, against CBO's February 2026
# baseline of 16.9M marketplace, 3.1M outside and 1.0M Basic Health Program
# (all ages). And the CPS marketplace is far richer than CMS's: 15% at
# 100-150% FPL (on the model's projected income) vs 46% of 2026 plan
# selections, and 30% above 400% vs about 9%. CMS's 2026 enrollees are also
# concentrated in the ten non-expansion states (52%; Florida and Texas alone
# 8.7M of 23.1M), where people at 100-138% FPL buy marketplace coverage
# instead of Medicaid.
#
# LEVEL TARGET: CBO's baseline, not CMS's count
# CMS effectuated enrollment was 22.1M in February 2025 (0.91 of 24.3M plan
# selections); applied to 23.1M 2026 selections that is about 21M. CBO's
# February 2026 baseline has 16.9M marketplace in 2026 (average monthly,
# projected before 2026 open enrollment closed). We target CBO's number
# because (a) the base file reproduces CBO's baseline in every other
# category, and (b) CMS's ~21M cannot fit inside CBO's 20.7M under-65
# nongroup total next to CBO's 3.1M outside-marketplace and 1.0M BHP
# enrollment; matching it would mean breaking the nongroup or uninsured
# totals by about 4M. Target = 16.891M x (1 - CMS 2026 share aged 65+).
# Switch: level = "cbo" (default) or "cms" (CMS-implied effectuated level,
# capped by the pool; a sensitivity, it leaves almost no off-marketplace).
#
# STEP A: relabel off-marketplace reporters (level, state group, age)
# Survey respondents often do not know whether a plan they bought is a
# marketplace plan; a lawfully present person with income where a credit is
# available who reports off-marketplace coverage is very likely a
# marketplace enrollee (buying off-exchange forfeits the credit). We relabel
# lawful under-65 off-marketplace reporters as marketplace enrollees, with
# rate r = logistic(x_band + y_age + z_stategroup) chosen to hit (heavily
# weighted) the level target and, with unit weight, CMS's counts by state
# group, age band and income band (income proxy: annual FPL, with <100%
# counted as 100-150% since enrollees must project at least 100% to get a
# credit). One uniform draw per HIU (fixed seed) so families move together.
# Total nongroup, uninsured, Medicaid and employer coverage are unchanged.
# Also: CPS marketplace reporters imputed as not lawfully present (0.85M)
# are recoded to off-marketplace; the choice model already treats them that
# way (they cannot buy in the marketplace), so modeled behavior is unchanged.
#
# STEP B: projected income for marketplace enrollees (income mix)
# CMS reports income as attested at application for 2026 (or prior-year
# verified income, indexed, for auto re-enrollees); the CPS measures 2025
# annual income. Even after Step A the CPS marketplace is far richer than
# CMS's. We assign each enrollee tax unit a projected FPL by a monotone
# quantile map: rank enrollee tax units by annual FPL within state group
# (person-weighted, seeded tie-break), and map each unit's cumulative-share
# midpoint onto CMS's 2026 cumulative distribution for that state group,
# linearly between CMS band edges (100, 138, 150, 200, 250, 300, 400, 500).
# Below 100%: projected = min(annual, 99.9), no credit. Above 500%:
# projected = max(annual, 500). CMS's "other/unknown income" (people not
# requesting financial assistance) is allocated to 400-500 and >500 in
# proportion to the known counts. The choice model uses this projected FPL
# for these enrollees' credits; it replaces the earlier clamp of annual
# income to 100-400% for CPS subsidy reporters. Ordering by annual income
# is preserved, so higher-income people stay higher. ASSUMPTION, flagged:
# part of CMS's 100-150% concentration may reflect improper broker
# enrollment reported in 2024-25, not attested income of real choosers;
# this map takes CMS's distribution at face value.
#
# OUTPUT COLUMNS (cov_* raw coverage untouched)
# cov_marketplace_adj, cov_offmarket_adj   updated
# mkt_relabeled        off-marketplace reporter relabeled in Step A
# mkt_unlawful_to_off  marketplace reporter recoded as off-marketplace
# fpl_proj_mkt         projected FPL (% of 2025 guideline) for lawful
#                      under-65 marketplace enrollees; NA otherwise
# mkt_sub_adj          projected FPL in [100, 400]: credit-eligible on
#                      projected income under 2026 law (CMS-consistent)
# mkt_state_group      "nonexp" (no ACA expansion in 2026) or "exp"
# =============================================================================

# Ten states without the ACA Medicaid expansion in 2026 (Georgia's limited
# Pathways waiver is not the expansion). FIPS and postal codes.
mkt_nonexp_fips <- c(AL = 1L, FL = 12L, GA = 13L, KS = 20L, MS = 28L, SC = 45L, TN = 47L, TX = 48L, WI = 55L, WY = 56L)

cms_oep_state <- function(root, year = 2026L) {
  f <- Sys.glob(file.path(root, sprintf("data/raw/cms_oep_%d_*/unzipped/%d OEP State-Level Public Use File.csv", year, year)))[1]
  if (is.na(f)) stop(year, " OEP state-level PUF not found.", call. = FALSE)
  x <- data.table::fread(f, encoding = "UTF-8", header = TRUE)
  data.table::setnames(x, sub("^﻿", "", names(x)))
  x <- x[State_Abrvtn %in% c(datasets::state.abb, "DC")]
  stopifnot(nrow(x) == 51L, !anyDuplicated(x$State_Abrvtn))
  num <- function(v) { v <- suppressWarnings(as.numeric(gsub("[$,%]", "", v))); data.table::fifelse(is.na(v), 0, v) }  # "*" suppressed -> 0
  cols <- c("Cnsmr", "FPL_LT100", "FPL_100_138", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400",
            "FPL_400_500", "FPL_GT500", "FPL_OTHR", "Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64", "Age_GE65")
  out <- x[, c("State_Abrvtn", "Pltfrm", cols), with = FALSE]
  out[, (cols) := lapply(.SD, num), .SDcols = cols]
  out[, state_group := data.table::fifelse(State_Abrvtn %in% names(mkt_nonexp_fips), "nonexp", "exp")]
  out[]
}

# CMS 2026 targets: shares by state group, income band (with "other"
# allocated above 400%), and age band; plus the CDF knots for Step B.
cms_oep_2026_state <- function(root) cms_oep_state(root, 2026L)

cms_marketplace_targets <- function(root, oep_100_150_target = NA_real_, oep_trim_realloc = c("proportional", "150_250"),
                                    year = 2026L, improper_enr_trim = 0) {
  oep_trim_realloc <- match.arg(oep_trim_realloc)
  stopifnot(length(improper_enr_trim) == 1L, improper_enr_trim %in% c(0, 2.3e6))
  if (improper_enr_trim != 0 && !is.na(oep_100_150_target)) {
    stop("Choose one Marketplace enrollment adjustment.", call. = FALSE)
  }
  x <- cms_oep_state(root, year)
  g <- x[, lapply(.SD, sum), by = state_group, .SDcols = setdiff(names(x), c("State_Abrvtn", "Pltfrm", "state_group"))]
  # Allocate "other/unknown income" above 400% FPL, split by known 400-500 vs >500.
  g[, `:=`(hi_400_500 = FPL_400_500 + FPL_OTHR * FPL_400_500 / (FPL_400_500 + FPL_GT500),
           hi_gt500 = FPL_GT500 + FPL_OTHR * FPL_GT500 / (FPL_400_500 + FPL_GT500))]
  g[, FPL_138_150 := FPL_100_150 - FPL_100_138]
  inc <- data.table::rbindlist(lapply(seq_len(nrow(g)), function(i) {
    r <- g[i]
    data.table::data.table(state_group = r$state_group,
                           band = c("lt100", "100_138", "138_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500"),
                           lo = c(0, 100, 138, 150, 200, 250, 300, 400, 500), hi = c(100, 138, 150, 200, 250, 300, 400, 500, Inf),
                           people = c(r$FPL_LT100, r$FPL_100_138, r$FPL_138_150, r$FPL_150_200, r$FPL_200_250, r$FPL_250_300,
                                      r$FPL_300_400, r$hi_400_500, r$hi_gt500))
  }))
  oep_trim <- NULL
  # The same 2.3M is taken from plan selections here and from the under-65
  # effectuated level in mkt_level_target(). Which unit CBO's figure is in has
  # not been checked. Default is 0 (no trim).
  if (improper_enr_trim > 0) {
    # CBO 61506 estimates 2.3M people enrolled in 2025 owing to intentional
    # income overstatement. Use the 100–138% attested-income bin as a proxy.
    low <- inc$band == "100_138"
    L <- sum(inc$people[low])
    if (L <= improper_enr_trim) stop("Improper-enrollment trim exceeds its OEP cell.", call. = FALSE)
    inc[low, people := people * (1 - improper_enr_trim / L)]
  }
  if (!is.na(oep_100_150_target)) {
    stopifnot(is.numeric(oep_100_150_target), length(oep_100_150_target) == 1L, is.finite(oep_100_150_target),
              oep_100_150_target > 0, oep_100_150_target < 1)
    low <- inc$band %in% c("100_138", "138_150")
    L <- sum(inc$people[low]); H <- sum(inc$people[!low])
    if (oep_trim_realloc == "proportional") {
    alpha <- (oep_100_150_target / (1 - oep_100_150_target)) * (H / L)
    inc[low, people := people * alpha]
    oep_trim <- list(target = oep_100_150_target, raw_share = L / (L + H), alpha = alpha,
                     realized_share = sum(inc$people[low]) / sum(inc$people))
    } else {
      # Step 2b (D6), "150_250": the removed 100-150% mass is moved, within each state group, to the
      # 150-200% and 200-250% bands pro rata, instead of renormalizing every other band. Total
      # enrollment per state group and every band below 100% and from 250% up keep their raw CMS
      # counts. alpha is pooled over both groups so the pooled 100-150% share hits the target, as in
      # the proportional rule. Rationale: improper broker enrollment at 100-150% argues the true
      # incomes are modestly higher, not above 400%. [EMPIRICAL MEANING; default OFF]
      alpha <- oep_100_150_target * (L + H) / L
      if (alpha > 1) stop("oep_trim_realloc = \"150_250\": target exceeds the raw 100-150% share.", call. = FALSE)
      lo_b <- c("100_138", "138_150"); mid_b <- c("150_200", "200_250")   # band names, not row masks: by-group j sees group rows only
      inc[, removed := sum(people[band %in% lo_b]) * (1 - alpha), by = state_group]
      inc[low, people := people * alpha]
      inc[, mid_tot := sum(people[band %in% mid_b]), by = state_group]
      inc[band %in% mid_b, people := people + removed * people / mid_tot]
      inc[, c("removed", "mid_tot") := NULL]
      oep_trim <- list(target = oep_100_150_target, raw_share = L / (L + H), alpha = alpha,
                       realized_share = sum(inc$people[low]) / sum(inc$people), realloc = oep_trim_realloc)
    }
  }
  inc[, share_in_group := people / sum(people), by = state_group]
  inc[, cdf_hi := cumsum(share_in_group), by = state_group]
  age_cols <- c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64")
  age <- data.table::data.table(age_band = c("a0_17", "a18_25", "a26_34", "a35_44", "a45_54", "a55_64"),
                                people = colSums(g[, age_cols, with = FALSE]))
  age[, share := people / sum(people)]
  tot <- sum(g$Cnsmr); u65 <- sum(g[, age_cols, with = FALSE])
  grp <- data.table::data.table(state_group = g$state_group, people = rowSums(g[, age_cols, with = FALSE]))
  grp[, share := people / sum(people)]
  list(by_state = x, income = inc, age = age, group = grp, total_selections = tot,
       under65_share = u65 / tot, oep_trim = oep_trim, year = year, improper_enr_trim = improper_enr_trim)
}

mkt_level_target <- function(root, cms, level = c("cbo", "cms")) {
  level <- match.arg(level)
  coverage_year <- if (is.null(cms$year)) 2026L else cms$year
  trim <- if (is.null(cms$improper_enr_trim)) 0 else cms$improper_enr_trim / 1e6
  if (level == "cbo") {
    t <- data.table::as.data.table(readr::read_csv(file.path(root, "targets/coverage_targets_long.csv"), show_col_types = FALSE))
    v <- t[edition_pub == 62539 & year == coverage_year & preferred == TRUE & age_group == "all_ages" & category == "marketplace_total", value]
    stopifnot(length(v) == 1L)
    return(max(0, v * cms$under65_share - trim))
  }
  # CMS: 2026 plan selections x 2025 effectuation ratio (22.085M Feb 2025 / 24.32M plan selections).
  eff <- data.table::fread(Sys.glob(file.path(root, "data/raw/cms_effectuated_enrollment_*/Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_*.csv"))[1])
  e25 <- eff[State == "Total" & Year == 2025 & Platform == "All", Effectuated_Enr]
  # 2025 OEP plan selections: the 2025 state-level public use file sums to
  # 24.32M. Typed in, rounded, rather than read from that file.
  ps25 <- 24.32e6
  if (coverage_year == 2025L) return(max(0, e25 * cms$under65_share / 1e6 - trim))
  max(0, cms$total_selections * e25 / ps25 * cms$under65_share / 1e6 - trim)
}

# Note: this uses f < 150, 200, 250, 300, while the diagnostic pb() in
# adjust_marketplace() uses <= (the CMS band edges). Some annual FPL values sit
# exactly on an edge, so changing this moves built values.
mkt_income_band <- function(f) {
  data.table::fcase(f < 150, "100_150", f < 200, "150_200", f < 250, "200_250", f < 300, "250_300",
                    f <= 400, "300_400", f <= 500, "400_500", default = "gt500")   # <100 counts as 100-150 (projects >= 100%)
}
mkt_age_band <- function(a) {
  data.table::fcase(a < 18, "a0_17", a < 26, "a18_25", a < 35, "a26_34", a < 45, "a35_44", a < 55, "a45_54", default = "a55_64")
}

adjust_marketplace <- function(p, root, level = "cbo", seed = 20261125L, verbose = TRUE, oep_100_150_target = NA_real_,
                               oep_trim_realloc = "proportional", year = 2026L, improper_enr_trim = 0) {
  need <- c("cov_marketplace_adj", "cov_offmarket_adj", "cov_nongroup_adj", "lawful_present", "pe_aca_magi_fpl_pct",
            "A_AGE", "wgt", "GESTFIPS", "hiu_id", "pid", "PH_SEQ", "tax_unit_ID_pppos")
  stopifnot(all(need %in% names(p)))
  cms <- cms_marketplace_targets(root, oep_100_150_target = oep_100_150_target,
                                 oep_trim_realloc = oep_trim_realloc, year = year,
                                 improper_enr_trim = improper_enr_trim)
  T <- mkt_level_target(root, cms, level)
  M <- function(x) sum(x) / 1e6

  p[, mkt_state_group := data.table::fifelse(GESTFIPS %in% mkt_nonexp_fips, "nonexp", "exp")]
  p[, `:=`(mkt_ib = mkt_income_band(pe_aca_magi_fpl_pct), mkt_ab = mkt_age_band(A_AGE))]
  u65 <- p$A_AGE <= 64
  before <- p[u65, .(marketplace = M(wgt * cov_marketplace_adj), offmarket = M(wgt * cov_offmarket_adj), nongroup = M(wgt * cov_nongroup_adj))]

  # ---- Recode non-lawful marketplace reporters to off-marketplace ---------------------------
  p[, mkt_unlawful_to_off := u65 & cov_marketplace_adj == 1 & lawful_present == FALSE]
  p[mkt_unlawful_to_off == TRUE, `:=`(cov_marketplace_adj = 0L, cov_offmarket_adj = 1L)]

  # ---- Step A: relabel lawful off-marketplace reporters --------------------------------------
  cur <- p[u65 & cov_marketplace_adj == 1]
  pool <- p[u65 & cov_offmarket_adj == 1 & cov_marketplace_adj == 0 & lawful_present == TRUE]
  tg_inc <- cms$income[, .(people = sum(people)), by = .(band = data.table::fcase(band %in% c("lt100", "100_138", "138_150"), "100_150", default = band))]
  tg_inc[, target := T * people / sum(people)]
  tg_age <- cms$age[, .(age_band, target = T * share)]
  tg_grp <- cms$group[, .(state_group, target = T * share)]
  # Pool cells (income stratum keeps <100 separate so it gets its own rate).
  pool[, ib_s := data.table::fifelse(pe_aca_magi_fpl_pct < 100, "lt100", mkt_ib)]
  cells <- pool[, .(w = sum(wgt) / 1e6), by = .(ib_s, mkt_ib, mkt_ab, mkt_state_group)]
  ib_lv <- sort(unique(cells$ib_s)); ab_lv <- sort(unique(cells$mkt_ab)); gr_lv <- c("exp", "nonexp")
  cur_inc <- cur[, .(c = M(wgt)), by = .(band = mkt_ib)]
  cur_age <- cur[, .(c = M(wgt)), by = .(age_band = mkt_ab)]
  cur_grp <- cur[, .(c = M(wgt)), by = .(state_group = mkt_state_group)]
  ci <- match(cells$ib_s, ib_lv); ca <- length(ib_lv) + match(cells$mkt_ab, ab_lv); cg <- length(ib_lv) + length(ab_lv) + match(cells$mkt_state_group, gr_lv)
  rate_of <- function(par) stats::plogis(par[ci] + par[ca] + par[cg])
  agg <- function(add, key, tgt, curv, nm) {
    a <- stats::aggregate(add, by = list(k = key), FUN = sum)
    v <- curv$c[match(tgt[[nm]], curv[[nm]])]; v[is.na(v)] <- 0
    v + data.table::fcoalesce(a$x[match(tgt[[nm]], a$k)], 0)
  }
  loss <- function(par) {
    add <- rate_of(par) * cells$w
    tot <- sum(cur$wgt) / 1e6 + sum(add)
    e_inc <- agg(add, cells$mkt_ib, tg_inc, cur_inc, "band") - tg_inc$target
    e_age <- agg(add, cells$mkt_ab, tg_age, cur_age, "age_band") - tg_age$target
    e_grp <- agg(add, cells$mkt_state_group, tg_grp, cur_grp, "state_group") - tg_grp$target
    100 * (tot - T)^2 + sum(e_inc^2) + sum(e_age^2) + sum(e_grp^2) + 1e-4 * sum(par^2)
  }
  npar <- length(ib_lv) + length(ab_lv) + length(gr_lv)
  fit <- stats::optim(rep(0, npar), loss, method = "BFGS", control = list(maxit = 2000, reltol = 1e-12))
  if (fit$convergence != 0) warning("Marketplace relabel optimizer did not converge: ", fit$convergence, call. = FALSE)
  cells[, rate := rate_of(fit$par)]
  if (sum(cur$wgt) / 1e6 + sum(pool$wgt) / 1e6 < T) warning("Relabel pool too small for the level target; all relabeled.", call. = FALSE)

  old_seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  old_kind <- RNGkind()
  on.exit({ suppressWarnings(do.call(RNGkind, as.list(old_kind)))
            if (is.null(old_seed)) { if (exists(".Random.seed", envir = globalenv())) rm(".Random.seed", envir = globalenv()) }
            else assign(".Random.seed", old_seed, envir = globalenv()) }, add = TRUE)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  hius <- sort(unique(p$hiu_id))
  u_hiu <- stats::runif(length(hius))
  p[, u_mkt := u_hiu[match(hiu_id, hius)]]
  p[, ib_s := data.table::fifelse(pe_aca_magi_fpl_pct < 100, "lt100", mkt_ib)]
  p[cells, on = .(ib_s, mkt_ib, mkt_ab, mkt_state_group), mkt_rate := i.rate]
  p[, mkt_relabeled := u65 & cov_offmarket_adj == 1 & cov_marketplace_adj == 0 & lawful_present == TRUE & !is.na(mkt_rate) & u_mkt < mkt_rate]
  p[mkt_relabeled == TRUE, `:=`(cov_marketplace_adj = 1L, cov_offmarket_adj = 0L)]

  # ---- Step B: projected income for enrollee tax units ---------------------------------------
  p[, fpl_proj_mkt := NA_real_]
  enr <- p[u65 & cov_marketplace_adj == 1 & lawful_present == TRUE]
  tu <- enr[, .(w = sum(wgt), fpl = pe_aca_magi_fpl_pct[1], grp = mkt_state_group[1]), by = .(PH_SEQ, tax_unit_ID_pppos)]
  tu[, tie := stats::runif(.N)]
  data.table::setorder(tu, grp, fpl, tie)
  tu[, q := (cumsum(w) - w / 2) / sum(w), by = grp]
  map_one <- function(q, fpl, gname) {
    k <- cms$income[state_group == gname]
    f100 <- k[band == "lt100", cdf_hi]
    f500 <- k[band == "400_500", cdf_hi]
    knot_q <- c(f100, k[lo >= 100 & hi <= 500, cdf_hi])          # CDF at 100, 138, 150, 200, 250, 300, 400, 500
    knot_f <- c(100, 138, 150, 200, 250, 300, 400, 500)
    out <- stats::approx(knot_q, knot_f, xout = pmin(pmax(q, f100), f500), ties = "ordered")$y
    out[q < f100] <- pmin(fpl[q < f100], 99.9)
    out[q > f500] <- pmax(fpl[q > f500], 500)
    out
  }
  tu[, fpl_proj := map_one(q, fpl, grp[1]), by = grp]
  p[tu, on = .(PH_SEQ, tax_unit_ID_pppos), fpl_proj_mkt := i.fpl_proj]
  p[!(u65 & cov_marketplace_adj == 1 & lawful_present == TRUE), fpl_proj_mkt := NA_real_]
  max_fpl <- if (year == 2025L) Inf else 400
  p[, mkt_sub_adj := !is.na(fpl_proj_mkt) & fpl_proj_mkt >= 100 & fpl_proj_mkt <= max_fpl]
  p[, c("u_mkt", "ib_s", "mkt_rate", "mkt_ib", "mkt_ab") := NULL]
  data.table::setorder(p, PH_SEQ, A_LINENO)

  # ---- Diagnostics -------------------------------------------------------------------------------
  after <- p[u65, .(marketplace = M(wgt * cov_marketplace_adj), offmarket = M(wgt * cov_offmarket_adj), nongroup = M(wgt * cov_nongroup_adj),
                    relabeled = M(wgt * mkt_relabeled), unlawful_to_off = M(wgt * mkt_unlawful_to_off),
                    lawful_marketplace = M(wgt * (cov_marketplace_adj == 1 & lawful_present)),
                    subsidized_proj = M(wgt * mkt_sub_adj))]
  e <- p[!is.na(fpl_proj_mkt)]
  band_lv <- c("lt100", "100_138", "138_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500")
  pb <- function(f) data.table::fcase(f < 100, "lt100", f <= 138, "100_138", f <= 150, "138_150", f <= 200, "150_200", f <= 250, "200_250",
                                      f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")   # CMS band edges
  inc_cmp <- merge(e[, .(model_m = M(wgt)), by = .(state_group = mkt_state_group, band = pb(fpl_proj_mkt))],
                   e[, .(annual_m = M(wgt)), by = .(state_group = mkt_state_group, band = pb(pe_aca_magi_fpl_pct))],
                   by = c("state_group", "band"), all = TRUE)
  inc_cmp <- merge(inc_cmp, cms$income[, .(state_group, band, cms_share = share_in_group)], by = c("state_group", "band"), all = TRUE)
  inc_cmp[is.na(model_m), model_m := 0][is.na(annual_m), annual_m := 0]
  inc_cmp[, `:=`(model_share = model_m / sum(model_m), annual_share = annual_m / sum(annual_m)), by = state_group]
  inc_cmp <- inc_cmp[order(state_group, match(band, band_lv))]
  age_cmp <- merge(e[, .(model_m = M(wgt)), by = .(age_band = mkt_age_band(A_AGE))], cms$age[, .(age_band, cms_share = share)], by = "age_band")
  age_cmp[, model_share := model_m / sum(model_m)]
  grp_cmp <- merge(e[, .(model_m = M(wgt)), by = .(state_group = mkt_state_group)], cms$group[, .(state_group, cms_share = share)], by = "state_group")
  grp_cmp[, model_share := model_m / sum(model_m)]
  shift <- e[, .(median_annual = stats::median(pe_aca_magi_fpl_pct), median_proj = stats::median(fpl_proj_mkt),
                 share_proj_below_annual = sum(wgt * (fpl_proj_mkt < pe_aca_magi_fpl_pct - 1)) / sum(wgt),
                 median_drop_pts = stats::median((pe_aca_magi_fpl_pct - fpl_proj_mkt)[fpl_proj_mkt < pe_aca_magi_fpl_pct - 1])), by = mkt_state_group]
  summary_tab <- data.table::data.table(measure = c("level_target", names(before), paste0(names(after), "_after")),
                                        value = round(c(T, unlist(before), unlist(after)), 3))
  if (verbose) {
    cat(sprintf("Marketplace level target (%s): %.2fM under 65\n", level, T)); print(summary_tab)
    print(inc_cmp, digits = 3); print(age_cmp, digits = 3); print(grp_cmp, digits = 3); print(shift, digits = 3)
  }
  list(p = p[], summary = summary_tab, income = inc_cmp, age = age_cmp, group = grp_cmp, shift = shift,
       relabel_rates = cells[, .(ib_s, mkt_ib, mkt_ab, mkt_state_group, pool_m = round(w, 3), rate = round(rate, 3))],
       cms = cms, target = T, seed = seed)
}
