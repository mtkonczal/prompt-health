# =============================================================================
# 4b_identify_tax_unit_relationships.R
#   (translates CBO's 4b_identify_tax_unit_relationships.do)
#
# The base assignment: put every person in exactly one tax unit and give them
# a status on that return.
#   tu_id  = p_seq of the tax-unit head (unique within household)
#   tu_rel = 1 head, 2 spouse, 3 qualifying child, 4 qualifying relative
#
# The logic follows family structure (HHDFMX) and relationship to the
# householder (PERRP):
#  A) Householder heads unit 1 (tu_id = 1; in a family household the
#     householder is p_seq 1). Spouse joins. Children and grandchildren of
#     the householder who are NOT in a subfamily join as QC if they pass the
#     QC test, else as QR if they pass the income test, else they file alone.
#     Foster children coded as secondary individuals (HHDFMX 50, PERRP 53)
#     are treated the same way and attached to tu_id 1.
#  B) Other relatives of the householder not in a subfamily: siblings and
#     "other relatives" can be QCs (relationship test allows siblings,
#     nieces, nephews), except parents of the householder or spouse; anyone
#     passing the income test is a QR; the rest file alone.
#  C) Unrelated subfamilies are their own units (reference person heads).
#  D) Group quarters: each family in GQ is its own unit.
#  E) Secondary individuals:
#     - unmarried partner WITHOUT relatives: QR of the householder if the
#       partner passes the income test, the householder does not, and the
#       householder's gi > 2 x partner gi (support proxy); else own unit;
#     - unmarried partner WITH relatives, roommates, boarders: own unit;
#     - other nonrelatives WITH relatives (PERRP 58) who qualify as
#       dependents are attached, in order of preference, to the unmarried
#       partner with relatives, the highest-gi unrelated-subfamily head, the
#       highest-gi roomer/housemate with relatives, the highest-gi
#       non-dependent PERRP-58 person, else the householder;
#     - other nonrelatives WITHOUT relatives (PERRP 59): QC of the householder
#       if under 19 and passing the income test, else own unit.
#  F) Related subfamily reference persons head their own unit; their spouses join.
#  G) Children of related subfamilies (HHDFMX 24, 36) join the subfamily
#     head (fheadidx) as QC/QR, else file alone.
#
# Translation notes. Each Stata `replace v = x if cond` becomes
# `d[cond, v := x]`, in CBO's order, because later replaces overwrite earlier
# ones. Pointer variables that are missing in Stata (no such person in the
# household) are NA here; every comparison that involves one uses the Stata
# rules from 0_stata_helpers.R (missing == number is FALSE).
# =============================================================================

identify_tax_unit_relationships <- function(d, cfg) {
  d <- data.table::copy(d)
  g_h <- grp_id(d$h_seq)

  # ---- Relationship indicators (from HHDFMX) ----------------------------------
  d[, in_pf := hhdfmx >= 1 & hhdfmx <= 45]                 # primary family incl. related subfamilies
  d[, householder := hhdfmx == 1]
  d[, householders_spouse := hhdfmx == 2]
  d[, child := hhdfmx >= 3 & hhdfmx <= 12]
  d[, grandchild := hhdfmx >= 23 & hhdfmx <= 34]
  d[, oth_rltv := hhdfmx >= 35 & hhdfmx <= 45]
  d[, in_pf_only := hhdfmx %in% c(4, 7, 9, 12, 25, 29, 31, 34, 37, 40, 42, 45)]     # not in a subfamily
  d[, in_pf_ref_pers := hhdfmx %in% c(3, 5, 8, 10, 23, 26, 30, 32, 35, 38, 41, 43)] # subfamily reference person
  d[, in_pf_sf_spouse := hhdfmx %in% c(6, 11, 27, 33, 39, 44)]                      # spouse of subfamily RP
  d[, in_unrelated_subfamily := hhdfmx %in% c(46, 47, 48)]
  d[, no_fm := hhdfmx %in% c(49, 50, 51)]
  d[, no_fm_householder := hhdfmx == 49]
  d[, no_fm_unrelated_indiv := hhdfmx == 50]
  d[, no_fm_group_quarters := hhdfmx == 51]
  d[, foster_kid := no_fm_unrelated_indiv & perrp == 53]

  d[, tu_id := 0L]
  d[, tu_rel := 0L]
  d[, kin_code := NA_integer_]       # filled in 4d

  # ============================================================================
  # A) Primary family: householder, spouse, children/grandchildren not in a SF
  # ============================================================================
  d[in_pf & householder, tu_rel := 1L]
  d[in_pf & householder, tu_id := 1L]

  d[(no_fm_householder), tu_rel := 1L]
  d[(no_fm_householder), tu_id := p_seq]

  d[in_pf & householders_spouse, tu_rel := 2L]
  d[in_pf & householders_spouse, tu_id := fheadidx]

  d[in_pf_only & QC & child, tu_rel := 3L]
  d[in_pf_only & QC & grandchild, tu_rel := 3L]
  d[QC & foster_kid, tu_rel := 3L]
  d[in_pf_only & QC & child, tu_id := fheadidx]
  d[in_pf_only & QC & grandchild, tu_id := fheadidx]
  d[QC & foster_kid, tu_id := 1L]

  d[in_pf_only & !QC & QR & child, tu_rel := 4L]
  d[in_pf_only & !QC & QR & grandchild, tu_rel := 4L]
  d[!QC & QR & foster_kid, tu_rel := 4L]
  d[in_pf_only & !QC & QR & child, tu_id := fheadidx]
  d[in_pf_only & !QC & QR & grandchild, tu_id := fheadidx]
  d[!QC & QR & foster_kid, tu_id := 1L]

  d[in_pf_only & !QC & !QR & child, tu_rel := 1L]
  d[in_pf_only & !QC & !QR & grandchild, tu_rel := 1L]
  d[!QC & !QR & foster_kid, tu_rel := 1L]
  d[in_pf_only & !QC & !QR & child, tu_id := p_seq]
  d[in_pf_only & !QC & !QR & grandchild, tu_id := p_seq]
  d[!QC & !QR & foster_kid, tu_id := p_seq]

  # ============================================================================
  # B) Other relatives in the primary family (not in subfamilies)
  # ============================================================================
  # Line numbers of the householder's and spouse's parents (relationship test:
  # a parent cannot be a qualifying child).
  d[, a_lineno_of_parent1_of_hd := egen_max(data.table::fifelse(hhdfmx == 1, pepar1, -1L), g_h)]
  d[, a_lineno_of_parent2_of_hd := egen_max(data.table::fifelse(hhdfmx == 1, pepar2, -1L), g_h)]
  d[, a_lineno_of_parent1_of_sp := egen_max(data.table::fifelse(hhdfmx == 2, pepar1, -1L), g_h)]
  d[, a_lineno_of_parent2_of_sp := egen_max(data.table::fifelse(hhdfmx == 2, pepar2, -1L), g_h)]
  d[, is_parent_of_hd_or_sp := a_lineno_of_parent1_of_hd == a_lineno | a_lineno_of_parent1_of_sp == a_lineno |
                               a_lineno_of_parent2_of_hd == a_lineno | a_lineno_of_parent2_of_sp == a_lineno]

  sib_oth <- d$perrp %in% c(51, 52)
  d[in_pf_only & QC & sib_oth & oth_rltv & !is_parent_of_hd_or_sp, tu_rel := 3L]
  d[in_pf_only & QC & sib_oth & oth_rltv & !is_parent_of_hd_or_sp, tu_id := fheadidx]

  d[in_pf_only & QR & oth_rltv & (!QC | is_parent_of_hd_or_sp), tu_rel := 4L]
  d[in_pf_only & QR & oth_rltv & !sib_oth, tu_rel := 4L]
  d[in_pf_only & QR & oth_rltv & (!QC | is_parent_of_hd_or_sp), tu_id := fheadidx]
  d[in_pf_only & QR & oth_rltv & !sib_oth, tu_id := fheadidx]

  d[in_pf_only & !QR & oth_rltv & (!QC | is_parent_of_hd_or_sp), tu_rel := 1L]
  d[in_pf_only & !QR & oth_rltv & !sib_oth, tu_rel := 1L]
  d[in_pf_only & !QR & oth_rltv & (!QC | is_parent_of_hd_or_sp), tu_id := p_seq]
  d[in_pf_only & !QR & oth_rltv & !sib_oth, tu_id := p_seq]

  # ============================================================================
  # C) Unrelated subfamilies: always their own tax unit
  # ============================================================================
  d[in_unrelated_subfamily & hhdfmx == 46, tu_rel := 1L]
  d[in_unrelated_subfamily & hhdfmx == 47, tu_rel := 2L]
  d[in_unrelated_subfamily & hhdfmx == 48, tu_rel := 3L]
  d[in_unrelated_subfamily & hhdfmx == 46, tu_id := p_seq]
  d[in_unrelated_subfamily & hhdfmx %in% c(47, 48), tu_id := fheadidx]

  # ============================================================================
  # D) Group quarters (A_FAMREL: 0 none, 1 RP, 2 spouse, 3 child, 4 other rel.)
  # ============================================================================
  d[no_fm_group_quarters & a_famrel %in% c(0, 1), tu_rel := 1L]
  d[no_fm_group_quarters & a_famrel %in% c(0, 1), tu_id := p_seq]
  d[no_fm_group_quarters & a_famrel == 2, tu_rel := 2L]
  d[no_fm_group_quarters & a_famrel == 2, tu_id := fheadidx]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & QC, tu_rel := 3L]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & QC, tu_id := fheadidx]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & !QC & QR, tu_rel := 4L]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & !QC & QR, tu_id := fheadidx]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & !QC & !QR, tu_rel := 1L]
  d[no_fm_group_quarters & a_famrel %in% c(3, 4) & !QC & !QR, tu_id := p_seq]

  # ============================================================================
  # E) Secondary individuals (HHDFMX 50): partners, roommates, nonrelatives
  # ============================================================================
  # Unmarried partner without relatives -> QR of householder if supported.
  partner_dep <- d$no_fm_unrelated_indiv & d$perrp %in% c(44, 47) & d$QR & !(d$hd_is_QR == 1) &
                 (d$hd_gi > d$gi * cfg$prt_inc_fct)
  d[partner_dep, tu_rel := 4L]
  d[partner_dep, tu_id := 1L]
  d[no_fm_unrelated_indiv & perrp %in% c(44, 47) & tu_rel == 0L, tu_rel := 1L]
  d[no_fm_unrelated_indiv & perrp %in% c(44, 47) & tu_id == 0L, tu_id := p_seq]

  # Unmarried partners with relatives: own unit.
  d[no_fm_unrelated_indiv & perrp %in% c(43, 46), tu_rel := 1L]
  d[no_fm_unrelated_indiv & perrp %in% c(43, 46), tu_id := p_seq]

  # Roommates / housemates / boarders: own unit.
  d[no_fm_unrelated_indiv & perrp %in% c(54, 55, 56, 57), tu_rel := 1L]
  d[no_fm_unrelated_indiv & perrp %in% c(54, 55, 56, 57), tu_id := p_seq]

  # Other nonrelatives with relatives (PERRP 58): own unit unless a dependent ...
  d[no_fm_unrelated_indiv & perrp == 58 & !QC & !QR, tu_rel := 1L]
  d[no_fm_unrelated_indiv & perrp == 58 & !QC & !QR, tu_id := p_seq]
  d[no_fm_unrelated_indiv & perrp == 58 & QC, tu_rel := 3L]
  d[no_fm_unrelated_indiv & perrp == 58 & !QC & QR, tu_rel := 4L]
  # ... in which case provisionally tu_id = 999 until we find whose dependent.
  d[no_fm_unrelated_indiv & perrp == 58 & (QC | QR) & tu_id == 0L, tu_id := 999L]

  # Data check: at most one unmarried partner with relatives per household.
  ctg <- d$no_fm_unrelated_indiv & d$perrp %in% c(43, 46)
  st_assert(egen_total(ctg, g_h) <= 1, "4b: count_of_partners <= 1")

  # Candidate heads for the PERRP-58 dependents (p_seq pointers; NA if none):
  d[, unmarried_partner_ptr := egen_min(cond_na(ctg, p_seq), g_h)]

  ctg <- d$hhdfmx == 46                                     # unrelated subfamily reference person
  max_gi <- egen_max(cond_na(ctg, d$gi), g_h)
  d[, unrelated_subfamily_head_ptr := egen_min(cond_na(ctg & st_eq(d$gi, max_gi), p_seq), g_h)]

  ctg <- d$no_fm_unrelated_indiv & d$perrp %in% c(54, 56)   # housemate / roomer with relatives
  max_gi <- egen_max(cond_na(ctg, d$gi), g_h)
  d[, roomer_w_relatives_ptr := egen_min(cond_na(ctg & st_eq(d$gi, max_gi), p_seq), g_h)]

  ctg <- d$no_fm_unrelated_indiv & d$perrp == 58 & !d$QC & !d$QR   # non-dependent PERRP 58
  max_gi <- egen_max(cond_na(ctg, d$gi), g_h)
  d[, oth_nondep_rel_with_rel_ptr := egen_min(cond_na(ctg & st_eq(d$gi, max_gi), p_seq), g_h)]

  d[, assignee := tu_id == 999L]
  d[, assigned := 0L]
  diag_msg("  4b: %d PERRP-58 dependents to place", sum(d$assignee))

  for (v in c("unmarried_partner_ptr", "unrelated_subfamily_head_ptr",
              "roomer_w_relatives_ptr", "oth_nondep_rel_with_rel_ptr")) {
    ptr <- d[[v]]
    d[, assigned := 0L]
    hit <- d$assignee & !is.na(ptr) & d$tu_id == 999L
    d[hit, assigned := 1L]
    d[hit, tu_id := as.integer(ptr[hit])]

    # Relationship test: a dependent cannot be the new head's parent as a QC.
    d[, a_lineno_of_parent1_of_hd := egen_max(data.table::fifelse(st_eq(p_seq, ptr), pepar1, -1L), g_h)]
    d[, a_lineno_of_parent2_of_hd := egen_max(data.table::fifelse(st_eq(p_seq, ptr), pepar2, -1L), g_h)]
    d[, is_parent_of_hd := a_lineno_of_parent1_of_hd == a_lineno | a_lineno_of_parent2_of_hd == a_lineno]
    d[assigned == 1L & is_parent_of_hd & QR, tu_rel := 4L]
    d[assigned == 1L & is_parent_of_hd & !QR, tu_rel := 1L]
    d[assigned == 1L & is_parent_of_hd & !QR, tu_id := 999L]
  }
  # Fallback: the householder.
  d[tu_id == 999L, tu_id := 1L]

  # Other nonrelatives without relatives (PERRP 59): low-income minors -> householder.
  d[no_fm_unrelated_indiv & perrp == 59 & QR & a_age < 19, tu_rel := 3L]
  d[no_fm_unrelated_indiv & perrp == 59 & QR & a_age < 19, tu_id := 1L]
  d[no_fm_unrelated_indiv & perrp == 59 & tu_rel == 0L, tu_rel := 1L]
  d[no_fm_unrelated_indiv & perrp == 59 & tu_id == 0L, tu_id := p_seq]

  # ============================================================================
  # F) Related-subfamily reference persons and their spouses
  # ============================================================================
  st_assert(d[in_pf_ref_pers | in_pf_sf_spouse]$tu_rel == 0L, "4b: SF RP/spouse unassigned before F (tu_rel)")
  st_assert(d[in_pf_ref_pers | in_pf_sf_spouse]$tu_id == 0L, "4b: SF RP/spouse unassigned before F (tu_id)")
  d[(in_pf_ref_pers), tu_rel := 1L]
  d[(in_pf_ref_pers), tu_id := p_seq]
  d[(in_pf_sf_spouse), tu_rel := 2L]
  d[(in_pf_sf_spouse), tu_id := fheadidx]

  # ============================================================================
  # G) Children in related subfamilies (HHDFMX 24 grandchild, 36 other relative)
  # ============================================================================
  sfc <- d$hhdfmx %in% c(24, 36)
  d[sfc & QC, tu_rel := 3L]
  d[sfc & QC, tu_id := fheadidx]
  d[sfc & !QC & QR, tu_rel := 4L]
  d[sfc & !QC & QR, tu_id := fheadidx]
  d[sfc & tu_rel == 0L, tu_rel := 1L]
  d[sfc & tu_id == 0L, tu_id := p_seq]

  # ---- Final checks ------------------------------------------------------------
  st_assert(d$tu_rel >= 1L & d$tu_rel <= 4L, "4b: every person has tu_rel in 1..4")
  st_assert(!is.na(d$tu_id) & d$tu_id >= 1L, "4b: every person has tu_id >= 1")
  diag_msg("  4b: base assignment: %s", paste(sprintf("tu_rel %d = %d", 1:4, tabulate(d$tu_rel, 4)), collapse = ", "))
  d[]
}
