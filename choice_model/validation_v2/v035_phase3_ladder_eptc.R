#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_ladder_eptc.R
# Phase 3 Attribution Ladder (E0..E4) on eptc_perm & eptc_temp + E1/E2/E3
# diagnostics + E2 held-out masking check.
# Incremental/resumable: upserts each completed rung to results/validation_v2/v035/.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/validation_v2/v035")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
ladder_csv <- file.path(out_dir, "ladder_v035.csv")
paths_csv  <- file.path(out_dir, "persistence_paths_v035.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "rung", "arm", "note"), names(dt))))
    for (k in key_cols) {
      if (k %in% names(old) && k %in% names(dt)) {
        if (is.character(dt[[k]])) old[, (k) := as.character(get(k))]
      }
    }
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

extract_ladder_row <- function(res, policy_id, rung, elapsed_s, note = "") {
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
    policy_id = policy_id, rung = rung,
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

sch <- applicable_pct_schedules()
prm_base <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"))
bf <- cm_base_file(root, prm_base$base_file)
p_master <- readRDS(bf)

cat("[P3-EPTC] Calibrating Core v0.3 baseline once...\n")
t_cal <- proc.time()[["elapsed"]]
bc0 <- calibrate_baseline(copy(p_master), prm_base, sch$current_law_2026)
bc0$p_file <- bf
cat(sprintf("[P3-EPTC] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t_cal, bc0$R0))

# ---- A. E1 / E2 holder & gainer universe tabulation ----
cat("[P3-EPTC] Tabulating E1/E2 holder & gainer classes...\n")
firms <- readRDS(file.path(root, prm_base$synthetic_firms_file))
h0 <- copy(bc0$holders)
gain0 <- eo_gain_universe(bc0$S, bc0$F, p_master, prm_base, bc0$plans)
nh0 <- copy(gain0$nh)

classify_rows <- function(dt, role_label) {
  d <- copy(dt)
  j <- match(d$pid, firms$workers$pid)
  d[, matched := !is.na(j)]
  d[, matched_priv := ifelse(matched, firms$workers$private[j] %in% TRUE, NA)]
  d[, cls := fcase(
    matched & matched_priv == TRUE, "matched_private",
    matched & matched_priv == FALSE, "matched_public",
    !matched & PEIO1COW %in% 1:3, "unmatched_public_cow1_3",
    !matched & PEIO1COW %in% 4:5 & !is.na(raw_noemp_size), "unmatched_private_cow4_5_known_size",
    !matched & PEIO1COW %in% 4:5 & is.na(raw_noemp_size), "unmatched_private_cow4_5_na_size",
    !matched & PEIO1COW == 0L & PEMLR %in% 5:7, "unmatched_cow0_nilf_5_7_E1_frozen",
    !matched & PEIO1COW == 0L & !(PEMLR %in% 5:7), "unmatched_cow0_other_pemlr",
    !matched & PEIO1COW == 6L, "unmatched_cow6_inc_selfemp",
    !matched & PEIO1COW == 7L, "unmatched_cow7_uninc_selfemp",
    !matched & PEIO1COW == 8L, "unmatched_cow8_without_pay",
    default = "other"
  )]
  out <- d[, .(role = role_label, n_rows = .N, wgt_m = sum(wgt) / 1e6), by = cls][order(-wgt_m)]
  out
}
e1_tab <- rbind(classify_rows(h0, "holders"), classify_rows(nh0, "gainers"))
fwrite(e1_tab, file.path(out_dir, "e1_e2_universe_tab.csv"))
print(e1_tab)

# ---- B. E3 OASDI diagnostics on base person file ----
cat("[P3-EPTC] Running E3 OASDI cap diagnostics...\n")
mt0 <- ledger_mtr(bc0$S, bc0$F)
pids0 <- ledger_holder_pids(bc0$F)
mem0 <- bc0$F$fam$mem
w_f1 <- mem0$WSAL_VAL[match(pids0$pid1, mem0$pid)]
w_f2 <- mem0$WSAL_VAL[match(pids0$pid2, mem0$pid)]
cap_2026 <- 184500
cap_2025 <- 176100
er_s <- if (cm_esi_is_flat(prm_base)) rep(cm_esi_pt_er_flat(prm_base)$single, nrow(bc0$S$d)) else bc0$S$d$esi_er_s
hu <- bc0$F$fam$hiu
er_f1 <- if (cm_esi_is_flat(prm_base)) rep(cm_esi_pt_er_flat(prm_base)$family, nrow(hu)) else hu$esi_er_f1
er_f2 <- if (cm_esi_is_flat(prm_base)) rep(cm_esi_pt_er_flat(prm_base)$family, nrow(hu)) else hu$esi_er_f2

diag_e3_grp <- function(label, w, wages, mtr, er, mask = rep(TRUE, length(w))) {
  w <- w[mask]; wages <- wages[mask]; mtr <- mtr[mask]; er <- er[mask]
  tot <- sum(w) / 1e6
  na_w <- is.na(wages)
  ok <- !na_w
  data.table(
    group = label,
    total_wgt_m = tot,
    na_wages_m = sum(w[na_w]) / 1e6,
    na_wages_share = sum(w[na_w]) / sum(w),
    below_pe25_m = sum(w[ok & wages < cap_2025]) / 1e6,
    gap_176k_184k_n = sum(ok & wages >= cap_2025 & wages < cap_2026),
    gap_176k_184k_m = sum(w[ok & wages >= cap_2025 & wages < cap_2026]) / 1e6,
    cross_184k_n = sum(ok & wages < cap_2026 & (wages + er) > cap_2026),
    cross_184k_m = sum(w[ok & wages < cap_2026 & (wages + er) > cap_2026]) / 1e6,
    above_184k_m = sum(w[ok & wages >= cap_2026]) / 1e6,
    low_mtr_lt0765_m = sum(w[ok & wages < cap_2026 & !is.na(mtr) & mtr < 0.0765]) / 1e6
  )
}
e3_diag <- rbind(
  diag_e3_grp("singles_all_esi_elig", bc0$S$d$wgt, bc0$S$d$WSAL_VAL, mt0$s, er_s, bc0$S$d$elig_esi %in% TRUE),
  diag_e3_grp("fam_holder1_offer1", hu$W / hu$n_mod, w_f1, mt0$h, er_f1, hu$offer1 %in% TRUE),
  diag_e3_grp("fam_holder2_offer2", hu$W / hu$n_mod, w_f2, mt0$h2, er_f2, hu$offer2 %in% TRUE)
)
fwrite(e3_diag, file.path(out_dir, "e3_oasdi_diagnostics.csv"))
print(e3_diag)

# ---- Helper to clone bc0 with parameter overrides ----
bc_with <- function(...) {
  ov <- list(...)
  bc <- bc0
  bc$prm <- bc0$prm
  for (k in names(ov)) bc$prm[[k]] <- ov[[k]]
  bc
}

# ---- C. Attribution Ladder on eptc_perm and eptc_temp ----
r_w <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)   # 0.9339877846

rungs_static <- list(
  E0_R3b     = list(ov = list(offer_public_freeze = FALSE), note = "Core v0.3 R3b (public offers unfrozen, legacy 2-pass)"),
  E0_R3c     = list(ov = list(offer_public_freeze = TRUE),  note = "Locked Core v0.3 R3c (legacy 2-pass)"),
  E1         = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), note = "+ E1 nonworker COW0/PEMLR5-7 freeze"),
  E2a        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_only"), note = "+ E2a unmatched priv dWbar donor impute"),
  E2b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0"), note = "+ E2b unmatched priv dWbar+P0 donor impute"),
  E3b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                              ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE),
                    note = "+ E3b OASDI cap proration (headline E3, holder1 MTR)"),
  E3a        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                              ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = TRUE),
                    note = "+ E3a holder-2 MTR attribution sensitivity"),
  E4_r0_conv = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                              ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE,
                              offer_outer_tol = 1e-8),
                    note = "Long-run limit r=0 jointly converged (outer_tol=1e-8)")
)

done_existing <- if (file.exists(ladder_csv)) fread(ladder_csv) else data.table(policy_id = character(), rung = character())
res_e2b_store <- list()
for (pol in c("eptc_perm", "eptc_temp")) {
  mode_s <- if (pol == "eptc_perm") "perm" else "temp"
  for (rg in names(rungs_static)) {
    need_e2b <- (pol == "eptc_perm" && rg == "E2b" && !file.exists(file.path(out_dir, "e2_masking_validation.csv")))
    if (!need_e2b && nrow(done_existing[policy_id == pol & rung == rg]) > 0L) {
      cat(sprintf("[P3-EPTC] Skipping already-saved %s | %s\n", pol, rg))
      next
    }
    cat(sprintf("\n[P3-EPTC] Running %s | %s...\n", pol, rg))
    t0 <- proc.time()[["elapsed"]]
    bc_r <- do.call(bc_with, rungs_static[[rg]]$ov)
    inc_arg <- if (pol == "eptc_perm" && rg == "E2b") "eval" else character(0)
    res <- score_policy(bc_r, list(
      label = paste(pol, rg),
      sched_scen = sch$enhanced,
      offers = list(mode = mode_s)
    ), include = inc_arg)
    el <- proc.time()[["elapsed"]] - t0
    row <- extract_ladder_row(res, pol, rg, el, note = rungs_static[[rg]]$note)
    stopifnot(abs(row$cov_cons_m) < 1e-12, abs(row$ledger_residual_b) < 1e-9)
    if (rg == "E2b") res_e2b_store[[pol]] <- list(row = row, res = res)
    if (rg %in% c("E3b", "E3a")) {
      # Verify E3 leaves coverage, premiums, and offers bit-identical to E2b
      r2 <- res_e2b_store[[pol]]$row
      cov_diff <- max(abs(c(row$d_insured_m - r2$d_insured_m, row$d_mkt_m - r2$d_mkt_m,
                            row$d_esi_m - r2$d_esi_m, row$d_mcd_m - r2$d_mcd_m,
                            row$d_off_m - r2$d_off_m, row$bench_pct - r2$bench_pct,
                            row$offers_lost_m - r2$offers_lost_m)))
      cat(sprintf("  [E3 invariance check %s %s] max cov/prem/offer diff vs E2b = %.3e\n", pol, rg, cov_diff))
      stopifnot(cov_diff < 1e-13)
    }
    upsert_csv(row, ladder_csv, c("policy_id", "rung"))
    cat(sprintf("  -> %s %s: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM bench=%+.2f%% net=$%+.2fB (%.1fs)\n",
                pol, rg, row$d_insured_m, row$d_esi_m, row$offers_lost_m, row$bench_pct, row$net_fed_b, el))

    # Run E2 held-out masking validation right on E2b eptc_perm (exact solved dWbar & P0)
    if (pol == "eptc_perm" && rg == "E2b") {
      cat("[P3-EPTC] Running E2 held-out masking validation on matched private workers earning [$5k, $10k)...\n")
      run_masking <- function(dt, role_label) {
        d <- copy(dt)
        j <- match(d$pid, firms$workers$pid)
        d[, `:=`(matched_priv = !is.na(j) & (firms$workers$private[j] %in% TRUE),
                 earnings = ifelse(!is.na(j), firms$workers$earnings[j], NA_real_))]
        # Mask target: matched private workers with earnings in [5000, 10000) and known raw_noemp_size
        mask <- d$matched_priv & !is.na(d$raw_noemp_size) & is.finite(d$earnings) & d$earnings >= 5000 & d$earnings < 10000
        donors <- d$matched_priv & !is.na(d$raw_noemp_size) & !mask
        # Recompute donor pool dWbar excluding masked workers from the donor pool
        levels <- list(c("raw_noemp_size", "sgrp", "wage"), c("raw_noemp_size", "sgrp"), c("raw_noemp_size"))
        d[, `:=`(pred_dw = NA_real_, pred_p0 = NA_real_, level_used = NA_character_)]
        done <- rep(FALSE, nrow(d))
        for (li in seq_along(levels)) {
          lv <- levels[[li]]
          rem <- which(mask & !done)
          if (!length(rem)) break
          dn <- d[donors, .(n_d = .N, dw_m = sum(wgt * dWbar) / sum(wgt), p0_m = sum(wgt * P0) / sum(wgt)), by = lv]
          dn <- dn[n_d >= 30L]
          if (!nrow(dn)) next
          m <- dn[d[rem, lv, with = FALSE], on = lv]
          hit <- which(!is.na(m$n_d))
          if (!length(hit)) next
          idx <- rem[hit]
          set(d, i = idx, j = "pred_dw", value = m$dw_m[hit])
          set(d, i = idx, j = "pred_p0", value = m$p0_m[hit])
          set(d, i = idx, j = "level_used", value = paste(lv, collapse = "+"))
          done[idx] <- TRUE
        }
        sub <- d[mask == TRUE]
        data.table(
          role = role_label,
          n_masked = nrow(sub),
          wgt_masked_m = sum(sub$wgt) / 1e6,
          matched_share = sum(sub$wgt[!is.na(sub$pred_dw)]) / sum(sub$wgt),
          lvl1_share = sum(sub$wgt[sub$level_used == "raw_noemp_size+sgrp+wage"], na.rm = TRUE) / sum(sub$wgt),
          lvl2_share = sum(sub$wgt[sub$level_used == "raw_noemp_size+sgrp"], na.rm = TRUE) / sum(sub$wgt),
          lvl3_share = sum(sub$wgt[sub$level_used == "raw_noemp_size"], na.rm = TRUE) / sum(sub$wgt),
          dw_true_mean = weighted.mean(sub$dWbar, sub$wgt),
          dw_pred_mean = weighted.mean(sub$pred_dw, sub$wgt, na.rm = TRUE),
          dw_bias = weighted.mean(sub$pred_dw - sub$dWbar, sub$wgt, na.rm = TRUE),
          dw_mae  = weighted.mean(abs(sub$pred_dw - sub$dWbar), sub$wgt, na.rm = TRUE),
          dw_rmse = sqrt(weighted.mean((sub$pred_dw - sub$dWbar)^2, sub$wgt, na.rm = TRUE)),
          p0_true_mean = weighted.mean(sub$P0, sub$wgt),
          p0_pred_mean = weighted.mean(sub$pred_p0, sub$wgt, na.rm = TRUE),
          p0_bias = weighted.mean(sub$pred_p0 - sub$P0, sub$wgt, na.rm = TRUE),
          p0_mae  = weighted.mean(abs(sub$pred_p0 - sub$P0), sub$wgt, na.rm = TRUE),
          p0_rmse = sqrt(weighted.mean((sub$pred_p0 - sub$P0)^2, sub$wgt, na.rm = TRUE))
        )
      }
      mk_tab <- rbind(
        run_masking(res$eval$holders, "holders"),
        run_masking(res$eval$gainers, "gainers")
      )
      fwrite(mk_tab, file.path(out_dir, "e2_masking_validation.csv"))
      print(mk_tab)
    }
  }
}

# ---- D. E4 10-year persistence paths (r_w = 0.9339877846) on eptc_perm & eptc_temp ----
# Runs year-by-year calling score_policy() with identical P_prev / P0_override carry-over as eo_persistence_path(),
# saving and printing every year immediately so zero work is ever lost and exact cov_cons_m is always visible.
for (pol in c("eptc_perm", "eptc_temp")) {
  py <- if (pol == "eptc_perm") Inf else 3L
  cat(sprintf("\n[P3-EPTC] Running E4 10-year persistence path (%s, r_w=%.6f, policy_years=%s)...\n",
              pol, r_w, as.character(py)))
  t0 <- proc.time()[["elapsed"]]
  bc_p <- bc_with(
    offer_public_freeze = TRUE,
    offer_nonworker_freeze = TRUE,
    offer_unmatched_priv_impute = "dw_and_p0",
    ledger_esi_budget_split = TRUE,
    ledger_oasdi_cap_prorate = TRUE,
    ledger_holder2_mtr = FALSE,
    offer_persistence_r = r_w,
    offer_outer_tol = 1e-8
  )
  bc_p$prm$offer_temp_mult[] <- 1
  P_prev <- NULL; P0_override <- NULL
  yr_rows_list <- vector("list", 10L)
  for (t in seq_len(10L)) {
    in_force <- t <= py
    ty <- proc.time()[["elapsed"]]
    sp_t <- list(
      label = sprintf("%s E4_persist_rw y%d", pol, t),
      sched_scen = if (in_force) sch$enhanced else bc_p$sched_base,
      offers = list(mode = "perm", P_prev = P_prev, P0_override = P0_override)
    )
    res_t <- score_policy(bc_p, sp_t)
    P_prev <- res_t$offers$P_state
    if (is.null(P0_override)) P0_override <- res_t$offers$P0_state
    el_t <- proc.time()[["elapsed"]] - ty
    r <- extract_ladder_row(res_t, pol, sprintf("E4_persist_rw_y%d", t), el_t,
                            note = sprintf("r_w=%.6f, in_force=%s", r_w, in_force))
    r[, `:=`(arm = "primary_rw", year = t, in_force = in_force)]
    cat(sprintf("  -> %s yr %2d (in_force=%5s): dIns=%+.3fM dESI=%+.3fM offLost=%.3fM bench=%+.2f%% net=$%+.2fB cons=%+.3e gap=%.2e (%.0fs)\n",
                pol, t, in_force, r$d_insured_m, r$d_esi_m, r$offers_lost_m, r$bench_pct,
                r$net_fed_b, r$cov_cons_m, r$outer_gap, el_t))
    upsert_csv(r, paths_csv, c("policy_id", "arm", "year"))
    if (abs(r$cov_cons_m) >= 1e-12) {
      warning(sprintf("%s yr %d: |cov_cons_m| = %.3e >= 1e-12 M", pol, t, abs(r$cov_cons_m)), call. = FALSE)
    }
    stopifnot(abs(r$cov_cons_m) < 1e-11, abs(r$ledger_residual_b) < 1e-9, r$outer_gap < 1e-8)
    yr_rows_list[[t]] <- r
  }
  el <- proc.time()[["elapsed"]] - t0
  yr_rows <- rbindlist(yr_rows_list)

  # Write Yr 1, Yr 3, Yr 5, Yr 10, and 10-yr average to ladder_v035.csv
  for (yr in c(1L, 3L, 5L, 10L)) {
    upsert_csv(yr_rows[year == yr, setdiff(names(yr_rows), c("arm", "year", "in_force")), with = FALSE],
               ladder_csv, c("policy_id", "rung"))
  }
  avg_row <- yr_rows[, .(
    policy_id = pol, rung = "E4_persist_rw_10yr_avg",
    d_insured_m = mean(d_insured_m), d_mkt_m = mean(d_mkt_m), d_esi_m = mean(d_esi_m),
    d_mcd_m = mean(d_mcd_m), d_off_m = mean(d_off_m), d_mbi_m = 0,
    offers_lost_m = mean(offers_lost_m), offers_gained_m = mean(offers_gained_m),
    bench_pct = mean(bench_pct),
    ptc_gross_b = mean(ptc_gross_b), mcd_fed_b = mean(mcd_fed_b), esi_excl_b = mean(esi_excl_b),
    esi_on_budget_b = mean(esi_on_budget_b), esi_off_budget_b = mean(esi_off_budget_b),
    bhp_1332_b = mean(bhp_1332_b), po_net_b = mean(po_net_b), mbi_pool_b = 0,
    net_fed_b = mean(net_fed_b),
    cov_cons_m = max(abs(cov_cons_m)),
    ledger_residual_b = max(abs(ledger_residual_b)),
    outer_passes = as.integer(round(mean(outer_passes))),
    outer_gap = max(outer_gap),
    elapsed_s = round(el, 1),
    note = sprintf("10-yr fixed-2026-economy avg (r_w=%.6f, policy_years=%s)", r_w, as.character(py))
  )]
  upsert_csv(avg_row, ladder_csv, c("policy_id", "rung"))
  cat(sprintf("  -> %s E4_persist_rw 10-yr avg: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM net=$%+.2fB max_cons=%.3e (%.1fs)\n",
              pol, avg_row$d_insured_m, avg_row$d_esi_m, avg_row$offers_lost_m, avg_row$net_fed_b, avg_row$cov_cons_m, el))
}

cat("\n[P3-EPTC] DONE.\n")
