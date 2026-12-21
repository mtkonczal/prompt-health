#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/render_report_v035.R
# Deterministic standalone HTML report generator for PROMPT Core v0.3.5.
# Reads live curated CSVs in results/scorecard_v035/ and results/validation_v2/v035/
# and writes prompt_v035_report.html (Federal Press Light Mode, System 2 palette:
# Deep Teal #0f5c66 & Burnt Amber #d55e00, booktabs tables, inline SVGs).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
vdir <- file.path(root, "results/validation_v2/v035")
sdir <- file.path(root, "results/scorecard_v035")

# ---- Load live CSVs ----
sc_r0   <- fread(file.path(sdir, "policy_scores.csv"))
sc_pers <- fread(file.path(sdir, "policy_scores_persistence.csv"))
sc_v03  <- fread(file.path(root, "results/scorecard_v03/policy_scores.csv"))
lad_all <- fread(file.path(vdir, "ladder_v035_all.csv"))
paths   <- fread(file.path(vdir, "persistence_paths_v035_all.csv"))
psens   <- fread(file.path(vdir, "persistence_sensitivities_v035_all.csv"))
cf_cmp  <- fread(file.path(vdir, "closed_form_vs_inloop_v035.csv"))
emp_s   <- fread(file.path(vdir, "employer_sensitivities_v035.csv"))
afg_ref <- fread(file.path(vdir, "afg_kappa_refits_v035.csv"))
mbi_lam <- fread(file.path(vdir, "mbi_lambda_bracket_v035.csv"))
e2_msk  <- fread(file.path(vdir, "e2_masking_validation.csv"))
e3_diag <- fread(file.path(vdir, "e3_oasdi_diagnostics.csv"))
mk_stat <- fread(file.path(vdir, "markov_stationarity_check.csv"))
fg_age  <- fread(file.path(vdir, "firm_age_gradient_ib2_2025.csv"))
did_emp <- fread(file.path(vdir, "meps_ic_2012_2016_expansion_did.csv"))
did_mod <- fread(file.path(vdir, "meps_did_reverse_shock_v035.csv"))
p0_br   <- fread(file.path(vdir, "p0_denominator_bridge.csv"))
s4980   <- fread(file.path(vdir, "irc4980h_statutory_exposure.csv"))
tb_r4   <- fread(file.path(vdir, "heldout/tebaldi_row4_silver.csv"))
w19_oep <- fread(file.path(vdir, "w19_cms_oep_vs_model_by_age.csv"))
w19_d34 <- fread(file.path(vdir, "w19_d34_acs_age_share_v035.csv"))
t2_sc   <- fread(file.path(root, "results/validation_v2/tier2_real_world_scorecard_v035.csv"))
aud_e4  <- fread(file.path(vdir, "tol_audit_v035_eptc.csv"))
aud_e5  <- fread(file.path(vdir, "tol_audit_v035_eptc_1e5.csv"))
aud_po  <- fread(file.path(vdir, "tol_audit_v035_po.csv"))
cyc_b   <- fread(file.path(vdir, "vistnes_boundB_2cycle_diag.csv"))
bf_aud  <- fread(file.path(vdir, "budget_frac_30pct_audit.csv"))
mk_aud  <- fread(file.path(vdir, "medikids_ecd_base_audit.csv"))
ar_aud  <- fread(file.path(vdir, "arkansas_denominator_audit.csv"))

# ---- Formatting helpers ----
esc <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x
}
fm <- function(x, d = 2, s = TRUE) ifelse(is.na(x), "-", sprintf(if (s) paste0("%+.", d, "f") else paste0("%.", d, "f"), x))
fM <- function(x, d = 2, s = TRUE) ifelse(is.na(x), "-", paste0(fm(x, d, s), "M"))
fB <- function(x, d = 2, s = TRUE) ifelse(is.na(x), "-", ifelse(x >= 0, paste0(if (s) "+" else "", "$", sprintf(paste0("%.", d, "fB"), x)), paste0("-$", sprintf(paste0("%.", d, "fB"), abs(x)))))
fP <- function(x, d = 1, s = TRUE) ifelse(is.na(x), "-", paste0(fm(x, d, s), "%"))

# ---- Inline SVG Generators (System 2 Palette: #0f5c66, #d55e00, #e0a81e, #2f7eb2, #7c4d8b, #8b95a0) ----
svg_persistence_paths <- function() {
  # 2x2 small-multiples SVG: 10-year paths of d_esi_m (left axis) & d_insured_m (right/second series)
  # Actually cleaner: 2x2 panels showing d_insured_m (Teal #0f5c66) and d_esi_m (Amber #d55e00) vs r=0 asymptotes
  panels <- list(
    list(id = "eptc_perm",      title = "Permanent Enhanced PTC",       ylim = c(-4.0, 4.0)),
    list(id = "eptc_temp",      title = "3-Year Enhanced PTC (Expires Yr 4)", ylim = c(-2.5, 4.0)),
    list(id = "public_option",  title = "Public Option (Marketplace)",  ylim = c(-4.0, 2.5)),
    list(id = "medicare_buyin", title = "Medicare Buy-In (Age 55+)",    ylim = c(-1.2, 1.2))
  )
  W <- 920; H <- 520
  pw <- 430; ph <- 225
  origins <- list(c(10, 10), c(475, 10), c(10, 265), c(475, 265))
  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Ten-year coverage trajectories under Abraham employee-weighted persistence">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))
  for (i in seq_along(panels)) {
    pn <- panels[[i]]
    ox <- origins[[i]][1]; oy <- origins[[i]][2]
    ml <- 50; mr <- 76; mt <- 32; mb <- 34
    iw <- pw - ml - mr; ih <- ph - mt - mb
    dt <- paths[policy_id == pn$id & arm == "primary_rw"][order(year)]
    r0 <- sc_r0[policy_id == pn$id]
    ymin <- pn$ylim[1]; ymax <- pn$ylim[2]
    sx <- function(yr) ox + ml + (yr - 1) / 9 * iw
    sy <- function(v)  oy + mt + (ymax - v) / (ymax - ymin) * ih

    # Panel title
    out <- c(out, sprintf('<text x="%d" y="%d" class="panel-title">%s</text>', ox + ml, oy + 18, esc(pn$title)))
    # Horizontal gridlines
    ticks <- pretty(pn$ylim, n = 4)
    ticks <- ticks[ticks >= ymin - 1e-9 & ticks <= ymax + 1e-9]
    for (tk in ticks) {
      yy <- sy(tk)
      stroke <- if (abs(tk) < 1e-9) "#16191d" else "#e6eeee"
      sw <- if (abs(tk) < 1e-9) "1.1" else "1"
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>', ox + ml, yy, ox + ml + iw, yy, stroke, sw))
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="axis-tick">%s</text>', ox + ml - 6, yy + 3.5, sprintf("%+.1f", tk)))
    }
    # X ticks (1, 3, 5, 8, 10)
    for (yr in c(1, 3, 5, 8, 10)) {
      xx <- sx(yr)
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-tick">Yr %d</text>', xx, oy + mt + ih + 18, yr))
    }
    # Expiry marker on eptc_temp
    if (pn$id == "eptc_temp") {
      xe <- sx(3.5)
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8b95a0" stroke-width="1" stroke-dasharray="3,3"/>', xe, oy + mt, xe, oy + mt + ih))
      out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="axis-note" fill="#4e5c5e">Expires</text>', xe + 4, oy + mt + 11))
    }
    # r=0 dashed reference lines (not shown on eptc_temp post-expiry since temp expires)
    if (pn$id != "eptc_temp") {
      y_r0_ins <- sy(r0$d_insured_m); y_r0_esi <- sy(r0$d_esi_m)
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#0f5c66" stroke-opacity="0.45" stroke-width="1.2" stroke-dasharray="4,4"/>', ox + ml, y_r0_ins, ox + ml + iw, y_r0_ins))
      out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#d55e00" stroke-opacity="0.45" stroke-width="1.2" stroke-dasharray="4,4"/>', ox + ml, y_r0_esi, ox + ml + iw, y_r0_esi))
    }
    # Paths
    pts_ins <- paste(sprintf("%.1f,%.1f", sx(dt$year), sy(dt$d_insured_m)), collapse = " ")
    pts_esi <- paste(sprintf("%.1f,%.1f", sx(dt$year), sy(dt$d_esi_m)), collapse = " ")
    out <- c(out, sprintf('<polyline fill="none" stroke="#0f5c66" stroke-width="2.4" points="%s"/>', pts_ins))
    out <- c(out, sprintf('<polyline fill="none" stroke="#d55e00" stroke-width="2.4" points="%s"/>', pts_esi))
    # End dots & direct labels
    y10_ins <- sy(dt[year == 10, d_insured_m]); y10_esi <- sy(dt[year == 10, d_esi_m])
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="3.4" fill="#0f5c66"/>', sx(10), y10_ins))
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="3.4" fill="#d55e00"/>', sx(10), y10_esi))
    # Avoid label overlap on eptc_temp Yr 10
    dy_ins <- if (abs(y10_ins - y10_esi) < 14) -6 else 3.5
    dy_esi <- if (abs(y10_ins - y10_esi) < 14) 9 else 3.5
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="direct-lbl" fill="#0f5c66">Ins %+.2fM</text>', sx(10) + 6, y10_ins + dy_ins, dt[year == 10, d_insured_m]))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="direct-lbl" fill="#d55e00">ESI %+.2fM</text>', sx(10) + 6, y10_esi + dy_esi, dt[year == 10, d_esi_m]))
  }
  # Legend bar at bottom
  out <- c(out, '<line x1="60" y1="504" x2="82" y2="504" stroke="#0f5c66" stroke-width="2.4"/>')
  out <- c(out, '<text x="88" y="508" class="axis-tick">Insured change (M)</text>')
  out <- c(out, '<line x1="225" y1="504" x2="247" y2="504" stroke="#d55e00" stroke-width="2.4"/>')
  out <- c(out, '<text x="253" y="508" class="axis-tick">ESI change (M)</text>')
  out <- c(out, '<line x1="370" y1="504" x2="392" y2="504" stroke="#4e5c5e" stroke-width="1.2" stroke-dasharray="4,4"/>')
  out <- c(out, '<text x="398" y="508" class="axis-tick">Long-run r = 0 asymptote (dashed)</text>')
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

svg_sensitivity_range <- function() {
  # Horizontal dot/bar comparison of 10-yr avg eptc_perm ESI change & insured change across all persistence arms
  p_rw <- sc_pers[policy_id == "eptc_perm"]
  r0   <- sc_r0[policy_id == "eptc_perm"]
  ep   <- psens[policy_id == "eptc_perm"]
  arm_order <- c("primary_rw", "abraham_r_est_ci_hi", "abraham_r_est", "abraham_r_est_ci_lo",
                 "bds_replacement", "abraham_ex2_boundA", "abraham_ex2_boundB",
                 "vistnes_paired_boundA", "vistnes_paired_boundB",
                 "vistnes_strict_boundB", "vistnes_strict_boundA", "longrun_r0")
  arm_labels <- c(
    primary_rw            = "Primary Abraham r_w (0.934)",
    abraham_r_est_ci_hi   = "Abraham Ex 1 CI high (0.917)",
    abraham_r_est         = "Abraham Ex 1 estab-pooled (0.909)",
    abraham_r_est_ci_lo   = "Abraham Ex 1 CI low (0.901)",
    bds_replacement       = "BDS firm-death replacement",
    abraham_ex2_boundA    = "Abraham Ex 2 size split (Bound A)",
    abraham_ex2_boundB    = "Abraham Ex 2 size split (Bound B)",
    vistnes_paired_boundA = "Vistnes <=50 + r_w large (Bound A)",
    vistnes_paired_boundB = "Vistnes <=50 + r_w large (Bound B)",
    vistnes_strict_boundB = "Vistnes <=50 + r=0 large (Bound B)*",
    vistnes_strict_boundA = "Vistnes <=50 + r=0 large (Bound A)",
    longrun_r0            = "Long-run limit (r = 0, converged)"
  )
  rows <- rbindlist(list(
    data.table(arm = "primary_rw", d_ins = p_rw$avg10_d_ins_m, d_esi = p_rw$avg10_d_esi_m, net = p_rw$avg10_net_fed_b),
    ep[, .(arm, d_ins = avg10_d_ins_m, d_esi = avg10_d_esi_m, net = avg10_net_fed_b)],
    data.table(arm = "longrun_r0", d_ins = r0$d_insured_m, d_esi = r0$d_esi_m, net = r0$net_fed_1yr_b)
  ))
  rows <- rows[match(arm_order, arm)]
  W <- 920; row_h <- 28; mt <- 38; mb <- 36; ml <- 265; mr <- 85
  H <- mt + nrow(rows) * row_h + mb
  iw <- W - ml - mr
  xmin <- -4.4; xmax <- 4.2
  sx <- function(v) ml + (v - xmin) / (xmax - xmin) * iw
  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Permanent ePTC 10-year average coverage changes across persistence specifications">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))
  # Gridlines
  for (tk in seq(-4, 4, by = 1)) {
    xx <- sx(tk)
    st <- if (tk == 0) "#16191d" else "#e6eeee"
    sw <- if (tk == 0) "1.2" else "1"
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>', xx, mt - 8, xx, H - mb + 4, st, sw))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-tick">%+.0fM</text>', xx, H - mb + 20, tk))
  }
  # CBO reference vertical dashed lines (+3.4M insured, -3.5M ESI)
  out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#0f5c66" stroke-opacity="0.5" stroke-dasharray="3,3" stroke-width="1.2"/>', sx(3.4), mt - 8, sx(3.4), H - mb + 4))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-note" fill="#0f5c66">CBO +3.4M</text>', sx(3.4), mt - 14))
  out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#d55e00" stroke-opacity="0.5" stroke-dasharray="3,3" stroke-width="1.2"/>', sx(-3.5), mt - 8, sx(-3.5), H - mb + 4))
  out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-note" fill="#d55e00">CBO -3.5M</text>', sx(-3.5), mt - 14))

  for (k in seq_len(nrow(rows))) {
    r <- rows[k]
    yc <- mt + (k - 0.5) * row_h
    if (r$arm == "primary_rw") {
      out <- c(out, sprintf('<rect x="0" y="%.1f" width="%d" height="%.1f" fill="#f2f6f6"/>', yc - row_h/2, W, row_h))
    }
    fw <- if (r$arm %in% c("primary_rw", "longrun_r0")) "600" else "400"
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="axis-tick" font-weight="%s">%s</text>', ml - 10, yc + 4, fw, esc(arm_labels[[r$arm]])))
    # ESI bar (left of 0, Amber #d55e00)
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="12" rx="1" fill="#d55e00" fill-opacity="%s"/>', sx(r$d_esi), yc - 6, sx(0) - sx(r$d_esi), if (r$arm == "primary_rw") "0.95" else "0.75"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="direct-lbl" fill="#d55e00">%+.2f</text>', sx(r$d_esi) - 4, yc + 3.5, r$d_esi))
    # Insured bar (right of 0, Teal #0f5c66)
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="12" rx="1" fill="#0f5c66" fill-opacity="%s"/>', sx(0), yc - 6, sx(r$d_ins) - sx(0), if (r$arm == "primary_rw") "0.95" else "0.75"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" class="direct-lbl" fill="#0f5c66">%+.2f</text>', sx(r$d_ins) + 4, yc + 3.5, r$d_ins))
  }
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

svg_tebaldi_row4 <- function() {
  W <- 920; H <- 250; ml <- 62; mr <- 40; mt <- 34; mb <- 42
  iw <- W - ml - mr; ih <- H - mt - mb
  bins <- gsub("^tb_", "", tb_r4$bin)
  bins <- gsub("_", "-", bins)
  ymin <- -2.8; ymax <- 0.0
  sx <- function(i) ml + (i - 0.5) / nrow(tb_r4) * iw
  sy <- function(v) mt + (ymax - v) / (ymax - ymin) * ih
  out <- c(sprintf('<svg viewBox="0 0 %d %d" class="chart-svg" role="img" aria-label="Held-out Tebaldi Table 3 row 4 Silver premium response by age bin">', W, H))
  out <- c(out, sprintf('<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>', W, H))
  for (tk in c(0, -0.5, -1.0, -1.5, -2.0, -2.5)) {
    yy <- sy(tk)
    out <- c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>', ml, yy, ml + iw, yy, if (tk == 0) "#16191d" else "#e6eeee", if (tk == 0) "1.1" else "1"))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="end" class="axis-tick">%.1f%%</text>', ml - 8, yy + 3.5, tk))
  }
  for (i in seq_len(nrow(tb_r4))) {
    xc <- sx(i)
    # Paired bars: Tebaldi target (#8b95a0) vs PROMPT v0.3.5 fixed (#0f5c66)
    bw <- 28
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#8b95a0"/>', xc - bw - 2, sy(0), bw, sy(tb_r4$tebaldi[i]) - sy(0)))
    out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#0f5c66"/>', xc + 2, sy(0), bw, sy(tb_r4$prompt[i]) - sy(0)))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-note" fill="#4e5c5e">%.2f</text>', xc - bw/2 - 2, sy(tb_r4$tebaldi[i]) + 12, tb_r4$tebaldi[i]))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-note" fill="#0f5c66">%.2f</text>', xc + bw/2 + 2, sy(tb_r4$prompt[i]) + 12, tb_r4$prompt[i]))
    out <- c(out, sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" class="axis-tick">%s</text>', xc, H - 14, bins[i]))
  }
  out <- c(out, '<rect x="64" y="10" width="12" height="10" fill="#8b95a0"/><text x="82" y="19" class="axis-tick">Tebaldi (2025) Table 3 row 4 target</text>')
  out <- c(out, '<rect x="330" y="10" width="12" height="10" fill="#0f5c66"/><text x="348" y="19" class="axis-tick">PROMPT Core v0.3.5 (pure Silver shock)</text>')
  out <- c(out, "</svg>")
  paste(out, collapse = "\n")
}

# ---- Build HTML Table Rows ----
# Tab 1 Headline Scorecard Table
comp_map <- list(
  eptc_perm      = list(nm = "Permanent Enhanced PTC", bench = "CBO +3.4M (10-yr avg); Urban +4.9M", is_diag = FALSE),
  eptc_temp      = list(nm = "3-Year Enhanced PTC (2026-28)", bench = "CBO +4.0M (2028), ESI -2.1M", is_diag = FALSE),
  pl119_wr_rd    = list(nm = "P.L. 119-21 Work Rules + Redeterm.*", bench = "CBO -6.0M (matched scope)", is_diag = FALSE),
  public_option  = list(nm = "Public Option (Marketplace)", bench = "Urban/RAND +0.16M to +1.2M", is_diag = FALSE),
  medicare_buyin = list(nm = "Medicare Buy-In (Age 55+)", bench = "Take-up 1.5M-5.0M; Urban +0.07M", is_diag = FALSE),
  medikids       = list(nm = "MediKids (Ages 0-18) [Diagnostic Appendix]", bench = "Ungraded (ECD dual-stacking)", is_diag = TRUE)
)
pol_ord <- c("eptc_perm", "eptc_temp", "pl119_wr_rd", "public_option", "medicare_buyin", "medikids")
t1_rows <- character()
for (pid in pol_ord) {
  r3  <- sc_v03[policy_id == pid]
  r35 <- sc_r0[policy_id == pid]
  rp  <- sc_pers[policy_id == pid]
  has_p <- nrow(rp) == 1L
  cm <- comp_map[[pid]]
  cls <- if (cm$is_diag) ' class="muted-row"' else ""
  # Row 1: r=0 long-run limit (on eptc_temp, labeled legacy discounted comparator)
  r0_lbl <- if (pid == "eptc_temp") "r = 0 (legacy disc.)" else "r = 0 limit"
  t1_rows <- c(t1_rows, sprintf(
    '<tr%s><td><strong>%s</strong><div class="subcell">%s</div></td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
    cls, esc(cm$nm), esc(cm$bench), r0_lbl,
    fM(r3$d_insured_m), fM(r35$d_insured_m), fM(r35$d_mkt_m), fM(r35$d_esi_m), fP(r35$bench_pct), fB(r35$net_fed_1yr_b, 1)
  ))
  if (has_p) {
    lbl_p <- if (pid == "eptc_temp") "r_w Yr 3 / 10-yr avg" else "r_w 10-yr avg (Yr 1)"
    ins_str <- if (pid == "eptc_temp") sprintf("%s / %s", fM(rp$y3_d_ins_m), fM(rp$avg10_d_ins_m)) else sprintf("%s (%s)", fM(rp$avg10_d_ins_m), fM(rp$y1_d_ins_m))
    esi_str <- if (pid == "eptc_temp") sprintf("%s / %s", fM(rp$y3_d_esi_m), fM(rp$avg10_d_esi_m)) else sprintf("%s (%s)", fM(rp$avg10_d_esi_m), fM(rp$y1_d_esi_m))
    net_str <- if (pid == "eptc_temp") sprintf("%s / %s", fB(rp$y3_net_fed_b, 1), fB(rp$avg10_net_fed_b, 1)) else sprintf("%s (%s)", fB(rp$avg10_net_fed_b, 1), fB(rp$y1_net_fed_b, 1))
    t1_rows <- c(t1_rows, sprintf(
      '<tr class="wash-row"><td></td><td>%s</td><td class="num">-</td><td class="num"><strong>%s</strong></td><td class="num">%s</td><td class="num"><strong>%s</strong></td><td class="num">%s</td><td class="num"><strong>%s</strong></td></tr>',
      lbl_p, ins_str, fM(rp$avg10_d_mkt_m), esi_str, fP(rp$avg10_bench_pct), net_str
    ))
  }
}

# Tab 2 Closed-form vs in-loop table
cf_summary_rows <- character()
for (pid in c("eptc_perm", "eptc_temp", "public_option", "medicare_buyin")) {
  sub <- cf_cmp[policy_id == pid]
  y1 <- sub[year == 1]; y5 <- sub[year == 5]; y10 <- sub[year == 10]; av <- sub[year == 0]
  cf_summary_rows <- c(cf_summary_rows, sprintf(
    '<tr><td><strong>%s</strong></td><td class="num">%.2f%% / %.2f%% (%+.2f pp)</td><td class="num">%.2f%% / %.2f%% (%+.2f pp)</td><td class="num">%.2f%% / %.2f%% (%+.2f pp)</td><td class="num"><strong>%.2f%% / %.2f%% (%+.2f pp)</strong></td></tr>',
    esc(comp_map[[pid]]$nm),
    100*y1$closed_form_share, 100*y1$inloop_share, y1$diff_pp,
    100*y5$closed_form_share, 100*y5$inloop_share, y5$diff_pp,
    100*y10$closed_form_share, 100*y10$inloop_share, y10$diff_pp,
    100*av$closed_form_share, 100*av$inloop_share, av$diff_pp
  ))
}

# Tab 3 Attribution ladder table (eptc_perm, public_option, medicare_buyin)
rung_ord <- c("E0_R3b", "E0_R3c", "E1", "E2a", "E2b", "E3b", "E3a", "E4_r0_conv", "E4_persist_rw_y1", "E4_persist_rw_10yr_avg")
rung_lbl <- c(
  E0_R3b = "E0 (Core v0.3 R3b, public unfrozen)",
  E0_R3c = "E0 (Locked Core v0.3 R3c)",
  E1     = "+ E1 Nonworker COW0/PEMLR5-7 freeze",
  E2a    = "+ E2a Private donor dWbar only",
  E2b    = "+ E2b Private donor dWbar & P0",
  E3b    = "+ E3b OASDI cap prorate & split (headline)",
  E3a    = "+ E3a Holder-2 MTR attribution (sens.)",
  E4_r0_conv = "+ E4 Converged outer loop (r = 0, 1e-8)",
  E4_persist_rw_y1 = "+ E4 Persistence r_w (Year 1)",
  E4_persist_rw_10yr_avg = "+ E4 Persistence r_w (10-yr avg)"
)
lad_rows <- character()
for (pid in c("eptc_perm", "public_option", "medicare_buyin")) {
  sub <- lad_all[policy_id == pid]
  lad_rows <- c(lad_rows, sprintf('<tr class="group-hdr"><td colspan="8">%s</td></tr>', esc(comp_map[[pid]]$nm)))
  for (rg in rung_ord) {
    rr <- sub[rung == rg]
    if (!nrow(rr)) next
    rr <- rr[1]
    tr_cls <- if (rg %in% c("E4_r0_conv", "E4_persist_rw_10yr_avg")) ' class="wash-row"' else ""
    lad_rows <- c(lad_rows, sprintf(
      '<tr%s><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      tr_cls, esc(rung_lbl[[rg]]),
      fM(rr$d_insured_m), fM(rr$d_esi_m), fM(rr$offers_lost_m, 2, FALSE),
      fB(rr$esi_excl_b, 2), fB(rr$esi_on_budget_b, 2), fB(rr$esi_off_budget_b, 2), fB(rr$net_fed_b, 2)
    ))
  }
}

# Tab 4 Persistence sensitivities table (ePTC + PO)
ps_rows <- character()
for (pid in c("eptc_perm", "eptc_temp", "public_option")) {
  rp <- sc_pers[policy_id == pid]
  ps_rows <- c(ps_rows, sprintf('<tr class="group-hdr"><td colspan="8">%s</td></tr>', esc(comp_map[[pid]]$nm)))
  ps_rows <- c(ps_rows, sprintf(
    '<tr class="wash-row"><td><strong>Primary r_w (0.9340)</strong></td><td class="num">1e-8</td><td class="num">%s</td><td class="num">%s</td><td class="num"><strong>%s</strong></td><td class="num"><strong>%s</strong></td><td class="num">%s</td><td class="num"><strong>%s</strong></td></tr>',
    fM(rp$y1_d_esi_m), fM(rp$y10_d_esi_m), fM(rp$avg10_d_ins_m), fM(rp$avg10_d_esi_m), fM(rp$avg10_off_lost_m, 2, FALSE), fB(rp$avg10_net_fed_b, 2)
  ))
  sub <- psens[policy_id == pid]
  for (j in seq_len(nrow(sub))) {
    rr <- sub[j]
    arm_disp <- if (rr$arm == "vistnes_strict_boundB") paste0(rr$arm, " [diagnostic; 2-cycle]") else rr$arm
    ps_rows <- c(ps_rows, sprintf(
      '<tr><td>%s</td><td class="num">%.0e</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
      esc(arm_disp), rr$outer_tol,
      fM(rr$y1_d_esi_m), fM(rr$y10_d_esi_m), fM(rr$avg10_d_ins_m), fM(rr$avg10_d_esi_m), fM(rr$avg10_off_lost_m, 2, FALSE), fB(rr$avg10_net_fed_b, 2)
    ))
  }
}

# Tab 4 Employer non-persistence sensitivities
emp_rows <- character()
for (j in seq_len(nrow(emp_s))) {
  rr <- emp_s[j]
  emp_rows <- c(emp_rows, sprintf(
    '<tr><td>%s</td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>',
    esc(rr$policy_id), esc(rr$arm),
    fM(rr$d_insured_m), fM(rr$d_esi_m), fM(rr$offers_lost_m, 2, FALSE), fM(rr$offers_lost_1000p_m, 3, FALSE), fB(rr$net_fed_b, 2)
  ))
}

# Tab 5 DiD & P0 bridge tables
did_rows <- character()
did_p <- did_emp[spec == "primary_jan2014_vs_nonexp2016"]
did_pairs <- list(
  list(lbl = "All firms",    ec = "all",      mc = "all"),
  list(lbl = "<50 / <100",   ec = "lt50",     mc = "lt100"),
  list(lbl = "25-99",        ec = "s25_99",   mc = "lt100"),
  list(lbl = "100-999",      ec = "s100_999", mc = "s100_999"),
  list(lbl = "1,000+",       ec = "s1000p",   mc = "s1000p")
)
for (pr in did_pairs) {
  de <- did_p[size_col == pr$ec]
  dm_r0 <- did_mod[regime == "r0_long_run" & size_bin == pr$mc]
  dm_y3 <- did_mod[regime == "rw_year3" & size_bin == pr$mc]
  emp_str <- if (nrow(de)) sprintf("%+.2f pp (SE %.2f, 95%% CI [%+.2f, %+.2f])", de$did_pool_pp[1], de$did_pool_se[1], de$did_pool_pp[1] - 1.96*de$did_pool_se[1], de$did_pool_pp[1] + 1.96*de$did_pool_se[1]) else "-"
  r0_str  <- if (nrow(dm_r0)) sprintf("%+.3f pp", dm_r0$did_19v19_implied_pp[1]) else "-"
  y3_str  <- if (nrow(dm_y3)) sprintf("%+.3f pp", dm_y3$did_19v19_implied_pp[1]) else "-"
  did_rows <- c(did_rows, sprintf('<tr><td><strong>%s</strong></td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td></tr>', esc(pr$lbl), emp_str, r0_str, y3_str))
}

p0_rows <- character()
for (sz in c("lt25", "s25_99", "s100_999", "s1000p")) {
  rr <- p0_br[size == sz]
  p0_rows <- c(p0_rows, sprintf(
    '<tr><td><strong>%s</strong></td><td class="num">%.2fM</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td><td class="num">%.1f%%</td></tr>',
    esc(sz), rr$workers_m, 100*rr$mean_P0_all, 100*rr$meps_ib2, 100*rr$meps_ib2a_elig_cond, 100*rr$meps_implied_elig_all, 100*rr$cps_obs_elig_rate
  ))
}

# Tab 6 W19 CMS OEP by age
w19_rows <- character()
for (j in seq_len(nrow(w19_oep))) {
  rr <- w19_oep[j]
  w19_rows <- c(w19_rows, sprintf(
    '<tr><td>%s</td><td class="num">%.2fM</td><td class="num">%.2fM</td><td class="num">%+.1f%%</td><td class="num">%+.1f%%</td><td class="num">%+.1f pp</td></tr>',
    esc(sub("^Age_", "Age ", sub("([0-9]+)_([0-9]+)$", "\\1-\\2", rr$age_band))), rr$cms_oep_25_m, rr$cms_oep_26_m, rr$cms_oep_pct_chg, rr$model_exp_pct_chg, rr$gap_pp
  ))
}

# Headline KPIs
ep_r0   <- sc_r0[policy_id == "eptc_perm"]
ep_p    <- sc_pers[policy_id == "eptc_perm"]
po_r0   <- sc_r0[policy_id == "public_option"]
po_p    <- sc_pers[policy_id == "public_option"]
mbi_r0  <- sc_r0[policy_id == "medicare_buyin"]
mbi_p   <- sc_pers[policy_id == "medicare_buyin"]
et_p    <- sc_pers[policy_id == "eptc_temp"]

# ---- Assemble Standalone HTML ----
html <- paste0(
'<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT Core v0.3.5 Evaluation Report</title>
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
  font-family: "Libre Caslon Text", Georgia, serif;
  font-size: 15.5px; line-height: 1.65;
}
.page { max-width: 980px; margin: 0 auto; padding: 36px 28px 72px; }
header.masthead {
  border-top: 3px solid var(--ink); border-bottom: 1px solid var(--rule);
  padding: 20px 0 18px; margin-bottom: 24px;
}
.kicker {
  font-family: "Jost", Helvetica, Arial, sans-serif;
  font-size: 11.5px; font-weight: 600; letter-spacing: 0.1em; text-transform: uppercase;
  color: var(--accent); margin-bottom: 6px;
}
h1 {
  font-family: "Newsreader", Georgia, serif; font-weight: 600;
  font-size: 34px; line-height: 1.15; margin: 0 0 10px; color: var(--ink);
}
.deck {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 15px;
  color: var(--muted); max-width: 780px; margin: 0 0 12px; line-height: 1.5;
}
.meta-line {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12px;
  color: var(--muted); font-variant-numeric: tabular-nums;
}
nav.tabs {
  display: flex; flex-wrap: nowrap; overflow-x: auto; gap: 2px;
  border-bottom: 1.5px solid var(--ink); margin-bottom: 28px;
}
nav.tabs button {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12px; font-weight: 500;
  white-space: nowrap;
  background: transparent; color: var(--muted); border: none;
  border-bottom: 3px solid transparent; padding: 8px 9px 7px;
  cursor: pointer; margin-bottom: -1.5px; transition: color 0.15s, border-color 0.15s;
}
nav.tabs button:hover { color: var(--ink); background: var(--wash); }
nav.tabs button.active {
  color: var(--accent); font-weight: 600; border-bottom-color: var(--accent);
}
section.tab-panel { display: none; }
section.tab-panel.active { display: block; }
.prose { max-width: 680px; margin: 0 0 22px; }
.prose p { margin: 0 0 14px; }
h2 {
  font-family: "Newsreader", Georgia, serif; font-weight: 600; font-size: 23px;
  margin: 28px 0 10px; color: var(--ink);
}
h3 {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-weight: 600; font-size: 14.5px;
  letter-spacing: 0.02em; margin: 22px 0 8px; color: var(--ink);
}
.kpi-tray {
  display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px;
  background: var(--wash); padding: 14px; border-top: 2px solid var(--ink);
  border-bottom: 1px solid var(--rule); margin: 18px 0 26px;
}
.kpi-card {
  background: var(--surface); border: 1px solid var(--rule); padding: 12px 14px;
}
.kpi-label {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11px; font-weight: 600;
  text-transform: uppercase; letter-spacing: 0.06em; color: var(--muted);
}
.kpi-val {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 24px; font-weight: 600;
  color: var(--accent); font-variant-numeric: tabular-nums; margin: 4px 0 2px;
}
.kpi-val.warn { color: var(--chart-2); }
.kpi-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11.5px;
  color: var(--muted); line-height: 1.35; font-variant-numeric: tabular-nums;
}
.fig-box {
  margin: 22px 0 28px; border-top: 2px solid var(--ink); border-bottom: 1px solid var(--rule);
  padding: 14px 0 12px;
}
.accent-bar { width: 28px; height: 3px; background: var(--accent); margin-bottom: 8px; }
.fig-title {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-weight: 600; font-size: 15.5px;
  color: var(--ink); margin: 0 0 2px;
}
.fig-sub {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.5px;
  color: var(--muted); margin: 0 0 12px;
}
.fig-note {
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11.5px;
  color: var(--muted); margin-top: 8px; line-height: 1.45;
}
.chart-svg { width: 100%; height: auto; display: block; }
.panel-title { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13px; font-weight: 600; fill: #16191d; }
.axis-tick { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 11px; fill: #4e5c5e; }
.axis-note { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 10.5px; font-weight: 500; }
.direct-lbl { font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 10.5px; font-weight: 600; }

table.booktabs {
  width: 100%; border-collapse: collapse; margin: 8px 0 6px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 12.5px;
  font-variant-numeric: tabular-nums;
}
table.booktabs thead th {
  text-align: left; font-weight: 600; padding: 7px 8px;
  border-top: 2px solid var(--ink); border-bottom: 1.5px solid var(--ink);
  color: var(--ink);
}
table.booktabs thead th.num, table.booktabs tbody td.num { text-align: right; }
table.booktabs tbody td {
  padding: 6px 8px; border-bottom: 1px solid #e6eeee; vertical-align: top;
}
table.booktabs tbody tr:last-child td { border-bottom: 2px solid var(--ink); }
table.booktabs tr.wash-row td { background: var(--wash); }
table.booktabs tr.muted-row td { color: var(--muted); }
table.booktabs tr.group-hdr td {
  background: var(--tint); font-weight: 600; color: var(--ink);
  border-top: 1.5px solid var(--rule); border-bottom: 1px solid var(--rule);
  padding: 6px 8px;
}
.subcell { font-size: 11px; color: var(--muted); margin-top: 1px; }
.callout {
  border-left: 3px solid var(--accent); background: var(--wash);
  padding: 12px 16px; margin: 16px 0 22px; max-width: 760px;
  font-family: "Jost", Helvetica, Arial, sans-serif; font-size: 13.5px; line-height: 1.5;
}
.callout.warn { border-left-color: var(--chart-2); }
code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 12px;
  background: var(--wash); padding: 1px 4px;
}
@media (max-width: 760px) {
  .kpi-tray { grid-template-columns: repeat(2, 1fr); }
  .page { padding: 20px 14px 48px; }
}
</style>
</head>
<body>
<div class="page">

<header class="masthead">
  <div class="kicker">PROMPT Health Insurance Microsimulation &middot; Core v0.3.5 Evaluation</div>
  <h1>Employer Offer Persistence, Tax-Exclusion Proration, and Policy Scorecard</h1>
  <p class="deck">Adding sourced MEPS-IC employer offer persistence, nonworker and unmatched-firm hygiene fixes, and room-based OASDI cap proration while holding Core v0.3 household parameters locked.</p>
  <div class="meta-line">
    Tag <code>v0.3.5</code> (merged to <code>main</code>) &middot; Locked configs: <code>v035_literature.R</code> (SHA-256 <code>1b40c790...</code>, r = 0) &amp; <code>v035_persistence.R</code> (SHA-256 <code>4bebe589...</code>, r_w = 0.9340) &middot; Independent review: Claude Opus 5.5 &amp; Codex Astra &middot; Owner signed off 2026-12-21
  </div>
</header>

<nav class="tabs" role="tablist">
  <button class="active" data-tab="overview">1. Scorecard</button>
  <button data-tab="paths">2. Persistence Paths</button>
  <button data-tab="ladder">3. E0&ndash;E4 Ladder</button>
  <button data-tab="sens">4. Sensitivities</button>
  <button data-tab="empirical">5. Empirical &amp; DiD</button>
  <button data-tab="tier2">6. Tier 2 &amp; Audits</button>
  <button data-tab="gov">7. Governance &amp; v0.3.10</button>
</nav>

<!-- ================= TAB 1 ================= -->
<section id="tab-overview" class="tab-panel active">
  <div class="prose">
    <p>Core v0.3 left two clear gaps on the employer side. First, its static offer module moved firms straight to their long-run equilibrium, producing instant crowd-out that the post-ACA empirical record does not support. Second, 3.05 million retired or disabled nonworkers still lost employer offers at four times the private-sector rate, while unmatched private firms lacked size-matched imputation and the federal tax-exclusion ledger used a flat marginal payroll rate above the OASDI wage cap.</p>
    <p>Core v0.3.5 fixes all four employer-side items without refitting a single household parameter or touching the PolicyEngine tax cache. Every behavioral input stays matched to published studies in real 2026 dollars. Outside scores from CBO, Urban, and RAND remain comparisons, never calibration targets, and misses are reported plainly alongside hits.</p>
  </div>

  <div class="kpi-tray">
    <div class="kpi-card">
      <div class="kpi-label">Permanent ePTC (10-Yr Avg)</div>
      <div class="kpi-val">', fM(ep_p$avg10_d_ins_m), '</div>
      <div class="kpi-sub">Insured (CBO +3.4M) &middot; ESI ', fM(ep_p$avg10_d_esi_m), ' &middot; ', fB(ep_p$avg10_net_fed_b, 1), '/yr</div>
    </div>
    <div class="kpi-card">
      <div class="kpi-label">Permanent ePTC (r = 0 Limit)</div>
      <div class="kpi-val">', fM(ep_r0$d_esi_m), '</div>
      <div class="kpi-sub">ESI (was -4.04M in v0.3; CBO -3.5M) &middot; Ins ', fM(ep_r0$d_insured_m), '</div>
    </div>
    <div class="kpi-card">
      <div class="kpi-label">Public Option (r = 0 Limit)</div>
      <div class="kpi-val warn">', fM(po_r0$d_insured_m), '</div>
      <div class="kpi-sub">Miss vs. Urban/RAND +0.16&ndash;1.2M &middot; Path Yr 1 ', fM(po_p$y1_d_ins_m), ' / 10-yr ', fM(po_p$avg10_d_ins_m), ' (not graded)</div>
    </div>
    <div class="kpi-card">
      <div class="kpi-label">Regression &amp; Conservation</div>
      <div class="kpi-val">27 / 27</div>
      <div class="kpi-sub">17 fast + 10 slow tests PASS &middot; MBI residual -4.8e-14M &middot; Ledger 0.00</div>
    </div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 1. Core v0.3.5 Policy Scorecard vs. Core v0.3 and Outside Models</div>
    <div class="fig-sub">Under-65 coverage changes in millions; benchmark silver premium in %; annual net federal cost in billions of 2026 dollars.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Policy &amp; Outside Comparator</th>
          <th>Horizon / Regime</th>
          <th class="num">v0.3 Ins.</th>
          <th class="num">v0.3.5 Ins.</th>
          <th class="num">MKT</th>
          <th class="num">ESI</th>
          <th class="num">Bench.</th>
          <th class="num">Net Fed</th>
        </tr>
      </thead>
      <tbody>', paste(t1_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">*P.L. 119-21 uses CBO 61837 churn/procedural inputs and is not held out. Comparator mapping locked prior to runs: CBO 10-year averages compare to fixed-2026-economy 10-year <code>r_w</code> averages; CBO 2028 temporary ePTC (+4.0M, -2.1M ESI) maps to Year 3 (+3.53M, -1.32M ESI); Urban/RAND static scores compare to the <code>r = 0</code> long-run limit only (no Year-1 path value is graded). MediKids is moved to Diagnostic Appendix pending v0.3.10 ECD dual-stacking audit (+20.40M dual-covered children).</div>
  </div>

  <div class="callout warn">
    <strong>Honest miss disclosed plainly:</strong> Under the locked comparator mapping, Public Option at the <code>r = 0</code> long-run limit (<code>+1.50M</code> insured) exceeds the Urban/RAND range (<code>+0.16M</code> to <code>+1.2M</code>) and is graded a miss. Shown beside it for reference (not graded against static Urban/RAND), the persistence path yields <code>+1.94M</code> in Year 1 and <code>+1.83M</code> over the 10-year average because fewer employers drop ESI in early years. That direction was predicted in Round 0 before running any v0.3.5 code and is kept untouched.
  </div>
</section>

<!-- ================= TAB 2 ================= -->
<section id="tab-paths" class="tab-panel">
  <div class="prose">
    <p>Rather than scaling final outputs by an arbitrary phase-in factor, Core v0.3.5 embeds an establishment-level Markov persistence recursion inside the annual market equilibrium loop: <code>P_{i,t} = P_{i,t-1} + (1 - r_s)(P*_{i,t} - P_{i,t-1})</code>. The headline parameter <code>r_w = 0.933988</code> comes from Abraham, Royalty, and Drake (2016) employee-weighted MEPS-IC gross offer transitions (1.50% annual drops among 84.9% offering workers and 0.73% additions among 15.1% non-offering workers).</p>
    <p>Under fixed prices, the recursion realizes 6.60% of the long-run offer shift in Year 1, 29.98% on average across Years 1 to 10, and 49.49% by Year 10. Running the full in-loop equilibrium for all ten years lets us measure exactly how much endogenous Marketplace, Public Option, and Medicare Buy-In repricing shifts those offer paths.</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Figure 1. Ten-Year Coverage Trajectories Under Abraham Persistence (r_w = 0.9340)</div>
    <div class="fig-sub">Fixed-2026-economy cohort, millions of under-65 people, strict 1e-8 outer convergence. Dashed lines show r = 0 long-run limits.</div>
    ', svg_persistence_paths(), '
    <div class="fig-note">Source: PROMPT Core v0.3.5 (<code>persistence_paths_v035_all.csv</code>). On 3-year enhanced PTC, policy expires at start of Year 4; symmetric re-offering at rate <code>1 - r_w</code> produces a decaying post-expiry ESI and insured overhang through Year 10 (cumulative Years 4&ndash;10 net federal savings -$4.44B).</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 2. Analytical Closed-Form vs. Full In-Loop Realized Offer Shares</div>
    <div class="fig-sub">Closed-form share (<code>1 - r_w^t</code>, or <code>(1 - r_w^3) r_w^(t-3)</code> for ePTC temp Years 4&ndash;10) vs. in-loop <code>offers_lost_t / offers_lost_r0</code>.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Policy</th>
          <th class="num">Year 1 (CF / Loop)</th>
          <th class="num">Year 5 (CF / Loop)</th>
          <th class="num">Year 10 (CF / Loop)</th>
          <th class="num">10-Yr Avg (CF / Loop)</th>
        </tr>
      </thead>
      <tbody>', paste(cf_summary_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Source: <code>closed_form_vs_inloop_v035.csv</code>. Permanent and temporary ePTC stay within +0.29 pp and +0.12 pp of the fixed-price closed form. Endogenous buy-in and public-option premiums shift offer targets slightly more (+1.07 pp on Medicare Buy-In, +1.24 pp on Public Option 10-yr avg), validating the v0.3.10 closed-form + 1 pp validation-gate design (repriced fiscal accuracy remains an open v0.3.10 gate).</div>
  </div>
</section>

<!-- ================= TAB 3 ================= -->
<section id="tab-ladder" class="tab-panel">
  <div class="prose">
    <p>Each v0.3.5 change is isolated sequentially on an attribution ladder before turning on persistence. Freezing 3.05 million retired and disabled nonworkers (E1) accounts for most of the static ESI reduction on permanent ePTC (-4.04M to -3.62M) and cuts net federal cost by $2.02B. Imputing unmatched private <code>COW 4/5</code> workers from size-matched private donors (E2b) trims ESI further to -3.54M. Room-based 2026 OASDI cap proration (E3b) leaves coverage and premiums invariant to 0.000e+00 while adding +$0.17B on ePTC and +$0.21B on Public Option.</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 3. Sequential Attribution Ladder (E0 through E4)</div>
    <div class="fig-sub">Coverage and offers lost in millions; federal tax-exclusion and net federal outlay changes in billions of 2026 dollars.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Rung</th>
          <th class="num">Insured</th>
          <th class="num">ESI</th>
          <th class="num">Off. Lost</th>
          <th class="num">ESI Excl.</th>
          <th class="num">On-Bdg</th>
          <th class="num">Off-Bdg</th>
          <th class="num">Net Fed</th>
        </tr>
      </thead>
      <tbody>', paste(lad_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Source: <code>ladder_v035_all.csv</code>. E3b (headline: <code>ledger_oasdi_cap_prorate = TRUE</code>, <code>ledger_holder2_mtr = FALSE</code>) runs on all 6 policies; E3a (<code>ledger_holder2_mtr = TRUE</code>) is reported on non-PO policies only because Public Option triggers the <code>S12/SPO12</code> public-variant guard.</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 4. E2 Held-Out Masking Validation and E3 OASDI Cap-Crossing Diagnostics</div>
    <div class="fig-sub">Panel A: masking matched private workers with earnings in [$5k, $10k). Panel B: worker wages vs. PE 2025 ($176,100) and 2026 ($184,500) OASDI caps.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>E2 Role (Masked [$5k, $10k))</th>
          <th class="num">Records (Wgt M)</th>
          <th class="num">Lvl-1 Hit</th>
          <th class="num">dWbar True / Pred</th>
          <th class="num">dWbar Bias</th>
          <th class="num">P0 True / Pred</th>
          <th class="num">P0 Bias</th>
        </tr>
      </thead>
      <tbody>
        <tr><td>Holders</td><td class="num">', e2_msk[role=="holders", n_masked], ' (', sprintf("%.2fM", e2_msk[role=="holders", wgt_masked_m]), ')</td><td class="num">100.0%</td><td class="num">', sprintf("$%.0f / $%.0f", e2_msk[role=="holders", dw_true_mean], e2_msk[role=="holders", dw_pred_mean]), '</td><td class="num">', sprintf("%+.2f", e2_msk[role=="holders", dw_bias]), '</td><td class="num">', sprintf("%.3f / %.3f", e2_msk[role=="holders", p0_true_mean], e2_msk[role=="holders", p0_pred_mean]), '</td><td class="num">', sprintf("%+.3f", e2_msk[role=="holders", p0_bias]), '</td></tr>
        <tr><td>Gainers</td><td class="num">', e2_msk[role=="gainers", n_masked], ' (', sprintf("%.2fM", e2_msk[role=="gainers", wgt_masked_m]), ')</td><td class="num">100.0%</td><td class="num">', sprintf("$%.0f / $%.0f", e2_msk[role=="gainers", dw_true_mean], e2_msk[role=="gainers", dw_pred_mean]), '</td><td class="num">', sprintf("%+.2f", e2_msk[role=="gainers", dw_bias]), '</td><td class="num">', sprintf("%.3f / %.3f", e2_msk[role=="gainers", p0_true_mean], e2_msk[role=="gainers", p0_pred_mean]), '</td><td class="num">', sprintf("%+.3f", e2_msk[role=="gainers", p0_bias]), '</td></tr>
      </tbody>
    </table>
    <div class="fig-note">E3 OASDI cap diagnostics (<code>e3_oasdi_diagnostics.csv</code>): across singles and family holders 1 &amp; 2, 302 records (0.82M weighted) sit in the PE 2025&ndash;2026 vintage gap band [$176,100, $184,500) where PE 2025 already omitted employee OASDI, 782 records (2.08M weighted) cross the $184,500 cap upon ESI pass-through, and 7.85M sit above $184,500.</div>
  </div>
</section>

<!-- ================= TAB 4 ================= -->
<section id="tab-sens" class="tab-panel">
  <div class="prose">
    <p>Across all converged empirical persistence parametrizations (Abraham employee-weighted, establishment-pooled and its 95% CI, synthetic firm-size split, BDS firm-death replacement, and Vistnes small-firm persistence paired with <code>r_w</code> on large firms), 10-year average permanent ePTC insured gains sit in a tight band of +3.37M to +3.47M and ESI crowd-out sits between -2.29M and -1.63M. Only the counterfactual Vistnes-strict arm (<code>boundA</code>, converged) that imposes instant <code>r = 0</code> dropping on 25+ firms pushes ESI to -2.95M; <code>vistnes_strict_boundB</code> hit a Year-2 2-cycle (Rule 2 stop-rule deviation) and is labeled diagnostic only, excluded from converged ranges.</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Figure 2. Permanent ePTC 10-Year Average Coverage Changes Across Persistence Arms</div>
    <div class="fig-sub">Millions of under-65 people: ESI change (Amber, left) and insured change (Teal, right) vs. CBO 10-year averages (dashed).</div>
    ', svg_sensitivity_range(), '
    <div class="fig-note">*<code>vistnes_strict_boundB</code> (diagnostic only, excluded from converged ranges): Year 2 failed to converge (<code>outer_gap = 0.018</code>, Rule 2 stop-rule deviation); <code>allow_2cycle</code> was enabled post-failure for this arm only, carrying half A forward into Year 3. <code>vistnes_boundB_2cycle_diag.csv</code> records 1 holder and 10 gainers moving &gt; 1e-4 with Year-2 amplitude 28.8 insured, 132.1 ESI, and $2.485M net federal cost (standalone diagnostic log identified family holder <code>pid = 3198702</code> crossing the 30% budget screen).</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 5. Full Persistence Sensitivity Matrix (ePTC 10 Arms + Trimmed Public Option Arms)</div>
    <div class="fig-sub">Coverage in millions, net federal cost in billions of 2026 dollars. Explicit outer tolerance shown per arm.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Policy / Arm</th>
          <th class="num">Tol</th>
          <th class="num">Yr 1 ESI</th>
          <th class="num">Yr 10 ESI</th>
          <th class="num">10-Yr Ins.</th>
          <th class="num">10-Yr ESI</th>
          <th class="num">10-Yr Off.</th>
          <th class="num">10-Yr Net</th>
        </tr>
      </thead>
      <tbody>', paste(ps_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Protocol deviation logged 2026-12-20: secondary Public Option sensitivities are trimmed to <code>abraham_r_est</code> (1e-8) and <code>bds_replacement</code> (audited 1e-4, max error 0.0070%); Vistnes, Ex 2, and CI arms were not run on Public Option and are not inferred from ePTC.</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 6. Non-Persistence Employer Sensitivities (r = 0 Converged)</div>
    <div class="fig-sub">Self-employed COW 6/7 freezes, MEPS-IC I.B.2 P0 refit invariance, AFG 500+ 95% CI, and kappa_1000p = 0 stress test.</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Policy</th>
          <th>Sensitivity Arm</th>
          <th class="num">Insured</th>
          <th class="num">ESI</th>
          <th class="num">Off. Lost</th>
          <th class="num">1000+ Lost</th>
          <th class="num">Net Fed</th>
        </tr>
      </thead>
      <tbody>', paste(emp_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Source: <code>employer_sensitivities_v035.csv</code> &amp; <code>afg_kappa_refits_v035.csv</code>. Re-solving AFG <code>kappa</code> under MEPS-IC 2025 <code>I.B.2</code> <code>P0</code> matches AFG to 1.39e-7 and shifts ePTC lost offers only 2.043M to 2.082M (confirming first-order invariance). Both AFG <code>500+</code> 95% CI endpoints are strictly feasible; <code>kappa_1000p = 0</code> breaks AFG <code>500+</code> by 80.0%. MBI <code>mbi_lambda</code> bracket (<code>mbi_lambda_bracket_v035.csv</code>): 0.1 gives +0.680M ins / +$5.58B vs. 0.5 +0.633M / +$4.99B.</div>
  </div>
</section>

<!-- ================= TAB 5 ================= -->
<section id="tab-empirical" class="tab-panel">
  <div class="prose">
    <p>Four external checks test the employer module without fitting to any of them. First, the MEPS-IC 2012&ndash;2016 Medicaid expansion difference-in-differences finds near-zero offer changes overall (-0.27 pp, SE 0.70 pp) and at 1,000+ firms (+0.05 pp, SE 0.21 pp), while 100&ndash;999 firms show a noisy -2.82 pp drop (SE 1.35 pp, 95% CI [-5.47, -0.18]). PROMPT&rsquo;s reverse-shock simulation (<code>p3_switch_a()</code>) predicts -0.072 pp long-run and -0.013 pp by Year 3 overall, sitting inside the empirical 95% CIs for all firms, &lt;50, 25&ndash;99, and 1,000+ (with low statistical power disclosed) while missing the noisy 100&ndash;999 bin. Second, the MEPS-IC <code>P0</code> bridge resolves the apparent 98.15M vs. 84.53M gap as workplace offers (<code>I.B.2</code>) versus personal eligibility (<code>I.B.2 x I.B.2.a</code>).</p>
    <p>Third, two over-identification checks explicitly flag the limits of a homogeneous stationary Markov chain: implied stationary offer rates fall 11.7 pp (employee-weighted) to 25.8 pp (establishment-pooled) below cross-sectional MEPS-IC levels because gross transitions omit net firm entry and exit, and MEPS-IC 2025 shows a steep firm-age gradient (18.6% offer rate under 5 years vs. 56.1% at 20+ years).</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 7. MEPS-IC 2012&ndash;2016 Medicaid Expansion DiD vs. PROMPT Reverse-Shock Implied DiD</div>
    <div class="fig-sub">Percentage-point change in private-sector offer rates (19 early-expansion states vs. 19 non-expansion states).</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Firm Size Bin</th>
          <th class="num">MEPS-IC 2012&ndash;2016 Empirical DiD</th>
          <th class="num">PROMPT r = 0 Limit</th>
          <th class="num">PROMPT r_w Year 3</th>
        </tr>
      </thead>
      <tbody>', paste(did_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Source: <code>meps_ic_2012_2016_expansion_did.csv</code> and <code>meps_did_reverse_shock_v035.csv</code>. Because empirical CIs span +/-0.41 to +/-1.37 pp, passing this check rules out large implausible Medicaid crowd-out rather than proving exact parameter identification.</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 8. MEPS-IC 2025 P0 Denominator Bridge (Workplace Offer vs. Personal Eligibility)</div>
    <div class="fig-sub">Matched private workers in CPS ASEC 2026 vs. MEPS-IC 2025 Tables I.B.2 (workplace offer) and I.B.2.a (worker eligibility).</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Firm Size</th>
          <th class="num">CPS Workers</th>
          <th class="num">Model Mean P0</th>
          <th class="num">MEPS I.B.2</th>
          <th class="num">MEPS I.B.2.a</th>
          <th class="num">Implied Elig.</th>
          <th class="num">CPS Obs. Elig.</th>
        </tr>
      </thead>
      <tbody>', paste(p0_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">Source: <code>p0_denominator_bridge.csv</code>. At 1,000+ firms, model mean <code>P0</code> (96.5%) matches MEPS-IC 2025 <code>I.B.2</code> (96.3%, SE 0.58) directly; multiplying by <code>I.B.2.a</code> (80.9%) gives 77.9% personal eligibility vs. 82.3% CPS observed. IRC 4980H statutory exposure appendix (<code>irc4980h_statutory_exposure.csv</code>) shows 1.34&ndash;2.47 logit units of constant-law exposure that cancels in current-law policy deltas.</div>
  </div>
</section>

<!-- ================= TAB 6 ================= -->
<section id="tab-tier2" class="tab-panel">
  <div class="prose">
    <p>Because Core v0.3.5 keeps household Tier 1 parameters locked, all 44 Tier 2 real-world backcast rows match Core v0.3 to exactly <code>0.000000</code>: 2025&ndash;26 individual market -21.2% (pass, post-revision, band -22% to -10%), &gt;400% FPL cliff -28.5% (fail, post-revision, vs. -34.7% reference), 2018 silver loading 250&ndash;400% FPL +47.6% (fail, post-revision, vs. +8% to +14% band), and unwinding OFF share 2.43%.</p>
    <p>Three newly executed v0.3.5 diagnostics clarify the remaining household misses. Fixing <code>21_v03_heldout.R:60</code> to shock only Silver premiums on mixed-ESI family columns weakens Tebaldi Table 3 row 4 slightly across all seven age bins (honest miss: aggregate 3-tier metal nesting lacks multi-insurer differentiation). The W19 CMS 2025&ndash;2026 OEP check by age shows a uniform -16.8 to -22.4 pp overshoot across all six age bands, pointing squarely to first-year auto-renewal inertia rather than age-slope miscalibration.</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Figure 3. Held-Out Tebaldi Table 3 Row 4 (+1% Silver Premium Response, Pure Silver Shock)</div>
    <div class="fig-sub">Percent change in Silver enrollment by age bin. Worker ESI take-up (-0.0865) and child CHIP crowd-out (0.5283) both pass.</div>
    ', svg_tebaldi_row4(), '
    <div class="fig-note">Source: <code>heldout/tebaldi_row4_silver.csv</code>. Young/old ratio is 2.21 (fixed) vs. 2.20 (legacy) against Tebaldi 1.47.</div>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 9. W19 CMS OEP 2025&ndash;2026 Marketplace Change by Age Band &amp; Read-Only Audits</div>
    <div class="fig-sub">Observed CMS Open Enrollment Period change vs. PROMPT steady-state expiration (offers fixed).</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Age Band</th>
          <th class="num">CMS OEP 2025</th>
          <th class="num">CMS OEP 2026</th>
          <th class="num">CMS % Chg</th>
          <th class="num">PROMPT % Chg</th>
          <th class="num">Gap (pp)</th>
        </tr>
      </thead>
      <tbody>', paste(w19_rows, collapse = "\n"), '</tbody>
    </table>
    <div class="fig-note">W19 D34 ACS 50&ndash;64 share &ge;400% FPL (<code>w19_d34_acs_age_share_v035.csv</code>): stock 36.1% vs. ACS 35.3% (+0.8 pp, within +/-5 pp margin), delta 59.1% vs. ACS 41.3% (+17.8 pp miss; strict &gt;400% differs &lt;0.05 pp). Read-only audits: <code>budget_frac = 0.30</code> blocks at least one nongroup plan for 25.68M family-HIU persons and 25.40M singles; MediKids ECD predicts 6.84M vs. 7.23M observed with +20.40M dual-covered children; Arkansas 2018 CPS 30&ndash;49 sample has 44 reporting Medicaid / 63 adjusted / 85 applicable records.</div>
  </div>
</section>

<!-- ================= TAB 7 ================= -->
<section id="tab-gov" class="tab-panel">
  <div class="prose">
    <p>Every design choice, code edit, and protocol deviation in Core v0.3.5 went through independent review by Claude Opus 5.5 and Codex Astra before execution. Pre-Phase-3 code audits caught five blocking issues prior to any policy run (PE 2025 vs. 2026 OASDI cap overlap, holder-2 MTR separation, outer-loop state commitment, zero-shock logit round-trip guard, and MBI <code>mbi_stable_sum</code> gating). All 17 fast tests (92/92 v0.3.5 plumbing assertions) and all 10 slow tests (including <code>check_v02_fixture</code> 7/7 <code>IDENTICAL</code>) passed.</p>
  </div>

  <div class="fig-box">
    <div class="accent-bar"></div>
    <div class="fig-title">Table 10. Dated Protocol Deviations, Paired Tolerance Audits &amp; Numerical Conservation</div>
    <div class="fig-sub">All headline paths and static ladders ran at strict 1e-8; secondary-arm tolerances were gated by paired accuracy audits (&lt; 1% of gap from primary_rw).</div>
    <table class="booktabs">
      <thead>
        <tr>
          <th>Audit / Disclosure</th>
          <th>Scope</th>
          <th class="num">Result / Max Error</th>
          <th>Disposition</th>
        </tr>
      </thead>
      <tbody>
        <tr><td>ePTC 1e-4 vs. 1e-8 audit</td><td><code>abraham_r_est</code> (perm &amp; temp)</td><td class="num">perm 0.036%; temp Yr 10 1.0114%</td><td><code>eptc_temp</code> failed 1% gate; 5 arms kept at 1e-8</td></tr>
        <tr><td>ePTC 1e-5 vs. 1e-8 audit</td><td><code>abraham_r_est</code> (temp, 23 metrics)</td><td class="num">0.0109% (all 4 Yr-10 &le; 0.0063%)</td><td>PASS 23/23; last 5 arms run at 1e-4 / 1e-5</td></tr>
        <tr><td>Public Option 1e-4 vs. 1e-8 audit</td><td><code>abraham_r_est</code> (7 metrics, pooled max/max)</td><td class="num">0.0070% ($31k / $457M)</td><td>PASS 7/7 pooled max/max ratios (does not bound each individual year); <code>bds_replacement</code> at 1e-4; other PO arms trimmed</td></tr>
        <tr><td>Rule 2 stop-rule deviation (2-cycle)</td><td><code>vistnes_strict_boundB</code> Yr 2 (perm &amp; temp)</td><td class="num">gap 0.018; Yr-2 diff 28.8 ins. / $2.49M</td><td>Owner signed off 2026-12-21: diagnostic only, excluded from converged ranges; <code>allow_2cycle</code> enabled post-failure, half A carried into Yr 3 (CSV: 1 holder + 10 gainers; pid 3198702 in diagnostic log)</td></tr>
        <tr><td>Rule 5 coverage conservation</td><td>All 6 static + 4 primary + 12 sens. arms</td><td class="num">MBI -4.8e-14M; 5 rows 1.08&ndash;1.52e-12M</td><td>Owner signed off 2026-12-21: prereg &lt; 1e-12M criterion missed on 5 rows (primary Yr 3 perm/temp 1.52e-12, strict A perm 1.08e-12, strict B 1.18/1.23e-12; not loosened; uncompensated <code>p2_coverage()</code> sum, Neumaier fix in v0.3.10). Ledger 0.00.</td></tr>
      </tbody>
    </table>
    <div class="fig-note">Sources: <code>tol_audit_v035_eptc.csv</code>, <code>tol_audit_v035_eptc_1e5.csv</code>, <code>tol_audit_v035_po.csv</code>, <code>vistnes_boundB_2cycle_diag.csv</code>, <code>docs/v035_referee_log.md</code>.</div>
  </div>

  <div class="callout">
    <strong>Unanimous v0.3.10 Runtime &amp; Modeling Roadmap (Owner + Opus + Codex; v0.4 Reserved as Final Lock):</strong>
    Running 12 ten-year in-loop sensitivity arms (~400+ full equilibrium solves) was a one-time benchmark. In v0.3.10, routine scoring keeps sourced employer persistence (<code>r_w = 0.934</code>) while cutting runtime <strong>5x&ndash;15x</strong> via: (1) <strong>closed-form offer ramping + inner household/premium repricing</strong> off one long-run <code>P*</code> solve (never single-solve output scaling), gated by one full in-loop validation check per version on the four headline policies (switching to in-loop if 10-yr offer share misses &gt; 1 pp or 10-yr repriced fiscal cost misses &gt; 1%); (2) <strong>Public Option inner-loop warm-starting</strong> of <code>(L, L_po)</code>, static-utility caching, damped/Anderson outer offer acceleration (which also removes single-record budget-cliff 2-cycles), and Neumaier summation in <code>p2_coverage()</code>; and (3) deferred v0.3.10 behavioral work (leading to v0.4 final lock) on MediKids ECD dual-stacking, SIPP monthly hours volatility, household auto-renewal friction, testing/smoothing the 30% budget cliff, and multi-plan Silver differentiation. Full restart brief in <code>docs/v0310_handoff.md</code>.
  </div>
</section>

</div>
<script>
(function(){
  var btns = document.querySelectorAll("nav.tabs button");
  var panels = document.querySelectorAll("section.tab-panel");
  btns.forEach(function(b){
    b.addEventListener("click", function(){
      var id = b.getAttribute("data-tab");
      btns.forEach(function(x){ x.classList.toggle("active", x === b); });
      panels.forEach(function(p){ p.classList.toggle("active", p.id === "tab-" + id); });
    });
  });
})();
</script>
</body>
</html>
')

out_path <- file.path(root, "prompt_v035_report.html")
writeLines(html, out_path, useBytes = TRUE)
cat(sprintf("[RENDER-v035] Wrote %s (%.1f KB)\n", out_path, file.info(out_path)$size / 1024))
