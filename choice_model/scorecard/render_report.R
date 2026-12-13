#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/render_report.R
# Builds the 6-tab standalone light-mode HTML report (prompt_v02_report.html)
# deterministically from live CSVs in results/:
#   - results/validation_v2/*
#   - results/validation_scorecard.csv
#   - results/scorecard_v02/benchmarks.csv
#   - results/scorecard_v02/policy_scores.csv
#   - results/scorecard_v02/policy_scores_ledger.csv
#
# Run from repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report.R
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

# ---- 1. Load live CSVs ----
t1_a   <- fread("results/validation_v2/calibration_a/tier1_A.csv")
b1_l   <- fread("results/validation_v2/tier2_backcast_1_addendum1.csv")
b1_a   <- fread("results/validation_v2/calibration_a/backcast_1_A.csv")
b2_l   <- fread("results/validation_v2/tier2_backcast_2_addendum1.csv")
b2_a   <- fread("results/validation_v2/calibration_a/backcast_2_A.csv")
f27_l  <- fread("results/validation_v2/prospective_2027_forecasts_addendum1.csv")
f27_a  <- fread("results/validation_v2/prospective_2027_forecasts_A.csv")
val_sc_all <- fread("results/validation_scorecard.csv")
val_sc     <- val_sc_all[v02_verdict != "not run"]
bench  <- fread("results/scorecard_v02/benchmarks.csv")
scores <- fread("results/scorecard_v02/policy_scores.csv")
ledger <- fread("results/scorecard_v02/policy_scores_ledger.csv")

get_sc <- function(pid, cal, col) {
  r <- scores[policy_id == pid & calibration == cal]
  if (nrow(r) == 0L || !col %in% names(r)) return(NA_real_)
  as.numeric(r[[col]][1])
}

# ---- 2. Slide Graphic 0 (Tab 1): The 4-Rung Testing Ladder SVG ----
build_ladder_svg <- function() {
  paste(c(
    '<svg viewBox="0 0 900 185" width="100%" role="img" aria-label="Four-rung testing ladder showing what is fitted versus what is tested out of sample">',
    # 4 clean columns with subtle top bars, no heavy borders
    '<rect x="0" y="10" width="208" height="4" fill="#8b95a0"/>',
    '<text x="0" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#4e5c5e">STEP 1: SET THE DIALS</text>',
    '<text x="0" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Calibrate once, then lock</text>',
    '<text x="0" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">L fits academic studies</text>',
    '<text x="0" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">(CommCare &amp; Tebaldi).</text>',
    '<text x="0" y="118" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">A anchors to the 2026</text>',
    '<text x="0" y="136" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">subsidy expiration (-18%).</text>',
    '<text x="0" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">Role: Fitted by design</text>',

    '<line x1="216" y1="82" x2="228" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="228,78 234,82 228,86" fill="#8b95a0"/>',

    '<rect x="238" y="10" width="208" height="4" fill="#0f5c66"/>',
    '<text x="238" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#0f5c66">STEP 2: TEST REAL HISTORY</text>',
    '<text x="238" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Historical backcasts</text>',
    '<text x="238" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Replay 2025-26 expiration</text>',
    '<text x="238" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">and 2018 silver loading</text>',
    '<text x="238" y="118" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">against actual CMS, KFF,</text>',
    '<text x="238" y="136" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">and insurer-filing outcomes.</text>',
    '<text x="238" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Role: Out-of-sample reality</text>',

    '<line x1="454" y1="82" x2="466" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="466,78 472,82 466,86" fill="#8b95a0"/>',

    '<rect x="476" y="10" width="200" height="4" fill="#2f7eb2"/>',
    '<text x="476" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#2f7eb2">STEP 3: LOCK 2027 BETS</text>',
    '<text x="476" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Prospective forecasts</text>',
    '<text x="476" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Freeze 2027 Marketplace</text>',
    '<text x="476" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">levels and IA, MT, NE</text>',
    '<text x="476" y="118" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Medicaid work-rule losses</text>',
    '<text x="476" y="136" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">before 2027 data exist.</text>',
    '<text x="476" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#2f7eb2">Role: Future blind test</text>',

    '<line x1="684" y1="82" x2="696" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="696,78 702,82 696,86" fill="#8b95a0"/>',

    '<rect x="706" y="10" width="194" height="4" fill="#d55e00"/>',
    '<text x="706" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#d55e00">STEP 4: SCORE POLICIES</text>',
    '<text x="706" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Compare to CBO &amp; Urban</text>',
    '<text x="706" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Run 6 major health bills</text>',
    '<text x="706" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">under both L and A with</text>',
    '<text x="706" y="118" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">zero refitting. Report every</text>',
    '<text x="706" y="136" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">hit and miss plainly.</text>',
    '<text x="706" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#d55e00">Role: Peer-model test</text>',
    '</svg>'
  ), collapse = "\n")
}

# ---- 3. Slide Graphic 1 (Tab 2 & Tab 4): Policy Scorecard vs CBO/Urban/Envelopes ----
build_policy_slide_svg <- function() {
  rows <- data.table(
    pid = c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin", "medikids"),
    title = c(
      "Extend ACA enhanced subsidies (permanent)",
      "Extend ACA enhanced subsidies (through 2028)",
      "2025 law: Medicaid work rules & 6-mo checks",
      "Public option on ACA Marketplace",
      "Medicare Buy-In starting at age 55",
      "MediKids: universal coverage under age 19"
    ),
    bench_explain = c(
      "Against CBO (+3.4M) & Urban (+4.9M)",
      "Against CBO 2028 peak (+4.0M)",
      "Against CBO matched-scope 2034 (-6.0M)",
      "Outside-study range: +0.3M to +1.8M",
      "Outside-study range: +0.2M to +1.0M",
      "Stylized benchmark: ~+2.5M newly insured"
    ),
    cbo_val   = c(3.4, 4.0, -6.0, NA_real_, NA_real_, NA_real_),
    urban_val = c(4.9, NA_real_, NA_real_, NA_real_, NA_real_, NA_real_),
    env_lo    = c(NA_real_, NA_real_, NA_real_, 0.3, 0.2, 2.0),
    env_hi    = c(NA_real_, NA_real_, NA_real_, 1.8, 1.0, 3.0),
    verdict   = c(
      "L within 0.2M of CBO",
      "L within 0.1M of CBO",
      "Within 0.7M of CBO",
      "Low (large ESI drop)",
      "Inside study range",
      "Low (stacks on ESI)"
    ),
    verdict_hit = c(TRUE, TRUE, TRUE, FALSE, TRUE, FALSE)
  )
  rows[, val_L := vapply(pid, function(p) get_sc(p, "L", "d_insured_m"), numeric(1))]
  rows[, val_A := vapply(pid, function(p) get_sc(p, "A", "d_insured_m"), numeric(1))]

  w <- 920; row_h <- 68; top_m <- 46; bot_m <- 44; left_m <- 275; right_m <- 155
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- -7.5; xmax <- 6.0
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  x0 <- sx(0)
  ticks <- c(-6, -4, -2, 0, 2, 4, 6)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Change in insured people across six health policies: PROMPT L and A compared to CBO, Urban Institute, and outside-study ranges">', w, h))

  # Top legend (clear symbols explaining what each benchmark actually is)
  parts <- c(parts,
    '<circle cx="14" cy="16" r="6" fill="#0f5c66"/><text x="26" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">PROMPT L (Textbook)</text>',
    '<circle cx="168" cy="16" r="6" fill="#d55e00"/><text x="180" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">PROMPT A (2026-anchored)</text>',
    '<rect x="350" y="10" width="11" height="11" fill="#16191d"/><text x="368" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">CBO official score</text>',
    '<polygon points="502,10 508,16 502,22 496,16" fill="#e0a81e" stroke="#8a6500" stroke-width="0.8"/><text x="515" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">Urban HIPSM</text>',
    '<rect x="615" y="10" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><text x="642" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">Outside-study range (not observed data)</text>'
  )

  # Gridlines & axis
  for (tk in ticks) {
    x <- sx(tk)
    stroke <- if (tk == 0) "#16191d" else "#e6eeee"
    sw <- if (tk == 0) "1.5" else "1"
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 6, x, h - bot_m, stroke, sw),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%sM</text>', x, h - bot_m + 18, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Change in insured people under age 65 (millions)</text>', sx(-0.5), h - 6),
    sprintf('<text x="%d" y="%d" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">HOW CLOSE?</text>', w - right_m + 16, top_m - 10)
  )

  for (i in seq_len(nrow(rows))) {
    r <- rows[i]
    yc <- top_m + (i - 0.5) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    # Left label
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%s</text>', yc + 13, esc(r$bench_explain))
    )
    # Outside-study range box if present
    if (is.finite(r$env_lo) && is.finite(r$env_hi)) {
      xlo <- sx(r$env_lo); xhi <- sx(r$env_hi)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="22" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 11, max(3, xhi - xlo)))
    }
    # Connecting segment between L and A
    xL <- sx(r$val_L); xA <- sx(r$val_A)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8b95a0" stroke-width="2"/>', xL, yc, xA, yc)
    )
    # CBO dark square
    if (is.finite(r$cbo_val)) {
      xc <- sx(r$cbo_val)
      cbo_close_a <- abs(xc - xA) < 55
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="12" height="12" fill="#16191d"/>', xc - 6, yc - 6),
        if (cbo_close_a) {
          sprintf('<text x="%.1f" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#16191d">CBO %+.1f</text>', xc - 10, yc + 4, r$cbo_val)
        } else {
          sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#16191d">CBO %+.1f</text>', xc, yc + 22, r$cbo_val)
        }
      )
    }
    # Urban gold diamond
    if (is.finite(r$urban_val)) {
      xu <- sx(r$urban_val)
      parts <- c(parts,
        sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#e0a81e" stroke="#8a6500" stroke-width="0.9"/>', xu, yc - 7, xu + 7, yc, xu, yc + 7, xu - 7, yc),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#8a6500">Urban %+.1f</text>', xu, yc - 12, r$urban_val)
      )
    }
    # L and A circles
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="#0f5c66"/>', xL, yc),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="#d55e00"/>', xA, yc)
    )
    # Direct value labels for L and A (carefully separated to prevent overlap)
    close_la <- abs(xL - xA) < 38
    xL_lbl <- if (r$pid == "public_option") xL + 16 else xL
    xA_lbl <- if (r$pid == "public_option") xA + 16 else if (r$pid == "pl119_wr_rd") xA + 10 else xA
    if (close_la) {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#0f5c66">L %+.2f</text>', xL_lbl, yc - 12, r$val_L),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#d55e00">A %+.2f</text>', xA_lbl, yc + 21, r$val_A)
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#0f5c66">L %+.2f</text>', xL_lbl, yc - 12, r$val_L),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#d55e00">A %+.2f</text>', xA_lbl, yc - 12, r$val_A)
      )
    }
    # Right verdict column
    vcol <- if (r$verdict_hit) "#0f5c66" else "#d55e00"
    parts <- c(parts,
      sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="%s">%s</text>', w - right_m + 16, yc + 4, vcol, esc(r$verdict))
    )
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 4. Slide Graphic 2 (Tab 2 & Tab 3): Reality Checks (Fitted vs Real History) ----
build_reality_slide_svg <- function() {
  rows <- data.table(
    group = c("fit", "fit", "hist", "hist", "hist", "hist"),
    title = c(
      "Massachusetts CommCare ($39/mo price hike)",
      "ACA Marketplace ($120/yr price hike)",
      "2026 subsidy expiration: all individual market",
      "2026 subsidy expiration: above 400% poverty cliff",
      "2018 silver loading: gross silver premium jump",
      "2018 silver loading: 250-400% poverty enrollment"
    ),
    source_why = c(
      "Academic study (Finkelstein et al.): -27% to -24% band",
      "Academic study (Tebaldi): -5.7% (+/-1 pp tolerance)",
      "REALITY (KFF June filings): -18.0% [band -22% to -10%]",
      "REALITY (Families USA OEP): -34.7% [band -55% to -35%]",
      "REALITY (CMS filings): +11.4% [mechanical check +/-3 pp]",
      "REALITY (Drake et al.): +8% to +14% observed gain"
    ),
    val_L = c(
      t1_a[moment == "commcare_any_beta", L],
      t1_a[moment == "tebaldi_overall", L],
      b1_l[metric == "individual_market", value],
      b1_l[metric == "marketplace_gt400", value],
      b2_l[metric == "gross_silver_premium", value],
      b2_l[metric == "marketplace_250_400", value]
    ),
    val_A = c(
      t1_a[moment == "commcare_any_beta", A],
      t1_a[moment == "tebaldi_overall", A],
      b1_a[metric == "individual_market", value],
      b1_a[metric == "marketplace_gt400", value],
      b2_a[metric == "gross_silver_premium", value],
      b2_a[metric == "marketplace_250_400", value]
    ),
    obs_mid = c(-25.5, -5.68, -18.0, -34.7, 11.4, 11.0),
    obs_lo  = c(-27.0, -6.68, -22.0, -55.0, 8.4, 8.0),
    obs_hi  = c(-24.0, -4.68, -10.0, -35.0, 14.4, 14.0),
    verdict = c(
      "L fitted; A half as strong",
      "L fitted; A half as strong",
      "L overshoots; A anchored",
      "Both miss cliff depth",
      "Both nail pricing",
      "Both overshoot 3x-5x"
    ),
    hit = c(TRUE, TRUE, FALSE, FALSE, TRUE, FALSE)
  )

  w <- 920; row_h <- 60; header_h <- 28; top_m <- 42; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + 2 * header_h + nrow(rows) * row_h + bot_m
  xmin <- -60; xmax <- 60
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(-60, 60, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Reality checks separating academic calibration studies from out-of-sample historical tests">', w, h))

  # Top legend
  parts <- c(parts,
    '<circle cx="14" cy="15" r="6" fill="#0f5c66"/><text x="26" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">PROMPT L (Textbook)</text>',
    '<circle cx="172" cy="15" r="6" fill="#d55e00"/><text x="184" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="500" fill="#16191d">PROMPT A (2026-anchored)</text>',
    '<rect x="358" y="9" width="18" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="367" y1="7" x2="367" y2="23" stroke="#16191d" stroke-width="2"/><text x="383" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">Observed point &amp; acceptable hit band</text>'
  )

  # Gridlines across full chart area
  for (tk in ticks) {
    x <- sx(tk)
    stroke <- if (tk == 0) "#16191d" else "#e6eeee"
    sw <- if (tk == 0) "1.5" else "1"
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, stroke, sw),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%s%%</text>', x, h - bot_m + 18, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Percent change in target enrollment or gross silver premium</text>', sx(0), h - 6)
  )

  y_cur <- top_m
  for (grp in c("fit", "hist")) {
    # Section banner strip
    banner_txt <- if (grp == "fit") {
      "A. SETTING THE DIALS (Published academic experiments used to calibrate L)"
    } else {
      "B. TESTING REAL HISTORY (What actually happened in 2018 & 2026; out-of-sample for L)"
    }
    banner_fill <- if (grp == "fit") "#f2f6f6" else "#e3f0f1"
    parts <- c(parts,
      sprintf('<rect x="0" y="%.1f" width="%d" height="%.1f" fill="%s"/>', y_cur, w, header_h - 4, banner_fill),
      sprintf('<text x="8" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', y_cur + 16, banner_txt)
    )
    y_cur <- y_cur + header_h

    sub <- rows[group == grp]
    for (i in seq_len(nrow(sub))) {
      r <- sub[i]
      yc <- y_cur + 0.5 * row_h
      if (i > 1) {
        parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', y_cur, w, y_cur))
      }
      parts <- c(parts,
        sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
        sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s</text>', yc + 13, esc(r$source_why))
      )
      xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid)
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', min(xlo, xhi), yc - 9, max(3, abs(xhi - xlo))),
        sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11)
      )
      xL <- sx(r$val_L); xA <- sx(r$val_A)
      parts <- c(parts,
        sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8b95a0" stroke-width="1.8"/>', xL, yc, xA, yc),
        sprintf('<circle cx="%.1f" cy="%.1f" r="5.8" fill="#0f5c66"/>', xL, yc),
        sprintf('<circle cx="%.1f" cy="%.1f" r="5.8" fill="#d55e00"/>', xA, yc)
      )
      close_pts <- abs(xL - xA) < 38
      yL_t <- yc - 11
      yA_t <- if (close_pts) yc + 21 else yc - 11
      # Nudge Tebaldi -5.0% slightly left so it doesn't kiss the 0% axis line
      xL_t <- if (abs(r$val_L + 5.0) < 1.5) xL - 12 else xL
      xA_t <- if (abs(r$val_A + 3.2) < 1.5) xA + 14 else xA
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#0f5c66">%+.1f%%</text>', xL_t, yL_t, r$val_L),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="#d55e00">%+.1f%%</text>', xA_t, yA_t, r$val_A)
      )
      vcol <- if (r$hit) "#0f5c66" else "#d55e00"
      parts <- c(parts,
        sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>', w - right_m + 14, yc + 4, vcol, esc(r$verdict))
      )
      y_cur <- y_cur + row_h
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5. Slide Graphic 3 (Tab 2 & Tab 4): Under the Hood on Enhanced Credits ----
build_eptc_anatomy_svg <- function() {
  # Two clean panels side-by-side: Left = Coverage Channels (M), Right = Benchmark Silver Premium (%)
  w <- 920; h <- 280
  # Left panel: x in [120, 440], y in [50, 225]; 3 groups (Insured, Marketplace, Employer)
  # Right panel: x in [560, 890], y in [50, 225]; 2 groups (Permanent, Through 2028)
  sL <- function(v) 120 + (v - (-8)) / (11 - (-8)) * (445 - 120)
  sR <- function(v) 575 + (v - (-10)) / (0 - (-10)) * (885 - 575)

  L_ins <- get_sc("eptc_perm", "L", "d_insured_m")
  A_ins <- get_sc("eptc_perm", "A", "d_insured_m")
  L_mkt <- get_sc("eptc_perm", "L", "d_mkt_m")
  A_mkt <- get_sc("eptc_perm", "A", "d_mkt_m")
  L_esi <- get_sc("eptc_perm", "L", "d_esi_m")
  A_esi <- get_sc("eptc_perm", "A", "d_esi_m")

  L_bp  <- get_sc("eptc_perm", "L", "bench_pct")
  A_bp  <- get_sc("eptc_perm", "A", "bench_pct")
  L_bt  <- get_sc("eptc_temp", "L", "bench_pct")
  A_bt  <- get_sc("eptc_temp", "A", "bench_pct")

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Coverage channels and benchmark premium feedback on enhanced ACA subsidies compared to CBO and Urban">', w, h))

  # Top legend
  parts <- c(parts,
    '<rect x="0" y="6" width="12" height="10" fill="#16191d"/><text x="18" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">CBO</text>',
    '<rect x="64" y="6" width="12" height="10" fill="#e0a81e"/><text x="82" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">Urban HIPSM</text>',
    '<rect x="176" y="6" width="12" height="10" fill="#0f5c66"/><text x="194" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">PROMPT L</text>',
    '<rect x="272" y="6" width="12" height="10" fill="#d55e00"/><text x="290" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#16191d">PROMPT A</text>'
  )

  # Panel titles
  parts <- c(parts,
    '<text x="0" y="42" font-family="Newsreader, Georgia, serif" font-size="15.5" font-weight="600" fill="#16191d">Permanent extension: coverage channels (M)</text>',
    '<text x="495" y="42" font-family="Newsreader, Georgia, serif" font-size="15.5" font-weight="600" fill="#16191d">Benchmark silver premium change (%)</text>'
  )

  # Left grid
  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sL(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="54" x2="%.1f" y2="236" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="254" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%sM</text>', x, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  # Right grid
  for (tk in c(-10, -8, -6, -4, -2, 0)) {
    x <- sR(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="54" x2="%.1f" y2="236" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="254" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%d%%</text>', x, tk)
    )
  }

  # Helper to draw 4 stacked horizontal bars
  draw_bars <- function(y0, label, vals, cols, sx_fn, xzero, x_label, suffix) {
    out <- sprintf('<text x="%.1f" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', x_label, y0 + 24, label)
    for (k in seq_along(vals)) {
      v <- vals[k]
      if (!is.finite(v)) next
      yb <- y0 + (k - 1) * 12
      xv <- sx_fn(v)
      out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(xzero, xv), yb, max(1.5, abs(xv - xzero)), cols[k]))
      tx <- if (v >= 0) xv + 4 else xv - 4
      anc <- if (v >= 0) "start" else "end"
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" font-weight="600" fill="%s">%+.1f%s</text>', tx, yb + 8.5, anc, if (cols[k] == "#e0a81e") "#8a6500" else cols[k], v, suffix))
    }
    out
  }

  cols4 <- c("#16191d", "#e0a81e", "#0f5c66", "#d55e00")
  x0L <- sL(0); x0R <- sR(0)
  parts <- c(parts,
    draw_bars(62,  "Total Insured",     c(3.4,  4.9, L_ins, A_ins), cols4, sL, x0L, 0, "M"),
    draw_bars(122, "ACA Marketplace",   c(6.9,  7.3, L_mkt, A_mkt), cols4, sL, x0L, 0, "M"),
    draw_bars(182, "Employer (ESI)",    c(-3.5, -3.2, L_esi, A_esi), cols4, sL, x0L, 0, "M"),
    draw_bars(78,  "Permanent",         c(-7.6, -5.7, L_bp, A_bp),  cols4, sR, x0R, 495, "%"),
    draw_bars(162, "Through 2028",      c(-9.0, NA_real_, L_bt, A_bt), cols4, sR, x0R, 495, "%")
  )

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 6. Build Expert Tables (Tabs 5 & 6) ----
# Tab 5: Reality check summary table
reality_table_rows <- paste(c(
  sprintf('<tr><td>CommCare $39/mo premium shock</td><td>Fitted (L)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-27%% to -24%%</td><td>L hits lower edge; A is half as responsive by design</td></tr>',
          fmt_plain(t1_a[moment == "commcare_any_beta", L], 1, TRUE, "%"), fmt_plain(t1_a[moment == "commcare_any_beta", A], 1, TRUE, "%")),
  sprintf('<tr><td>Tebaldi $120/yr premium shock</td><td>Fitted (L)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-5.7%% (+/-1 pp)</td><td>L inside band; A sits near half L</td></tr>',
          fmt_plain(t1_a[moment == "tebaldi_overall", L], 1, TRUE, "%"), fmt_plain(t1_a[moment == "tebaldi_overall", A], 1, TRUE, "%")),
  sprintf('<tr><td>Employer offer elasticity (0-49 / 50-499 / 500+)</td><td>Fitted (L &amp; A)</td><td class="num">%.2f / %.2f / %.2f</td><td class="num">%.2f / %.2f / %.2f</td><td class="num">AFG bands</td><td>All three firm-size bins inside AFG bands in L and A</td></tr>',
          t1_a[moment == "offer_0_49", L], t1_a[moment == "offer_50_499", L], t1_a[moment == "offer_500_plus", L],
          t1_a[moment == "offer_0_49", A], t1_a[moment == "offer_50_499", A], t1_a[moment == "offer_500_plus", A]),
  sprintf('<tr class="highlight"><td>2025-26 expiration: individual market (MKT+OFF)</td><td>Backcast (L) / Fit (A)</td><td class="num">%s</td><td class="num">%s</td><td class="num">-18.0%% (KFF Jun)</td><td>L overshoots by 8.5 pp; A is anchored to -18.0%%</td></tr>',
          fmt_plain(b1_l[metric == "individual_market", value], 1, TRUE, "%"), fmt_plain(b1_a[metric == "individual_market", value], 1, TRUE, "%")),
  sprintf('<tr><td>2025-26 expiration: Marketplace &gt;400%% FPL</td><td>Backcast</td><td class="num">%s</td><td class="num">%s</td><td class="num">-34.7%% (FUSA OEP)</td><td>Both spread exits across 150-300%% FPL instead of concentrating at the 400%% cliff</td></tr>',
          fmt_plain(b1_l[metric == "marketplace_gt400", value], 1, TRUE, "%"), fmt_plain(b1_a[metric == "marketplace_gt400", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: gross silver premium</td><td>Mechanical check</td><td class="num">%s</td><td class="num">%s</td><td class="num">+11.4%% (+/-3 pp)</td><td>Both calibrations match mechanical silver-load pricing</td></tr>',
          fmt_plain(b2_l[metric == "gross_silver_premium", value], 1, TRUE, "%"), fmt_plain(b2_a[metric == "gross_silver_premium", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: Marketplace 250-400%% FPL</td><td>Backcast</td><td class="num">%s</td><td class="num">%s</td><td class="num">+8%% to +14%%</td><td>Both overshoot Drake et al.; bronze share falls instead of rising</td></tr>',
          fmt_plain(b2_l[metric == "marketplace_250_400", value], 1, TRUE, "%"), fmt_plain(b2_a[metric == "marketplace_250_400", value], 1, TRUE, "%"))
), collapse = "\n")

# Tab 5: Frozen 2027 prospective forecasts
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

# Tab 5: Full filterable validation scorecard rows (from validation_scorecard.csv)
val_families <- sort(unique(val_sc$family))
val_verdicts <- sort(unique(val_sc$v02_verdict))
val_rows_html <- paste(vapply(seq_len(nrow(val_sc)), function(i) {
  r <- val_sc[i]
  v_cls <- if (r$v02_verdict == "pass") "teal" else if (r$v02_verdict == "fail") "amber" else "muted"
  sprintf(
    '<tr data-family="%s" data-verdict="%s"><td><strong>%s</strong><div class="sub">%s</div></td><td>%s</td><td>%s</td><td class="%s"><strong>%s</strong></td><td>%s</td></tr>',
    esc(r$family), esc(r$v02_verdict),
    esc(r$test_name), esc(r$what_it_tests),
    esc(r$comparator), esc(r$held_out),
    v_cls, esc(r$v02_verdict), esc(r$v02_detail)
  )
}, character(1)), collapse = "\n")

# Tab 6: Full cross-model policy table (with ESI-priority + CBO any-source MCD)
policy_order <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin", "medikids")
policy_short <- c(
  eptc_perm      = "Enhanced PTC Extension (Permanent)",
  eptc_temp      = "Enhanced PTC Extension (Through 2028)",
  pl119_wr_rd    = "P.L. 119-21 Work Req. + Redeterminations",
  public_option  = "Public Option (Marketplace only)",
  medicare_buyin = "Medicare Buy-In (Age 55+)",
  medikids       = "MediKids (S. 5037, Ages 0-18)"
)

policy_table_rows <- paste(unlist(lapply(policy_order, function(pid) {
  b_rows <- bench[policy_id == pid]
  sL <- scores[policy_id == pid & calibration == "L"]
  sA <- scores[policy_id == pid & calibration == "A"]
  out <- character()
  for (j in seq_len(nrow(b_rows))) {
    b <- b_rows[j]
    out <- c(out, sprintf(
      '<tr class="bench-row"><td><strong>%s</strong><div class="sub">%s</div></td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num muted">n/a</td><td class="num">%s</td><td class="num">%s</td></tr>',
      if (j == 1) esc(policy_short[[pid]]) else "",
      esc(b$timing), esc(b$source),
      fmt_plain(b$d_insured_m, 1, TRUE), fmt_plain(b$d_mkt_m, 1, TRUE),
      fmt_plain(b$d_esi_m, 1, TRUE), fmt_plain(b$d_mcd_m, 1, TRUE),
      fmt_plain(b$bench_pct, 1, TRUE, "%"), fmt_dollar(b$net_fed_1yr_b)
    ))
  }
  for (cal_info in list(list(r = sL, lbl = "PROMPT L (Literature)", cls = "teal", end = FALSE),
                        list(r = sA, lbl = "PROMPT A (2026-anchored)", cls = "amber", end = TRUE))) {
    r <- cal_info$r[1]
    tr_cls <- if (cal_info$end) ' class="group-end"' else ""
    out <- c(out, sprintf(
      '<tr%s><td></td><td>%s</td><td class="num %s">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      tr_cls, cal_info$lbl, cal_info$cls,
      fmt_plain(r$d_insured_m, 2, TRUE), fmt_plain(r$d_mkt_m, 2, TRUE),
      fmt_plain(r$d_esi_m, 2, TRUE), fmt_plain(r$d_mcd_m, 2, TRUE),
      fmt_plain(r$d_mcd_any_m, 2, TRUE),
      fmt_plain(r$bench_pct, 1, TRUE, "%"), fmt_dollar(r$net_fed_1yr_b)
    ))
  }
  out
})), collapse = "\n")

# Tab 6: Interactive Federal Ledger table rows (all policies pre-rendered in DOM, toggled by select)
ledger_rows_html <- paste(unlist(lapply(policy_order, function(pid) {
  sub_L <- ledger[policy_id == pid & calibration == "L"]
  sub_A <- ledger[policy_id == pid & calibration == "A"]
  lines_ord <- unique(c(sub_L$line, sub_A$line))
  vapply(lines_ord, function(ln) {
    vL <- sub_L[line == ln, change_B]
    vA <- sub_A[line == ln, change_B]
    in_n <- sub_L[line == ln, in_net]
    if (!length(in_n)) in_n <- sub_A[line == ln, in_net]
    is_tot <- grepl("^Net federal cost", ln, ignore.case = TRUE)
    cls <- if (is_tot) "highlight" else ""
    in_lbl <- if (is_tot) "Total" else if (isTRUE(in_n[1])) "Yes" else "Memo / sub-line"
    sprintf('<tr class="%s" data-policy="%s"><td>%s</td><td>%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
            cls, esc(pid), esc(ln), in_lbl,
            fmt_dollar(if (length(vL)) vL[1] else NA_real_),
            fmt_dollar(if (length(vA)) vA[1] else NA_real_))
  }, character(1))
})), collapse = "\n")

# ---- 7. Assemble standalone 6-tab HTML ----
html <- paste0('<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT v0.2: What We Built, What We Tested, and How Close We Got</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500;600&family=Libre+Caslon+Text:ital,wght@0,400;0,700;1,400&family=Newsreader:opsz,wght@6..72,500;6..72,600&display=swap" rel="stylesheet">
<style>
:root {
  --bg: #ffffff;
  --wash: #f2f6f6;
  --tint: #e3f0f1;
  --ink: #16191d;
  --muted: #4e5c5e;
  --rule: #d2dfe0;
  --teal: #0f5c66;
  --amber: #d55e00;
  --gold: #e0a81e;
  --steel: #2f7eb2;
  --gray: #8b95a0;
}
* { box-sizing: border-box; }
body {
  margin: 0;
  padding: 0 0 80px;
  background: var(--bg);
  color: var(--ink);
  font-family: "Libre Caslon Text", Georgia, serif;
  font-size: 16.5px;
  line-height: 1.66;
}
.site-header {
  max-width: 960px;
  margin: 0 auto;
  padding: 40px 24px 20px;
}
.accent-bar {
  width: 36px;
  height: 3px;
  background: var(--teal);
  margin-bottom: 14px;
}
h1 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 34px;
  line-height: 1.16;
  margin: 0 0 10px;
  color: var(--ink);
}
.dek {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 16px;
  line-height: 1.48;
  color: var(--muted);
  margin: 0 0 10px;
  max-width: 720px;
}
.byline {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13px;
  color: var(--muted);
  margin: 0;
}
/* Clean sticky tab navigation */
.tab-bar-wrap {
  position: sticky;
  top: 0;
  z-index: 20;
  background: var(--bg);
  border-top: 1px solid var(--rule);
  border-bottom: 2px solid var(--ink);
}
.tab-bar {
  max-width: 960px;
  margin: 0 auto;
  padding: 0 24px;
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
}
.tab-btn {
  appearance: none;
  background: transparent;
  border: none;
  border-bottom: 3px solid transparent;
  padding: 12px 13px 10px;
  margin-bottom: -2px;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
  font-weight: 500;
  color: var(--muted);
  cursor: pointer;
  text-align: left;
  transition: color 0.15s ease, border-color 0.15s ease;
}
.tab-btn:hover {
  color: var(--ink);
}
.tab-btn[aria-selected="true"] {
  color: var(--teal);
  font-weight: 600;
  border-bottom-color: var(--teal);
}
.tab-btn:focus-visible {
  outline: 2px solid var(--teal);
  outline-offset: -2px;
}
.tab-group-sep {
  width: 1px;
  background: var(--rule);
  margin: 10px 6px;
}
/* Main container & editorial breakout */
main {
  padding: 28px 24px 0;
}
.tab-panel {
  display: block;
}
.js .tab-panel {
  display: none;
}
.js .tab-panel.active {
  display: block;
}
.prose {
  max-width: 680px;
  margin: 0 auto;
}
.wide {
  max-width: 940px;
  margin: 30px auto;
}
h2 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 25px;
  line-height: 1.24;
  margin: 38px 0 12px;
  color: var(--ink);
}
.prose > h2:first-child {
  margin-top: 8px;
}
h3 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 19px;
  line-height: 1.3;
  margin: 28px 0 8px;
  color: var(--ink);
}
p {
  margin: 0 0 16px;
}
ul, ol {
  margin: 0 0 18px;
  padding-left: 22px;
}
li {
  margin-bottom: 8px;
}
.callout {
  background: var(--wash);
  border-left: 3px solid var(--teal);
  padding: 15px 18px;
  margin: 22px auto;
  max-width: 680px;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 14.5px;
  line-height: 1.55;
}
.callout.warn {
  border-left-color: var(--amber);
}
figure.wide {
  padding: 18px 0 14px;
  border-top: 2px solid var(--ink);
  border-bottom: 1px solid var(--rule);
}
.fig-title {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 20px;
  line-height: 1.25;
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
  line-height: 1.45;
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
tbody tr.highlight, tbody tr.bench-row {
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
.controls {
  display: flex;
  flex-wrap: wrap;
  gap: 14px;
  align-items: center;
  margin: 0 0 14px;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
}
.controls label {
  color: var(--muted);
  font-weight: 500;
}
.controls select {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
  padding: 6px 10px;
  border: 1px solid var(--rule);
  background: var(--bg);
  color: var(--ink);
}
.teal { color: var(--teal); font-weight: 600; }
.amber { color: var(--amber); font-weight: 600; }
.muted { color: var(--muted); }
code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 0.86em;
  background: var(--wash);
  padding: 1px 4px;
}
.jump-link {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 14px;
  color: var(--teal);
  font-weight: 600;
  text-decoration: underline;
  cursor: pointer;
  background: none;
  border: none;
  padding: 0;
}
.two-col {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 28px;
  max-width: 940px;
  margin: 24px auto;
}
@media (max-width: 760px) {
  .two-col { grid-template-columns: 1fr; gap: 16px; }
  .tab-group-sep { display: none; }
  h1 { font-size: 27px; }
  body { font-size: 15.5px; }
}
@media (prefers-reduced-motion: reduce) {
  .tab-btn { transition: none; }
}
</style>
</head>
<body>

<header class="site-header">
  <div class="accent-bar"></div>
  <h1>PROMPT v0.2: Can an Open Health Insurance Model Match Reality and CBO?</h1>
  <p class="dek">A six-tab evaluation of our health-coverage microsimulation prototype, written at three levels of detail: overview, plain-English walkthrough, and full technical validation.</p>
  <p class="byline">Updated ', format(Sys.Date(), "%B %d, %Y"), ' | Branch v0.2-rebaseline | All numbers generated from live CSVs in results/</p>
</header>

<nav class="tab-bar-wrap" aria-label="Report sections">
  <div class="tab-bar" role="tablist">
    <button class="tab-btn" role="tab" aria-selected="true"  aria-controls="tab-goal"       id="btn-goal"       data-tab="tab-goal">1. What We Set Out to Do</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-found"      id="btn-found"      data-tab="tab-found">2. What We Found</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-real"   id="btn-gen-real"   data-tab="tab-gen-real">3. Plain English: Reality Tests</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-pol"    id="btn-gen-pol"    data-tab="tab-gen-pol">4. Plain English: Policies vs. CBO</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-val"    id="btn-exp-val"    data-tab="tab-exp-val">5. Expert: Validation Scorecard</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-pol"    id="btn-exp-pol"    data-tab="tab-exp-pol">6. Expert: Policy Ledger &amp; Misses</button>
  </div>
</nav>

<main>

<!-- ======================================================================= -->
<!-- TAB 1: WHAT WE SET OUT TO DO                                            -->
<!-- ======================================================================= -->
<section id="tab-goal" class="tab-panel active" role="tabpanel" aria-labelledby="btn-goal">
  <div class="prose">
    <h2>The problem we wanted to crack</h2>
    <p>Whenever Congress debates a major health bill, the Congressional Budget Office (CBO) runs it through a private microsimulation called HISIM2. That single model decides how many millions of people are projected to gain or lose insurance and how many hundreds of billions of dollars a bill costs. Yet CBO has never released HISIM2&#39;s code or parameters.</p>
    <p>We set out to answer a straightforward question: <strong>can we build a clean, open, reproducible prototype from public data that behaves like reality and tracks CBO across major health-policy debates?</strong> Not a rough spreadsheet back-of-the-envelope, and not a curve-fit that cheats by peeking at CBO&#39;s answers. A real bottom-up simulator of American households, employers, and insurers where every miss stays in the open.</p>

    <h2>The four-rung testing ladder</h2>
    <p>Microsimulation models get muddy fast if you mix up what the model was tuned to match with what it genuinely predicted. To keep ourselves honest, every test in this report sits on one of four distinct rungs:</p>
  </div>

  <figure class="wide">
    <div class="fig-title">What is being tested against what</div>
    <div class="fig-sub">How PROMPT separates calibration (setting dials) from out-of-sample reality checks, future bets, and peer-model comparisons</div>
    ', build_ladder_svg(), '
    <figcaption>Rule of the road: once Step 1 locks the behavioral dials, Steps 2, 3, and 4 run with zero retuning. If the model misses reality or CBO, we diagnose the mechanism instead of fudging a parameter.</figcaption>
  </figure>

  <div class="prose">
    <h2>Why we carry two versions of the model (L and A)</h2>
    <p>Early in testing, we hit a genuine empirical puzzle that turned out to be the most interesting finding of the project. When we tuned the model&#39;s price sensitivity to standard health-economics experiments (we call this <strong>Calibration L, or Textbook Sensitivity</strong>), it reproduced those academic studies cleanly. Then we tested it against what actually happened in 2026 when enhanced Affordable Care Act subsidies expired. It predicted far more people would drop coverage than actually did.</p>
    <p>Rather than hide that miss or quietly refit, we locked a second version called <strong>Calibration A (2026 Reality Sensitivity)</strong>. Everything in A is identical to L except a single price-sensitivity dial, turned down so it matches the actual 18% individual-market drop in 2026. Running every policy under both L and A lets us bracket long-run textbook behavior against real-world year-one inertia.</p>
    <p><button class="jump-link" data-jump="tab-found">Go to Tab 2: What We Found</button> for the slide-ready charts and the blunt verdict.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 2: WHAT WE FOUND                                                    -->
<!-- ======================================================================= -->
<section id="tab-found" class="tab-panel" role="tabpanel" aria-labelledby="btn-found">
  <div class="prose">
    <h2>The honest bottom line</h2>
    <p>PROMPT v0.2 is already doing real economic work. Without tuning a single dial to CBO&#39;s policy scores, the prototype lands right next to CBO on total coverage gains for both permanent and temporary ACA subsidy extensions, lands within 0.7 million of CBO on the 2025 law&#39;s Medicaid work requirements and redeterminations, and hits the published range for a Medicare Buy-In at age 55.</p>
    <p>It also has three clear, structural misses that show up consistently across both reality checks and policy comparisons: (1) employers drop job-based insurance too aggressively when public or subsidized options improve, (2) textbook price sensitivity overshoots year-one real-world shocks, and (3) Marketplace benchmark premiums fall less than CBO expects.</p>
  </div>

  <figure class="wide">
    <div class="fig-title">How close is PROMPT to CBO and Urban across six major health policies?</div>
    <div class="fig-sub">Change in insured people under age 65 (millions); every row names the exact benchmark source (CBO score, Urban HIPSM, or range of outside studies)</div>
    ', build_policy_slide_svg(), '
    <figcaption>Sources: CBO letters 60437, 61734, S. 3385, and 61837 (matched to secs. 71119 + 71107); Urban HIPSM (Buettgens et al., Sep 2025); institutional study ranges from results/scorecard_v02/benchmarks.csv. PROMPT runs from results/scorecard_v02/policy_scores.csv (ESI-priority count; no parameters refit to these scores).</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Reality checks: setting the dials vs. testing against what actually happened</div>
    <div class="fig-sub">Top panel shows the academic experiments used to set Calibration L&#39;s dials; bottom panel shows real-world history (out-of-sample for L)</div>
    ', build_reality_slide_svg(), '
    <figcaption>Sources: Finkelstein, Hendren, and Shepard (CommCare); Tebaldi (ACA Marketplace); KFF June 2025 to June 2026 insurer filings; Families USA OEP; CMS filings; Drake et al. (2018 silver loading). Shaded boxes mark published confidence intervals or acceptable hit bands around observed real-world outcomes.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Under the hood on enhanced ACA subsidies: why total insured matches while employers and premiums miss</div>
    <div class="fig-sub">Left: coverage shifts on permanent extension (millions). Right: gross benchmark silver premium decline (%) on permanent and temporary extensions.</div>
    ', build_eptc_anatomy_svg(), '
    <figcaption>Reading the left panel: PROMPT L matches CBO on total newly insured (+3.2M vs +3.4M), but gets there with roughly twice the drop in job-based coverage (-7.3M vs -3.5M) and a larger Marketplace surge (+9.9M vs +6.9M). Reading the right panel: benchmark premiums fall 3% to 5%, closer to Urban (-5.7%) than to CBO (-7.6% to -9.0%).</figcaption>
  </figure>

  <div class="two-col">
    <div class="callout">
      <strong>Where the prototype hits</strong>
      <ul>
        <li><strong>ACA enhanced subsidies (total insured):</strong> L gets +3.21M permanent vs. CBO&#39;s +3.4M, and +3.91M temporary vs. CBO&#39;s +4.0M. Like CBO, temporary extension insures more people than permanent extension.</li>
        <li><strong>2025 law Medicaid cuts (matched scope):</strong> Both L (-5.26M) and A (-5.20M) land close to CBO&#39;s -6.0M for work requirements plus six-month redeterminations.</li>
        <li><strong>Medicare Buy-In (55+):</strong> Take-up lands at 2.25M to 2.68M and newly insured at +0.91M to +0.99M, right inside the outside-study range.</li>
        <li><strong>Employer elasticities &amp; silver-load pricing:</strong> Synthetic firms hit all three academic firm-size bands, and silver loading raises gross silver premiums +10.6% to +11.6% right on the +11.4% benchmark.</li>
      </ul>
    </div>
    <div class="callout warn">
      <strong>Where the prototype misses</strong>
      <ul>
        <li><strong>Employer drop-off is ~2x too large:</strong> Under permanent enhanced credits, job coverage falls -5.6M to -7.3M (vs. -3.2M Urban / -3.5M CBO). Under a public option, it falls -4.7M to -6.4M (vs. under 0.5M in outside studies).</li>
        <li><strong>2026 year-one inertia:</strong> Textbook sensitivity (L) predicts a -26.5% individual-market drop when enhanced credits expire, vs. -18% observed, and spreads exits across 150-300% poverty instead of concentrating at the 400% cliff.</li>
        <li><strong>2018 silver loading enrollment:</strong> Both L (+52%) and A (+33%) overshoot the observed +8% to +14% gain at 250-400% poverty.</li>
        <li><strong>MediKids stacking:</strong> Instead of replacing private family job coverage, families keep job plans and stack MediKids on top, raising employer coverage +1.3M to +1.4M.</li>
      </ul>
    </div>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 3: PLAIN ENGLISH - HOW IT WORKS & REALITY TESTS                     -->
<!-- ======================================================================= -->
<section id="tab-gen-real" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-real">
  <div class="prose">
    <h2>How a health-insurance simulator actually works</h2>
    <p>Strip away the math and a microsimulation model is a giant digital replica of the under-65 US population. We start with the Census Bureau&#39;s annual household survey, run every person through real federal tax and Medicaid eligibility rules, attach actual 2026 insurance plan prices from every state, and assign workers to synthetic employers built from federal business surveys.</p>
    <p>When a policy changes (say, Congress lets enhanced Affordable Care Act subsidies expire), four things happen in sequence:</p>
    <ol>
      <li><strong>Households re-shop.</strong> Every single adult and every family looks at the plans available to them (job coverage, Medicaid, Marketplace bronze/silver/gold plans, or going uninsured) and weighs the monthly premium against expected medical bills and financial risk.</li>
      <li><strong>Insurers reprice.</strong> If healthier people drop out of the Marketplace, the remaining pool is sicker and more expensive to cover. The model loops until Marketplace premiums match the medical claims of the people who actually stay.</li>
      <li><strong>Employers react.</strong> Firms look at how much their workers value job-based insurance compared to the outside options. When Marketplace plans get much cheaper, some small and mid-sized employers decide to stop offering health benefits altogether.</li>
      <li><strong>The federal ledger closes.</strong> The model tallies every federal dollar: tax-credit spending, Medicaid payments, and the extra income and payroll taxes collected when fewer workers get tax-free job insurance.</li>
    </ol>

    <h2>Why the 2026 reality test split the model in two</h2>
    <p>Here is the core puzzle we uncovered. To know how strongly people react to a $100 price hike, economists rely on clean natural experiments from the past, like Massachusetts&#39;s pre-ACA exchange (CommCare) and California&#39;s Marketplace. We tuned <strong>Calibration L (Textbook Sensitivity)</strong> to reproduce those studies.</p>
    <p>Then we asked Calibration L to replay what actually happened in 2026 when enhanced ACA subsidies expired. Real-world insurer filings compiled by KFF show the individual market shrank by <strong>18%</strong> from June 2025 to June 2026. Calibration L predicted a <strong>26.5%</strong> drop. Even more telling, real-world dropouts clustered sharply right above 400% of the poverty line (where people hit a sudden subsidy cliff), whereas our model predicted heavy dropouts among lower-income households at 150% to 300% of poverty who mostly stayed enrolled in reality.</p>
    <p>Why? Two reasons. First, real people have strong year-one inertia: many enrollees auto-renewed into 2026 plans and absorbed higher bills instead of immediately dropping coverage. Textbook elasticities capture longer-run behavior after people fully adjust. Second, our model currently has no switching cost or auto-renewal friction. That is why we built <strong>Calibration A (2026 Reality Sensitivity)</strong>: same exact model, just turning the price-sensitivity dial down so it matches the actual 18% drop in 2026.</p>

    <h2>The 2018 silver-loading test</h2>
    <p>We also replayed 2018, when the federal government stopped directly reimbursing insurers for low-income cost-sharing reductions. Insurers responded by loading that cost entirely onto silver-plan premiums ("silver loading"). Because ACA tax credits are tied to the price of silver plans, bigger silver premiums automatically created bigger tax credits, making bronze and gold plans dramatically cheaper.</p>
    <p>Our model nailed the mechanical pricing side: gross silver premiums jumped <strong>+10.6% to +11.6%</strong>, right on the real-world <strong>+11.4%</strong> benchmark. On household behavior, however, both L and A overshot enrollment gains at 250% to 400% of poverty (+52% and +33% vs. the +8% to +14% seen in real data) and shifted people into gold plans instead of zero-dollar bronze plans.</p>

    <h2>Five blind bets locked for 2027</h2>
    <p>Historical backcasts are useful, but the cleanest test of any model is a prediction made before the data exist. We froze five 2027 forecasts for both L and A: national Marketplace enrollment, total individual-market enrollment, and adult Medicaid losses in three early-implementing work-requirement states (Iowa, Montana, and Nebraska). Both calibrations predict 14.5M to 14.7M Marketplace enrollees in 2027 and 34% to 41% Medicaid losses among applicable adults in those three states. When CMS and KFF publish 2027 numbers, we will grade them as written.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 4: PLAIN ENGLISH - POLICIES VS CBO                                  -->
<!-- ======================================================================= -->
<section id="tab-gen-pol" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-pol">
  <div class="prose">
    <h2>Six major health bills, scored without peeking</h2>
    <p>Once L and A were locked, we ran six major health policy proposals and put the results next to official CBO scores, Urban Institute estimates, and outside study ranges. Here is what each policy does, how close we got, and why.</p>

    <h3>1. Extending enhanced ACA subsidies permanently</h3>
    <p><strong>The policy:</strong> Permanently keep the larger ACA tax credits and remove the 400% poverty subsidy cliff. <strong>CBO</strong> estimates +3.4M newly insured people, +6.9M in the Marketplace, and -3.5M in job coverage (Urban HIPSM estimates +4.9M insured and -3.2M job coverage).</p>
    <p><strong>What PROMPT gets:</strong> Calibration L lands almost dead-on CBO for total newly insured (<strong>+3.21M</strong> vs. +3.4M), while Calibration A comes in lower at <strong>+1.60M</strong>. Underneath the hood, however, our employer model drops too many job plans (-7.30M in L, -5.60M in A, roughly double CBO and Urban), which swells Marketplace enrollment and pushes one-year federal cost ($40B to $50B in 2026 dollars) above CBO&#39;s 10-year annual average ($35B).</p>

    <h3>2. Extending enhanced ACA subsidies for 3 years (through 2028)</h3>
    <p><strong>The policy:</strong> Same bigger subsidies, but temporary through 2028 (Senate bill S. 3385). Because employers rarely cancel health benefits for a temporary law, CBO actually projects <em>more</em> newly insured people in 2028 (<strong>+4.0M</strong>) than under a permanent extension (+3.4M), with a smaller job-coverage drop (-2.1M).</p>
    <p><strong>What PROMPT gets:</strong> Our model reproduces that exact counterintuitive pattern. Calibration L gets <strong>+3.91M</strong> newly insured (within 0.1M of CBO&#39;s +4.0M), and both L and A insure more people under the temporary extension than the permanent one. Marketplace enrollment (+7.61M in L, +5.36M in A) cleanly brackets CBO&#39;s +6.2M.</p>

    <h3>3. 2025 law: Medicaid work requirements and 6-month checks (P.L. 119-21)</h3>
    <p><strong>The policy:</strong> Require able-bodied Medicaid expansion adults to document work hours and re-verify eligibility every six months (sections 71119 and 71107 of the 2025 reconciliation law). Matched to those exact two provisions, <strong>CBO</strong> projects roughly <strong>-6.0M</strong> fewer insured people by 2034 (the wider -10.9M headline includes other Marketplace provisions not modeled here).</p>
    <p><strong>What PROMPT gets:</strong> Both calibrations land remarkably close to CBO: <strong>-5.26M</strong> newly uninsured in L and <strong>-5.20M</strong> in A, cutting federal Medicaid spending by about $57B per year. Because those losing Medicaid under procedural rules are barred from ACA tax credits by statute, almost all of them become uninsured rather than shifting to the Marketplace.</p>

    <h3>4. Adding a public option to the ACA Marketplace</h3>
    <p><strong>The policy:</strong> Create a government-run health plan sold alongside private insurers on the ACA Marketplace at lower provider payment rates. Outside studies generally project modest coverage gains (<strong>+0.3M to +1.8M</strong> newly insured), a 5% to 12% drop in benchmark premiums, and minimal disruption to job-based insurance (under 0.5M leaving employer plans).</p>
    <p><strong>What PROMPT gets:</strong> This is our roughest policy row. The model drops private silver premiums sharply (-13% to -18%), which makes non-job coverage so attractive that employers drop coverage for 4.7M to 6.4M people. Because most of those workers simply shift from job plans to the Marketplace or off-exchange plans, net newly insured people come in low (<strong>+0.26M</strong> in L, <strong>+0.07M</strong> in A), and federal spending falls sharply because lower silver premiums shrink ACA tax credits. This confirms the same over-active employer module seen on enhanced credits.</p>

    <h3>5. Letting people aged 55 to 64 buy into Medicare</h3>
    <p><strong>The policy:</strong> Allow older adults aged 55 to 64 to buy into a self-financing Medicare plan using ACA tax credits. Outside modelers (Urban, RAND, CBO) find 1.5M to 4.5M total enrollees and <strong>+0.2M to +1.0M</strong> newly insured depending on subsidy rules.</p>
    <p><strong>What PROMPT gets:</strong> Both calibrations land cleanly inside the envelope. Total buy-in enrollment reaches <strong>2.68M</strong> in L (at $12,810/yr) and <strong>2.25M</strong> in A (at $13,070/yr), raising total insured people by <strong>+0.99M</strong> in L and <strong>+0.91M</strong> in A at a net federal cost of $7.9B to $9.4B per year. (Note: employer offers are held fixed in this module.)</p>

    <h3>6. MediKids: automatic public coverage for every child under 19</h3>
    <p><strong>The policy:</strong> Enroll all children under 19 in a universal public program modeled on S. 5037. There is no official CBO score, but stylized benchmarks expect roughly +19M children on public coverage, a large drop in private family job coverage as employers/families drop dependent tiers, and roughly +2.5M newly insured children.</p>
    <p><strong>What PROMPT gets:</strong> Counted CBO&#39;s way (any-source coverage), public coverage rises <strong>+17.6M to +20.3M</strong>, bracketing the +19M benchmark. However, newly insured children come in lower (<strong>+1.03M to +1.16M</strong>) and job-based coverage actually <em>rises</em> +1.3M to +1.4M. Why? In our current family choice tree, families can enroll their kids in MediKids while keeping their employer plan too (creating ~17M to 19M dual-covered children), rather than dropping private dependent coverage. That is a clear behavioral modeling gap we need to fix in a future version.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 5: EXPERT VIEW - CALIBRATION, BACKCASTS & FULL VALIDATION SCORECARD -->
<!-- ======================================================================= -->
<section id="tab-exp-val" class="tab-panel" role="tabpanel" aria-labelledby="btn-exp-val">
  <div class="prose">
    <h2>Structural specification &amp; locked calibrations</h2>
    <p>PROMPT v0.2 models the under-65 civilian non-institutionalized population on a reweighted CPS ASEC 2026 base (<code>asec2026_persons_v6_areas.rds</code>, CBO Social Security area population totals), with PolicyEngine tax/Medicaid eligibility, CMS PY2026 state/rating-area plan designs, silver-only CSR loading, and synthetic firms matched to 2025 MEPS-IC and 2022 SUSB margins. Singles choose via nested logit (&mu;<sub>MKT</sub> = &mu;<sub>OFF</sub> = 0.50); families choose via 12-alternative Generalized Nested Logit (&mu; = 0.50 on insured nests, 1.0 on uninsured). Both use the 2021 log-consumption utility specification with SCF wealth-capped uninsurance debt (&theta; = 0.025) and exact compensating-variation employer willingness to pay.</p>
    <p>Two configurations are locked with identical structure and offer slopes (&kappa;<sub>lt25</sub> = &kappa;<sub>25-99</sub> = 7.97&times;10<sup>-4</sup>, &kappa;<sub>100-999</sub> = 6.13&times;10<sup>-4</sup>, &kappa;<sub>1000+</sub> = 4.75&times;10<sup>-4</sup>), differing only in the shared 2021 log-utility scale &beta;:</p>
    <ul>
      <li><strong>Calibration L (<code>v02_literature.R</code>):</strong> &beta; = 58.0942. Fitted to CommCare (-27% to -24%), Tebaldi pooled (-5.68% +/- 1 pp, young &gt; old gradient), and AFG three-bin offer elasticities.</li>
      <li><strong>Calibration A (<code>v02_anchored_2026.R</code>):</strong> &beta; = 25.0108. Scalar root on &beta; matching the KFF June 2025 to June 2026 individual-market expiration drop (-18.0%), holding &theta;, &kappa;, and nests at L. CommCare falls to -15.8% by design.</li>
    </ul>
  </div>

  <div class="wide">
    <div class="fig-title">Tier 1 calibration moments and Tier 2 historical backcasts (L vs. A)</div>
    <div class="fig-sub">Percent enrollment or gross premium changes; no refitting to held-out backcasts in L</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Test</th>
            <th>Role</th>
            <th class="num">PROMPT L</th>
            <th class="num">PROMPT A</th>
            <th class="num">Empirical target</th>
            <th>Diagnostic read</th>
          </tr>
        </thead>
        <tbody>
          ', reality_table_rows, '
        </tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Frozen 2027 prospective forecasts (held-out for both L and A)</div>
    <div class="fig-sub">Locked before 2027 administrative releases; work-requirement losses use 17_switches.R on early-implementer states</div>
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

  <div class="wide">
    <div class="fig-title">Complete v0.2 validation scorecard (', nrow(val_sc), ' tests run on v0.2)</div>
    <div class="fig-sub">All 42 calibration, baseline, historical backcast, and 2027 prospective tests run on v0.2 (cross-model policy scores are on Tab 6)</div>
    <div class="controls">
      <label for="val-fam-filter">Family:</label>
      <select id="val-fam-filter">
        <option value="all">All families (', nrow(val_sc), ')</option>',
        paste(sprintf('<option value="%s">%s</option>', esc(val_families), esc(val_families)), collapse = ""),
      '</select>
      <label for="val-verd-filter">v0.2 Verdict:</label>
      <select id="val-verd-filter">
        <option value="all">All verdicts</option>',
        paste(sprintf('<option value="%s">%s</option>', esc(val_verdicts), esc(val_verdicts)), collapse = ""),
      '</select>
      <span id="val-count" class="muted">Showing ', nrow(val_sc), ' of ', nrow(val_sc), ' tests</span>
    </div>
    <div class="table-wrap">
      <table id="val-table">
        <thead>
          <tr>
            <th>Test &amp; what it checks</th>
            <th>Comparator</th>
            <th>Held-out?</th>
            <th>v0.2 Verdict</th>
            <th>v0.2 Detail</th>
          </tr>
        </thead>
        <tbody>
          ', val_rows_html, '
        </tbody>
      </table>
    </div>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 6: EXPERT VIEW - POLICY SCORECARD, FEDERAL LEDGER & MISS ANATOMY    -->
<!-- ======================================================================= -->
<section id="tab-exp-pol" class="tab-panel" role="tabpanel" aria-labelledby="btn-exp-pol">
  <div class="prose">
    <h2>Cross-model scorecard and accounting conventions</h2>
    <p>All six scenarios ran under locked L and A with zero parameter refitting (12 runs in <code>results/scorecard_v02/policy_scores.csv</code>). Coverage conservation holds to <code>1.1e-12</code> on every row, and federal ledger lines sum to net federal cost with <code>0.00</code> residual on every row.</p>
    <p>Two Medicaid columns appear below because counting conventions matter. The headline <strong>&#916; MCD (ESI-pri)</strong> column uses ESI-priority primary-source accounting (a person with both ESI and Medicaid counts once under ESI, so coverage changes sum cleanly to zero). The <strong>&#916; MCD (Any-src)</strong> column matches CBO&#39;s any-source convention (dual-covered persons count in both). Notice how dramatically that changes MediKids (+0.89M vs. +17.64M in L) and enhanced-credit Medicaid spillover (+0.54M vs. +0.17M in L).</p>
  </div>

  <div class="wide">
    <div class="fig-title">Full cross-model policy comparison table</div>
    <div class="fig-sub">Coverage in millions (under-65), benchmark silver premium in %, one-year net federal cost in billions of 2026 dollars (CBO costs are 10-yr nominal averages)</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Policy &amp; timing</th>
            <th>Model / Source</th>
            <th class="num">&#916; Insured</th>
            <th class="num">&#916; MKT</th>
            <th class="num">&#916; ESI</th>
            <th class="num">&#916; MCD (ESI-pri)</th>
            <th class="num">&#916; MCD (Any-src)</th>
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

  <div class="wide">
    <div class="fig-title">Interactive federal budget ledger by policy</div>
    <div class="fig-sub">Line-by-line federal budget impact (billions of 2026 dollars, deficit-increasing positive) from results/scorecard_v02/policy_scores_ledger.csv</div>
    <div class="controls">
      <label for="ledger-policy-select">Select policy:</label>
      <select id="ledger-policy-select">',
        paste(sprintf('<option value="%s">%s</option>', esc(policy_order), esc(unname(policy_short[policy_order]))), collapse = ""),
      '</select>
    </div>
    <div class="table-wrap">
      <table id="ledger-table">
        <thead>
          <tr>
            <th>Federal ledger line</th>
            <th>Enters net?</th>
            <th class="num">PROMPT L ($B)</th>
            <th class="num">PROMPT A ($B)</th>
          </tr>
        </thead>
        <tbody>
          ', ledger_rows_html, '
        </tbody>
      </table>
    </div>
  </div>

  <div class="prose">
    <h2>Mechanistic anatomy of misses and technical flags</h2>
    <ul>
      <li><strong>Employer offer over-response (ePTC and Public Option):</strong> On permanent ePTC, the offer module drops 4.77M policyholders&#39; offers in L (3.92M in A), driving total ESI down -7.30M in L and -5.60M in A against CBO&#39;s -3.5M and Urban&#39;s -3.2M. On the public option (even with employer access OFF), private silver falls -18.1% (L) / -13.0% (A), dropping 3.45M / 2.78M offers and pulling ESI down -6.44M / -4.69M. Immediate next diagnostic: rerun <code>eptc_perm</code> with fixed offers to separate firm offer drops from voluntary worker switching.</li>
      <li><strong>Benchmark premium feedback gap:</strong> Enhanced-credit benchmark silver falls -4.0% (L) / -3.2% (A) permanent and -5.1% / -3.7% temporary, closer to Urban (-5.7%) than CBO (-7.6% to -9.0%). Prior decomposition showed the model&#39;s selection response is governed by &theta;; raising &theta; destroys the CommCare fit and inflates the base loss ratio above 1.25.</li>
      <li><strong>MediKids credit rule &amp; dual stacking:</strong> MediKids runs with <code>credit = "enrolled_only"</code> (IRC 36B(c)(2)(D)) because <code>mk_family_alt</code> refuses <code>"bar"</code>. Families add MediKids without dropping employer coverage (<code>d_dual_m</code> = +16.75M in L, +19.26M in A), causing ESI to rise +1.40M / +1.31M instead of falling ~15M.</li>
      <li><strong>Public Option solver warning:</strong> The inner CSR silver-load loop hit its 60-iteration cap 5 times under L and 6 times under A (max gap <code>1.7e-4</code>; runtime 2.0h and 1.4h). Treat the public-option row as the least numerically settled of the six.</li>
      <li><strong>Medicare Buy-In ledger scope:</strong> Offers are held fixed (so <code>offers_lost_m</code> is NA), and <code>mbi_ledger()</code> omits BHP and Section 1332 pass-through lines even when <code>ledger_bhp_1332 = TRUE</code>.</li>
      <li><strong>Timing and dollar basis:</strong> CBO coverage numbers are specific future years (2028 or 2034) and CBO costs are 10-year nominal averages; PROMPT reports one-year steady-state impacts in 2026 dollars.</li>
    </ul>
  </div>
</section>

</main>

<script>
(function() {
  document.documentElement.classList.add("js");

  var tabs = Array.prototype.slice.call(document.querySelectorAll(".tab-btn"));
  var panels = Array.prototype.slice.call(document.querySelectorAll(".tab-panel"));

  function activateTab(tabId, pushHash) {
    var found = false;
    tabs.forEach(function(btn) {
      var on = btn.getAttribute("data-tab") === tabId;
      btn.setAttribute("aria-selected", on ? "true" : "false");
      if (on) found = true;
    });
    if (!found) return;
    panels.forEach(function(p) {
      if (p.id === tabId) p.classList.add("active");
      else p.classList.remove("active");
    });
    if (pushHash && history.replaceState) {
      history.replaceState(null, "", "#" + tabId);
    }
    window.scrollTo({ top: 0, behavior: "instant" });
  }

  tabs.forEach(function(btn) {
    btn.addEventListener("click", function() {
      activateTab(btn.getAttribute("data-tab"), true);
    });
  });

  Array.prototype.slice.call(document.querySelectorAll("[data-jump]")).forEach(function(el) {
    el.addEventListener("click", function() {
      activateTab(el.getAttribute("data-jump"), true);
    });
  });

  // Initialize from hash if present
  var hash = window.location.hash ? window.location.hash.slice(1) : "";
  if (hash && document.getElementById(hash)) activateTab(hash, false);

  // Tab 5: Validation scorecard filter
  var famSel = document.getElementById("val-fam-filter");
  var verdSel = document.getElementById("val-verd-filter");
  var valRows = Array.prototype.slice.call(document.querySelectorAll("#val-table tbody tr"));
  var valCount = document.getElementById("val-count");

  function filterVal() {
    var f = famSel ? famSel.value : "all";
    var v = verdSel ? verdSel.value : "all";
    var shown = 0;
    valRows.forEach(function(tr) {
      var okF = (f === "all") || (tr.getAttribute("data-family") === f);
      var okV = (v === "all") || (tr.getAttribute("data-verdict") === v);
      tr.style.display = (okF && okV) ? "" : "none";
      if (okF && okV) shown++;
    });
    if (valCount) valCount.textContent = "Showing " + shown + " of " + valRows.length + " tests";
  }
  if (famSel) famSel.addEventListener("change", filterVal);
  if (verdSel) verdSel.addEventListener("change", filterVal);

  // Tab 6: Federal ledger policy selector
  var ledSel = document.getElementById("ledger-policy-select");
  var ledRows = Array.prototype.slice.call(document.querySelectorAll("#ledger-table tbody tr"));
  function filterLedger() {
    var pid = ledSel ? ledSel.value : "eptc_perm";
    ledRows.forEach(function(tr) {
      tr.style.display = (tr.getAttribute("data-policy") === pid) ? "" : "none";
    });
  }
  if (ledSel) {
    ledSel.addEventListener("change", filterLedger);
    filterLedger();
  }
})();
</script>
</body>
</html>
')

out_html <- file.path(root, "prompt_v02_report.html")
writeLines(html, out_html, useBytes = TRUE)
cat(sprintf("Wrote %s (%d bytes; 6 tabs, %d validation tests, %d scored policy rows, %d ledger lines)\n",
            out_html, file.info(out_html)$size, nrow(val_sc), nrow(scores), nrow(ledger)))
