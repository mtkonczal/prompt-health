# =============================================================================
# 02_meps_read.R
# Read one MEPS-HC full-year consolidated file (FYC) and return a person table
# with harmonized covariates and spending by BSP service x payer cell.
#
# MEPS variable stems (FYC codebooks): <svc><payer><yy>, e.g. IPFPRV24 =
# inpatient facility payments by private insurance in 2024.
# =============================================================================

# OPR (other private) and OPU (other public) exist as separate payers only in
# older files (2015 here); newer files fold them into PRV and MCD. BSP's
# Table 1 note puts them with PHI and Medicaid, and so do we.
meps_payers <- c("SLF", "MCR", "MCD", "PRV", "VA", "TRI", "OFD", "STL", "WCP", "OSR", "OPR", "OPU")
meps_services <- c("OBV", "OBD", "OPF", "OPD", "ERF", "ERD", "IPF", "IPD", "DVT", "HHA", "HHN", "VIS", "OTH", "RX")

# MEPS event types -> BSP (Table 1) service types. Hospital is facility only;
# separately billing doctors in hospitals go with physicians (BSP notes a, b).
bsp_service_def <- list(
  hospital                = list(plus = c("IPF", "OPF", "ERF")),
  physician               = list(plus = c("OBD", "IPD", "OPD", "ERD")),
  other_providers         = list(plus = "OBV", minus = "OBD"),   # office-based non-physician providers
  dental                  = list(plus = "DVT"),
  home_health             = list(plus = c("HHA", "HHN")),
  prescription_drugs      = list(plus = "RX"),
  other_medical_equipment = list(plus = c("VIS", "OTH"))
)

# Payer groups used for scaling. The small public and private "other" payers
# are pooled: their MEPS cells are too thin for cell-by-cell scaling.
bsp_payer_groups <- list(
  oop = list(meps = "SLF", bsp = "oop"),
  phi = list(meps = c("PRV", "OPR"), bsp = "phi"),
  medicare = list(meps = "MCR", bsp = "medicare"),
  medicaid = list(meps = c("MCD", "OPU"), bsp = "medicaid_chip"),
  other = list(meps = c("VA", "TRI", "OFD", "STL", "WCP", "OSR"),
               bsp = c("defense", "va", "workers_comp", "other_federal", "other_state_local", "other_source"))
)

cell_names <- function() as.vector(outer(names(bsp_service_def), names(bsp_payer_groups), paste, sep = "__"))

read_meps_fyc <- function(dta_file, yy) {
  stopifnot(file.exists(dta_file))
  # Stata (.dta) for 2022-2024; SAS transport (.ssp) for 2015, the only format
  # AHRQ posts for that year besides ASCII.
  reader <- if (grepl("[.]ssp$", dta_file)) haven::read_xpt else haven::read_dta
  months <- c("JA", "FE", "MA", "AP", "MY", "JU", "JL", "AU", "SE", "OC", "NO", "DE")
  spend_vars <- as.vector(outer(meps_services, meps_payers, function(s, p) paste0(s, p, yy)))
  vars <- c("DUPERSID", "PANEL", paste0("PERWT", yy, "F"), "VARSTR", "VARPSU", "AGELAST", "SEX", "RACETHX",
            "HIDEG", "RTHLTH31", "RTHLTH42", "RTHLTH53",
            "DFHEAR42", "DFSEE42", "DFCOG42", "DFWLKC42", "DFDRSB42", "DFERND42",
            paste0(c("POVCAT", "POVLEV", "FAMSZE", "MCREV", "MCDEV", "PRVEV", "TRIEV", "UNINS", "INSCOV", "TOTEXP"), yy),
            paste0("PRI", months, yy), spend_vars)
  d <- data.table::as.data.table(haven::zap_labels(reader(dta_file, col_select = dplyr::any_of(vars))))
  data.table::setnames(d, sub(paste0(yy, "F?$"), "", names(d)))   # drop year suffix: PERWT24F -> PERWT, TOTEXP24 -> TOTEXP
  d <- d[PERWT > 0]   # positive-weight persons are the full-year population file
  short <- sub(paste0(yy, "$"), "", spend_vars)
  for (v in setdiff(short, names(d))) data.table::set(d, j = v, value = 0)   # payer not in this year's file

  # --- Spending by BSP service x payer group -----------------------------------
  for (s in names(bsp_service_def)) {
    for (g in names(bsp_payer_groups)) {
      pv <- bsp_payer_groups[[g]]$meps
      plus <- as.vector(outer(bsp_service_def[[s]]$plus, pv, paste0))
      val <- rowSums(d[, ..plus])
      if (!is.null(bsp_service_def[[s]]$minus)) {
        minus <- as.vector(outer(bsp_service_def[[s]]$minus, pv, paste0))
        val <- val - rowSums(d[, ..minus])
      }
      data.table::set(d, j = paste(s, g, sep = "__"), value = pmax(val, 0))
    }
  }
  cells <- cell_names()
  # Components are rounded to whole dollars in the PUF, so allow small gaps.
  gap <- d[, max(abs(rowSums(.SD) - TOTEXP)), .SDcols = cells]
  if (gap > 25) stop(sprintf("MEPS %s: service x payer cells do not add to TOTEXP (max gap $%.0f).", yy, gap), call. = FALSE)
  d[, (sub(paste0(yy, "$"), "", spend_vars)) := NULL]

  # --- Coverage -------------------------------------------------------------------
  pri <- paste0("PRI", months)
  d[, full_year_private := rowSums(.SD == 1) == 12, .SDcols = pri]
  d[, any_private := PRVEV == 1]
  # Hierarchical coverage groups used by BSP (2015, p. 6) for the high-cost
  # reweighting: ever Medicare, else ever Medicaid/CHIP, else ever private
  # (TRICARE counts as private there), else full-year uninsured.
  d[, cov_group := data.table::fcase(MCREV == 1, "medicare", MCDEV == 1, "medicaid",
                                     PRVEV == 1 | TRIEV == 1, "private", UNINS == 1, "uninsured",
                                     default = "private")]
  d[, (pri) := NULL]

  # --- Harmonized covariates (same codings as the CPS side, 05_impute.R) ----------
  d[, age := AGELAST]
  d[, female := as.integer(SEX == 2)]
  # RACETHX: 1 Hispanic, 2 NH white only, 3 NH Black only, 4 NH Asian only, 5 NH other or multiple
  d[, race := factor(RACETHX, 1:5, c("hispanic", "white", "black", "asian", "other"))]
  # Self-reported health at the start of the year (round 3 for the continuing
  # panel, round 1 for the new one), falling back to later rounds if missing.
  # Start-of-year health is the closest analog to the CPS question, which is
  # asked in February-April of the year HISIM2 simulates.
  h <- d[, data.table::fifelse(RTHLTH31 %in% 1:5, RTHLTH31, data.table::fifelse(RTHLTH42 %in% 1:5, RTHLTH42, RTHLTH53))]
  d[, health := factor(data.table::fcase(h == 1, "excellent", h == 2, "verygood", h == 3, "good", h %in% 4:5, "fairpoor",
                                         default = "verygood"), c("excellent", "verygood", "good", "fairpoor"))]
  # Disability: any of the six ACS-style items, which the CPS asks in the same
  # words (PEDIS*). The CPS asks them only of people 15 and older, so we
  # restrict the MEPS flag to the same ages.
  dis <- c("DFHEAR42", "DFSEE42", "DFCOG42", "DFWLKC42", "DFDRSB42", "DFERND42")
  d[, disabled := as.integer(age >= 15 & rowSums(.SD == 1) > 0), .SDcols = dis]
  # Education, adults 19+. HIDEG 7 ("other degree") is mostly associate degrees.
  d[, educ := factor(data.table::fcase(age < 19, "child", HIDEG %in% 1, "lt_hs", HIDEG %in% 2:3, "hs",
                                       HIDEG %in% 7, "assoc", HIDEG %in% 4:6, "ba_plus", default = "hs"),
                     c("child", "lt_hs", "hs", "assoc", "ba_plus"))]
  d[, famsize := factor(data.table::fcase(FAMSZE <= 1, "1", FAMSZE == 2, "2", FAMSZE %in% 3:4, "3-4", default = "5+"),
                        c("1", "2", "3-4", "5+"))]
  # Family income as a percentage of the Census poverty threshold.
  d[, pov := factor(data.table::fcase(POVLEV < 100, "lt100", POVLEV < 200, "100-199", POVLEV < 400, "200-399",
                                      default = "400+"), c("lt100", "100-199", "200-399", "400+"))]
  d[, yy := yy]
  d[]
}
