# =============================================================================
# choice_model/validation_v2/v035_meps_did_and_overid.R
# PROMPT Core v0.3.5:
#   1. Markov stationarity check (Abraham 2016 worker-weighted, est-pooled,
#      synthetic <50/50+, Vistnes 2017 <=50 vs MEPS-IC cross-sectional P0).
#   2. Firm-age offer-rate gradient check (MEPS-IC 2025 I.A.2 & I.B.2 + BDS
#      age 0-1 employment shares).
#   3. Preregistered MEPS-IC 2012-2016 Medicaid-expansion DiD (Jan 2014
#      expansion vs through-2016 nonexpansion states; 2013 II.B.1 weights;
#      state + year FE; state-clustered SEs; separate 2014 vs 2015-16).
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/v035_meps_did_and_overid.R
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
data.table::setDTthreads(1L)

out_dir <- "results/validation_v2/v035"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. Markov stationarity check -------------------------------------------
s1 <- fread("data/raw/meps_ic_hist_2026-12-19/meps_ic_series1_2008_2019.csv")
ib2_2025 <- fread("data/raw/meps_ic_2025_2026-12-09/offer_margins_ib2.csv")
ia2_2025 <- fread("data/raw/meps_ic_2025_2026-12-09/offer_margins.csv")

get_val <- function(dt, yr, tbl, col) {
  v <- dt[year == yr & table == tbl & statistic == "estimate" & label == "United States" & column == col, as.numeric(value)]
  if (length(v) != 1L) stop("Missing ", yr, " ", tbl, " ", col)
  v / 100
}

s13_ib2_all <- get_val(s1, 2013, "I.B.2", "all")
s13_ia2_all <- get_val(s1, 2013, "I.A.2", "all")
s13_ia2_lt50 <- get_val(s1, 2013, "I.A.2", "lt50")
s13_ia2_50p <- get_val(s1, 2013, "I.A.2", "s50p")
s14_ia2_lt50 <- get_val(s1, 2014, "I.A.2", "lt50")
s25_ia2_50p <- ia2_2025[table == "I.A.2" & statistic == "estimate" & label == "United States" & column == "s50p", as.numeric(value)] / 100

d0_w <- 1.50 / (100 * s13_ib2_all)
a0_w <- 0.73 / (100 * (1 - s13_ib2_all))
r_w <- 1 - d0_w - a0_w

d0_est <- 3.45 / (46.38 + 3.45)
a0_est <- 1.10 / (49.08 + 1.10)
r_est <- 1 - d0_est - a0_est

# Exhibit 2 synthetic stratification (sample gap ~26.4k vs ~21.9k disclosed)
sm_both <- 46.38 * 0.5944; sm_drop <- 3.45 * 0.9569
sm_neit <- 49.08 * 0.9848; sm_add <- 1.10 * 0.9030
d0_sm <- sm_drop / (sm_both + sm_drop)
a0_sm <- sm_add / (sm_neit + sm_add)
r_sm <- 1 - d0_sm - a0_sm

lg_both <- 46.38 * (1 - 0.5944); lg_drop <- 3.45 * (1 - 0.9569)
lg_neit <- 49.08 * (1 - 0.9848); lg_add <- 1.10 * (1 - 0.9030)
d0_lg <- lg_drop / (lg_both + lg_drop)
a0_lg <- lg_add / (lg_neit + lg_add)
r_lg <- 1 - d0_lg - a0_lg

d0_vis <- 0.146; a0_vis <- 0.055; r_vis <- 1 - d0_vis - a0_vis

realized_avg10 <- function(r) 1 - r * (1 - r^10) / (10 * (1 - r))

stat_tbl <- data.table(
  arm = c("abraham_worker_weighted_headline", "abraham_ex1_estab_pooled",
          "abraham_ex2_synthetic_lt50", "abraham_ex2_synthetic_50p", "vistnes_2017_le50"),
  weighting = c("employee", "establishment", "establishment_synthetic", "establishment_synthetic", "establishment"),
  d0 = c(d0_w, d0_est, d0_sm, d0_lg, d0_vis),
  a0 = c(a0_w, a0_est, a0_sm, a0_lg, a0_vis),
  r = c(r_w, r_est, r_sm, r_lg, r_vis),
  lambda = 1 - c(r_w, r_est, r_sm, r_lg, r_vis),
  p_stationary = c(a0_w / (a0_w + d0_w), a0_est / (a0_est + d0_est),
                   a0_sm / (a0_sm + d0_sm), a0_lg / (a0_lg + d0_lg), a0_vis / (a0_vis + d0_vis)),
  p_cross_section = c(s13_ib2_all, 0.4983, sm_both / (sm_both + sm_drop + sm_neit + sm_add) + sm_drop / (sm_both + sm_drop + sm_neit + sm_add),
                      (lg_both + lg_drop) / (lg_both + lg_drop + lg_neit + lg_add), s14_ia2_lt50),
  p_meps_ref_note = c("MEPS-IC 2013 I.B.2 all (84.9%)", "Abraham Ex1 2013 offer share (49.83%)",
                      "Abraham Ex1xEx2 <50 2013 share (38.49%; 2013 I.A.2=34.0%)",
                      "Abraham Ex1xEx2 50+ 2013 share (95.70%; 2025 I.A.2=94.8%)",
                      "MEPS-IC 2014 I.A.2 <50 (32.0%)"),
  realized_yr1 = 1 - c(r_w, r_est, r_sm, r_lg, r_vis)^1,
  realized_yr3 = 1 - c(r_w, r_est, r_sm, r_lg, r_vis)^3,
  realized_yr5 = 1 - c(r_w, r_est, r_sm, r_lg, r_vis)^5,
  realized_yr10 = 1 - c(r_w, r_est, r_sm, r_lg, r_vis)^10,
  realized_avg10 = vapply(c(r_w, r_est, r_sm, r_lg, r_vis), realized_avg10, numeric(1))
)
stat_tbl[, stationarity_gap_pp := 100 * (p_stationary - p_cross_section)]
fwrite(stat_tbl, file.path(out_dir, "markov_stationarity_check.csv"))
cat("=== MARKOV STATIONARITY CHECK ===\n")
print(stat_tbl[, .(arm, d0 = round(d0, 4), a0 = round(a0, 4), r = round(r, 6),
                   p_stat = round(100 * p_stationary, 1), p_cs = round(100 * p_cross_section, 1),
                   gap_pp = round(stationarity_gap_pp, 1),
                   yr1 = round(100 * realized_yr1, 1), avg10 = round(100 * realized_avg10, 1))])

# ---- 2. Firm-age gradient (descriptive over-ID check) -----------------------
# Extract firm-age rows directly from ic25_ia_g.pdf (I.A.2 and I.B.2) + BDS age 0-1
bds <- fread("choice_model/data/bds_firm_deaths_2017_2022.csv")[period == "2017-2022"]
fage_ib2 <- ib2_2025[table == "I.B.2" & section == "firm_age" & statistic == "estimate"]
if (nrow(fage_ib2) > 0) {
  fage_wide <- dcast(fage_ib2, label ~ column, value.var = "value")
  fwrite(fage_wide, file.path(out_dir, "firm_age_gradient_ib2_2025.csv"))
  cat("\n=== FIRM-AGE GRADIENT (MEPS-IC 2025 I.B.2) ===\n")
  print(fage_wide)
} else {
  cat("\nNote: firm_age section labels in offer_margins_ib2.csv:", paste(unique(ib2_2025$section), collapse = ", "), "\n")
}
fwrite(bds, file.path(out_dir, "bds_2017_2022_summary.csv"))

# ---- 3. Preregistered MEPS-IC 2012-2016 Medicaid-Expansion DiD --------------
# Freeze Jan 2014 expansion states vs through-2016 nonexpansion states.
# Exclude 2010-2013 early expanders (CA, CT, DC, MN, NJ, WA) and
# 2015-2016 mid-period expanders (AK, IN, LA, MT, NH, PA; MI expanded Apr 2014 -> check sensitivity!).
s2 <- fread("data/raw/meps_ic_hist_2026-12-19/meps_ic_series2_state_2012_2019.csv")
s2 <- s2[state != "United States" & year %in% 2012:2016]

early_exp <- c("California", "Connecticut", "District of Columbia", "Minnesota", "New Jersey", "Washington")
mid_exp <- c("Alaska", "Indiana", "Louisiana", "Michigan", "Montana", "New Hampshire", "Pennsylvania")
jan2014_exp <- c("Arizona", "Arkansas", "Colorado", "Delaware", "Hawaii", "Illinois", "Iowa",
                 "Kentucky", "Maryland", "Massachusetts", "Nevada", "New Mexico", "New York",
                 "North Dakota", "Ohio", "Oregon", "Rhode Island", "Vermont", "West Virginia")
non_exp_2016 <- c("Alabama", "Florida", "Georgia", "Idaho", "Kansas", "Maine", "Mississippi",
                  "Missouri", "Nebraska", "North Carolina", "Oklahoma", "South Carolina",
                  "South Dakota", "Tennessee", "Texas", "Utah", "Virginia", "Wisconsin", "Wyoming")

# Verify partition covers all 51 jurisdictions cleanly (50 states + DC)
all_classified <- c(early_exp, mid_exp, jan2014_exp, non_exp_2016)
stopifnot(length(all_classified) == 51L, !anyDuplicated(all_classified))

# Also run sensitivity excluding MA/NY/VT (pre-ACA near-universal/prior expansion states) and including MI
did_sample <- function(dt, include_mi = FALSE, exclude_pre_aca = FALSE) {
  exp_set <- if (include_mi) c(jan2014_exp, "Michigan") else jan2014_exp
  if (exclude_pre_aca) exp_set <- setdiff(exp_set, c("Massachusetts", "New York", "Vermont", "Delaware"))
  keep_states <- c(exp_set, non_exp_2016)
  sub <- dt[state %in% keep_states]
  sub[, treat := as.integer(state %in% exp_set)]
  sub
}

# Build panel of II.B.2 (emp_in_offering_estab_percent) weighted by 2013 II.B.1 employees
w2013 <- s2[table == "II.B.1" & statistic == "estimate" & year == 2013,
            .(state, column, emp_2013 = as.numeric(value))]
y_b2 <- s2[table == "II.B.2" & statistic == "estimate",
           .(year = as.integer(year), state, column, offer_pct = as.numeric(value), flag)]
panel <- merge(y_b2, w2013, by = c("state", "column"), all.x = TRUE)
panel[, `:=`(
  post_2014 = as.integer(year == 2014L),
  post_1516 = as.integer(year %in% 2015:2016),
  pre_2012 = as.integer(year == 2012L)
)]

run_did <- function(spec_name, include_mi = FALSE, exclude_pre_aca = FALSE) {
  d <- did_sample(panel, include_mi = include_mi, exclude_pre_aca = exclude_pre_aca)
  res <- list()
  for (col in c("all", "lt50", "s50p", "s25_99", "s100_999", "s1000p")) {
    sub <- d[column == col & is.finite(offer_pct) & is.finite(emp_2013) & emp_2013 > 0]
    n_supp <- d[column == col & (!is.finite(offer_pct) | !is.finite(emp_2013)), .N]
    # Event-study with 2013 as omitted base year: pre_2012, post_2014, post_1516
    m <- feols(offer_pct ~ i(year, treat, ref = 2013) | state + year,
               data = sub, weights = ~emp_2013, cluster = ~state)
    # Pooled 2014-2016 DiD (2012-2013 pre vs 2014-2016 post) and split 2014 vs 2015-16
    sub[, `:=`(t_2014 = treat * post_2014, t_1516 = treat * post_1516, t_post = treat * as.integer(year >= 2014L))]
    m_split <- feols(offer_pct ~ t_2014 + t_1516 | state + year,
                     data = sub, weights = ~emp_2013, cluster = ~state)
    m_pool <- feols(offer_pct ~ t_post | state + year,
                    data = sub, weights = ~emp_2013, cluster = ~state)
    cf_es <- coeftable(m)
    cf_sp <- coeftable(m_split)
    cf_pl <- coeftable(m_pool)
    res[[col]] <- data.table(
      spec = spec_name, size_col = col,
      n_states = uniqueN(sub$state), n_treat = uniqueN(sub[treat == 1, state]),
      n_ctrl = uniqueN(sub[treat == 0, state]), n_obs = nrow(sub), n_suppressed = n_supp,
      pre2012_pp = cf_es["year::2012:treat", "Estimate"],
      pre2012_se = cf_es["year::2012:treat", "Std. Error"],
      did2014_pp = cf_sp["t_2014", "Estimate"],
      did2014_se = cf_sp["t_2014", "Std. Error"],
      did1516_pp = cf_sp["t_1516", "Estimate"],
      did1516_se = cf_sp["t_1516", "Std. Error"],
      did_pool_pp = cf_pl["t_post", "Estimate"],
      did_pool_se = cf_pl["t_post", "Std. Error"]
    )
  }
  rbindlist(res)
}

did_res <- rbindlist(list(
  run_did("primary_jan2014_vs_nonexp2016", include_mi = FALSE, exclude_pre_aca = FALSE),
  run_did("sens_exclude_ma_ny_vt_de", include_mi = FALSE, exclude_pre_aca = TRUE),
  run_did("sens_include_mi", include_mi = TRUE, exclude_pre_aca = FALSE)
))
fwrite(did_res, file.path(out_dir, "meps_ic_2012_2016_expansion_did.csv"))
cat("\n=== MEPS-IC 2012-2016 MEDICAID EXPANSION DiD (II.B.2, pp, 2013 emp weights, state-clustered SE) ===\n")
print(did_res[spec == "primary_jan2014_vs_nonexp2016",
              .(size_col, n_treat, n_ctrl, n_supp = n_suppressed,
                pre12 = sprintf("%+.2f (%.2f)", pre2012_pp, pre2012_se),
                y2014 = sprintf("%+.2f (%.2f)", did2014_pp, did2014_se),
                y1516 = sprintf("%+.2f (%.2f)", did1516_pp, did1516_se),
                pool = sprintf("%+.2f (%.2f)", did_pool_pp, did_pool_se))])
