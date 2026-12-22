#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_phase3_sensitivities.R
# Priority 2 Labeled Sensitivities & Provenance Audits (NEVER promoted on fit):
#   S1: budget_frac = Inf (matched Inf base, re-solved shifters, held beta/kappa)
#       on eptc_perm, public_option, medicare_buyin at r=0
#   S2: Public Option hand-set constants provenance & R0 (1.016 vs CMS 0.842) audit
#       + 4 one-at-a-time r=0 judgment sensitivity arms (util=1.00, l_po=0.12, lambda=0.15, rho=0.00)
#   S3: >400% FPL eta upper-clamp sensitivity (beta_fpl_hi = 1000, re-solved shifters,
#       held beta/eta/kappa) on eptc_perm (r=0) and 2025->2026 expiration >400% & age 50-64 share
#   S4: MediKids ECD dual-accounting audit + bundled ecd_cal_mode="target" (1.51M, fam_ecd_shifter=FALSE)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/validation_v2/v0310", recursive = TRUE, showWarnings = FALSE)
dir.create("choice_model/output/v0310", recursive = TRUE, showWarnings = FALSE)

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
             note = note)
}

cat("[P3] Calibrating locked v0.3.10 headline base...\n")
bc_base <- calibrate_baseline(copy(p_raw), prm_310, sch$current_law_2026)
bc_base$p_file <- bf

# ---- S2-Audit: PO Constants Provenance & R0 Reconciliation ------------------
cat("[P3-S2] Auditing R0 normalization and PO constants provenance...\n"); flush.console()
be <- bc_base$base_eval
s_ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
sw <- bc_base$S$d$wgt; fw <- bc_base$F$fam$hiu$W / bc_base$F$fam$hiu$n_mod
# Decompose model R0 = claims / prem1 (factor-1 gross premiums) into standard claims vs CSR claims
b0 <- bc_base$b0
r0_total <- be$R
r0_std <- b0$Rstd
r0_csr_share <- (r0_total - r0_std) / r0_total
# Effective silver-loaded premium scaling at base (silver_load = TRUE: base factors = 1, observed silver ALREADY carries L0)
r0_audit <- data.table(
  quantity = c("model_R0_total_claims_over_prem1", "model_Rstd0_standard_claims_over_prem1",
               "model_base_silver_csr_load_L0", "model_csr_share_of_total_claims",
               "cms_urr_reference_mlr_loss_ratio", "cancellation_note"),
  value = c(sprintf("%.6f", r0_total), sprintf("%.6f", r0_std), sprintf("%.6f", b0$L),
            sprintf("%.4f", r0_csr_share), "0.842000",
            "Common multiplicative claims scaling cancels identically in R/R0 = Rstd/Rstd0 at fixed choices (10_premium_loop.R:158,266); R0=1.016 includes CSR-enhanced claims divided by factor-1 unadjusted premiums while CMS URR 0.842 is paid claims over earned risk-adjusted premium net of taxes/fees.")
)
fwrite(r0_audit, "results/validation_v2/v0310/s2_po_r0_audit_v0310.csv")

# ---- S2-Arms: 4 Preregistered One-at-a-Time r=0 PO Sensitivity Arms ---------
cat("[P3-S2] Running 4 one-at-a-time r=0 PO sensitivity arms...\n"); flush.console()
po_arms <- list(
  list(arm = "po_util_100",   cfg = po_config(rates = "rates_125_110", statute = "current_law", util = 1.00), note = "Judgment sensitivity: util 1.05 -> 1.00 (no utilization bump); po_rate_growth inert at years_since=0"),
  list(arm = "po_lpo_012",    cfg = po_config(rates = "rates_125_110", statute = "current_law", l_po = 0.12), note = "Judgment sensitivity: l_po 0.08 -> 0.12 (higher PO admin load)"),
  list(arm = "po_lambda_015", cfg = po_config(rates = "rates_125_110", statute = "current_law", lambda = 0.15), note = "Judgment sensitivity: lambda 0.25 -> 0.15 (sharper public/private substitution)"),
  list(arm = "po_rho_000",    cfg = po_config(rates = "rates_125_110", statute = "current_law", rho = 0.00), note = "Judgment sensitivity: rho 0.25 -> 0.00 (zero private insurer competitive rate response)")
)
s2_rows <- list()
for (pa in po_arms) {
  cat(sprintf("  Running %s (q=%.4f, r=%.4f, m=%.4f)...\n", pa$arm, pa$cfg$q, pa$cfg$r, pa$cfg$m)); flush.console()
  t1 <- proc.time()[["elapsed"]]
  res <- score_policy(bc_base, list(label = pa$arm, sched_scen = sch$current_law_2026, po = pa$cfg, offers = list(mode = "perm")))
  el <- proc.time()[["elapsed"]] - t1
  row <- extract_sens(res, pa$arm, "public_option", sprintf("%s; r=%.4f m=%.4f q=%.4f; elapsed=%.1fs", pa$note, pa$cfg$r, pa$cfg$m, pa$cfg$q, el))
  row[, `:=`(po_r = pa$cfg$r, po_m = pa$cfg$m, po_q = pa$cfg$q, po_conv = isTRUE(res$public_option$converged), po_cap_hit = isTRUE(res$public_option$any_cap_hit))]
  s2_rows[[length(s2_rows) + 1L]] <- row
  fwrite(rbindlist(s2_rows, fill = TRUE), "results/validation_v2/v0310/s2_po_constants_v0310.csv")
  cat(sprintf("    %s done (%.1fs): dIns=%+.3fM dESI=%+.3fM bench=%+.2f%% net=$%+.2fB\n",
              pa$arm, el, row$d_insured_m, row$d_esi_m, row$bench_pct, row$net_fed_B))
}

# ---- S1: budget_frac = Inf (matched Inf base, shifters re-solved, beta/kappa held) ----
cat("[P3-S1] Calibrating matched budget_frac = Inf baseline (shifters re-solved, beta/kappa held)...\n"); flush.console()
prm_inf <- prm_310; prm_inf$budget_frac <- Inf
bc_inf <- calibrate_baseline(copy(p_raw), prm_inf, sch$current_law_2026)
bc_inf$p_file <- bf
s1_rows <- list()
for (pol in list(
  list(id = "eptc_perm", spec = list(label = "s1_eptc_inf", sched_scen = sch$enhanced, offers = list(mode = "perm"))),
  list(id = "public_option", spec = list(label = "s1_po_inf", sched_scen = sch$current_law_2026, po = po_config(rates = "rates_125_110", statute = "current_law"), offers = list(mode = "perm")))
)) {
  cat(sprintf("  Running S1 budget_frac=Inf %s...\n", pol$id)); flush.console()
  res <- score_policy(bc_inf, pol$spec)
  s1_rows[[length(s1_rows) + 1L]] <- extract_sens(res, "budget_frac_inf", pol$id, "Matched Inf base, shifters re-solved, beta knots & kappa held; sensitivity only")
  fwrite(rbindlist(s1_rows, fill = TRUE), "results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")
}
cat("  Running S1 budget_frac=Inf medicare_buyin...\n"); flush.console()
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
  note = sprintf("Matched Inf base, shifters re-solved, beta & kappa held; P_mbi=$%.0f/yr", sol_inf$P_mbi)
)
fwrite(rbindlist(s1_rows, fill = TRUE), "results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")

# ---- S3: >400% FPL eta upper-clamp sensitivity (beta_fpl_hi = 1000) ---------
cat("[P3-S3] Running beta_fpl_hi = 1000 sensitivity (eptc_perm r=0 + >400% expiration delta)...\n"); flush.console()
prm_hi <- prm_310; prm_hi$beta_fpl_hi <- 1000
bc_hi <- calibrate_baseline(copy(p_raw), prm_hi, sch$current_law_2026)
bc_hi$p_file <- bf
res_hi <- score_policy(bc_hi, list(label = "s3_eptc_hi1000", sched_scen = sch$enhanced, offers = list(mode = "perm")), include = "eval")
# Also run fixed-offer reverse expiration on 2026 base (enhanced -> current_law) to measure >400% MKT drop & 50-64 delta share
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
  # Age 50-64 share of >=400% direct-purchase (MKT+OFF) delta
  dir_s0 <- rowSums(bc_e$base_eval$sP[, c("mB", "mS", "mG", "oB", "oS", "oG")]) * d$wgt
  dir_s1 <- rowSums(e_after$sP[, c("mB", "mS", "mG", "oB", "oS", "oG")]) * d$wgt
  # Family member-level MKT+OFF mass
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

# ---- S4: MediKids ECD dual-accounting audit + bundled ecd_cal_mode="target" ----
cat("[P3-S4] Running MediKids ECD dual-accounting & bundled ecd_cal_mode='target' (1.51M) sensitivity...\n"); flush.console()
mk_mod <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
mk_spec <- list(label = "medikids", sched_scen = sch$current_law_2026, elig_modifier = mk_mod,
                new_mcd_rule = "neutral", mk_family_alt = TRUE, offers = list(mode = "perm"))
# Headline base dual mass & MediKids accounting check
Wd_base <- fm_dual_weights(bc_base$F$fam)
base_dual_headline_m <- sum(bc_base$base_eval$fP * Wd_base) / 1e6
res_mk_base <- if (file.exists("choice_model/output/v0310/static_medikids.rds")) {
  readRDS("choice_model/output/v0310/static_medikids.rds")
} else {
  score_policy(bc_base, mk_spec)
}
# Bundled ecd_cal_mode="target" (fam_ecd_shifter=FALSE, ecd_target_dual_m=1.51, kappa held)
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
cat("[P3] ALL PRIORITY 2 SENSITIVITIES & AUDITS COMPLETE.\n")
