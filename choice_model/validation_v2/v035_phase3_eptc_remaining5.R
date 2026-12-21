#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_eptc_remaining5.R
# Finishes the remaining 5 secondary ePTC persistence sensitivity arms
# (vistnes_strict A/B, vistnes_paired A/B, bds_replacement) under the
# 2026-12-20 owner-approved fast-finish addendum:
#   - eptc_perm: offer_outer_tol = 1e-4 (already verified max 0.036% in tol_audit_v035_eptc.csv)
#   - eptc_temp: paired 1e-5 vs 1e-8 audit on abraham_r_est first (appends to
#     tol_audit_v035_eptc_1e5.csv); uses 1e-5 if all < 1%, else falls back to 1e-8.
# Records exact outer_tol per row in results/validation_v2/v035/persistence_sensitivities_v035.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/validation_v2/v035")
psens_csv <- file.path(out_dir, "persistence_sensitivities_v035.csv")
paths_csv <- file.path(out_dir, "persistence_paths_v035.csv")
audit_1e5_csv <- file.path(out_dir, "tol_audit_v035_eptc_1e5.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "arm", "note"), names(dt))))
    for (k in key_cols) if (k %in% names(old) && is.character(dt[[k]])) old[, (k) := as.character(get(k))]
    if (!"outer_tol" %in% names(old)) old[, outer_tol := 1e-8]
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

sch <- applicable_pct_schedules()
prm_base <- cm_params_from_config(file.path(root, "choice_model/config/v035_literature.R"))
bf <- cm_base_file(root, prm_base$base_file)
p_master <- readRDS(bf)

cat("[P3-REM5] Calibrating v0.3.5 baseline...\n")
bc0 <- calibrate_baseline(copy(p_master), prm_base, sch$current_law_2026)
bc0$p_file <- bf

r_w   <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
r_est <- 1 - 3.45 / (46.38 + 3.45) - 1.10 / (49.08 + 1.10)
bds <- fread(file.path(root, "choice_model/data/bds_firm_deaths_2017_2022.csv"))[period == "2017-2022"]
delta_s <- setNames(bds$emp_death_rate[match(c("lt25", "s25_99", "s100_999", "s1000p"), bds$size_bin)],
                    c("lt25", "s25_99", "s100_999", "s1000p"))

prm_p0 <- bc0$prm; prm_p0$offer_temp_mult[] <- 1
firms_p <- readRDS(file.path(root, prm_p0$synthetic_firms_file))
h_p <- eo_firm_rates(copy(bc0$holders), firms_p)
gain_p <- eo_gain_universe(bc0$S, bc0$F, p_master, prm_p0, bc0$plans)
gain_p$nh <- eo_gain_cells(gain_p$nh, h_p, prm_p0)
w_base_p <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_p0, sch$current_law_2026, bc0$phi_base)
wb_p <- c(w_base_p$s[h_p[src == "s", row]], w_base_p$f1[h_p[src == "f1", row]], w_base_p$f2[h_p[src == "f2", row]])
ord_p <- c(which(h_p$src == "s"), which(h_p$src == "f1"), which(h_p$src == "f2"))
w0_nh_p <- eo_wtp(gain_p$S, gain_p$F, gain_p$V0, prm_p0, sch$current_law_2026, bc0$phi_base, targets = gain_p$nh)
wb_nh_p <- ifelse(gain_p$nh$src == "s", w0_nh_p$s[gain_p$nh$row],
                  ifelse(gain_p$nh$src == "f1", w0_nh_p$f1[gain_p$nh$row], w0_nh_p$f2[gain_p$nh$row]))
chg_s0 <- rep(FALSE, nrow(bc0$S$d)); chg_h0 <- rep(FALSE, nrow(bc0$F$fam$hiu))
cov_base_p <- p2_coverage(bc0$S, bc0$F, bc0$base_eval, chg_s0, chg_h0)
ss_p <- list(S = gain_p$S, F = gain_p$F, V0 = gain_p$V0, fast_path = TRUE,
             chg_s = chg_s0, chg_h = chg_h0, esi_fixed_offers = list(S = bc0$S, F = bc0$F))

run_pair_split_tol <- function(r_val, arm_label, arm_note, tol_perm = 1e-4, tol_temp = 1e-5) {
  solve_year <- function(t, sched_t, P_prev, P0_override, phi_start, tol_y) {
    prm_r <- prm_p0; prm_r$offer_persistence_r <- r_val; prm_r$offer_outer_tol <- tol_y
    bc_r <- bc0; bc_r$prm <- prm_r
    kappa_p <- eo_kappa(prm_r, "perm")
    phi <- phi_start; last_resp <- NULL; last_dv <- NULL; outer_gap <- NA_real_; outer_conv <- FALSE
    lp <- NULL; pass_cnt <- 0L
    for (pass in seq_len(prm_r$offer_outer_maxit)) {
      w_s <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_r, sched_t, phi)
      ws <- c(w_s$s[h_p[src == "s", row]], w_s$f1[h_p[src == "f1", row]], w_s$f2[h_p[src == "f2", row]])
      dW <- numeric(nrow(h_p)); dW[ord_p] <- ws - wb_p
      w1 <- eo_wtp(gain_p$S, gain_p$F, gain_p$V0, prm_r, sched_t, phi, targets = gain_p$nh)
      dWn <- ifelse(gain_p$nh$src == "s", w1$s[gain_p$nh$row],
                    ifelse(gain_p$nh$src == "f1", w1$f1[gain_p$nh$row], w1$f2[gain_p$nh$row])) - wb_nh_p
      resp <- eo_offer_response(h_p, gain_p$nh, dW, dWn, firms = firms_p, prm = prm_r, kappa = kappa_p,
                                P_prev = P_prev, P0_override = P0_override)
      hd <- resp$holders; nhp <- resp$gainers
      if (!is.null(last_resp)) {
        outer_gap <- max(max(abs(hd$d - last_resp$holders$d)), max(abs(hd$P_eff - last_resp$holders$P_eff)),
                         max(abs(nhp$g - last_resp$gainers$g)), max(abs(nhp$P_eff - last_resp$gainers$P_eff)))
        if (pass %% 5L == 0L || outer_gap < tol_y) {
          cat(sprintf("    [%s yr %d pass %d] outer_gap=%.2e (tol=%.0e)\n", arm_label, t, pass, outer_gap, tol_y))
          flush.console()
        }
        if (outer_gap < tol_y) { outer_conv <- TRUE; break }
      }
      dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain_p$S, gain_p$F)
      ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, gain_p$V0, dv)
      lp <- solve_premiums(gain_p$S, gain_p$F, prm_r, sched_t, bc0$R0, verbose = FALSE, eval_fun = ef, base = bc0$base_eval, b0 = bc0$b0)
      last_resp <- resp; last_dv <- dv; pass_cnt <- pass
      phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
    }
    stopifnot(outer_conv)
    fac <- if (!is.null(lp$factors)) lp$factors else tier_factor(lp$phi)
    cov_s <- p2_coverage(gain_p$S, gain_p$F, lp, chg_s0, chg_h0)
    cov <- merge(cov_base_p[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)],
                 cov_s[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
                 by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
    cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
    ct <- cov[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
    get_c <- function(g) { v <- ct[group == g, change]; if (length(v)) as.numeric(v) else 0 }
    ptc_f <- proj_ptc_full(gain_p$S, gain_p$F, prm_r, gain_p$V0, sched_t, fac, last_dv)
    led <- ledger_compute(bc_r, ss_p, lp, fac, last_dv, sched_t, ptc_f)
    list(
      row = data.table(
        year = t, d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
        d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
        offers_lost_m = sum(last_resp$holders$wgt * last_resp$holders$d) / 1e6,
        bench_pct = 100 * (unname(fac[["S"]]) / unname(bc0$factors_base[["S"]]) - 1),
        net_fed_B = as.numeric(led$net_change_B),
        cov_cons_m = sum(ct$change), outer_gap = outer_gap, passes = pass_cnt
      ),
      P_state = last_resp$P_state, P0_state = last_resp$P0_state, fac = fac
    )
  }

  t0 <- proc.time()[["elapsed"]]
  P_prev <- NULL; P0_ov <- NULL; phi_st <- bc0$phi_base
  perm_rows <- vector("list", 10L); y3_state <- NULL
  for (t in 1:10) {
    res_t <- solve_year(t, sch$enhanced, P_prev, P0_ov, phi_st, tol_perm)
    P_prev <- res_t$P_state
    if (is.null(P0_ov)) P0_ov <- res_t$P0_state
    phi_st <- res_t$fac
    perm_rows[[t]] <- res_t$row
    if (t == 3L) y3_state <- list(P_state = P_prev, P0_state = P0_ov)
  }
  el_perm <- proc.time()[["elapsed"]] - t0
  sm_perm <- rbindlist(perm_rows)

  # For temp: if tol_temp < tol_perm, run Yr 1..3 at tol_temp too so no mixed-tolerance years inside eptc_temp
  t1 <- proc.time()[["elapsed"]]
  if (tol_temp < tol_perm) {
    Pp_t <- NULL; P0_t <- NULL; ph_t <- bc0$phi_base
    temp_rows <- vector("list", 10L)
    for (t in 1:3) {
      rt <- solve_year(t, sch$enhanced, Pp_t, P0_t, ph_t, tol_temp)
      Pp_t <- rt$P_state; if (is.null(P0_t)) P0_t <- rt$P0_state; ph_t <- rt$fac
      temp_rows[[t]] <- rt$row
    }
    P_prev_t <- Pp_t; P0_ov_t <- P0_t; phi_st_t <- bc0$phi_base
  } else {
    temp_rows <- perm_rows[1:3]
    P_prev_t <- y3_state$P_state; P0_ov_t <- y3_state$P0_state; phi_st_t <- bc0$phi_base
  }
  for (t in 4:10) {
    res_t <- solve_year(t, sch$current_law_2026, P_prev_t, P0_ov_t, phi_st_t, tol_temp)
    P_prev_t <- res_t$P_state; phi_st_t <- res_t$fac
    temp_rows[[t]] <- res_t$row
  }
  el_temp <- proc.time()[["elapsed"]] - t1
  sm_temp <- rbindlist(temp_rows)

  summarize_sm <- function(pol, sm, el, tu) {
    stopifnot(max(abs(sm$cov_cons_m)) < 1e-11, max(sm$outer_gap, na.rm = TRUE) < tu)
    data.table(
      policy_id = pol, arm = arm_label, outer_tol = tu,
      r_lt25 = if (length(r_val) == 1L) r_val else r_val[["lt25"]],
      r_s25_99 = if (length(r_val) == 1L) r_val else r_val[["s25_99"]],
      r_s100_999 = if (length(r_val) == 1L) r_val else r_val[["s100_999"]],
      r_s1000p = if (length(r_val) == 1L) r_val else r_val[["s1000p"]],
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
      elapsed_s = round(el, 1), note = arm_note
    )
  }
  list(perm = summarize_sm("eptc_perm", sm_perm, el_perm, tol_perm),
       temp = summarize_sm("eptc_temp", sm_temp, el_temp, tol_temp))
}

# ---- Step 1: Audit 1e-5 on abraham_r_est eptc_temp (and verify < 1% of distance from primary_rw) ----
cat("\n[P3-REM5] Auditing tol=1e-5 on abraham_r_est eptc_temp vs strict 1e-8...\n")
done_ps <- fread(psens_csv)
r8_t <- done_ps[policy_id == "eptc_temp" & arm == "abraham_r_est"]
stopifnot(nrow(r8_t) == 1L)
chk5 <- run_pair_split_tol(r_est, "abraham_r_est_1e5_audit", "1e-5 audit", tol_perm = 1e-5, tol_temp = 1e-5)
pp_ref <- fread(paths_csv)[arm == "primary_rw" & policy_id == "eptc_temp"][order(year)]
rp_t <- data.table(
  y1_d_ins_m = pp_ref[year == 1, d_insured_m], y1_d_esi_m = pp_ref[year == 1, d_esi_m],
  y1_off_lost_m = pp_ref[year == 1, offers_lost_m], y1_net_fed_b = pp_ref[year == 1, net_fed_b],
  y3_d_ins_m = pp_ref[year == 3, d_insured_m], y3_d_esi_m = pp_ref[year == 3, d_esi_m],
  y3_off_lost_m = pp_ref[year == 3, offers_lost_m], y3_net_fed_b = pp_ref[year == 3, net_fed_b],
  y5_d_ins_m = pp_ref[year == 5, d_insured_m], y5_d_esi_m = pp_ref[year == 5, d_esi_m],
  y5_off_lost_m = pp_ref[year == 5, offers_lost_m], y5_net_fed_b = pp_ref[year == 5, net_fed_b],
  y10_d_ins_m = pp_ref[year == 10, d_insured_m], y10_d_esi_m = pp_ref[year == 10, d_esi_m],
  y10_off_lost_m = pp_ref[year == 10, offers_lost_m], y10_net_fed_b = pp_ref[year == 10, net_fed_b],
  avg10_d_ins_m = mean(pp_ref$d_insured_m), avg10_d_mkt_m = mean(pp_ref$d_mkt_m),
  avg10_d_esi_m = mean(pp_ref$d_esi_m), avg10_d_mcd_m = mean(pp_ref$d_mcd_m),
  avg10_d_off_m = mean(pp_ref$d_off_m), avg10_off_lost_m = mean(pp_ref$offers_lost_m),
  avg10_net_fed_b = mean(pp_ref$net_fed_b)
)
audit_cols <- names(rp_t)
aud5 <- rbindlist(lapply(audit_cols, function(col) {
  err <- abs(chk5$temp[[col]] - r8_t[[col]])
  dist <- abs(r8_t[[col]] - rp_t[[col]])
  data.table(policy_id = "eptc_temp", arm = "abraham_r_est", metric = col,
             val_1e8 = r8_t[[col]], val_1e5 = chk5$temp[[col]], val_primary = rp_t[[col]],
             abs_diff_1e5_vs_1e8 = err, dist_from_primary = dist,
             pct_of_dist = if (dist > 0) 100 * err / dist else 0,
             pass_1pct = (dist == 0) || (err <= 0.01 * dist))
}))
fwrite(aud5, audit_1e5_csv)
cat(sprintf("[P3-REM5] eptc_temp 1e-5 audit: max pct_of_dist = %.4f%%, all pass_1pct = %s\n",
            max(aud5$pct_of_dist), all(aud5$pass_1pct)))
tol_temp_use <- if (all(aud5$pass_1pct)) 1e-5 else 1e-8

# ---- Step 2: Run remaining 5 arms ----
rem_arms <- list(
  vistnes_strict_boundA = list(r = c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0),
                               note = "Vistnes <=50 (0.799 on lt25; strict r=0 on 25+)"),
  vistnes_strict_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = 0, s1000p = 0),
                               note = "Vistnes <=50 (0.799 on lt25+s25_99; strict r=0 on 100+)"),
  vistnes_paired_boundA = list(r = c(lt25 = 0.799, s25_99 = r_w, s100_999 = r_w, s1000p = r_w),
                               note = "Vistnes <=50 (0.799 on lt25; paired r_w on 25+)"),
  vistnes_paired_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = r_w, s1000p = r_w),
                               note = "Vistnes <=50 (0.799 on lt25+s25_99; paired r_w on 100+)"),
  bds_replacement       = list(r = (1 - delta_s) * r_w,
                               note = "BDS constant-mass replacement (1 - delta_s) * r_w")
)

done_ps <- fread(psens_csv)
for (anm in names(rem_arms)) {
  if (nrow(done_ps[arm == anm]) >= 2L) {
    cat(sprintf("  [skip] already saved %s\n", anm)); next
  }
  cat(sprintf("\n[P3-REM5] Running %s (perm tol=1e-4, temp tol=%.0e)...\n", anm, tol_temp_use))
  pair <- run_pair_split_tol(rem_arms[[anm]]$r, anm, rem_arms[[anm]]$note,
                             tol_perm = 1e-4, tol_temp = tol_temp_use)
  upsert_csv(pair$perm, psens_csv, c("policy_id", "arm"))
  upsert_csv(pair$temp, psens_csv, c("policy_id", "arm"))
  cat(sprintf("  -> perm %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$perm$y1_d_esi_m, pair$perm$y1_off_lost_m, pair$perm$avg10_d_ins_m,
              pair$perm$avg10_d_esi_m, pair$perm$avg10_off_lost_m, pair$perm$avg10_net_fed_b, pair$perm$elapsed_s))
  cat(sprintf("  -> temp %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$temp$y1_d_esi_m, pair$temp$y1_off_lost_m, pair$temp$avg10_d_ins_m,
              pair$temp$avg10_d_esi_m, pair$temp$avg10_off_lost_m, pair$temp$avg10_net_fed_b, pair$temp$elapsed_s))
}

cat("\n[P3-REM5] DONE.\n")
