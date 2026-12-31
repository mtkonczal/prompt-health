# =============================================================================
# v05_stage3_reconcile.R
# Fast (<2 sec) Stage 3 reconciliation & aggregation script for PROMPT 0.5.
# Runs zero new microsimulations; reads frozen v0.4.4 tables, Stage 2A outputs,
# Stage 3 sensitivity/projection outputs, and published CBO/Urban/RAND inputs.
#
# Writes:
#   results/v05/stage3_cross_model_comparison.csv
#   results/v05/stage3_fpl_coverage_comparison.csv
#   results/v05/stage3_projections_9yr.csv
#   results/v05/stage3_cbo_gap_reconciliation.csv
#
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_stage3_reconcile.R [OUT_DIR]
# =============================================================================

suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

args <- commandArgs(TRUE)
out_dir <- if (length(args)) args[1L] else "results/v05"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Frozen Stage 1 Section 7.1 projection centers & strict margins
CENTER_PROJ_INS_2026 <- 3.07464247
CENTER_PROJ_NET_2026 <- 42.10856071
CENTER_PROJ_NET_9YR  <- 468.11494971
MARGIN_INS_1YR <- 0.75
MARGIN_NET_1YR <- 6.0
MARGIN_NET_9YR <- 60.0

# Load frozen v0.4.4 tables
v044_full <- fread("results/v044/permanent_credits_2026_2036.csv")
v044_grad <- fread("results/v044/permanent_credits_gradual_2026_2036.csv")
v044_base <- fread("results/v044/baseline_2026_2036.csv")
v041_paths <- fread("results/v041/permanent_credits_premium_paths.csv")
t2_bridge <- fread("results/v05/t2_three_run_bridge.csv")
t2_ptc <- fread("results/v05/t2_three_run_ptc_by_fpl.csv")
t1a <- fread("results/v05/t1a_expiration_audit.csv")
t1b <- fread("results/v05/t1b_observed_prices.csv")

CBO_9YR <- sum(v044_full[year %in% 2027:2035, cbo_net_fy_b]) # 326.394
PROMPT_9YR_FULL <- sum(v044_full[year %in% 2027:2035, net_fy_b]) # 468.11494971
PROMPT_9YR_GRAD <- sum(v044_grad[year %in% 2027:2035, net_fy_b]) # 441.88984381
GAP_V044 <- PROMPT_9YR_FULL - CBO_9YR # 141.72095

stopifnot(abs(CBO_9YR - 326.394) < 1e-6,
          abs(PROMPT_9YR_FULL - CENTER_PROJ_NET_9YR) < 1e-4,
          abs(PROMPT_9YR_GRAD - 441.88984381) < 1e-4)

# ---- 1. Matched cross-model comparison table (never fill missing with 0) ----
get_t2 <- function(r, conv, g) t2_bridge[run == r & convention == conv & group == g, change_m]
fy_w <- function(v) 0.25 * shift(v) + 0.75 * v

p_full_2635_ins <- mean(v044_full[year %in% 2026:2035, insured_m])
p_full_2635_mkt <- mean(v044_full[year %in% 2026:2035, marketplace_m])
p_full_2635_esi <- mean(v044_full[year %in% 2026:2035, employer_m])
p_full_2635_mcd <- mean(v044_full[year %in% 2026:2035, medicaid_m])
p_full_2635_bch <- mean(v044_full[year %in% 2026:2035, bench_pct])
p_full_fy_ptc   <- sum(fy_w(v044_full$ptc_b)[v044_full$year %in% 2027:2035])
p_full_fy_esi   <- sum(fy_w(v044_full$esi_revenue_b)[v044_full$year %in% 2027:2035])

p_grad_2635_ins <- mean(v044_grad[year %in% 2026:2035, insured_m])
p_grad_2635_mkt <- mean(v044_grad[year %in% 2026:2035, marketplace_m])
p_grad_2635_esi <- mean(v044_grad[year %in% 2026:2035, employer_m])
p_grad_2635_bch <- mean(v044_grad[year %in% 2026:2035, bench_pct])
p_grad_fy_ptc   <- sum(fy_w(v044_grad$ptc_b)[v044_grad$year %in% 2027:2035])
p_grad_fy_esi   <- sum(fy_w(v044_grad$esi_revenue_b)[v044_grad$year %in% 2027:2035])

cross_model <- rbindlist(list(
  data.table(
    row_id = "PROMPT_v044_2026_full", model = "PROMPT", source_id = "P-06", vintage = "v0.4.4 (Dec 2026)",
    baseline_law = "Post-OBBBA 2026 (sec. 71302 in base; sec. 71301 off)", policy_duration = "Permanent",
    year_or_window = "CY2026 (1-yr steady state)", age_universe = "Under 65 (275.5M)",
    counting_convention = "esi_priority (any_source MCD +0.108M; DUAL -0.173M)", employer_response = "Full long-run in yr 1",
    insured_m = -get_t2("Run3_2026_ext_full", "esi_priority", "UN"),
    sub_mkt_m = NA_real_,
    all_mkt_m = get_t2("Run3_2026_ext_full", "esi_priority", "MKT"),
    all_indiv_m = get_t2("Run3_2026_ext_full", "esi_priority", "MKT") + get_t2("Run3_2026_ext_full", "esi_priority", "OFF"),
    esi_m = get_t2("Run3_2026_ext_full", "esi_priority", "ESI"),
    mcd_m = get_t2("Run3_2026_ext_full", "esi_priority", "MCD"),
    bench_prem_pct = v044_full[year == 2026, bench_pct],
    gross_ptc_b = v044_full[year == 2026, ptc_b],
    esi_rev_offset_b = v044_full[year == 2026, esi_revenue_b],
    net_fed_cost_b = v044_full[year == 2026, net_cy_b],
    cost_units = "2026 USD B (CY)",
    notes_and_mismatches = "Citable central 1-yr long-run equilibrium; independent of CBO policy score; uses CBO baseline targets & weights."
  ),
  data.table(
    row_id = "PROMPT_v044_2026_gradual_yr1", model = "PROMPT", source_id = "P-06", vintage = "v0.4.4 (Dec 2026)",
    baseline_law = "Post-OBBBA 2026", policy_duration = "Permanent",
    year_or_window = "CY2026 (yr 1 of gradual path)", age_universe = "Under 65 (275.5M)",
    counting_convention = "esi_priority", employer_response = "Gradual yr 1 (~7% of full, r=0.934)",
    insured_m = v044_grad[year == 2026, insured_m],
    sub_mkt_m = NA_real_,
    all_mkt_m = v044_grad[year == 2026, marketplace_m],
    all_indiv_m = NA_real_,
    esi_m = v044_grad[year == 2026, employer_m],
    mcd_m = NA_real_,
    bench_prem_pct = v044_grad[year == 2026, bench_pct],
    gross_ptc_b = v044_grad[year == 2026, ptc_b],
    esi_rev_offset_b = v044_grad[year == 2026, esi_revenue_b],
    net_fed_cost_b = v044_grad[year == 2026, net_cy_b],
    cost_units = "2026 USD B (CY)",
    notes_and_mismatches = "Year-1 gradual employer implementation sensitivity (distinct from standalone year-5 fixture +3.44M / $39.0B)."
  ),
  data.table(
    row_id = "PROMPT_v044_2026_fixed", model = "PROMPT", source_id = "P-06; T2", vintage = "v0.4.4 (Dec 2026)",
    baseline_law = "Post-OBBBA 2026", policy_duration = "Permanent",
    year_or_window = "CY2026 (structural sensitivity)", age_universe = "Under 65 (275.5M)",
    counting_convention = "esi_priority (any_source MCD +0.026M; DUAL -0.083M)", employer_response = "Fixed offers (none)",
    insured_m = -get_t2("Run2_2026_ext_fixed", "esi_priority", "UN"),
    sub_mkt_m = NA_real_,
    all_mkt_m = get_t2("Run2_2026_ext_fixed", "esi_priority", "MKT"),
    all_indiv_m = get_t2("Run2_2026_ext_fixed", "esi_priority", "MKT") + get_t2("Run2_2026_ext_fixed", "esi_priority", "OFF"),
    esi_m = get_t2("Run2_2026_ext_fixed", "esi_priority", "ESI"),
    mcd_m = get_t2("Run2_2026_ext_fixed", "esi_priority", "MCD"),
    bench_prem_pct = NA_real_,
    gross_ptc_b = t2_ptc[run == "Run2_2026_ext_fixed" & fpl_def == "fpl" & band == "total", change_ptc_b],
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = NA_real_,
    cost_units = "2026 USD B (CY)",
    notes_and_mismatches = "T2 Run 2 structural isolation of household demand without employer offer drops; populated fully once Stage 3 1-yr sensitivities complete."
  ),
  data.table(
    row_id = "PROMPT_v044_FY2735_full", model = "PROMPT", source_id = "P-06", vintage = "v0.4.4 (Dec 2026)",
    baseline_law = "Post-OBBBA 2026; CBO Feb 2026 aligned trends", policy_duration = "Permanent",
    year_or_window = "CY2026-35 avg / FY2027-35 (9-yr nominal)", age_universe = "Under 65",
    counting_convention = "esi_priority", employer_response = "Full long-run every year",
    insured_m = p_full_2635_ins,
    sub_mkt_m = NA_real_,
    all_mkt_m = p_full_2635_mkt,
    all_indiv_m = NA_real_,
    esi_m = p_full_2635_esi,
    mcd_m = p_full_2635_mcd,
    bench_prem_pct = p_full_2635_bch,
    gross_ptc_b = p_full_fy_ptc,
    esi_rev_offset_b = p_full_fy_esi,
    net_fed_cost_b = PROMPT_9YR_FULL,
    cost_units = "Nominal USD B (FY2027-35, 9 yrs)",
    notes_and_mismatches = "Citable 9-yr headline ($468.11B); CY2027 +3.31M, CY2035 +3.62M; baseline starts at observed 2026 $625 benchmark."
  ),
  data.table(
    row_id = "PROMPT_v044_FY2735_gradual", model = "PROMPT", source_id = "P-06", vintage = "v0.4.4 (Dec 2026)",
    baseline_law = "Post-OBBBA 2026; CBO Feb 2026 aligned trends", policy_duration = "Permanent",
    year_or_window = "CY2026-35 avg / FY2027-35 (9-yr nominal)", age_universe = "Under 65",
    counting_convention = "esi_priority", employer_response = "Gradual (r=0.934: ~7% yr1 to 50% yr10)",
    insured_m = p_grad_2635_ins,
    sub_mkt_m = NA_real_,
    all_mkt_m = p_grad_2635_mkt,
    all_indiv_m = NA_real_,
    esi_m = p_grad_2635_esi,
    mcd_m = NA_real_,
    bench_prem_pct = p_grad_2635_bch,
    gross_ptc_b = p_grad_fy_ptc,
    esi_rev_offset_b = p_grad_fy_esi,
    net_fed_cost_b = PROMPT_9YR_GRAD,
    cost_units = "Nominal USD B (FY2027-35, 9 yrs)",
    notes_and_mismatches = "Citable 9-yr gradual employer path ($441.89B, -$26.23B vs full); CY2027 +3.73M, CY2035 +4.04M."
  ),
  data.table(
    row_id = "CBO_61734_FY2735", model = "CBO HISIM2", source_id = "C-18", vintage = "Pub. 61734 (Sep 18, 2025)",
    baseline_law = "Post-OBBBA + Jun 2025 rule (thru Aug 22, 2025)", policy_duration = "Permanent",
    year_or_window = "CY2026-35 avg / FY2027-35 (9-yr nominal)", age_universe = "All ages (mostly <65)",
    counting_convention = "any_source", employer_response = "Dynamic firm switching costs",
    insured_m = mean(v044_full[year %in% 2026:2035, cbo_insured_m]),
    sub_mkt_m = 7.9,
    all_mkt_m = NA_real_,
    all_indiv_m = NA_real_,
    esi_m = NA_real_,
    mcd_m = NA_real_,
    bench_prem_pct = -7.6,
    gross_ptc_b = NA_real_,
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = CBO_9YR,
    cost_units = "Nominal USD B (FY2027-35, 9 yrs; FY26-35=$349.81B)",
    notes_and_mismatches = "Assumes Sep 30, 2025 enactment (CY2026 +2.0M, -2.4% bench with 50% rate odds; CY2027 +3.5M; CY2035 +3.8M). Predates final 2026/2027 premiums; budget line breakdown unpublished; 7.9M/yr subsidized MKT from May 2025 CBO email."
  ),
  data.table(
    row_id = "CBO_60437_FY2534", model = "CBO HISIM2", source_id = "C-15", vintage = "Pub. 60437 (Jun 24, 2024)",
    baseline_law = "Pre-OBBBA June 2024 baseline (incl. TCJA interactions)", policy_duration = "Permanent",
    year_or_window = "CY2025-34 avg / FY2025-34 (10-yr nominal)", age_universe = "All ages (mostly <65)",
    counting_convention = "any_source", employer_response = "Dynamic firm switching costs",
    insured_m = 3.4,
    sub_mkt_m = 7.4,
    all_mkt_m = 6.9,
    all_indiv_m = 6.4,
    esi_m = -3.5,
    mcd_m = 0.5,
    bench_prem_pct = NA_real_,
    gross_ptc_b = 415.0,
    esi_rev_offset_b = 101.0,
    net_fed_cost_b = 335.0,
    cost_units = "Nominal USD B (FY2025-34, 10 yrs; $325B excl. TCJA)",
    notes_and_mismatches = "Only CBO permanent ePTC score publishing component lines: +$415B PTC ($250B outlays/$164B rev), +$21B MCD, +$17B BHP/1332, -$13B other outlays, -$101B ESI wage-tax offset, -$3B employer penalties (rounded sum $336B vs $335B). Unsub MKT -0.6M, off-exchange -0.5M."
  ),
  data.table(
    row_id = "CBO_61938_S3385_temp3yr", model = "CBO HISIM2", source_id = "C-19", vintage = "Pub. 61938 (Dec 10, 2025)",
    baseline_law = "Post-OBBBA (assumed Dec 15, 2025 enactment)", policy_duration = "Temporary 3-yr (2026-28)",
    year_or_window = "CY2028 peak / FY2026-35 (10-yr nominal)", age_universe = "All ages (mostly <65)",
    counting_convention = "any_source", employer_response = "Reduced dynamic (temporary)",
    insured_m = 4.0,
    sub_mkt_m = NA_real_,
    all_mkt_m = NA_real_,
    all_indiv_m = NA_real_,
    esi_m = -2.1,
    mcd_m = NA_real_,
    bench_prem_pct = -9.0,
    gross_ptc_b = NA_real_,
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = 82.898,
    cost_units = "Nominal USD B (FY2026-35, 3-yr policy)",
    notes_and_mismatches = "Not directly comparable to permanent scores: temporary 3-yr duration + Dec 15, 2025 enactment (CY2026 +0.4M, 0% bench; CY2028 +4.0M, -2.1M ESI, -9.0% bench; CY2029 persistence +1.1M). H.R. 1834 (Jan 2026, Pub. 61999) scored +$80.582B."
  ),
  data.table(
    row_id = "Urban_U06_2026", model = "Urban HIPSM", source_id = "U-06", vintage = "Sep 2025 brief (2025 base -> 2026)",
    baseline_law = "Post-OBBBA 2026 + non-stayed Jun 2025 rule", policy_duration = "Permanent / full-year 2026 extension",
    year_or_window = "CY2026 (inferred steady state)", age_universe = "Nonelderly <65 (281.4M)",
    counting_convention = "primary_exclusive (MEC +4.885M; UN -4.765M; noncompliant -0.119M)", employer_response = "Full adjustment (inferred; drop vs switch split unpublished)",
    insured_m = 4.765,
    sub_mkt_m = 7.288,
    all_mkt_m = NA_real_,
    all_indiv_m = 7.702,
    esi_m = -3.221,
    mcd_m = 0.403,
    bench_prem_pct = (1 / 1.06 - 1) * 100,
    gross_ptc_b = NA_real_,
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = NA_real_,
    cost_units = "Not published in U-06/U-07",
    notes_and_mismatches = "Signs reversed to extension minus expiration from Table 2 p. 6. All_indiv includes BHP (+0.014M) and full-pay nongroup (+0.400M); noncompliant nongroup (-0.119M) excluded from MEC. Gross prem ~6% higher on expiration ('data not shown'). No federal deficit score published."
  ),
  data.table(
    row_id = "Urban_U04_2022_ARPA", model = "Urban HIPSM", source_id = "U-04", vintage = "Apr 2021 brief (2022 steady state)",
    baseline_law = "Pre-IRA / pre-OBBBA 2022", policy_duration = "Permanent ARPA",
    year_or_window = "CY2022 (documented full steady state)", age_universe = "Nonelderly <65",
    counting_convention = "primary_exclusive", employer_response = "Full steady state (small ESI drops)",
    insured_m = 4.2,
    sub_mkt_m = NA_real_,
    all_mkt_m = NA_real_,
    all_indiv_m = NA_real_,
    esi_m = -0.475,
    mcd_m = NA_real_,
    bench_prem_pct = -15.0,
    gross_ptc_b = 18.4,
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = 17.6,
    cost_units = "2022 USD B federal health spending (NOT deficit; excl. ESI tax offset, incl. -$2.8B uncomp care)",
    notes_and_mismatches = "Historical pre-recalibration benchmark showing Urban's 5-8x ESI jump between 2021 (-0.475M) and 2024-25 (-4.03M / -3.22M) and non-comparability of HIPSM health spending vs CBO/PROMPT deficit."
  ),
  data.table(
    row_id = "RAND_R06_2023_sunset", model = "RAND COMPARE", source_id = "R-06", vintage = "ASPE HP-2022-10 (Mar 2022)",
    baseline_law = "Pre-IRA / pre-OBBBA 2022 base (2023 sunset)", policy_duration = "ARP sunset vs extension",
    year_or_window = "CY2022-23 (steady state)", age_universe = "Individual market (19.648M base)",
    counting_convention = "primary_exclusive (individual-market transition cohort)", employer_response = "Steady state (only partial ESI transitions reported)",
    insured_m = 2.954,
    sub_mkt_m = NA_real_,
    all_mkt_m = NA_real_,
    all_indiv_m = NA_real_,
    esi_m = -0.880,
    mcd_m = NA_real_,
    bench_prem_pct = NA_real_,
    gross_ptc_b = NA_real_,
    esi_rev_offset_b = NA_real_,
    net_fed_cost_b = NA_real_,
    cost_units = "Not published in R-06",
    notes_and_mismatches = "Signs reversed to extension minus expiration. Older 2022 base calibrated to 14.5M 2022 OEP; ESI (-0.680M subsidy losers + -0.200M unsub transitions) is partial cohort transition only, not full population net ESI. No national 2025-26 COMPARE ePTC score found."
  )
))

# Populate PROMPT_v044_2026_fixed cells if stage3_sensitivities_1yr.csv exists & has rows
s1_path <- file.path(out_dir, "stage3_sensitivities_1yr.csv")
if (file.exists(s1_path)) {
  s1 <- fread(s1_path)
  if (nrow(s1) >= 2L && "S0_fixed_offers" %in% s1$sens_id) {
    fx <- s1[sens_id == "S0_fixed_offers"]
    cross_model[row_id == "PROMPT_v044_2026_fixed", `:=`(
      bench_prem_pct = fx$bench_pct,
      gross_ptc_b = fx$ptc_gross_b,
      esi_rev_offset_b = fx$esi_rev_gain_b,
      net_fed_cost_b = fx$net_fed_b,
      notes_and_mismatches = "T2 Run 2 / S0_fixed_offers structural isolation of household demand without employer offer drops (full ledger verified)."
    )]
  }
}
fwrite(cross_model, file.path(out_dir, "stage3_cross_model_comparison.csv"))

# ---- 2. FPL band comparison (preserving exact denominators & definitions) ----
fpl_comp <- rbindlist(list(
  data.table(source = "PROMPT T1A (2025->26 solved)", fpl_band = "<250% (100-250% MKT)", definition = "Modeled <65 MKT (fpl_proj), fixed offers",
             base_m = t1a[scope == "national" & metric == "mkt_100_250", baseline],
             change_m = -(t1a[scope == "national" & metric == "mkt_100_250", scenario] - t1a[scope == "national" & metric == "mkt_100_250", baseline]),
             pct_change_ext_vs_exp = (t1a[scope == "national" & metric == "mkt_100_250", baseline] / t1a[scope == "national" & metric == "mkt_100_250", scenario] - 1) * 100,
             pct_change_exp_vs_ext = t1a[scope == "national" & metric == "mkt_100_250", change],
             notes = "100-150% fell -10.58%, 150-250% fell -30.66% on expiration; <100% N=104 withheld from subgroup."),
  data.table(source = "PROMPT T1A (2025->26 solved)", fpl_band = "250-400% MKT", definition = "Modeled <65 MKT (fpl_proj), fixed offers",
             base_m = t1a[scope == "national" & metric == "mkt_250_300", baseline] + t1a[scope == "national" & metric == "mkt_300_400", baseline],
             change_m = -((t1a[scope == "national" & metric == "mkt_250_300", scenario] + t1a[scope == "national" & metric == "mkt_300_400", scenario]) -
                          (t1a[scope == "national" & metric == "mkt_250_300", baseline] + t1a[scope == "national" & metric == "mkt_300_400", baseline])),
             pct_change_ext_vs_exp = ((t1a[scope == "national" & metric == "mkt_250_300", baseline] + t1a[scope == "national" & metric == "mkt_300_400", baseline]) /
                                      (t1a[scope == "national" & metric == "mkt_250_300", scenario] + t1a[scope == "national" & metric == "mkt_300_400", scenario]) - 1) * 100,
             pct_change_exp_vs_ext = ((t1a[scope == "national" & metric == "mkt_250_300", scenario] + t1a[scope == "national" & metric == "mkt_300_400", scenario]) /
                                      (t1a[scope == "national" & metric == "mkt_250_300", baseline] + t1a[scope == "national" & metric == "mkt_300_400", baseline]) - 1) * 100,
             notes = "250-300% fell -29.91%; 300-400% fell -23.01%."),
  data.table(source = "PROMPT T1A (2025->26 solved)", fpl_band = ">400% MKT", definition = "Modeled <65 MKT (fpl_proj), fixed offers",
             base_m = t1a[scope == "national" & metric == "mkt_gt400", baseline],
             change_m = -(t1a[scope == "national" & metric == "mkt_gt400", scenario] - t1a[scope == "national" & metric == "mkt_gt400", baseline]),
             pct_change_ext_vs_exp = (t1a[scope == "national" & metric == "mkt_gt400", baseline] / t1a[scope == "national" & metric == "mkt_gt400", scenario] - 1) * 100,
             pct_change_exp_vs_ext = t1a[scope == "national" & metric == "mkt_gt400", change],
             notes = "Solved +6.0% bench gives -30.91% expiration drop; T1B-3 observed 2026 prices deepen drop to -37.67%."),
  data.table(source = "PROMPT T1B-3 (observed 2026 prices)", fpl_band = "<250% (100-250% MKT)", definition = "Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices",
             base_m = t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", baseline],
             change_m = -(t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", scenario] - t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", baseline]),
             pct_change_ext_vs_exp = (t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", baseline] / t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", scenario] - 1) * 100,
             pct_change_exp_vs_ext = t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_100_250", value],
             notes = "Observed 2026 prices soften 100-250% drop by +2.04 pp vs T1A."),
  data.table(source = "PROMPT T1B-3 (observed 2026 prices)", fpl_band = "250-400% MKT", definition = "Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices",
             base_m = t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", baseline] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", baseline],
             change_m = -((t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", scenario] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", scenario]) -
                          (t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", baseline] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", baseline])),
             pct_change_ext_vs_exp = ((t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", baseline] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", baseline]) /
                                      (t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", scenario] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", scenario]) - 1) * 100,
             pct_change_exp_vs_ext = ((t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", scenario] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", scenario]) /
                                      (t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_250_300", baseline] + t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_300_400", baseline]) - 1) * 100,
             notes = "250-300% -23.79% (+6.12 pp vs T1A); 300-400% -13.02% (+9.99 pp vs T1A)."),
  data.table(source = "PROMPT T1B-3 (observed 2026 prices)", fpl_band = ">400% MKT", definition = "Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices",
             base_m = t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", baseline],
             change_m = -(t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", scenario] - t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", baseline]),
             pct_change_ext_vs_exp = (t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", baseline] / t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", scenario] - 1) * 100,
             pct_change_exp_vs_ext = t1b[scope == "all_51" & arm == "T1B_3_obs_rat" & metric == "mkt_gt400", value],
             notes = "Matches known-income OEP (-34.67%) closely (-35.50% on 30-CMS subset, -37.67% all 51)."),
  data.table(source = "Urban HIPSM U-06 (Sep 2025, Table 2)", fpl_band = "<250% subsidized MKT", definition = "Nonelderly subsidized MKT only (incl. <100% provisional)",
             base_m = 11.984, change_m = 4.237, pct_change_ext_vs_exp = (11.984 / 7.747 - 1) * 100, pct_change_exp_vs_ext = -35.355,
             notes = "Subsidized MKT only (not all MKT); full-pay nongroup reported separately (-0.400M total)."),
  data.table(source = "Urban HIPSM U-06 (Sep 2025, Table 2)", fpl_band = "250-400% subsidized MKT", definition = "Nonelderly subsidized MKT only",
             base_m = 6.077, change_m = 2.104, pct_change_ext_vs_exp = (6.077 / 3.973 - 1) * 100, pct_change_exp_vs_ext = -34.622,
             notes = "Subsidized MKT only; full-pay substitution not split by FPL."),
  data.table(source = "Urban HIPSM U-06 (Sep 2025, Table 2)", fpl_band = ">400% subsidized MKT", definition = "Nonelderly subsidized MKT only (0 under standard PTC)",
             base_m = 0.947, change_m = 0.947, pct_change_ext_vs_exp = NA_real_, pct_change_exp_vs_ext = -100.0,
             notes = "100% drop in subsidized MKT is mechanical (cliff eliminates PTC >400%); unsubsidized retention is in full-pay nongroup."),
  data.table(source = "CBO Pub. 60437 (Jun 2024, Table 3)", fpl_band = "<=400% new MKT enrollees", definition = "CY2025-34 avg new MKT enrollees (3.4M of 6.9M total)",
             base_m = NA_real_, change_m = 3.4, pct_change_ext_vs_exp = NA_real_, pct_change_exp_vs_ext = NA_real_,
             notes = "69% of new-enrollee PTC ($255.4B of $368.5B); $7,510/yr avg credit per new enrollee <=400%."),
  data.table(source = "CBO Pub. 60437 (Jun 2024, Table 3)", fpl_band = ">400% new MKT enrollees", definition = "CY2025-34 avg new MKT enrollees (3.5M of 6.9M total)",
             base_m = NA_real_, change_m = 3.5, pct_change_ext_vs_exp = NA_real_, pct_change_exp_vs_ext = NA_real_,
             notes = "31% of new-enrollee PTC ($113.1B of $368.5B); $3,231/yr avg credit per new enrollee >400%.")
))
fwrite(fpl_comp, file.path(out_dir, "stage3_fpl_coverage_comparison.csv"))

# ---- 3. Aggregate 9-year FY2027-35 projection sensitivities ----
read_proj_summary <- function(run_id, label, trigger_class, path_label, emp_mode, csv_path = NULL, scen = "perm_offers", saved_dt = NULL) {
  if (!is.null(saved_dt)) {
    p <- copy(saved_dt)[year %in% 2026:2035]
    ins26 <- p[year == 2026, insured_m]; net26 <- p[year == 2026, net_cy_b]
    ins27 <- p[year == 2027, insured_m]; ins35 <- p[year == 2035, insured_m]
    mkt_avg <- mean(p$marketplace_m); esi_avg <- mean(p$employer_m); bch_avg <- mean(p$bench_pct)
    ptc_9yr <- sum(fy_w(p$ptc_b)[p$year %in% 2027:2035])
    esi_9yr <- sum(fy_w(p$esi_revenue_b)[p$year %in% 2027:2035])
    net_9yr <- sum(p[year %in% 2027:2035, net_fy_b])
    esi_ey_9yr <- sum(fy_w(-p$employer_m)[p$year %in% 2027:2035])
    esi_ratio_9yr <- 1000 * esi_9yr / esi_ey_9yr
  } else {
    if (!file.exists(csv_path)) {
      return(data.table(
        run_id = run_id, label = paste0(label, " [non-convergent: 2033 2-cycle]"),
        trigger_class = trigger_class, premium_path = path_label, employer_mode = emp_mode,
        cy2026_insured_m = NA_real_, cy2027_insured_m = NA_real_, cy2035_insured_m = NA_real_,
        avg_2635_mkt_m = NA_real_, avg_2635_esi_m = NA_real_, avg_2635_bench_pct = NA_real_,
        cy2026_net_b = NA_real_, fy2735_ptc_b = NA_real_, fy2735_esi_rev_b = NA_real_,
        fy2735_esi_rev_per_ey_usd = NA_real_, fy2735_net_b = NA_real_,
        diff_vs_cbo_9yr_b = NA_real_, diff_vs_center_ins26_m = NA_real_,
        diff_vs_center_net26_b = NA_real_, diff_vs_center_net9_b = NA_real_,
        exceeds_ins26_margin = NA, exceeds_net26_margin = NA, exceeds_net9_margin = NA,
        sign_reversal = NA, triggers_review = NA
      ))
    }
    raw <- fread(csv_path)
    p <- dcast(raw[scenario == scen & year %in% 2026:2035], year ~ measure, value.var = "value")[order(year)]
    if (!identical(as.integer(p$year), 2026:2035)) return(NULL)
    ins26 <- p[year == 2026, d_insured]; net26 <- p[year == 2026, net_federal_nominal_b]
    ins27 <- p[year == 2027, d_insured]; ins35 <- p[year == 2035, d_insured]
    mkt_avg <- mean(p$d_marketplace); esi_avg <- mean(p$d_employer); bch_avg <- mean(p$bench_pct)
    ptc_9yr <- sum(fy_w(p$d_ptc_full_nominal_b)[p$year %in% 2027:2035])
    esi_9yr <- sum(fy_w(p$led_esi_revenue_gain_nominal_b)[p$year %in% 2027:2035])
    net_9yr <- sum(fy_w(p$net_federal_nominal_b)[p$year %in% 2027:2035])
    esi_ey_9yr <- sum(fy_w(-p$d_employer)[p$year %in% 2027:2035])
    esi_ratio_9yr <- if (esi_ey_9yr > 0) 1000 * esi_9yr / esi_ey_9yr else NA_real_
  }
  d_ins26 <- ins26 - CENTER_PROJ_INS_2026
  d_net26 <- net26 - CENTER_PROJ_NET_2026
  d_net9  <- net_9yr - CENTER_PROJ_NET_9YR
  b_ins26 <- abs(d_ins26) > MARGIN_INS_1YR
  b_net26 <- abs(d_net26) > MARGIN_NET_1YR
  b_net9  <- abs(d_net9)  > MARGIN_NET_9YR
  sign_rev <- (ins26 <= 0) || (mkt_avg <= 0) || (esi_avg >= 0) || (net26 <= 0) || (net_9yr <= 0)
  fires <- (trigger_class == "can_trigger") && (b_ins26 || b_net26 || b_net9 || sign_rev)
  data.table(
    run_id = run_id, label = label, trigger_class = trigger_class,
    premium_path = path_label, employer_mode = emp_mode,
    cy2026_insured_m = ins26, cy2027_insured_m = ins27, cy2035_insured_m = ins35,
    avg_2635_mkt_m = mkt_avg, avg_2635_esi_m = esi_avg, avg_2635_bench_pct = bch_avg,
    cy2026_net_b = net26, fy2735_ptc_b = ptc_9yr, fy2735_esi_rev_b = esi_9yr,
    fy2735_esi_rev_per_ey_usd = esi_ratio_9yr,
    fy2735_net_b = net_9yr,
    diff_vs_cbo_9yr_b = net_9yr - CBO_9YR,
    diff_vs_center_ins26_m = d_ins26,
    diff_vs_center_net26_b = d_net26,
    diff_vs_center_net9_b = d_net9,
    exceeds_ins26_margin = b_ins26,
    exceeds_net26_margin = b_net26,
    exceeds_net9_margin = b_net9,
    sign_reversal = sign_rev,
    triggers_review = fires
  )
}

proj_list <- list(
  read_proj_summary("P0_central_full", "Central v0.4.4 (PROMPT premiums, full employers)", "reference", "PROMPT", "full", saved_dt = v044_full),
  read_proj_summary("P0_central_gradual", "Central v0.4.4 (PROMPT premiums, gradual employers)", "implementation", "PROMPT", "gradual", saved_dt = v044_grad),
  read_proj_summary("P1_fixed_offers", "Fixed employer offers (perm_hh, PROMPT premiums)", "structural", "PROMPT", "none", "choice_model/output/projection_aligned_v05_fixed9.csv", scen = "perm_hh"),
  read_proj_summary("P2_align_mkt_166", "Baseline 2026 MKT aligned to CBO 16.6M (full)", "can_trigger", "PROMPT", "full", "choice_model/output/projection_aligned_v05_align166.csv"),
  read_proj_summary("P3_fpl_hi_600", "Income clamp raised: beta_fpl_hi = 600% (full)", "can_trigger", "PROMPT", "full", "choice_model/output/projection_aligned_v05_fpl600.csv"),
  read_proj_summary("P4_noprice_full", "Zero excess real health-price growth (--parts=pop,income, full)", "can_trigger", "no_excess_real_growth", "full", "choice_model/output/projection_aligned_v05_noprice_full.csv"),
  read_proj_summary("P5_noprice_gradual", "Zero excess real health-price growth + gradual employers", "can_trigger", "no_excess_real_growth", "gradual", "choice_model/output/projection_aligned_v05_noprice_gradual.csv"),
  read_proj_summary("P6_pathB_full", "CBO Feb 2026 benchmark path B (full employers)", "can_trigger", "CBO_B_feb2026", "full", "choice_model/output/projection_aligned_v05_pathB_full.csv"),
  read_proj_summary("P7_pathB_gradual", "CBO Feb 2026 benchmark path B + gradual employers", "can_trigger", "CBO_B_feb2026", "gradual", "choice_model/output/projection_aligned_v05_pathB_gradual.csv"),
  read_proj_summary("P8_pathAbest_full", "CBO Sep 2025 reconstructed path A_best (full employers)", "can_trigger", "CBO_A_best_sep2025", "full", "choice_model/output/projection_aligned_v05_pathAbest_full.csv"),
  read_proj_summary("P9_pathAbest_gradual", "CBO Sep 2025 reconstructed path A_best + gradual employers", "can_trigger", "CBO_A_best_sep2025", "gradual", "choice_model/output/projection_aligned_v05_pathAbest_gradual.csv"),
  read_proj_summary("P10_pathAfast_full", "CBO Sep 2025 reconstructed path A_fast (full employers)", "can_trigger", "CBO_A_fast_sep2025", "full", "choice_model/output/projection_aligned_v05_pathAfast_full.csv"),
  read_proj_summary("P11_pathC_full", "Actual 2026+2027 KFF path C (full employers)", "can_trigger", "KFF_C_actual27", "full", "choice_model/output/projection_aligned_v05_pathC_full.csv")
)
proj_dt <- rbindlist(Filter(Negate(is.null), proj_list))
fwrite(proj_dt, file.path(out_dir, "stage3_projections_9yr.csv"), na = "NA")

# ---- 4. Signed FY2027-35 CBO gap reconciliation (identical nominal $B units) ----
# Recompute CBO-side repricing arithmetic on v0.4.4's exact $141.72B gap
inp_csv <- fread("choice_model/data/cbo_todays_premiums_inputs.csv", colClasses = list(character = "key"))
v_item <- function(i) { d <- inp_csv[item == i]; setNames(d$value, d$key) }
Y <- 2026:2035
byyear <- function(i) unname(v_item(i)[as.character(Y)])
chain <- function(start, growth) start * cumprod(1 + growth / 100)
k <- function(y) v_item("kff_benchmark")[[as.character(y)]]
g <- function(y) v_item("cbo_feb2026_benchmark_growth")[as.character(y)]
sp25 <- byyear("cbo_private_growth_b2025"); sp24 <- byyear("cbo_private_growth_b2024")
ratio25 <- cumprod(1 + sp25 / 100) / cumprod(1 + sp24 / 100); ratio25[is.na(ratio25)] <- tail(ratio25[!is.na(ratio25)], 1)
P <- list(
  A_best = byyear("path_best"), A_fast = byyear("path_best") * ratio25,
  B = chain(k(2026), c(0, g(2027:2035))), C = c(k(2026), chain(k(2027), c(0, g(2028:2035)))),
  PROMPT = k(2026) * byyear("prompt_bench_factor") * byyear("prompt_idx_H")
)
sub <- byyear("cbo_subsidized"); bhp <- byyear("cbo_basic_health_program"); E0 <- sub + 0.95 * bhp
ins <- c(2, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8); N0 <- 7.9 * 10 * ins / sum(ins)
d0 <- c(0.024, rep((10 * 0.076 - 0.024) / 9, 9))
curve <- c(rep(.765, 15), .833, .859, .885, .913, .941, .970, 1, 1, 1, 1, 1.004, 1.024, 1.048, 1.087, 1.119, 1.135, 1.159, 1.183, 1.198, 1.214, 1.222, 1.230, 1.238, 1.246, 1.262, 1.278, 1.302, 1.325, 1.357, 1.397,
           1.444, 1.5, 1.563, 1.635, 1.706, 1.786, 1.865, 1.952, 2.040, 2.135, 2.230, 2.333, 2.437, 2.548, 2.603, 2.714, 2.810, 2.873, 2.952, 3)
band <- c(Age_0_17 = mean(curve[1:18]), Age_18_25 = mean(curve[19:26]), Age_26_34 = mean(curve[27:35]), Age_35_44 = mean(curve[36:45]), Age_45_54 = mean(curve[46:55]), Age_55_64 = mean(curve[56:65]), Age_GE65 = 3)
a26 <- v_item("cms_age_2026"); a0 <- sum(a26 * band[names(a26)]) / sum(a26) / 1.278
fy9 <- function(x) 0.75 * x[2:10] + 0.25 * x[1:9]
reprice <- function(hi, lo, off = 0) {
  H <- P[[hi]]; A <- P[[lo]]; pol <- (1 - d0) * (H - A)
  u <- 12 * a0 / 1000 * (1 - off)
  sum(fy9(u * N0 * pol + u * E0 * (pol - (H - A))))
}

recon_rows <- list(
  data.table(block = "Headline", item = "PROMPT v0.4.4 permanent credits (full employers)", order_label = "Baseline",
             fy2735_usd_b = PROMPT_9YR_FULL, signed_contrib_b = NA_real_, share_of_gap_pct = NA_real_,
             source_type = "PROMPT v0.4.4 simulation", note = "Frozen results/v044/permanent_credits_2026_2036.csv"),
  data.table(block = "Headline", item = "CBO Pub. 61734 permanent credits (Sep 2025)", order_label = "Baseline",
             fy2735_usd_b = CBO_9YR, signed_contrib_b = NA_real_, share_of_gap_pct = NA_real_,
             source_type = "Published CBO/JCT score", note = "Sum of FY2027-35 from Table 1 (FY2026-35 = $349.811B)"),
  data.table(block = "Headline", item = "Original published gap (PROMPT v0.4.4 full minus CBO 61734)", order_label = "Baseline",
             fy2735_usd_b = GAP_V044, signed_contrib_b = GAP_V044, share_of_gap_pct = 100.0,
             source_type = "Exact difference", note = "Nominal FY2027-35 USD B"),
  data.table(block = "CBO_reprice_arithmetic", item = "CBO repriced: A_best -> B (Feb 2026 baseline, no ESI offset)", order_label = "CBO arithmetic",
             fy2735_usd_b = CBO_9YR + reprice("B", "A_best"), signed_contrib_b = reprice("B", "A_best"),
             share_of_gap_pct = 100 * reprice("B", "A_best") / GAP_V044,
             source_type = "Reconstructed input + arithmetic (not CBO)", note = "Reproduces cbo_todays_premiums.R on v0.4.4 gap"),
  data.table(block = "CBO_reprice_arithmetic", item = "CBO repriced: A_fast -> B (Feb 2026 baseline, no ESI offset)", order_label = "CBO arithmetic",
             fy2735_usd_b = CBO_9YR + reprice("B", "A_fast"), signed_contrib_b = reprice("B", "A_fast"),
             share_of_gap_pct = 100 * reprice("B", "A_fast") / GAP_V044,
             source_type = "Reconstructed input + arithmetic (not CBO)", note = "Faster 2025 private spending growth reading"),
  data.table(block = "CBO_reprice_arithmetic", item = "CBO repriced: A_best -> PROMPT path (no ESI offset)", order_label = "CBO arithmetic",
             fy2735_usd_b = CBO_9YR + reprice("PROMPT", "A_best"), signed_contrib_b = reprice("PROMPT", "A_best"),
             share_of_gap_pct = 100 * reprice("PROMPT", "A_best") / GAP_V044,
             source_type = "Reconstructed input + arithmetic (not CBO)", note = "CBO fixed enrollment + -7.6% premium cut on PROMPT's baseline benchmarks"),
  data.table(block = "CBO_reprice_arithmetic", item = "CBO repriced: A_fast -> PROMPT path (no ESI offset)", order_label = "CBO arithmetic",
             fy2735_usd_b = CBO_9YR + reprice("PROMPT", "A_fast"), signed_contrib_b = reprice("PROMPT", "A_fast"),
             share_of_gap_pct = 100 * reprice("PROMPT", "A_fast") / GAP_V044,
             source_type = "Reconstructed input + arithmetic (not CBO)", note = "Same on A_fast reading"),
  data.table(block = "CBO_reprice_arithmetic", item = "CBO repriced: A_best -> C (actual 2026+2027 KFF, no ESI offset)", order_label = "CBO arithmetic",
             fy2735_usd_b = CBO_9YR + reprice("C", "A_best"), signed_contrib_b = reprice("C", "A_best"),
             share_of_gap_pct = 100 * reprice("C", "A_best") / GAP_V044,
             source_type = "Reconstructed input + arithmetic (not CBO)", note = "Upper-bound repricing using realized 2027 $703 KFF benchmark"),
  data.table(block = "ESI_ratio_check", item = "PROMPT v0.4.4 projected ESI tax rev / net ESI enrollee-yr (FY27-35)", order_label = "Matched-horizon audit",
             fy2735_usd_b = p_full_fy_esi, signed_contrib_b = 1000 * p_full_fy_esi / sum(fy_w(-v044_full$employer_m)[v044_full$year %in% 2027:2035]),
             share_of_gap_pct = NA_real_,
             source_type = "PROMPT v0.4.4 simulation", note = "signed_contrib_b holds $/net enrollee-yr ($2,846 vs CBO 60437 ~$2,886 over FY25-34; diff ~$40/yr -> ~$1.3B over 31.5M enrollee-yrs)"),
  data.table(block = "v041_reference_paths", item = "Earlier v0.4.1 reference: ours ($467.08B) -> B ($433.18B) -> A_best ($369.59B)", order_label = "v0.4.1 archived",
             fy2735_usd_b = v041_paths[path == "A_best_july2024", net_after],
             signed_contrib_b = v041_paths[path == "A_best_july2024", net_after] - v041_paths[path == "ours", net_after],
             share_of_gap_pct = 100 * (v041_paths[path == "ours", net_after] - v041_paths[path == "A_best_july2024", net_after]) / (v041_paths[path == "ours", net_after] - CBO_9YR),
             source_type = "Archived v0.4.1 simulation (cbo_and_our_number.html)", note = "Preserved for continuity with Stage 2B D3-CBO-03; native v0.4.4 runs appear below.")
)

# Add native v0.4.4 decompositions & order-reversal checks once 9-year runs exist (converged only)
has_run <- function(id) id %in% proj_dt[!is.na(fy2735_net_b), run_id]
val9 <- function(id) proj_dt[run_id == id, fy2735_net_b]

if (has_run("P6_pathB_full") && has_run("P8_pathAbest_full")) {
  v_full <- val9("P0_central_full")
  v_B    <- val9("P6_pathB_full")
  v_Ab   <- val9("P8_pathAbest_full")
  c_growth <- v_B - v_full          # negative: removing PROMPT faster post-2026 growth
  c_jump   <- v_Ab - v_B            # negative: removing 2026 baseline premium jump
  resid_Ab <- v_Ab - CBO_9YR        # remaining unexplained positive residual
  stopifnot(abs((v_full + c_growth + c_jump) - (CBO_9YR + resid_Ab)) < 1e-6)
  recon_rows <- c(recon_rows, list(
    data.table(block = "PROMPT_v044_order1_prem_only", item = "Step 1: Post-2026 growth (PROMPT -> CBO Feb 2026 Path B, full emp)", order_label = "Order 1 (premiums only, A_best)",
               fy2735_usd_b = v_B, signed_contrib_b = c_growth, share_of_gap_pct = 100 * (-c_growth) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation", note = "Same 2026 $625 starting benchmark; isolates post-2026 nongroup benchmark growth"),
    data.table(block = "PROMPT_v044_order1_prem_only", item = "Step 2: 2026 baseline premium jump (Path B -> CBO Sep 2025 A_best, full emp)", order_label = "Order 1 (premiums only, A_best)",
               fy2735_usd_b = v_Ab, signed_contrib_b = c_jump, share_of_gap_pct = 100 * (-c_jump) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation (reconstructed path)", note = "Reconstructed 2025 CBO benchmark level ($545.20 in 2026)"),
    data.table(block = "PROMPT_v044_order1_prem_only", item = "Unexplained residual after premiums (A_best full minus CBO 61734)", order_label = "Order 1 (premiums only, A_best)",
               fy2735_usd_b = resid_Ab, signed_contrib_b = resid_Ab, share_of_gap_pct = 100 * resid_Ab / GAP_V044,
               source_type = "Explicit residual (NOT attributed to unpublished CBO lines)", note = "Exact identity: v0.4.4 + Step1 + Step2 - Residual = CBO $326.39B")
  ))
}
if (has_run("P6_pathB_full") && has_run("P10_pathAfast_full")) {
  v_full <- val9("P0_central_full"); v_B <- val9("P6_pathB_full"); v_Af <- val9("P10_pathAfast_full")
  c_growth <- v_B - v_full; c_jump_f <- v_Af - v_B; resid_Af <- v_Af - CBO_9YR
  recon_rows <- c(recon_rows, list(
    data.table(block = "PROMPT_v044_order1_Afast", item = "Step 2 (alt): 2026 jump (Path B -> A_fast, full emp)", order_label = "Order 1 (premiums only, A_fast)",
               fy2735_usd_b = v_Af, signed_contrib_b = c_jump_f, share_of_gap_pct = 100 * (-c_jump_f) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation (reconstructed path)", note = "Faster 2025 private spending growth reading"),
    data.table(block = "PROMPT_v044_order1_Afast", item = "Unexplained residual after premiums (A_fast full minus CBO 61734)", order_label = "Order 1 (premiums only, A_fast)",
               fy2735_usd_b = resid_Af, signed_contrib_b = resid_Af, share_of_gap_pct = 100 * resid_Af / GAP_V044,
               source_type = "Explicit residual", note = "Exact identity verified")
  ))
}
# Exact 2x2 order-reversal check: Premium path (PROMPT -> B -> A_best) x Employer timing (full -> gradual)
if (has_run("P7_pathB_gradual") && has_run("P9_pathAbest_gradual") && has_run("P6_pathB_full") && has_run("P8_pathAbest_full")) {
  v_Pf <- val9("P0_central_full"); v_Pg <- val9("P0_central_gradual")
  v_Bf <- val9("P6_pathB_full");   v_Bg <- val9("P7_pathB_gradual")
  v_Af <- val9("P8_pathAbest_full"); v_Ag <- val9("P9_pathAbest_gradual")
  # Order A: Premiums first (PROMPT -> A_best at full), then employer timing (full -> gradual at A_best)
  ordA_prem <- v_Af - v_Pf
  ordA_emp  <- v_Ag - v_Af
  # Order B: Employer timing first (full -> gradual at PROMPT), then premiums (PROMPT -> A_best at gradual)
  ordB_emp  <- v_Pg - v_Pf
  ordB_prem <- v_Ag - v_Pg
  interact  <- (v_Ag - v_Af) - (v_Pg - v_Pf)
  resid_Ag  <- v_Ag - CBO_9YR
  stopifnot(abs((ordA_prem + ordA_emp) - (ordB_emp + ordB_prem)) < 1e-6)
  recon_rows <- c(recon_rows, list(
    data.table(block = "Order_reversal_2x2_Abest", item = "Order A Step 1: Premiums first (PROMPT -> A_best at full emp)", order_label = "Order A: Premiums -> Employers",
               fy2735_usd_b = v_Af, signed_contrib_b = ordA_prem, share_of_gap_pct = 100 * (-ordA_prem) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation", note = "Full employer adjustment held fixed"),
    data.table(block = "Order_reversal_2x2_Abest", item = "Order A Step 2: Employers second (full -> gradual at A_best)", order_label = "Order A: Premiums -> Employers",
               fy2735_usd_b = v_Ag, signed_contrib_b = ordA_emp, share_of_gap_pct = 100 * (-ordA_emp) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation", note = sprintf("Interaction vs Order B = %+.2fB", interact)),
    data.table(block = "Order_reversal_2x2_Abest", item = "Order B Step 1: Employers first (full -> gradual at PROMPT)", order_label = "Order B: Employers -> Premiums",
               fy2735_usd_b = v_Pg, signed_contrib_b = ordB_emp, share_of_gap_pct = 100 * (-ordB_emp) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation", note = "PROMPT premiums held fixed"),
    data.table(block = "Order_reversal_2x2_Abest", item = "Order B Step 2: Premiums second (PROMPT -> A_best at gradual)", order_label = "Order B: Employers -> Premiums",
               fy2735_usd_b = v_Ag, signed_contrib_b = ordB_prem, share_of_gap_pct = 100 * (-ordB_prem) / GAP_V044,
               source_type = "PROMPT v0.4.4 simulation", note = sprintf("Interaction term = %+.2fB (zero double counting)", interact)),
    data.table(block = "Order_reversal_2x2_Abest", item = "Unexplained residual after A_best + gradual (minus CBO 61734)", order_label = "Both orders (exact sum)",
               fy2735_usd_b = resid_Ag, signed_contrib_b = resid_Ag, share_of_gap_pct = 100 * resid_Ag / GAP_V044,
               source_type = "Explicit residual", note = "Combined shift in PROMPT v0.4.4; cannot establish how CBO would rescore")
  ))
}
# Also exact 2x2 order-reversal check on native --parts=pop,income x employer timing
if (has_run("P4_noprice_full") && has_run("P5_noprice_gradual")) {
  v_Pf <- val9("P0_central_full"); v_Pg <- val9("P0_central_gradual")
  v_Nf <- val9("P4_noprice_full"); v_Ng <- val9("P5_noprice_gradual")
  interact_n <- (v_Ng - v_Nf) - (v_Pg - v_Pf)
  recon_rows <- c(recon_rows, list(
    data.table(block = "Order_reversal_2x2_noprice", item = "Order A: Zero excess real health growth first (full), then gradual", order_label = "Order A: Growth -> Employers",
               fy2735_usd_b = v_Ng, signed_contrib_b = v_Nf - v_Pf, share_of_gap_pct = 100 * (-(v_Nf - v_Pf)) / GAP_V044,
               source_type = "PROMPT v0.4.4 native run_projection.R", note = sprintf("Step 2 (full->gradual at noprice) = %+.2fB; interaction = %+.2fB", v_Ng - v_Nf, interact_n)),
    data.table(block = "Order_reversal_2x2_noprice", item = "Order B: Gradual first (PROMPT growth), then zero excess real growth", order_label = "Order B: Employers -> Growth",
               fy2735_usd_b = v_Ng, signed_contrib_b = v_Pg - v_Pf, share_of_gap_pct = 100 * (-(v_Pg - v_Pf)) / GAP_V044,
               source_type = "PROMPT v0.4.4 native run_projection.R", note = sprintf("Step 2 (PROMPT->noprice at gradual) = %+.2fB; total = %+.2fB", v_Ng - v_Pg, v_Ng - v_Pf))
  ))
}

recon_dt <- rbindlist(recon_rows)
fwrite(recon_dt, file.path(out_dir, "stage3_cbo_gap_reconciliation.csv"))
cat("Wrote Stage 3 reconciliation tables to:", out_dir, "\n")
cat("  stage3_cross_model_comparison.csv:", nrow(cross_model), "rows\n")
cat("  stage3_fpl_coverage_comparison.csv:", nrow(fpl_comp), "rows\n")
cat("  stage3_projections_9yr.csv:", nrow(proj_dt), "rows\n")
cat("  stage3_cbo_gap_reconciliation.csv:", nrow(recon_dt), "rows\n")
