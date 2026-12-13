#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/render_report.R
# Builds standalone light-mode HTML report (prompt_v02_report.html) combining:
#   1. Reality checks (2025-2026 expiration, silver loading, Tier 1 elasticities)
#   2. 2027 prospective forecasts (L and A)
#   3. Cross-model policy scorecard (L and A vs CBO, Urban, RAND)
#
# Run from repository root:
#   Rscript choice_model/scorecard/render_report.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
if (!file.exists(file.path(root, "choice_model/R/00_params.R"))) {
  stop("Run from the repository root.", call. = FALSE)
}

esc <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub("\"", "&quot;", x, fixed = TRUE)
  x
}

fmt_num <- function(x, digits = 2, signed = FALSE, suffix = "") {
  if (is.null(x) || length(x) == 0 || is.na(x)) return("<span class=\"muted\">Pending</span>")
  fmt <- paste0("%", if (signed) "+" else "", ".", digits, "f")
  paste0(sprintf(fmt, as.numeric(x)), suffix)
}

fmt_plain <- function(x, digits = 2, signed = FALSE, suffix = "") {
  if (is.null(x) || length(x) == 0 || is.na(x)) return("n/a")
  fmt <- paste0("%", if (signed) "+" else "", ".", digits, "f")
  paste0(sprintf(fmt, as.numeric(x)), suffix)
}

fmt_dollar <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x)) return("n/a")
  v <- as.numeric(x)
  sprintf("%s$%.1fB", if (v >= 0) "+" else "-", abs(v))
}

# ---- 1. Load existing validation & forecast CSVs ----
t1_a <- fread("results/validation_v2/calibration_a/tier1_A.csv")
b1_l <- fread("results/validation_v2/tier2_backcast_1_addendum1.csv")
b1_a <- fread("results/validation_v2/calibration_a/backcast_1_A.csv")
b2_l <- fread("results/validation_v2/tier2_backcast_2_addendum1.csv")
b2_a <- fread("results/validation_v2/calibration_a/backcast_2_A.csv")
f27_l <- fread("results/validation_v2/prospective_2027_forecasts_addendum1.csv")
f27_a <- fread("results/validation_v2/prospective_2027_forecasts_A.csv")
bench <- fread("results/scorecard_v02/benchmarks.csv")

scores_path <- "results/scorecard_v02/policy_scores.csv"
scores <- if (file.exists(scores_path)) fread(scores_path) else data.table(
  policy_id = character(), policy_label = character(), calibration = character(),
  timing = character(), d_insured_m = numeric(), d_mkt_m = numeric(),
  d_esi_m = numeric(), d_mcd_m = numeric(), d_off_m = numeric(), d_un_m = numeric(),
  bench_pct = numeric(), ptc_change_b = numeric(), mcd_fed_b = numeric(),
  esi_excl_b = numeric(), net_fed_1yr_b = numeric(), offers_lost_m = numeric(),
  elapsed_s = numeric(), run_date = character(), note = character()
)

# ---- 2. Helper: build inline SVG horizontal comparison chart (Reality Checks) ----
reality_rows <- data.table(
  label = c(
    "CommCare $39/mo shock (fitted in L)",
    "Tebaldi $120/yr shock (fitted in L)",
    "2025-26 expiration: individual market",
    "2025-26 expiration: Marketplace >400% FPL",
    "2018 silver loading: 250-400% FPL"
  ),
  val_L = c(
    t1_a[moment == "commcare_any_beta", L],
    t1_a[moment == "tebaldi_overall", L],
    b1_l[metric == "individual_market", value],
    b1_l[metric == "marketplace_gt400", value],
    b2_l[metric == "marketplace_250_400", value]
  ),
  val_A = c(
    t1_a[moment == "commcare_any_beta", A],
    t1_a[moment == "tebaldi_overall", A],
    b1_a[metric == "individual_market", value],
    b1_a[metric == "marketplace_gt400", value],
    b2_a[metric == "marketplace_250_400", value]
  ),
  obs_mid = c(-25.5, -5.68, -18.0, -34.7, 11.0),
  obs_lo  = c(-27.0, -6.68, -22.0, -55.0, 8.0),
  obs_hi  = c(-24.0, -4.68, -10.0, -35.0, 14.0),
  obs_lbl = c("-27% to -24%", "-5.7% (+/-1 pp)", "-18% (KFF Jun)", "-34.7% (FUSA)", "+8% to +14% (Drake)")
)

build_reality_svg <- function(dt) {
  w <- 900; row_h <- 56; top_m <- 34; bot_m <- 42; left_m <- 270; right_m <- 70
  h <- top_m + nrow(dt) * row_h + bot_m
  xmin <- -60; xmax <- 60
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(-60, 60, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Reality check comparison of Calibration L, Calibration A, and empirical targets">', w, h))
  # Vertical gridlines + axis labels
  for (tk in ticks) {
    x <- sx(tk)
    stroke <- if (tk == 0) "#16191d" else "#e6eeee"
    sw <- if (tk == 0) "1.5" else "1"
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 6, x, h - bot_m, stroke, sw),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%s%%</text>', x, h - bot_m + 18, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    yc <- top_m + (i - 0.5) * row_h
    # Subtle alternating guide
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    # Row label
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13.5" font-weight="500" fill="#16191d">%s</text>', yc - 2, esc(r$label)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Target: %s</text>', yc + 14, esc(r$obs_lbl))
    )
    # Empirical band rectangle
    xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid)
    parts <- c(parts,
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="16" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', min(xlo, xhi), yc - 8, max(2, abs(xhi - xlo))),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#4e5c5e" stroke-width="2"/>', xm, yc - 10, xm, yc + 10)
    )
    # L dot (Deep Teal) and A dot (Burnt Amber)
    xL <- sx(r$val_L); xA <- sx(r$val_A)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8b95a0" stroke-width="1.5" stroke-dasharray="3,2"/>', xL, yc, xA, yc),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="#0f5c66"/>', xL, yc),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="#d55e00"/>', xA, yc)
    )
    # Direct value labels (offset vertically if close)
    close_pts <- abs(xL - xA) < 42
    yL_txt <- if (close_pts) yc - 12 else yc - 11
    yA_txt <- if (close_pts) yc + 21 else yc - 11
    parts <- c(parts,
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%+.1f%%</text>', xL, yL_txt, r$val_L),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#d55e00">%+.1f%%</text>', xA, yA_txt, r$val_A)
    )
  }

  # Legend at top right (direct, minimal)
  parts <- c(parts,
    '<circle cx="560" cy="14" r="5" fill="#0f5c66"/><text x="571" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">L (Literature, &#946;=58.1)</text>',
    '<circle cx="715" cy="14" r="5" fill="#d55e00"/><text x="726" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">A (2026-anchored, &#946;=25.0)</text>',
    '<rect x="385" y="8" width="16" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><text x="407" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">Empirical band</text>',
    '</svg>'
  )
  paste(parts, collapse = "\n")
}

# ---- 3. Helper: build inline SVG cross-model insured comparison chart ----
policy_order <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin", "medikids")
policy_short <- c(
  eptc_perm = "ePTC Extension (Permanent)",
  eptc_temp = "ePTC Extension (Through 2028)",
  pl119_wr_rd = "P.L. 119-21 work req. + redeterm.",
  public_option = "Public Option",
  medicare_buyin = "Medicare Buy-In (Age 55+)",
  medikids = "MediKids (Ages 0-18)"
)

build_policy_svg <- function(bench_dt, scores_dt) {
  w <- 900; row_h <- 64; top_m <- 34; bot_m <- 42; left_m <- 235; right_m <- 65
  h <- top_m + length(policy_order) * row_h + bot_m

  # Pick primary benchmark per policy (first row = CBO when available)
  rows <- rbindlist(lapply(policy_order, function(pid) {
    b <- bench_dt[policy_id == pid][1]
    sL <- scores_dt[policy_id == pid & calibration == "L"]
    sA <- scores_dt[policy_id == pid & calibration == "A"]
    data.table(
      policy_id = pid,
      label = policy_short[[pid]],
      bench_src = if (nrow(b)) b$source else "",
      bench_val = if (nrow(b)) b$d_insured_m else NA_real_,
      val_L = if (nrow(sL)) sL$d_insured_m[1] else NA_real_,
      val_A = if (nrow(sA)) sA$d_insured_m[1] else NA_real_
    )
  }))

  all_vals <- c(rows$bench_val, rows$val_L, rows$val_A, -12, 6)
  all_vals <- all_vals[is.finite(all_vals)]
  xmin <- floor(min(all_vals) / 2) * 2
  xmax <- ceiling(max(all_vals) / 2) * 2
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  x0 <- sx(0)
  ticks <- pretty(c(xmin, xmax), n = 6)
  ticks <- ticks[ticks >= xmin & ticks <= xmax]

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Change in insured population: PROMPT L and A versus CBO and institutional benchmarks">', w, h))
  for (tk in ticks) {
    x <- sx(tk)
    stroke <- if (tk == 0) "#16191d" else "#e6eeee"
    sw <- if (tk == 0) "1.5" else "1"
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 6, x, h - bot_m, stroke, sw),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%sM</text>', x, h - bot_m + 18, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }

  for (i in seq_len(nrow(rows))) {
    r <- rows[i]
    yc <- top_m + (i - 0.5) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13.5" font-weight="500" fill="#16191d">%s</text>', yc - 2, esc(r$label)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Ref: %s</text>', yc + 14, esc(r$bench_src))
    )
    # Benchmark bar (Pewter Gray)
    if (is.finite(r$bench_val)) {
      xb <- sx(r$bench_val)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="10" fill="#8b95a0"/>', min(x0, xb), yc - 18, max(1.5, abs(xb - x0))))
      tx <- if (r$bench_val >= 0) xb + 5 else xb - 5
      anc <- if (r$bench_val >= 0) "start" else "end"
      parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%+.1fM</text>', tx, yc - 9, anc, r$bench_val))
    }
    # L bar (Deep Teal)
    if (is.finite(r$val_L)) {
      xL <- sx(r$val_L)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="10" fill="#0f5c66"/>', min(x0, xL), yc - 5, max(1.5, abs(xL - x0))))
      tx <- if (r$val_L >= 0) xL + 5 else xL - 5
      anc <- if (r$val_L >= 0) "start" else "end"
      parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#0f5c66">%+.1fM</text>', tx, yc + 4, anc, r$val_L))
    }
    # A bar (Burnt Amber)
    if (is.finite(r$val_A)) {
      xA <- sx(r$val_A)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="10" fill="#d55e00"/>', min(x0, xA), yc + 8, max(1.5, abs(xA - x0))))
      tx <- if (r$val_A >= 0) xA + 5 else xA - 5
      anc <- if (r$val_A >= 0) "start" else "end"
      parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#d55e00">%+.1fM</text>', tx, yc + 17, anc, r$val_A))
    }
    if (!is.finite(r$val_L) && !is.finite(r$val_A)) {
      parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">PROMPT L &amp; A pending scorecard run</text>', left_m + 10, yc + 12))
    }
  }

  parts <- c(parts,
    '<rect x="380" y="9" width="14" height="10" fill="#8b95a0"/><text x="400" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">CBO / Benchmark</text>',
    '<rect x="530" y="9" width="14" height="10" fill="#0f5c66"/><text x="550" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">PROMPT L (Literature)</text>',
    '<rect x="700" y="9" width="14" height="10" fill="#d55e00"/><text x="720" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">PROMPT A (2026-anchored)</text>',
    '</svg>'
  )
  paste(parts, collapse = "\n")
}

# ---- 4. Build HTML tables ----
# Table 1: Reality checks & calibration moments
reality_table_rows <- paste(c(
  sprintf('<tr><td>CommCare $39/mo premium shock</td><td>Fitted (L)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-27%% to -24%%</td><td>L hits lower edge; A is less price-sensitive by design</td></tr>',
          fmt_plain(t1_a[moment == "commcare_any_beta", L], 1, TRUE, "%"), fmt_plain(t1_a[moment == "commcare_any_beta", A], 1, TRUE, "%")),
  sprintf('<tr><td>Tebaldi $120/yr premium shock</td><td>Fitted (L)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-5.7%% (+/-1 pp)</td><td>L inside band; A sits at roughly half L</td></tr>',
          fmt_plain(t1_a[moment == "tebaldi_overall", L], 1, TRUE, "%"), fmt_plain(t1_a[moment == "tebaldi_overall", A], 1, TRUE, "%")),
  sprintf('<tr><td>Employer offer elasticity (0-49 / 50-499 / 500+)</td><td>Fitted (L &amp; A)</td><td class="num">%.2f / %.2f / %.2f</td><td class="num">%.2f / %.2f / %.2f</td><td class="num">AFG bands</td><td>All three firm-size bins inside AFG bands in both L and A</td></tr>',
          t1_a[moment == "offer_0_49", L], t1_a[moment == "offer_50_499", L], t1_a[moment == "offer_500_plus", L],
          t1_a[moment == "offer_0_49", A], t1_a[moment == "offer_50_499", A], t1_a[moment == "offer_500_plus", A]),
  sprintf('<tr class="highlight"><td>2025-26 expiration: individual market (MKT+OFF)</td><td>Backcast (L) / Fit (A)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-18.0%% (KFF Jun)</td><td>L overshoots by 8.5 pp; A is anchored to -18.0%%</td></tr>',
          fmt_plain(b1_l[metric == "individual_market", value], 1, TRUE, "%"), fmt_plain(b1_a[metric == "individual_market", value], 1, TRUE, "%")),
  sprintf('<tr><td>2025-26 expiration: Marketplace &gt;400%% FPL</td><td>Backcast</td><td class="num">%s</td><td class="num">%s</td><td class="num">-34.7%% (FUSA OEP)</td><td>Both models spread exits evenly instead of concentrating at the 400%% cliff</td></tr>',
          fmt_plain(b1_l[metric == "marketplace_gt400", value], 1, TRUE, "%"), fmt_plain(b1_a[metric == "marketplace_gt400", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: gross silver premium</td><td>Mechanical check</td><td class="num">%s</td><td class="num">%s</td><td class="num">+11.4%% (+/-3 pp)</td><td>Both calibrations match mechanical silver-load pricing</td></tr>',
          fmt_plain(b2_l[metric == "gross_silver_premium", value], 1, TRUE, "%"), fmt_plain(b2_a[metric == "gross_silver_premium", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: Marketplace 250-400%% FPL</td><td>Backcast</td><td class="num">%s</td><td class="num">%s</td><td class="num">+8%% to +14%%</td><td>Both overshoot Drake et al.; bronze share falls instead of rising</td></tr>',
          fmt_plain(b2_l[metric == "marketplace_250_400", value], 1, TRUE, "%"), fmt_plain(b2_a[metric == "marketplace_250_400", value], 1, TRUE, "%"))
), collapse = "\n")

# Table 2: Frozen 2027 prospective forecasts
f27_table_rows <- paste(c(
  sprintf('<tr><td>US Marketplace enrollment (2027)</td><td class="num">%.2fM</td><td class="num">%.2fM</td><td>CMS Early 2027 effectuation snapshot</td></tr>',
          f27_l[metric == "MKT", forecast], f27_a[metric == "MKT", forecast]),
  sprintf('<tr><td>US Individual market, MKT + OFF (2027)</td><td class="num">%.2fM</td><td class="num">%.2fM</td><td>KFF June 2027 insurer-filing analysis</td></tr>',
          f27_l[metric == "MKT_plus_OFF", forecast], f27_a[metric == "MKT_plus_OFF", forecast]),
  sprintf('<tr><td>Iowa Medicaid work requirement (applicable adults)</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "IA", change_pct], f27_a[state == "IA", change_pct]),
  sprintf('<tr><td>Montana Medicaid work requirement (applicable adults)</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "MT", change_pct], f27_a[state == "MT", change_pct]),
  sprintf('<tr><td>Nebraska Medicaid work requirement (applicable adults)</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "NE", change_pct], f27_a[state == "NE", change_pct])
), collapse = "\n")

# Table 3: Cross-model policy scorecard
policy_table_rows <- paste(unlist(lapply(policy_order, function(pid) {
  b_rows <- bench[policy_id == pid]
  sL <- scores[policy_id == pid & calibration == "L"]
  sA <- scores[policy_id == pid & calibration == "A"]
  out <- character()
  # Benchmark row(s)
  for (j in seq_len(nrow(b_rows))) {
    b <- b_rows[j]
    out <- c(out, sprintf(
      '<tr class="bench-row"><td><strong>%s</strong><div class="sub">%s</div></td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      if (j == 1) esc(policy_short[[pid]]) else "",
      esc(b$timing),
      esc(b$source),
      fmt_plain(b$d_insured_m, 1, TRUE),
      fmt_plain(b$d_mkt_m, 1, TRUE),
      fmt_plain(b$d_esi_m, 1, TRUE),
      fmt_plain(b$d_mcd_m, 1, TRUE),
      fmt_plain(b$bench_pct, 1, TRUE, "%"),
      fmt_dollar(b$net_fed_1yr_b)
    ))
  }
  # PROMPT L row
  if (nrow(sL)) {
    r <- sL[1]
    out <- c(out, sprintf(
      '<tr><td></td><td>PROMPT L (Literature)</td><td class="num teal">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      fmt_num(r$d_insured_m, 2, TRUE), fmt_num(r$d_mkt_m, 2, TRUE), fmt_num(r$d_esi_m, 2, TRUE),
      fmt_num(r$d_mcd_m, 2, TRUE), fmt_num(r$bench_pct, 1, TRUE, "%"),
      if (!is.na(r$net_fed_1yr_b)) fmt_dollar(r$net_fed_1yr_b) else "<span class=\"muted\">n/a</span>"
    ))
  } else {
    out <- c(out, '<tr><td></td><td>PROMPT L (Literature)</td><td class="num" colspan="6"><span class="muted">Pending run (run_scorecard.R)</span></td></tr>')
  }
  # PROMPT A row
  if (nrow(sA)) {
    r <- sA[1]
    out <- c(out, sprintf(
      '<tr class="group-end"><td></td><td>PROMPT A (2026-anchored)</td><td class="num amber">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      fmt_num(r$d_insured_m, 2, TRUE), fmt_num(r$d_mkt_m, 2, TRUE), fmt_num(r$d_esi_m, 2, TRUE),
      fmt_num(r$d_mcd_m, 2, TRUE), fmt_num(r$bench_pct, 1, TRUE, "%"),
      if (!is.na(r$net_fed_1yr_b)) fmt_dollar(r$net_fed_1yr_b) else "<span class=\"muted\">n/a</span>"
    ))
  } else {
    out <- c(out, '<tr class="group-end"><td></td><td>PROMPT A (2026-anchored)</td><td class="num" colspan="6"><span class="muted">Pending run (run_scorecard.R)</span></td></tr>')
  }
  out
})), collapse = "\n")

# ---- 4b. Cross-model narrative, filled from policy_scores.csv so prose and table cannot drift ----
sv <- function(pid, cal, col) {
  x <- scores[policy_id == pid & calibration == cal][[col]]
  if (length(x) && !is.null(x)) as.numeric(x[1]) else NA_real_
}
m1 <- function(x) fmt_plain(x, 1, TRUE)              # signed millions or percent, one decimal
m2 <- function(x) fmt_plain(x, 2, FALSE)             # unsigned, two decimals
b0 <- function(x) if (is.na(x)) "n/a" else sprintf("$%.0f billion", abs(x))
ma <- function(x) if (is.na(x)) "n/a" else sprintf("%.1f", abs(x))   # magnitude, for "falls 6.4 million"
po_a_done <- !is.na(sv("public_option", "A", "d_insured_m"))
po_a_text <- if (po_a_done) {
  sprintf("A gives the same pattern, with the insured gain further below the envelope (insured %s million, ESI %s million, private silver %s percent).",
          fmt_plain(sv("public_option", "A", "d_insured_m"), 2, TRUE), m1(sv("public_option", "A", "d_esi_m")), m1(sv("public_option", "A", "bench_pct")))
} else {
  "The A run of the public option is still pending."
}

cross_model_html <- paste0(
  '<p>These comparisons are not like for like, so read them for direction and rough size. PROMPT reports a steady state on the 2026 population, one year at a time, in 2026 dollars. CBO&#39;s federal costs are ten-year averages in nominal dollars, and its coverage numbers are for a specific year (2028 for the temporary extension, 2034 for P.L. 119-21). Coverage uses the ESI-priority convention: a person with employer coverage and Medicaid counts once, as ESI. CBO counts that person in both. The choice changes the Medicaid count for MediKids, not the ESI count.</p>',

  sprintf('<p><strong>Enhanced credits are where the prototype does best.</strong> On the temporary extension, L gains %s million insured against CBO&#39;s +4.0 million, and L and A bracket CBO&#39;s Marketplace gain (%s and %s million against +6.2 million). On the permanent extension, L lands at %s million against CBO&#39;s +3.4 million and Urban&#39;s +4.9 million; A is lower at %s million. Both calibrations get the ordering right: the temporary extension insures more people than the permanent one, as in CBO, because employers drop fewer offers when credits are scheduled to end (%s million offers lost under permanent L, %s million under temporary L). Under ESI priority the Medicaid spillover (%s to %s million) matches CBO and Urban (+0.4 to +0.5 million). Counted CBO&#39;s way it is smaller, %s to %s million: part of the ESI-priority gain is children who already had Medicaid alongside a parent&#39;s employer plan and drop the employer plan, and CBO&#39;s count had them in Medicaid all along.</p>',
          m1(sv("eptc_temp", "L", "d_insured_m")), m1(sv("eptc_temp", "L", "d_mkt_m")), m1(sv("eptc_temp", "A", "d_mkt_m")),
          m1(sv("eptc_perm", "L", "d_insured_m")), m1(sv("eptc_perm", "A", "d_insured_m")),
          m2(sv("eptc_perm", "L", "offers_lost_m")), m2(sv("eptc_temp", "L", "offers_lost_m")),
          m1(min(sapply(c("eptc_perm", "eptc_temp"), function(p) min(sv(p, "L", "d_mcd_m"), sv(p, "A", "d_mcd_m"))))),
          m1(max(sapply(c("eptc_perm", "eptc_temp"), function(p) max(sv(p, "L", "d_mcd_m"), sv(p, "A", "d_mcd_m"))))),
          m1(min(sapply(c("eptc_perm", "eptc_temp"), function(p) min(sv(p, "L", "d_mcd_any_m"), sv(p, "A", "d_mcd_any_m"))))),
          m1(max(sapply(c("eptc_perm", "eptc_temp"), function(p) max(sv(p, "L", "d_mcd_any_m"), sv(p, "A", "d_mcd_any_m")))))),

  sprintf('<p>Two misses show up on every credit run. ESI falls too much: %s million in L and %s million in A under the permanent extension, roughly double CBO&#39;s 3.5 million and Urban&#39;s 3.2 million. The excess comes from the employer offer module, which is calibrated to Abraham-Feldman-Graven elasticities and drops %s to %s million offers once credits are permanent. Benchmark premiums also fall too little, %s to %s percent against CBO&#39;s -7.6 to -9.0 and Urban&#39;s -5.7. The model reprices only for the risk mix of people who actually move, and most of its new Marketplace enrollees come out of ESI rather than uninsurance (%s million into the Marketplace, %s million out of ESI under permanent L), so the pool improves less than it would if entrants were mostly the healthy uninsured. One-year federal cost (%s in A, %s in L) runs above CBO&#39;s ten-year average of about $35 billion a year, the direction you would expect from the larger ESI-to-Marketplace shift.</p>',
          ma(sv("eptc_perm", "L", "d_esi_m")), ma(sv("eptc_perm", "A", "d_esi_m")),
          m2(sv("eptc_perm", "A", "offers_lost_m")), m2(sv("eptc_perm", "L", "offers_lost_m")),
          m1(sv("eptc_perm", "A", "bench_pct")), m1(min(sv("eptc_perm", "L", "bench_pct"), sv("eptc_temp", "L", "bench_pct"))),
          ma(sv("eptc_perm", "L", "d_mkt_m")), ma(sv("eptc_perm", "L", "d_esi_m")),
          b0(sv("eptc_perm", "A", "net_fed_1yr_b")), b0(sv("eptc_perm", "L", "net_fed_1yr_b"))),

  sprintf('<p><strong>P.L. 119-21 is close once the scope matches.</strong> PROMPT scores only two provisions: the Medicaid work requirement (sec. 71119) and six-month redeterminations (sec. 71107). CBO scored those same two at +5.3 million and +0.7 million uninsured in 2034, about 6.0 million together. Both calibrations put the loss at %s million, with Medicaid down %s million and federal Medicaid spending down about %s a year. CBO&#39;s -10.9 million for the full law also counts Marketplace integrity rules and other provisions the prototype leaves off, which is why PROMPT&#39;s Marketplace change is near zero against CBO&#39;s -3.0 million. L and A agree within 0.1 million because losing eligibility is mechanical and the price coefficient barely enters. CBO&#39;s ten-year savings for the two provisions ($375 billion over 2025 to 2034, starting in 2027) are not comparable to PROMPT&#39;s one-year steady state.</p>',
          ma(sv("pl119_wr_rd", "L", "d_insured_m")), ma(sv("pl119_wr_rd", "L", "d_mcd_m")), b0(sv("pl119_wr_rd", "L", "net_fed_1yr_b"))),

  sprintf('<p><strong>The public option is the clearest miss.</strong> Under L the insured gain (+%s million) lands just under the bottom of the +0.3 to +1.8 million envelope, but the composition is far off. ESI falls %s million and off-Marketplace nongroup coverage rises %s million, where the envelope has fewer than 0.5 million leaving ESI. The private silver premium drops %s percent. (For this row the premium column is private silver, not the credit benchmark, which falls at least as much.) That makes unsubsidized nongroup coverage cheap relative to employer plans, workers move, and the offer module amplifies it by dropping %s million offers even with no employer access to the public plan. Federal cost falls by %s a year: smaller credits (%s), tax revenue from people leaving tax-excluded ESI (%s), and the Basic Health Program and Section 1332 lines (%s). %s The inner CSR loading loop hit its 60-iteration cap at several trial premium levels (largest gap 1.7e-4), and the L and A runs took %.1f and %.1f hours, so treat this row as the least settled.</p>',
          m2(sv("public_option", "L", "d_insured_m")), ma(sv("public_option", "L", "d_esi_m")), ma(sv("public_option", "L", "d_off_m")),
          ma(sv("public_option", "L", "bench_pct")), m2(sv("public_option", "L", "offers_lost_m")),
          b0(sv("public_option", "L", "net_fed_1yr_b")), fmt_dollar(sv("public_option", "L", "ptc_gross_b")), fmt_dollar(sv("public_option", "L", "esi_excl_b")),
          fmt_dollar(sv("public_option", "L", "bhp_1332_b")), po_a_text,
          sv("public_option", "L", "elapsed_s") / 3600, sv("public_option", "A", "elapsed_s") / 3600),

  sprintf('<p><strong>Medicare buy-in looks reasonable.</strong> Take-up is %s million in L and %s million in A, inside the 1.5 to 4.5 million envelope, and the insured gain (%s and %s million) sits at the top of the +0.2 to +1.0 million range. ESI falls less than the envelope midpoint (%s million against 0.8 million) because this run holds employer offers fixed, so no firm drops coverage in response. The ACA benchmark barely moves (%s to %s percent against about -2 percent), since the buy-in pulls only %s to %s million people out of the Marketplace. Net federal cost is %s to %s a year.</p>',
          m2(sv("medicare_buyin", "L", "d_mbi_m")), m2(sv("medicare_buyin", "A", "d_mbi_m")),
          m1(sv("medicare_buyin", "L", "d_insured_m")), m1(sv("medicare_buyin", "A", "d_insured_m")),
          ma(sv("medicare_buyin", "L", "d_esi_m")),
          m1(sv("medicare_buyin", "L", "bench_pct")), m1(sv("medicare_buyin", "A", "bench_pct")),
          m2(-sv("medicare_buyin", "A", "d_mkt_m")), m2(-sv("medicare_buyin", "L", "d_mkt_m")),
          b0(sv("medicare_buyin", "A", "net_fed_1yr_b")), b0(sv("medicare_buyin", "L", "net_fed_1yr_b"))),

  sprintf('<p><strong>MediKids gets Medicaid enrollment right and the employer side wrong.</strong> Its comparison row is a stylized envelope, not a published score: +19 million Medicaid, with most privately insured children leaving employer plans (-15 million ESI). Under ESI priority PROMPT shows Medicaid up only %s to %s million. Counted the way CBO counts, with a child who has both sources counted in each, Medicaid rises %s to %s million, bracketing the envelope, because %s to %s million children hold both. ESI does not fall under either convention; it rises %s to %s million. The model lets families add MediKids and keep the employer plan, so it has no channel for the mass exit from employer coverage that the envelope assumes. Federal Medicaid spending rises %s to %s a year, partly because the ledger charges 25 percent of full child cost for each dual-enrolled child as secondary-payer wraparound, and the 100 percent FMAP adjustment for newly eligible children adds %s to %s more, for a net cost of %s to %s. One change in meaning: these runs use the as-written credit rule (IRC 36B(c)(2)(D)), under which a child eligible for MediKids keeps Marketplace credit eligibility unless enrolled, because the family-coverage variant refuses the stricter rule that bars the credit on eligibility alone.</p>',
          ma(sv("medikids", "L", "d_mcd_m")), ma(sv("medikids", "A", "d_mcd_m")),
          ma(sv("medikids", "L", "d_mcd_any_m")), ma(sv("medikids", "A", "d_mcd_any_m")),
          m2(sv("medikids", "L", "d_dual_m")), m2(sv("medikids", "A", "d_dual_m")),
          ma(sv("medikids", "A", "d_esi_m")), ma(sv("medikids", "L", "d_esi_m")),
          b0(sv("medikids", "L", "mcd_fed_b")), b0(sv("medikids", "A", "mcd_fed_b")),
          b0(sv("medikids", "L", "fmap100_b")), b0(sv("medikids", "A", "fmap100_b")),
          b0(sv("medikids", "L", "net_fed_1yr_b")), b0(sv("medikids", "A", "net_fed_1yr_b"))),

  sprintf('<p><strong>The federal ledger closes on every row.</strong> Net cost is the ledger&#39;s PTC gross line plus Medicaid, the ESI exclusion offset, and any module lines that are switched on: Basic Health Program and Section 1332 pass-through (on in both calibrations), the MediKids FMAP adjustment, the public plan backstop and start-up outlay, and the Medicare buy-in pool. The largest gap between net cost and the sum of those lines across all %d rows is %s. Every line, including memo lines that stay out of the net, is in policy_scores_ledger.csv. The earlier version of this scorecard saved only the PTC, Medicaid, and ESI columns, so they missed net cost by the Basic Health Program and Section 1332 lines (-$2.2 to +$0.4 billion) and, for MediKids, the FMAP adjustment.</p>',
          nrow(scores), if (all(is.na(scores$ledger_residual_b))) "n/a" else { r <- max(abs(scores$ledger_residual_b), na.rm = TRUE); if (r < 5e-4) "zero to rounding" else sprintf("$%.3f billion", r) }),

  '<p>The pattern across all six runs: PROMPT gets coverage levels for credit changes roughly right, and its employer side is too responsive. Whenever a policy makes nongroup coverage cheaper relative to ESI, the offer module moves too many people out of employer plans, and that one channel drives the ESI, premium, and cost misses on enhanced credits and the public option. None of these misses were tuned away; L and A are the same locked calibrations used for the reality checks above.</p>'
)

n_scored <- nrow(scores)
status_line <- if (n_scored == 0L) {
  "Reality backcasts and 2027 prospective forecasts are populated below. Policy scorecard runs are pending execution of choice_model/scorecard/run_scorecard.R."
} else {
  sprintf("Reality backcasts, 2027 prospective forecasts, and %d policy-calibration runs from results/scorecard_v02/policy_scores.csv are populated below.", n_scored)
}

# ---- 5. Assemble standalone HTML ----
html <- paste0('<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT v0.2 Prototype Evaluation: Reality Checks and Cross-Model Scorecard</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500;600&family=Libre+Caslon+Text:ital,wght@0,400;0,700;1,400&family=Newsreader:opsz,wght@6..72,500;6..72,600&display=swap" rel="stylesheet">
<style>
:root {
  --bg: #ffffff;
  --surface: #ffffff;
  --wash: #f2f6f6;
  --tint: #e3f0f1;
  --ink: #16191d;
  --muted: #4e5c5e;
  --rule: #d2dfe0;
  --teal: #0f5c66;
  --amber: #d55e00;
  --gray: #8b95a0;
}
* { box-sizing: border-box; }
body {
  margin: 0;
  padding: 48px 24px 80px;
  background: var(--bg);
  color: var(--ink);
  font-family: "Libre Caslon Text", Georgia, serif;
  font-size: 16.5px;
  line-height: 1.65;
}
.prose {
  max-width: 680px;
  margin: 0 auto;
}
.wide {
  max-width: 940px;
  margin: 32px auto;
}
header.prose {
  margin-bottom: 36px;
}
.accent-bar {
  width: 36px;
  height: 3px;
  background: var(--teal);
  margin-bottom: 16px;
}
h1 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 34px;
  line-height: 1.18;
  margin: 0 0 12px;
  color: var(--ink);
}
.dek {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 16px;
  line-height: 1.5;
  color: var(--muted);
  margin: 0 0 14px;
}
.byline {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13px;
  color: var(--muted);
  margin: 0;
}
h2 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 24px;
  line-height: 1.25;
  margin: 44px 0 12px;
  color: var(--ink);
}
h3 {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-weight: 600;
  font-size: 16px;
  line-height: 1.35;
  margin: 0 0 4px;
  color: var(--ink);
}
p {
  margin: 0 0 16px;
}
.status-note {
  background: var(--wash);
  padding: 14px 18px;
  margin: 24px auto;
  max-width: 680px;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 14px;
  color: var(--ink);
  border-left: 3px solid var(--teal);
}
figure.wide {
  padding-top: 16px;
  padding-bottom: 14px;
  border-top: 2px solid var(--ink);
  border-bottom: 1px solid var(--rule);
}
.fig-title {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 19px;
  margin: 0 0 4px;
}
.fig-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
  color: var(--muted);
  margin: 0 0 14px;
}
figcaption {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 12px;
  color: var(--muted);
  margin-top: 10px;
}
.table-wrap {
  overflow-x: auto;
}
table {
  width: 100%;
  border-collapse: collapse;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
  font-variant-numeric: tabular-nums;
  border-top: 2px solid var(--ink);
  border-bottom: 2px solid var(--ink);
}
thead th {
  text-align: left;
  font-weight: 600;
  padding: 9px 10px;
  border-bottom: 1.5px solid var(--ink);
  color: var(--ink);
  vertical-align: bottom;
}
thead th.num, tbody td.num {
  text-align: right;
  white-space: nowrap;
}
tbody td {
  padding: 8px 10px;
  border-bottom: 1px solid #eef3f3;
  vertical-align: top;
}
tbody tr.highlight {
  background: var(--wash);
}
tbody tr.bench-row {
  background: var(--wash);
}
tbody tr.group-end td {
  border-bottom: 1.5px solid var(--rule);
}
td .sub {
  font-size: 11.5px;
  color: var(--muted);
  margin-top: 2px;
}
.teal { color: var(--teal); font-weight: 600; }
.amber { color: var(--amber); font-weight: 600; }
.muted { color: var(--muted); }
code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 0.88em;
  background: var(--wash);
  padding: 1px 4px;
}
@media (max-width: 720px) {
  body { padding: 28px 16px 56px; font-size: 15.5px; }
  h1 { font-size: 27px; }
}
</style>
</head>
<body>

<header class="prose">
  <div class="accent-bar"></div>
  <h1>PROMPT v0.2 Prototype Evaluation</h1>
  <p class="dek">How a streamlined health-insurance microsimulation model compares against real-world ACA shocks, 2027 prospective targets, and CBO, Urban, and RAND policy estimates.</p>
  <p class="byline">Updated ', format(Sys.Date(), "%B %d, %Y"), ' | Calibrations L (literature) and A (2026-anchored)</p>
</header>

<div class="status-note">', esc(status_line), '</div>

<section class="prose">
  <h2>Two calibrations, one core tension</h2>
  <p>PROMPT is a structural microsimulation of under-65 US health insurance built on CPS ASEC, PolicyEngine tax and Medicaid rules, CMS PY2026 plan designs, and synthetic MEPS-IC firms. Households choose coverage through a nested logit (singles) and generalized nested logit (families) with 2021 log utility and SCF wealth-based uninsurance costs. Premiums reprice endogenously for risk-pool changes with silver-only CSR loading, and firms adjust coverage offers in response to worker willingness to pay.</p>
  <p>We keep two behavioral calibrations fixed and report them side by side without refitting to outside policy scores. <strong>Calibration L</strong> (&#946; = 58.09) fits the standard health-economics literature: the CommCare $39 monthly premium experiment and Tebaldi&#39;s $120 annual Marketplace shock, plus Abraham-Feldman-Graven employer offer elasticities. <strong>Calibration A</strong> (&#946; = 25.01) holds every parameter identical except &#946;, which is solved to match the observed -18% June-to-June individual-market drop when enhanced ACA credits expired in 2026.</p>
  <p>That split exposes the central empirical puzzle. Literature elasticities reproduce their own quasi-experiments cleanly, yet they predict roughly four times the year-one exit rate observed among 2026 Marketplace enrollees below 400% FPL. Conversely, anchoring &#946; to the 2026 expiration cuts the CommCare response to -15.8%, well short of the -27% to -24% experimental band. Reporting L and A together brackets steady-state long-run sensitivity against observed year-one inertia.</p>
</section>

<figure class="wide">
  <div class="fig-title">Calibration L vs. A against experimental and real-world shocks</div>
  <div class="fig-sub">Percent change in target enrollment; shaded boxes show empirical target bands</div>
  ', build_reality_svg(reality_rows), '
  <figcaption>Sources: Finkelstein, Hendren, and Shepard (CommCare); Tebaldi (ACA Marketplace); KFF June 2025 to June 2026 individual-market filings; Families USA OEP; Drake et al. (silver loading). Model runs from results/validation_v2/.</figcaption>
</figure>

<div class="wide">
  <div class="fig-title">Reality check summary</div>
  <div class="fig-sub">Percent enrollment or premium changes under locked calibrations L and A</div>
  <div class="table-wrap">
    <table>
      <thead>
        <tr>
          <th>Test</th>
          <th>Role</th>
          <th class="num">PROMPT L</th>
          <th class="num">PROMPT A</th>
          <th class="num">Empirical target</th>
          <th>Read</th>
        </tr>
      </thead>
      <tbody>
        ', reality_table_rows, '
      </tbody>
    </table>
  </div>
</div>

<section class="prose">
  <h2>Where the prototype aligns and misses reality</h2>
  <p>The employer side and mechanical pricing work well. Synthetic firms match MEPS-IC and SUSB employment margins within 0.003 percentage points, all three firm-size offer elasticities land inside Abraham-Feldman-Graven bands under both calibrations, and silver loading produces a +10.6% to +11.6% gross silver premium increase right on the +11.4% benchmark.</p>
  <p>Three household-choice misses stand out and remain open limitations of v0.2. First, under enhanced-credit expiration, real-world exits concentrated sharply at the 400% FPL subsidy cliff (-34.7%), whereas both L and A spread exits too evenly across 150-300% FPL. Second, under silver loading at 250-400% FPL, both calibrations overshoot Drake et al.&#39;s +8% to +14% enrollment gain (+52.3% in L, +33.1% in A) and predict a falling bronze share because the model moves price-sensitive households toward gold or uninsurance rather than zero-premium bronze. Third, the model lacks auto-renewal inertia, which helps explain why year-one 2026 attrition ran well below steady-state elasticities.</p>
</section>

<div class="wide">
  <div class="fig-title">Frozen 2027 prospective forecasts</div>
  <div class="fig-sub">True out-of-sample predictions locked before 2027 administrative data arrive</div>
  <div class="table-wrap">
    <table>
      <thead>
        <tr>
          <th>2027 target</th>
          <th class="num">PROMPT L</th>
          <th class="num">PROMPT A</th>
          <th>Grading source</th>
        </tr>
      </thead>
      <tbody>
        ', f27_table_rows, '
      </tbody>
    </table>
  </div>
</div>

<section class="prose">
  <h2>Cross-model scorecard against CBO, Urban, and RAND</h2>
  <p>The second test of a policy prototype is how closely it tracks established scorekeepers across very different reforms without changing behavioral parameters. The chart and table below compare PROMPT L and A against CBO, Urban HIPSM, and institutional envelopes across five policy families: permanent and temporary enhanced-credit extensions, P.L. 119-21 (OBBBA) health provisions, a public option, a Medicare buy-in at age 55, and MediKids universal child coverage.</p>
</section>

<figure class="wide">
  <div class="fig-title">Change in insured population across six policy scenarios</div>
  <div class="fig-sub">Millions of under-65 people, ESI-priority convention; PROMPT L and A versus CBO or institutional reference</div>
  ', build_policy_svg(bench, scores), '
  <figcaption>Sources: CBO letters 60437, 61734, S. 3385, H.R. 1, and 61837; Urban HIPSM (Sep 2025); institutional envelopes from results/scorecard_v02/benchmarks.csv. PROMPT runs from results/scorecard_v02/policy_scores.csv.</figcaption>
</figure>

<div class="wide">
  <div class="fig-title">Policy comparison table: coverage, benchmark premiums, and federal cost</div>
  <div class="fig-sub">Changes in millions of people, percent benchmark silver premium, and annual billions (2026 dollars)</div>
  <div class="table-wrap">
    <table>
      <thead>
        <tr>
          <th>Policy &amp; timing</th>
          <th>Model / Source</th>
          <th class="num">&#916; Insured (M)</th>
          <th class="num">&#916; MKT (M)</th>
          <th class="num">&#916; ESI (M)</th>
          <th class="num">&#916; MCD (M)</th>
          <th class="num">Bench. Prem.</th>
          <th class="num">1-Yr Net Fed.</th>
        </tr>
      </thead>
      <tbody>
        ', policy_table_rows, '
      </tbody>
    </table>
  </div>
</div>

<section class="prose">
  <h2>How to read the cross-model comparison</h2>
  ', cross_model_html, '
</section>

</body>
</html>
')

out_html <- file.path(root, "prompt_v02_report.html")
writeLines(html, out_html, useBytes = TRUE)
cat(sprintf("Wrote %s (%d bytes; %d scored policy rows)\n", out_html, file.info(out_html)$size, n_scored))
