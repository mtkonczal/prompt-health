# =============================================================================
# 23_age_coverage.R   (MediKids Stage 2 pre-registration section 4, item 1; DRAFT, never run)
# p5_age_coverage(S, F, e, ages = 19:25): coverage of the MODELED persons aged `ages` at one evaluation e, singles AND family members.
#   singles : row weight x sP by group (split transition rows add up by weight: a person counted once); PAR (parent's family plan) on its OWN line, never inside ESI.
#   families: member weight x ledger_member_prob (R/18_ledger.R) by type, so married and multiperson 19-25 family members are included; with mBk (e$fk) the composite
#             probability is handled inside ledger_member_prob (M-variant part fP*(1-Pi), k-variant part typed with the k covers).
#   conventions: esi_priority (the model's count; a cover-D child counts as ESI only) and any_source (the D child also counts in MCD, memo DUAL_ESI_MCD; singles have no duals).
# Groups: UN, MCD, ESI (own ESI, PAR excluded), PAR, MKT, OFF; memo ESI_PLUS_PAR. Held-constant persons are NOT in S or F and are not here (omission lines elsewhere).
# Returns a data.table (scope: singles / families / total; convention; group; millions) with attributes persons_m (singles, families, total) for the add-up checks.
# =============================================================================
p5_age_coverage <- function(S, F, e, ages = 19:25) {
  gn <- c("UN", "MCD", "ESI", "PAR", "MKT", "OFF")
  d <- S$d; if (nrow(e$sP) != nrow(d)) stop("p5_age_coverage: e$sP rows do not match the singles table.", call. = FALSE)
  i <- which(d$A_AGE %in% ages); w <- d$wgt[i] / 1e6; sP <- e$sP[i, , drop = FALSE]
  par_col <- if ("PAR" %in% colnames(sP)) sP[, "PAR"] else numeric(length(i))
  sing <- c(UN = sum(w * sP[, "UN"]), MCD = sum(w * sP[, "MCD"]), ESI = sum(w * sP[, "ESI"]), PAR = sum(w * par_col),
            MKT = sum(w * rowSums(sP[, c("mB", "mS", "mG"), drop = FALSE])), OFF = sum(w * rowSums(sP[, c("oB", "oS", "oG"), drop = FALSE])))
  mem <- F$fam$mem; j <- which(mem$A_AGE %in% ages); wm <- mem$wgt[j] / 1e6; fk <- e$fk
  pr <- function(type) ledger_member_prob(F, e$fP, type, fk)[j]
  fam <- c(UN = sum(wm * pr("UN")), MCD = sum(wm * pr("MCD")), ESI = sum(wm * pr("ESI")), PAR = 0, MKT = sum(wm * pr("MKT")), OFF = sum(wm * pr("OFF")))
  # member-level dual (cover D) probability: only the M-variant alternatives have D (the k-variant alternatives are m*/o* and have none)
  fPM <- if (is.null(fk)) e$fP else e$fP * (1 - fk$Pi); dual <- numeric(nrow(mem))
  for (a in fm_alts) dual <- dual + fPM[mem$h, a] * (fm_member_cover(mem, a) == "D")
  dual_f <- sum(wm * dual[j])
  mk <- function(scope, conv, v) data.table::data.table(scope = scope, convention = conv, group = names(v), millions = as.numeric(v))
  anysrc_f <- fam; anysrc_f[["MCD"]] <- fam[["MCD"]] + dual_f
  out <- rbind(mk("singles", "esi_priority", sing), mk("families", "esi_priority", fam), mk("total", "esi_priority", sing + fam),
               mk("singles", "any_source", sing), mk("families", "any_source", anysrc_f), mk("total", "any_source", sing + anysrc_f))
  out <- rbind(out, data.table::data.table(scope = c("singles", "families", "total"), convention = "esi_priority", group = "ESI_PLUS_PAR",
                                           millions = c(sing[["ESI"]] + sing[["PAR"]], fam[["ESI"]] + fam[["PAR"]], sing[["ESI"]] + sing[["PAR"]] + fam[["ESI"]] + fam[["PAR"]])),
               data.table::data.table(scope = c("singles", "families", "total"), convention = "any_source", group = "DUAL_ESI_MCD", millions = c(0, dual_f, dual_f)))
  attr(out, "persons_m") <- c(singles = sum(w), families = sum(wm), total = sum(w) + sum(wm))
  out
}

# Per-person masses (for take-up and crowd-out among a SET of persons): singles rows summed by pid (split rows of a person add up), family members by member probability.
# Returns data.table(pid, w, UN, MCD, ESI, PAR, MKT, OFF), persons in millions. `pids` = NULL for everybody modeled.
p5_mass_by_pid <- function(S, F, e, pids = NULL) {
  d <- S$d; sP <- e$sP; par_col <- if ("PAR" %in% colnames(sP)) sP[, "PAR"] else numeric(nrow(sP))
  s <- data.table::data.table(pid = d$pid, w = d$wgt, UN = d$wgt * sP[, "UN"], MCD = d$wgt * sP[, "MCD"], ESI = d$wgt * sP[, "ESI"], PAR = d$wgt * par_col,
                              MKT = d$wgt * rowSums(sP[, c("mB", "mS", "mG"), drop = FALSE]), OFF = d$wgt * rowSums(sP[, c("oB", "oS", "oG"), drop = FALSE]))
  s <- s[, lapply(.SD, sum), by = pid]
  mem <- F$fam$mem; fk <- e$fk; pr <- function(type) mem$wgt * ledger_member_prob(F, e$fP, type, fk)
  f <- data.table::data.table(pid = mem$pid, w = mem$wgt, UN = pr("UN"), MCD = pr("MCD"), ESI = pr("ESI"), PAR = 0, MKT = pr("MKT"), OFF = pr("OFF"))
  r <- rbind(s, f); if (anyDuplicated(r$pid)) stop("p5_mass_by_pid: a person is both a single and a family member, or a pid is duplicated.", call. = FALSE)
  if (!is.null(pids)) r <- r[pid %in% pids]
  r[, (setdiff(names(r), "pid")) := lapply(.SD, function(x) x / 1e6), .SDcols = setdiff(names(r), "pid")]
  r[]
}
