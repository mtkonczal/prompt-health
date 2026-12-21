#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_ladder_po_mbi.R
# Phase 3 Runner for:
#   --part=did : p3_switch_a() Medicaid-expansion reverse-shock stress test
#                (r=0 long-run & r_w Yr 1-3) paired with MEPS-IC 2012-16 DiD.
#   --part=po  : Public Option attribution ladder (E0..E4), 10-yr r_w path,
#                and preregistered persistence sensitivities.
#   --part=mbi : Medicare Buy-In attribution ladder (E0..E4), 10-yr r_w path,
#                and mbi_lambda {0.1, 0.5} bracket (all with mbi_stable_sum=TRUE).
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/v035_phase3_ladder_po_mbi.R --part=did,po,mbi
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

args <- commandArgs(trailingOnly = TRUE)
part_arg <- grep("^--part=", args, value = TRUE)
parts <- if (length(part_arg)) strsplit(sub("^--part=", "", part_arg[1]), ",", fixed = TRUE)[[1]] else c("did", "po", "mbi")
tag_arg <- grep("^--tag=", args, value = TRUE)
tag <- if (length(tag_arg)) paste0("_", sub("^--tag=", "", tag_arg[1])) else ""

out_dir <- file.path(root, "results/validation_v2/v035")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
ladder_csv <- file.path(out_dir, paste0("ladder_v035", tag, ".csv"))
paths_csv  <- file.path(out_dir, paste0("persistence_paths_v035", tag, ".csv"))
psens_csv  <- file.path(out_dir, paste0("persistence_sensitivities_v035", tag, ".csv"))
mbi_lam_csv <- file.path(out_dir, "mbi_lambda_bracket_v035.csv")
did_csv     <- file.path(out_dir, "meps_did_reverse_shock_v035.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "rung", "arm", "note", "regime"), names(dt))))
    for (k in key_cols) if (k %in% names(old) && is.character(dt[[k]])) old[, (k) := as.character(get(k))]
    keep <- rep(TRUE, nrow(old))
    for (i in seq_len(nrow(dt))) {
      m <- rep(TRUE, nrow(old))
      for (k in key_cols) m <- m & (old[[k]] == dt[[k]][i])
      keep <- keep & !m
    }
    out <- rbindlist(list(old[keep], dt), fill = TRUE)
  } else {
    out <- dt
  }
  fwrite(out, path)
}

extract_po_row <- function(res, rung, elapsed_s, note = "") {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  get_c <- function(g) { v <- cov[group == g, change]; if (length(v) == 1L) as.numeric(v) else 0 }
  cy <- res$ledger$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  ptc_g <- get_cy("^PTC gross")
  mcd_b <- as.numeric(res$ledger$medicaid$change_B)
  esi_b <- -as.numeric(res$ledger$esi$revenue_gain_B)
  bhp_b <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b  <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net_b <- get_cy("^Net federal cost")
  on_b  <- if (!is.null(res$ledger$esi$on_budget_gain_B)) -as.numeric(res$ledger$esi$on_budget_gain_B) else NA_real_
  off_b <- if (!is.null(res$ledger$esi$off_budget_gain_B)) -as.numeric(res$ledger$esi$off_budget_gain_B) else NA_real_
  data.table(
    policy_id = "public_option", rung = rung,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"), d_mbi_m = 0,
    offers_lost_m = as.numeric(res$offers$offers_lost_m),
    offers_gained_m = if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0,
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_gross_b = ptc_g, mcd_fed_b = mcd_b, esi_excl_b = esi_b,
    esi_on_budget_b = on_b, esi_off_budget_b = off_b,
    bhp_1332_b = bhp_b, po_net_b = po_b, mbi_pool_b = 0, net_fed_b = net_b,
    cov_cons_m = sum(cov$change),
    ledger_residual_b = net_b - (ptc_g + mcd_b + esi_b + bhp_b + po_b),
    outer_passes = if (!is.null(res$offers$passes)) nrow(res$offers$passes) else NA_integer_,
    outer_gap = if (!is.null(res$offers$outer_gap)) as.numeric(res$offers$outer_gap) else NA_real_,
    elapsed_s = round(elapsed_s, 1),
    note = note
  )
}

extract_mbi_ladder_row <- function(B, sol, ref, rung, elapsed_s, note = "") {
  led <- mbi_ledger(B, sol, ref)
  dc <- led$coverage$change_total
  get_c <- function(k) if (k %in% names(dc)) as.numeric(dc[[k]]) else 0
  bench_pct <- 100 * (as.numeric(sol$factors[["S"]]) / as.numeric(ref$factors[["S"]]) - 1)
  bhp_b <- if (!is.null(led$bhp_1332)) sum(as.numeric(led$bhp_1332$change)) else 0
  ptc_b <- as.numeric(led$ptc$change_B)
  mcd_b <- as.numeric(led$medicaid_change_B)
  esi_b <- -as.numeric(led$esi$revenue_gain_B)
  pool_b <- as.numeric(led$mbi$net_federal_B)
  net_b <- as.numeric(led$net_federal_B)
  on_b  <- -as.numeric(led$esi$on_budget_gain_B)
  off_b <- -as.numeric(led$esi$off_budget_gain_B)
  data.table(
    policy_id = "medicare_buyin", rung = rung,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"), d_mbi_m = get_c("MBI"),
    offers_lost_m = if (!is.null(sol$offers$passes) && nrow(sol$offers$passes)) as.numeric(tail(sol$offers$passes$offers_lost_m, 1L)) else 0,
    offers_gained_m = if (!is.null(sol$offers$gainers)) sum(sol$offers$gainers$wgt * sol$offers$gainers$g) / 1e6 else 0,
    bench_pct = bench_pct,
    ptc_gross_b = ptc_b, mcd_fed_b = mcd_b, esi_excl_b = esi_b,
    esi_on_budget_b = on_b, esi_off_budget_b = off_b,
    bhp_1332_b = bhp_b, po_net_b = 0, mbi_pool_b = pool_b, net_fed_b = net_b,
    cov_cons_m = sum(dc),
    ledger_residual_b = net_b - (ptc_b + mcd_b + esi_b + bhp_b + pool_b),
    outer_passes = if (!is.null(sol$offers$passes)) nrow(sol$offers$passes) else NA_integer_,
    outer_gap = if (!is.null(sol$offers$outer_gap)) as.numeric(sol$offers$outer_gap) else NA_real_,
    elapsed_s = round(elapsed_s, 1),
    note = sprintf("P_mbi=$%.0f/yr (%s); %s", led$mbi$premium,
                   if (isTRUE(sol$outer$converged)) "conv" else "unconv", note)
  )
}

sch <- applicable_pct_schedules()
prm_v03 <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"))
bf <- cm_base_file(root, prm_v03$base_file)
p_master <- readRDS(bf)
r_w   <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
r_est <- 1 - 3.45 / (46.38 + 3.45) - 1.10 / (49.08 + 1.10)
bds <- fread(file.path(root, "choice_model/data/bds_firm_deaths_2017_2022.csv"))[period == "2017-2022"]
delta_s <- setNames(bds$emp_death_rate[match(c("lt25", "s25_99", "s100_999", "s1000p"), bds$size_bin)],
                    c("lt25", "s25_99", "s100_999", "s1000p"))

cat("[P3-POMBI] Calibrating Core v0.3 baseline once...\n")
t_cal <- proc.time()[["elapsed"]]
bc0 <- calibrate_baseline(copy(p_master), prm_v03, sch$current_law_2026)
bc0$p_file <- bf
cat(sprintf("[P3-POMBI] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t_cal, bc0$R0))

bc_with <- function(...) {
  ov <- list(...)
  bc <- bc0; bc$prm <- bc0$prm
  for (k in names(ov)) bc$prm[[k]] <- ov[[k]]
  bc
}

# =============================================================================
# PART 1: p3_switch_a() MEPS-IC DiD reverse-shock stress test
# =============================================================================
if ("did" %in% parts) {
  cat("\n[P3-DID] Running p3_switch_a() Medicaid-expansion reverse-shock stress test (r=0 & r_w Yr 1-3)...\n")
  # Jan-2014 expander FIPS (19 states matching meps_ic_2012_2016_expansion_did.csv)
  jan14_fips <- c(4L, 5L, 8L, 10L, 15L, 17L, 19L, 21L, 24L, 25L, 26L, 32L, 35L, 36L, 38L, 39L, 41L, 44L, 50L, 54L)
  # Wait: verify exact 19 Jan-2014 expanders from v035_meps_did_and_overid.R (exclude early expanders CA/CT/DC/MN/NJ/WA, plus MA=25? Let's keep both all_expansion and strict 19!)
  jan14_19_fips <- c(4L, 5L, 8L, 10L, 15L, 17L, 19L, 21L, 24L, 26L, 32L, 35L, 36L, 38L, 39L, 41L, 44L, 50L, 54L)
  nonexp_19_fips <- c(1L, 12L, 13L, 16L, 20L, 23L, 28L, 29L, 31L, 37L, 40L, 45L, 46L, 47L, 48L, 49L, 51L, 55L, 56L)

  firms <- readRDS(file.path(root, prm_v03$synthetic_firms_file))
  mod_swA <- p3_switch_a(states = "all_expansion")
  bc_v035 <- bc_with(
    offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
    offer_unmatched_priv_impute = "dw_and_p0",
    ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
    ledger_holder2_mtr = FALSE, offer_outer_tol = 1e-8
  )

  summarize_offer_shift <- function(res, regime_label) {
    # Extract P0 and P_eff for holders & gainers directly from res$offers$P0_state / P_state (works for both score_policy and eo_persistence_path!)
    p0_h  <- res$offers$P0_state$h;  pe_h  <- res$offers$P_state$h
    p0_nh <- res$offers$P0_state$nh; pe_nh <- res$offers$P_state$nh
    parse_keys <- function(p0_v, pe_v, role_lab) {
      if (is.null(p0_v) || !length(p0_v)) return(data.table())
      sp <- tstrsplit(names(p0_v), "|", fixed = TRUE)
      data.table(src = sp[[1]], pid = as.integer(sp[[2]]), P0 = unname(as.numeric(p0_v)),
                 P_eff = unname(as.numeric(pe_v[names(p0_v)])), role = role_lab)
    }
    all_w <- rbind(parse_keys(p0_h, pe_h, "holder"), parse_keys(p0_nh, pe_nh, "gainer"))
    j <- match(all_w$pid, firms$workers$pid)
    all_w[, `:=`(
      matched_priv = !is.na(j) & (firms$workers$private[j] %in% TRUE),
      wgt = ifelse(!is.na(j), firms$workers$wgt[j], NA_real_),
      GESTFIPS = ifelse(!is.na(j), firms$workers$GESTFIPS[j], NA_integer_),
      firm_size = ifelse(!is.na(j), firms$workers$size[j], NA_character_)
    )]
    sub <- all_w[matched_priv == TRUE]
    sub[, `:=`(
      dP_repeal_pp = 100 * (P_eff - P0),
      dP_exp_implied_pp = -100 * (P_eff - P0),
      in_jan14 = GESTFIPS %in% jan14_19_fips,
      in_nonexp19 = GESTFIPS %in% nonexp_19_fips,
      in_all_exp = eo_sgrp(GESTFIPS) == "exp"
    )]
    gained_m <- if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0
    lost_m   <- as.numeric(res$offers$offers_lost_m)
    bins <- list(
      all = rep(TRUE, nrow(sub)),
      lt25 = sub$firm_size == "lt25",
      lt100 = sub$firm_size %in% c("lt25", "s25_99"),
      s100_999 = sub$firm_size == "s100_999",
      s1000p = sub$firm_size == "s1000p"
    )
    rbindlist(lapply(names(bins), function(bn) {
      b <- bins[[bn]]
      e19 <- b & sub$in_jan14
      n19 <- b & sub$in_nonexp19
      ea  <- b & sub$in_all_exp
      d_e19 <- weighted.mean(sub$dP_exp_implied_pp[e19], sub$wgt[e19])
      d_n19 <- weighted.mean(sub$dP_exp_implied_pp[n19], sub$wgt[n19])
      data.table(
        regime = regime_label, size_bin = bn,
        all_exp_dP_pp = weighted.mean(sub$dP_exp_implied_pp[ea], sub$wgt[ea]),
        jan14_19_dP_pp = d_e19,
        nonexp_19_dP_pp = d_n19,
        did_19v19_implied_pp = d_e19 - d_n19,
        net_offers_gained_repeal_m = gained_m - lost_m,
        d_mcd_repeal_m = res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority" & group == "MCD", change]
      )
    }))
  }

  # 1) Long-run r=0 converged
  res_swA_r0 <- score_policy(bc_v035, list(label = "p3_switch_a r0_conv", sched_scen = sch$current_law_2026,
                                           elig_modifier = mod_swA, offers = list(mode = "perm"), force_full = TRUE))
  did_rows <- list(summarize_offer_shift(res_swA_r0, "r0_long_run"))
  # 2) Persistence r_w Yr 1..3
  bc_swA_rw <- bc_v035; bc_swA_rw$prm$offer_persistence_r <- r_w
  pp_swA <- eo_persistence_path(bc_swA_rw, list(label = "p3_switch_a rw", sched_scen = sch$current_law_2026,
                                                elig_modifier = mod_swA, offers = list(mode = "perm"), force_full = TRUE),
                                years = 3L, policy_years = Inf, outer_tol = 1e-8, verbose = FALSE)
  for (t in 1:3) did_rows[[length(did_rows) + 1L]] <- summarize_offer_shift(pp_swA$years[[t]], sprintf("rw_year%d", t))
  did_out <- rbindlist(did_rows)
  fwrite(did_out, did_csv)
  print(did_out)
}

# =============================================================================
# PART 2: Public Option attribution ladder, 10-yr r_w path & sensitivities
# =============================================================================
if ("po" %in% parts) {
  cat("\n[P3-PO] Running Public Option attribution ladder (E0_R3b, E1, E2a, E2b, E3b, E4_r0_conv, E4_persist_rw)...\n")
  # Copy locked E0_R3c from verified v0.3 scorecard into ladder_v035.csv if desired, plus run E0_R3b, E1, E2b, E3b, E4_r0_conv
  # Note: E3b is purely fiscal on E2b; run E2b with E3b OFF then verify E3b via full score_policy() on E4_r0_conv (and ledger_compute on E2b).
  po_rungs <- list(
    E0_R3b     = list(ov = list(offer_public_freeze = FALSE), note = "Core v0.3 R3b (public offers unfrozen, legacy 2-pass)"),
    E1         = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), note = "+ E1 nonworker COW0/PEMLR5-7 freeze"),
    E2a        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_only"), note = "+ E2a unmatched priv dWbar donor impute"),
    E2b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0"), note = "+ E2b unmatched priv dWbar+P0 donor impute"),
    E3b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                                ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE),
                      note = "+ E3b OASDI cap proration (headline E3; E3a refused on PO per S12/SPO12 guard)"),
    E4_r0_conv = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                                ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE,
                                offer_outer_tol = 1e-8),
                      note = "Long-run limit r=0 jointly converged (outer_tol=1e-8)")
  )
  # Record verified E0_R3c from results/scorecard_v03/policy_scores.csv
  v03_po <- fread(file.path(root, "results/scorecard_v03/policy_scores.csv"))[policy_id == "public_option"]
  upsert_csv(data.table(
    policy_id = "public_option", rung = "E0_R3c",
    d_insured_m = v03_po$d_insured_m, d_mkt_m = v03_po$d_mkt_m, d_esi_m = v03_po$d_esi_m,
    d_mcd_m = v03_po$d_mcd_m, d_off_m = v03_po$d_off_m, d_mbi_m = 0,
    offers_lost_m = v03_po$offers_lost_m, offers_gained_m = NA_real_,
    bench_pct = v03_po$bench_pct, ptc_gross_b = v03_po$ptc_gross_b,
    mcd_fed_b = v03_po$mcd_fed_b, esi_excl_b = v03_po$esi_excl_b,
    esi_on_budget_b = NA_real_, esi_off_budget_b = NA_real_,
    bhp_1332_b = v03_po$bhp_1332_b, po_net_b = v03_po$po_net_b, mbi_pool_b = 0,
    net_fed_b = v03_po$net_fed_1yr_b, cov_cons_m = 0, ledger_residual_b = v03_po$ledger_residual_b,
    outer_passes = 2L, outer_gap = NA_real_, elapsed_s = v03_po$elapsed_s,
    note = "Locked Core v0.3 R3c (from verified scorecard_v03)"
  ), ladder_csv, c("policy_id", "rung"))

  for (rg in names(po_rungs)) {
    cat(sprintf("\n[P3-PO] Running public_option | %s...\n", rg))
    t0 <- proc.time()[["elapsed"]]
    bc_r <- do.call(bc_with, po_rungs[[rg]]$ov)
    res <- score_policy(bc_r, list(label = paste("public_option", rg), sched_scen = sch$current_law_2026,
                                   offers = list(mode = "perm"), po = po_config()))
    el <- proc.time()[["elapsed"]] - t0
    row <- extract_po_row(res, rg, el, note = po_rungs[[rg]]$note)
    stopifnot(abs(row$cov_cons_m) < 1e-12, abs(row$ledger_residual_b) < 1e-9)
    upsert_csv(row, ladder_csv, c("policy_id", "rung"))
    cat(sprintf("  -> PO %s: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM bench=%+.2f%% net=$%+.2fB (%.1fs)\n",
                rg, row$d_insured_m, row$d_esi_m, row$offers_lost_m, row$bench_pct, row$net_fed_b, el))
  }

  # E4 10-year persistence paths on Public Option: primary r_w + preregistered sensitivities
  po_r_arms <- list(
    primary_rw            = list(r = r_w, note = "Primary employee-weighted Abraham r_w=0.933988"),
    abraham_r_est         = list(r = r_est, note = "Abraham Ex 1 establishment-pooled (0.908844)"),
    abraham_ex2_boundA    = list(r = c(lt25 = 0.872919, s25_99 = 0.867028, s100_999 = 0.867028, s1000p = 0.867028),
                                 note = "Synthetic Ex 2 (<50 on lt25 only; 50+ on 25+)"),
    abraham_ex2_boundB    = list(r = c(lt25 = 0.872919, s25_99 = 0.872919, s100_999 = 0.867028, s1000p = 0.867028),
                                 note = "Synthetic Ex 2 (<50 on lt25+s25_99; 50+ on 100+)"),
    vistnes_strict_boundA = list(r = c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0),
                                 note = "Vistnes <=50 (0.799 on lt25; strict r=0 on 25+)"),
    vistnes_paired_boundA = list(r = c(lt25 = 0.799, s25_99 = r_w, s100_999 = r_w, s1000p = r_w),
                                 note = "Vistnes <=50 (0.799 on lt25; paired r_w on 25+)"),
    bds_replacement       = list(r = (1 - delta_s) * r_w, note = "BDS constant-mass replacement (1 - delta_s) * r_w")
  )

  for (anm in names(po_r_arms)) {
    cat(sprintf("\n[P3-PO] Running Public Option 10-yr persistence path (%s)...\n", anm))
    t0 <- proc.time()[["elapsed"]]
    bc_p <- bc_with(
      offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
      offer_unmatched_priv_impute = "dw_and_p0",
      ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
      ledger_holder2_mtr = FALSE, offer_persistence_r = po_r_arms[[anm]]$r,
      offer_outer_tol = 1e-8
    )
    pp <- eo_persistence_path(
      bc_p,
      list(label = paste("public_option", anm), sched_scen = sch$current_law_2026,
           offers = list(mode = "perm"), po = po_config()),
      years = 10L, policy_years = Inf, outer_tol = 1e-8, verbose = TRUE
    )
    el <- proc.time()[["elapsed"]] - t0
    sm <- pp$summary
    stopifnot(max(abs(sm$cov_cons_m)) < 1e-12, max(sm$outer_gap, na.rm = TRUE) < 1e-8)

    if (anm == "primary_rw") {
      yr_rows <- rbindlist(lapply(seq_len(10L), function(t) {
        r <- extract_po_row(pp$years[[t]], sprintf("E4_persist_rw_y%d", t), el / 10, note = po_r_arms[[anm]]$note)
        r[, `:=`(arm = "primary_rw", year = t, in_force = TRUE)]
        stopifnot(abs(r$cov_cons_m) < 1e-12, abs(r$ledger_residual_b) < 1e-9, r$outer_gap < 1e-8)
        r
      }))
      upsert_csv(yr_rows, paths_csv, c("policy_id", "arm", "year"))
      for (yr in c(1L, 3L, 5L, 10L)) {
        upsert_csv(yr_rows[year == yr, setdiff(names(yr_rows), c("arm", "year", "in_force")), with = FALSE],
                   ladder_csv, c("policy_id", "rung"))
      }
      avg_row <- yr_rows[, .(
        policy_id = "public_option", rung = "E4_persist_rw_10yr_avg",
        d_insured_m = mean(d_insured_m), d_mkt_m = mean(d_mkt_m), d_esi_m = mean(d_esi_m),
        d_mcd_m = mean(d_mcd_m), d_off_m = mean(d_off_m), d_mbi_m = 0,
        offers_lost_m = mean(offers_lost_m), offers_gained_m = mean(offers_gained_m),
        bench_pct = mean(bench_pct), ptc_gross_b = mean(ptc_gross_b), mcd_fed_b = mean(mcd_fed_b),
        esi_excl_b = mean(esi_excl_b), esi_on_budget_b = mean(esi_on_budget_b),
        esi_off_budget_b = mean(esi_off_budget_b), bhp_1332_b = mean(bhp_1332_b),
        po_net_b = mean(po_net_b), mbi_pool_b = 0, net_fed_b = mean(net_fed_b),
        cov_cons_m = max(abs(cov_cons_m)), ledger_residual_b = max(abs(ledger_residual_b)),
        outer_passes = as.integer(round(mean(outer_passes))), outer_gap = max(outer_gap),
        elapsed_s = round(el, 1), note = "10-yr fixed-2026-economy avg (primary r_w)"
      )]
      upsert_csv(avg_row, ladder_csv, c("policy_id", "rung"))
    } else {
      rv <- po_r_arms[[anm]]$r
      out_r <- data.table(
        policy_id = "public_option", arm = anm,
        r_lt25 = if (length(rv) == 1L) rv else rv[["lt25"]],
        r_s25_99 = if (length(rv) == 1L) rv else rv[["s25_99"]],
        r_s100_999 = if (length(rv) == 1L) rv else rv[["s100_999"]],
        r_s1000p = if (length(rv) == 1L) rv else rv[["s1000p"]],
        y1_d_ins_m = sm[year == 1L, d_insured_m], y1_d_esi_m = sm[year == 1L, d_esi_m],
        y1_off_lost_m = sm[year == 1L, offers_lost_m], y1_net_fed_b = sm[year == 1L, net_fed_B],
        y3_d_ins_m = sm[year == 3L, d_insured_m], y3_d_esi_m = sm[year == 3L, d_esi_m],
        y3_off_lost_m = sm[year == 3L, offers_lost_m], y3_net_fed_b = sm[year == 3L, net_fed_B],
        y5_d_ins_m = sm[year == 5L, d_insured_m], y5_d_esi_m = sm[year == 5L, d_esi_m],
        y5_off_lost_m = sm[year == 5L, offers_lost_m], y5_net_fed_b = sm[year == 5L, net_fed_B],
        y10_d_ins_m = sm[year == 10L, d_insured_m], y10_d_esi_m = sm[year == 10L, d_esi_m],
        y10_off_lost_m = sm[year == 10L, offers_lost_m], y10_net_fed_b = sm[year == 10L, net_fed_B],
        avg10_d_ins_m = mean(sm$d_insured_m), avg10_d_mkt_m = mean(sm$d_mkt_m),
        avg10_d_esi_m = mean(sm$d_esi_m), avg10_d_mcd_m = mean(sm$d_mcd_m),
        avg10_d_off_m = mean(sm$d_off_m), avg10_off_lost_m = mean(sm$offers_lost_m),
        avg10_bench_pct = mean(sm$bench_pct), avg10_net_fed_b = mean(sm$net_fed_B),
        max_cons_m = max(abs(sm$cov_cons_m)), max_outer_gap = max(sm$outer_gap, na.rm = TRUE),
        elapsed_s = round(el, 1), note = po_r_arms[[anm]]$note
      )
      upsert_csv(out_r, psens_csv, c("policy_id", "arm"))
    }
    cat(sprintf("  -> PO %s: Yr1 dIns=%+.2fM dESI=%+.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
                anm, sm[year == 1L, d_insured_m], sm[year == 1L, d_esi_m],
                mean(sm$d_insured_m), mean(sm$d_esi_m), mean(sm$offers_lost_m), mean(sm$net_fed_B), el))
  }
}

# =============================================================================
# PART 3: Medicare Buy-In attribution ladder, 10-yr r_w path & mbi_lambda bracket
# =============================================================================
if ("mbi" %in% parts) {
  cat("\n[P3-MBI] Setting up shared Medicare Buy-In objects (mbi_stable_sum = TRUE)...\n")
  prm_mbi0 <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"),
                                    mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0,
                                    mbi_stable_sum = TRUE)
  bc_mbi0 <- bc_with(mbi_stable_sum = TRUE)
  t_s <- proc.time()[["elapsed"]]
  B0 <- mbi_setup(bc_mbi0, prm_mbi0, sch$current_law_2026, root = root, offers = "perm")
  ref0 <- mbi_reference(B0)
  cat(sprintf("[P3-MBI] mbi_setup + ref complete in %.1fs\n", proc.time()[["elapsed"]] - t_s))

  # Helper: clone B0 with core/offer/ledger overrides (no need to redo mbi_setup/mbi_reference!)
  B_with <- function(...) {
    ov <- list(...)
    B <- B0; B$base_cal <- bc_mbi0; B$base_cal$prm <- bc_mbi0$prm; B$prm <- prm_mbi0
    for (k in names(ov)) { B$base_cal$prm[[k]] <- ov[[k]]; B$prm[[k]] <- ov[[k]] }
    B
  }

  # Record verified E0_R3c from results/scorecard_v03/policy_scores.csv
  v03_mbi <- fread(file.path(root, "results/scorecard_v03/policy_scores.csv"))[policy_id == "medicare_buyin"]
  upsert_csv(data.table(
    policy_id = "medicare_buyin", rung = "E0_R3c",
    d_insured_m = v03_mbi$d_insured_m, d_mkt_m = v03_mbi$d_mkt_m, d_esi_m = v03_mbi$d_esi_m,
    d_mcd_m = v03_mbi$d_mcd_m, d_off_m = v03_mbi$d_off_m, d_mbi_m = v03_mbi$d_mbi_m,
    offers_lost_m = v03_mbi$offers_lost_m, offers_gained_m = NA_real_,
    bench_pct = v03_mbi$bench_pct, ptc_gross_b = v03_mbi$ptc_gross_b,
    mcd_fed_b = v03_mbi$mcd_fed_b, esi_excl_b = v03_mbi$esi_excl_b,
    esi_on_budget_b = NA_real_, esi_off_budget_b = NA_real_,
    bhp_1332_b = v03_mbi$bhp_1332_b, po_net_b = 0, mbi_pool_b = v03_mbi$mbi_pool_b,
    net_fed_b = v03_mbi$net_fed_1yr_b, cov_cons_m = NA_real_, ledger_residual_b = v03_mbi$ledger_residual_b,
    outer_passes = 2L, outer_gap = NA_real_, elapsed_s = v03_mbi$elapsed_s,
    note = "Locked Core v0.3 R3c (from verified scorecard_v03; legacy mbi_stable_sum=FALSE)"
  ), ladder_csv, c("policy_id", "rung"))

  mbi_rungs <- list(
    E1         = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), note = "+ E1 nonworker freeze (mbi_stable_sum=TRUE)"),
    E2b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0"),
                      note = "+ E2b unmatched priv dWbar+P0 impute (mbi_stable_sum=TRUE)"),
    E4_r0_conv = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                                ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE,
                                offer_outer_tol = 1e-8),
                      note = "Long-run limit r=0 jointly converged (outer_tol=1e-8, E3b, mbi_stable_sum=TRUE)")
  )
  for (rg in names(mbi_rungs)) {
    cat(sprintf("\n[P3-MBI] Running medicare_buyin | %s...\n", rg))
    t0 <- proc.time()[["elapsed"]]
    B_r <- do.call(B_with, mbi_rungs[[rg]]$ov)
    sol <- mbi_solve(B_r, ref = ref0)
    el <- proc.time()[["elapsed"]] - t0
    row <- extract_mbi_ladder_row(B_r, sol, ref0, rg, el, note = mbi_rungs[[rg]]$note)
    stopifnot(abs(row$cov_cons_m) < 1e-12, abs(row$ledger_residual_b) < 1e-9)
    upsert_csv(row, ladder_csv, c("policy_id", "rung"))
    cat(sprintf("  -> MBI %s: dIns=%+.3fM dMBI=%+.3fM dESI=%+.3fM offLost=%.3fM net=$%+.2fB cons=%+.2e (%.1fs)\n",
                rg, row$d_insured_m, row$d_mbi_m, row$d_esi_m, row$offers_lost_m, row$net_fed_b, row$cov_cons_m, el))

    # Fiscal-only E3b and E3a directly on solved E2b (exact zero change to sol!)
    if (rg == "E2b") {
      for (e3_nm in c("E3b", "E3a")) {
        B_e3 <- B_with(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
                       offer_unmatched_priv_impute = "dw_and_p0",
                       ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
                       ledger_holder2_mtr = (e3_nm == "E3a"))
        row_e3 <- extract_mbi_ladder_row(B_e3, sol, ref0, e3_nm, 0.5,
                                         note = if (e3_nm == "E3b") "+ E3b OASDI cap proration (headline E3)" else "+ E3a holder-2 MTR sensitivity")
        stopifnot(abs(row_e3$cov_cons_m) < 1e-12, abs(row_e3$ledger_residual_b) < 1e-9)
        upsert_csv(row_e3, ladder_csv, c("policy_id", "rung"))
        cat(sprintf("  -> MBI %s (fiscal): esi_excl=$%+.3fB net=$%+.3fB\n", e3_nm, row_e3$esi_excl_b, row_e3$net_fed_b))
      }
    }
  }

  # E4 10-year persistence path on Medicare Buy-In (reusing B_p!)
  cat(sprintf("\n[P3-MBI] Running Medicare Buy-In 10-year persistence path (r_w=%.6f)...\n", r_w))
  t0 <- proc.time()[["elapsed"]]
  B_p <- B_with(
    offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
    offer_unmatched_priv_impute = "dw_and_p0",
    ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
    ledger_holder2_mtr = FALSE, offer_persistence_r = r_w, offer_outer_tol = 1e-8
  )
  B_p$base_cal$prm$offer_temp_mult[] <- 1; B_p$prm$offer_temp_mult[] <- 1
  P_prev <- NULL; P0_override <- NULL
  yr_rows_list <- vector("list", 10L)
  for (t in seq_len(10L)) {
    ty <- proc.time()[["elapsed"]]
    sol_t <- mbi_solve(B_p, ref = ref0, verbose = FALSE, active = TRUE, P_prev = P_prev, P0_override = P0_override)
    P_prev <- sol_t$offers$P_state
    if (is.null(P0_override)) P0_override <- sol_t$offers$P0_state
    r_t <- extract_mbi_ladder_row(B_p, sol_t, ref0, sprintf("E4_persist_rw_y%d", t), proc.time()[["elapsed"]] - ty,
                                  note = sprintf("r_w=%.6f, year=%d", r_w, t))
    r_t[, `:=`(arm = "primary_rw", year = t, in_force = TRUE)]
    stopifnot(abs(r_t$cov_cons_m) < 1e-12, abs(r_t$ledger_residual_b) < 1e-9, r_t$outer_gap < 1e-8)
    yr_rows_list[[t]] <- r_t
    upsert_csv(r_t, paths_csv, c("policy_id", "arm", "year"))
    cat(sprintf("  -> MBI yr %2d: dIns=%+.3fM dMBI=%+.3fM dESI=%+.3fM offLost=%.3fM net=$%+.2fB gap=%.2e (%.0fs)\n",
                t, r_t$d_insured_m, r_t$d_mbi_m, r_t$d_esi_m, r_t$offers_lost_m, r_t$net_fed_b, r_t$outer_gap, r_t$elapsed_s))
  }
  yr_rows <- rbindlist(yr_rows_list)
  el_mbi_p <- proc.time()[["elapsed"]] - t0
  for (yr in c(1L, 3L, 5L, 10L)) {
    upsert_csv(yr_rows[year == yr, setdiff(names(yr_rows), c("arm", "year", "in_force")), with = FALSE],
               ladder_csv, c("policy_id", "rung"))
  }
  avg_mbi <- yr_rows[, .(
    policy_id = "medicare_buyin", rung = "E4_persist_rw_10yr_avg",
    d_insured_m = mean(d_insured_m), d_mkt_m = mean(d_mkt_m), d_esi_m = mean(d_esi_m),
    d_mcd_m = mean(d_mcd_m), d_off_m = mean(d_off_m), d_mbi_m = mean(d_mbi_m),
    offers_lost_m = mean(offers_lost_m), offers_gained_m = mean(offers_gained_m),
    bench_pct = mean(bench_pct), ptc_gross_b = mean(ptc_gross_b), mcd_fed_b = mean(mcd_fed_b),
    esi_excl_b = mean(esi_excl_b), esi_on_budget_b = mean(esi_on_budget_b),
    esi_off_budget_b = mean(esi_off_budget_b), bhp_1332_b = mean(bhp_1332_b),
    po_net_b = 0, mbi_pool_b = mean(mbi_pool_b), net_fed_b = mean(net_fed_b),
    cov_cons_m = max(abs(cov_cons_m)), ledger_residual_b = max(abs(ledger_residual_b)),
    outer_passes = as.integer(round(mean(outer_passes))), outer_gap = max(outer_gap),
    elapsed_s = round(el_mbi_p, 1), note = "10-yr fixed-2026-economy avg (primary r_w)"
  )]
  upsert_csv(avg_mbi, ladder_csv, c("policy_id", "rung"))

  # mbi_lambda {0.1, 0.5} bracket (preregistered hygiene sensitivity, at v0.3.5 r=0 converged)
  cat("\n[P3-MBI] Running mbi_lambda {0.1, 0.5} bracket...\n")
  bc_v035_mbi <- bc_with(
    offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
    offer_unmatched_priv_impute = "dw_and_p0",
    ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
    ledger_holder2_mtr = FALSE, mbi_stable_sum = TRUE, offer_outer_tol = 1e-8
  )
  for (lam in c(0.1, 0.5)) {
    t0 <- proc.time()[["elapsed"]]
    prm_l <- bc_v035_mbi$prm
    prm_l$mbi_on <- TRUE; prm_l$mbi_design <- "ma_integrated"; prm_l$mbi_ma_util <- 1.0; prm_l$mbi_lambda <- lam
    B_l <- mbi_setup(bc_v035_mbi, prm_l, sch$current_law_2026, root = root, offers = "perm")
    ref_l <- mbi_reference(B_l)
    sol_l <- mbi_solve(B_l, ref = ref_l)
    el <- proc.time()[["elapsed"]] - t0
    row_l <- extract_mbi_ladder_row(B_l, sol_l, ref_l, sprintf("mbi_lambda_%.1f", lam), el,
                                    note = sprintf("mbi_lambda=%.1f sensitivity (r=0 converged)", lam))
    row_l[, mbi_lambda := lam]
    stopifnot(abs(row_l$cov_cons_m) < 1e-12, abs(row_l$ledger_residual_b) < 1e-9)
    upsert_csv(row_l, mbi_lam_csv, c("rung"))
    cat(sprintf("  -> mbi_lambda=%.1f: dIns=%+.3fM dMBI=%+.3fM dESI=%+.3fM net=$%+.2fB (%.0fs)\n",
                lam, row_l$d_insured_m, row_l$d_mbi_m, row_l$d_esi_m, row_l$net_fed_b, el))
  }
}

cat("\n[P3-POMBI] DONE.\n")
