#!/usr/bin/env Rscript
# =============================================================================
# choice_model/analysis/build_v0310_report.R
# Builds standalone interactive HTML report prompt_v0310_report.html directly
# from locked v0.3.10 and v0.3.5 CSV outputs (Federal Press Light Mode,
# System 2 Deep Teal #0f5c66 / Burnt Amber #d55e00, strict anti-design-slop
# and anti-slop compliance, zero em dashes).
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
})

sc35  <- fread("results/scorecard_v035/policy_scores.csv")
sc310 <- fread("results/scorecard_v0310/policy_scores.csv")
psp35 <- fread("results/scorecard_v035/policy_scores_persistence.csv")
psp10 <- fread("results/scorecard_v0310/policy_scores_persistence.csv")
par_st <- fread("results/validation_v2/v0310/parity_static_v0310_vs_v035.csv")
par_off <- fread("results/validation_v2/v0310/parity_optb_y5_y10_vs_v035off.csv")
gate <- fread("results/validation_v2/v0310/option_b_gate_summary_v0310.csv")
ob_po <- fread("results/validation_v2/v0310/option_b_po_v0310.csv")[order(year)]
ob_mb <- fread("results/validation_v2/v0310/option_b_mbi_v0310.csv")[order(year)]
ob_ep <- fread("results/validation_v2/v0310/option_b_vs_c_eptc_v0310.csv")[order(year)]
oos_po <- fread("results/validation_v2/v0310/option_b_oos_r0_po_v0310.csv")
oos_mb <- fread("results/validation_v2/v0310/option_b_oos_r0_mbi_v0310.csv")
oos_ep <- fread("results/validation_v2/v0310/option_b_oos_r0_eptc_v0310.csv")
n1 <- fread("results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
n4 <- fread("results/validation_v2/v0310/p1_n4_warm_cold_enr_cost_v0310.csv")
cyc <- fread("results/validation_v2/v0310/vistnes_boundB_2cycle_diag_v0310.csv")
readoff <- fread("results/validation_v2/v0310/uniform_r_readoff_summary_v0310.csv")
s1 <- fread("results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")
s2_r0 <- fread("results/validation_v2/v0310/s2_po_r0_audit_v0310.csv")
s2 <- fread("results/validation_v2/v0310/s2_po_constants_v0310.csv")
s3 <- fread("results/validation_v2/v0310/s3_eta_hi1000_v0310.csv")
s4 <- fread("results/validation_v2/v0310/s4_medikids_ecd_v0310.csv")

# Bundle JSON payload for interactive charts (Option B trajectories, N1 conservation, S1-S4 comparisons)
payload <- list(
  option_b = list(
    public_option = list(
      label = "Public Option (Marketplace, no employer access)",
      offer_gap_pp = round(gate[policy_id == "public_option", offer_gap_pp], 4),
      cost_gap_pct = round(gate[policy_id == "public_option", cost_gap_pct], 4),
      speedup = "5.90x (59.1 min wall vs. 348.6 min)",
      years = ob_po$year,
      node_type = ob_po$node_type,
      b_net = ob_po$net_fed_B, c_net = ob_po$c_net_fed_B,
      b_off = ob_po$offers_lost_m, c_off = ob_po$c_offers_lost_m,
      b_ins = ob_po$d_insured_m, c_ins = ob_po$c_d_insured_m,
      oos_net_diff = oos_po[metric == "net_fed_B", diff]
    ),
    medicare_buyin = list(
      label = "Medicare Buy-In (Age 55+, MA-Integrated)",
      offer_gap_pp = round(gate[policy_id == "medicare_buyin", offer_gap_pp], 4),
      cost_gap_pct = round(gate[policy_id == "medicare_buyin", cost_gap_pct], 4),
      speedup = "2.00x wall (187.6 min wall / 184.3 min nodes vs. 376.1 min; missed >3x expectation)",
      years = ob_mb$year,
      node_type = ob_mb$node_type,
      b_net = ob_mb$net_fed_B, c_net = ob_mb$c_net_fed_B,
      b_off = ob_mb$offers_lost_m, c_off = ob_mb$c_offers_lost_m,
      b_ins = ob_mb$d_insured_m, c_ins = ob_mb$c_d_insured_m,
      oos_net_diff = oos_mb[metric == "net_fed_B", diff]
    ),
    eptc_perm = list(
      label = "Enhanced PTC Extension (Permanent, Benchmark Only)",
      offer_gap_pp = round(100 * abs(mean(ob_ep$offers_lost_m) - mean(ob_ep$c_offers_lost_m)) / sc35[policy_id == "eptc_perm", offers_lost_m], 4),
      cost_gap_pct = round(100 * abs(mean(ob_ep$net_fed_B) - mean(ob_ep$c_net_fed_B)) / abs(mean(ob_ep$c_net_fed_B)), 4),
      speedup = "2.03x (37.4 min vs. 75.9 min; headline stays Option C)",
      years = ob_ep$year,
      node_type = ob_ep$node_type,
      b_net = ob_ep$net_fed_B, c_net = ob_ep$c_net_fed_B,
      b_off = ob_ep$offers_lost_m, c_off = ob_ep$c_offers_lost_m,
      b_ins = ob_ep$d_insured_m, c_ins = ob_ep$c_d_insured_m,
      oos_net_diff = oos_ep[metric == "net_fed_B", diff]
    )
  ),
  runtime = list(
    list(label = "Public Option 10-yr path", v35 = 348.6, v310 = 59.1, note = "5.90x faster (PO cache + Option B)"),
    list(label = "Medicare Buy-In 10-yr path", v35 = 376.1, v310 = 187.6, note = "2.00x wall (184.3m nodes; missed >3x target)"),
    list(label = "Public Option static (r=0)", v35 = 106.4, v310 = 35.9, note = "2.96x faster (PO cache + warm start)"),
    list(label = "ePTC Temp 10-yr path (Option C)", v35 = 69.7, v310 = 64.7, note = "1.08x faster (Yr 1-3 reused)"),
    list(label = "ePTC Perm 10-yr path (Option C)", v35 = 75.9, v310 = 111.0, note = "0.68x (100,000x tighter root tol; Opt B = 37.4m)"),
    list(label = "Full 4-policy 10-yr dynamic suite", v35 = 870.3, v310 = 422.4, note = "2.06x wall (7.04 h vs. 14.51 h; 6.98 h nodes)")
  ),
  n1 = list(
    labels = paste0(ifelse(n1$arm == "primary_rw", "Primary", ifelse(n1$arm == "vistnes_strict_boundA", "BoundA", ifelse(n1$policy_id == "eptc_perm", "BoundB-P", "BoundB-T"))), " Y", n1$year),
    legacy = abs(n1$cons_legacy_m),
    neumaier = abs(n1$cons_neumaier_m)
  ),
  s1 = list(
    list(policy = "ePTC Perm", head_ins = sc310[policy_id == "eptc_perm", d_insured_m], inf_ins = s1[policy_id == "eptc_perm", d_insured_m],
         head_net = sc310[policy_id == "eptc_perm", net_fed_1yr_b], inf_net = s1[policy_id == "eptc_perm", net_fed_B],
         head_bench = sc310[policy_id == "eptc_perm", bench_pct], inf_bench = s1[policy_id == "eptc_perm", bench_pct]),
    list(policy = "Public Option", head_ins = sc310[policy_id == "public_option", d_insured_m], inf_ins = s1[policy_id == "public_option", d_insured_m],
         head_net = sc310[policy_id == "public_option", net_fed_1yr_b], inf_net = s1[policy_id == "public_option", net_fed_B],
         head_bench = sc310[policy_id == "public_option", bench_pct], inf_bench = s1[policy_id == "public_option", bench_pct]),
    list(policy = "Medicare Buy-In", head_ins = sc310[policy_id == "medicare_buyin", d_insured_m], inf_ins = s1[policy_id == "medicare_buyin", d_insured_m],
         head_net = sc310[policy_id == "medicare_buyin", net_fed_1yr_b], inf_net = s1[policy_id == "medicare_buyin", net_fed_B],
         head_bench = sc310[policy_id == "medicare_buyin", bench_pct], inf_bench = s1[policy_id == "medicare_buyin", bench_pct])
  ),
  s2 = list(
    list(arm = "Headline (locked)", ins = sc310[policy_id == "public_option", d_insured_m], net = sc310[policy_id == "public_option", net_fed_1yr_b], bench = sc310[policy_id == "public_option", bench_pct], esi = sc310[policy_id == "public_option", d_esi_m]),
    list(arm = "po_lpo_012 (admin 12%)", ins = s2[arm == "po_lpo_012", d_insured_m], net = s2[arm == "po_lpo_012", net_fed_B], bench = s2[arm == "po_lpo_012", bench_pct], esi = s2[arm == "po_lpo_012", d_esi_m]),
    list(arm = "po_lambda_015 (lambda 0.15)", ins = s2[arm == "po_lambda_015", d_insured_m], net = s2[arm == "po_lambda_015", net_fed_B], bench = s2[arm == "po_lambda_015", bench_pct], esi = s2[arm == "po_lambda_015", d_esi_m]),
    list(arm = "po_util_100 (util 1.00)", ins = s2[arm == "po_util_100", d_insured_m], net = s2[arm == "po_util_100", net_fed_B], bench = s2[arm == "po_util_100", bench_pct], esi = s2[arm == "po_util_100", d_esi_m]),
    list(arm = "po_rho_000 (rho 0.00)", ins = s2[arm == "po_rho_000", d_insured_m], net = s2[arm == "po_rho_000", net_fed_B], bench = s2[arm == "po_rho_000", bench_pct], esi = s2[arm == "po_rho_000", d_esi_m])
  )
)
json_str <- toJSON(payload, auto_unbox = TRUE, digits = 6)

fmt_s <- function(x, d = 2, plus = TRUE) {
  if (is.na(x)) return("n/a")
  if (plus) sprintf(paste0("%+.", d, "f"), x) else sprintf(paste0("%.", d, "f"), x)
}
fmt_b <- function(x, d = 2) {
  if (is.na(x)) return("n/a")
  sprintf("%s$%.2fB", ifelse(x >= 0, "+", "-"), abs(x))
}
fmt_e <- function(x) sprintf("%.2e", x)

# Build static & dynamic scorecard HTML rows
mk_sc_tr <- function(pol, hor, ins, mkt, esi, mcd, bench, net, hl = FALSE) {
  cls <- if (hl) ' class="hl-row"' else ""
  sprintf("<tr%s><td>%s</td><td>%s</td><td class='num'>%s</td><td class='num'>%s</td><td class='num'>%s</td><td class='num'>%s</td><td class='num'>%s</td><td class='num'>%s</td></tr>",
          cls, pol, hor, ins, mkt, esi, mcd, bench, net)
}

get_st <- function(pid) sc310[policy_id == pid]
get_dy <- function(pid) psp10[policy_id == pid]

sc_rows <- c(
  mk_sc_tr("<strong>Enhanced PTC, permanent</strong>", "CBO 10-yr avg / Urban static", "+3.4 / +4.9", "+6.9 / +7.3", "-3.5 / -3.2", "+0.5 / +0.4", "-7.6% / -5.7%", "+$35.0B"),
  mk_sc_tr("", "Core v0.3.10 static (r = 0)", fmt_s(get_st("eptc_perm")$d_insured_m), fmt_s(get_st("eptc_perm")$d_mkt_m), fmt_s(get_st("eptc_perm")$d_esi_m), fmt_s(get_st("eptc_perm")$d_mcd_m), paste0(fmt_s(get_st("eptc_perm")$bench_pct, 1), "%"), fmt_b(get_st("eptc_perm")$net_fed_1yr_b)),
  mk_sc_tr("", "Core v0.3.10 10-yr avg (Option C)", fmt_s(get_dy("eptc_perm")$avg10_d_ins_m), fmt_s(get_dy("eptc_perm")$avg10_d_mkt_m), fmt_s(get_dy("eptc_perm")$avg10_d_esi_m), fmt_s(get_dy("eptc_perm")$avg10_d_mcd_m), paste0(fmt_s(get_dy("eptc_perm")$avg10_bench_pct, 1), "%"), fmt_b(get_dy("eptc_perm")$avg10_net_fed_b), TRUE),
  mk_sc_tr("<strong>Enhanced PTC, through 2028</strong>", "CBO 2028 point year", "+4.0", "+6.2", "-2.1", "+0.4", "-9.0%", "+$27.6B (3-yr)"),
  mk_sc_tr("", "Core v0.3.10 Yr 3 (Option C, matched)", fmt_s(get_dy("eptc_temp")$y3_d_ins_m), "+5.08", fmt_s(get_dy("eptc_temp")$y3_d_esi_m), "+0.14", "-3.9%", fmt_b(get_dy("eptc_temp")$y3_net_fed_b), TRUE),
  mk_sc_tr("", "Core v0.3.10 10-yr avg (expires Yr 4)", fmt_s(get_dy("eptc_temp")$avg10_d_ins_m), fmt_s(get_dy("eptc_temp")$avg10_d_mkt_m), fmt_s(get_dy("eptc_temp")$avg10_d_esi_m), fmt_s(get_dy("eptc_temp")$avg10_d_mcd_m), paste0(fmt_s(get_dy("eptc_temp")$avg10_bench_pct, 1), "%"), fmt_b(get_dy("eptc_temp")$avg10_net_fed_b)),
  mk_sc_tr("<strong>P.L. 119-21 (WR + redeterm)</strong>", "CBO 61837 matched (not held out)", "-6.0", "", "", "", "", ""),
  mk_sc_tr("", "Core v0.3.10 static (r = 0)", fmt_s(get_st("pl119_wr_rd")$d_insured_m), fmt_s(get_st("pl119_wr_rd")$d_mkt_m), fmt_s(get_st("pl119_wr_rd")$d_esi_m), fmt_s(get_st("pl119_wr_rd")$d_mcd_m), paste0(fmt_s(get_st("pl119_wr_rd")$bench_pct, 1), "%"), fmt_b(get_st("pl119_wr_rd")$net_fed_1yr_b), TRUE),
  mk_sc_tr("<strong>Public Option (no employer access)</strong>", "Urban 2020 / RAND RR-3153 (static)", "+0.16 to +1.2", "", "", "", "-13% to -28%", "-$7.3B to -$24B"),
  mk_sc_tr("", "Core v0.3.10 static (r = 0; graded MISS)", fmt_s(get_st("public_option")$d_insured_m), fmt_s(get_st("public_option")$d_mkt_m), fmt_s(get_st("public_option")$d_esi_m), fmt_s(get_st("public_option")$d_mcd_m), paste0(fmt_s(get_st("public_option")$bench_pct, 1), "%"), fmt_b(get_st("public_option")$net_fed_1yr_b)),
  mk_sc_tr("", "Core v0.3.10 10-yr avg (Option B)", fmt_s(get_dy("public_option")$avg10_d_ins_m), fmt_s(get_dy("public_option")$avg10_d_mkt_m), fmt_s(get_dy("public_option")$avg10_d_esi_m), fmt_s(get_dy("public_option")$avg10_d_mcd_m), paste0(fmt_s(get_dy("public_option")$avg10_bench_pct, 1), "%"), fmt_b(get_dy("public_option")$avg10_net_fed_b), TRUE),
  mk_sc_tr("<strong>Medicare Buy-In (Age 55+)</strong>", "Literature 1.5M-5.0M MBI; Urban +0.07M ins", "", "", "", "", "", ""),
  mk_sc_tr("", "Core v0.3.10 static (r = 0; 2.63M MBI)", fmt_s(get_st("medicare_buyin")$d_insured_m), fmt_s(get_st("medicare_buyin")$d_mkt_m), fmt_s(get_st("medicare_buyin")$d_esi_m), fmt_s(get_st("medicare_buyin")$d_mcd_m), paste0(fmt_s(get_st("medicare_buyin")$bench_pct, 1), "%"), fmt_b(get_st("medicare_buyin")$net_fed_1yr_b)),
  mk_sc_tr("", "Core v0.3.10 10-yr avg (Option B; 2.51M MBI)", fmt_s(get_dy("medicare_buyin")$avg10_d_ins_m), fmt_s(get_dy("medicare_buyin")$avg10_d_mkt_m), fmt_s(get_dy("medicare_buyin")$avg10_d_esi_m), fmt_s(get_dy("medicare_buyin")$avg10_d_mcd_m), paste0(fmt_s(get_dy("medicare_buyin")$avg10_bench_pct, 1), "%"), fmt_b(get_dy("medicare_buyin")$avg10_net_fed_b), TRUE),
  mk_sc_tr("<strong>MediKids (0-18)</strong>", "Diagnostic Appendix (ECD dual-stacking)", fmt_s(get_st("medikids")$d_insured_m), fmt_s(get_st("medikids")$d_mkt_m), fmt_s(get_st("medikids")$d_esi_m), "+0.84 (+21.23M any)", paste0(fmt_s(get_st("medikids")$bench_pct, 1), "%"), fmt_b(get_st("medikids")$net_fed_1yr_b))
)

# Static parity summary rows (6 policies)
par_sum_rows <- sapply(unique(par_st$policy_id), function(pid) {
  sub <- par_st[policy_id == pid]
  max_cov <- max(sub[metric %in% c("d_insured_m","d_mkt_m","d_esi_m","d_mcd_m","d_off_m","d_mbi_m"), abs_diff])
  cost_d <- sub[metric == "net_fed_1yr_b", abs_diff]
  cons_d <- sub[metric == "cov_cons_m", abs_diff]
  led_d <- sub[metric == "ledger_residual_b", abs_diff]
  ok <- all(sub$pass)
  sprintf("<tr><td>%s</td><td class='num'>%s</td><td class='num'>$%sB</td><td class='num'>%s</td><td class='num'>%s</td><td class='num'>%s</td></tr>",
          pid, fmt_e(max_cov), fmt_e(cost_d), fmt_e(cons_d), fmt_e(led_d), ifelse(ok, "PASS (9/9)", "FAIL"))
})

# Yr 5 & Yr 10 OFF parity summary rows
off_rows <- sapply(seq_len(nrow(par_off)), function(i) {
  r <- par_off[i]
  sprintf("<tr><td>%s</td><td class='num'>Yr %d</td><td>%s</td><td class='num'>%.6f</td><td class='num'>%.6f</td><td class='num'>%s</td><td class='num'>%s</td></tr>",
          r$policy_id, r$year, r$metric, r$v0310, r$v035_off, fmt_e(r$abs_diff), ifelse(r$pass, "PASS", "FAIL"))
})

html <- paste0('<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT Core v0.3.10 Technical Release Report</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500;600&family=Libre+Caslon+Text:ital,wght@0,400;0,700;1,400&family=Newsreader:opsz,wght@6..72,500;6..72,600&display=swap" rel="stylesheet">
<style>
:root {
  --bg: #ffffff; --surface: #ffffff; --wash: #f2f6f6; --tint: #e3f0f1;
  --ink: #16191d; --muted: #4e5c5e; --rule: #d2dfe0; --accent: #0f5c66;
  --chart-1: #0f5c66; --chart-2: #d55e00; --chart-3: #e0a81e;
  --chart-4: #2f7eb2; --chart-5: #7c4d8b; --chart-muted: #8b95a0;
}
* { box-sizing: border-box; }
body {
  margin: 0; background: var(--bg); color: var(--ink);
  font-family: "Libre Caslon Text", Georgia, serif; font-size: 16.5px; line-height: 1.65;
  -webkit-font-smoothing: antialiased;
}
.page { max-width: 1000px; margin: 0 auto; padding: 40px 24px 72px; }
.prose { max-width: 680px; }
header.masthead { padding-bottom: 24px; border-bottom: 2px solid var(--ink); margin-bottom: 24px; }
.accent-bar { width: 32px; height: 3px; background: var(--accent); margin-bottom: 14px; }
h1 {
  font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 2.15rem;
  line-height: 1.18; margin: 0 0 10px; color: var(--ink);
}
.dek {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 1.02rem;
  color: var(--muted); max-width: 720px; margin: 0 0 14px; line-height: 1.5;
}
.byline {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.85rem; color: var(--muted);
}
.kpi-strip {
  display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 20px;
  padding: 20px 0 22px; border-bottom: 1px solid var(--rule); margin-bottom: 24px;
}
.kpi-label { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.82rem; color: var(--muted); margin-bottom: 4px; }
.kpi-val {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 1.65rem; font-weight: 600;
  font-variant-numeric: tabular-nums; color: var(--ink); line-height: 1.15;
}
.kpi-sub { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.8rem; color: var(--muted); margin-top: 4px; }
nav.tabs {
  display: flex; flex-wrap: wrap; gap: 6px 22px; border-bottom: 1px solid var(--rule);
  margin-bottom: 30px; font-family: "Jost", Helvetica, Arial, sans-serif;
}
nav.tabs button {
  appearance: none; background: none; border: none; border-bottom: 2.5px solid transparent;
  padding: 10px 2px; font-family: inherit; font-size: 0.95rem; font-weight: 500;
  color: var(--muted); cursor: pointer; margin-bottom: -1px;
  transition: color 0.15s ease, border-color 0.15s ease;
}
nav.tabs button:hover { color: var(--ink); }
nav.tabs button[aria-selected="true"] { color: var(--accent); border-bottom-color: var(--accent); font-weight: 600; }
nav.tabs button:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }
.tab-panel { display: block; }
.js .tab-panel { display: none; }
.js .tab-panel.active { display: block; }
h2 {
  font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 1.5rem;
  line-height: 1.25; margin: 32px 0 10px; color: var(--ink);
}
h3 {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-weight: 600; font-size: 1.05rem;
  margin: 24px 0 8px; color: var(--ink);
}
p { margin: 0 0 14px; }
.figure-wrap {
  margin: 26px 0 32px; padding-top: 14px; border-top: 2px solid var(--ink);
  border-bottom: 1px solid var(--rule); padding-bottom: 16px;
}
.fig-title {
  font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 1.18rem;
  margin: 0 0 3px; color: var(--ink);
}
.fig-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.88rem;
  color: var(--muted); margin: 0 0 14px;
}
.fig-note {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.8rem;
  color: var(--muted); margin-top: 10px; line-height: 1.45;
}
.controls {
  display: flex; flex-wrap: wrap; gap: 16px; align-items: center; margin-bottom: 14px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.88rem;
}
.controls label { color: var(--muted); font-weight: 500; margin-right: 4px; }
.controls select, .seg-btn {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.86rem;
  padding: 6px 10px; border: 1px solid var(--rule); background: var(--bg); color: var(--ink);
  cursor: pointer;
}
.seg-btn.active { background: var(--accent); color: #ffffff; border-color: var(--accent); }
.seg-group { display: inline-flex; gap: 4px; }
table.booktabs {
  width: 100%; border-collapse: collapse; margin: 16px 0 10px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.87rem;
  font-variant-numeric: tabular-nums;
}
table.booktabs thead th {
  text-align: left; font-weight: 600; padding: 9px 8px;
  border-top: 2px solid var(--ink); border-bottom: 1.5px solid var(--ink);
  color: var(--ink); vertical-align: bottom;
}
table.booktabs tbody td {
  padding: 7px 8px; border-bottom: 1px solid #e6eeee; vertical-align: top;
}
table.booktabs tbody tr:last-child td { border-bottom: 2px solid var(--ink); }
table.booktabs th.num, table.booktabs td.num { text-align: right; white-space: nowrap; }
table.booktabs tr.hl-row td { background: var(--wash); font-weight: 500; }
.table-scroll { overflow-x: auto; }
.callout-wash {
  background: var(--wash); padding: 16px 20px; margin: 20px 0;
  border-left: 3px solid var(--accent); max-width: 780px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 0.92rem;
}
.callout-amber { border-left-color: var(--chart-2); }
.code-inline {
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
  font-size: 0.84em; background: var(--wash); padding: 1px 5px;
}
.hash-list {
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
  font-size: 0.8rem; line-height: 1.7; background: var(--wash); padding: 14px 18px;
  overflow-x: auto; white-space: pre;
}
svg { display: block; width: 100%; height: auto; font-family: "Jost", Helvetica, Arial, sans-serif; }
.chart-grid { stroke: #e6eeee; stroke-width: 1; }
.chart-axis { stroke: var(--ink); stroke-width: 1; }
.chart-text { fill: var(--muted); font-size: 11.5px; }
.chart-label { fill: var(--ink); font-size: 12px; font-weight: 500; }
@media (max-width: 720px) {
  .kpi-strip { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  h1 { font-size: 1.65rem; }
}
@media (prefers-reduced-motion: reduce) {
  nav.tabs button { transition: none; }
}
</style>
</head>
<body>
<div class="page">
  <header class="masthead">
    <div class="accent-bar"></div>
    <h1>PROMPT Core v0.3.10 Technical Release Report</h1>
    <p class="dek">Numerics, Option B single-target persistence, Neumaier coverage conservation, CLI safety, and labeled Priority 2 sensitivities with locked v0.3.5 headline behavior</p>
    <div class="byline">Mike Konczal / PROMPT Health Microsimulation Prototype | Branch v0.3.10 | 2026-12-22</div>
  </header>

  <section class="kpi-strip" aria-label="Headline release metrics">
    <div>
      <div class="kpi-label">Full 4-policy 10-yr suite</div>
      <div class="kpi-val">7.04 h</div>
      <div class="kpi-sub">Wall basis vs. 14.51 h (2.06x; PO 5.90x, MBI 2.00x)</div>
    </div>
    <div>
      <div class="kpi-label">Option B 10-yr fiscal error</div>
      <div class="kpi-val">0.04%</div>
      <div class="kpi-sub">PO 0.043%, MBI 0.041% vs. 1.00% gate</div>
    </div>
    <div>
      <div class="kpi-label">Static r = 0 parity vs. v0.3.5</div>
      <div class="kpi-val">54 / 54</div>
      <div class="kpi-sub">Max cost diff $0.00017B (cap $0.01B)</div>
    </div>
    <div>
      <div class="kpi-label">Max conservation residual</div>
      <div class="kpi-val">4.3e-13 M</div>
      <div class="kpi-sub">All static, Option C, Option B, and N1 rows</div>
    </div>
  </section>

  <nav class="tabs" role="tablist" aria-label="Report sections">
    <button role="tab" aria-selected="true" aria-controls="panel-overview" id="tab-overview">Overview & Scorecard</button>
    <button role="tab" aria-selected="false" aria-controls="panel-optb" id="tab-optb">Option B Validation</button>
    <button role="tab" aria-selected="false" aria-controls="panel-parity" id="tab-parity">Parity & Conservation</button>
    <button role="tab" aria-selected="false" aria-controls="panel-sens" id="tab-sens">Sensitivities (S1 to S4)</button>
    <button role="tab" aria-selected="false" aria-controls="panel-roadmap" id="tab-roadmap">v0.3.15 Roadmap & Lock</button>
  </nav>

  <!-- TAB 1: OVERVIEW & SCORECARD -->
  <section id="panel-overview" class="tab-panel active" role="tabpanel" aria-labelledby="tab-overview">
    <div class="prose">
      <h2>Same economics, half the runtime, closed conservation</h2>
      <p>Core v0.3.10 holds every Core v0.3.5 behavioral parameter strictly untouched. Household Tier 1 elasticities, age-income knots, Saltzman nesting, private AFG employer-offer slopes, the 30% affordability screen, and employee-weighted Abraham persistence (r_w = 0.934) do not move by a digit.</p>
      <p>What changes is the engine underneath. We added Neumaier compensated summation to <span class="code-inline">p2_coverage()</span>, tightened inner and outer premium-loop tolerances before warm-starting, built a solve-local price-invariant cache for the Public Option solver, replaced absolute 2-cycle detection with a relative two-hit quarantine rule, required explicit <span class="code-inline">--config</span> and <span class="code-inline">--out</span> paths on all four CLI runners, and validated three-node Option B persistence for Public Option and Medicare Buy-In.</p>
      <p>The result is clean. Every static score matches v0.3.5 to four decimal places on coverage and within $0.00017B on net federal cost. Both Public Option and Medicare Buy-In cleared every Option B gate with more than 5x headroom on offer shares and more than 20x headroom on fiscal cost, cutting 7.5 process-hours off a full four-policy dynamic sweep.</p>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">Runtime Comparison: Core v0.3.5 vs. Core v0.3.10</div>
      <div class="fig-sub">Elapsed solve time in minutes (single-threaded R, wall basis); Public Option drops 5.90x and Medicare Buy-In drops 2.00x (187.6m wall / 184.3m nodes)</div>
      <div id="chart-runtime"></div>
      <div class="fig-note">Source: results/scorecard_v035/policy_scores.csv, persistence_paths_v035_all.csv, results/scorecard_v0310/policy_scores.csv, and v0.3.10 Phase 2 logs. Non-PO single solves took longer individually because prem_root_tol tightened 100,000x (1e-5 to 1e-10) and prem_inner_tol tightened 1,000x (1e-8 to 1e-11).</div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">PROMPT Core v0.3.10 Headline Policy Scorecard</div>
      <div class="fig-sub">Under-65 coverage changes in millions (ESI-priority), benchmark silver premium in %, annual net federal cost in billions of 2026 dollars</div>
      <div class="table-scroll">
        <table class="booktabs">
          <thead>
            <tr>
              <th>Policy</th>
              <th>Horizon / Comparator</th>
              <th class="num">Insured</th>
              <th class="num">MKT</th>
              <th class="num">ESI</th>
              <th class="num">MCD</th>
              <th class="num">Bench.</th>
              <th class="num">Net Fed</th>
            </tr>
          </thead>
          <tbody>', paste(sc_rows, collapse = "\n"), '</tbody>
        </table>
      </div>
      <div class="fig-note">Locked comparator mapping: CBO 10-year averages map to 10-year r_w averages; CBO 2028 temporary ePTC maps to Year 3; Urban and RAND static scores map to r = 0 only. Public Option static (+1.50M) remains an honest miss against Urban/RAND (+0.16M to +1.2M). MediKids remains in the Diagnostic Appendix pending the v0.3.15 Medicaid redesign.</div>
    </div>
  </section>

  <!-- TAB 2: OPTION B VALIDATION -->
  <section id="panel-optb" class="tab-panel" role="tabpanel" aria-labelledby="tab-optb">
    <div class="prose">
      <h2>Option B single-target persistence clears every gate</h2>
      <p>Full 10-year in-loop persistence (Option C) updates employer offers sequentially each year from the prior year&apos;s offer state, which required 5.8 hours for Public Option and 6.3 hours for Medicare Buy-In in v0.3.5. Option A (fixed-price closed-form offer ramping) already failed the 1.00 pp offer-share gate on both policies because endogenous premiums shift long-run target offers.</p>
      <p>Option B solves three finite-year nodes directly (Years 1, 5, and 10) with size-specific persistence raised to t (r^t), permanent kappa, and no prior-year carry, then interpolates intermediate years using a single set of quadratic Lagrange weights in s = 1 - r^t across every coverage and ledger line. Because every line uses the same weights, coverage conservation and federal ledger identities hold identically on interpolated years without a balancing plug. We disclose this openly as a definition change ("single-target persistence") because each year targets its own equilibrium P* rather than the path-accumulated history.</p>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">10-Year Option B vs. Saved v0.3.5 Option C Trajectories</div>
      <div class="fig-sub" id="optb-subtitle">Select policy and metric; solid dots mark directly solved Option B nodes (Yr 1, 5, 10), dashed line shows full 10-year Option C</div>
      <div class="controls">
        <div>
          <label for="sel-policy">Policy:</label>
          <select id="sel-policy">
            <option value="public_option">Public Option (Promoted)</option>
            <option value="medicare_buyin">Medicare Buy-In (Promoted)</option>
            <option value="eptc_perm">ePTC Permanent (Benchmark)</option>
          </select>
        </div>
        <div class="seg-group" role="group" aria-label="Select trajectory metric">
          <button type="button" class="seg-btn active" data-metric="net">Net Fed ($B)</button>
          <button type="button" class="seg-btn" data-metric="off">Offers Lost (M)</button>
          <button type="button" class="seg-btn" data-metric="ins">Insured (M)</button>
        </div>
      </div>
      <div id="chart-optb"></div>
      <div class="fig-note" id="optb-note"></div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">Option B Preregistered Gate Summary</div>
      <div class="fig-sub">Evaluated against the 10 unique finite primary_rw years of saved v0.3.5 Option C using fixed v0.3.5 r = 0 offer denominators</div>
      <div class="table-scroll">
        <table class="booktabs">
          <thead>
            <tr>
              <th>Policy</th>
              <th class="num">Offer Gap (&le; 1.00 pp)</th>
              <th class="num">Cost Gap (&le; 1.00%)</th>
              <th class="num">Worst-Yr Diff</th>
              <th class="num">OOS r = 0 Diff</th>
              <th class="num">Node Parity</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            <tr class="hl-row"><td>Public Option</td><td class="num">0.1951 pp</td><td class="num">0.0426%</td><td class="num">+$0.0163B (Yr 10)</td><td class="num">-$0.030B</td><td class="num">PASS (Yr 1/5/10)</td><td>Promoted</td></tr>
            <tr class="hl-row"><td>Medicare Buy-In</td><td class="num">0.1918 pp</td><td class="num">0.0405%</td><td class="num">+$0.0076B (Yr 8)</td><td class="num">-$0.062B</td><td class="num">PASS (Yr 1/5/10)</td><td>Promoted</td></tr>
            <tr><td>ePTC Permanent</td><td class="num">0.0487 pp</td><td class="num">0.0035%</td><td class="num">+$0.0045B (Yr 10)</td><td class="num">+$0.013B</td><td class="num">PASS (Yr 1)</td><td>Benchmark (Option C headline)</td></tr>
          </tbody>
        </table>
      </div>
      <div class="fig-note">Uniform-r read-off check (uniform_r_readoff_summary_v0310.csv): evaluating the ePTC primary_rw Option B quadratic at abraham_r_est = 0.9088435 (with Years 8 to 10 labeled extrapolated beyond s_primary = 0.4949) yields 10-yr ESI -1.8655M vs. -1.8675M actual and net federal cost +$39.123B vs. +$39.120B actual ($0.0029B difference, zero extra solves).</div>
    </div>
  </section>

  <!-- TAB 3: PARITY & CONSERVATION -->
  <section id="panel-parity" class="tab-panel" role="tabpanel" aria-labelledby="tab-parity">
    <div class="prose">
      <h2>Exact conservation closure and method-fixed parity</h2>
      <p>In Core v0.3.5, five dynamic rows missed the 1e-12 M coverage conservation threshold by up to 1.52x because uncompensated summation across roughly 130,000 household rows accumulated floating-point rounding drift. Replacing ordinary sums with Neumaier compensated block summation on both base and scenario evaluations in <span class="code-inline">p2_coverage()</span> keeps all 31 replayed rows under 1e-12 M.</p>
      <p>The direct isolation test below compares uncompensated legacy sums against Neumaier sums on the exact same base and scenario probability matrices across all 31 required N1 keys (shared primary Year 3, vistnes_strict_boundA Years 1 to 10 under v0.3.5-tolerance pure summation isolation, and vistnes_strict_boundB perm/temp Years 1 to 10). All 31 replayed rows pass under Neumaier (max 3.53e-13 M, zero residual plug). Only the boundB temporary arm reproduced a v0.3.5-style miss under legacy summation (2 of 31 rows, Years 7 and 9, max 1.20e-12 M), so the replay does not directly show the fix for the other four v0.3.5 rows.</p>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">N1 Coverage Conservation: Legacy Uncompensated vs. Neumaier Summation</div>
      <div class="fig-sub">Absolute coverage conservation residual |sum(change)| in millions (log10 scale); dashed line marks the 1e-12 M preregistered gate</div>
      <div id="chart-n1"></div>
      <div class="fig-note">Source: results/validation_v2/v0310/n1_conservation_closure_v0310.csv (31/31 required distinct keys pass under Neumaier; max legacy = 1.20e-12 M, max Neumaier = 3.53e-13 M; boundA isolation also confirms max|any_source - dual| = 3.62e-13 M and ledger residual 0). Under v0.3.10 tolerances, counterfactual vistnes_strict_boundA passed Years 1 to 7 (&lt;= 2.30e-13 M) and hard-stopped at Year 8 (prem_resid = 8.52e-6, inner_gap = 2.84e-14, estim.prec = 5.00e-11; cause undiagnosed).</div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">Static r = 0 Parity vs. Core v0.3.5 (54 / 54 PASS)</div>
      <div class="fig-sub">Caps: <= 0.001M on each coverage series (insured, MKT, ESI, MCD, OFF, MBI), <= $0.01B net fed, < 1e-12 M conservation, < 1e-9 B ledger</div>
      <div class="table-scroll">
        <table class="booktabs">
          <thead>
            <tr><th>Policy</th><th class="num">Max Cov Diff (M)</th><th class="num">Net Fed Diff</th><th class="num">|Cov Cons| (M)</th><th class="num">|Ledger Resid| ($B)</th><th class="num">Checks</th></tr>
          </thead>
          <tbody>', paste(par_sum_rows, collapse = "\n"), '</tbody>
        </table>
      </div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">Standalone Yr 5 & Yr 10 v0.3.5 OFF-Switch Parity (16 / 16 PASS)</div>
      <div class="fig-sub">Holding single-target method fixed, comparing v0.3.10 numerics ON vs. identical standalone r^t nodes run with v0.3.5 numerics OFF</div>
      <div class="table-scroll">
        <table class="booktabs">
          <thead>
            <tr><th>Policy</th><th class="num">Node</th><th>Metric</th><th class="num">v0.3.10 ON</th><th class="num">v0.3.5 OFF</th><th class="num">Abs Diff</th><th class="num">Check</th></tr>
          </thead>
          <tbody>', paste(off_rows, collapse = "\n"), '</tbody>
        </table>
      </div>
    </div>

    <div class="callout-wash callout-amber">
      <strong>Dated Post-Preregistration Deviations (prereg_v0310.md &sect;6):</strong>
      <p style="margin-top:8px;"><strong>1. Owner-approved (2026-12-22 08:17 EST) N4 warm-vs-cold net cost ($1.76 vs. $1.00 cap):</strong> On Public Option (offers = none), tight warm+cache vs. tight cold-uncached passed enrollment (8.79e-11 M &lt; 1e-9 M) and inner CSR gaps (2.68e-14 &lt; 1e-11), but net_fed_diff_B was 1.76e-9 B ($1.76), reflecting 1.21e-11 phi_std precision times gross PTC sensitivity. Recorded as FAIL in p1_n4_warm_cold_enr_cost_v0310.csv and granted a dated owner exception.</p>
      <p><strong>2. Owner-approved (2026-12-22 08:17 EST) bracketed discrete-jump guard (R/10, R/26, R/28):</strong> Four intermediate secant probes in mbi_solve_aca logged discrete jumps (2.74e-4 on static MBI; 7.72e-5 to 7.80e-5 on three MBI Option B probes). We added a guarded jump branch requiring exact inner_gap &lt; inner_tol, estim.prec &lt;= 1e-9, opposite signs across +/- 1e-8, and jump width &lt; 1e-2, plus fail-closed no_aca_jump / no_prem_jump in Option B checks_pass. All 4 returned MBI equilibria returned aca_discontinuous = FALSE; PO Option B saved nodes predated the flag field with max|prem_resid| = 4.03e-13, any_cap_hit = FALSE, and zero jump warnings.</p>
      <p style="margin-bottom:0;"><strong>3. Owner-approved (2026-12-22 17:32 EST) and referee-concurred deviations (&sect;6.1, &sect;6.7, &sect;6.8, &sect;6.9):</strong> Relative two-hit N5 cycle detector (caught vistnes_strict_boundB Year 2 pid = 3198702, d = 0 to 0.01802, amplitude 28.2 insured, 133.9 ESI, $2.40M net fed); S3 evaluated on 2026-base reverse expiration rather than 2025 Tier 2; boundA Years 1 to 10 summation isolation replayed under v0.3.5 tolerances (11/31 non-NA any_source and ledger checks verified; 20 diagnostic-only quarantined boundB rows recorded exclusive conservation only).</p>
    </div>
  </section>

  <!-- TAB 4: SENSITIVITIES (S1-S4) -->
  <section id="panel-sens" class="tab-panel" role="tabpanel" aria-labelledby="tab-sens">
    <div class="prose">
      <h2>Labeled Priority 2 sensitivities (never promoted on fit)</h2>
      <p>All four Priority 2 sensitivities hold Tier 1 beta knots, eta, and employer kappa fixed while re-solving baseline shifters under each arm&apos;s own matched base. None of these arms alters the locked v0.3.10 headline. Together they isolate where the model&apos;s biggest structural leverage sits for v0.3.15.</p>
      <p>The clearest finding is S1 (budget_frac = Inf). Removing the hard 30% affordability cliff moves permanent ePTC net federal cost down by $5.02B (+$41.24B to +$36.22B), deepens benchmark silver feedback from -3.35% to -4.80%, and lowers Public Option insured from +1.50M to +1.10M, with no discrete jumps logged in those three static S1 solves (dynamic boundA and boundB paths were not tested under budget_frac = Inf). That makes a full Tier 1 + kappa refit of the affordability rule a top v0.3.15 item.</p>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">S1: Removing the Hard 30% Affordability Cliff (budget_frac = Inf)</div>
      <div class="fig-sub">Static r = 0 headline (budget_frac = 0.30, Deep Teal) vs. matched Inf base with re-solved shifters (Burnt Amber)</div>
      <div id="chart-s1"></div>
      <div class="fig-note">Source: results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv. On permanent ePTC, removing the hard cliff deepens benchmark silver feedback by 1.45 pp (-3.35% to -4.80%) and lowers net federal cost by $5.02B (+$41.24B to +$36.22B). No discrete jumps were logged across these three static S1 solves (boundA and boundB were not tested).</div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">S2: Public Option Judgment Constants (One-at-a-Time r = 0 Arms)</div>
      <div class="fig-sub">Under-65 insured gain (millions) and annual net federal cost ($B) relative to Urban/RAND static insured band (+0.16M to +1.2M)</div>
      <div id="chart-s2"></div>
      <div class="fig-note">Source: results/validation_v2/v0310/s2_po_constants_v0310.csv and s2_po_r0_audit_v0310.csv. R0 audit confirms model R0 = 1.0155 includes CSR-enhanced claims (10.95% share, L0 = 0.2516) over factor-1 premiums (Rstd0 = 0.9043 vs. CMS URR 0.842); multiplicative claims scaling cancels identically in R/R0 = Rstd/Rstd0. Headline PO stays locked and graded MISS.</div>
    </div>

    <div class="figure-wrap">
      <div class="accent-bar"></div>
      <div class="fig-title">S3 (>400% FPL Clamp) and S4 (MediKids ECD Dual-Stacking) Summary</div>
      <div class="fig-sub">Sensitivity-only diagnostics informing v0.3.15 scope</div>
      <div class="table-scroll">
        <table class="booktabs">
          <thead>
            <tr><th>Sensitivity Arm</th><th>Policy</th><th class="num">Insured</th><th class="num">ESI</th><th class="num">Net Fed</th><th>Key Structural Finding</th></tr>
          </thead>
          <tbody>
            <tr><td><strong>S3: beta_fpl_hi = 1000</strong></td><td>ePTC Perm (r = 0)</td><td class="num">+3.10M</td><td class="num">-3.96M</td><td class="num">+$43.96B</td><td>Scope deviation (&sect;6.7): tested on 2026-base reverse expiration rather than 2025 Tier 2. Deepens 2026-base &gt;400% drop by 5.98 pp (-53.58% to -59.56%; any 2025 direction is inference only) and raises age 50-64 delta share (60.0% to 62.6%).</td></tr>
            <tr><td><strong>S4: Headline ECD</strong></td><td>MediKids (0-18)</td><td class="num">+1.18M</td><td class="num">+1.32M</td><td class="num">+$30.56B</td><td>Base dual children 3.93M (g_dual = -0.111); universal eligibility adds +20.40M dual-stacked children.</td></tr>
            <tr class="hl-row"><td><strong>S4: Bundled target 1.51M</strong></td><td>MediKids (0-18)</td><td class="num">+1.03M</td><td class="num">+0.80M</td><td class="num">+$18.12B</td><td>fam_ecd_shifter = FALSE + ecd_cal_mode = "target" (g_dual = -0.589) cuts dual stacking in half to +9.96M, confirming MediKids still needs an explicit primary/secondary/ESI-bar rule in v0.3.15.</td></tr>
          </tbody>
        </table>
      </div>
    </div>
  </section>

  <!-- TAB 5: v0.3.15 ROADMAP & LOCK -->
  <section id="panel-roadmap" class="tab-panel" role="tabpanel" aria-labelledby="tab-roadmap">
    <div class="prose">
      <h2>Path from Core v0.3.10 to v0.3.15 and v0.4 Final Launch</h2>
      <p>Core v0.4 is reserved for final public launch lock. With the numerical architecture, conservation identities, CLI safety, and Option B persistence runtime now locked in v0.3.10, the next development wave (v0.3.15, detailed in <span class="code-inline">docs/v0315_handoff.md</span>) focuses strictly on the model&apos;s four open structural frontiers:</p>
      <p><strong>1. Benchmark silver feedback and multi-plan Silver differentiation.</strong> Separate the SLCSP benchmark from lowest-price Silver using CMS PUF rating-area spreads, audit marginal ePTC entrant risk scores, and re-test silver loading and Tebaldi Table 3 row 4 out of sample.</p>
      <p><strong>2. Fresh Medicaid and MediKids redesign.</strong> Define an explicit statutory MediKids coordination rule (primary, secondary, or ESI-bar) before refitting dual stacking, stage SIPP panel data for monthly work-requirement hours volatility, and diagnose the unwinding ESI transition share.</p>
      <p><strong>3. Affordability cliff (budget_frac) Tier 1 refit.</strong> Evaluate replacing the hard 0.30 cliff with Inf or a smooth sourced liquidity rule paired with a full Tier 1 beta + eta + kappa refit against literature elasticities only.</p>
      <p><strong>4. Next-stage speedups.</strong> Port the PO solve-local price-invariant cache to <span class="code-inline">mbi_eval()</span> and <span class="code-inline">eval_both()</span>, add adaptive inner tolerances on early MBI secant probes (taking the 4-policy 10-year suite under 2 hours), and evaluate an Rcpp nested-logit kernel before v0.4.</p>
    </div>

    <h3>Locked Configuration SHA-256 Fingerprints</h3>
    <div class="hash-list">
v0310_literature.R  : 19ea138818f2a2698270186c0348be10e7b1ff07bfd13eaa776807f068f0534a
v0310_persistence.R : 175fcee9b6d8bc2db60e4b1180e3b144e57335c9aea4d23c0296f0d07aa916d5
v035_literature.R   : 1b40c790a64d4661df387c50830e6434e21816d7ee1c42415480d39cf9a76ba5 (untouched)
v035_persistence.R  : 4bebe589b16da7bf300ccd5740b124ff48ae675bf8b22c5c0e5715375a592a74 (untouched)
    </div>

    <h3>Independent Governance & Peer Audit Record</h3>
    <div class="prose">
      <p>Every phase of v0.3.10 underwent independent read-only review by Claude Opus 5.6 (<span class="code-inline">t6n</span>) and OpenAI Codex Astra (<span class="code-inline">t6p</span>): Round 0 scoping, Round 1 preregistration audit, Round 2 and Round 2B code and P1 parity audits (which caught the nonexistent ledger residual field, damped-oscillation false stops in the initial cycle rule, v0.2 CLI overwrite paths, and the type/group column typo), live Phase 2 monitoring (which caught the stale pre-fix Phase 2B PID and jump-flag propagation), and Round 5 final audits archived in <span class="code-inline">docs/research/v0310/</span>.</p>
    </div>
  </section>
</div>

<script>
document.documentElement.classList.add("js");
const DATA = ', json_str, ';
const TEAL = "#0f5c66", AMBER = "#d55e00", GOLD = "#e0a81e", MUTED = "#8b95a0", INK = "#16191d", GRID = "#e6eeee";

// Accessible tab controller
const tabs = Array.from(document.querySelectorAll("nav.tabs button"));
const panels = Array.from(document.querySelectorAll(".tab-panel"));
function activateTab(id) {
  tabs.forEach(t => {
    const on = t.id === id;
    t.setAttribute("aria-selected", on ? "true" : "false");
  });
  panels.forEach(p => p.classList.toggle("active", p.getAttribute("aria-labelledby") === id));
}
tabs.forEach(t => t.addEventListener("click", () => activateTab(t.id)));

function svgEl(tag, attrs, text) {
  const el = document.createElementNS("http://www.w3.org/2000/svg", tag);
  for (const [k, v] of Object.entries(attrs || {})) el.setAttribute(k, v);
  if (text !== undefined) el.textContent = text;
  return el;
}

// 1. Runtime horizontal comparison chart
function drawRuntime() {
  const wrap = document.getElementById("chart-runtime");
  wrap.innerHTML = "";
  const rows = DATA.runtime;
  const W = 920, rowH = 50, padL = 230, padR = 255, padT = 24, padB = 26;
  const H = padT + rows.length * rowH + padB;
  const maxV = 900;
  const sx = v => padL + (v / maxV) * (W - padL - padR);
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}` });
  [0, 200, 400, 600, 800].forEach(t => {
    const x = sx(t);
    svg.appendChild(svgEl("line", { x1: x, y1: padT, x2: x, y2: H - padB, class: "chart-grid" }));
    svg.appendChild(svgEl("text", { x: x, y: H - 8, "text-anchor": "middle", class: "chart-text" }, `${t}m`));
  });
  // Direct inline legend
  svg.appendChild(svgEl("rect", { x: padL, y: 4, width: 12, height: 10, fill: MUTED }));
  svg.appendChild(svgEl("text", { x: padL + 17, y: 13, class: "chart-text" }, "Core v0.3.5"));
  svg.appendChild(svgEl("rect", { x: padL + 100, y: 4, width: 12, height: 10, fill: TEAL }));
  svg.appendChild(svgEl("text", { x: padL + 117, y: 13, class: "chart-text" }, "Core v0.3.10"));

  rows.forEach((r, i) => {
    const y0 = padT + i * rowH + 8;
    svg.appendChild(svgEl("text", { x: padL - 10, y: y0 + 18, "text-anchor": "end", class: "chart-label" }, r.label));
    svg.appendChild(svgEl("rect", { x: padL, y: y0, width: Math.max(2, sx(r.v35) - padL), height: 13, fill: MUTED }));
    svg.appendChild(svgEl("rect", { x: padL, y: y0 + 16, width: Math.max(2, sx(r.v310) - padL), height: 13, fill: TEAL }));
    const xEnd = Math.max(sx(r.v35), sx(r.v310)) + 8;
    svg.appendChild(svgEl("text", { x: xEnd, y: y0 + 11, class: "chart-text" }, `${r.v35.toFixed(1)}m -> ${r.v310.toFixed(1)}m`));
    svg.appendChild(svgEl("text", { x: xEnd, y: y0 + 26, class: "chart-text", fill: r.v310 <= r.v35 ? TEAL : AMBER }, r.note));
  });
  wrap.appendChild(svg);
}

// 2. Interactive Option B vs Option C trajectory chart
let curPol = "public_option", curMet = "net";
function drawOptB() {
  const wrap = document.getElementById("chart-optb");
  wrap.innerHTML = "";
  const d = DATA.option_b[curPol];
  const ysB = curMet === "net" ? d.b_net : curMet === "off" ? d.b_off : d.b_ins;
  const ysC = curMet === "net" ? d.c_net : curMet === "off" ? d.c_off : d.c_ins;
  const metLbl = curMet === "net" ? "Annual Net Federal Cost ($B, 2026$)" : curMet === "off" ? "Employer Offers Lost (Millions)" : "Under-65 Insured Gain (Millions)";
  document.getElementById("optb-note").textContent =
    `${d.label}: 10-yr offer-share gap = ${d.offer_gap_pp.toFixed(4)} pp (<= 1.00 pp), 10-yr net cost gap = ${d.cost_gap_pct.toFixed(4)}% (<= 1.00%), runtime ${d.speedup}, out-of-sample r = 0 cost diff = ${d.oos_net_diff >= 0 ? "+" : "-"}$${Math.abs(d.oos_net_diff).toFixed(3)}B.`;

  const W = 900, H = 320, padL = 74, padR = 135, padT = 26, padB = 42;
  const allY = ysB.concat(ysC);
  let yMin = Math.min(...allY), yMax = Math.max(...allY);
  const span = Math.max(1e-4, yMax - yMin);
  yMin -= span * 0.14; yMax += span * 0.14;
  const sx = yr => padL + ((yr - 1) / 9) * (W - padL - padR);
  const sy = v => padT + ((yMax - v) / (yMax - yMin)) * (H - padT - padB);

  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}` });
  for (let k = 0; k <= 4; k++) {
    const val = yMin + (k / 4) * (yMax - yMin);
    const y = sy(val);
    svg.appendChild(svgEl("line", { x1: padL, y1: y, x2: W - padR, y2: y, class: "chart-grid" }));
    const fmt = curMet === "net" ? `$${val.toFixed(2)}B` : `${val.toFixed(3)}M`;
    svg.appendChild(svgEl("text", { x: padL - 8, y: y + 4, "text-anchor": "end", class: "chart-text" }, fmt));
  }
  d.years.forEach(yr => {
    const x = sx(yr);
    svg.appendChild(svgEl("text", { x: x, y: H - 16, "text-anchor": "middle", class: "chart-text" }, `Yr ${yr}`));
  });
  svg.appendChild(svgEl("text", { x: padL, y: 14, class: "chart-label" }, metLbl));

  const pathB = d.years.map((yr, i) => `${i === 0 ? "M" : "L"}${sx(yr).toFixed(1)},${sy(ysB[i]).toFixed(1)}`).join(" ");
  const pathC = d.years.map((yr, i) => `${i === 0 ? "M" : "L"}${sx(yr).toFixed(1)},${sy(ysC[i]).toFixed(1)}`).join(" ");
  svg.appendChild(svgEl("path", { d: pathC, fill: "none", stroke: AMBER, "stroke-width": 2.4, "stroke-dasharray": "6 4" }));
  svg.appendChild(svgEl("path", { d: pathB, fill: "none", stroke: TEAL, "stroke-width": 2.4 }));

  d.years.forEach((yr, i) => {
    const solved = d.node_type[i] === "solved";
    svg.appendChild(svgEl("circle", {
      cx: sx(yr), cy: sy(ysB[i]), r: solved ? 5 : 3,
      fill: solved ? TEAL : "#ffffff", stroke: TEAL, "stroke-width": 1.8
    }));
  });

  // Direct end-of-line labels
  const yEndB = sy(ysB[9]), yEndC = sy(ysC[9]);
  const sep = Math.abs(yEndB - yEndC) < 14 ? (yEndB <= yEndC ? -8 : 8) : 0;
  svg.appendChild(svgEl("text", { x: W - padR + 10, y: yEndB + sep + 4, class: "chart-label", fill: TEAL }, "Option B (v0.3.10)"));
  svg.appendChild(svgEl("text", { x: W - padR + 10, y: yEndC - sep + 4, class: "chart-label", fill: AMBER }, "Option C (v0.3.5)"));
  wrap.appendChild(svg);
}

// 3. N1 Conservation log10 dot/stem plot
function drawN1() {
  const wrap = document.getElementById("chart-n1");
  wrap.innerHTML = "";
  const d = DATA.n1, n = d.labels.length;
  const W = 900, H = 300, padL = 70, padR = 30, padT = 34, padB = 68;
  const yMinLog = -14.2, yMaxLog = -11.3;
  const sx = i => padL + (i / (n - 1)) * (W - padL - padR);
  const sy = v => padT + ((yMaxLog - Math.log10(Math.max(v, 1e-15))) / (yMaxLog - yMinLog)) * (H - padT - padB);

  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}` });
  [-14, -13, -12].forEach(p => {
    const y = sy(Math.pow(10, p));
    const isGate = p === -12;
    svg.appendChild(svgEl("line", {
      x1: padL, y1: y, x2: W - padR, y2: y,
      stroke: isGate ? INK : GRID, "stroke-width": isGate ? 1.5 : 1,
      "stroke-dasharray": isGate ? "5 4" : ""
    }));
    svg.appendChild(svgEl("text", { x: padL - 8, y: y + 4, "text-anchor": "end", class: "chart-text" }, `1e${p} M`));
  });
  svg.appendChild(svgEl("text", { x: padL + 6, y: sy(1e-12) - 6, "text-anchor": "start", class: "chart-label" }, "Preregistered gate: 1e-12 M"));
  // Inline legend
  svg.appendChild(svgEl("circle", { cx: padL + 6, cy: 12, r: 4.5, fill: AMBER }));
  svg.appendChild(svgEl("text", { x: padL + 16, y: 16, class: "chart-text" }, "Legacy uncompensated sum"));
  svg.appendChild(svgEl("circle", { cx: padL + 186, cy: 12, r: 4.5, fill: TEAL }));
  svg.appendChild(svgEl("text", { x: padL + 196, y: 16, class: "chart-text" }, "v0.3.10 Neumaier sum (all 31/31 PASS)"));

  for (let i = 0; i < n; i++) {
    const x = sx(i);
    svg.appendChild(svgEl("line", { x1: x, y1: sy(d.legacy[i]), x2: x, y2: sy(d.neumaier[i]), stroke: "#cbd8d9", "stroke-width": 1.2 }));
    svg.appendChild(svgEl("circle", { cx: x, cy: sy(d.legacy[i]), r: 3.8, fill: AMBER }));
    svg.appendChild(svgEl("circle", { cx: x, cy: sy(d.neumaier[i]), r: 3.8, fill: TEAL }));
    if (i % 3 === 0 || i === n - 1) {
      svg.appendChild(svgEl("text", { x: x, y: H - 46, "text-anchor": "end", transform: `rotate(-40 ${x} ${H - 46})`, class: "chart-text" }, d.labels[i]));
    }
  }
  wrap.appendChild(svg);
}

// 4. S1 budget_frac = Inf grouped horizontal chart (Insured & Net Fed)
function drawS1() {
  const wrap = document.getElementById("chart-s1");
  wrap.innerHTML = "";
  const W = 900, H = 240, padL = 135, padR = 70, padT = 46, padB = 26;
  const mid = 450;
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}` });
  // Top legend row (cleanly separated from panel headers)
  svg.appendChild(svgEl("rect", { x: padL, y: 4, width: 11, height: 10, fill: TEAL }));
  svg.appendChild(svgEl("text", { x: padL + 16, y: 13, class: "chart-text" }, "Headline (budget_frac = 0.30)"));
  svg.appendChild(svgEl("rect", { x: padL + 205, y: 4, width: 11, height: 10, fill: AMBER }));
  svg.appendChild(svgEl("text", { x: padL + 221, y: 13, class: "chart-text" }, "S1 Sensitivity (budget_frac = Inf)"));
  // Panel headers
  svg.appendChild(svgEl("text", { x: padL, y: 34, class: "chart-label" }, "Insured Gain (Millions)"));
  svg.appendChild(svgEl("text", { x: mid + 45, y: 34, class: "chart-label" }, "Annual Net Federal Cost ($B)"));

  const sxL = v => padL + (v / 3.6) * (mid - padL - 55);
  const sxR = v => (mid + 45) + ((v + 25) / 72) * (W - (mid + 45) - padR);
  const zeroR = sxR(0);
  svg.appendChild(svgEl("line", { x1: padL, y1: padT, x2: padL, y2: H - padB, class: "chart-axis" }));
  svg.appendChild(svgEl("line", { x1: zeroR, y1: padT, x2: zeroR, y2: H - padB, class: "chart-axis" }));

  DATA.s1.forEach((r, i) => {
    const y0 = padT + i * 54 + 10;
    svg.appendChild(svgEl("text", { x: padL - 10, y: y0 + 18, "text-anchor": "end", class: "chart-label" }, r.policy));
    // Left bars
    svg.appendChild(svgEl("rect", { x: padL, y: y0, width: sxL(r.head_ins) - padL, height: 13, fill: TEAL }));
    svg.appendChild(svgEl("text", { x: sxL(r.head_ins) + 5, y: y0 + 11, class: "chart-text" }, `+${r.head_ins.toFixed(2)}M`));
    svg.appendChild(svgEl("rect", { x: padL, y: y0 + 16, width: sxL(r.inf_ins) - padL, height: 13, fill: AMBER }));
    svg.appendChild(svgEl("text", { x: sxL(r.inf_ins) + 5, y: y0 + 27, class: "chart-text" }, `+${r.inf_ins.toFixed(2)}M`));
    // Right signed bars
    const drawSigned = (val, y, col) => {
      const x1 = Math.min(zeroR, sxR(val)), w = Math.abs(sxR(val) - zeroR);
      svg.appendChild(svgEl("rect", { x: x1, y: y, width: Math.max(2, w), height: 13, fill: col }));
      const tx = val >= 0 ? sxR(val) + 5 : sxR(val) - 5;
      svg.appendChild(svgEl("text", { x: tx, y: y + 11, "text-anchor": val >= 0 ? "start" : "end", class: "chart-text" }, `${val >= 0 ? "+" : "-"}$${Math.abs(val).toFixed(2)}B`));
    };
    drawSigned(r.head_net, y0, TEAL);
    drawSigned(r.inf_net, y0 + 16, AMBER);
  });
  wrap.appendChild(svg);
}

// 5. S2 Public Option 4 arms chart
function drawS2() {
  const wrap = document.getElementById("chart-s2");
  wrap.innerHTML = "";
  const rows = DATA.s2;
  const W = 900, H = 260, padL = 205, padR = 175, padT = 28, padB = 34;
  const sx = v => padL + (v / 2.5) * (W - padL - padR);
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}` });
  // Urban/RAND target band (+0.16M to +1.20M)
  svg.appendChild(svgEl("rect", { x: sx(0.16), y: padT, width: sx(1.20) - sx(0.16), height: H - padT - padB, fill: "#e3f0f1" }));
  svg.appendChild(svgEl("text", { x: (sx(0.16) + sx(1.20)) / 2, y: padT - 7, "text-anchor": "middle", class: "chart-text", fill: TEAL }, "Urban / RAND static band (+0.16M to +1.20M)"));
  [0, 0.5, 1.0, 1.5, 2.0, 2.5].forEach(t => {
    const x = sx(t);
    svg.appendChild(svgEl("line", { x1: x, y1: padT, x2: x, y2: H - padB, class: "chart-grid" }));
    svg.appendChild(svgEl("text", { x: x, y: H - 12, "text-anchor": "middle", class: "chart-text" }, `+${t.toFixed(1)}M`));
  });
  rows.forEach((r, i) => {
    const y = padT + i * 38 + 12;
    const isHead = i === 0;
    svg.appendChild(svgEl("text", { x: padL - 10, y: y + 13, "text-anchor": "end", class: "chart-label" }, r.arm));
    svg.appendChild(svgEl("rect", { x: padL, y: y, width: sx(r.ins) - padL, height: 18, fill: isHead ? TEAL : AMBER }));
    svg.appendChild(svgEl("text", { x: sx(r.ins) + 8, y: y + 13, class: "chart-text" },
      `+${r.ins.toFixed(2)}M ins, -$${Math.abs(r.net).toFixed(2)}B, ${r.bench.toFixed(1)}% bench`));
  });
  wrap.appendChild(svg);
}

document.getElementById("sel-policy").addEventListener("change", e => { curPol = e.target.value; drawOptB(); });
document.querySelectorAll(".seg-btn").forEach(b => b.addEventListener("click", () => {
  document.querySelectorAll(".seg-btn").forEach(x => x.classList.remove("active"));
  b.classList.add("active");
  curMet = b.dataset.metric;
  drawOptB();
}));

drawRuntime();
drawOptB();
drawN1();
drawS1();
drawS2();
</script>
</body>
</html>
')

writeLines(html, "prompt_v0310_report.html")
cat(sprintf("Wrote prompt_v0310_report.html (%d bytes)\n", file.info("prompt_v0310_report.html")$size))
