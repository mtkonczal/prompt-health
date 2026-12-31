# =============================================================================
# v05_stage3_sensitivities.R
# Pre-registered Stage 3 standalone 1-year enhanced-credits sensitivity suite
# (docs/plans/v05_stage1_feasibility.md Sections 7.1-7.2, frozen at 72d9a78).
#
# Preserves all production v0.4.4 settings untouched; runs each sensitivity in
# memory on a fresh cm_params() copy and evaluates strict trigger bounds against
# standalone v0.4.4 full-response centers (3.074639924M insured, $42.10852051B
# net federal cost; margins +/- 0.75M and +/- $6.0B).
#
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_stage3_sensitivities.R [OUT_DIR]
# =============================================================================

source("choice_model/calibration/gnl_kernel.R")
suppressPackageStartupMessages(library(data.table))
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
invisible(use_gnl_kernel())

args <- commandArgs(TRUE)
out_dir <- if (length(args)) args[1L] else "results/v05"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Frozen Stage 1 Section 7.1 standalone 1-year centers & margins
CENTER_INS_1YR <- 3.074639924
CENTER_NET_1YR <- 42.10852051
MARGIN_INS_1YR <- 0.75
MARGIN_NET_1YR <- 6.0

schedules <- applicable_pct_schedules()
p26_file <- "data/processed/base_file/asec2026_persons_v6_areas.rds"
stopifnot(file.exists(p26_file))

base_prm <- cm_params()
base_beta_vals <- base_prm$beta_age_values

run_one_sens <- function(id, label, trigger_class, prm_ov = list(), offer_mode = "perm") {
  t0 <- proc.time()[["elapsed"]]
  cat(sprintf("  [%s] %s (%s, offers=%s)...\n", id, label, trigger_class, offer_mode))
  prm <- do.call(cm_params, prm_ov)
  p <- readRDS(p26_file)
  bc <- calibrate_baseline(p, prm, schedules$current_law_2026)
  res <- score_policy(bc, list(label = id, sched_scen = schedules$enhanced,
                               offers = list(mode = offer_mode), premium_loop = "solve"))
  pri <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                      convention == "esi_priority" & band == "ALL"]
  any <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                      convention == "any_source" & band == "ALL"]
  stopifnot(abs(sum(pri$change)) < 1e-6)
  stopifnot(abs(sum(any[group != "DUAL_ESI_MCD", change]) - any[group == "DUAL_ESI_MCD", change]) < 1e-6)

  get_chg <- function(dt, g) dt[group == g, change]
  get_bas <- function(dt, g) dt[group == g, base]
  ins_m <- -get_chg(pri, "UN")
  mkt_m <- get_chg(pri, "MKT")
  off_m <- get_chg(pri, "OFF")
  esi_m <- get_chg(pri, "ESI")
  mcd_pri_m <- get_chg(pri, "MCD")
  mcd_any_m <- get_chg(any, "MCD")
  dual_m <- get_chg(any, "DUAL_ESI_MCD")
  base_mkt_m <- as.numeric(get_bas(pri, "MKT")) + as.numeric(proj_held(bc$S, bc$F)[["MKT"]])
  stopifnot(length(base_mkt_m) == 1L, is.finite(base_mkt_m))
  led <- res$ledger
  net_b <- as.numeric(led$net_change_B)
  ptc_b <- as.numeric(led$ptc$change$total_B)
  ptc_out_b <- as.numeric(led$ptc$change$outlay_B)
  ptc_rev_b <- as.numeric(led$ptc$change$revenue_B)
  mcd_b <- as.numeric(led$medicaid$change_B)
  esi_rev_b <- as.numeric(led$esi$revenue_gain_B)
  bhp_b <- if (!is.null(led$bhp_1332)) as.numeric(sum(led$bhp_1332$change)) else 0
  stopifnot(abs(net_b - (ptc_b + mcd_b - esi_rev_b + bhp_b)) < 1e-6)
  offers_lost <- if (!is.null(res$offers) && !is.null(res$offers$offers_lost_m)) as.numeric(res$offers$offers_lost_m) else 0
  bench_pct <- as.numeric(res$premiums$bench_pct)

  diff_ins <- ins_m - CENTER_INS_1YR
  diff_net <- net_b - CENTER_NET_1YR
  breach_ins <- abs(diff_ins) > MARGIN_INS_1YR
  breach_net <- abs(diff_net) > MARGIN_NET_1YR
  sign_rev <- (ins_m <= 0) || (mkt_m <= 0) || (offer_mode != "none" && esi_m >= 0) || (net_b <= 0)
  fires_trigger <- (trigger_class == "can_trigger") && (breach_ins || breach_net || sign_rev)

  elapsed <- proc.time()[["elapsed"]] - t0
  cat(sprintf("      -> insured=+%.3fM (diff=%+.3fM), MKT=+%.3fM, ESI=%.3fM, bench=%.2f%%, net=$%.2fB (diff=%+.2fB) | fires=%s (%.1fs)\n",
              ins_m, diff_ins, mkt_m, esi_m, bench_pct, net_b, diff_net, fires_trigger, elapsed))

  rm(p, bc, res); invisible(gc())
  data.table(
    sens_id = id, label = label, trigger_class = trigger_class, solver = "standalone_1yr",
    offer_mode = offer_mode,
    base_mkt_u65_m = base_mkt_m,
    insured_m = ins_m, mkt_m = mkt_m, off_m = off_m, esi_m = esi_m,
    mcd_esi_priority_m = mcd_pri_m, mcd_any_source_m = mcd_any_m, dual_esi_mcd_m = dual_m,
    offers_lost_m = offers_lost, bench_pct = bench_pct,
    ptc_gross_b = ptc_b, medicaid_b = mcd_b, esi_rev_gain_b = esi_rev_b, bhp_1332_b = bhp_b,
    net_fed_b = net_b,
    diff_vs_center_ins_m = diff_ins, diff_vs_center_net_b = diff_net,
    exceeds_ins_margin = breach_ins, exceeds_net_margin = breach_net,
    sign_reversal = sign_rev, triggers_review = fires_trigger,
    elapsed_s = round(elapsed, 1)
  )
}

cat("=== Running Stage 3 standalone 1-year sensitivity suite ===\n")
results <- rbindlist(list(
  run_one_sens("S0_central_full",   "Central v0.4.4 (full employer response)",           "reference",   list(), "perm"),
  run_one_sens("S0_fixed_offers",   "Central v0.4.4 (fixed employer offers)",            "structural",  list(), "none"),
  run_one_sens("S1_beta_075",       "All-income demand attenuation 0.75x beta_age",      "report_only", list(beta_age_values = base_beta_vals * 0.75), "perm"),
  run_one_sens("S1_beta_050",       "All-income demand attenuation 0.50x beta_age",      "report_only", list(beta_age_values = base_beta_vals * 0.50), "perm"),
  run_one_sens("S2_fpl_hi_600",     "Income clamp raised: beta_fpl_hi = 600%",           "can_trigger", list(beta_fpl_hi = 600), "perm"),
  run_one_sens("S3_eta_low_0762",   "Income slope low: beta_fpl_eta = 0.762",            "can_trigger", list(beta_fpl_eta = 0.762), "perm"),
  run_one_sens("S3_eta_high_0991",  "Income slope high: beta_fpl_eta = 0.991",           "can_trigger", list(beta_fpl_eta = 0.991), "perm"),
  run_one_sens("S4_align_mkt_166",  "Baseline 2026 MKT aligned to CBO 16.6M (full)",     "can_trigger", list(base_align_mkt_u65 = 16.6), "perm"),
  run_one_sens("S4_align_mkt_166f", "Baseline 2026 MKT aligned to CBO 16.6M (fixed)",    "diagnostic",  list(base_align_mkt_u65 = 16.6), "none")
))

# Verify all 9 rows populated and central full reproduces frozen expected_answers.csv within 1e-5
stopifnot(nrow(results) == 9L,
          abs(results[sens_id == "S0_central_full", insured_m] - CENTER_INS_1YR) < 1e-5,
          abs(results[sens_id == "S0_central_full", net_fed_b] - CENTER_NET_1YR) < 1e-5)

fwrite(results, file.path(out_dir, "stage3_sensitivities_1yr.csv"))
cat("\nSaved:", file.path(out_dir, "stage3_sensitivities_1yr.csv"), "\n")
print(results[, .(sens_id, trigger_class, insured_m, esi_m, bench_pct, net_fed_b, diff_vs_center_ins_m, diff_vs_center_net_b, triggers_review)])
