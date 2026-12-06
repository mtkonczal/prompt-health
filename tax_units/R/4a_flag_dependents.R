# =============================================================================
# 4a_flag_dependents.R   (translates CBO's 4a_flag_dependents.do)
#
# Flag who COULD be a dependent, before deciding whose dependent they are:
#
#  QC  qual_child_age_sch_dis_check: qualifying-child age/student/disability test
#      - under 19, or under 24 and a student, or disabled (any age);
#      - "disabled" = a functional-disability item, or disability income (SSI
#        for disability, SS for disability, other disability income, VA
#        disability), or "ill/disabled" as reason for not working, AND
#        earnings (wage + selfemp) no more than the dependent income cutoff
#        (a crude support-test proxy);
#      - a married person fails if max(own gi, spouse gi) > MFS standard
#        deduction (proxy for "did not file a joint return except for a
#        refund"); a married-spouse-absent person fails if own gi > that.
#  QR  qual_rel_income_check: qualifying-relative gross-income test
#      - gi < dep_inc_cutoff (+ tolerance, 0), with the same married
#        restrictions.
#
# Also household-head proxies used for unmarried partners in 4b: the QR flag,
# gi and QC flag of the person with the lowest HHDFMX code in the household
# (code 1 = householder in family households; in nonfamily households the
# householder is code 49, or 51 in group quarters).
#
# Spouse lookup: a_spouse is a LINE NUMBER, so we match it to a_lineno.
# Cohabiting partners also carry a_spouse; `married` requires a_maritl 1 or 2.
# =============================================================================

flag_dependents <- function(d, cfg) {
  d <- data.table::copy(d)

  # 1) Spouse gross income
  d[, spouse_present := (a_spouse > 0) & !is.na(a_spouse)]
  d[, married := spouse_present & (a_maritl %in% c(1, 2))]
  sp <- d[, list(h_seq, spouse_key = a_lineno, giS = gi)]
  if (anyDuplicated(sp, by = c("h_seq", "spouse_key"))) stop("4a: h_seq a_lineno not unique (spouse merge m:1).", call. = FALSE)
  d[, spouse_key := a_spouse]
  d[sp, giS := i.giS, on = c("h_seq", "spouse_key")]
  d[is.na(giS) | !married, giS := 0]          # cohabiting partners excluded

  # 2) Qualifying child: age / school / disability
  d[, in_school := (prnlfsch == 1)]
  d[, nilf_reason_school := (rsnnotw == 4) | (pyrsn == 3)]
  d[, is_studying := in_school | nilf_reason_school]

  d[, disab_income := 0]
  d[ssi_val > 0 & (resnssi1 %in% c(1, 2) | resnssi2 %in% c(1, 2)), disab_income := disab_income + ssi_val]
  d[ss_val > 0 & (resnss1 == 2 | resnss2 == 2), disab_income := disab_income + ss_val]
  d[dsab_val > 0 & (dis_sc1 > 0 | dis_sc2 > 0), disab_income := disab_income + dsab_val]
  d[vet_val > 0 & vet_typ1 == 1, disab_income := disab_income + vet_val]
  d[, has_disab_income := disab_income > 0]

  d[, functional_disab := (pedisdrs == 1) + (pedisear == 1) + (pediseye == 1) +
                          (pedisout == 1) + (pedisphy == 1) + (pedisrem == 1)]
  d[, is_disabled := (functional_disab >= 1) | has_disab_income | (rsnnotw == 1)]
  d[wage + selfemp > cfg$dep_inc_cutoff, is_disabled := FALSE]       # support-test proxy

  mfs <- cfg$mfs_std_ded
  d[, QC := a_age < 19]
  d[a_age < 24 & is_studying, QC := TRUE]
  d[is_disabled == TRUE, QC := TRUE]
  d[married & pmax(gi, giS) > mfs, QC := FALSE]
  d[a_maritl == 3 & gi > mfs, QC := FALSE]

  # 3) Qualifying relative: gross-income test
  d[, QR := gi < (cfg$dep_inc_cutoff + cfg$income_tolerance)]
  d[married & pmax(gi, giS) > mfs, QR := FALSE]
  d[a_maritl == 3 & gi > mfs, QR := FALSE]

  # 4) Household-head proxies
  g_h <- grp_id(d$h_seq)
  min_irel <- egen_min(d$hhdfmx, g_h)
  is_hhhead_proxy <- d$hhdfmx == min_irel
  d[, hd_is_QR := egen_max(QR * is_hhhead_proxy, g_h)]
  d[, hd_gi    := egen_max(gi * is_hhhead_proxy, g_h)]
  d[, hd_is_QC := egen_max(QC * is_hhhead_proxy, g_h)]

  diag_msg("  4a: QC = %d persons, QR = %d persons, disabled = %d (dep cutoff %g, MFS std ded %g)",
           sum(d$QC), sum(d$QR), sum(d$is_disabled), cfg$dep_inc_cutoff, mfs)

  d[, c("spouse_key", "giS", "disab_income", "has_disab_income", "in_school", "nilf_reason_school",
        "spouse_present", "married") := NULL]
  d[]
}
