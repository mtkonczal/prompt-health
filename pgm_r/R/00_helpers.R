# =============================================================================
# 00_helpers.R
# Small utilities shared by the PGM translation.
#
# The one thing to understand here is lag_year(). CBO's Stata code declares the
# data a time series (`tsset year`) and then uses the lag operator `L.x` (one
# year back) and `L6.x` (six years back). Stata's lag operator looks up the row
# whose year is exactly t - k, not simply "the previous row". lag_year() does
# the same thing by matching on year, so it stays correct even if rows are out
# of order or a year is missing.
# =============================================================================

# Value of x in year (t - k), matched by year rather than by row position.
lag_year <- function(x, year, k = 1) {
  x[match(year - k, year)]
}

# Stata's `replace level = L.level * growth if ...` is evaluated one row at a
# time, top to bottom, so each row sees the value the previous row was just
# given. That makes it a recursive build-up of levels. This helper reproduces
# that: wherever `fill_rows` is TRUE, level[t] = level[t-1] * factor[t].
# Rows must be sorted by year and consecutive.
fill_levels_recursively <- function(level, factor, fill_rows) {
  for (i in seq_along(level)) {
    if (fill_rows[i]) {
      level[i] <- if (i == 1) NA_real_ else level[i - 1] * factor[i]
    }
  }
  level
}

# Read one of CBO's CSVs quietly. Column types are guessed by readr.
read_cbo_csv <- function(path) {
  if (!file.exists(path)) stop("Missing input file: ", path, call. = FALSE)
  readr::read_csv(path, show_col_types = FALSE, progress = FALSE)
}

# Compare a data frame we built in R with the file CBO committed.
# Returns one row per shared numeric column with the largest absolute and
# relative differences. CBO's Stata code writes most CSVs in single ("float")
# precision, about 7 significant digits, so relative gaps near 1e-7 are
# rounding, not substance.
compare_frames <- function(mine, cbo, stage, key = "year") {
  shared <- intersect(names(mine), names(cbo))
  shared <- setdiff(shared, key)
  joined <- dplyr::inner_join(mine, cbo, by = key, suffix = c(".r", ".cbo"))
  purrr::map_dfr(shared, function(col) {
    a <- joined[[paste0(col, ".r")]]
    b <- joined[[paste0(col, ".cbo")]]
    both <- !is.na(a) & !is.na(b)
    tibble::tibble(
      stage = stage,
      column = col,
      n_compared = sum(both),
      n_missing_mismatch = sum(is.na(a) != is.na(b)),
      max_abs_diff = if (any(both)) max(abs(a[both] - b[both])) else NA_real_,
      max_rel_diff = if (any(both)) max(abs(a[both] - b[both]) / pmax(abs(b[both]), 1e-12)) else NA_real_
    )
  })
}
