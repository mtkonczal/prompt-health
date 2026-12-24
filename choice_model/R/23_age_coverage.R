# =============================================================================
# 23_age_coverage.R
# p5_age_coverage(S, F, e, ages): coverage of the modeled people of the given ages at one evaluation e, singles and family members together.
#   conventions: esi_priority (a child with both employer coverage and Medicaid counts as ESI only) and any_source (that child also counts in
#   MCD; memo group DUAL_ESI_MCD). People held constant are not in S or F and are not counted here.
# Returns a data.table (scope: singles / families / total; convention; group; millions) with attribute persons_m for add-up checks.
# =============================================================================
p5_age_coverage <- function(S, F, e, ages = 19:25) {
  d <- S$d; if (nrow(e$sP) != nrow(d)) stop("p5_age_coverage: e$sP rows do not match the singles table.", call. = FALSE)
  i <- which(d$A_AGE %in% ages); w <- d$wgt[i] / 1e6; sP <- e$sP[i, , drop = FALSE]
  sing <- c(UN = sum(w * sP[, "UN"]), MCD = sum(w * sP[, "MCD"]), ESI = sum(w * sP[, "ESI"]),
            MKT = sum(w * rowSums(sP[, c("mB", "mS", "mG"), drop = FALSE])), OFF = sum(w * rowSums(sP[, c("oB", "oS", "oG"), drop = FALSE])))
  mem <- F$fam$mem; j <- which(mem$A_AGE %in% ages); wm <- mem$wgt[j] / 1e6; fk <- e$fk
  pr <- function(type) ledger_member_prob(F, e$fP, type, fk)[j]
  fam <- c(UN = sum(wm * pr("UN")), MCD = sum(wm * pr("MCD")), ESI = sum(wm * pr("ESI")), MKT = sum(wm * pr("MKT")), OFF = sum(wm * pr("OFF")))
  # member-level dual (cover D) probability: only the M-variant alternatives have D (the k-variant alternatives are m*/o* and have none)
  fPM <- if (is.null(fk)) e$fP else e$fP * (1 - fk$Pi); dual <- numeric(nrow(mem))
  for (a in fm_alts) dual <- dual + fPM[mem$h, a] * (fm_member_cover(mem, a) == "D")
  dual_f <- sum(wm * dual[j])
  mk <- function(scope, conv, v) data.table::data.table(scope = scope, convention = conv, group = names(v), millions = as.numeric(v))
  anysrc_f <- fam; anysrc_f[["MCD"]] <- fam[["MCD"]] + dual_f
  out <- rbind(mk("singles", "esi_priority", sing), mk("families", "esi_priority", fam), mk("total", "esi_priority", sing + fam),
               mk("singles", "any_source", sing), mk("families", "any_source", anysrc_f), mk("total", "any_source", sing + anysrc_f))
  out <- rbind(out, data.table::data.table(scope = c("singles", "families", "total"), convention = "any_source", group = "DUAL_ESI_MCD", millions = c(0, dual_f, dual_f)))
  attr(out, "persons_m") <- c(singles = sum(w), families = sum(wm), total = sum(w) + sum(wm))
  out
}

# Per-person masses (for take-up and crowd-out among a SET of persons): singles directly, family members by member probability.
# Returns data.table(pid, w, UN, MCD, ESI, MKT, OFF), persons in millions. `pids` = NULL for everybody modeled.
p5_mass_by_pid <- function(S, F, e, pids = NULL) {
  d <- S$d; sP <- e$sP
  s <- data.table::data.table(pid = d$pid, w = d$wgt, UN = d$wgt * sP[, "UN"], MCD = d$wgt * sP[, "MCD"], ESI = d$wgt * sP[, "ESI"],
                              MKT = d$wgt * rowSums(sP[, c("mB", "mS", "mG"), drop = FALSE]), OFF = d$wgt * rowSums(sP[, c("oB", "oS", "oG"), drop = FALSE]))
  mem <- F$fam$mem; fk <- e$fk; pr <- function(type) mem$wgt * ledger_member_prob(F, e$fP, type, fk)
  f <- data.table::data.table(pid = mem$pid, w = mem$wgt, UN = pr("UN"), MCD = pr("MCD"), ESI = pr("ESI"), MKT = pr("MKT"), OFF = pr("OFF"))
  r <- rbind(s, f); if (anyDuplicated(r$pid)) stop("p5_mass_by_pid: a person is both a single and a family member, or a pid is duplicated.", call. = FALSE)
  if (!is.null(pids)) r <- r[pid %in% pids]
  r[, (setdiff(names(r), "pid")) := lapply(.SD, function(x) x / 1e6), .SDcols = setdiff(names(r), "pid")]
  r[]
}
