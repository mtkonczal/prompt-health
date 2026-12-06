# =============================================================================
# 4e_collapse_to_tax_units.R   (translates CBO's 4e_collapse_to_tax_units.do)
#
# Collapse the person file to one record per tax return.
#
#  * Weights: fmwt = family weight of the unit's head (tu_rel 1); hhwt =
#    household weight of the householder (HHDFMX 1 or 49; in all-group-quarters
#    households, the HHDFMX 51 persons).
#  * Dependent returns: every dependent (tu_rel 3/4) is duplicated as a
#    single-person "dependent return" (dep_return = 1) unless gi, wage and
#    selfemp are all zero. The original stays on the main return as a
#    dependent. Dependent returns get tu_id = own pppos; main returns get
#    tu_id = head's p_seq + 40 (= head's pppos).
#  * Filing status: 2 MFJ if a spouse is present; 3 head of household if no
#    spouse and at least one dependent; 5 dependent return of a filer under
#    14; else 1 single.
#  * Income: only the head's and spouse's incomes count on a main return
#    (dependents' incomes are zeroed there and appear on their own returns),
#    EXCEPT farm_selfemp, other and early_dstrbns, which CBO does not zero, and
#    ss_rr_m (SS/RR of minors), which is kept on the main return and entered as
#    a negative on the minor's dependent return. Reproduced as written.
#  * Up to 15 dependents are listed (pppos_1..15) in order of tu_rel (QCs
#    before QRs) then age; ages and types are kept for the first three.
#
# CBO CODE QUIRK: n_dep_members is computed with the malformed call
#   egen n_dep_members = sum(cond(dep_return==0 & inlist(tu_rel,3,4)),1,0)
# We implement the evident intent (count of dependents on the main return).
# =============================================================================

collapse_to_tax_units <- function(d, cfg) {
  keepv <- c("h_seq", "state", "p_seq", "pppos", "tu_id", "tu_rel", "assignments", "kin_code", "hhdfmx",
             "a_age", "a_sex", "fwt_mln", "hwt_mln", "is_disabled", "gi", "wage", "selfemp", "farm_selfemp",
             OTHER_INCOME_VARS)
  u <- data.table::copy(d[, keepv, with = FALSE])
  u[, year := cfg$year]

  # 1) Weights ----------------------------------------------------------------
  g_u <- grp_id(u$h_seq, u$tu_id)
  u[, hd_fwt_mln := egen_max(cond_na(tu_rel == 1L, fwt_mln), g_u)]
  st_assert(!is.na(u$hd_fwt_mln) & u$hd_fwt_mln > 0, "4e: every tax unit has a head with positive family weight")

  g_h <- grp_id(u$h_seq)
  u[, householder := hhdfmx %in% c(1, 49)]
  has_hh <- egen_max(u$householder, g_h)
  st_assert(u$hhdfmx[has_hh == 0] == 51, "4e: households without a householder are all group quarters")
  diag_msg("  4e: %d persons in households with no householder (all HHDFMX 51)", sum(has_hh == 0))
  u[has_hh == 0 & hhdfmx == 51, householder := TRUE]
  st_assert(egen_max(u$householder, g_h) == 1, "4e: every household has a householder")
  u[, hd_hwt_mln := egen_max(cond_na(householder, hwt_mln), g_h)]
  st_assert(!is.na(u$hd_hwt_mln) & u$hd_hwt_mln > 0, "4e: positive householder weight")
  u[, householder := NULL]

  # 2) Dependent-return records ------------------------------------------------
  deps <- u[tu_rel %in% c(3L, 4L)]
  u[, dep_return := 0L]
  deps[, dep_return := 1L]
  u <- data.table::rbindlist(list(u, deps))
  u <- u[!(dep_return == 1L & gi == 0 & wage == 0 & selfemp == 0)]

  # 3) Return heads/spouses and unique ids -------------------------------------
  u[, is_head := (dep_return == 0L & tu_rel == 1L) | dep_return == 1L]
  u[, is_spouse := dep_return == 0L & tu_rel == 2L]
  u[, has_dep_return := egen_max(dep_return, grp_id(h_seq, tu_id))]
  u[dep_return == 0L, tu_id := tu_id + as.integer(cfg$pppos_offset)]
  u[dep_return == 1L, tu_id := pppos]

  # 4) Filing status ----------------------------------------------------------------
  g_r <- grp_id(u$h_seq, u$tu_id)
  u[, has_spouse := egen_max(is_spouse, g_r)]
  u[, n_dep_members := egen_total(dep_return == 0L & tu_rel %in% c(3L, 4L), g_r)]
  u[, filing_status := 1L]
  u[dep_return == 0L & has_spouse == 1, filing_status := 2L]
  u[dep_return == 0L & has_spouse == 0 & n_dep_members > 0, filing_status := 3L]
  u[dep_return == 1L & a_age < 14, filing_status := 5L]

  u[, is_filer_record := dep_return == 1L | (dep_return == 0L & tu_rel %in% c(1L, 2L))]
  for (v in c("wage", "selfemp", "farm_selfemp", "uc")) {
    data.table::set(u, j = paste0(v, "_hd"), value = data.table::fifelse(u$is_head, u[[v]], 0))
    data.table::set(u, j = paste0(v, "_sp"), value = data.table::fifelse(u$is_spouse, u[[v]], 0))
  }
  for (v in c("gi", "wage", "wage_hd", "wage_sp", "selfemp", "selfemp_hd", "selfemp_sp",
              "farm_selfemp_hd", "farm_selfemp_sp", "dividends", "rents", "interest", "est_trust",
              "pension", "uc", "uc_hd", "uc_sp", "cap_gains", "ssb", "rr_pension", "va_benefits",
              "wc", "ssi", "pga", "child_support", "alimony")) {
    data.table::set(u, i = which(!u$is_filer_record), j = v, value = 0)
  }
  u[dep_return == 1L, ss_rr_m := -ss_rr_m]

  # 5) Size, dependent counts, head/spouse demographics -------------------------
  u[, tu_size := .N, by = list(h_seq, tu_id)]
  u[, n_depx := as.integer(dep_return == 0L & tu_rel %in% c(3L, 4L))]
  u[, n_ctc  := as.integer(dep_return == 0L & tu_rel == 3L & a_age < 17)]
  u[, n_othx := n_depx - n_ctc]
  u[, n_eitc := as.integer(dep_return == 0L & tu_rel == 3L)]
  u[, n_cdcc := as.integer(dep_return == 0L & tu_rel == 3L & a_age < 13)]
  u[dep_return == 0L & tu_rel == 2L & is_disabled, n_cdcc := 1L]
  u[dep_return == 0L & tu_rel == 4L & is_disabled, n_cdcc := 1L]

  u[, head_age   := egen_max(cond_na(is_head, a_age), g_r)]
  u[, spouse_age := egen_max(cond_na(is_spouse, a_age), g_r)]
  u[, head_sex   := egen_max(cond_na(is_head, a_sex), g_r)]
  u[, spouse_sex := egen_max(cond_na(is_spouse, a_sex), g_r)]

  # 6) Members: order within return by tu_rel, then age, then pppos -------------
  data.table::setorder(u, h_seq, dep_return, tu_id, tu_rel, a_age, pppos)
  u[, ID := seq_len(.N), by = list(h_seq, dep_return, tu_id)]
  u[dep_return == 1L, ID := 1L]
  u[, mfj := filing_status == 2L]
  u[, pppos_sp := data.table::fifelse(tu_rel == 2L, as.numeric(pppos), NA_real_)]
  for (x in 1:15) {
    pos <- data.table::fifelse(u$mfj, x + 2L, x + 1L)   # dependents start after head (and spouse)
    hit <- u$ID == pos
    data.table::set(u, j = paste0("pppos_", x), value = data.table::fifelse(hit, as.numeric(u$pppos), NA_real_))
    data.table::set(u, j = paste0("age_", x), value = data.table::fifelse(hit, as.numeric(u$a_age), NA_real_))
    data.table::set(u, j = paste0("tu_rel_", x), value = data.table::fifelse(hit, as.numeric(u$tu_rel), NA_real_))
  }

  # 7) Collapse to return level ------------------------------------------------------
  maxv <- c("year", "state", "filing_status", "dep_return", "tu_size", "hd_fwt_mln", "hd_hwt_mln",
            "head_age", "spouse_age", "head_sex", "spouse_sex",
            "wage_hd", "wage_sp", "selfemp_hd", "selfemp_sp", "farm_selfemp_hd", "farm_selfemp_sp", "uc_hd", "uc_sp",
            "pppos_sp", paste0("pppos_", 1:15), paste0("age_", 1:3), paste0("tu_rel_", 1:3))
  sumv <- c("n_depx", "n_ctc", "n_othx", "n_eitc", "n_cdcc", "gi", "wage", "selfemp", "farm_selfemp", OTHER_INCOME_VARS)
  # Stata collapse (max) ignores missing (all-missing -> missing); (sum) treats
  # missing as 0. data.table's grouped max/sum are used for speed.
  for (v in c(maxv, sumv)) data.table::set(u, j = v, value = as.numeric(u[[v]]))
  r_max <- suppressWarnings(u[, lapply(.SD, max, na.rm = TRUE), by = list(h_seq, tu_id), .SDcols = maxv])
  for (v in maxv) data.table::set(r_max, i = which(is.infinite(r_max[[v]])), j = v, value = NA_real_)
  r_sum <- u[, lapply(.SD, sum, na.rm = TRUE), by = list(h_seq, tu_id), .SDcols = sumv]
  r <- r_max[r_sum, on = c("h_seq", "tu_id")]

  # 8) Labels and CBO's final names --------------------------------------------------
  r[, state_code := as.integer(state)]
  r[, state := SOI_STATE_NAMES[state_code]]
  r[, filing_status := c("Single", "MFJ", "HoH", NA, "Age<14 Dependent")[filing_status]]
  r[, dpndnt_return := data.table::fifelse(dep_return == 1, "Yes", "No")]
  r[, dep_return := NULL]
  data.table::setnames(r,
    c("tu_id", "hd_fwt_mln", "hd_hwt_mln", "tu_size", "gi", "uc", "wc", "rr_pension", "va_benefits",
      "ssb", "ssi", "pga", "ss_rr_m", "uc_hd", "uc_sp"),
    c("tax_unit_ID", "fmwt", "hhwt", "tax_unit_size", "gross_income", "unempl_comp", "workers_comp",
      "RR_pensions", "VA_benefits", "SSB", "SSI", "PGA", "SS_RR_income_of_minor", "unemp_comp_hd", "unemp_comp_sp"))
  r[, cap_gains := NULL]

  front <- c("year", "state_code", "state", "h_seq", "tax_unit_ID", "dpndnt_return", "filing_status",
             "fmwt", "hhwt", "tax_unit_size", "n_depx", "n_ctc", "n_othx", "n_eitc", "n_cdcc",
             "head_age", "spouse_age", "head_sex", "spouse_sex", "age_1", "age_2", "age_3",
             "tu_rel_1", "tu_rel_2", "tu_rel_3",
             "gross_income", "wage", "selfemp", "dividends", "rents", "interest", "est_trust", "pension",
             "unempl_comp", "SSB", "RR_pensions", "VA_benefits", "workers_comp", "SSI", "PGA",
             "child_support", "alimony", "SS_RR_income_of_minor", "other", "early_dstrbns",
             "wage_hd", "wage_sp", "selfemp_hd", "selfemp_sp", "farm_selfemp_hd", "farm_selfemp_sp",
             "unemp_comp_hd", "unemp_comp_sp")
  data.table::setcolorder(r, c(front, setdiff(names(r), front)))
  data.table::setorder(r, h_seq, dpndnt_return, tax_unit_ID)

  st_assert(r$tax_unit_size >= 1, "4e: tax_unit_size >= 1")
  st_assert(r$fmwt > 0, "4e: fmwt > 0")
  st_assert(r$hhwt > 0, "4e: hhwt > 0")
  diag_msg("  4e: %s returns (%s main, %s dependent); weighted main returns %.2f million",
           format(nrow(r), big.mark = ","), format(sum(r$dpndnt_return == "No"), big.mark = ","),
           format(sum(r$dpndnt_return == "Yes"), big.mark = ","), sum(r$fmwt[r$dpndnt_return == "No"]))
  list(units = r[], person_filing = u[dep_return == 0L, list(h_seq, p_seq, filing_status, tax_unit_ID = tu_id,
                                                              hd_fwt_mln, hd_hwt_mln)])
}
