# =============================================================================
# 10_reweight.R
# Reweight the CPS ASEC person file to CBO's population (open decision D4).
#
# CBO's coverage tables count the Social Security area population (under 65
# in 2026: 283.4M in CBO's January 2026 projections vs 283.0M in the July
# 2026 coverage baseline). The CPS ASEC covers the civilian noninstitutional
# population (plus armed forces living with civilians): 273.3M under 65.
#
# Stage 1. CBO's own adjustment to CPS weights (supplement to The Demographic
#   Outlook: 2026 to 2056, file 57059-2026-01, "Adjusted CPS Weights"):
#   factor by age (top code 85), sex, detailed race (PRDTRACE) and Hispanic
#   origin, applied to the person weight. Factors are published for monthly
#   CPS through July 2025; we use the latest month. Units: adj_factor_pwsswgt
#   multiplies NBER's pwsswgt, which carries four implied decimals, so
#   factor x 1e4 is the ratio. Cells with no factor keep their weight.
#   Result: civilian noninstitutional population as CBO estimates it,
#   mostly correcting immigrant undercounts.
# Stage 2. Scale to the Social Security area population for the base year
#   by 5-year age group x sex (85+ pooled). ASSUMPTION: people in the SS area
#   but outside the CPS universe (institutionalized, armed forces outside
#   households, territories, abroad) look like CPS people of the same age and
#   sex. CBO's data paper says it reweights the CPS to its demographic
#   projections; how it handles these groups is not published.
#
# Health coverage, eligibility and spending are unchanged; only weights move.
# =============================================================================

reweight_to_cbo <- function(p, proj_dir, yr = 2026L, factor_year = 2025L, factor_month = 7L, stage2_ss_area = TRUE) {
  stopifnot(all(c("A_AGE", "A_SEX", "PRDTRACE", "PEHSPNON", "wgt") %in% names(p)))
  p <- data.table::copy(p)
  w <- data.table::fread(file.path(proj_dir, "Adjusted CPS Weights/Census_Through_2020_Plus_CBO_Projection.csv"))
  f <- w[year == factor_year & month == factor_month & prtage >= 0,
         .(k = prtage, A_SEX = pesex, PRDTRACE = ptdtrace, PEHSPNON = pehspnon, r1 = adj_factor_pwsswgt * 1e4)]
  if (!nrow(f)) stop("No CBO weight factors for the requested month.", call. = FALSE)
  p[, wgt_census := wgt]
  p[, k := pmin(A_AGE, 85L)]
  p[f, on = c("k", "A_SEX", "PRDTRACE", "PEHSPNON"), r1 := i.r1]
  p[is.na(r1) | r1 <= 0, r1 := 1]
  p[, wgt_cbo_civ := wgt_census * r1]

  ss <- data.table::fread(file.path(proj_dir, "CSV Files/ssArea_pop_byYearAgeMaritalSex.csv"))
  ss[, a := as.integer(sub("[^0-9].*$", "", age))]
  age5 <- function(a) pmin(a %/% 5L, 17L)                   # 0-4, ..., 80-84, 85+
  tgt <- ss[year == yr, .(ss_pop = sum(number_of_people)), by = .(g = age5(a), A_SEX = ifelse(sex == "male", 1L, 2L))]
  have <- p[, .(cps_pop = sum(wgt_cbo_civ)), by = .(g = age5(A_AGE), A_SEX)]
  r2 <- merge(have, tgt, by = c("g", "A_SEX"), all = TRUE)
  if (!nrow(tgt) || anyNA(r2)) stop("Age-sex cells missing in CPS or SS area population.", call. = FALSE)
  r2[, r2 := ss_pop / cps_pop]
  p[, g := age5(A_AGE)]
  p[r2, on = c("g", "A_SEX"), r2 := i.r2]
  p[, g := NULL]
  if (isTRUE(stage2_ss_area)) {
    p[, wgt := wgt_cbo_civ * r2]
  } else {
    # D39a: keep CPS behavioral weights at the CBO civilian noninstitutionalized total; record the non-HISIM2 SS-area residual separately.
    p[, wgt := wgt_cbo_civ]
  }
  p[, k := NULL]
  non_hisim_ss_pop <- r2[, .(g, A_SEX, cps_pop, ss_pop, non_hisim_pop = ss_pop - cps_pop)][order(A_SEX, g)]
  data.table::setattr(p, "reweight_meta", list(year = yr, factors = sprintf("%d-%02d", factor_year, factor_month),
                                               stage2_ss_area = isTRUE(stage2_ss_area),
                                               stage2 = r2[order(A_SEX, g)],
                                               non_hisim_ss_pop = non_hisim_ss_pop))
  p
}
