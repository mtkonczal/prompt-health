#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_phase3a_s2_po.R
# Phase 3 Worker A (parallel with Worker B):
#   - S2: Public Option hand-set constants provenance & R0 (1.016 vs CMS 0.842) audit
#   - S2: 4 one-at-a-time r=0 PO judgment sensitivity arms (util=1.00, l_po=0.12, lambda=0.15, rho=0.00)
#   - N2: 21_v03_heldout.R damped-500 verification (break-order fix)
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

cat("[P3A] Calibrating locked v0.3.10 headline base...\n"); flush.console()
bc_base <- calibrate_baseline(copy(p_raw), prm_310, sch$current_law_2026)
bc_base$p_file <- bf

# ---- S2-Audit: PO Constants Provenance & R0 Reconciliation ------------------
cat("[P3A-S2] Auditing R0 normalization and PO constants provenance...\n"); flush.console()
be <- bc_base$base_eval; b0 <- bc_base$b0
r0_total <- be$R; r0_std <- b0$Rstd
r0_csr_share <- (r0_total - r0_std) / r0_total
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
cat("[P3A-S2] Running 4 one-at-a-time r=0 PO sensitivity arms...\n"); flush.console()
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
  cat(sprintf("    %s done (%.1fs): dIns=%+.3fM dESI=%+.3fM bench=%+.2f%% net=$%+.2fB cons=%.2e\n",
              pa$arm, el, row$d_insured_m, row$d_esi_m, row$bench_pct, row$net_fed_B, row$cov_cons_m))
}
cat("[P3A] ALL WORKER A (S2) DELIVERABLES COMPLETE.\n")
