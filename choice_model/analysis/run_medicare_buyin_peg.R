# =============================================================================
# run_medicare_buyin_peg.R   (Step 1; pre-registration docs/research/preregistrations/mbi_55_peg_prereg.md)
# Medicare Buy-In at 55, Credit-Peg Arm (Option 2C, 8 cells):
#   P01-P06: design (ffs_medigap, ma_integrated, ffs_bare) x pool (standalone_55_64, pooled_65p), current_law_2026, mbi_ptc_peg = "mbi_premium"
#   P07-P08: ffs_medigap, standalone_55_64, enhanced PTC schedule (incremental to ePTC-only reference), mbi_premium vs aca_silver
# All cells use s14 baseline (asec2026_persons_v4.rds), mbi_ptc_elig = TRUE, COBRA/retiree repricing ON (0.50), mbi_lambda = 0.1.
# Outputs (choice_model/output/, curated copies in results/medicare_buyin_2026-12/peg_comparison/):
#   mbi_peg_grid.csv          one row per cell (coverage, premiums, pools, ledger, singles $0-premium share)
#   mbi_peg_refs.csv          reference states (no buy-in) per PTC schedule (current_law_2026, enhanced)
#   mbi_peg_convergence.csv   outer-solver path of every cell (P, AC, h)
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medicare_buyin_peg.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- cm_base_file(root)
scheds <- applicable_pct_schedules()
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/medicare_buyin_2026-12/peg_comparison")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
el <- function() proc.time()[["elapsed"]] - t00

bc <- calibrate_baseline(readRDS(bf), cm_params("s14"), scheds$current_law_2026, p_file = bf)
cat(sprintf("[%6.0fs] baseline calibrated on current_law_2026\n", el()))

g_cl <- data.table::CJ(design = c("ffs_medigap", "ma_integrated", "ffs_bare"),
                       pool = c("standalone_55_64", "pooled_65p"),
                       sorted = FALSE)
g_cl[, `:=`(sched_name = "current_law_2026", peg = "mbi_premium")]
g_enh <- data.table::data.table(design = "ffs_medigap", pool = "standalone_55_64",
                                sched_name = "enhanced", peg = c("mbi_premium", "aca_silver"))
grid <- rbind(g_cl, g_enh)
grid[, cell := sprintf("P%02d", .I)]
grid[, headline := cell == "P01"]

mkprm <- function(g) {
  cm_params("s14", mbi_on = TRUE, mbi_design = g$design, mbi_pool = g$pool,
            mbi_ptc_elig = TRUE, mbi_ptc_peg = g$peg,
            mbi_cobra_retiree = TRUE, mbi_retiree_share = 0.50, mbi_lambda = 0.1)
}

# Setups per (design, sched_name); references per sched_name (independent of design and peg)
setups <- list(); refs <- list(); ref_rows <- list()
for (i in seq_len(nrow(grid))) {
  g <- grid[i]
  skey <- paste(g$design, g$sched_name, sep = "__")
  if (is.null(setups[[skey]])) {
    setups[[skey]] <- mbi_setup(bc, cm_params("s14", mbi_on = TRUE, mbi_design = g$design), scheds[[g$sched_name]], root)
    cat(sprintf("[%6.0fs] setup %s: eligible %.2fM, P_pop $%.0f, singles AV %.3f\n",
                el(), skey, setups[[skey]]$eligible_m, setups[[skey]]$P_pop, setups[[skey]]$av_singles))
  }
  if (is.null(refs[[g$sched_name]])) {
    B <- setups[[skey]]; B$prm <- mkprm(g)
    refs[[g$sched_name]] <- mbi_reference(B)
  }
}

for (sn in names(refs)) {
  B0 <- setups[[paste("ffs_medigap", sn, sep = "__")]]
  cv <- mbi_coverage(B0, refs[[sn]])$total
  liab <- ledger_liability(bc$S, bc$F)
  pt <- mbi_ptc(B0, refs[[sn]], liab)
  ref_rows[[sn]] <- data.table::data.table(
    sched_name = sn, phi_std = refs[[sn]]$phi_std, phi_silver = refs[[sn]]$factors[["S"]],
    UN_m = cv[["UN"]], MCD_m = cv[["MCD"]], ESI_m = cv[["ESI"]], MKT_m = cv[["MKT"]], OFF_m = cv[["OFF"]],
    ptc_total_B = pt$total_B
  )
}
refs_dt <- data.table::rbindlist(ref_rows)
data.table::fwrite(refs_dt, file.path(out_dir, "mbi_peg_refs.csv"))
cat(sprintf("[%6.0fs] %d reference states solved\n", el(), length(refs)))

rows <- list(); paths <- list()
for (i in seq_len(nrow(grid))) {
  g <- grid[i]; t1 <- el()
  skey <- paste(g$design, g$sched_name, sep = "__")
  B <- setups[[skey]]; B$prm <- mkprm(g); ref <- refs[[g$sched_name]]
  e <- tryCatch(mbi_solve(B, ref), error = function(err) err)
  if (inherits(e, "error")) {
    rows[[i]] <- data.table::data.table(cell = g$cell, design = g$design, pool = g$pool, sched_name = g$sched_name,
                                        peg = g$peg, headline = g$headline, status = paste("VOID:", conditionMessage(e)))
    next
  }
  led <- mbi_ledger(B, e, ref)
  cb <- led$coverage$change_by_band; cs <- led$coverage$scen$by_band
  gv <- function(m, r, c) if (r %in% rownames(m)) m[r, c] else 0
  st <- if (isTRUE(e$outer$converged)) "ok" else if (isTRUE(e$outer$unraveled)) "UNRAVELED" else "VOID: buy-in premium not converged"
  sw <- bc$S$d$wgt; smbi <- e$sP[, "MBI"]
  singles_mbi_m <- sum(sw * smbi) / 1e6
  singles_zero_prem_m <- sum(sw * smbi * ((e$P_mbi - e$ptc_mbi_s) < 1)) / 1e6
  singles_zero_prem_pct <- if (singles_mbi_m > 0) 100 * singles_zero_prem_m / singles_mbi_m else NA_real_

  rows[[i]] <- data.table::data.table(
    cell = g$cell, design = g$design, pool = g$pool, sched_name = g$sched_name, peg = g$peg,
    headline = g$headline, status = st, discontinuous = isTRUE(e$outer$discontinuous),
    outer_steps = nrow(e$outer$path) - 1L, P_pop = B$P_pop, P_mbi = e$P_mbi, AC_enrollees = e$ac,
    P_over_Ppop = e$P_mbi / B$P_pop,
    phi_ref = ref$factors[["S"]], phi_scen = e$factors[["S"]], dphi_pct = 100 * (e$factors[["S"]] / ref$factors[["S"]] - 1),
    mbi_m = led$coverage$scen$total[["MBI"]], mbi_55_64_m = gv(cs, "55_64", "MBI"),
    singles_mbi_m = singles_mbi_m, singles_zero_prem_m = singles_zero_prem_m, singles_zero_prem_pct = singles_zero_prem_pct,
    dUN_m = led$coverage$change_total[["UN"]], dMCD_m = led$coverage$change_total[["MCD"]], dESI_m = led$coverage$change_total[["ESI"]],
    dMKT_m = led$coverage$change_total[["MKT"]], dOFF_m = led$coverage$change_total[["OFF"]],
    dUN_55_64_m = gv(cb, "55_64", "UN"), dESI_55_64_m = gv(cb, "55_64", "ESI"),
    dMKT_55_64_m = gv(cb, "55_64", "MKT"), dOFF_55_64_m = gv(cb, "55_64", "OFF"),
    dUN_lt55_m = gv(cb, "lt55", "UN"), dESI_lt55_m = gv(cb, "lt55", "ESI"),
    dMKT_lt55_m = gv(cb, "lt55", "MKT"), dOFF_lt55_m = gv(cb, "lt55", "OFF"),
    dPTC_B = led$ptc$change_B, dPTC_outlay_B = led$ptc$outlay_change_B, dPTC_revenue_B = led$ptc$revenue_change_B,
    PTC_on_mbi_B = led$ptc$on_mbi_B, dPTC_units_without_eligible_B = led$ptc$secondary_without_eligible_B,
    dPTC_units_with_eligible_B = led$ptc$with_eligible_change_B,
    dMedicaid_B = led$medicaid_change_B, ESI_revenue_gain_B = led$esi$revenue_gain_B,
    ESI_on_budget_gain_B = led$esi$on_budget_gain_B, ESI_off_budget_gain_B = led$esi$off_budget_gain_B,
    mbi_receipts_B = led$mbi$receipts_B, mbi_outlays_B = led$mbi$outlays_B, mbi_net_federal_B = led$mbi$net_federal_B,
    net_federal_B = led$net_federal_B, on_budget_net_B = led$on_budget_net_B,
    retiree_dESI_m = led$retiree_memo$d_esi_persons_m, retiree_employer_saving_memo_B = led$retiree_memo$employer_saving_B_memo,
    seconds = el() - t1
  )
  paths[[i]] <- cbind(data.table::data.table(cell = g$cell), data.table::as.data.table(e$outer$path))
  data.table::fwrite(data.table::rbindlist(rows, fill = TRUE), file.path(out_dir, "mbi_peg_grid.csv"))
  cat(sprintf("[%6.0fs] cell %s (%s/%s/%s/%s) done (%s, P=$%.0f, enr=%.2fM, dPTC=$%.2fB, net=$%.2fB, %.0fs)\n",
              el(), g$cell, g$design, g$pool, g$sched_name, g$peg, st, e$P_mbi, led$coverage$scen$total[["MBI"]],
              led$ptc$change_B, led$net_federal_B, el() - t1))
}

grid_dt <- data.table::rbindlist(rows, fill = TRUE)
conv_dt <- data.table::rbindlist(paths, fill = TRUE)
data.table::fwrite(grid_dt, file.path(out_dir, "mbi_peg_grid.csv"))
data.table::fwrite(conv_dt, file.path(out_dir, "mbi_peg_convergence.csv"))
for (f in c("mbi_peg_grid.csv", "mbi_peg_refs.csv", "mbi_peg_convergence.csv")) {
  file.copy(file.path(out_dir, f), file.path(res_dir, f), overwrite = TRUE)
}
cat(sprintf("DONE in %.0f s: %d cells, statuses: %s\n", el(), nrow(grid_dt), paste(names(table(grid_dt$status)), table(grid_dt$status), collapse = "; ")))
