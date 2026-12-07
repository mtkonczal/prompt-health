# =============================================================================
# build_v5_notrim_seeds.R   (Step 3 Phase C1; pre-registration docs/research/preregistrations/step3_c1_medikids_parents_prereg.md)
# Builds the untrimmed v5 seeds asec2026_persons_v5_notrim_s507/s508/s509.rds (dual-draw seeds 20260507-09, no OEP trim)
# for the C1 seed-noise check. build_v5.R is NOT run: it would rewrite v5, v5_notrim, the trimmed seeds, the wealth file and
# results/step2_v5_p4_2026-12/. Steps 1-2 and build_one_seed() below are copied verbatim from base_file/build_v5.R.
# Identity first: the default seed 20260506 rebuilt here must equal the saved asec2026_persons_v5_notrim.rds (every column
# identical(); attributes identical except the build timestamp marketplace_adjust$built). Stops otherwise.
# base_file/R/*.R is only sourced (06_taxes_eligibility.R and 06b_pe_cache.R define functions that are never called: the
# input v2 already carries the PolicyEngine outputs), so the PolicyEngine cache and every base_file/R file are untouched.
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript base_file/build_v5_notrim_seeds.R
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
v2_path <- file.path(data_dir, "asec2026_persons_v2.rds")
md5_06 <- unname(tools::md5sum(file.path(root, "base_file/R/06_taxes_eligibility.R")))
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
proj_dir <- Sys.glob(file.path(root, "data/raw/cbo_demographic_projections_2026-01_*/unzipped/57059-2026-01-Demographic-Projections"))[1]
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

# ---- identity: default seed vs the saved v5_notrim ----
# Columns: identical() one by one. Attributes: the nested metadata holds data.tables, whose .internal.selfref pointer never
# survives saveRDS/readRDS, so identical() is FALSE even for equal values; they are compared with all.equal(tolerance = 0)
# (exact values, pointer ignored), after dropping the build timestamp.
strip <- function(x) { a <- attributes(x); a$marketplace_adjust$built <- NULL; a[setdiff(names(a), c(".internal.selfref", "row.names"))] }
r0 <- build_one_seed(p, 20260506L, oep_target = NA_real_)$p
s0 <- readRDS(file.path(data_dir, "asec2026_persons_v5_notrim.rds"))
ok_cols <- identical(names(r0), names(s0)) && nrow(r0) == nrow(s0) && all(vapply(names(r0), function(v) identical(r0[[v]], s0[[v]]), logical(1)))
ok_attr <- isTRUE(all.equal(strip(r0), strip(s0), tolerance = 0))
cat(sprintf("[%5.1fs] identity vs saved v5_notrim: columns %s, attributes (minus build time) %s\n", proc.time()[["elapsed"]] - t00, ok_cols, ok_attr))
if (!(ok_cols && ok_attr)) stop("Rebuilt default seed differs from the saved v5_notrim: not building seeds.", call. = FALSE)
rm(r0, s0); invisible(gc())

for (sd in c(20260507L, 20260508L, 20260509L)) {
  px <- build_one_seed(p, sd, oep_target = NA_real_)$p
  sfx <- paste0("s", sd %% 1000L); out <- file.path(data_dir, sprintf("asec2026_persons_v5_notrim_%s.rds", sfx))
  saveRDS(px, out)
  c0 <- px[A_AGE <= 18]
  cat(sprintf("[%5.1fs] Saved %s (rows %d; 0-18 dual %.3fM, MCD %.3fM, UN %.3fM)\n", proc.time()[["elapsed"]] - t00, basename(out), nrow(px),
              sum(c0$wgt * (c0$cov_medicaid_adj == 1 & c0$cov_esi_adj == 1)) / 1e6, sum(c0$wgt * c0$cov_medicaid_adj) / 1e6, sum(c0$wgt * c0$uninsured_adj) / 1e6))
  rm(px, c0); invisible(gc())
}
stopifnot(identical(unname(tools::md5sum(file.path(root, "base_file/R/06_taxes_eligibility.R"))), md5_06))
cat(sprintf("DONE in %.0f s (06_taxes_eligibility.R md5 unchanged)\n", proc.time()[["elapsed"]] - t00))
