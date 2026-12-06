# =============================================================================
# 2c_keep_vars.R   (translates CBO's 2c_keep_vars.do)
#
# Reduce the merged person file to the variables needed to (a) build income
# concepts, (b) test dependent eligibility, and (c) form tax units. Stops if
# any required variable is missing (CBO: `confirm variable` ... exit 111).
#
# Tax units lean on two CPS relationship variables:
#   HHDFMX  detailed household and family status (householder, spouse, child
#           in/out of a subfamily, grandchild, other relative, unrelated
#           subfamily member, secondary individual, group quarters)
#   PERRP   expanded relationship to the householder (child, parent, sibling,
#           unmarried partner with/without relatives, roommate, boarder, ...)
# =============================================================================

KEEP_ID_VARS <- c("h_seq", "gestfips", "fh_seq", "ffpos", "ftype", "fheadidx", "fspouidx", "fpersons",
                  "pppos", "p_seq", "a_lineno", "a_age", "a_sex", "a_maritl", "a_spouse",
                  "pepar1", "pepar2", "hhdfmx", "perrp", "a_famrel", "a_pfrel", "tax_id", "dep_stat")
KEEP_WT_VARS  <- c("hsup_wgt", "fsup_wgt", "marsupwt")
KEEP_KIN_VARS <- c("mother_id", "father_id", "gpepar11", "gpepar12", "gpepar21", "gpepar22")
KEEP_SCHOOL_WORK_DISABILITY_VARS <- c("prnlfsch", "pyrsn", "rsnnotw", "pedisdrs", "pedisear", "pediseye",
                                      "pedisout", "pedisphy", "pedisrem", "pemlr")
KEEP_CPS_AGGREGATES <- c("ptotval", "pothval", "wsal_val", "semp_val", "frse_val")
KEEP_CPS_INCOME_COMPONENTS <- c(
  "spm_povthreshold", "ern_val", "ern_srce", "ws_val", "se_val", "frm_val",
  "trdint_val", "div_val", "rnt_val", "rint_val1", "rint_val2", "ann_val",
  "dst_val1", "dst_val2", "dst_val1_yng", "dst_val2_yng",
  "pen_val1", "pen_val2", "pen_sc1", "pen_sc2",
  "sur_val1", "sur_val2", "sur_sc1", "sur_sc2", "srvs_val",
  "dis_val1", "dis_val2", "dis_sc1", "dis_sc2", "dsab_val",
  "ss_val", "ssi_val", "vet_val", "wc_val", "uc_val", "csp_val", "fin_val", "ed_val",
  "paw_val", "paw_typ", "cap_val", "oi_val", "oi_off", "dbtn_val", "pnsn_val", "int_val",
  "resnss1", "resnss2", "resnssi1", "resnssi2", "vet_typ1", "vet_typ2", "vet_typ3", "vet_typ4", "vet_typ5")

keep_vars <- function(d) {
  keep_list <- c(KEEP_ID_VARS, KEEP_WT_VARS, KEEP_KIN_VARS, KEEP_SCHOOL_WORK_DISABILITY_VARS,
                 KEEP_CPS_AGGREGATES, KEEP_CPS_INCOME_COMPONENTS)
  miss <- setdiff(keep_list, names(d))
  if (length(miss) > 0) {
    stop("Required variable(s) not found in merged CPS file: ", paste(miss, collapse = ", "), call. = FALSE)
  }
  d[, keep_list, with = FALSE]
}
