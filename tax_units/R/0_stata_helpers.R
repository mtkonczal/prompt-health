# =============================================================================
# 0_stata_helpers.R
# Small helpers that reproduce Stata semantics the CBO code relies on.
#
# Why this file exists: several Stata idioms behave differently from their
# obvious R translations, and the differences change who ends up in which tax
# unit. Every place the translation leans on one of these, it calls a helper
# here so the Stata rule is explicit.
#
#  * egen max()/min() over a group IGNORE missing values and return missing
#    only when every value in the group is missing. R's max() returns NA (or
#    -Inf with na.rm = TRUE). egen_max()/egen_min() reproduce Stata.
#  * egen total()/sum() treat missing as 0. egen_total() does the same.
#  * In Stata a missing number compares as larger than every number, so
#    `x > 5` is TRUE when x is missing and `x == y` is FALSE unless both are
#    missing. R propagates NA. st_gt()/st_eq()/... reproduce Stata.
#  * Stata's max(a, b) / min(a, b) FUNCTIONS (not egen) ignore missing
#    arguments; pmax/pmin with na.rm = TRUE do the same.
#  * round(x, y) in Stata is y * floor(x / y + 0.5).
# =============================================================================

# Integer group id for one or more grouping vectors (Stata's `bysort a b:`).
grp_id <- function(...) {
  x <- data.table::data.table(...)
  x[, .g := .GRP, by = names(x)]$.g
}

# Stata `bysort g: egen v = max(values)`: max over non-missing values in the
# group, missing (NA) if all are missing. Returns a double vector aligned to g.
egen_max <- function(values, g) {
  dt <- data.table::data.table(g = g, v = as.numeric(values))
  r <- suppressWarnings(dt[, list(m = max(v, na.rm = TRUE)), by = g])
  m <- r$m[match(g, r$g)]
  m[is.infinite(m)] <- NA_real_
  m
}

# Stata `bysort g: egen v = min(values)`.
egen_min <- function(values, g) {
  dt <- data.table::data.table(g = g, v = as.numeric(values))
  r <- suppressWarnings(dt[, list(m = min(v, na.rm = TRUE)), by = g])
  m <- r$m[match(g, r$g)]
  m[is.infinite(m)] <- NA_real_
  m
}

# Stata `bysort g: egen v = total(values)` (alias sum()): missing counts as 0.
egen_total <- function(values, g) {
  dt <- data.table::data.table(g = g, v = as.numeric(values))
  r <- dt[, list(s = sum(v, na.rm = TRUE)), by = g]
  r$s[match(g, r$g)]
}

# Stata cond(test, a, .): a where test is TRUE, missing otherwise.
cond_na <- function(test, a) data.table::fifelse(test, as.numeric(a), NA_real_)

# Stata comparison operators with missing = +infinity.
st_num <- function(x) { x <- as.numeric(x); x[is.na(x)] <- Inf; x }
st_gt  <- function(x, y) st_num(x) >  st_num(y)
st_ge  <- function(x, y) st_num(x) >= st_num(y)
st_lt  <- function(x, y) st_num(x) <  st_num(y)
st_le  <- function(x, y) st_num(x) <= st_num(y)
st_eq  <- function(x, y) st_num(x) == st_num(y)   # . == . is TRUE in Stata
st_ne  <- function(x, y) st_num(x) != st_num(y)

# Stata round(x, y) = y * floor(x / y + 0.5)  (halves round up).
st_round <- function(x, y = 1) y * floor(x / y + 0.5)

# Fail loudly, like Stata's `assert`. `cond` must be all TRUE (NA counts as a
# failure, which is stricter than Stata only where Stata would compare with
# missing; every call site below has no missing values in the tested vars).
st_assert <- function(cond, msg) {
  bad <- which(is.na(cond) | !cond)
  if (length(bad) > 0) {
    stop(sprintf("ASSERTION FAILED (%d obs): %s", length(bad), msg), call. = FALSE)
  }
  invisible(TRUE)
}

# One-line diagnostic printer used across modules.
diag_msg <- function(...) cat(sprintf(...), "\n", sep = "")
