# =============================================================================
# 1a_build_tax_units.R   (the body of CBO's 1a_run_all.do year loop)
#
# build_tax_units(raw_dir, survey_year) runs modules 2a -> 4e for one ASEC
# survey year and returns
#   roster     person-level file, final pass (one row per ASEC person)
#   units      return-level file (CBO's Tax_Units_CPS_CY_YYYY)
#   kin_tab    CBO's Kinships_in_Tax_Units table (+ unit-type column)
#   crosswalk  CBO's CPS_CBO_Incomes_Crosswalk table (NULL if switched off)
#   roster_all CBO's Tax_Units_Roster layout, all four passes
#   timings    seconds per module
#
# Callers (e.g. base_file/) source every file in tax_units/R/ and call this.
# =============================================================================

build_tax_units <- function(raw_dir, survey_year, run_crosswalk = TRUE, reassign_relationships = TRUE,
                            verbose = TRUE) {
  cfg <- tax_units_config(survey_year, run_crosswalk = run_crosswalk,
                          reassign_relationships = reassign_relationships)
  timings <- c()
  step <- function(name, expr) {
    t0 <- proc.time()[["elapsed"]]
    val <- force(expr)
    timings[name] <<- proc.time()[["elapsed"]] - t0
    val
  }
  if (verbose) diag_msg("== Survey year %d (tax year %d): dep income cutoff %g, MFS std deduction %g",
                        survey_year, cfg$year, cfg$dep_inc_cutoff, cfg$mfs_std_ded)

  d  <- step("2a_read_raw",       read_raw(raw_dir, survey_year))
  d  <- step("2b_identify_kins",  identify_kins(d))
  d  <- step("2c_keep_vars",      keep_vars(d))
  d  <- step("2d_rename_label",   rename_label(d))
  d  <- step("3a_compute_incomes", compute_incomes(d))
  cw <- if (cfg$run_crosswalk) step("3b_crosswalk", crosswalk_incomes(d, cfg)) else NULL
  d  <- step("4a_flag_dependents", flag_dependents(d, cfg))
  d  <- step("4b_relationships",  identify_tax_unit_relationships(d, cfg))
  d  <- step("4c_reassign",       reassign_relationships(d, cfg))
  td <- step("4d_tabulate",       tabulate_relationships(d, cfg))
  te <- step("4e_collapse",       collapse_to_tax_units(td$persons, cfg))

  # ---- Person roster, final pass ---------------------------------------------
  p <- td$persons
  pf <- te$person_filing
  roster <- p[, list(year = cfg$year, h_seq, p_seq, pppos, a_lineno, age = a_age, sex = a_sex,
                     state, ffpos, hhdfmx, perrp, a_maritl,
                     taxunit_ID = tu_id,                                  # p_seq of the unit head (CBO roster)
                     status_on_tax_return = tu_rel,                       # 1 head 2 spouse 3 QC 4 QR
                     status_label = TU_REL_LABELS[tu_rel],
                     kinship_to_head = kin_code,
                     kinship_label = unname(KIN_LABELS[as.character(kin_code)]),
                     rel_unresolved = as.integer(rel_unresolved),
                     dependents_type = tu_type, married = as.integer(has_spouse),
                     assignments, tu_id_base = tu_id0, tu_rel_base = tu_rel0,
                     QC = as.integer(QC), QR = as.integer(QR), is_disabled = as.integer(is_disabled),
                     gi, wage, selfemp,
                     pwt_mln, fwt_mln, hwt_mln)]
  roster <- merge(roster, pf, by = c("h_seq", "p_seq"), all.x = TRUE, sort = FALSE)
  data.table::setnames(roster, "tax_unit_ID", "tax_unit_ID_pppos")
  roster[, filing_status := c("Single", "MFJ", "HoH", NA, "Age<14 Dependent")[filing_status]]
  # does this dependent also file its own (dependent) return?
  depret <- te$units[dpndnt_return == "Yes", list(h_seq, pppos = tax_unit_ID, files_dependent_return = 1L)]
  roster <- merge(roster, depret, by = c("h_seq", "pppos"), all.x = TRUE, sort = FALSE)
  roster[is.na(files_dependent_return), files_dependent_return := 0L]
  data.table::setorder(roster, h_seq, taxunit_ID, status_on_tax_return, p_seq)
  st_assert(nrow(roster) == nrow(p), "roster has one row per person")
  st_assert(!is.na(roster$filing_status), "every person has a filing status")

  if (verbose) diag_msg("  timings (s): %s", paste(sprintf("%s %.1f", names(timings), unlist(timings)), collapse = "; "))
  list(roster = roster[], units = te$units, kin_tab = td$kin_tab, crosswalk = cw,
       roster_all = td$roster_all, timings = unlist(timings), cfg = cfg)
}
