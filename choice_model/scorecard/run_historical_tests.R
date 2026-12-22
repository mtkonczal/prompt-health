#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/run_historical_tests.R
# Apples-to-apples out-of-sample historical tests on locked PROMPT (v02_literature.R):
#   1a. 2018 Arkansas Medicaid Work Requirements (ages 30-49, baseline p3_switch_b)
#   1b. 2018 Arkansas Medicaid Work Requirements (ages 30-49, CPS annual-work-pattern sensitivity)
#   2a. National Work Requirements (baseline p3_switch_b) vs CBO 61837 (-5.3M) & Urban (-4.9M)
#   2b. National Work Requirements (CPS annual-work-pattern sensitivity)
#   3.  2023 IRS Family Glitch Fix under 2023 enhanced-credit schedule (sch$enhanced)
#
# Run from repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_historical_tests.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

args <- commandArgs(TRUE)
cfg_arg <- grep("^--config=", args, value = TRUE)
if (!length(cfg_arg) || !nzchar(sub("^--config=", "", cfg_arg[1]))) {
  stop("run_historical_tests.R requires --config=<path> (e.g. --config=choice_model/config/v0310_literature.R).", call. = FALSE)
}
cfg_path <- sub("^--config=", "", cfg_arg[1])
args <- setdiff(args, cfg_arg)
out_arg <- grep("^--out=", args, value = TRUE)
args <- setdiff(args, out_arg)
out_csv <- if (length(out_arg)) sub("^--out=", "", out_arg[1]) else if (length(args)) args[1] else NULL
if (is.null(out_csv) || !nzchar(out_csv)) {
  stop("run_historical_tests.R requires --out=<csv> (or positional output CSV path; prevents overwriting locked v0.2 outputs).", call. = FALSE)
}
dir.create(dirname(out_csv), recursive = TRUE, showWarnings = FALSE)
cat(sprintf("[%s] Config: %s | Out: %s\n", format(Sys.time(), "%H:%M:%S"), cfg_path, out_csv))
prm <- cm_params_from_config(cfg_path)
sch <- applicable_pct_schedules()
bf  <- cm_base_file(root, prm$base_file)
p_master <- readRDS(bf)

cat(sprintf("[%s] Calibrating PROMPT baseline (%s)...\n", format(Sys.time(), "%H:%M:%S"), cm_beta_label(prm)))
t0 <- proc.time()[["elapsed"]]
bc <- calibrate_baseline(copy(p_master), prm, sch$current_law_2026)
bc$p_file <- bf
cat(sprintf("[%s] Baseline calibrated in %.1fs\n", format(Sys.time(), "%H:%M:%S"), proc.time()[["elapsed"]] - t0))

get_cov <- function(res) {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                        convention == "esi_priority" & band == "ALL"]
  setNames(as.numeric(cov$change), cov$group)
}

# ---- Helper: age-restricted + optional CPS annual-work-pattern work-req sensitivity ----
# Hand-set stylized dropout probabilities by CPS annual weeks/hours (NOT SIPP-imputed;
# replaces uniform procedural_ratio=1 for diagnostic sensitivity only):
#   - Full-year, full-time workers (WKSWORK >= 48 & HRSWK >= 35): 8%
#   - Part-year or part-time workers (annual-compliant but <48 wks or <35 hrs/wk): 35%
#   - Remaining exempt/compliant adults: 15%
make_wr_modifier <- function(states = "all_adult_group", age_min = 19L, age_max = 64L,
                             sipp_mode = FALSE, seed = 20261128L) {
  base_mod <- p3_switch_b(states = states, procedural_ratio = if (sipp_mode) 0 else 1, seed = seed)
  f <- function(p) {
    fips <- p3_resolve_states(p, states, p3_applicable_adult, "all_adult_group")
    in_age <- p$A_AGE >= age_min & p$A_AGE <= age_max
    app <- which(p3_applicable_adult(p) & p$GESTFIPS %in% fips & in_age)

    if (!sipp_mode) {
      # Run baseline p3_switch_b, then restore rows outside [age_min, age_max]
      p_orig_elig <- p$medicaid_chip_elig_hisim
      p_orig_rules <- p$medicaid_chip_elig_rules
      p <- base_mod(p)
      out_age <- !in_age
      if (any(out_age)) {
        p[out_age, `:=`(medicaid_chip_elig_hisim = p_orig_elig[out_age],
                        medicaid_chip_elig_rules = p_orig_rules[out_age],
                        ptc_barred = FALSE)]
      }
      return(p)
    }

    # CPS annual-work-pattern sensitivity: run annual screen (procedural_ratio = 0) to get substantive noncompliers
    p_orig_elig <- p$medicaid_chip_elig_hisim
    p_orig_rules <- p$medicaid_chip_elig_rules
    p <- base_mod(p)
    # Restore outside age window first
    out_age <- !in_age
    if (any(out_age)) {
      p[out_age, `:=`(medicaid_chip_elig_hisim = p_orig_elig[out_age],
                      medicaid_chip_elig_rules = p_orig_rules[out_age],
                      ptc_barred = FALSE)]
    }
    # Now identify compliant/exempt rows inside app that were NOT already denied
    still_ok <- app[p$medicaid_chip_elig_hisim[app] %in% TRUE]
    if (length(still_ok)) {
      q <- p[still_ok]
      wks <- as.numeric(q$WKSWORK); wks[is.na(wks)] <- 0
      hrs <- as.numeric(q$HRSWK);   hrs[is.na(hrs)] <- 0
      earns <- as.numeric(q$PEARNVAL); earns[is.na(earns)] <- 0
      working <- (wks > 0) | (earns > 0)
      ft_fy <- working & (wks >= 48) & (hrs >= 35)
      pt_py <- working & !ft_fy
      # Hand-set stylized dropout probabilities (not SIPP-imputed)
      prob <- ifelse(ft_fy, 0.08, ifelse(pt_py, 0.35, 0.15))
      u_draw <- p3_with_seed(seed + 77L, stats::runif(length(still_ok)))
      drop_rows <- still_ok[u_draw < prob]
      if (length(drop_rows)) {
        p[drop_rows, `:=`(medicaid_chip_elig_rules = FALSE,
                          medicaid_chip_elig_hisim = FALSE,
                          ptc_barred = TRUE)]
      }
    }
    p
  }
  f
}

# Print Arkansas 30-49 unweighted sample size & population
ar_fips <- p3_state_fips()[["AR"]]
ar_30_49 <- which(p3_applicable_adult(p_master) & p_master$GESTFIPS == ar_fips &
                    p_master$A_AGE >= 30L & p_master$A_AGE <= 49L)
ar_30_49_m <- sum(p_master$wgt[ar_30_49]) / 1e6
cat(sprintf("\nArkansas 30-49 applicable expansion adults: unweighted N = %d, weighted = %.3fM (%.0fk)\n",
            length(ar_30_49), ar_30_49_m, 1000 * ar_30_49_m))

rows <- list()

run_wr_case <- function(test_id, label, states, age_min, age_max, sipp_mode, target_m, comparator) {
  cat(sprintf("\n[%s] Running %s...\n", format(Sys.time(), "%H:%M:%S"), label))
  t1 <- proc.time()[["elapsed"]]
  mod <- make_wr_modifier(states = states, age_min = age_min, age_max = age_max, sipp_mode = sipp_mode)
  p_chk <- mod(copy(p_master))
  denied_m <- sum(p_master$wgt[p_master$medicaid_chip_elig_hisim %in% TRUE & !(p_chk$medicaid_chip_elig_hisim %in% TRUE)]) / 1e6
  res <- score_policy(bc, list(
    label = label,
    sched_scen = sch$current_law_2026,
    elig_modifier = mod,
    offers = list(mode = "none"),
    force_full = TRUE
  ))
  dc <- get_cov(res)
  d_mcd <- dc[["MCD"]]; d_un <- dc[["UN"]]
  s_un <- if (abs(d_mcd) > 1e-6) d_un / (-d_mcd) else NA_real_
  pct_target_lost <- if (target_m > 0) 100 * (-d_mcd) / target_m else NA_real_
  cat(sprintf("  Done in %.1fs: denied=%.3fM, dMCD=%+.4fM (%.1f%% of target), dUN=%+.4fM, dESI=%+.4fM, s_UN=%.1f%%\n",
              proc.time()[["elapsed"]] - t1, denied_m, d_mcd, pct_target_lost, d_un, dc[["ESI"]], 100 * s_un))
  data.table(
    test_id = test_id,
    test_name = label,
    comparator = comparator,
    d_insured_m = -d_un,
    d_mcd_m = d_mcd,
    d_esi_m = dc[["ESI"]],
    d_mkt_m = dc[["MKT"]],
    d_off_m = dc[["OFF"]],
    pct_target_lost = round(pct_target_lost, 1),
    s_un_pct = round(100 * s_un, 1),
    elapsed_s = round(proc.time()[["elapsed"]] - t1, 1)
  )
}

nat_app <- which(p3_applicable_adult(p_master) & p_master$GESTFIPS %in% p3_resolve_states(p_master, "all_adult_group", p3_applicable_adult, "all_adult_group"))
nat_app_m <- sum(p_master$wgt[nat_app]) / 1e6
cat(sprintf("National applicable expansion adults (19-64): unweighted N = %d, weighted = %.2fM\n", length(nat_app), nat_app_m))

rows[[1]] <- run_wr_case("ar_30_49_base", "Arkansas 2018 Work Req (ages 30-49, baseline CPS)",
                         "AR", 30L, 49L, FALSE, ar_30_49_m,
                         "Sommers et al. (NEJM 2019): ~25% of targeted 30-49 lost Medicaid; ~0 ESI shift")
rows[[2]] <- run_wr_case("ar_30_49_sipp", "Arkansas 2018 Work Req (ages 30-49, CPS annual-work-pattern sensitivity)",
                         "AR", 30L, 49L, TRUE, ar_30_49_m,
                         "Sommers et al. (NEJM 2019): ~25% of targeted 30-49 lost Medicaid; ~0 ESI shift")
rows[[3]] <- run_wr_case("nat_wr_base", "National Work Req (19-64, baseline CPS)",
                         "all_adult_group", 19L, 64L, FALSE, nat_app_m,
                         "CBO 61837 (-5.3M uninsured, sec. 71119); Urban Mar 2026 (-3.0M to -7.0M, med -4.9M / -27%)")
rows[[4]] <- run_wr_case("nat_wr_sipp", "National Work Req (19-64, CPS annual-work-pattern sensitivity)",
                         "all_adult_group", 19L, 64L, TRUE, nat_app_m,
                         "CBO 61837 (-5.3M uninsured, sec. 71119); Urban Mar 2026 (-3.0M to -7.0M, med -4.9M / -27%)")

# ---- Test 3: 2023 IRS Family Glitch Fix under 2023 ENHANCED schedule ----
cat(sprintf("\n[%s] Running Test 3: 2023 IRS Family Glitch Fix (under enhanced PTC schedule)...\n", format(Sys.time(), "%H:%M:%S")))
t3 <- proc.time()[["elapsed"]]
prm_fg <- cm_params_from_config(cfg_path, family_glitch = "1")
bc_fg  <- calibrate_baseline(copy(p_master), prm_fg, sch$enhanced)
F_fix  <- setup_families(copy(p_master), prm, sch$enhanced, bc_fg$plans)
F_fix$cal  <- bc_fg$F$cal
F_fix$cal0 <- bc_fg$F$cal0
e_fg0 <- bc_fg$base_eval
e_fg1 <- solve_premiums_silver(bc_fg$S, F_fix, prm, sch$enhanced, base = e_fg0, b0 = bc_fg$b0, verbose = FALSE)
d_fg  <- proj_modeled(e_fg1) - proj_modeled(e_fg0)
cat(sprintf("  Family Glitch (enhanced) done in %.1fs: dIns=%+.3fM, dMKT=%+.3fM, dESI=%+.3fM, dMCD=%+.3fM, dOFF=%+.3fM\n",
            proc.time()[["elapsed"]] - t3, -d_fg[["UN"]], d_fg[["MKT"]], d_fg[["ESI"]], d_fg[["MCD"]], d_fg[["OFF"]]))
rows[[5]] <- data.table(
  test_id = "family_glitch_2023_enh",
  test_name = "2023 IRS Family Glitch Fix (2023 enhanced PTC schedule)",
  comparator = "CBO 58313 (2023-32 avg: +0.4M insured, +0.9M nongroup, -0.6M ESI, +0.1M MCD); early CMS/Urban yr-1 ~+0.2-0.3M MKT",
  d_insured_m = -d_fg[["UN"]],
  d_mcd_m = d_fg[["MCD"]],
  d_esi_m = d_fg[["ESI"]],
  d_mkt_m = d_fg[["MKT"]],
  d_off_m = d_fg[["OFF"]],
  pct_target_lost = NA_real_,
  s_un_pct = NA_real_,
  elapsed_s = round(proc.time()[["elapsed"]] - t3, 1)
)

out <- rbindlist(rows)
fwrite(out, out_csv)
cat("\nSaved", out_csv, "\n")
print(out[, .(test_id, d_insured_m = round(d_insured_m, 3), d_mcd_m = round(d_mcd_m, 3),
              d_esi_m = round(d_esi_m, 3), d_mkt_m = round(d_mkt_m, 3),
              pct_target_lost, s_un_pct)])
