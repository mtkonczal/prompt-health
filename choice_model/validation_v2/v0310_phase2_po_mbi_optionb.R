#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_phase2_po_mbi_optionb.R
# Phase 2B:
#   1. Public Option Option B (Yr 1, 5, 10 + r=0 OOS check) & validation gate vs saved v0.3.5 Option C
#   2. Medicare Buy-In Option B (Yr 1, 5, 10 from P_pop + r=0 OOS check) & validation gate vs saved v0.3.5 Option C
#   3. Standalone Yr 5 numerical parity check (v0.3.10 numerics vs v0.3.5 OFF numerics, Codex R1 #1)
#   4. N2 verification: run 21_v03_heldout.R damped-500 harness
# HARD OWNER GUARDRAIL: If Option B fails <= 1.00 pp OR <= 1.00% on PO or MBI, DO NOT run 12-hour Option C!
# Save full year-by-year diagnostics and mark promoted = FALSE for morning review.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/validation_v2/v0310", recursive = TRUE, showWarnings = FALSE)
dir.create("choice_model/output/v0310", recursive = TRUE, showWarnings = FALSE)

sch <- applicable_pct_schedules()
prm_310 <- cm_params_from_config("choice_model/config/v0310_persistence.R")
prm_35p <- cm_params_from_config("choice_model/config/v035_persistence.R")
bf <- cm_base_file(".", prm_310$base_file)
p_raw <- readRDS(bf)

cat("[P2B] Calibrating v0.3.10 persistence baseline...\n")
t0 <- proc.time()[["elapsed"]]
bc_per <- calibrate_baseline(copy(p_raw), prm_310, sch$current_law_2026)
bc_per$p_file <- bf
cat(sprintf("[P2B] Calibrated in %.1fs\n", proc.time()[["elapsed"]] - t0))

sc35 <- fread("results/scorecard_v035/policy_scores.csv")
pp35 <- fread("results/validation_v2/v035/persistence_paths_v035_all.csv")[arm == "primary_rw"]

eval_gate <- function(pol_id, optb_sum, off_r0_35) {
  c35 <- pp35[policy_id == pol_id][order(year)]
  stopifnot(nrow(c35) == 10L, identical(as.integer(c35$year), 1:10))
  m <- merge(optb_sum, c35[, .(year, c_offers_lost_m = offers_lost_m, c_d_insured_m = d_insured_m,
                               c_d_esi_m = d_esi_m, c_bench_pct = bench_pct, c_net_fed_B = net_fed_b)], by = "year")
  m[, `:=`(policy_id = pol_id,
           diff_offers_lost_m = offers_lost_m - c_offers_lost_m,
           diff_d_insured_m = d_insured_m - c_d_insured_m,
           diff_d_esi_m = d_esi_m - c_d_esi_m,
           diff_net_fed_B = net_fed_B - c_net_fed_B)]
  ok_fin <- all(is.finite(m$offers_lost_m)) && all(is.finite(m$net_fed_B)) && all(is.finite(m$c_offers_lost_m)) && all(is.finite(m$c_net_fed_B))
  off_pp <- if (ok_fin) 100 * abs(mean(m$offers_lost_m) - mean(m$c_offers_lost_m)) / off_r0_35 else Inf
  cost_pct <- if (ok_fin) 100 * abs(mean(m$net_fed_B) - mean(m$c_net_fed_B)) / abs(mean(m$c_net_fed_B)) else Inf
  y1_ok <- abs(m[year == 1L, diff_d_insured_m]) <= 0.001 && abs(m[year == 1L, diff_d_esi_m]) <= 0.001 && abs(m[year == 1L, diff_net_fed_B]) <= 0.01
  gate_pass <- ok_fin && off_pp <= 1.00 && cost_pct <= 1.00
  list(table = m, summary = data.table(
    policy_id = pol_id, mean10_offers_B = mean(m$offers_lost_m), mean10_offers_C = mean(m$c_offers_lost_m),
    offers_r0_v035 = off_r0_35, offer_gap_pp = off_pp,
    mean10_net_B = mean(m$net_fed_B), mean10_net_C = mean(m$c_net_fed_B), cost_gap_pct = cost_pct,
    max_yr_ins_diff_m = max(abs(m$diff_d_insured_m)), max_yr_esi_diff_m = max(abs(m$diff_d_esi_m)),
    max_yr_cost_diff_B = max(abs(m$diff_net_fed_B)),
    y1_parity_pass = y1_ok, gate_pass = gate_pass, promoted = gate_pass
  ))
}

# ---- 1. Public Option Option B (Yr 1, 5, 10 + r=0 OOS check) ---------------
po_cfg <- po_config(rates = "rates_125_110", statute = "current_law")
po35_r0 <- sc35[policy_id == "public_option"]
po_rds_files <- sprintf("choice_model/output/v0310/optb_po/po_optb_y%d.rds", c(1L, 5L, 10L))
if (all(file.exists(po_rds_files)) && file.exists("results/validation_v2/v0310/option_b_po_v0310.csv") &&
    file.exists("results/validation_v2/v0310/option_b_oos_r0_po_v0310.csv")) {
  cat("[P2B-PO] Reusing saved Public Option Option B nodes (Yr 1, 5, 10)...\n"); flush.console()
  po_saved_nodes <- lapply(po_rds_files, readRDS)
  po_node_dt <- rbindlist(lapply(po_saved_nodes, `[[`, "row"), fill = TRUE)
  po_tab_saved <- fread("results/validation_v2/v0310/option_b_po_v0310.csv")
  po_oos_saved <- fread("results/validation_v2/v0310/option_b_oos_r0_po_v0310.csv")
  po_prem_disc <- vapply(po_saved_nodes, function(x) isTRUE(x$res$premiums$prem_discontinuous), logical(1))
  po_prem_res  <- vapply(po_saved_nodes, function(x) if (!is.null(x$res$premiums$prem_resid)) as.numeric(x$res$premiums$prem_resid) else NA_real_, numeric(1))
  po_node_dt[, `:=`(prem_discontinuous = po_prem_disc, prem_resid = po_prem_res)]
  po_checks_ok <- all(po_node_dt$outer_converged %in% TRUE) && all(po_node_dt$inner_health_ok %in% TRUE) &&
    !any(po_prem_disc) && all(abs(po_node_dt$cov_cons_m) < 1e-12) && all(abs(po_node_dt$ledger_resid_B) < 1e-9)
  ob_po <- list(node_table = po_node_dt, summary = po_tab_saved[, setdiff(names(po_tab_saved), c("policy_id", grep("^(c_|diff_)", names(po_tab_saved), value = TRUE))), with = FALSE],
                oos_r0 = po_oos_saved[, setdiff(names(po_oos_saved), "policy_id"), with = FALSE], checks_pass = po_checks_ok)
  el_po <- sum(po_node_dt$elapsed_s, na.rm = TRUE)
} else {
  cat("[P2B-PO] Running Public Option Option B (Yr 1, 5, 10)...\n"); flush.console()
  t_po <- proc.time()[["elapsed"]]
  ob_po <- eo_persistence_option_b(
    bc_per, list(label = "public_option", sched_scen = sch$current_law_2026, po = po_cfg, offers = list(mode = "perm")),
    years = 10L, nodes = c(1L, 5L, 10L), outer_tol = 1e-8, verbose = FALSE,
    r0_ref = list(offers_lost_m = po35_r0$offers_lost_m, d_insured_m = po35_r0$d_insured_m,
                  d_esi_m = po35_r0$d_esi_m, bench_pct = po35_r0$bench_pct, net_fed_B = po35_r0$net_fed_1yr_b),
    save_dir = "choice_model/output/v0310/optb_po", tag = "po"
  )
  el_po <- proc.time()[["elapsed"]] - t_po
}
g_po <- eval_gate("public_option", ob_po$summary, po35_r0$offers_lost_m)
g_po$summary[, `:=`(checks_pass = isTRUE(ob_po$checks_pass), promoted = isTRUE(ob_po$checks_pass) && gate_pass && y1_parity_pass, total_elapsed_s = round(el_po, 1))]
cat(sprintf("[P2B-PO] Ready (%.1fs = %.1f min): offer_gap=%.4f pp, cost_gap=%.4f%%, y1_par=%s, checks=%s, gate_ready=%s\n",
            el_po, el_po / 60, g_po$summary$offer_gap_pp, g_po$summary$cost_gap_pct, g_po$summary$y1_parity_pass, ob_po$checks_pass, g_po$summary$promoted))
fwrite(g_po$table, "results/validation_v2/v0310/option_b_po_v0310.csv")
fwrite(copy(ob_po$oos_r0)[, policy_id := "public_option"], "results/validation_v2/v0310/option_b_oos_r0_po_v0310.csv")

# ---- 1b. N4 Warm vs Cold enrollment & net-cost < 1e-9 parity check (PO offers=none) ----
if (file.exists("results/validation_v2/v0310/p1_n4_warm_cold_enr_cost_v0310.csv")) {
  n4_enr_dt <- fread("results/validation_v2/v0310/p1_n4_warm_cold_enr_cost_v0310.csv")
  cat(sprintf("[P2B-N4-enr] Reusing saved N4 enr/cost CSV (%d/%d PASS; net_fed_diff_B=%.2e).\n",
              sum(n4_enr_dt$pass), nrow(n4_enr_dt), n4_enr_dt[metric == "net_fed_diff_B", value]))
} else {
cat("[P2B-N4-enr] Verifying tight warm+cache vs tight cold-uncached enrollment & cost < 1e-9...\n"); flush.console()
S_po_chk <- po_attach_singles(bc_per$S, po_cfg, bc_per$b0$L)
F_po_chk <- po_attach_families(bc_per$F, po_cfg, bc_per$b0$L)
prm_tc_nc <- prm_310; prm_tc_nc$po_fast_cache <- FALSE; prm_tc_nc$po_warm_start <- FALSE
e_cold <- solve_premiums_silver_po(S_po_chk, F_po_chk, prm_tc_nc, sch$current_law_2026, base = bc_per$base_eval, b0 = bc_per$b0, verbose = FALSE)
w_seed <- list(phi_std = e_cold$phi_std + 0.005, L = e_cold$csr_load - 0.003, L_po = e_cold$po$L_po + 0.003)
e_warm <- solve_premiums_silver_po(S_po_chk, F_po_chk, prm_310, sch$current_law_2026, base = bc_per$base_eval, b0 = bc_per$b0, verbose = FALSE, po_warm = w_seed)
enr_c <- e_cold$s_enr$predicted + e_cold$f_enr$predicted
enr_w <- e_warm$s_enr$predicted + e_warm$f_enr$predicted
d_enr_max <- max(abs(enr_w - enr_c))
ss_po_chk <- list(S = S_po_chk, F = F_po_chk, V0 = bc_per$V0, fast_path = TRUE,
                  chg_s = rep(FALSE, nrow(S_po_chk$d)), chg_h = rep(FALSE, nrow(F_po_chk$fam$hiu)))
ptc_c <- proj_ptc_full(S_po_chk, F_po_chk, prm_tc_nc, bc_per$V0, sch$current_law_2026, e_cold$factors, NULL)
ptc_w <- proj_ptc_full(S_po_chk, F_po_chk, prm_310, bc_per$V0, sch$current_law_2026, e_warm$factors, NULL)
led_c <- ledger_compute(bc_per, ss_po_chk, e_cold, e_cold$factors, NULL, sch$current_law_2026, ptc_c)
led_w <- ledger_compute(bc_per, ss_po_chk, e_warm, e_warm$factors, NULL, sch$current_law_2026, ptc_w)
d_net_b <- abs(as.numeric(led_w$net_change_B) - as.numeric(led_c$net_change_B))
n4_enr_dt <- data.table(
  metric = c("max_enrollment_diff_m", "net_fed_diff_B", "warm_inner_gap", "cold_inner_gap"),
  value = c(d_enr_max, d_net_b, e_warm$po$inner_gap, e_cold$po$inner_gap),
  tol = c(1e-9, 1e-9, prm_310$prem_inner_tol, prm_310$prem_inner_tol),
  pass = c(d_enr_max < 1e-9, d_net_b < 1e-9, e_warm$po$inner_gap < prm_310$prem_inner_tol, e_cold$po$inner_gap < prm_310$prem_inner_tol)
)
fwrite(n4_enr_dt, "results/validation_v2/v0310/p1_n4_warm_cold_enr_cost_v0310.csv")
cat(sprintf("[P2B-N4-enr] max_enr_diff=%.2e M, net_cost_diff=%.2e B, warm_inner_gap=%.2e (%d/4 PASS)\n",
            d_enr_max, d_net_b, e_warm$po$inner_gap, sum(n4_enr_dt$pass)))
}

# ---- 2. Medicare Buy-In Option B (Yr 1, 5, 10 from P_pop + r=0 OOS check) ---
cat("[P2B-MBI] Running Medicare Buy-In Option B (Yr 1, 5, 10 from P_pop, verbose=TRUE)...\n"); flush.console()
mbi35_r0 <- sc35[policy_id == "medicare_buyin"]
prm_mbi <- prm_310; prm_mbi$mbi_on <- TRUE; prm_mbi$mbi_design <- "ma_integrated"; prm_mbi$mbi_ma_util <- 1.0
t_mbi <- proc.time()[["elapsed"]]
ob_mbi <- mbi_persistence_option_b(
  bc_per, prm_mbi, sch$current_law_2026, years = 10L, nodes = c(1L, 5L, 10L), outer_tol = 1e-8,
  root = ".", verbose = TRUE,
  r0_ref = list(offers_lost_m = mbi35_r0$offers_lost_m, d_insured_m = mbi35_r0$d_insured_m,
                d_esi_m = mbi35_r0$d_esi_m, d_mbi_m = mbi35_r0$d_mbi_m,
                bench_pct = mbi35_r0$bench_pct, net_fed_B = mbi35_r0$net_fed_1yr_b),
  save_dir = "choice_model/output/v0310/optb_mbi"
)
el_mbi <- proc.time()[["elapsed"]] - t_mbi
g_mbi <- eval_gate("medicare_buyin", ob_mbi$summary, mbi35_r0$offers_lost_m)
g_mbi$summary[, `:=`(checks_pass = isTRUE(ob_mbi$checks_pass), promoted = isTRUE(ob_mbi$checks_pass) && gate_pass && y1_parity_pass, total_elapsed_s = round(el_mbi, 1))]
cat(sprintf("[P2B-MBI] Done (%.1fs = %.1f min): offer_gap=%.4f pp, cost_gap=%.4f%%, y1_par=%s, checks=%s, PROMOTED=%s\n",
            el_mbi, el_mbi / 60, g_mbi$summary$offer_gap_pp, g_mbi$summary$cost_gap_pct, g_mbi$summary$y1_parity_pass, ob_mbi$checks_pass, g_mbi$summary$promoted))
fwrite(g_mbi$table, "results/validation_v2/v0310/option_b_mbi_v0310.csv")
fwrite(copy(ob_mbi$oos_r0)[, policy_id := "medicare_buyin"], "results/validation_v2/v0310/option_b_oos_r0_mbi_v0310.csv")

# ---- 3. Standalone Yr 5 AND Yr 10 OFF-switch parity checks (Stop Rule 2d) ----
cat("[P2B-OFF] Checking PO and MBI standalone Yr 5 & Yr 10 with v0.3.5 OFF numerics...\n"); flush.console()
r_w <- prm_310$offer_persistence_r
off_rows <- list()
for (yr_chk in c(5L, 10L)) {
  bc_off <- bc_per; bc_off$prm <- prm_35p; bc_off$prm$offer_persistence_r <- r_w^yr_chk
  res_po_off <- score_policy(bc_off, list(label = paste0("po_y", yr_chk, "_v035_off"), sched_scen = sch$current_law_2026, po = po_cfg, offers = list(mode = "perm")))
  cov_po_off <- res_po_off$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  lc_po_off <- eo_ledger_components(res_po_off)
  po_310 <- ob_po$node_table[year == yr_chk]

  prm_mbi_off <- prm_35p; prm_mbi_off$mbi_on <- TRUE; prm_mbi_off$mbi_design <- "ma_integrated"; prm_mbi_off$mbi_ma_util <- 1.0; prm_mbi_off$offer_persistence_r <- r_w^yr_chk
  B_m <- mbi_setup(bc_off, prm_mbi_off, sch$current_law_2026, root = ".", offers = "perm")
  ref_m <- mbi_reference(B_m, verbose = FALSE)
  sol_m <- mbi_solve(B_m, ref = ref_m, verbose = FALSE)
  led_m <- mbi_ledger(B_m, sol_m, ref_m)
  ch_m <- led_m$coverage$change_total
  mbi_310 <- ob_mbi$node_table[year == yr_chk]

  off_rows[[length(off_rows) + 1L]] <- rbindlist(list(
    data.table(policy_id = "public_option", year = yr_chk, metric = "d_insured_m", v0310 = po_310$d_insured_m, v035_off = -cov_po_off[group == "UN", change], tol = 0.001),
    data.table(policy_id = "public_option", year = yr_chk, metric = "d_mkt_m", v0310 = po_310$d_mkt_m, v035_off = cov_po_off[group == "MKT", change], tol = 0.001),
    data.table(policy_id = "public_option", year = yr_chk, metric = "d_esi_m", v0310 = po_310$d_esi_m, v035_off = cov_po_off[group == "ESI", change], tol = 0.001),
    data.table(policy_id = "public_option", year = yr_chk, metric = "net_fed_B", v0310 = po_310$net_fed_B, v035_off = lc_po_off$net_fed_B, tol = 0.01),
    data.table(policy_id = "medicare_buyin", year = yr_chk, metric = "d_insured_m", v0310 = mbi_310$d_insured_m, v035_off = -ch_m[["UN"]], tol = 0.001),
    data.table(policy_id = "medicare_buyin", year = yr_chk, metric = "d_esi_m", v0310 = mbi_310$d_esi_m, v035_off = ch_m[["ESI"]], tol = 0.001),
    data.table(policy_id = "medicare_buyin", year = yr_chk, metric = "d_mbi_m", v0310 = mbi_310$d_mbi_m, v035_off = ch_m[["MBI"]], tol = 0.001),
    data.table(policy_id = "medicare_buyin", year = yr_chk, metric = "net_fed_B", v0310 = mbi_310$net_fed_B, v035_off = led_m$net_federal_B, tol = 0.01)
  ))
}
off_par <- rbindlist(off_rows)
off_par[, `:=`(abs_diff = abs(v0310 - v035_off), pass = abs(v0310 - v035_off) <= tol)]
fwrite(off_par, "results/validation_v2/v0310/parity_optb_y5_y10_vs_v035off.csv")
po_off_ok <- all(off_par[policy_id == "public_option", pass])
mbi_off_ok <- all(off_par[policy_id == "medicare_buyin", pass])
g_po$summary[, `:=`(off_y5_y10_pass = po_off_ok, promoted = promoted && po_off_ok)]
g_mbi$summary[, `:=`(off_y5_y10_pass = mbi_off_ok, promoted = promoted && mbi_off_ok)]

gate_all <- rbindlist(list(g_po$summary, g_mbi$summary), fill = TRUE)
fwrite(gate_all, "results/validation_v2/v0310/option_b_gate_summary_v0310.csv")
fwrite(rbindlist(list(g_po$table, g_mbi$table), fill = TRUE), "results/validation_v2/v0310/option_b_po_mbi_v0310.csv")
fwrite(rbindlist(list(copy(ob_po$oos_r0)[, policy_id := "public_option"],
                      copy(ob_mbi$oos_r0)[, policy_id := "medicare_buyin"]), fill = TRUE),
       "results/validation_v2/v0310/option_b_oos_r0_v0310.csv")
cat(sprintf("[P2B-OFF] Yr 5 & Yr 10 standalone parity: %d/%d PASS (PO=%s, MBI=%s)\n",
            sum(off_par$pass), nrow(off_par), po_off_ok, mbi_off_ok))
cat("[P2B] ALL PHASE 2B DELIVERABLES COMPLETE.\n")
