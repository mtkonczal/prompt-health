# =============================================================================
# 03_hiu.R
# Build health insurance units (HIUs), HISIM2's decision-making unit.
#
# CBO's definition (2019 deck slide 13): a single person is their own HIU;
# otherwise an HIU is the set of people who could be covered by one family plan
# if an employer offered it. CBO's member types (hisim2_spec/01, Section 2):
#   1 = unmarried head, 2 = one of a married couple, 3 = dependent child.
# CBO does not publish its exact rules, so the ones below are ours, chosen to
# match that definition. Each is a choice that can be revisited:
#
#   * Dependent child: under 19, not married with spouse present, and at least
#     one parent present (CPS parent pointers PEPAR1/PEPAR2). Under 19 matches
#     the Medicaid/CHIP child definition HISIM2 uses for eligibility cells.
#   * Children 19-25 living with a parent, unmarried: their own HIU, flagged as
#     "nondependent children" (CBO's term) who could also join the parent's
#     family plan under the ACA's age-26 rule. CBO models them in both places
#     (01, Section 2); we record the parent's HIU so that is possible later.
#   * Married couples (spouse pointer A_SPOUSE) share an HIU. Unmarried partners
#     are separate HIUs; most employer plans do not cover them.
#   * Minors with no parent present (grandchildren, other relatives, foster
#     children) join the HIU of their family's reference person, or the
#     household reference person if they are not in a family. CBO notes a child
#     cannot be an HIU alone (2019 deck slide 17).
# =============================================================================

build_hius <- function(p) {
  line_pid <- function(h, line) data.table::fifelse(line > 0, h * 100 + line, NA_real_)

  p[, `:=`(
    spouse_pid = line_pid(PH_SEQ, A_SPOUSE),
    par1_pid   = line_pid(PH_SEQ, PEPAR1),
    par2_pid   = line_pid(PH_SEQ, PEPAR2)
  )]

  # Pointer checks: every pointer must land on someone in the household, and
  # spouse pointers must be mutual.
  bad_ptr <- p[(!is.na(spouse_pid) & !spouse_pid %in% pid) |
               (!is.na(par1_pid) & !par1_pid %in% pid) |
               (!is.na(par2_pid) & !par2_pid %in% pid), .N]
  sp <- p[!is.na(spouse_pid), .(pid, spouse_pid)]
  non_mutual <- sp[!sp, on = .(pid = spouse_pid, spouse_pid = pid), .N]
  if (bad_ptr > 0 || non_mutual > 0) {
    stop(sprintf("Pointer problems: %d dangling, %d non-mutual spouse pointers", bad_ptr, non_mutual), call. = FALSE)
  }

  p[, has_parent := !is.na(par1_pid) | !is.na(par2_pid)]
  p[, is_ref_person := PERRP %in% c(40L, 41L) | A_FAMREL == 1L]
  p[, dep_child := A_AGE < 19 & is.na(spouse_pid) & has_parent]
  p[, unparented_minor := A_AGE < 19 & is.na(spouse_pid) & !has_parent & !is_ref_person]
  p[, foster_child := A_EXPRRP == 11L]

  # Adults anchor HIUs: the HIU id is the lower person id of the couple.
  p[, hiu_id := NA_real_]
  p[!(dep_child | unparented_minor), hiu_id := pmin(pid, spouse_pid, na.rm = TRUE)]

  # Dependent children take a parent's HIU. A parent can itself be a dependent
  # child (a teen parent), so resolve in a few passes.
  attach_dependents <- function() {
    for (pass in 1:4) {
      lookup <- p[!is.na(hiu_id), .(pid, hiu_id)]
      p[dep_child & is.na(hiu_id), hiu_id := lookup$hiu_id[match(par1_pid, lookup$pid)]]
      p[dep_child & is.na(hiu_id), hiu_id := lookup$hiu_id[match(par2_pid, lookup$pid)]]
    }
  }
  attach_dependents()

  # Minors with no parent present: family reference person, else household reference person.
  fam_ref <- p[A_FAMREL == 1L & !is.na(hiu_id), .(PH_SEQ, PF_SEQ, fam_ref_hiu = hiu_id)]
  hh_ref  <- p[PERRP %in% c(40L, 41L) & !is.na(hiu_id), .(PH_SEQ, hh_ref_hiu = hiu_id)]
  p[fam_ref, fam_ref_hiu := i.fam_ref_hiu, on = .(PH_SEQ, PF_SEQ)]
  p[hh_ref,  hh_ref_hiu  := i.hh_ref_hiu,  on = .(PH_SEQ)]
  p[unparented_minor & is.na(hiu_id), hiu_id := data.table::fifelse(!is.na(fam_ref_hiu), fam_ref_hiu, hh_ref_hiu)]
  p[, c("fam_ref_hiu", "hh_ref_hiu") := NULL]

  # A teen reference person can depend on another minor in the household.
  # When neither reference-person rule finds an anchored HIU, use the oldest
  # adult already assigned to an HIU in that household, then follow the
  # recorded parent pointers for any remaining dependent children.
  fallback_households <- p[unparented_minor & is.na(hiu_id), unique(PH_SEQ)]
  if (length(fallback_households)) {
    adults <- p[PH_SEQ %in% fallback_households & A_AGE >= 19L & !is.na(hiu_id),
                .(PH_SEQ, A_AGE, pid, hiu_id)]
    data.table::setorder(adults, PH_SEQ, -A_AGE, pid)
    fallback <- adults[!duplicated(PH_SEQ)]
    p[unparented_minor & is.na(hiu_id),
      hiu_id := fallback$hiu_id[match(PH_SEQ, fallback$PH_SEQ)]]
  }
  if (p[dep_child & is.na(hiu_id), .N] > 0L) attach_dependents()

  unassigned <- p[is.na(hiu_id), .N]
  if (unassigned > 0) stop(unassigned, " people were not assigned to an HIU", call. = FALSE)

  # Member type, CBO's coding.
  p[, hiu_member_type := data.table::fcase(
    dep_child | unparented_minor, 3L,
    !is.na(spouse_pid),           2L,
    default =                     1L
  )]

  # Nondependent children: 19-25, unmarried, living with a parent who heads or
  # co-heads an HIU. Record that parent's HIU.
  heads <- p[hiu_member_type %in% 1:2, .(pid, hiu_id)]
  p[, parent_hiu_id := heads$hiu_id[match(par1_pid, heads$pid)]]
  p[is.na(parent_hiu_id), parent_hiu_id := heads$hiu_id[match(par2_pid, heads$pid)]]
  p[, nondep_child := A_AGE >= 19 & A_AGE <= 25 & is.na(spouse_pid) & !is.na(parent_hiu_id)]
  p[nondep_child == FALSE, parent_hiu_id := NA_real_]

  p[, hiu_size := .N, by = hiu_id]
  p[]
}

summarize_hius <- function(p) {
  h <- p[, .(
    size = .N,
    n_adults = sum(hiu_member_type %in% 1:2),
    n_children = sum(hiu_member_type == 3),
    married = any(hiu_member_type == 2),
    head_age = max(A_AGE[hiu_member_type %in% 1:2], -1),
    wgt = wgt[which.max(hiu_member_type %in% 1:2)]
  ), by = hiu_id]
  h[]
}
