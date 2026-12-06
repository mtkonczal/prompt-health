# =============================================================================
# 2b_identify_kins.R   (translates CBO's 2b_identify_kins.do)
#
# Build within-household kinship pointers: each person's mother and father
# (as p_seq), grandparents (as a_lineno), children, and siblings.
#
# Only the grandparent pointers (gpepar11/12/21/22) are used downstream (in
# 4d, to label dependents as grandchildren). mother_id/father_id survive 2c
# but are never used; the child and sibling lists are dropped in 2c. We still
# build them so this file mirrors CBO's module, including its asserts.
#
# CPS pointer conventions (why this module exists): fheadidx points to p_seq,
# but the parent pointers PEPAR1/PEPAR2 and the spouse pointer A_SPOUSE point
# to A_LINENO, and p_seq != a_lineno for about 13% of persons.
# =============================================================================

identify_kins <- function(d) {
  d <- data.table::copy(d)

  # ---------------------------------------------------------------------------
  # A) Mother and father ids (p_seq of the parent)
  # ---------------------------------------------------------------------------
  # CBO merges pepar1 against women and pepar2 against men ("overwhelmingly,
  # pepar1 points to mother and pepar2 to father"). It then sets the keys the
  # other way round (pepar1 -> men, pepar2 -> women) and merges again to catch
  # the odd cases. That second merge has NO effect in Stata: `merge` without
  # the `update` option keeps the master's values of variables present in both
  # files, even when the master value is missing. So mother_id is only ever
  # filled from pepar1 and father_id only from pepar2. We reproduce that.
  mothers <- d[a_sex == 2, list(h_seq, a_lineno_m = a_lineno, mother_id = p_seq, mother_age = a_age)]
  fathers <- d[a_sex == 1, list(h_seq, a_lineno_f = a_lineno, father_id = p_seq, father_age = a_age)]
  if (anyDuplicated(mothers, by = c("h_seq", "a_lineno_m")) || anyDuplicated(fathers, by = c("h_seq", "a_lineno_f"))) {
    stop("2b: h_seq a_lineno does not uniquely identify persons (merge m:1 would fail).", call. = FALSE)
  }
  d[, `:=`(a_lineno_m = pepar1, a_lineno_f = pepar2)]
  d <- merge(d, mothers, by = c("h_seq", "a_lineno_m"), all.x = TRUE, sort = FALSE)
  d <- merge(d, fathers, by = c("h_seq", "a_lineno_f"), all.x = TRUE, sort = FALSE)
  # (second, no-op merge of the swapped pointers omitted; see note above)
  d[, c("a_lineno_m", "a_lineno_f") := NULL]
  d[is.na(mother_id), mother_id := -1L]
  d[is.na(father_id), father_id := -1L]

  # Households where some child is older than both parents (diagnostic only;
  # dropped in 2c). The `!missing()` guards mean only persons with both
  # parents found can trigger it.
  g_h <- grp_id(d$h_seq)
  d[, parents_too_yng := egen_max(
    as.numeric(!is.na(mother_age) & !is.na(father_age) & mother_age < a_age & father_age < a_age), g_h)]

  # ---------------------------------------------------------------------------
  # B) Grandparent pointers (a_lineno, not p_seq)
  # ---------------------------------------------------------------------------
  # Stata loops over line numbers x and parents p,g:
  #   pepar<p>_x       = max over hh of cond(a_lineno == x, pepar<p>, -1)
  #   gpepar<p><g>_x   = max over hh of cond(a_lineno == pepar<p>_x, pepar<g>, -1)
  #   gpepar<p><g>     = gpepar<p><g>_x for the person with a_lineno == x
  # i.e. gpepar<p><g> = pepar<g> of this person's parent <p>, or -1 if the
  # parent pointer is -1 or no household member has that line number.
  par <- d[, list(h_seq, a_lineno, pp1 = pepar1, pp2 = pepar2)]
  par <- par[, list(pp1 = max(pp1), pp2 = max(pp2)), by = list(h_seq, a_lineno)]  # max(), as in egen
  for (p in 1:2) {
    key <- d[[paste0("pepar", p)]]
    m <- match(paste(d$h_seq, key), paste(par$h_seq, par$a_lineno))
    for (g in 1:2) {
      gp <- par[[paste0("pp", g)]][m]
      gp[is.na(gp)] <- -1L
      data.table::set(d, j = sprintf("gpepar%d%d", p, g), value = as.integer(gp))
    }
  }

  # ---------------------------------------------------------------------------
  # C) Children of each father / mother: n_children, child_id_1..k (by age)
  # ---------------------------------------------------------------------------
  # Stata: sort h_seq parent a_age, number children within parent, reshape
  # wide. Stata's sort is not stable, so twins' order is arbitrary in CBO's
  # run; we break age ties by p_seq. These variables are dropped in 2c.
  kids_wide <- function(pvar) {
    k <- d[get(pvar) != -1, list(h_seq, pid = get(pvar), p_seq, a_age)]
    data.table::setorder(k, h_seq, pid, a_age, p_seq)
    k[, x := seq_len(.N), by = list(h_seq, pid)]
    k[, n_children := .N, by = list(h_seq, pid)]
    w <- data.table::dcast(k, h_seq + pid + n_children ~ x, value.var = "p_seq")
    data.table::setnames(w, setdiff(names(w), c("h_seq", "pid", "n_children")),
                         paste0("child_id_", setdiff(names(w), c("h_seq", "pid", "n_children"))))
    data.table::setnames(w, "pid", "p_seq")
    w
  }
  kf <- kids_wide("father_id")
  km <- kids_wide("mother_id")
  # merge 1:1 ... assert _merge != 2 ; assert a_sex == 1 (or 2) if matched
  chk_parent <- function(w, sex) {
    j <- d[w, on = c("h_seq", "p_seq"), list(a_sex)]
    if (anyNA(j$a_sex)) stop("2b: a parent pointer refers to a person not in the data (_merge == 2).", call. = FALSE)
    st_assert(j$a_sex == sex, sprintf("2b: parent of sex %d check", sex))
  }
  chk_parent(kf, 1L); chk_parent(km, 2L)
  # Fathers and mothers are disjoint sets of persons, so CBO's `merge ..., update`
  # for mothers amounts to stacking the two wide files.
  kids <- data.table::rbindlist(list(kf, km), fill = TRUE)
  d <- merge(d, kids, by = c("h_seq", "p_seq"), all.x = TRUE, sort = FALSE)

  # ---------------------------------------------------------------------------
  # D) Siblings sharing a father / a mother: n_siblings_f/m, sibling_*_id_*
  # ---------------------------------------------------------------------------
  sib_wide <- function(pvar, stub, ncol) {
    k <- d[get(pvar) != -1, list(h_seq, pid = get(pvar), p_seq, a_age)]
    data.table::setorder(k, h_seq, pid, a_age, p_seq)
    k[, x := seq_len(.N), by = list(h_seq, pid)]
    k[, nsib := .N, by = list(h_seq, pid)]
    M <- max(k$nsib)
    # Each member gets the whole sibling group (wide, by age), with its own
    # slot set to missing ("expand n_siblings ... replace p_seq`z' = . if sq == `z'").
    grp <- data.table::dcast(k, h_seq + pid ~ x, value.var = "p_seq")
    mat_g <- as.matrix(grp[, as.character(seq_len(M)), with = FALSE])
    gi <- match(paste(k$h_seq, k$pid), paste(grp$h_seq, grp$pid))
    mat <- mat_g[gi, , drop = FALSE]
    mat[cbind(seq_len(nrow(k)), k$x)] <- NA
    # CBO's "remove holes" loop, reproduced literally. For each column x with
    # a missing value it shifts columns x+1..M one step left, but the last
    # column has no right neighbour (`capture` swallows the error), so when the
    # group fills all M columns the last sibling appears twice. Harmless: the
    # first n_siblings entries are right and these variables are dropped in 2c.
    for (x in seq_len(M)) {
      msng <- is.na(mat[, x])
      if (x < M) for (y in x:(M - 1)) mat[msng, y] <- mat[msng, y + 1]
    }
    out <- data.table::data.table(h_seq = k$h_seq, p_seq = k$p_seq, n = k$nsib - 1L)
    data.table::setnames(out, "n", ncol)
    out <- cbind(out, data.table::as.data.table(mat))
    data.table::setnames(out, 4:ncol(out), paste0(stub, seq_len(M)))
    out
  }
  d <- merge(d, sib_wide("father_id", "sibling_f_id_", "n_siblings_f"), by = c("h_seq", "p_seq"), all.x = TRUE, sort = FALSE)
  d <- merge(d, sib_wide("mother_id", "sibling_m_id_", "n_siblings_m"), by = c("h_seq", "p_seq"), all.x = TRUE, sort = FALSE)

  # replace missing pointers with -1 for slots 1..20 (as CBO does)
  for (x in 1:20) for (stub in c("child_id_", "sibling_f_id_", "sibling_m_id_")) {
    v <- paste0(stub, x)
    if (v %in% names(d)) data.table::set(d, i = which(is.na(d[[v]])), j = v, value = -1L)
  }

  data.table::setorder(d, h_seq, p_seq)
  diag_msg("  2b: mother found for %d persons, father for %d; grandparent pointers set for %d",
           sum(d$mother_id != -1), sum(d$father_id != -1),
           sum(d$gpepar11 != -1 | d$gpepar12 != -1 | d$gpepar21 != -1 | d$gpepar22 != -1))
  d[]
}
