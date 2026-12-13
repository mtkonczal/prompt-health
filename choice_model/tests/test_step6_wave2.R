# =============================================================================
# test_step6_wave2.R   (Step 6 Wave 2, serial edits: R/16_scenario.R gain base, needs_force_full stop and chg_h; R/13_projection.R
#                       sec. 71302 repeal in proj_inputs(). Design: docs/research/designs/step6_policy_modules_design.md, Debate 2;
#                       status: docs/research/designs/step6_wave2_status.md)
# Part 1 (no data): p2_gain_reads_base() and p2_gain_base() selection rules.
# Part 2 (L config, real person file, base calibration, no refit, NO premium solve; no coverage or cost outcome is printed):
#   1. score_policy() stops a needs_force_full modifier (sec. 71302 repeal) without force_full.
#   2. chg_h: under the sec. 71302 repeal alone (force_full), families changed only through mkt_sub_adj / fpl_proj_mkt are changed units and the
#      scenario carries their credit rule (before Wave 2: chg_h all FALSE and the base families kept); a no-op modifier changes nothing.
#   3. gain base (code-error fix): score_policy() with an eligibility modifier (sec. 71107 redeterminations) and two-way offers, run through the
#      real eo_scenario() up to the premium solve (solve_premiums mocked to capture eo_scenario()'s frame). gain$base is the base-world universe
#      and the gainers' base offer value eo_scenario() uses equals the value on an independently built base-world universe; on gainers whose
#      unit's eligibility changed it differs from the scenario universe's value (the old behavior, which this assertion would fail).
#      The existing changed-HIU set (struct and bar changes) is unchanged by the chg_h extension under this modifier.
#   4. proj_inputs(): pl119_71302_repeal_from applies the repeal to the year-t file from its year, after the FPL indexing; off = unchanged.
#   bash <rslot wrapper> Rscript choice_model/tests/test_step6_wave2.R      (OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1)
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }
t0 <- proc.time()[["elapsed"]]; tt <- function(m) cat(sprintf("[%4.0fs] %s\n", proc.time()[["elapsed"]] - t0, m))

# ---- Part 1 ----------------------------------------------------------------------------------------------------------------------------
cfgL <- "choice_model/config/v02_literature.R"
prm <- cm_params_from_config(cfgL)
ok(isTRUE(p2_gain_reads_base(prm)) && identical(prm$offer_gain_dw, "holders") && !is.null(prm$synthetic_firms_file),
   "L: offer_gain_dw = holders but synthetic firms are on, so eo_scenario() reads gain$base (the case the old score_policy missed)")
pn <- prm; pn$synthetic_firms_file <- NULL
ok(!p2_gain_reads_base(pn) && p2_gain_reads_base(modifyList(pn, list(offer_gain_dw = "all"))), "no firms and holders: not read; own_nonholders / all: read")
gfake <- list(S = list(po = 1, d = 1), F = list(po = 1), nh = data.table(pid = 1:2), base = "x")
ok(is.null(p2_gain_base(gfake, list(prm = pn), FALSE, TRUE)) && is.null(p2_gain_base(gfake, list(prm = prm), TRUE, FALSE)) &&
   identical(p2_gain_base(gfake, list(prm = prm), TRUE, TRUE), p2_gain_base_noplan(gfake)),
   "p2_gain_base: NULL when not read or when the scenario is the base world without a plan; the no-plan universe for a public option")
ok(!is.na(match("pl119_71302_repeal_from", names(prm))) && is.na(prm$pl119_71302_repeal_from) && errs(cm_params_from_config(cfgL, pl119_71302_repeal_from = 2020L)),
   "pl119_71302_repeal_from: default NA (off); a year before 2026 is refused")

# ---- Part 2 ----------------------------------------------------------------------------------------------------------------------------
bf <- cm_base_file(file = prm$base_file); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf); prm <- bc$prm; tt("base calibrated")
M71302 <- p3_pl119_71302(prm)

# 1. needs_force_full stop
ok(errs(score_policy(bc, list(sched_scen = cl, elig_modifier = M71302)), "needs_force_full"), "score_policy stops the sec. 71302 repeal (needs_force_full) without force_full = TRUE")

# 2. chg_h
ssI <- build_scenario_state(bc, function(p) p, force_full = TRUE)
ok(!ssI$fast_path && !any(ssI$chg_h) && !any(ssI$chg_s) && ssI$n_changed_hiu == 0L && identical(ssI$F$fam$hiu, bc$F$fam$hiu),
   "no-op modifier under force_full: no changed singles or HIUs; the base families are kept exactly (the credit-rule comparison adds nothing)")
rm(ssI); invisible(gc())
ss71 <- build_scenario_state(bc, M71302, force_full = TRUE); tt("sec. 71302 state built")
h0 <- bc$F$fam$hiu; h1 <- ss71$F$fam$hiu
dh <- which(h0$ptc_reporter != h1$ptc_reporter | h0$ptc_base_elig != h1$ptc_base_elig)
pf <- p2_person_file(bc); pm <- M71302(copy(pf))
tg_pid <- pf$pid[p3_pl119_cell_changed(pf$mkt_sub_adj, pm$mkt_sub_adj) | p3_pl119_cell_changed(pf$fpl_proj_mkt, pm$fpl_proj_mkt)]; rm(pf, pm)
tg_hiu <- unique(bc$F$fam$mem$h[bc$F$fam$mem$pid %in% tg_pid])
ok(ss71$n_struct_hiu == 0L && length(dh) > 0 && all(ss71$chg_h[dh]) && all(which(ss71$chg_h) %in% tg_hiu) && ss71$n_changed_hiu == sum(ss71$chg_h) && any(ss71$chg_s),
   sprintf("sec. 71302 alone: %d HIUs change only their credit rule (no struct change); all are in chg_h and in the targeted HIUs; %d changed singles", length(dh), sum(ss71$chg_s)))
ok(all(h1$ptc_reporter[dh]) && identical(h1$ptc_reporter[-dh], h0$ptc_reporter[-dh]) && identical(ss71$F$mom, bc$F$mom) && identical(ss71$F$cal$shift, bc$F$cal$shift),
   "the scenario families carry the new reporter rule (the old code kept the base families); moments and shifters untouched")
rm(ss71, h1); invisible(gc())

# 3. gain base through the real eo_scenario() (premium solve mocked)
RD <- p3_switch_redeterm()
cap <- NULL; real_solve <- solve_premiums
solve_premiums <- function(...) {
  fr <- parent.frame()                                                   # eo_scenario()'s frame
  st <- NULL; for (f in rev(sys.frames())) if (exists("ss", envir = f, inherits = FALSE) && exists("sp", envir = f, inherits = FALSE)) { st <- get("ss", envir = f); break }
  cap <<- list(wb_nh = get("wb_nh", envir = fr), gain = get("gain", envir = fr), phi_base = get("phi_base", envir = fr), sched_base = get("sched_base", envir = fr), ss = st)
  stop("captured", call. = FALSE)
}
msg <- tryCatch({ score_policy(bc, list(sched_scen = cl, elig_modifier = RD, offers = list(mode = "perm"))); "" }, error = function(e) conditionMessage(e))
solve_premiums <- real_solve; tt("RD score_policy captured at the premium solve")
ok(identical(msg, "captured") && !is.null(cap$gain) && !is.null(cap$wb_nh) && length(cap$wb_nh) == nrow(cap$gain$nh), "score_policy reaches eo_scenario()'s first premium solve with the gainers' base offer value computed")
g <- cap$gain; gb <- g$base
ok(!is.null(gb) && identical(gb$S$d$elig_mcd, bc$S$d$elig_mcd) && identical(gb$F$fam$mem$pub, bc$F$fam$mem$pub) && identical(gb$nh$pid, g$nh$pid) &&
     (any(g$S$d$elig_mcd != bc$S$d$elig_mcd) || any(g$F$fam$mem$pub != bc$F$fam$mem$pub)),
   "gain$base is the base-world universe (base eligibility, same gainers); the scenario universe carries the eligibility change")
mem_s <- g$F$fam$mem; hchg <- c(rowsum(as.integer(mem_s$pub != bc$F$fam$mem$pub), mem_s$h, reorder = TRUE)) > 0
nh <- g$nh; chg_unit <- ifelse(nh$src == "s", g$S$d$elig_mcd[nh$row] != bc$S$d$elig_mcd[nh$row], hchg[nh$row])
ix <- which(chg_unit); ix <- ix[seq_len(min(60L, length(ix)))]
ok(length(ix) > 0, sprintf("non-vacuous: %d gainers sit in units whose eligibility changed (checking %d)", sum(chg_unit), length(ix)))
pick <- function(w, t) ifelse(t$src == "s", w$s[t$row], ifelse(t$src == "f1", w$f1[t$row], w$f2[t$row]))
tgt <- nh[ix, .(src, row)]
gB2 <- eo_gain_universe(bc$S, bc$F, readRDS(bf), prm, bc$plans)             # independent base-world universe from a fresh file
w_ind <- pick(eo_wtp(gB2$S, gB2$F, gB2$V0, prm, cap$sched_base, cap$phi_base, targets = tgt), tgt)
w_old <- pick(eo_wtp(g$S, g$F, g$V0, prm, cap$sched_base, cap$phi_base, targets = tgt), tgt)
ok(max(abs(cap$wb_nh[ix] - w_ind)) < 1e-9 && any(abs(w_old - w_ind) > 1e-3),
   sprintf("gainers' base offer value in eo_scenario() = the independent base-world value (max diff %.1e); the scenario universe's value (old behavior) differs for %d of %d",
           max(abs(cap$wb_nh[ix] - w_ind)), sum(abs(w_old - w_ind) > 1e-3), length(ix)))
ss <- cap$ss; m0 <- bc$F$fam$mem; m1 <- ss$F$fam$mem
old_anyc <- sort(unique(m1$h[m1$pub != m0$pub | m1$lawful != m0$lawful | m1$medicaid_chip_elig_rules != m0$medicaid_chip_elig_rules | m1$ptc_barred != m0$ptc_barred]))
ok(!is.null(ss) && identical(as.numeric(ss$changed_hiu), as.numeric(old_anyc)), sprintf("RD: the changed-HIU set (%d) equals the pre-Wave 2 definition (the chg_h extension adds no HIU)", length(old_anyc)))
rm(cap, g, gb, gB2, ss, m1); invisible(gc()); tt("gain base")

# 4. proj_inputs(): sec. 71302 repeal in the projection
root <- normalizePath("."); sch <- applicable_pct_schedules(); ixx <- proj_indices(root); pop <- proj_pop_ratios(root)
p26 <- readRDS(bf); setDT(p26)
prmR <- prm; prmR$pl119_71302_repeal_from <- 2027L
i0 <- proj_inputs(p26, prm, sch, ixx[year == 2027], pop); iR <- proj_inputs(p26, prmR, sch, ixx[year == 2027], pop)
exp_p <- p3_pl119_71302(prm)(copy(i0$p))
dc <- names(i0$p)[!vapply(names(i0$p), function(nm) identical(i0$p[[nm]], iR$p[[nm]]), NA)]
ok(identical(iR$p, exp_p) && all(dc %in% c("mkt_sub_adj", "fpl_proj_mkt")) && "mkt_sub_adj" %in% dc && identical(iR$prm[setdiff(names(iR$prm), "pl119_71302_repeal_from")], i0$prm[setdiff(names(i0$prm), "pl119_71302_repeal_from")]),
   sprintf("2027, repeal on: the year-t file is the reference's plus p3_pl119_71302() after the FPL indexing (columns changed: %s); nothing else moves", paste(dc, collapse = ", ")))
s0 <- build_singles(i0$p, i0$prm)$d; s1 <- build_singles(iR$p, iR$prm)$d
ok(identical(s0$fpl_proj, s1$fpl_proj) && identical(s0$fpl_band, s1$fpl_band) && any(s1$ptc_reporter & !s0$ptc_reporter), "2027: singles' projected income and cells unchanged; target singles become reporters")
rm(s0, s1, exp_p, iR); invisible(gc())
i26 <- proj_inputs(p26, prmR, sch, ixx[year == 2026], pop); i26o <- proj_inputs(p26, prm, sch, ixx[year == 2026], pop)
ok(identical(i26$p, i26o$p), "2026 with the repeal from 2027: the year-t file is unchanged (applies from its year only)")
ok(errs(proj_inputs(p26, modifyList(prmR, list(family_glitch = "2")), sch, ixx[year == 2027], pop), "family_glitch"), "family_glitch \"2\" refused in the projection (design flag 7)")
cat(sprintf("done in %.0f s\nALL PASSED: test_step6_wave2\n", proc.time()[["elapsed"]] - t0))
