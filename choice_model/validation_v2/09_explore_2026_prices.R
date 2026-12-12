# EXPLORATORY (D74): not preregistered; never used to change parameters. Locked config, no model code edited.
# Question (cause C2/"iv", raised by the peer read of 08): the graded Backcast 1 holds 2025 gross premiums and tier
# ratios (plus the model's own 8.8% feedback). In 2026 benchmarks actually rose about 26% and tier ratios moved, which
# raises credits for subsidized buyers and makes bronze (and some gold) cheaper net of the credit. OEP selections show
# bronze +26%, silver -28%, gold +24%. Does pricing the 2026 statutory arm at real 2026 gross premiums reproduce the
# tier shift and close the individual-market miss?
# Arms, all on the 2025 calibrated base (enhanced credits, 2025 prices), gross premiums at factor 1 (no model feedback,
# because observed 2026 prices already include insurers' response):
#   A. statutory credits, 2025 prices   (= the "frozen" arm of 08)
#   B. enhanced credits, 2026 prices    (price growth alone)
#   C. statutory credits, 2026 prices   (the 2026 world)
# 2026 prices: bench_own (singles) and base21 (families) times the state's benchmark growth, the same rescaling
# proj_build() uses (R/13_projection.R:198); tier ratios from choice_model/data/exchange_py2026_state_tiers.csv.
# Benchmark growth: age-21 state mean benchmark PY2026 / PY2025 from the Exchange PUF for HealthCare.gov states;
# states without both years (21 SBE states plus IL, which left HealthCare.gov for 2026) get KFF's +17% for
# state-based Marketplaces (KFF quick take, October 2025: HealthCare.gov about +30%, SBM +17%, all +26%).
# Plan designs (deductibles, MOOP) stay at 2025: changing them needs new plan moments (a model rebuild). Flagged.
# Stop rule (peer read): if arm C reproduces the sign of observed bronze and gold growth AND its individual-market change
# is within 3 pp of KFF's -18% (i.e. -21% or smaller in magnitude), mark (iv) ruled in and close. If the tiers still
# collapse or the change stays beyond -23%, mark (iv) ruled out; the next step would be a theta map (separate
# stop rule). In between: partial, report the share of the gap closed.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/09_explore_2026_prices.R [--overwrite]
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
overwrite <- "--overwrite" %in% args
stopifnot(all(args %in% "--overwrite"))
t_start <- Sys.time()

out_files <- file.path("results/validation_v2/exploratory", paste0("prices_2026_", c("arms", "by_fpl", "state_growth"), ".csv"))
existing <- out_files[file.exists(out_files)]
if (length(existing) && !overwrite) stop("Refusing to overwrite: ", paste(existing, collapse = ", "), ". Use --overwrite.")

config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
stopifnot(file.exists(config), file.exists(hash_file),
          system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

input <- "choice_model/output/phase3-inputs"
schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")
files_2025 <- c(person = "data/processed/base_file/asec2025_persons_v6.rds",
                wealth = file.path(input, "wealth_2025.rds"),
                tiers = file.path(input, "exchange_py2025_state_tiers.csv"),
                designs = file.path(input, "exchange_py2025_designs.csv"),
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
                tiers_2026 = "choice_model/data/exchange_py2026_state_tiers.csv")
stopifnot(all(file.exists(files_2025)))
sbm_growth <- 1.17   # KFF, state-based Marketplaces, 2026 benchmark change before credits

# Copied from 07_explore_base_composition.R (itself copied from 02_backcast_real_world.R), unchanged.
params_2025 <- function() {
  do.call(cm_params_from_config, list(config, real_plans = FALSE, wealth_file = files_2025[["wealth"]],
                                      affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                                      base_align_mkt_u65 = NA_real_, pov_guideline_year = 2024L))
}
settings_2025 <- function() {
  p <- params_2025()
  prices <- fread(files_2025[["tiers"]])
  designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            all(is.finite(prices$ratio_B)), all(is.finite(prices$ratio_G)),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(files_2025[["metal_shares"]])
  counts <- oep[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  stopifnot(all(is.finite(shares)), all(shares > 0))
  p$tier_share_target <- shares / sum(shares)
  p
}

# Copied from 02_backcast_real_world.R market(), unchanged except that it returns metal masses as well as shares.
market <- function(S, F, e) {
  s <- S$d; h <- F$fam$hiu
  sw <- s$wgt; fw <- rep(1, nrow(h))
  mass_s <- e$sP[, paste0("m", metals)] * sw
  market_family <- lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    F$tc$W$MKT[, a] * e$fP[, a] * fw
  })
  off_s <- sw * rowSums(e$sP[, c("oB", "oS", "oG")])
  off_f <- fw * rowSums(F$tc$W$OFF * e$fP)
  metal_m <- (colSums(mass_s) + vapply(market_family, sum, numeric(1))) / 1e6
  names(metal_m) <- paste0(metals, "_m")
  mkt <- sum(metal_m)
  c(marketplace = mkt, individual_market = mkt + (sum(off_s) + sum(off_f)) / 1e6, metal_m,
    bronze_share = 100 * metal_m[["B_m"]] / mkt, silver_share = 100 * metal_m[["S_m"]] / mkt,
    gold_share = 100 * metal_m[["G_m"]] / mkt)
}
band_of <- function(f) fcase(f < 100, "lt100", f <= 150, "100_150", f <= 200, "150_200", f <= 250, "200_250",
                             f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")
band_order <- c("lt100", "100_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500", "all")

# ---- Base -------------------------------------------------------------------------------------
prm <- settings_2025()
people <- readRDS(files_2025[["person"]])
bc <- calibrate_baseline(people, prm, schedules$enhanced)
rm(people); invisible(gc())
S <- bc$S; F <- bc$F
# Local rating-area ratios would override the state tier table; the 2025 file must not carry them.
stopifnot(is.null(S$d$RatingAreaId) || all(is.na(S$d$RatingAreaId)),
          is.null(F$fam$hiu$RatingAreaId) || all(is.na(F$fam$hiu$RatingAreaId)))

# ---- 2026 prices ------------------------------------------------------------------------------
t25 <- fread(files_2025[["tiers"]]); t26 <- fread(files_2025[["tiers_2026"]])
stopifnot(nrow(t26) == 51L, setequal(t25$GESTFIPS, t26$GESTFIPS), all(is.finite(t26$ratio_B)), all(is.finite(t26$ratio_G)))
gr <- merge(t25[, .(GESTFIPS, state, platform_2025 = platform, b25 = bench21_monthly)],
            t26[, .(GESTFIPS, platform_2026 = platform, b26 = bench21_monthly, ratio_B_2026 = ratio_B, ratio_G_2026 = ratio_G,
                    cms_selections)], by = "GESTFIPS")
gr <- merge(gr, t25[, .(GESTFIPS, ratio_B_2025 = ratio_B, ratio_G_2025 = ratio_G)], by = "GESTFIPS")
gr[, growth := fifelse(is.finite(b25) & is.finite(b26) & b25 > 0, b26 / b25, sbm_growth)]
gr[, growth_source := fifelse(is.finite(b25) & is.finite(b26) & b25 > 0, "Exchange PUF age-21 mean benchmark", "KFF SBM +17%")]
cat(sprintf("Benchmark growth, 2026 OEP-weighted: %.3f (PUF states %.3f, %d states at KFF SBM)\n",
            gr[, weighted.mean(growth, cms_selections)], gr[growth_source != "KFF SBM +17%", weighted.mean(growth, cms_selections)],
            gr[growth_source == "KFF SBM +17%", .N]))
prm26 <- prm
prm26$tier_ratio_state <- gr[, .(GESTFIPS, B = ratio_B_2026, S = 1, G = ratio_G_2026)]
S26 <- S; S26$d <- copy(S$d)
S26$d[, bench_own := bench_own * gr$growth[match(GESTFIPS, gr$GESTFIPS)]]
F26 <- F; F26$fam <- F$fam; F26$fam$hiu <- copy(F$fam$hiu)
F26$fam$hiu[, base21 := base21 * gr$growth[match(GESTFIPS, gr$GESTFIPS)]]
stopifnot(all(is.finite(S26$d$bench_own)), all(is.finite(F26$fam$hiu$base21)))

base <- bc$base_eval
arms <- list(
  A_statutory_2025_prices = list(S = S, F = F, e = eval_both(S, F, prm, schedules$current_law_2026, 1)),
  B_enhanced_2026_prices = list(S = S26, F = F26, e = eval_both(S26, F26, prm26, schedules$enhanced, 1)),
  C_statutory_2026_prices = list(S = S26, F = F26, e = eval_both(S26, F26, prm26, schedules$current_law_2026, 1)))
m0 <- market(S, F, base)
tab <- rbindlist(lapply(names(arms), function(a) {
  m1 <- market(arms[[a]]$S, arms[[a]]$F, arms[[a]]$e)
  data.table(arm = a, metric = names(m1), base = m0, scenario = m1,
             change = fifelse(grepl("share", names(m1)), m1 - m0, 100 * (m1 / m0 - 1)),
             units = fifelse(grepl("share", names(m1)), "pp", "percent"))
}))
# Observed references: OEP 2025->2026 selections by metal (state rows, Enrlmt_Stus All), KFF paid individual market.
obs <- data.table(metric = c("individual_market", "B_m", "S_m", "G_m"),
                  observed = c(-18, 100 * (9.15 / 7.27 - 1), 100 * (9.85 / 13.68 - 1), 100 * (3.97 / 3.20 - 1)),
                  observed_source = c("KFF June 2025 to June 2026", rep("CMS OEP 2025 to 2026 selections", 3)))
tab <- merge(tab, obs, by = "metric", all.x = TRUE)
tab <- tab[order(arm, match(metric, c("individual_market", "marketplace", "B_m", "S_m", "G_m", "bronze_share", "silver_share", "gold_share")))]
print(tab[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 2) else v)])

# ---- By FPL band: Marketplace persons, singles + family members ---------------------------------
mkt_persons <- function(S, F, e) {
  s <- S$d; mem <- F$fam$mem; h <- F$fam$hiu
  ms <- data.table(fpl = s$fpl_proj, m = s$wgt * rowSums(e$sP[, paste0("m", metals)]),
                   b = s$wgt * e$sP[, "mB"])
  fm <- numeric(nrow(mem)); fb <- numeric(nrow(mem))
  for (a in fm_alts) {
    kind <- fm_member_type(a, fm_member_cover(mem, a))
    pr <- mem$wgt * e$fP[mem$h, a] * (kind == "MKT")
    fm <- fm + pr
    if (!is.na(fm_tier[[a]]) && fm_tier[[a]] == "B") fb <- fb + pr
  }
  rbind(ms, data.table(fpl = h$fpl_proj[mem$h], m = fm, b = fb))
}
p0 <- mkt_persons(S, F, base)
by_fpl <- rbindlist(lapply(names(arms), function(a) {
  p1 <- mkt_persons(arms[[a]]$S, arms[[a]]$F, arms[[a]]$e)
  x <- data.table(band = band_of(p0$fpl), m0 = p0$m, m1 = p1$m, b0 = p0$b, b1 = p1$b)
  y <- rbind(x[, .(m0 = sum(m0), m1 = sum(m1), b0 = sum(b0), b1 = sum(b1)), by = band],
             x[, .(band = "all", m0 = sum(m0), m1 = sum(m1), b0 = sum(b0), b1 = sum(b1))])
  y[, .(arm = a, band, base_mkt_m = m0 / 1e6, pct_mkt = 100 * (m1 / m0 - 1), pct_bronze = 100 * (b1 / b0 - 1))]
}))
oep <- fread("results/validation_v2/exploratory/fpl_gradient_2025_2026.csv")[, .(band = fifelse(band == "all_known", "all", band), oep_pct)]
by_fpl <- merge(by_fpl, oep, by = "band", all.x = TRUE)[order(arm, match(band, band_order))]
print(dcast(by_fpl, band + oep_pct ~ arm, value.var = "pct_mkt")[order(match(band, band_order))][, lapply(.SD, function(v) if (is.numeric(v)) round(v, 1) else v)])

fwrite(tab, out_files[1]); fwrite(by_fpl, out_files[2]); fwrite(gr, out_files[3])
cat(sprintf("Done in %.1f min\n", as.numeric(difftime(Sys.time(), t_start, units = "mins"))))
