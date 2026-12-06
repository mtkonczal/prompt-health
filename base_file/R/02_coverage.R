# =============================================================================
# 02_coverage.R
# Coverage at the time of interview, coded to CBO's categories.
#
# CBO's coverage tables count a person under every source they have (no
# primary-source assignment); from 2022 on CBO also reports how many people
# have more than one source (targets/README.md). We do the same: one 0/1 flag
# per CBO category, plus a count of sources.
#
# Census codes all NOW_ flags 1 = yes, 2 = no.
#
# Mapping to CBO's categories (CBO under-65 table, July 2026 report):
#   employment_based  NOW_GRP     any current employment-based coverage
#                                 (own, dependent, or from someone outside the household)
#   nongroup_and_bhp  NOW_DIR     any current direct-purchase coverage
#                                 = marketplace (NOW_MRK) + off-marketplace (NOW_NONM).
#                                 Basic Health Program enrollees report as Medicaid or
#                                 marketplace in the CPS; we cannot separate them.
#   medicaid_chip     NOW_MCAID   Medicaid, CHIP, or other means-tested coverage
#   medicare          NOW_MCARE
#   other             TRICARE (NOW_MIL), CHAMPVA, VA care (not Indian Health Service alone)
#   uninsured         NOW_COV == 2
# =============================================================================

code_coverage <- function(p, cbo_ihs_insured = FALSE) {
  yes <- function(x) as.integer(x == 1)
  ihs_only <- if (isTRUE(cbo_ihs_insured)) (p$NOW_COV == 2 & p$NOW_IHSFLG == 1) else rep(FALSE, nrow(p))

  p[, `:=`(
    cov_esi        = yes(NOW_GRP),
    cov_esi_own    = yes(NOW_OWNGRP),       # policyholder
    cov_esi_out    = yes(NOW_OUTGRP),       # through someone outside the household
    cov_nongroup   = yes(NOW_DIR),
    cov_marketplace     = yes(NOW_MRK),
    cov_marketplace_sub = yes(NOW_MRKS),
    cov_offmarket  = yes(NOW_NONM),
    cov_medicaid   = yes(NOW_MCAID),
    cov_medicare   = yes(NOW_MCARE),
    # Indian Health Service alone is not counted as coverage by Census (cbo_ihs_insured = FALSE, v4 default).
    # Under D39b (cbo_ihs_insured = TRUE), IHS-only records count as insured under cov_other.
    cov_other      = as.integer(NOW_MIL == 1 | NOW_CHAMPVA == 1 | NOW_VACARE == 1 | ihs_only),
    # Military only (TRICARE, CHAMPVA). Under 65 this alone roughly equals CBO's
    # whole "other" line, which suggests CBO does not count VA care; CBO does
    # not publish its definition, so both are reported.
    cov_other_military = as.integer(NOW_MIL == 1 | NOW_CHAMPVA == 1),
    uninsured      = as.integer(NOW_COV == 2 & !ihs_only)
  )]
  if (isTRUE(cbo_ihs_insured)) p[, cov_ihs_only := as.integer(ihs_only)]

  p[, n_sources := cov_esi + cov_nongroup + cov_medicaid + cov_medicare + cov_other]
  p[]
}

# Internal consistency: direct purchase splits into marketplace and off-marketplace,
# and coverage status agrees with the source flags. Counts of records that fail.
coverage_checks <- function(p) {
  data.table::data.table(
    check = c("direct purchase = marketplace or off-marketplace",
              "covered but no source flagged",
              "uninsured but a source flagged"),
    failures = c(p[, sum(cov_nongroup != pmax(cov_marketplace, cov_offmarket))],
                 p[uninsured == 0 & n_sources == 0, .N],
                 p[uninsured == 1 & n_sources > 0, .N])
  )
}
