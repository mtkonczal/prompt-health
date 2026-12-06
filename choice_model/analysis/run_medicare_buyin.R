# =============================================================================
# run_medicare_buyin.R   (Wave 4; pre-registration docs/research/preregistrations/mbi_55_prereg.md, committed before this runs)
# Medicare Buy-In at 55: one batch of 16 pre-registered cells on the s14 baseline, current law 2026, CY2026 steady state.
#   Grid: design (ffs_medigap, ma_integrated, ffs_bare) x pool (standalone_55_64, pooled_65p) x PTC on buy-in (TRUE, FALSE), at
#   COBRA/retiree repricing ON with retiree share 0.50; plus, at the headline (ffs_medigap, standalone, PTC on): retiree share 0.30 and
#   0.70, repricing OFF, and mbi_lambda 0.5.
# Every cell's results are written to disk before anything is summarized. Outputs (choice_model/output/, curated copies in
# results/medicare_buyin_2026-12/):
#   mbi_grid.csv          one row per cell (coverage, premiums, pools, ledger)
#   mbi_refs.csv          the reference states (no buy-in) per repricing setting, and their drift from the unrepriced base
#   mbi_convergence.csv   outer-solver path of every cell (P, AC, h)
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medicare_buyin.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- cm_base_file(root)
sched <- applicable_pct_schedules()$current_law_2026
out_dir <- file.path(root, "choice_model/output"); res_dir <- file.path(root, "results/medicare_buyin_2026-12")
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
el <- function() proc.time()[["elapsed"]] - t00

bc <- calibrate_baseline(readRDS(bf), cm_params("s14"), sched, p_file = bf)
cat(sprintf("[%6.0fs] baseline calibrated\n", el()))

g_main <- data.table::CJ(design = c("ffs_medigap", "ma_integrated", "ffs_bare"), pool = c("standalone_55_64", "pooled_65p"), ptc = c(TRUE, FALSE),
                         cobra = TRUE, ret = 0.50, lambda = 0.1, sorted = FALSE)
g_sens <- data.table::data.table(design = "ffs_medigap", pool = "standalone_55_64", ptc = TRUE,
                                 cobra = c(TRUE, TRUE, FALSE, TRUE), ret = c(0.30, 0.70, 0.50, 0.50), lambda = c(0.1, 0.1, 0.1, 0.5))
grid <- rbind(g_main, g_sens)
grid[, cell := sprintf("%02d", .I)]
grid[, headline := design == "ffs_medigap" & pool == "standalone_55_64" & ptc & cobra & ret == 0.50 & lambda == 0.1]
mkprm <- function(g) cm_params("s14", mbi_on = TRUE, mbi_design = g$design, mbi_pool = g$pool, mbi_ptc_elig = g$ptc,
                               mbi_cobra_retiree = g$cobra, mbi_retiree_share = g$ret, mbi_lambda = g$lambda)

# setups per design (moments depend on the design only); references per repricing setting (they do not depend on the design)
setups <- list(); refs <- list(); ref_rows <- list()
base_ref <- NULL
for (des in unique(grid$design)) {
  setups[[des]] <- mbi_setup(bc, cm_params("s14", mbi_on = TRUE, mbi_design = des), sched, root)
  cat(sprintf("[%6.0fs] setup %s: eligible %.2fM, P_pop $%.0f, singles AV %.3f\n", el(), des, setups[[des]]$eligible_m, setups[[des]]$P_pop, setups[[des]]$av_singles))
}
ref_key <- function(g) if (g$cobra) sprintf("cobra_ret%.2f", g$ret) else "nocobra"
for (i in seq_len(nrow(grid))) {
  g <- grid[i]; k <- ref_key(g)
  if (!is.null(refs[[k]])) next
  B <- setups[[g$design]]; B$prm <- mkprm(g)
  refs[[k]] <- mbi_reference(B)
  if (k == "nocobra") base_ref <- refs[[k]]
}
if (is.null(base_ref)) { B <- setups[[1]]; B$prm <- cm_params("s14", mbi_on = TRUE); base_ref <- mbi_reference(B) }
B0 <- setups[["ffs_medigap"]]
for (k in names(refs)) {
  cv <- mbi_coverage(B0, refs[[k]])$total; cb <- mbi_coverage(B0, base_ref)$total
  ref_rows[[k]] <- data.table::data.table(ref = k, phi_std = refs[[k]]$phi_std, phi_silver = refs[[k]]$factors[["S"]],
                                          UN_m = cv[["UN"]], MCD_m = cv[["MCD"]], ESI_m = cv[["ESI"]], MKT_m = cv[["MKT"]], OFF_m = cv[["OFF"]],
                                          dUN_vs_unrepriced_m = cv[["UN"]] - cb[["UN"]], dESI_vs_unrepriced_m = cv[["ESI"]] - cb[["ESI"]],
                                          dMKT_vs_unrepriced_m = cv[["MKT"]] - cb[["MKT"]], dOFF_vs_unrepriced_m = cv[["OFF"]] - cb[["OFF"]])
}
refs_dt <- data.table::rbindlist(ref_rows)
data.table::fwrite(refs_dt, file.path(out_dir, "mbi_refs.csv"))
cat(sprintf("[%6.0fs] %d reference states solved\n", el(), length(refs)))

rows <- list(); paths <- list()
for (i in seq_len(nrow(grid))) {
  g <- grid[i]; t1 <- el()
  B <- setups[[g$design]]; B$prm <- mkprm(g); ref <- refs[[ref_key(g)]]
  e <- tryCatch(mbi_solve(B, ref), error = function(err) err)
  if (inherits(e, "error")) {
    rows[[i]] <- data.table::data.table(cell = g$cell, design = g$design, pool = g$pool, ptc = g$ptc, cobra = g$cobra, ret = g$ret, lambda = g$lambda,
                                        headline = g$headline, status = paste("VOID:", conditionMessage(e)))
    next
  }
  led <- mbi_ledger(B, e, ref)
  cb <- led$coverage$change_by_band; cs <- led$coverage$scen$by_band
  gv <- function(m, r, c) if (r %in% rownames(m)) m[r, c] else 0
  st <- if (isTRUE(e$outer$converged)) "ok" else if (isTRUE(e$outer$unraveled)) "UNRAVELED" else "VOID: buy-in premium not converged"
  rows[[i]] <- data.table::data.table(
    cell = g$cell, design = g$design, pool = g$pool, ptc = g$ptc, cobra = g$cobra, ret = g$ret, lambda = g$lambda, headline = g$headline, status = st,
    outer_steps = nrow(e$outer$path) - 1L, P_pop = B$P_pop, P_mbi = e$P_mbi, AC_enrollees = e$ac, P_over_Ppop = e$P_mbi / B$P_pop,
    phi_ref = ref$factors[["S"]], phi_scen = e$factors[["S"]], dphi_pct = 100 * (e$factors[["S"]] / ref$factors[["S"]] - 1),
    mbi_m = led$coverage$scen$total[["MBI"]], mbi_55_64_m = gv(cs, "55_64", "MBI"),
    dUN_m = led$coverage$change_total[["UN"]], dMCD_m = led$coverage$change_total[["MCD"]], dESI_m = led$coverage$change_total[["ESI"]],
    dMKT_m = led$coverage$change_total[["MKT"]], dOFF_m = led$coverage$change_total[["OFF"]],
    dUN_55_64_m = gv(cb, "55_64", "UN"), dESI_55_64_m = gv(cb, "55_64", "ESI"), dMKT_55_64_m = gv(cb, "55_64", "MKT"), dOFF_55_64_m = gv(cb, "55_64", "OFF"),
    dUN_lt55_m = gv(cb, "lt55", "UN"), dESI_lt55_m = gv(cb, "lt55", "ESI"), dMKT_lt55_m = gv(cb, "lt55", "MKT"), dOFF_lt55_m = gv(cb, "lt55", "OFF"),
    dPTC_B = led$ptc$change_B, dPTC_outlay_B = led$ptc$outlay_change_B, dPTC_revenue_B = led$ptc$revenue_change_B, PTC_on_mbi_B = led$ptc$on_mbi_B,
    dPTC_units_without_eligible_B = led$ptc$secondary_without_eligible_B, dPTC_units_with_eligible_B = led$ptc$with_eligible_change_B,
    dMedicaid_B = led$medicaid_change_B, ESI_revenue_gain_B = led$esi$revenue_gain_B, ESI_on_budget_gain_B = led$esi$on_budget_gain_B,
    ESI_off_budget_gain_B = led$esi$off_budget_gain_B, mbi_receipts_B = led$mbi$receipts_B, mbi_outlays_B = led$mbi$outlays_B,
    mbi_net_federal_B = led$mbi$net_federal_B, net_federal_B = led$net_federal_B, on_budget_net_B = led$on_budget_net_B,
    retiree_dESI_m = led$retiree_memo$d_esi_persons_m, retiree_employer_saving_memo_B = led$retiree_memo$employer_saving_B_memo,
    seconds = el() - t1)
  paths[[i]] <- cbind(data.table::data.table(cell = g$cell), data.table::as.data.table(e$outer$path))
  data.table::fwrite(data.table::rbindlist(rows, fill = TRUE), file.path(out_dir, "mbi_grid.csv"))   # written after every cell
  cat(sprintf("[%6.0fs] cell %s done (%s, %.0f s)\n", el(), g$cell, st, el() - t1))
}
grid_dt <- data.table::rbindlist(rows, fill = TRUE)
conv_dt <- data.table::rbindlist(paths, fill = TRUE)
data.table::fwrite(grid_dt, file.path(out_dir, "mbi_grid.csv"))
data.table::fwrite(conv_dt, file.path(out_dir, "mbi_convergence.csv"))
for (f in c("mbi_grid.csv", "mbi_refs.csv", "mbi_convergence.csv")) file.copy(file.path(out_dir, f), file.path(res_dir, f), overwrite = TRUE)
cat(sprintf("DONE in %.0f s: %d cells, statuses: %s\n", el(), nrow(grid_dt), paste(names(table(grid_dt$status)), table(grid_dt$status), collapse = "; ")))
