# =============================================================================
# 4c_reassign_relationships.R   (translates CBO's 4c_reassign_relationships.do)
#
# Optional refinement of the base assignment, meant to mimic how families
# arrange returns to lower tax:
#
#  Routine 1  Collapse a related subfamily into the householder's unit when the
#             subfamily head could be the householder's dependent (e.g., a
#             20-year-old student mother living with her parents). The
#             subfamily head becomes a QC (if a child/grandchild/sibling/other
#             relative passing the QC test and with low enough earnings) or a
#             QR; her spouse and other dependents move to unit 1 if they pass
#             the QR (or for children the QC) test, else file alone.
#  Routine 2  For each related subfamily j whose head files, rebalance up to two
#             of the YOUNGEST qualifying children between the householder's
#             unit and the subfamily head's unit when one has 4+ (or 3, or 2)
#             and the other has fewer than 2 (EITC/HoH incentives).
#  Routine 3  Same idea between the householder and an unmarried partner, but
#             only children who are the receiving partner's own children
#             (parent pointer match) count, the partner must head a unit, and
#             the giving side's receiver must have positive wages.
#
# Each pass's assignment is saved (tu_id0/tu_rel0 = base, tu_id1 = after R1,
# tu_id2 = after R2, final tu_id = after R3) so 4d can tabulate all four.
#
# Stata details reproduced:
#  * In the "youngest child" picks, ties on age are broken by the smallest
#    p_seq (`sort h_seq p_seq; by h_seq: keep if _n == 1`), so the result is
#    deterministic.
#  * `allocated` is incremented by the household total of moves in each of
#    the two passes.
#  * Missing pointers (no partner, no family j head) compare as Stata does.
#
# CBO CODE QUIRK (documented, see README): two lines compute the householder's
# wage and tax-unit id with a malformed egen call,
#     egen hd_wage = max(cond(a_lineno == hd_lineno), wage, .)
# We implement the evident intent (wage / tu_id of the person whose a_lineno
# equals the line number of p_seq 1). This reproduces CBO's final-pass counts,
# but so would dropping the householder-wage rule: it changes no one's unit in
# tax years 2022-2024 (one person in 2025), so CBO's tables cannot tell the two
# readings apart.
# =============================================================================

reassign_relationships <- function(d, cfg) {
  d <- data.table::copy(d)

  if (!isTRUE(cfg$reassign_relationships)) {
    d[, tu_size := .N, by = list(h_seq, tu_id)]
    d[, assignments := "1000"]
    return(d[])
  }

  g_h <- grp_id(d$h_seq)

  # ============================================================================
  # ROUTINE 1: collapse related subfamilies whose head is a dependent
  # ============================================================================
  d[, tu_rel0 := tu_rel]
  d[, tu_id0 := tu_id]

  g_fam <- grp_id(d$h_seq, d$ffpos)
  d[, sf_has_refper := egen_max(as.numeric(ftype == 3 & in_pf_ref_pers), g_fam)]

  n_eitc <- egen_total(d$tu_rel == 3L, grp_id(d$h_seq, d$tu_id))   # QCs in the person's current unit
  d[, potential_QC_i := sf_has_refper == 1 & fheadidx == p_seq & perrp %in% c(48, 49, 51, 52) & QC]
  d[(wage + selfemp > cfg$dep_inc_cutoff) & n_eitc > 0, potential_QC_i := FALSE]
  d[(wage + selfemp > cfg$mfs_std_ded) & n_eitc == 0, potential_QC_i := FALSE]

  d[, potential_QR_i := sf_has_refper == 1 & fheadidx == p_seq & !potential_QC_i & QR]
  d[wage + selfemp > cfg$dep_inc_cutoff, potential_QR_i := FALSE]

  d[, potential_QC := egen_max(potential_QC_i, g_fam) == 1]
  d[, potential_QR := egen_max(potential_QR_i, g_fam) == 1]
  d[, rel_sf_flag := potential_QC | potential_QR]

  # (1) subfamily head -> dependent in unit 1
  d[rel_sf_flag & fheadidx == p_seq, tu_id := 1L]
  d[rel_sf_flag & fheadidx == p_seq & potential_QC, tu_rel := 3L]
  d[rel_sf_flag & fheadidx == p_seq & potential_QR, tu_rel := 4L]

  # (2) subfamily spouse / QRs: to unit 1 as QR if they qualify, else own unit
  sel <- d$rel_sf_flag & d$fheadidx != d$p_seq & d$tu_rel0 %in% c(2L, 4L) & d$tu_id0 == d$fheadidx
  d[sel & QR, tu_id := 1L]
  d[sel & QR, tu_rel := 4L]
  d[sel & !QR, tu_id := p_seq]
  d[sel & !QR, tu_rel := 1L]

  # (3) subfamily QCs: to unit 1 as QC, else QR, else own unit
  sel <- d$rel_sf_flag & d$fheadidx != d$p_seq & d$tu_rel0 == 3L & d$tu_id0 == d$fheadidx
  d[sel & QC, tu_id := 1L]
  d[sel & QC, tu_rel := 3L]
  d[sel & !QC & QR, tu_id := 1L]
  d[sel & !QC & QR, tu_rel := 4L]
  d[sel & !QC & !QR, tu_id := p_seq]
  d[sel & !QC & !QR, tu_rel := 1L]
  diag_msg("  4c R1: %d subfamily members moved", sum(d$tu_id != d$tu_id0))

  # ============================================================================
  # ROUTINE 2: rebalance youngest QCs between householder and related subfamilies
  # ============================================================================
  d[, tu_rel1 := tu_rel]
  d[, tu_id1 := tu_id]

  # Move the youngest QC (ties: lowest p_seq) out of `from_unit` in each
  # household where `eligible` holds; repeat twice, up to `n_target` moves.
  # Returns the updated tu_id vector.
  move_youngest <- function(from_sel_fun, to_unit, eligible_fun) {
    allocated <- rep(0, nrow(d))
    for (p in 1:2) {
      from_sel <- from_sel_fun()
      yngst_age <- egen_min(cond_na(from_sel, d$a_age), g_h)
      yngst_person <- from_sel & st_eq(d$a_age, yngst_age)
      cand <- which(yngst_person & eligible_fun(allocated))
      if (length(cand) > 0) {
        cd <- data.table::data.table(i = cand, h_seq = d$h_seq[cand], p_seq = d$p_seq[cand])
        data.table::setorder(cd, h_seq, p_seq)
        pick <- cd[!duplicated(h_seq)]$i
      } else pick <- integer(0)
      make_alloc_i <- rep(FALSE, nrow(d)); make_alloc_i[pick] <- TRUE
      d[make_alloc_i, tu_id := as.integer(to_unit[make_alloc_i])]
      allocated <- allocated + egen_total(make_alloc_i, g_h)
    }
    invisible(NULL)
  }

  max_ffpos <- max(d$ffpos)
  n_moves_r2 <- 0L
  for (j in seq_len(max_ffpos)[-1]) {
    fheadidx_j <- egen_max(cond_na(d$ffpos == j & d$fheadidx == d$p_seq, d$fheadidx), g_h)
    ctg_j <- egen_max(as.numeric(d$ftype == 3 & d$tu_rel == 1L & d$ffpos == j & d$fheadidx == d$p_seq), g_h)
    st_assert(ctg_j <= 1, "4c R2: ctg_j <= 1")

    hd_child_cnt <- pmin(egen_total(d$tu_rel == 3L & d$tu_id == 1L, g_h), 5)
    sf_child_cnt <- pmin(egen_total(d$tu_rel == 3L & st_eq(d$tu_id, fheadidx_j), g_h), 5)

    realloc_hd_to_sf <- rep(0, nrow(d))
    i <- hd_child_cnt >= 4; realloc_hd_to_sf[i] <- pmax(0, pmin(2, 2 - sf_child_cnt[i]))
    realloc_hd_to_sf[hd_child_cnt == 3 & sf_child_cnt < 2] <- 1
    realloc_hd_to_sf[hd_child_cnt == 2 & sf_child_cnt == 0] <- 1

    realloc_sf_to_hd <- rep(0, nrow(d))
    i <- sf_child_cnt >= 4; realloc_sf_to_hd[i] <- pmax(0, pmin(2, 2 - hd_child_cnt[i]))
    realloc_sf_to_hd[sf_child_cnt == 3 & hd_child_cnt < 2] <- 1
    realloc_sf_to_hd[sf_child_cnt == 2 & hd_child_cnt == 0] <- 1

    st_assert(realloc_hd_to_sf == 0 | realloc_sf_to_hd == 0, "4c R2: not both directions")
    st_assert(realloc_hd_to_sf <= 2 & realloc_sf_to_hd <= 2, "4c R2: at most 2 moves")

    before <- data.table::copy(d$tu_id)   # copy: := updates d$tu_id in place
    # head -> subfamily j
    move_youngest(
      from_sel_fun = function() d$tu_rel == 3L & d$tu_id == 1L,
      to_unit = fheadidx_j,
      eligible_fun = function(allocated) ctg_j == 1 & st_gt(fheadidx_j, 0) &
        (realloc_hd_to_sf > allocated) & (realloc_hd_to_sf > 0))
    # subfamily j -> head
    move_youngest(
      from_sel_fun = function() d$tu_rel == 3L & st_eq(d$tu_id, fheadidx_j),
      to_unit = rep(1L, nrow(d)),
      eligible_fun = function(allocated) ctg_j == 1 & st_gt(fheadidx_j, 0) &
        (realloc_sf_to_hd > allocated) & (realloc_sf_to_hd > 0))
    n_moves_r2 <- n_moves_r2 + sum(d$tu_id != before)
  }
  diag_msg("  4c R2: %d children moved between householder and related subfamilies (families 2..%d)",
           n_moves_r2, max_ffpos)

  # ============================================================================
  # ROUTINE 3: rebalance youngest QCs between householder and unmarried partner
  # ============================================================================
  d[, tu_rel2 := tu_rel]
  d[, tu_id2 := tu_id]

  is_prtnr <- d$perrp %in% c(43, 44, 46, 47)
  d[, has_partner_hh := egen_max(as.numeric(is_prtnr & hhdfmx == 50), g_h)]

  # Partner pointers (any person with a partner PERRP code, any HHDFMX).
  d[, prtnr_tu_id  := egen_max(cond_na(is_prtnr, tu_id), g_h)]
  d[, prtnr_p_seq  := egen_max(cond_na(is_prtnr, p_seq), g_h)]
  d[, prtnr_tu_rel := egen_max(cond_na(is_prtnr, tu_rel), g_h)]
  d[, prtnr_wage   := egen_max(cond_na(is_prtnr, wage), g_h)]

  # Line numbers: householder (p_seq 1) and partner (summed, as in CBO).
  d[, hd_lineno    := egen_total(d$a_lineno * (d$p_seq == 1L), g_h)]
  d[, prtnr_lineno := egen_total(d$a_lineno * is_prtnr, g_h)]

  # Householder's wage and tax unit (see the CBO code quirk in the header).
  d[, hd_wage  := egen_max(cond_na(a_lineno == hd_lineno, wage), g_h)]
  d[, hd_tu_id := egen_max(cond_na(a_lineno == hd_lineno, tu_id), g_h)]

  # Qualifying children in each unit (capped at 5)
  d[, hd_child    := pmin(egen_total(tu_rel == 3L & tu_id == 1L, g_h), 5)]
  d[, prtnr_child := pmin(egen_total(tu_rel == 3L & st_eq(tu_id, prtnr_tu_id), g_h), 5)]
  # QCs who are the biological/adopted children of each (parent pointer match)
  d[, hd_max    := egen_total(tu_rel == 3L & (pepar1 == hd_lineno | pepar2 == hd_lineno), g_h)]
  d[, prtnr_max := egen_total(tu_rel == 3L & (pepar1 == prtnr_lineno | pepar2 == prtnr_lineno), g_h)]

  has_ptu <- !is.na(d$prtnr_tu_id)
  # head -> partner
  r <- rep(0, nrow(d))
  i <- d$hd_child >= 4 & has_ptu
  r[i] <- pmax(0, pmin(2, d$prtnr_max[i], 2 - d$prtnr_child[i]))
  r[d$prtnr_child < 2 & d$prtnr_max >= 1 & d$hd_child == 3 & has_ptu] <- 1
  r[d$prtnr_child == 0 & d$prtnr_max >= 1 & d$hd_child == 2 & has_ptu] <- 1
  r[st_ne(d$prtnr_tu_rel, 1)] <- 0                          # partner must head a unit (missing != 1 is TRUE)
  r[st_le(d$prtnr_wage, 0) | is.na(d$prtnr_wage)] <- 0      # partner must have wages
  d[, realloc_hd_to_prtnr := r]

  # partner -> head
  r <- rep(0, nrow(d))
  i <- d$prtnr_child >= 4 & has_ptu
  r[i] <- pmax(0, pmin(2, d$hd_max[i], 2 - d$hd_child[i]))
  r[d$hd_child < 2 & d$hd_max >= 1 & d$prtnr_child == 3 & has_ptu] <- 1
  r[d$hd_child == 0 & d$hd_max >= 1 & d$prtnr_child == 2 & has_ptu] <- 1
  r[st_le(d$hd_wage, 0) | is.na(d$hd_wage)] <- 0             # householder must have wages
  d[, realloc_prtnr_to_hd := r]

  before <- data.table::copy(d$tu_id)   # copy: := updates d$tu_id in place
  move_youngest(
    from_sel_fun = function() d$has_partner_hh == 1 & d$tu_rel == 3L & d$tu_id == 1L,
    to_unit = d$prtnr_tu_id,
    eligible_fun = function(allocated) d$realloc_hd_to_prtnr > pmax(allocated, 0))
  move_youngest(
    from_sel_fun = function() d$tu_rel == 3L & st_eq(d$tu_id, d$prtnr_tu_id),
    to_unit = d$hd_tu_id,
    eligible_fun = function(allocated) d$realloc_prtnr_to_hd > pmax(allocated, 0))
  diag_msg("  4c R3: %d children moved between householder and unmarried partner", sum(d$tu_id != before))

  # ---- Reassignment indicator: "1" + one digit per routine ----------------------
  d[, assignments := paste0("1",
                            data.table::fifelse(tu_id0 != tu_id1, "1", "0"),
                            data.table::fifelse(tu_id1 != tu_id2, "1", "0"),
                            data.table::fifelse(tu_id2 != tu_id, "1", "0"))]

  st_assert(d$tu_rel >= 1L & d$tu_rel <= 4L, "4c: tu_rel in 1..4")
  st_assert(!is.na(d$tu_id) & d$tu_id >= 1L, "4c: tu_id >= 1")

  d[, c("has_partner_hh", "prtnr_p_seq", "prtnr_tu_id", "prtnr_tu_rel", "hd_tu_id", "prtnr_wage", "hd_wage",
        "hd_child", "prtnr_child", "hd_max", "prtnr_max", "realloc_hd_to_prtnr", "realloc_prtnr_to_hd",
        "sf_has_refper", "potential_QC_i", "potential_QR_i", "potential_QC", "potential_QR", "rel_sf_flag",
        "hd_lineno", "prtnr_lineno") := NULL]
  d[]
}
