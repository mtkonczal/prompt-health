# =============================================================================
# scorecard_58313_61377.R: two scorecard rows at PROMPT v0.1.10 (d72), nothing refit.
# Registration: docs/research/decisions/scorecard_58313_61377_decisions.md and
#               docs/research/preregistrations/scorecard_58313_61377_expectations.md
#
#   glitch   CBO 58313 family glitch fix. Session 15 t3 design, mode 1 only
#            (archive/session15/t3_family_glitch.R): baseline = pre-2023 rule with
#            family shifters recalibrated to observed 2026 coverage; policy = the
#            2023 rule on the glitch-calibrated objects. Paths: static,
#            household-only premium loop, permanent offer response (scored).
#   switchA  61377 / 61837 sec. 71115: Phase 3 Switch A (expansion repeal), s_UN.
#   switchB  61837 sec. 71119: Phase 3 Switch B (work requirements), three tests.
#            Statistic definitions and grades are sourced from the archived
#            p3_blind_run.R so they are identical to the Phase 3 protocol;
#            only the preset changes (s14 -> d72).
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/scorecard_58313_61377.R <glitch|switchA|switchB> [preset]
# preset defaults to d72 (registered); s14 is an exploratory attribution check only.
# Outputs: results/scorecard/<row>_<preset>.csv and <row>_<preset>_log.txt
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE); row <- args[1]
preset <- if (length(args) >= 2) args[2] else "d72"   # registered runs use d72; s14 only as an exploratory attribution check
if (is.na(row) || !row %in% c("glitch", "switchA", "switchB")) stop("usage: scorecard_58313_61377.R <glitch|switchA|switchB>", call. = FALSE)
root <- normalizePath(".")
out_dir <- file.path(root, "results/scorecard"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
logf <- file.path(out_dir, sprintf("%s_%s_log.txt", row, preset)); cat("", file = logf)
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = logf, append = TRUE) }

if (row != "glitch") {
  # Phase 3 helpers only (P3_BLIND_SOURCE_ONLY stops p3_main from running).
  Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
  source(file.path(root, "choice_model/analysis/archive/phase2_4/p3_blind_run.R"))
}
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

prm <- cm_params(preset = preset)   # d72 (v0.1.10) by default, no overrides
say("row %s; preset %s: beta %.4e, un_debt_theta %.5f, offer_kappa %.4e, fam_tau_scale %s, family_glitch %s",
    row, preset, prm$beta, prm$un_debt_theta, prm$offer_kappa, format(prm$fam_tau_scale), prm$family_glitch)
say("git HEAD %s", system2("git", c("rev-parse", "--short", "HEAD"), stdout = TRUE))
cl <- applicable_pct_schedules()$current_law_2026
bf <- cm_base_file(root)

# ---- Row 1: family glitch ------------------------------------------------------------------------------------------------------
if (row == "glitch") {
  if (prm$family_glitch != "0") stop("family_glitch must be 0 in the d72 preset.", call. = FALSE)
  p <- readRDS(bf)
  plans <- build_plan_designs(p, prm)
  S <- setup_singles(p, prm, cl, plans)
  F_fix <- setup_families(p, prm, cl, plans)
  b_fix <- eval_both(S, F_fix, prm, cl, 1)
  say("fix-calibrated (current law) base R0 %.4f", b_fix$R)
  h <- eo_holders(p, S, F_fix, prm)
  kap <- prm$offer_kappa
  grp <- c("UN", "MKT", "OFF", "MCD", "ESI")
  tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
  comp <- function(x) sapply(grp, function(g) tot(x, g))   # millions (cm_enrollment)
  f_variant <- function(F, prm_x) {
    f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem)
    fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f
  }
  # Offer response between two worlds that differ only in family eligibility (session 15 design; eo_scenario() assumes one F).
  eo_scen_two <- function(S, Fb, Fs, prm_b, prm_s, sched, R0, kappa, h, base, passes = 2) {
    Vb <- eo_setup(S, Fb, prm_b); Vs <- eo_setup(S, Fs, prm_s)
    w_base <- eo_wtp(S, Fb, Vb, prm_b, sched, 1)
    wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
    ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
    phi <- 1; hist <- list()
    for (pass in seq_len(passes)) {
      w_s <- eo_wtp(S, Fs, Vs, prm_s, sched, phi)
      ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
      dW <- numeric(nrow(h)); dW[ord] <- ws - wb
      hd <- eo_drop_probs(h, dW, kappa); dv <- eo_drop_vectors(hd, S, Fs)
      ef <- function(S, F, prm, sched, phi) eval_both_offers(S, Fs, prm_s, sched, phi, Vs, dv)
      lp <- solve_premiums(S, Fs, prm_s, sched, R0, verbose = FALSE, eval_fun = ef, base = base)
      hist[[pass]] <- data.table(pass = pass, offers_lost_m = sum(hd$wgt * hd$d) / 1e6, phi = lp$phi)
      phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
    }
    lp$passes <- rbindlist(hist); lp
  }
  # Full credit outlay incl. SM1/SM2 (session 15 measure; billions a year, 2026 dollars).
  ptc_total <- function(S, F, e, fac) {
    mk <- c(B = "mB", S = "mS", G = "mG")
    s <- sum(S$d$wgt * rowSums(sapply(names(mk), function(t) e$sP[, mk[[t]]] * pmin(e$sp$ptc, e$sp$gross[, t]))))
    fw <- F$fam$hiu$W / F$fam$hiu$n_mod; fv <- tier_factor(fac); fp <- e$fp
    cr <- function(alt, tier, net) pmax(fp$gross1[, alt] * fv[[tier]] - net, 0)
    f <- 0
    for (t in c("B", "S", "G")) f <- f + sum(fw * e$fP[, paste0("m", t)] * cr(paste0("m", t), t, fp$C[, paste0("m", t)]))
    for (k in 1:2) for (t in c("B", "S", "G")) { a <- paste0("SM", k, t); f <- f + sum(fw * e$fP[, a] * cr(a, t, fp$C[, a] - fp$C[, paste0("S", k)])) }
    (s + f) / 1e9
  }
  rows <- list()
  add <- function(path, base_e, scen_e, Fb, Fs, extra = list()) {
    d <- comp(scen_e) - comp(base_e)
    ob <- ptc_total(S, Fb, base_e, if (is.null(base_e$factors)) 1 else base_e$factors)
    os <- ptc_total(S, Fs, scen_e, if (is.null(scen_e$factors)) 1 else scen_e$factors)
    r <- data.table(path = path, uninsured = d[["UN"]], nongroup = d[["MKT"]] + d[["OFF"]], marketplace = d[["MKT"]], outside = d[["OFF"]],
                    medicaid_chip = d[["MCD"]], employer = d[["ESI"]], benchmark_pct = 100 * ((if (is.null(scen_e$phi)) 1 else scen_e$phi) - 1),
                    ptc_base_B = ob, ptc_scen_B = os, ptc_change_B = os - ob)
    for (n in names(extra)) r[[n]] <- extra[[n]]
    rows[[length(rows) + 1]] <<- r
    say("%s: UN %+.3f NG %+.3f (MKT %+.3f OFF %+.3f) MCD %+.3f ESI %+.3f bench %+.2f%% PTC %+.2fB", path, r$uninsured, r$nongroup, r$marketplace,
        r$outside, r$medicaid_chip, r$employer, r$benchmark_pct, r$ptc_change_B)
  }
  prm_g <- prm; prm_g$family_glitch <- "1"
  F_g <- setup_families(p, prm_g, cl, plans)
  b_g <- eval_both(S, F_g, prm_g, cl, 1)
  say("glitch-calibrated base R0 %.4f", b_g$R)
  F_f <- f_variant(F_g, prm)
  m <- F_f$fam$mem; mg <- F_g$fam$mem
  de <- sum(m$wgt * (m$ptc_elig_m & !mg$ptc_elig_m)) / 1e6
  say("persons newly credit-eligible under the fix %.3fM (eligible: glitch %.2fM, fix %.2fM)", de, sum(mg$wgt * mg$ptc_elig_m) / 1e6, sum(m$wgt * m$ptc_elig_m) / 1e6)
  add("static", b_g, eval_both(S, F_f, prm, cl, 1), F_g, F_f, list(newly_eligible_m = de))
  add("household-only", b_g, solve_premiums(S, F_f, prm, cl, b_g$R, verbose = FALSE, base = b_g), F_g, F_f, list(newly_eligible_m = de))
  e_of <- eo_scen_two(S, F_g, F_f, prm_g, prm, cl, b_g$R, kap, h, b_g)
  add("permanent offers (scored)", b_g, e_of, F_g, F_f, list(newly_eligible_m = de, offers_lost_m = e_of$passes[.N, offers_lost_m]))
  # Unscored sensitivity: reverse direction (fix-calibrated base, glitch re-imposed, household-only), sign flipped to read as the fix.
  F_gr <- f_variant(F_fix, prm_g)
  e_r <- solve_premiums(S, F_gr, prm, cl, b_fix$R, verbose = FALSE, base = b_fix)
  r <- comp(e_r) - comp(b_fix)
  rows[[length(rows) + 1]] <- data.table(path = "reverse (household-only, sign flipped; sensitivity)", uninsured = -r[["UN"]], nongroup = -(r[["MKT"]] + r[["OFF"]]),
                                         marketplace = -r[["MKT"]], outside = -r[["OFF"]], medicaid_chip = -r[["MCD"]], employer = -r[["ESI"]], benchmark_pct = NA_real_,
                                         ptc_base_B = NA_real_, ptc_scen_B = NA_real_,
                                         ptc_change_B = -(ptc_total(S, F_gr, e_r, e_r$factors) - ptc_total(S, F_fix, b_fix, 1)))
  rr <- rows[[length(rows)]]
  say("reverse: UN %+.3f NG %+.3f MCD %+.3f ESI %+.3f PTC %+.2fB", rr$uninsured, rr$nongroup, rr$medicaid_chip, rr$employer, rr$ptc_change_B)
  res <- rbindlist(rows, fill = TRUE)
  # Registered verdicts (decisions file, revised after review): steady-state targets = CBO 2023-32 averages / 0.91; cost reported only.
  sc <- res[path == "permanent offers (scored)"]
  band <- data.table(item = c("nongroup", "employer", "uninsured", "medicaid_chip"),
                     target = c(0.99, -0.66, -0.44, 0.11),
                     lo = c(0.64, -0.89, -0.59, 0.01), hi = c(1.34, -0.43, -0.29, 0.21))
  band[, model := vapply(item, function(i) sc[[i]], 0)]
  band[, ratio := model / target][, verdict := ifelse(model >= lo & model <= hi, "PASS", "FAIL")]
  say("VERDICTS (permanent offers):")
  for (i in seq_len(nrow(band))) say("  %-14s model %+7.3f  target %+6.2f  band [%.2f, %.2f]  ratio %.2f  %s", band$item[i], band$model[i], band$target[i], band$lo[i], band$hi[i], band$ratio[i], band$verdict[i])
  say("  reported (not scored): credit change $%.2fB/yr; ratio to CBO FY2026 $4.595B %.2f, to FY2025-32 mean $4.981B %.2f; per net nongroup enrollee $%.0f (CBO about $4,640 = 4.595B / 0.99M)",
      sc$ptc_change_B, sc$ptc_change_B / 4.595, sc$ptc_change_B / 4.981, 1e3 * sc$ptc_change_B / sc$nongroup)
  fwrite(res, file.path(out_dir, sprintf("glitch_%s.csv", preset))); fwrite(band, file.path(out_dir, sprintf("glitch_%s_verdicts.csv", preset)))
  say("done")
}

# ---- Row 2: Switch A / Switch B (Phase 3 definitions) ---------------------------------------------------------------------------
if (row %in% c("switchA", "switchB")) {
  sw <- if (row == "switchA") "A" else "B"
  modifier <- if (sw == "A") p3_switch_a() else p3_switch_b(procedural_ratio = 1)
  gate <- if (sw == "A") P3_GATE_A else P3_GATE_B
  # Phase 3 provenance pins (review): protocol and switch code must be the signed-off blobs. Re-run, not blind (s14 grades seen).
  blob <- function(f) system2("git", c("hash-object", f), stdout = TRUE)
  b_prot <- blob(file.path(root, "docs/research/preregistrations/p3_preregistration.md")); b_sw <- blob(file.path(root, "choice_model/R/17_switches.R"))
  if (!identical(b_prot, P3_BLOB_PROTOCOL) || !identical(b_sw, P3_BLOB_SWITCHES)) stop(sprintf("provenance pins differ: protocol %s, switches %s", b_prot, b_sw), call. = FALSE)
  say("provenance pins match (protocol %s, 17_switches.R %s); re-run, not blind", substr(b_prot, 1, 7), substr(b_sw, 1, 7))
  p <- readRDS(bf)
  d <- p3_switch_describe(modifier, p)
  chk <- p3_check_counts(d, gate)
  for (i in seq_len(nrow(chk))) say("  COUNT GATE %-34s expected %10.2f  got %10.2f  %s", chk$item[i], chk$expected[i], chk$got[i], if (chk$ok[i]) "ok" else "MISMATCH")
  if (!all(chk$ok)) stop("count gate failed", call. = FALSE)
  held_dual_m <- if (!is.null(d$held_constant_dual_adults_m)) d$held_constant_dual_adults_m else NA_real_
  rm(p); invisible(gc())
  bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf)
  say("calibrated base R0 %.4f", bc$R0)
  sspec <- list(label = row, sched_scen = cl, elig_modifier = modifier, shifter_rule = "base_cell", alpha_rule = "base", offers = list(mode = "none"), premium_loop = "solve")
  out <- score_policy(bc, sspec, include = c("state", "eval"))
  cov <- out$coverage
  cons <- p3_conservation(cov)
  if (any(abs(cons$residual) >= P3_TOL_CONS)) stop("conservation check failed", call. = FALSE)
  say("conservation: max |residual| %.2e", max(abs(cons$residual)))
  st <- p3_stats_table(cov, held_dual_m, row)
  g <- function(stat, unit_set = "all", convention = "esi_priority", band = "ALL") p3_stat(st, stat, unit_set, convention, band)
  L <- g("L")
  say("L %.4f | dUN %+.4f | dMKT %+.4f | dESI %+.4f | dOFF %+.4f | s_UN %.4f s_MKT %.4f s_ESI %.4f", L, g("dUN"), g("dMKT"), g("dESI"), g("dOFF"), g("s_UN"), g("s_MKT"), g("s_ESI"))
  for (bn in names(p3_band_specs())) say("  %-18s s_UN %7.4f  s_MKT %7.4f  s_ESI %7.4f  L %8.4f", bn, g("s_UN", band = bn), g("s_MKT", band = bn), g("s_ESI", band = bn), g("L", band = bn))
  say("benchmark %+.2f%%; PTC full change %+.2fB (base %.2fB)", out$premiums$bench_pct, out$ptc$full$change_B, out$ptc$full$base_B)
  extra <- data.table(run = row, stat = c("bench_pct", "ptc_full_change_B"), unit_set = "all", convention = "esi_priority", band = "ALL",
                      value = c(out$premiums$bench_pct, out$ptc$full$change_B), label = NA_character_)
  if (sw == "A") {
    gr <- grade_A(g("s_UN"))
    say("GRADE Switch A (d72): s_UN %.4f -> %s (PASS 0.38-0.56; PARTIAL 0.32-0.38 or 0.56-0.62); s14 was 0.6344 FAIL", g("s_UN"), gr)
  } else {
    ss <- out$state; e <- out$eval
    denied_pid <- c(ss$S$d$pid[ss$S$d$ptc_barred %in% TRUE], ss$F$fam$mem$pid[ss$F$fam$mem$ptc_barred %in% TRUE])
    sp_s <- p3_mkt_split(ss$S, ss$F, e, out$premiums$factors_scen, cl, denied_pid)
    sp_b <- p3_mkt_split(bc$S, bc$F, bc$base_eval, bc$factors_base, cl, denied_pid)
    mk <- function(sp, pop, status = NULL) p3_split_total(sp, pop, status)
    dU <- mk(sp_s, "all", "unsub") - mk(sp_b, "all", "unsub"); dUd <- mk(sp_s, "denied", "unsub") - mk(sp_b, "denied", "unsub")
    gb <- grade_B(mk(sp_s, "denied", "sub"), dU, L, g("s_UN"), dUd)
    say("GRADE Switch B (d72): test1 %s, test2 %s (dMKT_unsub/L %.4f; denied %.4f), test3 %s (s_UN %.4f) -> %s; s14 was 0.8797 PASS",
        gb$test1_denied_subsidized_zero, gb$test2_unsub_mkt_share_le_0.03, gb$dMKT_unsub_over_L, gb$dMKT_unsub_denied_over_L, gb$test3_s_UN_ge_0.80, g("s_UN"), gb$grade)
    gr <- gb$grade
    extra <- rbind(extra, data.table(run = row, stat = c("dMKT_unsub_over_L", "dMKT_unsub_denied_over_L"), unit_set = "all", convention = "esi_priority", band = "ALL",
                                     value = c(gb$dMKT_unsub_over_L, gb$dMKT_unsub_denied_over_L), label = NA_character_))
  }
  st <- rbind(st, extra, data.table(run = row, stat = "grade", unit_set = "all", convention = "esi_priority", band = "ALL", value = NA_real_, label = gr))
  fwrite(st, file.path(out_dir, sprintf("%s_%s.csv", row, preset)))
  say("done")
}
