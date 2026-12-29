# =============================================================================
# build_v5.R   (Step 2, Part A)
# Builds Base File v5 (asec2026_persons_v5.rds) and v5_notrim / wealth / 3 extra seeds
# from asec2026_persons_v2.rds (preserving PolicyEngine cache; 2025->2026 uprating deferred).
# Changes relative to v4 (all behind default-OFF switches in base_file/R/):
#   1. D39b (02_coverage.R): cbo_ihs_insured = TRUE (IHS-only uninsured recoded insured under cov_other)
#   2. D39a (10_reweight.R): stage2_ss_area = FALSE (behavioral CPS weights at CBO civilian total; non-HISIM2 SS-area residual saved in metadata)
#   3. D37b (09_medicaid_adjust.R): dual_draw = "hiu" (household-coherent dual/replaced draw, seed 20260506L + s507/s508/s509)
#   4. P5   (11_marketplace_adjust.R): oep_100_150_target = 0.30 (trimmed 100-150% OEP bulge vs 46% raw in v5_notrim)
#   5. SCF 2022 wealth PMM imputed onto v5 HIUs -> asec2026_hiu_wealth_v5.rds
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript base_file/build_v5.R
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
})
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "base_file/R"), pattern = "\\.R$", full.names = TRUE))) source(f)

data_dir <- file.path(root, "data/processed/base_file")
out_dir <- file.path(root, "base_file/output/v5")
res_dir <- file.path(root, "base_file/output/v5")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)

v2_path <- file.path(data_dir, "asec2026_persons_v2.rds")
if (!file.exists(v2_path)) stop("Missing ", v2_path, call. = FALSE)
p <- data.table::copy(readRDS(v2_path))
cat(sprintf("[%5.1fs] Read v2: %s rows\n", proc.time()[["elapsed"]] - t00, format(nrow(p), big.mark = ",")))

# 1. D39b: IHS-only uninsured recoded insured
p <- code_coverage(p, cbo_ihs_insured = TRUE)
cov_chk <- coverage_checks(p)
stopifnot(all(cov_chk$failures == 0))
ihs_n <- p[cov_ihs_only == 1L, .N]
ihs_u65_m <- sum(p[A_AGE <= 64 & cov_ihs_only == 1L, wgt]) / 1e6
cat(sprintf("[%5.1fs] D39b IHS-only recoded: %d records (pre-reweight u65 %.3fM)\n", proc.time()[["elapsed"]] - t00, ihs_n, ihs_u65_m))

# 2. D39a: CBO civilian noninstitutionalized weights (stage2_ss_area = FALSE)
proj_dir <- latest_raw(root, "data/raw/cbo_demographic_projections_2026-01_*/unzipped/57059-2026-01-Demographic-Projections")
if (is.na(proj_dir)) stop("Missing CBO demographic projections directory.", call. = FALSE)
p <- reweight_to_cbo(p, proj_dir, stage2_ss_area = FALSE)
rw_meta <- attr(p, "reweight_meta")
u65_civ_m <- sum(p[A_AGE <= 64, wgt]) / 1e6
non_hisim_u65_m <- sum(rw_meta$non_hisim_ss_pop[g <= 12L, non_hisim_pop]) / 1e6   # g = age %/% 5, 0..12 covers ages 0..64
ihs_u65_civ_m <- sum(p[A_AGE <= 64 & cov_ihs_only == 1L, wgt]) / 1e6
cat(sprintf("[%5.1fs] D39a reweight: u65 wgt_cbo_civ = %.2fM, non-HISIM2 SS-area u65 = %.2fM\n",
            proc.time()[["elapsed"]] - t00, u65_civ_m, non_hisim_u65_m))

build_one_seed <- function(p_rw, seed, oep_target = 0.30) {
  adj_m <- adjust_medicaid(data.table::copy(p_rw), root, dual_draw = "hiu", seed = as.integer(seed), verbose = FALSE)
  pm <- adj_m$p
  chk_mix <- pm[A_AGE <= 18 & medicaid_imputed & medicaid_impute_stratum == "esi", .(n = .N, n_rep = sum(esi_replaced)), by = hiu_id]
  if (any(chk_mix$n >= 2 & chk_mix$n_rep > 0 & chk_mix$n_rep < chk_mix$n)) {
    stop("Mixed dual/replaced multi-child imputed ESI HIU detected at seed ", seed, call. = FALSE)
  }
  adj_mkt <- adjust_marketplace(data.table::copy(pm), root, level = "cbo", oep_100_150_target = oep_target, verbose = FALSE)
  pv <- adj_mkt$p
  data.table::setattr(pv, "reweight_meta", rw_meta)
  data.table::setattr(pv, "marketplace_adjust", list(level = "cbo", target = adj_mkt$target, seed = adj_mkt$seed,
                                                     oep_trim = adj_mkt$cms$oep_trim, built = format(Sys.time())))
  data.table::setattr(pv, "v5_meta", list(
    dual_draw = "hiu", dual_seed = as.integer(seed), stage2_ss_area = FALSE, cbo_ihs_insured = TRUE,
    oep_100_150_target = oep_target, income_uprating_2025_2026 = "deferred_pe_cache_protected",
    non_hisim_u65_m = non_hisim_u65_m, ihs_only_records = ihs_n, ihs_only_u65_m = ihs_u65_civ_m
  ))
  list(p = pv, adj_m = adj_m, adj_mkt = adj_mkt)
}

# 3-4. Build v5_notrim (seed 20260506L, no OEP trim) and v5 (seed 20260506L, OEP 100-150% = 0.30)
res_notrim <- build_one_seed(p, 20260506L, oep_target = NA_real_)
saveRDS(res_notrim$p, file.path(data_dir, "asec2026_persons_v5_notrim.rds"))
cat(sprintf("[%5.1fs] Saved asec2026_persons_v5_notrim.rds\n", proc.time()[["elapsed"]] - t00))

res_v5 <- build_one_seed(p, 20260506L, oep_target = 0.30)
p_v5 <- res_v5$p
saveRDS(p_v5, file.path(data_dir, "asec2026_persons_v5.rds"))
tr <- res_v5$adj_mkt$cms$oep_trim
cat(sprintf("[%5.1fs] Saved asec2026_persons_v5.rds (OEP 100-150%% raw %.3f -> trimmed %.3f, alpha %.4f)\n",
            proc.time()[["elapsed"]] - t00, tr$raw_share, tr$realized_share, tr$alpha))

# 5. SCF 2022 wealth imputation onto v5 HIUs
don <- wealth_scf_donors(root)
rec <- wealth_cps_hius(p_v5, root)
rec[, `:=`(inc_raw = inc, intdiv_raw = intdiv, wageinc_raw = wageinc)]
ref <- rec[has_ref == TRUE]
rec[, inc := wealth_rank_align(inc_raw, ref$inc_raw, ref$w, don$inc, don$w)]
rec[, intdiv := wealth_rank_align(intdiv_raw, ref$intdiv_raw, ref$w, don$intdiv, don$w)]
rec[, wageinc := pmin(pmax(wageinc_raw / pmax(inc_raw, 1), 0), 1) * pmax(inc, 1)]
fit_w <- wealth_fit(don)
pick_w <- wealth_pmm(don, rec, wealth_predict(fit_w, don), wealth_predict(fit_w, rec))
rec[, `:=`(networth = don$networth[pick_w], liq = don$liq[pick_w], fin_nr = don$fin_nr[pick_w],
           homeeq = don$homeeq[pick_w], donor_yy1 = don$yy1[pick_w], donor_y1 = don$y1[pick_w])]
saveRDS(rec[, .(hiu_id, networth, liq, fin_nr, homeeq, has_ref, owner, donor_yy1, donor_y1)],
        file.path(data_dir, "asec2026_hiu_wealth_v5.rds"))
cat(sprintf("[%5.1fs] Saved asec2026_hiu_wealth_v5.rds (%d HIUs)\n", proc.time()[["elapsed"]] - t00, nrow(rec)))

# 6. Extra seeds (s507, s508, s509) for Step 3 MediKids seed-noise checks
seed_rows <- list()
for (sd in c(20260506L, 20260507L, 20260508L, 20260509L)) {
  if (sd == 20260506L) {
    px <- p_v5
  } else {
    rx <- build_one_seed(p, sd, oep_target = 0.30)
    px <- rx$p
    sfx <- paste0("s", sd %% 1000L)
    saveRDS(px, file.path(data_dir, sprintf("asec2026_persons_v5_%s.rds", sfx)))
    cat(sprintf("[%5.1fs] Saved asec2026_persons_v5_%s.rds\n", proc.time()[["elapsed"]] - t00, sfx))
  }
  c0 <- px[A_AGE <= 18]
  seed_rows[[as.character(sd)]] <- data.table::data.table(
    seed = sd,
    child_mcd_m = sum(c0$wgt * c0$cov_medicaid_adj) / 1e6,
    child_esi_m = sum(c0$wgt * c0$cov_esi_adj) / 1e6,
    child_dual_m = sum(c0$wgt * (c0$cov_medicaid_adj == 1 & c0$cov_esi_adj == 1)) / 1e6,
    child_un_m = sum(c0$wgt * c0$uninsured_adj) / 1e6
  )
}
seed_dt <- data.table::rbindlist(seed_rows)

# 7. Validation summary tables (v4 vs v5_notrim vs v5)
# v4 is only shown for comparison. A rebuild no longer makes it, so use it if it is there.
v4_file <- file.path(data_dir, "asec2026_persons_v4.rds"); p_v4 <- if (file.exists(v4_file)) readRDS(v4_file)
tfile <- file.path(root, "targets/coverage_targets_long.csv")
cmp_of <- function(px, nm) {
  x <- data.table::as.data.table(compare_to_cbo(cps_coverage_counts(px, "_adj"), tfile))[age_group == "under_65"]
  x[, .(version = nm, category, value = cps, cbo)]
}
mkt_shares <- function(px, nm) {
  e <- px[!is.na(fpl_proj_mkt)]
  w <- e$wgt; f <- e$fpl_proj_mkt
  data.table::data.table(
    version = nm,
    mkt_lawful_u65_m = sum(w) / 1e6,
    share_100_150 = sum(w[f >= 100 & f <= 150]) / sum(w),
    share_150_400 = sum(w[f > 150 & f <= 400]) / sum(w),
    share_gt400 = sum(w[f > 400]) / sum(w),
    share_sub_100_400 = sum(w[f >= 100 & f <= 400]) / sum(w)
  )
}
cov_all <- rbind(if (!is.null(p_v4)) cmp_of(p_v4, "v4"), cmp_of(res_notrim$p, "v5_notrim"), cmp_of(p_v5, "v5"))
mkt_all <- rbind(if (!is.null(p_v4)) mkt_shares(p_v4, "v4"), mkt_shares(res_notrim$p, "v5_notrim"), mkt_shares(p_v5, "v5"))
data.table::fwrite(cov_all, file.path(out_dir, "v5_coverage_vs_cbo.csv"))
data.table::fwrite(mkt_all, file.path(out_dir, "v5_marketplace_shares.csv"))
data.table::fwrite(seed_dt, file.path(out_dir, "v5_seed_dual_counts.csv"))
data.table::fwrite(res_v5$adj_m$rates, file.path(out_dir, "v5_medicaid_rates.csv"))
data.table::fwrite(res_v5$adj_m$summary, file.path(out_dir, "v5_medicaid_summary.csv"))

# Summary table in base_file/output/v5/
summary_rows <- rbind(
  cov_all[, .(section = "under65_coverage_m", item = category, version, value, ref = cbo)],
  data.table::melt(mkt_all, id.vars = "version", variable.name = "item", value.name = "value")[, .(section = "mkt_fpl_shares", item = as.character(item), version, value, ref = NA_real_)],
  data.table::data.table(section = "v5_metadata", item = c("ihs_only_records", "ihs_only_u65_civ_m", "non_hisim_u65_ss_m", "oep_raw_100_150_share", "oep_trimmed_100_150_share", "oep_trim_alpha"),
                         version = "v5", value = c(ihs_n, ihs_u65_civ_m, non_hisim_u65_m, tr$raw_share, tr$realized_share, tr$alpha), ref = NA_real_),
  data.table::melt(seed_dt, id.vars = "seed", variable.name = "item", value.name = "value")[, .(section = "seed_noise_0_18_m", item = as.character(item), version = paste0("seed_", seed), value, ref = NA_real_)]
)
data.table::fwrite(summary_rows, file.path(res_dir, "v5_build_summary.csv"))
cat("\nUnder-65 coverage summary (M):\n")
print(data.table::dcast(cov_all, category + cbo ~ version, value.var = "value"), digits = 4)
cat("\nMarketplace projected FPL shares:\n")
print(mkt_all)
cat("\n4-seed 0-18 dual counts on v5:\n")
print(seed_dt)
cat(sprintf("DONE building v5 in %.1f s\n", proc.time()[["elapsed"]] - t00))
