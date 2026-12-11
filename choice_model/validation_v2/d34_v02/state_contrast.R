# PORTED COPY for D34 wave 1 on v0.2. Source: choice_model/analysis/state_contrast.R at git tag archive/v0.1.10-d72 (commit 6aee801).
# Registered in docs/research/preregistrations/validation_scorecard_d34_wave1_decisions.md. Every changed line carries a "# PORT:" comment; all else is verbatim.
# =============================================================================
# state_contrast.R
# D34 state-level paid-enrollment contrast, February 2025 -> February 2026.
# Protocol: docs/research/decisions/aca_state_contrast_decisions.md (bf5d5ef, incl. Reviewer2 ruling 4).
#
# Observed: data.cms.gov monthly effectuated enrollment (Effectuated_Enr by state, February 2025 and
#   February 2026). Primary = latest restated edition (catalog modified 2026-06-26); sensitivity =
#   the 2026-05-05 edition. As filed (references/MANIFEST.md, 2026-12-07) these are the same file:
#   the catalog's only CSV is "..._asof_20260505.csv" and both API datasets match it row for row.
#   The script takes both paths, checks each md5 against MANIFEST.md and reports whether they differ.
# Model: trace unit file (enhanced = scen vs current law = base, CY2026), state = GESTFIPS of the
#   insurance unit, under-65 on-exchange marketplace people (p x tc person weights); no new scenario.
# Sign convention: declines are positive proportions on both sides: d = 1 - after/before
#   (model: 1 - base/scen; observed: 1 - Feb2026/Feb2025).
#
# Exclusions (frozen): rule 1 BHP/basic program MN NY OR DC; rule 2 backfill NM MD CA CT MA;
#   rule 3 platform move IL (sensitivity adds it back); rule 4 small model sample ME; rule 5 NR/missing
#   in either year -> drop from both years (> 5% of included enrollment dropped -> endpoint inconclusive).
#   Enrollment shares excluded are reported per rule (observed Feb 2025 effectuated and model enhanced stock).
#
# Model sampling noise: delete-a-group jackknife, 20 groups of households (PH_SEQ).
# Randomization (one RNG stream after set.seed(20261207), in this order): (1) split-half assignment of
#   households to halves A/B; (2) jackknife group of each household. Households are sorted by PH_SEQ first.
#   JK variance: (G-1)/G * sum_g (theta_(-g) - theta)^2.
#
# S1: R = model decline / observed decline over included states. Model decline 90% JK interval
#   (+/- 1.645 SE) widens R. Observed decline <= 2%: R undefined, fail high. Pass if R interval in
#   [1, 3]; fail high wholly > 3; fail low wholly < 1; else inconclusive. All-51 S1 descriptive.
# S2: weighted (inverse JK variance of the model change) split-half IV: observed decline on the half-B
#   model decline, instrumented by the half-A model decline, with intercept. 90% interval from the
#   heteroskedasticity-robust (HC1) IV SE with t(n - 2). Acceptable range [0.33, 1.0]; slope interval
#   at or below zero (upper end <= 0) fails. Weak-instrument rule: split-half reliability < 0.5 or
#   first-stage F < 10 -> inconclusive. Reliability for the rule = RAW weighted correlation of the
#   half-A and half-B model declines across included states; the Spearman-Brown-corrected value is
#   reported beside it. Reported alongside: reverse-direction IV (A on B), WLS OLS on the full-sample model
#   decline, reliability-corrected OLS (OLS / lambda, lambda = 1 - weighted mean JK variance / weighted
#   variance of the model decline).
# Two-component descriptive regression: model decline = c_hi + c_lo, the 400%+ (projected income) and
#   below-400% contributions ((scen - base) in the band / state scen); WLS of observed on both.
# Sensitivities (no verdict): the 2026-05-05 edition; S2 with covariates (KFF state average benchmark
#   premium change 2025 -> 2026, SBM/SBE indicator for February 2026); + IL; - CO; - NJ, VT, WA;
#   unweighted S2. Descriptive: S2 residuals vs PY2025 OEP share >= 400%, share 100-150%, KFF change;
#   OEP APTC_Cnsmr by state, PY2025 and PY2026 (S3 dropped; descriptive only).
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/state_contrast.R \
#   [--out-dir=results/aca_ptc_reconciliation/state_contrast]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
hit <- grep("^--out-dir=", args, value = TRUE)
out_dir <- if (length(hit)) sub("^--out-dir=", "", hit[1]) else "choice_model/output/d34_v02/state"   # PORT: default output folder (was results/aca_ptc_reconciliation/state_contrast)
units_rds <- "choice_model/output/d34_v02/person_level_2026.csv"   # PORT: v0.2 person table (was the v0.1.10 trace unit file); the name is kept because the manifest block below reads it
EDITION_PRIMARY <- "cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv"   # catalog edition modified 2026-06-26
EDITION_SENS <- "cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv"      # 2026-05-05 edition
KFF_REL <- "kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv"
SEED <- 20261207L; G <- 20L; Z90 <- qnorm(0.95); DEGEN <- 0.02; DROP_MAX <- 0.05
S1_BAND <- c(1, 3); S2_BAND <- c(0.33, 1.0)
EXCL <- list(rule1_bhp = c("MN", "NY", "OR", "DC"), rule2_backfill = c("NM", "MD", "CA", "CT", "MA"),
             rule3_platform_move = "IL", rule4_small_sample = "ME")
fips_abb <- data.table(GESTFIPS = c(1L, 2L, 4L, 5L, 6L, 8L, 9L, 10L, 11L, 12L, 13L, 15L, 16L, 17L, 18L, 19L, 20L, 21L, 22L, 23L, 24L, 25L, 26L,
                                    27L, 28L, 29L, 30L, 31L, 32L, 33L, 34L, 35L, 36L, 37L, 38L, 39L, 40L, 41L, 42L, 44L, 45L, 46L, 47L, 48L,
                                    49L, 50L, 51L, 53L, 54L, 55L, 56L),
                       state = c("AL", "AK", "AZ", "AR", "CA", "CO", "CT", "DE", "DC", "FL", "GA", "HI", "ID", "IL", "IN", "IA", "KS", "KY",
                                 "LA", "ME", "MD", "MA", "MI", "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ", "NM", "NY", "NC", "ND", "OH",
                                 "OK", "OR", "PA", "RI", "SC", "SD", "TN", "TX", "UT", "VT", "VA", "WA", "WV", "WI", "WY"))
STATES <- fips_abb$state
stopifnot(length(STATES) == 51L, setequal(STATES, c(state.abb, "DC")))

manifest <- readLines("references/MANIFEST.md", warn = FALSE)
manifest_md5 <- function(rel) {
  ln <- grep(paste0("`", rel, "`"), manifest, fixed = TRUE, value = TRUE)
  m <- unique(unlist(regmatches(ln, gregexpr("md5 [0-9a-f]{32}|\\| [0-9a-f]{32} \\|", ln))))
  m <- unique(gsub("[^0-9a-f]", "", sub("^md5 ", "", m)))
  if (length(m) != 1L) stop("No unique MANIFEST.md md5 for ", rel, call. = FALSE)
  m
}
check_md5 <- function(rel) {
  f <- file.path("references", rel); got <- unname(tools::md5sum(f)); want <- manifest_md5(rel)
  if (!identical(got, want)) stop(sprintf("md5 mismatch: %s (%s vs MANIFEST %s)", f, got, want), call. = FALSE)
  got
}
wmean <- function(x, w) sum(w * x) / sum(w)
wvar <- function(x, w) sum(w * (x - wmean(x, w))^2) / sum(w)
wcor <- function(x, y, w) sum(w * (x - wmean(x, w)) * (y - wmean(y, w))) / sqrt(sum(w * (x - wmean(x, w))^2) * sum(w * (y - wmean(y, w))^2))

# ---- 1. Model: household x state sums ------------------------------------------------
# PORT: section 1 reads the v0.2 person table (every modeled person; base = current law, scen = enhanced; offers fixed)
# in place of the v0.1.10 trace. Households are all modeled households (decisions file, State paid-enrollment contrast).
pl <- fread(units_rds)   # PORT
stopifnot(all(c("PH_SEQ", "GESTFIPS", "fpl_proj", "mkt_base", "mkt_scen", "pmkt_base", "pmkt_scen") %in% names(pl)))   # PORT
r <- pl[, .(PH_SEQ, GESTFIPS, base = mkt_base, scen = mkt_scen, hi = !is.na(fpl_proj) & fpl_proj >= 400)]   # PORT: same >= 400 boundary as the archived script
r[fips_abb, on = "GESTFIPS", state := i.state]
stopifnot(!anyNA(r$state), !anyNA(r$PH_SEQ))
hh <- r[, .(base = sum(base), scen = sum(scen), base_hi = sum(base * hi), scen_hi = sum(scen * hi)), by = .(state, PH_SEQ)]
# PORT: v0.2 CPS sample behind exclusion rule 4 (Maine): expected unweighted modeled persons enrolled (sum of Marketplace probability), as in
# the archived state_contrast_model.R (exp_cps_persons_*), plus unweighted modeled persons and persons with positive enhanced probability.
me_sample <- merge(fips_abb, pl[, .(exp_cps_persons_scen = sum(pmkt_scen), exp_cps_persons_base = sum(pmkt_base),
                                    n_persons_modeled = .N, n_persons_pmkt_scen_pos = sum(pmkt_scen > 0)), keyby = GESTFIPS], by = "GESTFIPS")   # PORT
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)   # PORT
fwrite(me_sample[order(exp_cps_persons_scen)], file.path(out_dir, "cps_sample_by_state.csv"))   # PORT
# Randomization, fixed order (see header).
hhid <- sort(unique(hh$PH_SEQ))
set.seed(SEED)
half <- sample(rep(c("A", "B"), length.out = length(hhid)))
jkg <- sample(rep(seq_len(G), length.out = length(hhid)))
hh[, `:=`(half = half[match(PH_SEQ, hhid)], jk = jkg[match(PH_SEQ, hhid)])]

state_sums <- function(x) x[, .(base = sum(base), scen = sum(scen), base_hi = sum(base_hi), scen_hi = sum(scen_hi)), keyby = state]
ms <- state_sums(hh)
ms[, `:=`(d_model = 1 - base / scen, c_hi = (scen_hi - base_hi) / scen, c_lo = ((scen - scen_hi) - (base - base_hi)) / scen)]
stopifnot(nrow(ms) == 51L, max(abs(ms$d_model - (ms$c_hi + ms$c_lo))) < 1e-12)
for (h in c("A", "B")) {
  x <- state_sums(hh[half == h])[, .(state, d = 1 - base / scen)]
  ms[x, on = "state", (paste0("d_half", h)) := i.d]
}
jk_state <- rbindlist(lapply(seq_len(G), function(g) state_sums(hh[jk != g])[, .(state, g = g, d = 1 - base / scen)]))
jk_state[ms, on = "state", d_full := i.d_model]
ms[jk_state[, .(v_jk = (G - 1) / G * sum((d - d_full)^2)), by = state], on = "state", v_jk := i.v_jk]
if (anyNA(ms[, .(d_halfA, d_halfB, v_jk)]) || any(ms$v_jk <= 0)) stop("Model half or jackknife estimate missing or zero variance for some state.", call. = FALSE)

# Model national decline over a state set, with JK SE.
model_decline <- function(states) {
  full <- ms[state %in% states, 1 - sum(base) / sum(scen)]
  th <- sapply(seq_len(G), function(g) hh[jk != g & state %in% states, 1 - sum(base) / sum(scen)])
  c(d = full, se = sqrt((G - 1) / G * sum((th - full)^2)))
}

# ---- 2. Observed: effectuated February 2025 and 2026 ---------------------------------------
read_eff <- function(rel) {
  md5 <- check_md5(rel)
  x <- fread(file.path("references", rel), colClasses = "character")
  stopifnot(all(c("State", "Platform", "Year", "Month", "Effectuated_Enr") %in% names(x)))
  x <- x[Month == "February" & Year %in% c("2025", "2026") & State %in% STATES]
  x[, enr := suppressWarnings(as.numeric(gsub("[,\" ]", "", Effectuated_Enr)))]
  w <- dcast(x, State ~ Year, value.var = c("enr", "Platform"), fun.aggregate = function(v) if (length(v) == 1L) v[1] else NA)
  setnames(w, c("State", "enr_2025", "enr_2026", "Platform_2025", "Platform_2026"), c("state", "feb25", "feb26", "plat25", "plat26"))
  miss <- setdiff(STATES, w$state)
  if (length(miss)) w <- rbind(w, data.table(state = miss), fill = TRUE)
  w[, `:=`(feb25 = as.numeric(feb25), feb26 = as.numeric(feb26))]
  list(data = w, md5 = md5)
}
ed1 <- read_eff(EDITION_PRIMARY); ed2 <- read_eff(EDITION_SENS)
editions_identical <- identical(ed1$md5, ed2$md5)

# ---- 3. Exclusions --------------------------------------------------------------------------
rule_states <- EXCL
excl_frozen <- unique(unlist(EXCL))
nr_states <- function(obs) obs[is.na(feb25) | is.na(feb26) | feb25 <= 0, state]
exclusion_table <- function(obs, excl) {
  rbindlist(c(lapply(names(excl), function(nm) {
    s <- excl[[nm]]
    data.table(rule = nm, states = paste(s, collapse = ","), obs_share_feb25 = obs[state %in% s, sum(feb25, na.rm = TRUE)] / obs[, sum(feb25, na.rm = TRUE)],
               model_share_scen = ms[state %in% s, sum(scen)] / ms[, sum(scen)])
  }), list({
    s <- nr_states(obs)
    data.table(rule = "rule5_nr_missing", states = paste(s, collapse = ","), obs_share_feb25 = obs[state %in% s, sum(feb25, na.rm = TRUE)] / obs[, sum(feb25, na.rm = TRUE)],
               model_share_scen = ms[state %in% s, sum(scen)] / ms[, sum(scen)])
  }), list({
    s <- unique(c(unlist(excl), nr_states(obs)))
    data.table(rule = "all_rules", states = paste(sort(s), collapse = ","), obs_share_feb25 = obs[state %in% s, sum(feb25, na.rm = TRUE)] / obs[, sum(feb25, na.rm = TRUE)],
               model_share_scen = ms[state %in% s, sum(scen)] / ms[, sum(scen)])
  })))
}

# ---- 4. Endpoints ------------------------------------------------------------------------------
s1_verdict <- function(R) if (R[1] >= S1_BAND[1] && R[2] <= S1_BAND[2]) "pass" else if (R[1] > S1_BAND[2]) "fail high" else if (R[2] < S1_BAND[1]) "fail low" else "inconclusive"
run_s1 <- function(obs, states, label, verdict = TRUE) {
  o <- obs[state %in% states]
  od <- 1 - sum(o$feb26) / sum(o$feb25)
  md <- model_decline(states)
  m_lo <- md[["d"]] - Z90 * md[["se"]]; m_hi <- md[["d"]] + Z90 * md[["se"]]
  undefined <- od <= DEGEN
  R <- if (undefined) c(Inf, Inf) else c(m_lo, m_hi) / od
  data.table(analysis = label, n_states = length(unique(o$state)), observed_decline = od, model_decline = md[["d"]], model_se_jk = md[["se"]],
             model_lo90 = m_lo, model_hi90 = m_hi, R_point = if (undefined) NA_real_ else md[["d"]] / od,
             R_lo = if (undefined) NA_real_ else R[1], R_hi = if (undefined) NA_real_ else R[2], R_undefined = undefined,
             verdict = if (!verdict) "descriptive" else if (undefined) "fail high (observed decline <= 2%)" else s1_verdict(R))
}

iv_fit <- function(y, x, z, w, W = NULL) {
  # Weighted 2SLS of y on [1, x, W] with instruments [1, z, W]; HC1 robust variance.
  n <- length(y)
  X <- cbind(1, x, W); Z <- cbind(1, z, W)
  sw <- sqrt(w); Xw <- X * sw; Zw <- Z * sw; yw <- y * sw
  PzX <- Zw %*% solve(crossprod(Zw), crossprod(Zw, Xw))
  b <- solve(crossprod(PzX, Xw), crossprod(PzX, yw))
  e <- as.vector(yw - Xw %*% b)
  A <- solve(crossprod(PzX))
  k <- ncol(X)
  V <- A %*% crossprod(PzX * e) %*% A * n / (n - k)
  fs <- lm.fit(Zw, x * sw)                                   # first stage, weighted
  fr <- fs$residuals; rss1 <- sum(fr^2)
  r0 <- lm.fit(Zw[, -2, drop = FALSE], x * sw)$residuals; rss0 <- sum(r0^2)
  Fstat <- (rss0 - rss1) / (rss1 / (n - ncol(Z)))
  list(b = b[2], se = sqrt(V[2, 2]), df = n - k, F = Fstat, resid = e / sw, coef = as.vector(b))
}
wls_fit <- function(y, X, w) {
  X <- cbind(1, X); sw <- sqrt(w)
  f <- lm.fit(X * sw, y * sw); b <- f$coefficients
  e <- f$residuals; n <- length(y); k <- ncol(X)
  A <- solve(crossprod(X * sw))
  V <- A %*% crossprod((X * sw) * e) %*% A * n / (n - k)
  list(b = b, se = sqrt(diag(V)), df = n - k, resid = as.vector(e / sw))
}
s2_verdict <- function(lo, hi, weak) {
  if (weak) return("inconclusive (weak instrument)")
  if (hi <= 0) return("fail (slope at or below zero)")
  if (lo >= S2_BAND[1] && hi <= S2_BAND[2]) "pass" else if (hi < S2_BAND[1] || lo > S2_BAND[2]) "fail" else "inconclusive"
}
run_s2 <- function(obs, states, label, weighted = TRUE, covars = NULL, verdict = TRUE) {
  dt <- merge(ms[state %in% states], obs[state %in% states, .(state, feb25, feb26)], by = "state")
  dt[, y := 1 - feb26 / feb25]
  if (!is.null(covars)) { dt <- merge(dt, covars, by = "state"); stopifnot(!anyNA(dt[, names(covars)[-1], with = FALSE])) }
  w <- if (weighted) 1 / dt$v_jk else rep(1, nrow(dt))
  W <- if (is.null(covars)) NULL else as.matrix(dt[, names(covars)[-1], with = FALSE])
  r_ab <- wcor(dt$d_halfA, dt$d_halfB, w); rel_sb <- 2 * r_ab / (1 + r_ab)
  iv <- iv_fit(dt$y, dt$d_halfB, dt$d_halfA, w, W)
  ivr <- iv_fit(dt$y, dt$d_halfA, dt$d_halfB, w, W)
  ols <- wls_fit(dt$y, cbind(dt$d_model, W), w)
  lambda <- 1 - wmean(dt$v_jk, w) / wvar(dt$d_model, w)
  tq <- qt(0.95, iv$df)
  lo <- iv$b - tq * iv$se; hi <- iv$b + tq * iv$se
  weak <- r_ab < 0.5 || iv$F < 10                          # rule uses the RAW weighted split-half correlation (Conductor ruling)
  res <- data.table(analysis = label, n_states = nrow(dt), weighted = weighted, covariates = if (is.null(covars)) "none" else paste(names(covars)[-1], collapse = "+"),
                    iv_slope = iv$b, iv_se_hc1 = iv$se, iv_lo90 = lo, iv_hi90 = hi, first_stage_F = iv$F,
                    split_half_r = r_ab, reliability_spearman_brown = rel_sb,
                    iv_reverse_slope = ivr$b, iv_reverse_F = ivr$F,
                    ols_slope = ols$b[2], ols_se_hc1 = ols$se[2], lambda_jk = lambda, ols_reliability_corrected = ols$b[2] / lambda,
                    verdict = if (verdict) s2_verdict(lo, hi, weak) else "descriptive")
  list(summary = res, resid = data.table(state = dt$state, y = dt$y, d_model = dt$d_model, iv_resid = iv$resid, weight = w))
}

obs <- ed1$data
nr <- nr_states(obs)
included <- setdiff(STATES, c(excl_frozen, nr))
drop_share_nr <- if (length(nr)) obs[state %in% nr, sum(feb25, na.rm = TRUE)] / obs[state %in% setdiff(STATES, excl_frozen), sum(feb25, na.rm = TRUE)] else 0
too_many_nr <- drop_share_nr > DROP_MAX

s1 <- rbind(run_s1(obs, included, "S1 primary (included states)"),
            run_s1(obs, setdiff(STATES, nr), "S1 all 51 states (descriptive)", verdict = FALSE))
if (too_many_nr) s1[analysis == "S1 primary (included states)", verdict := "inconclusive (> 5% of included enrollment NR/missing)"]
s2p <- run_s2(obs, included, "S2 primary")
if (too_many_nr) s2p$summary[, verdict := "inconclusive (> 5% of included enrollment NR/missing)"]

# Two-component descriptive regression.
tc <- merge(ms[state %in% included], obs[state %in% included, .(state, feb25, feb26)], by = "state")[, y := 1 - feb26 / feb25]
tcf <- wls_fit(tc$y, cbind(tc$c_hi, tc$c_lo), 1 / tc$v_jk)
two_comp <- data.table(term = c("intercept", "c_hi (400%+ contribution)", "c_lo (below-400% contribution)"), coef = tcf$b, se_hc1 = tcf$se, n_states = nrow(tc))

# ---- 5. Sensitivities ---------------------------------------------------------------------------
kff_md5 <- check_md5(KFF_REL)
kff <- fread(file.path("references", KFF_REL), colClasses = "character")
nm2abb <- data.table(location = c(state.name, "District of Columbia"), state = c(state.abb, "DC"))
kff <- merge(kff[timeframe %in% c("2025", "2026")], nm2abb, by = "location")
kff[, bench := as.numeric(gsub("[$, ]", "", `Average Benchmark Premium`))]
kffw <- dcast(kff, state ~ timeframe, value.var = "bench")
setnames(kffw, c("2025", "2026"), c("bench25", "bench26"))
kffw[, kff_bench_change := bench26 / bench25 - 1]
stopifnot(nrow(kffw) == 51L, !anyNA(kffw$kff_bench_change))
cov_dt <- merge(kffw[, .(state, kff_bench_change)], obs[, .(state, sbm_2026 = as.numeric(plat26 == "SBE"))], by = "state")

sens_sets <- list(
  list(label = "edition 2026-05-05", obs = ed2$data, states = setdiff(STATES, c(excl_frozen, nr_states(ed2$data)))),
  list(label = "+ IL", obs = obs, states = union(included, setdiff("IL", nr))),
  list(label = "- CO", obs = obs, states = setdiff(included, "CO")),
  list(label = "- NJ, VT, WA", obs = obs, states = setdiff(included, c("NJ", "VT", "WA"))))
sens_s1 <- rbindlist(lapply(sens_sets, function(z) run_s1(z$obs, z$states, paste("S1", z$label), verdict = FALSE)))
sens_s2 <- rbindlist(c(lapply(sens_sets, function(z) run_s2(z$obs, z$states, paste("S2", z$label), verdict = FALSE)$summary),
                       list(run_s2(obs, included, "S2 covariates (KFF benchmark change, SBM)", covars = cov_dt, verdict = FALSE)$summary,
                            run_s2(obs, included, "S2 unweighted", weighted = FALSE, verdict = FALSE)$summary)), fill = TRUE)

# ---- 6. Descriptive ---------------------------------------------------------------------------------
oep_state <- function(y) {
  rel <- sprintf("cms_oep_puf/%d/%d-oep-state-level-public-use-file.zip", y, y)
  check_md5(rel)
  zf <- file.path("references", rel)
  csv <- grep("State-Level Public Use File\\.csv$", utils::unzip(zf, list = TRUE)$Name, value = TRUE)
  td <- tempfile("puf"); dir.create(td); on.exit(unlink(td, recursive = TRUE))
  utils::unzip(zf, files = csv, exdir = td)
  f <- file.path(td, csv); hl <- grep("State_Abrvtn", readLines(f, n = 10, warn = FALSE))[1]
  x <- fread(f, skip = hl - 1L, colClasses = "character", header = TRUE, encoding = "UTF-8"); setnames(x, 1, "State_Abrvtn")
  x <- x[trimws(State_Abrvtn) %in% STATES]
  num <- function(v) { v <- trimws(gsub("[\",$ ]", "", v)); out <- suppressWarnings(as.numeric(v)); out[v %in% c("NR", "N/A", "NA", "*", "")] <- NA; out }
  bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
  out <- x[, c(.(state = trimws(State_Abrvtn)), lapply(.SD, num)), .SDcols = c(bands, "APTC_Cnsmr", "Cnsmr")]
  out[, reported := rowSums(.SD), .SDcols = bands]
  out[, .(state, share_ge400 = (FPL_400_500 + FPL_GT500) / reported, share_100_150 = FPL_100_150 / reported, aptc_cnsmr = APTC_Cnsmr, cnsmr = Cnsmr)]
}
o25 <- oep_state(2025L); o26 <- oep_state(2026L)
resid_desc <- Reduce(function(a, b) merge(a, b, by = "state", all.x = TRUE),
                     list(s2p$resid, o25[, .(state, oep25_share_ge400 = share_ge400, oep25_share_100_150 = share_100_150)], kffw[, .(state, kff_bench_change)]))
resid_cor <- data.table(variable = c("oep25_share_ge400", "oep25_share_100_150", "kff_bench_change"),
                        weighted_cor_with_iv_resid = sapply(c("oep25_share_ge400", "oep25_share_100_150", "kff_bench_change"), function(v) {
                          k <- !is.na(resid_desc[[v]]); wcor(resid_desc$iv_resid[k], resid_desc[[v]][k], resid_desc$weight[k]) }))
s3_desc <- merge(o25[, .(state, aptc_cnsmr_py2025 = aptc_cnsmr, cnsmr_py2025 = cnsmr)], o26[, .(state, aptc_cnsmr_py2026 = aptc_cnsmr, cnsmr_py2026 = cnsmr)], by = "state")
s3_desc[, aptc_cnsmr_decline := 1 - aptc_cnsmr_py2026 / aptc_cnsmr_py2025]

report_notes <- data.table(note = c(
  sprintf("Editions: primary and 2026-05-05 sensitivity md5 %s / %s (identical: %s).", ed1$md5, ed2$md5, editions_identical),
  "S1 model interval: 90% (+/- 1.645 jackknife SE), matching S2's 90% level; the decisions file does not state the S1 level.",
  "S2 weak-instrument rule uses the RAW weighted split-half correlation (< 0.5 -> inconclusive); the Spearman-Brown-corrected value is reported beside it.",
  "S2 interval: HC1 robust IV SE with t(n - 2); observed declines are administrative counts treated as measured without sampling error.",
  "Covariate KFF change: average benchmark premium (40-year-old, plan-selection weighted) 2026 / 2025 - 1; SBM indicator: platform 'SBE' in February 2026.",
  sprintf("Rule 5 (NR/missing): %s; share of included enrollment dropped %.4f.", if (length(nr)) paste(nr, collapse = ",") else "none", drop_share_nr)))

# ---- 7. Write ----------------------------------------------------------------------------------------
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(s1, file.path(out_dir, "s1.csv"))
fwrite(s2p$summary, file.path(out_dir, "s2.csv"))
fwrite(two_comp, file.path(out_dir, "two_component.csv"))
fwrite(exclusion_table(obs, EXCL), file.path(out_dir, "exclusions.csv"))
fwrite(sens_s1, file.path(out_dir, "sensitivity_s1.csv"))
fwrite(sens_s2, file.path(out_dir, "sensitivity_s2.csv"))
fwrite(merge(ms, obs, by = "state")[, included := state %in% included][, y_observed := 1 - feb26 / feb25], file.path(out_dir, "state_table.csv"))
fwrite(resid_desc, file.path(out_dir, "s2_residuals_descriptive.csv"))
fwrite(resid_cor, file.path(out_dir, "s2_residual_correlations.csv"))
fwrite(s3_desc, file.path(out_dir, "s3_oep_aptc_descriptive.csv"))
fwrite(report_notes, file.path(out_dir, "report_notes.csv"))
fwrite(data.table(file = c(units_rds, file.path("references", c(EDITION_PRIMARY, EDITION_SENS, KFF_REL))),
                  md5 = c(unname(tools::md5sum(units_rds)), ed1$md5, ed2$md5, kff_md5),
                  seed = SEED, jk_groups = G), file.path(out_dir, "manifest_run.csv"))
print(s1); print(s2p$summary)
