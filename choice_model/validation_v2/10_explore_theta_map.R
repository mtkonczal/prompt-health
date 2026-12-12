# EXPLORATORY (D74): not preregistered; never used to set theta or beta. Locked config, no model code edited.
# Question: in the locked v0.2 model the uninsured pay min(kappa * s, cap) plus theta = 0.025 times c(fpl) times the
# unpaid remainder, so going uninsured is cheap and no metal beats it structurally for nearly all subsidized singles
# (expiration_mechanisms_2026-12-11.md, section 4). Does giving coverage real value against health risk (a larger
# theta) change the 2026 enhanced-credit expiration response once beta is refit to the same Tier 1 studies?
# Map: theta in {0.025 (control), 0.25, 1}. For each theta:
#   1. Refit beta (single = family, as D82a) to CommCare and pooled Tebaldi with the D82a household loss, search and
#      selection rule, copied from 01_fit_literature_elasticities.R (not edited; theta is an argument here). The fit
#      runs on the Phase 2 config with MKT nest mu = 0.5, as D82a does. Offer kappa slopes are NOT refit: the fit
#      evaluates household moments at the Phase 2 kappa as D82a did (checked below that the household moments do not
#      depend on kappa), and the backcast uses the locked kappa. If the D82a grid (35..85) holds no passing beta, the
#      grid is extended to 10..300 with the same procedure; flagged in the output.
#   2. Rerun Backcast 1 (2025 base, Addendum 1, enhanced -> 2026 statutory, premiums re-solved as graded) on the
#      locked config with beta_single_2021, beta_family_2021, un_debt_theta_2021 and un_debt_theta overridden, as the
#      Option A path of 02_backcast_real_world.R does. Baseline shifters recalibrate at each theta.
#   Outputs per theta: individual-market and Marketplace change, Marketplace change by FPL band against OEP, bronze,
#   silver and gold mass change against OEP, single exit rates by expected-spending quintile, and the share of
#   subsidized singles for whom silver (and every metal) is structurally worse than uninsured.
# Control: theta = 0.025 must reproduce beta = 58.6222 and the graded -26.5% (stops otherwise).
# After D89 this pins old L (config at ccbdbc5, pre-D87 code) and stops on the current tree by design.
# Stop rule: if theta = 0.25 or 1 brings the individual-market change to -22.3% or smaller in magnitude with both
# Tier 1 targets passing, theta is a main lever for a future revision; if not, theta is in for realism only. If beta
# cannot be refit to pass both targets at a theta, that is the result for that theta. One run of the map, then stop.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/10_explore_theta_map.R
# Resume after a crash: a theta whose fit_result.csv exists in choice_model/output/theta_map/ is read, not refit.
library(data.table)
setDTthreads(1L)
stopifnot(!length(commandArgs(TRUE)))
t_start <- Sys.time()

thetas <- c(0.025, 0.25, 1)
locked_beta <- 58.6222265538123
raw_dir <- "choice_model/output/theta_map"
cur_dir <- "results/validation_v2/exploratory"
cur_files <- file.path(cur_dir, paste0("theta_map_", c("summary", "fit", "by_fpl", "metals", "exits_quintile", "money_metric"), ".csv"))
if (any(file.exists(cur_files))) stop("Refusing to overwrite: ", paste(cur_files[file.exists(cur_files)], collapse = ", "))
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Firewall: locked config unchanged ---------------------------------------------------------
config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
phase2 <- "choice_model/config/rebaseline_phase2.R"
lock_sha <- "9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079"
stopifnot(file.exists(config), file.exists(hash_file), file.exists(phase2),
          system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L,
          startsWith(system2("shasum", c("-a", "256", config), stdout = TRUE), lock_sha),
          !length(system2("git", c("status", "--porcelain", "--", config, hash_file, phase2, "choice_model/R",
                                   "choice_model/validation_v2/01_fit_literature_elasticities.R"), stdout = TRUE)))
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R")) {
  source(file.path("choice_model", "validation_v2", f))
}
stopifnot(tier1_enable_gnl_kernel())
stopifnot(startsWith(system2("shasum", c("-a", "256", "choice_model/validation_v2/child_income_limits_2026.csv"), stdout = TRUE),
                     "df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8"))
locked_prm <- cm_params_from_config(config)
stopifnot(isTRUE(all.equal(locked_prm$beta_single_2021, locked_beta, tolerance = 0)),
          locked_prm$un_debt_theta == 0.025, locked_prm$un_w_theta_low == 1)

# The D82a fit setup at the locked values must differ from the locked config only in the offer kappa slopes.
local({
  fit <- cm_params_from_config(phase2, un_debt_theta_2021 = 0.025, un_debt_theta = 0.025)
  fit$mu["MKT"] <- fit$mu_family["MKT"] <- 0.50
  fit$beta <- fit$beta_single_2021 <- fit$beta_family_2021 <- locked_beta
  differ <- Filter(function(n) !identical(locked_prm[n], fit[n], ignore.environment = TRUE),
                   union(names(locked_prm), names(fit)))
  message("D82a fit setup vs locked config, differing fields: ", paste(differ, collapse = ", "))
  stopifnot(identical(differ, "offer_kappa_size"))
})

# ---- Part 1: beta refit (copied from 01_fit_literature_elasticities.R, theta as an argument) ----
sched26 <- applicable_pct_schedules()$current_law_2026
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
fitted <- spec[role == "fit"]
fitted[, block := fifelse(startsWith(moment, "offer_"), "offer", "household")]
fitted[, scale := fifelse(moment == "tebaldi_overall", upper - target, se)]
fitted[, weight := 1 / (.N * scale^2), by = block]
weights <- setNames(fitted$weight, fitted$moment)
targets <- setNames(fitted$target, fitted$moment)
stopifnot(abs(weighted.mean(age$target, age_w) - targets[["tebaldi_overall"]]) < 1e-12)
band_cc <- unlist(spec[moment == "commcare_any_beta", .(lower, upper)])
band_tb <- unlist(spec[moment == "tebaldi_overall", .(lower, upper)])

with_aggregate <- function(m) {
  young <- names(age_w)[1:2]
  old <- names(age_w)[4:5]
  c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
    tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) -
      abs(weighted.mean(m[old], age_w[old])))
}
loss <- function(m) sum(weights[names(m)] * (m - targets[names(m)])^2)
household_loss <- function(m) loss(m[fitted[block == "household", moment]])
household_margin <- function(m) {
  x <- m[fitted[block == "household", moment]]
  h <- fitted[block == "household"]
  c(x - h$lower, h$upper - x, m[["tebaldi_age_gradient"]])
}
household_pass <- function(m) {
  g <- household_margin(m)
  all(head(g, -1) >= 0) && tail(g, 1) > 0
}
grid0 <- sort(c(seq(35, 85, 5), 57.58087))                       # the D82a grid
grid_ext <- sort(unique(c(seq(10, 30, 5), grid0, seq(90, 300, 15))))  # used only if grid0 has no passing beta

fit_beta <- function(theta, fit_dir) {
  res_file <- file.path(fit_dir, "fit_result.csv")
  if (file.exists(res_file)) {
    message(sprintf("theta %g: resuming from %s", theta, res_file))
    return(fread(res_file))
  }
  dir.create(fit_dir, recursive = TRUE, showWarnings = FALSE)
  t0 <- Sys.time()
  defaults <- cm_params_from_config(phase2, un_debt_theta_2021 = theta, un_debt_theta = theta)
  defaults$mu["MKT"] <- defaults$mu_family["MKT"] <- 0.50
  people <- readRDS(cm_base_file(file = defaults$base_file))
  plans <- build_plan_designs(people, defaults)
  evaluate <- function(beta, prm0 = defaults) {
    prm <- prm0
    prm$beta <- prm$beta_single_2021 <- prm$beta_family_2021 <- beta
    S <- setup_singles(people, prm, sched26, plans)
    F <- setup_families(people, prm, sched26, plans)
    e <- eval_both(S, F, prm, sched26, 1)
    with_aggregate(tier1_household_moments(S, F, prm, sched26, e))
  }
  trace <- data.table()
  cache <- new.env(parent = emptyenv())
  live <- new.env(parent = emptyenv())
  key <- function(b) sprintf("%.12g", b)
  record <- function(b, m, source) {
    stopifnot(all(is.finite(m)))
    row <- as.data.table(c(list(beta = b, loss = household_loss(m), source = source,
                                household_pass = household_pass(m)), as.list(m)))
    trace <<- rbind(trace, row)
    fwrite(trace, file.path(fit_dir, "tier1_trace.csv"))
    cache[[key(b)]] <- m
    if (source == "live") live[[key(b)]] <- m
    message(sprintf("theta %g: beta %.6f, household loss %.8f, pass %s", theta, b, row$loss, row$household_pass))
    m
  }
  measure <- function(b, require_live = FALSE) {
    entry <- if (require_live) live[[key(b)]] else cache[[key(b)]]
    if (!is.null(entry)) return(entry)
    record(b, evaluate(b), "live")
  }
  # D82a lines 108-131, unchanged except that grid points whose evaluation errors are dropped (none expected on grid0).
  run_search <- function(grid) {
    ok <- vapply(grid, function(b) !inherits(tryCatch(measure(b), error = function(e) e), "error"), logical(1))
    if (!all(ok)) message("theta ", theta, ": dropped grid points with evaluation errors: ", paste(grid[!ok], collapse = ", "))
    grid <- grid[ok]
    by_grid <- vapply(grid, function(b) household_margin(measure(b)), numeric(5))
    limits <- c(min(grid), max(grid))
    for (i in seq_len(nrow(by_grid))) {
      g <- by_grid[i, ]
      limits <- c(limits, grid[g == 0])
      for (j in which(head(g, -1) * tail(g, -1) < 0)) {
        boundary <- uniroot(function(b) household_margin(measure(b, require_live = TRUE))[i],
                            grid[j + 0:1], tol = 0.002, check.conv = TRUE)
        limits <- c(limits, boundary$root)
      }
    }
    limits <- sort(unique(limits))
    admissible <- vapply(seq_len(length(limits) - 1L), function(i) {
      household_pass(measure(mean(limits[i + 0:1]), require_live = TRUE))
    }, logical(1))
    for (b in limits) measure(b, require_live = TRUE)
    if (any(admissible)) {
      for (i in which(admissible)) {
        optimize(function(b) household_loss(measure(b, require_live = TRUE)), limits[i + 0:1], tol = 0.01)
      }
    } else {
      optimize(function(b) household_loss(measure(b, require_live = TRUE)), range(grid), tol = 0.01)
    }
  }
  run_search(grid0)
  extended <- !nrow(trace[source == "live" & household_pass == TRUE])
  if (extended) {
    message(sprintf("theta %g: no passing beta on the D82a grid; extending to %g..%g", theta, min(grid_ext), max(grid_ext)))
    run_search(grid_ext)
  }
  qualified <- trace[source == "live" & household_pass == TRUE]
  best <- if (nrow(qualified)) qualified[which.min(loss)] else trace[source == "live"][which.min(loss)]
  b <- best$beta
  m <- live[[key(b)]]
  # Household moments must not depend on the offer kappa slopes (so holding kappa at either value is the same fit).
  k_lock <- defaults
  k_lock$offer_kappa_size <- locked_prm$offer_kappa_size
  kappa_gap <- if (theta == 0.025) max(abs(evaluate(b, k_lock) - m)) else NA_real_
  lv <- trace[source == "live"]
  res <- data.table(theta = theta, beta = b, household_loss = household_loss(m), household_pass = household_pass(m),
                    commcare = m[["commcare_any_beta"]], commcare_lower = band_cc[[1]], commcare_upper = band_cc[[2]],
                    commcare_pass = m[["commcare_any_beta"]] >= band_cc[[1]] && m[["commcare_any_beta"]] <= band_cc[[2]],
                    tebaldi_overall = m[["tebaldi_overall"]], tebaldi_lower = band_tb[[1]], tebaldi_upper = band_tb[[2]],
                    tebaldi_pass = m[["tebaldi_overall"]] >= band_tb[[1]] && m[["tebaldi_overall"]] <= band_tb[[2]],
                    age_gradient = m[["tebaldi_age_gradient"]], age_gradient_pass = m[["tebaldi_age_gradient"]] > 0,
                    extended_grid = extended, n_live_evals = nrow(lv),
                    beta_searched_min = min(lv$beta), beta_searched_max = max(lv$beta),
                    commcare_range_min = min(lv$commcare_any_beta), commcare_range_max = max(lv$commcare_any_beta),
                    tebaldi_range_min = min(lv$tebaldi_overall), tebaldi_range_max = max(lv$tebaldi_overall),
                    kappa_invariance_gap = kappa_gap,
                    fit_minutes = as.numeric(difftime(Sys.time(), t0, units = "mins")))
  fwrite(res, res_file)
  fwrite(as.data.table(as.list(m)), file.path(fit_dir, "moments_at_beta.csv"))
  res
}

# ---- Part 2: Backcast 1 at (beta, theta) -------------------------------------------------------
input <- "choice_model/output/phase3-inputs"
schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")
files_2025 <- c(person = "data/processed/base_file/asec2025_persons_v6.rds",
                wealth = file.path(input, "wealth_2025.rds"),
                tiers = file.path(input, "exchange_py2025_state_tiers.csv"),
                designs = file.path(input, "exchange_py2025_designs.csv"),
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
                oep_gradient = "results/validation_v2/exploratory/fpl_gradient_2025_2026.csv")
stopifnot(all(file.exists(files_2025)))
# Copied from 08_explore_expiration_mechanisms.R; overrides as in the Option A path of 02_backcast_real_world.R.
params_2025 <- function(over = list()) {
  do.call(cm_params_from_config, c(list(config, real_plans = FALSE, wealth_file = files_2025[["wealth"]],
                                        affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                                        base_align_mkt_u65 = NA_real_, pov_guideline_year = 2024L), over))
}
theta_over <- function(beta, theta) list(beta_single_2021 = beta, beta_family_2021 = beta,
                                         un_debt_theta_2021 = theta, un_debt_theta = theta)
# Overrides at the locked values must reproduce the locked 2025 parameter vector exactly.
local({
  a <- params_2025(); b <- params_2025(theta_over(locked_beta, 0.025))
  differ <- Filter(function(n) !identical(a[n], b[n], ignore.environment = TRUE), union(names(a), names(b)))
  stopifnot(!length(differ))
})
settings_2025 <- function(over) {
  p <- params_2025(over)
  prices <- fread(files_2025[["tiers"]])
  designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            all(is.finite(prices$ratio_B)), all(is.finite(prices$ratio_G)),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(files_2025[["metal_shares"]])
  counts <- oep[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  stopifnot(all(is.finite(shares)), all(shares > 0))
  p$tier_share_target <- shares / sum(shares)
  p
}
band_of <- function(f) fcase(f < 100, "lt100", f <= 150, "100_150", f <= 200, "150_200", f <= 250, "200_250",
                             f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")
band_order <- c("lt100", "100_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500", "all")
oep_fpl <- fread(files_2025[["oep_gradient"]])[, .(band = fifelse(band == "all_known", "all", band), oep_pct)]
oep_metal <- c(B = 100 * (9.15 / 7.27 - 1), S = 100 * (9.85 / 13.68 - 1), G = 100 * (3.97 / 3.20 - 1))  # as in 09
wmed <- function(x, w) { ok <- is.finite(x); if (!any(ok)) NA_real_ else matrixStats_wmedian(x[ok], w[ok]) }

backcast <- function(theta, beta) {
  prm <- settings_2025(theta_over(beta, theta))
  stopifnot(prm$beta_single_2021 == beta, prm$beta_family_2021 == beta, prm$un_debt_theta == theta,
            identical(prm$offer_kappa_size, locked_prm$offer_kappa_size))
  people <- readRDS(files_2025[["person"]])
  bc <- calibrate_baseline(people, prm, schedules$enhanced)
  rm(people); invisible(gc())
  S <- bc$S; F <- bc$F; base <- bc$base_eval
  solved <- solve_premiums(S, F, prm, schedules$current_law_2026, bc$R0, verbose = FALSE, base = base, b0 = bc$b0)
  runs <- list(base = base, solved = solved)
  d <- S$d
  # Singles, person level (08)
  s_group <- function(a) fcase(a %in% c("mB", "mS", "mG"), "MKT", a %in% c("oB", "oS", "oG"), "OFF", default = a)
  kinds <- c("UN", "MCD", "ESI", "MKT", "OFF")
  sing <- data.table(pid = d$pid, wgt = d$wgt, fpl_proj = d$fpl_proj, elig_ptc = base$sp$elig_ptc,
                     exp_spend = rowSums(S$sg$P * S$sg$S))
  for (r in names(runs)) {
    g <- s_group(colnames(runs[[r]]$sP))
    for (k in kinds) set(sing, j = paste0(tolower(k), "_", r), value = d$wgt * rowSums(runs[[r]]$sP[, g == k, drop = FALSE]))
    for (t in metals) set(sing, j = paste0("m", t, "_", r), value = d$wgt * runs[[r]]$sP[, paste0("m", t)])
  }
  sing[, band := band_of(fpl_proj)]
  # Family members (08), with Marketplace metal masses (09)
  mem <- F$fam$mem; h <- F$fam$hiu
  famm <- data.table(wgt = mem$wgt, fpl_proj = h$fpl_proj[mem$h])
  for (r in names(runs)) {
    m <- matrix(0, nrow(mem), length(kinds) + 3L, dimnames = list(NULL, c(kinds, paste0("m", metals))))
    for (a in fm_alts) {
      kind <- fm_member_type(a, fm_member_cover(mem, a))
      pr <- mem$wgt * runs[[r]]$fP[mem$h, a]
      for (k in kinds) m[, k] <- m[, k] + pr * (kind == k)
      if (!is.na(fm_tier[[a]])) m[, paste0("m", fm_tier[[a]])] <- m[, paste0("m", fm_tier[[a]])] + pr * (kind == "MKT")
    }
    for (k in colnames(m)) set(famm, j = paste0(tolower(k), "_", r), value = m[, k])
  }
  famm[, band := band_of(fpl_proj)]
  stopifnot(isTRUE(all.equal(famm$mkt_base, famm$mb_base + famm$ms_base + famm$mg_base, tolerance = 1e-10)))
  # Totals
  tot <- function(r, k) (sum(sing[[paste0(k, "_", r)]]) + sum(famm[[paste0(k, "_", r)]])) / 1e6
  totals <- rbindlist(lapply(c("marketplace", "individual_market", "uninsured", "medicaid", "esi"), function(x) {
    f <- function(r) switch(x, marketplace = tot(r, "mkt"), individual_market = tot(r, "mkt") + tot(r, "off"),
                            uninsured = tot(r, "un"), medicaid = tot(r, "mcd"), esi = tot(r, "esi"))
    data.table(metric = x, base_m = f("base"), scenario_m = f("solved"))
  }))
  gt400 <- function(r) (sum(sing[fpl_proj > 400][[paste0("mkt_", r)]]) + sum(famm[fpl_proj > 400][[paste0("mkt_", r)]])) / 1e6
  totals <- rbind(totals, data.table(metric = "marketplace_gt400", base_m = gt400("base"), scenario_m = gt400("solved")))
  metal_tot <- function(r, t) (sum(sing[[paste0("m", t, "_", r)]]) + sum(famm[[paste0("m", tolower(t), "_", r)]])) / 1e6
  totals <- rbind(totals, rbindlist(lapply(metals, function(t) data.table(metric = paste0("metal_", t),
                                                                          base_m = metal_tot("base", t), scenario_m = metal_tot("solved", t)))))
  totals[, pct_change := 100 * (scenario_m / base_m - 1)]
  totals[, `:=`(theta = theta, beta = beta, silver_factor = solved$phi)]
  # By FPL band, Marketplace persons (08 pooled)
  by_fpl <- rbindlist(lapply(band_order, function(b) {
    ys <- if (b == "all") sing else sing[band == b]; yf <- if (b == "all") famm else famm[band == b]
    w <- sum(ys$mkt_base) + sum(yf$mkt_base)
    data.table(band = b, base_mkt_m = w / 1e6, pct_mkt = 100 * ((sum(ys$mkt_solved) + sum(yf$mkt_solved)) / w - 1))
  }))
  by_fpl <- merge(by_fpl, oep_fpl, by = "band", all.x = TRUE)[order(match(band, band_order))]
  by_fpl[, theta := theta]
  # Single exits by expected-spending quintile (08)
  sub <- sing[mkt_base > 0]
  q <- function(x, w, k) { o <- order(x); cw <- cumsum(w[o]) / sum(w); b <- integer(length(x)); b[o] <- pmin(k, floor(cw * k - 1e-9) + 1L); b }
  sub[, spend_quintile := paste0("Q", q(exp_spend, mkt_base, 5L))]
  exits <- sub[, .(base_mkt_m = sum(mkt_base) / 1e6, exit_m = (sum(mkt_base) - sum(mkt_solved)) / 1e6,
                   to_un_m = (sum(un_solved) - sum(un_base)) / 1e6,
                   mean_exp_spend = sum(mkt_base * exp_spend) / sum(mkt_base)), by = spend_quintile][order(spend_quintile)]
  exits[, `:=`(pct_exit = 100 * exit_m / base_mkt_m, theta = theta)]
  # Money metric, subsidized single Marketplace enrollees (08 section 4)
  flo <- prm$log_cons_floor
  Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  rows <- which(sing$elig_ptc & d$elig_mkt & sing$mkt_base > 0)
  money <- function(e) {
    costs <- cm_log_costs(d, prm, e$sp, S$mom)
    P <- S$mom$P[rows, , drop = FALSE]; Y <- d$income[rows]
    Va <- function(a, x) beta * rowSums(P * log(pmax(Y - e$sp$C[rows, a] - x - costs[[a]][rows, , drop = FALSE], flo)))
    vun <- Va("UN", 0)
    solve_x <- function(a, target) {
      lo <- rep(-1e5, length(rows)); hi <- pmax(Y, 1)
      for (i in 1:60) { mid <- (lo + hi) / 2; up <- Va(a, mid) > target; lo[up] <- mid[up]; hi[!up] <- mid[!up] }
      x <- (lo + hi) / 2
      x[Va(a, hi) > target] <- NA_real_
      x
    }
    out <- list()
    for (a in c("mB", "mS", "mG")) {
      out[[paste0(a, "_struct")]] <- solve_x(a, vun)
      out[[paste0(a, "_shift")]] <- solve_x(a, vun + Sh[rows, "UN"] - Sh[rows, a])
    }
    as.data.table(out)
  }
  mm <- rbind(cbind(state = "enhanced", sing[rows, .(band, mkt_base)], money(base)),
              cbind(state = "statutory_solved", sing[rows, .(band, mkt_base)], money(solved)))
  money_metric <- rbindlist(lapply(band_order, function(b) {
    y <- if (b == "all") mm else mm[band == b]
    y[, .(band = b, base_mkt_m = sum(mkt_base) / 1e6 / 2,
          silver_struct_med = wmed(mS_struct, mkt_base), silver_shift_med = wmed(mS_shift, mkt_base),
          bronze_struct_med = wmed(mB_struct, mkt_base), gold_struct_med = wmed(mG_struct, mkt_base),
          share_silver_struct_below_un = 100 * sum(mkt_base * (mS_struct < 0), na.rm = TRUE) / sum(mkt_base),
          share_all_metals_struct_below_un = 100 * sum(mkt_base * (pmax(mB_struct, mS_struct, mG_struct) < 0), na.rm = TRUE) / sum(mkt_base),
          censored_share = 100 * sum(mkt_base * is.na(mS_struct)) / sum(mkt_base)), by = state]
  }))[order(state, match(band, band_order))]
  money_metric[, theta := theta]
  list(totals = totals, by_fpl = by_fpl, exits = exits, money_metric = money_metric)
}

# ---- Run the map ------------------------------------------------------------------------------
# The control backcast runs first (locked beta, about 2 minutes) so a backcast error or a failed reproduction stops the
# run before any refit. Each theta's refit then runs; the control refit must return the locked beta.
fits <- list(); bcs <- list()
save_bc <- function(tag, out) for (n in names(out)) fwrite(out[[n]], file.path(raw_dir, sprintf("backcast_%s_%s.csv", tag, n)))
message(sprintf("==== Control Backcast 1 at the locked beta and theta (%s) ====", format(Sys.time(), "%H:%M")))
bcs[["theta_0.025"]] <- backcast(0.025, locked_beta)
print(bcs[["theta_0.025"]]$totals)
im0 <- bcs[["theta_0.025"]]$totals[metric == "individual_market", pct_change]
if (abs(im0 - (-26.4785506489534)) > 0.05)
  stop(sprintf("Control individual-market change %.3f%% does not reproduce the graded -26.48%%", im0))
save_bc("theta_0.025", bcs[["theta_0.025"]])
for (th in thetas) {
  tag <- sprintf("theta_%s", format(th))
  message(sprintf("==== theta %g: beta refit (%s) ====", th, format(Sys.time(), "%H:%M")))
  fr <- fit_beta(th, file.path(raw_dir, paste0("fit_", tag)))
  print(fr)
  fits[[tag]] <- fr
  if (th == 0.025) {
    # Control: must reproduce the D82a beta; household moments must not depend on kappa. Its backcast ran above.
    if (abs(fr$beta - locked_beta) > 1e-3) stop(sprintf("Control refit beta %.6f differs from locked %.6f", fr$beta, locked_beta))
    if (is.finite(fr$kappa_invariance_gap) && fr$kappa_invariance_gap > 1e-10)
      stop(sprintf("Household moments depend on offer kappa (gap %.3g)", fr$kappa_invariance_gap))
    next
  }
  message(sprintf("==== theta %g: Backcast 1 at beta %.6f (%s) ====", th, fr$beta, format(Sys.time(), "%H:%M")))
  bcs[[tag]] <- backcast(th, fr$beta)
  print(bcs[[tag]]$totals)
  save_bc(tag, bcs[[tag]])
}

# ---- Curated tables ---------------------------------------------------------------------------
fit_tab <- rbindlist(fits)
tot <- rbindlist(lapply(bcs, `[[`, "totals"))
fpl <- rbindlist(lapply(bcs, `[[`, "by_fpl"))
ex <- rbindlist(lapply(bcs, `[[`, "exits"))
mm <- rbindlist(lapply(bcs, `[[`, "money_metric"))
summary_tab <- fit_tab[, .(theta, beta, commcare, commcare_pass, tebaldi_overall, tebaldi_pass, age_gradient_pass, extended_grid)]
summary_tab <- merge(summary_tab, tot[metric == "individual_market", .(theta, individual_market_pct = pct_change, kff_pct = -18)], by = "theta")
summary_tab <- merge(summary_tab, tot[metric == "marketplace", .(theta, marketplace_pct = pct_change)], by = "theta")
summary_tab <- merge(summary_tab, tot[metric == "marketplace_gt400", .(theta, marketplace_gt400_pct = pct_change)], by = "theta")
summary_tab <- merge(summary_tab, tot[metric == "uninsured", .(theta, uninsured_pct = pct_change)], by = "theta")
summary_tab <- merge(summary_tab, dcast(tot[startsWith(metric, "metal_")], theta ~ metric, value.var = "pct_change"), by = "theta")
summary_tab <- merge(summary_tab, dcast(ex, theta ~ spend_quintile, value.var = "pct_exit"), by = "theta")
summary_tab <- merge(summary_tab, mm[state == "enhanced" & band == "all",
                                     .(theta, share_silver_struct_below_un, share_all_metals_struct_below_un)], by = "theta")
summary_tab[, stop_rule_lever := theta != 0.025 & commcare_pass & tebaldi_pass & age_gradient_pass & individual_market_pct >= -22.3]
metals_tab <- tot[startsWith(metric, "metal_")][, oep_pct := oep_metal[sub("metal_", "", metric)]]
fwrite(summary_tab, cur_files[1]); fwrite(fit_tab, cur_files[2]); fwrite(fpl, cur_files[3])
fwrite(metals_tab, cur_files[4]); fwrite(ex, cur_files[5]); fwrite(mm, cur_files[6])
print(summary_tab[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 2) else v)])
print(dcast(fpl, band + oep_pct ~ theta, value.var = "pct_mkt")[order(match(band, band_order))][, lapply(.SD, function(v) if (is.numeric(v)) round(v, 1) else v)])
message(sprintf("Stop rule: theta is a main lever = %s", any(summary_tab$stop_rule_lever)))
cat(sprintf("Done in %.1f min\n", as.numeric(difftime(Sys.time(), t_start, units = "mins"))))
