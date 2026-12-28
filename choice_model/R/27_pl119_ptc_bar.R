# P.L. 119-21 sec. 71301: from plan year 2027 the premium tax credit is limited to citizens, LPRs, Cuban/Haitian entrants and COFA
# migrants. Refugees, asylees, nonimmigrants (temporary workers, students), parolees, TPS and deferred action lose it.
# Default OFF: cm_params(ptc_bar_71301_from = NA). With a year Y, people imputed into the barred groups get ptc_barred = TRUE
# (the person-level bar read by cm_single_ptc_base_elig() and build_families(); every route to the credit, reporters included)
# in model years >= Y: run_projection.R from Y on; calibrate_baseline() when Y <= 2026 (static use at the later law).
# Who is barred: the legal-status model codes every lawfully present noncitizen alike
# (legal_status 2, PRCITSHP 5), so each is barred with probability = the non-LPR share of OHSS's lawful noncitizen stock in their
# raking cell (legal_cell_country x legal_cell_age; choice_model/data_build/pl119_71301_shares.R), with a fixed seed. Born in Cuba
# (PENATVTY 327) or Haiti (332): exempt. COFA migrants cannot be identified in the CPS (PENATVTY 508 "Other Oceania" mixes
# them with others) and are not exempted. Parolees, TPS and DACA holders are coded not lawfully present by the legal-status
# model, so they are already outside the credit in every year. Sec. 71302 (lawfully present, < 100% FPL) is not applied here:
# non-reporters below 100% FPL already fail the credit's income test, and reporters' projected income is not observed.
# p3_pl119_71302() (R/29_pl119_switches.R) is the switch that reverses it.
cm_ptc_bar_71301 <- function(p, prm, seed = 71301L) {
  f <- file.path(prm$plan_data_dir, "pl119_71301_cell_shares.csv")
  if (!file.exists(f)) stop("cm_ptc_bar_71301: ", f, " not found (build it with choice_model/data_build/pl119_71301_shares.R).", call. = FALSE)
  need <- c("pid", "lawful_present", "PRCITSHP", "PENATVTY", "legal_cell_country", "legal_cell_age")
  miss <- setdiff(need, names(p)); if (length(miss)) stop("cm_ptc_bar_71301: person file lacks ", paste(miss, collapse = ", "), call. = FALSE)
  sh <- data.table::fread(f)
  pool <- p$lawful_present %in% TRUE & p$PRCITSHP %in% 5 & !(p$PENATVTY %in% c(327, 332))
  k <- match(paste(p$legal_cell_country, p$legal_cell_age), paste(sh$country, sh$age))
  if (anyNA(k[pool])) stop("cm_ptc_bar_71301: ", sum(is.na(k[pool])), " lawful noncitizens fall outside the OHSS cells.", call. = FALSE)
  share <- numeric(nrow(p)); share[pool] <- sh$share_barred[k[pool]]
  # One uniform per person in pid order, so the draw does not depend on row order or on which years are run.
  o <- order(p$pid); u <- numeric(nrow(p))
  u[o] <- p3_with_seed(seed, stats::runif(nrow(p)))
  pool & u < share
}

# Sets ptc_barred on the barred rows (adds the column if absent). p is changed in place: pass a copy.
cm_apply_ptc_bar_71301 <- function(p, bar) {
  stopifnot(is.logical(bar), length(bar) == nrow(p), !anyNA(bar))
  if (!"ptc_barred" %in% names(p)) p[, ptc_barred := FALSE]
  p[, ptc_barred := (ptc_barred %in% TRUE) | bar]
  p
}
