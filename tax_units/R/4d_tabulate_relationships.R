# =============================================================================
# 4d_tabulate_relationships.R   (translates CBO's 4d_tabulate_relationships.do)
#
# For each of the four passes (0 base, 1 after Routine 1, 2 after Routine 2,
# 3 final) classify every person's kinship to the head (or spouse) of their
# tax unit, and tabulate persons by
#   pass x married (spouse present) x unit type x status on return x kinship.
#
# kin_code precedence (first rule that fits wins, like CBO's chain of
# `replace ... if missing(kin_code)`):
#   10 head, 20 spouse;
#   dependents: 30 child of head/spouse (parent pointer = their line number)
#               31 foster kid (PERRP 53)
#               32 grandchild (in unit 1 and PERRP 49 or HHDFMX 23-34; or a
#                  grandparent pointer equals the head's/spouse's line number)
#               50 parent of head/spouse
#               40 unmarried partner (PERRP 44/47)
#               35 sibling (PERRP 51), 60 other relative (PERRP 52)
#               70 nonrelative with relatives, 75 without
#               anything left -> 30 and flagged rel_unresolved.
# Unit type: 1 no dependents, 2 own children only (all dependents are code 30),
#            3 some non-child dependent (any code > 30).
#
# Outputs: the CBO Kinships_in_Tax_Units table (rows in CBO's order: sorted by
# pass, married, unit type, status, kinship; the unit-type column is not
# exported by CBO but we keep it as `dependents` for validation) and the
# person roster for all passes (CBO's Tax_Units_Roster file).
# =============================================================================

PASS_LABELS <- c("base_assignment", "collapse_SFs", "swap_bw_families", "final_pass")
TU_REL_LABELS <- c("head", "spouse", "qualifying child", "qualifying relative")
KIN_LABELS <- c(`10` = "self_head", `20` = "self_spouse", `30` = "child", `31` = "foster kid",
                `32` = "grand child", `35` = "sibling", `40` = "unmarried partner", `50` = "parent",
                `60` = "other relative", `70` = "non-relative with relatives",
                `75` = "non-relative without relatives")
TU_TYPE_LABELS <- c("no dependents", "own kids only", "non-kid dependents present")

tabulate_relationships <- function(d, cfg) {
  base <- data.table::copy(d)
  for (x in 0:2) {      # when 4c is switched off, every pass equals the base pass
    if (!paste0("tu_id", x) %in% names(base)) base[, (paste0("tu_id", x)) := tu_id]
    if (!paste0("tu_rel", x) %in% names(base)) base[, (paste0("tu_rel", x)) := tu_rel]
  }
  keepv <- c("h_seq", "a_lineno", "p_seq", "pppos", "a_age", "a_sex", "hhdfmx", "perrp", "pepar1", "pepar2",
             "pwt_mln", "gpepar11", "gpepar12", "gpepar21", "gpepar22", "gi", "QC", "QR",
             "tu_id", "tu_rel", "tu_id0", "tu_rel0", "tu_id1", "tu_rel1", "tu_id2", "tu_rel2", "assignments")
  base <- base[, keepv, with = FALSE]

  # expand to one copy per pass
  p <- data.table::rbindlist(lapply(0:3, function(x) {
    b <- data.table::copy(base)
    b[, pass := x]
    if (x < 3) {
      b[, tu_id := get(paste0("tu_id", x))]
      b[, tu_rel := get(paste0("tu_rel", x))]
    }
    b
  }))
  p[, c("tu_id0", "tu_rel0", "tu_id1", "tu_rel1", "tu_id2", "tu_rel2") := NULL]

  # ---- unit-level helpers -------------------------------------------------------
  g_u <- grp_id(p$pass, p$h_seq, p$tu_id)
  p[, has_spouse := egen_max(tu_rel == 2L, g_u)]
  p[, hd_lineno := egen_max(cond_na(tu_rel == 1L, a_lineno), g_u)]
  p[, sp_lineno := egen_max(cond_na(tu_rel == 2L, a_lineno), g_u)]
  p[, hd_pepar1 := egen_max(cond_na(tu_rel == 1L & pepar1 > 0, pepar1), g_u)]
  p[, hd_pepar2 := egen_max(cond_na(tu_rel == 1L & pepar2 > 0, pepar2), g_u)]
  p[, sp_pepar1 := egen_max(cond_na(tu_rel == 2L & pepar1 > 0, pepar1), g_u)]
  p[, sp_pepar2 := egen_max(cond_na(tu_rel == 2L & pepar2 > 0, pepar2), g_u)]
  p[, dependent := tu_rel %in% c(3L, 4L)]

  # ---- kinship classification (precedence via is.na(kin_code)) -------------------
  p[, kin_code := NA_integer_]
  p[tu_rel == 1L, kin_code := 10L]
  p[tu_rel == 2L, kin_code := 20L]

  p[dependent & is.na(kin_code) &
      ((pepar1 > 0 & st_eq(pepar1, hd_lineno)) | (pepar2 > 0 & st_eq(pepar2, hd_lineno)) |
       (pepar1 > 0 & st_eq(pepar1, sp_lineno)) | (pepar2 > 0 & st_eq(pepar2, sp_lineno))),
    kin_code := 30L]

  p[dependent & is.na(kin_code) & perrp == 53, kin_code := 31L]

  p[, gpar_match_hd := FALSE]
  p[, gpar_match_sp := FALSE]
  for (v in c("gpepar11", "gpepar12", "gpepar21", "gpepar22")) {
    gv <- p[[v]]
    p[gv > 0 & st_eq(gv, hd_lineno), gpar_match_hd := TRUE]
    p[gv > 0 & st_eq(gv, sp_lineno), gpar_match_sp := TRUE]
  }
  p[dependent & is.na(kin_code) & tu_id == 1L & (perrp == 49 | (hhdfmx >= 23 & hhdfmx <= 34)), kin_code := 32L]
  p[dependent & is.na(kin_code) & (gpar_match_hd | gpar_match_sp), kin_code := 32L]

  p[dependent & is.na(kin_code) &
      (st_eq(a_lineno, hd_pepar1) | st_eq(a_lineno, hd_pepar2) | st_eq(a_lineno, sp_pepar1) | st_eq(a_lineno, sp_pepar2)),
    kin_code := 50L]

  p[dependent & is.na(kin_code) & perrp %in% c(44, 47), kin_code := 40L]
  p[dependent & is.na(kin_code) & perrp == 51 & hhdfmx >= 35 & hhdfmx <= 45, kin_code := 35L]
  p[dependent & is.na(kin_code) & perrp == 52 & hhdfmx >= 35 & hhdfmx <= 45, kin_code := 60L]
  p[dependent & is.na(kin_code) & perrp == 58 & hhdfmx == 50, kin_code := 70L]
  p[dependent & is.na(kin_code) & perrp == 59 & hhdfmx == 50, kin_code := 75L]

  # CBO's hard-coded fix of one known anomaly (tax year 2022 only)
  if (cfg$year == 2022) p[h_seq == 41042 & p_seq == 3 & dependent & pass == 3, kin_code := 32L]

  p[, rel_unresolved := dependent & is.na(kin_code)]
  p[rel_unresolved == TRUE, kin_code := 30L]
  st_assert(!is.na(p$kin_code), "4d: kin_code assigned for every person")
  diag_msg("  4d: unresolved dependent kinships forced to 'child' (final pass): %d",
           sum(p$rel_unresolved & p$pass == 3))

  # ---- unit type and marital status ----------------------------------------------
  p[, has_some_dep := egen_max(kin_code > 20L, g_u)]
  p[, has_other_dep := egen_max(kin_code > 30L, g_u)]
  p[, tu_type := 1L]
  p[has_other_dep == 1, tu_type := 3L]
  p[has_other_dep == 0 & has_some_dep == 1, tu_type := 2L]
  p[, filing_status := as.integer(has_spouse)]      # 1 = married filing jointly (spouse present)

  # ---- person roster, all passes (CBO's Tax_Units_Roster file) --------------------
  roster_all <- p[, list(pass, h_seq, p_seq, age = a_age, sex = a_sex, taxunit_ID = tu_id,
                         status_on_tax_return = tu_rel, kinship_to_head = kin_code,
                         hhdfmx, perrp, assignments = as.integer(assignments), pwt_mln)]
  data.table::setorder(roster_all, pass, h_seq, taxunit_ID, p_seq)

  # ---- tabulation ---------------------------------------------------------------
  tab <- p[, list(survey_obs_count = .N, population_in_mln = sum(pwt_mln)),
           keyby = list(pass, married = filing_status, dependents = tu_type,
                        status_on_tax_return = tu_rel, kinship_to_head = kin_code)]
  tab[, year := cfg$year]
  kin_tab <- tab[, list(year,
                        pass = PASS_LABELS[pass + 1],
                        married = data.table::fifelse(married == 1, "Yes", "No"),
                        dependents = TU_TYPE_LABELS[dependents],
                        status_on_tax_return = TU_REL_LABELS[status_on_tax_return],
                        kinship_to_head = unname(KIN_LABELS[as.character(kinship_to_head)]),
                        survey_obs_count,
                        population_in_mln = st_round(population_in_mln, 0.001),
                        population_in_mln_unrounded = population_in_mln)]

  # final-pass kin_code and unit type back onto the person file
  fin <- p[pass == 3, list(h_seq, p_seq, kin_code, tu_type, has_spouse, rel_unresolved)]
  out <- data.table::copy(d)
  out[, kin_code := NULL]
  out <- merge(out, fin, by = c("h_seq", "p_seq"), all.x = TRUE, sort = FALSE)
  st_assert(!is.na(out$kin_code), "4d: every person matched to final-pass kin codes")
  data.table::setorder(out, h_seq, p_seq)

  list(persons = out[], kin_tab = kin_tab[], roster_all = roster_all[])
}
