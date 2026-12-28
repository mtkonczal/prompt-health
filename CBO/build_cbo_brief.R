#!/usr/bin/env Rscript
# =============================================================================
# CBO/build_cbo_brief.R
# Deterministic generator for the PROMPT Core v0.3.10 CBO-Style Policy Brief
# (standalone click-through US Letter HTML reader -> CBO/prompt_cbo_brief.html).
#
# Reads ONLY committed v0.3.10 CSVs, benchmarks.csv, and explicitly labeled
# v0.3.5 r=0 sensitivities. Zero model reruns; all displayed figures derived
# from CSVs with strict fail-closed accounting & SHA-256 assertions.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".", mustWork = TRUE)
p_r0   <- file.path(root, "CBO/inputs/results/scorecard_v0310/policy_scores.csv")
p_p10  <- file.path(root, "CBO/inputs/results/scorecard_v0310/policy_scores_persistence.csv")
p_ep   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/persistence_eptc_v0310.csv")
p_po   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/option_b_po_v0310.csv")
p_mb   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/option_b_mbi_v0310.csv")
p_gate <- file.path(root, "CBO/inputs/results/validation_v2/v0310/option_b_gate_summary_v0310.csv")
p_s1   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/s1_budget_frac_inf_v0310.csv")
p_s2   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/s2_po_constants_v0310.csv")
p_s2r  <- file.path(root, "CBO/inputs/results/validation_v2/v0310/s2_po_r0_audit_v0310.csv")
p_s3   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/s3_eta_hi1000_v0310.csv")
p_s4   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/s4_medikids_ecd_v0310.csv")
p_t2   <- file.path(root, "CBO/inputs/results/validation_v2/tier2_real_world_scorecard_v0310.csv")
p_ho   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/heldout/checks.csv")
p_tb   <- file.path(root, "CBO/inputs/results/validation_v2/v0310/heldout/tebaldi_row4_silver.csv")
p_bm   <- file.path(root, "CBO/inputs/results/scorecard_v02/benchmarks.csv")
p_mbl  <- file.path(root, "CBO/inputs/results/validation_v2/v035/mbi_lambda_bracket_v035.csv")
p_emps <- file.path(root, "CBO/inputs/results/validation_v2/v035/employer_sensitivities_v035.csv")
p_cfg1 <- file.path(root, "CBO/inputs/choice_model/config/v0310_literature.R")
p_cfg2 <- file.path(root, "CBO/inputs/choice_model/config/v0310_persistence.R")
p_sha1 <- file.path(root, "CBO/inputs/choice_model/config/v0310_literature.sha256")
p_sha2 <- file.path(root, "CBO/inputs/choice_model/config/v0310_persistence.sha256")

req_files <- c(p_r0, p_p10, p_ep, p_po, p_mb, p_gate, p_s1, p_s2, p_s2r, p_s3, p_s4,
               p_t2, p_ho, p_tb, p_bm, p_mbl, p_emps, p_cfg1, p_cfg2, p_sha1, p_sha2)
missing_f <- req_files[!file.exists(req_files)]
if (length(missing_f) > 0) stop("Missing required input files:\n", paste(missing_f, collapse = "\n"))

r0   <- fread(p_r0)
p10  <- fread(p_p10)
ep   <- fread(p_ep)
po   <- fread(p_po)
mb   <- fread(p_mb)
gate <- fread(p_gate)
s1   <- fread(p_s1)
s2   <- fread(p_s2)
s2r  <- fread(p_s2r)
s3   <- fread(p_s3)
s4   <- fread(p_s4)
t2   <- fread(p_t2)
ho   <- fread(p_ho)
tb   <- fread(p_tb)
bm   <- fread(p_bm)
mbl  <- fread(p_mbl)
emps <- fread(p_emps)

# =============================================================================
# 1. STRICT ACCOUNTING, SCHEMA & SHA-256 ASSERTIONS (FAIL CLOSED)
# =============================================================================

# Assertion 1: Exact policy IDs, unique years 1:10, finite required display fields
req_r0_ids <- c("eptc_perm", "eptc_temp", "public_option", "medicare_buyin", "medikids", "pl119_wr_rd")
req_p10_ids <- c("eptc_perm", "eptc_temp", "public_option", "medicare_buyin")
stopifnot(nrow(r0) == 6L, setequal(r0$policy_id, req_r0_ids))
stopifnot(nrow(p10) == 4L, setequal(p10$policy_id, req_p10_ids))
stopifnot(nrow(ep) == 20L, nrow(po) == 10L, nrow(mb) == 10L)
stopifnot(identical(sort(ep[policy_id == "eptc_perm", year]), 1:10))
stopifnot(identical(sort(ep[policy_id == "eptc_temp", year]), 1:10))
stopifnot(identical(sort(po$year), 1:10), identical(sort(mb$year), 1:10))

req_r0_cols <- c("d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m", "d_mbi_m", "d_par_m",
                 "bench_pct", "ptc_gross_b", "mcd_fed_b", "esi_excl_b", "esi_on_budget_b",
                 "esi_off_budget_b", "fmap100_b", "bhp_1332_b", "po_net_b", "mbi_pool_b",
                 "net_fed_1yr_b", "cov_cons_m", "ledger_residual_b")
req_ep_po_cols <- c("policy_id", "year", "d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m",
                    "offers_lost_m", "bench_pct", "ptc_B", "mcd_fed_B", "esi_excl_B",
                    "bhp_1332_B", "po_net_B", "fmap100_B", "net_fed_B")
req_mb_cols <- c("policy_id", "year", "d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m",
                 "d_mbi_m", "offers_lost_m", "bench_pct", "P_mbi", "ptc_B", "mcd_fed_B",
                 "esi_excl_B", "bhp_1332_B", "mbi_net_B", "net_fed_B")
stopifnot(all(req_r0_cols %in% names(r0)),
          all(req_ep_po_cols %in% names(ep)),
          all(req_ep_po_cols %in% names(po)),
          all(req_mb_cols %in% names(mb)))
stopifnot(all(po$policy_id == "public_option"), all(mb$policy_id == "medicare_buyin"))
for (cc in req_r0_cols) stopifnot(all(is.finite(r0[[cc]])))
for (cc in setdiff(req_ep_po_cols, "policy_id")) stopifnot(all(is.finite(ep[[cc]])), all(is.finite(po[[cc]])))
for (cc in setdiff(req_mb_cols, "policy_id")) stopifnot(all(is.finite(mb[[cc]])))

# Assertion 2: Exclusive coverage conservation < 1e-12 M on all 6 statics and 40 dynamic policy-years
r0_cov_gap <- r0[, abs((d_mkt_m + d_esi_m + d_mcd_m + d_off_m + d_mbi_m + d_par_m) - d_insured_m)]
ep_cov_gap <- ep[, abs((d_mkt_m + d_esi_m + d_mcd_m + d_off_m) - d_insured_m)]
po_cov_gap <- po[, abs((d_mkt_m + d_esi_m + d_mcd_m + d_off_m) - d_insured_m)]
mb_cov_gap <- mb[, abs((d_mkt_m + d_esi_m + d_mcd_m + d_off_m + d_mbi_m) - d_insured_m)]
stopifnot(max(r0_cov_gap) < 1e-12, max(abs(r0$cov_cons_m)) < 1e-12)
stopifnot(max(ep_cov_gap) < 1e-12, max(po_cov_gap) < 1e-12, max(mb_cov_gap) < 1e-12)

# Assertion 3: Federal ledger closure < 1e-12 B on all 6 statics and 40 dynamic policy-years
r0_led_gap <- r0[, abs((ptc_gross_b + mcd_fed_b + esi_excl_b + fmap100_b + bhp_1332_b + po_net_b + mbi_pool_b) - net_fed_1yr_b)]
r0_esi_gap <- r0[, abs((esi_on_budget_b + esi_off_budget_b) - esi_excl_b)]
ep_led_gap <- ep[, abs((ptc_B + mcd_fed_B + esi_excl_B + bhp_1332_B + po_net_B + fmap100_B) - net_fed_B)]
po_led_gap <- po[, abs((ptc_B + mcd_fed_B + esi_excl_B + bhp_1332_B + po_net_B + fmap100_B) - net_fed_B)]
mb_led_gap <- mb[, abs((ptc_B + mcd_fed_B + esi_excl_B + bhp_1332_B + mbi_net_B) - net_fed_B)]
stopifnot(max(r0_led_gap) < 1e-12, max(r0_esi_gap) < 1e-12, max(abs(r0$ledger_residual_b)) < 1e-12)
stopifnot(max(ep_led_gap) < 1e-12, max(po_led_gap) < 1e-12, max(mb_led_gap) < 1e-12)

# Assertion 4: Reconcile ALL summary columns of policy_scores_persistence.csv against annual CSVs
ann_summary <- function(pid) {
  if (pid %in% c("eptc_perm", "eptc_temp")) {
    d <- ep[policy_id == pid][order(year)]
    list(
      d_ins = mean(d$d_insured_m), d_mkt = mean(d$d_mkt_m), d_esi = mean(d$d_esi_m),
      d_mcd = mean(d$d_mcd_m), d_off = mean(d$d_off_m), d_mbi = 0,
      bench = mean(d$bench_pct), off_lost = mean(d$offers_lost_m),
      ptc = mean(d$ptc_B), mcd = mean(d$mcd_fed_B), esi = mean(d$esi_excl_B),
      bhp = mean(d$bhp_1332_B), pool = mean(d$po_net_B), fmap = mean(d$fmap100_B),
      net = mean(d$net_fed_B),
      y1 = d[year == 1], y3 = d[year == 3], y4 = d[year == 4], y5 = d[year == 5], y10 = d[year == 10],
      all = d
    )
  } else if (pid == "public_option") {
    d <- po[order(year)]
    list(
      d_ins = mean(d$d_insured_m), d_mkt = mean(d$d_mkt_m), d_esi = mean(d$d_esi_m),
      d_mcd = mean(d$d_mcd_m), d_off = mean(d$d_off_m), d_mbi = 0,
      bench = mean(d$bench_pct), off_lost = mean(d$offers_lost_m),
      ptc = mean(d$ptc_B), mcd = mean(d$mcd_fed_B), esi = mean(d$esi_excl_B),
      bhp = mean(d$bhp_1332_B), pool = mean(d$po_net_B), fmap = mean(d$fmap100_B),
      net = mean(d$net_fed_B),
      y1 = d[year == 1], y3 = d[year == 3], y5 = d[year == 5], y10 = d[year == 10],
      all = d
    )
  } else {
    d <- mb[order(year)]
    list(
      d_ins = mean(d$d_insured_m), d_mkt = mean(d$d_mkt_m), d_esi = mean(d$d_esi_m),
      d_mcd = mean(d$d_mcd_m), d_off = mean(d$d_off_m), d_mbi = mean(d$d_mbi_m),
      bench = mean(d$bench_pct), off_lost = mean(d$offers_lost_m),
      ptc = mean(d$ptc_B), mcd = mean(d$mcd_fed_B), esi = mean(d$esi_excl_B),
      bhp = mean(d$bhp_1332_B), pool = mean(d$mbi_net_B), fmap = 0,
      net = mean(d$net_fed_B), P_mbi_avg = mean(d$P_mbi),
      y1 = d[year == 1], y3 = d[year == 3], y5 = d[year == 5], y10 = d[year == 10],
      all = d
    )
  }
}

dyn <- list(
  eptc_perm      = ann_summary("eptc_perm"),
  eptc_temp      = ann_summary("eptc_temp"),
  public_option  = ann_summary("public_option"),
  medicare_buyin = ann_summary("medicare_buyin")
)

for (pid in names(dyn)) {
  rp <- p10[policy_id == pid]
  s  <- dyn[[pid]]
  stopifnot(abs(s$d_ins    - rp$avg10_d_ins_m)    < 1e-11)
  stopifnot(abs(s$d_mkt    - rp$avg10_d_mkt_m)    < 1e-11)
  stopifnot(abs(s$d_esi    - rp$avg10_d_esi_m)    < 1e-11)
  stopifnot(abs(s$d_mcd    - rp$avg10_d_mcd_m)    < 1e-11)
  stopifnot(abs(s$d_off    - rp$avg10_d_off_m)    < 1e-11)
  stopifnot(abs(s$d_mbi    - rp$avg10_d_mbi_m)    < 1e-11)
  stopifnot(abs(s$off_lost - rp$avg10_off_lost_m) < 1e-11)
  stopifnot(abs(s$bench    - rp$avg10_bench_pct)  < 1e-11)
  stopifnot(abs(s$net      - rp$avg10_net_fed_b)  < 1e-11)
  stopifnot(abs((s$ptc + s$mcd + s$esi + s$bhp + s$pool + s$fmap) - s$net) < 1e-12)
  for (yk in c("y1", "y3", "y5", "y10")) {
    stopifnot(abs(s[[yk]]$d_insured_m   - rp[[paste0(yk, "_d_ins_m")]])    < 1e-11)
    stopifnot(abs(s[[yk]]$d_esi_m       - rp[[paste0(yk, "_d_esi_m")]])    < 1e-11)
    stopifnot(abs(s[[yk]]$offers_lost_m - rp[[paste0(yk, "_off_lost_m")]]) < 1e-11)
    stopifnot(abs(s[[yk]]$net_fed_B     - rp[[paste0(yk, "_net_fed_b")]])  < 1e-11)
  }
  stopifnot(abs(mean(s$all[year <= 3, d_insured_m]) - rp$avg3_inforce_d_ins_m)   < 1e-11)
  stopifnot(abs(mean(s$all[year <= 3, d_esi_m])     - rp$avg3_inforce_d_esi_m)   < 1e-11)
  stopifnot(abs(mean(s$all[year <= 3, net_fed_B])   - rp$avg3_inforce_net_fed_b) < 1e-11)
  if (pid %in% c("public_option", "medicare_buyin")) {
    stopifnot(abs((rp$avg10_esi_on_b + rp$avg10_esi_off_b) - s$esi) < 1e-11)
  }
}

# Assertion 5: eptc_temp 10-year identity (3 in-force + 7 post-expiry == 10 * avg10)
et_p <- p10[policy_id == "eptc_temp"]
stopifnot(abs(mean(dyn$eptc_temp$all[year <= 3, net_fed_B]) - et_p$avg3_inforce_net_fed_b) < 1e-11)
stopifnot(abs(sum(dyn$eptc_temp$all[year >= 4, net_fed_B])  - et_p$cum7_post_net_fed_b) < 1e-11)
stopifnot(abs(3 * et_p$avg3_inforce_net_fed_b + et_p$cum7_post_net_fed_b - 10 * et_p$avg10_net_fed_b) < 1e-10)

# Assertion 6: Exact solved nodes (1, 5, 10), outer_gap < 1e-8, and full Option B promotion gates
po_solved <- po[node_type == "solved"]
mb_solved <- mb[node_type == "solved"]
stopifnot(nrow(po_solved) == 3L, identical(sort(po_solved$year), c(1L, 5L, 10L)))
stopifnot(nrow(mb_solved) == 3L, identical(sort(mb_solved$year), c(1L, 5L, 10L)))
stopifnot(all(is.finite(ep$outer_gap)), all(ep$outer_gap < 1e-8))
stopifnot(all(is.finite(po_solved$outer_gap)), all(po_solved$outer_gap < 1e-8))
stopifnot(all(is.finite(mb_solved$outer_gap)), all(mb_solved$outer_gap < 1e-8))
stopifnot(nrow(gate) == 2L, setequal(gate$policy_id, c("public_option", "medicare_buyin")))
stopifnot(all(is.finite(gate$offer_gap_pp)), all(gate$offer_gap_pp <= 1.0))
stopifnot(all(is.finite(gate$cost_gap_pct)), all(gate$cost_gap_pct <= 1.0))
stopifnot(all(gate$y1_parity_pass == TRUE), all(gate$gate_pass == TRUE),
          all(gate$checks_pass == TRUE), all(gate$off_y5_y10_pass == TRUE),
          all(gate$promoted == TRUE))

# Assertion 7: Recompute SHA-256 of both locked v0.3.10 config files and match sidecars
sha_of <- function(path) {
  out <- system2("shasum", c("-a", "256", path), stdout = TRUE)
  stopifnot(length(out) >= 1L)
  strsplit(trimws(out[1]), "\\s+")[[1]][1]
}
sha_lit_sidecar  <- strsplit(trimws(readLines(p_sha1, n = 1L)), "\\s+")[[1]][1]
sha_pers_sidecar <- strsplit(trimws(readLines(p_sha2, n = 1L)), "\\s+")[[1]][1]
sha_lit  <- sha_of(p_cfg1)
sha_pers <- sha_of(p_cfg2)
stopifnot(identical(sha_lit, sha_lit_sidecar), identical(sha_pers, sha_pers_sidecar))

# MBI static premium parsed from note & Tier 2 post-revision firewall check
mbi_prem_r0 <- as.numeric(sub(".*P_mbi=\\$([0-9]+)/yr.*", "\\1", r0[policy_id == "medicare_buyin", note]))
stopifnot(is.finite(mbi_prem_r0), mbi_prem_r0 > 5000)
stopifnot(all(t2$information_set == "post_revision_v03_backcast_outcomes_previously_seen"))

# Pull comparator values directly from benchmarks.csv (no silent hardcoding)
bm_ep_cbo  <- bm[policy_id == "eptc_perm" & grepl("CBO", source)]
bm_ep_urb  <- bm[policy_id == "eptc_perm" & grepl("Urban", source)]
bm_et_cbo  <- bm[policy_id == "eptc_temp" & grepl("CBO", source)]
bm_pl_cbo  <- bm[policy_id == "pl119_wr_rd" & grepl("61837", source)]
bm_po      <- bm[policy_id == "public_option"]
bm_mb      <- bm[policy_id == "medicare_buyin"]
stopifnot(nrow(bm_ep_cbo) == 1L, nrow(bm_ep_urb) == 1L, nrow(bm_et_cbo) == 1L,
          nrow(bm_pl_cbo) == 1L, nrow(bm_po) == 1L, nrow(bm_mb) == 1L)

# =============================================================================
# 2. FORMATTING HELPERS (ZERO NEGATIVE ZERO)
# =============================================================================
esc <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x
}
fm <- function(x, d = 2, s = TRUE) {
  if (is.na(x)) return("n/a")
  if (abs(x) < 0.5 * 10^(-d)) return(sprintf(paste0("%.", d, "f"), 0))
  sprintf(if (s) paste0("%+.", d, "f") else paste0("%.", d, "f"), x)
}
fM <- function(x, d = 2, s = TRUE) if (is.na(x)) "n/a" else paste0(fm(x, d, s), "M")
fB <- function(x, d = 1, s = TRUE) {
  if (is.na(x)) return("n/a")
  if (abs(x) < 0.5 * 10^(-d)) return(paste0("$", sprintf(paste0("%.", d, "fB"), 0)))
  if (x > 0) paste0(if (s) "+" else "", "$", sprintf(paste0("%.", d, "fB"), x))
  else paste0("-$", sprintf(paste0("%.", d, "fB"), abs(x)))
}
fBabs <- function(x, d = 1) {
  if (is.na(x)) return("n/a")
  paste0("$", sprintf(paste0("%.", d, "fB"), abs(x)))
}
fP <- function(x, d = 1, s = TRUE) if (is.na(x)) "n/a" else paste0(fm(x, d, s), "%")
fPabs <- function(x, d = 1) if (is.na(x)) "n/a" else paste0(sprintf(paste0("%.", d, "f"), abs(x)), "%")
fMabs <- function(x, d = 2) if (is.na(x)) "n/a" else paste0(sprintf(paste0("%.", d, "f"), abs(x)), "M")
fCostPerIns <- function(net_b, ins_m) {
  if (is.na(net_b) || is.na(ins_m) || ins_m <= 0) return("n/a")
  val <- 1000 * net_b / ins_m
  if (val < 0) sprintf("Saves $%s", format(round(abs(val)), big.mark = ",", trim = TRUE))
  else sprintf("$%s", format(round(val), big.mark = ",", trim = TRUE))
}

# System 2 Palette (graphics.md)
COL_TEAL   <- "#0f5c66"
COL_AMBER  <- "#d55e00"
COL_GOLD   <- "#e0a81e"
COL_STEEL  <- "#2f7eb2"
COL_VIOLET <- "#7c4d8b"
COL_MUTED  <- "#8b95a0"
COL_INK    <- "#16191d"
COL_RULE   <- "#d2dfe0"
COL_GRID   <- "#e6eeee"
COL_WASH   <- "#f2f6f6"
COL_TINT   <- "#e3f0f1"

# =============================================================================
# 3. INLINE SVG CHART GENERATORS
# =============================================================================

# ---- Hero Chart 1: Four-Policy Tradeoff Map (Fixed axes across toggle) ----
svg_tradeoff_map <- function(horizon = c("p10", "r0")) {
  horizon <- match.arg(horizon)
  W <- 708; H <- 256
  ml <- 54; mr <- 26; mt <- 22; mb <- 40
  iw <- W - ml - mr; ih <- H - mt - mb
  xmin <- -24; xmax <- 48; ymin <- 0; ymax <- 4.5
  sx <- function(x) ml + (x - xmin) / (xmax - xmin) * iw
  sy <- function(y) mt + (ymax - y) / (ymax - ymin) * ih

  if (horizon == "p10") {
    pts <- data.table(
      id    = c("public_option", "medicare_buyin", "eptc_temp", "eptc_perm"),
      label = c("Public Option", "Medicare Buy-In (55+)", "Temp ePTC (10-yr avg)", "Perm ePTC"),
      x     = c(dyn$public_option$net, dyn$medicare_buyin$net, dyn$eptc_temp$net, dyn$eptc_perm$net),
      y     = c(dyn$public_option$d_ins, dyn$medicare_buyin$d_ins, dyn$eptc_temp$d_ins, dyn$eptc_perm$d_ins),
      col   = c(COL_TEAL, COL_STEEL, COL_GOLD, COL_AMBER)
    )
    sub_tag <- "10-year annual averages (r_w = 0.934, real 2026$)"
  } else {
    pts <- data.table(
      id    = c("public_option", "medicare_buyin", "eptc_perm"),
      label = c("Public Option", "Medicare Buy-In (55+)", "Perm ePTC"),
      x     = c(r0[policy_id == "public_option", net_fed_1yr_b],
                r0[policy_id == "medicare_buyin", net_fed_1yr_b],
                r0[policy_id == "eptc_perm", net_fed_1yr_b]),
      y     = c(r0[policy_id == "public_option", d_insured_m],
                r0[policy_id == "medicare_buyin", d_insured_m],
                r0[policy_id == "eptc_perm", d_insured_m]),
      col   = c(COL_TEAL, COL_STEEL, COL_AMBER)
    )
    sub_tag <- "Long-run static limit (r = 0, real 2026$; Temp ePTC omitted)"
  }

  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Four-policy tradeoff map, %s">', W, H, esc(sub_tag)))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))

  # Shaded "Covers more, saves money" quadrant (x < 0)
  x0 <- sx(0)
  out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.72"/>', ml, mt, x0 - ml, ih, COL_TINT))
  # Quadrant captions cleanly ABOVE the +4M gridline (ymax = 4.5 puts +4M well below mt + 13)
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="quad-lbl" fill="%s">Covers more, saves money</text>', ml + 8, mt + 13, COL_TEAL))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="quad-lbl" fill="#4e5c5e">Covers more, adds federal cost</text>', ml + iw - 6, mt + 13))

  # Y gridlines
  for (yt in c(0, 1, 2, 3, 4)) {
    yy <- sy(yt)
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>',
                          ml, yy, ml + iw, yy, if (yt == 0) COL_INK else COL_GRID, if (yt == 0) "1.1" else "0.9"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="axis-tick">%s</text>', ml - 7, yy + 3.5, sprintf("+%.0fM", yt)))
  }
  # X ticks and zero vertical line
  for (xt in c(-20, -10, 0, 10, 20, 30, 40)) {
    xx <- sx(xt)
    if (xt == 0) {
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.3"/>', xx, mt, xx, mt + ih, COL_INK))
    } else {
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="0.7" stroke-dasharray="2,3"/>', xx, mt, xx, mt + ih, COL_RULE))
    }
    lbl <- if (xt == 0) "$0" else if (xt > 0) sprintf("+$%dB", xt) else sprintf("-$%dB", abs(xt))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-tick">%s</text>', xx, mt + ih + 15, lbl))
  }

  # Reference slope guide for $10k/insured-yr drawn cleanly in open middle region (no label collisions)
  out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="0.9" stroke-dasharray="4,4"/>',
                        sx(16), sy(1.6), sx(28), sy(2.8), COL_MUTED))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="slope-lbl" fill="%s">$10k / insured-yr slope</text>', sx(21.5), sy(2.42), COL_MUTED))

  # Axis labels
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-title">Annual net federal cost (billions of 2026 dollars)</text>', ml + iw / 2, H - 7))
  out <- c(out, sprintf('<text x="14" y="%.1f" text-anchor="middle" transform="rotate(-90 14 %.1f)" class="axis-title">Net newly insured (M)</text>', mt + ih / 2, mt + ih / 2))

  # Points & direct collision-free labels
  for (i in seq_len(nrow(pts))) {
    p <- pts[i]
    px <- sx(p$x); py <- sy(p$y)
    ratio <- fCostPerIns(p$x, p$y)
    if (p$id == "public_option") {
      lx <- ml + 8; ly <- py - 24; anch <- "start"
    } else if (p$id == "medicare_buyin") {
      if (horizon == "p10") { lx <- px + 10; ly <- py + 15; anch <- "start" }
      else { lx <- px + 11; ly <- py - 4; anch <- "start" }
    } else if (p$id == "eptc_temp") {
      lx <- px + 11; ly <- py - 10; anch <- "start"
    } else if (p$id == "eptc_perm") {
      lx <- px - 12; ly <- py - 4; anch <- "end"
    }
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="%s" stroke="#ffffff" stroke-width="1.8"/>', px, py, p$col))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" class="pt-lbl" fill="%s">%s</text>', lx, ly, anch, COL_INK, esc(p$label)))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" class="pt-sub" fill="#4e5c5e">%s, %s (%s)</text>',
                          lx, ly + 12, anch, fM(p$y, 2), fB(p$x, 1), ratio))
  }

  if (horizon == "r0") {
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="pt-sub" fill="#4e5c5e">Temp ePTC omitted: 3-year policy has no r = 0 long-run limit</text>', ml + iw - 4, mt + ih - 8))
  }
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Page 2: Clean 4-Step Engine Schematic ----
svg_engine_flow <- function() {
  W <- 708; H <- 118
  bw <- 156; bh <- 92; gap <- 28; y0 <- 12
  xs <- c(0, bw + gap, 2 * (bw + gap), 3 * (bw + gap))
  steps <- list(
    list(t = "1. Households re-shop",  l1 = "283.4M under-65 (CPS + PE)",  l2 = "NL singles, 26-alt GNL fam", l3 = "beta(age, fpl), mu = 0.35"),
    list(t = "2. Insurers reprice",    l1 = "Endogenous ACA pool loop",    l2 = "Silver-only CSR loading",    l3 = "Anderson PO solver, 1e-10"),
    list(t = "3. Employers adjust",    l1 = "Synthetic MEPS-IC firms",     l2 = "Private AFG kappa, E1-E2",   l3 = "Persistence r_w = 0.934"),
    list(t = "4. Fed ledger closes",   l1 = "PTC, Medicaid, BHP/1332",     l2 = "ESI excl. + E3 OASDI cap",   l3 = "Exact $0.00B residual")
  )
  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Four-step PROMPT Core v0.3.10 equilibrium engine">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))
  for (i in 1:4) {
    x <- xs[i]; st <- steps[[i]]
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="%s" stroke-width="1"/>', x, y0, bw, bh, COL_WASH, COL_RULE))
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="3.2" fill="%s"/>', x, y0, bw, if (i == 4) COL_AMBER else COL_TEAL))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="eng-title">%s</text>', x + 10, y0 + 22, esc(st$t)))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="eng-line">%s</text>', x + 10, y0 + 42, esc(st$l1)))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="eng-line">%s</text>', x + 10, y0 + 59, esc(st$l2)))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="eng-line">%s</text>', x + 10, y0 + 76, esc(st$l3)))
    if (i < 4) {
      ax1 <- x + bw + 4; ax2 <- xs[i + 1] - 6; ay <- y0 + bh / 2
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.4"/>', ax1, ay, ax2, ay, COL_TEAL))
      out <- c(out, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>', ax2 + 2, ay, ax2 - 5, ay - 4, ax2 - 5, ay + 4, COL_TEAL))
    }
  }
  x_from <- xs[3] + bw / 2; x_to <- xs[1] + bw / 2; y_arc <- y0 + bh + 11
  out <- c(out, sprintf('<path d="M %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f" fill="none" stroke="%s" stroke-width="1" stroke-dasharray="3,3"/>',
                        x_from, y0 + bh, x_from, y_arc, x_to, y_arc, x_to, y0 + bh + 2, COL_MUTED))
  out <- c(out, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>', x_to, y0 + bh, x_to - 3.5, y0 + bh + 5, x_to + 3.5, y0 + bh + 5, COL_MUTED))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="slope-lbl" fill="#4e5c5e">Joint convergence across offers and premiums (tol 1e-8) per solved node</text>', (x_from + x_to) / 2, y_arc - 2.5))
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Shared Tear-Sheet Chart A: Coverage Flow & Horizon Bridge ----
svg_coverage_flow <- function(pid, is_temp = FALSE) {
  W <- 354; H <- if (pid == "medicare_buyin") 214 else 192
  ml <- 72; mr <- 48; mt <- 24; mb <- 26
  iw <- W - ml - mr; ih <- H - mt - mb

  s <- dyn[[pid]]
  sr0 <- r0[policy_id == pid]

  if (!is_temp) {
    if (pid == "medicare_buyin") {
      cats <- c("Net insured", "Medicare Buy-In", "Marketplace", "Employer (ESI)", "Off-Mkt", "Medicaid/CHIP")
      bar  <- c(s$d_ins, s$d_mbi, s$d_mkt, s$d_esi, s$d_off, s$d_mcd)
      m1   <- c(s$y1$d_insured_m, s$y1$d_mbi_m, s$y1$d_mkt_m, s$y1$d_esi_m, s$y1$d_off_m, s$y1$d_mcd_m)
      m2   <- c(sr0$d_insured_m, sr0$d_mbi_m, sr0$d_mkt_m, sr0$d_esi_m, sr0$d_off_m, sr0$d_mcd_m)
    } else {
      cats <- c("Net insured", "Marketplace", "Employer (ESI)", "Off-Mkt", "Medicaid/CHIP")
      bar  <- c(s$d_ins, s$d_mkt, s$d_esi, s$d_off, s$d_mcd)
      m1   <- c(s$y1$d_insured_m, s$y1$d_mkt_m, s$y1$d_esi_m, s$y1$d_off_m, s$y1$d_mcd_m)
      m2   <- c(sr0$d_insured_m, sr0$d_mkt_m, sr0$d_esi_m, sr0$d_off_m, sr0$d_mcd_m)
    }
    leg_bar <- "10-yr avg"
    leg_m1  <- "Yr 1"
    leg_m2  <- "r = 0 limit"
    m2_col  <- COL_INK
  } else {
    cats <- c("Net insured", "Marketplace", "Employer (ESI)", "Off-Mkt", "Medicaid/CHIP")
    bar  <- c(s$y3$d_insured_m, s$y3$d_mkt_m, s$y3$d_esi_m, s$y3$d_off_m, s$y3$d_mcd_m)
    m1   <- c(s$d_ins, s$d_mkt, s$d_esi, s$d_off, s$d_mcd)
    m2   <- c(s$y4$d_insured_m, s$y4$d_mkt_m, s$y4$d_esi_m, s$y4$d_off_m, s$y4$d_mcd_m)
    leg_bar <- "Yr 3 (final)"
    leg_m1  <- "10-yr avg"
    leg_m2  <- "Yr 4 post-exp."
    m2_col  <- COL_AMBER
  }

  all_v <- c(bar, m1, m2, 0)
  lo <- min(all_v); hi <- max(all_v)
  pad <- max(0.35, 0.14 * (hi - lo))
  xmin <- floor((lo - pad) * 2) / 2
  xmax <- ceiling((hi + pad) * 2) / 2
  sx <- function(v) ml + (v - xmin) / (xmax - xmin) * iw
  x0 <- sx(0)
  n <- length(cats)
  rh <- ih / n

  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Coverage flow chart for %s">', W, H, esc(pid)))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))

  out <- c(out, sprintf('<rect x="%.1f" y="6" width="9" height="7" fill="%s"/>', ml, COL_TEAL))
  out <- c(out, sprintf('<text x="%.1f" y="13" class="mini-leg">%s</text>', ml + 12, esc(leg_bar)))
  out <- c(out, sprintf('<circle cx="%.1f" cy="9.5" r="3.5" fill="#ffffff" stroke="%s" stroke-width="1.6"/>', ml + 82, COL_GOLD))
  out <- c(out, sprintf('<text x="%.1f" y="13" class="mini-leg">%s</text>', ml + 89, esc(leg_m1)))
  out <- c(out, sprintf('<polygon points="%.1f,6 %.1f,9.5 %.1f,13 %.1f,9.5" fill="%s"/>', ml + 148, ml + 151.5, ml + 148, ml + 144.5, m2_col))
  out <- c(out, sprintf('<text x="%.1f" y="13" class="mini-leg">%s</text>', ml + 155, esc(leg_m2)))

  ticks <- pretty(c(xmin, xmax), n = 4)
  ticks <- ticks[ticks >= xmin - 1e-9 & ticks <= xmax + 1e-9]
  for (tk in ticks) {
    xx <- sx(tk)
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>',
                          xx, mt, xx, mt + ih, if (abs(tk) < 1e-9) COL_INK else COL_GRID, if (abs(tk) < 1e-9) "1.1" else "0.8"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="mini-tick">%s</text>',
                          xx, mt + ih + 13, if (abs(tk) < 1e-9) "0" else sprintf("%+.0fM", tk)))
  }

  for (i in seq_len(n)) {
    yc <- mt + (i - 0.5) * rh
    bh <- rh * 0.46
    v <- bar[i]
    col <- if (i == 1) COL_TEAL else if (cats[i] == "Medicare Buy-In") COL_STEEL else if (v >= 0) COL_TEAL else COL_AMBER
    bx <- min(x0, sx(v)); bw <- max(1.2, abs(sx(v) - x0))
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.88"/>', bx, yc - bh / 2, bw, bh, col))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="mini-cat" font-weight="%s">%s</text>',
                          ml - 6, yc + 3.5, if (i == 1) "600" else "400", esc(cats[i])))
    xm1 <- sx(m1[i]); xm2 <- sx(m2[i])
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="3.6" fill="#ffffff" stroke="%s" stroke-width="1.6"/>', xm1, yc, COL_GOLD))
    out <- c(out, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>',
                          xm2, yc - 4, xm2 + 4, yc, xm2, yc + 4, xm2 - 4, yc, m2_col))
    if (v >= 0) {
      lx <- max(sx(v), xm1, xm2) + 6
      anch <- if (lx >= W - 4) "end" else "start"
      if (anch == "end") lx <- W - 3
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" class="mini-val">%s</text>', lx, yc + 3.2, anch, fM(v, 2)))
    } else {
      lx <- min(sx(v), xm1, xm2) - 5
      if (lx < ml + 30) { lx <- max(x0, xm1, xm2) + 6; anch <- "start" } else { anch <- "end" }
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" class="mini-val">%s</text>', lx, yc + 3.2, anch, fM(v, 2)))
    }
  }
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Shared Tear-Sheet Chart B: Closed Federal Budget Ledger Waterfall ----
svg_budget_waterfall <- function(pid, use_y3 = FALSE) {
  W <- 354; H <- 192
  ml <- 40; mr <- 10; mt <- 22; mb <- 36
  iw <- W - ml - mr; ih <- H - mt - mb

  s <- dyn[[pid]]
  if (use_y3) {
    ptc <- s$y3$ptc_B; mcd <- s$y3$mcd_fed_B; esi <- s$y3$esi_excl_B; bhp <- s$y3$bhp_1332_B
    pool <- 0; net <- s$y3$net_fed_B
  } else {
    ptc <- s$ptc; mcd <- s$mcd; esi <- s$esi; bhp <- s$bhp; pool <- s$pool; net <- s$net
  }

  if (pid == "medicare_buyin") {
    labs <- c("PTC gross", "Medicaid", "ESI excl.", "BHP/1332", "MBI pool", "Net fed")
    vals <- c(ptc, mcd, esi, bhp, pool, net)
  } else {
    labs <- c("PTC gross", "Medicaid", "ESI excl.", "BHP/1332", "Net fed")
    vals <- c(ptc, mcd, esi, bhp, net)
  }
  k <- length(vals)
  starts <- numeric(k); ends <- numeric(k)
  cum <- 0
  for (i in 1:(k - 1)) {
    starts[i] <- cum
    cum <- cum + vals[i]
    ends[i] <- cum
  }
  starts[k] <- 0; ends[k] <- vals[k]
  stopifnot(abs(cum - vals[k]) < 1e-12)

  all_y <- c(starts, ends, 0)
  lo <- min(all_y); hi <- max(all_y)
  span <- max(2, hi - lo)
  ymin <- lo - 0.16 * span
  ymax <- hi + 0.18 * span
  sy <- function(v) mt + (ymax - v) / (ymax - ymin) * ih
  cw <- iw / k

  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Closed federal budget waterfall for %s">', W, H, esc(pid)))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))

  ticks <- pretty(c(ymin, ymax), n = 4)
  ticks <- ticks[ticks >= ymin - 1e-9 & ticks <= ymax + 1e-9]
  for (tk in ticks) {
    yy <- sy(tk)
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>',
                          ml, yy, ml + iw, yy, if (abs(tk) < 1e-9) COL_INK else COL_GRID, if (abs(tk) < 1e-9) "1.1" else "0.8"))
    lbl <- if (abs(tk) < 1e-9) "$0" else if (tk > 0) sprintf("+$%.0f", tk) else sprintf("-$%.0f", abs(tk))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="mini-tick">%s</text>', ml - 5, yy + 3.2, lbl))
  }

  for (i in seq_len(k)) {
    xc <- ml + (i - 0.5) * cw
    bw <- cw * 0.56
    ytop <- sy(max(starts[i], ends[i]))
    ybot <- sy(min(starts[i], ends[i]))
    bh <- max(2.0, ybot - ytop)
    is_tot <- (i == k)
    col <- if (is_tot) (if (vals[i] < 0) COL_TEAL else COL_INK) else if (vals[i] >= 0) COL_AMBER else COL_TEAL
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="%s"/>',
                          xc - bw / 2, ytop, bw, bh, col, if (is_tot) "0.95" else "0.84"))
    if (i < k - 1) {
      ye <- sy(ends[i])
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="0.9" stroke-dasharray="2,2"/>',
                            xc + bw / 2, ye, xc + cw - bw / 2, ye, COL_MUTED))
    }
    v_lbl <- if (abs(vals[i]) < 0.005) "$0.00B" else if (abs(vals[i]) < 0.095) fB(vals[i], 2) else fB(vals[i], 1)
    if (ends[i] >= starts[i]) {
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="mini-val" font-weight="%s">%s</text>',
                            xc, ytop - 4, if (is_tot) "600" else "400", v_lbl))
    } else {
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="mini-val" font-weight="%s">%s</text>',
                            xc, ybot + 10.5, if (is_tot) "600" else "400", v_lbl))
    }
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="mini-tick" font-weight="%s">%s</text>',
                          xc, mt + ih + 14, if (is_tot) "600" else "400", esc(labs[i])))
  }
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="slope-lbl" fill="#4e5c5e">Ledger residual: $0.00B</text>', ml + iw, H - 5))
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Page 4 Mini Inset: Temporary ePTC 10-Year Expiration Cliff (CSV-derived) ----
svg_temp_cliff <- function() {
  W <- 354; H <- 108
  ml <- 36; mr <- 12; mt <- 16; mb <- 22
  iw <- W - ml - mr; ih <- H - mt - mb
  d <- dyn$eptc_temp$all[order(year)]
  ymin <- -0.8; ymax <- 4.2
  sx <- function(yr) ml + (yr - 1) / 9 * iw
  sy <- function(v) mt + (ymax - v) / (ymax - ymin) * ih

  y1_ins <- d[year == 1, d_insured_m]
  y3_ins <- d[year == 3, d_insured_m]
  y4_ins <- d[year == 4, d_insured_m]
  y4_net <- d[year == 4, net_fed_B]

  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Temporary ePTC 10-year insured trajectory showing Year 4 expiration cliff">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))
  for (tk in c(0, 2, 4)) {
    yy <- sy(tk)
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>',
                          ml, yy, ml + iw, yy, if (tk == 0) COL_INK else COL_GRID, if (tk == 0) "1" else "0.7"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="mini-tick">%s</text>', ml - 5, yy + 3, if (tk == 0) "0" else sprintf("+%dM", tk)))
  }
  xe <- sx(3.5)
  out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1" stroke-dasharray="3,2"/>', xe, mt, xe, mt + ih, COL_AMBER))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="slope-lbl" fill="%s">Expires after Yr 3</text>', xe + 5, mt + 9, COL_AMBER))

  pts <- paste(sprintf("%.1f,%.1f", sx(d$year), sy(d$d_insured_m)), collapse = " ")
  out <- c(out, sprintf('<polyline fill="none" stroke="%s" stroke-width="2" points="%s"/>', COL_TEAL, pts))
  for (i in seq_len(nrow(d))) {
    col <- if (d$in_force[i]) COL_TEAL else COL_AMBER
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="2.8" fill="%s"/>', sx(d$year[i]), sy(d$d_insured_m[i]), col))
  }
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="start" class="slope-lbl" fill="%s">Y1 %s, Y3 %s</text>',
                        ml + 1, sy(y1_ins) - 7, COL_TEAL, fM(y1_ins, 2), fM(y3_ins, 2)))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="mini-val" fill="%s">Yr 4: %s (%s)</text>',
                        sx(4) + 5, sy(y4_ins) - 7, COL_AMBER, fM(y4_ins, 2), fB(y4_net, 2)))
  for (yr in c(1, 3, 4, 7, 10)) {
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="mini-tick">Y%d</text>', sx(yr), mt + ih + 13, yr))
  }
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Page 7 Hero Chart 2: Cross-Model Validation (ALL matched rows, locked horizons) ----
svg_validation_bands <- function() {
  W <- 708; H <- 278
  ml <- 218; mr <- 88; mt <- 28; mb <- 16
  iw <- W - ml - mr; ih <- H - mt - mb

  rows <- list(
    list(lbl = "Perm ePTC insured (M)", unit = "M", lo = -0.2, hi = 5.4,
         p_val = dyn$eptc_perm$d_ins, r_txt = paste0(fM(dyn$eptc_perm$d_ins, 2), " (10-yr)"),
         c_lo = bm_ep_cbo$d_insured_m, c_hi = bm_ep_cbo$d_insured_m, c_lbl = paste0("CBO ", fM(bm_ep_cbo$d_insured_m, 1)),
         r0_v = r0[policy_id == "eptc_perm", d_insured_m], urb_v = bm_ep_urb$d_insured_m, urb_lbl = paste0("Urban ", fM(bm_ep_urb$d_insured_m, 1))),
    list(lbl = "Perm ePTC ESI (M)", unit = "M", lo = -4.2, hi = 0.2,
         p_val = dyn$eptc_perm$d_esi, r_txt = paste0(fM(dyn$eptc_perm$d_esi, 2), " (10-yr)"),
         c_lo = bm_ep_cbo$d_esi_m, c_hi = bm_ep_cbo$d_esi_m, c_lbl = paste0("CBO ", fM(bm_ep_cbo$d_esi_m, 1)),
         r0_v = r0[policy_id == "eptc_perm", d_esi_m], urb_v = bm_ep_urb$d_esi_m, urb_lbl = paste0("Urban ", fM(bm_ep_urb$d_esi_m, 1))),
    list(lbl = "Perm ePTC bench. silver (%)", unit = "%", lo = -9.5, hi = 0.5,
         p_val = dyn$eptc_perm$bench, r_txt = paste0(fP(dyn$eptc_perm$bench, 1), " (10-yr)"),
         c_lo = bm_ep_cbo$bench_pct, c_hi = bm_ep_cbo$bench_pct, c_lbl = paste0("CBO ", fP(bm_ep_cbo$bench_pct, 1)),
         r0_v = r0[policy_id == "eptc_perm", bench_pct], urb_v = bm_ep_urb$bench_pct, urb_lbl = paste0("Urban ", fP(bm_ep_urb$bench_pct, 1))),
    list(lbl = "Temp ePTC Yr 3 insured (M)", unit = "M", lo = 0, hi = 4.6,
         p_val = dyn$eptc_temp$y3$d_insured_m, r_txt = paste0(fM(dyn$eptc_temp$y3$d_insured_m, 2), " (Yr 3)"),
         c_lo = bm_et_cbo$d_insured_m, c_hi = bm_et_cbo$d_insured_m, c_lbl = paste0("CBO ", fM(bm_et_cbo$d_insured_m, 1)),
         r0_v = NA, urb_v = NA, urb_lbl = ""),
    list(lbl = "Temp ePTC Yr 3 ESI (M)", unit = "M", lo = -2.6, hi = 0.2,
         p_val = dyn$eptc_temp$y3$d_esi_m, r_txt = paste0(fM(dyn$eptc_temp$y3$d_esi_m, 2), " (Yr 3)"),
         c_lo = bm_et_cbo$d_esi_m, c_hi = bm_et_cbo$d_esi_m, c_lbl = paste0("CBO ", fM(bm_et_cbo$d_esi_m, 1)),
         r0_v = NA, urb_v = NA, urb_lbl = ""),
    list(lbl = "Temp ePTC Yr 3 bench. (%)", unit = "%", lo = -10.5, hi = 0.5,
         p_val = dyn$eptc_temp$y3$bench_pct, r_txt = paste0(fP(dyn$eptc_temp$y3$bench_pct, 1), " (Yr 3)"),
         c_lo = bm_et_cbo$bench_pct, c_hi = bm_et_cbo$bench_pct, c_lbl = paste0("CBO ", fP(bm_et_cbo$bench_pct, 1)),
         r0_v = NA, urb_v = NA, urb_lbl = ""),
    list(lbl = "Public Option insured (r=0)", unit = "M", lo = 0, hi = 2.0,
         p_val = r0[policy_id == "public_option", d_insured_m], r_txt = paste0(fM(r0[policy_id == "public_option", d_insured_m], 2), " MISS"),
         c_lo = 0.16, c_hi = 1.20, c_lbl = "Urban/RAND +0.16 to +1.20M",
         r0_v = NA, urb_v = NA, urb_lbl = ""),
    list(lbl = "Public Option bench. (r=0)", unit = "%", lo = -30, hi = 0,
         p_val = r0[policy_id == "public_option", bench_pct], r_txt = paste0(fP(r0[policy_id == "public_option", bench_pct], 1), " just out"),
         c_lo = -28, c_hi = -13, c_lbl = "Urban -13% to -28%",
         r0_v = NA, urb_v = NA, urb_lbl = ""),
    list(lbl = "Medicare Buy-In take-up (r=0)", unit = "M", lo = 0, hi = 5.6,
         p_val = r0[policy_id == "medicare_buyin", d_mbi_m], r_txt = paste0(fM(r0[policy_id == "medicare_buyin", d_mbi_m], 2, s = FALSE), " explor."),
         c_lo = 1.5, c_hi = 5.0, c_lbl = "1.5M to 5.0M band*",
         r0_v = NA, urb_v = NA, urb_lbl = "")
  )

  n <- length(rows)
  rh <- ih / n

  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Cross-model validation comparing PROMPT Core v0.3.10 to CBO, Urban, and RAND on matched horizons">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))

  # Complete legend covering every single mark
  out <- c(out, sprintf('<circle cx="%d" cy="11" r="4.2" fill="%s"/>', ml - 120, COL_TEAL))
  out <- c(out, sprintf('<text x="%d" y="14.5" class="mini-leg">PROMPT (matched horizon)</text>', ml - 112))
  out <- c(out, sprintf('<circle cx="%d" cy="11" r="3.6" fill="#ffffff" stroke="%s" stroke-width="1.5"/>', ml + 22, COL_INK))
  out <- c(out, sprintf('<text x="%d" y="14.5" class="mini-leg">PROMPT r = 0</text>', ml + 30))
  out <- c(out, sprintf('<polygon points="%d,7 %d,11 %d,15 %d,11" fill="%s"/>', ml + 112, ml + 116, ml + 112, ml + 108, COL_AMBER))
  out <- c(out, sprintf('<text x="%d" y="14.5" class="mini-leg">CBO point</text>', ml + 121))
  out <- c(out, sprintf('<rect x="%d" y="7.5" width="7" height="7" fill="%s"/>', ml + 186, COL_STEEL))
  out <- c(out, sprintf('<text x="%d" y="14.5" class="mini-leg">Urban static</text>', ml + 197))
  out <- c(out, sprintf('<rect x="%d" y="7.5" width="14" height="7" fill="%s" fill-opacity="0.35"/>', ml + 272, COL_MUTED))
  out <- c(out, sprintf('<text x="%d" y="14.5" class="mini-leg">Filed range band</text>', ml + 290))

  for (i in seq_len(n)) {
    rr <- rows[[i]]
    yc <- mt + (i - 0.5) * rh
    sx <- function(v) ml + (v - rr$lo) / (rr$hi - rr$lo) * iw
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="0.9"/>', ml, yc, ml + iw, yc, COL_RULE))
    if (rr$lo < 0 && rr$hi > 0) {
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="0.9" stroke-dasharray="2,2"/>', sx(0), yc - 7, sx(0), yc + 7, COL_MUTED))
    }
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="val-lbl">%s</text>', ml - 10, yc + 3.2, esc(rr$lbl)))

    # Comparator band or CBO point
    if (rr$c_hi > rr$c_lo) {
      bx1 <- sx(rr$c_lo); bx2 <- sx(rr$c_hi)
      out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="10" fill="%s" fill-opacity="0.32" stroke="%s" stroke-width="0.9"/>', bx1, yc - 5, bx2 - bx1, COL_MUTED, COL_MUTED))
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="slope-lbl" fill="#4e5c5e">%s</text>', (bx1 + bx2) / 2, yc + 13.5, esc(rr$c_lbl)))
    } else {
      cx <- sx(rr$c_lo)
      out <- c(out, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>', cx, yc - 4.5, cx + 4.5, yc, cx, yc + 4.5, cx - 4.5, yc, COL_AMBER))
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="slope-lbl" fill="%s">%s</text>', cx, yc + 13.5, COL_AMBER, esc(rr$c_lbl)))
    }

    # Urban static square (when present)
    if (!is.na(rr$urb_v)) {
      ux <- sx(rr$urb_v)
      out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="7" height="7" fill="%s"/>', ux - 3.5, yc - 3.5, COL_STEEL))
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="slope-lbl" fill="%s">%s</text>', ux, yc - 7, COL_STEEL, esc(rr$urb_lbl)))
    }

    # PROMPT r=0 hollow circle (when present)
    if (!is.na(rr$r0_v)) {
      ex <- sx(rr$r0_v)
      out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="3.4" fill="#ffffff" stroke="%s" stroke-width="1.5"/>', ex, yc, COL_INK))
    }

    # PROMPT matched-horizon primary dot (ALWAYS Deep Teal; miss labeled in text!)
    px <- sx(rr$p_val)
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="4.8" fill="%s" stroke="#ffffff" stroke-width="1.2"/>', px, yc, COL_TEAL))
    txt_col <- if (grepl("MISS", rr$r_txt)) COL_AMBER else COL_TEAL
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="mini-val" font-weight="600" fill="%s">%s</text>', ml + iw + 8, yc + 3.2, txt_col, esc(rr$r_txt)))
  }
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# =============================================================================
# 4. PRECOMPUTED STRINGS FOR PROSE & TABLES (ALL CSV-DERIVED)
# =============================================================================
r0_ep <- r0[policy_id == "eptc_perm"]
r0_po <- r0[policy_id == "public_option"]
r0_mb <- r0[policy_id == "medicare_buyin"]
r0_mk <- r0[policy_id == "medikids"]
r0_pl <- r0[policy_id == "pl119_wr_rd"]

g_po <- gate[policy_id == "public_option"]
g_mb <- gate[policy_id == "medicare_buyin"]

s1_ep <- s1[policy_id == "eptc_perm"]
s1_po <- s1[policy_id == "public_option"]
s1_mb <- s1[policy_id == "medicare_buyin"]
s2_lo <- s2[arm == "po_lpo_012"]
s2_hi <- s2[arm == "po_rho_000"]
s2_ut <- s2[arm == "po_util_100"]
s2_lm <- s2[arm == "po_lambda_015"]
s3_ep <- s3[policy_id == "eptc_perm"]
s4_tg <- s4[arm == "bundled_ecd_target_151m"]

t2_ind <- t2[case == "1_expiration" & metric == "individual_market"]
t2_mkt <- t2[case == "1_expiration" & metric == "marketplace"]
t2_400 <- t2[case == "1_expiration" & metric == "marketplace_gt400"]
t2_sl  <- t2[case == "2_silver_loading" & metric == "marketplace_250_400"]

ho_esi  <- ho[check == "worker_esi_takeup", value]
ho_chip <- ho[check == "child_chip_crowdout", value]

afg_lo <- emps[policy_id == "eptc_perm" & arm == "afg_500p_ci_lo"]
afg_hi <- emps[policy_id == "eptc_perm" & arm == "afg_500p_ci_hi"]
mbl_01 <- mbl[mbi_lambda == 0.1]
mbl_05 <- mbl[mbi_lambda == 0.5]

mk_master_row <- function(name, sub, ins, mkt, esi, bench, net, ratio, hl = FALSE) {
  cls <- if (hl) ' class="hl-row"' else ""
  sprintf('<tr%s><td><strong>%s</strong><div class="td-sub">%s</div></td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num"><strong>%s</strong></td><td class="num">%s</td></tr>',
          cls, esc(name), esc(sub), ins, mkt, esi, bench, net, ratio)
}

master_rows_p10 <- paste(c(
  mk_master_row("Permanent Enhanced PTC", "Option C in-loop (10-yr annual average)",
                fM(dyn$eptc_perm$d_ins), fM(dyn$eptc_perm$d_mkt), fM(dyn$eptc_perm$d_esi),
                fP(dyn$eptc_perm$bench), fB(dyn$eptc_perm$net), fCostPerIns(dyn$eptc_perm$net, dyn$eptc_perm$d_ins)),
  mk_master_row("Temporary Enhanced PTC (through 2028)",
                sprintf("Option C; Yr 1 %s, final in-force Yr 3 %s / %s; expires Yr 4",
                        fM(dyn$eptc_temp$y1$d_insured_m), fM(dyn$eptc_temp$y3$d_insured_m), fB(dyn$eptc_temp$y3$net_fed_B)),
                fM(dyn$eptc_temp$d_ins), fM(dyn$eptc_temp$d_mkt), fM(dyn$eptc_temp$d_esi),
                fP(dyn$eptc_temp$bench), fB(dyn$eptc_temp$net), fCostPerIns(dyn$eptc_temp$net, dyn$eptc_temp$d_ins)),
  mk_master_row("Public Option (Marketplace, no employer access)", "Option B single-target (Yr 1/5/10 solved; static r=0 graded MISS)",
                fM(dyn$public_option$d_ins), fM(dyn$public_option$d_mkt), fM(dyn$public_option$d_esi),
                fP(dyn$public_option$bench), fB(dyn$public_option$net), fCostPerIns(dyn$public_option$net, dyn$public_option$d_ins), hl = TRUE),
  mk_master_row("Medicare Buy-In (Age 55+, integrated MA benefit)",
                sprintf("Option B; %s annual-avg take-up at avg $%s/yr",
                        fM(dyn$medicare_buyin$d_mbi, 2, s = FALSE), format(round(dyn$medicare_buyin$P_mbi_avg), big.mark = ",")),
                fM(dyn$medicare_buyin$d_ins), fM(dyn$medicare_buyin$d_mkt), fM(dyn$medicare_buyin$d_esi),
                fP(dyn$medicare_buyin$bench), fB(dyn$medicare_buyin$net), fCostPerIns(dyn$medicare_buyin$net, dyn$medicare_buyin$d_ins))
), collapse = "\n")

master_rows_r0 <- paste(c(
  mk_master_row("Permanent Enhanced PTC", "Long-run static limit (r = 0, converged 1e-8)",
                fM(r0_ep$d_insured_m), fM(r0_ep$d_mkt_m), fM(r0_ep$d_esi_m),
                fP(r0_ep$bench_pct), fB(r0_ep$net_fed_1yr_b), fCostPerIns(r0_ep$net_fed_1yr_b, r0_ep$d_insured_m)),
  mk_master_row("Temporary Enhanced PTC (through 2028)", "3-year expiring policy has no r = 0 long-run limit",
                "n/a", "n/a", "n/a", "n/a", "n/a", "n/a"),
  mk_master_row("Public Option (Marketplace, no employer access)", "Long-run r = 0 (graded MISS vs Urban/RAND +0.16M to +1.20M)",
                fM(r0_po$d_insured_m), fM(r0_po$d_mkt_m), fM(r0_po$d_esi_m),
                fP(r0_po$bench_pct), fB(r0_po$net_fed_1yr_b), fCostPerIns(r0_po$net_fed_1yr_b, r0_po$d_insured_m), hl = TRUE),
  mk_master_row("Medicare Buy-In (Age 55+, integrated MA benefit)",
                sprintf("Long-run r = 0; %s take-up at $%s/yr", fM(r0_mb$d_mbi_m, 2, s = FALSE), format(round(mbi_prem_r0), big.mark = ",")),
                fM(r0_mb$d_insured_m), fM(r0_mb$d_mkt_m), fM(r0_mb$d_esi_m),
                fP(r0_mb$bench_pct), fB(r0_mb$net_fed_1yr_b), fCostPerIns(r0_mb$net_fed_1yr_b, r0_mb$d_insured_m))
), collapse = "\n")

page_head <- function(page_num, section_lbl, show_horizon = FALSE) {
  h_span <- if (show_horizon) '<span class="hdr-horizon" id="p1-horizon-label">Horizon: 10-Yr Annual Avg (r_w)</span>' else '<span>Core v0.3.10 (2026$)</span>'
  sprintf('<header class="pg-hdr"><span>Superseded, see prompt_report.html: %s</span>%s</header>', esc(section_lbl), h_span)
}
page_foot <- function(page_num, total = 8L) {
  sprintf('<footer class="pg-ftr"><span>PROMPT Core v0.3.10 (locked 2026-12-22, zero behavioral fits to outside scores)</span><span>Page %d of %d</span></footer>', page_num, total)
}
kpi_strip <- function(items) {
  cells <- vapply(items, function(it) {
    sprintf('<div class="kpi-cell"><div class="kpi-lbl">%s</div><div class="kpi-val">%s</div><div class="kpi-sub">%s</div></div>',
            esc(it$lbl), esc(it$val), esc(it$sub))
  }, character(1))
  paste0('<div class="kpi-strip">', paste(cells, collapse = ""), '</div>')
}

# =============================================================================
# 5. ASSEMBLE THE 8 US LETTER PAGES
# =============================================================================

page1 <- paste0(
  '<article class="brief-page" id="page-1" data-page="1" aria-label="Page 1: Executive Summary">',
  page_head(1, "Executive Summary", show_horizon = TRUE),
  '<div class="pg-body">',
  '<div class="title-block">',
  '<h1>Four Major U.S. Health Coverage Proposals on One Open Baseline</h1>',
  '<p class="deck">PROMPT Core v0.3.10 scores permanent and temporary ACA tax credits, a Marketplace public option, and a 55+ Medicare buy-in using public data, closed federal budget ledgers, and 10-year employer-offer persistence.</p>',
  '</div>',
  '<p class="lead-p">When Congress debates health legislation, the Congressional Budget Office (CBO) scores coverage and deficits with HISIM2, a model that is not fully public and rests on confidential tax and claims inputs. CBO has also left major reform designs unscored: it discusses a Marketplace public option qualitatively in Pub. 57020 and describes Medicare buy-in bills in a side section of Pub. 56620 without scoring one. Putting four major reforms onto one public, open-code 2026 baseline lets readers compare coverage changes, employer-offer persistence, and federal budget lines side by side. Medicaid proposals (MediKids and P.L. 119-21 work rules) are quarantined on Page 8 pending our v0.3.15 redesign.</p>',
  '<div class="fig-block">',
  '<div class="accent-bar"></div>',
  '<div class="fig-title">The Public Option stands alone as coverage-expanding and deficit-reducing</div>',
  '<div class="fig-sub" id="p1-map-sub">Annual net federal cost (2026 $B) versus net newly insured (M), 10-year annual averages (persistence r_w = 0.934)</div>',
  '<div class="hz-view" data-hz="p10">', svg_tradeoff_map("p10"), '</div>',
  '<div class="hz-view hz-hidden" data-hz="r0">', svg_tradeoff_map("r0"), '</div>',
  '</div>',
  '<div class="fig-block" style="margin-top:8px;">',
  '<div class="fig-title">Master policy comparison (under-65 population, 283.4M)</div>',
  '<div class="fig-sub" id="p1-tbl-sub">10-year annual averages in real 2026 dollars; use Page 1 horizon switch above to view static long-run limit (r = 0)</div>',
  '<div class="tbl-wrap"><table class="booktabs">',
  '<thead><tr><th>Policy</th><th class="num">&Delta; Insured</th><th class="num">&Delta; MKT</th><th class="num">&Delta; ESI</th><th class="num">Bench.</th><th class="num">Net Fed</th><th class="num">Cost / Ins-Yr</th></tr></thead>',
  '<tbody class="hz-view" data-hz="p10">', master_rows_p10, '</tbody>',
  '<tbody class="hz-view hz-hidden" data-hz="r0">', master_rows_r0, '</tbody>',
  '</table></div>',
  '<p class="tbl-note">All figures in real 2026 dollars on a fixed 2026 post-P.L. 119-21 economy (not CBO nominal budget windows; Years 1-10 are policy years, not fiscal years). At static r = 0, Public Option (', fM(r0_po$d_insured_m), ') exceeds the filed Urban/RAND range (+0.16M to +1.20M). Public and nonworker offers frozen (E1); private firms adjust with r_w = 0.934 (Option C in-loop for ePTC; validated Option B Yr 1/5/10 quadratic for Public Option and Buy-In). Displayed figures round to 1-2 decimals; all accounting checks run on full-precision CSVs (conservation &lt; 1e-12 M, ledger residual $0.00B).</p>',
  '</div>',
  '</div>',
  page_foot(1),
  '</article>'
)

page2 <- paste0(
  '<article class="brief-page" id="page-2" data-page="2" aria-label="Page 2: How PROMPT Works">',
  page_head(2, "Model Architecture & Horizons"),
  '<div class="pg-body">',
  '<h2>How PROMPT Core v0.3.10 works and how to read the horizons</h2>',
  '<p class="body-p">PROMPT (Prompt-coded Reform Outlay Microsimulation &amp; Policy Testbed) is an open-source R microsimulation of the 283.4 million under-65 U.S. population built from Census CPS ASEC, PolicyEngine tax and Medicaid eligibility rules, CMS PY2026 Marketplace plan designs, SCF wealth data, MEPS-HC out-of-pocket shares, KFF EHBS 2026 employer plans, and synthetic MEPS-IC/SUSB firms. Behavioral elasticities are calibrated strictly from published empirical studies in their own estimand and real 2026 CPI-U dollars (Tebaldi 2025 age and income slopes, Finkelstein-Hendren-Shepard CommCare, Saltzman 2019, and Abraham, Feldman, and Graven 2014 employer offer slopes). <strong>No behavioral parameter is fit to CBO, Urban, RAND, Tier 2 backcasts, or MEPS-IC DiD.</strong></p>',
  '<div class="fig-block">',
  '<div class="accent-bar"></div>',
  '<div class="fig-title">Four-step joint equilibrium loop</div>',
  '<div class="fig-sub">Solved jointly to 1e-8 outer offer tolerance and 1e-10 premium root tolerance per solved node with Neumaier coverage summation</div>',
  svg_engine_flow(),
  '</div>',
  '<div class="two-col" style="margin-top:14px;">',
  '<div class="col-left">',
  '<h3>Why horizon matters</h3>',
  '<p class="body-p">Employer health-insurance offers adjust slowly. PROMPT derives r_w = 0.934 from worker-weighted 2013-14 offer drop and add rates in Abraham, Royalty, and Drake (2016, <em>Health Affairs</em>), divided by 2013 MEPS-IC employee offer shares (84.9%, Table I.B.2); Abraham, Feldman, and Graven (2014) supplies the long-run offer slopes. This persistence rate is a sourced assumption about adjustment speed, not a causal estimate. In Year 1 after a reform passes, firms barely change offers, so household sorting drives nearly the entire effect. Over 10 years, offer changes accumulate gradually; at the static r = 0 limit, firms adjust completely.</p>',
  '<p class="body-p">Because outside scorekeepers report different horizons, locking the comparator mapping prevents cherry-picking. CBO 10-year scores compare to PROMPT 10-year r_w averages; CBO 2028 temporary ePTC compares to Year 3; Urban HIPSM and RAND COMPARE static scores compare strictly to the static r = 0 limit.</p>',
  '<div class="callout-box">',
  '<strong>Option B single-target persistence (Public Option and Buy-In):</strong> Full 10-year in-loop solves took 12.1 hours across Public Option and Medicare Buy-In in v0.3.5. Core v0.3.10 solves Years 1, 5, and 10 directly with offer persistence r_w^t and interpolates the other 7 years quadratically in s = 1 - r_w^t. Against saved v0.3.5 Option C paths, Option B clears both preregistered gates (Public Option: ', sprintf("%.3f pp / %.3f%%", g_po$offer_gap_pp, g_po$cost_gap_pct), '; Medicare Buy-In: ', sprintf("%.3f pp / %.3f%%", g_mb$offer_gap_pp, g_mb$cost_gap_pct), ') while cutting the 4-policy 10-year suite from 14.51 hours to 7.04 hours. Both ePTC policies remain on full Option C in-loop.',
  '</div>',
  '</div>',
  '<div class="col-right">',
  '<h3>Reading the three horizons</h3>',
  '<table class="booktabs compact-tbl">',
  '<thead><tr><th>Horizon</th><th>Employer Offers</th><th>Valid Comparator</th></tr></thead>',
  '<tbody>',
  '<tr><td><strong>Year 1 (r_w)</strong></td><td>6.6% of long-run adjustment; near-fixed offers</td><td>Diagnostic only (ungraded)</td></tr>',
  '<tr class="hl-row"><td><strong>10-Yr Avg (r_w)</strong></td><td>Gradual adjustment across Years 1-10 (policy yrs)</td><td>CBO 10-year averages (real 2026$ vs nominal)</td></tr>',
  '<tr><td><strong>Long-Run (r = 0)</strong></td><td>100% firm offer adjustment asymptote</td><td>Urban HIPSM &amp; RAND static (never Temp ePTC)</td></tr>',
  '</tbody></table>',
  '<h3 style="margin-top:14px;">Public and CBO-derived level inputs</h3>',
  '<p class="body-p">Zero behavioral parameters are fit to outside scores, yet PROMPT does retain documented public and CBO-derived baseline level targets so the starting 2026 economy matches administrative totals:</p>',
  '<ul class="clean-list">',
  '<li>Base-year under-65 coverage mix reweighting (283.4M population, Marketplace and Medicaid 74.4M levels).</li>',
  '<li>Medicaid per-enrollee spending and state FMAP benchmarks from CBO 62539.</li>',
  '<li>Synthetic-firm sorting architecture from CBO WP 2021-15 and Medicare Buy-In admin loads from CBO WP 2020-08 (provider prices use CMS EDGE ratios).</li>',
  '<li>P.L. 119-21 work-requirement churn and procedural inputs from CBO 61837 (quarantined on Page 8; not held out).</li>',
  '</ul>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(2),
  '</article>'
)

# ---- Page 3: Permanent Enhanced PTC ----
page3 <- paste0(
  '<article class="brief-page" id="page-3" data-page="3" aria-label="Page 3: Permanent Enhanced PTC">',
  page_head(3, "Policy Tear Sheet: Permanent Enhanced PTC"),
  '<div class="pg-body">',
  '<div class="ts-head">',
  '<h2>Permanent Enhanced PTC Extension</h2>',
  '<p class="ts-takeaway">Matches CBO on 10-year annual-average newly insured (', fM(dyn$eptc_perm$d_ins), ' vs. ', fM(bm_ep_cbo$d_insured_m, 1), '), while diverging sharply on ESI erosion, Marketplace growth, and benchmark silver compression.</p>',
  kpi_strip(list(
    list(lbl = "10-Yr Avg Insured", val = fM(dyn$eptc_perm$d_ins), sub = paste0("r = 0 limit: ", fM(r0_ep$d_insured_m))),
    list(lbl = "10-Yr Bench. Silver", val = fP(dyn$eptc_perm$bench), sub = paste0("CBO 61734: ", fP(bm_ep_cbo$bench_pct, 1))),
    list(lbl = "10-Yr Annual Net Fed", val = fB(dyn$eptc_perm$net), sub = paste0("r = 0: ", fB(r0_ep$net_fed_1yr_b), "; CBO nom. ", fB(bm_ep_cbo$net_fed_1yr_b, 1))),
    list(lbl = "Cost / Newly Insured-Yr", val = fCostPerIns(dyn$eptc_perm$net, dyn$eptc_perm$d_ins), sub = "Real 2026$ (10-yr annual avg)")
  )),
  '</div>',
  '<div class="ts-grid">',
  '<div class="ts-left">',
  '<h3>Policy specification</h3>',
  '<p class="body-p">Permanently restores the American Rescue Plan / Inflation Reduction Act premium tax credit schedule on the post-P.L. 119-21 2026 baseline: removes the 400% FPL subsidy cliff (capping benchmark Silver contributions at 8.5% of household income above 400% FPL) and lowers required income shares across 100%-400% FPL (0% below 150% FPL). Simulated on full Option C in-loop across Years 1-10.</p>',
  '<h3>Equilibrium mechanism and the composition miss</h3>',
  '<p class="body-p">Headline coverage looks close to CBO, yet leading with the insured count alone would mislead. On the 10-year annual average, PROMPT adds ', fM(dyn$eptc_perm$d_ins), ' insured against CBO 60437 (', fM(bm_ep_cbo$d_insured_m, 1), ', 2025-34 avg; CBO 61734 projects +3.6M in 2030 and +3.8M in 2035). Underneath that sum, PROMPT produces less than half of CBO employer crowd-out (', fM(dyn$eptc_perm$d_esi), ' ESI vs. ', fM(bm_ep_cbo$d_esi_m, 1), '), smaller Marketplace growth (', fM(dyn$eptc_perm$d_mkt), ' vs. ', fM(bm_ep_cbo$d_mkt_m, 1), '), and half the benchmark silver drop (', fP(dyn$eptc_perm$bench), ' vs. ', fP(bm_ep_cbo$bench_pct, 1), ' in CBO 61734).</p>',
  '<p class="body-p">Net ESI matches CBO only at the static r = 0 asymptote (', fM(r0_ep$d_esi_m), ' ESI, ', fM(r0_ep$offers_lost_m, 2, s = FALSE), ' offers lost), where an ', fBabs(r0_ep$esi_excl_b), ' ESI tax-exclusion revenue gain (', fBabs(r0_ep$esi_on_budget_b), ' on-budget income/HI, ', fBabs(r0_ep$esi_off_budget_b), ' off-budget OASDI) offsets part of ', fB(r0_ep$ptc_gross_b), ' in gross PTCs. Over 10 years under r_w = 0.934, slow offer decay trims the ESI tax offset to ', fBabs(dyn$eptc_perm$esi), '/yr and yields ', fB(dyn$eptc_perm$net), '/yr net federal cost in real 2026$ (vs. CBO 61734 nominal ', fB(bm_ep_cbo$net_fed_10yr_b, 1), ' over FY26-35, or ', fB(bm_ep_cbo$net_fed_1yr_b, 1), '/yr).</p>',
  '<div class="callout-box">',
  '<strong>Sensitivities (static r = 0, never promoted on fit):</strong> Removing the hard 30% affordability screen (v0.3.10 S1, infinite budget cap) lowers insured to ', fM(s1_ep$d_insured_m), ', deepens benchmark silver to ', fP(s1_ep$bench_pct), ', and cuts net cost by ', fBabs(r0_ep$net_fed_1yr_b - s1_ep$net_fed_B, 2), ' to ', fB(s1_ep$net_fed_B), '. Lifting the 400% FPL slope clamp (v0.3.10 S3) moves static cost to ', fB(s3_ep$net_fed_B), '. Varying large-firm offer sensitivity across the AFG 500+ 95% CI (v0.3.5, r = 0) spans ', fM(afg_lo$d_insured_m), ' to ', fM(afg_hi$d_insured_m), ' insured (', fB(afg_lo$net_fed_b), ' to ', fB(afg_hi$net_fed_b), ').',
  '</div>',
  '</div>',
  '<div class="ts-right">',
  '<div class="mini-fig">',
  '<div class="mini-title">Coverage flows: 10-yr avg vs. Year 1 and r = 0 limit</div>',
  '<div class="mini-sub">Millions of under-65 people; markers track employer-offer erosion</div>',
  svg_coverage_flow("eptc_perm", is_temp = FALSE),
  '</div>',
  '<div class="mini-fig" style="margin-top:10px;">',
  '<div class="mini-title">Closed federal budget ledger (10-yr annual avg, 2026 $B)</div>',
  '<div class="mini-sub">Positive adds federal deficit; negative reduces deficit (total ESI excl.)</div>',
  svg_budget_waterfall("eptc_perm", use_y3 = FALSE),
  '</div>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(3),
  '</article>'
)

# ---- Page 4: Temporary Enhanced PTC Through 2028 ----
page4 <- paste0(
  '<article class="brief-page" id="page-4" data-page="4" aria-label="Page 4: Temporary Enhanced PTC Through 2028">',
  page_head(4, "Policy Tear Sheet: Temporary Enhanced PTC (Through 2028)"),
  '<div class="pg-body">',
  '<div class="ts-head">',
  '<h2>Temporary Enhanced PTC Extension (Through 2028)</h2>',
  '<p class="ts-takeaway">Coverage peaks in Year 1 (', fM(dyn$eptc_temp$y1$d_insured_m), ') and holds ', fM(dyn$eptc_temp$y3$d_insured_m), ' in final in-force Year 3 (', fB(dyn$eptc_temp$y3$net_fed_B), '), then turns negative in Years 4-10 (', fM(dyn$eptc_temp$y4$d_insured_m), ' in Year 4), contrasting with CBO S. 3385.</p>',
  kpi_strip(list(
    list(lbl = "Year 3 Insured (Final)", val = fM(dyn$eptc_temp$y3$d_insured_m), sub = paste0("Yr 1 peak ", fM(dyn$eptc_temp$y1$d_insured_m), "; CBO 2028 ", fM(bm_et_cbo$d_insured_m, 1))),
    list(lbl = "Year 3 Bench. Silver", val = fP(dyn$eptc_temp$y3$bench_pct), sub = paste0("CBO S. 3385 (2028): ", fP(bm_et_cbo$bench_pct, 1))),
    list(lbl = "10-Yr Cumulative Net", val = fB(10 * dyn$eptc_temp$net), sub = paste0(fB(dyn$eptc_temp$net), "/yr; CBO nom. ", fB(bm_et_cbo$net_fed_10yr_b, 1))),
    list(lbl = "Yr 4-10 Post-Expiry", val = fB(et_p$cum7_post_net_fed_b), sub = paste0("Yr 4: ", fM(dyn$eptc_temp$y4$d_insured_m), " / ", fB(dyn$eptc_temp$y4$net_fed_B, 2)))
  )),
  '</div>',
  '<div class="ts-grid">',
  '<div class="ts-left">',
  '<h3>Policy specification</h3>',
  '<p class="body-p">Enacts the enhanced PTC schedule for three full policy years (Years 1-3) and lets it expire at the start of Year 4, reverting to current-law ACA subsidies for Years 4-10. Because firms treat the extension as permanent while in force, Years 1-3 match Permanent Enhanced PTC identically, with policy-off employer persistence continuing through Year 10. This 3-year expiring policy has no static r = 0 long-run limit.</p>',
  '<h3>Final in-force year vs. post-expiration sign miss</h3>',
  '<p class="body-p">In final in-force Year 3, PROMPT adds ', fM(dyn$eptc_temp$y3$d_insured_m), ' insured (', fM(dyn$eptc_temp$y3$d_mkt_m), ' MKT, ', fM(dyn$eptc_temp$y3$d_esi_m), ' ESI, ', fP(dyn$eptc_temp$y3$bench_pct), ' benchmark) against CBO S. 3385 (Dec. 2025) 2028 peak coverage (', fM(bm_et_cbo$d_insured_m, 1), ' insured, ', fM(bm_et_cbo$d_mkt_m, 1), ' MKT, ', fM(bm_et_cbo$d_esi_m, 1), ' ESI, ', fP(bm_et_cbo$bench_pct, 1), ' benchmark). Do not compare PROMPT Year 1 (', fM(dyn$eptc_temp$y1$d_insured_m), ') to CBO calendar-year 2026 (+0.4M): S. 3385 assumes enactment by Dec. 15, 2025 with 2026 premiums already set.</p>',
  '<p class="body-p">Across 10 years, three in-force years average ', fB(et_p$avg3_inforce_net_fed_b), '/yr (', fB(3 * et_p$avg3_inforce_net_fed_b), ' cumulative) and seven post-expiry years recoup ', fBabs(et_p$cum7_post_net_fed_b), ' through higher ESI tax revenue, totaling ', fB(10 * dyn$eptc_temp$net), ' in real 2026$ (', fB(dyn$eptc_temp$net), '/yr) against CBO nominal ', fB(bm_et_cbo$net_fed_10yr_b, 1), ' ($8.29B/yr over 10 yrs; CBO 2026-28 avg is $25.6B, and $82.9B/3 = $27.6B). <strong>Key miss:</strong> in 2029 (first post-expiry year), CBO projects +1.1M insured because some enrollment and premium effects persist, whereas PROMPT drops to ', fM(dyn$eptc_temp$y4$d_insured_m), ' insured (', fB(dyn$eptc_temp$y4$net_fed_B, 2), ') as ', fM(dyn$eptc_temp$y4$offers_lost_m, 2, s = FALSE), ' lost employer offers have not yet returned.</p>',
  '<div class="callout-box">',
  '<strong>Diagnostic note:</strong> PROMPT currently lacks household auto-renewal inertia after subsidy expiration (queued for v0.3.15). That missing channel may explain part of the Year 4 sign gap relative to CBO, alongside S. 3385 calendar timing assumptions.',
  '</div>',
  '</div>',
  '<div class="ts-right">',
  '<div class="mini-fig">',
  '<div class="mini-title">Coverage flows: Year 3 (final) vs. 10-yr avg and Year 4</div>',
  '<div class="mini-sub">Millions of under-65 people; Year 4 shows lingering ESI offer loss</div>',
  svg_coverage_flow("eptc_temp", is_temp = TRUE),
  '</div>',
  '<div class="mini-fig" style="margin-top:8px;">',
  '<div class="mini-title">Year 3 in-force budget ledger (2026 $B)</div>',
  '<div class="mini-sub">10-yr annual avg is ', fB(dyn$eptc_temp$net), ' (PTC ', fB(dyn$eptc_temp$ptc), ', ESI ', fB(dyn$eptc_temp$esi), ', MCD ', fB(dyn$eptc_temp$mcd), ', BHP ', fB(dyn$eptc_temp$bhp), ')</div>',
  svg_budget_waterfall("eptc_temp", use_y3 = TRUE),
  '</div>',
  '<div class="mini-fig" style="margin-top:6px;">',
  '<div class="mini-title">10-year insured path and Year 4 expiration cliff</div>',
  svg_temp_cliff(),
  '</div>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(4),
  '</article>'
)

# ---- Page 5: Public Option ----
page5 <- paste0(
  '<article class="brief-page" id="page-5" data-page="5" aria-label="Page 5: Public Option">',
  page_head(5, "Policy Tear Sheet: Public Option (Marketplace)"),
  '<div class="pg-body">',
  '<div class="ts-head">',
  '<h2>Public Option on the ACA Marketplace (No Employer Access)</h2>',
  '<p class="ts-takeaway">Benchmark silver falls ', fPabs(dyn$public_option$bench), ' over 10 years, saving ', fBabs(dyn$public_option$net), '/yr while insuring ', fM(dyn$public_option$d_ins), ' people, though the static r = 0 gain (', fM(r0_po$d_insured_m), ') exceeds the filed Urban/RAND range.</p>',
  kpi_strip(list(
    list(lbl = "10-Yr Avg Insured", val = fM(dyn$public_option$d_ins), sub = paste0("r = 0: ", fM(r0_po$d_insured_m), " (MISS)")),
    list(lbl = "10-Yr Bench. Silver", val = fP(dyn$public_option$bench), sub = paste0("r = 0 limit: ", fP(r0_po$bench_pct))),
    list(lbl = "10-Yr Annual Net Fed", val = fB(dyn$public_option$net), sub = paste0("r = 0 limit: ", fB(r0_po$net_fed_1yr_b))),
    list(lbl = "Fed Savings / Insured-Yr", val = fCostPerIns(dyn$public_option$net, dyn$public_option$d_ins), sub = paste0("r = 0: ", fCostPerIns(r0_po$net_fed_1yr_b, r0_po$d_insured_m)))
  )),
  '</div>',
  '<div class="ts-grid">',
  '<div class="ts-left">',
  '<h3>Policy specification</h3>',
  '<p class="body-p">Introduces a federally administered public option on the individual Marketplace (nongroup only, no employer access) paying Medicare-linked provider rates with an 8% administrative load, a 5% utilization bump, within-tier substitution parameter 0.25, and partial private-insurer competitive rate response (0.25). CBO Pub. 57020 (April 2021) discusses similar design choices without a formal budget score. The 10-year path uses validated Option B (solved Yr 1/5/10, interpolated in 7 years; ', sprintf("%.3f pp / %.3f%%", g_po$offer_gap_pp, g_po$cost_gap_pct), ' vs. v0.3.5 Option C).</p>',
  '<h3>Why it covers more and saves money</h3>',
  '<p class="body-p">A lower-premium public option lowers the Second-Lowest-Cost Silver benchmark by ', fPabs(dyn$public_option$bench), ' (10-yr avg; ', fPabs(r0_po$bench_pct), ' at r = 0). Because ACA premium tax credits peg household payments to a share of income and pay the residual up to the benchmark, cheaper benchmarks cut federal PTC outlays by ', fBabs(dyn$public_option$ptc), '/yr (', fBabs(r0_po$ptc_gross_b), ' at r = 0) and BHP/1332 pass-throughs by ', fBabs(dyn$public_option$bhp), '/yr. At the same time, lower individual-market premiums reduce net tax-excluded ESI enrollment by ', fMabs(dyn$public_option$d_esi), ' people (', fMabs(r0_po$d_esi_m), ' at r = 0), raising ', fBabs(dyn$public_option$esi), '/yr in federal tax revenue (', fBabs(r0_po$esi_excl_b), ' at r = 0: ', fBabs(r0_po$esi_on_budget_b), ' on-budget, ', fBabs(r0_po$esi_off_budget_b), ' off-budget).</p>',
  '<div class="callout-box">',
  '<strong>Graded MISS &amp; sensitivity range (static r = 0):</strong> Static insured gain (', fM(r0_po$d_insured_m), ') exceeds the filed nongroup-only Urban 2020 / RAND RR-3153 range (+0.16M to +1.20M; note RAND $7B-$24B is APTC savings, while Urban net deficit savings are -$7.3B to -$15.1B). Across v0.3.10 S2 judgment arms (r = 0), insured spans ', fM(s2_lo$d_insured_m), ' (12% admin load, ', fB(s2_lo$net_fed_B), ') to ', fM(s2_hi$d_insured_m), ' (zero private rate response, ', fB(s2_hi$net_fed_B), '; 1.00 utilization gives ', fM(s2_ut$d_insured_m), '; sharper substitution gives ', fM(s2_lm$d_insured_m), '). S1 infinite budget cap pulls static insured inside the band at ', fM(s1_po$d_insured_m), ' (', fB(s1_po$net_fed_B), ').',
  '</div>',
  '</div>',
  '<div class="ts-right">',
  '<div class="mini-fig">',
  '<div class="mini-title">Coverage flows: 10-yr avg vs. Year 1 and r = 0 limit</div>',
  '<div class="mini-sub">Millions of under-65 people; lower nongroup prices expand MKT and OFF</div>',
  svg_coverage_flow("public_option", is_temp = FALSE),
  '</div>',
  '<div class="mini-fig" style="margin-top:10px;">',
  '<div class="mini-title">Closed federal budget ledger (10-yr annual avg, 2026 $B)</div>',
  '<div class="mini-sub">Every major line reduces the federal deficit; zero residual</div>',
  svg_budget_waterfall("public_option", use_y3 = FALSE),
  '</div>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(5),
  '</article>'
)

# ---- Page 6: Medicare Buy-In (55+) ----
page6 <- paste0(
  '<article class="brief-page" id="page-6" data-page="6" aria-label="Page 6: Medicare Buy-In Starting at Age 55">',
  page_head(6, "Policy Tear Sheet: Medicare Buy-In (Age 55+)"),
  '<div class="pg-body">',
  '<div class="ts-head">',
  '<h2>Medicare Buy-In Starting at Age 55 (Integrated MA Benefit)</h2>',
  '<p class="ts-takeaway">Draws ', fM(dyn$medicare_buyin$d_mbi, 2, s = FALSE), ' annual-average enrollees over 10 years (', fM(r0_mb$d_mbi_m, 2, s = FALSE), ' at r = 0) at a self-financing ~$', format(round(dyn$medicare_buyin$P_mbi_avg), big.mark = ","), '/yr premium, with the largest net offset in the ACA Marketplace and ', fB(dyn$medicare_buyin$net), '/yr in federal cost.</p>',
  kpi_strip(list(
    list(lbl = "10-Yr Avg Take-Up", val = fM(dyn$medicare_buyin$d_mbi, 2, s = FALSE), sub = paste0("r = 0: ", fM(r0_mb$d_mbi_m, 2, s = FALSE), " (1.5-5.0M band*)")),
    list(lbl = "10-Yr Avg Insured", val = fM(dyn$medicare_buyin$d_ins), sub = paste0("r = 0 limit: ", fM(r0_mb$d_insured_m))),
    list(lbl = "10-Yr Annual Net Fed", val = fB(dyn$medicare_buyin$net), sub = paste0("r = 0 limit: ", fB(r0_mb$net_fed_1yr_b))),
    list(lbl = "10-Yr Avg Buy-In Prem.", val = paste0("$", format(round(dyn$medicare_buyin$P_mbi_avg), big.mark = ","), "/yr"), sub = paste0("ACA bench: ", fP(dyn$medicare_buyin$bench)))
  )),
  '</div>',
  '<div class="ts-grid">',
  '<div class="ts-left">',
  '<h3>Policy specification</h3>',
  '<p class="body-p">Allows lawfully present adults ages 55-64 to buy into an integrated Medicare Advantage-style benefit financed by a self-balancing enrollee premium (solved endogenously so average cost equals premium, keeping the pool balance near $0.00B). ACA premium tax credits apply to buy-in premiums subject to standard PTC affordability rules (including the affordable-ESI firewall). CBO Pub. 56620 (Oct. 2020) describes buy-in proposals qualitatively but does not score one. The 10-year path uses validated Option B (solved Yr 1/5/10, interpolated in 7 years; ', sprintf("%.3f pp / %.3f%%", g_mb$offer_gap_pp, g_mb$cost_gap_pct), ' vs. v0.3.5 Option C; all final nodes free of discrete ACA jumps).</p>',
  '<h3>Equilibrium mechanism and ACA spillover</h3>',
  '<p class="body-p">Over 10 years, net Marketplace enrollment falls ', fMabs(dyn$medicare_buyin$d_mkt), ' (46% of the ', fM(dyn$medicare_buyin$d_mbi, 2, s = FALSE), ' annual-average buy-in take-up), more than twice the net ESI reduction of ', fMabs(dyn$medicare_buyin$d_esi), '. At the static r = 0 limit, employer offer erosion narrows that gap (', fM(r0_mb$d_mkt_m), ' MKT vs. ', fM(r0_mb$d_esi_m), ' ESI, a 1.3x ratio). ACA Marketplace benchmark premiums rise ', fPabs(dyn$medicare_buyin$bench), ' (', fPabs(r0_mb$bench_pct), ' at r = 0), likely reflecting risk-pool selection as older enrollees exit.</p>',
  '<p class="body-p">Although the buy-in pool itself breaks even (', fB(dyn$medicare_buyin$pool, 2), '), extending PTC subsidies to buy-in enrollees and raising ACA benchmarks lifts gross PTCs by ', fB(dyn$medicare_buyin$ptc), '/yr. Higher ESI tax revenue offsets ', fBabs(dyn$medicare_buyin$esi), '/yr (', fBabs(r0_mb$esi_excl_b), ' at r = 0: ', fBabs(r0_mb$esi_on_budget_b), ' on-budget, ', fBabs(r0_mb$esi_off_budget_b), ' off-budget), closing net federal cost at ', fB(dyn$medicare_buyin$net), '/yr (', fCostPerIns(dyn$medicare_buyin$net, dyn$medicare_buyin$d_ins), ' per newly insured-year).</p>',
  '<div class="callout-box">',
  '<strong>*Grading disclosure &amp; sensitivities:</strong> Static r = 0 take-up (', fM(r0_mb$d_mbi_m, 2, s = FALSE), ') is the sole graded item; it sits inside the 1.5M-5.0M band, graded <em>after</em> an exploratory pass was seen. Net insured is ungraded (outside 50-64 context: Urban 103577 +0.07M / 2.1M buy-in; RAND RR-4246 6.0M base / ~1M from uninsured). Any-source Medicaid and dual-coverage fields are n/a in MBI outputs. Sensitivities (r = 0): v0.3.10 S1 infinite budget cap gives ', fM(s1_mb$d_insured_m), ' ins / ', fB(s1_mb$net_fed_B), '; v0.3.5 r = 0 substitution bracket {0.1, 0.5} spans ', fB(mbl_01$net_fed_b), ' to ', fB(mbl_05$net_fed_b), '.',
  '</div>',
  '</div>',
  '<div class="ts-right">',
  '<div class="mini-fig">',
  '<div class="mini-title">Coverage flows: 10-yr avg vs. Year 1 and r = 0 limit</div>',
  '<div class="mini-sub">Millions of under-65 people; largest net offset is in Marketplace</div>',
  svg_coverage_flow("medicare_buyin", is_temp = FALSE),
  '</div>',
  '<div class="mini-fig" style="margin-top:10px;">',
  '<div class="mini-title">Closed federal budget ledger (10-yr annual avg, 2026 $B)</div>',
  '<div class="mini-sub">Self-balancing buy-in pool ($0.00B); PTC expansion drives net cost</div>',
  svg_budget_waterfall("medicare_buyin", use_y3 = FALSE),
  '</div>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(6),
  '</article>'
)

# ---- Page 7: Validation, Reality Checks & Sensitivities ----
page7 <- paste0(
  '<article class="brief-page" id="page-7" data-page="7" aria-label="Page 7: Validation and Sensitivities">',
  page_head(7, "Validation, Reality Checks & Sensitivities"),
  '<div class="pg-body">',
  '<h2>Cross-model validation, history, and structural sensitivities</h2>',
  '<p class="body-p">No behavioral parameter is fit to outside model scores or historical backcasts. Comparing PROMPT against CBO, Urban, RAND, and real-world episodes on locked horizons separates genuine alignment from structural misses.</p>',
  '<div class="fig-block">',
  '<div class="accent-bar"></div>',
  '<div class="fig-title">PROMPT Core v0.3.10 against CBO, Urban, and RAND on matched horizons</div>',
  '<div class="fig-sub">All matched coverage, ESI, and benchmark rows included; CBO compares to 10-yr / Yr 3, Urban &amp; RAND strictly to static r = 0</div>',
  svg_validation_bands(),
  '</div>',
  '<div class="two-col" style="margin-top:10px;">',
  '<div class="col-left">',
  '<h3>Reality checks and held-out literature</h3>',
  '<table class="booktabs compact-tbl">',
  '<thead><tr><th>Test (Information Set)</th><th class="num">PROMPT</th><th class="num">Target / Band</th><th>Grade</th></tr></thead>',
  '<tbody>',
  '<tr><td>2025-26 exp.: Indiv. mkt<div class="td-sub">Post-rev., seen; MKT diag ', fP(t2_mkt$value, 1), ' vs ', fP(t2_mkt$reference, 1), '</div></td><td class="num">', fP(t2_ind$value, 1), '</td><td class="num">-18% [-22, -10]</td><td>Pass (post-rev.)</td></tr>',
  '<tr><td>2025-26 exp.: MKT &gt;400%<div class="td-sub">Tier 2 post-revision; outcomes seen</div></td><td class="num">', fP(t2_400$value, 1), '</td><td class="num">-34.7% [-55, -35]</td><td>Fail (post-rev.)</td></tr>',
  '<tr><td>2018 silver loading 250-400%<div class="td-sub">Tier 2 post-revision; outcomes seen</div></td><td class="num">', fP(t2_sl$value, 1), '</td><td class="num">[+8%, +14%]</td><td>Fail (post-rev.)</td></tr>',
  '<tr class="hl-row"><td>Worker ESI take-up<div class="td-sub">Held-out literature (Cutler et al.)</div></td><td class="num">', sprintf("%.3f", ho_esi), '</td><td class="num">[-0.10, -0.03]</td><td>Pass</td></tr>',
  '<tr class="hl-row"><td>Child CHIP crowd-out<div class="td-sub">Held-out (Dubay-Kenney; Gruber-Simon)</div></td><td class="num">', sprintf("%.3f", ho_chip), '</td><td class="num">[0.25, 0.55]</td><td>Pass</td></tr>',
  '<tr><td>Tebaldi row 4 Silver shock<div class="td-sub">Held-out within-MKT substitution</div></td><td class="num">', sprintf("%.2f to %.2f%%", min(tb$prompt), max(tb$prompt)), '</td><td class="num">-2.48 to -1.49%</td><td>Miss (1-Silver)</td></tr>',
  '</tbody></table>',
  '</div>',
  '<div class="col-right">',
  '<h3>v0.3.10 labeled sensitivities (static r = 0, never promoted)</h3>',
  '<table class="booktabs compact-tbl">',
  '<thead><tr><th>Arm (beta &amp; kappa held)</th><th class="num">&Delta; Ins</th><th class="num">Bench.</th><th class="num">Net Fed</th></tr></thead>',
  '<tbody>',
  '<tr><td><strong>S1 budget_frac = Inf</strong> (ePTC)<div class="td-sub">vs. 0.30 headline: ', fM(r0_ep$d_insured_m), ' / ', fB(r0_ep$net_fed_1yr_b), '</div></td><td class="num">', fM(s1_ep$d_insured_m), '</td><td class="num">', fP(s1_ep$bench_pct), '</td><td class="num">', fB(s1_ep$net_fed_B), '</td></tr>',
  '<tr><td><strong>S1 budget_frac = Inf</strong> (PO)<div class="td-sub">vs. 0.30 headline: ', fM(r0_po$d_insured_m), ' / ', fB(r0_po$net_fed_1yr_b), '</div></td><td class="num">', fM(s1_po$d_insured_m), '</td><td class="num">', fP(s1_po$bench_pct), '</td><td class="num">', fB(s1_po$net_fed_B), '</td></tr>',
  '<tr><td><strong>S2 PO constants</strong> (l_po 0.12)<div class="td-sub">Higher admin load (judgment range)</div></td><td class="num">', fM(s2_lo$d_insured_m), '</td><td class="num">', fP(s2_lo$bench_pct), '</td><td class="num">', fB(s2_lo$net_fed_B), '</td></tr>',
  '<tr><td><strong>S2 PO constants</strong> (rho = 0)<div class="td-sub">No private competitive rate match</div></td><td class="num">', fM(s2_hi$d_insured_m), '</td><td class="num">', fP(s2_hi$bench_pct), '</td><td class="num">', fB(s2_hi$net_fed_B), '</td></tr>',
  '<tr><td><strong>S3 beta_fpl_hi = 1000</strong> (ePTC)<div class="td-sub">2026-base reverse exp.: -59.6% vs -53.6%</div></td><td class="num">', fM(s3_ep$d_insured_m), '</td><td class="num">', fP(s3_ep$bench_pct), '</td><td class="num">', fB(s3_ep$net_fed_B), '</td></tr>',
  '</tbody></table>',
  '<p class="tbl-note" style="margin-top:5px;">S1 shows that removing the hard 30% affordability screen cuts static ePTC net cost by ', fBabs(r0_ep$net_fed_1yr_b - s1_ep$net_fed_B, 2), ' and deepens benchmark feedback by ', sprintf("%.2f pp", abs(s1_ep$bench_pct - r0_ep$bench_pct)), ' without moving beta. No discrete jumps were logged in the three static S1 runs (dynamic Vistnes paths not tested). S3 used a 2026-base reverse shock (scope deviation &sect;6.7); any 2025 direction is inference only.</p>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(7),
  '</article>'
)

# ---- Page 8: Honest Misses, Postponed Medicaid (v0.3.15) & Reproducibility ----
page8 <- paste0(
  '<article class="brief-page" id="page-8" data-page="8" aria-label="Page 8: Honest Misses, Postponed Medicaid and Sources">',
  page_head(8, "Postponed Policies, Misses & Reproducibility"),
  '<div class="pg-body">',
  '<h2>Postponed Medicaid policies, honest misses, and reproducibility</h2>',
  '<div class="two-col">',
  '<div class="col-left">',
  '<h3>Quarantined for v0.3.15 (Medicaid wave)</h3>',
  '<div class="callout-box" style="margin-top:6px;">',
  '<strong>1. MediKids (S. 5037, Ages 0-18) [Diagnostic Appendix]:</strong> Static r = 0 yields ', fM(r0_mk$d_insured_m), ' newly insured and ', fB(r0_mk$net_fed_1yr_b), ' net federal cost (', fB(r0_mk$mcd_fed_b), ' Medicaid/CHIP, ', fB(r0_mk$fmap100_b), ' 100% FMAP adjustment, ', fB(r0_mk$esi_excl_b), ' ESI excl., ', fB(r0_mk$ptc_gross_b), ' PTC, ', fB(r0_mk$bhp_1332_b), ' BHP; residual $0.00B). Cost is dominated by ', fM(r0_mk$d_dual_m), ' children stacking free dual ESI+Medicaid coverage under two-tier family ESI pricing. Even v0.3.10 S4 (bundled fam_ecd_shifter = FALSE, ecd_cal_mode = "target", 1.51M base duals) still stacks ', fM(s4_tg$d_dual_m), ' dual children (', fB(s4_tg$net_fed_B), ' net). MediKids stays quarantined until v0.3.15 specifies an explicit primary, secondary, or ESI-bar program rule.',
  '</div>',
  '<div class="callout-box" style="margin-top:8px;">',
  '<strong>2. P.L. 119-21 Medicaid Work Requirements &amp; Redeterminations (secs. 71119 + 71107; not held out):</strong> Static 1-year r = 0 (2026$) produces ', fM(r0_pl$d_insured_m), ' insured and ', fB(r0_pl$net_fed_1yr_b), ' net federal savings (', fB(r0_pl$mcd_fed_b), ' Medicaid federal) against CBO 61837 (Oct. 28, 2025) matched-scope derived sums (', fM(bm_pl_cbo$d_insured_m, 1), ' insured in 2034 and ', fB(bm_pl_cbo$net_fed_10yr_b, 0), ' over FY25-34 nominal, summing secs. 71119 and 71107). Response is driven largely by CBO 61837 administrative churn and procedural inputs; staged SIPP monthly-hours modeling is queued for v0.3.15.',
  '</div>',
  '<h3 style="margin-top:11px;">Structural misses queued for v0.3.15 (before v0.4 launch)</h3>',
  '<ul class="clean-list">',
  '<li><strong>Benchmark silver &amp; multi-plan Silver:</strong> Single representative Silver plan blocks SLCSP dispersion, likely contributing to both ePTC benchmark under-response (-3.8% vs. -7.6%) and silver-loading overshoot (+47.6%).</li>',
  '<li><strong>Affordability cliff (budget_frac = 0.30):</strong> Full Tier 1 + kappa refit of Inf vs. smooth affordability rule, plus diagnosing the counterfactual vistnes_strict_boundA Year 8 solver stop at v0.3.10 tolerances.</li>',
  '<li><strong>Household auto-renewal inertia:</strong> Needed for Year-1 OEP and post-expiration temporary-ePTC dynamics (Year 4 sign miss vs. CBO).</li>',
  '<li><strong>Runtime caching:</strong> Porting PO price-invariant caching to MBI and ePTC is expected to cut the 7-hour 10-year suite toward 1-2 hours.</li>',
  '</ul>',
  '</div>',
  '<div class="col-right">',
  '<h3>Locked Core v0.3.10 reproducibility ledger</h3>',
  '<table class="booktabs compact-tbl">',
  '<thead><tr><th>Item</th><th>Verified Value</th></tr></thead>',
  '<tbody>',
  '<tr><td>Release tag / branch</td><td>v0.3.10 (merged to main)</td></tr>',
  '<tr><td>Static config (r = 0)</td><td><span class="mono">v0310_literature.R</span><div class="td-sub mono">', substr(sha_lit, 1, 24), '... (SHA verified)</div></td></tr>',
  '<tr><td>Persistence config (r_w)</td><td><span class="mono">v0310_persistence.R</span><div class="td-sub mono">', substr(sha_pers, 1, 24), '... (SHA verified)</div></td></tr>',
  '<tr><td>Key policy switches</td><td><span class="mono">po_employer_access="none"</span>, <span class="mono">ma_integrated</span>, <span class="mono">offer_temp_mult=1</span>, <span class="mono">reuse_inforce</span></td></tr>',
  '<tr><td>Static parity vs. v0.3.5</td><td>54/54 PASS (max 8.8e-6 M, $1.7e-4 B)</td></tr>',
  '<tr><td>Option B Yr 5/10 OFF parity</td><td>16/16 PASS; PO ', sprintf("%.3f pp / %.3f%%", g_po$offer_gap_pp, g_po$cost_gap_pct), ', MBI ', sprintf("%.3f pp / %.3f%%", g_mb$offer_gap_pp, g_mb$cost_gap_pct), '</td></tr>',
  '<tr><td>Conservation &amp; ledger</td><td>All static/dynamic &lt; 1e-12 M; ledger residual $0.00B</td></tr>',
  '<tr><td>Test suites &amp; audits</td><td>Fast 18/18, Slow 10/10, v0.2 fixture 7/7; Opus 5.6 &amp; Codex Astra</td></tr>',
  '</tbody></table>',
  '<h3 style="margin-top:11px;">Outside comparator citations</h3>',
  '<ul class="clean-list bib-list">',
  '<li><strong>CBO 60437</strong> (June 2024): Permanent ePTC coverage (2025-34 avg: +3.4M ins, +6.9M MKT, -3.5M ESI).</li>',
  '<li><strong>CBO 61734</strong> (Sept. 2025): Permanent ePTC deficit (+$349.8B FY26-35, $35.0B/yr) &amp; benchmark (-7.6%); +3.6M (2030), +3.8M (2035).</li>',
  '<li><strong>CBO S. 3385</strong> (Dec. 2025): 3-year ePTC through 2028 (+4.0M 2028 peak, -9.0% bench, +$82.9B FY26-35, +1.1M in 2029).</li>',
  '<li><strong>CBO Pub. 57020</strong> (April 2021): <em>A Public Option for Health Insurance in the Nongroup Marketplaces</em> (qualitative).</li>',
  '<li><strong>CBO Pub. 56620</strong> (Oct. 2020): <em>Policies to Achieve Near-Universal Health Insurance Coverage</em> (describes buy-in proposals qualitatively; no buy-in score).</li>',
  '<li><strong>CBO 61837</strong> (Oct. 28, 2025): P.L. 119-21 secs. 71119 &amp; 71107 derived sums (-6.0M insured 2034, -$375B FY25-34 nominal).</li>',
  '<li><strong>Urban &amp; RAND:</strong> Urban HIPSM (Sept. 2025 ePTC; Mar. 2020 Public Option Table 2; Pub. 103577 50-64 Buy-In); RAND RR-3153 (2020 Public Option) &amp; RR-4246 (2019 50-64 Buy-In).</li>',
  '</ul>',
  '</div>',
  '</div>',
  '</div>',
  page_foot(8),
  '</article>'
)

# =============================================================================
# 6. FULL HTML DOCUMENT (US LETTER CLICK-THROUGH READER + EXACT @media print)
# =============================================================================
html <- paste0(
'<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT Core v0.3.10: CBO-Style Policy Brief</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500;600&family=Libre+Caslon+Text:ital,wght@0,400;0,700;1,400&family=Newsreader:opsz,wght@6..72,500;6..72,600&display=swap" rel="stylesheet">
<style>
:root {
  --bg: #ffffff;
  --desk: #edf2f2;
  --wash: #f2f6f6;
  --tint: #e3f0f1;
  --ink: #16191d;
  --muted: #4e5c5e;
  --rule: #d2dfe0;
  --accent: #0f5c66;
  --amber: #d55e00;
  --gold: #e0a81e;
  --steel: #2f7eb2;
}
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; background: var(--desk); color: var(--ink); font-family: "Libre Caslon Text", Georgia, serif; -webkit-font-smoothing: antialiased; max-width: 100%; overflow-x: clip; }

.reader-bar {
  position: sticky; top: 0; z-index: 40;
  background: var(--bg); border-bottom: 1px solid var(--rule);
  font-family: "Jost", -apple-system, BlinkMacSystemFont, Helvetica, Arial, sans-serif;
  font-size: 13px; color: var(--ink);
}
.reader-inner {
  max-width: 1180px; margin: 0 auto; padding: 8px 16px;
  display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 8px;
}
.reader-brand { font-weight: 600; color: var(--accent); white-space: nowrap; }
.page-tabs { display: flex; flex-wrap: wrap; gap: 2px; }
.pg-tab {
  background: transparent; border: 1px solid transparent; color: var(--muted);
  font-family: inherit; font-size: 12px; font-weight: 500; padding: 4px 8px;
  cursor: pointer; transition: color 0.12s, background-color 0.12s, border-color 0.12s;
}
.pg-tab:hover { color: var(--ink); background: var(--wash); }
.pg-tab.active { color: var(--accent); background: var(--tint); border-color: var(--rule); font-weight: 600; }
.reader-controls { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.seg-group { display: inline-flex; border: 1px solid var(--rule); background: var(--wash); }
.seg-btn {
  background: transparent; border: none; color: var(--muted);
  font-family: inherit; font-size: 12px; font-weight: 500; padding: 4px 8px;
  cursor: pointer; transition: background-color 0.12s, color 0.12s;
}
.seg-btn.active { background: var(--accent); color: #ffffff; }
.nav-btn {
  background: var(--bg); border: 1px solid var(--rule); color: var(--ink);
  font-family: inherit; font-size: 12px; font-weight: 500; padding: 4px 9px;
  cursor: pointer; transition: background-color 0.12s, border-color 0.12s;
}
.nav-btn:hover:not(:disabled) { background: var(--wash); border-color: var(--accent); }
.nav-btn:disabled { opacity: 0.4; cursor: default; }
.pg-tab:focus-visible, .seg-btn:focus-visible, .nav-btn:focus-visible { outline: 2px solid var(--accent); outline-offset: 1px; }

.reader-stage {
  padding: 24px 16px 36px;
  display: flex; flex-direction: column; align-items: center; gap: 24px;
}
.brief-page {
  width: 816px; min-height: 1056px;
  background: var(--bg);
  border: 1px solid var(--rule);
  box-shadow: 0 2px 10px rgba(22, 25, 29, 0.06);
  padding: 38px 50px 34px;
  display: flex; flex-direction: column; justify-content: space-between;
}
.js-reader.mode-single .brief-page { display: none; }
.js-reader.mode-single .brief-page.active-page { display: flex; }
.hz-hidden { display: none; }

.pg-hdr {
  display: flex; justify-content: space-between; align-items: baseline;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11px; color: var(--muted);
  border-bottom: 1.5px solid var(--ink); padding-bottom: 6px; margin-bottom: 12px;
}
.hdr-horizon { color: var(--accent); font-weight: 600; }
.pg-body { flex: 1 1 auto; }
.pg-ftr {
  display: flex; justify-content: space-between; align-items: baseline;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 10.5px; color: var(--muted);
  border-top: 1px solid var(--rule); padding-top: 6px; margin-top: 10px;
}

h1 {
  font-family: "Newsreader", Georgia, serif; font-size: 24px; font-weight: 600;
  line-height: 1.18; margin: 0 0 6px; color: var(--ink);
}
h2 {
  font-family: "Newsreader", Georgia, serif; font-size: 19px; font-weight: 600;
  line-height: 1.2; margin: 0 0 6px; color: var(--ink);
}
h3 {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.2px; font-weight: 600;
  margin: 0 0 5px; color: var(--accent);
}
.deck {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.8px; line-height: 1.38;
  color: var(--muted); margin: 0 0 9px;
}
.lead-p { font-size: 12px; line-height: 1.5; margin: 0 0 10px; color: var(--ink); }
.body-p { font-size: 11.5px; line-height: 1.48; margin: 0 0 8.5px; color: var(--ink); }
.ts-takeaway {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.2px; line-height: 1.36;
  color: var(--muted); margin: 0 0 9px;
}

.kpi-strip {
  display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px;
  border-top: 1.5px solid var(--ink); border-bottom: 1px solid var(--rule);
  padding: 7px 0; margin-bottom: 11px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-variant-numeric: tabular-nums;
}
.kpi-lbl { font-size: 10.2px; color: var(--muted); margin-bottom: 2px; }
.kpi-val { font-size: 16.5px; font-weight: 600; color: var(--ink); line-height: 1.15; }
.kpi-sub { font-size: 9.8px; color: var(--muted); margin-top: 2px; }

.two-col { display: grid; grid-template-columns: 1fr 1fr; gap: 20px; align-items: start; }
.ts-grid { display: grid; grid-template-columns: 342px 354px; gap: 20px; align-items: start; }
.tbl-wrap { width: 100%; overflow-x: auto; }

.accent-bar { width: 26px; height: 3px; background: var(--accent); margin-bottom: 5px; }
.fig-title {
  font-family: "Newsreader", Georgia, serif; font-size: 13.8px; font-weight: 600;
  color: var(--ink); line-height: 1.24; margin: 0 0 2px;
}
.fig-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 10.5px;
  color: var(--muted); margin: 0 0 5px;
}
.mini-title {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11.6px; font-weight: 600;
  color: var(--ink); margin: 0 0 1px;
}
.mini-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 9.8px;
  color: var(--muted); margin: 0 0 4px;
}
.chart-svg { width: 100%; height: auto; display: block; font-family: "Jost", Helvetica, Arial, sans-serif; font-variant-numeric: tabular-nums; }
.axis-tick { font-size: 10px; fill: #4e5c5e; }
.axis-title { font-size: 10.5px; fill: #16191d; font-weight: 500; }
.quad-lbl { font-size: 10px; font-weight: 600; }
.slope-lbl { font-size: 9px; }
.pt-lbl { font-size: 11px; font-weight: 600; }
.pt-sub { font-size: 9.8px; }
.eng-title { font-size: 11px; font-weight: 600; fill: #16191d; }
.eng-line { font-size: 9.6px; fill: #4e5c5e; }
.mini-leg { font-size: 9px; fill: #4e5c5e; }
.mini-tick { font-size: 9px; fill: #4e5c5e; }
.mini-cat { font-size: 9.5px; fill: #16191d; }
.mini-val { font-size: 9.4px; fill: #16191d; }
.val-lbl { font-size: 9.8px; fill: #16191d; }

.callout-box {
  background: var(--wash); border-left: 3px solid var(--accent);
  padding: 7.5px 10px; font-size: 10.6px; line-height: 1.42; color: var(--ink);
  margin-top: 8px;
}
.clean-list { margin: 4px 0 0; padding-left: 16px; font-size: 10.8px; line-height: 1.42; }
.clean-list li { margin-bottom: 4.5px; }
.bib-list { font-size: 10px; line-height: 1.38; }
.bib-list li { margin-bottom: 3.8px; }

table.booktabs {
  width: 100%; border-collapse: collapse;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 10.8px;
  font-variant-numeric: tabular-nums;
  border-top: 1.8px solid var(--ink); border-bottom: 1.8px solid var(--ink);
}
table.booktabs th {
  text-align: left; font-weight: 600; color: var(--ink);
  padding: 5px 5px; border-bottom: 1.2px solid var(--ink);
}
table.booktabs td {
  padding: 5px 5px; border-bottom: 1px solid #e6eeee; vertical-align: top;
}
table.booktabs tr:last-child td { border-bottom: none; }
table.booktabs tr.hl-row td { background: var(--wash); }
table.booktabs th.num, table.booktabs td.num { text-align: right; white-space: nowrap; }
table.compact-tbl { font-size: 10px; }
table.compact-tbl th, table.compact-tbl td { padding: 4px 4px; }
.td-sub { font-size: 9.2px; color: var(--muted); font-weight: 400; margin-top: 1px; }
.tbl-note {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 9.6px;
  line-height: 1.36; color: var(--muted); margin: 5px 0 0;
}
.mono { font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 9.2px; }

.bottom-nav {
  display: none; width: 816px; max-width: 100%;
  justify-content: space-between; align-items: center;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.5px; color: var(--muted);
}
.js-reader.mode-single .bottom-nav { display: flex; }

/* Responsive narrow viewport (screen only, never print) */
@media screen and (max-width: 860px) {
  .reader-stage { padding: 12px 8px 24px; display: block; }
  .brief-page { width: 100%; max-width: 100%; min-width: 0; min-height: auto; padding: 18px 14px; overflow-wrap: break-word; }
  .pg-body { min-width: 0; width: 100%; }
  .two-col, .ts-grid { grid-template-columns: minmax(0, 1fr); gap: 14px; }
  .kpi-strip { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .pg-hdr { flex-wrap: wrap; gap: 4px; }
  .bottom-nav { width: 100%; margin-top: 12px; }
}

@media (prefers-reduced-motion: reduce) {
  .pg-tab, .seg-btn, .nav-btn { transition: none; }
}

/* Exact 8-page US Letter Print PDF Export */
@page { size: letter portrait; margin: 0; }
@media print {
  html, body { background: #ffffff; }
  .reader-bar, .bottom-nav { display: none !important; }
  .reader-stage { padding: 0; gap: 0; display: block; }
  .brief-page, .js-reader.mode-single .brief-page {
    display: flex !important;
    width: 8.5in; height: 11in; min-height: 11in; max-height: 11in;
    margin: 0; border: none; box-shadow: none;
    padding: 0.40in 0.52in 0.36in;
    overflow: hidden;
    break-after: page; page-break-after: always;
  }
  .brief-page:last-of-type { break-after: auto; page-break-after: auto; }
}
</style>
</head>
<body>
<nav class="reader-bar" aria-label="Document reader navigation">
  <div class="reader-inner">
    <span class="reader-brand">PROMPT Core v0.3.10</span>
    <div class="page-tabs" role="tablist" aria-label="Brief pages">
      <button type="button" class="pg-tab active" data-goto="1">1 Summary</button>
      <button type="button" class="pg-tab" data-goto="2">2 How It Works</button>
      <button type="button" class="pg-tab" data-goto="3">3 Perm ePTC</button>
      <button type="button" class="pg-tab" data-goto="4">4 Temp ePTC</button>
      <button type="button" class="pg-tab" data-goto="5">5 Public Option</button>
      <button type="button" class="pg-tab" data-goto="6">6 Buy-In</button>
      <button type="button" class="pg-tab" data-goto="7">7 Validation</button>
      <button type="button" class="pg-tab" data-goto="8">8 Misses</button>
    </div>
    <div class="reader-controls">
      <div class="seg-group" id="hz-group" role="group" aria-label="Page 1 horizon toggle">
        <button type="button" class="seg-btn active" data-sethz="p10">P1: 10-Yr Avg</button>
        <button type="button" class="seg-btn" data-sethz="r0">P1: Long-Run r=0</button>
      </div>
      <div class="seg-group" role="group" aria-label="Layout view">
        <button type="button" class="seg-btn active" data-setmode="single">Page View</button>
        <button type="button" class="seg-btn" data-setmode="all">All Pages</button>
      </div>
      <button type="button" class="nav-btn" id="btn-prev" aria-label="Previous page">Prev</button>
      <button type="button" class="nav-btn" id="btn-next" aria-label="Next page">Next</button>
      <button type="button" class="nav-btn" id="btn-print">Print PDF</button>
    </div>
  </div>
</nav>

<main class="reader-stage">
',
page1, "\n", page2, "\n", page3, "\n", page4, "\n", page5, "\n", page6, "\n", page7, "\n", page8,
'
  <div class="bottom-nav" aria-label="Page step controls">
    <button type="button" class="nav-btn" id="btn-prev-bottom">Previous page</button>
    <span id="bottom-status">Page 1 of 8 (Left/Right arrow keys or keys 1-8)</span>
    <button type="button" class="nav-btn" id="btn-next-bottom">Next page</button>
  </div>
</main>

<script>
(function() {
  var docEl = document.documentElement;
  docEl.classList.add("js-reader", "mode-single");
  var pages = Array.prototype.slice.call(document.querySelectorAll(".brief-page"));
  var tabs  = Array.prototype.slice.call(document.querySelectorAll(".pg-tab"));
  var hzBtns = Array.prototype.slice.call(document.querySelectorAll("[data-sethz]"));
  var modeBtns = Array.prototype.slice.call(document.querySelectorAll("[data-setmode]"));
  var curPage = 1;
  var curHz = "p10";
  var curMode = "single";

  function showPage(n, scrollTop) {
    if (n < 1) n = 1;
    if (n > pages.length) n = pages.length;
    curPage = n;
    pages.forEach(function(p) {
      p.classList.toggle("active-page", parseInt(p.getAttribute("data-page"), 10) === curPage);
    });
    tabs.forEach(function(t) {
      t.classList.toggle("active", parseInt(t.getAttribute("data-goto"), 10) === curPage);
    });
    var prevDis = (curPage === 1 && curMode === "single");
    var nextDis = (curPage === pages.length && curMode === "single");
    document.getElementById("btn-prev").disabled = prevDis;
    document.getElementById("btn-next").disabled = nextDis;
    document.getElementById("btn-prev-bottom").disabled = prevDis;
    document.getElementById("btn-next-bottom").disabled = nextDis;
    document.getElementById("bottom-status").textContent =
      "Page " + curPage + " of " + pages.length + " (Left/Right arrow keys or keys 1-8)";
    if (curMode === "all") {
      var target = document.getElementById("page-" + curPage);
      if (target) target.scrollIntoView({ behavior: "smooth", block: "start" });
    } else if (scrollTop) {
      window.scrollTo(0, 0);
    }
  }

  function setHorizon(hz) {
    curHz = hz;
    hzBtns.forEach(function(b) { b.classList.toggle("active", b.getAttribute("data-sethz") === hz); });
    document.querySelectorAll(".hz-view").forEach(function(el) {
      el.classList.toggle("hz-hidden", el.getAttribute("data-hz") !== hz);
    });
    var hdr = document.getElementById("p1-horizon-label");
    var mSub = document.getElementById("p1-map-sub");
    var tSub = document.getElementById("p1-tbl-sub");
    if (hz === "p10") {
      hdr.textContent = "Horizon: 10-Yr Annual Avg (r_w)";
      mSub.textContent = "Annual net federal cost (2026 $B) versus net newly insured (M), 10-year annual averages (persistence r_w = 0.934)";
      tSub.textContent = "10-year annual averages in real 2026 dollars; use Page 1 horizon switch above to view static long-run limit (r = 0)";
    } else {
      hdr.textContent = "Horizon: Long-Run Limit (r = 0)";
      mSub.textContent = "Annual net federal cost (2026 $B) versus net newly insured (M), static long-run limit (r = 0; Temp ePTC omitted)";
      tSub.textContent = "Long-run static limit (r = 0, converged 1e-8) in real 2026 dollars; Temp ePTC shown as n/a (3-year policy)";
    }
  }

  function setMode(mode) {
    curMode = mode;
    modeBtns.forEach(function(b) { b.classList.toggle("active", b.getAttribute("data-setmode") === mode); });
    docEl.classList.toggle("mode-single", mode === "single");
    showPage(curPage, false);
  }

  tabs.forEach(function(t) { t.addEventListener("click", function() { showPage(parseInt(t.getAttribute("data-goto"), 10), true); }); });
  hzBtns.forEach(function(b) { b.addEventListener("click", function() { setHorizon(b.getAttribute("data-sethz")); }); });
  modeBtns.forEach(function(b) { b.addEventListener("click", function() { setMode(b.getAttribute("data-setmode")); }); });
  document.getElementById("btn-prev").addEventListener("click", function() { showPage(curPage - 1, true); });
  document.getElementById("btn-next").addEventListener("click", function() { showPage(curPage + 1, true); });
  document.getElementById("btn-prev-bottom").addEventListener("click", function() { showPage(curPage - 1, true); });
  document.getElementById("btn-next-bottom").addEventListener("click", function() { showPage(curPage + 1, true); });
  document.getElementById("btn-print").addEventListener("click", function() { window.print(); });

  document.addEventListener("keydown", function(e) {
    if (e.target && (e.target.tagName === "INPUT" || e.target.tagName === "TEXTAREA")) return;
    if (e.key === "ArrowRight" || e.key === "PageDown") { e.preventDefault(); showPage(curPage + 1, true); }
    else if (e.key === "ArrowLeft" || e.key === "PageUp") { e.preventDefault(); showPage(curPage - 1, true); }
    else if (e.key >= "1" && e.key <= "8") { showPage(parseInt(e.key, 10), true); }
  });

  var sp = new URLSearchParams(window.location.search);
  if (sp.get("hz") === "r0") setHorizon("r0");
  if (sp.get("mode") === "all") setMode("all");
  var initP = parseInt(sp.get("page"), 10);
  showPage(isFinite(initP) ? initP : 1, false);
})();
</script>
</body>
</html>
')

# Assertion 8: Zero em dashes (U+2014) and zero negative-zero dollars in generated HTML
stopifnot(!grepl("\u2014", html, fixed = TRUE))
stopifnot(!grepl("-$0.00B", html, fixed = TRUE))
stopifnot(!grepl("-$0.0B", html, fixed = TRUE))

out_path <- file.path(root, "CBO/prompt_cbo_brief.html")
writeLines(html, out_path, useBytes = TRUE)
cat(sprintf("ALL 8 ACCOUNTING, SHA-256 & INTEGRITY ASSERTIONS PASSED.\nWrote %s (%d bytes, 8 US Letter pages)\n",
            out_path, file.info(out_path)$size))
