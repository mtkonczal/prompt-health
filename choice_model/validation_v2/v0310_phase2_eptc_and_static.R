#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_phase2_eptc_and_static.R
# Phase 2A:
#   1. All 6 static r=0 headline policies under v0310_literature.R + parity vs v0.3.5
#   2. Option B (Yr 1/5/10 + r=0 OOS) first benchmark on eptc_perm vs saved v0.3.5 C
#   3. Full Option C in-loop eptc_perm (10 yr) + eptc_temp (reusing Yr 1-3 via reuse_inforce)
#   4. N1 Neumaier isolation on primary_rw Yr 3 + full 10-yr replay of vistnes_strict_boundA/B
#      (boundB with offer_cycle_diag = TRUE, conservation check only, cycle quarantined)
#   5. Uniform-r curve read-off check (abraham_r_est, separating in-range Yr 1-7 vs extrap Yr 8-10)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/scorecard_v0310", recursive = TRUE, showWarnings = FALSE)
dir.create("results/validation_v2/v0310", recursive = TRUE, showWarnings = FALSE)
dir.create("choice_model/output/v0310", recursive = TRUE, showWarnings = FALSE)

sch <- applicable_pct_schedules()
prm_lit <- cm_params_from_config("choice_model/config/v0310_literature.R")
prm_per <- cm_params_from_config("choice_model/config/v0310_persistence.R")
bf <- cm_base_file(".", prm_lit$base_file)
p_raw <- readRDS(bf)

cat("[P2A] Calibrating v0.3.10 static baseline...\n")
t0 <- proc.time()[["elapsed"]]
bc_lit <- calibrate_baseline(copy(p_raw), prm_lit, sch$current_law_2026)
bc_lit$p_file <- bf
cat(sprintf("[P2A] Calibrated in %.1fs\n", proc.time()[["elapsed"]] - t0))

extract_static_row <- function(res, pid, plab, timing, el, note = "") {
  cov_all <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL"]
  cov <- cov_all[convention == "esi_priority"]
  cov_any <- cov_all[convention == "any_source"]
  get_c <- function(g, tab = cov) { v <- tab[group == g, change]; if (length(v)) as.numeric(v) else 0 }
  lc <- eo_ledger_components(res)
  on_b <- if (!is.null(res$ledger$esi$on_budget_gain_B)) -as.numeric(res$ledger$esi$on_budget_gain_B) else NA_real_
  off_b <- if (!is.null(res$ledger$esi$off_budget_gain_B)) -as.numeric(res$ledger$esi$off_budget_gain_B) else NA_real_
  cons_any <- neumaier_sum(c(get_c("UN", cov_any), get_c("MCD", cov_any), get_c("ESI", cov_any),
                             get_c("MKT", cov_any), get_c("OFF", cov_any), -get_c("DUAL_ESI_MCD", cov_any)))
  data.table(
    policy_id = pid, policy_label = plab, calibration = "L_v0310", timing = timing,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"), d_un_m = get_c("UN"),
    d_par_m = if ("PAR" %in% cov$group) get_c("PAR") else 0, d_mbi_m = 0,
    d_mcd_any_m = get_c("MCD", cov_any), d_dual_m = get_c("DUAL_ESI_MCD", cov_any),
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_gross_b = lc$ptc_B, mcd_fed_b = lc$mcd_fed_B, esi_excl_b = lc$esi_excl_B,
    esi_on_budget_b = on_b, esi_off_budget_b = off_b,
    fmap100_b = lc$fmap100_B, bhp_1332_b = lc$bhp_1332_B, po_net_b = lc$po_net_B,
    mbi_pool_b = 0, net_fed_1yr_b = lc$net_fed_B,
    cov_cons_m = neumaier_sum(cov$change), cov_cons_any_m = cons_any,
    ledger_residual_b = lc$ledger_resid_B,
    offers_lost_m = if (!is.null(res$offers)) as.numeric(res$offers$offers_lost_m) else 0,
    offers_gained_m = if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0,
    outer_passes = if (!is.null(res$offers$passes)) nrow(res$offers$passes) else NA_integer_,
    outer_gap = if (!is.null(res$offers$outer_gap)) as.numeric(res$offers$outer_gap) else NA_real_,
    prem_resid = if (!is.null(res$premiums$prem_resid)) as.numeric(res$premiums$prem_resid) else NA_real_,
    any_cap_hit = isTRUE(res$premiums$any_cap_hit) || (!is.null(res$public_option) && isTRUE(res$public_option$any_cap_hit)),
    elapsed_s = round(el, 1), run_date = as.character(Sys.Date()), note = note
  )
}

# ---- 1. Static r=0 headline scores (all 6 policies) -------------------------
static_rows <- list()
po_cfg <- po_config(rates = "rates_125_110", statute = "current_law")
pl119_mod <- p3_pl119_compose(WR = p3_switch_b(), RD = p3_switch_redeterm())
mk_mod <- p5_medikids(age_lt = 19L, credit = "enrolled_only")

specs <- list(
  list(id = "eptc_perm", label = "Enhanced PTC Extension (Permanent)", timing = "Long-run limit (r=0, perm offers, conv)",
       spec = list(label = "eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")),
       note = "Long-run limit r=0 jointly converged (outer_tol=1e-8, v0.3.10 numerics)"),
  list(id = "eptc_temp", label = "Enhanced PTC Extension (Through 2028)", timing = "Long-run limit (r=0, temp offers, conv)",
       spec = list(label = "eptc_temp", sched_scen = sch$enhanced, offers = list(mode = "temp")),
       note = "Legacy discounted static r=0 comparator (outer_tol=1e-8, v0.3.10 numerics)"),
  list(id = "pl119_wr_rd", label = "P.L. 119-21 Work Requirements + Redeterminations (partial scope)", timing = "Steady state (Medicaid WR + redeterm, r=0 conv)",
       spec = list(label = "pl119_wr_rd", sched_scen = sch$current_law_2026, elig_modifier = pl119_mod, offers = list(mode = "perm"), force_full = TRUE),
       note = "Enactment of secs. 71119 + 71107 only, on current-law 2026 base; v0.3.10"),
  list(id = "medikids", label = "MediKids (S. 5037, Ages 0-18) [Diagnostic Appendix]", timing = "Steady state (K18, neutral MCD rule, r=0 conv)",
       spec = list(label = "medikids", sched_scen = sch$current_law_2026, elig_modifier = mk_mod, new_mcd_rule = "neutral", mk_family_alt = TRUE, offers = list(mode = "perm")),
       note = "DIAGNOSTIC APPENDIX (re-approached fresh in v0.3.15 Medicaid wave); credit = enrolled_only; v0.3.10"),
  list(id = "public_option", label = "Public Option (Marketplace + Small-Group)", timing = "Long-run limit (r=0, access=none, conv)",
       spec = list(label = "public_option", sched_scen = sch$current_law_2026, po = po_cfg, offers = list(mode = "perm")),
       note = "Long-run limit r=0 jointly converged (outer_tol=1e-8, v0.3.10 PO warm+cache)")
)

existing_sc <- if (file.exists("results/scorecard_v0310/policy_scores.csv")) fread("results/scorecard_v0310/policy_scores.csv") else data.table()

for (s in specs) {
  rds_p <- file.path("choice_model/output/v0310", sprintf("static_%s.rds", s$id))
  if (file.exists(rds_p) && nrow(existing_sc) > 0L && s$id %in% existing_sc$policy_id) {
    row <- existing_sc[policy_id == s$id][1L]
    static_rows[[s$id]] <- row
    cat(sprintf("[P2A-static] Reusing saved %s (%.1fs): dIns=%+.4fM dESI=%+.4fM net=$%+.3fB cons=%.2e\n",
                s$id, row$elapsed_s, row$d_insured_m, row$d_esi_m, row$net_fed_1yr_b, row$cov_cons_m))
    next
  }
  cat(sprintf("[P2A-static] Running %s...\n", s$id)); flush.console()
  ts <- proc.time()[["elapsed"]]
  res <- score_policy(bc_lit, s$spec)
  el <- proc.time()[["elapsed"]] - ts
  saveRDS(res, rds_p)
  row <- extract_static_row(res, s$id, s$label, s$timing, el, s$note)
  static_rows[[s$id]] <- row
  cat(sprintf("  %s done (%.1fs): dIns=%+.4fM dESI=%+.4fM net=$%+.3fB cons=%.2e led_res=%.2e\n",
              s$id, el, row$d_insured_m, row$d_esi_m, row$net_fed_1yr_b, row$cov_cons_m, row$ledger_residual_b))
  fwrite(rbindlist(static_rows, fill = TRUE), "results/scorecard_v0310/policy_scores.csv")
}

# Medicare Buy-In static r=0
if (file.exists("choice_model/output/v0310/static_medicare_buyin.rds") && nrow(existing_sc) > 0L && "medicare_buyin" %in% existing_sc$policy_id) {
  static_rows[["medicare_buyin"]] <- existing_sc[policy_id == "medicare_buyin"][1L]
  cat("[P2A-static] Reusing saved medicare_buyin.\n")
} else {
cat("[P2A-static] Running medicare_buyin...\n"); flush.console()
ts <- proc.time()[["elapsed"]]
prm_mbi <- prm_lit; prm_mbi$mbi_on <- TRUE; prm_mbi$mbi_design <- "ma_integrated"; prm_mbi$mbi_ma_util <- 1.0
B_mbi <- mbi_setup(bc_lit, prm_mbi, sch$current_law_2026, root = ".", offers = "perm")
ref_mbi <- mbi_reference(B_mbi, verbose = FALSE)
sol_mbi <- mbi_solve(B_mbi, ref = ref_mbi, verbose = FALSE)
led_mbi <- mbi_ledger(B_mbi, sol_mbi, ref_mbi)
el_mbi <- proc.time()[["elapsed"]] - ts
saveRDS(list(eval = sol_mbi, ledger = led_mbi), "choice_model/output/v0310/static_medicare_buyin.rds")
ch <- led_mbi$coverage$change_total
bhp_mbi <- if (!is.null(led_mbi$bhp_1332)) sum(led_mbi$bhp_1332$change) else 0
mbi_led_res <- led_mbi$net_federal_B - (led_mbi$ptc$change_B + led_mbi$medicaid_change_B - led_mbi$esi$revenue_gain_B + led_mbi$mbi$net_federal_B + bhp_mbi)
static_rows[["medicare_buyin"]] <- data.table(
  policy_id = "medicare_buyin", policy_label = "Medicare Buy-In (Age 55+)", calibration = "L_v0310",
  timing = "Long-run limit (r=0, 2026 base, conv)",
  d_insured_m = -ch[["UN"]], d_mkt_m = ch[["MKT"]], d_esi_m = ch[["ESI"]],
  d_mcd_m = ch[["MCD"]], d_off_m = ch[["OFF"]], d_un_m = ch[["UN"]],
  d_par_m = 0, d_mbi_m = ch[["MBI"]], d_mcd_any_m = NA_real_, d_dual_m = NA_real_,
  bench_pct = 100 * (unname(sol_mbi$factors[["S"]]) / unname(ref_mbi$factors[["S"]]) - 1),
  ptc_gross_b = led_mbi$ptc$change_B, mcd_fed_b = led_mbi$medicaid_change_B,
  esi_excl_b = -led_mbi$esi$revenue_gain_B,
  esi_on_budget_b = -led_mbi$esi$on_budget_gain_B, esi_off_budget_b = -led_mbi$esi$off_budget_gain_B,
  fmap100_b = 0, bhp_1332_b = bhp_mbi, po_net_b = 0, mbi_pool_b = led_mbi$mbi$net_federal_B,
  net_fed_1yr_b = led_mbi$net_federal_B,
  cov_cons_m = neumaier_sum(unname(ch)), cov_cons_any_m = NA_real_,
  ledger_residual_b = mbi_led_res,
  offers_lost_m = sol_mbi$offers$passes[.N, offers_lost_m],
  offers_gained_m = sol_mbi$offers$passes[.N, gained_m],
  outer_passes = nrow(sol_mbi$offers$passes), outer_gap = sol_mbi$offers$outer_gap,
  prem_resid = sol_mbi$prem_resid, any_cap_hit = isTRUE(sol_mbi$any_cap_hit),
  elapsed_s = round(el_mbi, 1), run_date = as.character(Sys.Date()),
  note = sprintf("P_mbi=$%.0f/yr (ac-P=$%+.2f, disc=%s, aca_disc=%s); Long-run limit r=0 conv (v0.3.10)",
                 sol_mbi$P_mbi, sol_mbi$ac - sol_mbi$P_mbi, isTRUE(sol_mbi$outer$discontinuous), isTRUE(sol_mbi$aca_discontinuous))
)
cat(sprintf("  medicare_buyin done (%.1fs): dIns=%+.4fM net=$%+.3fB cons=%.2e led_res=%.2e aca_disc=%s\n",
            el_mbi, -ch[["UN"]], led_mbi$net_federal_B, neumaier_sum(unname(ch)), mbi_led_res, isTRUE(sol_mbi$aca_discontinuous)))
}
sc_310 <- rbindlist(static_rows, fill = TRUE)[order(policy_id)]
fwrite(sc_310, "results/scorecard_v0310/policy_scores.csv")

# Check Stop Rule 2 parity against saved v0.3.5 static scorecard
sc_35 <- fread("results/scorecard_v035/policy_scores.csv")[order(policy_id)]
par_rows <- list()
for (pid in sc_310$policy_id) {
  a <- sc_310[policy_id == pid]; b <- sc_35[policy_id == pid]
  chk_cols <- list(d_insured_m = 0.001, d_mkt_m = 0.001, d_esi_m = 0.001, d_mcd_m = 0.001,
                   d_off_m = 0.001, d_mbi_m = 0.001, net_fed_1yr_b = 0.01)
  for (cl in names(chk_cols)) {
    d <- abs(a[[cl]] - b[[cl]])
    par_rows[[length(par_rows) + 1L]] <- data.table(
      policy_id = pid, metric = cl, v0310 = a[[cl]], v035 = b[[cl]],
      abs_diff = d, tol = chk_cols[[cl]], pass = is.finite(d) && d <= chk_cols[[cl]]
    )
  }
  par_rows[[length(par_rows) + 1L]] <- data.table(policy_id = pid, metric = "cov_cons_m", v0310 = a$cov_cons_m, v035 = b$cov_cons_m,
                                                  abs_diff = abs(a$cov_cons_m), tol = 1e-12, pass = abs(a$cov_cons_m) < 1e-12)
  par_rows[[length(par_rows) + 1L]] <- data.table(policy_id = pid, metric = "ledger_residual_b", v0310 = a$ledger_residual_b, v035 = b$ledger_residual_b,
                                                  abs_diff = abs(a$ledger_residual_b), tol = 1e-9, pass = abs(a$ledger_residual_b) < 1e-9)
}
par_dt <- rbindlist(par_rows)
fwrite(par_dt, "results/validation_v2/v0310/parity_static_v0310_vs_v035.csv")
cat(sprintf("[P2A-static] Parity & conservation checks: %d/%d PASS\n", sum(par_dt$pass), nrow(par_dt)))
if (!all(par_dt$pass)) {
  print(par_dt[pass == FALSE])
  stop("[P2A-static] STOP RULE 2/3 FAILED on static r=0 parity or conservation!", call. = FALSE)
}

# ---- 2. Option B first test on eptc_perm vs saved v0.3.5 Option C -----------
cat("[P2A-optB] Running Option B (Yr 1/5/10) benchmark on eptc_perm...\n"); flush.console()
bc_per <- bc_lit; bc_per$prm <- prm_per
ep_r0 <- sc_310[policy_id == "eptc_perm"]
t_ob <- proc.time()[["elapsed"]]
ob_ep <- eo_persistence_option_b(bc_per, list(label = "eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")),
                                 years = 10L, nodes = c(1L, 5L, 10L), outer_tol = 1e-8, verbose = FALSE,
                                 r0_ref = list(offers_lost_m = ep_r0$offers_lost_m, d_insured_m = ep_r0$d_insured_m,
                                               d_esi_m = ep_r0$d_esi_m, bench_pct = ep_r0$bench_pct, net_fed_B = ep_r0$net_fed_1yr_b),
                                 save_dir = "choice_model/output/v0310/optb_eptc", tag = "eptc_perm")
el_ob_ep <- proc.time()[["elapsed"]] - t_ob
pp35_ep <- fread("results/validation_v2/v035/persistence_paths_v035_all.csv")[policy_id == "eptc_perm" & arm == "primary_rw"][order(year)]
cmp_ep <- merge(ob_ep$summary, pp35_ep[, .(year, c_offers_lost_m = offers_lost_m, c_d_insured_m = d_insured_m, c_d_esi_m = d_esi_m,
                                           c_bench_pct = bench_pct, c_net_fed_B = net_fed_b)], by = "year")
cmp_ep[, `:=`(diff_offers_lost_m = offers_lost_m - c_offers_lost_m,
              diff_d_insured_m = d_insured_m - c_d_insured_m,
              diff_d_esi_m = d_esi_m - c_d_esi_m,
              diff_net_fed_B = net_fed_B - c_net_fed_B)]
fwrite(cmp_ep, "results/validation_v2/v0310/option_b_vs_c_eptc_v0310.csv")
fwrite(ob_ep$oos_r0, "results/validation_v2/v0310/option_b_oos_r0_eptc_v0310.csv")
off_r0_35 <- sc_35[policy_id == "eptc_perm", offers_lost_m]
ep_off_pp <- 100 * abs(mean(cmp_ep$offers_lost_m) - mean(cmp_ep$c_offers_lost_m)) / off_r0_35
ep_cost_pct <- 100 * abs(mean(cmp_ep$net_fed_B) - mean(cmp_ep$c_net_fed_B)) / abs(mean(cmp_ep$c_net_fed_B))
cat(sprintf("[P2A-optB] eptc_perm Option B (%.1fs): 10-yr offer gap=%.4f pp (<=1.00), cost gap=%.4f%% (<=1.00%%), checks_pass=%s\n",
            el_ob_ep, ep_off_pp, ep_cost_pct, ob_ep$checks_pass))

# ---- 3. Full Option C in-loop eptc_perm (10 yr) + eptc_temp (reusing Yr 1-3) ---
cat("[P2A-optC] Running full Option C in-loop eptc_perm (10 yr)...\n"); flush.console()
t_ep_c <- proc.time()[["elapsed"]]
ep_c <- eo_persistence_path(bc_per, list(label = "eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")),
                            years = 10L, policy_years = Inf, outer_tol = 1e-8, verbose = FALSE)
el_ep_c <- proc.time()[["elapsed"]] - t_ep_c
cat(sprintf("[P2A-optC] eptc_perm 10-yr Option C done (%.1fs): max|cons|=%.2e, max|led_res|=%.2e\n",
            el_ep_c, max(abs(ep_c$summary$cov_cons_m)), max(abs(ep_c$summary$ledger_resid_B))))

cat("[P2A-optC] Running Option C in-loop eptc_temp (reusing Yr 1-3 via reuse_inforce)...\n"); flush.console()
t_et_c <- proc.time()[["elapsed"]]
et_c <- eo_persistence_path(bc_per, list(label = "eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")),
                            years = 10L, policy_years = 3L, outer_tol = 1e-8, verbose = FALSE, reuse_inforce = ep_c)
el_et_c <- proc.time()[["elapsed"]] - t_et_c
cat(sprintf("[P2A-optC] eptc_temp 10-yr Option C done (%.1fs): max|cons|=%.2e, max|led_res|=%.2e\n",
            el_et_c, max(abs(et_c$summary$cov_cons_m)), max(abs(et_c$summary$ledger_resid_B))))

ep_sum <- copy(ep_c$summary)[, `:=`(policy_id = "eptc_perm", arm = "primary_rw", method = "option_c_inloop")]
et_sum <- copy(et_c$summary)[, `:=`(policy_id = "eptc_temp", arm = "primary_rw", method = "option_c_inloop")]
fwrite(rbindlist(list(ep_sum, et_sum), fill = TRUE), "results/validation_v2/v0310/persistence_eptc_v0310.csv")

# ---- 4. N1 Conservation Closure: isolate Yr 3 + replay vistnes_strict_boundA & boundB ----
cat("[P2A-N1] Isolating N1 Neumaier conservation on primary_rw Yr 3 + vistnes_strict_boundA/B...\n"); flush.console()
n1_rows <- list()
check_n1_on_res <- function(res, arm_nm, pol_nm, yr_i, note = "") {
  # Compare stable_sum = TRUE vs FALSE on the EXACT SAME base and scenario evaluations
  ss <- res$state; e <- res$eval
  c_st_s <- p2_coverage(ss$S, ss$F, e, ss$chg_s, ss$chg_h, stable_sum = TRUE)
  c_st_b <- p2_coverage(bc_per$S, bc_per$F, bc_per$base_eval, ss$chg_s, ss$chg_h, stable_sum = TRUE)
  c_lg_s <- p2_coverage(ss$S, ss$F, e, ss$chg_s, ss$chg_h, stable_sum = FALSE)
  c_lg_b <- p2_coverage(bc_per$S, bc_per$F, bc_per$base_eval, ss$chg_s, ss$chg_h, stable_sum = FALSE)
  get_cons <- function(cs, cb, use_n) {
    m <- merge(cb[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL", .(group, base = millions)],
               cs[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL", .(group, scen = millions)], by = "group")
    if (use_n) neumaier_sum(m$scen - m$base) else sum(m$scen - m$base)
  }
  max_row_prob_s <- max(abs(rowSums(e$sP) - 1))
  max_row_prob_f <- max(abs(rowSums(e$fP) - 1))
  cons_lg <- get_cons(c_lg_s, c_lg_b, FALSE)
  cons_st <- get_cons(c_st_s, c_st_b, TRUE)
  data.table(arm = arm_nm, policy_id = pol_nm, year = yr_i,
             cons_legacy_m = cons_lg, cons_neumaier_m = cons_st,
             max_row_prob_err_s = max_row_prob_s, max_row_prob_err_f = max_row_prob_f,
             pass_1e12 = abs(cons_st) < 1e-12, note = note)
}

# Re-evaluate primary_rw Yr 3 with state + eval included (reusing Yr 2 P_state from ep_c!)
res_y3 <- score_policy(bc_per, list(label = "eptc_perm_y3_n1", sched_scen = sch$enhanced,
                                    offers = list(mode = "perm", P_prev = ep_c$years[[2L]]$offers$P_state,
                                                  P0_override = ep_c$years[[1L]]$offers$P0_state)),
                       include = c("state", "eval"))
n1_rows[[length(n1_rows) + 1L]] <- check_n1_on_res(res_y3, "primary_rw", "eptc_perm_and_temp", 3L,
                                                   "Yr 3 identical for perm & temp; isolates uncompensated sum vs row prob sums")

# Replay all 10 years of vistnes_strict_boundA (perm, tol 1e-4) and vistnes_strict_boundB (perm 1e-4, temp 1e-5, offer_cycle_diag=TRUE)
replay_vistnes <- function(r_vec, arm_nm, policy_years, tol_y, diag_on) {
  bc_v <- bc_per
  bc_v$prm$offer_persistence_r <- r_vec
  bc_v$prm$offer_outer_tol <- tol_y
  bc_v$prm$offer_cycle_diag <- diag_on
  P_prev <- NULL; P0_ov <- NULL; any_diag <- FALSE
  pol_nm <- if (is.finite(policy_years)) "eptc_temp" else "eptc_perm"
  cyc_out <- list()
  for (t in 1:10) {
    in_f <- t <= policy_years
    sp_t <- list(label = paste0(arm_nm, "_", pol_nm, "_y", t),
                 sched_scen = if (in_f) sch$enhanced else bc_v$sched_base,
                 offers = list(mode = "perm", P_prev = P_prev, P0_override = P0_ov))
    r_t <- score_policy(bc_v, sp_t, include = c("state", "eval"))
    P_prev <- r_t$offers$P_state
    if (is.null(P0_ov)) P0_ov <- r_t$offers$P0_state
    if (isTRUE(r_t$offers$diagnostic_only)) {
      any_diag <- TRUE
      cd <- r_t$offers$cycle_diag
      amp_net_b <- NA_real_
      if (!is.null(cd) && !is.null(cd$prev_lp) && !is.null(cd$prev_dv)) {
        fac_b <- if (!is.null(cd$prev_lp$factors)) cd$prev_lp$factors else tier_factor(cd$prev_lp$phi)
        ptc_b <- proj_ptc_full(r_t$state$S, r_t$state$F, bc_v$prm, r_t$state$V0, sp_t$sched_scen, fac_b, cd$prev_dv)
        led_b <- ledger_compute(bc_v, r_t$state, cd$prev_lp, fac_b, cd$prev_dv, sp_t$sched_scen, ptc_b)
        amp_net_b <- abs(as.numeric(r_t$ledger$net_change_B) - as.numeric(led_b$net_change_B))
      }
      if (!is.null(cd) && !is.null(cd$holders_moving) && nrow(cd$holders_moving) > 0L) {
        hm <- copy(cd$holders_moving)[, `:=`(arm = arm_nm, policy_id = pol_nm, year = t, role = "holder",
                                             outer_gap = cd$outer_gap, gap2 = cd$gap2,
                                             amp_insured_m = cd$amplitude$d_insured_m,
                                             amp_esi_m = cd$amplitude$d_esi_m, amp_phi = cd$amplitude$d_phi,
                                             amp_net_fed_B = amp_net_b)]
        cyc_out[[length(cyc_out) + 1L]] <- hm
      }
    }
    n1_rows[[length(n1_rows) + 1L]] <<- check_n1_on_res(
      r_t, arm_nm, pol_nm, t,
      sprintf("tol=%.0e outer_conv=%s diag=%s", tol_y, isTRUE(r_t$offers$outer_converged) && !any_diag, any_diag)
    )
    fwrite(rbindlist(n1_rows), "results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
  }
  if (length(cyc_out)) rbindlist(cyc_out, fill = TRUE) else NULL
}

fwrite(rbindlist(n1_rows), "results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
cat("[P2A-N1] Replaying vistnes_strict_boundA (perm, tol=1e-4)...\n"); flush.console()
tryCatch(replay_vistnes(c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0), "vistnes_strict_boundA", Inf, 1e-4, FALSE),
         error = function(e) cat("[P2A-N1] ERROR boundA:", conditionMessage(e), "\n"))
cat("[P2A-N1] Replaying vistnes_strict_boundB (perm, tol=1e-4, offer_cycle_diag=TRUE)...\n"); flush.console()
c_b_perm <- tryCatch(replay_vistnes(c(lt25 = 0.799, s25_99 = 0.799, s100_999 = 0, s1000p = 0), "vistnes_strict_boundB", Inf, 1e-4, TRUE),
                     error = function(e) { cat("[P2A-N1] ERROR boundB perm:", conditionMessage(e), "\n"); NULL })
cat("[P2A-N1] Replaying vistnes_strict_boundB (temp, tol=1e-5, offer_cycle_diag=TRUE)...\n"); flush.console()
c_b_temp <- tryCatch(replay_vistnes(c(lt25 = 0.799, s25_99 = 0.799, s100_999 = 0, s1000p = 0), "vistnes_strict_boundB", 3L, 1e-5, TRUE),
                     error = function(e) { cat("[P2A-N1] ERROR boundB temp:", conditionMessage(e), "\n"); NULL })

n1_dt <- rbindlist(n1_rows)
fwrite(n1_dt, "results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
cyc_all <- rbindlist(list(c_b_perm, c_b_temp), fill = TRUE)
if (nrow(cyc_all) > 0L) fwrite(cyc_all, "results/validation_v2/v0310/vistnes_boundB_2cycle_diag_v0310.csv")
cat(sprintf("[P2A-N1] Conservation closure: %d/%d rows PASS <1e-12 M (max legacy=%.2e, max neumaier=%.2e)\n",
            sum(n1_dt$pass_1e12), nrow(n1_dt), max(abs(n1_dt$cons_legacy_m)), max(abs(n1_dt$cons_neumaier_m))))

# ---- 5. Uniform-r curve read-off check (abraham_r_est vs saved v0.3.5) ------
r_est <- 0.9088435155
s_est <- 1 - r_est^(1:10)
W_est <- lagrange_quad_weights(ob_ep$s_nodes, s_est)
M_ep <- as.matrix(ob_ep$node_table[, .(offers_lost_m, d_insured_m, d_esi_m, net_fed_B)])
pred_est <- as.data.table(W_est %*% M_ep)
pred_est[, `:=`(year = 1:10, s = s_est, region = ifelse(s_est <= max(ob_ep$s_nodes), "in_range_y1_y7", "extrapolated_y8_y10"))]
ps35 <- fread("results/validation_v2/v035/persistence_sensitivities_v035_all.csv")[policy_id == "eptc_perm" & arm == "abraham_r_est"]
readoff_sum <- data.table(
  arm = "abraham_r_est", r = r_est,
  pred_10yr_offers_lost_m = mean(pred_est$offers_lost_m), actual_v035_offers_lost_m = ps35$avg10_offers_lost_m,
  pred_10yr_d_insured_m = mean(pred_est$d_insured_m), actual_v035_d_insured_m = ps35$avg10_d_insured_m,
  pred_10yr_d_esi_m = mean(pred_est$d_esi_m), actual_v035_d_esi_m = ps35$avg10_d_esi_m,
  pred_10yr_net_fed_B = mean(pred_est$net_fed_B), actual_v035_net_fed_B = ps35$avg10_net_fed_b,
  max_s_est = max(s_est), max_s_primary = max(ob_ep$s_nodes), n_extrap_years = sum(s_est > max(ob_ep$s_nodes))
)
fwrite(pred_est, "results/validation_v2/v0310/uniform_r_readoff_abraham_rest_years.csv")
fwrite(readoff_sum, "results/validation_v2/v0310/uniform_r_readoff_summary_v0310.csv")
cat("[P2A] ALL PHASE 2A DELIVERABLES COMPLETE.\n")
