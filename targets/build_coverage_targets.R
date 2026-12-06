#!/usr/bin/env Rscript
# =============================================================================
# targets/build_coverage_targets.R
#
# Builds a tidy dataset of CBO's published health insurance COVERAGE projections
# (numbers of people, plus uninsured/insured rates where published) from every
# "Federal Subsidies for Health Insurance" edition in references/baselines/.
#
# Run from the project root:
#   Rscript targets/build_coverage_targets.R
#
# Outputs (all in targets/):
#   coverage_targets_long.csv  one row per edition x vintage x source table x
#                              age group x period x CBO line
#   checks.csv                 adding-up and cross-source consistency checks
#
# Sources and judgment calls (details in targets/README.md):
#   * Workbooks are used whenever they contain the annual coverage table
#     (2022 Tables A-1/A-3; July 2026 Table A-2). For 2017, 2018, 2019, 2020
#     and 2023 the workbooks only carry snapshot figures, so the annual table
#     is parsed from the PDF report with `pdftotext -layout` (the same route
#     the brief allowed for the 2016 PDF). Workbook figures are kept as
#     supplementary rows and cross-checked against the PDF tables.
#   * Nothing is interpolated. The only computed values are (a) the 2022
#     Figure 7 uninsured rate, which CBO stored as a fraction and we multiply
#     by 100, and (b) under-65 rows for July 2026 built by summing CBO's
#     published "Age 18 or younger" and "Ages 19 to 64" cells. Both are
#     flagged (derived = TRUE or a note) and (b) is never the only copy.
#   * `preferred` marks one row per edition x vintage x age group x period x
#     harmonized category: the most precise source, ties going to the main
#     annual table.
# Requires: dplyr, tidyr, stringr, purrr, readr, tibble, readxl; pdftotext.
# =============================================================================

options(warn = 1, width = 220)

base_dir <- file.path("references", "baselines")
out_dir  <- "targets"
if (!dir.exists(base_dir)) {
  stop("Cannot find references/baselines. Run from the project root: ",
       "Rscript targets/build_coverage_targets.R")
}
if (!dir.exists(out_dir)) dir.create(out_dir)
if (Sys.which("pdftotext") == "") stop("pdftotext (poppler) is required but not on PATH.")

run_stamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
cat("== build_coverage_targets.R  run at", run_stamp, "\n")

# -----------------------------------------------------------------------------
# Edition metadata
# -----------------------------------------------------------------------------
# model: CBO introduced HISIM2 with the May 2019 edition (pub 55085).
# edition_date: month of publication on the report cover. The 62380 file is
#   named 2026-02 because it presents the February 2026 baseline, but the
#   presentation itself is dated May 11, 2026.
editions <- tibble::tribble(
  ~edition_pub, ~edition_date, ~model,   ~edition_title,
  51385L,       "2016-03",     "HISIM",  "Federal Subsidies for Health Insurance Coverage for People Under Age 65: 2016 to 2026",
  53091L,       "2017-09",     "HISIM",  "Federal Subsidies for Health Insurance Coverage for People Under Age 65: 2017 to 2027",
  53826L,       "2018-05",     "HISIM",  "Federal Subsidies for Health Insurance Coverage for People Under Age 65: 2018 to 2028",
  55085L,       "2019-05",     "HISIM2", "Federal Subsidies for Health Insurance Coverage for People Under Age 65: 2019 to 2029",
  56571L,       "2020-09",     "HISIM2", "Federal Subsidies for Health Insurance Coverage for People Under Age 65: 2020 to 2030",
  57962L,       "2022-06",     "HISIM2", "Federal Subsidies for Health Insurance Coverage for People Under 65: 2022 to 2032",
  59273L,       "2023-09",     "HISIM2", "Federal Subsidies for Health Insurance: 2023 to 2033",
  62380L,       "2026-05",     "HISIM2", "CBO's Baseline Projections of Federal Subsidies for Health Insurance (presentation)",
  62539L,       "2026-07",     "HISIM2", "Federal Subsidies for Health Insurance, 2026 to 2036"
)

f_pdf <- function(x) file.path(base_dir, x)
f_xls <- function(x) file.path(base_dir, x)

# -----------------------------------------------------------------------------
# Generic helpers
# -----------------------------------------------------------------------------
parse_num <- function(x) {
  x <- stringr::str_remove_all(x, "[_,\\s]")
  x[x %in% c("", "*", "NA")] <- NA_character_
  suppressWarnings(as.numeric(x))
}

# Decimal places actually used once binary float noise is removed
# (Excel stores 155.3 as 155.30000000000001).
n_decimals <- function(x) {
  x <- x[!is.na(x)]
  if (!length(x)) return(NA_integer_)
  s <- formatC(round(x, 6), format = "f", digits = 6, drop0trailing = TRUE)
  max(nchar(stringr::str_remove(s, "^[^.]*\\.?")))
}

# Labels that pdftotext glues a superscript footnote letter onto
# ("Medicared", "Uninsuredf", "Medicaid and CHIPa").
known_labels <- c(
  "Medicare", "Uninsured", "Uninsured people", "Other Coverage", "Other coverage",
  "Medicaid and CHIP", "Basic Health Program", "Coverage through the Basic Health Program",
  "Employment-Based Coverage", "Employment-based coverage", "Nongroup Coverage",
  "Nongroup coverage", "Nongroup coverage purchased through marketplaces",
  "Purchased through marketplaces", "People with multiple sources of coverage"
)
clean_label <- function(x) {
  x <- stringr::str_replace_all(x, "[ ​  ]", " ")
  x <- stringr::str_squish(x)
  x <- stringr::str_remove(x, "\\s+[a-i]$")         # "Medicaid and CHIP d"
  strip1 <- stringr::str_sub(x, 1, -2)
  ifelse(!(x %in% known_labels) & strip1 %in% known_labels, strip1, x)
}

# Top-level lines of CBO's coverage tables: they close any open section, so a
# line like "Medicare" printed after the BHP line is not attributed to the
# "Nongroup Coverage and the Basic Health Program" block.
top_level_re <- stringr::regex(paste0(
  "^(total population|insured( people)?$|uninsured|employment-based coverage|",
  "medicare$|other( coverage)?$|number of insured people|people with multiple|",
  "share of the population|basic health program$|medicaid and chip$)"),
  ignore_case = TRUE)

# Assign each value line the nearest enclosing CBO header line (informational,
# and used to disambiguate "Subtotal"/"Subsidized"/"Unsubsidized").
assign_parents <- function(labels, has_values) {
  lvl1 <- NA_character_; lvl2 <- NA_character_
  parent <- rep(NA_character_, length(labels))
  for (i in seq_along(labels)) {
    lab <- labels[i]
    if (!has_values[i]) {
      if (stringr::str_detect(lab, stringr::regex("marketplaces|percentage of the population", ignore_case = TRUE))) {
        lvl2 <- lab
      } else {
        lvl1 <- lab; lvl2 <- NA_character_
      }
      next
    }
    if (stringr::str_detect(lab, top_level_re)) {
      lvl1 <- NA_character_; lvl2 <- NA_character_
      next
    }
    parent[i] <- dplyr::coalesce(lvl2, lvl1)
    if (stringr::str_detect(lab, "^Subtotal") && !is.na(lvl2)) {
      lvl2 <- NA_character_
    } else if (lab == "Subtotal") {
      lvl1 <- NA_character_
    }
  }
  parent
}

# Header cell -> period. One year = calendar year; two years = multi-year average.
parse_period <- function(h) {
  yrs <- stringr::str_extract_all(h, "(19|20)[0-9]{2}")
  purrr::map_dfr(seq_along(h), function(i) {
    y <- as.integer(yrs[[i]])
    if (length(y) == 1) {
      tibble::tibble(period = as.character(y), year = y, period_header = h[i])
    } else if (length(y) == 2) {
      tibble::tibble(period = paste0(y[1], "-", y[2], " average"), year = NA_integer_, period_header = h[i])
    } else {
      stop("Cannot parse period header: ", h[i])
    }
  })
}

read_raw_sheet <- function(path, sheet) {
  if (!file.exists(path)) stop("Missing workbook: ", path)
  d <- suppressMessages(readxl::read_excel(path, sheet = sheet, col_names = FALSE,
                                           col_types = "text", .name_repair = "minimal"))
  names(d) <- paste0("V", seq_len(ncol(d)))
  d
}

is_end_row <- function(x) {
  !is.na(x) & stringr::str_detect(x, "^(Back to Table of Contents|Sources?:|Data source|Note|\\* )")
}

# --- Reader 1: workbook table with categories in rows and periods in columns --
# header_row is given explicitly and asserted (fail loudly if CBO reshuffles).
# age_header_re: rows matching it set the age group for the rows below
# (2023 Figure 3 stacks All Ages / Under Age 65 / Age 65 and Older blocks).
read_xlsx_wide <- function(path, sheet, header_row, value_cols = NULL,
                           age_header_re = NULL, default_age = NA_character_) {
  d <- read_raw_sheet(path, sheet)
  hdr <- unlist(d[header_row, ])
  if (is.null(value_cols)) value_cols <- which(!is.na(hdr) & stringr::str_detect(hdr, "(19|20)[0-9]{2}"))
  if (!length(value_cols) || any(!stringr::str_detect(hdr[value_cols], "(19|20)[0-9]{2}"))) {
    stop(basename(path), " [", sheet, "]: header row ", header_row, " does not hold years in cols ",
         paste(value_cols, collapse = ","))
  }
  periods <- parse_period(hdr[value_cols])
  body <- d[(header_row + 1):nrow(d), ]
  stop_at <- which(is_end_row(body$V1))[1]
  if (!is.na(stop_at)) body <- body[seq_len(stop_at - 1), ]
  body <- body[!is.na(body$V1), ]
  labels <- clean_label(body$V1)
  vals <- as.matrix(body[, value_cols, drop = FALSE])
  has_values <- rowSums(!is.na(vals)) > 0
  # age-group header rows
  age <- rep(default_age, length(labels))
  if (!is.null(age_header_re)) {
    cur <- default_age
    for (i in seq_along(labels)) {
      if (!has_values[i] && stringr::str_detect(labels[i], age_header_re)) cur <- age_from_label(labels[i])
      age[i] <- cur
    }
  }
  parent <- assign_parents(labels, has_values)
  parent[!is.na(parent) & stringr::str_detect(parent, age_header_re %||% "^$")] <- NA_character_
  out <- purrr::map_dfr(which(has_values), function(i) {
    tibble::tibble(category_cbo = labels[i], category_cbo_parent = parent[i], age_group = age[i],
                   period = periods$period, year = periods$year, period_header = periods$period_header,
                   value = parse_num(vals[i, ]))
  })
  out$precision <- n_decimals(out$value)
  out
}
`%||%` <- function(a, b) if (is.null(a)) b else a

age_from_label <- function(x) {
  x <- stringr::str_to_lower(x)
  dplyr::case_when(
    stringr::str_detect(x, "all ages") ~ "all_ages",
    stringr::str_detect(x, "under age 65|younger than 65") ~ "under_65",
    stringr::str_detect(x, "65 (and|or) older") ~ "age_65_plus",
    stringr::str_detect(x, "18 or younger") ~ "age_0_18",
    stringr::str_detect(x, "19 to 64") ~ "age_19_64",
    TRUE ~ NA_character_
  )
}

# --- Reader 2: single-year snapshot figure (2017/2018 Figure 1) ---------------
read_xlsx_snapshot <- function(path, sheet, year, first_row, last_row) {
  d <- read_raw_sheet(path, sheet)[first_row:last_row, ]
  v <- apply(d[, -1, drop = FALSE], 1, function(r) { r <- r[!is.na(r)]; if (length(r) == 1) r else NA })
  out <- tibble::tibble(category_cbo = clean_label(d$V1), category_cbo_parent = NA_character_,
                        age_group = "under_65", period = as.character(year), year = as.integer(year),
                        period_header = NA_character_, value = parse_num(v))
  if (any(is.na(out$value))) stop(basename(path), " [", sheet, "]: unexpected blank/multiple values")
  out$precision <- n_decimals(out$value)
  out
}

# --- Reader 3: vertical year/value list (one series per sheet) ----------------
read_xlsx_vertical <- function(path, sheet, category_cbo, age_group) {
  d <- read_raw_sheet(path, sheet)
  keep <- !is.na(d$V1) & stringr::str_detect(d$V1, "^(19|20)[0-9]{2}$") & !is.na(d$V2)
  if (!any(keep)) stop(basename(path), " [", sheet, "]: no year rows found")
  out <- tibble::tibble(category_cbo = category_cbo, category_cbo_parent = NA_character_,
                        age_group = age_group, period = d$V1[keep], year = as.integer(d$V1[keep]),
                        period_header = NA_character_, value = parse_num(d$V2[keep]))
  out$precision <- n_decimals(out$value)
  out
}

# --- Reader 4: "comparison" figures whose rows are projection vintages --------
# (2020 Figures 10-13: "March 2020" and "September 2020" rows). Only the first
# block (enrollment) is read; the subsidy-dollar block below it is ignored.
read_xlsx_vintage_rows <- function(path, sheet, header_row, category_cbo) {
  d <- read_raw_sheet(path, sheet)
  hdr <- unlist(d[header_row, ])
  cols <- which(!is.na(hdr) & stringr::str_detect(hdr, "^(19|20)[0-9]{2}$"))
  if (length(cols) < 5) stop(basename(path), " [", sheet, "]: header row ", header_row, " lacks years")
  if (!is.na(hdr[1]) && !stringr::str_detect(hdr[1], "Enrollment")) {
    stop(basename(path), " [", sheet, "]: first block is not enrollment: ", hdr[1])
  }
  i <- header_row + 1; rows <- integer(0)
  while (i <= nrow(d) && !is.na(d$V1[i])) { rows <- c(rows, i); i <- i + 1 }
  out <- purrr::map_dfr(rows, function(r) {
    tibble::tibble(projection_vintage = d$V1[r], category_cbo = category_cbo,
                   category_cbo_parent = NA_character_, age_group = "under_65",
                   period = hdr[cols], year = as.integer(hdr[cols]), period_header = hdr[cols],
                   value = parse_num(unlist(d[r, cols])))
  })
  out$precision <- n_decimals(out$value)
  out
}

# --- Reader 5: July 2026 Figure 7 (year blocks; age groups in columns) --------
read_xlsx_age_columns <- function(path, sheet) {
  d <- read_raw_sheet(path, sheet)
  year_rows <- which(!is.na(d$V1) & stringr::str_detect(d$V1, "^(19|20)[0-9]{2}$") & is.na(d$V2))
  if (!length(year_rows)) stop(basename(path), " [", sheet, "]: no year block rows")
  purrr::map_dfr(year_rows, function(yr) {
    hdr <- unlist(d[yr + 1, ])
    cols <- which(!is.na(hdr))
    ages <- age_from_label(hdr[cols])
    if (any(is.na(ages))) stop("Unrecognized age header in ", sheet, ": ", paste(hdr[cols], collapse = " | "))
    i <- yr + 2; rows <- integer(0)
    while (i <= nrow(d) && !is.na(d$V1[i]) && !is_end_row(d$V1[i])) { rows <- c(rows, i); i <- i + 1 }
    purrr::map_dfr(rows, function(r) {
      tibble::tibble(category_cbo = clean_label(d$V1[r]), category_cbo_parent = NA_character_,
                     age_group = ages, period = d$V1[yr], year = as.integer(d$V1[yr]),
                     period_header = d$V1[yr], value = parse_num(unlist(d[r, cols])))
    })
  }) |> dplyr::mutate(precision = n_decimals(value))
}

# --- Reader 6: Feb 2026 presentation Table 2 (2026-2036 averages) -------------
read_xlsx_average_table <- function(path, sheet, header_row) {
  d <- read_raw_sheet(path, sheet)
  hdr <- unlist(d[header_row, ])
  if (!identical(unname(hdr[2]), "Number of enrollees (millions)")) stop(sheet, ": unexpected header ", hdr[2])
  body <- d[(header_row + 1):nrow(d), ]
  body <- body[seq_len(which(is_end_row(body$V1) | is.na(body$V1))[1] - 1), ]
  enrol <- tibble::tibble(category_cbo = clean_label(body$V1), value = parse_num(body$V2), unit_hint = "count")
  # Only the uninsured share is kept from the "Share of the population" column:
  # it is CBO's uninsured rate. The other shares are not coverage targets we use.
  share <- tibble::tibble(category_cbo = paste0(clean_label(body$V1), " (share of the population, percent)"),
                          value = parse_num(body$V3), unit_hint = "percent") |>
    dplyr::filter(stringr::str_detect(category_cbo, "^Uninsured"))
  dplyr::bind_rows(enrol, share) |>
    dplyr::mutate(category_cbo_parent = NA_character_, age_group = "all_ages",
                  period = "2026-2036 average", year = NA_integer_,
                  period_header = "Average annual enrollment, calendar years 2026 to 2036",
                  precision = n_decimals(value))
}

# --- Reader 7: annual table parsed from the PDF report ------------------------
# table_re matches the "Table X ." line; title_re must match one of the next
# few lines, so we never grab a similarly numbered table by accident.
read_pdf_table <- function(path, table_re, title_re) {
  if (!file.exists(path)) stop("Missing PDF: ", path)
  lines <- system2("pdftotext", c("-layout", shQuote(path), "-"), stdout = TRUE, stderr = FALSE)
  hits <- grep(table_re, lines)
  hits <- hits[vapply(hits, function(i) any(grepl(title_re, lines[(i + 1):min(i + 4, length(lines))])), logical(1))]
  if (length(hits) != 1) stop(basename(path), ": expected exactly one table matching ", table_re,
                              " / ", title_re, "; found ", length(hits))
  start <- hits
  end <- start + grep("^\\s*(Sources?|Data source):", lines[start:length(lines)])[1] - 2
  if (is.na(end)) stop(basename(path), ": could not find the Sources line closing the table")
  body <- stringr::str_squish(lines[start:end])
  toks <- stringr::str_split(body, " ")
  is_num <- function(t) stringr::str_detect(t, "^_*-?[0-9]+(\\.[0-9]+)?$")
  is_yr  <- function(t) stringr::str_detect(t, "^(19|20)[0-9]{2}[a-z]?$")
  hdr_i <- which(vapply(toks, function(t) sum(is_yr(t)) >= 5, logical(1)))[1]
  if (is.na(hdr_i)) stop(basename(path), ": no year header line in table")
  years <- as.integer(stringr::str_sub(toks[[hdr_i]][is_yr(toks[[hdr_i]])], 1, 4))
  n <- length(years)
  recs <- list(); pending <- NULL
  for (i in (hdr_i + 1):length(toks)) {
    t <- toks[[i]]
    if (length(t) == 0 || identical(t, "")) next
    k <- 0; while (k < length(t) && is_num(t[length(t) - k])) k <- k + 1
    if (k < n) {
      lab <- paste(t, collapse = " ")
      if (stringr::str_detect(lab, "^[a-z]$")) next                    # lone superscript
      if (!is.null(pending)) { lab <- paste(pending, lab); pending <- NULL }
      # two-line labels in the 2023 table ("... Medicare Part A or" / "Part B Only")
      if (stringr::str_detect(lab, "\\b(or|and|of|the|with|Is)$")) { pending <- lab; next }
      if (k > 0) message("   [pdf] treating partly numeric line as header: ", lab)
      recs[[length(recs) + 1]] <- list(label = clean_label(lab), values = rep(NA_character_, n), hv = FALSE)
      next
    }
    vals <- t[(length(t) - n + 1):length(t)]
    lab <- paste(t[seq_len(length(t) - n)], collapse = " ")
    if (!is.null(pending)) { lab <- paste(pending, lab); pending <- NULL }
    if (lab == "") stop(basename(path), ": numeric line without label at table line ", i)
    recs[[length(recs) + 1]] <- list(label = clean_label(lab), values = vals, hv = TRUE)
  }
  labels <- vapply(recs, `[[`, "", "label")
  hv <- vapply(recs, `[[`, TRUE, "hv")
  parent <- assign_parents(labels, hv)
  out <- purrr::map_dfr(which(hv), function(j) {
    tibble::tibble(category_cbo = labels[j], category_cbo_parent = parent[j], age_group = NA_character_,
                   period = as.character(years), year = years, period_header = as.character(years),
                   value = parse_num(recs[[j]]$values))
  })
  out$precision <- max(vapply(recs[hv], function(r) n_decimals(parse_num(r$values)), 1L))
  out
}

# -----------------------------------------------------------------------------
# Harmonized category map (label + parent + age group -> category)
# -----------------------------------------------------------------------------
map_category <- function(label, parent, age_group) {
  l <- stringr::str_to_lower(stringr::str_squish(label))
  p <- stringr::str_to_lower(dplyr::coalesce(parent, ""))
  dplyr::case_when(
    stringr::str_detect(l, "^total population") ~ "population_total",
    l %in% c("insured", "insured people", "number of insured people") ~ "insured_total",
    l %in% c("uninsured", "uninsured people") ~ "uninsured",
    stringr::str_detect(l, "^uninsured \\(millions of people\\)") ~ "uninsured",
    stringr::str_detect(l, "^uninsured rate|share of the population that is uninsured|^uninsured \\(share of the population") ~ "uninsured_rate",
    stringr::str_detect(l, "^percentage of the (total )?population (who|that) (are|is) uninsured") ~ "uninsured_rate",
    l == "employment-based coverage" ~ "employment_based",
    l %in% c("medicaid and chip", "total, medicaid and chip") ~ "medicaid_chip",
    l == "subtotal" & stringr::str_detect(p, "medicaid") ~ "medicaid_chip",
    stringr::str_detect(l, "blind and disabled") ~ "medicaid_blind_disabled",
    l %in% c("children", "children in medicaid") ~ "medicaid_children",
    stringr::str_detect(l, "^(adults )?made eligible for medicaid by the aca") ~ "medicaid_aca_expansion_adults",
    stringr::str_detect(l, "^adults otherwise eligible for medicaid") ~ "medicaid_other_adults",
    stringr::str_detect(l, "^otherwise eligible for medicaid") ~ "medicaid_otherwise_eligible_all",
    l == "chip" ~ "chip",
    stringr::str_detect(l, "(people|adults) age 65 or older in medicaid") ~ "medicaid_age65plus",
    stringr::str_detect(l, "^(sub)?total, nongroup coverage") ~ "nongroup_total",
    l == "subsidized" & stringr::str_detect(p, "marketplace") ~ "marketplace_subsidized",
    l == "unsubsidized" & stringr::str_detect(p, "marketplace") ~ "marketplace_unsubsidized",
    l == "subtotal" & stringr::str_detect(p, "marketplace") ~ "marketplace_total",
    stringr::str_detect(l, "^subtotal, purchased through (aca )?marketplaces") ~ "marketplace_total",
    stringr::str_detect(l, "purchased outside (aca )?marketplaces") ~ "nongroup_outside_marketplace",
    stringr::str_detect(l, "^subsidized (nongroup coverage|enrollment).*basic health program") ~ "marketplace_subsidized_and_bhp",
    stringr::str_detect(l, "^nongroup coverage and (the )?basic health program$") ~ "nongroup_and_bhp",
    stringr::str_detect(l, "^(coverage through the )?basic health program$") ~ "basic_health_program",
    l == "medicare" & age_group == "under_65" ~ "medicare_under65",
    l == "medicare" ~ "medicare",
    l %in% c("other", "other coverage") ~ "other",
    stringr::str_detect(l, "multiple sources of coverage") ~ "multiple_coverage_adjustment",
    stringr::str_detect(l, "uninsured people with medicare part a or part b only") ~ "uninsured_medicare_ab_only",
    stringr::str_detect(l, "^including all u\\.s\\. residents") ~ "insured_rate",
    stringr::str_detect(l, "^excluding (unauthorized immigrants|noncitizens not lawfully present)") ~ "insured_rate_excl_not_lawfully_present",
    TRUE ~ NA_character_
  )
}
rate_categories <- c("uninsured_rate", "insured_rate", "insured_rate_excl_not_lawfully_present")

# -----------------------------------------------------------------------------
# Extraction, edition by edition
# -----------------------------------------------------------------------------
# tag() attaches source metadata. role: "main_table" = the edition's annual
# coverage table; "supplementary" = figure data; "derived" = computed here.
tag <- function(df, edition_pub, source_file, source_sheet, source_table, role,
                projection_vintage, age_group = NULL, universe, multiple_coverage_treatment,
                stated_multiple_coverage = NA_character_, notes = NA_character_) {
  if (!is.null(age_group)) df$age_group <- dplyr::coalesce(df$age_group, age_group)
  if (!"projection_vintage" %in% names(df)) df$projection_vintage <- projection_vintage
  df |>
    dplyr::mutate(edition_pub = edition_pub, source_file = source_file, source_sheet = source_sheet,
                  source_table = source_table, source_role = role, population_universe = universe,
                  multiple_coverage_treatment = multiple_coverage_treatment,
                  stated_multiple_coverage = stated_multiple_coverage, table_notes = notes)
}

U_CNI  <- "Civilian noninstitutionalized population under age 65 (50 states + DC)"
U_SSA  <- "Social Security area population (all ages; includes institutionalized, territories, citizens abroad)"
MC_NONE  <- "Components double-count people with more than one source; no adjustment row published (CBO gives only a range in the table note)"
MC_ROW   <- "Components double-count people with more than one source; CBO publishes a 'People With Multiple Sources of Coverage' row (insured = components - that row)"
MC_ROW26 <- "No primary-source assignment; CBO publishes a multiple-coverage addendum = sum of sources + uninsured - total population"
MC_FIG   <- "Snapshot figure; components double-count people with multiple sources and no adjustment is shown"

pieces <- list()

# ---- 2016 (pub 51385), HISIM, PDF only ---------------------------------------
pdf16 <- "2016_51385_federal_subsidies_2016-2026.pdf"
pieces$t16 <- read_pdf_table(f_pdf(pdf16), "^\\s*Table 1\\s*\\.\\s*$", "Health Insurance Coverage for People Under Age 65") |>
  tag(51385L, pdf16, NA, "Table 1. Health Insurance Coverage for People Under Age 65", "main_table",
      "March 2016", "under_65", U_CNI, MC_NONE, "12 million to 14 million (5-6% of insured)",
      "No Excel workbook for this edition; parsed with pdftotext -layout. Whole millions.")

# ---- 2017 (pub 53091), HISIM -------------------------------------------------
pdf17 <- "2017-09_53091_federal_subsidies_2017-2027.pdf"
xls17 <- "2017-09_53091_federal_subsidies_2017-2027_data.xlsx"
pieces$t17 <- read_pdf_table(f_pdf(pdf17), "^\\s*Table 1\\s*\\.\\s*$", "Health Insurance Coverage for People Under Age 65") |>
  tag(53091L, pdf17, NA, "Table 1. Health Insurance Coverage for People Under Age 65", "main_table",
      "September 2017", "under_65", U_CNI, MC_NONE, "10 million to 11 million in most years (4% of insured)",
      "Workbook has no annual table; parsed from PDF with pdftotext -layout. Whole millions.")
pieces$f17 <- read_xlsx_snapshot(f_xls(xls17), "Figure 1", 2017, 9, 14) |>
  tag(53091L, xls17, "Figure 1", "Figure 1. Health Insurance Coverage in 2017 for People Under Age 65", "supplementary",
      "September 2017", NULL, U_CNI, MC_FIG, notes = "Whole millions.")

# ---- 2018 (pub 53826), HISIM -------------------------------------------------
pdf18 <- "2018-05_53826_federal_subsidies_2018-2028.pdf"
xls18 <- "2018-05_53826_federal_subsidies_2018-2028_data.xlsx"
pieces$t18 <- read_pdf_table(f_pdf(pdf18), "^\\s*Table 1\\s*\\.\\s*$", "Health Insurance Coverage for People Under Age 65") |>
  tag(53826L, pdf18, NA, "Table 1. Health Insurance Coverage for People Under Age 65", "main_table",
      "Spring 2018 (adjusted April 2018 baseline)", "under_65", U_CNI, MC_NONE, "about 10 million in most years (4% of insured)",
      "Workbook has no annual table; parsed from PDF with pdftotext -layout. Whole millions.")
pieces$f18 <- read_xlsx_snapshot(f_xls(xls18), "Figure 1", 2018, 9, 14) |>
  tag(53826L, xls18, "Figure 1", "Figure 1. Health Insurance Coverage in 2018 for People Under Age 65", "supplementary",
      "Spring 2018 (adjusted April 2018 baseline)", NULL, U_CNI, MC_FIG, notes = "Whole millions.")

# ---- 2019 (pub 55085), first HISIM2 edition ----------------------------------
pdf19 <- "2019_55085_federal_subsidies_2019-2029.pdf"
xls19 <- "2019_55085_federal_subsidies_2019-2029_data.xlsx"
pieces$t19 <- read_pdf_table(f_pdf(pdf19), "^\\s*Table 1-1\\s*\\.\\s*$", "Health Insurance Coverage, 2019 to 2029") |>
  tag(55085L, pdf19, NA, "Table 1-1. Health Insurance Coverage, 2019 to 2029", "main_table",
      "May 2019", "under_65", U_CNI, MC_NONE, "11 million to 12 million every year (about 5% of insured)",
      "Workbook has no annual table; parsed from PDF with pdftotext -layout. Whole millions.")
# Only the 'All Incomes' columns (2019, 2029); the FPL-band columns are skipped.
pieces$f19a <- read_xlsx_wide(f_xls(xls19), "Figure 1-1", header_row = 9, value_cols = 2:3) |>
  tag(55085L, xls19, "Figure 1-1", "Figure 1-1. Health Insurance Coverage by Type and Income (All Incomes columns)",
      "supplementary", "May 2019", "under_65", U_CNI, MC_FIG, notes = "Whole millions; income-band columns not extracted.")
pieces$f19b <- read_xlsx_vertical(f_xls(xls19), "Figure 1-4", "Percentage of the Population Who Are Uninsured", "under_65") |>
  tag(55085L, xls19, "Figure 1-4", "Figure 1-4. Percentage of the Population Who Are Uninsured", "supplementary",
      "May 2019", NULL, U_CNI, MC_FIG,
      notes = "Under-65 uninsured rate. 2013-2018 are CBO 'Actual' values based on NHIS (adjusted for IHS); 2019+ projected.")

# ---- 2020 (pub 56571) --------------------------------------------------------
pdf20 <- "2020_56571_federal_subsidies_2020-2030.pdf"
xls20 <- "2020_56571_federal_subsidies_2020-2030_data.xlsx"
pieces$t20 <- read_pdf_table(f_pdf(pdf20), "^\\s*Table A-1\\s*\\.\\s*$", "September 2020 Projections for Health Insurance Coverage") |>
  tag(56571L, pdf20, NA, "Table A-1. CBO's September 2020 Projections for Health Insurance Coverage, 2020 to 2030",
      "main_table", "September 2020", "under_65", U_CNI, MC_NONE, "12 million to 14 million every year (about 5% of insured)",
      "Workbook has no annual table; parsed from PDF with pdftotext -layout. Whole millions.")
pieces$t20p <- read_pdf_table(f_pdf(pdf20), "^\\s*Table A-3\\s*\\.\\s*$", "March 2020 Projections for Health Insurance Coverage") |>
  tag(56571L, pdf20, NA, "Table A-3. CBO's March 2020 Projections for Health Insurance Coverage, 2020 to 2030",
      "main_table", "March 2020", "under_65", U_CNI, MC_NONE, "about 12 million every year (about 5% of insured)",
      "Previous (March 2020) baseline reprinted in the September 2020 report. Whole millions.")
pieces$f20a <- read_xlsx_wide(f_xls(xls20), "Figure 4 - InsuranceTypeIncome", header_row = 9, value_cols = 2:3) |>
  tag(56571L, xls20, "Figure 4 - InsuranceTypeIncome", "Figure 4. Health Insurance Coverage by Type and Income (All Incomes columns)",
      "supplementary", "September 2020", "under_65", U_CNI, MC_FIG, notes = "Tenths of millions; income-band columns not extracted.")
comp20 <- list(
  list(sh = "Figure 10 - CompEmployment", lab = "Employment-Based Coverage", tt = "Figure 10. Comparison of Estimates of Employment-Based Coverage", hr = 7),
  list(sh = "Figure 11 - CompMedicaid",   lab = "Medicaid and CHIP",         tt = "Figure 11. Comparison of Estimates for Medicaid and CHIP", hr = 7),
  list(sh = "Figure 12 - CompNongroup",   lab = "Subsidized Nongroup Coverage and the Basic Health Program",
       tt = "Figure 12. Comparison of Estimates for Subsidized Nongroup Coverage and the Basic Health Program", hr = 7),
  list(sh = "Figure 13 - CompInsured",    lab = "Uninsured",                 tt = "Figure 13. Comparison of Estimates of the Number of People Without Insurance", hr = 8)
)
pieces$f20c <- purrr::map_dfr(comp20, function(x) {
  read_xlsx_vintage_rows(f_xls(xls20), x$sh, x$hr, x$lab) |>
    tag(56571L, xls20, x$sh, x$tt, "supplementary", NA, NULL, U_CNI, MC_NONE,
        notes = "Annual series to one decimal for both the March 2020 and September 2020 baselines; enrollment block only (subsidy dollars ignored).")
})

# ---- 2022 (pub 57962) --------------------------------------------------------
xls22 <- "2022_57962_federal_subsidies_2022-2032_data.xlsx"
pieces$t22 <- read_xlsx_wide(f_xls(xls22), "Table A-1", header_row = 8) |>
  tag(57962L, xls22, "Table A-1", "Table A-1. CBO's May 2022 Projections for Health Insurance Coverage for People Under Age 65",
      "main_table", "May 2022", "under_65", U_CNI, MC_ROW,
      notes = "2021 column is labeled 'Actual, 2021'. Tenths of millions.")
pieces$t22p <- read_xlsx_wide(f_xls(xls22), "Table A-3", header_row = 8) |>
  tag(57962L, xls22, "Table A-3", "Table A-3. CBO's July 2021 Projections for Health Insurance Coverage for People Under Age 65",
      "main_table", "July 2021", "under_65", U_CNI, MC_ROW,
      notes = "Previous (July 2021) baseline reprinted in the June 2022 report; CBO published no 2021 edition. Tenths of millions.")
pieces$f22 <- read_xlsx_wide(f_xls(xls22), "Figure 7", header_row = 8) |>
  tag(57962L, xls22, "Figure 7", "Figure 7. Number and Percentage of People Under Age 65 Without Health Insurance, 2017 to 2032",
      "supplementary", "May 2022", "under_65", U_CNI, MC_FIG,
      notes = "2017-2021 columns are CBO 'Actual' values; multi-year columns are averages (year = NA).")

# ---- 2023 (pub 59273) --------------------------------------------------------
pdf23 <- "2023-09_59273_federal_subsidies_2023-2033.pdf"
xls23 <- "2023-09_59273_federal_subsidies_2023-2033_data.xlsx"
pieces$t23 <- read_pdf_table(f_pdf(pdf23), "^\\s*Table A-1\\s*\\.\\s*$", "Projections of Health Insurance Coverage, by Source") |>
  tag(59273L, pdf23, NA, "Table A-1. CBO's Projections of Health Insurance Coverage, by Source", "main_table",
      "May 2023", "all_ages", U_SSA, MC_ROW,
      notes = paste("ALL AGES only; the annual table has no under-65 split. Workbook points to a separate 'Details About",
                    "Baseline Projections' file (pub 51298) not in references/, so parsed from PDF. 2022 column = 'Actual' (preliminary)."))
pieces$f23a <- read_xlsx_wide(f_xls(xls23), "Figure 3", header_row = 8,
                              age_header_re = "^(All Ages|Under Age 65|Age 65 and Older)$") |>
  tag(59273L, xls23, "Figure 3", "Figure 3. Health Insurance Coverage, by Age Group, 2023 and 2033", "supplementary",
      "May 2023", NULL, U_SSA, MC_FIG,
      notes = "Only under-65 coverage published for this edition (2023 and 2033). No primary-source assignment.")
pieces$f23b <- read_xlsx_vertical(f_xls(xls23), "Figure 12", "Percentage of the Total Population That Is Uninsured", "all_ages") |>
  tag(59273L, xls23, "Figure 12", "Figure 12. Percentage of the Total Population That Is Uninsured", "supplementary",
      "May 2023", NULL, U_SSA, MC_FIG, notes = "All-ages uninsured rate.")

# ---- February 2026 presentation (pub 62380) -----------------------------------
xls26p <- "2026-02_62380_baseline_subsidies_presentation_data.xlsx"
pieces$f26p1 <- read_xlsx_wide(f_xls(xls26p), "Figure 1", header_row = 8) |>
  tag(62380L, xls26p, "Figure 1", "Figure 1. Enrollment in Health Insurance, Calendar Years 2026 and 2036", "main_table",
      "February 2026", "all_ages", U_SSA, MC_FIG,
      notes = "ALL AGES only. Same February 2026 baseline as the July 2026 report (pub 62539). No primary-source assignment.")
pieces$f26p2 <- read_xlsx_average_table(f_xls(xls26p), "Table 2", header_row = 8) |>
  tag(62380L, xls26p, "Table 2", "Table 2. Average Annual Enrollment in Health Insurance, Calendar Years 2026 to 2036",
      "supplementary", "February 2026", "all_ages", U_SSA, MC_FIG,
      notes = "ALL AGES; 11-year average (year = NA). Of the share column only the uninsured share is kept.")

# ---- July 2026 (pub 62539) ---------------------------------------------------
xls26 <- "2026-07_62539_federal_subsidies_2026-2036_data.xlsx"
pieces$t26 <- read_xlsx_wide(f_xls(xls26), "Table A-2", header_row = 8) |>
  tag(62539L, xls26, "Table A-2", "Table A-2. CBO's February 2026 Projections of Health Insurance Coverage, by Source",
      "main_table", "February 2026", "all_ages", U_SSA, MC_ROW26,
      notes = "ALL AGES only; the annual table has no under-65 split. 2025 column is preliminary (footnote a). Values to 0.001 million.")
pieces$f26a <- read_xlsx_age_columns(f_xls(xls26), "Figure 7") |>
  tag(62539L, xls26, "Figure 7", "Figure 7. Health Insurance Coverage, by Age, 2026 and 2036", "supplementary",
      "February 2026", NULL, U_SSA, MC_FIG, notes = "Age-group columns (All ages, 18 or younger, 19 to 64, 65 or older).")
pieces$f26b <- read_xlsx_vertical(f_xls(xls26), "Figure 16",
                                  "Subsidized Enrollment in the Health Insurance Marketplaces and the Basic Health Program", "all_ages") |>
  tag(62539L, xls26, "Figure 16", "Figure 16. Subsidized Enrollment in the Health Insurance Marketplaces and the Basic Health Program, 2026 to 2036",
      "supplementary", "February 2026", NULL, U_SSA, MC_FIG, notes = "All ages.")

raw <- dplyr::bind_rows(pieces)

# Derived under-65 rows for July 2026: CBO publishes no under-65 total in this
# edition, but Figure 7 splits each source into age 0-18 and 19-64. Summing the
# two is arithmetic on published cells, not estimation; flagged derived = TRUE.
derived26 <- raw |>
  dplyr::filter(edition_pub == 62539L, source_sheet == "Figure 7", age_group %in% c("age_0_18", "age_19_64")) |>
  dplyr::group_by(dplyr::across(-c(age_group, value))) |>
  dplyr::summarise(n_parts = dplyr::n(), value = sum(value), .groups = "drop") |>
  dplyr::mutate(age_group = "under_65", source_role = "derived",
                source_table = paste(source_table, "[derived: Age 18 or younger + Ages 19 to 64]"),
                table_notes = paste("DERIVED here, not published by CBO as a total: sum of the 'Age 18 or younger' and",
                                    "'Ages 19 to 64' cells of Figure 7. Rounding error up to 0.001 million."))
stopifnot(all(derived26$n_parts == 2))
raw <- dplyr::bind_rows(raw, dplyr::select(derived26, -n_parts))

# -----------------------------------------------------------------------------
# Harmonize, annotate, flag preferred rows
# -----------------------------------------------------------------------------
vintage_year <- function(v) as.integer(stringr::str_extract(v, "(19|20)[0-9]{2}"))

long <- raw |>
  dplyr::left_join(editions, by = "edition_pub") |>
  dplyr::mutate(
    category = map_category(category_cbo, category_cbo_parent, age_group),
    row_note = NA_character_,
    # 2022 Figure 7 stores the uninsured rate as a fraction (0.108); express in percent.
    row_note = dplyr::if_else(category %in% rate_categories & value < 1 & !is.na(value),
                              "CBO cell stored as a fraction; multiplied by 100 here.", row_note),
    value = dplyr::if_else(category %in% rate_categories & value < 1 & !is.na(value), value * 100, value),
    # 2017/2018 Figure 1 'Nongroup Coverage': the report does not say whether BHP
    # (~1 million) is included. 2017: 18 = Table 1 nongroup 17 + BHP 1; 2018:
    # 15 = Table 1 nongroup 15. Left unharmonized.
    row_note = dplyr::case_when(
      category_cbo == "Nongroup Coverage" & is.na(category) ~
        "Not harmonized: figure does not say whether the Basic Health Program is included (compare with Table 1 nongroup_total and basic_health_program).",
      category == "medicaid_aca_expansion_adults" & stringr::str_detect(category_cbo, "^Made eligible") ~
        "Label 'Made eligible for Medicaid by the ACA' (2016-2018); mapped to ACA expansion adults.",
      category == "medicaid_otherwise_eligible_all" ~
        "2016-2018 lump of all non-expansion Medicaid enrollees (children, blind/disabled, other adults); not comparable to 2019+ subcategories.",
      category == "insured_total" & category_cbo == "Number of Insured People" ~ "Memorandum line.",
      TRUE ~ row_note),
    unit = dplyr::if_else(category %in% rate_categories |
                            stringr::str_detect(category_cbo, stringr::regex("percent", ignore_case = TRUE)),
                          "percent", "millions of people"),
    derived = source_role == "derived",
    year_status = dplyr::case_when(
      is.na(year) & stringr::str_detect(period_header, "Actual") ~ "historical_estimate",
      is.na(year) ~ "projected_average",
      year < vintage_year(projection_vintage) ~ "historical_estimate",
      TRUE ~ "projected"),
    notes = purrr::pmap_chr(list(table_notes, row_note), function(a, b) paste(stats::na.omit(c(a, b)), collapse = " | "))
  )

# Precision-then-role ranking for the `preferred` flag.
role_rank <- c(main_table = 1L, supplementary = 2L, derived = 3L)
long <- long |>
  dplyr::mutate(role_rank = role_rank[source_role]) |>
  dplyr::group_by(edition_pub, projection_vintage, age_group, period, category) |>
  dplyr::arrange(dplyr::desc(precision), role_rank, .by_group = TRUE) |>
  dplyr::mutate(preferred = !is.na(category) & dplyr::row_number() == 1L) |>
  dplyr::ungroup()

long_out <- long |>
  dplyr::transmute(edition_pub, edition_date, model, projection_vintage, year, period, year_status,
                   age_group, category_cbo, category_cbo_parent, category, value, unit, precision_decimals = precision,
                   preferred, derived, source_role, source_file, source_sheet, source_table,
                   population_universe, multiple_coverage_treatment, stated_multiple_coverage, notes) |>
  dplyr::arrange(edition_date, projection_vintage, source_role, source_table, age_group, period, category_cbo)

# Uniqueness guard: preferred rows must be unique on the target key.
dups <- long_out |> dplyr::filter(preferred) |>
  dplyr::count(edition_pub, projection_vintage, age_group, period, category) |> dplyr::filter(n > 1)
if (nrow(dups)) { print(dups); stop("Duplicate preferred rows") }
if (any(is.na(long_out$value))) {
  print(dplyr::filter(long_out, is.na(value)))
  stop("NA values extracted; inspect the source cells above.")
}

# -----------------------------------------------------------------------------
# Adding-up checks
# -----------------------------------------------------------------------------
tol_for <- function(prec, n_terms) 0.5 * 10^(-prec) * n_terms + 1e-9

wide <- long |>
  dplyr::filter(!is.na(category)) |>
  dplyr::select(edition_pub, edition_date, model, projection_vintage, source_table, source_role,
                age_group, period, year, precision, stated_multiple_coverage, category, value) |>
  tidyr::pivot_wider(names_from = category, values_from = value)
for (nm in c("employment_based", "medicaid_chip", "nongroup_total", "basic_health_program", "nongroup_and_bhp",
             "medicare_under65", "medicare", "other", "uninsured", "insured_total", "population_total",
             "multiple_coverage_adjustment", "uninsured_rate", "insured_rate", "marketplace_subsidized",
             "marketplace_unsubsidized", "marketplace_total", "nongroup_outside_marketplace",
             "medicaid_blind_disabled", "medicaid_children", "medicaid_aca_expansion_adults",
             "medicaid_other_adults", "medicaid_otherwise_eligible_all", "chip", "medicaid_age65plus")) {
  if (!nm %in% names(wide)) wide[[nm]] <- NA_real_
}
wide <- wide |>
  dplyr::mutate(
    medicare_any = dplyr::coalesce(medicare_under65, medicare),
    nongroup_bhp = dplyr::coalesce(nongroup_and_bhp, nongroup_total + basic_health_program),
    n_nongroup_terms = dplyr::if_else(is.na(nongroup_and_bhp), 2L, 1L),
    components = employment_based + medicaid_chip + nongroup_bhp + medicare_any + other,
    n_comp = 4L + n_nongroup_terms,
    medicaid_parts = rowSums(cbind(medicaid_blind_disabled, medicaid_children, medicaid_aca_expansion_adults,
                                   medicaid_other_adults, medicaid_otherwise_eligible_all, chip, medicaid_age65plus), na.rm = TRUE),
    n_medicaid_parts = rowSums(!is.na(cbind(medicaid_blind_disabled, medicaid_children, medicaid_aca_expansion_adults,
                                            medicaid_other_adults, medicaid_otherwise_eligible_all, chip, medicaid_age65plus)))
  )

parse_range <- function(s) {
  n <- as.numeric(stringr::str_extract_all(dplyr::coalesce(s, ""), "[0-9]+(\\.[0-9]+)?(?= million)")[[1]])
  if (!length(n)) return(c(NA_real_, NA_real_))
  c(min(n), max(n))
}

# info = TRUE: when rhs is NA the row is informational (gap = lhs, status "info").
mk <- function(w, check, lhs_desc, lhs, rhs_desc, rhs, n_terms, interp, info = FALSE) {
  w |>
    dplyr::mutate(check = check, lhs_desc = lhs_desc, lhs = lhs, rhs_desc = rhs_desc, rhs = rhs,
                  info_only = info & is.na(rhs),
                  gap = dplyr::if_else(info_only, lhs, lhs - rhs),
                  tolerance = tol_for(precision, n_terms), interpretation = interp) |>
    dplyr::filter(!is.na(gap))
}

checks <- dplyr::bind_rows(
  mk(wide, "insured_plus_uninsured_eq_population",
     "insured_total + uninsured", wide$insured_total + wide$uninsured, "population_total", wide$population_total, 3,
     "Should match within rounding in every edition."),
  mk(wide, "components_minus_multiple_eq_insured",
     "sum of sources - multiple_coverage_adjustment", wide$components - wide$multiple_coverage_adjustment,
     "insured_total", wide$insured_total, wide$n_comp + 2,
     "Tables that publish a multiple-coverage row: sources net of that row should equal insured."),
  mk(wide, "components_plus_uninsured_minus_population",
     "sum of sources + uninsured - population_total", wide$components + wide$uninsured - wide$population_total,
     "multiple_coverage_adjustment (CBO row, where published)", wide$multiple_coverage_adjustment, wide$n_comp + 3,
     paste("Overcount from people with more than one source. Where CBO publishes the multiple-coverage row the gap should be ~0",
           "(July 2026 footnote i defines the row this way); where it does not, status = info and gap = implied overcount."),
     info = TRUE),
  mk(wide, "medicaid_subcomponents_eq_subtotal",
     "sum of Medicaid/CHIP subcategories", dplyr::if_else(wide$n_medicaid_parts > 0, wide$medicaid_parts, NA_real_),
     "medicaid_chip", wide$medicaid_chip, wide$n_medicaid_parts + 1, "Internal subtotal."),
  mk(wide, "marketplace_sub_plus_unsub_eq_subtotal",
     "marketplace_subsidized + marketplace_unsubsidized", wide$marketplace_subsidized + wide$marketplace_unsubsidized,
     "marketplace_total", wide$marketplace_total, 3, "Internal subtotal."),
  mk(wide, "marketplace_plus_outside_eq_nongroup_total",
     "marketplace_total + nongroup_outside_marketplace", wide$marketplace_total + wide$nongroup_outside_marketplace,
     "nongroup_total", wide$nongroup_total, 3, "Internal subtotal.")
)

# Pre-2022 tables: no multiple-coverage row, only a range in the table note.
# Compare the implied overcount (sources - insured) with that range; gap is the
# distance outside the range (0 = inside), tolerance = rounding of the 7 terms.
rng_rows <- wide |> dplyr::filter(is.na(multiple_coverage_adjustment), !is.na(stated_multiple_coverage))
rng <- t(vapply(rng_rows$stated_multiple_coverage, parse_range, numeric(2)))
implied <- rng_rows$components - rng_rows$insured_total
range_check <- rng_rows |>
  dplyr::mutate(check = "implied_multiple_coverage_vs_cbo_stated_range",
                lhs_desc = "sum of sources - insured_total (implied people with multiple sources)", lhs = implied,
                rhs_desc = paste0("CBO-stated range in table note: ", stated_multiple_coverage), rhs = NA_real_,
                gap = dplyr::case_when(implied < rng[, 1] ~ implied - rng[, 1], implied > rng[, 2] ~ implied - rng[, 2], TRUE ~ 0),
                info_only = FALSE, tolerance = tol_for(precision, n_comp + 1),
                interpretation = "Gap = distance outside CBO's stated range (0 = inside). Note wording 'in most years' allows some years outside.") |>
  dplyr::filter(!is.na(implied))

# Rate checks use the preferred row for each quantity, because the rate and
# the counts are often in different tables (2019 Figure 1-4 vs Table 1-1;
# 2022 Figure 7 vs Table A-1). Tolerance = half a unit in the rate's last
# printed digit plus the first-order effect of rounding in the two counts.
dec1 <- function(v) vapply(v, function(x) if (is.na(x)) NA_integer_ else n_decimals(x), 1L)
# p_rate / p_cnt: decimals of the source tables (so 8.0 in a one-decimal table
# is not mistaken for a whole number).
tol_rate <- function(rate, num, den, p_rate, p_cnt) {
  h <- 0.5 * 10^(-p_cnt)
  0.5 * 10^(-p_rate) + 100 * h * (1 / den + num / den^2) + 1e-9
}
wide_pref <- long |>
  dplyr::filter(preferred, category %in% c("uninsured_rate", "insured_rate", "uninsured", "insured_total", "population_total")) |>
  dplyr::group_by(edition_pub, edition_date, model, projection_vintage, age_group, period, year) |>
  dplyr::mutate(source_table = paste(unique(source_table), collapse = " + ")) |>
  dplyr::ungroup() |>
  # 2022 Figure 7 holds the rate as a fraction, so its table precision (3) overstates
  # the rate's printed precision (1 decimal after x100); cap rate precision at the
  # decimals actually printed in percent.
  dplyr::mutate(prec = dplyr::if_else(category %in% rate_categories, pmin(precision, pmax(dec1(value), 1L)), precision)) |>
  dplyr::select(edition_pub, edition_date, model, projection_vintage, age_group, period, year, source_table, category, value, prec) |>
  tidyr::pivot_wider(names_from = category, values_from = c(value, prec), names_glue = "{.value}__{category}")
for (nm in c("uninsured_rate", "insured_rate", "uninsured", "insured_total", "population_total")) {
  for (pre in c("value__", "prec__")) if (!paste0(pre, nm) %in% names(wide_pref)) wide_pref[[paste0(pre, nm)]] <- NA_real_
}
names(wide_pref) <- sub("^value__", "", names(wide_pref))
rate_checks <- dplyr::bind_rows(
  wide_pref |> dplyr::mutate(check = "uninsured_rate_eq_uninsured_over_population", lhs_desc = "uninsured_rate (percent)",
                             lhs = uninsured_rate, rhs_desc = "100 * uninsured / population_total",
                             rhs = 100 * uninsured / population_total,
                             tolerance = tol_rate(uninsured_rate, uninsured, population_total, prec__uninsured_rate,
                                                  pmin(prec__uninsured, prec__population_total))),
  wide_pref |> dplyr::mutate(check = "insured_rate_eq_insured_over_population", lhs_desc = "insured_rate (percent)",
                             lhs = insured_rate, rhs_desc = "100 * insured_total / population_total",
                             rhs = 100 * insured_total / population_total,
                             tolerance = tol_rate(insured_rate, insured_total, population_total, prec__insured_rate,
                                                  pmin(prec__insured_total, prec__population_total)))
) |>
  dplyr::mutate(gap = lhs - rhs, info_only = FALSE,
                interpretation = "Uses preferred rows, which may come from different tables of the same edition and vintage.") |>
  dplyr::filter(!is.na(gap))

checks <- dplyr::bind_rows(checks, range_check, rate_checks)

# Cross-source consistency: same vintage, age group, period and category
# published in more than one table (e.g. 2019 Figure 1-1 vs Table 1-1; Feb 2026
# presentation vs July 2026 report).
xsrc <- long |>
  dplyr::filter(!is.na(category), source_role != "derived") |>
  dplyr::group_by(projection_vintage, age_group, period, year, category) |>
  dplyr::filter(dplyr::n_distinct(paste(edition_pub, source_table)) > 1) |>
  dplyr::summarise(edition_pub = dplyr::first(edition_pub[role_rank == min(role_rank)]),
                   edition_date = dplyr::first(edition_date[role_rank == min(role_rank)]),
                   model = dplyr::first(model),
                   source_table = paste(unique(paste0("[", edition_pub, "] ", source_table, " = ", signif(value, 6))), collapse = " ; "),
                   lhs = max(value), rhs = min(value), precision = min(precision),
                   n_src = dplyr::n(), .groups = "drop") |>
  dplyr::mutate(check = "cross_source_same_vintage", lhs_desc = "max across sources", rhs_desc = "min across sources",
                gap = lhs - rhs, tolerance = tol_for(precision, 2),
                interpretation = "Same number published in more than one table/edition; differences should be rounding only.")

# July 2026 Figure 7: age groups should sum to all ages.
age26 <- long |>
  dplyr::filter(edition_pub == 62539L, source_sheet == "Figure 7", source_role == "supplementary", !is.na(category)) |>
  dplyr::select(edition_pub, edition_date, model, projection_vintage, source_table, period, year, precision, category, age_group, value) |>
  tidyr::pivot_wider(names_from = age_group, values_from = value) |>
  dplyr::mutate(check = paste0("age_groups_sum_to_all_ages:", category), age_group = "all_ages",
                lhs_desc = "age_0_18 + age_19_64 + age_65_plus", lhs = age_0_18 + age_19_64 + age_65_plus,
                rhs_desc = "all_ages", rhs = all_ages, gap = lhs - rhs, tolerance = tol_for(precision, 4),
                interpretation = "Figure 7 internal consistency.")

checks_out <- dplyr::bind_rows(checks, xsrc, age26) |>
  dplyr::mutate(info_only = dplyr::coalesce(info_only, FALSE),
                status = dplyr::case_when(info_only ~ "info", abs(gap) <= tolerance ~ "pass", TRUE ~ "FAIL")) |>
  dplyr::transmute(edition_pub, edition_date, model, projection_vintage, source_table, age_group, period, year,
                   check, lhs_desc, lhs = round(lhs, 4), rhs_desc, rhs = round(rhs, 4), gap = round(gap, 4),
                   tolerance = round(tolerance, 4), status, interpretation) |>
  dplyr::arrange(edition_date, projection_vintage, check, period)

# -----------------------------------------------------------------------------
# Write + diagnostics
# -----------------------------------------------------------------------------
readr::write_csv(long_out, file.path(out_dir, "coverage_targets_long.csv"), na = "")
readr::write_csv(checks_out, file.path(out_dir, "checks.csv"), na = "")

cat("\n== Rows per edition / vintage / source table\n")
long_out |>
  dplyr::group_by(edition_date, edition_pub, model, projection_vintage, source_role, age_group, source_table) |>
  dplyr::summarise(rows = dplyr::n(),
                   years = { y <- year[!is.na(year)]; if (length(y)) paste0(min(y), "-", max(y)) else "avg only" },
                   unmapped = sum(is.na(category)), .groups = "drop") |>
  dplyr::mutate(source_table = stringr::str_trunc(source_table, 60)) |>
  as.data.frame() |> print(right = FALSE, row.names = FALSE)

cat("\n== Unharmonized CBO lines (category = NA)\n")
long_out |> dplyr::filter(is.na(category)) |> dplyr::distinct(edition_date, source_table, category_cbo) |>
  as.data.frame() |> print(row.names = FALSE)

cat("\n== Check summary\n")
checks_out |> dplyr::mutate(check = stringr::str_remove(check, ":.*")) |>
  dplyr::count(edition_date, check, status) |>
  tidyr::pivot_wider(names_from = status, values_from = n, values_fill = 0) |>
  as.data.frame() |> print(row.names = FALSE)

fails <- dplyr::filter(checks_out, status == "FAIL")
cat("\n== Failed checks:", nrow(fails), "\n")
if (nrow(fails)) {
  fails |> dplyr::select(edition_date, projection_vintage, source_table, age_group, period, check, lhs, rhs, gap, tolerance) |>
    dplyr::mutate(source_table = stringr::str_trunc(source_table, 45)) |>
    as.data.frame() |> print(row.names = FALSE)
}
cat("\nWrote", nrow(long_out), "rows to", file.path(out_dir, "coverage_targets_long.csv"),
    "and", nrow(checks_out), "checks to", file.path(out_dir, "checks.csv"), "\n")
