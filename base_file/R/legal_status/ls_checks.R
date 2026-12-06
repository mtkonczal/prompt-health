# =============================================================================
# ls_checks.R
# Validation table for the legal-status imputation: our weighted counts next to
# published benchmarks, plus the intermediate counts CBO's docs report.
# All counts in millions of people (CPS ASEC weights, civilian
# noninstitutionalized population, February-April 2026).
# =============================================================================

ls_age_groups <- function(age) {
  data.table::data.table(
    `0-17` = age <= 17, `18-24` = age >= 18 & age <= 24, `25-34` = age >= 25 & age <= 34,
    `35-44` = age >= 35 & age <= 44, `45-54` = age >= 45 & age <= 54, `55-64` = age >= 55 & age <= 64,
    `65+` = age >= 65, `55+` = age >= 55, `0-18` = age <= 18, `19-64` = age >= 19 & age <= 64,
    `Under 65` = age <= 64, `All ages` = rep(TRUE, length(age)))
}

# CBO's own 2023 estimate of OFNs in the civilian noninstitutionalized
# population, shipped with its legal-status-model repo
ls_cbo_cnip_ofn_2023 <- function(root) {
  f <- file.path(root, "references/code_releases/github/legal-status-model/data/march_cnip_by_year_age_sex_and_status.csv")
  x <- data.table::fread(f)[immigration_status == "OFN"]
  g <- ls_age_groups(x$age)
  vapply(names(g), function(k) sum(x$people[g[[k]]]) / 1e6, numeric(1))
}

# OHSS estimate of the unauthorized immigrant population, January 1, 2022
# (Table 4 of the 2018-2022 report). Groups: under 18, 18-24, ..., 55 and over.
ls_ohss_unauthorized_2022 <- function(root) {
  d <- sort(Sys.glob(file.path(root, "data/raw/legal_status/ohss_unauthorized_population_2022_*")))
  if (!length(d)) return(NULL)
  txt <- strsplit(paste(pdftools::pdf_text(file.path(tail(d, 1), "unauthorized_population_jan2018_jan2022.pdf")), collapse = "\n"), "\n")[[1]]
  i0 <- grep("Males and Females", txt)[1]
  grab <- function(lbl) {
    l <- grep(paste0("^\\s*", lbl), txt[i0:(i0 + 8)], value = TRUE)[1]
    n <- ls_num(regmatches(l, gregexpr("[0-9]{1,3}(,[0-9]{3})+", l))[[1]])
    n[length(n)] / 1e6   # last column = 2022
  }
  c(`0-17` = grab("Under 18"), `18-24` = grab("18.24"), `25-34` = grab("25.34"), `35-44` = grab("35.44"),
    `45-54` = grab("45.54"), `55+` = grab("55 and over"), `All ages` = grab("Total"))
}

legal_status_checks <- function(p, root) {
  info <- attr(p, "legal_status_info")
  if (is.null(info)) stop("p has no legal_status_info attribute; run add_legal_status() first", call. = FALSE)
  t <- info$tagging
  rows <- list()
  add <- function(section, measure, group, value, bench = NA_real_, bench_year = NA_character_, bench_src = NA_character_, note = NA_character_) {
    rows[[length(rows) + 1]] <<- data.table::data.table(section, measure, age_group = group, value_m = value,
                                                         benchmark_m = bench, benchmark_year = bench_year,
                                                         benchmark_source = bench_src, note = note)
  }
  m <- function(x) sum(x) / 1e6

  # ---- 1. population and tagging ------------------------------------------------
  fb <- t[immigrant == TRUE]
  add("1 population", "Foreign born", "All ages", m(fb$w))
  add("1 population", "Naturalized citizens", "All ages", m(fb[citizen == 4, w]))
  add("1 population", "Noncitizens", "All ages", m(fb[citizen == 5, w]))
  add("2 tagging", "Tagged with legal status, all reasons (incl. naturalized >5 yrs)", "All ages", m(fb[legal_status_tag == 2, w]))
  add("2 tagging", "Tagged noncitizens (citizen == 5, reason != 1)", "All ages", m(fb[citizen == 5 & legal_status_tag == 2 & reason_legal != 1, w]))
  add("2 tagging", "Untagged foreign born (raked pool)", "All ages", m(fb[legal_status_tag == 3, w]),
      note = "Includes naturalized citizens who arrived within 5 years and met no other criterion")
  add("2 tagging", "Share of foreign born untagged (%)", "All ages", 100 * fb[legal_status_tag == 3, sum(w)] / sum(fb$w))
  reasons <- c("1 Citizen or national", "2 Entered before 1982", "3 Armed forces, government, veteran",
               "4 Cuba, arrived before 2017", "5 Cuba, in US more than 2 years", "6 SS, SSI, Medicare, TANF, TRICARE",
               "7 Householder in public/subsidized housing", "8 Licensed occupation", "9 Entered at 60+",
               "10 Likely H-1B", "11 Medicaid", "12 Relative of householder with status",
               "13 Relative in public/subsidized housing", "14 High-refugee country-year", "15 Enrolled in higher education")
  for (r in 1:15) add("2 tagging", paste0("First tagging reason: ", reasons[r]), "All ages", m(fb[legal_status_tag == 2 & reason_legal == r, w]))
  # CBO's version notes report two intermediate counts for the 2023 CPS
  housing_n <- fb$crit_housing_head_pub + fb$crit_housing_head_sub + fb$crit_housing_relative
  solely_housing <- fb$legal_status_tag == 2 & housing_n > 0 & fb$num_reasons == housing_n
  add("2 tagging", "Tagged solely on housing criteria", "All ages", m(fb$w[solely_housing]), 0.23, "2023 (CPS ASEC)",
      "CBO legal-status-model docs/version_notes.md", "CBO: 'about 230,000', about 0.6% of those tagged")
  add("2 tagging", "Tagged solely on housing criteria, share of all tagged (%)", "All ages",
      100 * sum(fb$w[solely_housing]) / fb[legal_status_tag == 2, sum(w)], 0.6, "2023 (CPS ASEC)", "CBO legal-status-model docs/version_notes.md")
  add("2 tagging", "Meets student criterion (enrolled, entered at 18+, within 5 years)", "All ages", m(fb[crit_higher_ed == TRUE, w]),
      0.30, "2023 (CPS ASEC)", "CBO legal-status-model docs/version_notes.md", "CBO: 'about 300,000' tagged on this criterion")
  add("2 tagging", "First tagging reason is student criterion", "All ages", m(fb[legal_status_tag == 2 & reason_legal == 15, w]),
      0.30, "2023 (CPS ASEC)", "CBO legal-status-model docs/version_notes.md")

  # ---- 3. OHSS controls and raking ------------------------------------------------------
  tot <- info$ohss$totals
  for (i in seq_len(nrow(tot))) add("3 OHSS controls", paste("OHSS", tot$source[i]), "All ages", tot$total[i] / 1e6, note = tot$reference[i])
  add("3 OHSS controls", "OHSS lawfully present noncitizens (LPR + refugees + asylees + INA)", "All ages", info$control$ohss_noncit_legal / 1e6)
  add("3 OHSS controls", "Control total for untagged pool (OHSS minus tagged)", "All ages", info$control$control_total / 1e6)
  add("3 OHSS controls", "Raking iterations", "All ages", info$rake$iterations, note = if (info$rake$converged) "converged" else "not converged at CBO's 50-iteration cap")
  neg <- info$margins[count < 0]
  for (i in seq_len(nrow(neg))) add("3 OHSS controls", paste0("Negative margin (tagged exceed OHSS): ", neg$dim[i], " ", neg$label[i]), "All ages",
                                    neg$count[i] / 1e6, note = sprintf("OHSS %.2f M vs tagged %.2f M", neg$reweighted_count[i] / 1e6, neg$tagged[i] / 1e6))
  add("3 OHSS controls", "Cells with tagged weight deflated (CBO step 7)", "All ages", nrow(info$negative_cells),
      note = "Count of age x sex x region cells, not millions")
  for (cs in c("tagged", "tagged, deflated", "split (0 < p < 1)", "p > 1, reassigned legal", "OFN, inflated cell", "OFN (p <= 0)"))
    add("3 OHSS controls", paste0("Foreign born by CBO step-7 case: ", cs), "All ages", m(fb[cbo_case == cs, w]))

  # ---- 4. results by age vs benchmarks -------------------------------------------------
  pp <- p[, .(age = A_AGE, w = wgt, p_lawful, legal_status, PRCITSHP, uninsured, NOW_MCAID)]
  g <- ls_age_groups(pp$age)
  cbo23 <- ls_cbo_cnip_ofn_2023(root)
  ohss22 <- ls_ohss_unauthorized_2022(root)
  for (k in names(g)) {
    s <- g[[k]]
    ofn_exp <- pp[s, sum(w * (1 - p_lawful))] / 1e6
    ofn_draw <- pp[s & legal_status == 3L, sum(w)] / 1e6
    add("4 results", "Not lawfully present (OFN), expected = sum(w * (1 - p_lawful))", k, ofn_exp,
        cbo23[[k]], "2023", "CBO projection of OFNs in civilian noninstitutionalized pop. (legal-status-model data/march_cnip_by_year_age_sex_and_status.csv)",
        "CBO's level includes its adjustment for CPS undercount of immigrants; ours does not")
    if (!is.null(ohss22) && k %in% names(ohss22))
      add("4 results", "Not lawfully present (OFN), expected", k, ofn_exp, ohss22[[k]], "Jan 2022",
          "OHSS, Estimates of the Unauthorized Immigrant Population, Jan 2018-Jan 2022, Table 4",
          "OHSS 'unauthorized' excludes some groups CBO counts as OFN (e.g. parolees, people with pending cases)")
    add("4 results", "Not lawfully present (OFN), drawn legal_status == 3", k, ofn_draw)
    add("4 results", "Lawfully present noncitizens, expected", k, pp[s & PRCITSHP == 5, sum(w * p_lawful)] / 1e6)
  }
  add("4 results", "Not lawfully present (OFN), expected", "All ages", pp[, sum(w * (1 - p_lawful))] / 1e6,
      11, "2015", "CBO WP 2019-02 (55087), HISIM2 data sources: 'about 11 million noncitizens not lawfully present'",
      "Earlier Borjas-style logical edits on the CPS, no undercount adjustment")
  add("4 results", "Naturalized citizens drawn as not lawfully present", "All ages", pp[PRCITSHP == 4 & legal_status == 3L, sum(w)] / 1e6,
      note = "From CBO step 7: recent naturalized left untagged, and tagged weight deflated in over-tagged cells")
  add("4 results", "Uninsured and not lawfully present, drawn", "Under 65", pp[age <= 64 & legal_status == 3L & uninsured == TRUE, sum(w)] / 1e6,
      5.8, "2036", "CBO, Federal Subsidies for Health Insurance 2026-2036 (July 2026), p. 17",
      "NOT comparable: CBO's 5.8 M is uninsured people ineligible for subsidies because of immigration status in 2036, which includes lawfully present immigrants barred by the 2025 reconciliation act")
  add("4 results", "Medicaid at interview and not lawfully present, drawn", "All ages", pp[legal_status == 3L & NOW_MCAID == 1, sum(w)] / 1e6,
      note = "Allowed by CBO's Medicaid exceptions (births, state child coverage, parolees)")

  # ---- 5. reproducibility -------------------------------------------------------------------
  add("5 run", "Seed", "All ages", info$seed, note = info$rng)

  out <- data.table::rbindlist(rows)
  out[, `:=`(value_m = round(value_m, 4), benchmark_m = round(benchmark_m, 4))]
  out[]
}
