#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_c3_gate.R
# Opus/Codex C3 Real-Data Pre-Phase-3 Gate:
#   1. Real-data E0 exact reproduction of locked v0.3 eptc_perm against
#      results/scorecard_v03/policy_scores.csv (all v0.3.5 switches OFF).
#   2. Real-data mbi_stable_sum = FALSE vs TRUE hygiene comparison on solved
#      v0.3 MBI state (max coverage diff, max ledger diff, conservation residual).
#   3. Real-data Opus B4 parity check: inert mbi_offer_dv() vs eo_offer_response()
#      on full CPS base_cal across E0, E1, E2, and E4 (max diff < 1e-12).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

dir.create(file.path(root, "results/validation_v2/v035"), recursive = TRUE, showWarnings = FALSE)
sch <- applicable_pct_schedules()
prm_v03 <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"))
bf <- cm_base_file(root, prm_v03$base_file)
p_master <- readRDS(bf)

cat("[C3] Calibrating Core v0.3 baseline...\n")
t0 <- proc.time()[["elapsed"]]
bc <- calibrate_baseline(copy(p_master), prm_v03, sch$current_law_2026)
bc$p_file <- bf
cat(sprintf("[C3] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t0, bc$R0))

gate_rows <- list()

# ---- 1. Real-data E0 exact reproduction on eptc_perm ----
cat("[C3-1] Scoring E0 eptc_perm vs locked results/scorecard_v03/policy_scores.csv...\n")
res_e0 <- score_policy(bc, list(
  label = "E0 ePTC perm check",
  sched_scen = sch$enhanced,
  offers = list(mode = "perm")
))
ref_csv <- fread(file.path(root, "results/scorecard_v03/policy_scores.csv"))[policy_id == "eptc_perm"]
cov_e0 <- res_e0$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
get_c <- function(g) cov_e0[group == g, change]
cy <- res_e0$ledger$cy
get_cy <- function(pat) cy$change_B[grep(pat, cy$line, ignore.case = TRUE)[1]]
sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(cy$change_B[i]) else 0 }

e0_checks <- c(
  d_insured_m = abs((-get_c("UN")) - ref_csv$d_insured_m),
  d_mkt_m     = abs(get_c("MKT") - ref_csv$d_mkt_m),
  d_esi_m     = abs(get_c("ESI") - ref_csv$d_esi_m),
  d_mcd_m     = abs(get_c("MCD") - ref_csv$d_mcd_m),
  d_off_m     = abs(get_c("OFF") - ref_csv$d_off_m),
  bench_pct   = abs(res_e0$premiums$bench_pct - ref_csv$bench_pct),
  ptc_gross_b = abs(get_cy("^PTC gross") - ref_csv$ptc_gross_b),
  mcd_fed_b   = abs(res_e0$ledger$medicaid$change_B - ref_csv$mcd_fed_b),
  esi_excl_b  = abs((-res_e0$ledger$esi$revenue_gain_B) - ref_csv$esi_excl_b),
  bhp_1332_b  = abs(sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy") - ref_csv$bhp_1332_b),
  net_fed_b   = abs(get_cy("^Net federal cost") - ref_csv$net_fed_1yr_b),
  offers_lost = abs(res_e0$offers$offers_lost_m - ref_csv$offers_lost_m)
)
max_e0 <- max(e0_checks)
cat(sprintf("[C3-1] E0 eptc_perm max abs diff vs locked v0.3 CSV: %.3e\n", max_e0))
print(e0_checks)
stopifnot(max_e0 < 1e-11)
gate_rows[[length(gate_rows) + 1L]] <- data.table(
  check = "C3_1_E0_eptc_perm_vs_v03_csv",
  metric = "max_abs_diff",
  value = max_e0,
  threshold = 1e-11,
  pass = max_e0 < 1e-11
)

# ---- 2. Real-data mbi_stable_sum FALSE vs TRUE hygiene check ----
cat("[C3-2] Checking mbi_stable_sum FALSE vs TRUE on real data at locked v0.3 MBI solution...\n")
mbi_v03 <- readRDS(file.path(root, "choice_model/output/scorecard_v03/medicare_buyin_L.rds"))
fac_mbi <- mbi_v03$sol_factors
P_mbi   <- mbi_v03$P_mbi

prm_mbi_off <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"),
                                     mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0,
                                     mbi_stable_sum = FALSE)
B_off <- mbi_setup(bc, prm_mbi_off, sch$current_law_2026, root = root, offers = "perm")
ref_off <- mbi_reference(B_off)
od_mbi <- mbi_offer_dv(B_off, fac_mbi, P_mbi, active = TRUE)
e_off <- mbi_eval(B_off, fac_mbi, P_mbi, active = TRUE, dv = od_mbi$dv)
e_off$offers <- list(dv = od_mbi$dv)
led_off <- mbi_ledger(B_off, e_off, ref_off)

# Switch ONLY mbi_stable_sum = TRUE on the exact same B, fac, P_mbi, dv
B_on <- B_off
B_on$prm$mbi_stable_sum <- TRUE
ref_on <- mbi_eval(B_on, ref_off$factors, 0, active = FALSE, dv = B_on$offers$dv0)
ref_on$factors <- ref_off$factors; ref_on$phi_std <- ref_off$phi_std; ref_on$csr_load <- ref_off$csr_load
e_on <- mbi_eval(B_on, fac_mbi, P_mbi, active = TRUE, dv = od_mbi$dv)
e_on$offers <- list(dv = od_mbi$dv)
led_on <- mbi_ledger(B_on, e_on, ref_on)

cons_off <- sum(led_off$coverage$change_total)
cons_on  <- sum(led_on$coverage$change_total)
max_cov_diff <- max(abs(led_on$coverage$change_total - led_off$coverage$change_total))
max_led_diff <- max(abs(c(
  led_on$ptc$change_B - led_off$ptc$change_B,
  led_on$medicaid_change_B - led_off$medicaid_change_B,
  led_on$esi$revenue_gain_B - led_off$esi$revenue_gain_B,
  led_on$mbi$net_federal_B - led_off$mbi$net_federal_B,
  led_on$net_federal_B - led_off$net_federal_B
)))
cat(sprintf("[C3-2] MBI conservation residual: FALSE = %+.3e M, TRUE = %+.3e M\n", cons_off, cons_on))
cat(sprintf("[C3-2] MBI TRUE vs FALSE max coverage diff = %.3e M, max ledger diff = %.3e B\n", max_cov_diff, max_led_diff))
stopifnot(abs(cons_on) < 1e-12, max_cov_diff < 1e-11, max_led_diff < 1e-11)
gate_rows[[length(gate_rows) + 1L]] <- data.table(check = "C3_2_mbi_cons_legacy_FALSE", metric = "abs_cons_m", value = abs(cons_off), threshold = NA_real_, pass = TRUE)
gate_rows[[length(gate_rows) + 1L]] <- data.table(check = "C3_2_mbi_cons_stable_TRUE",  metric = "abs_cons_m", value = abs(cons_on),  threshold = 1e-12, pass = abs(cons_on) < 1e-12)
gate_rows[[length(gate_rows) + 1L]] <- data.table(check = "C3_2_mbi_stable_vs_legacy_cov", metric = "max_abs_diff_m", value = max_cov_diff, threshold = 1e-11, pass = max_cov_diff < 1e-11)
gate_rows[[length(gate_rows) + 1L]] <- data.table(check = "C3_2_mbi_stable_vs_legacy_led", metric = "max_abs_diff_b", value = max_led_diff, threshold = 1e-11, pass = max_led_diff < 1e-11)

# ---- 3. Real-data Opus B4 parity: inert mbi_offer_dv() vs eo_offer_response() on base_cal ----
cat("[C3-3] Real-data Opus B4 check: inert mbi_offer_dv() vs eo_offer_response() across E0, E1, E2, E4...\n")
# Reuse already-built B_off$offers$gain and B_off$offers$wb / wb_nh; evaluate at nontrivial fac
fac_test <- c(B = 0.94, S = 0.95, G = 0.97)
firms <- B_off$offers$firms
h_base <- B_off$offers$h
gain_base <- B_off$offers$gain
ord <- B_off$offers$ord

# Compute EO WTP once at fac_test (buy-in inert, same sched_base = current_law_2026)
w_s_eo <- eo_wtp(bc$S, bc$F, bc$V0, bc$prm, sch$current_law_2026, fac_test)
ws_eo <- c(w_s_eo$s[h_base[src == "s", row]], w_s_eo$f1[h_base[src == "f1", row]], w_s_eo$f2[h_base[src == "f2", row]])
dW_eo <- numeric(nrow(h_base)); dW_eo[ord] <- ws_eo - B_off$offers$wb
w1_eo <- eo_wtp(gain_base$S, gain_base$F, gain_base$V0, bc$prm, sch$current_law_2026, fac_test, targets = gain_base$nh)
dWn_eo <- ifelse(gain_base$nh$src == "s", w1_eo$s[gain_base$nh$row],
                 ifelse(gain_base$nh$src == "f1", w1_eo$f1[gain_base$nh$row], w1_eo$f2[gain_base$nh$row])) - B_off$offers$wb_nh

# Pre-build nontrivial P_prev for E4 test
key_h <- eo_row_key(h_base)
nh_with_p0 <- copy(gain_base$nh)
nh_with_p0[, P0 := h_base$P0[match(cell, h_base$cell)]]
nh_with_p0[is.na(P0), P0 := stats::weighted.mean(h_base$P0, h_base$wgt)]
nh_with_p0 <- eo_firm_rates(nh_with_p0, firms)
key_nh <- eo_row_key(nh_with_p0)
P_prev_e4 <- list(
  h  = setNames(pmax(0.01, h_base$P0 - 0.02), key_h),
  nh = setNames(pmin(0.99, nh_with_p0$P0 + 0.01), key_nh)
)

regimes <- list(
  E0 = list(ov = list(), P_prev = NULL),
  E1 = list(ov = list(offer_nonworker_freeze = TRUE), P_prev = NULL),
  E2 = list(ov = list(offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0"), P_prev = NULL),
  E4 = list(ov = list(offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                      offer_persistence_r = 0.9339877846), P_prev = P_prev_e4)
)

for (nm in names(regimes)) {
  rg <- regimes[[nm]]
  prm_r <- bc$prm
  for (k in names(rg$ov)) prm_r[[k]] <- rg$ov[[k]]
  B_r <- B_off
  B_r$base_cal <- bc; B_r$base_cal$prm <- prm_r
  for (k in names(rg$ov)) B_r$prm[[k]] <- rg$ov[[k]]
  od_r <- mbi_offer_dv(B_r, fac_test, P_mbi = 0, active = FALSE, P_prev = rg$P_prev)
  resp_eo <- eo_offer_response(h_base, gain_base$nh, dW_eo, dWn_eo, firms = firms, prm = prm_r,
                               kappa = B_off$offers$kappa, P_prev = rg$P_prev)
  diff_d  <- max(abs(od_r$holders$d - resp_eo$holders$d))
  diff_g  <- max(abs(od_r$gainers$g - resp_eo$gainers$g))
  diff_ph <- max(abs(od_r$holders$P_eff - resp_eo$holders$P_eff))
  diff_pg <- max(abs(od_r$gainers$P_eff - resp_eo$gainers$P_eff))
  mx <- max(diff_d, diff_g, diff_ph, diff_pg)
  cat(sprintf("  [C3-3 %s] max diff inert mbi_offer_dv vs eo_offer_response = %.3e (d=%.2e, g=%.2e, Ph=%.2e, Pg=%.2e)\n",
              nm, mx, diff_d, diff_g, diff_ph, diff_pg))
  stopifnot(mx < 1e-12)
  gate_rows[[length(gate_rows) + 1L]] <- data.table(
    check = paste0("C3_3_B4_realdata_", nm),
    metric = "max_abs_diff",
    value = mx,
    threshold = 1e-12,
    pass = mx < 1e-12
  )
}

out <- rbindlist(gate_rows)
out_path <- file.path(root, "results/validation_v2/v035/c3_gate_summary.csv")
fwrite(out, out_path)
cat(sprintf("\n[C3] ALL REAL-DATA GATE CHECKS PASSED. Wrote %s\n", out_path))
