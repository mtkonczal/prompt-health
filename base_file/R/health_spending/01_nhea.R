# =============================================================================
# 01_nhea.R
# National Health Expenditure Accounts (CMS) inputs for the MEPS alignment and
# the state factors.
#
#   read_nhe_service_source()  NHE2024.csv: spending by type of service x
#                              source of funds, 1960-2024, $ millions.
#   meps_consistent_benchmarks() MEPS-consistent NHEA personal health care
#                              benchmarks for a given year, built the way
#                              Bernard, Selden and Pylypchuk (2015) built theirs.
#   read_state_phi_per_enrollee() NHEA state-of-residence PHI per enrollee.
#
# Why a ratio method. NHEA personal health care (PHC) covers people MEPS never
# samples (nursing-home residents, the military, other institutions) and
# spending MEPS does not try to measure (non-patient hospital revenue, etc.).
# Bernard et al. (2012) reconciled the two sources cell by cell for 2007, and
# BSP (2015, p. 5) carried that reconciliation to 2010 "by applying the ratio
# of adjusted NHEA to unadjusted NHEA in 2007 within each service-payer cell."
# We do the same thing one step further: the ratio of BSP's published 2010
# MEPS-consistent benchmarks (their Table 1) to the 2010 NHEA in the current
# CMS vintage, applied to the current-vintage NHEA in the MEPS year.
# =============================================================================

# NHEA service sections that correspond to BSP's seven MEPS service types.
# BSP's "other medical equipment" is durable medical equipment only: they add
# non-prescription nondurables later, as a PHC "addition" outside the
# MEPS-consistent benchmarks (BSP Table 3), and we do not add them (see README).
nhe_service_map <- c(
  hospital                = "Total Hospital Expenditures",
  physician               = "Total Physician and Clinical Expenditures",
  other_providers         = "Total Other Professional Services Expenditures",
  dental                  = "Total Dental Services Expenditures",
  home_health             = "Total Home Health Care Expenditures",
  prescription_drugs      = "Total Prescription Drug Expenditures",
  other_medical_equipment = "Total Durable Medical Equipment Expenditures"
)

# NHEA payer rows -> BSP payer columns. BSP footnote to Table 1: their payer
# definitions match MEPS once "other private" is in PHI and "other public" in
# Medicaid, which current MEPS files already do.
nhe_payer_map <- list(
  oop               = "Out of pocket",
  phi               = "Private Health Insurance",
  medicare          = "Medicare",
  medicaid_chip     = c("Medicaid (Title XIX)", "CHIP (Title XIX and Title XXI)"),
  defense           = "Department of Defense",
  va                = "Department of Veterans Affairs",
  workers_comp      = "Workers' Compensation",
  other_federal     = c("Indian Health Services", "Maternal/Child Health|Federal", "Vocational Rehabilitation|Federal",
                        "Other Federal Programs*", "SAMHSA"),
  other_state_local = c("General Assistance", "Maternal/Child Health|State and Local",
                        "Vocational Rehabilitation|State and Local", "Other State and Local Programs**", "School Health"),
  other_source      = c("Worksite Health Care", "Other Private Revenues")
)

read_nhe_service_source <- function(nhe_csv) {
  stopifnot(file.exists(nhe_csv))
  # The CMS CSV is Windows-1252 encoded and the current release carries an
  # em-dash (byte 0x97) in a trailing NOTE row. Reading as "Latin-1" keeps every
  # byte a valid string so nchar() below does not fail on that byte under a
  # UTF-8 locale; the NOTE row is a footnote and is never used.
  raw <- data.table::fread(nhe_csv, header = FALSE, skip = 1, colClasses = "character", fill = TRUE,
                           strip.white = FALSE, encoding = "Latin-1")
  years <- suppressWarnings(as.integer(unlist(raw[1, -1])))
  raw <- raw[-1]
  # Walk the rows: a "Total ..." line (or a few section titles without "Total")
  # opens a section; indented rows are payers; deeper-indented "Federal" and
  # "State and Local" rows belong to the payer above them.
  section <- NA_character_; parent <- NA_character_
  out <- vector("list", nrow(raw))
  for (i in seq_len(nrow(raw))) {
    lab <- raw[[1]][i]
    indent <- nchar(lab) - nchar(sub("^ +", "", lab))
    name <- trimws(gsub('"', "", lab))
    if (name == "") next
    if (indent == 0) { section <- name; parent <- NA_character_; next }
    if (name %in% c("Federal", "State and Local")) {
      key <- paste0(parent, "|", name)
    } else {
      key <- name; parent <- name
    }
    vals <- suppressWarnings(as.numeric(gsub(",", "", unlist(raw[i, -1]))))
    out[[i]] <- data.table::data.table(section = section, payer = key, year = years, value_m = vals)
  }
  d <- data.table::rbindlist(out)
  d[!is.na(year)]
}

# MEPS-consistent benchmarks ($ billions) for `bench_year`, by BSP service x payer.
meps_consistent_benchmarks <- function(nhe, bench_year, bsp_csv) {
  bsp <- data.table::fread(bsp_csv)
  bsp_long <- data.table::melt(bsp, id.vars = "service", variable.name = "payer", value.name = "bsp_2010",
                               variable.factor = FALSE)
  cell <- function(yr) {
    data.table::rbindlist(lapply(names(nhe_service_map), function(s) {
      data.table::rbindlist(lapply(names(nhe_payer_map), function(pg) {
        rows <- nhe[section == nhe_service_map[[s]] & payer %in% nhe_payer_map[[pg]] & year == yr]
        data.table::data.table(service = s, payer = pg, value_b = sum(rows$value_m, na.rm = TRUE) / 1000,
                               n_rows = nrow(rows))
      }))
    }))
  }
  n10 <- cell(2010L); ny <- cell(bench_year)
  if (any(n10$n_rows == 0)) stop("NHEA rows not found for some cells; check nhe_service_map/nhe_payer_map.", call. = FALSE)
  b <- merge(bsp_long, n10[, .(service, payer, nhe_2010 = value_b)], by = c("service", "payer"))
  b <- merge(b, ny[, .(service, payer, nhe_y = value_b)], by = c("service", "payer"))
  # Ratio of MEPS-consistent to published NHEA in 2010. Where the 2010 NHEA cell
  # is empty or tiny (< $0.5 billion) the cell ratio is not informative, so we
  # use the payer-wide ratio instead.
  payer_ratio <- b[, .(r_payer = sum(bsp_2010) / sum(nhe_2010)), by = payer]
  b <- merge(b, payer_ratio, by = "payer")
  b[, ratio := data.table::fifelse(nhe_2010 >= 0.5, bsp_2010 / nhe_2010, r_payer)]
  b[, bench_b := ratio * nhe_y]
  b[, year := bench_year]
  b[]
}

# State PHI personal health care spending per enrollee, relative to the U.S.
# Averaged over `years` to damp single-year noise. The latest CMS release of
# the state-of-residence accounts ends in 2020; we stop at 2019 so the COVID
# utilization drop, which differed by state, does not drive the factors.
read_state_phi_per_enrollee <- function(state_csv, years = 2017:2019) {
  d <- data.table::fread(state_csv)
  ycols <- paste0("Y", years)
  us <- d[Group == "United States", rowMeans(.SD), .SDcols = ycols]
  st <- d[Group == "State", .(State_Name, phi_pe = rowMeans(.SD)), .SDcols = ycols]
  st[, rel_nhea := phi_pe / us]
  fips <- data.table::data.table(
    State_Name = c(datasets::state.name, "District of Columbia"),
    GESTFIPS = c(1L, 2L, 4L, 5L, 6L, 8L, 9L, 10L, 12L, 13L, 15L, 16L, 17L, 18L, 19L, 20L, 21L, 22L, 23L, 24L,
                 25L, 26L, 27L, 28L, 29L, 30L, 31L, 32L, 33L, 34L, 35L, 36L, 37L, 38L, 39L, 40L, 41L, 42L, 44L,
                 45L, 46L, 47L, 48L, 49L, 50L, 51L, 53L, 54L, 55L, 56L, 11L))
  st <- merge(st, fips, by = "State_Name", all.x = TRUE)
  if (anyNA(st$GESTFIPS) || nrow(st) != 51) stop("State crosswalk failed for NHEA state file.", call. = FALSE)
  st[]
}

# ---- Full NHEA benchmarks ("nhea_full" alignment) -----------------------------
# Alternative to the BSP MEPS-consistent benchmarks: scale MEPS cells to the
# full NHEA personal health care (PHC) amounts for the same service x payer
# cell, with no adjustment for people outside the MEPS universe
# (institutionalized, active military) or for spending MEPS does not aim to
# capture. This tests the reading of CBO's data paper (p. 26) that CBO scaled
# "reported spending amounts by payer and service categories to match NHEA
# aggregates."
#
# Cells: the same seven services and payers as the BSP benchmarks, except
# that "other medical equipment" here is durable medical equipment plus other
# non-durable medical products (MEPS VIS + OTH capture some of both). Two PHC
# services have no MEPS counterpart and are left out: nursing care facilities
# and continuing care retirement communities, and other health, residential
# and personal care. Their size is reported by nhea_phc_unmatched().
nhe_full_service_map <- list(
  hospital                = "Total Hospital Expenditures",
  physician               = "Total Physician and Clinical Expenditures",
  other_providers         = "Total Other Professional Services Expenditures",
  dental                  = "Total Dental Services Expenditures",
  home_health             = "Total Home Health Care Expenditures",
  prescription_drugs      = "Total Prescription Drug Expenditures",
  other_medical_equipment = c("Total Durable Medical Equipment Expenditures",
                              "Other Non-Durable Medical Products Expenditures")
)

nhea_full_benchmarks <- function(nhe, bench_year) {
  b <- data.table::rbindlist(lapply(names(nhe_full_service_map), function(s) {
    data.table::rbindlist(lapply(names(nhe_payer_map), function(pg) {
      rows <- nhe[section %in% nhe_full_service_map[[s]] & payer %in% nhe_payer_map[[pg]] & year == bench_year]
      if (!nrow(rows)) stop("NHEA cell not found: ", s, " x ", pg, call. = FALSE)
      data.table::data.table(service = s, payer = pg, bench_b = sum(rows$value_m, na.rm = TRUE) / 1000)
    }))
  }))
  b[, year := bench_year]
  b[]
}

# PHC total and the part in services with no MEPS counterpart ($ billions).
nhea_phc_unmatched <- function(nhe, yr) {
  tot <- nhe[section == "Personal Health Care" & payer %in% unlist(nhe_payer_map) & year == yr, sum(value_m, na.rm = TRUE)] / 1000
  um <- nhe[section %in% c("Total Nursing Care Facilities and Continuing Care Retirement Communities",
                           "Total Other Health, Residential, and Personal Care Expenditures") &
              payer %in% unlist(nhe_payer_map) & year == yr, sum(value_m, na.rm = TRUE)] / 1000
  c(phc_b = tot, unmatched_b = um)
}

# ---- Total-PHC benchmarks ("nhea_phc" alignment) ----------------------------------
# nhea_full plus the two PHC services MEPS has no counterpart for (nursing care
# facilities / CCRCs; other health, residential and personal care). Their
# spending is spread over MEPS people by scaling every cell of a payer by
# (PHC payer total / matched-cell payer total), so aligned MEPS sums to total
# NHEA personal health care. This is the strongest reading of CBO's "scaled to
# match NHEA aggregates"; CBO's 1.64x ratio is close to PHC / MEPS (see
# hs_test_2015 ratios).
nhea_phc_benchmarks <- function(nhe, bench_year) {
  b <- nhea_full_benchmarks(nhe, bench_year)
  phc <- nhe[section == "Personal Health Care" & year == bench_year,
             .(payer, value_b = value_m / 1000)]
  tot <- sapply(names(nhe_payer_map), function(pg) sum(phc[payer %in% nhe_payer_map[[pg]], value_b]))
  matched <- b[, .(m = sum(bench_b)), by = payer]
  b[, scale := tot[payer] / matched$m[match(payer, matched$payer)]]
  b[!is.finite(scale), scale := 1]
  b[, bench_b := bench_b * scale][, scale := NULL]
  b[]
}
