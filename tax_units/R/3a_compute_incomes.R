# =============================================================================
# 3a_compute_incomes.R   (translates CBO's 3a_compute_incomes.do)
#
# Build person-level income components in CBO's categories from the CPS
# income items and their source codes, and a constructed gross income (gi)
# used in the dependent tests:
#
#   wage      = salary from longest job (ERN_SRCE 1) + other-job wages (WS_VAL)
#               + "other income" coded as wages (OI_OFF 15, 16)
#   selfemp   = nonfarm (ERN_SRCE 2, SE_VAL, OI_OFF 17) + farm (ERN_SRCE 3, FRM_VAL, OI_OFF 18)
#   property  = interest + dividends + rents + estates/trusts
#   pension   = annuities + retirement distributions + private, federal, state/local
#               and military pensions, including survivor/disability flows by source code
#   uc        = UC + strike benefits + state temporary sickness
#   gi        = wage + selfemp + property + pension + uc + taxable share of (SS + RR)
#
# The taxable share of Social Security + Railroad Retirement uses the IRC 86
# two-tier formula with provisional income = gi0 + 0.5*(SS+RR) and thresholds
# by marital status.  CBO CODE QUIRK REPRODUCED: the do-file sets t1 = 0 for
# a_maritl == 2 twice and never sets t2 = 0, so for that group t1 = 0 and
# t2 = 44000. We keep this exactly. The do-file treats code 2 as spouse absent
# (presumed MFS), but in the CPS ASEC 2 is married, Armed Forces spouse present;
# spouse absent is 3.
#
# cbo_ptoty re-adds every component that Census puts in PTOTVAL; CBO asserts it
# equals PTOTVAL to within $1 for everyone except the few records whose
# SRVS_VAL != SUR_VAL1 + SUR_VAL2 (an unedited survivor component).
#
# All arithmetic is in doubles (CBO runs `set type double`).
# =============================================================================

VALVARS <- c("ern_val", "ws_val", "se_val", "frm_val", "oi_val", "wsal_val", "semp_val", "frse_val",
             "trdint_val", "div_val", "rnt_val", "ann_val", "int_val",
             "dst_val1", "dst_val2", "dst_val1_yng", "dst_val2_yng", "dbtn_val",
             "pen_val1", "pen_val2", "pnsn_val", "dis_val1", "dis_val2", "dsab_val",
             "sur_val1", "sur_val2", "srvs_val", "ss_val", "ssi_val", "vet_val", "wc_val", "uc_val",
             "fin_val", "csp_val", "ed_val", "paw_val", "rint_val1", "rint_val2", "cap_val",
             "ptotval", "pothval")

compute_incomes <- function(d) {
  d <- data.table::copy(d)

  # Set missing income values to 0 and store as double.
  for (v in intersect(VALVARS, names(d))) {
    x <- as.numeric(d[[v]]); x[is.na(x)] <- 0
    data.table::set(d, j = v, value = x)
  }

  # 1) Wages and salary
  d[, wage := 0 + ern_val * (ern_srce == 1) + ws_val + oi_val * (oi_off == 15) + oi_val * (oi_off == 16)]
  st_assert(d$wage == d$wsal_val, "3a: constructed wage == wsal_val")
  st_assert(d[ern_srce %in% c(0, 4)]$ern_val == 0, "3a: ern_val == 0 if ern_srce in (0,4)")
  st_assert(d[oi_off == 14]$oi_val == 0, "3a: oi_val == 0 if oi_off == 14 (not income)")

  # 2) Self-employment
  d[, nonfarm_selfemp := 0 + ern_val * (ern_srce == 2) + se_val + oi_val * (oi_off == 17)]
  d[, farm_selfemp    := 0 + ern_val * (ern_srce == 3) + frm_val + oi_val * (oi_off == 18)]
  d[, selfemp := nonfarm_selfemp + farm_selfemp]
  st_assert(d$nonfarm_selfemp == d$semp_val + d$oi_val * (d$oi_off == 17), "3a: nonfarm SE matches semp_val")
  st_assert(d$farm_selfemp == d$frse_val + d$oi_val * (d$oi_off == 18), "3a: farm SE matches frse_val")
  d[, nonfarm_selfemp := NULL]

  # 3) Property income
  d[, interest  := trdint_val + oi_val * (oi_off == 5)]
  d[, dividends := div_val    + oi_val * (oi_off == 6)]
  d[, rents     := rnt_val    + oi_val * (oi_off == 7)]
  d[, est_trust := 0 + oi_val * (oi_off == 8) + sur_val1 * (sur_sc1 == 8) + sur_val2 * (sur_sc2 == 8)]
  d[, property  := interest + dividends + rents + est_trust]

  # 4) Taxable retirement income
  d[, annuity := ann_val + oi_val * (oi_off == 13) + sur_val1 * (sur_sc1 == 9) + sur_val2 * (sur_sc2 == 9)]
  d[, distributions := dst_val1 + dst_val2]

  # Private pensions: pension sources 0,1,2,8; survivor 1,10; disability 2,10; OI 2
  d[, pvt_retrmnt := annuity + distributions]
  for (x in 1:2) {
    pv <- d[[paste0("pen_val", x)]]; ps <- d[[paste0("pen_sc", x)]]
    sv <- d[[paste0("sur_val", x)]]; ss <- d[[paste0("sur_sc", x)]]
    dv <- d[[paste0("dis_val", x)]]; ds <- d[[paste0("dis_sc", x)]]
    d[, pvt_retrmnt := pvt_retrmnt + pv * (ps %in% c(0, 1, 2, 8))]
    d[, pvt_retrmnt := pvt_retrmnt + sv * (ss %in% c(1, 10))]
    d[, pvt_retrmnt := pvt_retrmnt + dv * (ds %in% c(2, 10))]
  }
  d[, pvt_retrmnt := pvt_retrmnt + oi_val * (oi_off == 2)]

  d[, `:=`(fed_retrmnt = 0, stateloc_retrmnt = 0, miltry_retrmnt = 0, rr_pension = 0)]
  for (x in 1:2) {
    pv <- d[[paste0("pen_val", x)]]; ps <- d[[paste0("pen_sc", x)]]
    sv <- d[[paste0("sur_val", x)]]; ss <- d[[paste0("sur_sc", x)]]
    dv <- d[[paste0("dis_val", x)]]; ds <- d[[paste0("dis_sc", x)]]
    d[, fed_retrmnt := fed_retrmnt + pv * (ps == 3) + sv * (ss == 2) + dv * (ds == 3)]
    d[, stateloc_retrmnt := stateloc_retrmnt + pv * (ps %in% c(4, 5)) + sv * (ss == 4) + dv * (ds == 5)]
    d[, miltry_retrmnt := miltry_retrmnt + pv * (ps == 6) + sv * (ss == 3) + dv * (ds == 4)]
  }
  d[, pension := pvt_retrmnt + fed_retrmnt + stateloc_retrmnt + miltry_retrmnt]

  # Unemployment compensation (+ strike benefits, state temporary sickness)
  d[, uc := uc_val + oi_val * (oi_off %in% c(11, 12)) + dis_val1 * (dis_sc1 == 9) + dis_val2 * (dis_sc2 == 9)]

  # Potentially nontaxable incomes and transfers
  for (x in 1:2) {
    pv <- d[[paste0("pen_val", x)]]; ps <- d[[paste0("pen_sc", x)]]
    sv <- d[[paste0("sur_val", x)]]; ss <- d[[paste0("sur_sc", x)]]
    dv <- d[[paste0("dis_val", x)]]; ds <- d[[paste0("dis_sc", x)]]
    d[, rr_pension := rr_pension + pv * (ps == 7) + sv * (ss == 5) + dv * (ds == 6)]
  }
  d[, ssb := ss_val + oi_val * (oi_off == 1)]
  d[, ss_rr_m := 0]
  d[a_age < 18, ss_rr_m := ssb + rr_pension]   # SS + RR received by minors
  d[, ssi := ssi_val]

  d[, wc := wc_val]
  for (x in 1:2) {
    sv <- d[[paste0("sur_val", x)]]; ss <- d[[paste0("sur_sc", x)]]
    dv <- d[[paste0("dis_val", x)]]; ds <- d[[paste0("dis_sc", x)]]
    d[, wc := wc + dv * (ds == 1) + dv * (ds == 7) + dv * (ds == 8) + sv * (ss == 6) + sv * (ss == 7)]
    st_assert(dv[ds == 0] == 0, sprintf("3a: dis_val%d == 0 if dis_sc%d == 0", x, x))
  }
  d[, wc := wc + oi_val * (oi_off == 9) + oi_val * (oi_off == 10)]

  d[, va_benefits := vet_val]
  d[, child_support := csp_val]
  d[, alimony := oi_val * (oi_off == 20)]
  d[, pga := paw_val * (paw_typ %in% c(1, 2, 3)) + oi_val * (oi_off %in% c(0, 3, 4))]
  d[, other := oi_val * (oi_off == 19)]
  d[, retrmnt_intrst_buildup := rint_val1 + rint_val2]
  d[, early_dstrbns := dst_val1_yng + dst_val2_yng]
  d[, cap_gains := cap_val]

  # ---- Personal gross income ------------------------------------------------
  d[, gi0 := wage + selfemp + property + pension + uc]
  d[, ss_rr := ssb + rr_pension]
  d[, combined_inc := gi0 + (0.5 * ss_rr)]
  d[combined_inc < 0, combined_inc := 0]

  d[, t1 := 25000]
  d[a_maritl %in% c(1, 2), t1 := 32000]
  d[a_maritl == 2, t1 := 0]
  d[, t2 := 34000]
  d[a_maritl %in% c(1, 2), t2 := 44000]
  d[a_maritl == 2, t1 := 0]        # CBO sets t1 (not t2) again: t2 stays 44000 for a_maritl == 2

  d[, taxable_ss_rr := 0]
  d[combined_inc > t1 & combined_inc <= t2,
    taxable_ss_rr := pmin(0.5 * ss_rr, 0.5 * (combined_inc - t1))]
  d[, tier1_cap := pmin(0.5 * ss_rr, 0.5 * (t2 - t1))]
  d[combined_inc > t2,
    taxable_ss_rr := pmin(0.85 * ss_rr, (0.85 * (combined_inc - t2)) + tier1_cap)]
  d[taxable_ss_rr < 0, taxable_ss_rr := 0]

  d[, gi := gi0 + taxable_ss_rr]
  diag_msg("  3a: mean gi0 = %.1f, mean gi = %.1f (unweighted)", mean(d$gi0), mean(d$gi))
  d[, c("gi0", "t1", "t2", "tier1_cap", "combined_inc", "ss_rr", "taxable_ss_rr") := NULL]

  # ---- Constructed total aligned to PTOTVAL -----------------------------------
  d[, cbo_ptoty := (wage + selfemp + property + pension) + rr_pension + ssb + ssi + wc + uc +
        va_benefits + fin_val + child_support + alimony + pga + ed_val + other + retrmnt_intrst_buildup]
  ignore_obs <- d$srvs_val != d$sur_val1 + d$sur_val2
  diag_msg("  3a: %d record(s) with srvs_val != sur_val1 + sur_val2 excluded from the ptotval check", sum(ignore_obs))
  st_assert(abs(d$cbo_ptoty - d$ptotval)[!ignore_obs] <= 1, "3a: |cbo_ptoty - ptotval| <= 1")
  d[]
}
