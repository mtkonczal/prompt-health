# =============================================================================
# 07_legal_status.R
# Impute immigration legal status with an R translation of CBO's
# legal-status-model (references/code_releases/github/legal-status-model).
#
# Lawful presence drives eligibility for Medicaid, CHIP and marketplace
# subsidies in HISIM2. The CPS asks citizenship but not legal status, so:
#   1. Tag foreign-born people whose answers imply legal status (naturalized
#      more than 5 years ago, arrived before 1982, veterans, government
#      workers, licensed occupations, benefit receipt, likely H-1B or student,
#      refugee cohorts, relatives of householders with status, ...).
#   2. Rake the untagged foreign born to the OHSS count of lawfully present
#      noncitizens (LPRs + refugees + asylees + INA nonimmigrants) net of those
#      tagged, by age, sex and region/country of birth. The ratio of raked to
#      survey weight is each untagged person's probability of legal status.
#   3. Draw a status for each person from that probability (seeded).
#
# Coding (CBO's): legal_status 1 = native born (citizen by birth),
# 2 = lawfully present (naturalized citizens, LPR+, INA nonimmigrants),
# 3 = other foreign nationals (OFNs, not lawfully present).
#
# Supporting code: base_file/R/legal_status/. Method, inputs, and departures
# from CBO: base_file/R/legal_status/README.md.
# =============================================================================

add_legal_status <- function(p, root, seed = 731L, survey_year = 2026L, verbose = TRUE) {
  ls_dir <- file.path(root, "base_file/R/legal_status")
  for (f in c("ls_ohss_controls.R", "ls_tagging.R", "ls_raking.R")) source(file.path(ls_dir, f), local = FALSE)
  say <- function(...) if (verbose) cat(sprintf(...), "\n", sep = "")
  stopifnot(data.table::is.data.table(p), !anyDuplicated(p$pid))

  # ---- inputs ----------------------------------------------------------------
  raw_dirs <- sort(Sys.glob(file.path(root, sprintf("data/raw/census_asec/asec%d_*", survey_year))))
  if (length(raw_dirs) == 0) stop("No Census ASEC download for ", survey_year, call. = FALSE)
  extra <- ls_read_extra_asec(tail(raw_dirs, 1), substr(survey_year, 3, 4))
  ohss  <- build_ohss_controls(root)

  # ---- random numbers ----------------------------------------------------------
  # Two uniform draws per person, generated in pid order from one seed: one
  # picks a single year of entry inside the CPS's two-year PEINUSYR bins (as
  # CBO's 1a_cps_entry_bins.do does), one assigns status where 0 < p < 1.
  # The caller's RNG state is restored on exit. Stata's RNG cannot be matched,
  # so individual draws differ from a Stata run with CBO's seed (0731).
  old_kind <- RNGkind()
  old_seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  on.exit({
    do.call(RNGkind, as.list(old_kind))
    if (is.null(old_seed)) { if (exists(".Random.seed", envir = globalenv())) rm(".Random.seed", envir = globalenv()) }
    else assign(".Random.seed", old_seed, envir = globalenv())
  }, add = TRUE)
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  ord <- sort(p$pid)
  u_entry  <- stats::runif(length(ord))
  u_status <- stats::runif(length(ord))

  # ---- steps 1-3: harmonize, tag, group -------------------------------------------
  d <- ls_harmonize(p, extra, ohss$refugee_country_years, survey_year, u_entry)
  d <- ls_tag(d)
  d <- ls_groups(d)
  # Weight: the ASEC weight. CBO first rescales weights to its own projections
  # of the civilian noninstitutionalized population by age, sex and
  # immigration status; those targets exist in CBO's repo only for 2023, so we
  # keep the survey weight (DEPARTURE, see README).
  d[, w := wgt]
  fb <- d[immigrant == TRUE]
  say("Legal status: %.1f million foreign born (%.1f million noncitizens); %.1f million tagged with legal status, %.1f million untagged",
      sum(fb$w) / 1e6, fb[citizen == 5, sum(w)] / 1e6, fb[legal_status == 2L, sum(w)] / 1e6, fb[legal_status == 3L, sum(w)] / 1e6)

  # ---- steps 4-6: margins, control total, raking ------------------------------------
  margins <- ls_margins(d, ohss)
  ct <- ls_control_total(d, ohss)
  say("  OHSS lawfully present noncitizens %.2f million; tagged (excluding naturalized/Samoan) %.2f million; control total for untagged %.2f million",
      ct$ohss_noncit_legal / 1e6, ct$tagged / 1e6, ct$control_total / 1e6)
  pool <- d[legal_status == 3L]
  rk <- ls_rake(pool, margins, ct$control_total)
  say("  Raking: %d iterations, %s", rk$iterations, if (rk$converged) "converged (all cells within 1 person)" else "did NOT converge within 50 iterations (CBO's cap)")
  # Raked weight (CBO's `newweight`) exists only for the untagged pool
  d[pool[, .(pid, newweight = rk$newweight)], on = "pid", newweight := i.newweight]

  # ---- step 7: probability of legal status ------------------------------------------
  res <- ls_resolve(d)
  d <- res$d
  if (nrow(res$negative_cells) > 0) say("  %d age-sex-country cells had more tagged than OHSS allows; tagged weights deflated there", nrow(res$negative_cells))

  # ---- draw ---------------------------------------------------------------------------
  data.table::setorder(d, pid)
  d[, u_status := u_status]
  d[, legal_status_final := data.table::fifelse(legal_status == 1L, 1L, data.table::fifelse(u_status < p_lawful, 2L, 3L))]
  # People who report being naturalized citizens stay citizens, in every survey year. DEPARTURE from CBO, whose raking can
  # draw some of them as unlawfully present. The lawful total ends up above the OHSS control by the number kept.
  # They stay in the raking pool, as in CBO's method, so they still absorb part of the OHSS lawful total.
  kept <- d$citizen == 4 & d$legal_status_final == 3L
  say("  Naturalized citizens kept as citizens: %.3f million (%d records)", sum(d$w[kept]) / 1e6, sum(kept))
  d[kept, legal_status_final := 2L]
  d[citizen == 4, p_lawful := 1]
  d[, legal_status_method := data.table::fcase(
    kept, "reported_citizenship",
    legal_status == 1L, "native",
    legal_status == 2L & cbo_case == "tagged, deflated", "tagged_deflated",
    legal_status == 2L, "tagged",
    default = "assigned")]
  d[, legal_reason := data.table::fcase(legal_status == 2L, reason_legal,
                                        legal_status == 3L & citizen == 4, 1L,
                                        legal_status == 3L & p_lawful > 0, 16L,
                                        default = NA_integer_)]
  say("  Not lawfully present (OFN): %.2f million expected from probabilities, %.2f million drawn (%.2f million under 65)",
      d[, sum(w * (1 - p_lawful))] / 1e6, d[legal_status_final == 3L, sum(w)] / 1e6, d[legal_status_final == 3L & age < 65, sum(w)] / 1e6)

  # ---- attach to the person file ----------------------------------------------------------
  out <- d[, .(pid,
               legal_status = legal_status_final,
               lawful_present = legal_status_final %in% 1:2,
               legal_status_method,
               p_lawful,
               legal_reason,
               legal_n_reasons = num_reasons,
               legal_cbo_case = cbo_case,
               legal_u_draw = u_status,
               yr_entry_imputed = as.integer(yrimmig),
               legal_cell_country = country_code_lsm,
               legal_cell_age = agecat_lsm)]
  # Add columns by pid, keeping the caller's row order and not modifying p in place
  clash <- intersect(setdiff(names(out), "pid"), names(p))
  p <- data.table::copy(p)
  if (length(clash)) p[, (clash) := NULL]
  p <- out[p, on = "pid"][, c(names(p), setdiff(names(out), "pid")), with = FALSE]
  stopifnot(!anyNA(p$legal_status), !anyNA(p$p_lawful))

  info <- list(seed = seed, rng = "Mersenne-Twister / Inversion / Rejection; draws in pid order",
               survey_year = survey_year, ohss = ohss, margins = margins, control = ct,
               rake = rk[c("iterations", "converged", "history")], negative_cells = res$negative_cells,
               tagging = d[, .(pid, citizen, immigrant, legal_status_tag = legal_status, reason_legal, num_reasons,
                               crit_housing_head_pub, crit_housing_head_sub, crit_housing_relative, crit_higher_ed,
                               cbo_case, p_lawful, w, age)])
  data.table::setattr(p, "legal_status_info", info)
  p[]
}
