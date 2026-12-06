# =============================================================================
# MediKids STAGE 1 headline TABLES (DRAFT for review; NEVER RUN). Prereg 2505827 section 6. A pure function of the batch results: make_tables(ALL, AGG) -> character vector (markdown).
#   ALL = list of per-arm results as saved by choice_model/analysis/p5_medikids_stage1_batch.R (arm_<id>_<ecd>.rds); AGG = stats_long.rds (list of the long tables).
# Standalone, AFTER the batch has ended (reads the batch directory only):
#   Rscript choice_model/analysis/p5_medikids_stage1_tables.R choice_model/output/p5_medikids_stage1_batch_<stamp>     -> prints and writes tables.md in that directory
# The batch runner also calls make_tables() on its in-memory results (a dry run only checks that it runs; nothing is printed). Missing arms or ECD columns print "n/a" (a dry run has only P and S-F).
# Rows, units and beside-values exactly as section 6: ECD OFF first, arm A beside; beside every row E0 (mechanical exit, an UPPER bound), U (lambda_rel 1), M-N and M-D (the extrapolation brackets),
# the ECD range (A minus OFF) for P, and the X bound on nongroup rows. P is the headline; the ranges are stated; no row appears without its beside-values.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
# Collapse exact duplicate (arm, ecd, pop, stat, convention) rows; duplicates that disagree (abs diff > 1e-12) stop() naming the key. Records n duplicate keys and the max disagreement in DEDUP_LOG.
DEDUP_LOG <- new.env(); DEDUP_LOG$keys <- 0L; DEDUP_LOG$maxdiff <- 0
dedup_stats <- function(x, by, label) {
  x <- as.data.table(x); k <- x[, .N, by = by][N > 1L]
  if (nrow(k)) {
    d <- x[k, on = by][, .(dv = max(value) - min(value)), by = by]
    DEDUP_LOG$keys <- DEDUP_LOG$keys + nrow(d); DEDUP_LOG$maxdiff <- max(DEDUP_LOG$maxdiff, d$dv, na.rm = TRUE)
    bad <- d[!is.na(dv) & dv > 1e-12]; if (nrow(bad)) stop(label, ": duplicate stats rows disagree for key ", paste(unlist(bad[1, ..by]), collapse = "/"))
  }
  unique(x, by = by)
}
make_tables <- function(ALL, AGG, gate = NULL) {
  ALL <- lapply(ALL, function(r) { r$stats <- dedup_stats(r$stats, c("pop", "stat", "convention"), paste0("arm ", r$id, " ", r$ecd)); r })
  arm <- function(id, ecd) { for (r in ALL) if (identical(r$id, id) && identical(r$ecd, ecd)) return(r); NULL }
  NA_ <- NA_real_; fmt <- function(x, d) if (is.null(x) || length(x) != 1L || !is.finite(x)) "n/a" else formatC(x, format = "f", digits = d, big.mark = "")
  gs <- function(pop, stat, conv = "esi_priority") function(r) { x <- r$stats; v <- x$value[x$pop == pop & x$stat == stat & x$convention == conv]; if (length(v) == 1L) v else NA_ }
  gl <- function(path) function(r) tryCatch(eval(path, list(r = r)), error = function(e) NA_)
  nw <- "new_children"
  held_m <- function(r) { k <- paste(r$spec$mod, "held_m"); if (is.null(gate) || is.null(r$spec$mod) || !k %in% names(gate)) NA_ else gate[[k]] }
  fm <- function(chip, col) function(r) { x <- r$fmap_grid; v <- x[[col]][x$chip == chip]; if (length(v) == 1L) v else NA_ }
  fed_mc <- function(chip) function(r) { m <- r$scored$ledger$medicaid$change_B; g <- r$fmap_grid; if (is.null(m) || is.null(g)) NA_ else m + g$P2[g$chip == chip] }
  net_b <- function(r) { a <- r$scored$ledger$net_change_B; g <- r$fmap_grid; if (is.null(a) || is.null(g)) NA_ else a + (g$P2[g$chip == "b"] - g$P2[g$chip == "a"]) }
  ROWS <- list(   # label, getter, digits, nongroup row (gets the X bound note)
    list("Newly eligible modeled persons (M)", gs(nw, "persons_m", "n/a"), 2, FALSE),
    list("dMCD (M), esi_priority", gs(nw, "d_MCD"), 2, FALSE), list("dMCD (M), any_source", gs(nw, "d_MCD", "any_source"), 2, FALSE),
    list("dESI (M)", gs(nw, "d_ESI"), 2, FALSE), list("dMKT (M)", gs(nw, "d_MKT"), 2, TRUE), list("dOFF (M)", gs(nw, "d_OFF"), 2, TRUE), list("dUN (M)", gs(nw, "d_UN"), 2, FALSE),
    list("d dual (M, cover D)", gs(nw, "d_dual"), 2, FALSE),
    list("Held-constant newly eligible (M; person-file count, outside the modeled persons; source 01_count_gate.txt)", held_m, 2, FALSE),
    list("Model-implied take-up (%), esi_priority", gs(nw, "takeup_pct"), 1, FALSE), list("Model-implied take-up (%), any_source", gs(nw, "takeup_pct", "any_source"), 1, FALSE),
    list("CO_priv", gs(nw, "CO_priv"), 2, FALSE), list("CO_esi (see note: esi_priority convention)", gs(nw, "CO_esi"), 2, FALSE), list("CO_ng", gs(nw, "CO_ng"), 2, TRUE), list("CO_elig (RAND-comparable)", gs(nw, "CO_elig"), 2, FALSE),
    list("CO_priv, any_source", gs(nw, "CO_priv", "any_source"), 2, FALSE), list("CO_ng, any_source", gs(nw, "CO_ng", "any_source"), 2, TRUE),
    list("Switch ratio -(dESI+dMKT+dOFF)/dMCD, Medicaid-only denominator (Urban-comparable candidate)", gs(nw, "switch_ratio_MCD"), 2, FALSE), list("Switch ratio, Medicaid incl. duals denominator (dMCD + d dual) (Urban-comparable candidate)", gs(nw, "switch_ratio_MCD_plus_dual"), 2, FALSE),
    list("Total Medicaid/CHIP cost change ($B/yr, 2026 $, deficit-increasing +)", function(r) r$total_cost_change_B, 1, FALSE),
    list("Federal Medicaid/CHIP cost change, ordinary line (ledger medicaid change_B) ($B)", gl(quote(r$scored$ledger$medicaid$change_B)), 1, FALSE),
    list("  plus: 100% FMAP adjustment, P2, separate-CHIP reading (a) ($B)", fm("a", "P2"), 1, FALSE), list("  plus: 100% FMAP adjustment, P2, reading (b) upper bound ($B)", fm("b", "P2"), 1, FALSE),
    list("Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (a) ($B)", fed_mc("a"), 1, FALSE), list("Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (b) ($B)", fed_mc("b"), 1, FALSE),
    list("State change = total cost change - federal (a) ($B; negative = state saving)", function(r) r$total_cost_change_B - fed_mc("a")(r), 1, FALSE),
    list("PTC change, full credit outlay incl. k-variant credit ($B; credit window 400% FPL)", gl(quote(r$scored$ptc$full$change_B)), 1, FALSE),
    list("ESI exclusion offset (JCT-style, full wage pass-through, both directions; ledger ESI revenue term, revenue gain shown negative) ($B)", function(r) { v <- r$scored$ledger$esi$revenue_gain_B; if (is.null(v)) NA_ else -v }, 1, FALSE),
    list("Net federal cost, reading (a) = federal (a) + PTC change + ESI offset ($B)", gl(quote(r$scored$ledger$net_change_B)), 1, FALSE), list("Net federal cost, reading (b) = federal (b) + PTC change + ESI offset ($B)", net_b, 1, FALSE))
  for (r in ALL) { if (is.null(r$scored$ledger$net_change_B)) next
    pt <- gl(quote(r$scored$ptc$full$change_B))(r); es <- -r$scored$ledger$esi$revenue_gain_B; fa <- fed_mc("a")(r); fb <- fed_mc("b")(r); na <- r$scored$ledger$net_change_B
    if (!all(is.finite(c(pt, es, fa, fb, na)))) stop("net reconciliation: missing term in arm ", r$id, " ", r$ecd)
    if (abs(fa + pt + es - na) > 0.05 || abs(fb + pt + es - net_b(r)) > 0.05) stop("net federal cost does not reconcile to 0.05B (federal + PTC + ESI offset) in arm ", r$id, " ", r$ecd, "; discrepancy (a) ", signif(fa + pt + es - na, 3), " (b) ", signif(fb + pt + es - net_b(r), 3)) }
  main_cols <- list(c("P", "OFF"), c("P", "A"), c("RANGE", ""), c("E0", "OFF"), c("E0", "A"), c("U", "OFF"), c("U", "A"), c("M-N", "OFF"), c("M-N", "A"), c("M-D", "OFF"), c("M-D", "A"))
  hdr <- c("Row", "P OFF", "P A", "ECD range (A - OFF)", "E0 OFF", "E0 A", "U OFF", "U A", "M-N OFF", "M-N A", "M-D OFF", "M-D A", "X bound")
  md <- function(h, rows) c(paste0("| ", paste(h, collapse = " | "), " |"), paste0("|", paste(rep("---", length(h)), collapse = "|"), "|"), vapply(rows, function(x) paste0("| ", paste(x, collapse = " | "), " |"), ""))
  val <- function(f, d, id, ecd) { r <- arm(id, ecd); if (is.null(r)) "n/a" else fmt(f(r), d) }
  rows1 <- lapply(ROWS, function(rw) { f <- rw[[2]]; d <- rw[[3]]
    pO <- arm("P", "OFF"); pA <- arm("P", "A"); rng <- if (is.null(pO) || is.null(pA)) "n/a" else fmt(f(pA) - f(pO), d)
    c(rw[[1]], vapply(main_cols, function(cc) if (cc[1] == "RANGE") rng else val(f, d, cc[1], cc[2]), ""), if (rw[[4]]) "<= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside" else "") })
  out <- c("# MediKids Stage 1: headline tables (prereg 2505827, section 6)", "",
           "Units: persons in millions unless stated; ratios dimensionless; dollars are billions per year, 2026 dollars, deficit-increasing positive. Static 2026, S. 5037 as written, children 0-18.",
           "P is the headline configuration (mBk on, lambda_rel 0.2, as-written credit rule, FMAP proxy P2, endpoint A). ECD OFF is listed first, arm A beside it. The ECD range is a SENSITIVITY range between two shifter treatments (ECD1 uncalibrated, D37a), NOT bounds on the truth.",
           "E0 (mBk off) is the mechanical exit and an UPPER bound on nongroup exit; U (lambda_rel 1) is the column-adding upper arm; M-N and M-D bracket the extrapolation of low-income Medicaid tastes. These are model sensitivities, not CBO-equivalent scores or forecasts.", "",
           "## 1. Headline rows and beside-values", "", md(hdr, rows1), "",
           "Notes: CO_esi follows the esi_priority convention: a child who moves from UN or MKT to cover D (Medicaid with ESI present) is counted as ESI, so a negative CO_esi (as in M-N) is NOT a crowd-out estimate. CO_elig is the RAND-comparable crowd-out measure. Both switch ratios are candidates for comparison with Urban (the first with a Medicaid-only denominator, the second with duals included).", "")
  # 2. sensitivity arms at ECD OFF (NOT the bill)
  cols2 <- list(c("P", "OFF"), c("S-U", "OFF"), c("S-L", "OFF"), c("S-F", "OFF"))
  rows2 <- lapply(ROWS, function(rw) c(rw[[1]], vapply(cols2, function(cc) val(rw[[2]], rw[[3]], cc[1], cc[2]), "")))
  out <- c(out, "## 2. Sensitivity arms (NOT the bill), ECD OFF: S-U keep PolicyEngine undocumented status; S-L keep the five-year LPR bar; S-F as written with an FPL cap of 400", "", md(c("Row", "P OFF", "S-U", "S-L", "S-F"), rows2), "")
  # 3. endpoints below the line
  ep <- function(id, ecd) { r <- arm(id, ecd); if (is.null(r)) return(rep("n/a", 12)); b1 <- r$b1; b2 <- r$b2
    dM <- gs(nw, "d_MCD")(r) + gs("prev_eligible_children", "d_MCD")(r); fedA <- fed_mc("a")(r); sw <- b1$sweep_new_m + b1$sweep_prev_m
    c(fmt(b1$sweep_new_m, 2), fmt(b1$sweep_prev_m, 2), fmt(dM + sw, 2), fmt(b1$total_cost_B, 1), fmt(r$total_cost_change_B + b1$total_cost_B, 1), fmt(b1$federal_B_P2, 1), fmt(fedA + b1$federal_B_P2, 1), fmt(b1$federal_B_regular_fmap_all, 1),
      fmt(b2$b2_esi_type_newly_eligible_m, 2), fmt(b2$b2_dual_m, 2), fmt(gs(nw, "scen_ecd1")(r) + gs(nw, "scen_ecd2")(r), 2), fmt(sw, 2)) }
  rows3 <- lapply(list(c("P", "OFF"), c("P", "A"), c("E0", "OFF"), c("E0", "A"), c("U", "OFF"), c("U", "A")), function(cc) c(paste(cc, collapse = " "), ep(cc[1], cc[2])))
  b1s <- arm("P", "OFF"); sc_line <- if (is.null(b1s)) "n/a" else sprintf("base UN mass of PREVIOUSLY eligible children %s M; base UN mass of NEWLY eligible children %s M; uninsured newly eligible children, FLAG-rule count %s M (previously eligible %s M); uninsured newly eligible children, official count %s M%s",
    fmt(b1s$b1$base_UN_children_eligible_m, 3), fmt(gs(nw, "base_UN")(b1s), 3), fmt(b1s$b1$flagrule_uninsured_newly_m, 3), fmt(b1s$b1$flagrule_uninsured_previously_m, 3), fmt(b1s$b1$cps_uninsured_newly_m, 3),
    if (isTRUE(all.equal(b1s$b1$flagrule_uninsured_newly_m, b1s$b1$cps_uninsured_newly_m))) "; the two counts are different variables (official = the person file's `uninsured` column, NOW_COV == 2, present in this file and used at R/20_kids_switch.R:185; FLAG rule = no coverage flag set) that give equal totals for newly eligible children here" else "")
  out <- c(out, "## 3. Endpoints (below the line)", "",
           "B1 = endpoint A (the scored scenario of that column) PLUS a sweep of the children still uninsured in that scenario (the remaining P(UN) mass of eligible children 0-18, moved to Medicaid); FMAP split on that remainder only (newly eligible at 100 percent, previously eligible at the regular FMAP); group-average cost, an upper bound per enrollee; a ~19-year cohort limit, NEVER a 10-year figure.",
           "B2 = ENROLLMENT only, cost NOT estimated: scenario ESI-type newly eligible children (esi_priority, duals included), all counted as enrolled secondary payers (payer-of-last-resort wrap-around; opt-out unresolved), an upper bound. B3 = the model's own ECD1 + ECD2 mass. Note: for newly eligible children B3 equals d dual by construction (base dual is 0).", paste0("Scale (printed for scale only): ", sc_line), "",
           "B1 totals (~19-year cohort limit, NEVER a 10-year figure): dMCD = endpoint-A dMCD of newly eligible children + endpoint-A dMCD of previously eligible children (spillover) + all swept children (newly and previously eligible), so the persons row and the cost rows cover the same population (all eligible children 0-18); total cost = endpoint-A total cost change + sweep cost; federal (P2 split, reading (a)) = endpoint-A federal Medicaid/CHIP cost + sweep federal.", "",
           md(c("Arm", "sweep, newly eligible (M)", "sweep, previously eligible (M)", "B1 dMCD = endpoint A + sweep (M)", "sweep cost ($B)", "B1 total cost = endpoint A + sweep ($B)", "sweep federal, P2 split ($B)", "B1 federal = endpoint A + sweep ($B)", "sweep federal, regular FMAP all ($B)", "B2 ESI-type enrolled secondary (M)", "B2 dual only (M)", "B3 ECD1+ECD2 mass (M)", "sweep persons (M)"), rows3), "")
  # 3b. other members of the changed HIUs, beside (P, OFF and A)
  om <- "other_members_of_changed_hius"
  rowsO <- lapply(list(c("dMCD (M)", function(r) gs(om, "d_MCD")(r)), c("dESI (M)", function(r) gs(om, "d_ESI")(r)), c("dMKT + dOFF (M)", function(r) gs(om, "d_MKT")(r) + gs(om, "d_OFF")(r)), c("dUN (M)", function(r) gs(om, "d_UN")(r))),
                  function(x) c(x[[1]], val(x[[2]], 3, "P", "OFF"), val(x[[2]], 3, "P", "A"), { a <- arm("P", "OFF"); b <- arm("P", "A"); if (is.null(a) || is.null(b)) "n/a" else fmt(x[[2]](b) - x[[2]](a), 3) }))
  out <- c(out, "### Other members of the HIUs with a newly eligible child (beside the newly eligible children; not the primary population)", "", md(c("Row", "P OFF", "P A", "A - OFF"), rowsO), "")
  # 4. FMAP grid
  g4 <- list(); for (cc in list(c("P", "OFF"), c("P", "A"))) { r <- arm(cc[1], cc[2]); for (ch in c("a", "b")) g4[[length(g4) + 1L]] <- c(paste(cc, collapse = " "), ch, if (is.null(r)) rep("n/a", 3) else vapply(c("P1", "P2", "P3"), function(k) fmt(fm(ch, k)(r), 1), "")) }
  out <- c(out, "## 4. 100% FMAP adjustment grid ($B): proxy by separate-CHIP reading (total cost identical in every cell)", "", "P2 = headline (flipped rows); P1 = adds reporters-only children; P3 = federal takeover of existing state-funded coverage (own line). (a) previously eligible separate-CHIP stays at the CHIP FMAP; (b) adds them at 100 percent, an UPPER bound (program type not in references/).", "",
           md(c("Arm", "CHIP reading", "P1", "P2", "P3"), g4), "")
  # 5. separate lines
  rows5 <- list(); for (cc in list(c("P", "OFF"), c("P", "A"), c("E0", "OFF"), c("E0", "A"))) { r <- arm(cc[1], cc[2]); k <- if (is.null(r)) NULL else r$kptc
    rows5[[length(rows5) + 1L]] <- c(paste(cc, collapse = " "), if (cc[1] == "E0") rep("not applicable (mBk off)", 3) else if (is.null(k)) rep("n/a", 3) else c(fmt(k$k_ptc_total_B, 2), fmt(k$k_ptc_revenue_B, 2), fmt(k$k_ptc_outlay_B, 2))) }
  av <- function(id, ecd) { r <- arm(id, ecd); if (is.null(r)) return(NULL); r$avail }
  a0 <- av("P", "OFF")
  cnt_line <- if (is.null(a0)) "n/a" else sprintf("gain HIUs %d (outside the k-eligible set: %d), loss HIUs %d (outside: %d), k-eligible HIUs %d", a0$counts$gain_hius, a0$counts$gain_hius_outside_k, a0$counts$loss_hius, a0$counts$loss_hius_outside_k, a0$counts$k_eligible_hius)
  avr <- list(); for (cc in list(c("P", "OFF"), c("P", "A"), c("E0", "OFF"), c("E0", "A"))) { a <- av(cc[1], cc[2]); if (is.null(a)) next
    x <- dedup_stats(a$stats, c("pop", "stat", "convention"), paste0("avail ", paste(cc, collapse = " "))); for (pp in a$persons$pop) { g <- function(stat, conv = "esi_priority") { v <- x$value[x$pop == pp & x$stat == stat & x$convention == conv]; if (length(v) == 1L) v else NA_ }
      avr[[length(avr) + 1L]] <- c(paste(cc, collapse = " "), pp, fmt(a$persons$persons_m[a$persons$pop == pp], 3), fmt(g("d_MCD"), 3), fmt(g("d_ESI"), 3), fmt(g("d_MKT") + g("d_OFF"), 3), fmt(g("d_UN"), 3)) } }
  out <- c(out, "## 5. Separate lines (never folded into the headline)", "",
           "### 5a. Credit of children on the family nongroup plan (36B(c)(2)(D); its own PTC line), solved factors ($B/yr)", "", md(c("Arm", "total", "revenue part (capped at HIU liability)", "outlay part"), rows5), "",
           "### 5b. Availability gain/loss HIUs (budget feasibility, a model effect; scenario M-variant availability at factor 1 vs base A0, six nongroup columns; p5_mbk_avail_classify definition)", "", paste0("Counts (P, ECD OFF): ", cnt_line), "",
           md(c("Arm", "Population (members of the HIUs)", "Persons (M)", "dMCD (M)", "dESI (M)", "dMKT + dOFF (M)", "dUN (M)"), avr), "",
           "### 5c. mBk: probability-weighted mean k share by nongroup alternative (P) and the nongroup change, P minus E0", "")
  mk <- function(id, ecd) { r <- arm(id, ecd); if (is.null(r) || is.null(r$scored$mbk) || !isTRUE(r$scored$mbk$on)) return(NULL); r$scored$mbk$mean_k_share_by_alt }
  m1 <- mk("P", "OFF"); out <- c(out, if (is.null(m1)) "n/a" else paste(sprintf("%s %s", names(m1), vapply(m1, fmt, "", d = 3)), collapse = "; "), "")
  pe <- function(ecd, stat) { a <- arm("P", ecd); b <- arm("E0", ecd); if (is.null(a) || is.null(b)) return("n/a"); fmt(gs(nw, stat)(a) - gs(nw, stat)(b), 3) }
  out <- c(out, md(c("ECD", "(dMKT) P minus E0 (M)", "(dOFF) P minus E0 (M)", "(dMCD) P minus E0 (M)"), lapply(c("OFF", "A"), function(ecd) c(ecd, pe(ecd, "d_MKT"), pe(ecd, "d_OFF"), pe(ecd, "d_MCD")))), "",
           "### 5d. Batch diagnostic: k-variant cells unavailable at the SOLVED factor (all 9,040 k-eligible HIUs; the losing HIUs among them)", "", "k cells unavailable at BASE premiums (beside the solved-factor count): not saved in the arm objects (only the solved-factor counts were saved), so not shown.", "")
  kd <- lapply(list(c("P", "OFF"), c("P", "A"), c("U", "OFF"), c("M-N", "OFF"), c("M-D", "OFF")), function(cc) { r <- arm(cc[1], cc[2]); k <- if (is.null(r)) NULL else r$kdiag
    c(paste(cc, collapse = " "), if (is.null(k)) rep("n/a", 5) else vapply(c("k_eligible_hius", "k_cells_unavailable_all", "loss_hius_in_k", "k_cells_unavailable_loss_hius", "loss_hius_all"), function(n) fmt(k[[n]], 0), "")) })
  out <- c(out, md(c("Arm", "k-eligible HIUs", "k cells unavailable (all)", "loss HIUs (in k)", "k cells unavailable (loss HIUs)", "loss HIUs (all)"), kd), "",
           "### 5e. dMCD by FPL band, newly eligible children (P)", "")
  bb <- lapply(c("OFF", "A"), function(ecd) { r <- arm("P", ecd); if (is.null(r)) return(NULL); x <- r$by_band[r$by_band$pop == "new_children", ]; cbind(ecd = ecd, x[, c("fpl_def", "band", "persons_m", "d_MCD_esi_priority", "d_MCD_any_source")]) })
  bb <- rbindlist(Filter(Negate(is.null), bb)); if (nrow(bb)) out <- c(out, md(c("ECD", "FPL measure", "band", "persons (M)", "dMCD esi_priority", "dMCD any_source"), lapply(seq_len(nrow(bb)), function(i) c(bb$ecd[i], bb$fpl_def[i], bb$band[i], fmt(bb$persons_m[i], 3), fmt(bb$d_MCD_esi_priority[i], 3), fmt(bb$d_MCD_any_source[i], 3)))), "")
  ud <- lapply(c("OFF", "A"), function(ecd) { r <- arm("P", ecd); if (is.null(r)) return(c(ecd, "n/a", "n/a")); c(ecd, fmt(gs("new_children_undocumented", "persons_m", "n/a")(r), 3), fmt(gs("new_children_undocumented", "d_MCD")(r), 3)) })
  out <- c(out, "Undocumented newly eligible children (P): persons and dMCD (esi_priority)", "", md(c("ECD", "persons (M)", "dMCD (M)"), ud), "",
           "## 6. What is not claimed", "", "Not a CBO-equivalent score, not a forecast; the ECD range is not a bound on the truth; B1 is a cohort limit; the 1,209/271-HIU line is a model effect, not an estimate of the policy; legal readings are the author's reading of the bill text.")
  out
}
if (sys.nframe() == 0L) {
  a <- commandArgs(trailingOnly = TRUE); if (length(a) != 1L || !dir.exists(a)) stop("usage: Rscript p5_medikids_stage1_tables.R <batch output directory>")
  fs <- list.files(a, pattern = "^arm_.*[.]rds$", full.names = TRUE); if (!file.exists(file.path(a, "DONE"))) stop("the batch has no DONE marker: tables are read only after the batch ends.")
  ALL <- lapply(fs, readRDS); AGG <- readRDS(file.path(a, "stats_long.rds"))
  gl_ <- if (file.exists(file.path(a, "01_count_gate.txt"))) readLines(file.path(a, "01_count_gate.txt")) else character(0); gate <- NULL
  for (ln in gl_) { f <- strsplit(trimws(ln), "[[:space:]]+")[[1]]; if (length(f) >= 4 && f[3] == "got") { gate <- c(gate, setNames(as.numeric(f[4]), paste(f[1], f[2]))) } }
  tb <- make_tables(ALL, AGG, gate); writeLines(tb, file.path(a, "tables.md")); cat(tb, sep = "\n")
}
