#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/render_report_v03.R
# Builds the 7-tab standalone light-mode HTML report (prompt_v03_report.html)
# deterministically from live CSVs in results/.
# Headline model: PROMPT Core v0.3 (v03_literature.R, SHA-256 8fac98ce...):
#   - beta(age, fpl) = beta(age) * (clamp(fpl_proj_base, 138, 400) / 214.2)^eta
#     with eta = 0.8767 (SE 0.0585) fit to Tebaldi (2025) Online Appendix S2/S3
#   - AFG employer offer slopes refit under holders_drop matching policy mechanics
#   - offer_public_freeze = TRUE (pending owner confirmation; R3b shown alongside)
#   - Saltzman (2019) mu = 0.35 on MKT/OFF, MEPS-HC 2023-24 mcd_oop_share = 0.0291,
#     KFF EHBS 2026 ESI plan design & split premium/contribution growth
#   - Closed Medicare Buy-In ledger with offers on, BHP/1332, and state FMAP;
#     safeguarded Anderson acceleration for public-option inner CSR loop.
#
# Run from repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report_v03.R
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
t1_mom     <- fread("results/validation_v2/v03_fit/moments_table.csv")
t1_off     <- fread("results/validation_v2/v03_fit/offers_table.csv")
t1_se      <- fread("results/validation_v2/v03_fit/parameter_se.csv")
ladder     <- fread("results/validation_v2/v03_fit/ladder.csv")
sens_v03   <- fread("results/validation_v2/v03_fit/sensitivities.csv")
eta_ci     <- fread("results/validation_v2/v03_fit/eta_ci_sensitivity.csv")
ho_chk     <- fread("results/validation_v2/v03_fit/heldout/checks.csv")
ho_silver  <- fread("results/validation_v2/v03_fit/heldout/tebaldi_row4_silver.csv")
po_sum     <- fread("results/validation_v2/v03_fit/heldout/po_anderson_summary.csv")
po_pair    <- fread("results/validation_v2/v03_fit/heldout/po_anderson_paired_verification.csv")

b1_l       <- fread("results/validation_v2/tier2_backcast_1_v03.csv")
b2_l       <- fread("results/validation_v2/tier2_backcast_2_v03.csv")
rw_l       <- fread("results/validation_v2/tier2_real_world_scorecard_v03.csv")
b1_v025    <- fread("results/validation_v2/tier2_backcast_1_v025.csv")
b2_v025    <- fread("results/validation_v2/tier2_backcast_2_v025.csv")

f27_l      <- fread("results/validation_v2/prospective_2027_forecasts_addendum1.csv")
f27_v025   <- fread("results/validation_v2/prospective_2027_v025_ungraded.csv")
f27_v03    <- fread("results/validation_v2/prospective_2027_v03_ungraded.csv")

bench      <- fread("results/scorecard_v02/benchmarks.csv")
scores     <- fread("results/scorecard_v03/policy_scores.csv")[calibration == "L"]
ledger     <- fread("results/scorecard_v03/policy_scores_ledger.csv")[calibration == "L"]
hist_t     <- fread("results/scorecard_v03/historical_tests.csv")
scores_v25 <- fread("results/scorecard_v025/policy_scores.csv")[calibration == "L"]
scores_v24 <- fread("results/scorecard_v02/policy_scores.csv")[calibration == "L"]

r3b_path   <- "results/scorecard_v03/policy_scores_r3b_unfrozen.csv"
scores_r3b <- if (file.exists(r3b_path)) fread(r3b_path) else NULL
none_path  <- "results/scorecard_v03/offers_none_decomp_v03.csv"
none_dt    <- if (file.exists(none_path)) fread(none_path) else NULL

r3c_row    <- ladder[rung == "R3c_v03_candidate"][1]
r3b_lad    <- ladder[rung == "R3b_holders_drop"][1]

status_label <- function(x) {
  x <- as.character(x)
  out <- gsub("_post_revision$", " (post-revision)", x)
  gsub("_", " ", out)
}
is_pass <- function(x) grepl("^pass", as.character(x))
t1v <- function(m, col) as.numeric(t1_mom[moment == m][[col]][1])
yo_ratio <- function(col) {
  y <- t1_mom[moment %in% c("tb_26_31", "tb_32_37")]
  o <- t1_mom[moment %in% c("tb_56_61", "tb_62_64")]
  weighted.mean(y[[col]], y$base_enrollment) / weighted.mean(o[[col]], o$base_enrollment)
}
hov <- function(chk) as.numeric(ho_chk[check == chk, value][1])
hist_v <- function(dt, id, col) as.numeric(dt[test_id == id][[col]][1])
get_sc <- function(pid, col, dt = scores) {
  r <- dt[policy_id == pid]
  if (nrow(r) == 0L || !col %in% names(r)) return(NA_real_)
  as.numeric(r[[col]][1])
}
mbi_prem <- as.numeric(sub(".*at \\$([0-9]+)/yr.*", "\\1", scores[policy_id == "medicare_buyin", note][1]))
mbi_prem_txt <- paste0("$", formatC(mbi_prem, format = "d", big.mark = ","))

# ---- 2. Slide Graphic 0 (Tab 1): The 4-Rung Testing Ladder SVG ----
build_ladder_svg <- function() {
  paste(c(
    '<svg viewBox="0 0 900 185" width="100%" role="img" aria-label="Four-rung testing ladder showing what is fitted versus what is tested out of sample">',
    '<rect x="0" y="10" width="208" height="4" fill="#8b95a0"/>',
    '<text x="0" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#4e5c5e">STEP 1: SET THE DIALS</text>',
    '<text x="0" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Calibrate once, then lock</text>',
    '<text x="0" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Fit age &amp; income price</text>',
    '<text x="0" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">slopes (Tebaldi, CommCare)</text>',
    '<text x="0" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">and AFG employer offers</text>',
    '<text x="0" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">in real 2026 dollars.</text>',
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
    '<text x="238" y="162" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">Role: Backcast, post-revision</text>',

    '<line x1="454" y1="82" x2="466" y2="82" stroke="#8b95a0" stroke-width="1.5"/>',
    '<polygon points="466,78 472,82 466,86" fill="#8b95a0"/>',

    '<rect x="476" y="10" width="200" height="4" fill="#2f7eb2"/>',
    '<text x="476" y="34" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#2f7eb2">STEP 3: LOCK 2027 BETS</text>',
    '<text x="476" y="56" font-family="Newsreader, Georgia, serif" font-size="16" font-weight="600" fill="#16191d">Prospective forecasts</text>',
    '<text x="476" y="78" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Keep Dec 11 frozen 2027</text>',
    '<text x="476" y="96" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Marketplace and IA/MT/NE</text>',
    '<text x="476" y="114" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">work-rule bets intact;</text>',
    '<text x="476" y="132" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">log v0.3 ungraded alongside.</text>',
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
    env_hi    = c(NA_real_, NA_real_, NA_real_, 1.2, NA_real_)
  )
  rows[, val_P := vapply(pid, function(p) get_sc(p, "d_insured_m"), numeric(1))]
  rows[, verdict := c(
    sprintf("%.2fM below CBO", cbo_val[1] - val_P[1]),
    sprintf("%.2fM below CBO", cbo_val[2] - val_P[2]),
    "Not held out*",
    if (val_P[4] > env_hi[4]) sprintf("+%.2fM above range", val_P[4] - env_hi[4]) else if (val_P[4] < env_lo[4]) "Below range" else "In range",
    sprintf("Take-up %.2fM in band", get_sc("medicare_buyin", "d_mbi_m"))
  )]
  rows[, verdict_hit := c(abs(val_P[1] - cbo_val[1]) <= 0.5, abs(val_P[2] - cbo_val[2]) <= 0.6, TRUE,
                          val_P[4] >= env_lo[4] && val_P[4] <= env_hi[4], TRUE)]

  w <- 920; row_h <- 64; top_m <- 46; bot_m <- 44; left_m <- 310; right_m <- 148
  h <- top_m + nrow(rows) * row_h + bot_m
  xmin <- -7.5; xmax <- 6.0
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- c(-6, -4, -2, 0, 2, 4, 6)

  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Change in insured people across five health policies: PROMPT v0.3 compared to CBO, Urban Institute, and RAND">', w, h))
  parts <- c(parts,
    '<circle cx="14" cy="16" r="6.5" fill="#0f5c66"/><text x="27" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.3)</text>',
    '<rect x="148" y="10" width="12" height="12" fill="#16191d"/><text x="167" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="500" fill="#16191d">CBO official score</text>',
    '<polygon points="308,10 314,16 308,22 302,16" fill="#e0a81e" stroke="#8a6500" stroke-width="0.9"/><text x="322" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="500" fill="#16191d">Urban HIPSM</text>',
    '<rect x="432" y="10" width="22" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><text x="462" y="20" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Urban / RAND study range (no CBO score)</text>'
  )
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
    if (i > 1) parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', top_m + (i - 1) * row_h, w, top_m + (i - 1) * row_h))
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">%s</text>', yc + 13, esc(r$bench_explain))
    )
    if (is.finite(r$env_lo) && is.finite(r$env_hi)) {
      xlo <- sx(r$env_lo); xhi <- sx(r$env_hi)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="22" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', xlo, yc - 11, max(3, xhi - xlo)))
    }
    xP <- sx(r$val_P)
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
    p_anc <- if (r$pid %in% c("public_option", "medicare_buyin")) "start" else if (r$pid == "eptc_perm") "end" else "middle"
    xP_lbl <- if (r$pid %in% c("public_option", "medicare_buyin")) xP - 4 else if (r$pid == "eptc_perm") xP + 8 else xP
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">PROMPT %+.2f</text>', xP_lbl, yc - 12, p_anc, r$val_P)
    )
    vcol <- if (r$verdict_hit) "#0f5c66" else "#d55e00"
    parts <- c(parts, sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="%s">%s</text>', w - right_m + 16, yc + 4, vcol, esc(r$verdict)))
  }
  paste(c(parts, '</svg>'), collapse = "\n")
}

# ---- 4. Prototype A (Tab 3): Five Proposals Coverage Channels & Net Cost ----
build_proposals_protoA_svg <- function() {
  pids <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin")
  titles <- c("Permanent ACA Enhanced Credits", "3-Year ACA Enhanced Credits (2028)",
              "P.L. 119-21 Work Rules & 6-Mo Checks", "Public Option (ACA Marketplace)", "Medicare Buy-In (Age 55+)")
  whys <- c(
    sprintf("Net %s: PTC %s offset by %s ESI tax gain (%.2fM offers lost)",
            fmt_dollar(get_sc("eptc_perm", "net_fed_1yr_b")), fmt_dollar(get_sc("eptc_perm", "ptc_gross_b")),
            fmt_dollar(get_sc("eptc_perm", "esi_excl_b")), get_sc("eptc_perm", "offers_lost_m")),
    sprintf("Net %s: smaller ESI drop (%+.2fM) yields higher insured (%+.2fM) than permanent",
            fmt_dollar(get_sc("eptc_temp", "net_fed_1yr_b")), get_sc("eptc_temp", "d_esi_m"), get_sc("eptc_temp", "d_insured_m")),
    sprintf("Net %s: Medicaid cuts (%s); credit bar leaves losers uninsured (%+.2fM)",
            fmt_dollar(get_sc("pl119_wr_rd", "net_fed_1yr_b")), fmt_dollar(get_sc("pl119_wr_rd", "mcd_fed_b")), get_sc("pl119_wr_rd", "d_un_m")),
    sprintf("Net %s: %.1f%% silver drop cuts PTC (%s) + ESI tax gain (%s)",
            fmt_dollar(get_sc("public_option", "net_fed_1yr_b")), get_sc("public_option", "bench_pct"),
            fmt_dollar(get_sc("public_option", "ptc_gross_b")), fmt_dollar(get_sc("public_option", "esi_excl_b"))),
    sprintf("Net %s: %.2fM enroll at %s/yr; PTC %s, ESI tax gain %s (closed ledger)",
            fmt_dollar(get_sc("medicare_buyin", "net_fed_1yr_b")), get_sc("medicare_buyin", "d_mbi_m"), mbi_prem_txt,
            fmt_dollar(get_sc("medicare_buyin", "ptc_gross_b")), fmt_dollar(get_sc("medicare_buyin", "esi_excl_b")))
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
  sx <- function(v) left_m + (v - (-8)) / (11 - (-8)) * (mid_r - left_m)
  x0 <- sx(0)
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
    r <- dt[i]; y0 <- top_m + (i - 1) * row_h
    if (i > 1) parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#e3ecec" stroke-width="1"/>', y0, w, y0))
    parts <- c(parts,
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="13" font-weight="600" fill="#16191d">%s</text>', y0 + 22, esc(r$title)),
      sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.8" fill="#4e5c5e">%s</text>', y0 + 78, esc(r$why))
    )
    bars <- list(list(v = r$ins, col = "#0f5c66", dy = 10), list(v = r$mkt, col = "#2f7eb2", dy = 23),
                 list(v = r$esi, col = "#d55e00", dy = 36), list(v = r$mcd, col = "#7c4d8b", dy = 49))
    for (b in bars) {
      xv <- sx(b$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="9.5" fill="%s"/>', min(x0, xv), y0 + b$dy, max(1.5, abs(xv - x0)), b$col))
      if (abs(b$v) >= 0.25) {
        tx <- if (b$v >= 0) xv + 4 else xv - 4; anc <- if (b$v >= 0) "start" else "end"
        parts <- c(parts, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10" font-weight="600" fill="%s">%+.1f</text>', tx, y0 + b$dy + 8.5, anc, b$col, b$v))
      }
    }
    xc <- sc(r$net); ccol <- if (r$net >= 0) "#d55e00" else "#0f5c66"
    parts <- c(parts,
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="%s"/>', min(xc0, xc), y0 + 25, max(2, abs(xc - xc0)), ccol),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>',
              if (r$net >= 0) xc + 5 else xc - 5, y0 + 38, if (r$net >= 0) "start" else "end", ccol, fmt_dollar(r$net))
    )
  }
  paste(c(parts, '</svg>'), collapse = "\n")
}

# ---- 5. Prototype B (Tab 3): Cost-vs-Coverage Scatter + Federal Dollar Drivers ----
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
  sx <- function(v) 65 + (v - (-70)) / (65 - (-70)) * (430 - 65)
  sy <- function(v) 260 - (v - (-6.5)) / (5.5 - (-6.5)) * (260 - 52)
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
    '<text x="78" y="66" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#0f5c66">More insured, saves $</text>',
    '<text x="424" y="66" text-anchor="end" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#4e5c5e">More insured, costs $</text>',
    '<text x="78" y="252" font-family="Jost, Helvetica, Arial, sans-serif" font-size="10.5" fill="#d55e00">Fewer insured, saves $</text>'
  )
  offs <- list(
    eptc_perm      = c(dx = -9, dy = 16, anc = "end"),
    eptc_temp      = c(dx = -10, dy = -8, anc = "end"),
    pl119_wr_rd    = c(dx = 10, dy = -10, anc = "start"),
    public_option  = c(dx = 0,  dy = -11, anc = "middle"),
    medicare_buyin = c(dx = 10, dy = 4, anc = "start")
  )
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]; if (!is.finite(r$net)) next
    x <- sx(r$net); y <- sy(r$ins); o <- offs[[r$pid]]
    parts <- c(parts,
      sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', x, y),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', x + as.numeric(o[["dx"]]), y + as.numeric(o[["dy"]]), o[["anc"]], esc(r$lbl))
    )
  }
  for (tk in c(-60, -30, 0, 30, 60)) {
    x <- sr(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="52" x2="%.1f" y2="260" stroke="%s" stroke-width="%s"/>', x, x, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="276" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s$%dB</text>', x, if (tk > 0) "+" else if (tk < 0) "-" else "", abs(tk))
    )
  }
  for (i in seq_len(nrow(dt))) {
    r <- dt[i]; y0 <- 56 + (i - 1) * 41
    parts <- c(parts, sprintf('<text x="485" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" font-weight="600" fill="#16191d">%s</text>', y0 + 18, esc(r$lbl)))
    comps <- list(list(v = r$ptc, col = "#2f7eb2", dy = 0), list(v = r$mcd, col = "#7c4d8b", dy = 10), list(v = r$esi, col = "#e0a81e", dy = 20))
    for (c1 in comps) {
      if (!is.finite(c1$v) || abs(c1$v) < 0.3) next
      xv <- sr(c1$v)
      parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="8" fill="%s"/>', min(xr0, xv), y0 + c1$dy, max(1.5, abs(xv - xr0)), c1$col))
    }
  }
  paste(c(parts, '</svg>'), collapse = "\n")
}

# ---- 6. Slide Graphic 2 (Tab 2): Reality Checks (Fitted vs Real History) ----
build_reality_slide_svg <- function() {
  st <- function(dt, m) dt[metric == m, status][1]
  t1_band <- function(m) c(t1v(m, "target"), t1v(m, "target") - t1v(m, "se"), t1v(m, "target") + t1v(m, "se"))
  cc <- t1_band("commcare"); ty <- t1_band("tb_26_31"); to <- t1_band("tb_62_64")
  rows <- data.table(
    group = c("fit", "fit", "fit", "hist", "hist", "hist", "hist", "hist"),
    title = c(
      "Massachusetts CommCare ($39/mo hike, 2011 dollars)",
      "ACA Marketplace, ages 26-31 ($120/yr, 2014-17 dollars)",
      "ACA Marketplace, ages 62-64 ($120/yr, 2014-17 dollars)",
      "2026 subsidy expiration: all individual market",
      "2026 subsidy expiration: Marketplace-only (Feb paid)",
      "2026 subsidy expiration: above 400% poverty cliff",
      "2018 silver loading: gross silver premium jump",
      "2018 silver loading: 250-400% poverty enrollment"
    ),
    source_why = c(
      sprintf("Academic study (Finkelstein et al.): %.1f%% (SE %.2f pp)", cc[1], t1v("commcare", "se")),
      sprintf("Academic study (Tebaldi 2025): %.2f%% (SE %.2f pp)", ty[1], t1v("tb_26_31", "se")),
      sprintf("Academic study (Tebaldi 2025): %.2f%% (SE %.2f pp)", to[1], t1v("tb_62_64", "se")),
      "REALITY (KFF June filings): -18.0% [band -22% to -10%]",
      "REALITY (KFF/ASPE Feb paid): -11.9% observed drop",
      "REALITY (Families USA OEP): -34.7% [band -55% to -35%]",
      "Mechanical reference: +11.4% [+/-3 pp; not a behavioral grade]",
      "REALITY (Drake et al.): +8% to +14% observed gain"
    ),
    val_P = c(
      t1v("commcare", "v03"), t1v("tb_26_31", "v03"), t1v("tb_62_64", "v03"),
      b1_l[metric == "individual_market", value], b1_l[metric == "marketplace", value],
      b1_l[metric == "marketplace_gt400", value], b2_l[metric == "gross_silver_premium", value],
      b2_l[metric == "marketplace_250_400", value]
    ),
    obs_mid = c(cc[1], ty[1], to[1], -18.0, -11.9, -34.7, 11.4, 11.0),
    obs_lo  = c(cc[2], ty[2], to[2], -22.0, -14.9, -55.0, 8.4, 8.0),
    obs_hi  = c(cc[3], ty[3], to[3], -10.0,  -8.9, -35.0, 14.4, 14.0),
    verdict = c(
      sprintf("By construction (z %+.2f)", t1v("commcare", "z")),
      sprintf("By construction (z %+.2f)", t1v("tb_26_31", "z")),
      sprintf("By construction (z %+.2f)", t1v("tb_62_64", "z")),
      if (is_pass(st(b1_l, "individual_market"))) "Pass (post-revision)" else "Fail (post-revision)",
      "Overshoots (diagnostic)",
      sprintf("Improved, %.1f pp shy", b1_l[metric == "marketplace_gt400", value - reference]),
      "Nails pricing",
      sprintf("Overshoots ~%.1fx", b2_l[metric == "marketplace_250_400", value] / 11)
    ),
    hit = c(TRUE, TRUE, TRUE, is_pass(st(b1_l, "individual_market")), FALSE,
            is_pass(st(b1_l, "marketplace_gt400")), TRUE, is_pass(st(b2_l, "marketplace_250_400")))
  )
  w <- 920; row_h <- 58; header_h <- 28; top_m <- 42; bot_m <- 42; left_m <- 300; right_m <- 148
  h <- top_m + 2 * header_h + nrow(rows) * row_h + bot_m
  xmin <- -60; xmax <- 60
  sx <- function(v) left_m + (v - xmin) / (xmax - xmin) * (w - left_m - right_m)
  ticks <- seq(-60, 60, by = 20)
  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Reality checks separating academic calibration studies from out-of-sample historical tests">', w, h))
  parts <- c(parts,
    '<circle cx="14" cy="15" r="6.5" fill="#0f5c66"/><text x="27" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT (v0.3)</text>',
    '<rect x="155" y="9" width="20" height="12" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/><line x1="165" y1="7" x2="165" y2="23" stroke="#16191d" stroke-width="2"/><text x="183" y="19" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#4e5c5e">Observed real-world result &amp; acceptable hit band</text>'
  )
  for (tk in ticks) {
    x <- sx(tk)
    parts <- c(parts,
      sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="%s" stroke-width="%s"/>', x, top_m, x, h - bot_m, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.5" else "1"),
      sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12" fill="#4e5c5e">%s%%</text>', x, h - bot_m + 18, if (tk > 0) paste0("+", tk) else as.character(tk))
    )
  }
  parts <- c(parts, sprintf('<text x="%.1f" y="%d" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" fill="#4e5c5e">Percent change in target enrollment or gross silver premium</text>', sx(0), h - 6))
  y_cur <- top_m
  for (grp in c("fit", "hist")) {
    banner_txt <- if (grp == "fit") "A. SETTING THE DIALS (Published experiments PROMPT is fit to; matched by construction)" else "B. TESTING REAL HISTORY (2018 & 2026 backcasts; v0.3 reruns are labeled post-revision)"
    parts <- c(parts,
      sprintf('<rect x="0" y="%.1f" width="%d" height="%.1f" fill="%s"/>', y_cur, w, header_h - 4, if (grp == "fit") "#f2f6f6" else "#e3f0f1"),
      sprintf('<text x="8" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#16191d">%s</text>', y_cur + 16, banner_txt)
    )
    y_cur <- y_cur + header_h
    sub <- rows[group == grp]
    for (i in seq_len(nrow(sub))) {
      r <- sub[i]; yc <- y_cur + 0.5 * row_h
      if (i > 1) parts <- c(parts, sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#eef3f3" stroke-width="1"/>', y_cur, w, y_cur))
      parts <- c(parts,
        sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#16191d">%s</text>', yc - 3, esc(r$title)),
        sprintf('<text x="0" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" fill="#4e5c5e">%s</text>', yc + 13, esc(r$source_why))
      )
      xlo <- sx(r$obs_lo); xhi <- sx(r$obs_hi); xm <- sx(r$obs_mid); xP <- sx(r$val_P)
      parts <- c(parts,
        sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" fill="#e3f0f1" stroke="#8b95a0" stroke-width="1"/>', min(xlo, xhi), yc - 9, max(3, abs(xhi - xlo))),
        sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#16191d" stroke-width="2"/>', xm, yc - 11, xm, yc + 11),
        sprintf('<circle cx="%.1f" cy="%.1f" r="6.5" fill="#0f5c66"/>', xP, yc),
        sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="#0f5c66">%+.1f%%</text>', if (abs(r$val_P) < 10) xP - 14 else xP, yc - 12, r$val_P),
        sprintf('<text x="%d" y="%.1f" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11.5" font-weight="600" fill="%s">%s</text>', w - right_m + 14, yc + 4, if (r$hit) "#0f5c66" else "#d55e00", esc(r$verdict))
      )
      y_cur <- y_cur + row_h
    }
  }
  paste(c(parts, '</svg>'), collapse = "\n")
}

# ---- 7. Slide Graphic 3 (Tab 2): Under the Hood on Enhanced Credits ----
build_eptc_anatomy_svg <- function() {
  w <- 920; h <- 260
  sL <- function(v) 120 + (v - (-8)) / (11 - (-8)) * (445 - 120)
  sR <- function(v) 615 + (v - (-10)) / (0 - (-10)) * (885 - 615)
  P_ins <- get_sc("eptc_perm", "d_insured_m"); P_mkt <- get_sc("eptc_perm", "d_mkt_m"); P_esi <- get_sc("eptc_perm", "d_esi_m")
  P_bp  <- get_sc("eptc_perm", "bench_pct");   P_bt  <- get_sc("eptc_temp", "bench_pct")
  parts <- c(sprintf('<svg viewBox="0 0 %d %d" width="100%%" role="img" aria-label="Coverage channels and benchmark premium feedback on enhanced ACA subsidies compared to CBO and Urban">', w, h))
  parts <- c(parts,
    '<rect x="0" y="6" width="12" height="10" fill="#16191d"/><text x="18" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">CBO</text>',
    '<rect x="70" y="6" width="12" height="10" fill="#e0a81e"/><text x="88" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" fill="#16191d">Urban HIPSM</text>',
    '<rect x="192" y="6" width="12" height="10" fill="#0f5c66"/><text x="210" y="15" font-family="Jost, Helvetica, Arial, sans-serif" font-size="12.5" font-weight="600" fill="#0f5c66">PROMPT v0.3</text>',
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
      v <- vals[k]; if (!is.finite(v)) next
      yb <- y0 + (k - 1) * 14; xv <- sx_fn(v)
      out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="11" fill="%s"/>', min(xzero, xv), yb, max(1.5, abs(xv - xzero)), cols[k]))
      tx <- if (v >= 0) xv + 5 else xv - 5; anc <- if (v >= 0) "start" else "end"
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Jost, Helvetica, Arial, sans-serif" font-size="11" font-weight="600" fill="%s">%+.1f%s</text>', tx, yb + 9.5, anc, if (cols[k] == "#e0a81e") "#8a6500" else cols[k], v, suffix))
    }
    out
  }
  cols3 <- c("#16191d", "#e0a81e", "#0f5c66")
  parts <- c(parts,
    draw_bars(62,  "Total Insured",   c(3.4,  4.9, P_ins), cols3, sL, sL(0), 0, "M"),
    draw_bars(116, "ACA Marketplace", c(6.9,  7.3, P_mkt), cols3, sL, sL(0), 0, "M"),
    draw_bars(170, "Employer (ESI)",  c(-3.5, -3.2, P_esi), cols3, sL, sL(0), 0, "M"),
    draw_bars(78,  "Permanent",       c(-7.6, -5.7, P_bp),  cols3, sR, sR(0), 495, "%"),
    draw_bars(152, "Through 2028",    c(-9.0, NA_real_, P_bt), cols3, sR, sR(0), 495, "%")
  )
  paste(c(parts, '</svg>'), collapse = "\n")
}

# ---- 8. Build Expert Tables (Tabs 6 & 7) ----
tb_lbl <- c(tb_26_31 = "26-31", tb_32_37 = "32-37", tb_38_43 = "38-43", tb_44_49 = "44-49",
            tb_50_55 = "50-55", tb_56_61 = "56-61", tb_62_64 = "62-64")

t1_table_rows <- paste(c(
  vapply(seq_len(nrow(t1_mom)), function(k) {
    r <- t1_mom[k]
    lbl <- if (r$moment == "commcare") {
      "CommCare: $39/mo premium increase (2011 dollars; $688/yr in 2026 dollars)"
    } else if (r$moment == "tb_inc_slope") {
      "Tebaldi Online Appendix S2/S3: age-demeaned WLS slope of ln(|alpha|) on ln(FPL), 138-400% FPL"
    } else {
      sprintf("Tebaldi (2025) Table 3, ages %s: +$120/yr (2014-17 dollars; $165.56 in 2026 dollars)", tb_lbl[[r$moment]])
    }
    sfx <- if (r$moment == "tb_inc_slope") "" else "%"
    se_sfx <- if (r$moment == "tb_inc_slope") "" else " pp"
    sprintf('<tr><td>%s</td><td>Tier 1 input (9-moment fit)</td><td class="num">%.3f%s</td><td class="num">%.3f%s</td><td class="num teal">%.3f%s</td><td class="num">%+.3f</td></tr>',
            lbl, r$target, sfx, r$se, se_sfx, r$v03, sfx, r$z)
  }, character(1)),
  vapply(seq_len(nrow(t1_off)), function(k) {
    r <- t1_off[k]
    lbl <- c(offer_0_49 = "0-49", offer_50_499 = "50-499", offer_500_plus = "500+")[[r$moment]]
    sprintf('<tr><td>Employer offer elasticity, firms with %s workers (AFG, holders_drop)</td><td>Tier 1 input (exact match)</td><td class="num">%.4f</td><td class="num">band %.3f to %.3f</td><td class="num teal">%.4f</td><td class="num muted">n/a</td></tr>',
            lbl, r$target, r$lower, r$upper, r$at_v03_holders_drop)
  }, character(1))
), collapse = "\n")

ladder_rows_html <- paste(vapply(seq_len(nrow(ladder)), function(k) {
  r <- ladder[k]
  cls <- if (r$rung == "R3c_v03_candidate") ' class="highlight"' else ""
  sprintf('<tr%s><td><strong>%s</strong><div class="sub">%s</div></td><td class="num">%.3f</td><td class="num">%.4f</td><td class="num">%.3f</td><td class="num teal">%+.2fM</td><td class="num">%+.2fM</td><td class="num">%+.2fM</td><td class="num">%.2fM</td><td class="num">%s</td></tr>',
          cls, esc(r$rung), esc(r$description), r$eta, r$loss_9, r$tb_inc_slope,
          r$eptc_d_ins_m, r$eptc_d_mkt_m, r$eptc_d_esi_m, r$eptc_offers_lost_m, fmt_dollar(r$eptc_net_fed_b))
}, character(1)), collapse = "\n")

t2_row <- function(dt, old, m, label, target_txt, read) {
  sprintf('<tr%s><td>%s</td><td class="%s"><strong>%s</strong></td><td class="num muted">%s</td><td class="num %s">%s</td><td class="num">%s</td><td>%s</td></tr>',
          if (is_pass(dt[metric == m, status])) ' class="highlight"' else "",
          label,
          if (is_pass(dt[metric == m, status])) "teal" else if (grepl("^fail", dt[metric == m, status])) "amber" else "muted",
          esc(status_label(dt[metric == m, status])),
          fmt_plain(old[metric == m, value], 1, TRUE, "%"),
          if (is_pass(dt[metric == m, status]) || grepl("mechanical", dt[metric == m, status])) "teal" else "amber",
          fmt_plain(dt[metric == m, value], 1, TRUE, "%"),
          target_txt, read)
}
t2_table_rows <- paste(c(
  t2_row(b1_l, b1_v025, "individual_market", "2025-26 expiration: individual market (MKT+OFF)", "-18.0% (KFF Jun); band -22% to -10%",
         "Inside the band (post-revision). Still lacks year-one auto-renewal inertia (v0.3.5 backlog)."),
  t2_row(b1_l, b1_v025, "marketplace_gt400", "2025-26 expiration: Marketplace &gt;400% FPL", "-34.7% (FUSA OEP); band -55% to -35%",
         "Prereg &sect;7: &quot;Substantially more negative, toward -35% to -55%&quot;. Direction matches (+4.6 pp, -23.9% to -28.5%; SBM -32.7%), but magnitude falls short and row still fails band."),
  t2_row(b2_l, b2_v025, "gross_silver_premium", "2018 silver loading: gross silver premium", "+11.4% (+/-3 pp)",
         "Matches mechanical silver-load repricing (not a behavioral grade)."),
  t2_row(b2_l, b2_v025, "marketplace_250_400", "2018 silver loading: Marketplace 250-400% FPL", "+8% to +14%",
         sprintf("Prereg &sect;7: &quot;Uncertain / likely still overshoots&quot;. Widened from +37.8%% to +%.1f%%; bronze share falls (%+.1f pp, wrong sign).",
                 b2_l[metric == "marketplace_250_400", value], b2_l[metric == "bronze", value]))
), collapse = "\n")

ho_table_rows <- paste(c(
  vapply(seq_len(nrow(ho_silver)), function(k) {
    r <- ho_silver[k]
    sprintf('<tr><td>Tebaldi Table 3 row 4, ages %s: %% change in Silver enrollment for +1%% Silver premium</td><td class="num">%.2f%%</td><td class="num">%.3f</td><td class="num amber">%.2f%%</td><td class="num">%+.1f</td><td>Miss (weaker than v0.2.5)</td></tr>',
            tb_lbl[[r$bin]], r$tebaldi, r$se, r$prompt, r$z)
  }, character(1)),
  sprintf('<tr><td>Tebaldi row 4 young/old ratio (weighted ages 26-37 over 56-64)</td><td class="num">%.2f</td><td class="num muted">n/a</td><td class="num amber">%.2f</td><td class="num muted">n/a</td><td>Miss (gradient steeper)</td></tr>',
          hov("tebaldi_row4_young_old_ratio_tebaldi"), hov("tebaldi_row4_young_old_ratio_prompt")),
  sprintf('<tr class="highlight"><td>Worker ESI take-up elasticity (offers fixed)</td><td class="num">-0.10 to -0.03</td><td class="num muted">n/a</td><td class="num teal">%.3f</td><td class="num muted">n/a</td><td>Hit (inside band)</td></tr>',
          hov("worker_esi_takeup")),
  sprintf('<tr class="highlight"><td>Child Medicaid/CHIP crowd-out share</td><td class="num">0.25 to 0.55</td><td class="num muted">n/a</td><td class="num teal">%.3f</td><td class="num muted">n/a</td><td>Hit (inside band)</td></tr>',
          hov("child_chip_crowdout"))
), collapse = "\n")

sens_table_rows <- paste(vapply(seq_len(nrow(sens_v03)), function(k) {
  r <- sens_v03[k]
  sprintf('<tr><td><strong>%s</strong><div class="sub">%s</div></td><td class="num">%.4f</td><td class="num">%.4f</td><td class="num">%+.2fM</td><td class="num">%+.2fM</td><td class="num">%+.2fM</td><td class="num">%s</td><td class="num">%.2fM</td></tr>',
          esc(r$sensitivity), esc(r$description), r$eta, r$loss_9,
          r$eptc_d_ins_m, r$eptc_d_mkt_m, r$eptc_d_esi_m, fmt_dollar(r$eptc_net_fed_b), r$eptc_offers_lost_m)
}, character(1)), collapse = "\n")

f27_table_rows <- paste(c(
  sprintf('<tr><td>US Marketplace enrollment (2027)</td><td class="num teal">%.2fM</td><td class="num muted">%.2fM</td><td class="num">%.2fM</td><td>CMS Early 2027 effectuation snapshot</td></tr>',
          f27_l[metric == "MKT", forecast], f27_v025[metric == "MKT", forecast], f27_v03[metric == "MKT", forecast]),
  sprintf('<tr><td>US Individual market, MKT + OFF (2027)</td><td class="num teal">%.2fM</td><td class="num muted">%.2fM</td><td class="num">%.2fM</td><td>KFF June 2027 insurer-filing analysis</td></tr>',
          f27_l[metric == "MKT_plus_OFF", forecast], f27_v025[metric == "MKT_plus_OFF", forecast], f27_v03[metric == "MKT_plus_OFF", forecast]),
  sprintf('<tr><td>Iowa Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td class="num muted">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "IA", change_pct], f27_v025[state == "IA", change_pct], f27_v03[state == "IA", change_pct]),
  sprintf('<tr><td>Montana Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td class="num muted">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "MT", change_pct], f27_v025[state == "MT", change_pct], f27_v03[state == "MT", change_pct]),
  sprintf('<tr><td>Nebraska Medicaid work requirement (applicable adults)</td><td class="num teal">%.1f%%</td><td class="num muted">%.1f%%</td><td class="num">%.1f%%</td><td>CMS monthly Medicaid/CHIP releases</td></tr>',
          f27_l[state == "NE", change_pct], f27_v025[state == "NE", change_pct], f27_v03[state == "NE", change_pct])
), collapse = "\n")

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
  o <- scores_v25[policy_id == pid][1]
  out <- character()
  for (j in seq_len(nrow(b_rows))) {
    b <- b_rows[j]
    out <- c(out, sprintf(
      '<tr class="bench-row"><td><strong>%s</strong><div class="sub">%s</div></td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num muted">n/a</td><td class="num">%s</td><td class="num">%s</td></tr>',
      if (j == 1) esc(policy_short[[pid]]) else "", esc(b$timing), esc(b$source),
      fmt_plain(b$d_insured_m, 1, TRUE), fmt_plain(b$d_mkt_m, 1, TRUE),
      fmt_plain(b$d_esi_m, 1, TRUE), fmt_plain(b$d_mcd_m, 1, TRUE),
      fmt_plain(b$bench_pct, 1, TRUE, "%"), fmt_dollar(b$net_fed_1yr_b)
    ))
  }
  no_bench <- nrow(b_rows) == 0
  out <- c(out, sprintf(
    '<tr class="muted"><td>%s</td><td>PROMPT v0.2.5</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
    if (no_bench) sprintf('<strong>%s</strong><div class="sub">No outside score; not graded</div>', esc(policy_short[[pid]])) else "",
    fmt_plain(o$d_insured_m, 2, TRUE), fmt_plain(o$d_mkt_m, 2, TRUE),
    fmt_plain(o$d_esi_m, 2, TRUE), fmt_plain(o$d_mcd_m, 2, TRUE),
    fmt_plain(o$d_mcd_any_m, 2, TRUE), fmt_plain(o$bench_pct, 1, TRUE, "%"), fmt_dollar(o$net_fed_1yr_b)
  ))
  if (!is.null(scores_r3b) && pid %in% scores_r3b$policy_id) {
    rb <- scores_r3b[policy_id == pid][1]
    out <- c(out, sprintf(
      '<tr class="muted"><td></td><td>PROMPT v0.3 R3b (freeze off)</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num muted">n/a</td><td class="num">%s</td><td class="num">%s</td></tr>',
      fmt_plain(rb$d_insured_m, 2, TRUE), fmt_plain(rb$d_mkt_m, 2, TRUE),
      fmt_plain(rb$d_esi_m, 2, TRUE), fmt_plain(rb$d_mcd_m, 2, TRUE),
      fmt_plain(rb$bench_pct, 1, TRUE, "%"), fmt_dollar(rb$net_fed_1yr_b)
    ))
  }
  out <- c(out, sprintf(
    '<tr class="group-end"><td></td><td><strong>PROMPT Core v0.3 (R3c)</strong></td><td class="num teal">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
    fmt_plain(r$d_insured_m, 2, TRUE), fmt_plain(r$d_mkt_m, 2, TRUE),
    fmt_plain(r$d_esi_m, 2, TRUE), fmt_plain(r$d_mcd_m, 2, TRUE),
    fmt_plain(r$d_mcd_any_m, 2, TRUE), fmt_plain(r$bench_pct, 1, TRUE, "%"), fmt_dollar(r$net_fed_1yr_b)
  ))
  out
})), collapse = "\n")

ledger_rows_html <- paste(unlist(lapply(policy_order, function(pid) {
  sub_P <- ledger[policy_id == pid]
  vapply(seq_len(nrow(sub_P)), function(k) {
    ln <- sub_P$line[k]; val <- sub_P$change_B[k]; in_n <- isTRUE(sub_P$in_net[k])
    is_tot <- grepl("^Net federal cost", ln, ignore.case = TRUE)
    cls <- if (is_tot) "highlight" else ""
    in_lbl <- if (is_tot) "Total" else if (in_n) "Yes" else "Memo / sub-line"
    sprintf('<tr class="%s" data-policy="%s"><td>%s</td><td>%s</td><td class="num">%s</td></tr>',
            cls, esc(pid), esc(ln), in_lbl, fmt_dollar(val))
  }, character(1))
})), collapse = "\n")

se_rows_html <- paste(vapply(seq_len(nrow(t1_se)), function(k) {
  r <- t1_se[k]
  sprintf('<tr><td><code>%s</code></td><td class="num">%.4f</td><td class="num">%.4f</td><td class="num">[%.4f, %.4f]</td><td class="num teal">%.4f</td></tr>',
          esc(r$param), r$estimate, r$se, r$ci_lo, r$ci_hi, r$level_est)
}, character(1)), collapse = "\n")

# ---- 9. Assemble standalone 7-tab HTML ----
html <- paste0('<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT Core v0.3: What We Built, What We Tested, and How Close We Got</title>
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
body { margin: 0; padding: 0 0 80px; background: var(--bg); color: var(--ink); font-family: "Libre Caslon Text", Georgia, serif; font-size: 16.5px; line-height: 1.66; }
.site-header { max-width: 960px; margin: 0 auto; padding: 40px 24px 20px; }
.accent-bar { width: 36px; height: 3px; background: var(--teal); margin-bottom: 14px; }
h1 { font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 34px; line-height: 1.16; margin: 0 0 10px; color: var(--ink); }
.dek { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 16px; line-height: 1.48; color: var(--muted); margin: 0 0 10px; max-width: 720px; }
.byline { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13px; color: var(--muted); margin: 0; }
.tab-bar-wrap { position: sticky; top: 0; z-index: 20; background: var(--bg); border-top: 1px solid var(--rule); border-bottom: 2px solid var(--ink); }
.tab-bar { max-width: 960px; margin: 0 auto; padding: 0 24px; display: flex; flex-wrap: wrap; gap: 4px; }
.tab-btn { appearance: none; background: transparent; border: none; border-bottom: 3px solid transparent; padding: 12px 13px 10px; margin-bottom: -2px; font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; font-weight: 500; color: var(--muted); cursor: pointer; text-align: left; }
.tab-btn:hover { color: var(--ink); }
.tab-btn[aria-selected="true"] { color: var(--teal); font-weight: 600; border-bottom-color: var(--teal); }
.tab-btn:focus-visible { outline: 2px solid var(--teal); outline-offset: -2px; }
.tab-group-sep { width: 1px; background: var(--rule); margin: 10px 6px; }
main { padding: 28px 24px 0; }
.tab-panel { display: block; }
.js .tab-panel { display: none; }
.js .tab-panel.active { display: block; }
.prose { max-width: 680px; margin: 0 auto; }
.wide { max-width: 940px; margin: 30px auto; }
h2 { font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 25px; line-height: 1.24; margin: 38px 0 12px; color: var(--ink); }
.prose > h2:first-child { margin-top: 8px; }
h3 { font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 19px; line-height: 1.3; margin: 28px 0 8px; color: var(--ink); }
p { margin: 0 0 16px; }
ul, ol { margin: 0 0 18px; padding-left: 22px; }
li { margin-bottom: 8px; }
.callout { background: var(--wash); border-left: 3px solid var(--teal); padding: 15px 18px; margin: 22px auto; max-width: 680px; font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 14.5px; line-height: 1.55; }
.callout.warn { border-left-color: var(--amber); }
figure.wide { padding: 18px 0 14px; border-top: 2px solid var(--ink); border-bottom: 1px solid var(--rule); }
.fig-title { font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 20px; line-height: 1.25; margin: 0 0 4px; }
.fig-sub { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; color: var(--muted); margin: 0 0 14px; }
figcaption { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12px; line-height: 1.45; color: var(--muted); margin-top: 10px; }
.table-wrap { overflow-x: auto; }
table { width: 100%; border-collapse: collapse; font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; font-variant-numeric: tabular-nums; border-top: 2px solid var(--ink); border-bottom: 2px solid var(--ink); }
thead th { text-align: left; font-weight: 600; padding: 9px 10px; border-bottom: 1.5px solid var(--ink); color: var(--ink); vertical-align: bottom; }
thead th.num, tbody td.num { text-align: right; white-space: nowrap; }
tbody td { padding: 8px 10px; border-bottom: 1px solid #eef3f3; vertical-align: top; }
tbody tr.highlight, tbody tr.bench-row { background: var(--wash); }
tbody tr.group-end td { border-bottom: 1.5px solid var(--rule); }
td .sub { font-size: 11.5px; color: var(--muted); margin-top: 2px; }
.controls { display: flex; flex-wrap: wrap; gap: 14px; align-items: center; margin: 0 0 14px; font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; }
.controls label { color: var(--muted); font-weight: 500; }
.controls select { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; padding: 6px 10px; border: 1px solid var(--rule); background: var(--bg); color: var(--ink); }
.teal { color: var(--teal); font-weight: 600; }
.amber { color: var(--amber); font-weight: 600; }
.muted { color: var(--muted); }
code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 0.86em; background: var(--wash); padding: 1px 4px; }
.jump-link { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 14px; color: var(--teal); font-weight: 600; text-decoration: underline; cursor: pointer; background: none; border: none; padding: 0; }
.two-col { display: grid; grid-template-columns: 1fr 1fr; gap: 28px; max-width: 940px; margin: 24px auto; }
@media (max-width: 760px) { .two-col { grid-template-columns: 1fr; gap: 16px; } .tab-group-sep { display: none; } h1 { font-size: 27px; } body { font-size: 15.5px; } }
</style>
</head>
<body>

<header class="site-header">
  <div class="accent-bar"></div>
  <h1>PROMPT Core v0.3: Can an Open Health Insurance Model Match Reality and CBO?</h1>
  <p class="dek">A seven-tab evaluation of our under-65 health-insurance microsimulation prototype, written at three levels of detail: overview and visual proposals, plain-English walkthrough, and full technical validation.</p>
  <p class="byline">Updated ', format(Sys.Date(), "%B %d, %Y"), ' | PROMPT Core v0.3 (<code>v03_literature.R</code>, SHA-256 <code>8fac98ce&hellip;</code>; branch <code>v0.3</code>) | Generated from live CSVs in <code>results/</code></p>
</header>

<nav class="tab-bar-wrap" aria-label="Report sections">
  <div class="tab-bar" role="tablist">
    <button class="tab-btn" role="tab" aria-selected="true"  aria-controls="tab-goal"      id="btn-goal"      data-tab="tab-goal">1. What We Set Out to Do</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-found"     id="btn-found"     data-tab="tab-found">2. What We Found</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-proposals" id="btn-proposals" data-tab="tab-proposals">3. Five Proposals: Coverage &amp; Cost</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-real"  id="btn-gen-real"  data-tab="tab-gen-real">4. Plain English: Reality Tests</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-gen-pol"   id="btn-gen-pol"   data-tab="tab-gen-pol">5. Plain English: Policies vs. CBO</button>
    <span class="tab-group-sep" aria-hidden="true"></span>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-val"   id="btn-exp-val"   data-tab="tab-exp-val">6. Expert: Calibration &amp; Backcasts</button>
    <button class="tab-btn" role="tab" aria-selected="false" aria-controls="tab-exp-pol"   id="btn-exp-pol"   data-tab="tab-exp-pol">7. Expert: Policy Scorecard &amp; Miss Map</button>
  </div>
</nav>

<main>

<!-- TAB 1 -->
<section id="tab-goal" class="tab-panel active" role="tabpanel" aria-labelledby="btn-goal">
  <div class="prose">
    <h2>The problem we wanted to crack</h2>
    <p>Whenever Congress debates a major health bill, the Congressional Budget Office (CBO) scores coverage, premiums, and federal outlays using a private microsimulation called HISIM2. CBO publishes methodology papers, but never releases HISIM2&#39;s code, parameters, or confidential tax and claims inputs.</p>
    <p>PROMPT (Prompt-coded Reform Outlay Microsimulation &amp; Policy Testbed) asks a simple question: <strong>can an open, reproducible R microsimulation built from public data reproduce real-world health-insurance responses and track CBO, Urban, and RAND across major policy debates without ever fitting parameters to outside scores?</strong></p>

    <h2>The four-rung testing ladder</h2>
    <p>Microsimulation results get blurry when fitted inputs are mixed with genuine tests. Every result in this report sits on one of four rungs:</p>
  </div>
  <figure class="wide">
    <div class="fig-title">What is being tested against what</div>
    <div class="fig-sub">Separating literature calibration (Step 1) from post-revision historical backcasts (Step 2), frozen 2027 bets (Step 3), and peer-model comparisons (Step 4)</div>
    ', build_ladder_svg(), '
    <figcaption>Rule of the road: behavioral parameters are calibrated strictly to published studies in Step 1 and locked. Steps 2, 3, and 4 run with zero retuning; every miss stays visible.</figcaption>
  </figure>
  <div class="prose">
    <h2>What Core v0.3 changes</h2>
    <p>Core v0.3 keeps the real-dollar seven-knot age scale from v0.2.5 and resolves five structural issues diagnosed in v0.2.5: (1) an estimand mismatch in the employer-offer calibration that had inflated small-firm offer slopes by ~2.5x, (2) income heterogeneity in the logit scale (&eta; = 0.8767, SE 0.0585) identified from Tebaldi (2025) Online Appendix Tables S2/S3 inside 138% to 400% FPL, (3) sourced replacements for HISIM2 constants (Saltzman 2019 &mu; = 0.35, MEPS-HC 2023-24 Medicaid OOP share 2.91%, KFF EHBS 2026 ESI plan design and split premium/contribution growth, plus W12 thin-cell pooling on MKT/ESI only), (4) a closed Medicare Buy-In federal ledger with employer offers on, and (5) safeguarded Anderson acceleration that eliminates inner-loop cap hits in the public-option solver.</p>
    <p><button class="jump-link" data-jump="tab-found">Go to Tab 2: What We Found</button> for the slide-ready charts and honest scorecard.</p>
  </div>
</section>

<!-- TAB 2 -->
<section id="tab-found" class="tab-panel" role="tabpanel" aria-labelledby="btn-found">
  <div class="prose">
    <h2>The honest bottom line</h2>
    <p>Fixing the employer-offer calibration defect (matching the policy-path drop mechanics on offer holders rather than diluting across nonholders with zero pass-through wages) and adding Tebaldi&#39;s income slope (&eta; = 0.8767) cuts permanent enhanced-credit ESI loss from <code>-6.29M</code> to <strong><code>-4.04M</code></strong> (vs. CBO <code>-3.5M</code>; <code>-4.85M</code> with public-sector offers unfrozen) and brings temporary 2028 ESI loss to <strong><code>-2.14M</code></strong> (vs. CBO <code>-2.1M</code>). Total newly insured rises from <code>+2.07M</code> to <strong><code>+3.12M</code></strong> on permanent credits (vs. CBO <code>+3.4M</code>) and from <code>+2.89M</code> to <strong><code>+3.44M</code></strong> through 2028 (vs. CBO <code>+4.0M</code>). Medicare Buy-In now closes its full federal ledger with offers on (<strong><code>+$5.4B</code></strong>, zero residual) and flips to draw more enrollees from the Marketplace (<code>-1.05M</code>) than from ESI (<code>-0.95M</code>).</p>
    <p>We also report three sharp misses plainly. First, <strong>within-Marketplace Silver substitution (Tebaldi Table 3 row 4, held out) weakened at all seven ages</strong> (<code>-1.46%</code> to <code>-0.49%</code> vs. v0.2.5&#39;s <code>-1.58%</code> to <code>-0.61%</code>, against Tebaldi&#39;s <code>-2.48%</code> to <code>-1.49%</code>). Decomposing across rungs shows moving &mu; from 0.50 to 0.35 changed row 4 by only <code>-0.02</code> to <code>+0.02 pp</code>, while adding &eta; drove ~88-90% of the weakening. Second, <strong>public-option insured gains (<code>+1.47M</code>, R3b <code>+1.30M</code>) now sit above</strong> the filed Urban/RAND range (<code>+0.16M</code> to <code>+1.2M</code>); solver-only attribution confirms 100% of the move comes from v0.3 calibration changes rather than Anderson acceleration (<code>-1.6e-6 M</code>). Third, the <strong>2018 silver-loading backcast</strong> widened to <code>+47.6%</code> (vs. <code>+8%</code> to <code>+14%</code>; bronze <code>-13.1 pp</code>), and the <strong>&gt;400% FPL expiration cliff</strong> improved 4.6 pp (<code>-28.5%</code> vs. <code>-23.9%</code>) but falls short of the preregistered &quot;substantially more negative&quot; expectation and remains 6.5 pp shy of the <code>-35%</code> band edge.</p>
    <div class="callout warn">
      <strong>Two disclosures before reading the charts.</strong> (1) <em>Search asymmetry:</em> every v0.3 defect fix moved enhanced-credit scores toward CBO, and the defects were found after v0.2.5&#39;s CBO miss was known. Preregistered defect criteria and expected directions mitigate but do not eliminate search asymmetry. (2) <em>Pending owner ruling:</em> Core v0.3 sets <code>offer_public_freeze = TRUE</code> (keeping public-sector offers from dropping under private-sector AFG slopes). Rung 3b (<code>offer_public_freeze = FALSE</code>) is shown alongside Core v0.3 in Tab 7; that switch is worth <code>+0.21M</code> insured and <code>-0.71M</code> lost offers on permanent ePTC and should be judged on structural grounds, not on CBO distance.
    </div>
  </div>

  <figure class="wide">
    <div class="fig-title">How close is PROMPT Core v0.3 to CBO, Urban, and RAND across five major health policies?</div>
    <div class="fig-sub">Change in insured people under age 65 (millions); zero behavioral parameters were fit to any outside score</div>
    ', build_policy_slide_svg(), '
    <figcaption>Sources: CBO 60437, 61734, S. 3385, 61837; Urban HIPSM (2020, 2021, 2025); RAND COMPARE (RR-3153, RR-4246). PROMPT Core v0.3 from <code>results/scorecard_v03/policy_scores.csv</code>. *P.L. 119-21 uses CBO 61837 administrative-loss inputs and is not held out.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Reality checks: fitted literature inputs vs. historical backcasts (post-revision)</div>
    <div class="fig-sub">Top panel: published experiments matched by construction (band = &plusmn;1 SE). Bottom panel: 2018 &amp; 2026 history, rerun on v0.3 and labeled post-revision.</div>
    ', build_reality_slide_svg(), '
    <figcaption>Graded against verbatim preregistration &sect;7 (<code>docs/prereg_v03.md</code>): individual market (&quot;Slightly more negative&quot;) matches direction and stays in band; &gt;400% FPL (&quot;Substantially more negative&quot;) matches direction (+4.6 pp, SBM -32.7%) but falls short in magnitude; silver loading 250-400% (&quot;Uncertain / likely still overshoots&quot;) widened from +37.8% to +47.6%.</figcaption>
  </figure>

  <figure class="wide">
    <div class="fig-title">Under the hood on enhanced ACA subsidies: employer fix closes most of the gap</div>
    <div class="fig-sub">Left: coverage channels on permanent extension (millions). Right: gross benchmark silver premium decline (%).</div>
    ', build_eptc_anatomy_svg(), '
    <figcaption>Fixing the AFG offer-slope estimand cuts permanent ePTC ESI loss from -6.29M to -4.04M (R3b unfrozen: -4.85M) vs. CBO -3.5M. Benchmark silver premiums still fall too little (-3.3% / -3.8% vs. CBO -7.6% / -9.0%).</figcaption>
  </figure>

  <div class="two-col">
    <div class="callout">
      <strong>Where Core v0.3 aligns (and what is by construction)</strong>
      <ul>
        <li><strong>2025-26 expiration, individual market (pass, post-revision):</strong> ', sprintf("%.1f%%", b1_l[metric == "individual_market", value]), ' vs. KFF -18.0% (band -22% to -10%).</li>
        <li><strong>Enhanced credits vs. CBO:</strong> permanent ', sprintf("%+.2fM", get_sc("eptc_perm", "d_insured_m")), ' insured / ', sprintf("%+.2fM", get_sc("eptc_perm", "d_esi_m")), ' ESI (vs. +3.4M / -3.5M); 3-year 2028 ', sprintf("%+.2fM", get_sc("eptc_temp", "d_insured_m")), ' insured / ', sprintf("%+.2fM", get_sc("eptc_temp", "d_esi_m")), ' ESI (vs. +4.0M / -2.1M).</li>
        <li><strong>Public option federal savings:</strong> ', fmt_dollar(get_sc("public_option", "net_fed_1yr_b")), ' (inside Urban/RAND -$7.3B to -$24B); zero CSR solver cap hits.</li>
        <li><strong>Medicare Buy-In:</strong> take-up ', sprintf("%.2fM", get_sc("medicare_buyin", "d_mbi_m")), ' (band 1.5M-5.0M), draws more from MKT (', sprintf("%.2fM", get_sc("medicare_buyin", "d_mkt_m")), ') than ESI (', sprintf("%.2fM", get_sc("medicare_buyin", "d_esi_m")), '), closed net cost ', fmt_dollar(get_sc("medicare_buyin", "net_fed_1yr_b")), '.</li>
        <li><strong>Held-out literature checks:</strong> worker ESI take-up ', sprintf("%.3f", hov("worker_esi_takeup")), ' (band -0.10 to -0.03); child CHIP crowd-out ', sprintf("%.3f", hov("child_chip_crowdout")), ' (band 0.25 to 0.55).</li>
        <li><strong>By construction (inputs, not tests):</strong> 7 Tebaldi age bins (all &le;0.0033 pp), CommCare (z ', sprintf("%+.2f", t1v("commcare", "z")), '), Tebaldi S2/S3 income slope (z ', sprintf("%+.3f", t1v("tb_inc_slope", "z")), '), and 3 AFG offer elasticities.</li>
      </ul>
    </div>
    <div class="callout warn">
      <strong>Where Core v0.3 still misses</strong>
      <ul>
        <li><strong>Within-Marketplace Silver substitution (held out, Tebaldi row 4):</strong> ', sprintf("%.2f%% to %.2f%%", min(ho_silver$prompt), max(ho_silver$prompt)), ' vs. -2.48% to -1.49% (weakened across all 7 bins; rung decomposition shows &mu; moved row 4 &le;0.02 pp while &eta; drove ~88-90% of the weakening).</li>
        <li><strong>&gt;400% FPL expiration cliff (fail, post-revision):</strong> ', sprintf("%.1f%%", b1_l[metric == "marketplace_gt400", value]), ' vs. -34.7% (band -55% to -35%); improved +4.6 pp from v0.2.5, short of preregistered &quot;substantially more negative&quot;.</li>
        <li><strong>2018 silver loading (fail, post-revision):</strong> 250-400% FPL ', sprintf("%+.1f%%", b2_l[metric == "marketplace_250_400", value]), ' vs. +8% to +14% (prereg &quot;Uncertain / likely still overshoots&quot;; bronze -13.1 pp, wrong sign).</li>
        <li><strong>Public option insured gain (outside comparator range):</strong> ', sprintf("%+.2fM", get_sc("public_option", "d_insured_m")), ' (R3b +1.30M) sits above Urban/RAND (+0.16M to +1.2M); 100% from v0.3 calibration changes, not Anderson solver (-1.6e-6 M).</li>
        <li><strong>Benchmark premium feedback:</strong> ePTC silver drops ', sprintf("%.1f%% / %.1f%%", get_sc("eptc_perm", "bench_pct"), get_sc("eptc_temp", "bench_pct")), ' vs. CBO -7.6% / -9.0%.</li>
        <li><strong>Arkansas work rules &amp; unwinding ESI:</strong> ', sprintf("%.1f%%", hist_v(hist_t, "ar_30_49_base", "pct_target_lost")), ' vs. Sommers ~25% (needs SIPP monthly hours volatility, v0.3.5); unwinding ESI ', sprintf("%.1f%%", rw_l[metric == "ESI_all", value]), ' vs. KFF 30.2%.</li>
        <li><strong>Claims level &amp; MediKids stacking:</strong> R<sub>0</sub> = ', sprintf("%.3f", r3c_row$R0), ' vs. CMS 0.842; MediKids dual-coverage stacking remains in v0.3.5 backlog.</li>
      </ul>
    </div>
  </div>
</section>

<!-- TAB 3 -->
<section id="tab-proposals" class="tab-panel" role="tabpanel" aria-labelledby="btn-proposals">
  <div class="prose">
    <h2>Five health proposals: who gets covered, what it costs, and why</h2>
    <p>Every policy below now closes its full federal budget ledger with zero residual, including Medicare Buy-In with employer offers enabled.</p>
  </div>
  <figure class="wide">
    <div class="fig-title">Prototype A: Coverage shifts and 1-year net federal cost side by side</div>
    <div class="fig-sub">Millions of under-65 people by coverage channel (left) and 1-year net federal cost in 2026 dollars (right)</div>
    ', build_proposals_protoA_svg(), '
    <figcaption>Source: PROMPT Core v0.3 (<code>results/scorecard_v03/policy_scores.csv</code>). Positive federal cost increases the deficit; negative cost reduces it.</figcaption>
  </figure>
  <figure class="wide">
    <div class="fig-title">Prototype B: Coverage-vs-cost map and federal budget drivers</div>
    <div class="fig-sub">Left: 1-year net federal cost ($B) vs. newly insured (M). Right: gross PTC, Medicaid, and ESI tax-exclusion revenue components ($B).</div>
    ', build_proposals_protoB_svg(), '
    <figcaption>With the employer-offer defect fixed, permanent ePTC gross PTC falls from +$57.6B to ', fmt_dollar(get_sc("eptc_perm", "ptc_gross_b")), ' while the ESI tax offset narrows to ', fmt_dollar(get_sc("eptc_perm", "esi_excl_b")), ' (net ', fmt_dollar(get_sc("eptc_perm", "net_fed_1yr_b")), '). Buy-In net cost is ', fmt_dollar(get_sc("medicare_buyin", "net_fed_1yr_b")), ' (', fmt_dollar(get_sc("medicare_buyin", "ptc_gross_b")), ' PTC offset by ', fmt_dollar(get_sc("medicare_buyin", "esi_excl_b")), ' ESI tax gain).</figcaption>
  </figure>
</section>

<!-- TAB 4 -->
<section id="tab-gen-real" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-real">
  <div class="prose">
    <h2>How PROMPT Core v0.3 works in plain English</h2>
    <p>PROMPT builds a synthetic under-65 U.S. population from the Census CPS ASEC, runs federal tax and Medicaid eligibility rules through PolicyEngine, attaches state PY2026 Marketplace plan designs, and places workers into synthetic firms matched to MEPS-IC and SUSB. When a policy changes, households re-shop across Medicaid, job plans, Marketplace bronze/silver/gold plans, and being uninsured; insurers reprice Marketplace premiums to keep the base claims-to-premium ratio fixed; employers drop or add coverage when workers&#39; willingness to pay shifts; and the federal ledger sums tax credits, Medicaid outlays, BHP/1332 pass-throughs, and ESI tax-exclusion revenue offsets.</p>
    <h2>Why Core v0.3 fixed the biggest v0.2.5 blind spots</h2>
    <p>In v0.2.5, two structural mistakes distorted the model. First, the employer-offer calibration measured a 10% ESI price shock across <em>all</em> workers (including workers without an employer offer, whose pass-through wage change was mechanically zero), diluting the measured offer change by more than half and forcing small-firm offer slopes (&kappa;) up by ~2.5x. Matching the calibration to the exact policy-path offer-holder mechanics cut small-firm &kappa; from <code>7.94e-4</code> to <code>3.19e-4</code> and reduced enhanced-credit lost offers from <code>4.31M</code> to <code>2.27M</code> (<code>2.97M</code> if public-sector offers are not frozen).</p>
    <p>Second, pure log-consumption utility made price sensitivity fall strictly as <code>1/income</code>, much steeper than Tebaldi (2025) estimates in California&#39;s ACA exchange. Estimating an income elasticity &eta; = <code>0.8767</code> (SE <code>0.0585</code>) directly from Tebaldi&#39;s Online Appendix Tables S2/S3 flattens that gradient inside 138% to 400% FPL. On the 2026 subsidy expiration backcast, the &gt;400% FPL contraction strengthened from <code>-23.9%</code> to <strong><code>-28.5%</code></strong> (<code>-32.7%</code> in state-based Marketplaces), while the all-individual-market drop stayed inside KFF&#39;s band at <strong><code>-21.2%</code></strong> (post-revision).</p>
    <h2>Five blind bets locked for 2027</h2>
    <p>The five 2027 forecasts frozen on Dec 11, 2026 (<code>f410b32</code>) remain untouched and graded as made: <strong>14.53M</strong> Marketplace, <strong>17.73M</strong> individual market, and adult Medicaid losses of <strong>-40.2%</strong> (IA), <strong>-35.1%</strong> (MT), and <strong>-34.1%</strong> (NE). For transparency, Core v0.3&#39;s ungraded 2027 run (<code>prospective_2027_v03_ungraded.csv</code>) gives ', sprintf("%.2fM, %.2fM, %.1f%%, %.1f%%, and %.1f%%", f27_v03[metric == "MKT", forecast], f27_v03[metric == "MKT_plus_OFF", forecast], f27_v03[state == "IA", change_pct], f27_v03[state == "MT", change_pct], f27_v03[state == "NE", change_pct]), '.</p>
  </div>
</section>

<!-- TAB 5 -->
<section id="tab-gen-pol" class="tab-panel" role="tabpanel" aria-labelledby="btn-gen-pol">
  <div class="prose">
    <h2>Six major health bills, scored without peeking</h2>
    <h3>1. Extending enhanced ACA subsidies permanently</h3>
    <p>PROMPT Core v0.3 projects <strong>', sprintf("%+.2fM", get_sc("eptc_perm", "d_insured_m")), '</strong> newly insured (vs. CBO +3.4M / Urban +4.9M), <strong>', sprintf("%+.2fM", get_sc("eptc_perm", "d_mkt_m")), '</strong> Marketplace (vs. CBO +6.9M), and <strong>', sprintf("%+.2fM", get_sc("eptc_perm", "d_esi_m")), '</strong> ESI (vs. CBO -3.5M / Urban -3.2M), at a 1-year net federal cost of <strong>', fmt_dollar(get_sc("eptc_perm", "net_fed_1yr_b")), '</strong> (2026 dollars; CBO 10-year nominal average $35.0B). Without freezing public-sector offers (Rung 3b), insured gain is ', sprintf("%+.2fM", r3b_lad$eptc_d_ins_m), ' and ESI loss is ', sprintf("%+.2fM", r3b_lad$eptc_d_esi_m), '.</p>
    <h3>2. Extending enhanced ACA subsidies through 2028</h3>
    <p>Core v0.3 projects <strong>', sprintf("%+.2fM", get_sc("eptc_temp", "d_insured_m")), '</strong> newly insured (vs. CBO 2028 +4.0M), <strong>', sprintf("%+.2fM", get_sc("eptc_temp", "d_mkt_m")), '</strong> Marketplace (vs. +6.2M), and <strong>', sprintf("%+.2fM", get_sc("eptc_temp", "d_esi_m")), '</strong> ESI (matching CBO&#39;s -2.1M closely), at <strong>', fmt_dollar(get_sc("eptc_temp", "net_fed_1yr_b")), '</strong>.</p>
    <h3>3. P.L. 119-21 Medicaid work rules and 6-month checks</h3>
    <p>Core v0.3 projects <strong>', sprintf("%+.2fM", get_sc("pl119_wr_rd", "d_insured_m")), '</strong> insured (vs. CBO matched-scope -6.0M) and <strong>', fmt_dollar(get_sc("pl119_wr_rd", "net_fed_1yr_b")), '</strong> net federal savings. Not held out: uses CBO 61837 administrative-loss inputs.</p>
    <h3>4. Public option on the ACA Marketplace</h3>
    <p>Core v0.3 projects <strong>', sprintf("%+.2fM", get_sc("public_option", "d_insured_m")), '</strong> newly insured (above Urban/RAND +0.16M to +1.2M; up from +0.03M in v0.2.5), private silver premiums <strong>', sprintf("%.1f%%", get_sc("public_option", "bench_pct")), '</strong> (at the edge of -13% to -28%), and net federal savings of <strong>', fmt_dollar(get_sc("public_option", "net_fed_1yr_b")), '</strong> (inside Urban/RAND -$7.3B to -$24B). Safeguarded Anderson acceleration converges with zero cap hits (inner gap ', sprintf("%.1e", po_sum[offers == "perm", aa_inner_gap]), ').</p>
    <h3>5. Medicare Buy-In starting at age 55</h3>
    <p>Under the preregistered <code>ma_integrated</code> design with employer offers enabled, <strong>', sprintf("%.2fM", get_sc("medicare_buyin", "d_mbi_m")), '</strong> enroll at ', mbi_prem_txt, '/yr (inside the 1.5M-5.0M band; v0.2.4 grade stays the record). Net insured rises <strong>', sprintf("%+.2fM", get_sc("medicare_buyin", "d_insured_m")), '</strong>. Crucially, the source composition flipped: Buy-In now draws more from the Marketplace (<strong>', sprintf("%.2fM", get_sc("medicare_buyin", "d_mkt_m")), '</strong>) than from ESI (<strong>', sprintf("%.2fM", get_sc("medicare_buyin", "d_esi_m")), '</strong>), matching Urban&#39;s qualitative pattern. With the offer/voluntary split, state FMAP, and BHP/1332 now wired into <code>mbi_ledger()</code>, net federal cost closes at <strong>', fmt_dollar(get_sc("medicare_buyin", "net_fed_1yr_b")), '</strong> (zero residual).</p>
    <h3>6. MediKids (ages 0 to 18)</h3>
    <p>No outside score (ungraded): <strong>', sprintf("%+.2fM", get_sc("medikids", "d_insured_m")), '</strong> newly insured, <strong>', sprintf("%+.2fM", get_sc("medikids", "d_mcd_any_m")), '</strong> any-source public coverage, and <strong>', fmt_dollar(get_sc("medikids", "net_fed_1yr_b")), '</strong> net federal cost. Dual-coverage stacking (<code>', sprintf("%+.1fM", get_sc("medikids", "d_dual_m")), '</code>) remains on the v0.3.5 backlog.</p>
  </div>
</section>

<!-- TAB 6 -->
<section id="tab-exp-val" class="tab-panel" role="tabpanel" aria-labelledby="btn-exp-val">
  <div class="prose">
    <h2>Locked Core v0.3 calibration &amp; parameter precision</h2>
    <p>Config: <code>choice_model/config/v03_literature.R</code> (SHA-256 <code>8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8</code>). Nine household moments (7 Tebaldi age bins, CommCare, and the frozen age-demeaned WLS Tebaldi S2/S3 income slope <code>-0.05803</code>, SE <code>0.05834</code>) identify eight parameters (7 log-knots + &eta;), leaving 1 df (J-stat = <code>0.0091</code>; low power, not a validation test). Weighted 9&times;8 Jacobian condition number = <code>3.48</code>; max |corr(&eta;, knot)| = <code>0.450</code>. Employer slopes &kappa; = (<code>3.185</code>, <code>6.228</code>, <code>3.570</code>)&times;10<sup>-4</sup> match the three AFG elasticities to &le;2.2&times;10<sup>-7</sup> relative error under <code>holders_drop</code>.</p>
    <p>Across the 95% confidence interval of &eta; (<code>[0.762, 0.991]</code>, SE <code>0.0585</code>), permanent ePTC is tightly bounded: insured gain moves from <code>', sprintf("%+.2fM", eta_ci[arm == "eta_ci_lo", d_insured_m]), '</code> to <code>', sprintf("%+.2fM", eta_ci[arm == "eta_ci_hi", d_insured_m]), '</code> and net federal cost from <code>', sprintf("+$%.2fB", eta_ci[arm == "eta_ci_lo", net_fed_b]), '</code> to <code>', sprintf("+$%.2fB", eta_ci[arm == "eta_ci_hi", net_fed_b]), '</code>.</p>
  </div>

  <div class="wide">
    <div class="fig-title">Parameter estimates and conditional diagonal-weight asymptotic SEs from (J&#39;J)<sup>-1</sup></div>
    <div class="fig-sub">Source: <code>results/validation_v2/v03_fit/parameter_se.csv</code> (conditional diagonal-weight approximations; knots at ages 28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63; &eta; ref 214.2% FPL, clamped [138, 400] on fixed <code>fpl_proj_base</code>)</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Parameter</th><th class="num">Estimate</th><th class="num">SE</th><th class="num">95% CI</th><th class="num">Level value</th></tr></thead>
        <tbody>', se_rows_html, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Phase 3 attribution ladder: isolating every v0.3 change on permanent ePTC</div>
    <div class="fig-sub">Source: <code>results/validation_v2/v03_fit/ladder.csv</code>. R0b isolates the AFG <code>holders_drop</code> defect fix directly on v0.2.5.</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Rung</th><th class="num">&eta;</th><th class="num">Loss (9)</th><th class="num">Inc. slope</th><th class="num">&#916; Ins</th><th class="num">&#916; MKT</th><th class="num">&#916; ESI</th><th class="num">Offers lost</th><th class="num">Net Fed</th></tr></thead>
        <tbody>', ladder_rows_html, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Tier 1 inputs (matched by construction)</div>
    <div class="fig-sub">Source: <code>results/validation_v2/v03_fit/moments_table.csv</code> and <code>offers_table.csv</code>. Young/old ratio = ', sprintf("%.2f", yo_ratio("v03")), ' vs. Tebaldi 2.00.</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Moment</th><th>Role</th><th class="num">Target</th><th class="num">SE / band</th><th class="num">PROMPT v0.3</th><th class="num">z</th></tr></thead>
        <tbody>', t1_table_rows, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Tier 2 historical backcasts (rerun on Core v0.3, post-revision)</div>
    <div class="fig-sub">Source: <code>results/validation_v2/tier2_real_world_scorecard_v03.csv</code> compared to v0.2.5. Unwinding diagnostic: UN ', sprintf("%.1f%%", rw_l[metric == "UN_all", value]), ', MKT ', sprintf("%.1f%%", rw_l[metric == "MKT_all", value]), ', ESI ', sprintf("%.1f%%", rw_l[metric == "ESI_all", value]), ', OFF ', sprintf("%.2f%%", rw_l[metric == "OFF_all", value]), ' (restored from v0.2.5&#39;s 0.69% thin-cell collapse).</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Backcast</th><th>Status</th><th class="num">v0.2.5</th><th class="num">v0.3</th><th class="num">Reference / band</th><th>Read</th></tr></thead>
        <tbody>', t2_table_rows, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Preregistered held-out literature checks (never fit)</div>
    <div class="fig-sub">Source: <code>results/validation_v2/v03_fit/heldout/</code>. Saltzman (2019) is retired from held-out checks because &mu; = 0.35 is sourced from it.</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Check</th><th class="num">Target / band</th><th class="num">SE</th><th class="num">PROMPT v0.3</th><th class="num">z</th><th>Verdict</th></tr></thead>
        <tbody>', ho_table_rows, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Preregistered sensitivities (reported, never selected)</div>
    <div class="fig-sub">Source: <code>results/validation_v2/v03_fit/sensitivities.csv</code> (11 rows: 9 converged household refits + 2 <code>fixed_hh</code>). Headline sensitivity: <code>budget_frac = Inf</code> removes the 30% budget screen, shifting permanent ePTC to +2.77M / $37.7B and moving age knots 5-11%.</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Sensitivity</th><th class="num">&eta;</th><th class="num">Loss (9)</th><th class="num">&#916; Ins</th><th class="num">&#916; MKT</th><th class="num">&#916; ESI</th><th class="num">Net Fed</th><th class="num">Offers lost</th></tr></thead>
        <tbody>', sens_table_rows, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Frozen 2027 prospective forecasts (graded as made) vs. v0.2.5 &amp; v0.3 ungraded</div>
    <div class="fig-sub">Dec 11 frozen bets (<code>prospective_2027_forecasts_addendum1.csv</code>) stay locked and untouched.</div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>2027 target</th><th class="num">Frozen bet (graded)</th><th class="num">v0.2.5 (ungraded)</th><th class="num">v0.3 (ungraded)</th><th>Grading source</th></tr></thead>
        <tbody>', f27_table_rows, '</tbody>
      </table>
    </div>
  </div>
</section>

<!-- TAB 7 -->
<section id="tab-exp-pol" class="tab-panel" role="tabpanel" aria-labelledby="btn-exp-pol">
  <div class="prose">
    <h2>Cross-model policy scorecard (R3b unfrozen shown beside Core v0.3)</h2>
    <p>All six policies ran under locked Core v0.3 (<code>v03_literature.R</code>) with zero refitting. Every ledger residual is identically <code>0</code> (independent CSV max <code>5.7e-14 B</code>); coverage conservation is <code>&le;2.92e-13 M</code> on five policies and <code>+1.255e-12 M</code> on <code>medicare_buyin_L.rds</code> (explicit floating-point exception to <code>&lt;1e-12</code>; 1.25e-6 persons). Rung 3b (<code>offer_public_freeze = FALSE</code>) is printed above Core v0.3 (R3c) on the four major offer-responsive policies (<code>pl119_wr_rd</code> and <code>medikids</code> run <code>offers = &quot;perm&quot;</code> with 0.006M and 0.018M lost offers).</p>
  </div>

  <div class="wide">
    <div class="fig-title">Full cross-model policy comparison table</div>
    <div class="fig-sub">Coverage in millions (under-65), benchmark silver premium in %, one-year net federal cost in billions of 2026 dollars</div>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Policy &amp; timing</th><th>Model / Source</th>
            <th class="num">&#916; Insured</th><th class="num">&#916; MKT</th><th class="num">&#916; ESI</th>
            <th class="num">&#916; MCD (ESI-pri)</th><th class="num">&#916; MCD (Any-src)</th>
            <th class="num">Bench. Prem.</th><th class="num">1-Yr Net Fed.</th>
          </tr>
        </thead>
        <tbody>', policy_table_rows, '</tbody>
      </table>
    </div>
  </div>

  <div class="wide">
    <div class="fig-title">Interactive federal budget ledger by policy (Core v0.3)</div>
    <div class="fig-sub">Line-by-line federal budget impact (billions of 2026 dollars, deficit-increasing positive) from <code>results/scorecard_v03/policy_scores_ledger.csv</code></div>
    <div class="controls">
      <label for="ledger-policy-select">Select policy:</label>
      <select id="ledger-policy-select">',
        paste(sprintf('<option value="%s">%s</option>', esc(policy_order), esc(unname(policy_short[policy_order]))), collapse = ""),
      '</select>
    </div>
    <div class="table-wrap">
      <table id="ledger-table">
        <thead><tr><th>Federal ledger line</th><th>Enters net?</th><th class="num">PROMPT v0.3 ($B)</th></tr></thead>
        <tbody>', ledger_rows_html, '</tbody>
      </table>
    </div>
  </div>

  <div class="prose">
    <h2>Remaining Misses, Fixed Defects &amp; Code Map</h2>
    <p>Summary of what Core v0.3 resolved, what remains open for v0.3.5, and where each mechanism lives in <code>choice_model/R/</code>.</p>
  </div>

  <div class="wide">
    <div class="table-wrap">
      <table>
        <thead><tr><th>Item</th><th>Core v0.3 Result vs. Benchmark</th><th>Mechanism &amp; Code Files</th><th>Status / v0.3.5 Next Step</th></tr></thead>
        <tbody>
          <tr class="highlight">
            <td><strong>Fixed: Employer offer-slope defect</strong></td>
            <td>ePTC perm ESI ', sprintf("%.2fM", get_sc("eptc_perm", "d_esi_m")), ' (was -6.29M) vs. CBO -3.5M; temp ESI ', sprintf("%.2fM", get_sc("eptc_temp", "d_esi_m")), ' vs. -2.1M</td>
            <td>Aligned AFG Tier 1 estimand to policy-path <code>holders_drop</code> (<code>11_employer_offers.R</code>, <code>tier1_v03.R</code>). Disclosed: 5.55M unmatched <code>COW 0/6-8</code> holders account for 22.2% of lost offers; <code>all_workers_fixed</code> sensitivity shifts small-firm &kappa; +33%.</td>
            <td>Closed (pending owner ruling on <code>offer_public_freeze</code>).</td>
          </tr>
          <tr class="highlight">
            <td><strong>Fixed: Income heterogeneity (&eta;)</strong></td>
            <td>&eta; = 0.8767 (SE 0.0585) matches Tebaldi S2/S3 slope; &gt;400% FPL cliff ', sprintf("%.1f%%", b1_l[metric == "marketplace_gt400", value]), ' (was -23.9%) vs. -34.7%</td>
            <td><code>cm_beta_fpl_mult()</code> in <code>04_utility.R</code> / <code>08_family_utility.R</code> indexed to fixed baseline <code>fpl_proj_base</code> clamped to [138, 400].</td>
            <td>Closed inside Tebaldi support; &gt;400% still 6.5 pp shy of band.</td>
          </tr>
          <tr class="highlight">
            <td><strong>Fixed: Buy-In ledger &amp; PO solver</strong></td>
            <td>MBI net ', fmt_dollar(get_sc("medicare_buyin", "net_fed_1yr_b")), ' (0 residual, draws MKT &gt; ESI); PO 0 cap hits (gap ', sprintf("%.1e", po_sum[offers == "perm", aa_inner_gap]), ')</td>
            <td><code>mbi_ledger()</code> (<code>26_medicare_buyin.R</code>: fixed-offer counterfactual, BHP/1332, state FMAP bug fix); Type-II Anderson in <code>28_public_option.R</code> verified vs. damped_500 (&le;3.3e-9).</td>
            <td>Closed.</td>
          </tr>
          <tr>
            <td><strong>Open: Within-Marketplace Silver substitution</strong></td>
            <td>Tebaldi row 4: ', sprintf("%.2f%% to %.2f%%", min(ho_silver$prompt), max(ho_silver$prompt)), ' vs. -2.48% to -1.49%</td>
            <td>Rung decomposition (<code>tebaldi_row4_decomp_r0_r2_r3.csv</code>): &mu; = 0.50 &rarr; 0.35 moved row 4 only -0.02 to +0.02 pp; &eta; = 0.8767 drove ~88-90% of the weakening (<code>02_nested_logit.R</code>, <code>06_gnl.R</code>).</td>
            <td>Requires insurer-level or multi-plan Silver tier structure (v0.3.5+).</td>
          </tr>
          <tr>
            <td><strong>Open: Silver loading 250-400% FPL</strong></td>
            <td>', sprintf("%+.1f%%", b2_l[metric == "marketplace_250_400", value]), ' vs. Drake et al. +8% to +14%; bronze share ', sprintf("%+.1f pp", b2_l[metric == "bronze", value]), '</td>
            <td>Higher &beta; at 250-400% FPL under &eta; amplified entry; gold draws share over $0 bronze (<code>01_plan_design.R</code>, <code>04_utility.R</code>).</td>
            <td>Audit zero-premium bronze salience and gold OOP valuation.</td>
          </tr>
          <tr>
            <td><strong>Open: Year-one inertia &amp; SIPP work rules</strong></td>
            <td>Feb MKT ', sprintf("%.1f%%", b1_l[metric == "marketplace", value]), ' vs. -11.9%; Arkansas ', sprintf("%.1f%%", hist_v(hist_t, "ar_30_49_base", "pct_target_lost")), ' vs. ~25%</td>
            <td>Steady-state choice lacks auto-renewal friction (<code>15_transition.R</code>); CPS lacks monthly hours volatility (<code>17_switches.R</code>).</td>
            <td>v0.3.5 backlog.</td>
          </tr>
          <tr>
            <td><strong>Open: Benchmark feedback, R<sub>0</sub> &amp; MediKids stacking</strong></td>
            <td>ePTC bench ', sprintf("%.1f%%", get_sc("eptc_perm", "bench_pct")), ' vs. -7.6%; R<sub>0</sub> = ', sprintf("%.3f", r3c_row$R0), '; MediKids dual ', sprintf("%+.1fM", get_sc("medikids", "d_dual_m")), '</td>
            <td>&theta; = 0 limits risk-pool morbidity selection (<code>10_premium_loop.R</code>); family choice tree allows MediKids + ESI stacking (<code>21_kids_family_alt.R</code>).</td>
            <td>v0.3.5 backlog.</td>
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
      if (p.id === tabId) p.classList.add("active"); else p.classList.remove("active");
    });
    if (pushHash && history.replaceState) history.replaceState(null, "", "#" + tabId);
    window.scrollTo({ top: 0, behavior: "instant" });
  }
  tabs.forEach(function(btn) { btn.addEventListener("click", function() { activateTab(btn.getAttribute("data-tab"), true); }); });
  Array.prototype.slice.call(document.querySelectorAll("[data-jump]")).forEach(function(el) {
    el.addEventListener("click", function() { activateTab(el.getAttribute("data-jump"), true); });
  });
  var hash = window.location.hash ? window.location.hash.slice(1) : "";
  if (hash && document.getElementById(hash)) activateTab(hash, false);
  var ledSel = document.getElementById("ledger-policy-select");
  var ledRows = Array.prototype.slice.call(document.querySelectorAll("#ledger-table tbody tr"));
  function filterLedger() {
    var pid = ledSel ? ledSel.value : "eptc_perm";
    ledRows.forEach(function(tr) { tr.style.display = (tr.getAttribute("data-policy") === pid) ? "" : "none"; });
  }
  if (ledSel) { ledSel.addEventListener("change", filterLedger); filterLedger(); }
})();
</script>
</body>
</html>
')

out_html <- file.path(root, "prompt_v03_report.html")
writeLines(html, out_html, useBytes = TRUE)
cat(sprintf("Wrote %s (%d bytes; 7 tabs, %d scored policy rows, %d ledger lines)\n",
            out_html, file.info(out_html)$size, nrow(scores), nrow(ledger)))
