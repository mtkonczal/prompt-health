# =============================================================================
# choice_model/validation_v2/v035_p0_bridge_and_4980h.R
# PROMPT Core v0.3.5:
#   1. E4 Workplace-to-Holder Denominator Bridge (all private -> I.B.2 offering
#      workplace -> I.B.2 x I.B.2.a eligible -> CPS own/could -> modeled holders)
#      + 0.98 clip mass and donor-sorting audit.
#   2. E6 Statutory IRC 4980H(a)/(b) Exposure Appendix (2026 Rev. Proc. 2025-26:
#      $3,340 / $5,010, 30-FT disregard, (a) vs capped (b), zero-trigger bounds,
#      pre-tax 21% fed & 25.8% combined corporate rates) + logit-unit check vs
#      Lennon (2021). Pure diagnostic (zero behavioral scoring change).
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/v035_p0_bridge_and_4980h.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

out_dir <- "results/validation_v2/v035"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

sf_obj <- readRDS("data/processed/base_file/synthetic_firms_M_v6.rds")
w <- copy(sf_obj$workers)
p <- readRDS("data/processed/base_file/asec2026_persons_v6_areas.rds")
ia2 <- fread("data/raw/meps_ic_2025_2026-12-09/offer_margins.csv")
ib2 <- fread("data/raw/meps_ic_2025_2026-12-09/offer_margins_ib2.csv")
afg_diag <- fread("results/validation_v2/v03_fit/afg_holders_diag.csv")

# Attach hours/FT status from base person table
w[p, on = "pid", `:=`(HRSWK = i.HRSWK, WKSWORK = i.WKSWORK, A_USLHRS = i.A_USLHRS,
                      PEIO1COW = i.PEIO1COW, PEMLR = i.PEMLR)]
w[, ft30 := HRSWK >= 30]
w[, ft30_full := HRSWK >= 30 & WKSWORK >= 50]

# ---- 1. E4 Denominator Bridge (Private Workers in synthetic_firms) ----------
wp <- w[private == TRUE]

get_m <- function(dt, tbl, col) dt[table == tbl & statistic == "estimate" & label == "United States" & column == col, as.numeric(value)] / 100
get_se <- function(dt, tbl, col) dt[table == tbl & statistic == "se" & label == "United States" & column == col, as.numeric(value)] / 100

# Compute employment-weighted MEPS-IC lt25 from lt10 & s10_24 using I.B.1 weights
emp_lt10 <- ia2[table == "I.B.1" & statistic == "estimate" & label == "United States" & column == "lt10", as.numeric(value)]
emp_10_24 <- ia2[table == "I.B.1" & statistic == "estimate" & label == "United States" & column == "s10_24", as.numeric(value)]
w_lt10 <- emp_lt10 / (emp_lt10 + emp_10_24)
w_10_24 <- 1 - w_lt10

meps_lookup <- data.table(
  size = c("lt25", "s25_99", "s100_999", "s1000p"),
  meps_ia2 = c(w_lt10 * get_m(ia2, "I.A.2", "lt10") + w_10_24 * get_m(ia2, "I.A.2", "s10_24"),
               get_m(ia2, "I.A.2", "s25_99"), get_m(ia2, "I.A.2", "s100_999"), get_m(ia2, "I.A.2", "s1000p")),
  meps_ib2 = c(w_lt10 * get_m(ib2, "I.B.2", "lt10") + w_10_24 * get_m(ib2, "I.B.2", "s10_24"),
               get_m(ib2, "I.B.2", "s25_99"), get_m(ib2, "I.B.2", "s100_999"), get_m(ib2, "I.B.2", "s1000p")),
  meps_ib2_se = c(NA_real_, get_se(ib2, "I.B.2", "s25_99"), get_se(ib2, "I.B.2", "s100_999"), get_se(ib2, "I.B.2", "s1000p")),
  meps_ib2a_elig_cond = c(
    (w_lt10 * get_m(ib2, "I.B.2", "lt10") * get_m(ib2, "I.B.2.a", "lt10") +
     w_10_24 * get_m(ib2, "I.B.2", "s10_24") * get_m(ib2, "I.B.2.a", "s10_24")) /
      (w_lt10 * get_m(ib2, "I.B.2", "lt10") + w_10_24 * get_m(ib2, "I.B.2", "s10_24")),
    get_m(ib2, "I.B.2.a", "s25_99"), get_m(ib2, "I.B.2.a", "s100_999"), get_m(ib2, "I.B.2.a", "s1000p")
  )
)
meps_lookup[, meps_implied_elig_all := meps_ib2 * meps_ib2a_elig_cond]

bridge <- wp[, .(
  workers_m = sum(wgt) / 1e6,
  ft30_share = weighted.mean(ft30, wgt),
  exp_workplace_P0_m = sum(wgt * P0) / 1e6,
  mean_P0_all = weighted.mean(P0, wgt),
  mean_P0_offerers = weighted.mean(P0[offer], wgt[offer]),
  mean_P0_nonofferers = weighted.mean(P0[!offer], wgt[!offer]),
  clipped_98_share = weighted.mean(P0 >= 0.979999, wgt),
  clipped_02_share = weighted.mean(P0 <= 0.020001, wgt),
  cps_obs_elig_m = sum(wgt * offer) / 1e6,
  cps_obs_elig_rate = weighted.mean(offer, wgt)
), by = size]

bridge <- merge(bridge, meps_lookup, by = "size")
bridge <- merge(bridge, afg_diag[, .(size = firm_size, modeled_holders_m = matched_holders_m,
                                     holder_mean_P0 = mean_P0)], by = "size")
bridge[, `:=`(
  meps_implied_workplace_m = workers_m * meps_ib2,
  meps_implied_elig_m = workers_m * meps_implied_elig_all,
  donor_sort_P0_gap = mean_P0_offerers - mean_P0_nonofferers,
  cps_vs_meps_elig_pp = 100 * (cps_obs_elig_rate - meps_implied_elig_all)
)]
setorder(bridge, workers_m)
# Sub-bin lt10 vs s10_24 check
sub_lt25 <- wp[size == "lt25", .(
  workers_m = sum(wgt) / 1e6,
  mean_P0 = weighted.mean(P0, wgt),
  cps_obs_elig_rate = weighted.mean(offer, wgt),
  ft30_share = weighted.mean(ft30, wgt)
), by = meps_size]
sub_lt25[, meps_ib2 := c(lt10 = get_m(ib2, "I.B.2", "lt10"), s10_24 = get_m(ib2, "I.B.2", "s10_24"))[meps_size]]
sub_lt25[, meps_ib2a := c(lt10 = get_m(ib2, "I.B.2.a", "lt10"), s10_24 = get_m(ib2, "I.B.2.a", "s10_24"))[meps_size]]
sub_lt25[, meps_implied_elig := meps_ib2 * meps_ib2a]

# Size x FT hours x wage bridge
wp[, wage_band := fcase(earnings < 30000, "lt30k", earnings < 70000, "30_70k", default = "70kp")]
bridge_detail <- wp[, .(
  workers_m = sum(wgt) / 1e6,
  mean_P0 = weighted.mean(P0, wgt),
  cps_obs_elig_rate = weighted.mean(offer, wgt)
), by = .(size, ft30, wage_band)][order(size, -ft30, wage_band)]

fwrite(bridge, file.path(out_dir, "p0_denominator_bridge.csv"))
fwrite(sub_lt25, file.path(out_dir, "p0_bridge_lt25_subbins.csv"))
fwrite(bridge_detail, file.path(out_dir, "p0_bridge_size_hours_wage.csv"))

cat("=== E4 DENOMINATOR BRIDGE ===\n")
print(bridge[, .(size, wk_m = round(workers_m, 2), P0_m = round(exp_workplace_P0_m, 2),
                 cps_m = round(cps_obs_elig_m, 2), mod_m = round(modeled_holders_m, 2),
                 ib2 = round(100 * meps_ib2, 1), ib2x2a = round(100 * meps_implied_elig_all, 1),
                 cps_rt = round(100 * cps_obs_elig_rate, 1), clip98 = round(100 * clipped_98_share, 1),
                 sort_gap = round(100 * donor_sort_P0_gap, 2))])
cat("\n=== LT25 SUB-BIN REVERSAL CHECK ===\n")
print(sub_lt25)

# ---- 2. E6 Statutory IRC 4980H(a)/(b) Exposure Appendix ---------------------
# IRS Rev. Proc. 2025-26 (2026): 4980H(a) = $3,340/FT after 30-FT disregard;
# 4980H(b) = $5,010/qualifying FT PTC recipient, capped at 4980H(a).
# Gross-up = 1 / (1 - tau_corp): 21% federal only (1.2658x), 25.8% fed+state (1.3477x).
pen_a_stat <- 3340
pen_b_stat <- 5010
kap <- c(lt25 = 3.185430e-4, s25_99 = 3.185430e-4, s100_999 = 6.228137e-4, s1000p = 3.570125e-4)

ft_by_size <- wp[, .(ft_share = weighted.mean(ft30, wgt), mean_P0 = weighted.mean(P0, wgt)), by = size]

rep_firms <- data.table(
  rep_size_label = c("25_emp_exempt", "50_emp_threshold", "75_emp_mid_small", "100_emp",
                     "300_emp_mid", "500_emp", "1000_emp", "5000_emp"),
  S_emp = c(25, 50, 75, 100, 300, 500, 1000, 5000),
  size_bin = c("s25_99", "s25_99", "s25_99", "s100_999", "s100_999", "s100_999", "s1000p", "s1000p")
)
rep_firms <- merge(rep_firms, ft_by_size, by.x = "size_bin", by.y = "size", sort = FALSE)
rep_firms[, `:=`(
  FT = S_emp * ft_share,
  ale_covered = (S_emp * ft_share) >= 50,
  kappa = kap[size_bin]
)]
# Note: 50_emp_threshold shown at 50 FTEs exactly for boundary clarity
rep_firms[rep_size_label == "50_emp_threshold", `:=`(FT = 50, ale_covered = TRUE)]
rep_firms[, `:=`(
  # Statutory (a) penalty per ALL employees (triggered iff >=1 FT receives PTC)
  pen_a_per_emp_stat = ifelse(ale_covered, pen_a_stat * pmax(FT - 30, 0) / S_emp, 0),
  pen_a_per_ft_stat = ifelse(ale_covered, pen_a_stat * pmax(FT - 30, 0) / FT, 0)
)]
rep_firms[, `:=`(
  pen_a_per_emp_pretax_21 = pen_a_per_emp_stat / (1 - 0.21),
  pen_a_per_emp_pretax_258 = pen_a_per_emp_stat / (1 - 0.258),
  # Cap for (b) equals (a): share of FT receiving PTC where (b) hits (a) cap
  b_cap_ptc_share_of_ft = ifelse(ale_covered & FT > 0, (pen_a_stat * pmax(FT - 30, 0)) / (pen_b_stat * FT), NA_real_)
)]
# Logit-unit consistency check: full statutory pre-tax (a) x kappa (if penalty $ = WTP $)
rep_firms[, `:=`(
  logit_units_21 = kappa * pen_a_per_emp_pretax_21,
  logit_units_258 = kappa * pen_a_per_emp_pretax_258,
  implied_preACA_P0_at_rho1_21 = plogis(qlogis(mean_P0) - kappa * pen_a_per_emp_pretax_21),
  implied_preACA_P0_at_rho1_258 = plogis(qlogis(mean_P0) - kappa * pen_a_per_emp_pretax_258)
)]
# Illustrative Lennon (2021) consistency: 50-249 firm offer gain +4.5 to +5.2 pp (2006-17 / 2011-17)
# Compare against 2013->2016 MEPS-IC I.B.2 shift at 100-999 and 25-99 (disclosing bin mismatch)
fwrite(rep_firms, file.path(out_dir, "irc4980h_statutory_exposure.csv"))
cat("\n=== E6 IRC 4980H STATUTORY EXPOSURE APPENDIX ===\n")
print(rep_firms[, .(rep_size_label, S_emp, FT = round(FT, 1),
                    stat_emp = round(pen_a_per_emp_stat, 0),
                    pre21_emp = round(pen_a_per_emp_pretax_21, 0),
                    pre258_emp = round(pen_a_per_emp_pretax_258, 0),
                    logit_21 = round(logit_units_21, 2),
                    preP0_rho1_21 = round(100 * implied_preACA_P0_at_rho1_21, 1))])
