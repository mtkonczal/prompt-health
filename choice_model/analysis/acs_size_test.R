# =============================================================================
# acs_size_test.R
# D34 ACS size-of-entry test, 2019 to 2022 (statistic S: is PROMPT's 400%+ rise in individual coverage under
#   enhanced credits within a factor of k = 3 of the ACS change?).
# Protocol: docs/research/decisions/aca_acs_size_test_decisions.md (commit 217b7dd; it wins over everything),
#   docs/research/preregistrations/aca_acs_size_test_expectations.md, and Reviewer2 ruling 10
#   (docs/research/results/d34_working_notes/reviewer2_ruling_10.md, must-fix 8 lists the guards).
# WRITTEN BEFORE ANY ACS 2022 VALUE WAS READ. ACS 2022 is held out: no 2022 count, share or weight was
#   tabulated or printed while writing this file; only the CSV header row and the Census 2022 data dictionary
#   were inspected to confirm column names and codes. The first 2022 values appear when this script runs.
#   (ACS 2019, 2023 and 2024 were seen in the age test; 2023 and 2024 are read here only AFTER the 2022
#   primary is computed and written, and are labeled "disclosed_not_held_out".)
#
# DATA: ACS 1-year PUMS person files (Census direct download, 2026-12-07):
#   data/raw/acs_pums_<year>_2026-12-07/csv_pus.zip (psam_pusa.csv + psam_pusb.csv, a state split: stacked).
#   Primary years 2019 and 2022. Zip SHA-256 is checked against download_info.txt BEFORE any read.
#   Columns: SERIALNO, SPORDER (duplicate-key guard only), AGEP, HINS1-HINS7, POVPIP, PWGTP, PWGTP1-PWGTP80.
#   Person rows never leave memory: one year at a time, collapsed to age x income-bin x coverage cells.
#   CMS: references/cms_effectuated/effectuated-enrollment-full-year-2016-2022.xlsx, sheets "Full Year 2019" and
#   "Full Year 2022", the TOTAL row, column "Total Enrollment" (average monthly effectuated enrollment).
#   md5 checked against references/MANIFEST.md.
#
# UNIVERSES (persons aged 0-64, non-missing POVPIP unless stated):
#   PRIMARY direct purchase only: HINS2 == 1 and HINS1, HINS3-HINS7 all == 2.   BOUND: HINS2 == 1.
#   r(c, y) = direct purchasers / all under-65 persons with non-missing POVPIP at or above the cutoff, in 13
#   five-year age cells (0-4, 5-9, 10-14, 15-18, 19-24, 25-29, ..., 60-64); POVPIP 501 (top code) included.
#
# STATISTIC AND RULE (decisions file; model side read from results/aca_ptc_reconciliation/acs_test/model_size_side.csv):
#   dR_ACS = 100 * sum_c w(c) * (r(c, 2022) - r(c, 2019)), points, w(c) = the model's population share in cell c
#   at or above the cutoff (P_share). dR_model = model d_rate_pp (enhanced minus current-law individual
#   coverage per under-65 person at or above the cutoff), with its jackknife SE. Sides independent.
#   D_k = dR_model - k * dR_ACS, Var = SE_model^2 + k^2 * SE_ACS^2, 90% two-sided (z = qnorm(0.95)).
#     Pass: lo(D_1) >= 0 and hi(D_3) <= 0.   Fail high: lo(D_3) > 0.   Fail low: hi(D_1) < 0.   Else inconclusive.
#   The same rule with k = 2 is the sensitivity. Applied: overall (PRIMARY verdict), 50-64 band (model cell
#   weights renormalized within 50-64; vintage-robust check), and with the model's undropped-offer value
#   (nodrop_d_rate_pp; overall and 50-64; sensitivity). Point ratio when dR_ACS > 0 with a Fieller 90% interval.
#   Capture check: ACS change in under-65 direct purchasers, all incomes including missing POVPIP, over the CMS
#   change in full-year average monthly effectuated enrollment 2019 to 2022 (CMS fixed). Measurement-limited if
#   the ratio's 90% upper bound < 0.5. Capture adjustment: c_L = min(1, 90% lower bound); survives iff c_L > 0 and
#   the lower bound of dR_model - 3 * dR_ACS / c_L (Var = SE_model^2 + (3 / c_L)^2 * SE_ACS^2) is above 0.
#   Final label for the primary, when the verdict is fail high: "fail high, supports H2" if not
#   measurement-limited, survives capture, and the 50-64 band also fails high; otherwise "fail high, " plus every
#   qualifier that applies (vintage-sensitive = 50-64 does not fail high; measurement-limited; capture-sensitive =
#   does not survive capture). Any other primary verdict is its own label.
#   No outcome changes a parameter or default.
#
# SECONDARIES / SENSITIVITIES (rows, no registered verdict): change by 4 age bands at model weights beside the
#   model's band d_rate; proportional change (descriptive); rate levels (model r_base, r_scen vs ACS 2019, 2022
#   at model weights); 350% and 450% cutoffs (model at the same cutoffs); bound universe; ACS standardized to
#   its own 2019 age mix; raw unstandardized change; marketplace-only model (mkt_d_rate_pp); k = 2; nodrop.
#
# VARIANCE: successive-difference replication, Var(X) = 4/80 * sum_r (X_r - X_0)^2. Years are independent
#   samples: for any statistic of (year-1, year-0) the SE perturbs year 1's 80 replicates with year 0 at full
#   sample, plus the reverse, and sums the two 4/80 variances (indep_se). Paired replicates (replicate r of both
#   years together) are a cross-check only (se_paired_xcheck).
#
# GUARDS (stop on failure; all-person guards run before any filtering): model CSV tracked, unchanged at HEAD,
#   md5 f71510b2fc3e4e89c507ecb1c51b383f; P_share sums to 1 at each cutoff; d_rate_pp at 400% equals
#   2.22194961708543 (1e-12 rel); model cells reproduce band and total d_rate (1e-8); zip SHA-256; required
#   columns; no duplicate (SERIALNO, SPORDER); PWGTP >= 1; POVPIP NA or 0..501; HINS in {1,2}; AGEP 0..99;
#   weighted total 320M-345M; replicate totals within 2%; 2019 cell rates and populations reproduce
#   acs_a2_decomp.csv (level cell5, primary, cutoff 400, rate0 and P0) at 1e-9 relative BEFORE 2022 is opened;
#   CMS file md5 and state sum equals TOTAL.
#
# OUTPUTS (results/aca_ptc_reconciliation/acs_test/): size_endpoint.csv, size_bands.csv, size_capture.csv,
#   size_sensitivity.csv, size_cells.csv, size_guard_report.csv, size_manifest_run.csv. Cell aggregates are
#   cached under choice_model/output/acs_size_test/ (gitignored), keyed by zip SHA, cache version, script md5.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_size_test.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

OUT_DIR <- "results/aca_ptc_reconciliation/acs_test"
CACHE_DIR <- "choice_model/output/acs_size_test"
CACHE_VERSION <- 1L
SCRIPT_MD5 <- unname(tools::md5sum("choice_model/analysis/acs_size_test.R"))   # any edit invalidates the cache
MODEL_CSV <- file.path(OUT_DIR, "model_size_side.csv")
MODEL_CSV_MD5 <- "f71510b2fc3e4e89c507ecb1c51b383f"
DECOMP_CSV <- file.path(OUT_DIR, "acs_a2_decomp.csv")
CMS_XLSX <- "references/cms_effectuated/effectuated-enrollment-full-year-2016-2022.xlsx"
CMS_REL <- "cms_effectuated/effectuated-enrollment-full-year-2016-2022.xlsx"
Y0 <- 2019L; Y1 <- 2022L
DISCLOSED <- c(2023L, 2024L)
Z90 <- qnorm(0.95)
BAND_LAB <- c("0-18", "19-34", "35-49", "50-64")
BAND_MODEL <- c("band_a00_18", "band_a19_34", "band_a35_49", "band_a50_64")
CELL_LAB <- c("0-4", "5-9", "10-14", "15-18", "19-24", "25-29", "30-34", "35-39", "40-44", "45-49", "50-54", "55-59", "60-64")
CELL_MODEL <- c("a00_04", "a05_09", "a10_14", "a15_18", "a19_24", "a25_29", "a30_34", "a35_39", "a40_44", "a45_49", "a50_54", "a55_59", "a60_64")
CELL_BAND <- c(1L, 1L, 1L, 1L, 2L, 2L, 2L, 3L, 3L, 3L, 4L, 4L, 4L)
BAND_CELLS <- lapply(1:4, function(b) which(CELL_BAND == b))
ALLC <- 1:13
WCOLS <- c("PWGTP", paste0("PWGTP", 1:80))
HCOLS <- paste0("HINS", 1:7)
NEED <- c("SERIALNO", "SPORDER", "AGEP", HCOLS, "POVPIP", WCOLS)
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(CACHE_DIR, showWarnings = FALSE, recursive = TRUE)
t_start <- Sys.time()

# ---- guard bookkeeping --------------------------------------------------------------------------------
guards <- list()
guard <- function(name, ok, detail = "") {
  guards[[length(guards) + 1L]] <<- data.table(guard = name, passed = isTRUE(ok), detail = detail)
  if (!isTRUE(ok)) stop(sprintf("GUARD FAILED: %s %s", name, detail), call. = FALSE)
  invisible(TRUE)
}
rel_diff <- function(a, b) abs(a - b) / pmax(abs(b), 1e-300)

# ---- model inputs and guards --------------------------------------------------------------------------
# The CSV must be tracked and identical to HEAD (git diff alone returns 0 for an untracked file).
guard("model_csv_tracked", system2("git", c("ls-files", "--error-unmatch", MODEL_CSV), stdout = FALSE, stderr = FALSE) == 0L, MODEL_CSV)
guard("model_csv_unchanged_at_HEAD", system2("git", c("diff", "--quiet", "HEAD", "--", MODEL_CSV)) == 0L, MODEL_CSV)
guard("model_csv_md5", identical(unname(tools::md5sum(MODEL_CSV)), MODEL_CSV_MD5), MODEL_CSV_MD5)
# The protocol says the script is committed before it runs (2022 can be opened only once).
SCRIPT <- "choice_model/analysis/acs_size_test.R"
guard("script_tracked", system2("git", c("ls-files", "--error-unmatch", SCRIPT), stdout = FALSE, stderr = FALSE) == 0L, SCRIPT)
guard("script_unchanged_at_HEAD", system2("git", c("diff", "--quiet", "HEAD", "--", SCRIPT)) == 0L, SCRIPT)
# Plain data.frame with a composite key: ..var is invalid in data.table i, so lookups use base subsetting.
model <- as.data.frame(fread(MODEL_CSV))
model$key <- paste(model$cutoff, model$level, model$age, model$metric, sep = "|")
guard("model_unique_keys", !anyDuplicated(model$key), "cutoff|level|age|metric")
mv <- function(cut, level, age, metric) {
  i <- match(paste(cut, level, age, metric, sep = "|"), model$key)
  if (is.na(i)) stop(sprintf("model_size_side.csv: no row for %s/%s/%s/%s", cut, level, age, metric), call. = FALSE)
  list(v = model$value[i], se = model$se_jk[i])
}
# Model weights w(c) = P_share by 13 cells; a band's weights are renormalized within the band.
w_cells <- function(cut) vapply(CELL_MODEL, function(a) mv(cut, "cell", a, "P_share")$v, numeric(1), USE.NAMES = FALSE)
w_band <- function(cut, band) {
  w <- w_cells(cut)
  if (band == 0L) return(w)
  out <- numeric(13); cl <- BAND_CELLS[[band]]; out[cl] <- w[cl] / sum(w[cl]); out
}
for (cut in c(350L, 400L, 450L)) guard(sprintf("model_P_share_sums_to_1_%d", cut), abs(sum(w_cells(cut)) - 1) < 1e-9, sprintf("sum = %.15g", sum(w_cells(cut))))
guard("model_d_rate_pp_400", rel_diff(mv(400L, "total", "all_under65", "d_rate_pp")$v, 2.22194961708543) < 1e-12, "registered 2.22194961708543")
for (cut in c(350L, 400L, 450L)) {   # internal consistency: cells reproduce band and total d_rate at their own weights
  wc <- w_cells(cut); dc <- vapply(CELL_MODEL, function(a) mv(cut, "cell", a, "d_rate_pp")$v, numeric(1))
  guard(sprintf("model_cells_reproduce_total_%d", cut), rel_diff(sum(wc * dc), mv(cut, "total", "all_under65", "d_rate_pp")$v) < 1e-8)
  for (b in 1:4) guard(sprintf("model_cells_reproduce_band%d_%d", b, cut),
                       rel_diff(sum(w_band(cut, b) * dc), mv(cut, "band", BAND_MODEL[b], "d_rate_pp")$v) < 1e-8 &&
                         rel_diff(sum(wc[BAND_CELLS[[b]]]), mv(cut, "band", BAND_MODEL[b], "P_share")$v) < 1e-8)
}
# Model dR by (cutoff, band, kind): kind "primary", "nodrop" (undropped offer state) or "mkt" (marketplace only).
KIND_PREFIX <- c(primary = "", nodrop = "nodrop_", mkt = "mkt_")
model_dr <- function(cut, band, mkind = "primary") {
  metric <- paste0(KIND_PREFIX[[mkind]], "d_rate_pp")
  if (band == 0L) mv(cut, "total", "all_under65", metric) else mv(cut, "band", BAND_MODEL[band], metric)
}

# ---- ACS data access and per-year aggregation ---------------------------------------------------------
zip_path <- function(y) sprintf("data/raw/acs_pums_%d_2026-12-07/csv_pus.zip", y)
PINNED_SHA <- c(`2019` = "18e4ece4cc24781c01e8046c2d5afbabeb1f15452ddec43f60fdf3b1f6e67b92",
                `2022` = "687a97773d0fdfec6c624ea6bf48466f12059d3ee80283a2ad8604ea7a66231e",
                `2023` = "98b6ecb14b4830d1f2b54c265a5bd997828415c2dab14e17369c40e98b78d9d4",
                `2024` = "afdc6d90c6e2f0bab365ed32d95ba4c4d8ac651162f46ac7861295b2dc469894")
recorded_sha <- function(y) {
  ln <- grep("File: csv_pus.zip", readLines(sprintf("data/raw/acs_pums_%d_2026-12-07/download_info.txt", y), warn = FALSE), value = TRUE)
  m <- regmatches(ln, regexpr("SHA256: [0-9a-f]{64}", ln))
  if (length(m) != 1L) stop("No unique SHA256 for csv_pus.zip in download_info.txt, year ", y, call. = FALSE)
  sub("SHA256: ", "", m)
}
verify_sha <- function(y) {
  got <- digest::digest(file = zip_path(y), algo = "sha256", serialize = FALSE)
  want <- recorded_sha(y)
  if (!identical(want, unname(PINNED_SHA[as.character(y)]))) stop(sprintf("download_info.txt SHA for %d differs from the SHA pinned in this script", y), call. = FALSE)
  if (!identical(got, want)) stop(sprintf("SHA-256 mismatch for %s: %s vs recorded %s", zip_path(y), got, want), call. = FALSE)
  got
}
read_psam <- function(y, part) {
  cmd <- sprintf("unzip -p '%s' psam_pus%s.csv", zip_path(y), part)
  hdr <- names(data.table::fread(cmd = paste0(cmd, " | head -1"), header = TRUE, nrows = 0L))
  miss <- setdiff(NEED, hdr)
  if (length(miss)) stop(sprintf("Year %d psam_pus%s missing columns: %s", y, part, paste(miss, collapse = ", ")), call. = FALSE)
  # Weights as double so sums over millions of persons cannot overflow integer; SERIALNO as character.
  data.table::fread(cmd = cmd, select = NEED, showProgress = FALSE,
                    colClasses = list(character = "SERIALNO", numeric = WCOLS, integer = c("SPORDER", "AGEP", HCOLS, "POVPIP")))
}

process_year <- function(y) {
  sha <- verify_sha(y)
  cache <- file.path(CACHE_DIR, sprintf("cells_%d.rds", y))
  if (file.exists(cache)) {
    obj <- readRDS(cache)
    if (identical(obj$zip_sha, sha) && identical(obj$version, CACHE_VERSION) && identical(obj$script_md5, SCRIPT_MD5)) {
      message(sprintf("Year %d: cache reused (zip SHA, version and script md5 match)", y)); return(obj)
    }
    message(sprintf("Year %d: cache SHA, version or script differs, rebuilding", y))
  }
  message(sprintf("Year %d: reading", y))
  pa <- read_psam(y, "a"); pb <- read_psam(y, "b")
  dt <- data.table::rbindlist(list(pa, pb), use.names = TRUE)
  rm(pa, pb); invisible(gc())
  # All-person guards run before any filtering.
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
  # pov_bin: 0 <350, 1 350-399, 2 400-449, 3 >=450, 9 missing POVPIP. Cutoff aggregates are cumulative sums of
  # bins (bin 9 only enters the all-income capture universe), so one pass serves every registered cutoff.
  dt <- dt[AGEP < 65L]
  dt[, age_cell := findInterval(AGEP, c(5L, 10L, 15L, 19L, 25L, 30L, 35L, 40L, 45L, 50L, 55L, 60L)) + 1L]
  dt[, pov_bin := fifelse(is.na(POVPIP), 9L, findInterval(POVPIP, c(350L, 400L, 450L)))]
  dt[, dp_any := as.integer(HINS2 == 1L)]
  dt[, dp_only := as.integer(HINS2 == 1L & ((HINS1 == 2L) + (HINS3 == 2L) + (HINS4 == 2L) + (HINS5 == 2L) + (HINS6 == 2L) + (HINS7 == 2L)) == 6L)]
  cells <- dt[, c(list(n = .N), lapply(.SD, sum)), by = .(age_cell, pov_bin, dp_any, dp_only), .SDcols = WCOLS]
  setorder(cells, age_cell, pov_bin, dp_any, dp_only)
  rm(dt); invisible(gc())
  obj <- list(version = CACHE_VERSION, script_md5 = SCRIPT_MD5, year = y, zip_sha = sha, meta = cells[, .(age_cell, pov_bin, dp_any, dp_only, n)],
              W = as.matrix(cells[, ..WCOLS]), total_all = tot, n_all_persons = n_all, rel_dev_max = rel_dev, hins_ok = hins_ok, age_ok = age_ok)
  saveRDS(obj, cache)
  obj
}
yr <- list()
load_year <- function(y) {
  yr[[as.character(y)]] <<- process_year(y)
  o <- yr[[as.character(y)]]
  guard(sprintf("acs_%d_all_person_guards", y), isTRUE(o$hins_ok) && isTRUE(o$age_ok) && o$total_all[1L] > 320e6 && o$total_all[1L] < 345e6 && o$rel_dev_max <= 0.02,
        sprintf("sha %s, total %.0f, max replicate dev %.4f", o$zip_sha, o$total_all[1L], o$rel_dev_max))
}

# ---- count matrices (81 weight columns x 13 age cells) ------------------------------------------------
# kind: "primary" / "bound" direct purchasers, or "pop" = all under-65 persons. cut: 0, 350, 400, 450 (non-missing
# POVPIP at or above), or -1 = all incomes including missing POVPIP (capture check only).
min_bin <- c(`0` = 0L, `350` = 1L, `400` = 2L, `450` = 3L)
mat_cache <- new.env()
mats <- function(year, kind, cut) {
  key <- paste(year, kind, cut)
  if (!is.null(mat_cache[[key]])) return(mat_cache[[key]])
  o <- yr[[as.character(year)]]; m <- o$meta
  inc <- if (cut < 0L) rep(TRUE, nrow(m)) else m$pov_bin != 9L & m$pov_bin >= min_bin[[as.character(cut)]]
  ok <- inc & switch(kind, primary = m$dp_only == 1L, bound = m$dp_any == 1L, pop = rep(TRUE, nrow(m)))
  M <- sapply(ALLC, function(a) colSums(o$W[ok & m$age_cell == a, , drop = FALSE]))   # 81 x 13
  attr(M, "n") <- vapply(ALLC, function(a) sum(m$n[ok & m$age_cell == a]), numeric(1))
  mat_cache[[key]] <- M
  M
}

# ---- variance helpers ---------------------------------------------------------------------------------
sdr_var <- function(x) 4 / 80 * sum((x[-1L] - x[1L])^2)
sdr_se <- function(x) sqrt(sdr_var(x))

# Independent-years SE of a named-vector statistic f(i, j) of (year-1 replicate i, year-0 replicate j): year 1's
# 80 replicates with year 0 at full sample, plus the reverse; the two 4/80 variances add.
indep_se <- function(f) {
  full <- f(1L, 1L)
  v1 <- vapply(2:81, function(i) (f(i, 1L) - full)^2, numeric(length(full)))
  v0 <- vapply(2:81, function(j) (f(1L, j) - full)^2, numeric(length(full)))
  # setNames: rowSums drops names, and callers index the result by statistic name.
  list(est = full, se = setNames(sqrt(4 / 80 * (rowSums(matrix(v1, nrow = length(full))) + rowSums(matrix(v0, nrow = length(full))))), names(full)),
       se_paired = { pr <- matrix(vapply(1:81, function(r) f(r, r), numeric(length(full))), nrow = length(full))
                     setNames(sqrt(4 / 80 * rowSums((pr[, -1L, drop = FALSE] - pr[, 1L])^2)), names(full)) })
}

# fun(D1, P1, D0, P0) takes the 13-cell direct-purchase and population vectors of one year-1 replicate and one
# year-0 replicate and returns a named vector.
acs_stat <- function(y1, y0, kind, cut, fun) {
  D1 <- mats(y1, kind, cut); P1 <- mats(y1, "pop", cut); D0 <- mats(y0, kind, cut); P0 <- mats(y0, "pop", cut)
  if (any(P1[1L, ] <= 0) || any(P0[1L, ] <= 0)) stop("Empty age cell in the population denominator", call. = FALSE)
  indep_se(function(i, j) fun(D1[i, ], P1[i, ], D0[j, ], P0[j, ]))
}
# Rates r = D / P per cell; statistics in points (x100) at fixed weights w (model weights).
stats_w <- function(w) function(D1, P1, D0, P0) {
  r1 <- 100 * sum(w * D1 / P1); r0 <- 100 * sum(w * D0 / P0)
  c(dR = r1 - r0, r1 = r1, r0 = r0, prop = (r1 - r0) / r0)
}
stats_own <- function(D1, P1, D0, P0) {   # ACS standardized to its own year-0 age mix (weights vary with the replicate)
  w <- P0 / sum(P0); r1 <- 100 * sum(w * D1 / P1); r0 <- 100 * sum(w * D0 / P0)
  c(dR = r1 - r0, r1 = r1, r0 = r0, prop = (r1 - r0) / r0)
}
stats_raw <- function(D1, P1, D0, P0) {   # unstandardized under-65 rate change
  r1 <- 100 * sum(D1) / sum(P1); r0 <- 100 * sum(D0) / sum(P0)
  c(dR = r1 - r0, r1 = r1, r0 = r0, prop = (r1 - r0) / r0)
}
stats_persons <- function(D1, P1, D0, P0) c(dN = sum(D1) - sum(D0), N1 = sum(D1), N0 = sum(D0))

# ---- S rule, ratio and Fieller ------------------------------------------------------------------------
verdict_s <- function(lo1, hi1, lo_k, hi_k) {
  if (lo1 >= 0 && hi_k <= 0) "pass"
  else if (lo_k > 0) "fail_high"
  else if (hi1 < 0) "fail_low"
  else "inconclusive"
}
# Fieller 90% interval for R = m / a, m and a independent normals. {R: (m - R a)^2 <= z^2 (sm^2 + R^2 sa^2)}.
fieller <- function(m, sm, a, sa) {
  A <- a^2 - Z90^2 * sa^2; B <- -2 * m * a; C <- m^2 - Z90^2 * sm^2
  disc <- B^2 - 4 * A * C
  if (A > 0 && disc >= 0) list(lo = (-B - sqrt(disc)) / (2 * A), hi = (-B + sqrt(disc)) / (2 * A), note = "bounded")
  else list(lo = NA_real_, hi = NA_real_, note = "unbounded (ACS change not significantly positive at 90%)")
}
s_block <- function(m, sm, a, sa) {
  r <- list(model = m, se_model = sm, acs = a, se_acs = sa)
  for (k in 1:3) {
    D <- m - k * a; se <- sqrt(sm^2 + k^2 * sa^2)
    r[[sprintf("D%d", k)]] <- D; r[[sprintf("D%d_lo", k)]] <- D - Z90 * se; r[[sprintf("D%d_hi", k)]] <- D + Z90 * se
  }
  r$verdict_k3 <- verdict_s(r$D1_lo, r$D1_hi, r$D3_lo, r$D3_hi)
  r$verdict_k2 <- verdict_s(r$D1_lo, r$D1_hi, r$D2_lo, r$D2_hi)
  fl <- if (a > 0) fieller(m, sm, a, sa) else list(lo = NA_real_, hi = NA_real_, note = "ratio not reported (ACS change <= 0)")
  r$ratio <- if (a > 0) m / a else NA_real_
  r$ratio_lo90 <- fl$lo; r$ratio_hi90 <- fl$hi; r$ratio_ci_note <- fl$note
  as.data.table(r)
}

# One dR comparison: ACS change at model weights (band 0 = all cells) vs the model value.
run_dr <- function(y1, kind, cut, band = 0L, mkind = "primary", y0 = Y0, fun = NULL) {
  if (is.null(fun)) fun <- stats_w(w_band(cut, band))
  st <- acs_stat(y1, y0, kind, cut, fun)
  m <- model_dr(cut, band, mkind)
  b <- s_block(m$v, m$se, st$est[["dR"]], st$se[["dR"]])
  b[, `:=`(se_paired_xcheck = st$se_paired[["dR"]], acs_r1 = st$est[["r1"]], acs_r1_se = st$se[["r1"]], acs_r0 = st$est[["r0"]], acs_r0_se = st$se[["r0"]],
           acs_prop = st$est[["prop"]], acs_prop_se = st$se[["prop"]])]
  b
}
desc <- function(...) data.table(...)

# ---- CMS ----------------------------------------------------------------------------------------------
cms_avg_enrollment <- function(y) {
  d <- as.data.frame(suppressMessages(readxl::read_excel(CMS_XLSX, sheet = paste("Full Year", y), col_names = FALSE)))
  st <- trimws(as.character(d[[1L]])); pl <- trimws(as.character(d[[2L]])); v <- suppressWarnings(as.numeric(d[[3L]]))
  # The national total row is State == "TOTAL" with a platform label that differs by year ("All" in 2019,
  # "HC.gov & SBM" in 2022); the HC.gov and SBM subtotals are excluded by platform.
  tot <- v[st == "TOTAL" & !(pl %in% c("HC.gov", "SBM"))]
  if (length(tot) != 1L || is.na(tot)) stop(sprintf("CMS Full Year %d: no unique national TOTAL row", y), call. = FALSE)
  states <- sum(v[grepl("^[A-Z]{2}$", st)], na.rm = TRUE)
  guard(sprintf("cms_%d_state_sum_equals_total", y), states == tot, sprintf("states %.0f vs total %.0f", states, tot))
  tot
}

# ---- 2019 first: reproduce the age-test cell rates before 2022 is opened -------------------------------
load_year(Y0)
dc <- as.data.frame(fread(DECOMP_CSV))
dc <- dc[dc$level == "cell5" & dc$universe == "primary" & dc$cutoff == 400 & dc$year0 == Y0 & dc$year1 == 2023L, , drop = FALSE]
guard("acs_a2_decomp_13_rows", nrow(dc) == 13L)
dc <- dc[match(CELL_LAB, dc$age), , drop = FALSE]
r0_now <- mats(Y0, "primary", 400L)[1L, ] / mats(Y0, "pop", 400L)[1L, ]; P0_now <- mats(Y0, "pop", 400L)[1L, ]
guard("acs_2019_cell_rate_reproduces_age_test", all(rel_diff(r0_now, dc$rate0) < 1e-9), sprintf("max rel diff %.2e", max(rel_diff(r0_now, dc$rate0))))
guard("acs_2019_cell_pop_reproduces_age_test", all(rel_diff(P0_now, dc$P0) < 1e-9), sprintf("max rel diff %.2e", max(rel_diff(P0_now, dc$P0))))

# ---- CMS and 2022 -------------------------------------------------------------------------------------
manifest_line <- grep(CMS_REL, readLines("references/MANIFEST.md", warn = FALSE), fixed = TRUE, value = TRUE)
cms_md5_recorded <- regmatches(manifest_line, regexpr("[0-9a-f]{32}", manifest_line))
cms_md5 <- unname(tools::md5sum(CMS_XLSX))
guard("cms_xlsx_md5_matches_manifest", length(cms_md5_recorded) == 1L && identical(cms_md5, cms_md5_recorded), cms_md5)
cms0 <- cms_avg_enrollment(Y0); cms1 <- cms_avg_enrollment(Y1); cms_change <- cms1 - cms0
load_year(Y1)   # first read of ACS 2022 (SHA-256 verified inside process_year)

# ---- primary, 50-64 and nodrop endpoints (S rule) -----------------------------------------------------
ep_row <- function(y1, role, status, kind, cut, band, mkind) {
  b <- run_dr(y1, kind, cut, band, mkind)
  cbind(desc(role = role, status = status, year1 = y1, year0 = Y0, universe = kind, cutoff = cut, band = if (band == 0L) "all under 65" else BAND_LAB[band], model_kind = mkind), b)
}
ST <- "held_out_2022"
ep <- rbindlist(list(
  ep_row(Y1, "primary", ST, "primary", 400L, 0L, "primary"),
  ep_row(Y1, "band_50_64_vintage_robust", ST, "primary", 400L, 4L, "primary"),
  ep_row(Y1, "sens_nodrop_overall", ST, "primary", 400L, 0L, "nodrop"),
  ep_row(Y1, "sens_nodrop_50_64", ST, "primary", 400L, 4L, "nodrop")))

# ---- capture check ------------------------------------------------------------------------------------
cap_row <- function(kind) {
  st <- acs_stat(Y1, Y0, kind, -1L, stats_persons)
  ratio <- st$est[["dN"]] / cms_change; se <- st$se[["dN"]] / cms_change   # CMS treated as fixed
  data.table(universe = kind, income = "all incomes incl. missing POVPIP, under 65", acs_N_2019 = st$est[["N0"]], acs_N_2019_se = st$se[["N0"]],
             acs_N_2022 = st$est[["N1"]], acs_N_2022_se = st$se[["N1"]], acs_change = st$est[["dN"]], acs_change_se = st$se[["dN"]],
             acs_change_se_paired_xcheck = st$se_paired[["dN"]], cms_avg_monthly_2019 = cms0, cms_avg_monthly_2022 = cms1, cms_change = cms_change,
             capture_ratio = ratio, capture_ratio_se = se, capture_lo90 = ratio - Z90 * se, capture_hi90 = ratio + Z90 * se,
             measurement_limited = (ratio + Z90 * se) < 0.5)
}
cap <- rbindlist(list(cap_row("primary"), cap_row("bound")))
P <- ep[role == "primary"]; B50 <- ep[role == "band_50_64_vintage_robust"]
cL <- min(1, cap[universe == "primary", capture_lo90])
cap[, `:=`(c_L = NA_real_, adj_D3 = NA_real_, adj_D3_lo = NA_real_, adj_survives = NA)]
if (cL > 0) {   # adjusted contrast: dR_model - 3 * dR_ACS / c_L
  adj <- P$model - 3 * P$acs / cL; adj_se <- sqrt(P$se_model^2 + (3 / cL)^2 * P$se_acs^2)
  cap[universe == "primary", `:=`(c_L = cL, adj_D3 = adj, adj_D3_lo = adj - Z90 * adj_se, adj_survives = (adj - Z90 * adj_se) > 0)]
} else cap[universe == "primary", `:=`(c_L = cL, adj_survives = FALSE)]
cap[universe == "bound", note := "sensitivity: capture of the bound universe; no adjustment computed"]
cap[universe == "primary", note := "adjustment applies to the primary S verdict"]

# ---- final label for the primary ----------------------------------------------------------------------
cp <- cap[universe == "primary"]
# "measurement-limited" attaches to every verdict; vintage- and capture-sensitivity qualify a fail high only.
vk <- P$verdict_k3; fh <- vk == "fail_high"
q <- c(if (fh && B50$verdict_k3 != "fail_high") "vintage-sensitive",
       if (isTRUE(cp$measurement_limited)) "measurement-limited",
       if (fh && !isTRUE(cp$adj_survives)) "capture-sensitive")
final_lab <- if (length(q)) paste0(sub("_", " ", vk), ", ", paste(q, collapse = ", ")) else if (fh) "fail high, supports H2" else sub("_", " ", vk)
ep[, final_label := NA_character_]; ep[role == "primary", final_label := final_lab]

# ---- bands (secondary 2) ------------------------------------------------------------------------------
bands <- rbindlist(lapply(1:4, function(b) {
  x <- ep_row(Y1, if (b == 4L) "vintage_robust_check" else "descriptive", ST, "primary", 400L, b, "primary")
  x[, `:=`(model_r_base_pct = 100 * mv(400L, "band", BAND_MODEL[b], "r_base")$v, model_r_scen_pct = 100 * mv(400L, "band", BAND_MODEL[b], "r_scen")$v,
           model_weight_share_of_total = mv(400L, "band", BAND_MODEL[b], "P_share")$v)]
}))

# ---- sensitivities and descriptive secondaries --------------------------------------------------------
sens <- list(); add <- function(id, cls, d, blk) sens[[length(sens) + 1L]] <<- cbind(desc(id = id, class = cls, description = d, year1 = Y1, year0 = Y0), blk)
for (cut in c(350L, 450L)) add(sprintf("cutoff_%d", cut), "sensitivity", sprintf("S rule at %d%% of poverty; model at the same cutoff", cut), run_dr(Y1, "primary", cut))
add("bound_universe", "sensitivity", "ACS bound universe (any direct purchase) vs model primary dR", run_dr(Y1, "bound", 400L))
add("acs_own_2019_age_mix", "sensitivity", "ACS standardized to its own 2019 age mix at >= 400%; model primary dR", run_dr(Y1, "primary", 400L, fun = stats_own))
add("raw_unstandardized", "sensitivity", "raw (unstandardized) under-65 ACS rate change at >= 400%; model primary dR", run_dr(Y1, "primary", 400L, fun = stats_raw))
add("model_marketplace_only", "sensitivity", "model marketplace-only dR (mkt_d_rate_pp) vs ACS primary", run_dr(Y1, "primary", 400L, 0L, "mkt"))
p400 <- run_dr(Y1, "primary", 400L)
RUN_COLS <- names(p400)   # the k = 2 rows reuse the endpoint rows; their verdict_k2 / D2 columns carry the k = 2 reading
add("k2_overall", "sensitivity", "primary S rule read at k = 2 (verdict_k2)", ep[role == "primary", ..RUN_COLS])
add("k2_50_64", "sensitivity", "50-64 S rule read at k = 2 (verdict_k2)", ep[role == "band_50_64_vintage_robust", ..RUN_COLS])
# Proportional change (descriptive): model net / current-law coverage vs ACS standardized change / 2019 rate.
pm <- mv(400L, "total", "all_under65", "prop_change")
add("proportional_change", "secondary_descriptive", "model net / current-law individual coverage vs ACS standardized dR / ACS 2019 rate (fractions; levels differ by concept)",
    data.table(model = pm$v, se_model = pm$se, acs = p400$acs_prop, se_acs = p400$acs_prop_se))
# Rate levels (descriptive): model individual-coverage rates at >= 400% (points) vs ACS direct-purchase rates at model weights.
rb <- mv(400L, "total", "all_under65", "r_base"); rs <- mv(400L, "total", "all_under65", "r_scen")
add("rate_level_base_vs_acs2019", "secondary_descriptive", "model current-law individual-coverage rate (points) vs ACS 2019 direct-purchase rate at model weights",
    data.table(model = 100 * rb$v, se_model = 100 * rb$se, acs = p400$acs_r0, se_acs = p400$acs_r0_se))
add("rate_level_enhanced_vs_acs2022", "secondary_descriptive", "model enhanced individual-coverage rate (points) vs ACS 2022 direct-purchase rate at model weights",
    data.table(model = 100 * rs$v, se_model = 100 * rs$se, acs = p400$acs_r1, se_acs = p400$acs_r1_se))
sens <- rbindlist(sens, fill = TRUE)

# ---- cell-level output --------------------------------------------------------------------------------
cells_for <- function(y) rbindlist(lapply(c("primary", "bound"), function(kind) rbindlist(lapply(c(350L, 400L, 450L), function(cut) {
  D <- mats(y, kind, cut); P <- mats(y, "pop", cut)
  rbindlist(lapply(c(ALLC, 0L), function(a) {
    cl <- if (a == 0L) ALLC else a
    e <- rowSums(D[, cl, drop = FALSE]); p <- rowSums(P[, cl, drop = FALSE])
    data.table(year = y, universe = kind, cutoff = cut, age = if (a == 0L) "0-64" else CELL_LAB[a], n_unweighted = sum(attr(D, "n")[cl]),
               est = e[1L], se = sdr_se(e), pop = p[1L], pop_se = sdr_se(p), rate = e[1L] / p[1L], rate_se = sdr_se(e / p))
  }))
}))))
cells_out <- rbindlist(lapply(c(Y0, Y1), cells_for))

# ---- write the 2022 results BEFORE any other year is read ---------------------------------------------
manifest_fn <- function(extra_years) {
  ys <- c(Y0, Y1, extra_years)
  data.table(item = c(paste0("zip_sha256_", ys), "cms_xlsx_md5", "cms_avg_monthly_2019", "cms_avg_monthly_2022", "model_size_side_csv_md5", "script_md5", "protocol_commit",
                      "r_version", "data.table_version", "git_head", "run_start", "run_minutes", "final_label_primary"),
             value = c(vapply(ys, function(y) yr[[as.character(y)]]$zip_sha, character(1)), cms_md5, cms0, cms1, unname(tools::md5sum(MODEL_CSV)), SCRIPT_MD5,
                       "217b7dd (decisions) + reviewer2 ruling 10", R.version.string, as.character(packageVersion("data.table")),
                       tryCatch(system("git rev-parse HEAD", intern = TRUE), error = function(e) NA_character_), format(t_start, "%Y-%m-%d %H:%M:%S"),
                       sprintf("%.1f", as.numeric(difftime(Sys.time(), t_start, units = "mins"))), final_lab))
}
write_all <- function(endpoint, extra_years) {
  fwrite(endpoint, file.path(OUT_DIR, "size_endpoint.csv")); fwrite(bands, file.path(OUT_DIR, "size_bands.csv"))
  fwrite(cap, file.path(OUT_DIR, "size_capture.csv")); fwrite(sens, file.path(OUT_DIR, "size_sensitivity.csv"))
  fwrite(cells_out, file.path(OUT_DIR, "size_cells.csv")); fwrite(rbindlist(guards), file.path(OUT_DIR, "size_guard_report.csv"))
  fwrite(manifest_fn(extra_years), file.path(OUT_DIR, "size_manifest_run.csv"))
}
write_all(ep, integer(0))

fmt <- function(x, d = 3) round(x, d)
cat("\n=== ACS size test 2019 -> 2022: S rule (model vs k x ACS, points; 90% two-sided) ===\n")
print(ep[, .(role, model = fmt(model), se_model = fmt(se_model), acs = fmt(acs), se_acs = fmt(se_acs), ratio = fmt(ratio, 1), fieller_lo = fmt(ratio_lo90, 1), fieller_hi = fmt(ratio_hi90, 1),
             D1_lo = fmt(D1_lo), D3_lo = fmt(D3_lo), D3_hi = fmt(D3_hi), verdict_k3, verdict_k2)])
cat("\n=== Capture check (ACS change in under-65 direct purchasers, all incomes, vs CMS full-year average monthly effectuated) ===\n")
print(cap[, .(universe, acs_change = round(acs_change), acs_se = round(acs_change_se), cms_change, ratio = fmt(capture_ratio), lo90 = fmt(capture_lo90), hi90 = fmt(capture_hi90),
              measurement_limited, c_L = fmt(c_L), adj_D3_lo = fmt(adj_D3_lo), adj_survives)])
cat(sprintf("\nFINAL LABEL (primary): %s\n", final_lab))
cat("\n=== Bands (model band d_rate vs ACS at model weights within band) ===\n")
print(bands[, .(band, model = fmt(model), acs = fmt(acs), se_acs = fmt(se_acs), ratio = fmt(ratio, 1), verdict_k3)])
cat("\n=== Sensitivities and descriptive secondaries ===\n")
print(sens[, .(id, model = fmt(model), acs = fmt(acs), se_acs = fmt(se_acs), verdict_k3, verdict_k2)])

# ---- DISCLOSED, NOT HELD OUT: 2019 -> 2023 and 2019 -> 2024 (read only now, after the 2022 primary) ----
fwrite(ep, file.path(OUT_DIR, "size_endpoint_2022.csv"))   # registered 2022-only rows; never rewritten below
disc <- list()
for (y in DISCLOSED) {
  load_year(y)
  disc[[length(disc) + 1L]] <- ep_row(y, "primary", "disclosed_not_held_out", "primary", 400L, 0L, "primary")
  disc[[length(disc) + 1L]] <- ep_row(y, "band_50_64_vintage_robust", "disclosed_not_held_out", "primary", 400L, 4L, "primary")
  disc[[length(disc) + 1L]] <- ep_row(y, "sens_nodrop_overall", "disclosed_not_held_out", "primary", 400L, 0L, "nodrop")
  disc[[length(disc) + 1L]] <- ep_row(y, "sens_nodrop_50_64", "disclosed_not_held_out", "primary", 400L, 4L, "nodrop")
  invisible(gc())
}
ep_all <- rbindlist(c(list(ep), disc), fill = TRUE)
write_all(ep_all, DISCLOSED)
cat("\n=== Disclosed, not held out (ACS 2023 and 2024 were seen in the age test) ===\n")
print(rbindlist(disc)[, .(year1, role, model = fmt(model), acs = fmt(acs), se_acs = fmt(se_acs), ratio = fmt(ratio, 1), verdict_k3, verdict_k2)])
# Code check against figures already seen in the age test (print only, no stop): decisions file reports about
# +0.158 points and a ratio about 14 overall, +0.50 points in 50-64 (Reviewer2 arithmetic, post hoc).
dd <- rbindlist(disc)[year1 == 2023L & role %in% c("primary", "band_50_64_vintage_robust")]
cat(sprintf("\nCode check, 2019-2023 at model weights: overall dR_ACS %.3f (seen ~0.158), ratio %.1f (seen ~14); 50-64 dR_ACS %.3f (seen ~0.50), ratio %.1f (seen ~7.9)\n",
            dd[role == "primary", acs], dd[role == "primary", ratio], dd[role == "band_50_64_vintage_robust", acs], dd[role == "band_50_64_vintage_robust", ratio]))
cat(sprintf("\nWrote outputs to %s (size_*.csv); %.1f minutes\n", OUT_DIR, as.numeric(difftime(Sys.time(), t_start, units = "mins"))))
