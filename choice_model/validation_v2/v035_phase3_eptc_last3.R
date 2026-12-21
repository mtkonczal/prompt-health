#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_eptc_last3.R
# Finishes the last 4 ePTC persistence sensitivity arms:
#   - vistnes_paired_boundA, vistnes_paired_boundB, bds_replacement
#   - vistnes_strict_boundB (with exact 2-cycle detection & diagnostic logging
#     for the single-record budget_frac=0.30 discontinuity on pid 3198702)
# Uses audited tolerances from tol_audit_v035_eptc.csv (perm 1e-4, max 0.036%)
# and tol_audit_v035_eptc_1e5.csv (temp 1e-5, max 0.0109%).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/validation_v2/v035")
psens_csv <- file.path(out_dir, "persistence_sensitivities_v035.csv")
cyc_csv   <- file.path(out_dir, "vistnes_boundB_2cycle_diag.csv")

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

cat("[P3-LAST4] Calibrating v0.3.5 baseline...\n")
bc0 <- calibrate_baseline(copy(p_master), prm_base, sch$current_law_2026)
bc0$p_file <- bf

r_w <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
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

cyc_log <- list()

run_pair_arm <- function(r_val, arm_label, arm_note, tol_perm = 1e-4, tol_temp = 1e-5, allow_2cycle = FALSE) {
  eval_state <- function(prm_r, sched_t, lp, last_resp, last_dv) {
    fac <- if (!is.null(lp$factors)) lp$factors else tier_factor(lp$phi)
    cov_s <- p2_coverage(gain_p$S, gain_p$F, lp, chg_s0, chg_h0)
    cov <- merge(cov_base_p[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)],
                 cov_s[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
                 by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
    cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
    ct <- cov[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
    get_c <- function(g) { v <- ct[group == g, change]; if (length(v)) as.numeric(v) else 0 }
    ptc_f <- proj_ptc_full(gain_p$S, gain_p$F, prm_r, gain_p$V0, sched_t, fac, last_dv)
    bc_r <- bc0; bc_r$prm <- prm_r
    led <- ledger_compute(bc_r, ss_p, lp, fac, last_dv, sched_t, ptc_f)
    list(
      d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
      d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
      offers_lost_m = sum(last_resp$holders$wgt * last_resp$holders$d) / 1e6,
      bench_pct = 100 * (unname(fac[["S"]]) / unname(bc0$factors_base[["S"]]) - 1),
      net_fed_B = as.numeric(led$net_change_B),
      cov_cons_m = sum(ct$change), fac = fac
    )
  }

  solve_year <- function(pol_tag, t, sched_t, P_prev, P0_override, phi_start, tol_y) {
    prm_r <- prm_p0; prm_r$offer_persistence_r <- r_val; prm_r$offer_outer_tol <- tol_y
    kappa_p <- eo_kappa(prm_r, "perm")
    phi <- phi_start; prev_phi <- NULL; prev2_phi <- NULL
    last_resp <- NULL; prev_resp <- NULL; last_dv <- NULL; prev_dv <- NULL
    lp <- NULL; prev_lp <- NULL
    outer_gap <- NA_real_; outer_conv <- FALSE; hit_2cycle <- FALSE; pass_cnt <- 0L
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
          cat(sprintf("    [%s %s yr %d pass %d] outer_gap=%.2e (tol=%.0e)\n", arm_label, pol_tag, t, pass, outer_gap, tol_y))
          flush.console()
        }
        if (outer_gap < tol_y) { outer_conv <- TRUE; break }
        if (allow_2cycle && pass >= 8L && !is.null(prev2_phi) && max(abs(phi - prev2_phi)) < 1e-8) {
          hit_2cycle <- TRUE
          cat(sprintf("    [%s %s yr %d pass %d] EXACT 2-CYCLE detected (d_phi=%.2e, outer_gap=%.2e); logging both halves\n",
                      arm_label, pol_tag, t, pass, max(abs(phi - prev_phi)), outer_gap))
          flush.console()
          break
        }
      }
      dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain_p$S, gain_p$F)
      ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, gain_p$V0, dv)
      lp_new <- solve_premiums(gain_p$S, gain_p$F, prm_r, sched_t, bc0$R0, verbose = FALSE, eval_fun = ef, base = bc0$base_eval, b0 = bc0$b0)
      prev_lp <- lp; prev_resp <- last_resp; prev_dv <- last_dv
      lp <- lp_new; last_resp <- resp; last_dv <- dv; pass_cnt <- pass
      prev2_phi <- prev_phi; prev_phi <- phi
      phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
    }
    stopifnot(outer_conv || hit_2cycle)
    stA <- eval_state(prm_r, sched_t, lp, last_resp, last_dv)
    if (hit_2cycle) {
      stB <- eval_state(prm_r, sched_t, prev_lp, prev_resp, prev_dv)
      dh <- abs(last_resp$holders$d - prev_resp$holders$d)
      dg <- abs(last_resp$gainers$g - prev_resp$gainers$g)
      cyc_log[[length(cyc_log) + 1L]] <<- data.table(
        arm = arm_label, policy_id = pol_tag, year = t, outer_gap = outer_gap,
        n_holders_gt1e4 = sum(dh > 1e-4), n_gainers_gt1e4 = sum(dg > 1e-4),
        phi_A = unname(stA$fac[["S"]]), phi_B = unname(stB$fac[["S"]]),
        diff_d_ins_m = abs(stA$d_insured_m - stB$d_insured_m),
        diff_d_esi_m = abs(stA$d_esi_m - stB$d_esi_m),
        diff_off_lost_m = abs(stA$offers_lost_m - stB$offers_lost_m),
        diff_net_fed_b = abs(stA$net_fed_B - stB$net_fed_B)
      )
      fwrite(rbindlist(cyc_log), cyc_csv)
    }
    list(
      row = data.table(
        year = t, d_insured_m = stA$d_insured_m, d_mkt_m = stA$d_mkt_m, d_esi_m = stA$d_esi_m,
        d_mcd_m = stA$d_mcd_m, d_off_m = stA$d_off_m, offers_lost_m = stA$offers_lost_m,
        bench_pct = stA$bench_pct, net_fed_B = stA$net_fed_B, cov_cons_m = stA$cov_cons_m,
        outer_gap = outer_gap, passes = pass_cnt, hit_2cycle = hit_2cycle
      ),
      P_state = last_resp$P_state, P0_state = last_resp$P0_state, fac = stA$fac
    )
  }

  t0 <- proc.time()[["elapsed"]]
  P_prev <- NULL; P0_ov <- NULL; phi_st <- bc0$phi_base
  perm_rows <- vector("list", 10L); y3_state <- NULL
  for (t in 1:10) {
    res_t <- solve_year("eptc_perm", t, sch$enhanced, P_prev, P0_ov, phi_st, tol_perm)
    P_prev <- res_t$P_state; if (is.null(P0_ov)) P0_ov <- res_t$P0_state; phi_st <- res_t$fac
    perm_rows[[t]] <- res_t$row
    if (t == 3L) y3_state <- list(P_state = P_prev, P0_state = P0_ov)
  }
  el_perm <- proc.time()[["elapsed"]] - t0
  sm_perm <- rbindlist(perm_rows)

  t1 <- proc.time()[["elapsed"]]
  Pp_t <- NULL; P0_t <- NULL; ph_t <- bc0$phi_base
  temp_rows <- vector("list", 10L)
  for (t in 1:3) {
    rt <- solve_year("eptc_temp", t, sch$enhanced, Pp_t, P0_t, ph_t, tol_temp)
    Pp_t <- rt$P_state; if (is.null(P0_t)) P0_t <- rt$P0_state; ph_t <- rt$fac
    temp_rows[[t]] <- rt$row
  }
  P_prev_t <- Pp_t; P0_ov_t <- P0_t; phi_st_t <- bc0$phi_base
  for (t in 4:10) {
    res_t <- solve_year("eptc_temp", t, sch$current_law_2026, P_prev_t, P0_ov_t, phi_st_t, tol_temp)
    P_prev_t <- res_t$P_state; phi_st_t <- res_t$fac
    temp_rows[[t]] <- res_t$row
  }
  el_temp <- proc.time()[["elapsed"]] - t1
  sm_temp <- rbindlist(temp_rows)

  summarize_sm <- function(pol, sm, el, tu) {
    stopifnot(max(abs(sm$cov_cons_m)) < 1e-11)
    if (!allow_2cycle) stopifnot(max(sm$outer_gap, na.rm = TRUE) < tu)
    nt <- arm_note
    if (any(sm$hit_2cycle)) {
      nt <- sprintf("%s [2-cycle yrs: %s; see vistnes_boundB_2cycle_diag.csv]",
                    arm_note, paste(sm[hit_2cycle == TRUE, year], collapse = ","))
    }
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
      elapsed_s = round(el, 1), note = nt
    )
  }
  list(perm = summarize_sm("eptc_perm", sm_perm, el_perm, tol_perm),
       temp = summarize_sm("eptc_temp", sm_temp, el_temp, tol_temp))
}

arms_last4 <- list(
  vistnes_paired_boundA = list(r = c(lt25 = 0.799, s25_99 = r_w, s100_999 = r_w, s1000p = r_w),
                               allow2 = FALSE, note = "Vistnes <=50 (0.799 on lt25; paired r_w on 25+)"),
  vistnes_paired_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = r_w, s1000p = r_w),
                               allow2 = FALSE, note = "Vistnes <=50 (0.799 on lt25+s25_99; paired r_w on 100+)"),
  bds_replacement       = list(r = (1 - delta_s) * r_w,
                               allow2 = FALSE, note = "BDS constant-mass replacement (1 - delta_s) * r_w"),
  vistnes_strict_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = 0, s1000p = 0),
                               allow2 = TRUE, note = "Vistnes <=50 (0.799 on lt25+s25_99; strict r=0 on 100+)")
)

done_ps <- fread(psens_csv)
for (anm in names(arms_last4)) {
  if (nrow(done_ps[arm == anm]) >= 2L) {
    cat(sprintf("  [skip] already saved %s\n", anm)); next
  }
  cat(sprintf("\n[P3-LAST4] Running %s (perm 1e-4, temp 1e-5, allow2=%s)...\n", anm, arms_last4[[anm]]$allow2))
  pair <- run_pair_arm(arms_last4[[anm]]$r, anm, arms_last4[[anm]]$note,
                       tol_perm = 1e-4, tol_temp = 1e-5, allow_2cycle = arms_last4[[anm]]$allow2)
  upsert_csv(pair$perm, psens_csv, c("policy_id", "arm"))
  upsert_csv(pair$temp, psens_csv, c("policy_id", "arm"))
  cat(sprintf("  -> perm %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$perm$y1_d_esi_m, pair$perm$y1_off_lost_m, pair$perm$avg10_d_ins_m,
              pair$perm$avg10_d_esi_m, pair$perm$avg10_off_lost_m, pair$perm$avg10_net_fed_b, pair$perm$elapsed_s))
  cat(sprintf("  -> temp %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$temp$y1_d_esi_m, pair$temp$y1_off_lost_m, pair$temp$avg10_d_ins_m,
              pair$temp$avg10_d_esi_m, pair$temp$avg10_off_lost_m, pair$temp$avg10_net_fed_b, pair$temp$elapsed_s))
}

cat("\n[P3-LAST4] DONE.\n")
