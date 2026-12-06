# =============================================================================
# 2a_read_raw.R   (translates CBO's 2a_read_raw.do)
#
# Load the Census public-use ASEC household (hhpub), family (ffpub) and person
# (pppub) CSVs for one survey year and merge them into a person-level file.
#
# Stata details reproduced on purpose:
#  * `import delimited` lower-cases variable names by default, so we do too.
#    Census has changed column-name case across years; lower-casing makes the
#    names year-invariant. A file whose names collide after lower-casing, or
#    that lacks a required variable, stops the run (fail loudly).
#  * Person -> family merge is `merge m:1 h_seq ffpos ... assert _merge == 3`:
#    every person must find a family record AND every family record must have
#    at least one person. We check both.
#  * Person -> household merge keeps matches only (`drop if _merge != 3`),
#    which drops household records with no persons (vacant / noninterview).
#  * Stata's merge keeps the master's value when a variable exists in both
#    files; the only shared names are FILEDATE / YYYYMM, which CBO never uses.
#
# Departure in mechanics (not logic): CBO reads every column and drops the
# unused ones in 2c. We read only the columns 2c keeps (plus merge keys),
# which gives the identical result and is several times faster.
# =============================================================================

# Variables needed from each raw file (the union is CBO's 2c keep list).
PP_RAW_VARS <- c(
  "ph_seq", "phf_seq",                                   # merge keys -> h_seq, ffpos
  "pppos", "p_seq", "a_lineno", "a_age", "a_sex", "a_maritl", "a_spouse",
  "pepar1", "pepar2", "hhdfmx", "perrp", "a_famrel", "a_pfrel", "tax_id", "dep_stat",
  "marsupwt",
  "prnlfsch", "pyrsn", "rsnnotw", "pedisdrs", "pedisear", "pediseye",
  "pedisout", "pedisphy", "pedisrem", "pemlr",
  "ptotval", "pothval", "wsal_val", "semp_val", "frse_val",
  "spm_povthreshold", "ern_val", "ern_srce", "ws_val", "se_val", "frm_val",
  "trdint_val", "div_val", "rnt_val", "rint_val1", "rint_val2", "ann_val",
  "dst_val1", "dst_val2", "dst_val1_yng", "dst_val2_yng",
  "pen_val1", "pen_val2", "pen_sc1", "pen_sc2",
  "sur_val1", "sur_val2", "sur_sc1", "sur_sc2", "srvs_val",
  "dis_val1", "dis_val2", "dis_sc1", "dis_sc2", "dsab_val",
  "ss_val", "ssi_val", "vet_val", "wc_val", "uc_val", "csp_val", "fin_val",
  "ed_val", "paw_val", "paw_typ", "cap_val", "oi_val", "oi_off",
  "dbtn_val", "pnsn_val", "int_val",
  "resnss1", "resnss2", "resnssi1", "resnssi2",
  "vet_typ1", "vet_typ2", "vet_typ3", "vet_typ4", "vet_typ5"
)
FF_RAW_VARS <- c("fh_seq", "ffpos", "ftype", "fheadidx", "fspouidx", "fpersons", "fsup_wgt")
HH_RAW_VARS <- c("h_seq", "gestfips", "hsup_wgt")

# Locate the CSV for one record type ("pp", "ff", "hh") and survey year.
asec_csv_path <- function(raw_dir, stub, survey_year) {
  yy <- sprintf("%02d", survey_year %% 100)
  cands <- c(file.path(raw_dir, "csv", sprintf("%spub%s.csv", stub, yy)),
             file.path(raw_dir, sprintf("%spub%s.csv", stub, yy)))
  hit <- cands[file.exists(cands)]
  if (length(hit) == 0) {
    stop(sprintf("Cannot find %spub%s.csv under %s (looked in csv/ and the folder itself).",
                 stub, yy, raw_dir), call. = FALSE)
  }
  hit[1]
}

# Read the requested (lower-case) variables from one CSV, matching names
# case-insensitively and failing loudly if any are missing.
read_asec_vars <- function(path, vars) {
  hdr <- names(data.table::fread(path, nrows = 0, showProgress = FALSE))
  low <- tolower(hdr)
  dup <- unique(low[duplicated(low)])
  if (length(dup) > 0) {
    stop(sprintf("%s has columns that collide after lower-casing: %s",
                 basename(path), paste(dup, collapse = ", ")), call. = FALSE)
  }
  miss <- setdiff(vars, low)
  if (length(miss) > 0) {
    stop(sprintf("Required variable(s) not found in %s: %s. Census may have renamed or dropped them; update PP/FF/HH_RAW_VARS in 2a_read_raw.R.",
                 basename(path), paste(miss, collapse = ", ")), call. = FALSE)
  }
  x <- data.table::fread(path, select = hdr[match(vars, low)], showProgress = FALSE)
  data.table::setnames(x, tolower(names(x)))
  # Stata would read a non-numeric column as a string; every variable we use
  # must be numeric, so a character column means the file changed.
  chr <- names(x)[vapply(x, is.character, logical(1))]
  if (length(chr) > 0) {
    stop(sprintf("Non-numeric values in %s: %s", basename(path), paste(chr, collapse = ", ")), call. = FALSE)
  }
  x
}

read_raw <- function(raw_dir, survey_year) {
  # --- HH ---
  hh <- read_asec_vars(asec_csv_path(raw_dir, "hh", survey_year), HH_RAW_VARS)

  # --- FF ---   gen h_seq = fh_seq
  ff <- read_asec_vars(asec_csv_path(raw_dir, "ff", survey_year), FF_RAW_VARS)
  ff[, h_seq := fh_seq]

  # --- PP ---   gen ffpos = phf_seq ; gen h_seq = ph_seq
  pp <- read_asec_vars(asec_csv_path(raw_dir, "pp", survey_year), PP_RAW_VARS)
  pp[, `:=`(ffpos = phf_seq, h_seq = ph_seq)]

  # --- merge m:1 h_seq ffpos using ff ; assert _merge == 3 ---
  if (anyDuplicated(ff, by = c("h_seq", "ffpos"))) {
    stop("Family file: h_seq ffpos do not uniquely identify records (merge m:1 would fail).", call. = FALSE)
  }
  n_pp_only <- nrow(pp[!ff, on = c("h_seq", "ffpos")])
  n_ff_only <- nrow(ff[!pp, on = c("h_seq", "ffpos")])
  if (n_pp_only > 0 || n_ff_only > 0) {
    stop(sprintf("Person-family merge: %d persons without a family and %d families without persons (CBO asserts _merge == 3).",
                 n_pp_only, n_ff_only), call. = FALSE)
  }
  d <- merge(pp, ff, by = c("h_seq", "ffpos"), all = FALSE, sort = FALSE)

  # --- merge m:1 h_seq using hh ; drop if _merge != 3 ---
  if (anyDuplicated(hh, by = "h_seq")) {
    stop("Household file: h_seq does not uniquely identify records.", call. = FALSE)
  }
  n_before <- nrow(d)
  d <- merge(d, hh, by = "h_seq", all = FALSE, sort = FALSE)
  if (nrow(d) != n_before) {
    diag_msg("  2a: dropped %d person records with no household record", n_before - nrow(d))
  }
  diag_msg("  2a: %s persons, %s families, %s households (of %s household records)",
           format(nrow(d), big.mark = ","), format(nrow(ff), big.mark = ","),
           format(data.table::uniqueN(d$h_seq), big.mark = ","), format(nrow(hh), big.mark = ","))

  data.table::setorder(d, h_seq, p_seq)
  d[]
}
