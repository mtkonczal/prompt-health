# =============================================================================
# 06_taxes_eligibility.R
# Taxes, ACA MAGI, and Medicaid / CHIP / premium tax credit eligibility from
# PolicyEngine-US, run on CBO's tax units.
#
#   p <- add_taxes_eligibility(p, root)
#
# What it does
#   1. Rebuilds person-level income components in CBO's categories with the
#      same code the tax-unit model uses (tax_units/R/3a_compute_incomes.R), so
#      the dollars PolicyEngine sees are the dollars that formed the tax units.
#   2. Exports one row per person (CSV) with ids, roles, demographics, income
#      and immigration status to data/processed/base_file/policyengine/.
#   3. Calls base_file/policyengine/run_pe.py with the project venv's python.
#   4. Reads the results back, merges 1:1 on pid (fails loudly otherwise), and
#      builds disposable income at the tax-unit and HIU level.
#
# Timing. CPS ASEC 2026 incomes are for calendar 2025. Taxes are computed for
# tax year 2025. Eligibility is computed for coverage year 2026 under 2026 law
# with the same 2025 dollar incomes (no uprating): HISIM2's projection step
# uprates incomes later. Holding nominal incomes fixed while 2026 poverty
# guidelines rise (about 2-3%) pushes some people slightly lower relative to
# the FPL than they would be with 2026 incomes, so it modestly overstates
# eligibility relative to a properly projected 2026 file.
#
# New columns all start with pe_. See base_file/policyengine/README.md.
# =============================================================================

# The CPS doesn't say which dividends are qualified (taxed at capital gains rates). Everyone gets the national share:
# $336.070B of $504.225B in ordinary dividends, tax year 2023. IRS SOI Publication 1304, Table 1.4 (23in14ar.xls). It was 76.0% in 2022.
PE_QUALIFIED_DIVIDEND_SHARE <- 336070296 / 504224981

# Income components in CBO's categories, one row per person, keyed by
# (PH_SEQ, A_LINENO). Uses CBO's own 3a code so the categories match the tax
# units, plus the few source codes PolicyEngine needs that CBO does not use
# (Roth distributions, reason for Social Security, college enrollment, SPM unit).
pe_income_components <- function(raw_dir, root) {
  env <- new.env()
  for (f in sort(list.files(file.path(root, "tax_units/R"), pattern = "\\.R$", full.names = TRUE))) {
    sys.source(f, envir = env)
  }
  p_file <- file.path(raw_dir, "csv", "pppub26.csv")
  if (!file.exists(p_file)) stop("Cannot find ", p_file, call. = FALSE)
  income_cols <- c("ern_val", "ern_srce", "ws_val", "se_val", "frm_val", "oi_val", "oi_off",
                   "wsal_val", "semp_val", "frse_val", "trdint_val", "div_val", "rnt_val",
                   "ann_val", "int_val", "dst_val1", "dst_val2", "dst_val1_yng", "dst_val2_yng",
                   "dbtn_val", "pen_val1", "pen_val2", "pen_sc1", "pen_sc2", "pnsn_val",
                   "dis_val1", "dis_val2", "dis_sc1", "dis_sc2", "dsab_val",
                   "sur_val1", "sur_val2", "sur_sc1", "sur_sc2", "srvs_val",
                   "ss_val", "ssi_val", "vet_val", "wc_val", "uc_val", "fin_val", "csp_val",
                   "ed_val", "paw_val", "paw_typ", "rint_val1", "rint_val2", "cap_val",
                   "ptotval", "pothval")
  extra_cols <- c("ph_seq", "a_lineno", "a_age", "a_maritl",
                  "dst_sc1", "dst_sc2", "dst_sc1_yng", "dst_sc2_yng",
                  "resnss1", "resnss2", "a_hscol", "spm_id")
  hdr <- tolower(names(data.table::fread(p_file, nrows = 0)))
  want <- unique(c(extra_cols, income_cols))
  miss <- setdiff(want, hdr)
  if (length(miss) > 0) stop("Not in the person file: ", paste(miss, collapse = ", "), call. = FALSE)

  d <- data.table::fread(p_file, showProgress = FALSE,
                         select = names(data.table::fread(p_file, nrows = 0))[hdr %in% want])
  data.table::setnames(d, tolower(names(d)))
  d <- env$compute_incomes(d)   # CBO 3a: asserts its components add back to PTOTVAL

  # Roth distributions are not taxable; CPS DST_SC* code 3 = Roth IRA.
  # DST_VAL1/2 cover ages 58+, DST_VAL*_YNG ages under 58 (Census leaves the
  # latter out of money income; the IRS does not).
  d[, roth_dist := dst_val1 * (dst_sc1 == 3) + dst_val2 * (dst_sc2 == 3) +
                   dst_val1_yng * (dst_sc1_yng == 3) + dst_val2_yng * (dst_sc2_yng == 3)]
  d[, taxable_dist := distributions + early_dstrbns - roth_dist]

  d[, .(PH_SEQ = ph_seq, A_LINENO = a_lineno, SPM_ID = spm_id, A_HSCOL = a_hscol,
        RESNSS1 = resnss1, RESNSS2 = resnss2,
        inc_wage = wage,
        inc_se_nonfarm = selfemp - farm_selfemp,
        inc_se_farm = farm_selfemp,
        inc_interest = interest,
        inc_dividends = dividends,
        inc_rents = rents,
        inc_estate_trust = est_trust,
        # Private pensions and annuities, excluding account distributions.
        inc_pension_private = pvt_retrmnt - distributions,
        inc_pension_public = fed_retrmnt + stateloc_retrmnt,
        inc_pension_military = miltry_retrmnt,
        inc_dist_taxable = taxable_dist,
        inc_dist_roth = roth_dist,
        inc_ss = ssb,
        inc_rr = rr_pension,
        inc_ssi = ssi,
        inc_uc = uc,
        inc_wc = wc,
        inc_vet = va_benefits,
        inc_child_support = child_support,
        inc_alimony = alimony,
        inc_pga = pga,
        inc_other_taxable = other,
        inc_capital_gains = cap_gains)]
}

# PolicyEngine immigration status from whatever the base file has.
#   legal_status (1 U.S.-born citizen, 2 lawfully present incl. naturalized,
#   3 not lawfully present) -> preferred.
#   lawful_present (logical) -> next.
#   otherwise placeholder from PRCITSHP: citizens are citizens, every noncitizen
#   is treated as a lawful permanent resident (overstates eligibility for the
#   unauthorized population, roughly 11-14 million people).
# Within "lawfully present", naturalized citizens (PRCITSHP 4) and the
# U.S.-born-abroad stay CITIZEN; other noncitizens become LEGAL_PERMANENT_RESIDENT.
# The 5-year bar then runs off years since entry (PEINUSYR), which is the date
# of arrival, not of LPR status: a simplification that understates the bar.
pe_immigration <- function(p) {
  citizen <- p$PRCITSHP %in% 1:4
  if ("legal_status" %in% names(p)) {
    ls <- p$legal_status
    if (anyNA(ls) || !all(ls %in% 1:3)) stop("legal_status must be 1, 2 or 3 for everyone", call. = FALSE)
    status <- data.table::fcase(ls == 1L, "CITIZEN",
                                ls == 2L & citizen, "CITIZEN",
                                ls == 2L & !citizen, "LEGAL_PERMANENT_RESIDENT",
                                ls == 3L, "UNDOCUMENTED")
    src <- "legal_status"
  } else if ("lawful_present" %in% names(p)) {
    lp <- p$lawful_present
    if (anyNA(lp)) stop("lawful_present has missing values", call. = FALSE)
    status <- data.table::fcase(lp & citizen, "CITIZEN",
                                lp & !citizen, "LEGAL_PERMANENT_RESIDENT",
                                !lp, "UNDOCUMENTED")
    src <- "lawful_present"
  } else {
    status <- data.table::fifelse(citizen, "CITIZEN", "LEGAL_PERMANENT_RESIDENT")
    src <- "placeholder"
  }
  if (any(status == "UNDOCUMENTED" & citizen)) warning("Some citizens (PRCITSHP 1-4) are coded not lawfully present", call. = FALSE)
  list(status = status, source = src)
}

# Years since U.S. entry at 2026 from PEINUSYR interval codes (midpoints).
pe_years_since_entry <- function(peinusyr, year = 2026) {
  start <- data.table::fcase(peinusyr == 1L, 1945, peinusyr == 2L, 1955, peinusyr == 3L, 1962,
                             peinusyr == 4L, 1967, peinusyr == 5L, 1972, peinusyr == 6L, 1977,
                             peinusyr >= 7L & peinusyr <= 28L, 1980 + 2 * (peinusyr - 7) + 0.5,
                             peinusyr == 29L, 2025, default = NA_real_)
  out <- floor(year - start)
  out[is.na(out)] <- 0   # NIU = born in the U.S.; not used for citizens
  out
}

add_taxes_eligibility <- function(p, root, raw_dir = NULL,
                                  work_dir = file.path(root, "data/processed/base_file/policyengine"),
                                  python = file.path(root, "base_file/policyengine/.venv/bin/python"),
                                  script = file.path(root, "base_file/policyengine/run_pe.py"),
                                  sample_households = NULL, mtr = TRUE) {
  stopifnot(data.table::is.data.table(p))
  need <- c("pid", "PH_SEQ", "A_LINENO", "PEPAR1", "PEPAR2", "A_AGE", "A_SEX", "PRCITSHP", "PEINUSYR",
            "PRDISFLG", "PEDISEYE", "A_ENRLW", "A_FTPT", "GESTFIPS", "NOW_MCARE", "PF_SEQ",
            "tu_id", "status_on_tax_return", "hiu_id", "wgt", "PTOTVAL")
  miss <- setdiff(need, names(p))
  if (length(miss) > 0) stop("add_taxes_eligibility: p lacks ", paste(miss, collapse = ", "), call. = FALSE)
  # Carry legal status through when the legal-status step (07) has run, so
  # pe_immigration() uses it instead of the placeholder. (Fix 2026-11-25: the
  # column list above omitted it, so the placeholder was always used.)
  need <- c(need, intersect(c("legal_status", "lawful_present"), names(p)))
  if (anyDuplicated(p$pid)) stop("pid is not unique", call. = FALSE)
  if (!file.exists(python)) stop("No python at ", python, ". See base_file/policyengine/README.md to build the venv.", call. = FALSE)
  if (is.null(raw_dir)) raw_dir <- tail(sort(Sys.glob(file.path(root, "data/raw/census_asec/asec2026_*"))), 1)
  if (length(raw_dir) == 0 || !dir.exists(raw_dir)) stop("No ASEC 2026 raw folder found", call. = FALSE)
  dir.create(work_dir, showWarnings = FALSE, recursive = TRUE)

  # ---- Income components ------------------------------------------------------
  inc <- pe_income_components(raw_dir, root)
  x <- merge(p[, ..need], inc, by = c("PH_SEQ", "A_LINENO"), all.x = TRUE, sort = FALSE)
  if (nrow(x) != nrow(p) || anyNA(x$inc_wage)) stop("Income components did not merge 1:1 onto p", call. = FALSE)
  # The CBO wage concept must equal Census WSAL_VAL (CBO asserts this too).
  if ("WSAL_VAL" %in% names(p)) {
    chk <- merge(x[, .(pid, inc_wage)], p[, .(pid, WSAL_VAL)], by = "pid")
    if (chk[, any(abs(inc_wage - WSAL_VAL) > 0.5)]) stop("Wage components disagree with WSAL_VAL", call. = FALSE)
  }

  if (!is.null(sample_households)) {
    set.seed(20261124)
    keep_h <- sample(unique(x$PH_SEQ), sample_households)
    x <- x[PH_SEQ %in% keep_h]
  }

  # ---- Entities -----------------------------------------------------------------
  # Tax unit: CBO's main return (tu_id). Dependents who also file their own
  # return are kept only as dependents on the main return; their own returns
  # are not simulated (small tax, and the ACA counts a dependent's income in
  # household income only if they must file, which PolicyEngine's Medicaid
  # household-income rule tests separately).
  role <- data.table::fcase(x$status_on_tax_return == "head", "HEAD",
                            x$status_on_tax_return == "spouse", "SPOUSE",
                            x$status_on_tax_return %in% c("qualifying child", "qualifying relative"), "DEPENDENT")
  if (anyNA(role)) stop("Unknown status_on_tax_return values", call. = FALSE)
  x[, tax_unit_role := role]
  bad_units <- x[, .(h = sum(tax_unit_role == "HEAD"), s = sum(tax_unit_role == "SPOUSE")), by = tu_id][h != 1 | s > 1]
  if (nrow(bad_units) > 0) {
    # CBO's code can put two heads in one unit (tax_units/README.md, quirk 9).
    # Keep the older as head and make the other a dependent.
    cat(sprintf("  %d tax unit(s) without exactly one head and at most one spouse; fixing by age\n", nrow(bad_units)))
    data.table::setorder(x, tu_id, -A_AGE)
    x[tu_id %in% bad_units$tu_id & tax_unit_role == "HEAD", tax_unit_role := data.table::fifelse(seq_len(.N) == 1L, "HEAD", "DEPENDENT"), by = tu_id]
    still <- x[, .(h = sum(tax_unit_role == "HEAD"), s = sum(tax_unit_role == "SPOUSE")), by = tu_id][h != 1 | s > 1]
    if (nrow(still) > 0) stop("Tax units still malformed after fix: ", nrow(still), call. = FALSE)
  }
  # Marital unit: the head and spouse of a joint return; everyone else alone.
  x[, marital_key := data.table::fifelse(tax_unit_role %in% c("HEAD", "SPOUSE"), paste0("t", tu_id), paste0("p", pid))]
  x[, has_spouse_tu := any(tax_unit_role == "SPOUSE"), by = tu_id]
  x[tax_unit_role == "HEAD" & !has_spouse_tu, marital_key := paste0("p", pid)]
  # Family: the CPS family (PF_SEQ within the household). SPM unit: Census SPM_ID.
  x[, family_key := PH_SEQ * 100 + PF_SEQ]
  if (anyNA(x$SPM_ID)) stop("Missing SPM_ID", call. = FALSE)

  imm <- pe_immigration(x)
  x[, immigration_status := imm$status]

  # Social Security by reason (RESNSS1, first reason). Type matters only for
  # Medicare's SSDI route; taxation is the same for every type.
  x[, ss_type := data.table::fcase(RESNSS1 == 1L, "retirement", RESNSS1 == 2L, "disability",
                                   RESNSS1 %in% c(3L, 5L), "survivors", RESNSS1 %in% c(4L, 6L, 7L), "dependents",
                                   A_AGE >= 62, "retirement", default = "disability")]

  out <- x[, .(
    person_id = as.integer(pid),
    household_id = as.integer(PH_SEQ),
    tax_unit_id = as.integer(tu_id),
    marital_unit_id = as.integer(factor(marital_key)),
    family_id = as.integer(factor(family_key)),
    spm_unit_id = as.integer(factor(SPM_ID)),
    tax_unit_role,
    parent_1_id = as.integer(data.table::fifelse(PEPAR1 > 0, PH_SEQ * 100 + PEPAR1, 0)),
    parent_2_id = as.integer(data.table::fifelse(PEPAR2 > 0, PH_SEQ * 100 + PEPAR2, 0)),
    age = A_AGE,
    is_female = A_SEX == 2L,
    state_fips = GESTFIPS,
    weight = wgt,
    is_disabled = PRDISFLG == 1L,
    is_blind = PEDISEYE == 1L,
    is_full_time_college_student = A_ENRLW == 1L & A_FTPT == 1L & A_HSCOL == 2L,
    immigration_status,
    years_since_us_entry = data.table::fifelse(PRCITSHP == 5L | immigration_status != "CITIZEN",
                                               pe_years_since_entry(PEINUSYR), 0),
    reports_medicare = NOW_MCARE == 1L,
    receives_ssi = inc_ssi > 0,
    # income, calendar 2025 dollars
    employment_income = inc_wage,
    self_employment_income = inc_se_nonfarm,
    farm_income = inc_se_farm,
    taxable_interest_income = inc_interest,
    qualified_dividend_income = PE_QUALIFIED_DIVIDEND_SHARE * inc_dividends,
    non_qualified_dividend_income = (1 - PE_QUALIFIED_DIVIDEND_SHARE) * inc_dividends,
    rental_income = inc_rents,
    estate_income = inc_estate_trust,
    taxable_private_pension_income = inc_pension_private,
    taxable_public_pension_income = inc_pension_public,
    military_retirement_pay = inc_pension_military,
    taxable_ira_distributions = inc_dist_taxable,
    tax_exempt_ira_distributions = inc_dist_roth,
    social_security_retirement = (ss_type == "retirement") * inc_ss + inc_rr,
    social_security_disability = (ss_type == "disability") * inc_ss,
    social_security_survivors = (ss_type == "survivors") * inc_ss,
    social_security_dependents = (ss_type == "dependents") * inc_ss,
    ssi_reported = inc_ssi,
    unemployment_compensation = inc_uc,
    workers_compensation = inc_wc,
    veterans_benefits = inc_vet,
    child_support_received = inc_child_support,
    alimony_income = inc_alimony,
    miscellaneous_income = inc_other_taxable,
    long_term_capital_gains = inc_capital_gains
  )]
  if (anyNA(out)) stop("Missing values in the PolicyEngine export: ", paste(names(out)[sapply(out, anyNA)], collapse = ", "), call. = FALSE)

  stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
  in_csv  <- file.path(work_dir, sprintf("pe_input_%s.csv", stamp))
  out_csv <- file.path(work_dir, sprintf("pe_output_%s.csv", stamp))
  data.table::fwrite(out, in_csv)
  cat(sprintf("  Exported %s people to %s (immigration source: %s)\n",
              format(nrow(out), big.mark = ","), basename(in_csv), imm$source))

  # ---- Run PolicyEngine -----------------------------------------------------------
  t0 <- Sys.time()
  # mtr = FALSE skips the two +$100 wage runs (about 18 of the 28 minutes);
  # the marginal-rate columns are then NA.
  status <- system2(python, c(shQuote(script), "--input", shQuote(in_csv), "--output", shQuote(out_csv),
                              "--jobs", Sys.getenv("PE_JOBS", "2"), if (!mtr) "--no-mtr"))
  if (!identical(status, 0L) || !file.exists(out_csv)) stop("run_pe.py failed (exit status ", status, ")", call. = FALSE)
  cat(sprintf("  PolicyEngine run took %.1f minutes\n", as.numeric(difftime(Sys.time(), t0, units = "mins"))))

  res <- data.table::fread(out_csv)
  data.table::setnames(res, "person_id", "pid")
  if (anyDuplicated(res$pid)) stop("Duplicate pid in PolicyEngine output", call. = FALSE)
  if (nrow(res) != nrow(out) || !setequal(res$pid, out$person_id)) stop("PolicyEngine output does not match the export 1:1", call. = FALSE)
  if (anyNA(res)) stop("Missing values in PolicyEngine output: ", paste(names(res)[sapply(res, anyNA)], collapse = ", "), call. = FALSE)
  # Marginal rates exist only for heads and spouses (Python writes -99 otherwise).
  for (v in c("pe_fed_mtr_wages", "pe_fed_payroll_mtr_wages")) data.table::set(res, which(res[[v]] == -99), v, NA_real_)

  # ---- Disposable income ------------------------------------------------------------
  # Pre-tax income is Census money income (PTOTVAL, cash incomes as reported,
  # excluding capital gains and under-58 retirement withdrawals). Taxes are
  # PolicyEngine's: federal income tax after all refundable credits except the
  # premium tax credit, state income tax after credits, employee payroll tax,
  # and self-employment tax. Income taxes are tax-unit liabilities and are
  # charged to the HIU of the unit's head.
  r <- merge(x[, .(pid, tu_id, hiu_id, tax_unit_role, PTOTVAL)], res, by = "pid", sort = FALSE)
  r[, unit_tax := data.table::fifelse(tax_unit_role == "HEAD", pe_fed_income_tax + pe_state_income_tax, 0)]
  # Each worker owes their own FICA, state payroll taxes and self-employment tax. The Additional Medicare Tax is on the head's and spouse's combined
  # earnings, so it is split between them by earnings.
  r[, amt_base := (tax_unit_role %in% c("HEAD", "SPOUSE")) * (pmax(pe_wages, 0) + pmax(pe_taxable_self_employment, 0))]
  r[, amt_share := if (sum(amt_base) > 0) amt_base / sum(amt_base) else as.numeric(tax_unit_role == "HEAD"), by = tu_id]
  r[, person_tax := pe_employee_payroll_tax_person + pe_state_payroll_tax_person + pe_self_employment_tax_person + pe_additional_medicare_tax_tu * amt_share]
  # The parts must add up to PolicyEngine's total for the return.
  gap <- r[, .(d = sum(pe_employee_payroll_tax_person + pe_state_payroll_tax_person) + pe_additional_medicare_tax_tu[1] - pe_employee_payroll_tax_tu[1]), by = tu_id]
  if (max(abs(gap$d)) > 1) stop(sprintf("Payroll taxes by person don't add up to the return's total (largest gap $%.2f).", max(abs(gap$d))), call. = FALSE)
  r[, pe_disposable_income_tu := sum(PTOTVAL) - sum(person_tax) - sum(unit_tax), by = tu_id]
  r[, pe_disposable_income_hiu := sum(PTOTVAL) - sum(person_tax) - sum(unit_tax), by = hiu_id]
  r[, c("tu_id", "hiu_id", "tax_unit_role", "PTOTVAL", "unit_tax", "person_tax", "amt_base", "amt_share") := NULL]
  r[, pe_immigration_status := x$immigration_status[match(pid, x$pid)]]
  r[, pe_immigration_source := imm$source]
  r[, pe_run_stamp := stamp]

  # ---- Merge back ----------------------------------------------------------------------
  drop <- intersect(setdiff(names(r), "pid"), names(p))
  if (length(drop) > 0) p <- p[, !drop, with = FALSE]
  n0 <- nrow(p)
  p <- merge(p, r, by = "pid", all.x = is.null(sample_households), sort = FALSE)
  if (is.null(sample_households) && (nrow(p) != n0 || anyNA(p$pe_agi))) stop("Merge of PolicyEngine results is not 1:1", call. = FALSE)
  data.table::setorder(p, PH_SEQ, A_LINENO)
  p[]
}

# ---- Validation ----------------------------------------------------------------------
# Prints diagnostics and returns them as a list of tables. Weighted with wgt.
validate_taxes_eligibility <- function(p, out_dir = NULL) {
  stopifnot("pe_agi" %in% names(p))
  b <- function(x) round(x / 1e9, 1)
  m <- function(x) round(x / 1e6, 2)
  heads <- p[status_on_tax_return == "head"]

  # Tax-unit totals: one row per tax unit, weighted by the head's person weight.
  tax_tot <- heads[, .(
    tax_units_m = m(sum(wgt)),
    agi_bn = b(sum(wgt * pe_agi)),
    aca_magi_bn = b(sum(wgt * pe_aca_magi)),
    fed_income_tax_bn = b(sum(wgt * pe_fed_income_tax)),
    fed_income_tax_before_refundable_bn = b(sum(wgt * pe_fed_income_tax_before_refundable)),
    eitc_bn = b(sum(wgt * pe_eitc)),
    refundable_ctc_bn = b(sum(wgt * pe_refundable_ctc)),
    state_income_tax_bn = b(sum(wgt * pe_state_income_tax)),
    returns_with_positive_tax_m = m(sum(wgt * (pe_fed_income_tax > 0)))
  )]
  pay <- p[, .(employee_payroll_tax_bn = b(sum(wgt * pe_employee_payroll_tax_person)),
               self_employment_tax_bn = b(sum(wgt * pe_self_employment_tax_person)))]
  census <- p[, .(census_agi_bn_all_persons = b(sum(wgt * AGI)), census_fedtax_bn_all_persons = b(sum(wgt * FEDTAX_AC)),
                  census_statetax_bn = b(sum(wgt * STATETAX_A)), census_fica_bn = b(sum(wgt * FICA)))]
  cat("\nTax year 2025 totals (tax units weighted by the head's weight; $ billions, millions of units):\n")
  print(cbind(tax_tot, pay))
  cat("Census ASEC tax-model totals on the same file, summed over persons (for orientation only):\n")
  print(census)

  fs <- heads[, .(units_m = m(sum(wgt))), by = .(cbo = tu_filing_status, pe = pe_filing_status)][order(cbo, pe)]
  cat("\nFiling status, CBO tax-unit model vs PolicyEngine (millions of units):\n"); print(fs)

  mtr <- p[status_on_tax_return %in% c("head", "spouse") & pe_wages > 0,
           .(workers_m = m(sum(wgt)), mean_fed_mtr = round(weighted.mean(pe_fed_mtr_wages, wgt), 3),
             mean_fed_payroll_mtr = round(weighted.mean(pe_fed_payroll_mtr_wages, wgt), 3),
             share_negative = round(weighted.mean(pe_fed_mtr_wages < 0, wgt), 3))]
  cat("\nFederal marginal income tax rate on wages (+$100), heads and spouses with wages:\n"); print(mtr)

  # ---- Eligibility, under 65 ----------------------------------------------------------
  u <- p[A_AGE < 65]
  u[, age_grp := data.table::fifelse(A_AGE < 19, "child 0-18", "adult 19-64")]
  pop <- sum(u$wgt)
  elig <- u[, .(people_m = m(sum(wgt)),
                medicaid_elig_m = m(sum(wgt * pe_medicaid_eligible)),
                chip_elig_m = m(sum(wgt * pe_chip_eligible)),
                ptc_elig_m = m(sum(wgt * pe_ptc_eligible)),
                ptc_bn_if_all_enroll = b(sum(wgt * pe_ptc_amount_tu * (status_on_tax_return == "head")))),
            by = age_grp]
  tot <- u[, .(age_grp = "all under 65", people_m = m(sum(wgt)),
               medicaid_elig_m = m(sum(wgt * pe_medicaid_eligible)),
               chip_elig_m = m(sum(wgt * pe_chip_eligible)),
               ptc_elig_m = m(sum(wgt * pe_ptc_eligible)),
               ptc_bn_if_all_enroll = b(sum(wgt * pe_ptc_amount_tu * (status_on_tax_return == "head"))))]
  elig <- rbind(elig, tot)
  elig[, `:=`(medicaid_share = round(medicaid_elig_m / people_m, 3), chip_share = round(chip_elig_m / people_m, 3))]
  cat("\nCoverage year 2026 eligibility, people under 65 (millions):\n"); print(elig)
  cat("CBO 2019 data paper benchmark (2015 sample): about 30% of under-65 people Medicaid-eligible, about 5% CHIP-eligible.\n")

  cat_tab <- u[pe_medicaid_eligible == TRUE, .(people_m = m(sum(wgt))), by = .(pe_medicaid_group, pe_medicaid_category)][order(pe_medicaid_group, -people_m)]
  cat("\nMedicaid-eligible under 65 by group and PolicyEngine category (millions):\n"); print(cat_tab)

  # Reporting vs. eligibility: the two error types the Medicaid undercount
  # adjustment needs. cov_medicaid = NOW_MCAID (Medicaid, CHIP or other
  # means-tested coverage at interview), so compare it with Medicaid OR CHIP.
  u[, pub_elig := pe_medicaid_eligible | pe_chip_eligible]
  rep <- u[, .(people_m = m(sum(wgt)),
               report_mcaid_m = m(sum(wgt * (cov_medicaid == 1))),
               report_but_inelig_m = m(sum(wgt * (cov_medicaid == 1 & !pub_elig))),
               elig_but_not_report_m = m(sum(wgt * (cov_medicaid == 0 & pub_elig))),
               elig_and_uninsured_m = m(sum(wgt * (uninsured == 1 & pub_elig))),
               elig_with_esi_m = m(sum(wgt * (cov_esi == 1 & pub_elig)))), by = age_grp]
  rep[, share_reporters_inelig := round(report_but_inelig_m / report_mcaid_m, 3)]
  cat("\nCPS Medicaid/CHIP reporting (NOW_MCAID) vs PolicyEngine Medicaid-or-CHIP eligibility, under 65 (millions):\n"); print(rep)

  why <- u[cov_medicaid == 1 & !pub_elig, .(people_m = m(sum(wgt))),
           by = .(reason = data.table::fcase(pe_immigration_status == "UNDOCUMENTED", "immigration status",
                                             pe_medicaid_income_level <= 1.38, "income <= 138% FPL, categorically ineligible (non-expansion state adult etc.)",
                                             pe_medicaid_income_level <= 2.5, "income 138-250% FPL",
                                             pe_medicaid_income_level <= 4, "income 250-400% FPL",
                                             default = "income > 400% FPL"))][order(-people_m)]
  cat("\nWhy reporters are ineligible (under 65, millions):\n"); print(why)

  ptc <- u[, .(ptc_elig_m = m(sum(wgt * pe_ptc_eligible)),
               ptc_elig_reports_marketplace_m = m(sum(wgt * (pe_ptc_eligible & cov_marketplace == 1))),
               ptc_elig_reports_subsidized_mkt_m = m(sum(wgt * (pe_ptc_eligible & cov_marketplace_sub == 1))),
               subsidized_mkt_reporters_m = m(sum(wgt * (cov_marketplace_sub == 1))),
               ptc_elig_with_esi_m = m(sum(wgt * (pe_ptc_eligible & cov_esi == 1))),
               ptc_elig_uninsured_m = m(sum(wgt * (pe_ptc_eligible & uninsured == 1))))]
  # PolicyEngine is given no ESI information, so the count above includes people
  # whom an offer of affordable employer coverage would disqualify. Two bounds:
  # net of current ESI coverage, and net of ESI coverage, offer or eligibility.
  esi_any <- u$cov_esi == 1 | u$ESIOFFER == 1 | u$ESICOULD == 1
  ptc[, `:=`(ptc_elig_no_current_esi_m = m(u[, sum(wgt * (pe_ptc_eligible & cov_esi == 0))]),
             ptc_elig_no_esi_or_offer_m = m(sum(u$wgt * (u$pe_ptc_eligible & !esi_any))))]
  cat("\nPremium tax credit eligibility (2026 rules; PolicyEngine sees no ESI), under 65 (millions):\n"); print(ptc)
  cat("CBO July 2026 baseline benchmark: 14.37 million subsidized Marketplace and BHP enrollees in 2026 (Figure 16);\n",
      "premium tax credit outlays $88.5 billion plus revenue reductions $16.9 billion in fiscal 2026 (Table A-1).\n", sep = "")

  fpl <- u[, .(people_m = m(sum(wgt))), by = .(fpl_band = cut(pe_aca_magi_fpl_pct, c(-Inf, 100, 138, 200, 250, 400, Inf), right = FALSE))][order(fpl_band)]
  cat("\nUnder-65 people by tax-unit ACA MAGI as % of the FPL used for 2026 PTC (2025 guideline):\n"); print(fpl)

  imm <- p[, .(people_m = m(sum(wgt))), by = .(pe_immigration_source, pe_immigration_status)]
  cat("\nImmigration status used:\n"); print(imm)

  res <- list(tax_totals = cbind(tax_tot, pay), census_tax = census, filing_status = fs, mtr = mtr,
              eligibility = elig, medicaid_categories = cat_tab, reporting = rep, reporter_reasons = why,
              ptc = ptc, fpl = fpl, immigration = imm)
  if (!is.null(out_dir)) {
    dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
    for (nm in names(res)) data.table::fwrite(res[[nm]], file.path(out_dir, sprintf("pe_%s.csv", nm)))
  }
  invisible(res)
}
