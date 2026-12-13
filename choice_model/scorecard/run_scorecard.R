#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/run_scorecard.R
# Unified v0.2 scorecard runner across locked calibrations L and A.
#
# Usage (from repository root, thread-pinned):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R [options]
#
# Options:
#   --policy=all | comma list of:
#       eptc_perm, eptc_temp, pl119_reversal, public_option, medicare_buyin, medikids
#   --cal=L,A            Calibrations to run (default: L,A)
#   --po-access=none     Public option employer access: none | small_group | all_firms (default: none)
#   --dry-run            Validate configs, inputs, and policy specs without solving (~2s)
#   --out=results/scorecard_v02/policy_scores.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
if (!file.exists(file.path(root, "choice_model/R/00_params.R"))) {
  stop("Run from the repository root.", call. = FALSE)
}
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

args <- commandArgs(trailingOnly = TRUE)
opt <- function(key, default = NULL) {
  h <- args[startsWith(args, paste0("--", key, "="))]
  if (length(h)) sub("^[^=]*=", "", h[1]) else default
}
has_flag <- function(flag) paste0("--", flag) %in% args

ALL_POLICIES <- c("eptc_perm", "eptc_temp", "pl119_reversal", "public_option", "medicare_buyin", "medikids")
pol_arg <- opt("policy", "all")
policies <- if (identical(pol_arg, "all")) ALL_POLICIES else strsplit(pol_arg, ",", fixed = TRUE)[[1]]
bad_pol <- setdiff(policies, ALL_POLICIES)
if (length(bad_pol)) stop("Unknown policy: ", paste(bad_pol, collapse = ", "), call. = FALSE)

cals <- strsplit(opt("cal", "L,A"), ",", fixed = TRUE)[[1]]
bad_cal <- setdiff(cals, c("L", "A"))
if (length(bad_cal)) stop("Unknown calibration: ", paste(bad_cal, collapse = ", "), call. = FALSE)

po_access <- opt("po-access", "none")
if (!po_access %in% c("none", "small_group", "all_firms")) stop("Invalid --po-access", call. = FALSE)

dry_run <- has_flag("dry-run")
out_csv <- opt("out", "results/scorecard_v02/policy_scores.csv")
dir.create(dirname(out_csv), recursive = TRUE, showWarnings = FALSE)

CAL_CONFIGS <- list(
  L = "choice_model/config/v02_literature.R",
  A = "choice_model/config/v02_anchored_2026.R"
)

sch <- applicable_pct_schedules()

# ---- Helper: extract standardized coverage & ledger row from score_policy() ----
extract_score_row <- function(res, policy_id, policy_label, cal_name, timing_label, elapsed_s, note = "") {
  # p2_coverage() schema: scope in singles/families/total, band "ALL" for the all-income row, delta in `change`.
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                        convention == "esi_priority" & band == "ALL"]
  get_d <- function(g) {
    v <- cov[group == g, change]
    if (length(v) == 1L) as.numeric(v) else NA_real_
  }
  # Route S puts PAR on its own line; absent when the split is off, so treat as 0 for conservation checks.
  d_par <- if ("PAR" %in% cov$group) get_d("PAR") else 0
  d_un <- get_d("UN")
  d_ins <- -d_un
  led <- res$ledger
  cy <- if (!is.null(led) && !is.null(led$cy)) led$cy else NULL
  get_cy <- function(pattern) {
    if (is.null(cy)) return(NA_real_)
    idx <- grep(pattern, cy$line, ignore.case = TRUE)
    if (length(idx) >= 1L) as.numeric(cy$change_B[idx[1]]) else NA_real_
  }
  data.table(
    policy_id = policy_id,
    policy_label = policy_label,
    calibration = cal_name,
    timing = timing_label,
    d_insured_m = d_ins,
    d_mkt_m = get_d("MKT"),
    d_esi_m = get_d("ESI"),
    d_mcd_m = get_d("MCD"),
    d_off_m = get_d("OFF"),
    d_un_m = d_un,
    d_par_m = d_par,
    d_mbi_m = 0,
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_change_b = as.numeric(res$ptc$full$change_B),
    mcd_fed_b = if (!is.null(led$medicaid$change_B)) as.numeric(led$medicaid$change_B) else NA_real_,
    esi_excl_b = if (!is.null(led$esi$revenue_gain_B)) -as.numeric(led$esi$revenue_gain_B) else NA_real_,
    net_fed_1yr_b = get_cy("^Net federal cost"),
    offers_lost_m = if (!is.null(res$offers) && !is.null(res$offers$offers_lost_m)) as.numeric(res$offers$offers_lost_m) else 0,
    elapsed_s = round(elapsed_s, 1),
    run_date = format(Sys.Date(), "%Y-%m-%d"),
    note = note
  )
}

# ---- Helper: extract standardized row from mbi_solve() ----
extract_mbi_row <- function(B, sol, ref, cal_name, elapsed_s, note = "") {
  # mbi_solve() returns the solved state itself (factors, P_mbi, outer$converged); ref is mbi_reference(B).
  led <- mbi_ledger(B, sol, ref)
  dc <- led$coverage$change_total
  get_c <- function(k) if (k %in% names(dc)) as.numeric(dc[[k]]) else NA_real_
  d_un <- get_c("UN")
  bench_pct <- 100 * (as.numeric(sol$factors[["S"]]) / as.numeric(ref$factors[["S"]]) - 1)
  data.table(
    policy_id = "medicare_buyin",
    policy_label = "Medicare Buy-In (Age 55+)",
    calibration = cal_name,
    timing = "Steady state (2026 base)",
    d_insured_m = -d_un,
    d_mkt_m = get_c("MKT"),
    d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"),
    d_off_m = get_c("OFF"),
    d_un_m = d_un,
    d_par_m = 0,
    d_mbi_m = get_c("MBI"),
    bench_pct = bench_pct,
    ptc_change_b = as.numeric(led$ptc$change_B),
    mcd_fed_b = as.numeric(led$medicaid_change_B),
    esi_excl_b = -as.numeric(led$esi$revenue_gain_B),
    net_fed_1yr_b = as.numeric(led$net_federal_B),
    offers_lost_m = NA_real_,
    elapsed_s = round(elapsed_s, 1),
    run_date = format(Sys.Date(), "%Y-%m-%d"),
    note = sprintf("MBI take-up %.2fM at $%.0f/yr (%s)%s",
                   led$mbi$persons_fw_m, led$mbi$premium,
                   if (isTRUE(sol$outer$converged)) "converged" else "unconverged",
                   if (nzchar(note)) paste0("; ", note) else "")
  )
}

# ---- Upsert helper so every completed policy is saved immediately ----
upsert_row <- function(row_dt, path) {
  if (file.exists(path)) {
    # Keep text columns as text: fread otherwise parses run_date as IDate and empty notes as logical, and rbind then NAs them.
    old <- fread(path, colClasses = list(character = c("timing", "run_date", "note")))
    old <- old[!(policy_id == row_dt$policy_id & calibration == row_dt$calibration)]
    out <- rbindlist(list(old, row_dt), fill = TRUE)
  } else {
    out <- row_dt
  }
  setorder(out, policy_id, calibration)
  fwrite(out, path)
  cat(sprintf("  -> Saved %s (%s) to %s [dIns=%+.2fM, dMKT=%+.2fM, dESI=%+.2fM, bench=%+.1f%%, netFed=$%+.1fB, %.0fs]\n",
              row_dt$policy_id, row_dt$calibration, path,
              row_dt$d_insured_m, row_dt$d_mkt_m, row_dt$d_esi_m,
              row_dt$bench_pct, row_dt$net_fed_1yr_b, row_dt$elapsed_s))
}

# ---- Dry run validation ----
if (dry_run) {
  cat("DRY RUN: checking configs, base file, and policy list...\n")
  for (cn in cals) {
    prm <- cm_params_from_config(CAL_CONFIGS[[cn]])
    bf <- cm_base_file(root, prm$base_file)
    stopifnot(file.exists(bf))
    cat(sprintf("  [OK] %s: beta_2021=%.4f, base=%s\n", cn, prm$beta_single_2021, basename(bf)))
  }
  for (fn_name in c("calibrate_baseline", "score_policy", "p3_pl119_compose", "p3_switch_b",
                    "p3_switch_redeterm", "po_config", "mbi_setup", "mbi_eval", "mbi_solve",
                    "mbi_ledger", "p5_medikids")) {
    stopifnot(exists(fn_name, mode = "function"))
  }
  cat("  [OK] All policy module functions verified\n")
  cat(sprintf("  [OK] Policies queued (%d): %s\n", length(policies), paste(policies, collapse = ", ")))
  cat(sprintf("  [OK] Public option employer access: %s\n", po_access))
  cat(sprintf("  [OK] Output CSV: %s\n", out_csv))
  quit(status = 0L)
}

# ---- Main execution loop ----
for (cn in cals) {
  cat(sprintf("\n================ Calibration %s (%s) ================\n", cn, CAL_CONFIGS[[cn]]))
  prm_base <- cm_params_from_config(CAL_CONFIGS[[cn]])
  bf <- cm_base_file(root, prm_base$base_file)
  p_master <- readRDS(bf)

  cat(sprintf("[%s] Calibrating baseline for %s...\n", format(Sys.time(), "%H:%M:%S"), cn))
  t_cal <- proc.time()[["elapsed"]]
  bc <- calibrate_baseline(copy(p_master), prm_base, sch$current_law_2026)
  bc$p_file <- bf
  cat(sprintf("[%s] Baseline calibrated in %.1fs (R0=%.4f)\n",
              format(Sys.time(), "%H:%M:%S"), proc.time()[["elapsed"]] - t_cal, bc$R0))

  for (pol in policies) {
    cat(sprintf("[%s] Running %s under %s...\n", format(Sys.time(), "%H:%M:%S"), pol, cn))
    t0 <- proc.time()[["elapsed"]]

    if (pol == "eptc_perm") {
      res <- score_policy(bc, list(
        label = paste0("ePTC Permanent (", cn, ")"),
        sched_scen = sch$enhanced,
        offers = list(mode = "perm")
      ))
      row <- extract_score_row(res, "eptc_perm", "Enhanced PTC Extension (Permanent)", cn,
                               "Steady state (perm offers)", proc.time()[["elapsed"]] - t0)
      upsert_row(row, out_csv)

    } else if (pol == "eptc_temp") {
      res <- score_policy(bc, list(
        label = paste0("ePTC Temporary (", cn, ")"),
        sched_scen = sch$enhanced,
        offers = list(mode = "temp")
      ))
      row <- extract_score_row(res, "eptc_temp", "Enhanced PTC Extension (Through 2028)", cn,
                               "Temporary (temp offers)", proc.time()[["elapsed"]] - t0)
      upsert_row(row, out_csv)

    } else if (pol == "pl119_reversal") {
      mod_pl119 <- p3_pl119_compose(
        WR = p3_switch_b(),
        RD = p3_switch_redeterm()
      )
      res <- score_policy(bc, list(
        label = paste0("P.L. 119-21 Core Provisions (", cn, ")"),
        sched_scen = sch$current_law_2026,
        elig_modifier = mod_pl119,
        offers = list(mode = "perm"),
        force_full = TRUE
      ))
      row <- extract_score_row(res, "pl119_reversal", "P.L. 119-21 (OBBBA) Health Provisions", cn,
                               "Steady state (Medicaid WR + redeterm)", proc.time()[["elapsed"]] - t0,
                               note = "Work requirements + semi-annual redeterminations on current-law 2026 base")
      upsert_row(row, out_csv)

    } else if (pol == "public_option") {
      bc_po <- if (po_access == "none") bc else {
        prm_po <- cm_params_from_config(CAL_CONFIGS[[cn]], po_employer_access = po_access)
        b_tmp <- calibrate_baseline(copy(p_master), prm_po, sch$current_law_2026)
        b_tmp$p_file <- bf
        b_tmp
      }
      res <- score_policy(bc_po, list(
        label = paste0("Public Option (", po_access, ", ", cn, ")"),
        sched_scen = sch$current_law_2026,
        offers = list(mode = "perm"),
        po = po_config()
      ))
      row <- extract_score_row(res, "public_option", "Public Option (Marketplace + Small-Group)", cn,
                               sprintf("Steady state (access=%s)", po_access), proc.time()[["elapsed"]] - t0,
                               note = sprintf("po_employer_access=%s", po_access))
      upsert_row(row, out_csv)

    } else if (pol == "medicare_buyin") {
      prm_mbi <- cm_params_from_config(CAL_CONFIGS[[cn]], mbi_on = TRUE)
      B <- mbi_setup(bc, prm_mbi, sch$current_law_2026, root = root, offers = "none")
      ref <- mbi_reference(B)            # buy-in off, ACA root at the base (as in tests/test_medicare_buyin.R)
      sol <- mbi_solve(B, ref = ref)
      row <- extract_mbi_row(B, sol, ref, cn, proc.time()[["elapsed"]] - t0,
                             note = "Standalone pool, fixed offers (full ledger)")
      upsert_row(row, out_csv)

    } else if (pol == "medikids") {
      # mk_family_alt (the mBk family variant) refuses credit = "bar"; "enrolled_only" is the as-written 36B(c)(2)(D) rule,
      # matching tests/test_medikids_v02.R.
      mod_mk <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
      res <- score_policy(bc, list(
        label = paste0("MediKids K18 (", cn, ")"),
        sched_scen = sch$current_law_2026,
        elig_modifier = mod_mk,
        mk_family_alt = TRUE,
        new_mcd_rule = "neutral",
        offers = list(mode = "perm")
      ))
      row <- extract_score_row(res, "medikids", "MediKids (S. 5037, Ages 0-18)", cn,
                               "Steady state (K18, neutral MCD rule)", proc.time()[["elapsed"]] - t0)
      upsert_row(row, out_csv)
    }
  }
}

cat("\nScorecard run complete. Next: Rscript choice_model/scorecard/render_report.R\n")
