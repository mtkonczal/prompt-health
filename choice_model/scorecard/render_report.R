#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/render_report.R
# Builds the 6-tab standalone light-mode HTML report (prompt_v02_report.html)
# deterministically from live CSVs in results/.
# Headline model: PROMPT v0.2.4, parameters unchanged since v0.2.1 (v02_literature.R, beta = 58.50, theta = 0).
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
# Tier 1 moments at v0.2.1 L (theta = 0 refit); keep the column names the
# table code expects (L = model value).
t1_tbl     <- fread("results/validation_v2/v021_refit/tier1_elasticities.csv")[
                , .(moment, role, lower, upper, L = value)]
# Tier 2 backcasts rerun on the v0.2.1 build.
b1_l       <- fread("results/validation_v2/tier2_backcast_1_v021.csv")
b2_l       <- fread("results/validation_v2/tier2_backcast_2_v021.csv")
rw_l       <- fread("results/validation_v2/tier2_real_world_scorecard_v021.csv")
# 2027 bets stay on the Dec 11 frozen file: graded as made, never re-forecast.
f27_l      <- fread("results/validation_v2/prospective_2027_forecasts_addendum1.csv")
val_sc_all <- fread("results/validation_scorecard.csv")
val_sc     <- val_sc_all[v02_verdict != "not run"]
bench      <- fread("results/scorecard_v02/benchmarks.csv")
scores_all <- fread("results/scorecard_v02/policy_scores.csv")
scores     <- scores_all[calibration == "L"]
ledger_all <- fread("results/scorecard_v02/policy_scores_ledger.csv")
ledger     <- ledger_all[calibration == "L"]

get_sc <- function(pid, col) {
  r <- scores[policy_id == pid]
  if (nrow(r) == 0L || !col %in% names(r)) return(NA_real_)
  as.numeric(r[[col]][1])
}

# ---- 2. Slide Graphic 0 (Tab 1): The 4-Rung Testing Ladder SVG ----
build_ladder_svg <- function() {
  paste(c(
    '<svg viewBox="0 0 900 185" width="100%" role="img" aria-label="Four-rung testing ladder showing what is fitted versus what is tested out of sample">',
    '<rect x="0" y="10" width="208" height="4" fill="#8b95a0"/>',
    '<text x="0" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#4e5c5e">STEP 1: SET THE DIALS</text>',
    '<text x="0" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Calibrate once, then lock</text>',
    '<text x="0" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Fit price sensitivity to</text>',
    '<text x="0" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">published experiments</text>',
    '<text x="0" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">(CommCare &amp; Tebaldi) and</text>',
    '<text x="0" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">employer offer studies.</text>',
    '<text x="0" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">Role: Fitted by design</text>',

    '<line x1="216" y1="82" x2="228" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="228,78 234,82 228,86" fill="#8b95a0"/>',

    '<rect x="238" y="10" width="208" height="4" fill="#0f5c66"/>',
    '<text x="238" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#0f5c66">STEP 2: TEST REAL HISTORY</text>',
    '<text x="238" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Historical backcasts</text>',
    '<text x="238" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Replay 2025-26 expiration</text>',
    '<text x="238" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">and 2018 silver loading</text>',
    '<text x="238" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">against actual CMS, KFF,</text>',
    '<text x="238" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">and insurer-filing outcomes.</text>',
    '<text x="238" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Role: Out-of-sample reality</text>',

    '<line x1="454" y1="82" x2="466" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="466,78 472,82 466,86" fill="#8b95a0"/>',

    '<rect x="476" y="10" width="200" height="4" fill="#2f7eb2"/>',
    '<text x="476" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#2f7eb2">STEP 3: LOCK 2027 BETS</text>',
    '<text x="476" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Prospective forecasts</text>',
    '<text x="476" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Freeze 2027 Marketplace</text>',
    '<text x="476" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">levels and IA, MT, NE</text>',
    '<text x="476" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Medicaid work-rule losses</text>',
    '<text x="476" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">before 2027 data exist.</text>',
    '<text x="476" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#2f7eb2">Role: Future blind test</text>',

    '<line x1="684" y1="82" x2="696" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="696,78 702,82 696,86" fill="#8b95a0"/>',

    '<rect x="706" y="10" width="194" height="4" fill="#d55e00"/>',
    '<text x="706" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#d55e00">STEP 4: SCORE POLICIES</text>',
    '<text x="706" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Compare to CBO &amp; Urban</text>',
    '<text x="706" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Run 6 major health bills</text>',
    '<text x="706" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">with zero refitting to</text>',
    '<text x="706" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">outside scores. Report every</text>',
    '<text x="706" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">hit and miss plainly.</text>',
    '<text x="706" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#d55e00">Role: Peer-model test</text>',
    '</svg>'
  ), collapse = "\n")
}

# ---- 3. Slide Graphic 1 (Tab 2): Policy Scorecard vs CBO/Urban/RAND ----
build_policy_slide_svg <- function() {
  rows <- data.table(
    pid = c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin"),
    title = c(
      "Extend ACA enhanced subsidies (permanent)",
      "Extend ACA enhanced subsidies (through 2028)",
      "2025 law: Medicaid work rules & 6-mo checks",
      "Public option on ACA Marketplace",
      "Medicare Buy-In starting at age 55"
    ),
    bench_explain = c(
      "Against CBO (+3.4M) & Urban (+4.9M)",
      "Against CBO 2028 peak (+4.0M)",
      "Against CBO matched-scope 2034 (-6.0M)*",
      "Filed Urban 2020 & RAND RR-3153: +0.16M to +1.2M",
      "Reported, not graded (50-64): Urban +0.07M; RAND ~1M from uninsured"
    ),
    cbo_val   = c(3.4, 4.0, -6.0, NA_real_, NA_real_),
    urban_val = c(4.9, NA_real_, NA_real_, NA_real_, NA_real_),
    env_lo    = c(NA_real_, NA_real_, NA_real_, 0.16, NA_real_),
    env_hi    = c(NA_real_, NA_real_, NA_real_, 1.2, NA_real_),
    verdict   = c(
      "Net close (2x ESI)",
      "0.12M below CBO",
      "Not held out*",
      "In range (ESI miss)",
      "Take-up in band"
    ),
    verdict_hit = c(TRUE, TRUE, TRUE, FALSE, TRUE)
  )
  rows[, val_P := vapply(pid, function(p) get_sc(p, "d_insured_m"), numeric(1))]

  w <- 920; row_h <- 64; top_m <- 46; bot_m <- 44; left_m <- 310; right_m <- 148
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- -7.5; xmax <- 6.0
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- c(-6, -4, -2, 0, 2, 4, 6)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Change in insured people across five health policies: PROMPT compared to CBO, Urban Institute, and RAND">', w, h))

  # Top legend
  parts <- c(parts,
    '<circle cx="14" cy="16" r="6.5" fill="#0f5c66"/><text x="27" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.2.4)</text>',
    '<rect x="148" y="10" width="12" height="12" fill="#16191d"/><text x="167" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="500" fill="#16191d">CBO official score</text>',
    '<polygon points="308,10 314,16 308,22 302,16" fill="#e0a81e" stroke="#8a6500" stroke-width="0.9"/><text x="322" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="500" fill="#16191d">Urban HIPSM</text>',
    '<rect x="432" y="10" width="22" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><text x="462" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Urban / RAND study range (no CBO score)</text>'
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
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%s</text>', yc + 13, esc(r$bench_explain))
    )
    if (is.finite(r$env_lo) && is.finite(r$env_hi)) {
      xlo <- sx(r$env_lo); xhi <- sx(r$env_hi)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="22" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 11, max(3, xhi - xlo)))
    }
    xP <- sx(r$val_P)
    # Connect PROMPT to CBO if CBO exists
    if (is.finite(r$cbo_val)) {
      xc <- sx(r$cbo_val)
      parts <- c(parts,
        sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8b95a0" stroke-width="2"/>', xP, yc, xc, yc),
        sprintf('<rect x="%.1f" y="%.1f" width="12" height="12" fill="#16191d"/>', xc - 6, yc - 6),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">CBO %+.1f</text>', xc, yc + 22, r$cbo_val)
      )
    }
    if (is.finite(r$urban_val)) {
      xu <- sx(r$urban_val)
      parts <- c(parts,
        sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#e0a81e" stroke="#8a6500" stroke-width="0.9"/>', xu, yc - 7, xu + 7, yc, xu, yc + 7, xu - 7, yc),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#8a6500">Urban %+.1f</text>', xu - 8, yc - 12, r$urban_val)
      )
    }
    # PROMPT Deep Teal circle & crisp direct label
    p_anc <- if (r$pid %in% c("public_option", "medicare_buyin")) "start" else if (r$pid == "eptc_perm") "end" else "middle"
    xP_lbl <- if (r$pid %in% c("public_option", "medicare_buyin")) xP - 4 else if (r$pid == "eptc_perm") xP + 8 else xP
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">PROMPT %+.2f</text>', xP_lbl, yc - 12, p_anc, r$val_P)
    )
    vcol <- if (r$verdict_hit) "#0f5c66" else "#d55e00"
    parts <- c(parts,
      sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="%s">%s</text>', w - right_m + 16, yc + 4, vcol, esc(r$verdict))
    )
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 4b. Slide Graphic 2b (Tab 2): Real-World Shares & Non-Fitted Checks (0-100%) ----
build_shares_slide_svg <- function() {
  rows <- data.table(
    title = c(
      "2023-24 Medicaid unwinding: share uninsured",
      "2023-24 ACS age mix >400% poverty (ages 50-64)",
      "Child public-coverage crowd-out share"
    ),
    source_why = c(
      "REALITY (KFF unwinding survey): 43.4% became uninsured",
      "REALITY (ACS 2023-24 direct purchasers): 35.3% (+/-5 pp)",
      "Non-fitted literature check: 25% to 55% crowd-out band"
    ),
    # Unwinding and crowd-out from v0.2.1 runs; ACS age mix (36.2%) is the
    # v0.2.0 d34_acs_age_a1 check, not rerun for v0.2.1.
    val_P = c(rw_l[metric == "UN_all", value], 36.2,
              100 * t1_tbl[moment == "child_chip_crowdout", L]),
    obs_mid = c(43.4, 35.3, 40.0),
    obs_lo  = c(38.4, 30.3, 25.0),
    obs_hi  = c(48.4, 40.3, 55.0),
    verdict = c(
      "High (low ESI shift)",
      "Hit (0.9 pp; v0.2.0 run)",
      "Hit (inside band)"
    ),
    hit = c(FALSE, TRUE, TRUE)
  )

  w <- 920; row_h <- 58; top_m <- 38; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- 0; xmax <- 85
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(0, 80, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Additional real-world share checks: Medicaid unwinding, ACS age mix, and child crowd-out">', w, h))
  parts <- c(parts,
    '<circle cx="14" cy="14" r="6.5" fill="#0f5c66"/><text x="27" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.2.4)</text>',
    '<rect x="155" y="8" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="165" y1="6" x2="165" y2="22" stroke="#16191d" stroke-width="2"/><text x="183" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Observed share &amp; target band</text>'
  )
  for (tk in ticks) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 4, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%d%%</text>', x, h - bot_m + 18, tk)
    )
  }
  parts <- c(parts,
    sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Share (percent, 0%% to 80%%)</text>', sx(40), h - 6)
  )
  for (i in seq_len(nrow(rows))) {
    r <- rows[i]
    yc <- top_m + (i - 0.5) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s</text>', yc + 13, esc(r$source_why))
    )
    xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid); xP <- sx(r$val_P)
    parts <- c(parts,
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 9, max(3, xhi - xlo)),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%.1f%%</text>', xP, yc - 12, r$val_P)
    )
    vcol <- if (r$hit) "#0f5c66" else "#d55e00"
    parts <- c(parts,
      sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>', w - right_m + 14, yc + 4, vcol, esc(r$verdict))
    )
  }
  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 4. Slide Graphic 2 (Tab 2): Reality Checks (Fitted vs Real History) ----
build_reality_slide_svg <- function() {
  rows <- data.table(
    group = c("fit", "fit", "hist", "hist", "hist", "hist", "hist"),
    title = c(
      "Massachusetts CommCare ($39/mo price hike)",
      "ACA Marketplace ($120/yr price hike)",
      "2026 subsidy expiration: all individual market",
      "2026 subsidy expiration: Marketplace-only (Feb paid)",
      "2026 subsidy expiration: above 400% poverty cliff",
      "2018 silver loading: gross silver premium jump",
      "2018 silver loading: 250-400% poverty enrollment"
    ),
    source_why = c(
      "Academic study (Finkelstein et al.): -27% to -24% band",
      "Academic study (Tebaldi): -5.7% (+/-1 pp tolerance)",
      "REALITY (KFF June filings): -18.0% [band -22% to -10%]",
      "REALITY (KFF/ASPE Feb paid): -11.9% observed drop",
      "REALITY (Families USA OEP): -34.7% [band -55% to -35%]",
      "Mechanical reference: +11.4% [+/-3 pp; not a behavioral grade]",
      "REALITY (Drake et al.): +8% to +14% observed gain"
    ),
    val_P = c(
      t1_tbl[moment == "commcare_any_beta", L],
      t1_tbl[moment == "tebaldi_overall", L],
      b1_l[metric == "individual_market", value],
      b1_l[metric == "marketplace", value],
      b1_l[metric == "marketplace_gt400", value],
      b2_l[metric == "gross_silver_premium", value],
      b2_l[metric == "marketplace_250_400", value]
    ),
    obs_mid = c(-25.5, -5.68, -18.0, -11.9, -34.7, 11.4, 11.0),
    obs_lo  = c(-27.0, -6.68, -22.0, -14.9, -55.0, 8.4, 8.0),
    obs_hi  = c(-24.0, -4.68, -10.0,  -8.9, -35.0, 14.4, 14.0),
    verdict = c(
      "Fitted (inside band)",
      "Fitted (inside band)",
      sprintf("Overshoots by %.1f pp", b1_l[metric == "individual_market", reference - value]),
      "Overshoots (inertia)",
      sprintf("Close (%.1f pp shy)", b1_l[metric == "marketplace_gt400", value - reference]),
      "Nails pricing",
      sprintf("Overshoots ~%.1fx", b2_l[metric == "marketplace_250_400", value] / 11)
    ),
    hit = c(TRUE, TRUE, FALSE, FALSE, FALSE, TRUE, FALSE)
  )

  w <- 920; row_h <- 58; header_h <- 28; top_m <- 42; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + 2 * header_h + nrow(rows) * row_h + bot_m
  xmin <- -60; xmax <- 60
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(-60, 60, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Reality checks separating academic calibration studies from out-of-sample historical tests">', w, h))

  parts <- c(parts,
    '<circle cx="14" cy="15" r="6.5" fill="#0f5c66"/><text x="27" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.2.4)</text>',
    '<rect x="155" y="9" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="165" y1="7" x2="165" y2="23" stroke="#16191d" stroke-width="2"/><text x="183" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Observed real-world result &amp; acceptable hit band</text>'
  )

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
    banner_txt <- if (grp == "fit") {
      "A. SETTING THE DIALS (Published academic experiments used to calibrate PROMPT)"
    } else {
      "B. TESTING REAL HISTORY (What actually happened in 2018 & 2026; out-of-sample tests)"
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
      xP <- sx(r$val_P)
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', min(xlo, xhi), yc - 9, max(3, abs(xhi - xlo))),
        sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11),
        sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc)
      )
      xP_t <- if (abs(r$val_P + 5.0) < 1.5) xP - 14 else xP
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%+.1f%%</text>', xP_t, yc - 12, r$val_P)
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

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 4b. Slide Graphic 2b (Tab 2): Real-World Shares & Non-Fitted Checks (0-100%) ----
build_shares_slide_svg <- function() {
  rows <- data.table(
    title = c(
      "2023-24 Medicaid unwinding: share uninsured",
      "2023-24 ACS age mix >400% poverty (ages 50-64)",
      "Child public-coverage crowd-out share"
    ),
    source_why = c(
      "REALITY (KFF unwinding survey): 43.4% became uninsured",
      "REALITY (ACS 2023-24 direct purchasers): 35.3% (+/-5 pp)",
      "Non-fitted literature check: 25% to 55% crowd-out band"
    ),
    # Unwinding and crowd-out from v0.2.1 runs; ACS age mix (36.2%) is the
    # v0.2.0 d34_acs_age_a1 check, not rerun for v0.2.1.
    val_P = c(rw_l[metric == "UN_all", value], 36.2,
              100 * t1_tbl[moment == "child_chip_crowdout", L]),
    obs_mid = c(43.4, 35.3, 40.0),
    obs_lo  = c(38.4, 30.3, 25.0),
    obs_hi  = c(48.4, 40.3, 55.0),
    verdict = c(
      "High (low ESI shift)",
      "Hit (0.9 pp; v0.2.0 run)",
      "Hit (inside band)"
    ),
    hit = c(FALSE, TRUE, TRUE)
  )

  w <- 920; row_h <- 58; top_m <- 38; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- 0; xmax <- 85
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(0, 80, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Additional real-world share checks: Medicaid unwinding, ACS age mix, and child crowd-out">', w, h))
  parts <- c(parts,
    '<circle cx="14" cy="14" r="6.5" fill="#0f5c66"/><text x="27" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.2.4)</text>',
    '<rect x="155" y="8" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="165" y1="6" x2="165" y2="22" stroke="#16191d" stroke-width="2"/><text x="183" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Observed share &amp; target band</text>'
  )
  for (tk in ticks) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 4, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%d%%</text>', x, h - bot_m + 18, tk)
    )
  }
  parts <- c(parts,
    sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Share (percent, 0%% to 80%%)</text>', sx(40), h - 6)
  )
  for (i in seq_len(nrow(rows))) {
    r <- rows[i]
    yc <- top_m + (i - 0.5) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s</text>', yc + 13, esc(r$source_why))
    )
    xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid); xP <- sx(r$val_P)
    parts <- c(parts,
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 9, max(3, xhi - xlo)),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%.1f%%</text>', xP, yc - 12, r$val_P)
    )
    vcol <- if (r$hit) "#0f5c66" else "#d55e00"
    parts <- c(parts,
      sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>', w - right_m + 14, yc + 4, vcol, esc(r$verdict))
    )
  }
  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5. Slide Graphic 3 (Tab 2): Under the Hood on Enhanced Credits ----
build_eptc_anatomy_svg <- function() {
  w <- 920; h <- 260
  sL <- function(v) 120 + (v - (-8)) / (11 - (-8)) * (445 - 120)
  sR <- function(v) 615 + (v - (-10)) / (0 - (-10)) * (885 - 615)

  P_ins <- get_sc("eptc_perm", "d_insured_m")
  P_mkt <- get_sc("eptc_perm", "d_mkt_m")
  P_esi <- get_sc("eptc_perm", "d_esi_m")
  P_bp  <- get_sc("eptc_perm", "bench_pct")
  P_bt  <- get_sc("eptc_temp", "bench_pct")

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Coverage channels and benchmark premium feedback on enhanced ACA subsidies compared to CBO and Urban">', w, h))

  parts <- c(parts,
    '<rect x="0" y="6" width="12" height="10" fill="#16191d"/><text x="18" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">CBO</text>',
    '<rect x="70" y="6" width="12" height="10" fill="#e0a81e"/><text x="88" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Urban HIPSM</text>',
    '<rect x="192" y="6" width="12" height="10" fill="#0f5c66"/><text x="210" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT</text>'
  )

  parts <- c(parts,
    '<text x="0" y="42" font-family="Newsreader, Georgia, serif" font-size="15.5" font-weight="600" fill="#16191d">Permanent extension: coverage channels (M)</text>',
    '<text x="495" y="42" font-family="Newsreader, Georgia, serif" font-size="15.5" font-weight="600" fill="#16191d">Benchmark silver premium change (%)</text>'
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sL(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="54" x2="%.1f" y2="218" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="236" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%sM</text>', x, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-10, -8, -6, -4, -2, 0)) {
    x <- sR(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="54" x2="%.1f" y2="218" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="236" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%d%%</text>', x, tk)
    )
  }

  draw_bars <- function(y0, label, vals, cols, sx_fn, xzero, x_label, suffix) {
    out <- sprintf('<text x="%.1f" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', x_label, y0 + 20, label)
    for (k in seq_along(vals)) {
      v <- vals[k]
      if (!is.finite(v)) next
      yb <- y0 + (k - 1) * 14
      xv <- sx_fn(v)
      out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="11" fill="%s"/>', min(xzero, xv), yb, max(1.5, abs(xv - xzero)), cols[k]))
      tx <- if (v >= 0) xv + 5 else xv - 5
      anc <- if (v >= 0) "start" else "end"
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="%s">%+.1f%s</text>', tx, yb + 9.5, anc, if (cols[k] == "#e0a81e") "#8a6500" else cols[k], v, suffix))
    }
    out
  }

  cols3 <- c("#16191d", "#e0a81e", "#0f5c66")
  x0L <- sL(0); x0R <- sR(0)
  parts <- c(parts,
    draw_bars(62,  "Total Insured",     c(3.4,  4.9, P_ins), cols3, sL, x0L, 0, "M"),
    draw_bars(116, "ACA Marketplace",   c(6.9,  7.3, P_mkt), cols3, sL, x0L, 0, "M"),
    draw_bars(170, "Employer (ESI)",    c(-3.5, -3.2, P_esi), cols3, sL, x0L, 0, "M"),
    draw_bars(78,  "Permanent",         c(-7.6, -5.7, P_bp),  cols3, sR, x0R, 495, "%"),
    draw_bars(152, "Through 2028",      c(-9.0, NA_real_, P_bt), cols3, sR, x0R, 495, "%")
  )

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 4b. Slide Graphic 2b (Tab 2): Real-World Shares & Non-Fitted Checks (0-100%) ----
build_shares_slide_svg <- function() {
  rows <- data.table(
    title = c(
      "2023-24 Medicaid unwinding: share uninsured",
      "2023-24 ACS age mix >400% poverty (ages 50-64)",
      "Child public-coverage crowd-out share"
    ),
    source_why = c(
      "REALITY (KFF unwinding survey): 43.4% became uninsured",
      "REALITY (ACS 2023-24 direct purchasers): 35.3% (+/-5 pp)",
      "Non-fitted literature check: 25% to 55% crowd-out band"
    ),
    # Unwinding and crowd-out from v0.2.1 runs; ACS age mix (36.2%) is the
    # v0.2.0 d34_acs_age_a1 check, not rerun for v0.2.1.
    val_P = c(rw_l[metric == "UN_all", value], 36.2,
              100 * t1_tbl[moment == "child_chip_crowdout", L]),
    obs_mid = c(43.4, 35.3, 40.0),
    obs_lo  = c(38.4, 30.3, 25.0),
    obs_hi  = c(48.4, 40.3, 55.0),
    verdict = c(
      "High (low ESI shift)",
      "Hit (0.9 pp; v0.2.0 run)",
      "Hit (inside band)"
    ),
    hit = c(FALSE, TRUE, TRUE)
  )

  w <- 920; row_h <- 58; top_m <- 38; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- 0; xmax <- 85
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(0, 80, by = 20)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Additional real-world share checks: Medicaid unwinding, ACS age mix, and child crowd-out">', w, h))
  parts <- c(parts,
    '<circle cx="14" cy="14" r="6.5" fill="#0f5c66"/><text x="27" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.2.4)</text>',
    '<rect x="155" y="8" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="165" y1="6" x2="165" y2="22" stroke="#16191d" stroke-width="2"/><text x="183" y="18" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Observed share &amp; target band</text>'
  )
  for (tk in ticks) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m - 4, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%d%%</text>', x, h - bot_m + 18, tk)
    )
  }
  parts <- c(parts,
    sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Share (percent, 0%% to 80%%)</text>', sx(40), h - 6)
  )
  for (i in seq_len(nrow(rows))) {
    r <- rows[i]
    yc <- top_m + (i - 0.5) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    }
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s</text>', yc + 13, esc(r$source_why))
    )
    xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid); xP <- sx(r$val_P)
    parts <- c(parts,
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 9, max(3, xhi - xlo)),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%.1f%%</text>', xP, yc - 12, r$val_P)
    )
    vcol <- if (r$hit) "#0f5c66" else "#d55e00"
    parts <- c(parts,
      sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>', w - right_m + 14, yc + 4, vcol, esc(r$verdict))
    )
  }
  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5b. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c(
    "Permanent ACA Enhanced Credits",
    "3-Year ACA Enhanced Credits (2028)",
    "P.L. 119-21 Work Rules & 6-Mo Checks",
    "Public Option (ACA Marketplace)",
    "Medicare Buy-In (Age 55+)"
  )
  whys <- c(
    "Net +$50.0B: big PTC surge (+$67.4B) partly offset by -$19.1B ESI tax gain",
    "Net +$46.3B: smaller ESI drop (-3.8M) means higher insured (+3.9M) than permanent",
    "Net -$57.0B: Medicaid cuts (-$57.1B); credit bar keeps losers uninsured (+5.3M)",
    "Net -$33.9B: -18% silver drop shrinks PTC (-$16.8B) + large ESI tax gain (-$15.8B)",
    "Net n/a (offers on): 2.94M enroll at $10,030/yr; PTC +$9.5B, ESI offset not yet built"
  )
  dt <- data.table(
    pid = pids, title = titles, why = whys,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    mkt = vapply(pids, function(p) get_sc(p, "d_mkt_m"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "d_esi_m"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "d_mcd_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1))
  )

  w <- 920; row_h <- 88; top_m <- 52; bot_m <- 38; left_m <- 235; mid_r <- 630; right_l <- 660
  h <- top_m + nrow(dt) * row_h + bot_m
  # Coverage axis: -8M to +11M
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
  # Cost axis: -$65B to +$60B (leave 60px right margin for +$50.0B label)
  sc <- function(v) right_l + (v - (-65)) / (60 - (-65)) * (w - 60 - right_l)
  xc0 <- sc(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype A: Who gets covered and 1-year net federal cost across five health proposals">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="11" height="10" fill="#0f5c66"/><text x="16" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Total Insured</text>',
    '<rect x="108" y="6" width="11" height="10" fill="#2f7eb2"/><text x="124" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Marketplace</text>',
    '<rect x="208" y="6" width="11" height="10" fill="#d55e00"/><text x="224" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Employer (ESI)</text>',
    '<rect x="322" y="6" width="11" height="10" fill="#7c4d8b"/><text x="338" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#16191d">Medicaid</text>',
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">COVERAGE CHANNELS (MILLIONS)</text>', (left_m + mid_r)/2),
    sprintf('<text x="%.1f" y="38" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#4e5c5e">1-YR NET COST ($B)</text>', (right_l + w - 60)/2)
  )

  for (tk in c(-8, -4, 0, 4, 8)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', x, h - bot_m + 16, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sc(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, h - bot_m + 16, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }

  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- top_m + (i - 1) * row_h
    if (i > 1) {
      parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    }
    # Left title + plain-English why underneath
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    # 4 coverage bars
    bars <- list(
      list(v = r$ins, col = "#0f5c66", dy = 10),
      list(v = r$mkt, col = "#2f7eb2", dy = 23),
      list(v = r$esi, col = "#d55e00", dy = 36),
      list(v = r$mcd, col = "#7c4d8b", dy = 49)
    )
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4
        anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    # Cost bar (handle NA net cost cleanly, e.g. MBI with offers on)
    if (is.finite(r$net)) {
      xc <- sc(r$net)
      ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
                if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
      )
    } else {
      parts <- c(parts,
        sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">n/a (PTC +$9.5B)</text>', xc0 + 6, y0 + 38)
      )
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 5c. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
build_proposals_protoB_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  lbls <- c("Perm. ePTC", "3-Yr ePTC", "P.L. 119-21", "Public Option", "Buy-In 55+")
  dt <- data.table(
    pid = pids, lbl = lbls,
    ins = vapply(pids, function(p) get_sc(p, "d_insured_m"), numeric(1)),
    net = vapply(pids, function(p) get_sc(p, "net_fed_1yr_b"), numeric(1)),
    ptc = vapply(pids, function(p) get_sc(p, "ptc_gross_b"), numeric(1)),
    mcd = vapply(pids, function(p) get_sc(p, "mcd_fed_b"), numeric(1)),
    esi = vapply(pids, function(p) get_sc(p, "esi_excl_b"), numeric(1))
  )

  w <- 920; h <- 310
  # Left scatter: x = net cost (-70 to +65), y = d_insured (-6.5 to +5.5)
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
  # Right ledger driver bars: x = -65 to +75
  sr <- function(v) 585 + (v - (-65)) / (75 - (-65)) * (895 - 585)
  xr0 <- sr(0)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Prototype B: Cost versus coverage scatter and federal budget drivers across five proposals">', w, h))
  parts <- c(parts,
    '<text x="0" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Coverage gained vs. 1-year federal cost</text>',
    '<text x="485" y="20" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Where the federal dollars come from ($B)</text>',
    '<rect x="485" y="29" width="11" height="9" fill="#2f7eb2"/><text x="500" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">PTC credits</text>',
    '<rect x="572" y="29" width="11" height="9" fill="#7c4d8b"/><text x="587" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">Medicaid</text>',
    '<rect x="652" y="29" width="11" height="9" fill="#e0a81e"/><text x="667" y="37" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#16191d">ESI tax offset</text>'
  )

  # Scatter axes & quadrants
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (tk in c(-6, -4, -2, 0, 2, 4)) {
    y <- sy(tk)
    parts <- c(parts,
      sprintf('<line x1="65" y1="%.1f" x2="430" y2="%.1f" stroke="%s" stroke-width="%s"/>', y, y, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="58" y="%.1f" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%sM</text>', y + 4, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts,
    '<text x="247" y="296" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">1-Year Net Federal Cost (deficit-increasing right)</text>',
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $ </text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )

  # Plot scatter dots with clean manual label offsets (zero collision with quadrant labels)
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = 3, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }

  # Right panel grid + 3 bars per policy (PTC, MCD, ESI offset)
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]
    y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }

  parts <- c(parts, '</svg>')
  paste(parts, collapse = "\n")
}

# ---- 6. Build Expert Tables (Tabs 5 & 6) ----
reality_table_rows <- paste(c(
  sprintf('<tr><td>CommCare $39/mo premium shock</td><td>Fitted</td><td class="num teal">%s</td><td class="num">-27%% to -24%%</td><td>Sits at lower edge of experimental band</td></tr>',
          fmt_plain(t1_tbl[moment == "commcare_any_beta", L], 1, TRUE, "%")),
  sprintf('<tr><td>Tebaldi $120/yr premium shock</td><td>Fitted (pooled); 5 age bins miss SEs</td><td class="num teal">%s</td><td class="num">-5.7%% (+/-1 pp)</td><td>Pooled inside tolerance; all 5 age bins miss outside paper SEs (gradient %s pp, too flat)</td></tr>',
          fmt_plain(t1_tbl[moment == "tebaldi_overall", L], 1, TRUE, "%"),
          fmt_plain(t1_tbl[moment == "tebaldi_age_gradient", L], 1, TRUE)),
  sprintf('<tr><td>Employer offer elasticity (0-49 / 50-499 / 500+)</td><td>Fitted</td><td class="num teal">%.2f / %.2f / %.2f</td><td class="num">AFG bands</td><td>All three firm-size bins inside AFG bands</td></tr>',
          t1_tbl[moment == "offer_0_49", L], t1_tbl[moment == "offer_50_499", L], t1_tbl[moment == "offer_500_plus", L]),
  sprintf('<tr class="highlight"><td>2025-26 expiration: individual market (MKT+OFF)</td><td>Out-of-sample backcast</td><td class="num amber">%s</td><td class="num">-18.0%% (KFF Jun)</td><td>Overshoots year-one attrition by %.1f pp (no auto-renewal inertia)</td></tr>',
          fmt_plain(b1_l[metric == "individual_market", value], 1, TRUE, "%"),
          b1_l[metric == "individual_market", reference - value]),
  sprintf('<tr><td>2025-26 expiration: Marketplace &gt;400%% FPL</td><td>Out-of-sample backcast</td><td class="num amber">%s</td><td class="num">-34.7%% (FUSA OEP)</td><td>Close overall, but exits spread across 150-300%% FPL instead of concentrating at the cliff</td></tr>',
          fmt_plain(b1_l[metric == "marketplace_gt400", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: gross silver premium</td><td>Mechanical check</td><td class="num teal">%s</td><td class="num">+11.4%% (+/-3 pp)</td><td>Matches mechanical silver-load repricing</td></tr>',
          fmt_plain(b2_l[metric == "gross_silver_premium", value], 1, TRUE, "%")),
  sprintf('<tr><td>2018 silver loading: Marketplace 250-400%% FPL</td><td>Out-of-sample backcast</td><td class="num amber">%s</td><td class="num">+8%% to +14%%</td><td>Overshoots Drake et al.; bronze share falls instead of rising</td></tr>',
          fmt_plain(b2_l[metric == "marketplace_250_400", value], 1, TRUE, "%"))
), collapse = "\n")

f27_table_rows <- paste(c(
  sprintf('<tr><td>US Marketplace enrollment (2027)</td><td class="num teal">%.2fM</td><td>CMS Early 2027 effectuation snapshot</td></tr>',
          f27_l[metric == "MKT", forecast]),
  sprintf('<tr><td>US Individual market, MKT + OFF (2027)</td><td class="num teal">%.2fM</td><td>KFF June 2027 insurer-filing analysis</td></tr>',
          f27_l[metric == "MKT_plus_OFF", forecast]),
  sprintf('<tr><td>Iowa Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "IA", change_pct]),
  sprintf('<tr><td>Montana Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "MT", change_pct]),
  sprintf('<tr><td>Nebraska Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "NE", change_pct])
), collapse = "\n")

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
  r <- scores[policy_id == pid][1]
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
  # A policy with no outside score has no benchmark row: name it on the PROMPT row and say it is ungraded.
  no_bench <- nrow(b_rows) == 0
  out <- c(out, sprintf(
    '<tr class="group-end"><td>%s</td><td><strong>PROMPT (v0.2.4)</strong></td><td class="num teal">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
    if (no_bench) sprintf('<strong>%s</strong><div class="sub">No outside score; not graded</div>', esc(policy_short[[pid]])) else "",
    fmt_plain(r$d_insured_m, 2, TRUE), fmt_plain(r$d_mkt_m, 2, TRUE),
    fmt_plain(r$d_esi_m, 2, TRUE), fmt_plain(r$d_mcd_m, 2, TRUE),
    fmt_plain(r$d_mcd_any_m, 2, TRUE),
    fmt_plain(r$bench_pct, 1, TRUE, "%"), fmt_dollar(r$net_fed_1yr_b)
  ))
  out
})), collapse = "\n")

ledger_rows_html <- paste(unlist(lapply(policy_order, function(pid) {
  sub_P <- ledger[policy_id == pid]
  vapply(seq_len(nrow(sub_P)), function(k) {
    ln <- sub_P$line[k]
    val <- sub_P$change_B[k]
    in_n <- isTRUE(sub_P$in_net[k])
    is_tot <- grepl("^Net federal cost", ln, ignore.case = TRUE)
    cls <- if (is_tot) "highlight" else ""
    in_lbl <- if (is_tot) "Total" else if (in_n) "Yes" else "Memo / sub-line"
    sprintf('<tr class="%s" data-policy="%s"><td>%s</td><td>%s</td><td class="num">%s</td></tr>',
            cls, esc(pid), esc(ln), in_lbl, fmt_dollar(val))
  }, character(1))
})), collapse = "\n")

# ---- 7. Assemble standalone 6-tab HTML ----
html <- paste0('<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT v0.2.4: What We Built, What We Tested, and How Close We Got</title>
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
.tab-btn:hover { color: var(--ink); }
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
main { padding: 28px 24px 0; }
.tab-panel { display: block; }
.js .tab-panel { display: none; }
.js .tab-panel.active { display: block; }
.prose { max-width: 680px; margin: 0 auto; }
.wide { max-width: 940px; margin: 30px auto; }
h2 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 25px;
  line-height: 1.24;
  margin: 38px 0 12px;
  color: var(--ink);
}
.prose > h2:first-child { margin-top: 8px; }
h3 {
  font-family: "Newsreader", Georgia, serif;
  font-weight: 600;
  font-size: 19px;
  line-height: 1.3;
  margin: 28px 0 8px;
  color: var(--ink);
}
p { margin: 0 0 16px; }
ul, ol { margin: 0 0 18px; padding-left: 22px; }
li { margin-bottom: 8px; }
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
.callout.warn { border-left-color: var(--amber); }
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
.table-wrap { overflow-x: auto; }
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
thead th.num, tbody td.num { text-align: right; white-space: nowrap; }
tbody td {
  padding: 8px 10px;
  border-bottom: 1px solid #eef3f3;
  vertical-align: top;
}
tbody tr.highlight, tbody tr.bench-row { background: var(--wash); }
tbody tr.group-end td { border-bottom: 1.5px solid var(--rule); }
td .sub { font-size: 11.5px; color: var(--muted); margin-top: 2px; }
.controls {
  display: flex;
  flex-wrap: wrap;
  gap: 14px;
  align-items: center;
  margin: 0 0 14px;
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 13.5px;
}
.controls label { color: var(--muted); font-weight: 500; }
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
  <h1>PROMPT v0.2.4: Can an Open Health Insurance Model Match Reality and CBO?</h1>
  <p class="dek">A seven-tab evaluation of our health-coverage microsimulation prototype, written at three levels of detail: overview and visual proposals, plain-English walkthrough, and AI-ready technical validation.</p>
  <p class="byline">Updated ', format(Sys.Date(), "%B %d, %Y"), ' | PROMPT v0.2.4 (literature-calibrated steady-state model; main branch) | Generated from live CSVs in results/</p>
</header>

<nav class="tab-bar-wrap" aria-label="Report sections">
  <div class="tab-bar" role="tablist">
    <button class="tab-btn" role="tab" aria-selected="true"  aria-controls="tab-goal"       id="btn-goal"       data-tab="tab-goal">1. What We Set Out to Do</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-found"      id="btn-found"      data-tab="tab-found">2. What We Found</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-proposals"  id="btn-proposals"  data-tab="tab-proposals">3. Five Proposals: Coverage &amp; Cost</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-real"   id="btn-gen-real"   data-tab="tab-gen-real">4. Plain English: Reality Tests</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-pol"    id="btn-gen-pol"    data-tab="tab-gen-pol">5. Plain English: Policies vs. CBO</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-val"    id="btn-exp-val"    data-tab="tab-exp-val">6. Expert: Validation Scorecard</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-pol"    id="btn-exp-pol"    data-tab="tab-exp-pol">7. Expert: AI Code &amp; Miss Map</button>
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
    <figcaption>Rule of the road: once Step 1 locks the behavioral dials to published health-economics studies, Steps 2, 3, and 4 run with zero retuning. If PROMPT misses reality or CBO, we diagnose the mechanism instead of fudging a parameter.</figcaption>
  </figure>

  <div class="prose">
    <h2>A steady-state model, tested honestly</h2>
    <p>PROMPT is calibrated once to standard health-economics experiments (the Massachusetts CommCare premium shock, Tebaldi&#39;s ACA Marketplace price response, and Abraham-Feldman-Graven employer-offer elasticities) and then locked. That makes it a <strong>steady-state</strong> model: it captures how households and firms adjust once people have fully responded to new prices, not the short-run auto-renewal inertia seen in year one of a sudden shock.</p>
    <p><button class="jump-link" data-jump="tab-found">Go to Tab 2: What We Found</button> for the slide-ready charts and the blunt verdict.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 2: WHAT WE FOUND                                                    -->
<!-- ======================================================================= -->
<section id="tab-found" class="tab-panel" role="tabpanel" aria-labelledby="btn-found">
  <div class="prose">
    <h2>The honest bottom line</h2>
    <p>PROMPT v0.2.4 is already doing real economic work. No behavioral parameter is fit to a CBO score (base-file population reweighting, Marketplace level, Medicaid target 74.4M, and P.L. 119-21 administrative inputs remain CBO-derived). Medicare Buy-In at age 55+ passes its one preregistered grade, take-up (<code>2.94M</code> against a <code>1.5M</code> to <code>5.0M</code> band), but it draws mostly from job-based coverage and costs far more than Urban finds. On permanent and temporary ACA enhanced subsidies, net insured (<code>+3.16M</code> vs. <code>+3.4M</code>; <code>+3.88M</code> vs. <code>+4.0M</code>) is close to CBO, but that headline masks offsetting ~2x misses in Marketplace and ESI.</p>
    <p>Four clear structural misses show up across reality checks and policy comparisons: (1) employers drop job-based insurance roughly twice as much as CBO and Urban expect (inflating Marketplace enrollment and net federal cost to $50.0B vs. CBO&#39;s $35.0B 10-yr nominal avg), (2) all five Tebaldi age-bin elasticities miss outside the paper&#39;s SEs (age gradient too flat), (3) steady-state elasticities overshoot year-one attrition in real-world shocks like 2026, and (4) Marketplace benchmark premiums fall less than CBO expects.</p>
    <p class="callout"><strong>What changed in v0.2.1.</strong> v0.2.1 removes the two parameters that traced to fits to CBO scores. The temporary-extension employer response multiplier was 0.4, inherited from offer slopes fit to CBO S. 3385 and CBO 60437. It is now a firm-size vector (0.411, 0.371, 0.338, 0.309) = 1 &minus; exp(&minus;(r + &delta;<sub>s</sub>)T), with r = 0.122 (Poterba and Summers), &delta;<sub>s</sub> the Census BDS firm death rate by size, and T = 3. The uninsured unpaid-debt cost share &theta; was 0.025, a rounded CBO-fitted value. It is now 0. &theta; = 0 is the preregistered fallback, not a data-preferred value: CommCare and pooled Tebaldi cannot pin &theta;: the sum of squared z is 0.54 at &theta; = 0, 0.07 at &theta; = 0.25 (&beta; 82.2) and 1.37 at &theta; = 1 (a loose fit measure, not a formal test), and at &theta; = 1 no &beta; reaches the CommCare band. The moments mildly prefer &theta; near 0.25 but cannot exclude 0. &theta; = 0.25 would also raise the base claims ratio to 1.25, against CMS&#39;s 0.87 on PROMPT&#39;s basis. &beta; was refit to 58.50 (was 58.09). Headlines move little: permanent enhanced credits go from +3.21M to +3.16M insured and from +$49.7B to +$50.0B net federal cost; the temporary extension goes from +3.91M to +3.88M and from +$45.3B to +$46.3B. A bridge run shows the multiplier swap alone is nearly neutral (temporary extension: offers lost &minus;0.10M, net cost +$0.01B), so &theta; = 0 drives the rest. Calibration A (&beta; = 25.01, &theta; = 0.025) is retired. Some CBO-derived inputs remain, none of them a fit: base-file population reweighting, the Marketplace level and Medicaid target (74.4M), and the P.L. 119-21 churn (10%), procedural share (70%) and procedural ratio (1) from CBO 61837.</p>
    <p><strong>Temporary extension: how much the employer multiplier matters.</strong> Enhanced credits through 2028 under v0.2.1 L, changing only the employer-offer multiplier (<code>results/scorecard_v02/eptc_temp_sensitivities_v021.csv</code>):</p>
    <table class="data-table">
      <thead><tr><th>Multiplier (firm size &lt;25, 25-99, 100-999, 1000+)</th><th>Insured</th><th>ESI</th><th>Offers lost</th><th>1-yr net federal</th></tr></thead>
      <tbody>
        <tr><td><strong>Headline, T = 3</strong> (0.411, 0.371, 0.338, 0.309)</td><td>+3.88M</td><td>-3.81M</td><td>1.98M</td><td>+$46.3B</td></tr>
        <tr><td>T = 2 (0.298, 0.266, 0.240, 0.219)</td><td>+4.00M</td><td>-3.11M</td><td>1.46M</td><td>+$45.3B</td></tr>
        <tr><td>Discount rate only (0.306)</td><td>+3.96M</td><td>-3.30M</td><td>1.62M</td><td>+$45.5B</td></tr>
        <tr><td>Firm-weighted death rates (0.460, 0.375, 0.344, 0.314)</td><td>+3.85M</td><td>-4.01M</td><td>2.12M</td><td>+$46.6B</td></tr>
        <tr><td>m = 1 (reproduces the permanent row exactly)</td><td>+3.16M</td><td>-7.34M</td><td>4.79M</td><td>+$50.0B</td></tr>
        <tr><td>Offers frozen (diagnostic)</td><td>+4.31M</td><td>-0.97M</td><td>0</td><td>+$41.9B</td></tr>
      </tbody>
    </table>
    <p>Reasonable multipliers keep the ESI loss between -3.1M and -4.0M, against CBO&#39;s -2.1M in 2028. The temporary row inherits the permanent offer slope (about 2x CBO), so it is not an independent test of temporariness.</p>
  </div>

  <figure class="wide">
    <div class="fig-title">How close is PROMPT to CBO, Urban, and RAND across five major health policies?</div>
    <div class="fig-sub">Change in insured people under age 65 (millions); top three rows compare against official CBO scores, bottom two against published Urban and RAND studies</div>
    ', build_policy_slide_svg(), '
    <figcaption>Sources: CBO letters 60437, 61734, S. 3385, and 61837 (matched to secs. 71119 + 71107); Urban HIPSM (Buettgens et al., Sep 2025; Blumberg et al., 2020/2022; Garrett, Feb 2021); RAND COMPARE (Liu et al., RR-3153, 2020; Eibner et al., RR-4246, 2019). MediKids has no published outside score and is reported separately on Tabs 5 and 7. *The P.L. 119-21 row is not held out: it uses CBO 61837 administrative-loss inputs.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Reality checks: setting the dials vs. testing against what actually happened</div>
    <div class="fig-sub">Top panel shows the academic experiments used to calibrate PROMPT; bottom panel shows real-world history (out-of-sample tests)</div>
    ', build_reality_slide_svg(), '
    <figcaption>Sources: Finkelstein, Hendren, and Shepard (CommCare); Tebaldi (ACA Marketplace); KFF June 2025 to June 2026 insurer filings and Feb matched effectuation; Families USA OEP; CMS filings; Drake et al. (2018 silver loading). Shaded boxes mark published confidence intervals or acceptable hit bands around observed real-world outcomes.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Additional out-of-sample reality checks: shares &amp; cross-section benchmarks</div>
    <div class="fig-sub">Percent shares (0% to 80% scale) tested without refitting; also checked (not shown on this scale): 2023 Family Glitch insured close (+0.33M vs. CBO 58313 +0.4M 2023-32 avg), composition missed (nongroup +0.37M vs. +0.9M, ESI -0.09M vs. -0.6M; PROMPT is 2023 only), and Cutler worker ESI take-up (-0.084 vs. -0.10 to -0.03)</div>
    ', build_shares_slide_svg(), '
    <figcaption>Sources: KFF Medicaid unwinding survey (43.4% uninsured, 30.2% ESI, 15.1% Marketplace vs. PROMPT 70.4%, 3.8%, 23.9%); ACS 2023-24 direct purchasers above 400% FPL (PROMPT value from the v0.2.0 check, not rerun for v0.2.1); standard child public-coverage crowd-out literature (25% to 55%).</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Under the hood on enhanced ACA subsidies: why total insured matches while employers and premiums miss</div>
    <div class="fig-sub">Left: coverage shifts on permanent extension (millions). Right: gross benchmark silver premium decline (%) on permanent and temporary extensions.</div>
    ', build_eptc_anatomy_svg(), '
    <figcaption>Reading the left panel: PROMPT matches CBO on total newly insured (+3.2M vs +3.4M), but gets there with roughly twice the drop in job-based coverage (-7.3M vs -3.5M) and a larger Marketplace surge (+9.9M vs +6.9M). Reading the right panel: benchmark premiums fall 3.8% to 4.6%, closer to Urban (-5.7%) than to CBO (-7.6% to -9.0%).</figcaption>
  </figure>

  <div class="two-col">
    <div class="callout">
      <strong>Where the prototype aligns (and what is by construction)</strong>
      <ul>
        <li><strong>Medicare Buy-In (55+, preregistered <code>ma_integrated</code>, offers on):</strong> Take-up of 2.94M is inside the preregistered 1.5M to 5.0M band for ages 55-64 (graded after an exploratory pass was seen, as the Dec 12 addendum discloses). Net insured (+0.54M) and the ACA spillover (+2.3% benchmark, -0.065M under 55) are reported, not graded, beside Urban&#39;s +0.07M and RAND&#39;s ~1M from uninsured (both ages 50-64).</li>
        <li><strong>ACA enhanced subsidies (net insured only, with offsetting misses):</strong> PROMPT gets +3.16M permanent vs. CBO&#39;s +3.4M and +3.88M temporary vs. +4.0M, but the permanent headline nets out ~2x offsetting misses in Marketplace (+9.86M vs. +6.9M) and ESI (-7.34M vs. -3.5M).</li>
        <li><strong>Not held out or by construction:</strong> P.L. 119-21 (-5.27M vs. CBO -6.0M, uses CBO 61837 administrative inputs), temp &gt; perm insured (follows from the 0.31-0.41 temporary-offer multiplier), AFG offer elasticities (3 slopes fit to 3 targets), and mechanical silver-load pricing (+10.8% vs. +11.4% mechanical reference).</li>
      </ul>
    </div>
    <div class="callout warn">
      <strong>Where the prototype misses</strong>
      <ul>
        <li><strong>Employer drop-off (~2x too large) &amp; federal cost:</strong> Permanent ePTC ESI falls -7.34M (vs. -3.2M Urban / -3.5M CBO), pushing net federal cost to $50.0B (vs. CBO $35.0B 10-yr nominal avg; $46.3B vs. $27.6B temporary). Public option ESI falls -6.53M.</li>
        <li><strong>Medicare Buy-In composition &amp; cost:</strong> PROMPT draws more buy-in enrollees from ESI (-1.57M, 1.17M offers lost) than from the Marketplace (-0.85M); Urban draws 1.9M of its 2.1M from the Marketplace. PTC plus Medicaid rise +$9.8B before the ESI tax-exclusion offset (not yet computed; it would lower the total somewhat), against Urban&#39;s +$95M net federal change.</li>
        <li><strong>Tebaldi age gradient (too flat):</strong> All five age bins miss outside the paper&#39;s SEs (ages 26-31: -5.82% vs. -7.43%, SE 0.20; ages 62-64: -3.83% vs. -3.14%, SE 0.08). Older adults are too price-elastic, which bears on the 55+ buy-in.</li>
        <li><strong>2023 Family Glitch composition:</strong> Insured is close (+0.33M vs. CBO 58313 +0.4M 2023-32 avg), but nongroup (+0.37M vs. +0.9M) and ESI (-0.09M vs. -0.6M) miss.</li>
        <li><strong>2026 year-one inertia &amp; 2018 silver loading:</strong> 2026 individual-market drop overshoots (-26.2% vs. -18.0%); 2018 silver-loading 250-400% FPL entry overshoots (+49.8% vs. +8% to +14%).</li>
        <li><strong>2018 Arkansas work requirements:</strong> PROMPT cuts 75.9% of targeted adults aged 30-49 (51.0% under CPS annual-work-pattern sensitivity) vs. Sommers et al. (~25%; source not yet filed in <code>references/</code>).</li>
      </ul>
    </div>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 3: FIVE PROPOSALS - COVERAGE & COST VISUAL PROTOTYPES               -->
<!-- ======================================================================= -->
<section id="tab-proposals" class="tab-panel" role="tabpanel" aria-labelledby="btn-proposals">
  <div class="prose">
    <h2>Five health proposals: who gets covered, what it costs, and why</h2>
    <p>Below are two different visual prototypes showing the same five policy proposals scored by PROMPT. <strong>Prototype A</strong> pairs each proposal&#39;s coverage channels (total insured, Marketplace, employer, Medicaid) directly beside its one-year federal cost and a one-line explanation. <strong>Prototype B</strong> maps cost against coverage on a four-quadrant scatter plot beside a breakdown of where the federal dollars actually come from.</p>
  </div>

  <figure class="wide">
    <div class="fig-title">Prototype A: Coverage shifts and 1-year net federal cost side by side</div>
    <div class="fig-sub">Millions of under-65 people by coverage channel (left) and 1-year net federal cost in 2026 dollars (right), with plain-English mechanism notes</div>
    ', build_proposals_protoA_svg(), '
    <figcaption>Source: PROMPT v0.2.4 locked calibration (results/scorecard_v02/policy_scores.csv). Positive federal cost increases the deficit; negative cost reduces it.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Prototype B: Coverage-vs-cost map and federal budget drivers</div>
    <div class="fig-sub">Left: each proposal plotted by 1-year net federal cost ($B) and net change in insured people (M). Right: gross PTC, Medicaid, and ESI tax-exclusion revenue components ($B).</div>
    ', build_proposals_protoB_svg(), '
    <figcaption>Reading the right panel: on permanent enhanced credits, gross tax credits rise +$67.4B, but -$19.1B in extra income/payroll taxes from shrinking employer coverage pulls net federal cost down to +$50.0B. On the public option, lower silver premiums cut PTC outlays (-$16.8B) while employer exits add -$15.8B in tax revenue, yielding -$33.9B net savings.</figcaption>
  </figure>
</section>

<!-- ======================================================================= -->
<!-- TAB 4: PLAIN ENGLISH - HOW IT WORKS & REALITY TESTS                     -->
<!-- ======================================================================= -->
<section id="tab-gen-real" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-real">
  <div class="prose">
    <h2>How a health-insurance simulator actually works</h2>
    <p>Strip away the math and a microsimulation model is a giant digital replica of the under-65 US population. We start with the Census Bureau&#39;s annual household survey, run every person through real federal tax and Medicaid eligibility rules, attach actual 2026 insurance plan prices from every state, and assign workers to synthetic employers built from federal business surveys.</p>
    <p>When a policy changes (say, Congress lets enhanced Affordable Care Act subsidies expire), four things happen in sequence:</p>
    <ol>
      <li><strong>Households re-shop.</strong> Every single adult and every family looks at the plans available to them (job coverage, Medicaid, Marketplace bronze/silver/gold plans, or going uninsured) and weighs the monthly premium against expected medical bills and financial risk.</li>
      <li><strong>Insurers reprice.</strong> If healthier people drop out of the Marketplace, the remaining pool is sicker and more expensive to cover. The model loops Marketplace premiums to hold the base-year claims-to-premium ratio fixed (&phi; = R(&phi;)/R<sub>0</sub>; modeled base ratio 1.017 vs. CMS 0.842, or 0.870 on PROMPT&#39;s basis with net reinsurance; the gap is a known claims-level miss).</li>
      <li><strong>Employers react.</strong> Firms look at how much their workers value job-based insurance compared to the outside options. When Marketplace plans get much cheaper, some small and mid-sized employers decide to stop offering health benefits altogether.</li>
      <li><strong>The federal ledger closes.</strong> The model tallies every federal dollar: tax-credit spending, Medicaid payments, and the extra income and payroll taxes collected when fewer workers get tax-free job insurance.</li>
    </ol>

    <h2>The 2026 subsidy expiration test</h2>
    <p>To know how strongly people react to a $100 price hike, economists rely on clean natural experiments from the past, like Massachusetts&#39;s pre-ACA exchange (CommCare) and California&#39;s Marketplace. We calibrated PROMPT to reproduce those studies.</p>
    <p>Then we asked PROMPT to replay what actually happened in 2026 when enhanced ACA subsidies expired. Real-world insurer filings compiled by KFF show the individual market shrank by <strong>18%</strong> from June 2025 to June 2026. PROMPT predicted a <strong>26.2%</strong> drop. Even more telling, real-world dropouts clustered sharply right above 400% of the poverty line (where people hit a sudden subsidy cliff, falling 34.7%), whereas PROMPT predicted 30.0% above the cliff and far too many dropouts among lower-income households at 150% to 300% of poverty who mostly stayed enrolled in reality.</p>
    <p>Why? Real people have strong year-one inertia: many enrollees auto-renewed into 2026 plans and absorbed higher bills instead of immediately dropping coverage. Academic elasticities capture steady-state behavior after people fully adjust, whereas PROMPT currently has no switching cost or auto-renewal friction. That gap is our clearest real-world finding and the main item to build into a future version.</p>

    <h2>The 2018 silver-loading test</h2>
    <p>We also replayed 2018, when the federal government stopped directly reimbursing insurers for low-income cost-sharing reductions. Insurers responded by loading that cost entirely onto silver-plan premiums ("silver loading"). Because ACA tax credits are tied to the price of silver plans, bigger silver premiums automatically created bigger tax credits, making bronze and gold plans dramatically cheaper.</p>
    <p>PROMPT nailed the mechanical pricing side: gross silver premiums jumped <strong>+10.8%</strong>, right on the real-world <strong>+11.4%</strong> benchmark. On household behavior, however, it overshot enrollment gains at 250% to 400% of poverty (+49.8% vs. the +8% to +14% seen in real data) and shifted people into gold plans instead of zero-dollar bronze plans.</p>

    <h2>Five blind bets locked for 2027</h2>
    <p>Historical backcasts are useful, but the cleanest test of any model is a prediction made before the data exist. We froze five 2027 forecasts on Dec 11, 2026 (pre-D89 build <code>f410b32</code>): national Marketplace enrollment (<strong>14.53M</strong>), total individual-market enrollment (<strong>17.73M</strong>), and adult Medicaid losses in three early-implementing work-requirement states (<strong>-40.2%</strong> in Iowa, <strong>-35.1%</strong> in Montana, and <strong>-34.1%</strong> in Nebraska). We keep those preregistered numbers frozen and graded as made. The v0.2.1 build&#39;s re-forecast, which is not graded (<code>prospective_2027_v021_ungraded.csv</code>), gives 14.58M, 17.83M, -40.7%, -33.5%, and -33.6%.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 4: PLAIN ENGLISH - POLICIES VS CBO                                  -->
<!-- ======================================================================= -->
<section id="tab-gen-pol" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-pol">
  <div class="prose">
    <h2>Six major health bills, scored without peeking</h2>
    <p>With PROMPT locked to the academic literature, we ran six major health policy proposals and put the results next to official CBO scores, Urban Institute estimates, and outside study ranges. Here is what each policy does, how close we got, and why.</p>

    <h3>1. Extending enhanced ACA subsidies permanently</h3>
    <p><strong>The policy:</strong> Permanently keep the larger ACA tax credits and remove the 400% poverty subsidy cliff. <strong>CBO</strong> estimates +3.4M newly insured people, +6.9M in the Marketplace, and -3.5M in job coverage (Urban HIPSM estimates +4.9M insured and -3.2M job coverage).</p>
    <p><strong>What PROMPT gets:</strong> PROMPT lands close to CBO for total newly insured (<strong>+3.16M</strong> vs. +3.4M). Underneath the hood, however, our employer model drops too many job plans (-7.34M, roughly double CBO and Urban), which swells Marketplace enrollment (+9.86M) and pushes one-year federal cost ($50.0B in 2026 dollars) above CBO&#39;s 10-year annual average ($35.0B).</p>

    <h3>2. Extending enhanced ACA subsidies for 3 years (through 2028)</h3>
    <p><strong>The policy:</strong> Same bigger subsidies, but temporary through 2028 (Senate bill S. 3385). Because employers rarely cancel health benefits for a temporary law, CBO actually projects <em>more</em> newly insured people in 2028 (<strong>+4.0M</strong>) than under a permanent extension (+3.4M), with a smaller job-coverage drop (-2.1M).</p>
    <p><strong>What PROMPT gets:</strong> PROMPT reproduces that exact counterintuitive pattern, landing at <strong>+3.88M</strong> newly insured (0.12M below CBO&#39;s +4.0M), +7.51M Marketplace, and -3.81M job coverage.</p>

    <h3>3. 2025 law: Medicaid work requirements and 6-month checks (P.L. 119-21)</h3>
    <p><strong>The policy:</strong> Require able-bodied Medicaid expansion adults to document work hours and re-verify eligibility every six months (sections 71119 and 71107 of the 2025 reconciliation law). Matched to those exact two provisions, <strong>CBO</strong> projects roughly <strong>-6.0M</strong> fewer insured people by 2034 (the wider -10.9M headline includes other Marketplace provisions not modeled here).</p>
    <p><strong>What PROMPT gets:</strong> PROMPT lands close to CBO at <strong>-5.27M</strong> newly uninsured, cutting federal Medicaid spending by $57.1B per year. Because those losing Medicaid under procedural rules are barred from ACA tax credits by statute, almost all of them become uninsured rather than shifting to the Marketplace. This row is not held out: it uses CBO 61837 administrative-loss inputs (10% churn, 70% procedural share, 1:1 procedural ratio).</p>

    <h3>4. Adding a public option to the ACA Marketplace</h3>
    <p><strong>The policy:</strong> Create a government-run health plan sold alongside private insurers on the ACA Marketplace at lower provider payment rates. Filed nongroup-only studies project <strong>+0.16M to +1.2M</strong> newly insured (Urban Mar 2020 Table 2: +0.16M to +0.23M, -13% to -28% benchmark, -$7.3B to -$15.1B deficit; RAND RR-3153 on-Marketplace scenarios 2 &amp; 4: +1.1M to +1.2M insured, $7B-$24B APTC savings).</p>
    <p><strong>What PROMPT gets:</strong> This is our roughest policy row. Private silver premiums drop sharply (-18.0%), which makes non-job coverage so attractive that employers drop coverage for 6.53M people. Net newly insured (+<strong>0.28M</strong>) sits inside the filed range, and federal spending falls sharply (-$33.9B) because lower silver premiums shrink ACA tax credits and ESI exits raise payroll/income tax revenue, confirming the same over-active employer module seen on enhanced credits. Most of the -18.0% comes from modeling choices, not estimated behavior: about 7 points from an assumed 25% pass-through of public prices into private provider prices (&rho; = 0.25) and about 12 from enrollees with cost-sharing reductions sorting into the public plan. The public plan&#39;s price also rests on unsourced administrative loads (8% vs. 17%).</p>

    <h3>5. Letting people aged 55 to 64 buy into Medicare</h3>
    <p><strong>The policy:</strong> Allow older adults aged 55 to 64 to buy into a self-financing Medicare plan using ACA tax credits. Filed standalone-pool studies for ages 50-64 (Urban 103577 FFS 85% AV; RAND RR-4246 80% AV) find 2.1M (Urban) and 2.8M to 7.0M (RAND) enrollees. Urban finds +0.07M net newly insured (+176k aged 50-64, -110k under 50); RAND finds about 1M coming from the uninsured, with 0.1M to 0.8M fewer enrollees under 50. For a 55-64 buy-in, the preregistered grade is take-up only: 1.5M to 5.0M.</p>
    <p><strong>What PROMPT gets:</strong> Under the preregistered Dec 12 specification (<code>ma_integrated</code>, <code>mbi_ma_util = 1.0</code>, employer offers on), <strong>2.94M</strong> enroll (at $10,030/yr), inside the 1.5M to 5.0M band (graded after an exploratory pass was seen). Reported, not graded: net insured rises <strong>+0.54M</strong> (+0.61M aged 55-64, -0.065M under 55 as ACA benchmark silver rises +2.3%). The miss is where enrollees come from: ESI falls -1.57M (1.17M offers lost) and the Marketplace only -0.85M, while Urban draws 1.9M of its 2.1M enrollees from the Marketplace. Gross PTC rises +$9.54B and Medicaid +$0.23B, far above Urban&#39;s +$95M net federal change; the ESI tax-exclusion offset (which would lower PROMPT&#39;s figure somewhat) and net federal cost are reported as <code>NA</code> until <code>mbi_ledger()</code> adds the offer/voluntary split. The prior v0.2.1/v0.2.2 sensitivity (<code>ffs_medigap</code>, fixed offers: 2.76M take-up at $12,570/yr, +1.02M insured, +$9.9B net federal) is preserved in <code>mbi_sensitivities_v023.csv</code>.</p>

    <h3>6. MediKids: automatic public coverage for every child under 19</h3>
    <p><strong>The policy:</strong> Enroll all children under 19 in a universal public program modeled on S. 5037. There is no CBO, Urban or RAND score, so PROMPT reports this row without a comparator and does not grade it.</p>
    <p><strong>What PROMPT gets:</strong> Counted CBO&#39;s way (any-source coverage), public coverage rises <strong>+17.54M</strong>. Newly insured children number <strong>+1.13M</strong>, and job-based coverage <em>rises</em> +1.44M. In the current family choice tree, families can enroll their children in MediKids and keep their employer plan (about 16.7M dual-covered children) instead of dropping private dependent coverage. Employee contributions are two-tier (self-only or family), so a family with two or more adults saves nothing on the employer premium by moving the children; the ESI rise may reflect that schedule rather than behavior.</p>
  </div>
</section>

<!-- ======================================================================= -->
<!-- TAB 5: EXPERT VIEW - CALIBRATION, BACKCASTS & FULL VALIDATION SCORECARD -->
<!-- ======================================================================= -->
<section id="tab-exp-val" class="tab-panel" role="tabpanel" aria-labelledby="btn-exp-val">
  <div class="prose">
    <h2>Structural specification &amp; locked calibration</h2>
    <p>PROMPT v0.2.4 models the under-65 civilian non-institutionalized population on a reweighted CPS ASEC 2026 base (<code>asec2026_persons_v6_areas.rds</code>, CBO Social Security area population totals), with PolicyEngine tax/Medicaid eligibility, CMS PY2026 state/rating-area plan designs, silver-only CSR loading, and synthetic firms matched to 2025 MEPS-IC and 2022 SUSB margins. Singles choose via nested logit (&mu;<sub>MKT</sub> = &mu;<sub>OFF</sub> = 0.50); families choose via 26-alternative Generalized Nested Logit (&mu; = 0.50 on insured nests, 1.0 on uninsured). Both use the 2021 log-consumption utility specification with SCF wealth-capped uninsurance debt (&theta; = 0, the preregistered fallback, not a data-preferred value) and exact compensating-variation employer willingness to pay.</p>
    <p>The locked configuration (<code>choice_model/config/v02_literature.R</code>) sets &beta; = 58.5008 and firm-size offer slopes &kappa;<sub>lt25</sub> = &kappa;<sub>25-99</sub> = 7.97&times;10<sup>-4</sup>, &kappa;<sub>100-999</sub> = 6.13&times;10<sup>-4</sup>, and &kappa;<sub>1000+</sub> = 4.75&times;10<sup>-4</sup>, anchored to CommCare (-27% to -24% point-estimate range), Tebaldi pooled (-5.68% +/- 1 pp tolerance), and AFG three-bin offer elasticities (3 slopes fit to 3 targets). The temporary-policy offer multiplier is m<sub>s</sub> = (0.411, 0.371, 0.338, 0.309) by firm size, from Census BDS firm death rates (r = 0.122, T = 3).</p>
    <p>Three disclosures. First, at &theta; = 0 CommCare sits at the -27% band edge while Tebaldi is 0.71 pp less responsive than target, so the band edge sets &beta; (a gate-constrained corner, not an unconstrained best fit, which lies near &beta; &approx; 70). Second, all five individual Tebaldi age bins miss outside the paper&#39;s SEs (ages 26-31: -5.82% vs. -7.43%, SE 0.20; ages 62-64: -3.83% vs. -3.14%, SE 0.08): the age gradient is too flat. Third, the base claims-to-premium ratio R<sub>0</sub> = 1.017 against CMS PY2026 0.842 (0.870 on PROMPT&#39;s basis with net reinsurance) is a known claims-level miss; &theta; is not used to absorb it. No behavioral parameter is fit to a CBO score, though CBO-derived base inputs remain: population reweighting, Marketplace level (<code>level = &quot;cbo&quot;</code>), Medicaid target (74.4M), and P.L. 119-21 churn (10%), procedural share (70%) and procedural ratio (1) from CBO 61837.</p>
    <p class="callout"><strong>Calibration A, retired as of v0.2.1:</strong> The 2026-anchored sensitivity (<code>v02_anchored_2026.R</code>, &beta; = 25.0108, &theta; = 0.025) also used the CBO-fitted &theta;, so it is retired and kept only as a v0.2.0 reference. At v0.2.0, lowering &beta; matched the 2026 KFF expiration (-18.0%) and trimmed silver-loading overshoot (+33.1% vs. +52.3% for v0.2.0 L), but missed CommCare (-15.8%) and cut enhanced-credit insured gains roughly in half (+1.60M permanent, +2.37M temporary).</p>
  </div>

  <div class="wide">
    <div class="fig-title">Tier 1 calibration moments and Tier 2 historical backcasts</div>
    <div class="fig-sub">Percent enrollment or gross premium changes; no refitting to out-of-sample backcasts</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Test</th>
            <th>Role</th>
            <th class="num">PROMPT</th>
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
    <div class="fig-title">Frozen 2027 prospective forecasts</div>
    <div class="fig-sub">Frozen Dec 11, 2026 (build <code>f410b32</code>) before 2027 administrative releases and graded as made; work-requirement losses use 17_switches.R on early-implementer states</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>2027 target</th>
            <th class="num">PROMPT</th>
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
    <div class="fig-title">Complete validation scorecard (', nrow(val_sc), ' tests run on the v0.2.0 build)</div>
    <div class="fig-sub">All ', nrow(val_sc), ' calibration, baseline, historical backcast, and 2027 prospective tests run on v0.2.0 (cross-model policy scores are on Tab 7). The Detail column comes from the v0.2.0 build: <code>results/validation_scorecard.csv</code> has not been regenerated for v0.2.1. Tier 1 and backcast values from the v0.2.1 build and policy values from v0.2.3 (parameters unchanged through v0.2.4) are in the tables above and on Tab 7.</div>
    <div class="controls">
      <label for="val-fam-filter">Family:</label>
      <select id="val-fam-filter">
        <option value="all">All families (', nrow(val_sc), ')</option>',
        paste(sprintf('<option value="%s">%s</option>', esc(val_families), esc(val_families)), collapse = ""),
      '</select>
      <label for="val-verd-filter">Verdict:</label>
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
            <th>Verdict</th>
            <th>Detail</th>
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
    <p>All six scenarios ran under locked PROMPT v0.2.4 parameters (<code>v02_literature.R</code>) with zero parameter refitting (saved in <code>results/scorecard_v02/policy_scores.csv</code>). Internal plumbing checks (not empirical validation): modeled coverage levels sum identically to the <code>238.12M</code> under-65 civilian non-Medicare choice universe in base and scenario on verified runs; algebraic coverage conservation holds to <code>1.2e-12</code> on every row; and federal ledger lines sum to net federal cost with <code>0.00</code> residual on every row where net cost is defined. The public option and MediKids rows were not rerun on current code; three other policies reran bit-identically, and parameters have not changed since v0.2.1. The Tebaldi and AFG papers and the Census BDS pull are not yet filed in <code>references/</code>.</p>
    <p>Two Medicaid columns appear below because counting conventions matter. The headline <strong>&#916; MCD (ESI-pri)</strong> column uses ESI-priority primary-source accounting (a person with both ESI and Medicaid counts once under ESI, so coverage changes sum cleanly to zero). The <strong>&#916; MCD (Any-src)</strong> column matches CBO&#39;s any-source convention (dual-covered persons count in both). Notice how dramatically that changes MediKids (+0.81M vs. +17.54M) and enhanced-credit Medicaid spillover (+0.55M vs. +0.17M).</p>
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
            <th class="num">PROMPT ($B)</th>
          </tr>
        </thead>
        <tbody>
          ', ledger_rows_html, '
        </tbody>
      </table>
    </div>
  </div>

  <div class="prose">
    <h2>Structured Misses, Mechanisms &amp; Code Map (AI-Ready Reference)</h2>
    <p>This table maps every major discrepancy between PROMPT v0.2.4 and reality or CBO directly to its underlying economic mechanism, the exact R files in <code>choice_model/R/</code> responsible, and the concrete v0.3 diagnostic or fix. Feed this tab alongside the codebase into another AI to trace any miss directly to code.</p>
  </div>

  <div class="wide">
    <div class="fig-title">Diagnostic map: where PROMPT misses, why, and where in the code it lives</div>
    <div class="fig-sub">One row per structural miss or technical flag; zero behavioral parameters were refit to close these gaps</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Miss / Flag</th>
            <th>PROMPT vs. Benchmark</th>
            <th>Economic Mechanism</th>
            <th>Code Files Responsible</th>
            <th>Next Diagnostic / v0.3 Fix</th>
          </tr>
        </thead>
        <tbody>
          <tr>
            <td><strong>1. Employer offer drop-off (~2x too large)</strong></td>
            <td>ePTC ESI -7.34M vs. CBO -3.5M / Urban -3.2M; PO ESI -6.53M; MBI ESI -1.57M vs. Urban&#39;s mostly-Marketplace take-up</td>
            <td>Offer module drops 4.79M (ePTC) and 3.51M (PO) policyholders&#39; offers when nongroup outside option improves; inflates Marketplace (+9.9M), gross PTC (+$67.4B), and net federal cost (+$50.0B).</td>
            <td><code>11_employer_offers.R</code><br><code>18_esi_contrib.R</code><br><code>28_public_option.R</code></td>
            <td>Rerun <code>eptc_perm</code> with <code>offers = list(mode = &quot;none&quot;)</code> to decompose firm offer drops vs. voluntary switching; audit <code>offer_kappa_size</code> and compensating-variation scaling.</td>
          </tr>
          <tr>
            <td><strong>2. Weak voluntary Medicaid-to-ESI switching</strong></td>
            <td>Unwinding to ESI 3.8% vs. KFF 30.2%; Family Glitch ESI -0.09M vs. CBO 58313 -0.6M (2023-32 avg); 2018 Arkansas work rules 75.9% vs. Sommers ~25%</td>
            <td>Households leaving or gaining Medicaid rarely shift voluntarily into/out of job coverage when employer offers are held fixed; pushes uninsured share up.</td>
            <td><code>04_utility.R</code><br><code>08_family_utility.R</code><br><code>05_calibrate.R</code><br><code>09_family_calibrate.R</code></td>
            <td>Inspect ESI cell shifters and offer-eligibility flags for Medicaid-eligible adults; verify whether <code>cov_esi_adj</code> / offer imputation understates ESI access among low-wage Medicaid adults.</td>
          </tr>
          <tr>
            <td><strong>3. 2026 year-one inertia &amp; 400% cliff</strong></td>
            <td>2026 indiv. market -26.2% vs. KFF -18.0%; exits spread across 150-300% FPL instead of concentrating at 400% cliff</td>
            <td>Steady-state literature &beta; (58.50) matches CommCare (at the band edge) and pooled Tebaldi (not its age gradient) but lacks auto-renewal inertia; modeled 2026 declines at 150-300% FPL (-32% to -41%, from v0.2.0-era exploratory runs not rerun for v0.2.1) are 4-8x observed OEP declines (-5% to -7.5%).</td>
            <td><code>04_utility.R</code><br><code>08_family_utility.R</code><br><code>15_transition.R</code></td>
            <td>Add explicit carry-over / auto-renewal switching-cost parameter in v0.3 for year-one transitions (keep steady-state &beta; for long-run scores).</td>
          </tr>
          <tr>
            <td><strong>4. Benchmark premium feedback too small</strong></td>
            <td>ePTC bench silver -3.8% (perm) / -4.6% (temp) vs. Urban -5.7%, CBO -7.6% to -9.0%</td>
            <td>Risk-pool selection depends on the uninsured debt-cost share &theta;, now 0 (the preregistered fallback, not a data-preferred value); at &theta; = 1 no &beta; reaches the CommCare band.</td>
            <td><code>10_premium_loop.R</code><br><code>12_uninsured_wealth.R</code><br><code>01_plan_design.R</code></td>
            <td>Investigate morbidity correlation of entrants (health-risk heterogeneity in <code>03_singles_data.R</code> / <code>07_family_data.R</code>) rather than raising &theta;.</td>
          </tr>
          <tr>
            <td><strong>5. Silver-loading metal switching</strong></td>
            <td>250-400% FPL +49.8% vs. Drake +8-14%; Bronze share falls -13.7 pp instead of rising</td>
            <td>Model moves subsidized households into the Marketplace (+50% at 250-400% FPL) and into gold (+27.7 pp) rather than $0-premium bronze plans; high price sensitivity amplifies 250-400% entry.</td>
            <td><code>01_plan_design.R</code><br><code>04_utility.R</code><br><code>10_premium_loop.R</code></td>
            <td>Audit bronze vs. gold OOP/AV valuation and zero-dollar premium salience in <code>01_plan_design.R</code> and <code>04_utility.R</code>.</td>
          </tr>
          <tr>
            <td><strong>6. MediKids dual-coverage stacking</strong></td>
            <td>MediKids ESI +1.44M; dual coverage +16.73M; <code>credit = enrolled_only</code></td>
            <td><code>mk_family_alt</code> allows families to enroll kids in MediKids while retaining private family ESI, and refuses <code>credit = "bar"</code>.</td>
            <td><code>20_kids_switch.R</code><br><code>21_kids_family_alt.R</code></td>
            <td>Revisit family alternative availability so MediKids substitutes for dependent ESI tier rather than stacking as dual coverage.</td>
          </tr>
          <tr>
            <td><strong>7. Technical solver &amp; scope flags</strong></td>
            <td>PO CSR loop hit 60-iter cap twice (max gap 3.7e-5, 1.4h); MBI ledger omits BHP/1332 and, with offers on, the ESI exclusion and net cost (NA); work reqs borrow CBO 1:1 procedural ratio</td>
            <td>Tight inner CSR loop on public option; <code>mbi_ledger()</code> lacks BHP/1332 hook; CPS ASEC lacks monthly hours volatility (the CPS annual-work-pattern sensitivity in <code>historical_tests.csv</code> is not SIPP-based and moves further from Urban&#39;s -27% average monthly enrollment drop).</td>
            <td><code>28_public_option.R</code><br><code>26_medicare_buyin.R</code><br><code>17_switches.R</code></td>
            <td>Relax/accelerate PO inner CSR solver; wire BHP/1332 into <code>mbi_ledger()</code>; adopt SIPP-imputed monthly hours volatility in <code>17_switches.R</code> for v0.3.</td>
          </tr>
        </tbody>
      </table>
    </div>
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

  var hash = window.location.hash ? window.location.hash.slice(1) : "";
  if (hash && document.getElementById(hash)) activateTab(hash, false);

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
cat(sprintf("Wrote %s (%d bytes; 7 tabs, %d validation tests, %d scored policy rows, %d ledger lines)\n",
            out_html, file.info(out_html)$size, nrow(val_sc), nrow(scores), nrow(ledger)))
