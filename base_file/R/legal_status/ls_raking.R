# =============================================================================
# ls_raking.R
# R translation of CBO's legal-status model steps 4-7:
#   4_raking_pop.do               OHSS margins net of tagged noncitizens
#   5_controltotals.do            control total for the untagged pool
#   6_raking_macro_lsm.do         rake untagged weights to those margins
#   7_reweight_inconsistencies.do convert raked weights to legal status
#
# CBO's step 7 splits a record with 0 < p < 1 into two records (one legal, one
# OFN) and, in cells where too many people were tagged, deflates the weights of
# tagged records and inflates OFN weights. A person-level base file keeps one
# row and one weight per person, so we express the same outcome as a
# probability: p_lawful = (CBO's final legal-status-2 weight for the record) /
# (the record's survey weight). Summed over records, sum(w * p_lawful)
# reproduces CBO's lawfully present count in every cell.
# =============================================================================

# Step 4: OHSS reweighted counts by margin, net of tagged noncitizens
ls_margins <- function(d, ohss) {
  tot <- stats::setNames(ohss$totals$total, ohss$totals$source)
  # LPR+ (noncitizens) = LPRs + refugees + asylees. CBO adds and then removes
  # naturalized citizens, so the ACS naturalized count drops out here.
  dist <- data.table::copy(ohss$dists)
  dist[, scale := data.table::fcase(source == "LPR", tot[["LPR"]], source == "INA", tot[["INA"]],
                                    source == "refugees", tot[["refugees"]],
                                    source == "affirmative_asylees", tot[["affirmative_asylees"]],
                                    source == "defensive_asylees", tot[["defensive_asylees"]])]
  dist[, reweighted_count := percent / 100 * scale]
  ohss_m <- dist[, .(reweighted_count = sum(reweighted_count)), by = .(dim, category, label)]

  # Noncitizens tagged in step 2 (CBO: citizen == 5 & legal_status == 2 & reason != 1)
  # ls_control_total() below has no citizen == 5 filter. Kept as is for replication.
  tg <- d[citizen == 5 & legal_status == 2L & reason_legal != 1L]
  surv <- data.table::rbindlist(list(
    tg[, .(tagged = sum(w)), by = .(category = agecat_lsm)][, dim := "age"],
    tg[, .(tagged = sum(w)), by = .(category = sex)][, dim := "sex"],
    tg[, .(tagged = sum(w)), by = .(category = country_code_lsm)][, dim := "region_country"]), use.names = TRUE)
  m <- merge(ohss_m, surv, by = c("dim", "category"), all.x = TRUE)
  if (anyNA(m$tagged)) message("  note: OHSS cells with no tagged noncitizens (treated as 0): ", paste(m[is.na(tagged), label], collapse = ", "))
  m[is.na(tagged), tagged := 0]
  m[, count := reweighted_count - tagged]
  m[, percent := 100 * count / sum(count), by = dim]
  m[]
}

# Step 5: control total = OHSS legal noncitizens - all tagged with reason != 1
ls_control_total <- function(d, ohss) {
  tot <- stats::setNames(ohss$totals$total, ohss$totals$source)
  ohss_noncit <- tot[["LPR"]] + tot[["refugees"]] + tot[["total_asylees"]] + tot[["INA"]]
  tagged <- d[legal_status == 2L & reason_legal != 1L, sum(w)]
  list(ohss_noncit_legal = ohss_noncit, tagged = tagged, control_total = ohss_noncit - tagged)
}

# Step 6: iterative proportional fitting (Izrael, Hoaglin and Battaglia 2000),
# as in CBO's Stata port: margins raked in order age, sex, country; a margin
# has converged when every cell is within `tol` persons of its target before
# that margin's adjustment; stop when all three converge or after `max_iter`.
ls_rake <- function(dd, margins, control_total, tol = 1, max_iter = 50L) {
  vars <- c(age = "agecat_lsm", sex = "sex", region_country = "country_code_lsm")
  wt <- dd$w
  hist <- list()
  converged <- FALSE
  for (it in seq_len(max_iter)) {
    ok <- logical(3)
    for (j in seq_along(vars)) {
      v <- dd[[vars[[j]]]]
      tgt <- margins[dim == names(vars)[j]]
      cur <- tapply(wt, v, sum)
      if (!setequal(names(cur), as.character(tgt$category)))
        stop("Raking margin ", names(vars)[j], ": categories differ between untagged sample and OHSS targets", call. = FALSE)
      target <- stats::setNames(control_total * tgt$percent / 100, tgt$category)[names(cur)]
      if (any(cur == 0)) stop("Raking hit a zero cell in margin ", names(vars)[j], call. = FALSE)
      ok[j] <- all(abs(target - cur) <= tol)
      wt <- wt * (target / cur)[as.character(v)]
      hist[[length(hist) + 1]] <- data.table::data.table(iter = it, margin = names(vars)[j],
                                                         max_abs_diff = max(abs(target - cur)))
    }
    if (all(ok)) { converged <- TRUE; break }
  }
  list(newweight = unname(wt), iterations = it, converged = converged, history = data.table::rbindlist(hist))
}

# Step 7: turn raked weights into each record's probability of legal status
ls_resolve <- function(d) {
  cell <- c("country_code_lsm", "sex", "agecat_lsm")
  # Cells whose raked OFN-pool weights sum below zero: too many tagged
  neg <- d[legal_status == 3L, .(groupsum_def = sum(newweight)), by = cell][groupsum_def < 0]
  prev <- d[legal_status %in% 2:3, .(groupsum_prev = sum(w)), by = c(cell, "legal_status")]
  d[, deflate := FALSE]
  d[neg, on = cell, `:=`(deflate = TRUE, groupsum_def = i.groupsum_def)]
  d[prev, on = c(cell, "legal_status"), groupsum_prev := i.groupsum_prev]
  # deflate_ratio < 1 for tagged records, > 1 for OFN-pool records
  d[, deflate_ratio := data.table::fcase(
    deflate & legal_status == 2L, (groupsum_prev + groupsum_def) / groupsum_prev,
    deflate & legal_status == 3L, (groupsum_prev - groupsum_def) / groupsum_prev,
    default = NA_real_)]

  # A negative ratio means more weight to remove than was tagged. Take all of the tagged weight. A shortfall of a few hundred
  # people in a cell with one or two records is reported; more than 5,000 in all means the controls and the survey don't fit together.
  bad <- d[legal_status == 2L & deflate & deflate_ratio < 0, .(short = -(groupsum_prev[1] + groupsum_def[1])), by = cell]
  if (nrow(bad)) {
    if (sum(bad$short) > 5000) stop("ls_resolve: the OHSS shortfall exceeds the tagged weight by ", round(sum(bad$short)), " people in ", nrow(bad), " cell(s)", call. = FALSE)
    message("ls_resolve: the OHSS shortfall exceeds the tagged weight by ", round(sum(bad$short)), " people in ", nrow(bad), " cell(s); all of the tagged weight there is removed")
    d[legal_status == 2L & deflate & deflate_ratio < 0, deflate_ratio := 0]
  }

  d[, p_lawful := NA_real_]
  d[, cbo_case := NA_character_]
  d[legal_status == 1L, `:=`(p_lawful = 1, cbo_case = "native born")]
  # Tagged records: CBO keeps them legal but scales their weight by the
  # deflate ratio in negative cells; the removed weight becomes OFN weight.
  d[legal_status == 2L & deflate & deflate_ratio >= 0, `:=`(p_lawful = deflate_ratio, cbo_case = "tagged, deflated")]
  d[legal_status == 2L & is.na(p_lawful), `:=`(p_lawful = 1, cbo_case = "tagged")]
  # Untagged records
  d[legal_status == 3L & newweight > 0 & newweight < w, `:=`(p_lawful = newweight / w, cbo_case = "split (0 < p < 1)")]
  d[legal_status == 3L & is.na(p_lawful) & !deflate & newweight > w, `:=`(p_lawful = 1, cbo_case = "p > 1, reassigned legal")]
  d[legal_status == 3L & is.na(p_lawful) & deflate, `:=`(p_lawful = 0, cbo_case = "OFN, inflated cell")]
  d[legal_status == 3L & is.na(p_lawful), `:=`(p_lawful = 0, cbo_case = "OFN (p <= 0)")]
  stopifnot(!anyNA(d$p_lawful), all(d$p_lawful >= 0 & d$p_lawful <= 1))
  list(d = d, negative_cells = neg)
}
