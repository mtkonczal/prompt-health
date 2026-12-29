# =============================================================================
# ls_tagging.R
# R translation of CBO's legal-status model, steps 1 (CPS ASEC branch of
# 1_survey_data.do and 1a_cps_entry_bins.do), 2 (2_tagging.do) and 3
# (3_cr_weights_for_types.do, runtype "lsm").
#
# Each tagging rule below quotes the Stata rule it implements. Where Stata's
# missing-value semantics matter (missing compares as +infinity, egen mean
# ignores missings), the R code reproduces them and says so.
# =============================================================================

# Extra person and household items from the raw Census files that the base
# file does not carry.
ls_extra_person_vars <- c("PH_SEQ", "PPPOS", "P_STAT", "PEAFEVER", "PEN_SC1", "A_LFSR",
                          "A_NLFLJ", "A_WHENLJ", "SS_YN", "SSI_YN", "MCARE", "PAW_TYP",
                          "MIL", "OCCUP", "A_HSCOL")
ls_extra_hh_vars <- c("H_SEQ", "HPUBLIC", "HLORENT")

ls_read_extra_asec <- function(raw_dir, yy = "26") {
  pf <- file.path(raw_dir, "csv", sprintf("pppub%s.csv", yy))
  hf <- file.path(raw_dir, "csv", sprintf("hhpub%s.csv", yy))
  x <- data.table::fread(pf, select = ls_extra_person_vars, showProgress = FALSE)
  h <- data.table::fread(hf, select = ls_extra_hh_vars, showProgress = FALSE)
  x <- merge(x, h, by.x = "PH_SEQ", by.y = "H_SEQ", all.x = TRUE, sort = FALSE)
  stopifnot(!anyDuplicated(x, by = c("PH_SEQ", "PPPOS")), !anyNA(x$HPUBLIC))
  x
}

# CPS "year of entry" bins (PEINUSYR) for the 2026 ASEC. CBO's
# 1a_cps_entry_bins.do covers survey years through 2025; the 2026 file adds
# code 29 = "2024-2026". Following CBO's 2025 choice (the open-ended last bin
# ends the year before the survey, because few people in a February-April
# survey arrived that same year), we use 2024-2025. DEPARTURE (extension),
# documented in README.
ls_entry_bins_2026 <- data.table::data.table(
  PEINUSYR = 1:29,
  first = c(NA, 1950, 1960, 1965, 1970, 1975, 1980, seq(1982, 2014, by = 2), 2016, 2018, 2020, 2022, 2024),
  last  = c(NA, 1959, 1964, 1969, 1974, 1979, 1981, seq(1983, 2015, by = 2), 2017, 2019, 2021, 2023, 2025)
)

# CBO's licensed-occupation list for the CPS (2018 Census occupation codes)
ls_licensed_occ <- c(10, 540, 565, 800, 1305, 1822, 2002, 2012, 2100, 2300, 2310, 2320, 2330,
                     3010, 3030, 3040, 3050, 3090, 3100, 3110, 3120, 3140, 3150, 3160, 3200,
                     3220, 3230, 3250, 3255, 3256, 3258, 3323, 3324, 3401, 3421, 3424, 3430,
                     3500, 3750, 3820, 3870, 3910, 4465, 6660, 9030, 9040, 9840)

# The 2025 file has no code 29, and its open-ended code 28 covers 2022 to early 2025. The last bin ends the year before the survey.
ls_entry_bins <- function(survey_year) {
  if (survey_year == 2026L) return(ls_entry_bins_2026)
  if (survey_year == 2025L) return(data.table::copy(ls_entry_bins_2026)[PEINUSYR <= 28][PEINUSYR == 28, last := 2024])
  stop("No year-of-entry bins for survey year ", survey_year, call. = FALSE)
}

# Build CBO's harmonized variables. `u_entry` is a uniform draw per person
# (already in a fixed order) used to pick a single year of entry within the
# PEINUSYR bin, as CBO does with runiform().
ls_harmonize <- function(p, extra, refugee_cy, year, u_entry) {
  d <- p[, .(pid, PH_SEQ, PPPOS, A_LINENO, A_FAMNUM, PEPAR1, PEPAR2, PERRP, A_AGE, A_SEX,
             A_MARITL, A_HGA, A_CLSWKR, PRCITSHP, PENATVTY, PEINUSYR, NOW_MCAID, GESTFIPS, wgt)]
  d <- merge(d, extra, by = c("PH_SEQ", "PPPOS"), all.x = TRUE, sort = FALSE)
  if (anyNA(d$P_STAT)) stop("Some base-file persons did not match the raw ASEC person file on PH_SEQ/PPPOS", call. = FALSE)
  data.table::setorder(d, pid)
  stopifnot(identical(d$pid, sort(p$pid)))
  d[, year := year]

  # ---- 1a: single year of entry ------------------------------------------
  d <- merge(d, ls_entry_bins(year), by = "PEINUSYR", all.x = TRUE, sort = FALSE)
  data.table::setorder(d, pid)
  d[, u_entry := u_entry]
  d[, yrimmig := first + floor(u_entry * (last - first + 1))]
  d[PEINUSYR == 1, yrimmig := 1949]
  d[PEINUSYR == 0, yrimmig := NA_real_]
  if (d[PRCITSHP %in% 4:5 & is.na(yrimmig), .N] > 0) stop("Foreign-born persons with no year of entry", call. = FALSE)
  d[, within_six_years := as.integer(yrimmig >= year - 6)]

  # ---- general ------------------------------------------------------------
  d[, bpl_cps := PENATVTY]
  # World area of birth, in CBO's order (later lines overwrite earlier ones)
  d[, waob := NA_integer_]
  d[PENATVTY == 57, waob := 1L]
  d[PENATVTY >= 60 & PENATVTY <= 99, waob := 2L]
  d[PENATVTY == 202 | (PENATVTY >= 310 & PENATVTY <= 399), waob := 3L]
  d[(PENATVTY >= 158 & PENATVTY <= 159) | PENATVTY == 161 | (PENATVTY >= 200 & PENATVTY <= 299), waob := 4L]
  d[(PENATVTY >= 100 & PENATVTY <= 157) | PENATVTY == 160 | (PENATVTY >= 162 & PENATVTY <= 199), waob := 5L]
  d[PENATVTY >= 400 & PENATVTY <= 499, waob := 6L]
  d[(PENATVTY >= 300 & PENATVTY <= 302) | (PENATVTY >= 304 & PENATVTY <= 309), waob := 7L]
  d[PENATVTY == 60 | (PENATVTY >= 500 & PENATVTY <= 555), waob := 8L]
  d[, `:=`(afghan = PENATVTY == 200, ukraine = PENATVTY == 164,
           chnv = PENATVTY %in% c(327, 332, 315, 373), ch = PENATVTY %in% c(327, 332),
           immigrant = PRCITSHP %in% 4:5, citizen = PRCITSHP, am_samoa = PENATVTY == 60)]
  # IPUMS-style codes CBO uses for a few countries (CPS_BPL_Crosswalk.csv)
  d[, bpl := data.table::fcase(PENATVTY == 327, 25000L, PENATVTY == 315, 21060L, PENATVTY == 373, 30065L,
                               PENATVTY == 303, 20000L, PENATVTY == 312, 21030L, PENATVTY == 313, 21040L,
                               PENATVTY == 314, 21050L, default = NA_integer_)]

  # ---- government work ----------------------------------------------------
  d[, `:=`(af = P_STAT == 2, vetstat = PEAFEVER == 1, gov_work = A_CLSWKR %in% 2:4,
           prev_gov = PEN_SC1 %in% 3:6)]
  d[, empstat := data.table::fcase(A_LFSR %in% 1:2, 1L, A_LFSR %in% 3:4, 2L, A_LFSR == 7, 3L, default = NA_integer_)]
  # Last job held in the US: last worked within 12 months and arrived more than
  # a year before the survey year.
  d[, last_job_us := (A_NLFLJ == 1 | A_WHENLJ == 1) & !is.na(yrimmig) & yrimmig < year - 1]

  # ---- income security programs (calendar-year receipt) ---------------------
  d[, is_prg := SS_YN == 1 | SSI_YN == 1 | MCARE == 1 | PAW_TYP %in% c(1, 3) | MIL == 1]
  d[, statefip := GESTFIPS]

  # ---- housing assistance -------------------------------------------------
  d[, `:=`(refper = PERRP %in% 40:41, pubhous = HPUBLIC == 1, rentsub = HLORENT == 1)]

  # ---- licensed occupation (OCCUP = occupation of longest job last year, CBO's `occup`) -----------------------
  d[, licensed_job := OCCUP %in% ls_licensed_occ &
        !((statefip == 6 & year >= 2015) |
          (statefip == 46 & OCCUP %in% c(3010, 3310) & year >= 2015) |
          (statefip == 49 & OCCUP %in% c(3140, 3150, 3160) & year >= 2016) |
          (statefip == 54 & OCCUP %in% c(2310, 2320) & year >= 2016) |
          (statefip == 32 & OCCUP %in% c(2310, 2320, 2330) & year >= 2016))]

  # ---- age at entry -------------------------------------------------------
  d[, age := A_AGE]
  d[, age_at_immigration := yrimmig - (year - age)]

  # ---- likely H-1B ----------------------------------------------------------
  d[, educ99 := data.table::fcase(A_HGA == 31, 1, A_HGA == 32, 4, A_HGA %in% 33:34, 5, A_HGA == 35, 6,
                                  A_HGA == 36, 7, A_HGA == 37, 8, A_HGA == 38, 9, A_HGA == 39, 10,
                                  A_HGA == 40, 11, A_HGA %in% 41:42, 12, A_HGA == 43, 15, A_HGA == 44, 16,
                                  A_HGA == 45, 17, A_HGA == 46, 18, default = NA_real_)]
  d[, h1bocc := OCCUP %in% c(110, 2205, 800, 2100, 3060, 3065, 3070, 3090, 3100, 3255, 3256, 3258, 3260) |
        (OCCUP >= 1000 & OCCUP <= 1560) | (OCCUP >= 1600 & OCCUP <= 1980)]
  d[, yrs_since_entry := year - yrimmig]
  d[, `:=`(china = PENATVTY == 207, india = PENATVTY == 210)]

  # ---- Medicaid: age of youngest own child, for "gave birth in the past year"
  # Children point to parents with PEPAR1/PEPAR2 (line numbers); the youngest
  # child's age is attached to each parent within household and family.
  d[, sex := A_SEX]
  k1 <- d[PEPAR1 > 0, .(y1 = min(A_AGE)), by = .(PH_SEQ, A_FAMNUM, A_LINENO = PEPAR1)]
  k2 <- d[PEPAR2 > 0, .(y2 = min(A_AGE)), by = .(PH_SEQ, A_FAMNUM, A_LINENO = PEPAR2)]
  d <- merge(d, k1, by = c("PH_SEQ", "A_FAMNUM", "A_LINENO"), all.x = TRUE, sort = FALSE)
  d <- merge(d, k2, by = c("PH_SEQ", "A_FAMNUM", "A_LINENO"), all.x = TRUE, sort = FALSE)
  d[, yngch := pmin(y1, y2, na.rm = TRUE)]   # Stata min() ignores missings
  data.table::setorder(d, pid)
  d[, himcaid := NOW_MCAID == 1]

  # ---- relatives (CBO defines these only for immigrants) --------------------
  d[, `:=`(serial = PH_SEQ,
           spouse = PERRP %in% c(42, 45) & immigrant,
           child_hher = PERRP == 48 & immigrant,
           grandchild_hher = PERRP == 49 & immigrant,
           married = A_MARITL %in% 1:2 & immigrant)]

  # ---- refugee country-years ----------------------------------------------
  rcy <- unique(refugee_cy[, .(bpl_cps, yrimmig = as.numeric(yrimmig), refugee_country_year = TRUE)])
  d <- merge(d, rcy, by = c("bpl_cps", "yrimmig"), all.x = TRUE, sort = FALSE)
  d[is.na(refugee_country_year), refugee_country_year := FALSE]
  data.table::setorder(d, pid)

  # ---- higher education ---------------------------------------------------
  d[, enrolled := A_HSCOL == 2]
  d[]
}

# -----------------------------------------------------------------------------
# Step 2: tagging. legal_status 1 = native born, 2 = tagged as having legal
# status, 3 = not tagged (possible OFN). reason_legal is the first criterion
# met (CBO's codes 1-15); num_reasons counts criteria met.
# -----------------------------------------------------------------------------
ls_tag <- function(d) {
  d[, legal_status := NA_integer_]
  d[, reason_legal := NA_integer_]
  d[, num_reasons := 0L]
  tag <- function(cond, reason, count = cond) {
    cond[is.na(cond)] <- FALSE; count[is.na(count)] <- FALSE
    d[cond, legal_status := 2L]
    d[cond & is.na(reason_legal), reason_legal := as.integer(reason)]
    d[count, num_reasons := num_reasons + 1L]
  }
  imm <- d$immigrant

  # Native born (includes PR/outlying areas and born abroad to US parents)
  d[immigrant == FALSE, legal_status := 1L]

  # Possible humanitarian parolees (lack legal status but may get benefits)
  d[, possible_parolee := (yrimmig >= 2021 & yrimmig <= 2023 & afghan) |
        (yrimmig >= 2022 & ukraine) | (yrimmig >= 2023 & chnv)]
  d[, possible_qualified_alien := yrimmig >= 1996 & ch]

  # 1. Naturalized citizens who arrived more than 5 years ago; American Samoans
  d[, within_five_years := as.integer(yrimmig >= year - 5)]
  c_nat <- imm & d$citizen == 4 & d$within_five_years == 0
  c_sam <- imm & d$am_samoa
  tag(c_nat | c_sam, 1)

  # 2. Arrived before 1982
  tag(imm & d$yrimmig < 1982, 2)

  # 3. Armed forces, veteran, government worker (current, or last job in the
  #    US if not employed), or government pension
  tag(imm & (d$af | d$vetstat | (d$gov_work & d$empstat %in% 1L) |
             (d$gov_work & d$empstat %in% 2:3 & d$last_job_us) | d$prev_gov), 3)

  # 4-5. Cubans who arrived before 2017, or more than 2 years before the survey
  tag(imm & d$bpl %in% 25000L & d$yrimmig < 2017, 4)
  tag(imm & d$bpl %in% 25000L & d$year - d$yrimmig > 2, 5)

  # 6. Social Security, SSI, Medicare, TANF, or TRICARE, unless a possible
  #    parolee eligible for SSI/TANF or a Cuban/Haitian possible qualified alien
  d[, ssi_eligible_parolee := possible_parolee & !(bpl %in% c(21060L, 30065L))]
  d[, tanf_eligible_parolee := possible_parolee & (!(bpl %in% c(21060L, 30065L)) |
        statefip %in% c(6, 9, 13, 15, 23, 24, 27, 35, 36, 41, 42, 49, 53, 55, 56))]
  tag(imm & d$is_prg & (!d$possible_parolee | (!d$ssi_eligible_parolee & !d$tanf_eligible_parolee)) &
        !d$possible_qualified_alien, 6)

  # 7. Householder in public housing or with subsidized rent (not a parolee).
  #    Stata increments num_reasons once for each of the two housing items.
  h7a <- imm & d$refper & d$pubhous & !d$possible_parolee
  h7b <- imm & d$refper & d$rentsub & !d$possible_parolee
  tag(h7a | h7b, 7, count = h7a); d[h7b %in% TRUE, num_reasons := num_reasons + 1L]
  d[, `:=`(crit_housing_head_pub = h7a %in% TRUE, crit_housing_head_sub = h7b %in% TRUE)]

  # 8. Licensed occupation
  tag(imm & d$licensed_job, 8)

  # 9. Entered at age 60 or older (not a parolee)
  tag(imm & !is.na(d$age_at_immigration) & d$age_at_immigration >= 60 & !d$possible_parolee, 9)

  # 10. Likely H-1B: bachelor's or more, H-1B occupation, entered within six
  #     years, or within the green-card priority-date wait for China and India.
  #     CBO's priority-date table stops at survey year 2024 (China 8 years,
  #     India 12); for 2025-2026 its code returns 0 and the relaxation lapses.
  #     We carry the 2024 values forward. DEPARTURE (extension), see README.
  d[, priority_date := data.table::fcase(china & year >= 2010, 8, india & year >= 2015, 12, default = NA_real_)]
  d[, h1b_window := pmax(priority_date, 6, na.rm = TRUE)]
  tag(imm & d$educ99 >= 15 & d$h1bocc & (d$within_six_years %in% 1L | d$yrs_since_entry <= d$h1b_window), 10)

  # 11. Medicaid at interview, except women who gave birth in the past year,
  #     children in states that cover them regardless of status, eligible
  #     parolees, and Cuban/Haitian possible qualified aliens
  d[, birth_within_year := sex == 2 & !is.na(yngch) & yngch == 0]
  d[, child_exception := ((statefip == 6 & yrimmig >= 2016) | (statefip == 17 & yrimmig >= 2006) |
                            (statefip == 36 & yrimmig >= 2001) | (statefip == 25 & yrimmig >= 1996) |
                            (statefip == 41 & yrimmig >= 2018) | (statefip == 53 & yrimmig >= 2014) |
                            (statefip == 11 & yrimmig >= 2001)) & age <= 18]
  d[is.na(child_exception), child_exception := FALSE]
  d[, medicaid_eligible_parolee := possible_parolee &
        (!(bpl %in% c(21060L, 30065L)) |
           ((age <= 18 | birth_within_year) & statefip %in% c(5, 6, 8, 9, 10, 11, 15, 21, 23, 24, 25, 27, 31, 34,
                                                               35, 36, 32, 37, 39, 42, 44, 45, 50, 51, 53, 54, 55)) |
           (age <= 18 & statefip %in% c(12, 17, 19, 22, 30, 41, 48, 49)) |
           (birth_within_year & statefip == 56))]
  tag(imm & d$himcaid & !d$birth_within_year & !d$child_exception & !d$medicaid_eligible_parolee &
        !d$possible_qualified_alien, 11)

  # 12a. Immigrant householder, married, with a spouse in the household who is
  #      an immigrant already tagged. CBO's `spouse` flag is defined only for
  #      immigrants, so a native-born spouse does NOT trigger this rule. We
  #      keep CBO's code as written (see README).
  d[, legal_or_native_born := !immigrant | legal_status %in% 2L]
  d[, spouse_legal := any(legal_or_native_born & spouse), by = serial]
  tag(d$spouse_legal & imm & d$refper & d$married, 12)

  # 12b. Spouse (married), child, or grandchild of a householder who is native
  #      born or an immigrant with legal status, unless arrived after 2000 from
  #      Mexico, El Salvador, Guatemala, or Honduras. In Stata the household
  #      mean of householder*legal is missing when the householder is native
  #      born, and missing > 0 is true, so native householders qualify.
  d[, legal_or_native_born := !immigrant | legal_status %in% 2L]
  d[, hh_imm_ref := any(refper & immigrant), by = serial]
  d[, hh_imm_ref_legal := any(refper & immigrant & legal_or_native_born), by = serial]
  d[, householder_legal := !hh_imm_ref | hh_imm_ref_legal]
  d[, household_exceptions := yrimmig > 2000 & bpl %in% c(20000L, 21030L, 21040L, 21050L)]
  d[is.na(household_exceptions), household_exceptions := FALSE]
  tag(d$householder_legal & imm & ((d$spouse & d$married) | d$child_hher | d$grandchild_hher) &
        !d$household_exceptions, 12)

  # 13. Spouse, child, or grandchild of a householder in public or subsidized
  #     housing (not a parolee)
  c13 <- imm & (d$pubhous | d$rentsub) & (d$spouse | d$child_hher | d$grandchild_hher) & !d$possible_parolee
  tag(c13, 13)
  d[, crit_housing_relative := c13 %in% TRUE]

  # 14. Arrived from a high-refugee country in a high-refugee year
  tag(imm & d$refugee_country_year, 14)

  # 15. Enrolled in college, entered at 18 or older, within the past five years
  d[, higher_ed_legal := immigrant & enrolled & !is.na(age_at_immigration) & age_at_immigration >= 18 &
        within_five_years %in% 1L]
  tag(d$higher_ed_legal & !d$possible_parolee, 15)
  d[, crit_higher_ed := (higher_ed_legal & !possible_parolee) %in% TRUE]

  # Untagged foreign born
  d[is.na(legal_status), legal_status := 3L]
  d[, possible_ofn := legal_status == 3L]
  d[]
}

# -----------------------------------------------------------------------------
# Step 3: OHSS-consistent groupings (runtype "lsm")
# -----------------------------------------------------------------------------
ls_groups <- function(d) {
  d[, agecat_lsm := as.integer(cut(age, c(-Inf, 17, 24, 34, 44, 54, Inf), labels = FALSE))]
  d[, region_code := NA_integer_]
  d[waob == 6, region_code := 1L]
  d[waob == 4, region_code := 2L]
  d[waob == 5, region_code := 3L]
  d[waob == 7 | (bpl_cps >= 300 & bpl_cps <= 344), region_code := 4L]
  d[waob == 8, region_code := 5L]
  d[waob == 3 & bpl_cps >= 360 & bpl_cps <= 399, region_code := 6L]
  # UK, China, India, Japan, Korea, Canada, Mexico; England, Scotland and
  # Northern Ireland fold into the UK. Census code 220 ("South Korea" in the
  # current CPS) also folds into Korea (217): CBO's code sends it to Rest of
  # Asia, which misallocates South Koreans against OHSS's "South Korea" cell.
  # DEPARTURE (fix), see README.
  d[, country_code_lsm := data.table::fifelse(bpl_cps %in% c(138, 207, 210, 215, 217, 301, 303), as.integer(bpl_cps), NA_integer_)]
  d[bpl_cps %in% c(139, 140, 142), country_code_lsm := 138L]
  d[bpl_cps == 220, country_code_lsm := 217L]
  d[is.na(country_code_lsm) & region_code %in% c(1L, 5L), country_code_lsm := 1000L]
  d[is.na(country_code_lsm) & region_code == 2L, country_code_lsm := 2000L]
  d[is.na(country_code_lsm) & region_code == 3L, country_code_lsm := 3000L]
  d[is.na(country_code_lsm) & region_code == 4L, country_code_lsm := 4000L]
  d[is.na(country_code_lsm) & region_code == 6L, country_code_lsm := 6000L]
  if (d[immigrant == TRUE & is.na(country_code_lsm), .N] > 0)
    stop("Foreign-born persons without a region/country cell: ",
         paste(unique(d[immigrant == TRUE & is.na(country_code_lsm), bpl_cps]), collapse = ", "), call. = FALSE)
  d[]
}
