# =============================================================================
# 1b_config.R   (translates CBO's 1b_config.do)
#
# Execution options and tax-law parameters. CBO's defaults are all "Yes":
#   (1) reprocess raw data (2a + 2b),  (2) build the CBO/CPS income crosswalk
#   (3b),  (3) run the reassignment routines (4c).
# The R pipeline always rebuilds from the raw CSVs (it takes seconds), so
# option (1) has no switch here.
# =============================================================================

tax_units_config <- function(survey_year,
                             run_crosswalk = TRUE,
                             reassign_relationships = TRUE) {
  syr  <- survey_year %% 100          # CBO's ${syr}, e.g. 23 for the March 2023 ASEC
  year <- 2000 + syr - 1              # CBO's ${year}: income (tax) year = survey year - 1

  # Dependent gross-income ceiling (qualifying-relative test, IRC 152(d)(1)(B))
  # and the married-filing-separately standard deduction, by tax year. Copied
  # verbatim from 1b_config.do.
  params <- data.table::data.table(
    year           = 2018:2025,
    dep_inc_cutoff = c(4150, 4200, 4300, 4300, 4400, 4700, 5050, 5200),
    mfs_std_ded    = c(12000, 12200, 12400, 12550, 12950, 13850, 14600, 15750)
  )
  tax_year <- year
  p <- params[which(params$year == tax_year), ]
  if (nrow(p) != 1) {
    stop(sprintf("No dependent-income / MFS parameters for tax year %d (survey year %d). Add a row to 1b_config.R.",
                 year, survey_year), call. = FALSE)
  }

  list(
    survey_year            = survey_year,
    syr                    = syr,
    year                   = year,
    dep_inc_cutoff         = p$dep_inc_cutoff,
    mfs_std_ded            = p$mfs_std_ded,
    income_tolerance       = 0,   # added to dep_inc_cutoff in the QR income test
    prt_inc_fct            = 2,   # head's gi must exceed 2x an unmarried partner's gi (support proxy)
    pppos_offset           = 40,  # pppos = p_seq + 40 in recent ASEC years
    run_crosswalk          = run_crosswalk,
    reassign_relationships = reassign_relationships
  )
}

# CBO's $OTHER_INCOME_VARS (defined in 2c_keep_vars.do, used in 4e).
OTHER_INCOME_VARS <- c("dividends", "rents", "interest", "est_trust", "pension",
                       "uc", "cap_gains", "ssb", "rr_pension", "va_benefits", "wc",
                       "ssi", "pga", "child_support", "alimony", "ss_rr_m",
                       "other", "early_dstrbns")
