# =============================================================================
# 05_tax_units.R
# Attach CBO's tax filing units to the base file.
#
# The tax units come from our R translation of CBO's CPS-tax-filing-units model
# (tax_units/), which reproduces CBO's published tables for tax years 2022-2024
# exactly. Here we run it on the same survey year and merge each person's tax
# unit onto the person file, plus a few tax-unit totals HISIM2 will need for
# MAGI and subsidy eligibility.
#
# Tax units and HIUs differ by design: an HIU is who could share a family health
# plan; a tax unit is who files together. Premium tax credits and Medicaid
# eligibility run on tax-unit income (MAGI), so HISIM2 needs both.
# =============================================================================

attach_tax_units <- function(p, raw_dir, survey_year, root) {
  env <- new.env()
  for (f in sort(list.files(file.path(root, "tax_units/R"), pattern = "\\.R$", full.names = TRUE))) {
    sys.source(f, envir = env)
  }
  tu <- env$build_tax_units(raw_dir, survey_year, verbose = FALSE)
  roster <- data.table::as.data.table(tu$roster)
  units  <- data.table::as.data.table(tu$units)

  # Tax-unit totals, joined back to members through the roster.
  unit_cols <- units[, .(h_seq, tax_unit_ID, dpndnt_return, tu_filing_status = filing_status,
                         tax_unit_size, n_depx, n_ctc, tu_gross_income = gross_income)]
  # Each person belongs to exactly one non-dependent return; dependents who file
  # their own return also appear on a duplicate dependent return, which we skip here.
  unit_cols <- unit_cols[dpndnt_return == "No"]

  # The unit file identifies a return by its head's person position (pppos),
  # which the roster carries as tax_unit_ID_pppos; taxunit_ID is a 1, 2, 3...
  # sequence within the household.
  r <- roster[, .(PH_SEQ = h_seq, PPPOS = pppos, taxunit_ID, tax_unit_ID_pppos,
                  status_on_tax_return = status_label, kinship_to_head = kinship_label,
                  files_dependent_return, married_tu = married)]
  r[unit_cols, `:=`(tu_filing_status = i.tu_filing_status, tax_unit_size = i.tax_unit_size,
                    n_depx = i.n_depx, n_ctc = i.n_ctc, tu_gross_income = i.tu_gross_income),
    on = .(PH_SEQ = h_seq, tax_unit_ID_pppos = tax_unit_ID)]

  n_before <- nrow(p)
  p <- merge(p, r, by = c("PH_SEQ", "PPPOS"), all.x = TRUE, sort = FALSE)
  stopifnot(nrow(p) == n_before)
  missing_tu <- p[is.na(taxunit_ID), .N]
  if (missing_tu > 0) stop(missing_tu, " people have no tax unit", call. = FALSE)
  missing_unit_totals <- p[is.na(tax_unit_size), .N]
  if (missing_unit_totals > 0) warning(missing_unit_totals, " people could not be matched to their tax unit's totals", call. = FALSE)

  # Global tax-unit id, comparable to hiu_id.
  p[, tu_id := PH_SEQ * 100 + taxunit_ID]
  data.table::setorder(p, PH_SEQ, A_LINENO)
  list(p = p, units = units)
}

# How tax units and HIUs line up: share of HIUs whose members all file on one
# return, and share of tax units split across HIUs.
tax_unit_hiu_crosswalk <- function(p) {
  hiu_side <- p[, .(n_tu = data.table::uniqueN(tu_id), wgt = wgt[1]), by = hiu_id]
  tu_side  <- p[, .(n_hiu = data.table::uniqueN(hiu_id), wgt = wgt[1]), by = tu_id]
  data.table::data.table(
    measure = c("HIUs whose members are all in one tax unit",
                "Tax units whose members are all in one HIU",
                "People in an HIU that spans 2+ tax units"),
    share = c(hiu_side[, weighted.mean(n_tu == 1, wgt)],
              tu_side[, weighted.mean(n_hiu == 1, wgt)],
              p[hiu_id %in% hiu_side[n_tu > 1, hiu_id], sum(wgt)] / sum(p$wgt))
  )
}
