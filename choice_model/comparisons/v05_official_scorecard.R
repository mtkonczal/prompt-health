# =============================================================================
# v05_official_scorecard.R
# One-command official Stage 2A scorecard runner for PROMPT 0.5 (frozen v0.4.4).
#
# Reproduces archived v0.4.4 backcasts and literature checks, audits every
# designated test registered in docs/plans/v05_stage1_test_records.md (commit
# 72d9a78), verifies pinned 2025 and frozen 2027 SHA-256 hashes, and writes
# official Stage 2A tables under results/v05/ (or a caller-supplied directory).
#
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_official_scorecard.R [OUT_DIR]
# =============================================================================

source("choice_model/calibration/gnl_kernel.R")
suppressPackageStartupMessages(library(data.table))
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/calibration/moments.R")
invisible(use_gnl_kernel())

args <- commandArgs(TRUE)
out_dir <- if (length(args)) args[1L] else "results/v05"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
t_start <- proc.time()[["elapsed"]]

# ---- 0. Required inputs and hash verification -------------------------------
CPI_2026_OVER_2025 <- 332.7694 / 321.943       # 1.03362831 (BLS CUUR0000SA0 2026 Jan-Oct / 2025 M13)
CPI_2026H1_OVER_2025 <- LIT_CPI_2026H1 / 321.943  # 1.02727553 (sensitivity)
T1B_NAT_FACTOR_FROZEN <- 1.221633              # frozen Stage 1 national real benchmark factor

req_files <- c(
  p2025      = "data/processed/base_file/asec2025_persons_v6.rds",
  w2025      = "data/processed/base_file/asec2025_hiu_wealth.rds",
  p2026      = "data/processed/base_file/asec2026_persons_v6_areas.rds",
  w2026      = "data/processed/base_file/asec2026_hiu_wealth_v5.rds",
  tiers25    = "choice_model/data/exchange_py2025_state_tiers.csv",
  designs25  = "choice_model/data/exchange_py2025_designs.csv",
  tiers26    = "choice_model/data/exchange_py2026_state_tiers.csv",
  designs26  = "choice_model/data/exchange_py2026_designs.csv",
  oep25_met  = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
  oep25_st   = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv",
  oep26_st   = "references/cms_oep_puf/2026/2026-oep-state-level-public-use-file/2026 OEP State-Level PUF/2026 OEP State-Level Public Use File.csv",
  kff_prem   = "references/kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv",
  cms_ann    = "references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_20260421.csv",
  cms_mon    = "references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv",
  f2027_add1 = "results/forecasts_2027/prospective_2027_forecasts_addendum1.csv",
  f2027_orig = "results/forecasts_2027/prospective_2027_forecasts.csv",
  f2027_ret  = "results/forecasts_2027/prospective_2027_forecasts_A.csv",
  cpiu       = "data/raw/bls_cpiu_2026-11-26/cuur0000sa0_2021_2026.csv"
)

missing <- req_files[!file.exists(req_files)]
if (length(missing)) {
  stop("Missing required Stage 2A input file(s) (never silently substitute 2026 files):\n  ",
       paste(names(missing), "=", missing, collapse = "\n  "), call. = FALSE)
}

sha256_of <- function(path) {
  out <- system2("shasum", c("-a", "256", shQuote(path)), stdout = TRUE)
  strsplit(trimws(out[1L]), "\\s+")[[1L]][1L]
}

expected_hashes <- c(
  p2025      = "a6df60a5b154f38c0cb863cda5682d08d577c8f0a789a308552eab7766d03c46",
  w2025      = "48724019489c9a8531ffcede3c2d68a4a7cf6e9f2bb41a526c3759773606b099",
  f2027_add1 = "f7c50d04a65d1f8dcd2eb70ae75f2e4c56f6b21a2771dcfda4f11524c271ba2f",
  f2027_orig = "82fec94b5ceb1c20eb9ac318b13b94a944831dd0321dd02c5ff0629cefff326d",
  f2027_ret  = "b05f16142e7e8b4e0f8a36dabe10adbd872737a68978ecc21e728ad1b4c3f38f"
)
hash_check <- data.table(
  file_key = names(expected_hashes),
  path = unname(req_files[names(expected_hashes)]),
  expected_sha256 = unname(expected_hashes),
  actual_sha256 = vapply(req_files[names(expected_hashes)], sha256_of, character(1))
)
hash_check[, match := expected_sha256 == actual_sha256]
stopifnot(all(hash_check$match))
cat("[0] Verified all 5 pinned 2025 & frozen 2027 SHA-256 hashes.\n")

# Verify BLS CPI-U ratio directly from file
cpi_dt <- fread(req_files[["cpiu"]])
cpi_25 <- cpi_dt[year == 2025 & period == "M13", as.numeric(value)]
cpi_26 <- cpi_dt[year == 2026 & period %in% sprintf("M%02d", 1:10), mean(as.numeric(value))]
stopifnot(abs(cpi_26 / cpi_25 - CPI_2026_OVER_2025) < 1e-8)

schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")

# State name <-> abbreviation <-> FIPS crosswalk
state_xw <- data.table(
  state = c(state.abb, "DC"),
  location = c(state.name, "District of Columbia")
)
fips_map <- p3_state_fips()
state_xw[, GESTFIPS := unname(fips_map[state])]
stopifnot(nrow(state_xw) == 51L, !anyNA(state_xw$GESTFIPS))

# ---- Helpers for 2025 setup and detailed market extraction ------------------
settings_2025 <- function() {
  p <- cm_params(real_plans = FALSE, wealth_file = req_files[["w2025"]],
                 affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                 esi_contrib_growth_2026 = NULL,
                 base_align_mkt_u65 = NA_real_,
                 pov_guideline_year = 2024L)
  prices <- fread(req_files[["tiers25"]])
  designs <- fread(req_files[["designs25"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded  <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1   <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(req_files[["oep25_met"]])
  counts <- oep[State_Abrvtn %in% names(fips_map) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  p$tier_share_target <- shares / sum(shares)
  p
}

market_detailed <- function(S, F, e, states = NULL) {
  s <- S$d; h <- F$fam$hiu
  sw <- s$wgt; fw <- rep(1, nrow(h))
  if (!is.null(states)) {
    sw <- sw * (s$GESTFIPS %in% states)
    fw <- fw * (h$GESTFIPS %in% states)
  }
  mass_s <- e$sP[, paste0("m", metals)] * sw
  market_family <- lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    F$tc$W$MKT[, a] * e$fP[, a] * fw
  })
  mkt_s <- rowSums(mass_s)
  mkt_f <- Reduce(`+`, lapply(market_family, rowSums))
  off_s <- sw * rowSums(e$sP[, c("oB", "oS", "oG")])
  off_f <- fw * rowSums(F$tc$W$OFF * e$fP)
  gc_fn <- function(sp, fp, sm = mkt_s, fm = mkt_f) (sum(sm[sp]) + sum(fm[fp])) / 1e6

  mkt <- (sum(mkt_s) + sum(mkt_f)) / 1e6
  off <- (sum(off_s) + sum(off_f)) / 1e6
  share <- (colSums(mass_s) + vapply(market_family, sum, numeric(1))) / (mkt * 1e6) * 100
  cs <- e$sp$csr != "S"
  cf <- cbind(e$fp$csr != "S", e$fp$csr_sm[[1]] != "S", e$fp$csr_sm[[2]] != "S")
  c(
    marketplace            = mkt,
    off_exchange           = off,
    individual_market      = mkt + off,
    mkt_lt100              = gc_fn(s$fpl_proj < 100, h$fpl_proj < 100),
    mkt_100_150            = gc_fn(s$fpl_proj >= 100 & s$fpl_proj <= 150, h$fpl_proj >= 100 & h$fpl_proj <= 150),
    mkt_150_250            = gc_fn(s$fpl_proj > 150 & s$fpl_proj <= 250, h$fpl_proj > 150 & h$fpl_proj <= 250),
    mkt_100_250            = gc_fn(s$fpl_proj >= 100 & s$fpl_proj <= 250, h$fpl_proj >= 100 & h$fpl_proj <= 250),
    mkt_250_300            = gc_fn(s$fpl_proj > 250 & s$fpl_proj <= 300, h$fpl_proj > 250 & h$fpl_proj <= 300),
    mkt_300_400            = gc_fn(s$fpl_proj > 300 & s$fpl_proj <= 400, h$fpl_proj > 300 & h$fpl_proj <= 400),
    mkt_le400              = gc_fn(s$fpl_proj <= 400, h$fpl_proj <= 400),
    mkt_gt400              = gc_fn(s$fpl_proj > 400, h$fpl_proj > 400),
    indiv_gt400            = gc_fn(s$fpl_proj > 400, h$fpl_proj > 400, mkt_s + off_s, mkt_f + off_f),
    bronze                 = unname(share[1]),
    silver                 = unname(share[2]),
    gold                   = unname(share[3]),
    csr                    = 100 * (sum(mass_s[cs, 2]) + sum(market_family[[2]] * cf)) / (mkt * 1e6)
  )
}

# Coverage totals (esi_priority + any_source) from a single evaluation (fixed offers)
cov_totals_fixed <- function(S, F, e) {
  s <- S$d
  gs <- cbind(UN = e$sP[, "UN"], MCD = e$sP[, "MCD"], ESI = e$sP[, "ESI"],
              MKT = rowSums(e$sP[, c("mB", "mS", "mG")]),
              OFF = rowSums(e$sP[, c("oB", "oS", "oG")])) * s$wgt / 1e6
  fg <- p2_family_groups(F, e$fP, e$fk)
  pri <- colSums(gs) + colSums(fg$esi_priority)
  any <- c(colSums(gs), DUAL_ESI_MCD = 0) + colSums(fg$any_source)
  pop <- (sum(s$wgt) + sum(F$fam$hiu$W)) / 1e6
  stopifnot(abs(sum(pri) - pop) < 1e-6, abs(sum(any[1:5]) - any[["DUAL_ESI_MCD"]] - pop) < 1e-6)
  list(esi_priority = pri, any_source = any, modeled_pop = pop)
}

# Coverage + PTC by nonoverlapping FPL bands for T2 (supports both fixed and offer-responsive states)
fpl_band5 <- function(x) {
  fcase(x < 100, "lt100",
        x <= 250, "100_250",
        x <= 300, "250_300",
        x <= 400, "300_400",
        default = "gt400")
}

t2_ptc_by_fpl <- function(S, F, prm, V0, sched, fac, dv = NULL, fpl_col = "fpl") {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2

  # Singles PTC vector ($B)
  s_ptc <- ptcf_s_state(S, eo_s_eval(S, S$d, prm, sched, fac, FALSE, need_L = FALSE, active = ds < 1), 1 - ds) / 1e9
  if (any(ds > 0)) {
    s_ptc <- s_ptc + ptcf_s_state(S, eo_s_eval(S, V0$d0, prm, sched, fac, TRUE, need_L = FALSE, active = ds > 0), ds) / 1e9
  }
  s_b <- fpl_band5(S$d[[fpl_col]])

  # Families PTC vector ($B)
  f_ptc <- numeric(nrow(F$fam$hiu))
  states <- list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)),
                 list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
                 list(f = V0$f10, k = "2", w = (1 - d1) * d2),
                 list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  for (st in states) {
    if (!any(st$w > 0)) next
    f_ptc <- f_ptc + ptcf_f_state(eo_f_eval(F, st$f, prm, sched, fac, st$k, need_L = FALSE, active = st$w > 0), st$f, fac, st$w, sched) / 1e9
  }
  f_b <- fpl_band5(F$fam$hiu[[fpl_col]])

  bands <- c("lt100", "100_250", "250_300", "300_400", "gt400")
  out <- vapply(bands, function(b) sum(s_ptc[s_b == b]) + sum(f_ptc[f_b == b]), numeric(1))
  c(out, total = sum(out))
}

# =============================================================================
# PART 1: T1A (2025 -> 2026 expiration) & T1B (observed 2026 price proxies)
# =============================================================================
cat("[1] Running T1A (2025 base calibration & endogenous expiration)...\n")
prm25 <- settings_2025()
p25 <- readRDS(req_files[["p2025"]])
bc25 <- calibrate_baseline(p25, prm25, schedules$enhanced)
after25 <- solve_premiums(bc25$S, bc25$F, prm25, schedules$current_law_2026, bc25$R0,
                          verbose = FALSE, base = bc25$base_eval, b0 = bc25$b0)

a25 <- market_detailed(bc25$S, bc25$F, bc25$base_eval)
b25 <- market_detailed(bc25$S, bc25$F, after25)
phi_25 <- if (!is.null(after25$factors)) after25$factors else tier_factor(after25$phi)
cat(sprintf("    T1A converged: phi_B=%.5f, phi_S=%.5f, phi_G=%.5f | MKT=%.2f%% | MKT+OFF=%.2f%% | >400=%.2f%% | <=400=%.2f%%\n",
            phi_25[["B"]], phi_25[["S"]], phi_25[["G"]],
            100 * (b25[["marketplace"]] / a25[["marketplace"]] - 1),
            100 * (b25[["individual_market"]] / a25[["individual_market"]] - 1),
            100 * (b25[["mkt_gt400"]] / a25[["mkt_gt400"]] - 1),
            100 * (b25[["mkt_le400"]] / a25[["mkt_le400"]] - 1)))

# Platform grouping from 2025 OEP
oep25_st <- fread(req_files[["oep25_st"]])
setnames(oep25_st, 1L, "State_Abrvtn")
plat25 <- oep25_st[State_Abrvtn %in% names(fips_map), .(state = State_Abrvtn, Pltfrm)]
plat25[, GESTFIPS := unname(fips_map[state])]
hc25_fips  <- plat25[Pltfrm == "HC.gov", GESTFIPS]
sbm25_fips <- plat25[Pltfrm != "HC.gov", GESTFIPS]

# Build T1A audit table
mk_t1a_rows <- function(before_v, after_v, scope_label, extra_note = "") {
  pct_metrics <- c("individual_market", "marketplace", "off_exchange", "mkt_lt100",
                   "mkt_100_150", "mkt_150_250", "mkt_100_250", "mkt_250_300",
                   "mkt_300_400", "mkt_le400", "mkt_gt400", "indiv_gt400")
  pp_metrics  <- c("bronze", "silver", "gold", "csr")
  r1 <- rbindlist(lapply(pct_metrics, function(m) {
    data.table(scope = scope_label, metric = m, baseline = before_v[[m]], scenario = after_v[[m]],
               change = 100 * (after_v[[m]] / before_v[[m]] - 1), units = "percent", note = extra_note)
  }))
  r2 <- rbindlist(lapply(pp_metrics, function(m) {
    data.table(scope = scope_label, metric = m, baseline = before_v[[m]], scenario = after_v[[m]],
               change = after_v[[m]] - before_v[[m]], units = "percentage points", note = extra_note)
  }))
  rbind(r1, r2)
}

t1a_tbl <- rbind(
  mk_t1a_rows(a25, b25, "national"),
  mk_t1a_rows(market_detailed(bc25$S, bc25$F, bc25$base_eval, hc25_fips),
              market_detailed(bc25$S, bc25$F, after25, hc25_fips), "HC.gov_2025"),
  mk_t1a_rows(market_detailed(bc25$S, bc25$F, bc25$base_eval, sbm25_fips),
              market_detailed(bc25$S, bc25$F, after25, sbm25_fips), "SBM_2025"),
  data.table(scope = "national", metric = c("phi_B", "phi_S", "phi_G", "bench_pct"),
             baseline = c(1, 1, 1, 0), scenario = c(phi_25[["B"]], phi_25[["S"]], phi_25[["G"]], 100 * (phi_25[["S"]] - 1)),
             change = c(100 * (phi_25[["B"]] - 1), 100 * (phi_25[["S"]] - 1), 100 * (phi_25[["G"]] - 1), 100 * (phi_25[["S"]] - 1)),
             units = "percent", note = "Solved T1A equilibrium premium factors")
)
fwrite(t1a_tbl, file.path(out_dir, "t1a_expiration_audit.csv"))

# ---- T1B: Observed 2026 price proxy table & 4-step decomposition ------------
cat("[2] Running T1B (observed 2026 price proxies, 4-step decomposition & sensitivities)...\n")
t25 <- fread(req_files[["tiers25"]])
t26 <- fread(req_files[["tiers26"]])
kff <- fread(req_files[["kff_prem"]])
setnames(kff, c("timeframe", "location", "kff_bronze", "kff_silver_min", "kff_bench", "kff_gold"))
kff[, `:=`(kff_bronze = as.numeric(kff_bronze), kff_bench = as.numeric(kff_bench), kff_gold = as.numeric(kff_gold))]
kff25 <- kff[timeframe == 2025 & location %in% state_xw$location]
kff26 <- kff[timeframe == 2026 & location %in% state_xw$location]
stopifnot(nrow(kff25) == 51L, nrow(kff26) == 51L)

# PolicyEngine state weighted median base21 ratios (sensitivity only)
p26_tmp <- readRDS(req_files[["p2026"]])
pe_st25 <- p25[A_AGE < 65 & tax_unit_size == 1 & pe_slcsp_tu > 0,
               .(pe25 = median(pe_slcsp_tu / aca_age_curve(A_AGE))), by = GESTFIPS]
pe_st26 <- p26_tmp[A_AGE < 65 & tax_unit_size == 1 & pe_slcsp_tu > 0,
                   .(pe26 = median(pe_slcsp_tu / aca_age_curve(A_AGE))), by = GESTFIPS]

st_prices <- merge(state_xw, t25[, .(GESTFIPS, puf25_bench = bench21_monthly, puf25_rB = ratio_B, puf25_rG = ratio_G,
                                     puf25_src = source, oep25_sel = cms_selections)], by = "GESTFIPS")
st_prices <- merge(st_prices, t26[, .(GESTFIPS, puf26_bench = bench21_monthly, puf26_rB = ratio_B, puf26_rG = ratio_G,
                                      puf26_src = source)], by = "GESTFIPS")
st_prices <- merge(st_prices, kff25[, .(location, kff25_bench = kff_bench, kff25_B = kff_bronze, kff25_G = kff_gold)], by = "location")
st_prices <- merge(st_prices, kff26[, .(location, kff26_bench = kff_bench, kff26_B = kff_bronze, kff26_G = kff_gold)], by = "location")
st_prices <- merge(st_prices, pe_st25, by = "GESTFIPS", all.x = TRUE)
st_prices <- merge(st_prices, pe_st26, by = "GESTFIPS", all.x = TRUE)

# 30 matched HealthCare.gov states present in both PY2025 and PY2026 CMS PUFs
st_prices[, matched_cms := puf25_src == "Exchange PUF PY2025" & puf26_src == "Exchange PUF PY2026"]
stopifnot(sum(st_prices$matched_cms) == 30L)
matched30_fips <- st_prices[matched_cms == TRUE, GESTFIPS]

st_prices[, `:=`(
  g_cms_nom  = fifelse(matched_cms, puf26_bench / puf25_bench, NA_real_),
  g_kff_nom  = kff26_bench / kff25_bench,
  g_pe_nom   = pe26 / pe25
)]
st_prices[, `:=`(
  g_optA_nom   = fifelse(matched_cms, g_cms_nom, g_kff_nom),
  g_optA_src   = fifelse(matched_cms, "CMS_PUF_zero_weights", "KFF_county_weighted_unconfirmed_yr"),
  rB_2026_optA = fifelse(matched_cms, puf26_rB, kff26_B / kff26_bench),
  rG_2026_optA = fifelse(matched_cms, puf26_rG, kff26_G / kff26_bench),
  rB_2026_kff  = kff26_B / kff26_bench,
  rG_2026_kff  = kff26_G / kff26_bench
)]
st_prices[, `:=`(
  g_optA_real    = g_optA_nom / CPI_2026_OVER_2025,
  g_optA_real_h1 = g_optA_nom / CPI_2026H1_OVER_2025,
  g_kff_real     = g_kff_nom / CPI_2026_OVER_2025,
  g_pe_real      = g_pe_nom / CPI_2026_OVER_2025
)]

# Verify frozen Stage 1 national factor
nat_g_nom <- st_prices[, weighted.mean(g_optA_nom, oep25_sel)]
nat_g_real <- nat_g_nom / CPI_2026_OVER_2025
cat(sprintf("    T1B national factor check: computed=%.6f vs frozen=%.6f (diff=%.2e)\n",
            nat_g_real, T1B_NAT_FACTOR_FROZEN, abs(nat_g_real - T1B_NAT_FACTOR_FROZEN)))
stopifnot(abs(nat_g_real - T1B_NAT_FACTOR_FROZEN) < 1e-5)
fwrite(st_prices[order(GESTFIPS)], file.path(out_dir, "t1b_state_price_audit.csv"))

# Helper to evaluate a T1B arm on frozen bc25 calibration
eval_t1b_arm <- function(bench_mult_by_fips, tier_ratios_dt = NULL, factor_arg = 1, designs_dt = NULL) {
  S_arm <- bc25$S
  F_arm <- bc25$F
  prm_arm <- prm25
  d_copy <- copy(S_arm$d)
  h_copy <- copy(F_arm$fam$hiu)
  d_copy[, bench_own := bench_own * bench_mult_by_fips[match(GESTFIPS, st_prices$GESTFIPS)]]
  h_copy[, base21    := base21    * bench_mult_by_fips[match(GESTFIPS, st_prices$GESTFIPS)]]
  S_arm$d <- d_copy
  F_arm$fam <- copy(F_arm$fam)
  F_arm$fam$hiu <- h_copy
  if (!is.null(tier_ratios_dt)) prm_arm$tier_ratio_state <- tier_ratios_dt
  if (!is.null(designs_dt)) {
    prm_arm$tier_ded  <- setNames(designs_dt$D, designs_dt$plan)[names(prm_arm$tier_ded)]
    prm_arm$tier_c1   <- setNames(designs_dt$c1, designs_dt$plan)[names(prm_arm$tier_c1)]
    prm_arm$tier_moop <- setNames(designs_dt$M, designs_dt$plan)[names(prm_arm$tier_moop)]
    plans_arm <- build_plan_designs(p25, prm_arm)
    S_arm$mom <- cm_oop_moments(S_arm$d, S_arm$sg$P, S_arm$sg$S, plans_arm, prm_arm)
    F_arm$mom <- fm_all_moments(F_arm$fam, plans_arm, prm_arm)
  }
  e <- eval_both(S_arm, F_arm, prm_arm, schedules$current_law_2026, factor_arg)
  list(all = market_detailed(S_arm, F_arm, e),
       cms30 = market_detailed(S_arm, F_arm, e, matched30_fips))
}

rel_phi_t1a <- c(B = phi_25[["B"]] / phi_25[["S"]], S = 1, G = phi_25[["G"]] / phi_25[["S"]])
tr_2026_optA <- st_prices[, .(GESTFIPS, B = rB_2026_optA, S = 1, G = rG_2026_optA)]
tr_2026_kff  <- st_prices[, .(GESTFIPS, B = rB_2026_kff,  S = 1, G = rG_2026_kff)]
des26_real <- fread(req_files[["designs26"]])
des26_real[, `:=`(D = D / CPI_2026_OVER_2025, M = M / CPI_2026_OVER_2025)]

t1b_arms <- list(
  T1A_endog      = list(all = b25, cms30 = market_detailed(bc25$S, bc25$F, after25, matched30_fips)),
  T1B_1_nat_lvl  = eval_t1b_arm(rep(nat_g_real, 51L), factor_arg = rel_phi_t1a),
  T1B_2_st_bench = eval_t1b_arm(st_prices$g_optA_real, factor_arg = rel_phi_t1a),
  T1B_3_obs_rat  = eval_t1b_arm(st_prices$g_optA_real, tier_ratios_dt = tr_2026_optA, factor_arg = 1),
  T1B_4_py26_des = eval_t1b_arm(st_prices$g_optA_real, tier_ratios_dt = tr_2026_optA, factor_arg = 1, designs_dt = des26_real),
  T1B_sens_kff51 = eval_t1b_arm(st_prices$g_kff_real,  tier_ratios_dt = tr_2026_kff,  factor_arg = 1),
  T1B_sens_pe51  = eval_t1b_arm(st_prices$g_pe_real,   factor_arg = rel_phi_t1a),
  T1B_sens_cpiH1 = eval_t1b_arm(st_prices$g_optA_real_h1, tier_ratios_dt = tr_2026_optA, factor_arg = 1)
)

a25_cms30 <- market_detailed(bc25$S, bc25$F, bc25$base_eval, matched30_fips)
t1b_metrics <- c("individual_market", "marketplace", "mkt_le400", "mkt_gt400", "indiv_gt400",
                 "mkt_100_250", "mkt_250_300", "mkt_300_400", "bronze", "silver", "gold", "csr")
t1b_rows <- rbindlist(lapply(names(t1b_arms), function(arm) {
  rbindlist(lapply(c("all_51", "matched_30_cms"), function(sc) {
    base_v <- if (sc == "all_51") a25 else a25_cms30
    scen_v <- if (sc == "all_51") t1b_arms[[arm]]$all else t1b_arms[[arm]]$cms30
    rbindlist(lapply(t1b_metrics, function(m) {
      is_pp <- m %in% c("bronze", "silver", "gold", "csr")
      val <- if (is_pp) scen_v[[m]] - base_v[[m]] else 100 * (scen_v[[m]] / base_v[[m]] - 1)
      data.table(arm = arm, scope = sc, metric = m, baseline = base_v[[m]], scenario = scen_v[[m]],
                 value = val, units = if (is_pp) "percentage points" else "percent")
    }))
  }))
}))
# Attach step-by-step shifts vs T1A_endog
t1a_ref <- t1b_rows[arm == "T1A_endog", .(scope, metric, t1a_val = value)]
t1b_rows <- merge(t1b_rows, t1a_ref, by = c("scope", "metric"), sort = FALSE)
t1b_rows[, shift_vs_T1A_pp := value - t1a_val]
fwrite(t1b_rows, file.path(out_dir, "t1b_observed_prices.csv"))

# ---- T2 Run 1 (2025 base reversed: enhanced minus expired, fixed offers) ----
cat("[3] Building T2 Run 1 (2025 reversed, fixed offers)...\n")
c25_enh <- cov_totals_fixed(bc25$S, bc25$F, bc25$base_eval)
c25_exp <- cov_totals_fixed(bc25$S, bc25$F, after25)
ptc25_enh_fpl  <- t2_ptc_by_fpl(bc25$S, bc25$F, prm25, bc25$V0, schedules$enhanced, 1, NULL, "fpl")
ptc25_exp_fpl  <- t2_ptc_by_fpl(bc25$S, bc25$F, prm25, bc25$V0, schedules$current_law_2026, phi_25, NULL, "fpl")
ptc25_enh_proj <- t2_ptc_by_fpl(bc25$S, bc25$F, prm25, bc25$V0, schedules$enhanced, 1, NULL, "fpl_proj")
ptc25_exp_proj <- t2_ptc_by_fpl(bc25$S, bc25$F, prm25, bc25$V0, schedules$current_law_2026, phi_25, NULL, "fpl_proj")

# Free 2025 objects before loading 2026 calibration (16 GB RAM discipline)
rm(p25, bc25, after25, p26_tmp)
invisible(gc())

# =============================================================================
# PART 2: 2026 base calibration -> T2 (Runs 2-3), T4, T5, T6A-C
# =============================================================================
cat("[4] Loading 2026 baseline calibration (frozen v0.4.4 settings)...\n")
bc26 <- policy_base()
prm26 <- bc26$prm
p26 <- readRDS(bc26$p_file)

# ---- T2 Runs 2 and 3 (2026 fixed offers vs 2026 full offers) ----------------
cat("[5] Running T2 Run 2 (2026 fixed offers) and Run 3 (2026 full offers)...\n")
r2_fixed <- score_policy(bc26, list(label = "T2_run2_2026_fixed", sched_scen = schedules$enhanced,
                                    offers = list(mode = "none"), premium_loop = "solve"),
                         include = c("state", "eval"))
r3_full  <- score_policy(bc26, list(label = "T2_run3_2026_full", sched_scen = schedules$enhanced,
                                    offers = list(mode = "perm"), premium_loop = "solve"),
                         include = c("state", "eval"))

# Extract coverage changes under both conventions
extract_t2_cov <- function(run_label, res) {
  out <- rbindlist(lapply(c("esi_priority", "any_source"), function(cv) {
    m <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == cv & band == "ALL",
                      .(run = run_label, convention = cv, group, base_m = base, scen_m = scen, change_m = change)]
    m[, pct_change := fifelse(base_m > 0, 100 * (scen_m / base_m - 1), NA_real_)]
    m
  }))
  # Accounting check
  pri <- out[convention == "esi_priority"]
  any <- out[convention == "any_source"]
  stopifnot(abs(sum(pri$change_m)) < 1e-6)
  stopifnot(abs(sum(any[group != "DUAL_ESI_MCD", change_m]) - any[group == "DUAL_ESI_MCD", change_m]) < 1e-6)
  out
}

r1_cov <- rbindlist(lapply(c("esi_priority", "any_source"), function(cv) {
  b <- c25_exp[[cv]]; s <- c25_enh[[cv]]
  data.table(run = "Run1_2025_rev_fixed", convention = cv, group = names(b),
             base_m = as.numeric(b), scen_m = as.numeric(s),
             change_m = as.numeric(s - b),
             pct_change = ifelse(as.numeric(b) > 0, 100 * (as.numeric(s) / as.numeric(b) - 1), NA_real_))
}))
r2_cov <- extract_t2_cov("Run2_2026_ext_fixed", r2_fixed)
r3_cov <- extract_t2_cov("Run3_2026_ext_full",  r3_full)

# Gross PTC by FPL band across all 3 runs
ptc26_base_fpl  <- t2_ptc_by_fpl(bc26$S, bc26$F, prm26, bc26$V0, schedules$current_law_2026, 1, NULL, "fpl")
ptc26_base_proj <- t2_ptc_by_fpl(bc26$S, bc26$F, prm26, bc26$V0, schedules$current_law_2026, 1, NULL, "fpl_proj")
ptc26_r2_fpl    <- t2_ptc_by_fpl(r2_fixed$state$S, r2_fixed$state$F, prm26, r2_fixed$state$V0, schedules$enhanced, r2_fixed$premiums$factors_scen, NULL, "fpl")
ptc26_r2_proj   <- t2_ptc_by_fpl(r2_fixed$state$S, r2_fixed$state$F, prm26, r2_fixed$state$V0, schedules$enhanced, r2_fixed$premiums$factors_scen, NULL, "fpl_proj")
ptc26_r3_fpl    <- t2_ptc_by_fpl(r3_full$state$S, r3_full$state$F, prm26, r3_full$state$V0, schedules$enhanced, r3_full$premiums$factors_scen, r3_full$offers$drop_vectors, "fpl")
ptc26_r3_proj   <- t2_ptc_by_fpl(r3_full$state$S, r3_full$state$F, prm26, r3_full$state$V0, schedules$enhanced, r3_full$premiums$factors_scen, r3_full$offers$drop_vectors, "fpl_proj")

mk_ptc_dt <- function(run_label, def, b_vec, s_vec, mult = 1, unit_lbl = "2026_USD_B") {
  data.table(run = run_label, fpl_def = def, band = names(b_vec),
             base_ptc_b = as.numeric(b_vec) * mult, scen_ptc_b = as.numeric(s_vec) * mult,
             change_ptc_b = as.numeric(s_vec - b_vec) * mult, units = unit_lbl)
}
t2_ptc <- rbind(
  mk_ptc_dt("Run1_2025_rev_fixed", "fpl",      ptc25_exp_fpl,  ptc25_enh_fpl,  1, "2025_USD_B"),
  mk_ptc_dt("Run1_2025_rev_fixed", "fpl",      ptc25_exp_fpl,  ptc25_enh_fpl,  CPI_2026_OVER_2025, "2026_CPIU_USD_B"),
  mk_ptc_dt("Run1_2025_rev_fixed", "fpl_proj", ptc25_exp_proj, ptc25_enh_proj, 1, "2025_USD_B"),
  mk_ptc_dt("Run1_2025_rev_fixed", "fpl_proj", ptc25_exp_proj, ptc25_enh_proj, CPI_2026_OVER_2025, "2026_CPIU_USD_B"),
  mk_ptc_dt("Run2_2026_ext_fixed", "fpl",      ptc26_base_fpl,  ptc26_r2_fpl),
  mk_ptc_dt("Run2_2026_ext_fixed", "fpl_proj", ptc26_base_proj, ptc26_r2_proj),
  mk_ptc_dt("Run3_2026_ext_full",  "fpl",      ptc26_base_fpl,  ptc26_r3_fpl),
  mk_ptc_dt("Run3_2026_ext_full",  "fpl_proj", ptc26_base_proj, ptc26_r3_proj)
)

# Employer-response share of v0.4.4 permanent-credits ESI decline
esi_r2 <- r2_cov[convention == "esi_priority" & group == "ESI", change_m]
esi_r3 <- r3_cov[convention == "esi_priority" & group == "ESI", change_m]
emp_share_esi <- 100 * (esi_r3 - esi_r2) / esi_r3
cat(sprintf("    T2 ESI change: Run2 fixed=%.3fM, Run3 full=%.3fM -> employer-offer share=%.1f%% | Run3 insured=+%.3fM, net=$%.2fB\n",
            esi_r2, esi_r3, emp_share_esi, -r3_cov[convention == "esi_priority" & group == "UN", change_m], r3_full$ledger$net_change_B))

fwrite(rbind(r1_cov, r2_cov, r3_cov), file.path(out_dir, "t2_three_run_bridge.csv"))
fwrite(t2_ptc, file.path(out_dir, "t2_three_run_ptc_by_fpl.csv"))

# ---- T4: Silver loading (4-denominator audit: credit_eligible, credit_receiving, fixed_mask, all_mkt) ----
cat("[6] Running T4 (Silver loading, 4-denominator audit)...\n")
t4_counts_arm <- function(S, F, prm, sched, e, fac, band_lo, band_hi, fixed_masks = NULL) {
  d <- S$d; hu <- F$fam$hiu; mem <- F$fam$mem
  fv <- tier_factor(fac)
  s_in <- d$fpl_proj > band_lo & d$fpl_proj <= band_hi
  f_in <- hu$fpl_proj > band_lo & hu$fpl_proj <= band_hi
  mk_s <- paste0("m", metals)
  mk_f_all <- c(paste0("m", metals), paste0("SM1", metals), paste0("SM2", metals))

  # 1. Archived credit_eligible
  can_s <- d$ptc_base_elig %in% TRUE
  can_h <- hu$ptc_base_elig %in% TRUE | hu$elig_x1 %in% TRUE | hu$elig_x2 %in% TRUE
  ce <- (sum(d$wgt[s_in & can_s] * e$sP[s_in & can_s, mk_s]) +
         sum(F$tc$W$MKT[f_in & can_h, mk_f_all] * e$fP[f_in & can_h, mk_f_all])) / 1e6

  # 2. Dynamic credit_receiving by alternative (computed directly in THIS arm)
  s_used <- sapply(metals, function(t) pmin(e$sp$ptc, e$sp$gross[, t]) > 0)
  colnames(s_used) <- mk_s

  g_elig_m <- sweep(e$fp$gross1_elig[, mk_s, drop = FALSE], 2, unlist(fv[metals]), "*")
  f_used <- matrix(FALSE, nrow(hu), length(mk_f_all), dimnames = list(NULL, mk_f_all))
  for (j in 1:3) f_used[, mk_s[j]] <- pmin(e$fp$ptc, g_elig_m[, j]) > 0
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (j in 1:3) {
      alt <- paste0("SM", k, metals[j])
      f_used[, alt] <- pmin(ptc_k, e$fp$gross1_elig[, alt] * fv[[metals[j]]]) > 0
    }
  }

  # Household-receiving MKT enrollees (W$MKT) vs strictly member-eligible MKT enrollees (ptc_elig_m)
  W_mkt_strict <- matrix(0, nrow(hu), length(mk_f_all), dimnames = list(NULL, mk_f_all))
  for (alt in mk_f_all) {
    cv <- fm_member_cover(mem, alt)
    tp <- fm_member_type(alt, cv)
    is_elig_mkt <- (tp == "MKT") & (mem$ptc_elig_m %in% TRUE)
    if (any(is_elig_mkt)) {
      agg <- rowsum(mem$wgt[is_elig_mkt], mem$h[is_elig_mkt], reorder = FALSE)
      W_mkt_strict[as.integer(rownames(agg)), alt] <- agg[, 1L]
    }
  }

  cr_hh <- (sum((d$wgt[s_in] * e$sP[s_in, mk_s, drop = FALSE]) * s_used[s_in, , drop = FALSE]) +
            sum((F$tc$W$MKT[f_in, mk_f_all, drop = FALSE] * e$fP[f_in, mk_f_all, drop = FALSE]) * f_used[f_in, , drop = FALSE])) / 1e6
  cr_strict <- (sum((d$wgt[s_in] * e$sP[s_in, mk_s, drop = FALSE]) * s_used[s_in, , drop = FALSE]) +
                sum((W_mkt_strict[f_in, mk_f_all, drop = FALSE] * e$fP[f_in, mk_f_all, drop = FALSE]) * f_used[f_in, , drop = FALSE])) / 1e6

  # 3. Fixed qualification mask (if supplied from start arm; else equals cr_hh)
  fm_s <- if (is.null(fixed_masks)) s_used else fixed_masks$s_used
  fm_f <- if (is.null(fixed_masks)) f_used else fixed_masks$f_used
  cr_fixed <- (sum((d$wgt[s_in] * e$sP[s_in, mk_s, drop = FALSE]) * fm_s[s_in, , drop = FALSE]) +
               sum((F$tc$W$MKT[f_in, mk_f_all, drop = FALSE] * e$fP[f_in, mk_f_all, drop = FALSE]) * fm_f[f_in, , drop = FALSE])) / 1e6

  # 4. All Marketplace enrollees in FPL bin (matches CMS OEP County PUF un-cross-tabulated FPL bin)
  all_mkt <- (sum(d$wgt[s_in] * e$sP[s_in, mk_s]) + sum(F$tc$W$MKT[f_in, mk_f_all] * e$fP[f_in, mk_f_all])) / 1e6

  list(counts = c(credit_eligible = ce, credit_receiving_hh = cr_hh, credit_receiving_strict = cr_strict,
                  fixed_start_mask = cr_fixed, all_marketplace = all_mkt),
       masks = list(s_used = s_used, f_used = f_used))
}

t4_starts <- list(broad = c(B = 1.161, S = 1.014, G = 1.099), none = c(B = 1, S = 1 / 1.114, G = 1))
t4_bands  <- list(`250_300` = c(250, 300), `300_400` = c(300, 400), `250_400` = c(250, 400))
t4_study  <- list(
  broad = list(`250_300` = c(7.9, 3.5, 28.3, 10.5), `300_400` = c(16.5, 8.4, 38.9, 12.3), `250_400` = c(11.0, NA, NA, NA)),
  none  = list(`250_300` = c(7.6, 3.3, NA, NA),     `300_400` = c(14.0, 7.1, NA, NA),     `250_400` = c(NA, NA, NA, NA))
)

t4_rows <- rbindlist(lapply(names(t4_starts), function(k) {
  before_e <- eval_both(bc26$S, bc26$F, prm26, bc26$sched_base, t4_starts[[k]])
  after_e  <- bc26$base_eval
  m_bef <- market_detailed(bc26$S, bc26$F, before_e)
  m_aft <- market_detailed(bc26$S, bc26$F, after_e)

  # Enrollment definitions
  enr_dt <- rbindlist(lapply(names(t4_bands), function(bn) {
    lo <- t4_bands[[bn]][1]; hi <- t4_bands[[bn]][2]
    st <- t4_counts_arm(bc26$S, bc26$F, prm26, bc26$sched_base, before_e, t4_starts[[k]], lo, hi, NULL)
    en <- t4_counts_arm(bc26$S, bc26$F, prm26, bc26$sched_base, after_e,  c(B = 1, S = 1, G = 1), lo, hi, st$masks)
    ref <- t4_study[[k]][[bn]][1]; se <- t4_study[[k]][[bn]][2]
    rbindlist(lapply(names(st$counts), function(def) {
      x <- st$counts[[def]]; y <- en$counts[[def]]; pct <- 100 * (y / x - 1)
      data.table(case = paste0("2_silver_from_", k), band = bn, definition = def,
                 start_m = x, end_m = y, pct_change = pct,
                 border_ref = ref, border_se = se, signed_diff_pp = pct - ref,
                 all_county_ref = t4_study[[k]][[bn]][3], all_county_se = t4_study[[k]][[bn]][4])
    }))
  }))
  # Metal shares
  sh_ref <- c(bronze = 5.0, silver = -7.2, gold = 4.2)
  sh_se  <- c(bronze = 3.5, silver = 1.8, gold = 3.4)
  sh_dt <- rbindlist(lapply(c("bronze", "silver", "gold"), function(mn) {
    val <- m_aft[[mn]] - m_bef[[mn]]
    ref <- if (k == "broad") sh_ref[[mn]] else NA_real_
    se  <- if (k == "broad") sh_se[[mn]]  else NA_real_
    data.table(case = paste0("2_silver_from_", k), band = "all_mkt", definition = paste0("share_", mn),
               start_m = m_bef[[mn]], end_m = m_aft[[mn]], pct_change = val,
               border_ref = ref, border_se = se, signed_diff_pp = val - ref,
               all_county_ref = NA_real_, all_county_se = NA_real_)
  }))
  rbind(enr_dt, sh_dt)
}))
fwrite(t4_rows, file.path(out_dir, "t4_silver_loading_audit.csv"))
cat("    T4 broad 250-300% by definition:\n")
print(t4_rows[case == "2_silver_from_broad" & band == "250_300", .(definition, start_m, end_m, pct_change, border_ref, signed_diff_pp)])
cat("    T4 broad 300-400% by definition:\n")
print(t4_rows[case == "2_silver_from_broad" & band == "300_400", .(definition, start_m, end_m, pct_change, border_ref, signed_diff_pp)])

# ---- T5: Medicaid unwinding by FPL x ESI offer access -----------------------
cat("[7] Running T5 (Medicaid unwinding by FPL x ESI offer access)...\n")
repeal <- p3_end_expansion
cf_p26 <- repeal(copy(p26))
target_t5 <- p26[which(A_AGE >= 19 & A_AGE <= 64 & cov_medicaid_adj %in% 1 &
                       medicaid_chip_elig_hisim %in% TRUE &
                       !cf_p26$medicaid_chip_elig_hisim),
                 .(pid, wgt, fpl = pe_aca_magi_fpl_pct)]
ss_t5 <- build_scenario_state(bc26, elig_modifier = repeal)
e_t5  <- solve_premiums(ss_t5$S, ss_t5$F, prm26, bc26$sched_base, bc26$R0,
                        verbose = FALSE, base = bc26$base_eval, b0 = bc26$b0)

# Extract destinations + own_offer & family_offer_only flags
groups_t5 <- c("UN", "ESI", "MKT", "OFF", "MCD")
s_d <- ss_t5$S$d
s_dt <- data.table(pid = s_d$pid, UN = e_t5$sP[, "UN"], ESI = e_t5$sP[, "ESI"],
                   MKT = rowSums(e_t5$sP[, c("mB", "mS", "mG")]),
                   OFF = rowSums(e_t5$sP[, c("oB", "oS", "oG")]),
                   MCD = e_t5$sP[, "MCD"],
                   own_offer = as.logical(s_d$elig_esi %in% TRUE),
                   any_offer = as.logical(s_d$elig_esi %in% TRUE))
s_dt <- s_dt[pid %in% target_t5$pid]

m_t5 <- ss_t5$F$fam$mem[pid %in% target_t5$pid]
h_t5 <- ss_t5$F$fam$hiu
prob_f <- matrix(0, nrow(m_t5), length(groups_t5), dimnames = list(NULL, groups_t5))
for (a in fm_alts) {
  kind <- fm_member_type(a, fm_member_cover(m_t5, a))
  prob_f[cbind(seq_len(nrow(m_t5)), match(kind, groups_t5))] <-
    prob_f[cbind(seq_len(nrow(m_t5)), match(kind, groups_t5))] + e_t5$fP[m_t5$h, a]
}
f_dt <- as.data.table(prob_f)
f_dt[, `:=`(pid = m_t5$pid,
            own_offer = as.logical(m_t5$offer %in% TRUE),
            any_offer = as.logical(h_t5$offer1[m_t5$h] %in% TRUE | h_t5$offer2[m_t5$h] %in% TRUE))]

d_t5 <- merge(rbind(s_dt, f_dt), target_t5, by = "pid")
stopifnot(nrow(d_t5) > 0, !anyDuplicated(d_t5$pid), max(abs(rowSums(d_t5[, ..groups_t5]) - 1)) < 1e-9)
d_t5[, fpl_bin := fcase(fpl < 100, "lt100", fpl < 138, "100_lt138", fpl < 200, "138_lt200", default = "200plus")]
d_t5[, offer_grp := fcase(own_offer, "own_offer", any_offer & !own_offer, "family_offer_only", default = "no_esi_offer")]

t5_sum <- function(dt, fl, ol) {
  n_unw <- nrow(dt)
  den <- dt[, sum(wgt * (1 - MCD))]
  if (n_unw < 30L || den <= 0) {
    return(data.table(fpl_bin = fl, offer_access = ol, unweighted_N = n_unw, denom_m = den / 1e6,
                      UN_pct = NA_real_, ESI_pct = NA_real_, MKT_pct = NA_real_, OFF_pct = NA_real_,
                      status = "suppressed_N_lt_30"))
  }
  data.table(fpl_bin = fl, offer_access = ol, unweighted_N = n_unw, denom_m = den / 1e6,
             UN_pct  = dt[, 100 * sum(wgt * UN)  / den],
             ESI_pct = dt[, 100 * sum(wgt * ESI) / den],
             MKT_pct = dt[, 100 * sum(wgt * MKT) / den],
             OFF_pct = dt[, 100 * sum(wgt * OFF) / den],
             status  = "reported_diagnostic")
}

t5_cells <- list(t5_sum(d_t5, "all", "all"))
for (ol in c("own_offer", "family_offer_only", "no_esi_offer")) t5_cells[[length(t5_cells) + 1L]] <- t5_sum(d_t5[offer_grp == ol], "all", ol)
t5_cells[[length(t5_cells) + 1L]] <- t5_sum(d_t5[any_offer == TRUE], "all", "any_esi_offer")
for (fl in c("lt100", "100_lt138", "138_lt200", "200plus")) {
  t5_cells[[length(t5_cells) + 1L]] <- t5_sum(d_t5[fpl_bin == fl], fl, "all")
  t5_cells[[length(t5_cells) + 1L]] <- t5_sum(d_t5[fpl_bin == fl & any_offer == TRUE], fl, "any_esi_offer")
  t5_cells[[length(t5_cells) + 1L]] <- t5_sum(d_t5[fpl_bin == fl & any_offer == FALSE], fl, "no_esi_offer")
}
t5_tbl <- rbindlist(t5_cells)
fwrite(t5_tbl, file.path(out_dir, "t5_medicaid_destinations.csv"))
cat("    T5 overall & by ESI offer access:\n")
print(t5_tbl[fpl_bin == "all"])

# ---- T6A-C: Literature checks (reusing exact literature_checks.R logic) -----
cat("[8] Running T6A, T6B, T6C (literature checks on frozen v0.4.4)...\n")
S <- bc26$S; F <- bc26$F; base <- bc26$base_eval
s <- S$d; m <- F$fam$mem; h <- F$fam$hiu

# T6A: Tebaldi Table 3 row 4
has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
hc <- F$fam$held_constant
if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]
bins <- function(age, w, keep) vapply(seq_len(nrow(LIT_TB)), function(i) w * keep * (age >= LIT_TB$start[i] & age <= LIT_TB$end[i]), numeric(length(age)))
silver_f <- intersect(c("mS", grep("^SM[12]S$", fm_alts, value = TRUE)), colnames(base$fP))
member_silver <- vapply(silver_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
sw <- bins(s$A_AGE, s$wgt, us); fw0 <- bins(m$A_AGE, m$wgt, uf)
fw <- lapply(seq_along(silver_f), function(j) rowsum(fw0 * member_silver[, j], m$h, reorder = FALSE))
silver_enrolled <- function(e) colSums(sw * e$sP[, "mS"]) + Reduce(`+`, lapply(seq_along(silver_f), function(j) colSums(fw[[j]] * e$fP[, silver_f[j]])))
sA <- cm_availability(s, prm26, base$sp)
fA <- fm_availability(F$fam, prm26, base$fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
if (isTRUE(prm26$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
fA <- fm_pub_dominance(fA, F, prm26)
s_charge <- base$sp$C * 0; s_charge[, "mS"] <- 0.01 * base$sp$C[, "mS"]
f_charge <- base$fp$C * 0
if ("mS" %in% colnames(f_charge)) f_charge[, "mS"] <- 0.01 * pmax(base$fp$C[, "mS"], 0)
for (k in 1:2) {
  sm <- paste0("SM", k, "S"); sk <- paste0("S", k)
  f_charge[, sm] <- 0.01 * pmax(base$fp$C[, sm] - base$fp$C[, sk], 0)
}
after_t6a <- lit_choice_after_charge(S, F, prm26, base, sA, fA, s_charge, f_charge)
b0_t6a <- silver_enrolled(base); b1_t6a <- silver_enrolled(after_t6a)
t6a_dt <- data.table(
  check = "T6A",
  bin = LIT_TB$moment,
  tebaldi = c(-2.356, -2.478, -2.113, -2.272, -1.887, -1.732, -1.492),
  se = c(0.074, 0.081, 0.059, 0.060, 0.047, 0.033, 0.026),
  prompt = 100 * (b1_t6a / b0_t6a - 1),
  base_silver = b0_t6a
)
t6a_dt[, `:=`(gap_pp = prompt - tebaldi, z = (prompt - tebaldi) / se)]
yw <- t6a_dt$base_silver
t6a_yo_teb <- weighted.mean(t6a_dt$tebaldi[1:2], yw[1:2]) / weighted.mean(t6a_dt$tebaldi[6:7], yw[6:7])
t6a_yo_pr  <- weighted.mean(t6a_dt$prompt[1:2], yw[1:2])  / weighted.mean(t6a_dt$prompt[6:7], yw[6:7])

# T6B: Worker ESI take-up elasticity
s_ch_b <- base$sp$C * 0; s_ch_b[, "ESI"] <- 0.1 * base$sp$C[, "ESI"]
after_t6b <- lit_choice_after_charge(S, F, prm26, base, sA, fA, s_ch_b, 0.1 * lit_esi_f_cost(base$fp))
enr_esi <- function(e) {
  fam_e <- vapply(1:2, function(k) {
    w <- m$wgt[match(h[[paste0("pid", k)]], m$pid)]
    w[!h[[paste0("offer", k)]]] <- 0
    sum(w * rowSums(e$fP[, eo_alts_offer[[k]], drop = FALSE]))
  }, numeric(1))
  sum(s$wgt * e$sP[, "ESI"]) + sum(fam_e)
}
t6b_val <- (enr_esi(after_t6b) / enr_esi(base) - 1) / 0.1

# T6C: Child Medicaid/CHIP crowd-out
child_dest <- function(S_, F_, e_, pids) {
  singles <- which(S_$d$pid %in% pids)
  mm <- F_$fam$mem[pid %in% pids]
  cats <- c("MCD", "ESI", "MKT", "OFF", "UN")
  sc <- cbind(e_$sP[, c("MCD", "ESI")], MKT = rowSums(e_$sP[, lit_market_s]),
              OFF = rowSums(e_$sP[, c("oB", "oS", "oG")]), UN = e_$sP[, "UN"])
  tot <- c(colSums(sc[singles, , drop = FALSE] * S_$d$wgt[singles]), DUAL = 0)
  for (a in fm_alts) {
    cv <- fm_member_cover(mm, a); tp <- fm_member_type(a, cv); w <- mm$wgt * e_$fP[mm$h, a]
    for (ct in cats) tot[ct] <- tot[ct] + sum(w[tp == ct | (ct == "MCD" & cv == "D")])
    tot["DUAL"] <- tot["DUAL"] + sum(w[cv == "D"])
  }
  tot
}
limits <- fread("choice_model/data/child_income_limits_2026.csv")
ix <- match(p26$GESTFIPS, limits$fips); ag <- p26$A_AGE
thr <- pmax(limits$chip[ix], ifelse(ag == 0, limits$infant[ix], ifelse(ag < 6, limits$young_child[ix], limits$older_child[ix])))
kids <- p26[which(ag < 19 & PRCITSHP %in% 1:4 & !medicaid_chip_elig_hisim & pe_medicaid_income_level > thr & pe_medicaid_income_level <= thr + 1), pid]
ss_t6c <- build_scenario_state(bc26, elig_modifier = function(p) {
  p[pid %in% kids, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]; p
})
e_t6c <- eval_both(ss_t6c$S, ss_t6c$F, prm26, bc26$sched_base, 1)
t6c_chg <- child_dest(ss_t6c$S, ss_t6c$F, e_t6c, kids) - child_dest(S, F, base, kids)
stopifnot(abs(sum(t6c_chg[names(t6c_chg) != "DUAL"]) - t6c_chg[["DUAL"]]) < 1e-5)
t6c_val <- -sum(t6c_chg[c("ESI", "MKT", "OFF")]) / t6c_chg[["MCD"]]

t6_summary <- rbind(
  t6a_dt[, .(test_id = "T6A", metric = bin, prediction = prompt, comparison_value = tebaldi, signed_diff = gap_pp, se = se, z_or_note = sprintf("z=%.2f", z))],
  data.table(test_id = c("T6A", "T6B", "T6C"),
             metric = c("young_old_ratio", "worker_esi_takeup_elasticity", "child_chip_crowdout_ratio"),
             prediction = c(t6a_yo_pr, t6b_val, t6c_val),
             comparison_value = c(t6a_yo_teb, NA_real_, NA_real_),
             signed_diff = c(t6a_yo_pr - t6a_yo_teb, NA_real_, NA_real_),
             se = NA_real_,
             z_or_note = c("Weighted 26-37 / 56-64 ratio", "Band [-0.10, -0.03] (Cutler 2002 et al.)", "Band [0.25, 0.55] (Dubay-Kenney; Gruber-Simon)"))
)
fwrite(t6_summary, file.path(out_dir, "t6_literature_audit.csv"))
fwrite(data.table(coverage = names(t6c_chg), change_people = as.numeric(t6c_chg)), file.path(out_dir, "t6c_child_destinations.csv"))

# =============================================================================
# PART 3: T3 (ARPA 2019-2023 evidence table from CMS annual + monthly CSVs)
# =============================================================================
cat("[9] Building T3 (ARPA 2019-2023 national & state-by-platform evidence table)...\n")
ann <- fread(req_files[["cms_ann"]])
mon <- fread(req_files[["cms_mon"]])

# National 2019-2023 table
ann_nat <- ann[State == "Total" & Platform == "All" & Year %in% 2019:2023,
               .(year = Year, annual_avg_paid = as.numeric(Effectuated_Enr),
                 aptc_enr = as.numeric(APTC_Enr), pct_aptc = as.numeric(Pct_APTC_Enr),
                 csr_enr = as.numeric(CSR_Enr), pct_csr = as.numeric(Pct_CSR_Enr),
                 avg_gross_prm = as.numeric(Avg_Prm), avg_aptc = as.numeric(Avg_APTC),
                 avg_net_prm = as.numeric(Avg_Prm_Aft_APTC))]
mon_nat <- dcast(mon[State == "Total" & Platform == "All" & Year %in% 2019:2023 & Month %in% c("February", "March", "October", "December")],
                 Year ~ Month, value.var = "Effectuated_Enr")
stopifnot(nrow(ann_nat) == 5L, nrow(mon_nat) == 5L)
setnames(mon_nat, "Year", "year")
t3_nat <- merge(ann_nat, mon_nat, by = "year")[order(year)]
t3_nat[, yoy_annual_pct := c(NA_real_, 100 * diff(annual_avg_paid) / head(annual_avg_paid, -1))]
fwrite(t3_nat, file.path(out_dir, "t3_arpa_evidence_national.csv"))

# State-by-platform 2019-2023 table with platform-switcher flags
ann_st <- ann[State != "Total" & Year %in% 2019:2023,
              .(state = State, year = Year, platform = Platform,
                annual_avg_paid = as.numeric(Effectuated_Enr),
                aptc_enr = as.numeric(APTC_Enr), avg_gross_prm = as.numeric(Avg_Prm),
                avg_net_prm = as.numeric(Avg_Prm_Aft_APTC))]
sw_flag <- ann_st[, .(n_platforms = uniqueN(platform), platforms_2019_2023 = paste(unique(platform), collapse = "->")), by = state]
ann_st <- merge(ann_st, sw_flag, by = "state")
ann_st[, platform_switcher := n_platforms > 1L]
fwrite(ann_st[order(state, year)], file.path(out_dir, "t3_arpa_evidence_state_platform.csv"))

# =============================================================================
# PART 4: Assemble master official Stage 2A scorecard (shared Result schema)
# =============================================================================
cat("[10] Assembling official master scorecard (results/v05/scorecard.csv)...\n")
t1a_m <- function(mn) t1a_tbl[scope == "national" & metric == mn, change]
t4_m  <- function(cs, bn, df) t4_rows[case == cs & band == bn & definition == df, pct_change]
cmd_str <- "OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_official_scorecard.R"

# Grade T4 250-300% on broad loading (note: CMS OEP county audit verified Drake et al. uses all FPL-bin OEP selections)
grade_t4_250 <- function(val) {
  d <- abs(val - 7.9)
  if (d <= 4.0) "strong" else if (d <= 7.0) "reasonable" else "material miss"
}

scorecard <- rbindlist(list(
  data.table(
    test_id = "T1A", metric = "June MKT+OFF (% change, 2025->2026)",
    prediction = round(t1a_m("individual_market"), 3), comparison_value = -18.0,
    signed_diff = round(t1a_m("individual_market") - (-18.0), 3),
    uncertainty_or_sensitivity = "Ref range -18.7% to -12.7% (adding back up to 1.5M CMS removals); archived band [-22%, -10%]",
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv)",
    historical_grade = "weak pass ([-22%, -10%])",
    comparability = "partially comparable",
    assessment_05 = "partially comparable / diagnostic (weak historical pass; 2.8 to 8.8 pp beyond -18.7% to -12.7% range)",
    exclusions_and_support = "Modeled <65 (18.10M MKT+OFF base; raw 2025 CPS weights, no Medicaid adjust)",
    limitations = "Confounded by up to 1.5M CMS program-integrity removals, OBBBA sec. 71302, state backfills, age mismatch, static equilibrium vs June snapshot",
    affected_claims = "Permanent & temporary ePTC coverage/cost; demand level across incomes",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str,
    amendments = "Dec 11, 2026 pov_guideline_year Addendum 1 preserved separately"
  ),
  data.table(
    test_id = "T1A", metric = "Feb paid MKT (% change, 2025->2026)",
    prediction = round(t1a_m("marketplace"), 3), comparison_value = -11.974,
    signed_diff = round(t1a_m("marketplace") - (-11.974), 3),
    uncertainty_or_sensitivity = "CMS Monthly Effectuated 21,776,626 to 19,169,147 (-11.97%; archived rounded -11.93%)",
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv)",
    historical_grade = "diagnostic",
    comparability = "partially comparable",
    assessment_05 = "material diagnostic discrepancy (-11.1 pp gap; exceeds 10 pp pre-registered <=400% diagnostic trigger)",
    exclusions_and_support = "Modeled <65 MKT (16.90M base vs 21.78M CMS all-age paid; full 8-step bridge documented)",
    limitations = "Feb snapshot precedes grace-period attrition and full-year churn; PROMPT has zero auto-renewal inertia",
    affected_claims = "First-year vs steady-state ePTC response; <=400% demand attenuation trigger",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T1A", metric = "<=400% FPL MKT (% change, 2025->2026)",
    prediction = round(t1a_m("mkt_le400"), 3), comparison_value = -3.618,
    signed_diff = round(t1a_m("mkt_le400") - (-3.618), 3),
    uncertainty_or_sensitivity = "OEP selections -3.62%; rough 1.543M paid-shortfall allocation gives -10.7% to -11.5%; post-result flag cutoff -17%",
    prior_exposure = "Previously seen (Stage 1 / v0.4.4 protocol)",
    historical_grade = "diagnostic",
    comparability = "partially comparable",
    assessment_05 = "material diagnostic discrepancy (-21.8% exceeds -17% post-result cutoff; triggers Stage 3 <=400% review)",
    exclusions_and_support = "Modeled <65 <=400% FPL (14.46M base; <100% N=104 kept in total, subgroup withheld)",
    limitations = "OEP income counts are plan selections (not paid), plus auto-renewal inertia and +18.2% FPL_OTHR shift",
    affected_claims = "Below-400% ePTC demand response and federal PTC outlays",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T1A", metric = ">400% FPL MKT (% change, 2025->2026)",
    prediction = round(t1a_m("mkt_gt400"), 3), comparison_value = -34.671,
    signed_diff = round(t1a_m("mkt_gt400") - (-34.671), 3),
    uncertainty_or_sensitivity = "Known-income OEP -34.67% vs incl. FPL_OTHR -15.73% (brackets PROMPT -30.9%); MKT+OFF -25.67%",
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv)",
    historical_grade = "fail ([-55%, -35%])",
    comparability = "partially comparable",
    assessment_05 = "partially comparable / diagnostic (sits between -34.67% known and -15.73% incl. FPL_OTHR; direction ambiguous)",
    exclusions_and_support = "Modeled <65 >400% FPL (2.44M MKT base; unweighted observed N=1,045)",
    limitations = "FPL_OTHR rose +18.22% in 2026 OEP; selections are not paid enrollment; off-exchange substitution unmeasured in OEP",
    affected_claims = "Above-400% cliff response (beta_fpl_hi=400 clamp & eta sensitivity)",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T1B", metric = "T1B-1..4 Conditional observed 2026 prices: MKT+OFF & MKT (% change, all 51)",
    prediction = round(t1b_rows[arm == "T1B_3_obs_rat" & scope == "all_51" & metric == "individual_market", value], 3),
    comparison_value = -18.0,
    signed_diff = round(t1b_rows[arm == "T1B_3_obs_rat" & scope == "all_51" & metric == "individual_market", value] - (-18.0), 3),
    uncertainty_or_sensitivity = sprintf("MKT+OFF: T1A=%.2f%% -> T1B-1=%.2f%% -> T1B-2=%.2f%% -> T1B-3=%.2f%% -> T1B-4=%.2f%% (KFF51=%.2f%%, CPI-H1=%.2f%%); MKT T1B-3=%.2f%% (30-CMS MKT=%.2f%%)",
      t1b_rows[arm == "T1A_endog"      & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_1_nat_lvl"  & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_2_st_bench" & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_3_obs_rat"  & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_4_py26_des" & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_sens_kff51" & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_sens_cpiH1" & scope == "all_51" & metric == "individual_market", value],
      t1b_rows[arm == "T1B_3_obs_rat"  & scope == "all_51" & metric == "marketplace", value],
      t1b_rows[arm == "T1B_3_obs_rat"  & scope == "matched_30_cms" & metric == "marketplace", value]),
    prior_exposure = "New simulation (2026 outcomes already known)",
    historical_grade = "none (new in 0.5)",
    comparability = "conditional_price_diagnostic",
    assessment_05 = "ungraded conditional diagnostic (isolates observed 2026 price proxy shift vs T1A solved premiums)",
    exclusions_and_support = "30 matched CMS PUF states (zero enrollment weights) + 21 KFF states (unconfirmed county weight year); separate 30-CMS subset reported",
    limitations = "Observed 2026 quotes bundle medical inflation, risk margins, and non-ePTC shocks; 2024 incomes/guidelines held fixed",
    affected_claims = "Separates endogenous risk-pool pricing from household demand response",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T2", metric = "Three-run bridge: 2025 rev fixed -> 2026 fixed -> 2026 full (insured / ESI / PTC)",
    prediction = round(-r3_cov[convention == "esi_priority" & group == "UN", change_m], 3),
    comparison_value = NA_real_, signed_diff = NA_real_,
    uncertainty_or_sensitivity = sprintf("Insured: R1=+%.2fM, R2=+%.2fM, R3=+%.2fM | ESI: R1=%.2fM, R2=%.2fM, R3=%.2fM (emp offer share %.1f%%) | Gross PTC: R1=$%.1fB (25$) / $%.1fB (26$), R2=$%.1fB, R3=$%.1fB",
      -r1_cov[convention == "esi_priority" & group == "UN", change_m],
      -r2_cov[convention == "esi_priority" & group == "UN", change_m],
      -r3_cov[convention == "esi_priority" & group == "UN", change_m],
      r1_cov[convention == "esi_priority" & group == "ESI", change_m],
      esi_r2, esi_r3, emp_share_esi,
      t2_ptc[run == "Run1_2025_rev_fixed" & fpl_def == "fpl" & units == "2025_USD_B" & band == "total", change_ptc_b],
      t2_ptc[run == "Run1_2025_rev_fixed" & fpl_def == "fpl" & units == "2026_CPIU_USD_B" & band == "total", change_ptc_b],
      t2_ptc[run == "Run2_2026_ext_fixed" & fpl_def == "fpl" & band == "total", change_ptc_b],
      t2_ptc[run == "Run3_2026_ext_full"  & fpl_def == "fpl" & band == "total", change_ptc_b]),
    prior_exposure = "Runs 1 & 3 previously seen; Run 2 previously explored",
    historical_grade = "none (bridge diagnostic)",
    comparability = "bridge_diagnostic",
    assessment_05 = "ungraded structural bridge (zero-sum accounting verified under esi_priority & any_source; no 0.5 test validates Run 3 - Run 2)",
    exclusions_and_support = "Run 1 on 2025 raw CPS base; Runs 2-3 on 2026 CBO-weighted v6 base",
    limitations = "Historical expiration evidence applies directly to Run 1 only; employer offer response (Run 3 - Run 2) has no historical test",
    affected_claims = "Permanent ePTC 2026 headline (+3.07M insured, +$42.1B net cost, -3.73M ESI)",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T3", metric = "ARPA 2021-22 introduction (infeasible simulation + CMS paid evidence table)",
    prediction = NA_real_, comparison_value = round(t3_nat[year == 2022, yoy_annual_pct], 2), signed_diff = NA_real_,
    uncertainty_or_sensitivity = sprintf("CMS annual avg paid: 2019=%.2fM, 2020=%.2fM (+%.1f%%), 2021=%.2fM (+%.1f%%), 2022=%.2fM (+%.1f%%), 2023=%.2fM (+%.1f%%)",
      t3_nat[year==2019, annual_avg_paid]/1e6, t3_nat[year==2020, annual_avg_paid]/1e6, t3_nat[year==2020, yoy_annual_pct],
      t3_nat[year==2021, annual_avg_paid]/1e6, t3_nat[year==2021, yoy_annual_pct],
      t3_nat[year==2022, annual_avg_paid]/1e6, t3_nat[year==2022, yoy_annual_pct],
      t3_nat[year==2023, annual_avg_paid]/1e6, t3_nat[year==2023, yoy_annual_pct]),
    prior_exposure = "External CMS totals inspected in Stage 1",
    historical_grade = "none",
    comparability = "unavailable",
    assessment_05 = "infeasible (simulation omitted; verified 2019-2023 national & state/platform CMS paid evidence tables delivered)",
    exclusions_and_support = "All-age CMS Marketplace effectuated universe; no local paid-by-income series",
    limitations = "Missing 2021 ASEC, 2020-21 OEP/Exchange PUFs, PE 2021 builder, pandemic confounders (FFCRC Medicaid freeze, UI 133% rule, midyear SEP)",
    affected_claims = "Marks ARPA credit rollout as unvalidated in 0.5",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T4", metric = "Silver loading (broad -> 2026): 250-300% FPL (% change)",
    prediction = round(t4_m("2_silver_from_broad", "250_300", "credit_receiving_hh"), 3),
    comparison_value = 7.9,
    signed_diff = round(t4_m("2_silver_from_broad", "250_300", "credit_receiving_hh") - 7.9, 3),
    uncertainty_or_sensitivity = sprintf("4-denom audit: credit_elig=%.2f%%, credit_rec_hh=%.2f%%, credit_rec_strict=%.2f%%, fixed_mask=%.2f%%, all_mkt=%.2f%% | Border +7.9%% (SE 3.5); All-cty +28.3%% (SE 10.5)",
      t4_m("2_silver_from_broad", "250_300", "credit_eligible"),
      t4_m("2_silver_from_broad", "250_300", "credit_receiving_hh"),
      t4_m("2_silver_from_broad", "250_300", "credit_receiving_strict"),
      t4_m("2_silver_from_broad", "250_300", "fixed_start_mask"),
      t4_m("2_silver_from_broad", "250_300", "all_marketplace")),
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv; Dec 10 flawed +52.35% & Dec 25 corrected +23.7% preserved)",
    historical_grade = "fail (joint broad test: 23.7% outside [0.9%, 14.9%])",
    comparability = "partially comparable",
    assessment_05 = sprintf("partially comparable / diagnostic (Drake et al. CMS OEP county file counts all FPL-bin selections, not APTC cross-tab; every denominator gives %s vs +7.9%% [SE 3.5] -> triggers Stage 3 <=400%% review)",
      grade_t4_250(t4_m("2_silver_from_broad", "250_300", "credit_receiving_hh"))),
    exclusions_and_support = "2026 base modeled <65 in (250, 300] fpl_proj; fixed offers & exogenous prices",
    limitations = "Transported 2015-21 12-state HC.gov border-county estimate onto national 2026 base; CMS OEP county file does not cross-tabulate APTC by income",
    affected_claims = "250-300% FPL price elasticity & silver-loading response",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str,
    amendments = "Preserves Dec 10 flawed +52.35% run and Dec 25 broad-loading correction separately"
  ),
  data.table(
    test_id = "T4", metric = "Silver loading (broad -> 2026): 300-400% FPL (% change)",
    prediction = round(t4_m("2_silver_from_broad", "300_400", "credit_receiving_hh"), 3),
    comparison_value = 16.5,
    signed_diff = round(t4_m("2_silver_from_broad", "300_400", "credit_receiving_hh") - 16.5, 3),
    uncertainty_or_sensitivity = sprintf("4-denom audit: credit_elig=%.2f%%, credit_rec_hh=%.2f%%, credit_rec_strict=%.2f%%, fixed_mask=%.2f%%, all_mkt=%.2f%% | Border +16.5%% (SE 8.4, 95%% CI [-0.3%%, 33.3%%]); All-cty +38.9%% (SE 12.3)",
      t4_m("2_silver_from_broad", "300_400", "credit_eligible"),
      t4_m("2_silver_from_broad", "300_400", "credit_receiving_hh"),
      t4_m("2_silver_from_broad", "300_400", "credit_receiving_strict"),
      t4_m("2_silver_from_broad", "300_400", "fixed_start_mask"),
      t4_m("2_silver_from_broad", "300_400", "all_marketplace")),
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv)",
    historical_grade = "pass inside joint fail (27.0% inside [-0.3%, 33.3%])",
    comparability = "inconclusive",
    assessment_05 = "inconclusive (SE 8.4 pp gives 33.6 pp wide CI; excluded from earning strong/reasonable)",
    exclusions_and_support = "2026 base modeled <65 in (300, 400] fpl_proj; fixed offers & exogenous prices",
    limitations = "Wide border-county CI [-0.3%, 33.3%]; dropping WV moves Drake et al. estimate from 16.5% to 6.2%",
    affected_claims = "300-400% FPL price elasticity & silver-loading response",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T5", metric = "Medicaid loss conditional destinations (UN / ESI / MKT / OFF %)",
    prediction = round(t5_tbl[fpl_bin == "all" & offer_access == "all", UN_pct], 2),
    comparison_value = round(100 * 23 / 53, 2),
    signed_diff = round(t5_tbl[fpl_bin == "all" & offer_access == "all", UN_pct] - 100 * 23 / 53, 2),
    uncertainty_or_sensitivity = sprintf("All losers (%.2fM): UN=%.1f%%, ESI=%.1f%%, MKT=%.1f%%, OFF=%.1f%% | Any ESI offer (%.2fM): UN=%.1f%%, ESI=%.1f%%, MKT=%.1f%% | No ESI offer (%.2fM): UN=%.1f%%, ESI=%.1f%%, MKT=%.1f%% | KFF: UN=43.4%%, ESI=30.2%%, MKT=15.1%%",
      t5_tbl[fpl_bin=="all"&offer_access=="all", denom_m], t5_tbl[fpl_bin=="all"&offer_access=="all", UN_pct], t5_tbl[fpl_bin=="all"&offer_access=="all", ESI_pct], t5_tbl[fpl_bin=="all"&offer_access=="all", MKT_pct], t5_tbl[fpl_bin=="all"&offer_access=="all", OFF_pct],
      t5_tbl[fpl_bin=="all"&offer_access=="any_esi_offer", denom_m], t5_tbl[fpl_bin=="all"&offer_access=="any_esi_offer", UN_pct], t5_tbl[fpl_bin=="all"&offer_access=="any_esi_offer", ESI_pct], t5_tbl[fpl_bin=="all"&offer_access=="any_esi_offer", MKT_pct],
      t5_tbl[fpl_bin=="all"&offer_access=="no_esi_offer", denom_m], t5_tbl[fpl_bin=="all"&offer_access=="no_esi_offer", UN_pct], t5_tbl[fpl_bin=="all"&offer_access=="no_esi_offer", ESI_pct], t5_tbl[fpl_bin=="all"&offer_access=="no_esi_offer", MKT_pct]),
    prior_exposure = "Previously seen (v0.4.4 backcasts.csv)",
    historical_grade = "ungraded_pending_KFF_conditional_CI",
    comparability = "not comparable",
    assessment_05 = "not comparable / diagnostic (expansion repeal puts 62% below 100% FPL with no job/income shift, unlike 2023-24 unwinding)",
    exclusions_and_support = "Adults 19-64 losing Medicaid under p3_end_expansion; cells with unweighted N<30 suppressed",
    limitations = "Wrong counterfactual relative to KFF 2024 unwinding survey; documents ESI-offer access sensitivity for Medicaid policy scores",
    affected_claims = "Medicaid work-requirement & expansion-repeal destination shares (draft policies)",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T6A", metric = "Tebaldi (2025) Table 3 row 4: +1% all-Silver net premium (7 age bins & Y/O ratio)",
    prediction = round(t6a_yo_pr, 3), comparison_value = round(t6a_yo_teb, 3),
    signed_diff = round(t6a_yo_pr - t6a_yo_teb, 3),
    uncertainty_or_sensitivity = sprintf("7 bins PROMPT %.2f%% to %.2f%% vs Tebaldi -2.48%% to -1.49%% (gaps +0.76 to +1.30 pp, z=12.8 to 38.7); Y/O ratio %.2f vs %.2f",
      min(t6a_dt$prompt), max(t6a_dt$prompt), t6a_yo_pr, t6a_yo_teb),
    prior_exposure = "Previously seen (v0.3/v0.3.5); adjacent to fitted Table 3 row 3 & S2/S3",
    historical_grade = "honest miss (magnitude shortfall)",
    comparability = "partially comparable",
    assessment_05 = "partially comparable / diagnostic (structural magnitude shortfall across all 7 age bins; steeper young/old tilt)",
    exclusions_and_support = "Exact Tebaldi universe (26-64, 138-400% FPL, ptc>0, no dependents)",
    limitations = "Single aggregate Silver plan + eta interaction dampens cross-tier response (documented 0.6 priority)",
    affected_claims = "Metal-tier switching under silver loading & subsidy changes",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T6B", metric = "Worker ESI take-up elasticity (+10% after-tax worker contribution, offers fixed)",
    prediction = round(t6b_val, 4), comparison_value = -0.065,
    signed_diff = round(t6b_val - (-0.065), 4),
    uncertainty_or_sensitivity = "Inherited consensus band [-0.10, -0.03] (Cutler 2002 et al.); v0.3 was -0.0865, v0.4.4 is -0.1059 (0.0059 beyond -0.10)",
    prior_exposure = "Previously seen (v0.3: -0.0865); independent of calibration",
    historical_grade = "pass in v0.3 (-0.0865); v0.4.4 drifted to -0.1059",
    comparability = "partially comparable",
    assessment_05 = "partially comparable / diagnostic (v0.4.4 sits 0.0059 outside [-0.10, -0.03]; own-offer vs any-ESI literature definitions differ across studies)",
    exclusions_and_support = "Modeled <65 offer holders (singles + family offer1/offer2)",
    limitations = "Composite consensus range combines differing worker-contribution definitions (Cutler 2002, Chernew et al.); flag drift from v0.3",
    affected_claims = "Voluntary ESI worker declines when outside options improve",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T6C", metric = "Child Medicaid/CHIP private-coverage crowd-out (+100 pp FPL limit)",
    prediction = round(t6c_val, 4), comparison_value = 0.40,
    signed_diff = round(t6c_val - 0.40, 4),
    uncertainty_or_sensitivity = sprintf("Inherited band [0.25, 0.55] (Dubay-Kenney 2009; Gruber-Simon 2008); v0.4.4=%.4f (dMCD=+%.3fM, dESI=%.3fM, dMKT=%.3fM, dOFF=%.3fM, dUN=%.3fM, dDUAL=+%.3fM)",
      t6c_val, t6c_chg[["MCD"]]/1e6, t6c_chg[["ESI"]]/1e6, t6c_chg[["MKT"]]/1e6, t6c_chg[["OFF"]]/1e6, t6c_chg[["UN"]]/1e6, t6c_chg[["DUAL"]]/1e6),
    prior_exposure = "Previously seen (v0.3: 0.528); independent of behavioral fit",
    historical_grade = "pass ([0.25, 0.55])",
    comparability = "partially comparable",
    assessment_05 = "partially comparable / diagnostic (inside [0.25, 0.55] near upper edge; uniform +100 pp shock differs from 1990s-2000s SCHIP expansions)",
    exclusions_and_support = "Citizen children <19 newly eligible under +100 pp FPL shift",
    limitations = "Dual ESI+MCD accounting differs across empirical crowd-out papers; partial equilibrium (offers/premiums fixed)",
    affected_claims = "Child Medicaid/CHIP expansion & MediKids crowd-out (draft policies)",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  ),
  data.table(
    test_id = "T7", metric = "Frozen prospective 2027 forecasts (D81, 3 SHA-256 hashes)",
    prediction = 3, comparison_value = 3, signed_diff = 0,
    uncertainty_or_sensitivity = "All 3 files (addendum1, original, retired A) match frozen Dec 11, 2026 SHA-256 hashes bit-for-bit",
    prior_exposure = "Prospective blind (outcomes not yet observed)",
    historical_grade = "frozen_awaiting_2027_data",
    comparability = "prospective_blind",
    assessment_05 = "verified untouched (awaiting 2027 CMS & KFF outcome releases)",
    exclusions_and_support = "results/forecasts_2027/{prospective_2027_forecasts_addendum1,prospective_2027_forecasts,prospective_2027_forecasts_A}.csv",
    limitations = "Cannot be graded until 2027 enrollment and premium data are released",
    affected_claims = "Future prospective out-of-sample test of v0.4.4",
    input_hashes_verified = "TRUE", reproducible_command = cmd_str, amendments = "None"
  )
))

fwrite(scorecard, file.path(out_dir, "scorecard.csv"))
fwrite(hash_check, file.path(out_dir, "v05_input_hashes.csv"))

elapsed <- proc.time()[["elapsed"]] - t_start
cat(sprintf("\n=== Official Stage 2A scorecard complete in %.1f seconds ===\n", elapsed))
print(scorecard[, .(test_id, metric, prediction, comparison_value, signed_diff, comparability, assessment_05)])
