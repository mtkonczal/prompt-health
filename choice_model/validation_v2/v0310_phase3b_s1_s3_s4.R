#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_phase3b_s1_s3_s4.R
# Phase 3 Worker B (parallel with Worker A):
#   - S3: >400% FPL eta upper-clamp sensitivity (beta_fpl_hi = 1000, re-solved shifters, held beta/eta/kappa)
#   - S4: MediKids ECD dual-accounting audit + bundled ecd_cal_mode="target" (1.51M, fam_ecd_shifter=FALSE)
#   - S1: budget_frac = Inf (matched Inf base, re-solved shifters, held beta/kappa) on eptc_perm, PO, MBI
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/validation_v2/v0310", recursive = TRUE, showWarnings = FALSE)

sch <- applicable_pct_schedules()
prm_310 <- cm_params_from_config("choice_model/config/v0310_literature.R")
bf <- cm_base_file(".", prm_310$base_file)
p_raw <- readRDS(bf)

extract_sens <- function(res, arm, pol, note = "") {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  cov_any <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL"]
  gc <- function(g, tab = cov) { v <- tab[group == g, change]; if (length(v)) as.numeric(v) else 0 }
  lc <- eo_ledger_components(res)
  data.table(arm = arm, policy_id = pol,
             d_insured_m = -gc("UN"), d_mkt_m = gc("MKT"), d_esi_m = gc("ESI"),
             d_mcd_m = gc("MCD"), d_off_m = gc("OFF"), d_mbi_m = 0,
             d_mcd_any_m = gc("MCD", cov_any), d_dual_m = gc("DUAL_ESI_MCD", cov_any),
             offers_lost_m = if (!is.null(res$offers)) res$offers$offers_lost_m else 0,
             bench_pct = res$premiums$bench_pct, net_fed_B = lc$net_fed_B,
             cov_cons_m = neumaier_sum(cov$change), ledger_resid_B = lc$ledger_resid_B,
             prem_resid = if (!is.null(res$premiums$prem_resid)) as.numeric(res$premiums$prem_resid) else NA_real_,
             prem_discontinuous = isTRUE(res$premiums$prem_discontinuous),
             note = note)
}

cat("[P3B] Calibrating locked v0.3.10 headline base...\n"); flush.console()
bc_base <- calibrate_baseline(copy(p_raw), prm_310, sch$current_law_2026)
bc_base$p_file <- bf

# ---- S3: >400% FPL eta upper-clamp sensitivity (beta_fpl_hi = 1000) ---------
cat("[P3B-S3] Running beta_fpl_hi = 1000 sensitivity (eptc_perm r=0 + >400% expiration delta)...\n"); flush.console()
prm_hi <- prm_310; prm_hi$beta_fpl_hi <- 1000
bc_hi <- calibrate_baseline(copy(p_raw), prm_hi, sch$current_law_2026)
bc_hi$p_file <- bf
res_hi <- score_policy(bc_hi, list(label = "s3_eptc_hi1000", sched_scen = sch$enhanced, offers = list(mode = "perm")), include = "eval")
bc_hi_enh <- calibrate_baseline(copy(p_raw), prm_hi, sch$enhanced)
e_hi_cl <- solve_premiums_silver(bc_hi_enh$S, bc_hi_enh$F, prm_hi, sch$current_law_2026, base = bc_hi_enh$base_eval, b0 = bc_hi_enh$b0, verbose = FALSE)
bc_base_enh <- calibrate_baseline(copy(p_raw), prm_310, sch$enhanced)
e_base_cl <- solve_premiums_silver(bc_base_enh$S, bc_base_enh$F, prm_310, sch$current_law_2026, base = bc_base_enh$base_eval, b0 = bc_base_enh$b0, verbose = FALSE)

calc_gt400_metrics <- function(bc_e, e_after) {
  d <- bc_e$S$d; hu <- bc_e$F$fam$hiu; mem <- bc_e$F$fam$mem; tc <- bc_e$F$tc
  mkt_s0 <- rowSums(bc_e$base_eval$sP[, c("mB", "mS", "mG")]) * d$wgt
  mkt_s1 <- rowSums(e_after$sP[, c("mB", "mS", "mG")]) * d$wgt
  mkt_f0 <- rowSums(bc_e$base_eval$fP * tc$W$MKT)
  mkt_f1 <- rowSums(e_after$fP * tc$W$MKT)
  gt_s <- d$fpl_proj > 400; gt_f <- hu$fpl_proj > 400
  m0_gt400 <- (sum(mkt_s0[gt_s]) + sum(mkt_f0[gt_f])) / 1e6
  m1_gt400 <- (sum(mkt_s1[gt_s]) + sum(mkt_f1[gt_f])) / 1e6
  dir_s0 <- rowSums(bc_e$base_eval$sP[, c("mB", "mS", "mG", "oB", "oS", "oG")]) * d$wgt
  dir_s1 <- rowSums(e_after$sP[, c("mB", "mS", "mG", "oB", "oS", "oG")]) * d$wgt
  mem_dir <- function(fP) {
    out <- numeric(nrow(mem))
    for (a in fm_alts) {
      ty <- fm_member_type(a, fm_member_cover(mem, a))
      idx <- which(ty %in% c("MKT", "OFF"))
      if (length(idx)) out[idx] <- out[idx] + fP[mem$h[idx], a] * mem$wgt[idx]
    }
    out
  }
  df0 <- mem_dir(bc_e$base_eval$fP); df1 <- mem_dir(e_after$fP)
  f_fpl <- hu$fpl_proj[mem$h]
  s_ge4 <- d$fpl_proj >= 400; f_ge4 <- f_fpl >= 400
  tot_d <- sum((dir_s1 - dir_s0)[s_ge4]) + sum((df1 - df0)[f_ge4])
  d5064 <- sum((dir_s1 - dir_s0)[s_ge4 & d$A_AGE >= 50 & d$A_AGE <= 64]) +
           sum((df1 - df0)[f_ge4 & mem$A_AGE >= 50 & mem$A_AGE <= 64])
  list(mkt_gt400_pct = 100 * (m1_gt400 / m0_gt400 - 1), share_5064_ge400_delta_pct = 100 * d5064 / tot_d)
}
m_base <- calc_gt400_metrics(bc_base_enh, e_base_cl)
m_hi   <- calc_gt400_metrics(bc_hi_enh, e_hi_cl)
s3_row <- extract_sens(res_hi, "beta_fpl_hi_1000", "eptc_perm",
                       sprintf("Still capped at 1000%% FPL; shifters re-solved, beta/eta/kappa held; exp >400%% MKT: %.2f%% (base %.2f%%); 50-64 >=400%% delta share: %.2f%% (base %.2f%%)",
                               m_hi$mkt_gt400_pct, m_base$mkt_gt400_pct, m_hi$share_5064_ge400_delta_pct, m_base$share_5064_ge400_delta_pct))
s3_row[, `:=`(exp_mkt_gt400_pct = m_hi$mkt_gt400_pct, base_exp_mkt_gt400_pct = m_base$mkt_gt400_pct,
              exp_share_5064_ge400_pct = m_hi$share_5064_ge400_delta_pct, base_exp_share_5064_ge400_pct = m_base$share_5064_ge400_delta_pct)]
fwrite(s3_row, "results/validation_v2/v0310/s3_eta_hi1000_v0310.csv")
cat(sprintf("[P3B-S3] Done: dIns=%+.3fM net=$%+.2fB exp>400%%=%.2f%% (base %.2f%%) 50-64=%.2f%% (base %.2f%%)\n",
            s3_row$d_insured_m, s3_row$net_fed_B, m_hi$mkt_gt400_pct, m_base$mkt_gt400_pct,
            m_hi$share_5064_ge400_delta_pct, m_base$share_5064_ge400_delta_pct))

# ---- S4: MediKids ECD dual-accounting audit + bundled ecd_cal_mode="target" ----
cat("[P3B-S4] Running MediKids ECD dual-accounting & bundled ecd_cal_mode='target' (1.51M) sensitivity...\n"); flush.console()
mk_mod <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
mk_spec <- list(label = "medikids", sched_scen = sch$current_law_2026, elig_modifier = mk_mod,
                new_mcd_rule = "neutral", mk_family_alt = TRUE, offers = list(mode = "perm"))
Wd_base <- fm_dual_weights(bc_base$F$fam)
base_dual_headline_m <- sum(bc_base$base_eval$fP * Wd_base) / 1e6
res_mk_base <- if (file.exists("choice_model/output/v0310/static_medikids.rds")) {
  readRDS("choice_model/output/v0310/static_medikids.rds")
} else {
  score_policy(bc_base, mk_spec)
}
prm_ecd <- prm_310; prm_ecd$fam_ecd_shifter <- FALSE; prm_ecd$ecd_cal_mode <- "target"; prm_ecd$ecd_target_dual_m <- 1.51
bc_ecd <- calibrate_baseline(copy(p_raw), prm_ecd, sch$current_law_2026)
bc_ecd$p_file <- bf
base_dual_target_m <- sum(bc_ecd$base_eval$fP * fm_dual_weights(bc_ecd$F$fam)) / 1e6
g_dual_target <- if (!is.null(bc_ecd$F$cal$dual)) unname(bc_ecd$F$cal$dual$g[["all"]]) else NA_real_
g_dual_head <- if (!is.null(bc_base$F$cal$dual)) unname(bc_base$F$cal$dual$g[[1L]]) else NA_real_
res_mk_ecd <- score_policy(bc_ecd, mk_spec)
s4_dt <- rbindlist(list(
  extract_sens(res_mk_base, "headline_fam_ecd_shifter", "medikids",
               sprintf("Headline Diagnostic Appendix; base_dual=%.3fM, g_dual=%.4f", base_dual_headline_m, g_dual_head))[, `:=`(base_dual_m = base_dual_headline_m, fitted_g_dual = g_dual_head)],
  extract_sens(res_mk_ecd, "bundled_ecd_target_151m", "medikids",
               sprintf("Bundled calibration sensitivity (fam_ecd_shifter=FALSE + ecd_cal_mode='target', changes tie handling & base family calibration; kappa held); achieved base_dual=%.3fM, g_dual=%.4f", base_dual_target_m, g_dual_target))[, `:=`(base_dual_m = base_dual_target_m, fitted_g_dual = g_dual_target)]
), fill = TRUE)
fwrite(s4_dt, "results/validation_v2/v0310/s4_medikids_ecd_v0310.csv")
cat(sprintf("[P3B-S4] Done: headline dDual=%+.2fM (base %.2fM) -> target dDual=%+.2fM (base %.2fM, g=%.3f), net=$%+.2fB\n",
            s4_dt[1L, d_dual_m], base_dual_headline_m, s4_dt[2L, d_dual_m], base_dual_target_m, g_dual_target, s4_dt[2L, net_fed_B]))

# ---- S1: budget_frac = Inf (matched Inf base, shifters re-solved, beta/kappa held) ----
cat("[P3B-S1] Calibrating matched budget_frac = Inf baseline (shifters re-solved, beta/kappa held)...\n"); flush.console()
prm_inf <- prm_310; prm_inf$budget_frac <- Inf
bc_inf <- calibrate_baseline(copy(p_raw), prm_inf, sch$current_law_2026)
bc_inf$p_file <- bf
s1_rows <- list()
for (pol in list(
  list(id = "eptc_perm", spec = list(label = "s1_eptc_inf", sched_scen = sch$enhanced, offers = list(mode = "perm"))),
  list(id = "public_option", spec = list(label = "s1_po_inf", sched_scen = sch$current_law_2026, po = po_config(rates = "rates_125_110", statute = "current_law"), offers = list(mode = "perm")))
)) {
  cat(sprintf("  Running S1 budget_frac=Inf %s...\n", pol$id)); flush.console()
  t1 <- proc.time()[["elapsed"]]
  res <- score_policy(bc_inf, pol$spec)
  row <- extract_sens(res, "budget_frac_inf", pol$id, sprintf("Matched Inf base, shifters re-solved, beta knots & kappa held; elapsed=%.1fs; sensitivity only", proc.time()[["elapsed"]] - t1))
  s1_rows[[length(s1_rows) + 1L]] <- row
  fwrite(rbindlist(s1_rows, fill = TRUE), "results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")
  cat(sprintf("    S1 %s done: dIns=%+.3fM dESI=%+.3fM net=$%+.2fB cons=%.2e\n", pol$id, row$d_insured_m, row$d_esi_m, row$net_fed_B, row$cov_cons_m))
}
cat("  Running S1 budget_frac=Inf medicare_buyin...\n"); flush.console()
t1 <- proc.time()[["elapsed"]]
prm_inf_mbi <- prm_inf; prm_inf_mbi$mbi_on <- TRUE; prm_inf_mbi$mbi_design <- "ma_integrated"; prm_inf_mbi$mbi_ma_util <- 1.0
B_inf <- mbi_setup(bc_inf, prm_inf_mbi, sch$current_law_2026, root = ".", offers = "perm")
ref_inf <- mbi_reference(B_inf, verbose = FALSE)
sol_inf <- mbi_solve(B_inf, ref = ref_inf, verbose = FALSE)
led_inf <- mbi_ledger(B_inf, sol_inf, ref_inf)
chi <- led_inf$coverage$change_total
bhp_i <- if (!is.null(led_inf$bhp_1332)) sum(led_inf$bhp_1332$change) else 0
s1_rows[[length(s1_rows) + 1L]] <- data.table(
  arm = "budget_frac_inf", policy_id = "medicare_buyin",
  d_insured_m = -chi[["UN"]], d_mkt_m = chi[["MKT"]], d_esi_m = chi[["ESI"]],
  d_mcd_m = chi[["MCD"]], d_off_m = chi[["OFF"]], d_mbi_m = chi[["MBI"]],
  d_mcd_any_m = NA_real_, d_dual_m = NA_real_,
  offers_lost_m = sol_inf$offers$passes[.N, offers_lost_m],
  bench_pct = 100 * (unname(sol_inf$factors[["S"]]) / unname(ref_inf$factors[["S"]]) - 1),
  net_fed_B = led_inf$net_federal_B, cov_cons_m = neumaier_sum(unname(chi)),
  ledger_resid_B = led_inf$net_federal_B - (led_inf$ptc$change_B + led_inf$medicaid_change_B - led_inf$esi$revenue_gain_B + led_inf$mbi$net_federal_B + bhp_i),
  prem_resid = sol_inf$prem_resid, prem_discontinuous = isTRUE(sol_inf$aca_discontinuous),
  note = sprintf("Matched Inf base, shifters re-solved, beta & kappa held; P_mbi=$%.0f/yr, aca_disc=%s, elapsed=%.1fs",
                 sol_inf$P_mbi, isTRUE(sol_inf$aca_discontinuous), proc.time()[["elapsed"]] - t1)
)
fwrite(rbindlist(s1_rows, fill = TRUE), "results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")
cat(sprintf("    S1 medicare_buyin done: dIns=%+.3fM dESI=%+.3fM net=$%+.2fB cons=%.2e\n",
            -chi[["UN"]], chi[["ESI"]], led_inf$net_federal_B, neumaier_sum(unname(chi))))
cat("[P3B] ALL WORKER B (S3, S4, S1) DELIVERABLES COMPLETE.\n")
