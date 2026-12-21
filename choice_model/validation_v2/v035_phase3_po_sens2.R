#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_po_sens2.R
# Trimmed Public Option secondary persistence sensitivities under the dated
# 2026-12-20 protocol deviation (owner-approved, Opus t66 & Codex t67 concurred):
#   1. abraham_r_est at strict 1e-8
#   2. Paired 1e-4 vs 1e-8 accuracy audit on abraham_r_est (all 7 metrics vs
#      primary_rw gap < 1%), saved to results/validation_v2/v035/tol_audit_v035_po.csv
#   3. bds_replacement at 1e-4 ONLY if audit passes < 1%, else strict 1e-8.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/validation_v2/v035")
paths_csv <- file.path(out_dir, "persistence_paths_v035_po.csv")
psens_csv <- file.path(out_dir, "persistence_sensitivities_v035_po.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "arm", "note"), names(dt))))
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

sch <- applicable_pct_schedules()
prm_po0 <- cm_params_from_config(file.path(root, "choice_model/config/v035_literature.R"))
prm_po0$offer_temp_mult[] <- 1
bf <- cm_base_file(root, prm_po0$base_file)
p_master <- readRDS(bf)
r_w   <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
r_est <- 1 - 3.45 / (46.38 + 3.45) - 1.10 / (49.08 + 1.10)
bds <- fread(file.path(root, "choice_model/data/bds_firm_deaths_2017_2022.csv"))[period == "2017-2022"]
delta_s <- setNames(bds$emp_death_rate[match(c("lt25", "s25_99", "s100_999", "s1000p"), bds$size_bin)],
                    c("lt25", "s25_99", "s100_999", "s1000p"))

cat("[P3-PO-S2] Calibrating locked v0.3.5 baseline...\n")
bc0 <- calibrate_baseline(copy(p_master), prm_po0, sch$current_law_2026)
bc0$p_file <- bf

po_cfg <- po_config()
S_po <- po_attach_singles(bc0$S, po_cfg, bc0$b0$L)
F_po <- po_attach_families(bc0$F, po_cfg, bc0$b0$L)
V0_po <- bc0$V0
firms_p <- readRDS(file.path(root, prm_po0$synthetic_firms_file))
h_p <- eo_firm_rates(copy(bc0$holders), firms_p)
gain_po <- eo_gain_universe(S_po, F_po, p_master, prm_po0, bc0$plans)
gain_po$base <- p2_gain_base(gain_po, bc0, same_world = TRUE, po = TRUE)
gain_po$nh <- eo_gain_cells(gain_po$nh, h_p, prm_po0)
w_base_po <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_po0, sch$current_law_2026, bc0$phi_base)
wb_po <- c(w_base_po$s[h_p[src == "s", row]], w_base_po$f1[h_p[src == "f1", row]], w_base_po$f2[h_p[src == "f2", row]])
ord_p <- c(which(h_p$src == "s"), which(h_p$src == "f1"), which(h_p$src == "f2"))
w0_nh_po <- eo_wtp(gain_po$base$S, gain_po$base$F, gain_po$base$V0, prm_po0, sch$current_law_2026, bc0$phi_base, targets = gain_po$nh)
wb_nh_po <- ifelse(gain_po$nh$src == "s", w0_nh_po$s[gain_po$nh$row],
                   ifelse(gain_po$nh$src == "f1", w0_nh_po$f1[gain_po$nh$row], w0_nh_po$f2[gain_po$nh$row]))
chg_s0 <- rep(FALSE, nrow(bc0$S$d)); chg_h0 <- rep(FALSE, nrow(bc0$F$fam$hiu))
cov_base_p <- p2_coverage(bc0$S, bc0$F, bc0$base_eval, chg_s0, chg_h0)
ss_po <- list(S = gain_po$S, F = gain_po$F, V0 = gain_po$V0, fast_path = TRUE,
              chg_s = chg_s0, chg_h = chg_h0, esi_fixed_offers = list(S = S_po, F = F_po))

solve_po_year <- function(prm_r, P_prev, P0_override, phi_start, rung_label, note_str) {
  bc_r <- bc0; bc_r$prm <- prm_r
  kappa_p <- eo_kappa(prm_r, "perm")
  phi <- phi_start; last_resp <- NULL; last_dv <- NULL; outer_gap <- NA_real_; outer_conv <- FALSE
  lp <- NULL; pass_cnt <- 0L
  ty <- proc.time()[["elapsed"]]
  for (pass in seq_len(prm_r$offer_outer_maxit)) {
    w_s <- eo_wtp(S_po, F_po, V0_po, prm_r, sch$current_law_2026, phi)
    ws <- c(w_s$s[h_p[src == "s", row]], w_s$f1[h_p[src == "f1", row]], w_s$f2[h_p[src == "f2", row]])
    dW <- numeric(nrow(h_p)); dW[ord_p] <- ws - wb_po
    w1 <- eo_wtp(gain_po$S, gain_po$F, gain_po$V0, prm_r, sch$current_law_2026, phi, targets = gain_po$nh)
    dWn <- ifelse(gain_po$nh$src == "s", w1$s[gain_po$nh$row],
                  ifelse(gain_po$nh$src == "f1", w1$f1[gain_po$nh$row], w1$f2[gain_po$nh$row])) - wb_nh_po
    resp <- eo_offer_response(h_p, gain_po$nh, dW, dWn, firms = firms_p, prm = prm_r, kappa = kappa_p,
                              P_prev = P_prev, P0_override = P0_override)
    hd <- resp$holders; nhp <- resp$gainers
    if (!is.null(last_resp)) {
      outer_gap <- max(max(abs(hd$d - last_resp$holders$d)), max(abs(hd$P_eff - last_resp$holders$P_eff)),
                       max(abs(nhp$g - last_resp$gainers$g)), max(abs(nhp$P_eff - last_resp$gainers$P_eff)))
      if (pass %% 3L == 0L || outer_gap < prm_r$offer_outer_tol) {
        cat(sprintf("    [%s pass %d] outer_gap=%.2e (tol=%.0e)\n", rung_label, pass, outer_gap, prm_r$offer_outer_tol))
        flush.console()
      }
      if (outer_gap < prm_r$offer_outer_tol) { outer_conv <- TRUE; break }
    }
    dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain_po$S, gain_po$F)
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, gain_po$V0, dv)
    lp <- solve_premiums(gain_po$S, gain_po$F, prm_r, sch$current_law_2026, bc0$R0, verbose = FALSE, eval_fun = ef, base = bc0$base_eval, b0 = bc0$b0)
    last_resp <- resp; last_dv <- dv; pass_cnt <- pass
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  stopifnot(outer_conv)
  fac <- if (!is.null(lp$factors)) lp$factors else tier_factor(lp$phi)
  cov_s <- p2_coverage(gain_po$S, gain_po$F, lp, chg_s0, chg_h0)
  cov <- merge(cov_base_p[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)],
               cov_s[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
               by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
  cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
  ct <- cov[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  get_c <- function(g) { v <- ct[group == g, change]; if (length(v)) as.numeric(v) else 0 }
  ptc_f <- proj_ptc_full(gain_po$S, gain_po$F, prm_r, gain_po$V0, sch$current_law_2026, fac, last_dv)
  led <- ledger_compute(bc_r, ss_po, lp, fac, last_dv, sch$current_law_2026, ptc_f)
  cy <- led$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  ptc_g <- get_cy("^PTC gross"); mcd_b <- as.numeric(led$medicaid$change_B)
  esi_b <- -as.numeric(led$esi$revenue_gain_B)
  bhp_b <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b  <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net_b <- get_cy("^Net federal cost")
  el_t <- proc.time()[["elapsed"]] - ty
  row <- data.table(
    policy_id = "public_option", rung = rung_label,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
    offers_lost_m = sum(last_resp$holders$wgt * last_resp$holders$d) / 1e6,
    bench_pct = 100 * (unname(fac[["S"]]) / unname(bc0$factors_base[["S"]]) - 1),
    net_fed_b = net_b, cov_cons_m = sum(ct$change),
    ledger_residual_b = net_b - (ptc_g + mcd_b + esi_b + bhp_b + po_b),
    outer_passes = pass_cnt, outer_gap = outer_gap, elapsed_s = round(el_t, 1)
  )
  list(row = row, P_state = last_resp$P_state, P0_state = last_resp$P0_state, fac = fac)
}

run_po_arm <- function(r_val, anm, tol_a, note_str) {
  cat(sprintf("\n[P3-PO-S2] Running PO %s (tol=%.0e)...\n", anm, tol_a))
  t0 <- proc.time()[["elapsed"]]
  prm_a <- prm_po0; prm_a$offer_persistence_r <- r_val; prm_a$offer_outer_tol <- tol_a
  P_prev <- NULL; P0_ov <- NULL; phi_st <- bc0$phi_base
  yr_list <- vector("list", 10L)
  for (t in 1:10) {
    rt <- solve_po_year(prm_a, P_prev, P0_ov, phi_st, sprintf("%s_y%d", anm, t), note_str)
    P_prev <- rt$P_state; if (is.null(P0_ov)) P0_ov <- rt$P0_state; phi_st <- rt$fac
    r_t <- copy(rt$row)[, year := t]
    stopifnot(abs(r_t$cov_cons_m) < 1e-11, abs(r_t$ledger_residual_b) < 1e-9, r_t$outer_gap < tol_a)
    yr_list[[t]] <- r_t
    cat(sprintf("  -> PO %s yr %2d: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM net=$%+.2fB gap=%.2e (%.0fs)\n",
                anm, t, r_t$d_insured_m, r_t$d_esi_m, r_t$offers_lost_m, r_t$net_fed_b, r_t$outer_gap, r_t$elapsed_s))
  }
  el <- proc.time()[["elapsed"]] - t0
  yr_dt <- rbindlist(yr_list)
  out_r <- data.table(
    policy_id = "public_option", arm = anm, outer_tol = tol_a,
    r_lt25 = if (length(r_val) == 1L) r_val else r_val[["lt25"]],
    r_s25_99 = if (length(r_val) == 1L) r_val else r_val[["s25_99"]],
    r_s100_999 = if (length(r_val) == 1L) r_val else r_val[["s100_999"]],
    r_s1000p = if (length(r_val) == 1L) r_val else r_val[["s1000p"]],
    y1_d_ins_m = yr_dt[year == 1L, d_insured_m], y1_d_esi_m = yr_dt[year == 1L, d_esi_m],
    y1_off_lost_m = yr_dt[year == 1L, offers_lost_m], y1_net_fed_b = yr_dt[year == 1L, net_fed_b],
    y3_d_ins_m = yr_dt[year == 3L, d_insured_m], y3_d_esi_m = yr_dt[year == 3L, d_esi_m],
    y3_off_lost_m = yr_dt[year == 3L, offers_lost_m], y3_net_fed_b = yr_dt[year == 3L, net_fed_b],
    y5_d_ins_m = yr_dt[year == 5L, d_insured_m], y5_d_esi_m = yr_dt[year == 5L, d_esi_m],
    y5_off_lost_m = yr_dt[year == 5L, offers_lost_m], y5_net_fed_b = yr_dt[year == 5L, net_fed_b],
    y10_d_ins_m = yr_dt[year == 10L, d_insured_m], y10_d_esi_m = yr_dt[year == 10L, d_esi_m],
    y10_off_lost_m = yr_dt[year == 10L, offers_lost_m], y10_net_fed_b = yr_dt[year == 10L, net_fed_b],
    avg10_d_ins_m = mean(yr_dt$d_insured_m), avg10_d_mkt_m = mean(yr_dt$d_mkt_m),
    avg10_d_esi_m = mean(yr_dt$d_esi_m), avg10_d_mcd_m = mean(yr_dt$d_mcd_m),
    avg10_d_off_m = mean(yr_dt$d_off_m), avg10_off_lost_m = mean(yr_dt$offers_lost_m),
    avg10_bench_pct = mean(yr_dt$bench_pct), avg10_net_fed_b = mean(yr_dt$net_fed_b),
    max_cons_m = max(abs(yr_dt$cov_cons_m)), max_outer_gap = max(yr_dt$outer_gap, na.rm = TRUE),
    elapsed_s = round(el, 1), note = note_str
  )
  list(summary = out_r, yr_dt = yr_dt)
}

po_primary_dt <- fread(paths_csv)[policy_id == "public_option" & arm == "primary_rw"][order(year)]
stopifnot(nrow(po_primary_dt) == 10L)

# 1. abraham_r_est strict 1e-8
res_8 <- run_po_arm(r_est, "abraham_r_est", 1e-8, "Abraham Ex 1 establishment-pooled (0.908844, strict 1e-8)")
upsert_csv(res_8$summary, psens_csv, c("policy_id", "arm"))

# 2. Paired 1e-4 audit on abraham_r_est
res_4 <- run_po_arm(r_est, "abraham_r_est_1e4_audit", 1e-4, "Paired 1e-4 audit")
metrics <- c("d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m", "offers_lost_m", "net_fed_b")
audit_po <- rbindlist(lapply(metrics, function(m) {
  err <- max(abs(res_4$yr_dt[[m]] - res_8$yr_dt[[m]]))
  dist <- max(abs(res_8$yr_dt[[m]] - po_primary_dt[[m]]))
  data.table(policy_id = "public_option", arm = "abraham_r_est", metric = m,
             max_abs_diff_1e4_vs_1e8 = err, max_dist_from_primary = dist,
             pct_of_dist = if (dist > 0) 100 * err / dist else 0,
             pass_1pct = (dist == 0) || (err <= 0.01 * dist))
}))
fwrite(audit_po, file.path(out_dir, "tol_audit_v035_po.csv"))
print(audit_po)
tol_bds <- if (all(audit_po$pass_1pct)) 1e-4 else 1e-8
cat(sprintf("[P3-PO-S2] Paired 1e-4 audit pass_1pct = %s -> bds_replacement tol = %.0e\n",
            all(audit_po$pass_1pct), tol_bds))

# 3. bds_replacement
res_bds <- run_po_arm((1 - delta_s) * r_w, "bds_replacement", tol_bds, "BDS constant-mass replacement (1 - delta_s) * r_w")
upsert_csv(res_bds$summary, psens_csv, c("policy_id", "arm"))

cat("\n[P3-PO-S2] DONE.\n")
