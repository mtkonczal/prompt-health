#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_assemble_scorecard.R
# Deterministically assemble all curated v0.3.5 tables:
#   - results/validation_v2/v035/ladder_v035_all.csv
#   - results/validation_v2/v035/persistence_paths_v035_all.csv
#   - results/validation_v2/v035/persistence_sensitivities_v035_all.csv
#   - results/validation_v2/v035/closed_form_vs_inloop_v035.csv
#   - results/scorecard_v035/policy_scores.csv (6 policies, r=0 converged)
#   - results/scorecard_v035/policy_scores_persistence.csv (4 offer policies, r_w)
#   - results/validation_v2/tier2_real_world_scorecard_v035.csv (if Tier 2 ran)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
vdir <- file.path(root, "results/validation_v2/v035")
sdir <- file.path(root, "results/scorecard_v035")
dir.create(sdir, recursive = TRUE, showWarnings = FALSE)

# 1. Unified attribution ladder
lad_files <- file.path(vdir, c("ladder_v035.csv", "ladder_v035_po.csv", "ladder_v035_mbi.csv"))
stopifnot(all(file.exists(lad_files)))
lad_all <- rbindlist(lapply(lad_files, fread), fill = TRUE)
fwrite(lad_all, file.path(vdir, "ladder_v035_all.csv"))

# 2. Unified primary 10-year persistence paths (strict 1e-8)
path_files <- file.path(vdir, c("persistence_paths_v035.csv", "persistence_paths_v035_po.csv", "persistence_paths_v035_mbi.csv"))
stopifnot(all(file.exists(path_files)))
paths_all <- rbindlist(lapply(path_files, fread), fill = TRUE)
if (!"outer_tol" %in% names(paths_all)) paths_all[, outer_tol := 1e-8]
paths_all[is.na(outer_tol), outer_tol := 1e-8]
stopifnot(all(paths_all[, .N, by = .(policy_id, arm)]$N == 10L))
stopifnot(all(paths_all$outer_gap < 1e-8))
stopifnot(all(abs(paths_all$ledger_residual_b) < 1e-9))
fwrite(paths_all, file.path(vdir, "persistence_paths_v035_all.csv"))

# 3. Unified secondary persistence sensitivities (ePTC 10 arms + trimmed PO 2 arms)
psens_files <- file.path(vdir, c("persistence_sensitivities_v035.csv", "persistence_sensitivities_v035_po.csv"))
stopifnot(all(file.exists(psens_files)))
psens_all <- rbindlist(lapply(psens_files, fread), fill = TRUE)
fwrite(psens_all, file.path(vdir, "persistence_sensitivities_v035_all.csv"))

# 4. Closed-form vs in-loop realized offer share check (all 4 offer-responsive policies)
r_w <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
r0_off <- lad_all[rung == "E4_r0_conv", .(policy_id, off_lost_r0 = offers_lost_m)]
# For eptc_temp, the permanent in-force target shock is eptc_perm's r=0 offer loss
perm_r0_off <- r0_off[policy_id == "eptc_perm", off_lost_r0]
r0_map <- rbindlist(list(
  r0_off[policy_id != "eptc_temp"],
  data.table(policy_id = "eptc_temp", off_lost_r0 = perm_r0_off)
))

cf_dt <- merge(paths_all[arm == "primary_rw", .(policy_id, year, in_force, offers_lost_m, d_insured_m, d_esi_m, net_fed_b)],
               r0_map, by = "policy_id", all.x = TRUE)
cf_dt[, closed_form_share := fifelse(
  policy_id == "eptc_temp" & year > 3L,
  (1 - r_w^3) * r_w^(year - 3L),
  1 - r_w^year
)]
cf_dt[, inloop_share := offers_lost_m / off_lost_r0]
cf_dt[, diff_pp := 100 * (inloop_share - closed_form_share)]
cf_avg <- cf_dt[, .(
  year = 0L, in_force = NA,
  offers_lost_m = mean(offers_lost_m),
  d_insured_m = mean(d_insured_m),
  d_esi_m = mean(d_esi_m),
  net_fed_b = mean(net_fed_b),
  off_lost_r0 = off_lost_r0[1],
  closed_form_share = mean(closed_form_share),
  inloop_share = mean(inloop_share),
  diff_pp = 100 * (mean(inloop_share) - mean(closed_form_share))
), by = policy_id]
cf_out <- rbindlist(list(cf_dt[order(policy_id, year)], cf_avg), use.names = TRUE)
fwrite(cf_out, file.path(vdir, "closed_form_vs_inloop_v035.csv"))

# 5. Unified 6-policy r=0 converged scorecard (results/scorecard_v035/policy_scores.csv)
pl_mk <- fread(file.path(sdir, "policy_scores_pl119_medikids.csv"))
pl_mk[, run_date := as.character(run_date)]
e4_r0 <- lad_all[rung == "E4_r0_conv"]

meta_map <- data.table(
  policy_id = c("eptc_perm", "eptc_temp", "medicare_buyin", "public_option"),
  policy_label = c(
    "Enhanced PTC Extension (Permanent)",
    "Enhanced PTC Extension (Through 2028)",
    "Medicare Buy-In (Age 55+)",
    "Public Option (Marketplace + Small-Group)"
  ),
  timing = c(
    "Long-run limit (r=0, perm offers, conv)",
    "Long-run limit (r=0, temp offers, conv)",
    "Long-run limit (r=0, 2026 base, conv)",
    "Long-run limit (r=0, access=none, conv)"
  )
)

e4_fmt <- merge(meta_map, e4_r0, by = "policy_id", sort = FALSE)
e4_fmt[, `:=`(
  calibration = "L_v035",
  d_un_m = -d_insured_m,
  d_par_m = 0,
  d_mcd_any_m = NA_real_,
  d_dual_m = NA_real_,
  fmap100_b = 0,
  net_fed_1yr_b = net_fed_b,
  run_date = "2026-12-20"
)]

keep_cols <- c(
  "policy_id", "policy_label", "calibration", "timing",
  "d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m", "d_un_m", "d_par_m", "d_mbi_m",
  "d_mcd_any_m", "d_dual_m", "bench_pct",
  "ptc_gross_b", "mcd_fed_b", "esi_excl_b", "esi_on_budget_b", "esi_off_budget_b",
  "fmap100_b", "bhp_1332_b", "po_net_b", "mbi_pool_b", "net_fed_1yr_b",
  "cov_cons_m", "ledger_residual_b", "offers_lost_m", "offers_gained_m",
  "outer_passes", "outer_gap", "elapsed_s", "run_date", "note"
)

sc_r0 <- rbindlist(list(e4_fmt[, ..keep_cols], pl_mk[, ..keep_cols]), use.names = TRUE)
ord_pol <- c("eptc_perm", "eptc_temp", "medicare_buyin", "medikids", "pl119_wr_rd", "public_option")
sc_r0[, ord := match(policy_id, ord_pol)]
setorder(sc_r0, ord)
sc_r0[, ord := NULL]
stopifnot(nrow(sc_r0) == 6L)
stopifnot(all(abs(sc_r0$ledger_residual_b) < 1e-9))
stopifnot(all(abs(sc_r0$cov_cons_m) < 1e-12))
stopifnot(all(sc_r0$outer_gap < 1e-8))
fwrite(sc_r0, file.path(sdir, "policy_scores.csv"))

# 6. Unified 4-policy 10-year persistence summary (results/scorecard_v035/policy_scores_persistence.csv)
p_summ <- paths_all[arm == "primary_rw", .(
  y1_d_ins_m = d_insured_m[year == 1L],
  y1_d_esi_m = d_esi_m[year == 1L],
  y1_off_lost_m = offers_lost_m[year == 1L],
  y1_net_fed_b = net_fed_b[year == 1L],
  y3_d_ins_m = d_insured_m[year == 3L],
  y3_d_esi_m = d_esi_m[year == 3L],
  y3_off_lost_m = offers_lost_m[year == 3L],
  y3_net_fed_b = net_fed_b[year == 3L],
  y5_d_ins_m = d_insured_m[year == 5L],
  y5_d_esi_m = d_esi_m[year == 5L],
  y5_off_lost_m = offers_lost_m[year == 5L],
  y5_net_fed_b = net_fed_b[year == 5L],
  y10_d_ins_m = d_insured_m[year == 10L],
  y10_d_esi_m = d_esi_m[year == 10L],
  y10_off_lost_m = offers_lost_m[year == 10L],
  y10_net_fed_b = net_fed_b[year == 10L],
  avg10_d_ins_m = mean(d_insured_m),
  avg10_d_mkt_m = mean(d_mkt_m),
  avg10_d_esi_m = mean(d_esi_m),
  avg10_d_mcd_m = mean(d_mcd_m),
  avg10_d_off_m = mean(d_off_m),
  avg10_d_mbi_m = mean(d_mbi_m),
  avg10_off_lost_m = mean(offers_lost_m),
  avg10_bench_pct = mean(bench_pct),
  avg10_net_fed_b = mean(net_fed_b),
  avg10_esi_on_b = mean(esi_on_budget_b),
  avg10_esi_off_b = mean(esi_off_budget_b),
  avg3_inforce_d_ins_m = mean(d_insured_m[year <= 3L]),
  avg3_inforce_d_esi_m = mean(d_esi_m[year <= 3L]),
  avg3_inforce_net_fed_b = mean(net_fed_b[year <= 3L]),
  cum7_post_net_fed_b = if (policy_id[1] == "eptc_temp") sum(net_fed_b[year >= 4L]) else NA_real_,
  max_abs_cons_m = max(abs(cov_cons_m)),
  max_abs_ledger_res_b = max(abs(ledger_residual_b)),
  max_outer_gap = max(outer_gap)
), by = policy_id]
fwrite(p_summ, file.path(sdir, "policy_scores_persistence.csv"))

# 7. Copy curated Tier 2 real-world scorecard if generated
t2_src <- file.path(root, "choice_model/output/tier2_v035/tier2_real_world_scorecard.csv")
t2_dst <- file.path(root, "results/validation_v2/tier2_real_world_scorecard_v035.csv")
if (file.exists(t2_src)) {
  file.copy(t2_src, t2_dst, overwrite = TRUE)
  cat("[ASSEMBLE] Copied Tier 2 scorecard -> results/validation_v2/tier2_real_world_scorecard_v035.csv\n")
}

cat("[ASSEMBLE] Policy scores (r=0 converged):\n")
print(sc_r0[, .(policy_id, d_insured_m, d_mkt_m, d_esi_m, offers_lost_m, bench_pct, net_fed_1yr_b, cov_cons_m)])
cat("\n[ASSEMBLE] 10-year persistence summary (primary r_w):\n")
print(p_summ[, .(policy_id, y1_d_ins_m, y10_d_ins_m, avg10_d_ins_m, avg10_d_esi_m, avg10_off_lost_m, avg10_net_fed_b, max_abs_cons_m)])
cat("\n[ASSEMBLE] Closed-form vs in-loop 10-yr average realized offer share:\n")
print(cf_out[year == 0L, .(policy_id, closed_form_pct = round(100 * closed_form_share, 3),
                           inloop_pct = round(100 * inloop_share, 3), diff_pp = round(diff_pp, 3))])
cat("[ASSEMBLE] DONE.\n")
