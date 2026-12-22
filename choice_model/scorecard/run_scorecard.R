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
#       eptc_perm, eptc_temp, pl119_wr_rd, public_option, medicare_buyin, medikids
#   --cal=L              Calibration to run (only L; Calibration A was retired in v0.2.2)
#   --po-access=none     Public option employer access: none | small_group | all_firms (default: none)
#   --dry-run            Validate configs, inputs, and policy specs without solving (~2s)
#   --offer-temp-mult=x | a,b,c,d   Sensitivity only (v0.2.1 V10): override offer_temp_mult (scalar, or the four size
#                        bins lt25,s25_99,s100_999,s1000p in that order). Affects only eptc_temp.
#   --temp-offers=none   Sensitivity only: hold employer offers fixed in eptc_temp (diagnostic).
#   --rds-dir=DIR        Where the slim per-policy .rds copies go (default choice_model/output/scorecard_v02).
#   --out=results/scorecard_v02/policy_scores.csv
#                        Every federal ledger line goes to <out>_ledger.csv (long format); a slim copy of each result
#                        goes to choice_model/output/scorecard_v02/<policy>_<cal>.rds (gitignored) for later reads.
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

# pl119_wr_rd: ENACTMENT of the P.L. 119-21 work requirement (sec. 71119) and six-month redeterminations (sec. 71107) on the
# current-law 2026 base. It is a partial-scope score; the R/29 module family keeps its historical "reversal" name.
ALL_POLICIES <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin", "medikids")
pol_arg <- opt("policy", "all")
policies <- if (identical(pol_arg, "all")) ALL_POLICIES else strsplit(pol_arg, ",", fixed = TRUE)[[1]]
bad_pol <- setdiff(policies, ALL_POLICIES)
if (length(bad_pol)) stop("Unknown policy: ", paste(bad_pol, collapse = ", "), call. = FALSE)

cals <- strsplit(opt("cal", "L"), ",", fixed = TRUE)[[1]]
if (!all(cals == "L")) stop("Only calibration L exists (Calibration A was retired in v0.2.2).", call. = FALSE)
bad_cal <- setdiff(cals, c("L", "A"))
if (length(bad_cal)) stop("Unknown calibration: ", paste(bad_cal, collapse = ", "), call. = FALSE)

po_access <- opt("po-access", "none")
if (!po_access %in% c("none", "small_group", "all_firms")) stop("Invalid --po-access", call. = FALSE)
mbi_design_opt <- opt("mbi-design", "ma_integrated")
if (!mbi_design_opt %in% c("ma_integrated", "ffs_medigap", "ffs_bare")) stop("Invalid --mbi-design", call. = FALSE)
mbi_offers_opt <- opt("mbi-offers", "perm")
if (!mbi_offers_opt %in% c("perm", "none", "temp")) stop("Invalid --mbi-offers", call. = FALSE)

dry_run <- has_flag("dry-run")
config_opt <- opt("config", NULL)
if (is.null(config_opt) || !nzchar(config_opt)) {
  stop("run_scorecard.R requires --config=<path> (e.g. --config=choice_model/config/v0310_literature.R).", call. = FALSE)
}
out_csv <- opt("out", NULL)
rds_dir <- opt("rds-dir", NULL)
if (!dry_run && (is.null(out_csv) || !nzchar(out_csv) || is.null(rds_dir) || !nzchar(rds_dir))) {
  stop("run_scorecard.R requires explicit --out=<csv> and --rds-dir=<dir> for non-dry runs (prevents overwriting locked v0.2 outputs).", call. = FALSE)
}
if (is.null(out_csv) || !nzchar(out_csv)) out_csv <- "<dry-run>"
if (is.null(rds_dir) || !nzchar(rds_dir)) rds_dir <- "<dry-run>"
if (!dry_run) {
  dir.create(dirname(out_csv), recursive = TRUE, showWarnings = FALSE)
  dir.create(rds_dir, recursive = TRUE, showWarnings = FALSE)
}
ledger_csv <- sub("[.]csv$", "_ledger.csv", out_csv)
otm_arg <- opt("offer-temp-mult", NULL)
otm <- if (is.null(otm_arg)) NULL else {
  v <- as.numeric(strsplit(otm_arg, ",", fixed = TRUE)[[1]])
  if (length(v) == 4L) v <- setNames(v, c("lt25", "s25_99", "s100_999", "s1000p"))
  v
}
temp_offers_mode <- opt("temp-offers", "temp")
if (!temp_offers_mode %in% c("temp", "none")) stop("--temp-offers must be none (default: temp)", call. = FALSE)
# Config loader: adds the sensitivity override only when given, so the default run is unchanged.
load_cal <- function(cfg, ...) {
  if (is.null(otm)) cm_params_from_config(cfg, ...) else cm_params_from_config(cfg, ..., offer_temp_mult = otm)
}
cat(sprintf("[%s] Config: %s\n", format(Sys.time(), "%H:%M:%S"), config_opt))
CAL_CONFIGS <- list(
  L = config_opt
)

sch <- applicable_pct_schedules()

# ---- Helper: extract standardized coverage & ledger row from score_policy() ----
extract_score_row <- function(res, policy_id, policy_label, cal_name, timing_label, elapsed_s, note = "") {
  # p2_coverage() schema: scope in singles/families/total, band "ALL" for the all-income row, delta in `change`.
  # Headline columns stay on esi_priority (an ESI+Medicaid dual counts once, as ESI) so the rows sum to zero.
  # any_source (CBO's convention) leaves ESI unchanged and adds the duals to MCD; d_mcd_any_m and d_dual_m carry it.
  cov_all <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL"]
  cov <- cov_all[convention == "esi_priority"]
  cov_any <- cov_all[convention == "any_source"]
  get_d <- function(g, tab = cov) {
    v <- tab[group == g, change]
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
  # Sum of matching lines, 0 when the line is absent (the module is off for this policy).
  sum_cy <- function(pattern) {
    if (is.null(cy)) return(NA_real_)
    idx <- grep(pattern, cy$line, ignore.case = TRUE)
    if (length(idx)) sum(as.numeric(cy$change_B[idx])) else 0
  }
  ptc_gross <- get_cy("^PTC gross")
  mcd_fed <- if (!is.null(led$medicaid$change_B)) as.numeric(led$medicaid$change_B) else NA_real_
  esi_excl <- if (!is.null(led$esi$revenue_gain_B)) -as.numeric(led$esi$revenue_gain_B) else NA_real_
  fmap100 <- if (!is.null(led$fmap100)) as.numeric(led$fmap100$adj_total_B) else 0
  bhp_1332 <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_net <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net <- get_cy("^Net federal cost")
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
    d_mcd_any_m = get_d("MCD", cov_any),
    d_dual_m = get_d("DUAL_ESI_MCD", cov_any),
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_change_b = as.numeric(res$ptc$full$change_B),   # proj_ptc_full measure (memo; not the ledger line)
    mcd_fed_b = mcd_fed,
    esi_excl_b = esi_excl,
    net_fed_1yr_b = net,
    ptc_gross_b = ptc_gross,
    fmap100_b = fmap100,
    bhp_1332_b = bhp_1332,
    po_net_b = po_net,
    mbi_pool_b = 0,
    ledger_residual_b = net - (ptc_gross + mcd_fed + esi_excl + fmap100 + bhp_1332 + po_net),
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
  bhp_b <- if (!is.null(led$bhp_1332)) sum(as.numeric(led$bhp_1332$change)) else 0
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
    d_mcd_any_m = NA_real_,   # mbi_coverage() reports one convention only
    d_dual_m = NA_real_,
    bench_pct = bench_pct,
    ptc_change_b = as.numeric(led$ptc$change_B),
    mcd_fed_b = as.numeric(led$medicaid_change_B),
    esi_excl_b = -as.numeric(led$esi$revenue_gain_B),
    net_fed_1yr_b = as.numeric(led$net_federal_B),
    ptc_gross_b = as.numeric(led$ptc$change_B),
    fmap100_b = 0,
    bhp_1332_b = bhp_b,
    po_net_b = 0,
    mbi_pool_b = as.numeric(led$mbi$net_federal_B),
    ledger_residual_b = as.numeric(led$net_federal_B) - (as.numeric(led$ptc$change_B) + as.numeric(led$medicaid_change_B) -
                          as.numeric(led$esi$revenue_gain_B) + as.numeric(led$mbi$net_federal_B) + bhp_b),
    offers_lost_m = if (!is.null(sol$offers) && !is.null(sol$offers$passes) && nrow(sol$offers$passes)) {
      as.numeric(tail(sol$offers$passes$offers_lost_m, 1L))
    } else NA_real_,
    elapsed_s = round(elapsed_s, 1),
    run_date = format(Sys.Date(), "%Y-%m-%d"),
    note = sprintf("MBI take-up %.2fM at $%.0f/yr (%s)%s",
                   get_c("MBI"), led$mbi$premium,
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

# ---- Long ledger: every line, flagged by whether it enters the net (memo and sub-lines do not) ----
ledger_long <- function(policy_id, cal_name, cy) {
  dt <- data.table(policy_id = policy_id, calibration = cal_name, line = cy$line, change_B = as.numeric(cy$change_B))
  # PTC outlays + revenue reductions are the two halves of PTC gross; memo lines are labeled "(memo, not in net)".
  dt[, in_net := !grepl("^PTC outlays$|^PTC revenue reductions$|memo, not in net|^Net federal cost$", line)]
  dt[]
}
upsert_ledger <- function(dt, path) {
  if (file.exists(path)) {
    old <- fread(path)
    old <- old[!(policy_id == dt$policy_id[1] & calibration == dt$calibration[1])]
    dt <- rbindlist(list(old, dt), fill = TRUE)
  }
  setorder(dt, policy_id, calibration)
  fwrite(dt, path)
}
save_slim <- function(res, policy_id, cal_name) {
  keep <- intersect(names(res), c("spec", "coverage", "premiums", "offers", "ledger", "ptc", "diagnostics", "stage2", "public_option", "mbk"))
  saveRDS(res[keep], file.path(rds_dir, sprintf("%s_%s.rds", policy_id, cal_name)))
}
# Shared post-solve step for score_policy() results.
finish_score <- function(res, row) {
  upsert_row(row, out_csv)
  if (!is.null(res$ledger$cy)) upsert_ledger(ledger_long(row$policy_id, row$calibration, res$ledger$cy), ledger_csv)
  save_slim(res, row$policy_id, row$calibration)
  if (!is.na(row$ledger_residual_b) && abs(row$ledger_residual_b) > 0.05)
    warning(sprintf("%s (%s): ledger residual $%.3fB exceeds $0.05B", row$policy_id, row$calibration, row$ledger_residual_b), call. = FALSE)
}

# ---- Dry run validation ----
if (dry_run) {
  cat("DRY RUN: checking configs, base file, and policy list...\n")
  for (cn in cals) {
    prm <- load_cal(CAL_CONFIGS[[cn]])
    bf <- cm_base_file(root, prm$base_file)
    stopifnot(file.exists(bf))
    cat(sprintf("  [OK] %s: %s, base=%s\n", cn, cm_beta_label(prm), basename(bf)))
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
  prm_base <- load_cal(CAL_CONFIGS[[cn]])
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
      finish_score(res, row)

    } else if (pol == "eptc_temp") {
      res <- score_policy(bc, list(
        label = paste0("ePTC Temporary (", cn, ")"),
        sched_scen = sch$enhanced,
        offers = list(mode = temp_offers_mode)
      ))
      row <- extract_score_row(res, "eptc_temp", "Enhanced PTC Extension (Through 2028)", cn,
                               "Temporary (temp offers)", proc.time()[["elapsed"]] - t0)
      finish_score(res, row)

    } else if (pol == "pl119_wr_rd") {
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
      row <- extract_score_row(res, "pl119_wr_rd", "P.L. 119-21 Work Requirements + Redeterminations (partial scope)", cn,
                               "Steady state (Medicaid WR + redeterm)", proc.time()[["elapsed"]] - t0,
                               note = "Enactment of secs. 71119 + 71107 only, on current-law 2026 base")
      finish_score(res, row)

    } else if (pol == "public_option") {
      bc_po <- if (po_access == "none") bc else {
        prm_po <- load_cal(CAL_CONFIGS[[cn]], po_employer_access = po_access)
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
      finish_score(res, row)

    } else if (pol == "medicare_buyin") {
      prm_mbi <- load_cal(CAL_CONFIGS[[cn]], mbi_on = TRUE, mbi_design = mbi_design_opt, mbi_ma_util = 1.0)
      B <- mbi_setup(bc, prm_mbi, sch$current_law_2026, root = root, offers = mbi_offers_opt)
      ref <- mbi_reference(B)            # buy-in off, ACA root at the base (as in tests/test_mbi_v02.R)
      sol <- mbi_solve(B, ref = ref)
      row <- extract_mbi_row(B, sol, ref, cn, proc.time()[["elapsed"]] - t0,
                             note = sprintf("Standalone pool, %s, offers=%s (full ledger)", mbi_design_opt, mbi_offers_opt))
      upsert_row(row, out_csv)
      led_m <- mbi_ledger(B, sol, ref)
      mbi_lines <- c("PTC gross", "Medicaid/CHIP federal", "ESI exclusion offset (labeled; revenue gain shown negative)")
      mbi_vals <- c(led_m$ptc$change_B, led_m$medicaid_change_B, -led_m$esi$revenue_gain_B)
      if (!is.null(led_m$bhp_1332)) {
        mbi_lines <- c(mbi_lines, "Basic Health Program PTC component", "Section 1332 pass-through proxy")
        mbi_vals <- c(mbi_vals, unname(led_m$bhp_1332$change))
      }
      mbi_lines <- c(mbi_lines, "Buy-in pool outlays less premium receipts", "Net federal cost")
      mbi_vals <- c(mbi_vals, led_m$mbi$net_federal_B, led_m$net_federal_B)
      mbi_cy <- data.frame(line = mbi_lines, change_B = mbi_vals)
      upsert_ledger(ledger_long("medicare_buyin", cn, mbi_cy), ledger_csv)
      saveRDS(list(sol_factors = sol$factors, P_mbi = sol$P_mbi, outer = sol$outer, ledger = led_m),
              file.path(rds_dir, sprintf("medicare_buyin_%s.rds", cn)))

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
                               "Steady state (K18, neutral MCD rule)", proc.time()[["elapsed"]] - t0,
                               note = "credit = enrolled_only (mk_family_alt refuses bar)")
      finish_score(res, row)
    }
  }
}

cat("\nScorecard run complete. Next: Rscript choice_model/scorecard/render_report.R\n")
