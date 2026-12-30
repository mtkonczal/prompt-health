# =============================================================================
# ls_ohss_controls.R
# Build the Office of Homeland Security Statistics (OHSS) control totals and
# marginal distributions that CBO's legal-status model rakes to, plus the list
# of high-refugee country-years used in tagging.
#
# This is the R stand-in for CBO's Python "Report Table Extraction" and
# "Yearbook Automation" pipelines (legal-status-model/programs/Python). CBO's
# repo ships none of these CSVs (data/report_tables/ is empty), so we rebuild
# them from the official OHSS pages saved under data/raw/legal_status/.
#
# Output conventions follow CBO's cleaned files:
#   - six age groups (agecat_lsm): 0-17, 18-24, 25-34, 35-44, 45-54, 55+
#   - sex: 1 male, 2 female
#   - twelve region/country cells (country_code_lsm): India 210, China 207,
#     Mexico 303, Canada 301, South Korea 217, Japan 215, United Kingdom 138,
#     Rest of Asia 2000, Rest of Europe 3000, Rest of North America 4000,
#     South America 6000, Other (Africa, Oceania, unknown) 1000
#   - "Unknown" rows are dropped before percentages are computed, as in CBO's
#     clean_tables.py, so each distribution sums to 100 over known values.
# =============================================================================

ls_age_labels <- c("0-17", "18-24", "25-34", "35-44", "45-54", "55+")

ls_region_country_codes <- c(
  "India" = 210L, "China" = 207L, "Mexico" = 303L, "Canada" = 301L,
  "South Korea" = 217L, "Japan" = 215L, "United Kingdom" = 138L,
  "Rest of Asia" = 2000L, "Rest of Europe" = 3000L,
  "Rest of North America" = 4000L, "South America" = 6000L, "Other" = 1000L
)

# Countries CBO breaks out of their regions (generate_region_country_tables.py)
ls_country_to_region <- c(
  "India" = "Asia", "China" = "Asia", "South Korea" = "Asia", "Japan" = "Asia",
  "United Kingdom" = "Europe", "Mexico" = "North America", "Canada" = "North America"
)

# CBO's country_name_cleaner.py, the entries that matter for these tables
ls_country_name_fix <- c(
  "Soviet Union" = "USSR", "Soviet Union (former)" = "USSR", "Soviet Union, former" = "USSR",
  "Czechoslovakia (former)" = "Czechoslovakia", "Czechoslovakia, former" = "Czechoslovakia",
  "Swaziland" = "Eswatini", "Eswatini (formerly Swaziland)" = "Eswatini",
  "Korea, North" = "North Korea", "Korea, South" = "South Korea", "Korea, South 1" = "South Korea",
  "Cote d' Ivoire" = "Ivory Coast", "Cote d'Ivoire" = "Ivory Coast",
  "Bosnia-Herzegovina" = "Bosnia and Herzegovina",
  "Serbia and Montenegro (former)" = "Serbia and Montenegro", "Serbia-Montenegro" = "Serbia and Montenegro",
  "North Macedonia (formerly Macedonia)" = "Macedonia", "North Macedonia" = "Macedonia",
  "Congo, Democratic Republic" = "Democratic Republic of the Congo",
  "Democratic Republic of Congo" = "Democratic Republic of the Congo",
  "Zaire" = "Democratic Republic of the Congo", "Congo, Republic" = "Congo",
  "Gambia, The" = "Gambia", "Yugoslavia, former" = "Yugoslavia", "Burma" = "Myanmar",
  # OHSS report tables label China this way; CBO renames it to "China"
  "China, People's Republic" = "China"
)

ls_fix_country <- function(x) {
  x <- trimws(gsub("[0-9]+$", "", trimws(x)))   # drop trailing footnote digits
  hit <- x %in% names(ls_country_name_fix)
  x[hit] <- ls_country_name_fix[x[hit]]
  x
}

ls_num <- function(x) suppressWarnings(as.numeric(gsub("[^0-9.-]", "", as.character(x))))

# Latest dated download folder for a given stem, e.g. "ohss_lpr_population_2025"
ls_raw_dir <- function(root, stem) {
  d <- sort(Sys.glob(file.path(root, "data/raw/legal_status", paste0(stem, "_*"))))
  d <- d[dir.exists(d)]
  if (length(d) == 0) stop("Missing OHSS download folder: data/raw/legal_status/", stem, "_<date>/", call. = FALSE)
  tail(d, 1)
}

# Pull one table out of an OHSS HTML report page. Tables are identified by the
# "Table N." text that precedes them and, where titles repeat, by the first
# header cell.
ls_html_table <- function(file, title, first_header = NULL) {
  doc  <- xml2::read_html(file)
  tabs <- xml2::xml_find_all(doc, "//table")
  ttl  <- vapply(tabs, function(t) trimws(xml2::xml_text(xml2::xml_find_first(
    t, "preceding::text()[starts-with(normalize-space(.), 'Table ')][1]"))), "")
  hdr  <- vapply(tabs, function(t) trimws(xml2::xml_text(xml2::xml_find_first(t, ".//th"))), "")
  hit  <- startsWith(ttl, title)
  if (!is.null(first_header)) hit <- hit & hdr == first_header
  if (sum(hit) != 1) stop(sprintf("Expected one '%s' table in %s, found %d", title, basename(file), sum(hit)), call. = FALSE)
  x <- data.table::as.data.table(rvest::html_table(tabs[[which(hit)]], convert = FALSE))
  data.table::setnames(x, 1, "label")
  x[, label := trimws(label)]
  x[]
}

# Column of an HTML table whose name matches a pattern (exactly one)
ls_col <- function(x, pattern) {
  j <- grep(pattern, names(x))
  # The FY2024 asylee report's Table 7 has a mislabeled extra "2024 Number"
  # column holding percents; keep only matching columns that hold counts.
  if (length(j) > 1) j <- j[!vapply(j, function(k) any(grepl("%", x[[k]])), logical(1))]
  if (length(j) != 1) stop("Column pattern '", pattern, "' matched ", length(j), " columns: ", paste(names(x), collapse = " | "), call. = FALSE)
  ls_num(x[[j]])
}

# Read an OHSS Yearbook sheet (no header) as character matrix-like data.table
ls_yb_sheet <- function(file, sheet) {
  d <- data.table::as.data.table(suppressMessages(readxl::read_excel(file, sheet = sheet, col_names = FALSE, col_types = "text")))
  data.table::setnames(d, paste0("c", seq_len(ncol(d))))
  d[, c1 := trimws(c1)]
  d[]
}

# Yearbook region and country blocks for one column (fiscal year or "Total").
# Rows between "REGION" and "COUNTRY" are regions; rows after "COUNTRY" up to
# the notes are countries. "Total" rows are dropped.
ls_yb_region_country <- function(file, sheet, col_label) {
  d <- ls_yb_sheet(file, sheet)
  hdr_row <- which(d$c1 %in% c("Region and country of nationality", "Region and country of birth"))[1]
  if (is.na(hdr_row)) stop("No header row in ", sheet, call. = FALSE)
  hdr <- trimws(unlist(d[hdr_row]))
  j <- which(hdr == col_label)
  if (length(j) != 1) stop("Column '", col_label, "' not found in ", sheet, call. = FALSE)
  r0 <- which(d$c1 == "REGION")[1]; c0 <- which(d$c1 == "COUNTRY")[1]
  end <- which(seq_len(nrow(d)) > c0 & (is.na(d$c1) | grepl("^(Notes|Source|D Data|- Represents|[0-9] )", d$c1)))[1]
  if (is.na(end)) end <- nrow(d) + 1
  val <- ls_num(d[[j]])
  reg <- data.table::data.table(region = d$c1[(r0 + 1):(c0 - 1)], count = val[(r0 + 1):(c0 - 1)])
  cty <- data.table::data.table(country = d$c1[(c0 + 1):(end - 1)], count = val[(c0 + 1):(end - 1)])
  reg <- reg[!is.na(region) & region != "Total"]
  cty <- cty[!is.na(country) & country != "Total"]
  cty[is.na(count), count := 0]
  list(region = reg, country = cty)
}

# CBO's standardize_regions() + combine_region_country() + clean_region_country_file()
ls_region_country <- function(region, country) {
  reg <- data.table::copy(region)
  reg[, region := tools::toTitleCase(tolower(trimws(region)))]
  reg <- reg[!region %in% c("Central America", "Caribbean", "Other North America")]
  reg[, std := data.table::fcase(region == "Asia", "Asia", region == "Europe", "Europe",
                                 region == "North America", "North America",
                                 region == "South America", "South America", default = "Other")]
  reg <- reg[, .(count = sum(count, na.rm = TRUE)), by = std]
  rt <- function(r) { v <- reg[std == r, count]; if (length(v)) v else 0 }

  cty <- data.table::copy(country)
  cty[, country := ls_fix_country(country)]
  known <- cty[country %in% names(ls_country_to_region), .(count = sum(count, na.rm = TRUE)), by = country]
  known[, region := ls_country_to_region[country]]
  rows <- known[, .(country, count)]
  for (r in c("Asia", "Europe", "North America", "South America", "Other")) {
    if (r %in% c("Other", "South America")) {
      rows <- rbind(rows, data.table::data.table(country = r, count = rt(r)))
    } else {
      rest <- rt(r) - known[region == r, sum(count)]
      if (rest > 0) rows <- rbind(rows, data.table::data.table(country = paste("Rest of", r), count = rest))
    }
  }
  # clean_region_country_file(): keep expected cells, fill missing with 0
  out <- data.table::data.table(country = names(ls_region_country_codes), code = unname(ls_region_country_codes))
  out <- merge(out, rows, by = "country", all.x = TRUE, sort = FALSE)
  out[is.na(count), count := 0]
  out[, .(category = code, label = country, count)]
}

# Map a vector of age-group labels to the six LSM groups
ls_age6 <- function(label) {
  l <- tolower(gsub("[\u2013\u2014]", "-", trimws(label)))
  data.table::fcase(
    grepl("^0+ ?(-|to) ?17", l), "0-17",
    grepl("^18 ?(-|to) ?24", l), "18-24",
    grepl("^25 ?(-|to) ?34", l), "25-34",
    grepl("^35 ?(-|to) ?44", l), "35-44",
    grepl("^45 ?(-|to) ?54", l), "45-54",
    grepl("^(55|65|75)", l) | l == "55+", "55+",
    default = NA_character_)
}

ls_dist <- function(source, dim, category, label, count) {
  x <- data.table::data.table(source = source, dim = dim, category = category, label = label, count = count)
  x[, percent := 100 * count / sum(count)]
  x[]
}

ls_age_dist <- function(source, label, count) {
  g <- ls_age6(label)
  x <- data.table::data.table(g = g, count = count)[!is.na(g), .(count = sum(count)), by = g]
  x <- x[match(ls_age_labels, g)]
  if (anyNA(x$count)) stop("Age groups missing for ", source, call. = FALSE)
  ls_dist(source, "age", seq_along(ls_age_labels), ls_age_labels, x$count)
}

ls_sex_dist <- function(source, male, female) ls_dist(source, "sex", 1:2, c("Male", "Female"), c(male, female))

# -----------------------------------------------------------------------------
# build_ohss_controls(): totals and distributions for each legal noncitizen
# group, in the form CBO's 4_raking_pop.do consumes.
# -----------------------------------------------------------------------------
build_ohss_controls <- function(root) {
  lpr_dir <- ls_raw_dir(root, "ohss_lpr_population_2025")
  ina_dir <- ls_raw_dir(root, "ohss_nonimmigrant_population_fy2024")
  ref_dir <- ls_raw_dir(root, "ohss_refugee_flow_fy2024")
  asy_dir <- ls_raw_dir(root, "ohss_asylee_flow_fy2024")
  yb_dir  <- ls_raw_dir(root, "ohss_yearbook_fy2024")

  # ---- LPRs: resident LPR population, January 1, 2025 -----------------------
  # CBO used the LPR population estimate for the survey year (Jan 1, 2023 for
  # the 2023 ASEC). The latest OHSS estimate is Jan 1, 2025.
  f <- file.path(lpr_dir, "lpr_population_estimates_2025.html")
  t1a <- ls_html_table(f, "Table 1a.")
  t2a <- ls_html_table(f, "Table 2a.")
  t3a <- ls_html_table(f, "Table 3a.")
  t3b <- ls_html_table(f, "Table 3b.")
  t3c <- ls_html_table(f, "Table 3c.")
  lpr_col <- "^2025 LPR Population Estimate$"
  lpr_total <- ls_col(t1a, lpr_col)[t1a$label == "Total"]
  lpr_age <- ls_age_dist("LPR", t3a$label[t3a$label != "Total"], ls_col(t3a, lpr_col)[t3a$label != "Total"])
  lpr_sex <- ls_sex_dist("LPR", male = ls_col(t3c, lpr_col)[t3c$label == "Total"], female = ls_col(t3b, lpr_col)[t3b$label == "Total"])
  lpr_cty <- data.table::data.table(country = t2a$label, count = ls_col(t2a, lpr_col))
  # The 2025 web tables list only the top 20 countries and omit Japan, one of
  # CBO's twelve cells. CBO's code would set Japan to 0 and leave Japanese LPRs
  # in "Rest of Asia". We instead take Japan from the Jan 1, 2024 estimate
  # (OHSS PDF, Table 2, 2024 LPR column). DEPARTURE, documented in README.
  pdf_txt <- strsplit(paste(pdftools::pdf_text(file.path(lpr_dir, "lpr_population_estimate_2024_and_revised_2023.pdf")), collapse = "\n"), "\n")[[1]]
  jl <- grep("^\\s*Japan\\s", pdf_txt, value = TRUE)
  jn <- ls_num(regmatches(jl[1], gregexpr("[0-9]{1,3}(,[0-9]{3})+", jl[1]))[[1]])
  if (length(jn) < 3) stop("Could not parse Japan row from the 2024 LPR PDF", call. = FALSE)
  japan_lpr <- jn[3]   # columns: revised 2023 LPR, revised 2023 eligible, 2024 LPR, ...
  lpr_cty <- rbind(lpr_cty[!label_is_total(country)], data.table::data.table(country = "Japan", count = japan_lpr))
  lpr_reg <- data.table::data.table(region = t1a$label, count = ls_col(t1a, lpr_col))[region != "Total"]
  lpr_rc <- ls_region_country(lpr_reg, lpr_cty)
  lpr_rc <- ls_dist("LPR", "region_country", lpr_rc$category, lpr_rc$label, lpr_rc$count)

  # ---- INA nonimmigrants: resident population, FY2024 ------------------------
  f <- file.path(ina_dir, "nonimmigrant_population_estimates_fy2024.html")
  t1  <- ls_html_table(f, "Table 1.")
  t2b <- ls_html_table(f, "Table 2b.")
  t4a <- ls_html_table(f, "Table 4a.", "Age group")
  t4d <- ls_html_table(f, "Table 4d.", "Sex")
  ina_total <- ls_col(t1, "^2024$")[t1$label == "Total (all categories)"]
  ina_age <- ls_age_dist("INA", t4a$label[!grepl("^Total", t4a$label)],
                         ls_num(t4a[[2]])[!grepl("^Total", t4a$label)])
  ina_sex <- ls_sex_dist("INA", male = ls_col(t4d, "^2024$")[t4d$label == "Male"], female = ls_col(t4d, "^2024$")[t4d$label == "Female"])
  ina_cty <- data.table::data.table(country = ls_fix_country(t2b$label), count = ls_col(t2b, "^FY 2024$"))
  # OHSS stopped publishing nonimmigrants by region after FY2019, so CBO
  # (generate_ina_region_country_tables.py) splits the FY2024 "all others" pool
  # into rest-of-region cells using FY2019 shares from the 2017-2019 report.
  ina19 <- ls_ina_2019_baseline(file.path(ina_dir, "ni_population_estimates_fy2017_2019.pdf"))
  ina_rc <- ls_ina_region_country(ina_cty, ina_total, ina19)
  ina_rc <- ls_dist("INA", "region_country", ina_rc$category, ina_rc$label, ina_rc$count)

  # ---- Refugees: arrivals in FY2024 -----------------------------------------
  f <- file.path(ref_dir, "refugees_annual_flow_report_fy2024.html")
  t3  <- ls_html_table(f, "Table 3.")
  t4a <- ls_html_table(f, "Table 4a.")
  t4b <- ls_html_table(f, "Table 4b.")
  ref_total <- ls_col(t3, "^2024 Number$")[t3$label == "Total"]
  ref_age <- ls_age_dist("refugees", t4a$label[t4a$label != "Total"], ls_col(t4a, "^2024 Number$")[t4a$label != "Total"])
  ref_sex <- ls_sex_dist("refugees", male = ls_col(t4b, "^2024 Number$")[t4b$label == "Male"], female = ls_col(t4b, "^2024 Number$")[t4b$label == "Female"])
  yb_ref <- file.path(yb_dir, "yearbook_refugees_fy2024.xlsx")
  rc <- ls_yb_region_country(yb_ref, "Table 14", "2024")
  ref_rc <- ls_region_country(rc$region, rc$country)
  ref_rc <- ls_dist("refugees", "region_country", ref_rc$category, ref_rc$label, ref_rc$count)

  # ---- Asylees: grants in FY2024 --------------------------------------------
  f <- file.path(asy_dir, "asylees_annual_flow_report_fy2024.html")
  t6 <- ls_html_table(f, "Table 6.")
  t7 <- ls_html_table(f, "Table 7.")
  t8 <- ls_html_table(f, "Table 8.")
  asy_total <- ls_col(t6, "^2024 Number$")[t6$label == "Total"]
  aff_total <- ls_col(t7, "^2024 Number$")[t7$label == "Total"]
  def_total <- ls_col(t8, "^2024 Number$")[t8$label == "Total"]
  yb_asy <- file.path(yb_dir, "yearbook_asylees_fy2024.xlsx")

  # Affirmative age/sex: the FY2024 flow report dropped the age table CBO used,
  # so we use Yearbook Table 18 (5-year bins). Its 15-19 bin straddles the
  # 0-17/18-24 cut: we assign 3/5 to 0-17 and 2/5 to 18-24 (uniform within
  # bin). DEPARTURE, documented in README.
  t18 <- ls_yb_sheet(yb_asy, "Table 18")
  a0 <- which(t18$c1 == "AGE"); a1 <- which(t18$c1 == "BROAD AGE GROUP")
  ages <- t18[(a0 + 2):(a1 - 1), .(label = c1, n = ls_num(c2))]
  lo <- ls_num(sub("^Under 1 year$", "0", sub("^([0-9]+).*", "\\1", ages$label)))
  g <- data.table::fcase(lo < 15, "0-17", lo == 15, "15-19", lo == 20, "18-24", lo < 35, "25-34",
                         lo < 45, "35-44", lo < 55, "45-54", default = "55+")
  ab <- data.table::data.table(g, n = ages$n)[, .(n = sum(n)), by = g]
  split15 <- ab[g == "15-19", n]
  aff_age_n <- c(ab[g == "0-17", n] + 0.6 * split15, ab[g == "18-24", n] + 0.4 * split15,
                 ab[g == "25-34", n], ab[g == "35-44", n], ab[g == "45-54", n], ab[g == "55+", n])
  aff_age <- ls_dist("affirmative_asylees", "age", 1:6, ls_age_labels, aff_age_n)
  s0 <- which(t18$c1 == "SEX")
  sx <- t18[(s0 + 1):(s0 + 4)]
  aff_sex <- ls_sex_dist("affirmative_asylees", male = ls_num(sx[c1 == "Male", c2]), female = ls_num(sx[c1 == "Female", c2]))
  rc <- ls_yb_region_country(yb_asy, "Table 17", "2024")
  aff_rc <- ls_region_country(rc$region, rc$country)
  aff_rc <- ls_dist("affirmative_asylees", "region_country", aff_rc$category, aff_rc$label, aff_rc$count)

  # Defensive age/sex: Yearbook Table 20 (FY2024 column). Unknowns (22% of
  # sex, 23% of age) are dropped and the rest renormalized, as CBO's cleaner
  # does. CBO imputed these from the affirmative distribution for 2023 because
  # the table was missing then; for 2024 OHSS publishes it.
  t20 <- ls_yb_sheet(yb_asy, "Table 20")
  hdr <- trimws(unlist(t20[which(t20$c1 == "Characteristic")]))
  j24 <- which(hdr == "2024")
  s0 <- which(t20$c1 == "SEX"); a0 <- which(t20$c1 == "AGE")
  sx <- t20[(s0 + 1):(a0 - 1)]; ag <- t20[(a0 + 1):nrow(t20)]
  def_sex <- ls_sex_dist("defensive_asylees", male = ls_num(sx[c1 == "Male"][[j24]]), female = ls_num(sx[c1 == "Female"][[j24]]))
  ag <- ag[!is.na(c1) & !c1 %in% c("Total", "Unknown") & !grepl("^(Notes|Source)", c1)]
  def_age <- ls_age_dist("defensive_asylees", ag$c1, ls_num(ag[[j24]]))
  rc <- ls_yb_region_country(yb_asy, "Table 19", "2024")
  def_rc <- ls_region_country(rc$region, rc$country)
  def_rc <- ls_dist("defensive_asylees", "region_country", def_rc$category, def_rc$label, def_rc$count)

  totals <- data.table::data.table(
    source = c("LPR", "INA", "refugees", "total_asylees", "affirmative_asylees", "defensive_asylees"),
    total = c(lpr_total, ina_total, ref_total, asy_total, aff_total, def_total),
    reference = c("Resident LPR population, Jan 1 2025 (OHSS)", "Resident nonimmigrant population, FY2024 (OHSS)",
                  "Refugee arrivals, FY2024 (OHSS flow report)", "Individuals granted asylum, FY2024 (OHSS flow report Table 6)",
                  "Granted asylum affirmatively, FY2024", "Granted asylum defensively, FY2024"))
  if (anyNA(totals$total) || any(totals$total <= 0)) stop("Bad OHSS totals", call. = FALSE)

  dists <- data.table::rbindlist(list(lpr_age, lpr_sex, lpr_rc, ina_age, ina_sex, ina_rc,
                                      ref_age, ref_sex, ref_rc, aff_age, aff_sex, aff_rc,
                                      def_age, def_sex, def_rc))
  stopifnot(dists[, abs(sum(percent) - 100) < 1e-8, by = .(source, dim)]$V1)
  list(totals = totals, dists = dists, japan_lpr_2024 = japan_lpr,
       ina_2019_shares = ina19$shares,
       refugee_country_years = build_refugee_country_years(root, yb_dir))
}

label_is_total <- function(x) grepl("^Total", x)

# FY2019 nonimmigrant counts by region and by country, from the 2017-2019 OHSS
# report (Table 1, FY2019 column = third number on each row).
ls_ina_2019_baseline <- function(pdf_file) {
  txt <- strsplit(paste(pdftools::pdf_text(pdf_file), collapse = "\n"), "\n")[[1]]
  get <- function(lbl) {
    l <- grep(paste0("^\\s*", lbl, "\\s*[. ]"), txt, value = TRUE)[1]
    n <- ls_num(regmatches(l, gregexpr("[0-9]{1,3}(,[0-9]{3})+", l))[[1]])
    if (length(n) < 3) stop("Could not parse '", lbl, "' from the FY2017-2019 nonimmigrant PDF", call. = FALSE)
    n[3]
  }
  reg <- c(Asia = get("Asia"), Europe = get("Europe"), `North America` = get("North America"),
           `South America` = get("South America"), Other = get("Other or unknown"))
  cty <- c(India = get("India"), China = get("China"), Mexico = get("Mexico"), Canada = get("Canada"),
           `South Korea` = get("Korea, South"), Japan = get("Japan"), `United Kingdom` = get("United Kingdom"),
           Brazil = get("Brazil"), `Saudi Arabia` = get("Saudi Arabia"), France = get("France"),
           `All others` = get("All others"))
  if (abs(sum(reg) - 3190000) > 20000 || abs(sum(cty) - 3190000) > 20000) stop("FY2019 nonimmigrant baseline does not sum to 3.19 million", call. = FALSE)
  # build_2019_shares(): rest-of cells net of the seven named countries only.
  # Brazil, France and Saudi Arabia are in the pool, so they stay in their regions too.
  rest <- c(`Rest of Asia` = reg[["Asia"]] - sum(cty[c("India", "China", "Japan", "South Korea")]),
            `Rest of Europe` = reg[["Europe"]] - cty[["United Kingdom"]],
            `Rest of North America` = reg[["North America"]] - sum(cty[c("Canada", "Mexico")]),
            `South America` = reg[["South America"]],
            Other = reg[["Other"]])
  pool <- sum(cty[c("Brazil", "France", "Saudi Arabia", "All others")])
  stopifnot(abs(sum(rest) - pool) <= 20000)   # the five regional remainders are the pool, up to rounding in the source
  raw <- rest / pool
  list(region = reg, country = cty, shares = raw / sum(raw))
}

# build_final_table(): FY2024 named countries from OHSS Table 2b, the rest of
# the pool split with FY2019 shares and scaled to the official total.
ls_ina_region_country <- function(cty, total, base) {
  v <- stats::setNames(cty$count, cty$country)
  named <- c("Canada", "China", "India", "Japan", "Mexico", "South Korea", "United Kingdom")
  if (!all(named %in% names(v))) stop("FY2024 nonimmigrant table lacks a named country", call. = FALSE)
  pool <- sum(v[c("All others", "Brazil", "Philippines", "Colombia")], na.rm = TRUE)
  parts <- sum(v[names(v) != "Total (all countries)"])
  infl <- total / parts
  out <- data.table::data.table(label = c(named, names(base$shares)),
                                count = c(v[named], pool * base$shares * infl))
  out[, count := round(count)]
  out[, category := ls_region_country_codes[label]]
  out[match(names(ls_region_country_codes), label), .(category, label, count)]
}

# -----------------------------------------------------------------------------
# High-refugee country-years (CBO tagging criterion 14): years in which refugee
# arrivals from a country were at least twice its non-refugee LPR new
# arrivals. 1982-2023 are transcribed from CBO's published list
# (programs/Stata/docs/README - Step 1 Variable Definitions.md); 2024 is
# computed from the FY2024 Yearbook with CBO's rule. Countries are mapped to
# Census birthplace codes through CBO's yearbook crosswalk, by exact label, as
# generate_refugee_country_years.py does; names with no code there drop out.
# -----------------------------------------------------------------------------
build_refugee_country_years <- function(root, yb_dir) {
  doc <- data.table::fread(file.path(root, "base_file/R/legal_status/inputs/high_refugee_country_years_1982_2023.csv"))
  expand_years <- function(s) unlist(lapply(strsplit(s, ";")[[1]], function(r) {
    b <- as.integer(strsplit(r, "-")[[1]]); if (length(b) == 1) b else seq(b[1], b[2]) }))
  hist <- doc[, .(yrimmig = expand_years(years)), by = country]

  ref <- ls_yb_region_country(file.path(yb_dir, "yearbook_refugees_fy2024.xlsx"), "Table 14", "2024")$country
  lpr <- ls_yb_region_country(file.path(yb_dir, "yearbook_lpr_tables8_11_newarrivals_adjustments_fy2024.xlsx"),
                              "Table 10 New Arrivals", "Total")$country
  ref[, country := ls_fix_country(country)]; lpr[, country := ls_fix_country(country)]
  m <- merge(ref[, .(refugees = sum(count)), by = country], lpr[, .(lpr_new = sum(count)), by = country], by = "country")
  m <- m[!grepl("^(All other|Unknown|Other)", country)]   # summary rows, not countries
  new24 <- m[lpr_new > 0 & refugees >= 2 * lpr_new, .(country, yrimmig = 2024L)]

  xw <- data.table::fread(file.path(root, "base_file/R/legal_status/inputs/ACS_BPL_Crosswalk.csv"), encoding = "UTF-8")
  data.table::setnames(xw, 1, "bpl")
  out <- rbind(hist[, source := "CBO docs, 1982-2023"], new24[, source := "OHSS Yearbook FY2024"])
  out <- merge(out, xw[, .(country = bpld_label, bpl_cps = as.integer(pobp))], by = "country", all.x = TRUE)
  unmatched <- sort(unique(out[is.na(bpl_cps), country]))
  out <- out[!is.na(bpl_cps)]
  data.table::setattr(out, "unmatched", unmatched)
  out[]
}
