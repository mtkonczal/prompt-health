# =============================================================================
# run_mahoney_public_option.R
# Wave 2 companion analysis script: Tier-1 Public Option replication and
# stress-test of Neale Mahoney (Nov 10, 2026), "The Case for a Public Option
# on the ACA Marketplace".
#
# Run from repository root (after Wave 1 code-auditor patches land):
#   OMP_NUM_THREADS=1 Rscript choice_model/analysis/run_mahoney_public_option.R
#
# Outputs:
#   choice_model/output/mahoney_po_grid.csv       (2026 steady-state grid)
#   choice_model/output/mahoney_po_10yr_table.csv (FY2027-2036 15-row table)
# =============================================================================

suppressPackageStartupMessages({
  library(data.table)
})
data.table::setDTthreads(1L)

root <- normalizePath(".")
r_dir <- file.path(root, "choice_model/R")

# Source full choice-model stack (including 24_public_option_rf.R)
for (f in sort(list.files(r_dir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

cat("=== Mahoney Public Option Replication & Stress-Test (Tier-1 RF) ===\n")
t0 <- Sys.time()

# 1. Load base file & calibrate s14 baseline
prm <- cm_params("s14")
p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v4.rds"))
scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_en <- scheds$enhanced

plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sched_cl, plans)
F <- setup_families(p, prm, sched_cl, plans)
base <- eval_both(S, F, prm, sched_cl, 1)
V0 <- eo_setup(S, F, prm)
holders <- eo_holders(p, S, F, prm)

cat(sprintf("Baseline calibrated in %.1f s.\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))

# 2. Solve EPTC-only counterfactuals (household-only & permanent employer offers)
eptc_hh <- po_solve_state(S, F, prm, sched_en, base, po = NULL, V0 = V0, kappa = 0)
eptc_eo <- po_solve_state(S, F, prm, sched_en, base, po = NULL, V0 = V0,
                          holders = holders, sched_base = sched_cl,
                          kappa = prm$offer_kappa)

cat(sprintf("EPTC-only (2026 steady state): HH PTC = $%.2fB (phi=%.4f); EO PTC = $%.2fB (phi=%.4f)\n",
            eptc_hh$ptc_B, eptc_hh$phi, eptc_eo$ptc_B, eptc_eo$phi))

# 3. Stress-test grid:
#    - Reimbursement tier: mahoney_125_110 vs mahoney_100_100
#    - Benchmark pass-through psi: 1.00 (Mahoney statutory override) vs 0.50 (partial SLCSP)
#    - Utilization offset u_po: 1.00 (none) vs 1.06 (CBO WP 2020-08 sensitivity)
#    - Employer offers: household-only (kappa=0) vs permanent offer response (kappa=perm)
grid <- data.table::CJ(
  preset = c("mahoney_125_110", "mahoney_100_100"),
  psi    = c(1.00, 0.50),
  util   = c(1.00, 1.06),
  eo     = c(FALSE, TRUE)
)

res_list <- vector("list", nrow(grid))
for (i in seq_len(nrow(grid))) {
  g <- grid[i]
  po <- po_params(g$preset, bench_passthrough = g$psi, util_mult = g$util)
  kap <- if (g$eo) prm$offer_kappa else 0
  ref <- if (g$eo) eptc_eo else eptc_hh

  st <- po_solve_state(
    S, F, prm, sched_en, base, po = po, V0 = V0,
    holders = if (g$eo) holders else NULL,
    sched_base = if (g$eo) sched_cl else NULL,
    kappa = kap, verbose = FALSE
  )

  pct_ptc_save <- 100 * (1 - st$ptc_B / ref$ptc_B)
  res_list[[i]] <- data.table::data.table(
    preset           = g$preset,
    psi_passthrough  = g$psi,
    util_mult        = g$util,
    employer_offers  = g$eo,
    pi_po            = round(st$cost$pi_po, 4),
    c_po             = round(st$cost$c_po, 4),
    m_po             = round(st$cost$m_po, 4),
    phi_bench        = round(st$phi, 4),
    phi_std          = round(st$phi_std, 4),
    csr_load         = round(st$csr_load, 4),
    ptc_B            = round(st$ptc_B, 2),
    ptc_ref_B        = round(ref$ptc_B, 2),
    pct_ptc_saving   = round(pct_ptc_save, 2),
    d_uninsured_m    = round(st$enr[["UN"]] - ref$enr[["UN"]], 3),
    d_mkt_m          = round(st$enr[["MKT"]] - ref$enr[["MKT"]], 3),
    d_esi_m          = round(st$enr[["ESI"]] - ref$enr[["ESI"]], 3)
  )
  cat(sprintf("[%2d/%2d] %-16s psi=%.2f u=%.2f eo=%-5s -> m_po=%.3f phi=%.3f PTC_save=%.1f%%\n",
              i, nrow(grid), g$preset, g$psi, g$util, g$eo,
              st$cost$m_po, st$phi, pct_ptc_save))
}

grid_dt <- data.table::rbindlist(res_list)
out_dir <- file.path(root, "choice_model/output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
data.table::fwrite(grid_dt, file.path(out_dir, "mahoney_po_grid.csv"))

# 4. Build Mahoney FY2027-2036 15-row table using our headline (psi=1, u=1, eo=TRUE) % savings
s125 <- grid_dt[preset == "mahoney_125_110" & psi_passthrough == 1.00 & util_mult == 1.00 & employer_offers == TRUE, pct_ptc_saving] / 100
s100 <- grid_dt[preset == "mahoney_100_100" & psi_passthrough == 1.00 & util_mult == 1.00 & employer_offers == TRUE, pct_ptc_saving] / 100

tab_mahoney <- po_mahoney_10yr_table(0.20, 0.30)
tab_ours    <- po_mahoney_10yr_table(s125, s100)
tab_cmp <- merge(
  tab_mahoney[, .(eptc_design, po_option, mahoney_FY27_36 = FY27_36_tot)],
  tab_ours[, .(eptc_design, po_option, hisim2_FY27_36 = FY27_36_tot)],
  by = c("eptc_design", "po_option"), sort = FALSE
)
data.table::fwrite(tab_cmp, file.path(out_dir, "mahoney_po_10yr_table.csv"))

cat(sprintf("\nHeadline simulated PTC savings (psi=1.0, u=1.0, eo=TRUE): 125/110 = %.1f%% (Mahoney: 20.0%%); 100/100 = %.1f%% (Mahoney: 30.0%%)\n",
            100 * s125, 100 * s100))
cat("Wrote choice_model/output/mahoney_po_grid.csv and choice_model/output/mahoney_po_10yr_table.csv\n")
