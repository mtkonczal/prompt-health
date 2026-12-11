# =============================================================================
# PORT: wave 2 v0.2 port of choice_model/analysis/acs_age_test.R (md5 cdcc6bc9edbd7dfafd86a0717553a636). # PORT:
# PORT: protocol docs/research/preregistrations/validation_scorecard_wave2_acs_age_decisions.md, commit 0b769d0. # PORT:
# PORT: two modes (first argument): v0110 = port check on the committed v0.1.10 model files; v02 = the registered v0.2 run. # PORT:
# PORT:   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/d34_v02/acs_age_test_v02.R v0110 # PORT:
# PORT:   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/d34_v02/acs_age_test_v02.R v02 # PORT:
# PORT: every changed or added line below carries a trailing "# PORT:" comment; the original header follows unchanged. # PORT:
# acs_age_test.R
# D34 ACS age-by-income test of the "high-income entrants are too old" question (hypothesis H-age).
# Protocol: docs/research/decisions/aca_acs_age_test_decisions.md (d159e59) INCLUDING its dated
#   "Implementation addendum, 2026-12-07" (Reviewer2 ruling 7, docs/research/results/d34_working_notes/
#   reviewer2_ruling_7.md), and docs/research/preregistrations/aca_acs_age_test_expectations.md. The addendum
#   governs where this header differs from d159e59 (model jackknife noise in the verdict, 5-year age cells).
# WRITTEN BEFORE ANY ACS VALUE WAS READ. ACS is held out: no ACS count, share or weight total was
#   tabulated or printed while writing this file; only CSV header rows and the Census data dictionaries
#   were inspected to confirm column names and codes. The first ACS values appear when this script runs.
#
# DATA: ACS 1-year PUMS person files (Census direct download, 2026-12-07), 2019, 2023, 2024:
#   data/raw/acs_pums_<year>_2026-12-07/csv_pus.zip (psam_pusa.csv + psam_pusb.csv, a state split: stacked).
#   SHA-256 of each zip is checked against its download_info.txt BEFORE any read (stop on mismatch):
#     2019 18e4ece4cc24781c01e8046c2d5afbabeb1f15452ddec43f60fdf3b1f6e67b92
#     2023 98b6ecb14b4830d1f2b54c265a5bd997828415c2dab14e17369c40e98b78d9d4
#     2024 afdc6d90c6e2f0bab365ed32d95ba4c4d8ac651162f46ac7861295b2dc469894
#   Columns: SERIALNO, SPORDER (read only for the duplicate-key guard, then dropped), AGEP, HINS1-HINS7,
#   POVPIP, PWGTP, PWGTP1-PWGTP80 (identical names in all three years). Person rows never leave memory:
#   each year is collapsed to cells and cached as aggregates only.
#
# UNIVERSES (persons aged 0-64 with non-missing POVPIP; POVPIP is blank for unrelated children under 15 and
#   people in select group quarters, who are excluded and reported by age band per year):
#   PRIMARY  direct purchase only: HINS2 == 1 and HINS1, HINS3-HINS7 all == 2.
#   BOUND    any direct purchase: HINS2 == 1 (includes people who also report other coverage).
#   Income: POVPIP >= cutoff (350 / 400 / 450; 501 = top code, included). Cells are 5-year age cells
#   (0-4, 5-9, 10-14, 15-18, 19-24, 25-29, ..., 60-64) by own AGEP; the four registered bands 0-18, 19-34,
#   35-49, 50-64 are sums of cells. Direct purchase includes off-exchange and non-ACA plans (registered caveat).
#
# MODEL ANALOGS: values from the committed results/aca_ptc_reconciliation/acs_test/model_side.csv (on- plus
#   off-exchange, annual FPL, under 65) and their delete-a-group jackknife SEs from model_jk.csv (written by
#   choice_model/analysis/acs_model_jk.R, run and committed before this script). A1 = enhanced stock share
#   aged 50-64 (0.352 at 400%); A2 = enhanced minus current-law net change, share aged 50-64 (0.487).
#   Guards: model_side.csv and model_jk.csv tracked and identical to HEAD; exactly one row per key; model_jk.csv
#   full-sample values equal model_side.csv at 1e-9; the registered 0.352 / 0.487 at 3 dp.
#
# ENDPOINTS (verdict = model minus ACS; interval = diff +/- 1.645 * sqrt(SE_ACS^2 + SE_JK^2); the combined
#   interval GOVERNS; an ACS-only "model fixed" interval and verdict are reported beside it):
#   A1  share aged 50-64 among under-65 primary-universe direct purchasers at >= 400% FPL, ACS 2023 and 2024
#       pooled: (N50_2023 + N50_2024) / (N_2023 + N_2024), each year on its own weights. Margin +/- 0.05.
#   A2  share aged 50-64 of the 2019 -> 2023 increase in the same universe at >= 400%:
#       (N50_2023 - N50_2019) / (N_2023 - N_2019). Margin +/- 0.10. Precondition: the increase in total N is
#       positive at the 90% level on the ACS SE (increase - 1.645 SE > 0), else A2 is inconclusive.
#   Pass if lo >= -margin and hi <= margin (inclusive); fail high if lo > margin; fail low if hi < -margin;
#   else inconclusive. All verdicts use unrounded values.
#   Vintage-bias directions (registered, reported beside each verdict, never change it): the model runs at
#   2026 prices, about 30% above 2023-24. A1: biased older, so a fail high is weakened, a pass or fail low is
#   robust. A2: the ACS increase is biased older, so a pass or fail low is weakened, a fail high robust.
#   No outcome changes a parameter or default.
#
# SENSITIVITIES (no verdict; combined and ACS-only intervals; model analog beside where one exists):
#   A1 and A2 at 350% and 450%; A2 for 2019 -> 2024; A1 and A2 on the bound universe; A1 by year; age bands
#   0-18, 19-34, 35-49 for both endpoints (A1 band analogs are new, from model_jk.csv); A2 age-standardized
#   to the 2019 under-65 population at >= 400% on 5-year cells summed to bands, and on the four bands beside
#   it. Every A2 row reports its increase total with a 90% interval and positivity flag. Marketplace-only
#   model values are shown beside the on- plus off-exchange analogs where model_side.csv holds them.
#   Descriptive (acs_a2_decomp.csv): per cell, band and total, dN = (r23 - r19) * P19 + r23 * (P23 - P19).
#   The model's net change is at fixed population, so the age-standardized share is the closer analog; the
#   registered primary A2 is unchanged.
#
# VARIANCE: successive-difference replication, Var(X) = 4/80 * sum_r (X_r - X_0)^2, r = 1..80; Cov analogous.
#   Years are independent samples, so variances and covariances add across years and ratios use the delta
#   method. Paired replicates (replicate r of every year together) are a cross-check only (se_paired_xcheck).
#   Age-standardized and decomposition SEs: replicates of one year perturbed with the other year at full
#   sample, the two 4/80 variances summed (independent years), paired SE as cross-check.
#
# GUARDS (stop on failure): zip SHA-256 equals download_info.txt; required columns in both psam files; no
#   duplicate (SERIALNO, SPORDER) across the stacked a + b files; main PWGTP >= 1 for every person
#   (replicate weights may be negative: only their totals are checked); POVPIP NA or 0..501; HINS1-HINS7 in
#   {1, 2}; AGEP in 0..99; weighted total of all persons 320M-345M; every replicate total within 2% of the
#   main total; model guards above. All run on ALL persons before any filtering.
#
# OUTPUTS (results/aca_ptc_reconciliation/acs_test/): acs_cells.csv, acs_endpoints.csv, acs_sensitivity.csv,
#   acs_a2_decomp.csv, acs_missing_povpip.csv, acs_guard_report.csv, acs_manifest_run.csv. Replicate-level cell
#   aggregates are cached under choice_model/output/acs_age_test/ (gitignored), keyed by zip SHA, a cache
#   version and this script's md5.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_age_test.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

MODE <- commandArgs(TRUE)[1]   # PORT: mode selects the model files and output directory
if (is.na(MODE) || !MODE %in% c("v0110", "v02")) stop("Usage: Rscript acs_age_test_v02.R v0110|v02", call. = FALSE)   # PORT:
# PORT: registered v0.2 values, filled from the dated addendum before any ACS run (NA stops v02 mode).
V02_A1 <- 0.362; V02_A2 <- 0.578          # PORT: from Addendum 1 (04b6144), before any ACS run
V02_SIDE_SHA <- "72d27805d8479e4c4c763057ca26246b8b163276dc02b291493ea38e58db5808"; V02_JK_SHA <- "09c8cef9b92ee3891befc9a75075594a24c51787b90b33a7892b203172043e70"   # PORT: Addendum 1 SHA-256 of model_side.csv and model_jk.csv
sha256 <- function(path) strsplit(system2("shasum", c("-a", "256", path), stdout = TRUE)[1], " ")[[1]][1]   # PORT:
if (MODE == "v0110") {   # PORT: port check on the committed v0.1.10 model files
  MODEL_CSV <- "results/aca_ptc_reconciliation/acs_test/model_side.csv"   # PORT:
  JK_CSV <- "results/aca_ptc_reconciliation/acs_test/model_jk.csv"   # PORT:
  OUT_DIR <- "choice_model/output/acs_age_test_v02/portcheck"   # PORT: scratch output, compared with the committed v0.1.10 outputs
} else {   # PORT: registered v0.2 run
  OUT_DIR <- "results/validation_v2/d34_v02/acs"   # PORT:
  MODEL_CSV <- file.path(OUT_DIR, "model_side.csv")   # PORT:
  JK_CSV <- file.path(OUT_DIR, "model_jk.csv")   # PORT:
}
CACHE_DIR <- "choice_model/output/acs_age_test_v02"   # PORT: same cache for both modes, so both runs share one cache build
CACHE_VERSION <- 2L      # v2: 13 five-year age cells; v1 (4 bands) caches must not be reused
SCRIPT_MD5 <- unname(tools::md5sum("choice_model/validation_v2/d34_v02/acs_age_test_v02.R"))   # PORT: any edit to this script invalidates the cache
YEARS <- c(2019L, 2023L, 2024L)
Z90 <- qnorm(0.95)
MARGIN <- c(A1 = 0.05, A2 = 0.10)
BAND_LAB <- c("0-18", "19-34", "35-49", "50-64")
BAND_MODEL <- c("a00_18", "a19_34", "a35_49", "a50_64")
CELL_LAB <- c("0-4", "5-9", "10-14", "15-18", "19-24", "25-29", "30-34", "35-39", "40-44", "45-49", "50-54", "55-59", "60-64")
CELL_BAND <- c(1L, 1L, 1L, 1L, 2L, 2L, 2L, 3L, 3L, 3L, 4L, 4L, 4L)
BAND_CELLS <- lapply(1:4, function(b) which(CELL_BAND == b))
ALLC <- 1:13
WCOLS <- c("PWGTP", paste0("PWGTP", 1:80))
HCOLS <- paste0("HINS", 1:7)
NEED <- c("SERIALNO", "SPORDER", "AGEP", HCOLS, "POVPIP", WCOLS)
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(CACHE_DIR, showWarnings = FALSE, recursive = TRUE)
t_start <- Sys.time()

# ---- model analogs, JK SEs and guards -----------------------------------------------------------------
# Both model files must be tracked and identical to HEAD (diff alone returns 0 for an untracked file).
for (f in c(MODEL_CSV, JK_CSV))
  if (system2("git", c("ls-files", "--error-unmatch", f), stdout = FALSE, stderr = FALSE) != 0L ||
      system2("git", c("diff", "--quiet", "HEAD", "--", f)) != 0L)
    stop(f, " is not committed and unchanged at HEAD", call. = FALSE)
# Plain data.frames: inside data.table's i, a column name shadows a same-named function argument, and ..var
# is not valid in i, so lookups use base subsetting.
model <- as.data.frame(fread(MODEL_CSV))
jk <- as.data.frame(fread(JK_CSV))
model_val <- function(kind, fpl, side, metric) {
  v <- model$value[model$kind == kind & model$fpl_def == fpl & model$side == side & model$metric == metric]
  if (length(v) != 1L) stop(sprintf("model_side.csv: %d rows for %s/%s/%s/%s", length(v), kind, fpl, side, metric), call. = FALSE)
  v
}
jk_row <- function(kind, cut, metric) {
  f <- sprintf("ge%d_annual", cut)
  r <- jk[jk$kind == kind & jk$fpl_def == f & jk$metric == metric, , drop = FALSE]
  if (nrow(r) != 1L) stop(sprintf("model_jk.csv: %d rows for %s/%s/%s", nrow(r), kind, f, metric), call. = FALSE)
  r
}
# Returns list(v = model value, se = JK SE). The JK file's full-sample value must equal model_side.csv
# (where model_side.csv holds the value) to 1e-9.
chk <- function(v_jk, v_side, label) {
  if (!is.na(v_side) && abs(v_jk - v_side) > 1e-9 * max(1, abs(v_side))) stop(sprintf("model_jk.csv vs model_side.csv mismatch: %s (%.15g vs %.15g)", label, v_jk, v_side), call. = FALSE)
}
band_metric <- function(b, denom) if (b == 4L) paste0("share_50_64_of_", denom) else paste0("share_", BAND_MODEL[b], "_of_", denom)
mj_a1 <- function(cut, b = 4L, kind = "A1_mkt_plus_offexchange") {
  r <- jk_row(kind, cut, band_metric(b, "all_ages"))
  if (b == 4L) chk(r$value, model_val(kind, sprintf("ge%d_annual", cut), "scen", "share_50_64_of_all_ages"), paste(kind, cut, "A1"))
  list(v = r$value, se = r$se_jk)
}
mj_a2 <- function(cut, b = 4L, kind = "A2_mkt_plus_offexchange") {
  r <- jk_row(kind, cut, band_metric(b, "net_change")); f <- sprintf("ge%d_annual", cut)
  side_v <- if (b == 4L) model_val(kind, f, "scen_minus_base", "share_50_64_of_net_change") else
    model_val(kind, f, "scen_minus_base", paste0("net_people_m_", BAND_MODEL[b])) / model_val(kind, f, "scen_minus_base", "net_people_m_all_ages")
  chk(r$value, side_v, paste(kind, cut, "A2 band", b))
  list(v = r$value, se = r$se_jk)
}
# Marketplace-only model value beside (value only, from model_side.csv; no SE needed).
mkt_a1 <- function(cut) model_val("A1_marketplace_only", sprintf("ge%d_annual", cut), "scen", "share_50_64_of_all_ages")
mkt_a2 <- function(cut, b = 4L) {
  f <- sprintf("ge%d_annual", cut)
  if (b == 4L) model_val("A2_marketplace_only", f, "scen_minus_base", "share_50_64_of_net_change") else
    model_val("A2_marketplace_only", f, "scen_minus_base", paste0("net_people_m_", BAND_MODEL[b])) / model_val("A2_marketplace_only", f, "scen_minus_base", "net_people_m_all_ages")
}
MODEL_A1 <- mj_a1(400L); MODEL_A2 <- mj_a2(400L)
# Registered values, then full precision against the JK file (done inside mj_*). Rounding is only the
# registered-value check, never a comparison.
if (MODE == "v0110") {   # PORT: v0.1.10 registered values, behavior unchanged
  if (round(MODEL_A1$v, 3) != 0.352 || round(MODEL_A2$v, 3) != 0.487)
    stop(sprintf("Model analog guard failed: A1 %.9f (registered 0.352), A2 %.9f (registered 0.487)", MODEL_A1$v, MODEL_A2$v), call. = FALSE)   # PORT: indented only
} else {   # PORT: v02 mode checks the dated-addendum values and both file hashes, before any ACS data is touched
  if (anyNA(c(V02_A1, V02_A2, V02_SIDE_SHA, V02_JK_SHA)))   # PORT:
    stop("v02 mode: V02_A1, V02_A2, V02_SIDE_SHA, V02_JK_SHA must be filled from the dated addendum", call. = FALSE)   # PORT:
  if (round(MODEL_A1$v, 3) != V02_A1 || round(MODEL_A2$v, 3) != V02_A2)   # PORT:
    stop(sprintf("Model analog guard failed: A1 %.9f (registered %.3f), A2 %.9f (registered %.3f)", MODEL_A1$v, V02_A1, MODEL_A2$v, V02_A2), call. = FALSE)   # PORT:
  if (!identical(sha256(MODEL_CSV), V02_SIDE_SHA) || !identical(sha256(JK_CSV), V02_JK_SHA))   # PORT:
    stop("v02 mode: model_side.csv or model_jk.csv SHA-256 differs from the dated addendum", call. = FALSE)   # PORT:
}

# ---- data access and per-year aggregation -------------------------------------------------------------
zip_path <- function(y) sprintf("data/raw/acs_pums_%d_2026-12-07/csv_pus.zip", y)
recorded_sha <- function(y) {
  ln <- grep("File: csv_pus.zip", readLines(sprintf("data/raw/acs_pums_%d_2026-12-07/download_info.txt", y), warn = FALSE), value = TRUE)
  m <- regmatches(ln, regexpr("SHA256: [0-9a-f]{64}", ln))
  if (length(m) != 1L) stop("No unique SHA256 for csv_pus.zip in download_info.txt, year ", y, call. = FALSE)
  sub("SHA256: ", "", m)
}
verify_sha <- function(y) {
  got <- digest::digest(file = zip_path(y), algo = "sha256", serialize = FALSE)
  want <- recorded_sha(y)
  if (!identical(got, want)) stop(sprintf("SHA-256 mismatch for %s: %s vs recorded %s", zip_path(y), got, want), call. = FALSE)
  got
}
read_psam <- function(y, part) {
  cmd <- sprintf("unzip -p '%s' psam_pus%s.csv", zip_path(y), part)
  hdr <- names(data.table::fread(cmd = paste0(cmd, " | head -1"), header = TRUE, nrows = 0L))
  miss <- setdiff(NEED, hdr)
  if (length(miss)) stop(sprintf("Year %d psam_pus%s missing columns: %s", y, part, paste(miss, collapse = ", ")), call. = FALSE)
  # Weights as double so sums over millions of persons cannot overflow integer; SERIALNO as character
  # (alphanumeric in 2023 on); HINS are "1"/"2" strings in the dictionary but read as integer codes.
  data.table::fread(cmd = cmd, select = NEED, showProgress = FALSE,
                    colClasses = list(character = "SERIALNO", numeric = WCOLS, integer = c("SPORDER", "AGEP", HCOLS, "POVPIP")))
}

process_year <- function(y) {
  sha <- verify_sha(y)
  cache <- file.path(CACHE_DIR, sprintf("cells_%d.rds", y))
  if (file.exists(cache)) {
    obj <- readRDS(cache)
    if (identical(obj$zip_sha, sha) && identical(obj$version, CACHE_VERSION) && identical(obj$script_md5, SCRIPT_MD5)) { message(sprintf("Year %d: cache reused (zip SHA, version and script md5 match)", y)); return(obj) }
    message(sprintf("Year %d: cache SHA or version differs, rebuilding", y))
  }
  message(sprintf("Year %d: reading", y))
  pa <- read_psam(y, "a"); pb <- read_psam(y, "b")
  dt <- data.table::rbindlist(list(pa, pb), use.names = TRUE)
  rm(pa, pb); invisible(gc())   # free the two parts: halves the peak
  # Guards that need ALL persons run before any filtering.
  if (anyDuplicated(dt, by = c("SERIALNO", "SPORDER")) > 0L) stop(sprintf("Year %d: duplicate (SERIALNO, SPORDER) across stacked psam files", y), call. = FALSE)
  dt[, c("SERIALNO", "SPORDER") := NULL]
  if (min(dt$PWGTP) < 1) stop(sprintf("Year %d: main weight PWGTP < 1 for some person", y), call. = FALSE)
  if (!all(is.na(dt$POVPIP) | (dt$POVPIP >= 0L & dt$POVPIP <= 501L))) stop(sprintf("Year %d: POVPIP outside NA or 0..501", y), call. = FALSE)
  tot <- unlist(dt[, lapply(.SD, sum), .SDcols = WCOLS], use.names = FALSE)   # 81 weighted totals, double
  hins_ok <- all(vapply(HCOLS, function(h) all(dt[[h]] %in% 1:2), logical(1)))
  age_ok <- !anyNA(dt$AGEP) && min(dt$AGEP) >= 0L && max(dt$AGEP) <= 99L
  if (!hins_ok) stop(sprintf("Year %d: HINS1-HINS7 not all in {1,2} (or NA present)", y), call. = FALSE)
  if (!age_ok) stop(sprintf("Year %d: AGEP outside 0..99 or NA", y), call. = FALSE)
  if (!(tot[1L] > 320e6 && tot[1L] < 345e6)) stop(sprintf("Year %d: weighted total %.0f outside 320M-345M", y, tot[1L]), call. = FALSE)
  rel_dev <- max(abs(tot[-1L] / tot[1L] - 1))
  if (rel_dev > 0.02) stop(sprintf("Year %d: replicate total deviates %.4f from main total (> 2%%)", y, rel_dev), call. = FALSE)
  n_all <- nrow(dt)

  # Cell keys. pov_bin: 0 <350, 1 350-399, 2 400-449, 3 >=450, 9 missing POVPIP. Cutoff aggregates are
  # cumulative sums of bins, so one pass over the person file serves every registered cutoff.
  dt <- dt[AGEP < 65L]
  dt[, age_cell := findInterval(AGEP, c(5L, 10L, 15L, 19L, 25L, 30L, 35L, 40L, 45L, 50L, 55L, 60L)) + 1L]
  dt[, pov_bin := fifelse(is.na(POVPIP), 9L, findInterval(POVPIP, c(350L, 400L, 450L)))]
  dt[, dp_any := as.integer(HINS2 == 1L)]
  dt[, dp_only := as.integer(HINS2 == 1L & ((HINS1 == 2L) + (HINS3 == 2L) + (HINS4 == 2L) + (HINS5 == 2L) + (HINS6 == 2L) + (HINS7 == 2L)) == 6L)]
  cells <- dt[, c(list(n = .N), lapply(.SD, sum)), by = .(age_cell, pov_bin, dp_any, dp_only), .SDcols = WCOLS]
  setorder(cells, age_cell, pov_bin, dp_any, dp_only)
  rm(dt); invisible(gc())
  obj <- list(version = CACHE_VERSION, script_md5 = SCRIPT_MD5, year = y, zip_sha = sha, meta = cells[, .(age_cell, pov_bin, dp_any, dp_only, n)],
              W = as.matrix(cells[, ..WCOLS]), total_all = tot, n_all_persons = n_all, rel_dev_max = rel_dev,
              hins_ok = hins_ok, age_ok = age_ok)
  saveRDS(obj, cache)
  obj
}
yr <- setNames(lapply(YEARS, process_year), as.character(YEARS))

# ---- count vectors (81 values: main weight then 80 replicates) ----------------------------------------
# kind: "primary" / "bound" direct purchasers, or "pop" = all under-65 persons (denominator for rates).
# cut: 350 / 400 / 450 or 0 for all non-missing-income persons. cells: indices into the 13 age cells.
min_bin <- c(`0` = 0L, `350` = 1L, `400` = 2L, `450` = 3L)
sel <- function(year, kind, cut, cells) {
  m <- yr[[as.character(year)]]$meta
  m$age_cell %in% cells & m$pov_bin != 9L & m$pov_bin >= min_bin[[as.character(cut)]] &
    switch(kind, primary = m$dp_only == 1L, bound = m$dp_any == 1L, pop = rep(TRUE, nrow(m)))
}
cv <- function(year, kind, cut, cells) colSums(yr[[as.character(year)]]$W[sel(year, kind, cut, cells), , drop = FALSE])
nun <- function(year, kind, cut, cells) sum(yr[[as.character(year)]]$meta$n[sel(year, kind, cut, cells)])

# ---- variance helpers ---------------------------------------------------------------------------------
sdr_var <- function(x) 4 / 80 * sum((x[-1L] - x[1L])^2)
sdr_cov <- function(x, y) 4 / 80 * sum((x[-1L] - x[1L]) * (y[-1L] - y[1L]))
sdr_se <- function(x) sqrt(sdr_var(x))

# A "quantity" is a named list of signed 81-vectors, one per independent year. Sums and differences across
# years keep the years separate, so variance and covariance add across independent samples.
q_make <- function(signs, fun) Map(function(y, s) s * fun(as.integer(y)), names(signs), signs)
q_est <- function(q) sum(vapply(q, function(v) v[1L], numeric(1)))
q_var <- function(q) sum(vapply(q, sdr_var, numeric(1)))
q_cov <- function(a, b) { ys <- intersect(names(a), names(b)); sum(vapply(ys, function(y) sdr_cov(a[[y]], b[[y]]), numeric(1))) }
q_paired <- function(q) Reduce(`+`, q)     # replicate r of every year added together (cross-check only)

share_delta <- function(a, b) {
  Ea <- q_est(a); Eb <- q_est(b); R <- Ea / Eb
  v <- (q_var(a) + R^2 * q_var(b) - 2 * R * q_cov(a, b)) / Eb^2
  list(est = R, se = sqrt(max(v, 0)), num = Ea, den = Eb, den_se = sqrt(q_var(b)))
}
share_paired <- function(a, b) sdr_se(q_paired(a) / q_paired(b))

# Share of band `num_band` (4 = 50-64) in all ages, for a (years, signs) spec.
share_spec <- function(signs, kind, cut, num_band = 4L) {
  a <- q_make(signs, function(y) cv(y, kind, cut, BAND_CELLS[[num_band]]))
  b <- q_make(signs, function(y) cv(y, kind, cut, ALLC))
  s <- share_delta(a, b); s$se_paired <- share_paired(a, b)
  s$n_unw <- sum(vapply(names(signs), function(y) nun(as.integer(y), kind, cut, BAND_CELLS[[num_band]]), numeric(1)))
  s
}

# Independent-years SE of any vector-valued statistic f(i, j) of (year-1 replicate i, year-0 replicate j):
# year 1's 80 replicates with year 0 at full sample, plus the reverse; the two 4/80 variances add.
indep_se <- function(f) {
  full <- f(1L, 1L)
  v1 <- vapply(2:81, function(i) (f(i, 1L) - full)^2, numeric(length(full)))
  v0 <- vapply(2:81, function(j) (f(1L, j) - full)^2, numeric(length(full)))
  # setNames: rowSums drops names, and callers index the result by statistic name.
  list(est = full, se = setNames(sqrt(4 / 80 * (rowSums(matrix(v1, nrow = length(full))) + rowSums(matrix(v0, nrow = length(full))))), names(full)),
       se_paired = { pr <- matrix(vapply(1:81, function(r) f(r, r), numeric(length(full))), nrow = length(full))
                     setNames(sqrt(4 / 80 * rowSums((pr[, -1L, drop = FALSE] - pr[, 1L])^2)), names(full)) })
}

# Age-standardized A2: direct-purchase rate by age cell, increase evaluated at the 2019 population, on
# 5-year cells summed to the four bands (primary) and on the four bands directly (beside).
std_a2 <- function(y1, y0, kind, cut) {
  mats <- function(k, y) sapply(ALLC, function(a) cv(y, k, cut, a))     # 81 x 13
  D1 <- mats(kind, y1); P1 <- mats("pop", y1); D0 <- mats(kind, y0); P0 <- mats("pop", y0)
  if (any(P0[1L, ] <= 0) || any(P1[1L, ] <= 0)) stop("Empty age cell in the population denominator", call. = FALSE)
  f <- function(i, j) {
    inc5 <- (D1[i, ] / P1[i, ] - D0[j, ] / P0[j, ]) * P0[j, ]
    inc4 <- vapply(1:4, function(b) { cl <- BAND_CELLS[[b]]
      (sum(D1[i, cl]) / sum(P1[i, cl]) - sum(D0[j, cl]) / sum(P0[j, cl])) * sum(P0[j, cl]) }, numeric(1))
    c(share5 = sum(inc5[BAND_CELLS[[4]]]) / sum(inc5), total5 = sum(inc5), share4 = inc4[4L] / sum(inc4), total4 = sum(inc4))
  }
  indep_se(f)
}

# Descriptive split of the raw A2 increase per cell, band and total: dN = rate effect + population effect.
decomp_a2 <- function(y1, y0, kind, cut) {
  units <- c(lapply(ALLC, identity), BAND_CELLS, list(ALLC))
  lab <- c(CELL_LAB, BAND_LAB, "0-64"); lvl <- c(rep("cell5", 13), rep("band4", 4), "total")
  M <- function(k, y, cl) cv(y, k, cut, cl)
  pre <- lapply(units, function(cl) list(D1 = M(kind, y1, cl), P1 = M("pop", y1, cl), D0 = M(kind, y0, cl), P0 = M("pop", y0, cl)))
  f <- function(i, j) unlist(lapply(pre, function(u) {
    r1 <- u$D1[i] / u$P1[i]; r0 <- u$D0[j] / u$P0[j]
    c(dN = u$D1[i] - u$D0[j], rate = (r1 - r0) * u$P0[j], pop = r1 * (u$P1[i] - u$P0[j]))
  }))
  r <- indep_se(f)
  idx <- seq(1, 3 * length(units), by = 3)
  rbindlist(lapply(seq_along(units), function(k) {
    u <- pre[[k]]; cl <- units[[k]]
    data.table(level = lvl[k], age = lab[k], year1 = y1, year0 = y0, universe = kind, cutoff = cut,
               N1 = u$D1[1L], N0 = u$D0[1L], P1 = u$P1[1L], P0 = u$P0[1L], rate1 = u$D1[1L] / u$P1[1L], rate0 = u$D0[1L] / u$P0[1L],
               dN = r$est[idx[k]], dN_se = r$se[idx[k]], rate_effect = r$est[idx[k] + 1L], rate_effect_se = r$se[idx[k] + 1L],
               pop_effect = r$est[idx[k] + 2L], pop_effect_se = r$se[idx[k] + 2L])
  }))
}

# ---- verdicts -----------------------------------------------------------------------------------------
interval <- function(model_v, est, se_acs, se_jk = 0) {
  se <- sqrt(se_acs^2 + se_jk^2); d <- model_v - est
  list(se = se, diff = d, lo = d - Z90 * se, hi = d + Z90 * se)
}
verdict_of <- function(lo, hi, margin, precond = TRUE) {
  if (!precond) "inconclusive (increase not positive at 90%)"
  else if (lo >= -margin && hi <= margin) "pass"
  else if (lo > margin) "fail_high"
  else if (hi < -margin) "fail_low"
  else "inconclusive"
}
vintage_note <- function(endpoint, v) {
  # Registered directions: A1 (model biased older) weakens a fail high only; A2 (ACS increase biased older)
  # weakens a pass or fail low only. Inconclusive verdicts carry no vintage statement.
  if (startsWith(v, "inconclusive")) return("n/a")
  if (endpoint == "A1") { if (v == "fail_high") "weakened (model biased older)" else "robust (model biased older)" }
  else { if (v %in% c("pass", "fail_low")) "weakened (ACS increase biased older)" else "robust (ACS increase biased older)" }
}
increase_cols <- function(ep, s) {
  if (ep != "A2") return(list(inc = NA_real_, inc_se = NA_real_, inc_lo = NA_real_, inc_hi = NA_real_, inc_pos = NA))
  list(inc = s$den, inc_se = s$den_se, inc_lo = s$den - Z90 * s$den_se, inc_hi = s$den + Z90 * s$den_se, inc_pos = s$den - Z90 * s$den_se > 0)
}

# ---- primary endpoints --------------------------------------------------------------------------------
A1_SIGNS <- c(`2023` = 1, `2024` = 1)
A2_SIGNS <- c(`2023` = 1, `2019` = -1)

endpoint_row <- function(ep, signs, cut, mj, m_mkt) {
  s <- share_spec(signs, "primary", cut); ic <- increase_cols(ep, s)
  pos <- if (ep == "A2") ic$inc_pos else TRUE
  iv <- interval(mj$v, s$est, s$se, mj$se); io <- interval(mj$v, s$est, s$se, 0)
  v <- verdict_of(iv$lo, iv$hi, MARGIN[[ep]], pos); vo <- verdict_of(io$lo, io$hi, MARGIN[[ep]], pos)
  data.table(endpoint = ep, years = paste(names(signs), collapse = "+"), universe = "primary", cutoff = cut,
             model = mj$v, model_marketplace_only = m_mkt, se_jk = mj$se, acs = s$est, se_acs = s$se, se_paired_xcheck = s$se_paired,
             se_total = iv$se, diff = iv$diff, lo = iv$lo, hi = iv$hi, margin = MARGIN[[ep]], verdict = v,
             vintage_bias_effect = vintage_note(ep, v),
             lo_acs_only = io$lo, hi_acs_only = io$hi, verdict_model_fixed = vo,
             numerator_est = s$num, denominator_est = s$den, denominator_se = s$den_se,
             increase_total_est = ic$inc, increase_total_se = ic$inc_se, increase_ci90_lo = ic$inc_lo,
             increase_ci90_hi = ic$inc_hi, increase_positive_90 = ic$inc_pos, n_unweighted_num = s$n_unw)
}
endpoints <- rbindlist(list(
  endpoint_row("A1", A1_SIGNS, 400L, MODEL_A1, mkt_a1(400L)),
  endpoint_row("A2", A2_SIGNS, 400L, MODEL_A2, mkt_a2(400L))))

# ---- sensitivities (no verdict) -----------------------------------------------------------------------
NO_ANALOG <- "no model analog"
sens_row <- function(id, ep, signs, kind, cut, num_band, desc, mj = NULL, m_mkt = NA_real_, note = "") {
  s <- share_spec(signs, kind, cut, num_band); ic <- increase_cols(ep, s)
  mv <- if (is.null(mj)) NA_real_ else mj$v; ms <- if (is.null(mj)) NA_real_ else mj$se
  iv <- interval(mv, s$est, s$se, ms); io <- interval(mv, s$est, s$se, 0)
  data.table(id = id, endpoint = ep, description = desc, years = paste(names(signs), collapse = "+"), universe = kind,
             cutoff = cut, age_band = BAND_LAB[num_band], model = mv, model_marketplace_only = m_mkt, se_jk = ms,
             acs = s$est, se_acs = s$se, se_paired_xcheck = s$se_paired, diff = iv$diff, lo = iv$lo, hi = iv$hi,
             lo_acs_only = io$lo, hi_acs_only = io$hi, denominator_est = s$den, denominator_se = s$den_se,
             increase_total_est = ic$inc, increase_total_se = ic$inc_se, increase_ci90_lo = ic$inc_lo, increase_ci90_hi = ic$inc_hi,
             increase_positive_90 = ic$inc_pos, note = note)
}
sens <- list(); add <- function(x) sens[[length(sens) + 1L]] <<- x
for (cut in c(350L, 450L)) {
  add(sens_row(sprintf("A1_ge%d", cut), "A1", A1_SIGNS, "primary", cut, 4L, sprintf("A1 at %d%% FPL cutoff", cut), mj_a1(cut), mkt_a1(cut)))
  add(sens_row(sprintf("A2_ge%d", cut), "A2", A2_SIGNS, "primary", cut, 4L, sprintf("A2 at %d%% FPL cutoff", cut), mj_a2(cut), mkt_a2(cut)))
}
add(sens_row("A2_2019_2024", "A2", c(`2024` = 1, `2019` = -1), "primary", 400L, 4L, "A2 with 2024 as the enhanced-credit year", MODEL_A2, mkt_a2(400L),
             "same CY2026 analog (model is a CY2026 contrast, not tied to ACS year); no verdict"))
add(sens_row("A2_bound", "A2", A2_SIGNS, "bound", 400L, 4L, "A2 on bound universe (any direct purchase)", MODEL_A2, mkt_a2(400L),
             "same CY2026 analog (model coverage is not the bound universe); no verdict"))
add(sens_row("A1_bound", "A1", A1_SIGNS, "bound", 400L, 4L, "A1 on bound universe (any direct purchase)", MODEL_A1, mkt_a1(400L),
             "same CY2026 analog (model coverage is not the bound universe); no verdict"))
for (y in c(2023L, 2024L))
  add(sens_row(sprintf("A1_%d", y), "A1", setNames(1, as.character(y)), "primary", 400L, 4L, sprintf("A1 in ACS %d only", y), MODEL_A1, mkt_a1(400L),
               "model analog is the same CY2026 A1 value"))
for (b in 1:3) {
  add(sens_row(sprintf("A1_band_%s", BAND_LAB[b]), "A1", A1_SIGNS, "primary", 400L, b, sprintf("A1 share aged %s", BAND_LAB[b]), mj_a1(400L, b), jk_row("A1_marketplace_only", 400L, band_metric(b, "all_ages"))$value,
               "model band share from model_jk.csv (new analog)"))
  add(sens_row(sprintf("A2_band_%s", BAND_LAB[b]), "A2", A2_SIGNS, "primary", 400L, b, sprintf("A2 share of increase aged %s", BAND_LAB[b]),
               mj_a2(400L, b), mkt_a2(400L, b), "model = band net change / total net change"))
}
sens_dt <- rbindlist(sens, fill = TRUE)

sa <- std_a2(2023L, 2019L, "primary", 400L)
std_row <- function(id, desc, k_share, k_total) { iv <- interval(MODEL_A2$v, sa$est[[k_share]], sa$se[[k_share]], MODEL_A2$se)
  io <- interval(MODEL_A2$v, sa$est[[k_share]], sa$se[[k_share]], 0)
  data.table(
  id = id, endpoint = "A2", description = desc, years = "2023+2019", universe = "primary", cutoff = 400L, age_band = "50-64",
  model = MODEL_A2$v, model_marketplace_only = mkt_a2(400L), se_jk = MODEL_A2$se, acs = sa$est[[k_share]], se_acs = sa$se[[k_share]],
  se_paired_xcheck = sa$se_paired[[k_share]], diff = iv$diff, lo = iv$lo, hi = iv$hi, lo_acs_only = io$lo, hi_acs_only = io$hi,
  denominator_est = sa$est[[k_total]], denominator_se = sa$se[[k_total]], increase_total_est = sa$est[[k_total]], increase_total_se = sa$se[[k_total]],
  increase_ci90_lo = sa$est[[k_total]] - Z90 * sa$se[[k_total]], increase_ci90_hi = sa$est[[k_total]] + Z90 * sa$se[[k_total]],
  increase_positive_90 = sa$est[[k_total]] - Z90 * sa$se[[k_total]] > 0,
  note = "closer analog per addendum (7): the model's net change is at fixed population; no verdict. SE: independent-years perturbation (each year's replicates with the other at full sample); paired SE in se_paired_xcheck; denominator_est = standardized total increase")
}
sens_dt <- rbindlist(list(sens_dt,
  std_row("A2_age_std_cell5", "A2 age-standardized to the 2019 under-65 population at >= 400%, 5-year cells summed to bands", "share5", "total5"),
  std_row("A2_age_std_band4", "A2 age-standardized to the 2019 under-65 population at >= 400%, four bands", "share4", "total4")), fill = TRUE)

# ---- cell-level, decomposition and guard outputs ------------------------------------------------------
cell_rows <- list()
unit_sets <- c(lapply(ALLC, identity), BAND_CELLS, list(ALLC))
unit_lab <- c(CELL_LAB, BAND_LAB, "0-64"); unit_lvl <- c(rep("cell5", 13), rep("band4", 4), "total")
for (y in YEARS) for (kind in c("primary", "bound")) for (cut in c(350L, 400L, 450L)) for (k in seq_along(unit_sets)) {
  e <- cv(y, kind, cut, unit_sets[[k]]); p <- cv(y, "pop", cut, unit_sets[[k]])
  cell_rows[[length(cell_rows) + 1L]] <- data.table(year = y, universe = kind, cutoff = cut, level = unit_lvl[k], age = unit_lab[k],
    n_unweighted = nun(y, kind, cut, unit_sets[[k]]), est = e[1L], se = sdr_se(e), pop_est = p[1L], pop_se = sdr_se(p), rate = e[1L] / p[1L])
}
cells_out <- rbindlist(cell_rows)
decomp <- decomp_a2(2023L, 2019L, "primary", 400L)

guard_rows <- rbindlist(lapply(YEARS, function(y) {
  o <- yr[[as.character(y)]]
  data.table(year = y, zip_sha256 = o$zip_sha, cache_version = o$version, n_persons_all_ages = o$n_all_persons, weighted_total_all_ages = o$total_all[1L],
    max_rel_dev_replicate_total = o$rel_dev_max, hins_values_ok = o$hins_ok, agep_ok = o$age_ok)
}))
# Missing POVPIP by age band per year: all under-65 persons, primary and bound direct purchasers.
miss_rows <- rbindlist(lapply(YEARS, function(y) {
  o <- yr[[as.character(y)]]; m <- o$meta; W <- o$W[, 1L]
  rbindlist(lapply(c(1:4, 0L), function(b) {
    ok <- if (b == 0L) rep(TRUE, nrow(m)) else CELL_BAND[m$age_cell] == b; mp <- m$pov_bin == 9L
    data.table(year = y, age_band = if (b == 0L) "0-64" else BAND_LAB[b],
      persons_w_missing = sum(W[ok & mp]), persons_n_missing = sum(m$n[ok & mp]), persons_w_nonmissing = sum(W[ok & !mp]), persons_n_nonmissing = sum(m$n[ok & !mp]),
      primary_dp_w_missing = sum(W[ok & mp & m$dp_only == 1L]), primary_dp_n_missing = sum(m$n[ok & mp & m$dp_only == 1L]),
      primary_dp_w_nonmissing = sum(W[ok & !mp & m$dp_only == 1L]), primary_dp_n_nonmissing = sum(m$n[ok & !mp & m$dp_only == 1L]),
      bound_dp_w_missing = sum(W[ok & mp & m$dp_any == 1L]), bound_dp_n_missing = sum(m$n[ok & mp & m$dp_any == 1L]),
      bound_dp_w_nonmissing = sum(W[ok & !mp & m$dp_any == 1L]), bound_dp_n_nonmissing = sum(m$n[ok & !mp & m$dp_any == 1L]))
  }))
}))

manifest <- data.table(item = c(paste0("zip_sha256_", YEARS), "protocol_commit", "r_version", "data.table_version", "git_head", "run_start", "run_minutes",
                               "model_se_A1_jk", "model_se_A2_jk", "model_jk_csv_md5", "model_side_csv_md5"),
  value = c(vapply(YEARS, function(y) yr[[as.character(y)]]$zip_sha, character(1)), if (MODE == "v0110") "d159e59 plus addendum 2026-12-07 (ruling 7)" else "0b769d0 (wave 2 v0.2 port) plus dated addendum", R.version.string, as.character(packageVersion("data.table")),   # PORT: protocol label by mode
            tryCatch(system("git rev-parse HEAD", intern = TRUE), error = function(e) NA_character_), format(t_start, "%Y-%m-%d %H:%M:%S"),
            sprintf("%.1f", as.numeric(difftime(Sys.time(), t_start, units = "mins"))), MODEL_A1$se, MODEL_A2$se,
            unname(tools::md5sum(JK_CSV)), unname(tools::md5sum(MODEL_CSV))))

fwrite(cells_out, file.path(OUT_DIR, "acs_cells.csv"))
fwrite(endpoints, file.path(OUT_DIR, "acs_endpoints.csv"))
fwrite(sens_dt, file.path(OUT_DIR, "acs_sensitivity.csv"))
fwrite(decomp, file.path(OUT_DIR, "acs_a2_decomp.csv"))
fwrite(miss_rows, file.path(OUT_DIR, "acs_missing_povpip.csv"))
fwrite(guard_rows, file.path(OUT_DIR, "acs_guard_report.csv"))
fwrite(manifest, file.path(OUT_DIR, "acs_manifest_run.csv"))

# ---- console summary ----------------------------------------------------------------------------------
cat("\n=== ACS age test: registered endpoints (model minus ACS, 90% interval, combined ACS + model JK governs) ===\n")
print(endpoints[, .(endpoint, years, model = round(model, 3), acs = round(acs, 3), se_acs = round(se_acs, 4), se_jk = round(se_jk, 4), diff = round(diff, 3),
                    lo = round(lo, 3), hi = round(hi, 3), margin, verdict, model_fixed = verdict_model_fixed, vintage = vintage_bias_effect)])
cat(sprintf("\nA2 increase in primary-universe direct purchasers >= 400%%: %.0f (SE %.0f), 90%% CI [%.0f, %.0f], positive at 90%%: %s\n",
            endpoints[endpoint == "A2", increase_total_est], endpoints[endpoint == "A2", increase_total_se],
            endpoints[endpoint == "A2", increase_ci90_lo], endpoints[endpoint == "A2", increase_ci90_hi], endpoints[endpoint == "A2", increase_positive_90]))
cat("\n=== Sensitivities (no verdict) ===\n")
print(sens_dt[, .(id, model = round(model, 3), acs = round(acs, 3), se_acs = round(se_acs, 4), se_jk = round(se_jk, 4), diff = round(diff, 3))])
cat("\nMissing-POVPIP primary-universe direct purchasers (all under-65 bands):\n")
print(miss_rows[age_band == "0-64", .(year, weighted = round(primary_dp_w_missing), n = primary_dp_n_missing)])
cat(sprintf("\nWrote outputs to %s\n", OUT_DIR))
