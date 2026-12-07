# =============================================================================
# run_step3_c1.R   (Step 3 Phase C1: MediKids parent uninsurance decomposition and headline rerun under d72; pre-registration
# docs/research/preregistrations/step3_c1_medikids_parents_prereg.md, commit fc1888d). Analysis only: no model code change.
# Headline spec = PhaseB_main_dual25 Stage 1 as in run_medikids_phase_b.R: esi_ee1_tier = TRUE, ecd_cal_mode = "target",
# ecd_target_dual_m = 1.51 (g_dual re-solved in every calibration), p5_medikids(age_lt = 19, ...), anchored_decay,
# mk_family_alt = TRUE, mk_lambda 0.1, offers none, premium loop solved; ledger rescored with the Phase A main overrides.
# Helpers extract_row(), band_deltas(), age_bands, mod19, pa_s1_main are evaluated from run_medikids_phase_b.R's source.
# rescore_ledger() here = that runner's, but the ledger parameters are the calibration's own (modifyList(bc$prm, ledger_ov)), so
# d72 and the vintage arm keep their preset (the original rebuilds from "s14"); the s14 reproduction below checks the equivalence.
# Blocks (v4 unless stated; presets d72 and s14):
#   A0    headline; s14 must reproduce the Stage1_0_18 PhaseB_main_dual25 row of
#         results/medikids_2026-11/phase_b_wave4/p5_medikids_phase_b_summary.csv (all numeric columns, 1e-6).
#   A1    credit held: build_scenario_state() wrapped here; for HIUs whose rate_elig (age-rated benchmark rate of the PTC-eligible
#         coverage family) changed against the base, hiu$magi_proj is scaled by r = rate_elig_scen / rate_elig_base (0 < r < 1) in
#         the scenario family table and its no-offer copies, so the required contribution falls pro rata. Checks (stop): tables
#         identical except magi_proj on the changed set; fm_premiums identical on unchanged HIUs; changed HIUs' credit equals the
#         hand formula max(0, bench - ap/100 x magi x r) within 1e-9. Flag: split-marketplace (SM) credits use the main ratio.
#   A3    premium_loop = "fixed";  A13  A1 and A3 jointly.
#   A4    mk_family_alt = FALSE, offers none vs perm (s14 perm must reproduce the PhaseB_perm_offers row, 1e-6).
#   Reads R1-R3 on the d72 A0 state (R1 probability-mass decomposition; R2 choice-set audit; R3 scenario-state WTP).
#   Headline rerun: A0 on v5_notrim x {d72, s14}; v5_notrim seeds s507-s509 under d72 (with the default seed: 4 draws).
#   Vintage: theta solved on the PLAIN d72 calibration (v4, no Phase B switches) at beta 1.05e-3 to R0 = 1.035 (+/- 2e-4, secant,
#            6 calibrations max); then the Phase B headline at (beta 1.05e-3, theta).
# Outputs: results/step3_c1_2026-12/{c1_rows,c1_checks,c1_r1,c1_r2_r3,c1_seeds,c1_vintage,c1_decomp}.csv and run_log.txt.
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_step3_c1.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
out_dir <- file.path(root, "results/step3_c1_2026-12"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
el <- function() proc.time()[["elapsed"]] - t00
say <- function(...) { s <- paste0(sprintf("[%6.0fs] ", el()), sprintf(...)); cat(s, "\n", sep = ""); cat(s, "\n", sep = "", file = file.path(out_dir, "run_log.txt"), append = TRUE) }
pick <- function(file, names) {
  for (e in parse(file.path(root, file))) if (is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) && as.character(e[[2]]) %in% names) eval(e, globalenv())
  miss <- names[!vapply(names, exists, logical(1))]; if (length(miss)) stop("helpers not found in ", file, ": ", paste(miss, collapse = ", "), call. = FALSE)
}
pick("choice_model/analysis/run_medikids_phase_b.R", c("age_bands", "band_deltas", "extract_row", "pa_s1_main", "mod19"))
sched_cl <- applicable_pct_schedules()$current_law_2026
rescore_ledger <- function(bc, res, ledger_ov = list()) {
  bc2 <- bc; bc2$prm <- utils::modifyList(bc$prm, ledger_ov)
  ledger_compute(bc2, res$state, res$eval, res$premiums$factors_scen, dv = if (!is.null(res$offers)) res$offers$drop_vectors else NULL,
                 sched_scen = sched_cl, ptc_full_scen = list(B = res$ptc$full$scen_B))
}
bfile <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
ref_csv <- data.table::fread(file.path(root, "results/medikids_2026-11/phase_b_wave4/p5_medikids_phase_b_summary.csv"))[stage == "Stage1_0_18"]
MK <- list(esi_ee1_tier = TRUE, ecd_cal_mode = "target", ecd_target_dual_m = 1.51)
TOL <- 1e-6

rows <- list(); checks <- list()
flush <- function() {
  data.table::fwrite(data.table::rbindlist(rows, fill = TRUE), file.path(out_dir, "c1_rows.csv"))
  if (length(checks)) data.table::fwrite(data.table::rbindlist(checks, fill = TRUE), file.path(out_dir, "c1_checks.csv"))
}
chk <- function(what, value, pass) {
  checks[[length(checks) + 1L]] <<- data.table::data.table(check = what, value = value, pass = pass)
  say("CHECK %s: %s (%s)", what, format(value, digits = 4), if (pass) "PASS" else "FAIL")
  if (!pass) { flush(); stop("CHECK FAILED: ", what, call. = FALSE) }
}
guard <- function(expr) withCallingHandlers(expr, warning = function(w) {
  if (grepl("converge|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) { flush(); stop("warning treated as error: ", conditionMessage(w), call. = FALSE) }
  invokeRestart("muffleWarning") })

# ---- A1 override: wrap build_scenario_state() ----
build_scenario_state_orig <- build_scenario_state
A1_ON <- FALSE; A1_LOG <- NULL
a1_apply <- function(ss, base_cal) {
  hu <- ss$F$fam$hiu; b <- base_cal$F$fam$hiu
  m <- match(hu$hiu_id, b$hiu_id); if (anyNA(m)) stop("A1: scenario HIUs not in the base.", call. = FALSE)
  r <- hu$rate_elig / b$rate_elig[m]
  chg <- is.finite(r) & r > 0 & hu$rate_elig != b$rate_elig[m]
  if (any(r[chg] > 1)) stop("A1: rate_elig rose for some HIUs (r > 1).", call. = FALSE)
  fam0 <- ss$F$fam
  ic <- which(chg)
  scale_magi <- function(tab) { tab <- data.table::copy(tab); data.table::set(tab, i = ic, j = "magi_proj", value = tab$magi_proj[ic] * r[ic]); tab }
  ss$F$fam$hiu <- scale_magi(hu)
  for (k in c("f01", "f10")) if (!is.null(ss$V0[[k]]$hiu)) {
    stopifnot(identical(ss$V0[[k]]$hiu$hiu_id, hu$hiu_id))
    ss$V0[[k]]$hiu <- scale_magi(ss$V0[[k]]$hiu)
  }
  A1_LOG <<- list(fam0 = fam0, chg = chg, r = r, prm = base_cal$prm)
  ss
}
build_scenario_state <- function(base_cal, ...) {
  ss <- build_scenario_state_orig(base_cal, ...)
  if (A1_ON) ss <- a1_apply(ss, base_cal)
  ss
}
a1_checks <- function(ss, label) {
  L <- A1_LOG; f0 <- L$fam0; f1 <- ss$F$fam; chg <- L$chg; prm <- L$prm
  h0 <- f0$hiu; h1 <- f1$hiu
  oth <- setdiff(names(h0), "magi_proj")
  ok_tab <- identical(names(h0), names(h1)) && all(vapply(oth, function(v) identical(h0[[v]], h1[[v]]), logical(1))) &&
    identical(h0$magi_proj[!chg], h1$magi_proj[!chg]) && identical(f0$mem, f1$mem)
  chk(sprintf("%s A1: scenario tables identical except magi_proj on %d changed HIUs", label, sum(chg)), sum(chg), ok_tab && sum(chg) > 0)
  p0 <- fm_premiums(f0, prm, sched_cl); p1 <- fm_premiums(f1, prm, sched_cl)
  same <- identical(p0$C[!chg, , drop = FALSE], p1$C[!chg, , drop = FALSE]) && identical(p0$ptc[!chg], p1$ptc[!chg])
  chk(sprintf("%s A1: fm_premiums identical on the %d unchanged HIUs", label, sum(!chg)), sum(!chg), same)
  el_ <- h1$ptc_base_elig & h1$fpl_proj <= sched_cl$max_fpl
  bench <- h1$base21 * h1$rate_elig
  ap <- applicable_pct(h1$fpl_proj, sched_cl)
  hand <- pmax(bench - ap / 100 * pmax(h0$magi_proj, 0) * L$r, 0); hand[!el_ | is.na(ap)] <- 0
  dev <- max(abs(p1$ptc[chg] - hand[chg]))
  chk(sprintf("%s A1: changed HIUs' credit = max(0, bench - ap x magi x r) (max |dev|)", label), dev, is.finite(dev) && dev <= 1e-9)
}

# ---- one headline-type run ----
SPEC_HEAD <- list(mk_family_alt = TRUE, mk_lambda = 0.1, offers = list(mode = "none"), premium_loop = "solve")
run_arm <- function(bc, arm, preset, base, spec = list(), a1 = FALSE, keep = FALSE, seed = NA_character_) {
  t1 <- el(); A1_ON <<- a1
  sp <- utils::modifyList(c(list(label = paste(arm, preset, base), sched_scen = sched_cl, elig_modifier = mod19, new_mcd_rule = "anchored_decay"), SPEC_HEAD), spec)
  if (isFALSE(sp$mk_family_alt)) sp$mk_lambda <- NULL                       # as run_medikids_phase_b.R's PhaseB_perm_offers spec
  res <- tryCatch(guard(score_policy(bc, sp, include = c("state", "eval"))), error = function(e) { flush(); stop(sprintf("%s %s %s: %s", arm, preset, base, conditionMessage(e)), call. = FALSE) })
  A1_ON <<- FALSE
  if (a1) a1_checks(res$state, paste(arm, preset, base))
  g1 <- if (!is.null(bc$F$cal$dual)) unname(bc$F$cal$dual$g[["all"]]) else NA_real_
  row <- extract_row("Stage1_0_18", arm, res, rescore_ledger(bc, res, pa_s1_main), g1, bc)
  row[, `:=`(preset = preset, base = base, seed = seed, R0 = bc$R0, run_s = el() - t1)]
  rows[[length(rows) + 1L]] <<- row; flush()
  say("%s %s %s: dUN %.3f adult19+ dUN %.3f fed_mcd %.2fB dESI %.3f [%.0fs]", arm, preset, base, row$dUN_M, row$dUN_19p_M, row$fed_mcd_B, row$dESI_M, el() - t1)
  if (keep) list(row = row, res = res) else { rm(res); invisible(gc()); list(row = row) }
}
repro <- function(row, ref_arm, label) {
  ref <- ref_csv[arm == ref_arm]; stopifnot(nrow(ref) == 1L)
  cols <- intersect(names(ref), names(row)); cols <- cols[vapply(cols, function(v) is.numeric(row[[v]]) && is.numeric(ref[[v]]), logical(1))]
  dif <- vapply(cols, function(v) { x <- row[[v]]; y <- ref[[v]]; if (is.na(x) && is.na(y)) 0 else abs(x - y) }, numeric(1))
  chk(sprintf("%s reproduces %s (%d cols; worst %s)", label, ref_arm, length(cols), names(dif)[which.max(dif)]), max(dif), length(cols) >= 30 && is.finite(max(dif)) && max(dif) <= TOL)
}
calib_mk <- function(preset, base, extra = list()) {
  t1 <- el(); bf <- bfile(base)
  bc <- tryCatch(guard(calibrate_baseline(readRDS(bf), do.call(cm_params, c(list(preset = preset), MK, extra)), sched_cl, p_file = bf)),
                 error = function(e) { flush(); stop(sprintf("calibration %s %s: %s", preset, base, conditionMessage(e)), call. = FALSE) })
  say("calibrated %s %s (R0 %.5f, g_dual %.1f) [%.0fs]", preset, base, bc$R0, unname(bc$F$cal$dual$g[["all"]]), el() - t1); bc
}

# ---- reads R1-R3 on a headline state ----
T5 <- c("UN", "MCD", "ESI", "MKT", "OFF")
reads <- function(bc, res, label) {
  Fb <- bc$F; be <- bc$base_eval; Fs <- res$state$F; e <- res$eval; prm <- bc$prm
  memb <- Fb$fam$mem; mems <- Fs$fam$mem; stopifnot(identical(memb$pid, mems$pid), identical(Fb$fam$hiu$hiu_id, Fs$fam$hiu$hiu_id))
  pb <- sapply(T5, function(t) ledger_member_prob(Fb, be$fP, t, be$fk)); ps <- sapply(T5, function(t) ledger_member_prob(Fs, e$fP, t, e$fk))
  d <- ps - pb; w <- mems$wgt; h <- mems$h; adult <- mems$A_AGE >= 19; kid <- mems$A_AGE < 19
  dual_p <- function(F, fP, fk) { mem <- F$fam$mem; fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi); acc <- numeric(nrow(mem))
    for (a in fm_alts) { dd <- fm_member_cover(mem, a) == "D"; if (any(dd)) acc <- acc + fPM[mem$h, a] * dd }; acc }
  ddual <- dual_p(Fs, e$fP, e$fk) - dual_p(Fb, be$fP, be$fk)
  agg <- function(x) c(rowsum(x, h, reorder = TRUE))
  H <- nrow(Fs$fam$hiu)
  a_dUN <- agg(w * d[, "UN"] * adult); a_dMKT <- agg(w * d[, "MKT"] * adult); a_dOFF <- agg(w * d[, "OFF"] * adult); a_dESI <- agg(w * d[, "ESI"] * adult); a_dMCD <- agg(w * d[, "MCD"] * adult)
  k_dMCD <- agg(w * d[, "MCD"] * kid); k_ddual <- agg(w * ddual * kid)
  fac <- if (!is.null(e$factors)) e$factors else tier_factor(e$phi)
  fps <- fm_premiums(Fs$fam, prm, sched_cl, factor = fac); fpb <- be$fp
  hu <- Fs$fam$hiu
  band <- data.table::fcase(hu$fpl_proj < 100, "a_lt100", hu$fpl_proj < 250, "b_100_250", hu$fpl_proj <= 400, "c_250_400", default = "d_gt400")
  nng <- Fb$tc$N$MKT[, "mS"]; nb <- data.table::fcase(nng == 0, "0", nng == 1, "1", nng == 2, "2", default = "3+")
  cred <- paste0(ifelse(fpb$ptc > 0, "credit", "nocredit"), "->", ifelse(fps$ptc > 0, "credit", "nocredit"))
  kdest <- ifelse(k_dMCD + k_ddual <= 0, "kids_none", ifelse(k_dMCD >= k_ddual, "kids_mcd_only", "kids_dual"))
  pos <- a_dUN > 0
  hd <- data.table::data.table(h = seq_len(H), pos, a_dUN, a_dMKT, a_dOFF, a_dESI, a_dMCD, band, nb, cred, kdest)
  tab <- function(by) hd[pos == TRUE, .(adult_dUN_m = sum(a_dUN) / 1e6, adult_dMKT_m = sum(a_dMKT) / 1e6, adult_dOFF_m = sum(a_dOFF) / 1e6,
                                         adult_dESI_m = sum(a_dESI) / 1e6, adult_dMCD_m = sum(a_dMCD) / 1e6, hius = .N), by = by][, dim := by][order(get(by))]
  r1 <- data.table::rbindlist(list(tab("band"), tab("nb"), tab("cred"), tab("kdest")), use.names = FALSE)
  data.table::setnames(r1, 1, "key")
  r1 <- rbind(r1, hd[pos == TRUE, .(key = "ALL_pos", adult_dUN_m = sum(a_dUN) / 1e6, adult_dMKT_m = sum(a_dMKT) / 1e6, adult_dOFF_m = sum(a_dOFF) / 1e6,
                                    adult_dESI_m = sum(a_dESI) / 1e6, adult_dMCD_m = sum(a_dMCD) / 1e6, hius = .N, dim = "all")],
              hd[, .(key = "ALL_family_adults", adult_dUN_m = sum(a_dUN) / 1e6, adult_dMKT_m = sum(a_dMKT) / 1e6, adult_dOFF_m = sum(a_dOFF) / 1e6,
                     adult_dESI_m = sum(a_dESI) / 1e6, adult_dMCD_m = sum(a_dMCD) / 1e6, hius = .N, dim = "all")])
  s_adult <- res$state$S$d$A_AGE >= 19
  s_dUN <- sum(res$state$S$d$wgt * (e$sP[, "UN"] - be$sP[, "UN"]) * s_adult) / 1e6
  srow <- data.table::data.table(k_ = "singles_adults_dUN", adult_dUN_m = s_dUN, adult_dMKT_m = NA_real_, adult_dOFF_m = NA_real_, adult_dESI_m = NA_real_,
                                 adult_dMCD_m = NA_real_, hius = NA_integer_, dim = "singles")
  data.table::setnames(srow, "k_", "key")                                  # data.table(key = ...) would be read as the key argument
  r1 <- rbind(r1, srow)
  r1[, label := label]
  # R2 / R3: scenario-state availability and utilities (non-composite; the k-variant composite is reported by its availability)
  fA <- fm_availability(Fs$fam, prm, fps); fA[fm_force_index(Fs, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fps$ptc > 0 & hu$n_on == hu$n_off, c("oB", "oS", "oG")] <- FALSE
  V <- fm_base_utility(Fs$fam, prm, fps, Fs$mom) + Fs$cal$shift
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  Vng <- V[, ng]; Vng[!fA[, ng]] <- -Inf; best <- max.col(Vng, ties.method = "first"); bestV <- Vng[cbind(seq_len(H), best)]
  any_ng <- rowSums(fA[, ng]) > 0
  Cb <- fps$C[, ng][cbind(seq_len(H), best)]; Vun <- V[, "UN"]
  wtp <- bestV + Cb - Vun
  ww <- pmax(a_dUN, 0)
  kk_has <- if (!is.null(Fs$k)) seq_len(H) %in% Fs$k$kk else rep(FALSE, H)
  r23 <- data.table::data.table(label = label, adult_dUN_pos_m = sum(ww) / 1e6,
    share_no_parent_nongroup_alt = sum(ww * !any_ng) / sum(ww),
    share_parent_nongroup_beats_UN = sum(ww * (any_ng & bestV > Vun)) / sum(ww),
    wmean_dV_best_minus_UN = sum((ww * (bestV - Vun))[any_ng]) / sum(ww[any_ng]),
    wmean_WTP = sum((ww * wtp)[any_ng]) / sum(ww[any_ng]), wmean_net_premium = sum((ww * Cb)[any_ng]) / sum(ww[any_ng]),
    share_WTP_below_net_premium = sum((ww * (wtp < Cb))[any_ng]) / sum(ww[any_ng]),
    share_in_k_variant_hius = sum(ww * kk_has) / sum(ww))
  list(r1 = r1, r23 = r23)
}

# ================= A0-A4 and reads on v4 =================
dec <- list(); seeds <- list()
for (preset in c("s14", "d72")) {
  say("==== %s v4 ====", preset)
  bc <- calib_mk(preset, "v4")
  a0 <- run_arm(bc, "A0", preset, "v4", keep = preset == "d72")
  if (preset == "s14") repro(a0$row, "PhaseB_main_dual25", "s14 A0")
  a1 <- run_arm(bc, "A1", preset, "v4", a1 = TRUE)
  a3 <- run_arm(bc, "A3", preset, "v4", spec = list(premium_loop = "fixed"))
  a13 <- run_arm(bc, "A13", preset, "v4", spec = list(premium_loop = "fixed"), a1 = TRUE)
  a4n <- run_arm(bc, "A4_none", preset, "v4", spec = list(mk_family_alt = FALSE, offers = list(mode = "none")))
  a4p <- run_arm(bc, "A4_perm", preset, "v4", spec = list(mk_family_alt = FALSE, offers = list(mode = "perm")))
  if (preset == "s14") repro(a4p$row, "PhaseB_perm_offers", "s14 A4 perm")
  L <- a0$row$dUN_19p_M
  dec[[preset]] <- data.table::data.table(preset = preset, L = L,
    A1_effect = L - a1$row$dUN_19p_M, A3_effect = L - a3$row$dUN_19p_M, A13_effect = L - a13$row$dUN_19p_M,
    interaction = (L - a13$row$dUN_19p_M) - ((L - a1$row$dUN_19p_M) + (L - a3$row$dUN_19p_M)),
    A4_offers_increment_adult19p = a4p$row$dUN_19p_M - a4n$row$dUN_19p_M, A4_offers_increment_dUN = a4p$row$dUN_M - a4n$row$dUN_M,
    A4_offers_increment_fed_mcd_B = a4p$row$fed_mcd_B - a4n$row$fed_mcd_B)
  if (preset == "d72") {
    rd <- reads(bc, a0$res, "d72 A0 v4")
    data.table::fwrite(rd$r1, file.path(out_dir, "c1_r1.csv")); data.table::fwrite(rd$r23, file.path(out_dir, "c1_r2_r3.csv"))
    dec[[preset]][, `:=`(R2_bound_share = rd$r23$share_no_parent_nongroup_alt, R2_bound_m = rd$r23$share_no_parent_nongroup_alt * rd$r23$adult_dUN_pos_m)]
    dec[[preset]][, channel2_residual := L - A13_effect - R2_bound_m]
    say("reads: no parent-nongroup alternative share %.3f; parent nongroup beats UN %.3f; WTP < net premium %.3f; k-variant share %.3f",
        rd$r23$share_no_parent_nongroup_alt, rd$r23$share_parent_nongroup_beats_UN, rd$r23$share_WTP_below_net_premium, rd$r23$share_in_k_variant_hius)
    seeds[["20260506_v4"]] <- a0$row
    a0$res <- NULL
  }
  data.table::fwrite(data.table::rbindlist(dec, fill = TRUE), file.path(out_dir, "c1_decomp.csv"))
  rm(bc, a0); invisible(gc())
}

# ================= headline rerun: v5_notrim x {d72, s14}; seeds under d72 =================
for (preset in c("d72", "s14")) {
  bc <- calib_mk(preset, "v5_notrim"); r <- run_arm(bc, "A0", preset, "v5_notrim", seed = "20260506")
  if (preset == "d72") seeds[["20260506"]] <- r$row
  rm(bc); invisible(gc())
}
for (sd in c("s507", "s508", "s509")) {
  bc <- calib_mk("d72", paste0("v5_notrim_", sd)); r <- run_arm(bc, "A0", "d72", paste0("v5_notrim_", sd), seed = sd)
  seeds[[sd]] <- r$row; rm(bc); invisible(gc())
}
sdt <- data.table::rbindlist(seeds[c("20260506", "s507", "s508", "s509")], fill = TRUE)
seed_sum <- data.table::data.table(stat = c("fed_mcd_B", "dUN_M", "dUN_19p_M", "net_fed_B", "dESI_M"))
seed_sum[, `:=`(mean = vapply(stat, function(s) mean(sdt[[s]]), 0), sd = vapply(stat, function(s) stats::sd(sdt[[s]]), 0),
                v4_d72 = vapply(stat, function(s) seeds[["20260506_v4"]][[s]], 0))]
seed_sum[, `:=`(v4_minus_v5notrim_mean_in_sd = (v4_d72 - mean) / sd, n_draws = 4L)]
data.table::fwrite(seed_sum, file.path(out_dir, "c1_seeds.csv"))
say("seeds (d72, v5_notrim, 4 draws): fed_mcd sd %.2fB; dUN sd %.3fM; adult19+ sd %.3fM", seed_sum[stat == "fed_mcd_B", sd], seed_sum[stat == "dUN_M", sd], seed_sum[stat == "dUN_19p_M", sd])

# ================= vintage: theta on plain d72 at beta 1.05e-3 =================
say("==== vintage: theta | beta 1.05e-3 on plain d72 (R0 = 1.035) ====")
B_V <- 1.05e-3; vlog <- list()
r0_of <- function(th) {
  if (!is.finite(th) || th < 0.005 || th > 0.06) { flush(); stop(sprintf("vintage: theta %.5f outside [0.005, 0.06]", th), call. = FALSE) }
  bc <- guard(calibrate_baseline(readRDS(bfile("v4")), cm_params("d72", beta = B_V, un_debt_theta = th), sched_cl))
  vlog[[length(vlog) + 1L]] <<- data.table::data.table(theta = th, R0 = bc$R0); say("  plain d72 beta %.3g theta %.6f: R0 %.5f", B_V, th, bc$R0); rm(bc); invisible(gc())
  vlog[[length(vlog)]]$R0 - 1.035
}
th0 <- cm_params("d72")$un_debt_theta; f0 <- r0_of(th0); th <- th0; fth <- f0
if (abs(f0) > 2e-4) {
  th1 <- th0 - f0 / 1.69; f1 <- r0_of(th1); n <- 2L
  while (abs(f1) > 2e-4) {
    if (n >= 6L) { flush(); stop("vintage: theta budget (6 calibrations) exhausted", call. = FALSE) }
    if (abs(f1) > abs(f0) && n > 2L) { flush(); stop("vintage: secant moving away from the target", call. = FALSE) }
    th2 <- th1 - f1 * (th1 - th0) / (f1 - f0); th0 <- th1; f0 <- f1; th1 <- th2; f1 <- r0_of(th1); n <- n + 1L
  }
  th <- th1; fth <- f1
}
chk(sprintf("vintage: plain d72 R0 at beta 1.05e-3, theta %.6f within 2e-4 of 1.035", th), fth, abs(fth) <= 2e-4)
bc <- calib_mk("d72", "v4", list(beta = B_V, un_debt_theta = th)); rv <- run_arm(bc, "VINTAGE", "d72_beta1.05e-3", "v4"); rm(bc); invisible(gc())
v <- data.table::data.table(beta = B_V, theta = th, stat = c("fed_mcd_B", "dUN_M", "dUN_19p_M", "dESI_M", "net_fed_B"))
v[, `:=`(vintage = vapply(stat, function(s) rv$row[[s]], 0), d72 = vapply(stat, function(s) seeds[["20260506_v4"]][[s]], 0))]
v[, `:=`(diff = vintage - d72, seed_sd = seed_sum$sd[match(stat, seed_sum$stat)])]
data.table::fwrite(rbind(v, fill = TRUE), file.path(out_dir, "c1_vintage.csv")); data.table::fwrite(data.table::rbindlist(vlog), file.path(out_dir, "c1_vintage_theta_path.csv"))
flush()
print(data.table::rbindlist(dec, fill = TRUE)); print(seed_sum); print(v)
say("DONE run_step3_c1 (%.1f min)", el() / 60)
