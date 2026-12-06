# =============================================================================
# 5_validate_vs_cbo.R   (not a CBO module: compares our outputs to CBO's)
#
# For tax years with a CBO output in references/.../CPS-tax-filing-units/outputs:
#  * Kinship table: row by row, in CBO's row order. Keys (pass, married,
#    status, kinship) must match, survey_obs_count must match EXACTLY, and
#    population_in_mln, rounded as CBO rounds it (Stata round(x, 0.001)), must
#    equal CBO's exported value (CBO exports the rounded double, e.g.
#    .5630000000000001; we allow 1e-9 for float representation only).
#  * Income crosswalk: every cell must match exactly (rounded $ millions), and
#    blank cells must be blank in both.
# Returns a long data.table of every comparison with a `match` column.
# =============================================================================

validate_vs_cbo <- function(res, cbo_dir) {
  yr <- res$cfg$year
  out <- list()

  # ---- kinship table -----------------------------------------------------------
  f_kin <- file.path(cbo_dir, sprintf("Kinships_in_Tax_Units_CPS_CY_%d.csv", yr))
  if (!file.exists(f_kin)) return(NULL)
  cbo <- data.table::fread(f_kin, colClasses = list(character = c("pass", "married", "status_on_tax_return", "kinship_to_head")))
  ours <- res$kin_tab
  n <- max(nrow(cbo), nrow(ours))
  pad <- function(x, n) { length(x) <- n; x }
  kin <- data.table::data.table(
    year = yr, table = "kinships", row = seq_len(n),
    pass = pad(cbo$pass, n), married = pad(cbo$married, n),
    status_on_tax_return = pad(cbo$status_on_tax_return, n), kinship_to_head = pad(cbo$kinship_to_head, n),
    dependents_ours = pad(ours$dependents, n),
    key_ours = pad(paste(ours$pass, ours$married, ours$status_on_tax_return, ours$kinship_to_head, sep = "|"), n),
    obs_cbo = pad(cbo$survey_obs_count, n), obs_ours = pad(ours$survey_obs_count, n),
    pop_cbo = pad(cbo$population_in_mln, n), pop_ours = pad(ours$population_in_mln_unrounded, n))
  kin[, key_cbo := paste(pass, married, status_on_tax_return, kinship_to_head, sep = "|")]
  kin[, key_match := !is.na(key_ours) & key_cbo == key_ours]
  kin[, obs_match := !is.na(obs_cbo) & !is.na(obs_ours) & obs_cbo == obs_ours]
  # Round ours exactly as CBO does (Stata round(x, 0.001)) and require equality.
  kin[, pop_ours_rounded := st_round(pop_ours, 0.001)]
  kin[, pop_diff := pop_ours_rounded - pop_cbo]
  kin[, pop_match := !is.na(pop_diff) & abs(pop_diff) < 1e-9]
  kin[, match := key_match & obs_match & pop_match]
  out$kin <- kin

  # ---- income crosswalk --------------------------------------------------------------
  f_cw <- file.path(cbo_dir, sprintf("CPS_CBO_Incomes_Crosswalk_CY_%d.csv", yr))
  if (!is.null(res$crosswalk) && file.exists(f_cw)) {
    cbo_cw <- data.table::fread(f_cw)
    ours_cw <- data.table::copy(res$crosswalk)
    cols <- setdiff(union(names(cbo_cw), names(ours_cw)), "CBO_x_CPS")
    for (v in setdiff(cols, names(cbo_cw))) cbo_cw[, (v) := NA_real_]
    for (v in setdiff(cols, names(ours_cw))) ours_cw[, (v) := NA_real_]
    rows <- union(cbo_cw$CBO_x_CPS, ours_cw$CBO_x_CPS)
    lc <- data.table::melt(cbo_cw, id.vars = "CBO_x_CPS", measure.vars = cols, variable.name = "cps_item",
                           value.name = "cbo", variable.factor = FALSE)
    lo <- data.table::melt(ours_cw, id.vars = "CBO_x_CPS", measure.vars = cols, variable.name = "cps_item",
                           value.name = "ours", variable.factor = FALSE)
    lc[, cbo := as.numeric(cbo)]; lo[, ours := as.numeric(ours)]
    cw <- merge(lc, lo, by = c("CBO_x_CPS", "cps_item"), all = TRUE)
    cw <- cw[!(is.na(cbo) & is.na(ours))]
    cw[, row_order := match(CBO_x_CPS, rows)]
    data.table::setorder(cw, row_order, cps_item)
    cw[, match := (is.na(cbo) & is.na(ours)) | (!is.na(cbo) & !is.na(ours) & cbo == ours)]
    cw[, row_order_ok := identical(cbo_cw$CBO_x_CPS, ours_cw$CBO_x_CPS)]
    out$cw <- cw[, list(year = yr, table = "crosswalk", CBO_x_CPS, cps_item, cbo, ours, match, row_order_ok)]
  }
  out
}

# Flatten the per-year results into one CSV-ready table.
validation_long <- function(vals) {
  kin <- data.table::rbindlist(lapply(vals, function(v) v$kin), fill = TRUE)
  cw  <- data.table::rbindlist(lapply(vals, function(v) v$cw), fill = TRUE)
  a <- kin[, list(year, table, row, pass, married, status_on_tax_return, kinship_to_head,
                  dependents = dependents_ours, cbo_value = obs_cbo, our_value = obs_ours,
                  cbo_pop_mln = pop_cbo, our_pop_mln = pop_ours_rounded, our_pop_mln_unrounded = pop_ours,
                  pop_diff, key_match, match)]
  b <- cw[, list(year, table, row = NA_integer_, pass = NA_character_, married = NA_character_,
                 status_on_tax_return = CBO_x_CPS, kinship_to_head = cps_item, dependents = NA_character_,
                 cbo_value = cbo, our_value = ours, cbo_pop_mln = NA_real_, our_pop_mln = NA_real_,
                 pop_diff = NA_real_, key_match = row_order_ok, match)]
  data.table::rbindlist(list(a, b), fill = TRUE)
}
