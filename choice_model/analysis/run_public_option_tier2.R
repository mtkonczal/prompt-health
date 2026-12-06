# =============================================================================
# run_public_option_tier2.R
# Wave 3B analysis script: Tier-2 Structural Public Option (on-exchange MKT
# separated from unsubsidized OFF, network/stigma shifter delta_po, full
# net-deficit ledger accounting) compared side-by-side against Tier-1 and
# Neale Mahoney (Nov 10, 2026).
#
# Run from repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_public_option_tier2.R
#
# Outputs:
#   choice_model/output/po_tier2_grid.csv
#   choice_model/output/po_tier2_10yr_table.csv
# =============================================================================

suppressPackageStartupMessages({
  library(data.table)
})
data.table::setDTthreads(1L)

root <- normalizePath(".")
r_dir <- file.path(root, "choice_model/R")
for (f in sort(list.files(r_dir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

cat("=== Tier-2 Structural Public Option vs Tier-1 & Mahoney (2026) ===\n")
t0 <- Sys.time()

# 1. Calibrate s14 baseline via calibrate_baseline() (for ledger_compute compatibility)
prm <- cm_params("s14")
p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v4.rds"))
scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_en <- scheds$enhanced

base_cal <- calibrate_baseline(p, prm, sched_cl)
cat(sprintf("Baseline calibrated in %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))

# 2. Solve EPTC-only reference states under Tier-2 on-exchange pool (no PO, delta_po = 0)
po_none <- po_struct_params("custom", po_blended_rate = 1.50, mkt_blended_rate = 1.50,
                            priv_admin_load = 0.13, po_admin_load = 0.13,
                            util_mult = 1.0, bench_passthrough = 1.0, delta_po = 0, fac_off = 1.0)
ref_hh <- po_struct_run(base_cal, sched_en, po_none, kappa = 0)
ref_eo <- po_struct_run(base_cal, sched_en, po_none, kappa = prm$offer_kappa)

cat(sprintf("EPTC-only Tier-2 ref: HH PTC=$%.2fB (net=$%.2fB, phi=%.4f); EO PTC=$%.2fB (net=$%.2fB, phi=%.4f)\n",
            ref_hh$ptc_B, ref_hh$net_deficit_vs_cl_B, ref_hh$phi,
            ref_eo$ptc_B, ref_eo$net_deficit_vs_cl_B, ref_eo$phi))

# 3. Tier-2 structural grid:
#    - Preset: mahoney_125_110 vs mahoney_100_100
#    - Benchmark pass-through psi: 1.00 (Mahoney statutory) vs 0.50 (partial SLCSP)
#    - Utilization offset u: 1.00 vs 1.06
#    - Network/stigma shifter delta_po: 0, -300, -600 ($/yr per MKT-covered person)
#    - Employer offers: FALSE (HH-only) vs TRUE (permanent)
#    To keep runtime crisp (~4-5 min), run full psi x u x eo at delta_po = 0,
#    plus delta_po = -300, -600 at headline (psi=1.0, u=1.0, eo=TRUE).
g_main <- data.table::CJ(
  preset = c("mahoney_125_110", "mahoney_100_100"),
  psi    = c(1.00, 0.50),
  util   = c(1.00, 1.06),
  delta_po = 0,
  eo     = c(FALSE, TRUE)
)
g_stigma <- data.table::CJ(
  preset = c("mahoney_125_110", "mahoney_100_100"),
  psi    = 1.00,
  util   = 1.00,
  delta_po = c(-300, -600),
  eo     = TRUE
)
grid <- rbind(g_main, g_stigma)

res_list <- vector("list", nrow(grid))
for (i in seq_len(nrow(grid))) {
  g <- grid[i]
  po <- po_struct_params(g$preset, bench_passthrough = g$psi, util_mult = g$util,
                         delta_po = g$delta_po, fac_off = 1.0)
  kap <- if (g$eo) prm$offer_kappa else 0
  ref <- if (g$eo) ref_eo else ref_hh

  st <- po_struct_run(base_cal, sched_en, po, kappa = kap, verbose = FALSE)
  pct_ptc_save <- 100 * (1 - st$ptc_B / ref$ptc_B)

  res_list[[i]] <- data.table::data.table(
    preset              = g$preset,
    psi_passthrough     = g$psi,
    util_mult           = g$util,
    delta_po            = g$delta_po,
    employer_offers     = g$eo,
    m_po                = round(st$cost$m_po, 4),
    phi_bench           = round(st$phi, 4),
    phi_std             = round(st$phi_std, 4),
    csr_load            = round(st$csr_load, 4),
    ptc_B               = round(st$ptc_B, 2),
    ptc_ref_B           = round(ref$ptc_B, 2),
    pct_ptc_saving      = round(pct_ptc_save, 2),
    d_uninsured_m       = round(st$enr[["UN"]] - ref$enr[["UN"]], 3),
    d_mkt_m             = round(st$enr[["MKT"]] - ref$enr[["MKT"]], 3),
    d_off_m             = round(st$enr[["OFF"]] - ref$enr[["OFF"]], 3),
    d_esi_m             = round(st$enr[["ESI"]] - ref$enr[["ESI"]], 3),
    d_mcd_m             = round(st$enr[["MCD"]] - ref$enr[["MCD"]], 3),
    offers_lost_m       = round(st$offers_lost_m, 3),
    d_ptc_vs_eptc_B     = round(st$ptc_B - ref$ptc_B, 2),
    d_mcd_vs_eptc_B     = round(st$d_mcd_vs_cl_B - ref$d_mcd_vs_cl_B, 2),
    d_esi_rev_vs_eptc_B = round(st$esi_rev_gain_vs_cl_B - ref$esi_rev_gain_vs_cl_B, 2),
    d_net_def_vs_eptc_B = round(st$net_deficit_vs_cl_B - ref$net_deficit_vs_cl_B, 2),
    net_def_vs_cl_B     = round(st$net_deficit_vs_cl_B, 2)
  )
  cat(sprintf("[%2d/%2d] %-16s psi=%.2f u=%.2f dPO=%4.0f eo=%-5s -> phi=%.3f PTC_save=%.1f%% dESI=%.2fM dOFF=%.2fM dNet=$%.1fB\n",
              i, nrow(grid), g$preset, g$psi, g$util, g$delta_po, g$eo,
              st$phi, pct_ptc_save,
              st$enr[["ESI"]] - ref$enr[["ESI"]],
              st$enr[["OFF"]] - ref$enr[["OFF"]],
              st$net_deficit_vs_cl_B - ref$net_deficit_vs_cl_B))
}

grid_dt <- data.table::rbindlist(res_list)
out_dir <- file.path(root, "choice_model/output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
data.table::fwrite(grid_dt, file.path(out_dir, "po_tier2_grid.csv"))

# 4. Build Mahoney FY2027-2036 15-row table using Tier-2 headline (psi=1, u=1, delta_po=0, eo=TRUE)
s125 <- grid_dt[preset == "mahoney_125_110" & psi_passthrough == 1.00 & util_mult == 1.00 & delta_po == 0 & employer_offers == TRUE, pct_ptc_saving] / 100
s100 <- grid_dt[preset == "mahoney_100_100" & psi_passthrough == 1.00 & util_mult == 1.00 & delta_po == 0 & employer_offers == TRUE, pct_ptc_saving] / 100

tab_mahoney <- po_mahoney_10yr_table(0.20, 0.30)
tab_t2      <- po_mahoney_10yr_table(s125, s100)
tab_cmp <- merge(
  tab_mahoney[, .(eptc_design, po_option, mahoney_FY27_36 = FY27_36_tot)],
  tab_t2[, .(eptc_design, po_option, tier2_FY27_36 = FY27_36_tot)],
  by = c("eptc_design", "po_option"), sort = FALSE
)
data.table::fwrite(tab_cmp, file.path(out_dir, "po_tier2_10yr_table.csv"))

cat(sprintf("\nTier-2 headline PTC savings (psi=1, u=1, dPO=0, eo=TRUE): 125/110 = %.1f%%; 100/100 = %.1f%%\n",
            100 * s125, 100 * s100))
cat("Wrote choice_model/output/po_tier2_grid.csv and choice_model/output/po_tier2_10yr_table.csv\n")
