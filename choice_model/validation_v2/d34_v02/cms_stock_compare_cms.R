# PORTED COPY for D34 wave 1 on v0.2. Source: choice_model/analysis/cms_stock_compare_cms.R at git tag archive/v0.1.10-d72 (commit 6aee801).
# Registered in docs/research/preregistrations/validation_scorecard_d34_wave1_decisions.md. Every changed line carries a "# PORT:" comment; all else is verbatim.
# =============================================================================
# cms_stock_compare_cms.R
# CMS SIDE and endpoint table of the D34 held-out marketplace stock test.
# Protocol: docs/research/decisions/aca_cms_stock_test_decisions.md.
# Run only after that protocol is committed and model_side.csv exists
# (choice_model/analysis/cms_stock_compare_model.R). Reads model values from
# results/aca_ptc_reconciliation/cms_test/model_side.csv; never recomputes them.
#
# CMS side (per year; PY2024 primary, PY2022 and PY2023 replications, PY2025
# labeled non-held-out context): OEP public use files in references/cms_oep_puf/<year>/,
# all platforms, sum over state rows (two-letter state codes, HC.gov and SBM/SBE).
#   P1 = (FPL_400_500 + FPL_GT500) / sum of reported bands
#        (LT100, 100_150, 150_200, 200_250, 250_300, 300_400, 400_500, GT500; 100_138 not used).
#        Point: FPL_OTHR excluded. Manski bounds: lower adds OTHR to the denominator only, upper adds it
#        to numerator and denominator; widened by removing Age_GE65 wholly from the high-income numerator
#        (low end) and wholly from the lower bands (high end).
#   P2 = Age_55_64 / (Age_0_17 + ... + Age_55_64). Point only (65+ excluded exactly).
#   P3 = state x metal x status file, metal rows B/S/G (status All): sum over states of
#        Cnsmr_m x (FPL_400_500 + FPL_GT500 share)_m; bronze / (B + S + G). Point: OTHR excluded.
#        Tier bounds: lower = unknown bronze below 400, unknown silver/gold at/above 400; upper = reverse.
#        Missing cells ('NR'): in the primary year (PY2024) any NR in a used cell stops the run. In replication
#        years an endpoint that needs an NR cell is reported 'not_computed' (no imputation, no state dropping).
#        Where a metal row reports FPL_OTHR as NR but the >400 shares are present, the unknown-income share used
#        for the P3 tier bounds is the residual 1 - sum of the eight band shares (floored at 0); the P3 point
#        does not use it.
# Verdict (each endpoint separately, +/- 5 percentage points): discrepancy interval
# = model point - CMS interval. Pass if wholly inside [-0.05, 0.05]; fail if wholly
# outside; otherwise inconclusive. Stock pass requires P1, P2 and P3 to pass (PY2024).
#
# Secondary, descriptive, no verdict: full FPL and age distributions; Age 45-54 share;
# absolute >400% selections vs model 400%+ stock; recipient-only mean monthly APTC (OEP,
# APTC_Cnsmr-weighted over states; data.cms.gov annual effectuated Avg_APTC) vs the model's
# credit per positive-credit person, nominal, no price bridge; HC.gov issuer-level effectuated
# margins (FPL > 400%, ages 55+; '*' cells (<= 10) bounded at 0 and 10).
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/cms_stock_compare_cms.R \
#   [--out-dir=results/aca_ptc_reconciliation/cms_test] [--years=2024,2022,2023,2025]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
opt <- function(name, default) {
  hit <- grep(paste0("^--", name, "="), args, value = TRUE)
  if (length(hit)) sub(paste0("^--", name, "="), "", hit[1]) else default
}
out_dir <- opt("out-dir", "choice_model/output/d34_v02/stock")   # PORT: default output folder (was results/aca_ptc_reconciliation/cms_test)
years <- as.integer(strsplit(opt("years", "2024,2022,2023,2025"), ",")[[1]])
PRIMARY <- 2024L
MARGIN <- 0.05
role <- function(y) fcase(y == PRIMARY, "primary_held_out", y %in% c(2022L, 2023L), "replication_held_out", default = "context_not_held_out")

model_path <- file.path(out_dir, "model_side.csv")
if (!file.exists(model_path)) stop("model_side.csv not found; run cms_stock_compare_model.R first.", call. = FALSE)
model <- fread(model_path)
mval <- function(metric_) { v <- model[metric == metric_, value]; stopifnot(length(v) == 1L); v }

# ---- Parsing --------------------------------------------------------------------
num <- function(v) {
  v <- trimws(gsub("[\",$ ]", "", as.character(v)))
  miss <- v %in% c("NR", "N/A", "NA", "*", "") | is.na(v)
  pct <- grepl("%$", v)
  out <- suppressWarnings(as.numeric(sub("%$", "", v)))
  out[pct] <- out[pct] / 100
  out[miss] <- NA_real_
  out
}
read_puf <- function(f) {
  hl <- grep("State_Abrvtn", readLines(f, n = 10, warn = FALSE))[1]
  if (is.na(hl)) stop("No State_Abrvtn header in ", f, call. = FALSE)
  x <- fread(f, skip = hl - 1L, colClasses = "character", header = TRUE, encoding = "UTF-8")
  setnames(x, 1, "State_Abrvtn")
  x[, `:=`(State_Abrvtn = trimws(State_Abrvtn), Pltfrm = trimws(Pltfrm))]
  x[grepl("^[A-Z]{2}$", State_Abrvtn) & Pltfrm %in% c("HC.gov", "SBM", "SBE")]
}
puf_file <- function(y, pattern) {
  f <- list.files(sprintf("references/cms_oep_puf/%d", y), pattern = pattern, recursive = TRUE, full.names = TRUE)
  if (length(f) != 1L) stop(sprintf("Expected one file matching %s for %d, found %d.", pattern, y, length(f)), call. = FALSE)
  f
}
bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
ages <- c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64")

verdict <- function(model_pt, lo, hi) {
  if (is.na(lo) || is.na(hi)) return(list(disc_lo = NA_real_, disc_hi = NA_real_, verdict = "not_computed"))
  d_lo <- model_pt - hi; d_hi <- model_pt - lo
  v <- if (d_lo >= -MARGIN && d_hi <= MARGIN) "pass" else if (d_lo > MARGIN || d_hi < -MARGIN) "fail" else "inconclusive"
  list(disc_lo = d_lo, disc_hi = d_hi, verdict = v)
}

endpoints <- list(); secondary <- list(); dists <- list()
for (y in years) {
  st <- read_puf(puf_file(y, "State-Level Public Use File\\.csv$"))
  cols <- c(bands, "FPL_OTHR", ages, "Age_GE65", "Cnsmr", "APTC_Cnsmr", "APTC_Cnsmr_Avg_APTC")
  stopifnot(all(cols %in% names(st)))
  for (c in cols) set(st, j = c, value = num(st[[c]]))
  miss <- st[, lapply(.SD, function(v) sum(is.na(v))), .SDcols = c(bands, "FPL_OTHR", ages, "Age_GE65")]
  miss_cols <- names(miss)[unlist(miss) > 0]
  miss_states <- st[, paste(unique(State_Abrvtn[Reduce(`|`, lapply(.SD, is.na))]), collapse = ","), .SDcols = c(bands, "FPL_OTHR", ages, "Age_GE65")]
  # Primary year: any missing cell stops the run. Replication years: an endpoint that needs a missing cell is
  # reported as not computed (no imputation, no dropping of states).
  if (length(miss_cols) && y == PRIMARY) stop(sprintf("PY%d state-level: missing cells in %s (%s)", y, paste(miss_cols, collapse = ","), miss_states), call. = FALSE)
  p1_note_nr <- if (any(c(bands, "FPL_OTHR", "Age_GE65") %in% miss_cols)) sprintf("PY%d state-level missing %s (%s)", y, paste(intersect(miss_cols, c(bands, "FPL_OTHR", "Age_GE65")), collapse = ","), miss_states) else ""
  p2_note_nr <- if (any(ages %in% miss_cols)) sprintf("PY%d state-level missing %s (%s)", y, paste(intersect(miss_cols, ages), collapse = ","), miss_states) else ""
  S <- st[, lapply(.SD, sum), .SDcols = c(bands, "FPL_OTHR", ages, "Age_GE65", "Cnsmr")]   # NA where any state is missing

  # P1
  hi <- S$FPL_400_500 + S$FPL_GT500; K <- sum(unlist(S[, ..bands])); O <- S$FPL_OTHR; G <- S$Age_GE65
  # Point: unknown income excluded (MAR). Manski: lower = unknown all below 400 (denominator only);
  # upper = unknown all at/above 400 (numerator and denominator). Age_GE65 widening: remove 65+ wholly
  # from the >400 numerator (and population) at the low end, wholly from the lower bands at the high end.
  p1 <- hi / K
  p1_lo <- min(hi / K, hi / (K + O), pmax(hi - G, 0) / (K + O - G))
  p1_hi <- max(hi / K, (hi + O) / (K + O), (hi + O) / (K + O - G))
  # P2
  A <- unlist(S[, ..ages]); p2 <- A[["Age_55_64"]] / sum(A)
  # P3
  mt <- read_puf(puf_file(y, "Metal.*\\.csv$"))
  mt[, `:=`(Metal_Lvl = trimws(Metal_Lvl), Enrlmt_Stus = trimws(Enrlmt_Stus))]
  mt <- mt[Metal_Lvl %in% c("B", "S", "G") & Enrlmt_Stus == "All"]
  for (c in c("Cnsmr", bands, "FPL_OTHR")) set(mt, j = c, value = num(mt[[c]]))
  bad <- mt[is.na(Cnsmr) | is.na(FPL_400_500) | is.na(FPL_GT500)]
  p3_note_nr <- ""
  if (nrow(bad)) {
    # The protocol states PY2024 has no NR cells; a primary-year NR stops the run. In a replication year P3 is
    # reported as not computed (no imputation), and P1/P2 are still reported.
    msg <- sprintf("PY%d metal file: %d metal rows with NR/missing in Cnsmr or >400%% shares (%s)", y, nrow(bad), paste(unique(bad$State_Abrvtn), collapse = ","))
    if (y == PRIMARY) stop(msg, call. = FALSE)
    p3_note_nr <- msg
  }
  if (!nzchar(p3_note_nr) && mt[, any(FPL_400_500 > 1 | FPL_GT500 > 1)]) stop(sprintf("PY%d metal file: >400%% cells are not shares.", y), call. = FALSE)
  # Unknown-income share per metal row: FPL_OTHR where reported; where NR, the residual 1 - sum of the
  # eight reported band shares (floored at 0), counted in oth_residual_rows.
  if (nzchar(p3_note_nr)) {
    p3 <- p3_lo <- p3_hi <- NA_real_; M <- data.table(oth_residual_rows = NA_integer_)
  } else {
  mt[, known_sum := rowSums(.SD), .SDcols = bands]
  mt[, oth_sh := fifelse(is.na(FPL_OTHR), pmax(1 - known_sum, 0), FPL_OTHR)]
  if (mt[, anyNA(oth_sh)]) stop(sprintf("PY%d metal file: unknown-income share not derivable for some rows.", y), call. = FALSE)
  M <- mt[, .(hi = sum(Cnsmr * (FPL_400_500 + FPL_GT500)), oth = sum(Cnsmr * oth_sh),
              oth_residual_rows = sum(is.na(FPL_OTHR))), keyby = Metal_Lvl]
  hB <- M[Metal_Lvl == "B", hi]; hS <- M[Metal_Lvl == "S", hi]; hG <- M[Metal_Lvl == "G", hi]
  oB <- M[Metal_Lvl == "B", oth]; oS <- M[Metal_Lvl == "S", oth]; oG <- M[Metal_Lvl == "G", oth]
  p3 <- hB / (hB + hS + hG)                                   # point: unknown excluded
  p3_lo <- hB / (hB + hS + oS + hG + oG)                      # unknown bronze < 400; unknown silver/gold >= 400
  p3_hi <- (hB + oB) / (hB + oB + hS + hG)                    # reverse
  stopifnot(p3_lo <= p3, p3 <= p3_hi)
  }

  if (nzchar(p1_note_nr)) p1 <- p1_lo <- p1_hi <- NA_real_
  if (nzchar(p2_note_nr)) p2 <- NA_real_
  e <- data.table(year = y, role = role(y), endpoint = c("P1", "P2", "P3"),
                  cms_point = c(p1, p2, p3), cms_lo = c(p1_lo, p2, p3_lo), cms_hi = c(p1_hi, p2, p3_hi),
                  model = c(mval("P1_share_ge400_of_reported_fpl"), mval("P2_share_age_55_64_of_0_64"), mval("P3_bronze_share_within_ge400")),
                  note = c(if (nzchar(p1_note_nr)) paste0("NOT COMPUTED: ", p1_note_nr) else "Manski: FPL_OTHR all <400 (low) / all >=400 (high); Age_GE65 removed from >400 numerator (low) / lower bands (high)",
                           if (nzchar(p2_note_nr)) paste0("NOT COMPUTED: ", p2_note_nr) else "65+ excluded exactly; no interval",
                           if (nzchar(p3_note_nr)) paste0("NOT COMPUTED: ", p3_note_nr) else
                             sprintf("tier bounds: unknown bronze <400 & S/G >=400 (low), reverse (high); OTHR NR in %d metal rows (residual share used)", sum(M$oth_residual_rows))))
  e[, c("disc_lo", "disc_hi", "verdict") := rbindlist(Map(verdict, model, cms_lo, cms_hi))]
  endpoints[[length(endpoints) + 1L]] <- e

  dists[[length(dists) + 1L]] <- rbind(
    data.table(year = y, kind = "fpl_share_of_reported", metric = bands, cms = unlist(S[, ..bands]) / K,
               model = sapply(bands, function(b) { v <- model[metric == paste0("share_", b), value]; if (length(v)) v else NA_real_ })),
    data.table(year = y, kind = "age_share_of_0_64", metric = ages, cms = A / sum(A),
               model = sapply(ages, function(a) { v <- model[metric == paste0("share_", a), value]; if (length(v)) v else NA_real_ })))
  aptc_oep <- st[!is.na(APTC_Cnsmr) & !is.na(APTC_Cnsmr_Avg_APTC), sum(APTC_Cnsmr * APTC_Cnsmr_Avg_APTC) / sum(APTC_Cnsmr)]
  secondary[[length(secondary) + 1L]] <- data.table(year = y, role = role(y),
    metric = c("selections_ge400_m (model: 400%+ stock, CY2026, persons)", "selections_total_m", "fpl_other_m", "age_ge65_m",
               "share_age_45_54_of_0_64", "oep_recipient_mean_monthly_aptc (model: credit per positive-credit person, monthly, 2026 $)"),
    cms = c(hi / 1e6, S$Cnsmr / 1e6, O / 1e6, G / 1e6, A[["Age_45_54"]] / sum(A), aptc_oep),
    model = c(mval("people_ge400_m"), mval("people_total_m"), mval("people_fpl_other_m"), 0,
              mval("share_age_45_54_of_0_64"), mval("credit_per_pos_person_monthly_all")))
}

# Effectuated (secondary, cross-vintage): data.cms.gov annual Avg_APTC (recipients) and HC.gov issuer-level margins.
eff_path <- Sys.glob("references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_*.csv")[1]
eff_rows <- list()
if (!is.na(eff_path)) {
  ef <- fread(eff_path)
  for (y in years) {
    r <- ef[State == "Total" & Year == y & Platform == "All"]
    if (nrow(r) == 1L) eff_rows[[length(eff_rows) + 1L]] <- data.table(year = y, role = role(y), source = "data.cms.gov annual effectuated, all platforms",
      metric = c("effectuated_enrollment_m", "avg_aptc_monthly_recipients"), cms = c(r$Effectuated_Enr / 1e6, r$Avg_APTC),
      model = c(mval("people_total_m"), mval("credit_per_pos_person_monthly_all")))
  }
}
for (y in intersect(years, 2022:2024)) {
  f <- sprintf("references/cms_effectuated/issuer_level/%d-issuer-level-enrollment-puf.xlsx", y)
  if (!file.exists(f) || !requireNamespace("readxl", quietly = TRUE)) next
  x <- suppressMessages(readxl::read_excel(f, sheet = "QHP Detailed Enrollment", col_names = FALSE, col_types = "text"))
  hr <- which(apply(x, 1, function(r) any(grepl("^State$", r))))[1]
  d <- as.data.table(x[(hr + 1L):nrow(x), ]); setnames(d, make.unique(unlist(x[hr, ])))
  d <- d[grepl("^[A-Z]{2}$", State)]
  bnd <- function(col) { v <- trimws(d[[col]]); s <- v == "*"; n <- num(v); c(lo = sum(n[!s], na.rm = TRUE), hi = sum(n[!s], na.rm = TRUE) + 10 * sum(s)) }
  tot <- bnd("Average Monthly Enrollment"); f400 <- bnd("FPL: > 400%"); a55 <- bnd("Ages: 55+")
  eff_rows[[length(eff_rows) + 1L]] <- data.table(year = y, role = role(y), source = "HC.gov issuer-level effectuated (avg monthly enrollment; * cells bounded 0..10)",
    metric = c("avg_monthly_enrollment_m_lo", "avg_monthly_enrollment_m_hi", "share_fpl_gt400_lo", "share_fpl_gt400_hi", "share_age_55plus_lo", "share_age_55plus_hi"),
    cms = c(tot[["lo"]] / 1e6, tot[["hi"]] / 1e6, f400[["lo"]] / tot[["hi"]], f400[["hi"]] / tot[["lo"]], a55[["lo"]] / tot[["hi"]], a55[["hi"]] / tot[["lo"]]),
    model = c(rep(mval("people_total_m"), 2), rep(mval("P1_share_ge400_of_reported_fpl"), 2), rep(mval("P2_share_age_55_64_of_0_64"), 2)))
}

ep <- rbindlist(endpoints)
stock <- unique(ep[year == PRIMARY, .(year, role, stock_verdict = if (all(verdict == "pass")) "pass" else if (any(verdict == "fail")) "fail" else "inconclusive")])
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(ep, file.path(out_dir, "endpoints.csv"))
fwrite(stock, file.path(out_dir, "stock_verdict.csv"))
fwrite(rbindlist(dists), file.path(out_dir, "cms_side_distributions.csv"))
fwrite(rbindlist(secondary), file.path(out_dir, "cms_side_secondary.csv"))
if (length(eff_rows)) fwrite(rbindlist(eff_rows, fill = TRUE), file.path(out_dir, "cms_side_effectuated_secondary.csv"))
fwrite(data.table(file = c(model_path, list.files("references/cms_oep_puf", pattern = "(State-Level|Metal).*\\.csv$", recursive = TRUE, full.names = TRUE))
                  )[, md5 := unname(tools::md5sum(file))], file.path(out_dir, "cms_side_manifest.csv"))
cat("Wrote endpoints, verdicts and secondary tables to", out_dir, "\n")
