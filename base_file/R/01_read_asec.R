# =============================================================================
# 01_read_asec.R
# Read the Census Bureau's public-use CPS ASEC person and household files and
# keep the variables HISIM2 needs (hisim2_spec/03_base_file_inputs.csv).
#
# Why Census files rather than IPUMS: CBO's HISIM2 code uses Census names
# (h_seq), and CBO's tax-unit model reads these same files. Using them keeps
# our base file one step from CBO's.
#
# Survey year 2026 = interviews February-April 2026. Income questions refer to
# calendar 2025; "NOW_" coverage questions refer to the time of interview,
# which is the point-in-time concept CBO uses.
# =============================================================================

asec_person_vars <- c(
  # identifiers and household structure
  "PH_SEQ", "PF_SEQ", "P_SEQ", "A_LINENO", "PPPOS", "PERIDNUM",
  "A_SPOUSE", "PEPAR1", "PEPAR2", "PEPAR1TYP", "PEPAR2TYP", "PECOHAB",
  "A_FAMREL", "A_FAMNUM", "A_FAMTYP", "PERRP", "A_EXPRRP", "DEP_STAT",
  # demographics
  "A_AGE", "A_SEX", "A_MARITL", "PRDTRACE", "PEHSPNON", "A_HGA", "A_ENRLW", "A_FTPT",
  # immigration
  "PRCITSHP", "PENATVTY", "PEINUSYR",
  # health and disability
  "HEA", "PRDISFLG", "PEDISEAR", "PEDISEYE", "PEDISREM", "PEDISPHY", "PEDISDRS", "PEDISOUT",
  # employment
  "PEMLR", "A_CLSWKR", "PEIO1COW", "WKSWORK", "HRSWK", "A_HRS1", "A_USLHRS",
  "NOEMP", "A_MJIND", "A_MJOCC",
  # employer offers and eligibility
  "ESIOFFER", "ESICOULD", "PEOFFER", "PECOULD",
  # coverage at interview
  "NOW_COV", "NOW_PRIV", "NOW_PUB", "NOW_GRP", "NOW_OWNGRP", "NOW_DEPGRP", "NOW_OUTGRP",
  "NOW_GRPFTYP", "NOW_DIR", "NOW_MRK", "NOW_MRKS", "NOW_MRKUN", "NOW_NONM",
  "NOW_OWNMRK", "NOW_OWNNONM", "NOW_MCAID", "NOW_CAID", "NOW_PCHIP", "NOW_OTHMT",
  "NOW_MCARE", "NOW_MIL", "NOW_CHAMPVA", "NOW_VACARE", "NOW_IHSFLG",
  # income (calendar 2025)
  "PTOTVAL", "PEARNVAL", "WSAL_VAL", "SEMP_VAL", "FRSE_VAL", "SS_VAL", "SSI_VAL",
  "PAW_VAL", "INT_VAL", "DIV_VAL", "RNT_VAL", "UC_VAL", "VET_VAL", "ED_VAL",
  "CAP_VAL", "OI_VAL", "DIS_VAL1", "DIS_VAL2", "RINT_VAL1", "RINT_VAL2",
  "CSP_VAL", "WC_VAL", "SUR_VAL1", "SUR_VAL2",
  # Census tax model (for comparison only; we will compute our own)
  "AGI", "TAX_INC", "FEDTAX_AC", "STATETAX_A", "FICA", "EIT_CRED", "CTC_CRD",
  "ACTC_CRD", "MARG_TAX", "FILESTAT",
  # weight (2 implied decimals)
  "MARSUPWT"
)

# The newest dated download that matches a pattern under root. Stops if there is none.
latest_raw <- function(root, pattern) {
  f <- sort(Sys.glob(file.path(root, pattern)), method = "radix")
  if (length(f) == 0) stop("Nothing matches ", pattern, call. = FALSE)
  tail(f, 1)
}

read_asec <- function(raw_dir, yy) {
  p_file <- file.path(raw_dir, "csv", sprintf("pppub%s.csv", yy))
  h_file <- file.path(raw_dir, "csv", sprintf("hhpub%s.csv", yy))
  stopifnot(file.exists(p_file), file.exists(h_file))

  header <- names(data.table::fread(p_file, nrows = 0))
  missing <- setdiff(asec_person_vars, header)
  if (length(missing) > 0) stop("Not in this year's person file: ", paste(missing, collapse = ", "), call. = FALSE)

  p <- data.table::fread(p_file, select = asec_person_vars, showProgress = FALSE)
  h <- data.table::fread(h_file, select = c("H_SEQ", "GESTFIPS", "H_NUMPER", "HSUP_WGT"), showProgress = FALSE)

  p <- merge(p, h, by.x = "PH_SEQ", by.y = "H_SEQ", all.x = TRUE, sort = FALSE)
  stopifnot(!anyNA(p$GESTFIPS))

  # MARSUPWT is the ASEC person weight with two implied decimal places.
  p[, wgt := MARSUPWT / 100]
  # A stable person id: household, then line number.
  p[, pid := PH_SEQ * 100L + A_LINENO]
  stopifnot(!anyDuplicated(p$pid))
  data.table::setorder(p, PH_SEQ, A_LINENO)
  p[]
}
