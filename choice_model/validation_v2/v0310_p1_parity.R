#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_p1_parity.R
# Round 2 P1 Real-Data Numerical Parity Gate (Opus P1 + Codex #2):
#   (i)   PO fixed-(phi, L, L_po) cache ON vs OFF with offer drops active:
#         assert max abs diff < 1e-12 on sP, fP, wpri, wpub, claims, prem1, L, L_po
#   (ii)  PO offers = none: cold uncached (v0.3.5 tol) vs tight-tol cold uncached
#         vs tight-tol cold cached vs tight-tol warm+cached; record speedup & diffs
#   (iii) eptc_perm r=0: v0.3.10 numerics vs saved v0.3.5 static scorecard
#   (iv)  PO Yr 1 (r_w): warm+cache tight tol vs saved v0.3.5 primary_rw Yr 1
#         (Option B Yr 1 == Option C Yr 1 identically)
# Writes: results/validation_v2/v0310/p1_parity_v0310.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/validation_v2/v0310", recursive = TRUE, showWarnings = FALSE)
dir.create("choice_model/output/v0310", recursive = TRUE, showWarnings = FALSE)

sch <- applicable_pct_schedules()
prm_35 <- cm_params_from_config("choice_model/config/v035_literature.R")
prm_310 <- cm_params_from_config("choice_model/config/v0310_literature.R")
bf <- cm_base_file(".", prm_310$base_file)
p_raw <- readRDS(bf)

cat("[P1] Calibrating base (v0.3.10 config; behavior identical to v0.3.5)...\n")
t0 <- proc.time()[["elapsed"]]
bc <- calibrate_baseline(copy(p_raw), prm_310, sch$current_law_2026)
bc$p_file <- bf
cat(sprintf("[P1] Base calibrated in %.1fs\n", proc.time()[["elapsed"]] - t0))

rows <- list()
add_row <- function(test_id, metric, val_a, val_b, diff, tol, pass, elapsed_a_s = NA_real_, elapsed_b_s = NA_real_, note = "") {
  rows[[length(rows) + 1L]] <<- data.table(
    test_id = test_id, metric = metric, val_a = val_a, val_b = val_b,
    abs_diff = diff, tol = tol, pass = isTRUE(pass),
    elapsed_a_s = elapsed_a_s, elapsed_b_s = elapsed_b_s, note = note
  )
}

# ---- (i) Fixed-(phi, L, L_po) PO cache ON vs OFF with real offer drops ------
cat("[P1-i] Fixed-(phi, L, L_po) PO cache ON vs OFF with real offer drops...\n")
po_cfg <- po_config(rates = "rates_125_110", statute = "current_law")
S_po <- po_attach_singles(bc$S, po_cfg, bc$b0$L)
F_po <- po_attach_families(bc$F, po_cfg, bc$b0$L)
V0_po <- eo_setup(S_po, F_po, prm_310)
# Non-trivial offer drop vectors across singles and both family slots
set.seed(20261221L)
dv_test <- list(
  ds = ifelse(S_po$d$elig_esi %in% TRUE, runif(nrow(S_po$d), 0, 0.15), 0),
  d1 = ifelse(F_po$fam$hiu$offer1 %in% TRUE, runif(nrow(F_po$fam$hiu), 0, 0.15), 0),
  d2 = ifelse(F_po$fam$hiu$offer2 %in% TRUE, runif(nrow(F_po$fam$hiu), 0, 0.15), 0)
)
phi_test <- c(B = 0.92, S = 0.90, G = 0.92); attr(phi_test, "L_po") <- 0.18
prm_off <- prm_310; prm_off$po_fast_cache <- FALSE; prm_off$po_warm_start <- FALSE
t_off <- proc.time()[["elapsed"]]
e_off <- po_eval_mix(S_po, F_po, prm_off, sch$current_law_2026, phi_test, 0.18, V0 = V0_po, dv = dv_test)
cp_off <- silver_components_po(S_po, F_po, e_off)
el_off <- proc.time()[["elapsed"]] - t_off

# Activate solve-local cache manually for two consecutive evaluations (first populates, second hits cache)
cache <- new.env(parent = emptyenv())
cache$s_std <- cm_claims(S_po$sg, S_po$mom, list(csr = rep("S", nrow(S_po$d))))
cache$f_std <- fm_claims(F_po$fam, F_po$ca, list(csr = rep("S", nrow(F_po$fam$hiu)),
                                                 csr_sm = list(rep("S", nrow(F_po$fam$hiu)), rep("S", nrow(F_po$fam$hiu)))))
.po_active_cache$env <- cache
t_on1 <- proc.time()[["elapsed"]]
e_on1 <- po_eval_mix(S_po, F_po, prm_310, sch$current_law_2026, phi_test, 0.18, V0 = V0_po, dv = dv_test)
el_on1 <- proc.time()[["elapsed"]] - t_on1
t_on2 <- proc.time()[["elapsed"]]
e_on2 <- po_eval_mix(S_po, F_po, prm_310, sch$current_law_2026, phi_test, 0.18, V0 = V0_po, dv = dv_test)
cp_on2 <- silver_components_po(S_po, F_po, e_on2, cache = cache)
el_on2 <- proc.time()[["elapsed"]] - t_on2
.po_active_cache$env <- NULL

chk_i <- list(
  sP = max(abs(e_on2$sP - e_off$sP)),
  fP = max(abs(e_on2$fP - e_off$fP)),
  wpri = max(abs(e_on2$po$wpri - e_off$po$wpri)),
  wpub = max(abs(e_on2$po$wpub - e_off$po$wpub)),
  fwpri = max(abs(e_on2$po$fwpri - e_off$po$fwpri)),
  fwpub = max(abs(e_on2$po$fwpub - e_off$po$fwpub)),
  claims = abs(e_on2$claims - e_off$claims),
  prem1 = abs(e_on2$prem1 - e_off$prem1),
  L = abs(cp_on2$L - cp_off$L),
  L_po = abs(cp_on2$L_po - cp_off$L_po),
  Rstd = abs(cp_on2$Rstd - cp_off$Rstd)
)
for (nm in names(chk_i)) {
  add_row("P1_i_fixed_phi_cache", nm, NA_real_, NA_real_, chk_i[[nm]], 1e-12, chk_i[[nm]] < 1e-12,
          el_off, el_on2, sprintf("hit_speedup=%.2fx (first=%.2fs, hit=%.2fs vs off=%.2fs)", el_off / el_on2, el_on1, el_on2, el_off))
}
cat(sprintf("[P1-i] Fixed-phi cache max diff: sP=%.2e fP=%.2e claims=%.2e L=%.2e | uncached=%.2fs cached_hit=%.2fs (%.2fx)\n",
            chk_i$sP, chk_i$fP, chk_i$claims, chk_i$L, el_off, el_on2, el_off / el_on2))

# ---- (ii) PO offers=none full solve: v0.3.5 cold vs tight cold uncached vs tight cold cached vs tight warm+cached ----
cat("[P1-ii] PO offers=none solve parity (v0.3.5 cold vs tight cold vs tight cached vs tight warm+cached)...\n")
t_35 <- proc.time()[["elapsed"]]
e_35 <- solve_premiums_silver_po(S_po, F_po, prm_35, sch$current_law_2026, base = bc$base_eval, b0 = bc$b0, verbose = FALSE)
el_35 <- proc.time()[["elapsed"]] - t_35

prm_tc_nc <- prm_310; prm_tc_nc$po_fast_cache <- FALSE; prm_tc_nc$po_warm_start <- FALSE
t_tc_nc <- proc.time()[["elapsed"]]
e_tc_nc <- solve_premiums_silver_po(S_po, F_po, prm_tc_nc, sch$current_law_2026, base = bc$base_eval, b0 = bc$b0, verbose = FALSE)
el_tc_nc <- proc.time()[["elapsed"]] - t_tc_nc

prm_tc_c <- prm_310; prm_tc_c$po_fast_cache <- TRUE; prm_tc_c$po_warm_start <- FALSE
t_tc_c <- proc.time()[["elapsed"]]
e_tc_c <- solve_premiums_silver_po(S_po, F_po, prm_tc_c, sch$current_law_2026, base = bc$base_eval, b0 = bc$b0, verbose = FALSE)
el_tc_c <- proc.time()[["elapsed"]] - t_tc_c

# Perturbed warm start (simulating previous outer pass)
warm_seed <- list(phi_std = e_tc_c$phi_std + 0.005, L = e_tc_c$csr_load - 0.003, L_po = e_tc_c$po$L_po + 0.003)
t_warm <- proc.time()[["elapsed"]]
e_warm <- solve_premiums_silver_po(S_po, F_po, prm_310, sch$current_law_2026, base = bc$base_eval, b0 = bc$b0, verbose = FALSE, po_warm = warm_seed)
el_warm <- proc.time()[["elapsed"]] - t_warm

for (pair in list(
  list(id = "P1_ii_tight_cache_vs_nocache", a = e_tc_c, b = e_tc_nc, ta = el_tc_c, tb = el_tc_nc, tol = 1e-12),
  list(id = "P1_ii_tight_warm_vs_cold",     a = e_warm, b = e_tc_nc, ta = el_warm, tb = el_tc_nc, tol = 1e-10),
  list(id = "P1_ii_tight_vs_v035_legacy",   a = e_warm, b = e_35,    ta = el_warm, tb = el_35,    tol = 1e-4)
)) {
  d_phi <- abs(pair$a$phi_std - pair$b$phi_std)
  d_L   <- abs(pair$a$csr_load - pair$b$csr_load)
  d_Lq  <- abs(pair$a$po$L_po - pair$b$po$L_po)
  add_row(pair$id, "phi_std", pair$a$phi_std, pair$b$phi_std, d_phi, pair$tol, d_phi < pair$tol, pair$ta, pair$tb,
          sprintf("converged=%s any_cap_hit=%s prem_resid=%.2e inner_gap=%.2e", pair$a$po$converged, pair$a$po$any_cap_hit, pair$a$prem_resid, pair$a$po$inner_gap))
  add_row(pair$id, "csr_load_L", pair$a$csr_load, pair$b$csr_load, d_L, pair$tol, d_L < pair$tol, pair$ta, pair$tb)
  add_row(pair$id, "csr_load_L_po", pair$a$po$L_po, pair$b$po$L_po, d_Lq, pair$tol, d_Lq < pair$tol, pair$ta, pair$tb)
}
cat(sprintf("[P1-ii] PO offers=none times: v035_cold=%.1fs | tight_cold_nocache=%.1fs | tight_cold_cache=%.1fs (%.2fx) | tight_warm_cache=%.1fs (%.2fx vs v035)\n",
            el_35, el_tc_nc, el_tc_c, el_tc_nc / el_tc_c, el_warm, el_35 / el_warm))
cat(sprintf("[P1-ii] warm vs cold diffs: phi_std=%.2e L=%.2e L_po=%.2e | prem_resid=%.2e inner_gap=%.2e cap_hit=%s\n",
            abs(e_warm$phi_std - e_tc_nc$phi_std), abs(e_warm$csr_load - e_tc_nc$csr_load), abs(e_warm$po$L_po - e_tc_nc$po$L_po),
            e_warm$prem_resid, e_warm$po$inner_gap, e_warm$po$any_cap_hit))

# ---- (iii) eptc_perm r=0 v0.3.10 vs saved v0.3.5 static scorecard -----------
cat("[P1-iii] eptc_perm r=0 v0.3.10 vs saved v0.3.5 static...\n")
t_ep <- proc.time()[["elapsed"]]
sp_ep <- list(label = "eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm"))
res_ep <- score_policy(bc, sp_ep)
el_ep <- proc.time()[["elapsed"]] - t_ep
cov_ep <- res_ep$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
get_c <- function(g) cov_ep[group == g, change]
lc_ep <- eo_ledger_components(res_ep)
sc35 <- fread("results/scorecard_v035/policy_scores.csv")[policy_id == "eptc_perm"]
add_row("P1_iii_eptc_r0_vs_v035", "d_insured_m", -get_c("UN"), sc35$d_insured_m, abs(-get_c("UN") - sc35$d_insured_m), 0.001, abs(-get_c("UN") - sc35$d_insured_m) <= 0.001, el_ep, NA_real_)
add_row("P1_iii_eptc_r0_vs_v035", "d_mkt_m", get_c("MKT"), sc35$d_mkt_m, abs(get_c("MKT") - sc35$d_mkt_m), 0.001, abs(get_c("MKT") - sc35$d_mkt_m) <= 0.001, el_ep, NA_real_)
add_row("P1_iii_eptc_r0_vs_v035", "d_esi_m", get_c("ESI"), sc35$d_esi_m, abs(get_c("ESI") - sc35$d_esi_m), 0.001, abs(get_c("ESI") - sc35$d_esi_m) <= 0.001, el_ep, NA_real_)
add_row("P1_iii_eptc_r0_vs_v035", "net_fed_B", lc_ep$net_fed_B, sc35$net_fed_1yr_b, abs(lc_ep$net_fed_B - sc35$net_fed_1yr_b), 0.01, abs(lc_ep$net_fed_B - sc35$net_fed_1yr_b) <= 0.01, el_ep, NA_real_)
add_row("P1_iii_eptc_r0_vs_v035", "cov_cons_m", neumaier_sum(cov_ep$change), 0, abs(neumaier_sum(cov_ep$change)), 1e-12, abs(neumaier_sum(cov_ep$change)) < 1e-12, el_ep, NA_real_)
add_row("P1_iii_eptc_r0_vs_v035", "ledger_resid_B", lc_ep$ledger_resid_B, 0, abs(lc_ep$ledger_resid_B), 1e-9, abs(lc_ep$ledger_resid_B) < 1e-9, el_ep, NA_real_)
cat(sprintf("[P1-iii] eptc_perm r=0 (%.1fs): dIns=%+.5fM (v035 %+.5fM) | net=$%+.4fB (v035 $%+.4fB) | cons=%.2e | led_res=%.2e\n",
            el_ep, -get_c("UN"), sc35$d_insured_m, lc_ep$net_fed_B, sc35$net_fed_1yr_b, neumaier_sum(cov_ep$change), lc_ep$ledger_resid_B))

# ---- (iv) PO Yr 1 (r_w) warm+cache tight tol vs saved v0.3.5 primary_rw Yr 1 ----
cat("[P1-iv] PO Yr 1 (r_w) warm+cache tight tol vs saved v0.3.5 primary_rw Yr 1...\n")
bc_p <- bc; bc_p$prm$offer_persistence_r <- 0.9339877845992543; bc_p$prm$offer_temp_mult[] <- 1
sp_po <- list(label = "public_option", sched_scen = sch$current_law_2026, po = po_cfg, offers = list(mode = "perm"))
t_poy1 <- proc.time()[["elapsed"]]
res_poy1 <- score_policy(bc_p, sp_po)
el_poy1 <- proc.time()[["elapsed"]] - t_poy1
cov_po <- res_poy1$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
get_po <- function(g) cov_po[group == g, change]
lc_po <- eo_ledger_components(res_poy1)
pp35 <- fread("results/validation_v2/v035/persistence_paths_v035_all.csv")[policy_id == "public_option" & year == 1L]
add_row("P1_iv_po_y1_vs_v035", "d_insured_m", -get_po("UN"), pp35$d_insured_m, abs(-get_po("UN") - pp35$d_insured_m), 0.001, abs(-get_po("UN") - pp35$d_insured_m) <= 0.001, el_poy1, NA_real_,
        sprintf("outer_passes=%d outer_gap=%.2e po_conv=%s cap_hit=%s", nrow(res_poy1$offers$passes), res_poy1$offers$outer_gap, res_poy1$public_option$converged, res_poy1$public_option$any_cap_hit))
add_row("P1_iv_po_y1_vs_v035", "d_mkt_m", get_po("MKT"), pp35$d_mkt_m, abs(get_po("MKT") - pp35$d_mkt_m), 0.001, abs(get_po("MKT") - pp35$d_mkt_m) <= 0.001, el_poy1, NA_real_)
add_row("P1_iv_po_y1_vs_v035", "d_esi_m", get_po("ESI"), pp35$d_esi_m, abs(get_po("ESI") - pp35$d_esi_m), 0.001, abs(get_po("ESI") - pp35$d_esi_m) <= 0.001, el_poy1, NA_real_)
add_row("P1_iv_po_y1_vs_v035", "net_fed_B", lc_po$net_fed_B, pp35$net_fed_b, abs(lc_po$net_fed_B - pp35$net_fed_b), 0.01, abs(lc_po$net_fed_B - pp35$net_fed_b) <= 0.01, el_poy1, NA_real_)
add_row("P1_iv_po_y1_vs_v035", "offers_lost_m", res_poy1$offers$offers_lost_m, pp35$offers_lost_m, abs(res_poy1$offers$offers_lost_m - pp35$offers_lost_m), 0.001, abs(res_poy1$offers$offers_lost_m - pp35$offers_lost_m) <= 0.001, el_poy1, NA_real_)
add_row("P1_iv_po_y1_vs_v035", "cov_cons_m", neumaier_sum(cov_po$change), 0, abs(neumaier_sum(cov_po$change)), 1e-12, abs(neumaier_sum(cov_po$change)) < 1e-12, el_poy1, NA_real_)
add_row("P1_iv_po_y1_vs_v035", "ledger_resid_B", lc_po$ledger_resid_B, 0, abs(lc_po$ledger_resid_B), 1e-9, abs(lc_po$ledger_resid_B) < 1e-9, el_poy1, NA_real_)
saveRDS(res_poy1, "choice_model/output/v0310/p1_po_y1.rds")
cat(sprintf("[P1-iv] PO Yr 1 (%.1fs = %.1f min): dIns=%+.5fM (v035 %+.5fM) | net=$%+.4fB (v035 $%+.4fB) | cons=%.2e | led_res=%.2e\n",
            el_poy1, el_poy1 / 60, -get_po("UN"), pp35$d_insured_m, lc_po$net_fed_B, pp35$net_fed_b, neumaier_sum(cov_po$change), lc_po$ledger_resid_B))

out <- rbindlist(rows)
fwrite(out, "results/validation_v2/v0310/p1_parity_v0310.csv")
cat(sprintf("[P1] ALL DONE: %d/%d checks PASS\n", sum(out$pass), nrow(out)))
stopifnot(all(out$pass))
