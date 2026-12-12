# =============================================================================
# test_pl119_switches.R   (Step 6 G2; R/29_pl119_switches.R; design step6_policy_modules_design.md Debate 2, flags 3, 4, 8)
# Part 1: hand-built tables. Part 2: the L person file (counts, touched sets, composer), and for sec. 71302 build_singles() /
# build_families() on L to check that the reporter route reaches the credit rule and moves nothing else. NO coverage outcome is computed.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_pl119_switches.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }
same_except <- function(a, b, cols) { o <- setdiff(names(a), cols); identical(names(a), names(b)[names(b) %in% names(a)]) && all(vapply(o, function(nm) identical(a[[nm]], b[[nm]]), NA)) }
chg_rows <- function(a, b, cols) { x <- rep(FALSE, nrow(a)); for (nm in intersect(cols, names(b))) { u <- if (nm %in% names(a)) a[[nm]] else rep(FALSE, nrow(a)); x <- x | p3_pl119_cell_changed(u, b[[nm]]) }; which(x) }
TR <- P3_PL119_TRACKED

# ---- Part 1a: redetermination and state fiscal on a hand-built table ------------------------------------------------------------
n <- 40L
ph <- data.table(pid = seq_len(n), GESTFIPS = rep(39L, n), A_AGE = rep(30L, n), wgt = rep(100, n),
                 pe_medicaid_eligible = TRUE, pe_medicaid_category = "ADULT", medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE,
                 cov_medicaid_adj = rep(c(1L, 0L), each = n / 2), cov_esi_adj = 0L)
ph[1:2, cov_esi_adj := 1L]                                              # two held-constant Medicaid+ESI duals among the enrolled
ph[35:40, `:=`(pe_medicaid_category = "NONE", pe_medicaid_eligible = FALSE, medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
ok(identical(p3_switch_redeterm(churn_rate = 0)(copy(ph))[, !"ptc_barred"], ph), "RD off (churn_rate = 0): identity apart from the added all-FALSE ptc_barred column")
ok(!any(p3_switch_redeterm(churn_rate = 0)(copy(ph))$ptc_barred), "RD off: ptc_barred all FALSE")
rd <- p3_switch_redeterm(churn_rate = 0.5, procedural_share = 0.5); o <- rd(copy(ph)); d <- p3_switch_describe(rd, ph)
ok(d$pool_rows == 18L && d$lost_rows == 9L && d$procedural_rows == 4L && d$ineligible_rows == 5L, "RD: pool = 18 enrolled non-dual adults; 50% churn = 9; procedural share 0.5 takes 4 of 9 (closest cumulative weight, first on a tie)")
ch <- chg_rows(ph, o, TR)
ok(all(ch %in% 3:20) && length(ch) == 9L && same_except(ph, o, TR), "RD touches only drawn enrolled non-dual adults, and only the tracked columns")
ok(!any(o$medicaid_chip_elig_rules & !o$medicaid_chip_elig_hisim), "RD: rules implies hisim")
ok(sum(o$ptc_barred) == 4L && all(!o$medicaid_chip_elig_hisim[o$ptc_barred]), "RD central: procedural losers barred from the credit, ineligible losers not")
oe <- p3_switch_redeterm(churn_rate = 0.5, procedural_share = 0.5, procedural_ptc = "eligible")(copy(ph))
ok(!any(oe$ptc_barred) && identical(oe$medicaid_chip_elig_hisim, o$medicaid_chip_elig_hisim), "RD sensitivity: same losers, nobody barred")
ok(p3_switch_describe(p3_switch_redeterm(churn_rate = 0.5, pool = "eligible"), ph)$pool_rows == 32L, "RD pool = eligible: all 32 non-dual adults with eligibility")
ok(errs(p3_switch_redeterm(churn_rate = 1.2)) && errs(p3_switch_redeterm(procedural_share = -0.1)) && errs(p3_switch_redeterm(procedural_ptc = "x")), "RD: bad arguments refused")
pt0 <- p3_switch_state_fiscal(fed_cut_share = 0.0009, backfill_share = 1)
ok(identical(pt0(copy(ph)), ph) && identical(p3_switch_state_fiscal(fed_cut_share = 0)(copy(ph)), ph), "PT off (100% backfill, or no cut): identity")
pt <- p3_switch_state_fiscal(fed_cut_share = 0.0012, backfill_share = 0.5); op <- pt(copy(ph)); dp <- p3_switch_describe(pt, ph)
ok(dp$lost_rows == 6L && isTRUE(all.equal(dp$target_m, 0.0006)) && all(chg_rows(ph, op, TR) %in% 3:20) && same_except(ph, op, TR) && !"ptc_barred" %in% names(op),
   "PT: fed_cut_share in people x (1 - backfill) = 600 persons = 6 rows, enrolled non-dual expansion adults only, never barred")
ok(p3_switch_describe(p3_switch_state_fiscal(fed_cut_share = 0.0012, backfill_share = 0.75), ph)$lost_rows == 3L, "PT: linear in backfill (75% -> 3 rows)")
ok(errs(p3_switch_state_fiscal(elig_cut_share = 0.4, rate_cut_share = 0.4), "sum to 1") && errs(p3_switch_state_fiscal(backfill_share = 2)) &&
   errs(p3_switch_state_fiscal(fed_cut_share = 1)(copy(ph)), "exceeds the pool"), "PT: bad arguments and a loss above the pool refused")

# ---- Part 1b: the composer --------------------------------------------------------------------------------------------------
mod <- function(rows, cols) { force(rows); force(cols)
  f <- function(p) { if (!"ptc_barred" %in% names(p)) p[, ptc_barred := FALSE]
    if ("mcd" %in% cols) p[rows, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
    if ("bar" %in% cols) p[rows, ptc_barred := TRUE]; p }
  attr(f, "describe") <- function(p) list(rows = length(rows)); f }
A <- mod(1:10, "mcd"); B <- mod(6:15, c("mcd", "bar")); C <- mod(c(9, 20), "bar")
ok(identical(p3_pl119_compose()(copy(ph)), ph), "composer with no modifiers: identity")
cab <- p3_pl119_compose(A = A, B = B, C = C); oc <- cab(copy(ph)); dc <- p3_switch_describe(cab, ph)
ok(identical(dc$order, c("A", "B", "C")) && identical(unname(dc$own_rows), c(10L, 10L, 2L)) && identical(unname(dc$attributed_rows), c(10L, 5L, 1L)) && dc$union_rows == 16L,
   "composer: own counts independent of order; first cause A takes 1-10, B 11-15, C only row 20 (row 9 is A's)")
ok(sum(dc$attributed_rows) == dc$union_rows && isTRUE(all.equal(sum(dc$attributed_persons_m), dc$union_persons_m)) && isTRUE(all.equal(dc$overlap_persons_m["A", "B"], 5 * 100 / 1e6)),
   "composer conservation: attributed rows and persons sum to the union; overlap A x B = rows 6-10")
ok(all(!oc$medicaid_chip_elig_hisim[1:15]) && identical(which(oc$ptc_barred), c(6:15, 20L)) && same_except(ph, oc, TR), "composer outcome = union of the restrictions (rows 6-10 lose Medicaid AND are barred)")
oc2 <- p3_pl119_compose(C = C, B = B, A = A)(copy(ph)); dc2 <- p3_switch_describe(p3_pl119_compose(C = C, B = B, A = A), ph)
ok(identical(oc2, oc) && identical(unname(dc2$attributed_rows), c(2L, 9L, 5L)), "composer: reversing the order keeps the outcome and changes only the attribution")
bad <- function(p) { p[1, A_AGE := 99L]; p }; attr(bad, "describe") <- function(p) list()
ok(errs(p3_pl119_compose(X = bad)(copy(ph)), "untracked") && errs(p3_pl119_compose(A, B)) && errs(p3_pl119_compose(A = A, A = B)) && errs(p3_pl119_compose(A = function(p) p)),
   "composer refuses untracked edits, unnamed or duplicate names, and functions without describe")

# ---- Part 1c: sec. 71302 on a hand-built table ------------------------------------------------------------------------------
prm_l <- cm_params_from_config("choice_model/config/v02_literature.R")
ok(identical(prm_l$family_glitch, "0") && isTRUE(prm_l$mkt_proj_income) && isTRUE(prm_l$ptc_reporters_eligible), "L: family_glitch \"0\", mkt_proj_income and ptc_reporters_eligible TRUE (the reporter route is open)")
ok(errs(p3_pl119_71302(modifyList(prm_l, list(family_glitch = "2"))), "Wave 2") && errs(p3_pl119_71302(modifyList(prm_l, list(mkt_proj_income = FALSE)))), "71302: refused with family_glitch \"2\" or without CMS projected income")
q <- data.table(pid = 1:9, hiu_id = c(1, 2, 3, 3, 4, 4, 5, 6, 7), hiu_size = c(1, 1, 2, 2, 2, 2, 1, 1, 1), hiu_member_type = c(1, 1, 1, 3, 1, 3, 1, 1, 1),
                A_AGE = c(30, 30, 40, 10, 40, 10, 30, 30, 70), wgt = 100, lawful_present = TRUE, PRCITSHP = c(5, 5, 5, 5, 1, 5, 5, 1, 5),
                pe_medicaid_category = c("ADULT", "ADULT", "PARENT", "OLDER_CHILD", "NONE", "OLDER_CHILD", "ADULT", "ADULT", "ADULT"),
                pe_medicaid_eligible = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
                medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE,
                pe_aca_magi_fpl_pct = c(80, 80, 60, 60, 150, 60, 120, 80, 80), fpl_proj_mkt = c(NA, NA, NA, NA, NA, NA, NA, NA, NA), mkt_sub_adj = c(NA, NA, NA, NA, NA, NA, NA, NA, NA),
                NOW_OWNGRP = 2L, ESICOULD = 2L, cov_esi_adj = 0L, cov_medicare_adj = 0L, cov_other_adj = 0L, cov_esi_out = 0L, cov_medicaid_adj = 0L)
q[, fpl_proj_mkt := as.numeric(fpl_proj_mkt)]; q[, mkt_sub_adj := as.logical(mkt_sub_adj)]
q[2, ESICOULD := 1L]
# rows: 1 single target; 2 single with an offer (excluded); 3-4 family, head 60% FPL (both targets, child gets the head's FPL); 5-6 family
#       whose citizen head is at 150% FPL (not binding); 7 single at 120% (not < 100); 8 citizen; 9 age 70
m2 <- p3_pl119_71302(prm_l); oq <- m2(copy(q)); dq <- p3_switch_describe(m2, q)
ok(identical(which(oq$mkt_sub_adj %in% TRUE), c(1L, 3L, 4L)) && identical(oq$fpl_proj_mkt[c(1, 3, 4)], c(80, 60, 60)) && all(is.na(oq$fpl_proj_mkt[-c(1, 3, 4)])),
   "71302 targets: the single below 100%, both members of the family whose head is below 100% (fpl_proj_mkt = the unit's own FPL)")
ok(dq$excluded_offer_rows == 1L && dq$not_binding_head_fpl_rows == 1L && dq$target_rows == 3L && dq$target_single_rows == 1L && dq$target_hius == 1L && same_except(q, oq, TR),
   "71302 describe: the offer unit and the not-binding family are counted out; only fpl_proj_mkt and mkt_sub_adj change")
ok(p3_switch_describe(p3_pl119_71302(prm_l, exclude_offer_units = FALSE), q)$target_rows == 4L, "71302 exclude_offer_units = FALSE admits the offer unit")
q2 <- copy(q); q2[4, fpl_proj_mkt := 90]; q2[4, mkt_sub_adj := FALSE]
ok(identical(which(m2(copy(q2))$mkt_sub_adj %in% TRUE), 1L) && p3_switch_describe(m2, q2)$excluded_real_proj_income_rows == 2L, "71302 precedence guard: a family with a real CMS projected income is skipped and counted")
ok(isTRUE(attr(m2, "needs_force_full")) && identical(attr(m2, "direction"), "repeal") && !isTRUE(attr(cab, "needs_force_full")), "71302 flags needs_force_full (the fast path ignores mkt_sub_adj) and direction = repeal")
ok(errs(p3_pl119_compose(A = A, X = m2), "is a repeal"), "composer refuses the 71302 repeal in the reference composition")
unbar <- function(p) { p[, ptc_barred := FALSE]; p }; attr(unbar, "describe") <- function(p) list()
pb <- copy(ph); pb[, ptc_barred := c(TRUE, rep(FALSE, n - 1))]
ok(errs(p3_pl119_compose(U = unbar)(copy(pb)), "widens eligibility"), "composer refuses any unlabeled modifier that widens eligibility (here: lifts a bar)")

# ---- Part 2: the L person file ---------------------------------------------------------------------------------------------
bf <- if (file.exists(prm_l$base_file)) prm_l$base_file else file.path(normalizePath("."), prm_l$base_file)
p <- readRDS(bf); setDT(p)
p_ref <- copy(p)
near <- function(x, target, w) abs(x - target) <= max(w) / 1e6
WR <- p3_switch_b(); RD <- p3_switch_redeterm(); PT <- p3_switch_state_fiscal(); B71301 <- p3_switch_71301(prm_l); M71302 <- p3_pl119_71302(prm_l)
for (nm in c("RD", "PT", "71301", "71302")) {
  m <- switch(nm, RD = RD, PT = PT, `71301` = B71301, `71302` = M71302)
  o <- m(copy(p)); ch <- chg_rows(p, o, TR)
  ok(identical(o$pid, p$pid) && same_except(p, o, TR) && !any(o$medicaid_chip_elig_rules & !o$medicaid_chip_elig_hisim), sprintf("L, %s: rows kept, only tracked columns change, rules implies hisim", nm))
  d <- p3_switch_describe(m, p)
  if (nm == "RD") {
    ok(length(ch) == d$lost_rows && d$lost_rows == d$procedural_rows + d$ineligible_rows && near(d$lost_persons_m, d$target_m, p$wgt) &&
       near(d$procedural_persons_m, 0.7 * d$lost_persons_m, p$wgt) && all(p3_applicable_adult(p)[ch]) && all(p$cov_medicaid_adj[ch] == 1) && !any(p3_held_dual(p)[ch]) &&
       sum(o$ptc_barred) == d$procedural_rows, sprintf("L, RD: %.3fM lost of %.2fM enrolled applicable adults (10%%), %.3fM procedural (70%%) and barred", d$lost_persons_m, d$pool_persons_m, d$procedural_persons_m))
  } else if (nm == "PT") {
    ok(length(ch) == d$lost_rows && near(d$lost_persons_m, 1.2, p$wgt) && all(p3_expansion_adult(p)[ch]) && !any(o$ptc_barred %in% TRUE),
       sprintf("L, PT central (50%% backfill): %.3fM lose Medicaid (target 1.2M = 2.4M x 0.5), expansion adults only, none barred", d$lost_persons_m))
  } else if (nm == "71301") {
    ok(length(ch) == d$barred_rows && all(p$lawful_present[ch] & p$PRCITSHP[ch] == 5), sprintf("L, 71301 modifier: %.2fM lawful noncitizens barred", d$barred_persons_m))
  } else {
    ok(length(ch) == d$target_rows && d$target_rows > 0 && all(p$lawful_present[ch] & p$PRCITSHP[ch] == 5 & !p$pe_medicaid_eligible[ch] & p$A_AGE[ch] <= 64),
       sprintf("L, 71302: %.3fM status-ineligible below 100%% FPL; target %.3fM (%d singles, %d HIUs); excluded offer %.3fM, real proj income %.3fM, not binding %.3fM",
               d$status_ineligible_lt100_m, d$target_m, d$target_single_rows, d$target_hius, d$excluded_offer_m, d$excluded_real_proj_income_m, d$not_binding_head_fpl_m))
  }
  rm(o)
}
ok(identical(p, p_ref), "L: no modifier touched the input table (each was given a copy)")

# The ALL reference: WR + RD + PT + 71301, first-cause precedence in CBO's order.
ALL <- p3_pl119_compose(WR = WR, RD = RD, PT = PT, `71301` = B71301)
oa <- ALL(copy(p)); da <- p3_switch_describe(ALL, p)
ok(identical(da$order, c("WR", "RD", "PT", "71301")) && sum(da$attributed_rows) == da$union_rows && isTRUE(all.equal(sum(da$attributed_persons_m), da$union_persons_m)) &&
   length(chg_rows(p, oa, TR)) == da$union_rows && same_except(p, oa, TR) && !any(oa$medicaid_chip_elig_rules & !oa$medicaid_chip_elig_hisim),
   sprintf("L, ALL: order recorded; attributed sums to the union (%.3fM); only tracked columns; rules implies hisim", da$union_persons_m))
ok(all(da$attributed_persons_m <= da$own_persons_m + 1e-12) && isTRUE(all.equal(unname(da$attributed_persons_m[1]), unname(da$own_persons_m[1]))),
   sprintf("L, ALL: own %s; attributed %s (M)", paste(sprintf("%.3f", da$own_persons_m), collapse = "/"), paste(sprintf("%.3f", da$attributed_persons_m), collapse = "/")))
ow <- WR(copy(p))
ok(all(!oa$medicaid_chip_elig_hisim[!ow$medicaid_chip_elig_hisim]) && all(oa$ptc_barred[ow$ptc_barred]), "L, ALL: every WR restriction survives composition")
oa2 <- p3_pl119_compose(`71301` = B71301, PT = PT, RD = RD, WR = WR)(copy(p))
ok(identical(oa2, oa), "L, ALL: the outcome does not depend on the order (monotone modifiers)")
rm(oa, oa2, ow); invisible(gc())

# ---- Part 2b: sec. 71302 through build_singles() / build_families() on L ---------------------------------------------------------
o2 <- M71302(copy(p)); tg <- chg_rows(p, o2, TR)
s0 <- build_singles(p, prm_l)$d; s1 <- build_singles(o2, prm_l)$d
ok(identical(s0$pid, s1$pid) && identical(s0$fpl_proj, s1$fpl_proj) && identical(s0$fpl_band, s1$fpl_band) && identical(s0$magi_proj, s1$magi_proj),
   "71302 singles: same rows; fpl_proj, magi_proj and shifter cells (fpl_band) unchanged")
rs <- which(s0$ptc_reporter != s1$ptc_reporter); es <- which(s0$ptc_base_elig != s1$ptc_base_elig)
ok(length(rs) > 0 && all(s1$pid[rs] %in% p$pid[tg]) && all(s1$ptc_reporter[rs]) && all(es %in% rs) && all(s1$ptc_base_elig[es]) && all(s1$ptc_barred[setdiff(rs, es)] | s1$elig_mcd[setdiff(rs, es)] | s0$ptc_base_elig[setdiff(rs, es)]),
   sprintf("71302 singles (03:100): %d target singles become reporters, %d newly credit-eligible; the rest are barred or already eligible; no one else moves", length(rs), length(es)))
f0 <- build_families(p, prm_l); f1 <- build_families(o2, prm_l, Sp = f0$Sp)
h0 <- f0$hiu; h1 <- f1$hiu
ok(identical(h0$hiu_id, h1$hiu_id) && identical(h0$fpl_proj, h1$fpl_proj) && identical(h0$fpl_band, h1$fpl_band), "71302 families: same HIUs; fpl_proj and fpl_band unchanged")
rh <- which(h0$ptc_reporter != h1$ptc_reporter); eh <- which(h0$ptc_base_elig != h1$ptc_base_elig)
ok(length(rh) > 0 && all(h1$hiu_id[rh] %in% p$hiu_id[tg]) && all(h1$ptc_reporter[rh]) && all(eh %in% rh) && all(h1$ptc_base_elig[eh]),
   sprintf("71302 families (rep_ok, 07:182, family_glitch \"0\"): %d target HIUs become reporters, %d newly credit-eligible; no other HIU moves", length(rh), length(eh)))
fg <- modifyList(prm_l, list(family_glitch = "2"))
g1 <- build_families(o2, fg, Sp = f0$Sp)$hiu; g0 <- build_families(p, fg, Sp = f0$Sp)$hiu
ok(identical(g0$ptc_base_elig, g1$ptc_base_elig), "family_glitch \"2\" check: rep_ok = FALSE blocks the family route entirely (why the modifier refuses it)")
cat("test_pl119_switches: all checks passed\n")
