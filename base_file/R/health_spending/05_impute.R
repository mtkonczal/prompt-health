# =============================================================================
# 05_impute.R
# Fit (or load) the MEPS models and impute each CPS person's discrete spending
# distribution: probabilities hs_prob_g and amounts hs_spend_g, g = 1..n.
# =============================================================================

# ---- Paths and inputs -------------------------------------------------------------
hs_inputs <- function(root) {
  pick <- function(pattern) {
    x <- sort(Sys.glob(file.path(root, pattern)))
    if (!length(x)) stop("Missing input: ", pattern, call. = FALSE)
    tail(x, 1)
  }
  list(
    fyc = list(`24` = pick("data/raw/meps/h256_*/h256.dta"),   # 2024 FYC, HC-256
               `23` = pick("data/raw/meps/h251_*/h251.dta"),   # 2023 FYC, HC-251
               `22` = pick("data/raw/meps/h243_*/h243.dta")),  # 2022 FYC, HC-243 (prior year only)
    nhe = pick("data/raw/nhe/nhe_type_service_source_funds_*/NHE2024.csv"),
    nhe_state = pick("data/raw/nhe/nhe_state_residence_*/PHI_PER_ENROLLEE20.CSV"),
    pgm = file.path(root, "pgm_r/output/baseline_2026/pgm_2026_r.csv"),
    bsp = file.path(root, "base_file/R/health_spending/bsp2010_table1.csv"),
    asec_dir = pick("data/raw/census_asec/asec2026_*")
  )
}

# Private health spending per enrollee, age/sex adjusted (our R replication of
# CBO's premium growth model, Winter 2026 baseline). CBO grows expected
# spending with this series; using the demographically adjusted version avoids
# double counting the aging of the population, which the 2026 CPS already has.
pgm_level <- function(pgm_csv, years, ser = "prem_demo_b2026") {
  d <- data.table::fread(pgm_csv)
  v <- unlist(d[d$series == ser, paste0("cy", years), with = FALSE])
  if (length(v) != length(years) || anyNA(v)) stop("PGM series/years not found: ", ser, call. = FALSE)
  stats::setNames(as.numeric(v), years)
}

# ---- Fit the MEPS side (cached) ----------------------------------------------------
hs_code_version <- "hs-2026-11-24c"

# alignment: "bsp" (default) scales MEPS to BSP's MEPS-consistent NHEA
# benchmarks; "nhea_full" scales to full NHEA personal health care cells
# (01_nhea.R). Both use the same reweighting steps.
hs_benchmarks <- function(alignment, nhe, yr, bsp_csv) {
  switch(alignment,
         bsp = meps_consistent_benchmarks(nhe, yr, bsp_csv),
         nhea_full = nhea_full_benchmarks(nhe, yr),
         nhea_phc = nhea_phc_benchmarks(nhe, yr),
         stop("alignment must be 'bsp', 'nhea_full' or 'nhea_phc'", call. = FALSE))
}

# Write beside the target, then rename, so an interrupted write can't leave a
# partial cache file.
save_rds_atomic <- function(x, path) {
  part <- tempfile("part_", tmpdir = dirname(path), fileext = ".rds"); on.exit(unlink(part))
  saveRDS(x, part)
  if (!file.rename(part, path)) stop("Couldn't write ", path, call. = FALSE)
}

fit_or_load_hs_models <- function(root, n_groups, alignment = "bsp", base_year = 2024L, refit = FALSE, verbose = TRUE) {
  n_groups <- as.integer(n_groups)
  inp <- hs_inputs(root)
  # The cache is keyed on the data files and on this folder's code, so editing
  # either forces a refit.
  code_files <- sort(list.files(file.path(root, "base_file/R/health_spending"), pattern = "^[0-9].*[.]R$", full.names = TRUE))
  key_files <- c(unlist(inp$fyc), inp$nhe, inp$pgm, inp$bsp, code_files)
  key <- list(md5 = unname(tools::md5sum(key_files)), n_groups = n_groups, alignment = alignment, base_year = base_year,
              code = hs_code_version)
  cache_dir <- file.path(root, "data/processed/health_spending")
  dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
  cache <- file.path(cache_dir, sprintf("hs_models_g%d_%s.rds", n_groups, alignment))
  if (!refit && file.exists(cache)) {
    obj <- readRDS(cache)
    if (identical(obj$key, key)) { if (verbose) cat("Loaded cached MEPS models:", cache, "\n"); return(obj) }
    if (verbose) cat("Cache inputs changed; refitting.\n")
  }
  if (verbose) cat(sprintf("Reading and aligning MEPS-HC 2023 and 2024 to NHEA (%s)...\n", alignment))
  nhe <- read_nhe_service_source(inp$nhe)
  prem <- pgm_level(inp$pgm, 2022:2024)
  al <- list(); raw <- list()
  for (yy in c("24", "23")) {
    yr <- 2000L + as.integer(yy)
    raw[[yy]] <- read_meps_fyc(inp$fyc[[yy]], yy)
    al[[yy]] <- align_meps_year(raw[[yy]], hs_benchmarks(alignment, nhe, yr, inp$bsp))
  }
  raw[["22"]] <- read_meps_fyc(inp$fyc[["22"]], "22")
  to_base <- c(`24` = 1, `23` = unname(prem["2024"] / prem["2023"]))

  # Estimation sample: the continuing panel in each year (panel 28 in 2024,
  # panel 27 in 2023), whose prior-year spending is in the previous FYC.
  cont_panel <- function(d) min(d$PANEL)
  est <- build_estimation_sample(list(
    list(cur = al[["24"]]$d, prior = raw[["23"]], panel = cont_panel(raw[["24"]]), to_base = to_base[["24"]], label = "2024"),
    list(cur = al[["23"]]$d, prior = raw[["22"]], panel = cont_panel(raw[["23"]]), to_base = to_base[["23"]], label = "2023")))

  # Donors and "MEPS actual" comparison pool: everyone under 65 with
  # full-year private coverage, both panels, both years; base-year dollars.
  pool <- data.table::rbindlist(lapply(c("24", "23"), function(y2) {
    x <- al[[y2]]$d[age < 65]
    tb <- to_base[[y2]]; yr4 <- 2000L + as.integer(y2)
    # Weights normalized so each year counts equally in the pooled comparison.
    x[, `:=`(spend = tot_al * tb, w = w_al / sum(w_al) * 1e6, year = yr4)]
    x[, .(year, DUPERSID, age, female, full_year_private, any_private, spend, w, TOTEXP)]
  }))

  top_fp <- pool[full_year_private == TRUE & spend > 25000]
  edges <- spending_group_edges(n_groups, top_fp$spend, top_fp$w)
  if (verbose) cat(sprintf("Estimation sample: %d people (%s). Fitting models for %d groups...\n", nrow(est),
                           paste(names(table(est$cohort)), table(est$cohort), sep = ": ", collapse = ", "), n_groups))
  fit <- fit_spending_models(est, edges)
  donors <- build_donor_pool(pool[full_year_private == TRUE], edges)

  align_diag <- data.table::rbindlist(lapply(names(al), function(yy) cbind(year = 2000L + as.integer(yy), al[[yy]]$payer)))
  factor_diag <- data.table::rbindlist(lapply(names(al), function(yy) cbind(year = 2000L + as.integer(yy), al[[yy]]$cell_factors)))
  top_diag <- data.table::rbindlist(lapply(names(al), function(yy) data.table::data.table(
    year = 2000L + as.integer(yy), cov_group = names(al[[yy]]$top_upweight), top3_upweight = al[[yy]]$top_upweight,
    top_share_after = as.numeric(al[[yy]]$top_share_after[names(al[[yy]]$top_upweight)]))))

  obj <- list(key = key, fit = fit, alignment = alignment, donors = donors, pool = pool,
              est = est[, .(cohort, DUPERSID, mg, age, female, race, health, disabled, educ, famsize, pov, prior, agec, spend, grp, w)],
              base_year = base_year, to_base = to_base, align = align_diag, factors = factor_diag, top = top_diag,
              medicaid_share = lapply(al, `[[`, "medicaid_share"), created = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"))
  save_rds_atomic(obj, cache)
  if (verbose) cat("Saved", cache, "\n")
  obj
}

# ---- 2015 test of the two alignments against CBO's Figure 9 -----------------
# Align MEPS 2015 (HC-181) to 2015 NHEA both ways and compare mean spending of
# full-year-private people under 65 with CBO's aligned MEPS values (Figure 9,
# read from the chart). Cached; returns NULL if HC-181 is not downloaded.
hs_test_2015 <- function(root, verbose = TRUE) {
  f15 <- sort(Sys.glob(file.path(root, "data/raw/meps/h181_*/h181.ssp")))
  if (!length(f15)) return(NULL)
  inp <- hs_inputs(root)
  code_files <- sort(list.files(file.path(root, "base_file/R/health_spending"), pattern = "^[0-9].*[.]R$", full.names = TRUE))
  key <- unname(tools::md5sum(c(tail(f15, 1), inp$nhe, inp$bsp, code_files)))
  cache <- file.path(root, "data/processed/health_spending/hs_test2015.rds")
  if (file.exists(cache)) { obj <- readRDS(cache); if (identical(obj$key, key)) return(obj) }
  if (verbose) cat("Running the 2015 alignment test (HC-181)...\n")
  nhe <- read_nhe_service_source(inp$nhe)
  d15 <- read_meps_fyc(tail(f15, 1), "15")
  grp_means <- function(d, spend, w) {
    x <- data.table::data.table(mg = as.character(model_group(d$age, d$female)), s = spend, w = w)[d$age < 65 & d$full_year_private]
    rbind(x[, .(group = "total", mean = sum(s * w) / sum(w))], x[, .(mean = sum(s * w) / sum(w)), by = .(group = mg)])
  }
  raw <- grp_means(d15, d15$TOTEXP, d15$PERWT)[, .(group, raw = mean)]
  res <- raw
  agg <- list()
  for (a in c("bsp", "nhea_full", "nhea_phc")) {
    al <- align_meps_year(d15, hs_benchmarks(a, nhe, 2015L, inp$bsp))
    m <- grp_means(al$d, al$d$tot_al, al$d$w_al)
    data.table::setnames(m, "mean", a)
    res <- merge(res, m, by = "group")
    agg[[a]] <- al$payer
  }
  cells <- cell_names()
  meps_tot <- sum(d15$TOTEXP * d15$PERWT) / 1e9
  phc <- nhea_phc_unmatched(nhe, 2015L)
  ratios <- c(meps_total_b = meps_tot, nhea_phc_b = unname(phc["phc_b"]),
              nhea_phc_matched_cells_b = sum(nhea_full_benchmarks(nhe, 2015L)$bench_b),
              phc_over_meps = unname(phc["phc_b"]) / meps_tot,
              matched_cells_over_meps = sum(nhea_full_benchmarks(nhe, 2015L)$bench_b) / meps_tot,
              bsp_bench_over_meps = sum(meps_consistent_benchmarks(nhe, 2015L, inp$bsp)$bench_b) / meps_tot)
  obj <- list(key = key, by_group = res, payer = agg, ratios = ratios)
  save_rds_atomic(obj, cache)
  obj
}

# ---- CPS covariates in the MEPS codings -------------------------------------------
cps_hs_covariates <- function(p, asec_dir, yy = "26") {
  x <- p[, .(pid, PH_SEQ, PF_SEQ, A_AGE, A_SEX, PRDTRACE, PEHSPNON, HEA, A_HGA, GESTFIPS, wgt, NOW_PRIV, cov_medicaid, uninsured,
             PEDISEAR, PEDISEYE, PEDISREM, PEDISPHY, PEDISDRS, PEDISOUT)]
  # Family income relative to the official poverty threshold and family size
  # come from the Census family file (same concept as MEPS POVLEV and FAMSZE).
  ff_file <- file.path(asec_dir, "csv", sprintf("ffpub%s.csv", yy))
  ff <- data.table::fread(ff_file, select = c("FH_SEQ", "FFPOS", "FTOTVAL", "FPOVCUT", "FPERSONS"), showProgress = FALSE)
  x <- merge(x, ff, by.x = c("PH_SEQ", "PF_SEQ"), by.y = c("FH_SEQ", "FFPOS"), all.x = TRUE, sort = FALSE)
  if (anyNA(x$FPOVCUT)) stop(sprintf("%d CPS persons did not match the family file.", sum(is.na(x$FPOVCUT))), call. = FALSE)
  x[, age := A_AGE]
  x[, female := as.integer(A_SEX == 2)]
  x[, race := factor(data.table::fcase(PEHSPNON == 1, "hispanic", PRDTRACE == 1, "white", PRDTRACE == 2, "black",
                                       PRDTRACE == 4, "asian", default = "other"),
                     c("hispanic", "white", "black", "asian", "other"))]
  x[, health := factor(data.table::fcase(HEA == 1, "excellent", HEA == 2, "verygood", HEA == 3, "good", default = "fairpoor"),
                       c("excellent", "verygood", "good", "fairpoor"))]
  x[, disabled := as.integer(age >= 15 & (PEDISEAR == 1 | PEDISEYE == 1 | PEDISREM == 1 | PEDISPHY == 1 |
                                             PEDISDRS == 1 | PEDISOUT == 1))]
  # A_HGA: 31-38 below high school; 39 HS; 40 some college, no degree (MEPS
  # codes these as HS diploma); 41-42 associate (MEPS "other degree"); 43+ BA+.
  x[, educ := factor(data.table::fcase(age < 19, "child", A_HGA <= 38, "lt_hs", A_HGA <= 40, "hs", A_HGA <= 42, "assoc",
                                       default = "ba_plus"), c("child", "lt_hs", "hs", "assoc", "ba_plus"))]
  x[, famsize := factor(data.table::fcase(FPERSONS <= 1, "1", FPERSONS == 2, "2", FPERSONS <= 4, "3-4", default = "5+"),
                        c("1", "2", "3-4", "5+"))]
  povlev <- x[, data.table::fifelse(FPOVCUT > 0, 100 * FTOTVAL / FPOVCUT, 999)]
  x[, pov := factor(data.table::fcase(povlev < 100, "lt100", povlev < 200, "100-199", povlev < 400, "200-399", default = "400+"),
                    c("lt100", "100-199", "200-399", "400+"))]
  x[, agec := age_cat(age)]
  x[, mg := model_group(age, female)]
  x[]
}

# Draw one category per row from a probability matrix (columns = levels).
draw_from_probs <- function(P, u) {
  cp <- t(apply(P, 1, cumsum))
  if (is.null(dim(cp))) cp <- matrix(cp, ncol = 1)
  pmin(rowSums(cp < u) + 1L, ncol(P))
}

# Calibration to the aligned MEPS (option; default "none" leaves results unchanged).
# The CPS-based model predicts less for privately insured people than the MEPS
# they were trained on (CPS covariates are coarser than MEPS), so the CPS mean
# runs below the aligned MEPS mean. This scales dollars (not probabilities) so
# the weighted mean expected spending of privately insured CPS people matches
# the aligned MEPS mean of full-year privately insured people, nationally
# ("meps_total") or within each age/sex model group ("meps_by_group").
meps_private_targets <- function(obj, aging) {
  pool <- data.table::copy(obj$pool)[full_year_private == TRUE]
  pool[, mg := as.character(model_group(age, female))]
  pool[, s := spend * aging]
  c(total = sum(pool$s * pool$w) / sum(pool$w),
    pool[, .(m = sum(s * w) / sum(w)), by = mg][, stats::setNames(m, mg)])
}

calibration_factors <- function(x, mu0, obj, aging, calibrate) {
  f <- rep(1, nrow(x))
  if (calibrate == "none") return(f)
  tg <- meps_private_targets(obj, aging)
  priv <- x$NOW_PRIV == 1
  wm <- function(i) sum(x$wgt[i] * mu0[i]) / sum(x$wgt[i])
  if (calibrate == "meps_total") {
    f[] <- tg[["total"]] / wm(priv)
  } else if (calibrate == "meps_by_group") {
    for (g in unique(as.character(x$mg))) {
      i <- as.character(x$mg) == g
      f[i] <- tg[[g]] / wm(priv & i)
    }
  } else stop("calibrate must be 'none', 'meps_total' or 'meps_by_group'", call. = FALSE)
  f
}

impute_cps_spending <- function(x, obj, seed, aging, state_rel, min_donors = 20L, calibrate = "none") {
  fit <- obj$fit; G <- fit$n_groups
  loadNamespace("MASS"); loadNamespace("nnet")
  data.table::setorder(x, pid)   # fixed order so the seeded draws are reproducible
  set.seed(seed)

  # ---- Prior-year spending (CBO footnote 44) ----------------------------------
  # Model-based stand-in for CBO's cold deck: draw a prior-year spending bin
  # from the MEPS multinomial model given all other regressors. Infants are
  # coded "0", as in the estimation sample.
  x[, prior := factor(ifelse(age == 0, "0", NA_character_), prior_levels)]
  u_prior <- stats::runif(nrow(x))
  for (mg_ in names(fit$models)) {
    i <- which(as.character(x$mg) == mg_ & x$age > 0)
    if (!length(i)) next
    m <- fit$models[[mg_]]
    xi <- apply_level_maps(x[i], m$maps[setdiff(names(m$maps), "prior")])
    Pq <- stats::predict(m$prior, newdata = xi, type = "probs")
    if (is.null(dim(Pq))) Pq <- matrix(Pq, nrow = length(i))
    lev <- m$prior$lev
    x[i, prior := factor(lev[draw_from_probs(Pq, u_prior[i])], prior_levels)]
  }

  # ---- Group probabilities ----------------------------------------------------
  P <- predict_group_probs(fit, x)

  # ---- Dollar amounts within each group --------------------------------------
  # CBO "randomly imputes dollar spending amounts conditional on being in each
  # health spending group." One draw per person per group from MEPS donors in
  # the same age/sex model group, pooled across groups if a cell is thin.
  S <- matrix(0, nrow(x), G)
  d <- obj$donors
  for (g in 2:G) for (mg_ in names(fit$models)) {
    i <- which(as.character(x$mg) == mg_)
    pool <- d[grp == g & mg == mg_]
    if (nrow(pool) < min_donors) pool <- d[grp == g]
    S[i, g] <- pool$spend[sample.int(nrow(pool), length(i), replace = TRUE, prob = pool$w)]
  }
  S <- S * aging   # base-year (2024) dollars -> 2026 dollars
  S <- S * calibration_factors(x, rowSums(P * S), obj, aging, calibrate)

  # ---- State factors ------------------------------------------------------------
  # Scale so that, among privately insured CPS people under 65, the state
  # pattern of mean expected spending matches NHEA PHI spending per enrollee,
  # then renormalize so the national private mean is unchanged.
  mu0 <- rowSums(P * S)
  priv <- x$NOW_PRIV == 1
  st <- data.table::data.table(GESTFIPS = x$GESTFIPS[priv], w = x$wgt[priv], mu = mu0[priv])[
    , .(mu_s = sum(w * mu) / sum(w), w_s = sum(w)), by = GESTFIPS]
  st[, rel_cps := mu_s / (sum(mu_s * w_s) / sum(w_s))]
  st <- merge(st, state_rel[, .(GESTFIPS, rel_nhea)], by = "GESTFIPS", all.x = TRUE)
  if (anyNA(st$rel_nhea)) stop("State factor missing for some CPS states.", call. = FALSE)
  st[, factor_raw := rel_nhea / rel_cps]
  st[, factor := factor_raw * sum(mu_s * w_s) / sum(mu_s * w_s * factor_raw)]
  f_i <- st$factor[match(x$GESTFIPS, st$GESTFIPS)]
  S <- S * f_i

  list(x = x, P = P, S = S, state = st)
}
