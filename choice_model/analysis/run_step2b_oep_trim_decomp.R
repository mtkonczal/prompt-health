# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# run_step2b_oep_trim_decomp.R   (Step 2b; pre-registration docs/research/preregistrations/step2b_oep_trim_decomp_prereg.md, 3255f97)
# Decomposes the OEP-trim effect (A3_v5notrim_p4 -> A4_v5_p4). CY2026, permanent ePTC (60437), p4, offers "perm" only.
#   A3, A4   v5_notrim, v5 rescored; must reproduce results/step2_v5_p4_2026-12/step2_d34_scorecard.csv (stops otherwise)
#   D1, D2   v5_notrim, v5 with offer_kappa = 0 (no drops, no p4 two-way gains)
#   D3, D4   v5_notrim, v5 with cells_on_proj_income = FALSE
#   D5a      v5_hybridB (untrimmed Step A relabel + trimmed Step B income map)
#   D5b      v5_hybridA (trimmed Step A + untrimmed Step B)
#   A4p      v5_trim150250 (oep_trim_realloc = "150_250")
# Hybrid and 150-250 base files: choice_model/analysis/step2b_build_bases.R.
# Reads per arm (no extra solves): calibrated shifters by cell (S$cal, F$cal), holders with dW / dWbar / d, offers lost by
# annual and cell FPL band, mixed-household holders, off_dominance relabel (singles) and OFF-blocked units (families).
# fpl400_decomp() and cov_all_esi() are copied verbatim from run_step2_d34_diagnostic.R (that script runs its blocks on source).
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_step2b_oep_trim_decomp.R [arm ids, comma-separated]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_enh <- scheds$enhanced
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/step2b_oep_trim_decomp_2026-12")
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
el <- function() proc.time()[["elapsed"]] - t00
bf <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
M <- function(x) sum(x) / 1e6

# ---- Copied verbatim from run_step2_d34_diagnostic.R ----
fpl400_decomp <- function(bc, res, sched_sc) {
  Sb <- bc$S; Fb <- bc$F; be <- bc$base_eval; prm <- bc$prm
  Ss <- res$state$S; Fs <- res$state$F; V0s <- res$state$V0; e <- res$eval
  fac_s <- res$premiums$factors_scen
  dv <- if (is.null(res$offers)) NULL else res$offers$drop_vectors

  mkt_s0 <- rowSums(be$sP[, c("mB", "mS", "mG")]) * Sb$d$wgt / 1e6
  mkt_f0 <- p2_family_groups(Fb, be$fP, be$fk)$esi_priority[, "MKT"]
  mkt_s1 <- rowSums(e$sP[, c("mB", "mS", "mG")]) * Ss$d$wgt / 1e6
  mkt_f1 <- p2_family_groups(Fs, e$fP, e$fk)$esi_priority[, "MKT"]

  ptc_s0 <- ptcf_s_state(Sb, list(sp = be$sp, P = be$sP), 1)
  ptc_f0 <- ptcf_f_state(list(fp = be$fp, P = be$fP, fk = be$fk), Fb$fam, bc$factors_base, 1, bc$sched_base)

  if (is.null(dv)) {
    ptc_s1 <- ptcf_s_state(Ss, list(sp = e$sp, P = e$sP), 1)
    ptc_f1 <- ptcf_f_state(list(fp = e$fp, P = e$fP, fk = e$fk), Fs$fam, fac_s, 1, sched_sc)
  } else {
    ptc_s1 <- ptcf_s_state(Ss, eo_s_eval(Ss, Ss$d, prm, sched_sc, fac_s, FALSE), 1 - dv$ds)
    if (any(dv$ds > 0)) ptc_s1 <- ptc_s1 + ptcf_s_state(Ss, eo_s_eval(Ss, V0s$d0, prm, sched_sc, fac_s, TRUE), dv$ds)
    states <- list(list(f = Fs$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)),
                   list(f = V0s$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                   list(f = V0s$f10, k = "2", w = (1 - dv$d1) * dv$d2),
                   list(f = V0s$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
    ptc_f1 <- numeric(nrow(Fs$fam$hiu))
    for (st in states) {
      if (!any(st$w > 0)) next
      ptc_f1 <- ptc_f1 + ptcf_f_state(eo_f_eval(Fs, st$f, prm, sched_sc, fac_s, st$k), st$f, fac_s, st$w, sched_sc)
    }
  }

  # Base annual FPL classification (matching t7a convention)
  s_lt <- Sb$d$fpl <= 400; f_lt <- Fb$fam$hiu$fpl <= 400
  dMKT_lt400 <- sum((mkt_s1 - mkt_s0)[s_lt]) + sum((mkt_f1 - mkt_f0)[f_lt])
  dMKT_ge400 <- sum((mkt_s1 - mkt_s0)[!s_lt]) + sum((mkt_f1 - mkt_f0)[!f_lt])
  dPTC_lt400 <- (sum((ptc_s1 - ptc_s0)[s_lt]) + sum((ptc_f1 - ptc_f0)[f_lt])) / 1e9
  dPTC_ge400 <- (sum((ptc_s1 - ptc_s0)[!s_lt]) + sum((ptc_f1 - ptc_f0)[!f_lt])) / 1e9
  dPTC_tot <- dPTC_lt400 + dPTC_ge400
  if (!is.null(bc$base_ptc_full)) {
    stopifnot(abs(dPTC_tot - res$ptc$full$change_B) < 1e-5)
  }

  # Base MKT composition by projected FPL (shifter / OEP distribution)
  mkt_tot0 <- sum(mkt_s0) + sum(mkt_f0)
  s_fp <- Sb$d$fpl_proj; f_fp <- Fb$fam$hiu$fpl_proj
  base_mkt_lt150_pct <- 100 * (sum(mkt_s0[s_fp <= 150]) + sum(mkt_f0[f_fp <= 150])) / mkt_tot0
  base_mkt_150_400_pct <- 100 * (sum(mkt_s0[s_fp > 150 & s_fp <= 400]) + sum(mkt_f0[f_fp > 150 & f_fp <= 400])) / mkt_tot0
  base_mkt_gt400_pct <- 100 * (sum(mkt_s0[s_fp > 400]) + sum(mkt_f0[f_fp > 400])) / mkt_tot0

  list(
    base_mkt_m = mkt_tot0, base_mkt_lt150_pct = base_mkt_lt150_pct,
    base_mkt_150_400_pct = base_mkt_150_400_pct, base_mkt_gt400_pct = base_mkt_gt400_pct,
    dMKT_lt400_m = dMKT_lt400, dMKT_ge400_m = dMKT_ge400,
    share_ge400_pct = 100 * dMKT_ge400 / (dMKT_lt400 + dMKT_ge400),
    dPTC_B = dPTC_tot, dPTC_lt400_B = dPTC_lt400, dPTC_ge400_B = dPTC_ge400,
    avg_ptc_ge400_entrant = (dPTC_ge400 * 1e9) / (dMKT_ge400 * 1e6),
    # Step 2b addition (not in the Step 2 copy): per-unit vectors for the stayer / entrant split below.
    units = list(mkt_s0 = mkt_s0, mkt_s1 = mkt_s1, mkt_f0 = mkt_f0, mkt_f1 = mkt_f1, ptc_s0 = ptc_s0, ptc_s1 = ptc_s1, ptc_f0 = ptc_f0, ptc_f1 = ptc_f1)
  )
}

cov_all_esi <- function(res) {
  x <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  stats::setNames(x$change, x$group)
}

# ---- Arms ----
arms <- list(
  list(id = "A3",  base = "v5_notrim",     ov = list()),
  list(id = "A4",  base = "v5",            ov = list()),
  list(id = "D1",  base = "v5_notrim",     ov = list(offer_kappa = 0)),
  list(id = "D2",  base = "v5",            ov = list(offer_kappa = 0)),
  list(id = "D3",  base = "v5_notrim",     ov = list(cells_on_proj_income = FALSE)),
  list(id = "D4",  base = "v5",            ov = list(cells_on_proj_income = FALSE)),
  list(id = "D5a", base = "v5_hybridB",    ov = list()),
  list(id = "D5b", base = "v5_hybridA",    ov = list()),
  list(id = "A4p", base = "v5_trim150250", ov = list())
)
sel <- commandArgs(trailingOnly = TRUE)
if (length(sel)) { ids <- strsplit(sel[1], ",")[[1]]; arms <- Filter(function(a) a$id %in% ids, arms) }
step2 <- data.table::fread(file.path(root, "results/step2_v5_p4_2026-12/step2_d34_scorecard.csv"))
repro_map <- c(A3 = "A3_v5notrim_p4", A4 = "A4_v5_p4")
perm_cols <- c("modeled_pop_m", "R0", "csr_load_base", "base_mkt_m", "base_mkt_lt150_pct", "base_mkt_150_400_pct", "base_mkt_gt400_pct",
               "dUN_perm_m", "dESI_perm_m", "dMKT_perm_m", "dOFF_perm_m", "dMCD_perm_m", "dphi_perm_pct", "offers_lost_perm_m",
               "dMKT_lt400_m", "dMKT_ge400_m", "share_ge400_pct", "dPTC_B", "dPTC_lt400_B", "dPTC_ge400_B", "avg_ptc_ge400_entrant",
               "esi_rev_gain_B", "esi_on_budget_gain_B", "esi_off_budget_gain_B", "net_federal_B")
fband <- function(f) data.table::fcase(f < 138, "a_lt138", f <= 250, "b_138_250", f <= 400, "c_250_400", default = "d_gt400")

score_rows <- list(); hold_rows <- list(); shift_rows <- list(); misc_rows <- list(); cell_rows <- list()
for (a in arms) {
  t1 <- el()
  prm <- do.call(cm_params, c(list(preset = "p4s14"), a$ov))
  bc <- calibrate_baseline(readRDS(bf(a$base)), prm, sched_cl)
  res <- score_policy(bc, list(label = paste0(a$id, "_perm"), sched_scen = sched_enh, offers = list(mode = "perm")), include = c("state", "eval"))
  cp <- cov_all_esi(res)
  dec <- fpl400_decomp(bc, res, sched_enh)
  last <- res$offers$passes[.N]
  sc <- data.table::data.table(
    arm = a$id, base = a$base, override = if (length(a$ov)) paste(names(a$ov), unlist(a$ov), sep = "=", collapse = ";") else "",
    modeled_pop_m = (sum(bc$S$d$wgt) + sum(bc$F$fam$mem$wgt)) / 1e6, R0 = bc$R0, csr_load_base = bc$b0$L,
    base_mkt_m = dec$base_mkt_m, base_mkt_lt150_pct = dec$base_mkt_lt150_pct,
    base_mkt_150_400_pct = dec$base_mkt_150_400_pct, base_mkt_gt400_pct = dec$base_mkt_gt400_pct,
    dUN_perm_m = cp[["UN"]], dESI_perm_m = cp[["ESI"]], dMKT_perm_m = cp[["MKT"]], dOFF_perm_m = cp[["OFF"]], dMCD_perm_m = cp[["MCD"]],
    dphi_perm_pct = res$premiums$bench_pct, offers_lost_perm_m = res$offers$offers_lost_m,
    offers_gained_m = if ("gained_m" %in% names(last)) last$gained_m else NA_real_, mean_dW = last$mean_dW,
    dMKT_lt400_m = dec$dMKT_lt400_m, dMKT_ge400_m = dec$dMKT_ge400_m, share_ge400_pct = dec$share_ge400_pct,
    dPTC_B = dec$dPTC_B, dPTC_lt400_B = dec$dPTC_lt400_B, dPTC_ge400_B = dec$dPTC_ge400_B,
    avg_ptc_ge400_entrant = dec$avg_ptc_ge400_entrant,
    esi_rev_gain_B = res$ledger$esi$revenue_gain_B,
    esi_on_budget_gain_B = if (is.null(res$ledger$esi$on_budget_gain_B)) NA_real_ else res$ledger$esi$on_budget_gain_B,
    esi_off_budget_gain_B = if (is.null(res$ledger$esi$off_budget_gain_B)) NA_real_ else res$ledger$esi$off_budget_gain_B,
    net_federal_B = res$ledger$net_change_B)

  # Stayer / entrant split of dPTC by unit (descriptive): unit-level dPTC on base-MKT mass held fixed vs the rest.
  # For each unit row, dPTC = ptc1 - ptc0 (probability-weighted dollars). "stayer" part = min(m0, m1) x (ptc1/m1 - ptc0/m0)
  # where m = expected MKT mass; the remainder is attributed to the change in MKT mass (entry/exit, incl. offer drops).
  u <- dec$units
  split_one <- function(m0, m1, c0, c1) {
    pc0 <- ifelse(m0 > 0, c0 / m0, 0); pc1 <- ifelse(m1 > 0, c1 / m1, 0)
    st <- pmin(m0, m1) * (pc1 - pc0)
    c(stayer = sum(st), mass = sum(c1 - c0) - sum(st))
  }
  ss <- split_one(u$mkt_s0, u$mkt_s1, u$ptc_s0, u$ptc_s1); fs <- split_one(u$mkt_f0, u$mkt_f1, u$ptc_f0, u$ptc_f1)
  sc[, `:=`(dPTC_stayer_B = (ss[["stayer"]] + fs[["stayer"]]) / 1e9, dPTC_mass_B = (ss[["mass"]] + fs[["mass"]]) / 1e9)]

  if (a$id %in% names(repro_map)) {
    ref <- step2[arm == repro_map[[a$id]]]
    dif <- vapply(perm_cols, function(v) { x <- sc[[v]]; y <- ref[[v]]; if (is.na(x) && is.na(y)) 0 else abs(x - y) }, numeric(1))
    sc[, max_abs_diff_vs_step2 := max(dif)]
    cat(sprintf("[%6.0fs] %s reproduction vs Step 2: max |diff| = %.3e (%s)\n", el(), a$id, max(dif), names(dif)[which.max(dif)]))
    if (!is.finite(max(dif)) || max(dif) > 1e-6) {
      data.table::fwrite(sc, file.path(out_dir, sprintf("step2b_repro_fail_%s.csv", a$id)))
      stop("REPRODUCTION FAILURE for ", a$id, ": ", paste(names(dif)[dif > 1e-6], collapse = ", "), call. = FALSE)
    }
  }
  score_rows[[a$id]] <- sc

  # ---- Reads ----
  Sd <- bc$S$d; hu <- bc$F$fam$hiu; hd <- data.table::copy(res$eval$holders)
  hd[src == "s", `:=`(fpl = Sd$fpl[row], fpl_proj = Sd$fpl_proj[row], fpl_cell_band = Sd$fpl_band[row],
                      proj_mkt = !is.na(if ("fpl_proj_mkt" %in% names(Sd)) Sd$fpl_proj_mkt[row] else NA_real_))]
  hd[src != "s", `:=`(fpl = hu$fpl[row], fpl_proj = hu$fpl_proj[row], fpl_cell_band = hu$fpl_band[row], proj_mkt = !is.na(hu$fpl_proj_mkt[row]))]
  hd[, annual_band := fband(fpl)]
  hd[, hh := paste0(data.table::fifelse(src == "s", "single", "family"), "|proj_mkt_", proj_mkt)]
  ex_h <- hd[, .(src, row, pid, wgt, cell, P0, wtp_w, dW, dWbar, d, fpl, fpl_proj, fpl_cell_band, annual_band, proj_mkt, hh, size, sgrp)]
  hold_rows[[a$id]] <- rbind(
    ex_h[, .(arm = a$id, by = "annual_band", key = annual_band, holders_m = M(wgt), offers_lost_m = M(wgt * d),
             mean_dW = sum(wtp_w * dW) / sum(wtp_w), mean_abs_dWbar = sum(wtp_w * abs(dWbar)) / sum(wtp_w)), by = annual_band][, annual_band := NULL],
    ex_h[, .(arm = a$id, by = "cell_band", key = fpl_cell_band, holders_m = M(wgt), offers_lost_m = M(wgt * d),
             mean_dW = sum(wtp_w * dW) / sum(wtp_w), mean_abs_dWbar = sum(wtp_w * abs(dWbar)) / sum(wtp_w)), by = fpl_cell_band][, fpl_cell_band := NULL],
    ex_h[, .(arm = a$id, by = "size", key = size, holders_m = M(wgt), offers_lost_m = M(wgt * d),
             mean_dW = sum(wtp_w * dW) / sum(wtp_w), mean_abs_dWbar = sum(wtp_w * abs(dWbar)) / sum(wtp_w)), by = size][, size := NULL],
    ex_h[, .(arm = a$id, by = "mixed_hh", key = hh, holders_m = M(wgt), offers_lost_m = M(wgt * d),
             mean_dW = sum(wtp_w * dW) / sum(wtp_w), mean_abs_dWbar = sum(wtp_w * abs(dWbar)) / sum(wtp_w)), by = hh][, hh := NULL],
    ex_h[, .(arm = a$id, by = "all", key = "all", holders_m = M(wgt), offers_lost_m = M(wgt * d),
             mean_dW = sum(wtp_w * dW) / sum(wtp_w), mean_abs_dWbar = sum(wtp_w * abs(dWbar)) / sum(wtp_w))])
  cell_rows[[a$id]] <- ex_h[, .(arm = a$id, holders_m = M(wgt), offers_lost_m = M(wgt * d), P0 = P0[1], dWbar = dWbar[1],
                                mean_dW = sum(wtp_w * dW) / sum(wtp_w), mixed_m = M(wgt * (src != "s" & proj_mkt))), by = cell]

  sh <- function(cal, unit) data.table::rbindlist(lapply(names(cal$delta), function(g) {
    dl <- cal$delta[[g]]; tg <- cal$targets[[g]]
    data.table::data.table(arm = a$id, unit = unit, group = g, cell = names(dl), delta = unname(dl),
                           target = if (!is.null(tg) && !is.null(names(tg))) unname(tg[names(dl)]) else NA_real_)
  }))
  shift_rows[[a$id]] <- rbind(sh(bc$S$cal, "single"), sh(bc$F$cal, "family"))

  # off_dominance: singles observed OFF relabeled MKT at calibration (03_singles_data.R:164); families with OFF blocked
  # (base ptc > 0 and all modeled members can buy on exchange, 08_family_utility.R:258 / 11_employer_offers.R:152).
  s_rel <- if (all(c("cov_marketplace_adj", "elig_mkt") %in% names(Sd))) Sd$obs == "MKT" & !(Sd$cov_marketplace_adj == 1 & Sd$elig_mkt) else rep(NA, nrow(Sd))
  f_blk <- bc$base_eval$fp$ptc > 0 & hu$n_on == hu$n_off
  hd_m <- hu$fpl_proj_mkt
  misc_rows[[a$id]] <- data.table::data.table(
    arm = a$id,
    single_obs_mkt_m = M(Sd$wgt * (Sd$obs == "MKT")), single_offdom_relabel_m = M(Sd$wgt * s_rel),
    single_offdom_relabel_gt250proj_m = M(Sd$wgt * (s_rel & Sd$fpl_proj > 250)),
    fam_obs_mkt_persons_m = M(hu$W * (hu$obs == "MKT")) , fam_off_blocked_persons_m = M(hu$W * f_blk),
    fam_obs_off_blocked_persons_m = M(hu$W * (f_blk & hu$obs == "OFF")),
    holders_m = M(hd$wgt), mixed_holders_m = M(hd$wgt * (hd$src != "s" & hd$proj_mkt)), single_holders_proj_mkt_m = M(hd$wgt * (hd$src == "s" & hd$proj_mkt)),
    mixed_holder_mean_fpl_proj_minus_fpl = hd[src != "s" & proj_mkt == TRUE, if (.N) sum(wgt * (fpl_proj - fpl)) / sum(wgt) else NA_real_],
    fam_hiu_proj_mkt_persons_m = M(hu$W * !is.na(hd_m)))
  saveRDS(list(score = sc, holders = ex_h, shifters = shift_rows[[a$id]], misc = misc_rows[[a$id]], passes = res$offers$passes),
          file.path(out_dir, sprintf("step2b_extract_%s.rds", a$id)))
  cat(sprintf("[%6.0fs] %s (%s %s): R0=%.4f dUN=%.2f dESI=%.2f dMKT=%.2f <400=%.2f 400+=%.2f lost=%.2f dPTC=$%.2fB (stayer $%.2fB) [%.0fs]\n",
              el(), a$id, a$base, sc$override, bc$R0, cp[["UN"]], cp[["ESI"]], cp[["MKT"]], dec$dMKT_lt400_m, dec$dMKT_ge400_m,
              res$offers$offers_lost_m, dec$dPTC_B, sc$dPTC_stayer_B, el() - t1))
  # Incremental writes so a later failure keeps finished arms.
  data.table::fwrite(data.table::rbindlist(score_rows, fill = TRUE), file.path(res_dir, "step2b_scorecard.csv"))
  data.table::fwrite(data.table::rbindlist(hold_rows), file.path(res_dir, "step2b_holders_by_band.csv"))
  data.table::fwrite(data.table::rbindlist(shift_rows), file.path(res_dir, "step2b_shifters_by_cell.csv"))
  data.table::fwrite(data.table::rbindlist(misc_rows), file.path(res_dir, "step2b_reads_misc.csv"))
  data.table::fwrite(data.table::rbindlist(cell_rows), file.path(out_dir, "step2b_holders_by_coworker_cell.csv"))
  rm(bc, res, dec, hd, ex_h, Sd, hu, sc); invisible(gc())
}
cat(sprintf("DONE Step 2b decomposition in %.0f s\n", el()))
