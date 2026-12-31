# v05_scorecard_page.R: builds docs/v05/historical_scorecard.html from the official Stage 2A tables. Runs no model.
#   Rscript choice_model/comparisons/v05_scorecard_page.R [output.html]
# Every PROMPT value comes from results/v05/*.csv. Published benchmarks that the tables hold only as text
# (ranges, bands fixed before grading) are typed once in `ev` below, and the script stops if scorecard.csv disagrees.

out <- c(commandArgs(trailingOnly = TRUE), "docs/v05/historical_scorecard.html")[1]
rd <- function(f) utils::read.csv(file.path("results/v05", f), check.names = FALSE, na.strings = c("", "NA"))
sc <- rd("scorecard.csv"); t1b <- rd("t1b_observed_prices.csv"); t2 <- rd("t2_three_run_bridge.csv")
t3 <- rd("t3_arpa_evidence_national.csv"); t4 <- rd("t4_silver_loading_audit.csv")
t5 <- rd("t5_medicaid_destinations.csv"); t6 <- rd("t6_literature_audit.csv")

ver <- trimws(readLines("VERSION")[1])   # 0.5.0 runs the 0.4.4 engine unchanged, so the saved 0.4.4 runs are its results
esc <- function(x) gsub(">", "&gt;", gsub("<", "&lt;", gsub("&", "&amp;", x)))
num <- function(v, d = 1, plus = FALSE) {   # real minus sign, half away from zero
  r <- floor(abs(v) * 10^d + 0.5 + 1e-9) / 10^d
  s <- formatC(r, format = "f", digits = d, big.mark = ",")
  paste0(ifelse(v < 0 & r > 0, "\u2212", ifelse(plus & r > 0, "+", "")), s)
}
pick <- function(id, pat) { i <- which(sc$test_id == id & grepl(pat, sc$metric, fixed = TRUE)); stopifnot(length(i) == 1); sc[i, ] }

# ---- published evidence and bands ---------------------------------------------------------------
ev <- list(june = list(pt = -18, rng = c(-18.7, -12.7), band = c(-22, -10)),
           paid = list(pt = -11.974),
           le400 = list(pt = -3.618, rough = c(-11.5, -10.7)),
           gt400 = list(two = c(-34.671, -15.73), band = c(-55, -35)),
           s250 = list(pt = 7.9, se = 3.5, band = c(0.9, 14.9)), s300 = list(pt = 16.5, se = 8.4),
           esi = list(rng = c(-0.10, -0.03)), child = list(rng = c(0.25, 0.55)))
r_june <- pick("T1A", "June"); r_paid <- pick("T1A", "Feb paid"); r_le <- pick("T1A", "<=400%"); r_gt <- pick("T1A", ">400%")
r_s250 <- pick("T4", "250-300%"); r_s300 <- pick("T4", "300-400%"); r_esi <- pick("T6B", "Worker"); r_child <- pick("T6C", "Child")
stopifnot(all.equal(c(r_june$comparison_value, r_paid$comparison_value, r_le$comparison_value, r_gt$comparison_value, r_s250$comparison_value, r_s300$comparison_value),
                    c(ev$june$pt, ev$paid$pt, ev$le400$pt, ev$gt400$two[1], ev$s250$pt, ev$s300$pt), tolerance = 1e-6),
          grepl("-18.7% to -12.7%", r_june$uncertainty_or_sensitivity, fixed = TRUE), grepl("[-22%, -10%]", r_june$historical_grade, fixed = TRUE),
          grepl("-10.7% to -11.5%", r_le$uncertainty_or_sensitivity, fixed = TRUE), grepl("-15.73%", r_gt$uncertainty_or_sensitivity, fixed = TRUE),
          grepl("[-55%, -35%]", r_gt$historical_grade, fixed = TRUE), grepl("[0.9%, 14.9%]", r_s250$historical_grade, fixed = TRUE),
          grepl("[-0.10, -0.03]", r_esi$uncertainty_or_sensitivity, fixed = TRUE), grepl("[0.25, 0.55]", r_child$uncertainty_or_sensitivity, fixed = TRUE))

# ---- drawing: percentage x positions, so a ruler reflows without a script and dots stay round ----
P <- function(v, dom) sprintf("%.3f%%", 100 * (v - dom[1]) / diff(dom))
rect <- function(a, b, dom, y, h, cls) sprintf('<rect class="%s" x="%s" y="%s" width="%.3f%%" height="%s"/>', cls, P(a, dom), y, 100 * (b - a) / diff(dom), h)
line <- function(a, b, dom, y1, y2, cls) sprintf('<line class="%s" x1="%s" x2="%s" y1="%s" y2="%s"/>', cls, P(a, dom), P(b, dom), y1, y2)
txt <- function(v, dom, y, s, cls = "tick", anchor = "middle", dx = 0) sprintf('<text class="%s" x="%s" y="%s" dx="%s" text-anchor="%s">%s</text>', cls, P(v, dom), y, dx, anchor, s)
evidence <- function(e, dom, cy, h = 24, labels = TRUE) {   # each kind of evidence has its own mark
  o <- character()
  if (!is.null(e$rng)) o <- c(o, rect(e$rng[1], e$rng[2], dom, cy - h / 3, h * 2 / 3, "rng"))
  if (!is.null(e$rough)) o <- c(o, rect(e$rough[1], e$rough[2], dom, cy - h / 3, h * 2 / 3, "rough"))
  if (!is.null(e$se)) { ci <- e$pt + c(-2, 2) * e$se
    o <- c(o, line(ci[1], ci[2], dom, cy, cy, "ci"), line(ci[1], ci[1], dom, cy - 5, cy + 5, "ci"), line(ci[2], ci[2], dom, cy - 5, cy + 5, "ci")) }
  if (!is.null(e$two)) { o <- c(o, line(e$two[1], e$two[2], dom, cy, cy, "two"), line(e$two[1], e$two[1], dom, cy - h / 2, cy + h / 2, "obs"), line(e$two[2], e$two[2], dom, cy - h / 2, cy + h / 2, "obs"))
    if (labels) o <- c(o, txt(e$two[1], dom, cy - h / 2 - 5, "known incomes", "mark"), txt(e$two[2], dom, cy - h / 2 - 5, "with unknown", "mark")) }
  if (!is.null(e$pt)) o <- c(o, line(e$pt, e$pt, dom, cy - h / 2, cy + h / 2, "obs"))
  paste(o, collapse = "")
}
nearest_edge <- function(p, e) {   # distance runs to the edge of the evidence, and vanishes inside it
  if (!is.null(e$two)) return(p)
  r <- if (!is.null(e$rng)) range(e$rng) else if (!is.null(e$se)) e$pt + c(-2, 2) * e$se else if (!is.null(e$rough)) range(e$rough, e$pt) else c(e$pt, e$pt)
  min(max(p, r[1]), r[2])
}
ruler <- function(p, e, dom, ticks, fmt, label) {
  cy <- 30; g <- nearest_edge(p, e)
  o <- c(line(dom[1], dom[2], dom, cy, cy, "axis"), if (dom[1] <= 0 && dom[2] >= 0) line(0, 0, dom, 14, 46, "zero"),
         evidence(e, dom, cy), if (g != p) line(p, g, dom, cy, cy, "gap"),
         if (!is.null(e$band)) c(line(e$band[1], e$band[2], dom, 52, 52, "band"), line(e$band[1], e$band[1], dom, 47, 52, "band"), line(e$band[2], e$band[2], dom, 47, 52, "band")),
         sprintf('<circle class="dot" cx="%s" cy="%s" r="7"/>', P(p, dom), cy),
         vapply(ticks, function(t) txt(t, dom, 71, fmt(t), if (t %in% c(ticks[1], 0, ticks[length(ticks)])) "tick" else "tick mid", if (t == dom[1]) "start" else if (t == dom[2]) "end" else "middle"), ""))
  sprintf('<svg class="ruler" height="76" role="img" aria-label="%s">%s</svg>', esc(label), paste(o, collapse = ""))
}
row <- function(title, note, code, p, e, dom, ticks, fmt, pv, ov_label, ov, status) sprintf(
  '<div class="row"><div class="what"><h4>%s</h4><p>%s</p><p class="code">Test %s</p></div>%s<div class="vals"><p class="pv">PROMPT %s</p><p class="ov">%s %s</p><p class="st">%s</p></div></div>',
  title, note, code, ruler(p, e, dom, ticks, fmt, sprintf("PROMPT %s. %s %s. %s", pv, ov_label, ov, status)), pv, ov_label, ov, status)
fam <- function(t) sprintf('<p class="fam">%s</p>', t)
pc <- function(v) paste0(num(v, 0), "%")

D1 <- c(-60, 0); K1 <- c(-60, -40, -20, 0); D4 <- c(-5, 40); K4 <- c(0, 10, 20, 30, 40)
v1 <- function(r) paste0(num(r$prediction), "%")
rows_t1 <- list(
  paid = row("Marketplace enrollment, February", "PROMPT predicts close to twice the drop that happened. The count is paid enrollment at all ages; PROMPT covers people under 65 and has no automatic renewal, which slows real-world losses.", "T1A",
             r_paid$prediction, ev$paid, D1, K1, pc, v1(r_paid), "Observed", "\u221212.0%", "Large gap. Partly comparable"),
  le = row("Marketplace, income up to 400% of poverty", "The solid mark counts plan selections, not paid enrollment. The dashed box is a rough estimate of the paid loss. PROMPT overshoots both.", "T1A",
           r_le$prediction, ev$le400, D1, K1, pc, v1(r_le), "Selections", "\u22123.6%", "Large gap. Partly comparable"),
  gt = row("Marketplace, income above 400% of poverty", "Observed plan selections depend on how people with no recorded income are counted, and PROMPT falls between the two readings. It still failed the band used to grade it, \u221255% to \u221235%.", "T1A",
           r_gt$prediction, ev$gt400, D1, K1, pc, v1(r_gt), "Selections", "\u221234.7% or \u221215.7%", "Failed its band. Partly comparable"),
  june = row("Individual market, June", "On and off the Marketplace together. PROMPT lands inside the band used to grade it, \u221222% to \u221210%, but its drop is 2.8 to 8.8 points larger than the reference range, which allows for up to 1.5 million federal removals.", "T1A",
             r_june$prediction, ev$june, D1, K1, pc, v1(r_june), "Observed", "\u221218.0%, range \u221218.7% to \u221212.7%", "Weak pass. Partly comparable"))
row_s250 <- row("Income 250 to 300% of poverty", "The study compares neighboring counties across state lines, 2015 to 2021. PROMPT overshoots under every way of counting enrollees we checked.", "T4",
                r_s250$prediction, ev$s250, D4, K4, pc, paste0(num(r_s250$prediction, plus = TRUE), "%"), "Study", "+7.9% (SE 3.5)", "Failed. Partly comparable")
row_s300 <- row("Income 300 to 400% of poverty", "PROMPT sits inside the interval, but so would almost anything from no effect to a one-third increase. The record calls this inconclusive.", "T4",
                r_s300$prediction, ev$s300, D4, K4, pc, paste0(num(r_s300$prediction, plus = TRUE), "%"), "Study", "+16.5% (SE 8.4)", "Inconclusive")
row_esi <- row("Workers taking up job coverage", "How much take-up falls when workers' own premium share rises. PROMPT is just past the edge of the published range. An earlier version, v0.3, was inside it at \u22120.087.", "T6B",
               r_esi$prediction, ev$esi, c(-0.14, 0), c(-0.14, -0.10, -0.05, 0), function(v) num(v, 2), num(r_esi$prediction, 3), "Published", "\u22120.10 to \u22120.03", "Just outside. Partly comparable")
row_child <- row("Children gaining Medicaid or CHIP", "Of each new child enrolled, the share who had private coverage before. PROMPT is near the top of the published range, and the test is a larger, more uniform expansion than the ones studied.", "T6C",
                 r_child$prediction, ev$child, c(0, 0.7), c(0, 0.2, 0.4, 0.6, 0.7), function(v) num(v, 1), num(r_child$prediction, 2), "Published", "0.25 to 0.55", "Passed. Partly comparable")

# ---- T6A: seven ages on one shared axis ----
ta <- t6[t6$test_id == "T6A" & grepl("^tb_", t6$metric), ]; Da <- c(-3, 0); stopifnot(nrow(ta) == 7)
age_rows <- vapply(seq_len(7), function(i) { r <- ta[i, ]; e <- list(pt = r$comparison_value, se = r$se); a <- gsub("_", " to ", sub("tb_", "", r$metric))
  sprintf('<div class="age"><span class="lab">Ages %s</span><svg class="ruler" height="26" role="img" aria-label="Ages %s: PROMPT %s, study %s">%s</svg><span class="av"><b>%s</b> <i>%s</i></span></div>',
    a, a, num(r$prediction, 2), num(r$comparison_value, 2),
    paste0(line(-3, 0, Da, 13, 13, "axis"), line(0, 0, Da, 0, 26, "zero"), line(r$prediction, nearest_edge(r$prediction, e), Da, 13, 13, "gap"), evidence(e, Da, 13, 16), sprintf('<circle class="dot" cx="%s" cy="13" r="6"/>', P(r$prediction, Da))),
    paste0(num(r$prediction, 2), "%"), paste0(num(r$comparison_value, 2), "%")) }, "")
age_axis <- sprintf('<div class="age"><span class="lab"></span><svg class="ruler" height="20" aria-hidden="true">%s</svg><span class="av"></span></div>',
  paste(vapply(-3:0, function(t) txt(t, Da, 14, paste0(num(t, 0), "%"), "tick", if (t == -3) "start" else if (t == 0) "end" else "middle"), ""), collapse = ""))
yo <- t6[t6$metric == "young_old_ratio", ]

# ---- Chart A: the same drop under actual 2026 prices ----
arms <- c(T1A_endog = "Model's own premiums", T1B_1_nat_lvl = "National price rise", T1B_2_st_bench = "State price rises", T1B_3_obs_rat = "Plus bronze and gold ratios", T1B_4_py26_des = "Plus 2026 plan designs")
Dp <- c(-45, 0)
panel <- function(metric, title, sub, e) {
  L <- vapply(names(arms), function(a) { v <- t1b$value[t1b$scope == "all_51" & t1b$metric == metric & t1b$arm == a]; stopifnot(length(v) == 1)
    ee <- paste0(if (!is.null(e$rng)) rect(e$rng[1], e$rng[2], Dp, -4, 38, "rng"), if (!is.null(e$rough)) paste0(line(e$rough[1], e$rough[1], Dp, -4, 34, "roughl"), line(e$rough[2], e$rough[2], Dp, -4, 34, "roughl"), if (a == names(arms)[1]) line(e$rough[1], e$rough[2], Dp, -4, -4, "roughl"), if (a == names(arms)[5]) line(e$rough[1], e$rough[2], Dp, 34, 34, "roughl")),
                 paste(vapply(c(e$pt, e$two), function(x) line(x, x, Dp, -4, 34, "obs thin"), ""), collapse = ""))
    sprintf('<div class="pl"><span>%s</span><svg height="30" role="img" aria-label="%s: %s percent">%s%s<circle class="%s" cx="%s" cy="15" r="6"/></svg><b>%s%%</b></div>',
            arms[[a]], arms[[a]], num(v), line(-45, 0, Dp, 15, 15, "axis"), ee, if (a == "T1A_endog") "dot" else "hollow", P(v, Dp), num(v)) }, "")
  ax <- sprintf('<div class="pl ax"><span></span><svg height="18" aria-hidden="true">%s</svg><b></b></div>', paste0(txt(-45, Dp, 13, "\u221245%", "tick", "start"), txt(-30, Dp, 13, "\u221230"), txt(-15, Dp, 13, "\u221215"), txt(0, Dp, 13, "0", "tick", "end")))
  sprintf('<div class="panel"><h4>%s</h4><p class="sub">%s</p>%s%s</div>', title, sub, paste(L, collapse = ""), ax)
}
panels <- paste0(panel("marketplace", "Marketplace, February", "Observed paid enrollment: \u221212.0%", ev$paid),
  panel("individual_market", "Individual market, June", "Observed: \u221218.0%. Reference range: \u221218.7% to \u221212.7%", ev$june),
  panel("mkt_le400", "Marketplace, up to 400% of poverty", "Selections: \u22123.6%. Rough paid estimate: \u221211.5% to \u221210.7%", ev$le400),
  panel("mkt_gt400", "Marketplace, above 400% of poverty", "Selections: \u221234.7%, or \u221215.7% with unknown incomes", ev$gt400))

# ---- Chart B: three-run bridge ----
b2 <- function(run, g) { v <- t2$change_m[t2$run == run & t2$convention == "esi_priority" & t2$group == g]; stopifnot(length(v) == 1); v }
runs <- c(Run1_2025_rev_fixed = "2025 population, job offers fixed", Run2_2026_ext_fixed = "2026 population, job offers fixed", Run3_2026_ext_full = "2026 population, employers respond")
bars <- function(g, title) sprintf('<div class="panel"><h4>%s</h4><p class="sub">Millions of people</p>%s</div>', title,
  paste(vapply(names(runs), function(r) { v <- b2(r, g); sprintf('<div class="bar"><span>%s</span><svg height="22" role="img" aria-label="%s million"><rect class="%s" x="0" y="2" width="%.2f%%" height="18"/><line class="zero" x1="0" x2="0" y1="0" y2="22"/></svg><b>%s</b></div>',
    runs[[r]], num(abs(v), 2), if (r == "Run1_2025_rev_fixed") "b1" else "b3", 100 * abs(v) / 4, num(abs(v), 2)) }, ""), collapse = ""))
offer <- b2("Run2_2026_ext_fixed", "ESI") - b2("Run3_2026_ext_full", "ESI"); tot <- -b2("Run3_2026_ext_full", "ESI")

# ---- text tables ----
tab <- function(head, body, cls = "", cap = NULL) sprintf('%s<div class="tw"><table class="%s"><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>', if (is.null(cap)) "" else sprintf('<h4 class="cap">%s</h4>', cap), cls,
  paste0('<th scope="col">', head, "</th>", collapse = ""), paste(apply(body, 1, function(r) paste0("<tr><th scope=\"row\">", r[1], "</th>", paste0("<td>", r[-1], "</td>", collapse = ""), "</tr>")), collapse = "\n"))
arpa <- tab(c("Year", "Average paid enrollment, millions", "Change from prior year", "Average premium after credits, monthly"),
  cbind(t3$year, num(t3$annual_avg_paid / 1e6, 2), ifelse(is.na(t3$yoy_annual_pct), "", paste0(num(t3$yoy_annual_pct, plus = TRUE), "%")), paste0("$", num(t3$avg_net_prm, 2))), "narrow")
g5 <- function(a, k) paste0(num(t5[t5$fpl_bin == "all" & t5$offer_access == a, k]), "%")
kff <- c("43.4%", "30.2%", "15.1%"); stopifnot(all(vapply(sub("%", "", kff), grepl, TRUE, x = pick("T5", "Medicaid")$uncertainty_or_sensitivity, fixed = TRUE)))
dest <- tab(c("Where they end up", "PROMPT, everyone losing Medicaid", "PROMPT, those with a job offer of coverage", "KFF survey, 2023-24"),
  cbind(c("Uninsured", "Job coverage", "Marketplace"), vapply(c("UN_pct", "ESI_pct", "MKT_pct"), function(k) g5("all", k), ""), vapply(c("UN_pct", "ESI_pct", "MKT_pct"), function(k) g5("any_esi_offer", k), ""), kff), "narrow")

w <- function(x) ifelse(is.na(x), "None", gsub("-(?=[0-9.])(?<![0-9A-Za-z]-)", "\u2212", esc(x), perl = TRUE))
n0 <- function(x) ifelse(is.na(x), "None", sub("-", "\u2212", format(x, trim = TRUE)))
n0 <- Vectorize(n0)
full <- tab(c("Test", "Measure", "PROMPT", "Comparison", "Difference", "Detail and sensitivity", "Recorded grade", "0.5 comparability", "0.5 assessment"),
  cbind(sc$test_id, w(sc$metric), n0(sc$prediction), n0(sc$comparison_value), n0(sc$signed_diff), w(sc$uncertainty_or_sensitivity), w(gsub("_", " ", sc$historical_grade)), w(gsub("_", " ", sc$comparability)), w(sc$assessment_05)), "wide")
mk <- c("individual_market", "marketplace", "mkt_le400", "mkt_gt400", "mkt_100_250", "mkt_250_300", "mkt_300_400")
armsx <- c(arms[1:4], T1B_sens_kff51 = "Same, with KFF prices only", T1B_sens_cpiH1 = "Same, with first-half CPI", arms[5])
steps <- function(s, a) t(vapply(names(a), function(k) c(a[[k]], vapply(mk, function(m) paste0(num(t1b$value[t1b$scope == s & t1b$metric == m & t1b$arm == k], 2), "%"), "")), character(8)))
hs <- c("Prices used", "Individual market", "Marketplace", "Up to 400%", "Above 400%", "100-250%", "250-300%", "300-400%")
price_all <- tab(hs, steps("all_51", armsx), "nums", "All states and DC: percent change in enrollment, 2025 to 2026, by income as a percent of poverty")
price_30 <- tab(hs, steps("matched_30_cms", arms[c(1, 4)]), "nums", "Only the 30 states with matched federal price files")
d4 <- c(credit_eligible = "Eligible for credits", credit_receiving_hh = "Household receives credits", credit_receiving_strict = "Person receives credits, strict", fixed_start_mask = "Received credits at the start", all_marketplace = "All Marketplace enrollees")
t4v <- function(b, d) paste0(num(t4$pct_change[t4$case == "2_silver_from_broad" & t4$band == b & t4$definition == d], 2, TRUE), "%")
t4tab <- tab(c("Who is counted in PROMPT", "250-300% of poverty", "300-400% of poverty"), rbind(t(vapply(names(d4), function(k) c(d4[[k]], t4v("250_300", k), t4v("300_400", k)), character(3))),
  c("Study, border counties", "+7.90% (SE 3.5)", "+16.50% (SE 8.4)"), c("Study, all counties", "+28.30% (SE 10.5)", "+38.90% (SE 12.3)")), "nums narrow", "Silver loading: percent change in enrollment")

# ---- comparisons with other models: saved Stage 3 estimates, no pass or fail ----
cm <- rd("stage3_cross_model_comparison.csv"); g <- function(id, k) { v <- cm[cm$row_id == id, k]; stopifnot(length(v) == 1, !is.na(v)); v }
pj <- rd("stage3_projections_9yr.csv"); recon <- function(id) pj$fy2735_net_b[pj$run_id == id]
mrow <- function(title, note, code, p, alt, oth, dom, ticks, fmt, pv, ov, st, altv = NULL, hollow = NULL) {   # oth: named values, one diamond each
  cy <- 38   # other models sit above the line, so they never hide the dot
  o <- c(line(dom[1], dom[2], dom, cy, cy, "axis"), line(0, 0, dom, 22, 54, "zero"), if (!is.null(alt)) line(p, alt, dom, cy, cy, "pr"),
         vapply(hollow, function(h) sprintf('<circle class="hollow" cx="%s" cy="%s" r="5"/>', P(h, dom), cy), ""),
         sprintf('<circle class="dot" cx="%s" cy="%s" r="7"/>', P(p, dom), cy),
         vapply(names(oth), function(n) paste0(sprintf('<svg x="%s" y="%s" overflow="visible"><path class="om" d="M0 -8L8 0L0 8L-8 0Z"/></svg>', P(oth[[n]], dom), cy - 14), txt(oth[[n]], dom, 10, n, "mark")), ""),
         vapply(ticks, function(t) txt(t, dom, 75, fmt(t), if (t %in% c(ticks[1], 0, ticks[length(ticks)])) "tick" else "tick mid", if (t == dom[1]) "start" else if (t == dom[2]) "end" else "middle"), ""))
  sprintf('<div class="row"><div class="what"><h4>%s</h4><p>%s</p><p class="code">Comparison %s</p></div><svg class="ruler" height="80" role="img" aria-label="%s">%s</svg><div class="vals"><p class="pv">PROMPT %s</p>%s<p class="st">%s</p></div></div>',
    title, note, code, esc(sprintf("PROMPT %s. %s. %s", pv, paste(ov, collapse = ". "), if (is.null(altv)) "" else altv)), paste(o, collapse = ""), pv, paste0('<p class="ov mv">', ov, "</p>", collapse = ""), paste0(if (is.null(altv)) "" else sprintf('<span class="alt">%s</span><br>', altv), st))
}
mm <- function(v) paste0(num(v, 1, TRUE), "M"); m0 <- function(v) paste0(num(v, 0), "M"); b0 <- function(v) paste0("$", num(v, 0), "B")
F9 <- "PROMPT_v044_FY2735_full"; G9 <- "PROMPT_v044_FY2735_gradual"; Y1 <- "PROMPT_v044_2026_full"; YF <- "PROMPT_v044_2026_fixed"; YG <- "PROMPT_v044_2026_gradual_yr1"
CS <- "CBO_61734_FY2735"; CJ <- "CBO_60437_FY2534"; UR <- "Urban_U06_2026"; RA <- "RAND_R06_2023_sunset"
Di <- c(0, 6); Ki <- c(0, 2, 4, 6); De <- c(-6, 0); Ke <- c(-6, -4, -2, 0); Dr <- c(-10, 0); Kr <- c(-10, -5, 0); Dm <- c(0, 10); Km <- c(0, 5, 10)
one <- function(title, note, code, k, alt, id, who, dom, ticks, fmt, show, st, pid = F9, slow = "Gradual employers", ...) mrow(title, note, code, g(pid, k), alt, stats::setNames(as.list(vapply(id, g, 0, k = k)), who), dom, ticks, fmt, show(g(pid, k)), paste(who, vapply(id, function(i) show(g(i, k)), "")), st, altv = paste(slow, show(alt)), ...)
pct1 <- function(v) paste0(num(v), "%")
yr <- utils::read.csv("results/v044/permanent_credits_2026_2036.csv"); yg <- utils::read.csv("results/v044/permanent_credits_gradual_2026_2036.csv")
y26 <- yr[yr$year == 2026, ]; g26 <- yg$insured_m[yg$year == 2026]
ce <- utils::read.csv("results/v044/cbo_60437_comparison.csv"); ce <- ce[grepl("^Credit per new enrollee", ce$measure), ]; usd <- function(v) paste0("$", num(v, 0))
cbo_rows <- c(fam("Permanent enhanced credits, beside CBO's September 2025 score"),
  one("People gaining insurance, ten-year average", "Average over 2026 to 2035.", "C1", "insured_m", g(G9, "insured_m"), CS, "CBO", Di, Ki, m0, mm, "Close"),
  mrow("People gaining insurance, first year", "2026 only. CBO assumed the law passed in September 2025, and its model has people respond over time. PROMPT's main estimate has everyone adjust at once.", "C2", y26$insured_m, g26, list(CBO = y26$cbo_insured_m), Di, Ki, m0, mm(y26$insured_m), paste("CBO", mm(y26$cbo_insured_m)), "PROMPT is 54% higher", altv = paste("Gradual employers", mm(g26))),
  one("Net federal cost", paste0("Nine fiscal years, 2027 to 2035. PROMPT starts from the actual 2026 premium jump, which came after CBO's score, and its premiums then grow faster. CBO didn't publish its starting premiums. The two hollow dots rerun PROMPT on our reconstructions of them: $", num(recon("P8_pathAbest_full"), 0), " billion and $", num(recon("P10_pathAfast_full"), 0), " billion, still $", num(recon("P8_pathAbest_full") - g(CS, "net_fed_cost_b"), 0), " billion to $", num(recon("P10_pathAfast_full") - g(CS, "net_fed_cost_b"), 0), " billion above CBO. Those runs land 1 to 2% under their premium targets, so the real gap is probably a bit larger."), "C3", "net_fed_cost_b", g(G9, "net_fed_cost_b"), CS, "CBO", c(0, 600), c(0, 200, 400, 600), b0, b0, "PROMPT is 43% higher", hollow = c(recon("P8_pathAbest_full"), recon("P10_pathAfast_full"))),
  one("Change in benchmark premiums", "Average over 2026 to 2035. CBO expects healthier enrollees to bring premiums down more, which lowers the cost of credits.", "C4", "bench_prem_pct", g(G9, "bench_prem_pct"), CS, "CBO", Dr, Kr, pc, pct1, "PROMPT's cut is about 60% as large"),
  fam("Permanent enhanced credits, beside CBO's June 2024 score"),
  '<p class="prose" style="margin-top:6px;font-size:14px">This is the only CBO score of permanent credits with these details. It covers 2025 to 2034 and came before the 2025 budget law and the 2026 premium jump, so the match is looser.</p>',
  one("People leaving job coverage", "Average over 2026 to 2035 in PROMPT. The match depends on employers responding fully and at once, which no real-world test supports yet.", "C5", "esi_m", g(G9, "esi_m"), CJ, "CBO 2024", De, Ke, m0, mm, "Close, with a fast employer response"),
  one("People gaining Marketplace coverage", "The same years as the row above.", "C6", "all_mkt_m", g(G9, "all_mkt_m"), CJ, "CBO 2024", Dm, Km, m0, mm, "Close, with a fast employer response"),
  mrow("Credit for each new enrollee", "Per year, in dollars of each year. PROMPT's average is for 2027 to 2036, two years later than CBO's and at higher premiums. It's a rough figure: the share of credits going to new enrollees comes from an older version, 0.3.15, and is held fixed across years.", "C7", ce$model_full, NULL, list("CBO 2024" = ce$cbo_60437), c(0, 10000), c(0, 5000, 10000), usd, usd(ce$model_full), paste("CBO 2024", usd(ce$cbo_60437)), "PROMPT is 48% higher. Rough"))
stopifnot(round(100 * (ce$model_full / ce$cbo_60437 - 1)) == 48, y26$cbo_insured_m == 2, round(100 * (y26$insured_m / y26$cbo_insured_m - 1)) == 54, abs(y26$insured_m - g(Y1, "insured_m")) < 1e-3)
stopifnot(round(100 * (g(F9, "net_fed_cost_b") / g(CS, "net_fed_cost_b") - 1)) == 43, abs(g(F9, "bench_prem_pct") / g(CS, "bench_prem_pct") - 0.61) < 0.01)
FX <- "Fixed job offers"
oth_rows <- c(fam("Enhanced credits extended, compared with letting them expire, 2026"),
  one("People gaining insurance", "Under 65 in both models.", "O1", "insured_m", g(YF, "insured_m"), UR, "Urban", Di, Ki, m0, mm, "Urban is 55% higher", pid = Y1, slow = FX),
  one("People gaining individual coverage", "On and off the Marketplace together. Urban's count includes Basic Health Programs, for people just above Medicaid's limit, and leaves out plans that don't meet federal standards.", "O2", "all_indiv_m", g(YF, "all_indiv_m"), UR, "Urban", Dm, Km, m0, mm, "Urban is 18% higher", pid = Y1, slow = FX),
  one("People leaving job coverage", "Urban doesn't say how much comes from employers dropping plans and how much from workers switching.", "O3", "esi_m", g(YF, "esi_m"), UR, "Urban", De, Ke, m0, mm, "PROMPT is 16% larger", pid = Y1, slow = FX),
  one("Change in premiums", "Not the same premium. PROMPT's is the benchmark silver plan. Urban's is the average Marketplace premium before credits, which it says would be about 6% higher if the credits expired.", "O4", "bench_prem_pct", g(YF, "bench_prem_pct"), UR, "Urban", Dr, Kr, pc, pct1, "Different measures", pid = Y1, slow = FX))
stopifnot(round(100 * (g(Y1, "esi_m") / g(UR, "esi_m") - 1)) == 16)
stopifnot(round(100 * (g(UR, "insured_m") / g(Y1, "insured_m") - 1)) == 55, round(100 * (g(UR, "all_indiv_m") / g(Y1, "all_indiv_m") - 1)) == 18)
mk5 <- c("insured_m", "all_mkt_m", "all_indiv_m", "esi_m", "bench_prem_pct", "net_fed_cost_b")
cm$esi_m[cm$row_id == RA] <- NA   # a partial count of one group, not a net change; explained in the note below
mc <- cm[cm$row_id %in% c(Y1, YG, YF, F9, G9, CS, CJ, UR, RA), ]
model_tab <- tab(c("Estimate", "Period", "Insured", "Marketplace", "All individual", "Job coverage", "Premiums", "Net federal cost, $B"),
  cbind(paste0(esc(mc$model), ", ", ifelse(mc$model == "PROMPT", ver, esc(mc$vintage)), ifelse(mc$model == "PROMPT", paste0(". ", esc(mc$employer_response)), "")), esc(mc$year_or_window),
        vapply(mk5, function(k) { d <- if (k == "net_fed_cost_b") 1 else 2; ifelse(is.na(mc[[k]]), "Not shown", paste0(num(ifelse(is.na(mc[[k]]), 0, mc[[k]]), d, k != "net_fed_cost_b"), if (k == "bench_prem_pct") "%" else "")) }, character(nrow(mc)))),
  "nums", "Model comparisons: effect of the credits, people in millions")

key <- function(svg, t) sprintf('<li><svg width="56" height="28" aria-hidden="true">%s</svg><span>%s</span></li>', svg, t)
legend <- paste0('<ul class="legend">',
  key('<circle class="dot" cx="28" cy="14" r="7"/>', "PROMPT's main estimate"),
  key('<circle class="hollow" cx="28" cy="14" r="6"/>', "PROMPT, an alternative run, or one no test speaks to"),
  key('<line class="obs" x1="28" x2="28" y1="2" y2="26"/>', "Observed or published value"),
  key('<rect class="rng" x="6" y="6" width="44" height="16"/>', "Published or reference range"),
  key('<line class="ci" x1="6" x2="50" y1="14" y2="14"/><line class="ci" x1="6" x2="6" y1="9" y2="19"/><line class="ci" x1="50" x2="50" y1="9" y2="19"/><line class="obs" x1="28" x2="28" y1="4" y2="24"/>', "Published estimate, plus or minus 2 standard errors"),
  key('<rect class="rough" x="12" y="6" width="32" height="16"/>', "Rough estimate"),
  key('<line class="two" x1="8" x2="48" y1="14" y2="14"/><line class="obs" x1="8" x2="8" y1="2" y2="26"/><line class="obs" x1="48" x2="48" y1="2" y2="26"/>', "Two readings of the same data"),
  key('<line class="band" x1="6" x2="50" y1="18" y2="18"/><line class="band" x1="6" x2="6" y1="12" y2="18"/><line class="band" x1="50" x2="50" y1="12" y2="18"/>', "Band used to grade the test, not evidence"),
  key('<path class="om" d="M28 5L37 14L28 23L19 14Z"/>', "Another model's estimate, not an outcome"),
  key('<line class="pr" x1="8" x2="42" y1="14" y2="14"/><circle class="dot" cx="42" cy="14" r="7"/>', "PROMPT with a slower or no employer response"),
  key('<line class="gap" x1="6" x2="50" y1="14" y2="14"/>', "Distance from PROMPT to the evidence"), "</ul>")

css <- '
:root{--ink:#16191d;--muted:#4e5c5e;--rule:#d2dfe0;--wash:#f2f6f6;--teal:#0f5c66;--amber:#d55e00;--range:#f7dcc6;--pewter:#8b95a0}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}
body{margin:0;background:#fff;color:var(--ink);font:16px/1.55 Jost,"Helvetica Neue",Helvetica,Arial,sans-serif;font-variant-numeric:tabular-nums}
main,footer{max-width:992px;margin:0 auto;padding:0 16px}main{padding-top:56px}
h1,h2,h3{font-family:Newsreader,Georgia,serif;font-weight:600;margin:0;text-wrap:balance}h1{font-size:40px;line-height:1.15;max-width:720px}h2{font-size:34px;line-height:1.2}h3{font-size:24px;line-height:1.3}.answer{font-size:19px;line-height:1.5;max-width:720px;margin-top:12px}.group{margin-top:52px}.jump{margin-top:22px;display:grid;gap:12px;max-width:720px}.jump a{display:block;font-weight:600;font-size:18px}.alt{font-size:13px;line-height:1.35;color:var(--muted)}.pr{stroke:#9cc2c6;stroke-width:9}.om{fill:#7c4d8b;stroke:#fff;stroke-width:1.5}.mv{color:#7c4d8b}
h4{font-size:17px;line-height:1.35;font-weight:600;margin:0}p{margin:0}.prose{max-width:680px;margin-top:14px}
section{margin-top:64px;border-top:2px solid var(--ink);padding-top:18px}
a{color:var(--teal);text-underline-offset:3px}a:focus-visible,summary:focus-visible,.tw:focus-visible{outline:3px solid var(--amber);outline-offset:3px}
.legend{list-style:none;margin:28px 0 0;padding:18px 20px;background:var(--wash);display:grid;grid-template-columns:repeat(3,1fr);gap:8px 24px;font-size:14px;line-height:1.35}
.legend li{display:grid;grid-template-columns:56px 1fr;gap:12px;align-items:center}
.fam{margin-top:30px;font-weight:600;color:var(--muted);font-size:15px}
.row{display:grid;grid-template-columns:300px minmax(0,1fr) 168px;gap:28px;margin-top:22px;align-items:start}
.what p{font-size:14px;line-height:1.45;color:var(--muted);margin-top:4px}.what .code{font-size:12px}
.vals{text-align:right}.pv{color:var(--teal);font-size:18px;font-weight:600;line-height:1.35}.ov{font-size:15px;line-height:1.35}.st{font-size:13px;line-height:1.35;color:var(--muted);margin-top:5px}
svg{display:block;overflow:visible}.ruler,.pl svg,.bar svg{width:100%}
.dot{fill:var(--teal);stroke:#fff;stroke-width:1.5}.hollow{fill:#fff;stroke:var(--teal);stroke-width:2.5}
.obs{stroke:var(--amber);stroke-width:4}.obs.thin{stroke-width:3}.rng{fill:var(--range)}.rough{fill:#fff;stroke:var(--amber);stroke-width:1.5;stroke-dasharray:3 2}
.roughl{stroke:var(--amber);stroke-width:1.5;stroke-dasharray:3 2}.ci{stroke:var(--amber);stroke-width:2}.two{stroke:var(--amber);stroke-width:1.5;stroke-dasharray:4 4}.band{stroke:var(--pewter);stroke-width:3;stroke-linecap:square}
.gap{stroke:var(--ink);stroke-width:2}.axis{stroke:var(--rule);stroke-width:1}.zero{stroke:var(--ink);stroke-width:1.5}
text{font:12px Jost,"Helvetica Neue",Helvetica,Arial,sans-serif;fill:var(--muted)}.mark{fill:var(--ink)}
.ages{margin-top:14px}.age{display:grid;grid-template-columns:300px minmax(0,1fr) 168px;gap:28px;align-items:center;font-size:14px}.age .lab{text-align:right}.av{text-align:right}.av b{color:var(--teal)}.av i{font-style:normal;display:inline-block;min-width:52px}
.panels{display:grid;grid-template-columns:1fr 1fr;gap:36px 48px;margin-top:28px}.sub{font-size:14px;color:var(--muted);margin-bottom:8px}
.pl{display:grid;grid-template-columns:176px minmax(0,1fr) 54px;gap:12px;align-items:center;font-size:13.5px;line-height:1.2}.pl b{text-align:right;color:var(--teal)}
.bar{display:grid;grid-template-columns:200px minmax(0,1fr) 40px;gap:12px;align-items:center;font-size:13.5px;line-height:1.25;margin-top:8px}.bar b{text-align:right;color:var(--teal)}.b1{fill:var(--teal)}.b3{fill:#fff;stroke:var(--teal);stroke-width:2.5}
.subhead{margin-top:32px}
.tw{overflow-x:auto;margin-top:16px}table{border-collapse:collapse;width:100%;font-size:14px;line-height:1.4;border-top:2px solid var(--ink);border-bottom:2px solid var(--ink)}
.cap{margin-top:32px;font-size:15px}.cap+.tw{margin-top:8px!important}.code{font-size:12px;color:var(--muted);white-space:nowrap}th,td{text-align:right;vertical-align:top;padding:7px 10px;font-weight:400}thead th{font-weight:600;border-bottom:1.5px solid var(--ink);vertical-align:bottom}th:first-child{text-align:left;padding-left:0}
tbody tr+tr>*{border-top:1px solid var(--rule)}.narrow{max-width:680px}.wide{font-size:12px;min-width:960px;table-layout:fixed;overflow-wrap:break-word}.wide th:nth-child(1){width:38px}.wide th:nth-child(2){width:118px}.wide thead th{overflow-wrap:normal}.wide th:nth-child(3){width:74px}.wide th:nth-child(5){width:80px}.wide th:nth-child(4){width:92px}.wide th:nth-child(6){width:188px}.wide th:nth-child(7){width:112px}.wide th:nth-child(8){width:106px}.wide th,.wide td{text-align:left;padding:7px 12px 7px 0}.wide tbody th{font-weight:600}
.wait{border:1.5px dashed var(--pewter);padding:18px 20px;margin-top:22px;max-width:680px}
summary{cursor:pointer;font-family:Newsreader,Georgia,serif;font-weight:600;font-size:27px;line-height:1.25}details .tw{margin-top:28px}
footer{margin-top:64px;padding-bottom:56px;font-size:14px;color:var(--muted)}footer p{max-width:680px;margin-top:8px}
@media screen and (max-width:820px){main{padding-top:32px}h1{font-size:30px}h2{font-size:28px}h3,summary{font-size:22px}.group{margin-top:42px}.answer{font-size:18px}section{margin-top:48px}.legend{grid-template-columns:1fr;padding:14px}
.row{grid-template-columns:minmax(0,1fr);gap:12px;margin-top:34px}.vals{text-align:left;display:flex;flex-wrap:wrap;gap:2px 16px;align-items:baseline}.st{flex-basis:100%;margin:0}
.age{grid-template-columns:84px minmax(0,1fr) 108px;gap:10px;font-size:13px}.age .lab{text-align:left;white-space:nowrap}.nums th:first-child{min-width:132px}.nums td{white-space:nowrap}.av i{min-width:50px}.panels{grid-template-columns:minmax(0,1fr)}.pl{min-height:34px;grid-template-columns:118px minmax(0,1fr) 50px;gap:10px;font-size:13px}.bar{grid-template-columns:128px minmax(0,1fr) 34px}.tick.mid{display:none}}
@media print{@page{size:letter landscape;margin:12mm}*{print-color-adjust:exact;-webkit-print-color-adjust:exact}main{padding-top:0}body{font-size:13px}.row,.panel,.legend,.age,.wait,tr,.keep{break-inside:avoid}h2,h3,h4,.fam,.answer{break-after:avoid}section{margin-top:32px}.tw{overflow:visible}.wide{min-width:0;font-size:9px}}
'
html <- paste0('<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>The PROMPT scorecard</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Jost:wght@400;600&amp;family=Newsreader:opsz,wght@6..72,600&amp;display=swap">
<style>', css, '</style></head><body><main>
<header><h1>The PROMPT scorecard</h1>
<p class="prose">PROMPT is a model of health coverage for Americans under 65. This page sets its results beside CBO\'s, beside what happened, and beside other models. It covers version ', ver, '.</p>
<nav class="jump" aria-label="Three questions">
<p><a href="#cbo">Does PROMPT match CBO?</a> Close on long-run coverage. Well above CBO on cost.</p>
<p><a href="#history">Does PROMPT match the real world?</a> Not well enough. It overstates how much enrollment falls when credits shrink.</p>
<p><a href="#models">Does PROMPT match other models?</a> Urban expects larger coverage gains. We found no other recent national estimate that compares.</p></nav>
<p class="prose">Each measure has its own scale. Compare the marks on one line, not across groups.</p>
', legend, '</header>

<section id="cbo"><h2>Does PROMPT match CBO?</h2>
<p class="answer">On long-run coverage, close. On cost, no. For permanent enhanced credits, the one policy compared here, PROMPT has nearly the same average gain in insurance over ten years, at a net federal cost 43% higher.</p>
<p class="prose">CBO\'s estimates are forecasts, not outcomes, so matching them doesn\'t make PROMPT right. PROMPT isn\'t fit to CBO\'s scores of these policies, but it does use some of CBO\'s baseline targets and population weights. CBO counts all ages; PROMPT counts people under 65. Each score is measured against the law in place when it was made.</p>
<p class="prose">The dots have employers responding fully from the first year. The pale bars run to PROMPT\'s estimate if they respond gradually. For more, see the <a href="enhanced_credits_case_study.html">case study</a> and <a href="../cbo_and_our_number.html">would CBO get our number?</a></p>
', paste(cbo_rows, collapse = ""), '
</section>

<section id="history"><h2>Does PROMPT match the real world?</h2>
<p class="answer">Not well enough yet. PROMPT overstates how much Marketplace enrollment falls when credits shrink, most clearly below 400% of the poverty line. Two results passed, both with caveats, and nothing tests how employers respond.</p>
<p class="prose">Most of these outcomes had been seen before the tests were run, so they are checks, not blind predictions. Only the 2027 forecasts are blind, and they can\'t be graded yet.</p>
<div class="group"><h3>Where PROMPT missed or failed its test</h3>
', fam("Change in enrollment as the enhanced credits expired, 2025 to 2026"), rows_t1$paid, rows_t1$le, rows_t1$gt,
fam("Change in enrollment when insurers load more cost onto silver premiums, which raises credits"), row_s250,
fam("Change in silver enrollment when all silver premiums rise 1%"),
'<div class="row keep"><div class="what"><h4>Response to price, by age</h4><p>PROMPT responds too little at every age, compared with Tebaldi (2025). It also tilts more toward the young: its young-to-old ratio is ', num(yo$prediction, 2), ', against ', num(yo$comparison_value, 2), ' in the study.</p><p class="code">Test T6A</p></div><div></div><div class="vals"><p class="st">Missed. Partly comparable</p></div></div>
<div class="ages keep"><div class="age"><span class="lab"></span><span></span><span class="av"><b>PROMPT</b> <i>Study</i></span></div>', paste(age_rows, collapse = ""), age_axis, '</div>',
fam("Percent change in take-up for each 1% rise in workers' premium share"), row_esi, '
</div>

<div class="group"><h3>Where PROMPT passed, with caveats</h3>
', fam("Change in enrollment as the enhanced credits expired, 2025 to 2026"), rows_t1$june, fam("Share of new public coverage that replaces private coverage"), row_child, '
</div>

<div class="group"><h3>Where the evidence is too wide to say</h3>
', fam("Change in enrollment when insurers load more cost onto silver premiums, which raises credits"), row_s300, '
</div>

<div class="group"><h3>What changes with actual 2026 prices</h3>
<p class="prose">PROMPT predicted a 6% rise in real benchmark premiums for 2026. The actual rise was about 22%. These runs feed in actual prices to separate errors in premiums from errors in how people respond. State prices replace the national average. The last two steps then add the prices of bronze and gold plans relative to silver, and 2026 plan designs. The runs were made after the outcomes were known and aren\'t graded.</p>
<p class="prose">Below 400% of poverty, actual prices close only about 3 points of the gap, though they cut the drop by 10 points for people at 300 to 400%. What remains could be how PROMPT models demand, the automatic renewals it leaves out, or differences between the counts. Above 400%, actual prices push the drop to about 38%, slightly past the larger of the two observed readings. All panels use all states and DC. <span class="code">Test T1B</span></p>
<div class="panels">', panels, '</div></div>

<div class="group"><h3>How much rests on an untested employer response</h3>
<p class="prose">The tests above are about credits expiring in 2025 and 2026, with employers\' offers of coverage held fixed. That is the first bar in each chart, run in reverse. The headline estimate, 3.07 million more people insured if the credits are made permanent, is the third. It adds the 2026 population and lets employers respond. <span class="code">Test T2</span></p>
<div class="panels">', bars("UN", "Fewer people uninsured"), bars("ESI", "Fewer people with job coverage"), '</div>
<p class="prose">Employers dropping offers accounts for ', num(offer, 2), ' million of the ', num(tot, 2), ' million decline in job coverage, or ', num(100 * offer / tot, 0), '%. Only the first bar is solid, because the tests above speak to that run alone. No real-world outcome on this page checks the move to the 2026 population or the employer response.</p></div>

<div class="group"><h3>Comparisons that don\'t work yet</h3>
<h4 class="subhead">When the enhanced credits began, 2021 and 2022</h4>
<p class="prose">We couldn\'t simulate this. The 2021 population data and prices aren\'t ready, and pandemic rules changed coverage at the same time. There is no PROMPT number to compare. For reference, this is what federal records show, at all ages. <span class="code">Test T3</span></p>', arpa, '
<h4 class="subhead">Where people go after losing Medicaid</h4>
<p class="prose">These are different events, so this isn\'t a test. PROMPT ends the Medicaid expansion, which hits mostly people below the poverty line, few with a job offer of coverage. The survey covers people removed when pandemic protections ended. PROMPT\'s answer changes a lot with access to job coverage. Off-exchange and other coverage are left out, so columns don\'t add to 100%. <span class="code">Test T5</span></p>', dest, '
</div>

<div class="group"><h3>Waiting for 2027</h3>
<div class="wait"><p>Three sets of 2027 forecasts were frozen between December 10 and 12, 2026, before any 2027 data existed. All three files still match their published fingerprints. The December 11 version is the one to be graded, once 2027 enrollment and premium data come out. The first version will be reported beside it. The third used settings since retired.</p><p class="code">Test T7. <a href="../../results/forecasts_2027/README.md">See the frozen forecasts</a></p></div></div>

</section>

<section id="models"><h2>Does PROMPT match other models?</h2>
<p class="answer">Urban expects a bigger effect: 4.8 million people gaining insurance in 2026, against 3.1 million here.</p>
<p class="prose">Urban\'s study is from September 2025 and gives no federal cost. Here the pale bars run to PROMPT\'s estimate with employers\' offers held fixed. Urban doesn\'t say how fully employers adjust. We read it as a full response.</p>
<p class="prose">We found no recent national estimate from RAND. Its March 2022 study had 3.0 million more people insured in 2023, but it followed only people in the individual market, under earlier law. We also found no public scorecard testing the CBO, Urban or RAND models against events since 2020.</p>
', paste(oth_rows, collapse = ""), '
<p class="prose">We compare the draft policies, such as a public option, with other groups\' estimates in <a href="../policies.md">what the model covers</a>. Those results aren\'t ready to cite.</p>
</section>

<section><details open><summary>Every number</summary>
<p class="prose">These are the 14 official tests against history, as filed on December 30, 2026. The model comparisons follow. Where a record says v0.4.4, it means the same model: ', ver, ' didn\'t change it. For T6A, the PROMPT and comparison columns hold the young-to-old ratio. For T6B and T6C, the comparison is only the middle of a published range, so judge those against the range in the detail column. For T2 there is nothing to compare against, and for T3 no prediction.</p>
<div tabindex="0" role="region" aria-label="All 14 records">', full, '</div>
', model_tab, '<p class="prose" style="font-size:14px">These were added after the history tests, from estimates we had already seen, with no pass or fail set in advance. "Not shown" means our saved table has no matching figure. For subsidized Marketplace enrollment only, a separate CBO communication from May 2025 estimated a gain of ', num(g(CS, "sub_mkt_m")), ' million a year on average over 2026 to 2035, and Urban estimated ', num(g(UR, "sub_mkt_m")), ' million in 2026. RAND followed only people in the individual market, so its insurance figure covers that group, and its count of moves out of job coverage is left out. Urban\'s premium is an average, not the benchmark.</p>', price_all, price_30, t4tab, '
</details></section></main>
<footer><p>Built from the official tables in <a href="../../results/v05/scorecard.csv">results/v05</a> by choice_model/comparisons/v05_scorecard_page.R. The <a href="historical_scorecard.md">full written record</a> has the methods, reproduction checks and sources. Related pages: <a href="enhanced_credits_case_study.html">enhanced credits case study</a>, <a href="comparative_methods_reader_deck.html">slides on the models</a> and <a href="comparative_methods_brief.html">comparison with other models</a>.</p></footer>
</body></html>')
stopifnot(!grepl("[\u2013\u2014]", html), !grepl("NA%|>NA<", html))
writeLines(html, out, useBytes = TRUE); cat("Wrote", out, nchar(html), "characters\n")
