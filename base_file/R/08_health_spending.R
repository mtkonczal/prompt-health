# =============================================================================
# 08_health_spending.R
# Impute a discrete distribution of health spending to every CPS person under
# 65, following CBO's HISIM2 data paper (Banthin and others, WP 2019-04,
# pp. 24-27). HISIM2 uses these to compute expected out-of-pocket costs and
# their variance under every plan: E[OOP] = sum_g prob_g * OOP(spend_g).
#
#   p <- add_health_spending(p, root, n_groups = 16)
#
# Adds, for each person with A_AGE <= 64 (NA for 65+):
#   hs_prob_1..hs_prob_<n>   probability of falling in spending group g
#   hs_spend_1..hs_spend_<n> spending if in group g, 2026 dollars: expected
#                            total spending in a typical private plan
#   hs_mean                  sum_g hs_prob_g * hs_spend_g
#   hs_prior_bin             imputed prior-year spending bin (a model input)
#   hs_state_factor          state factor applied to hs_spend_*
#
# MEPS estimation is cached in data/processed/health_spending/. Helpers live in
# base_file/R/health_spending/; method and data are in its README.md.
# This file only defines functions, so run_base_file.R can source it safely.
# =============================================================================

add_health_spending <- function(p, root, n_groups = 16, seed = 20260415L, refit = FALSE,
                                write_checks = TRUE, verbose = TRUE,
                                alignment = "bsp", calibrate = "none", level_target_2015 = NULL,
                                checks_file = "health_spending_checks.csv", model_year = 2026L, asec_dir = NULL) {
  # alignment: "bsp" (default, published BSP method) or "nhea_full" (scale MEPS to
  #            full NHEA personal health care cells). See health_spending/01_nhea.R.
  # calibrate: "none" (default), "meps_total" or "meps_by_group": scale dollars so
  #            CPS expected spending for the privately insured matches aligned MEPS.
  # level_target_2015: NULL (default, no level scaling) or a number such as 6700.
  #            Multiplies every spending amount by one scalar so the weighted mean
  #            expected spending of all CPS persons under 65, in 2015-equivalent
  #            dollars, equals this number. CBO's data paper (p. 27) reports "about
  #            $6,700". This is a one-parameter calibration to one published moment,
  #            not a method replication: it closes the level gap that no public
  #            alignment method reproduces (see deepseekthoughts.html, D1 in
  #            PROGRESS_PLAN.md) and leaves the age/sex shape and the probabilities
  #            unchanged. Dollar amounts can then sit above their group's nominal
  #            upper edge; the groups are used only as a discrete distribution.
  t0 <- Sys.time()
  env <- new.env(parent = globalenv())
  for (f in sort(list.files(file.path(root, "base_file/R/health_spending"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
    sys.source(f, envir = env)
  }
  stopifnot(data.table::is.data.table(p), all(c("pid", "A_AGE", "GESTFIPS", "wgt", "NOW_PRIV") %in% names(p)))

  # Keep the caller's random-number state untouched.
  old_seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  old_kind <- RNGkind()
  on.exit({
    do.call(RNGkind, as.list(old_kind))
    if (is.null(old_seed)) suppressWarnings(rm(".Random.seed", envir = globalenv())) else assign(".Random.seed", old_seed, envir = globalenv())
  }, add = TRUE)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")

  obj <- env$fit_or_load_hs_models(root, n_groups, alignment = alignment, refit = refit, verbose = verbose)
  inp <- env$hs_inputs(root)

  # Aging: MEPS base year 2024 -> 2026 with growth in private spending per
  # enrollee, age/sex adjusted, from our replication of CBO's premium growth
  # model. The same series gives the 2015-equivalent used to compare with CBO.
  prem <- env$pgm_level(inp$pgm, c(2015, 2024, model_year))
  aging <- unname(prem[as.character(model_year)] / prem["2024"])
  defl_2015 <- unname(prem[as.character(model_year)] / prem["2015"])

  if (is.null(asec_dir)) asec_dir <- inp$asec_dir
  x <- env$cps_hs_covariates(p[A_AGE <= 64], asec_dir, substr(model_year, 3L, 4L))
  state_rel <- env$read_state_phi_per_enrollee(inp$nhe_state)
  imp <- env$impute_cps_spending(x, obj, seed = seed, aging = aging, state_rel = state_rel, calibrate = calibrate)
  G <- ncol(imp$P)

  level_scalar <- 1
  if (!is.null(level_target_2015)) {
    stopifnot(is.numeric(level_target_2015), length(level_target_2015) == 1, level_target_2015 > 0)
    m_now <- sum(imp$x$wgt * rowSums(imp$P * imp$S)) / sum(imp$x$wgt) / defl_2015
    level_scalar <- level_target_2015 / m_now
    imp$S <- imp$S * level_scalar
    if (verbose || abs(level_scalar - 1) > 0.25) {
      cat(sprintf("Level scaling: under-65 mean %.0f -> %.0f (2015-equivalent dollars), scalar %.4f\n",
                  m_now, level_target_2015, level_scalar))
    }
  }

  out <- data.table::data.table(pid = imp$x$pid)
  out[, paste0("hs_prob_", 1:G) := data.table::as.data.table(imp$P)]
  out[, paste0("hs_spend_", 1:G) := data.table::as.data.table(round(imp$S, 2))]
  out[, hs_mean := rowSums(imp$P * imp$S)]
  out[, hs_prior_bin := as.character(imp$x$prior)]
  out[, hs_state_factor := imp$state$factor[match(imp$x$GESTFIPS, imp$state$GESTFIPS)]]

  drop <- intersect(names(p), setdiff(names(out), "pid"))
  if (length(drop)) p <- p[, !..drop]
  p2 <- merge(p, out, by = "pid", all.x = TRUE, sort = FALSE)
  data.table::setcolorder(p2, names(p))
  # aging_2024_2026 and deflator_2026_2015 are named for the default year. Their
  # values are for model_year.
  data.table::setattr(p2, "hs_meta", list(model_year = model_year, n_groups = G, seed = seed, alignment = alignment, calibrate = calibrate,
                                          level_target_2015 = level_target_2015, level_scalar = level_scalar, edges = obj$fit$edges, aging_2024_2026 = aging,
                                          deflator_2026_2015 = defl_2015, models_created = obj$created,
                                          cache_key = obj$key))

  checks <- env$validate_health_spending(imp$x[, .(mg, wgt, NOW_PRIV, cov_medicaid, uninsured)], imp$P, imp$S, obj,
                                         aging, defl_2015, seed, imp$state)
  if (verbose) {
    show <- checks[section %in% c("probabilities", "headline", "fig9_private_2026", "fig9_private_2015eq")]
    cat("\nHealth spending checks (full table in base_file/output/health_spending_checks.csv):\n")
    print(show[, .(section, group, metric, value = round(value, 4), reference)], nrows = 200)
    cat(sprintf("\nAging factor 2024->2026: %.4f. Deflator 2026->2015: %.4f. Seed %d. %d groups. Run time %.1f s.\n",
                aging, defl_2015, seed, G, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  }
  if (write_checks) {
    out_dir <- file.path(root, "base_file/output")
    dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
    data.table::fwrite(checks, file.path(out_dir, checks_file))
  }
  if (max(checks[metric == "max_abs_deviation_of_sum_from_1", value]) > 1e-8) stop("Spending-group probabilities do not sum to 1.", call. = FALSE)
  p2
}
