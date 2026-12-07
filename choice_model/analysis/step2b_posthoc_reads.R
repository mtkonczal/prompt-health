# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# step2b_posthoc_reads.R   (Step 2b; POST HOC, DESCRIPTIVE. Not pre-registered; requested by the Conductor after R3.)
# Two reads on the OEP-trim decomposition (pre-registration 3255f97, runner run_step2b_oep_trim_decomp.R):
#   1. Price attribution (A3 -> A4 and D3 -> D4): per MKT shifter cell, the change in the calibrated MKT shifter vs the change
#      in the current-law net premium of MKT choosers (base-state probability-weighted, per MKT member), with a weighted slope.
#      Needs calibrate_baseline() only (no solve).
#   2. Holder channel (A3 vs A4): each holder's offer-value change dW = [(L_w - L_n)_scen - (L_w - L_n)_base] / beta, split by a
#      trapezoid (midpoint-probability) expansion of each logsum change into marketplace and other alternatives, for the
#      with-offer (w) and no-offer (n) states. Reports P(MKT | no offer) at base and ePTC, the unit's own credit at both, and
#      the residual (exact dW minus the expansion; includes alternatives available in only one of the two schedules).
#      Evaluated at the FINAL-pass WTP factors: p4 uses silver loading, so those are c(B, S, G) from the pass-1 premium solve,
#      which the saved extracts do not hold. A3 and A4 are therefore re-solved (same spec as the runner) with eo_wtp() wrapped
#      here to record its arguments; no model code is edited. Asserts: recalibrated shifters identical() to the saved
#      extracts (all four arms); re-solved dW within 1e-9 of the extract dW and the scorecard row within 1e-6 of the saved one.
# Inputs: data/processed/base_file/asec2026_persons_{v5_notrim,v5}.rds; choice_model/output/step2b_extract_{A3,A4,D3,D4}.rds.
# Outputs (results/step2b_oep_trim_decomp_2026-12/): step2b_posthoc_price_by_cell.csv, step2b_posthoc_price_slopes.csv,
#   step2b_posthoc_holder_channel_by_band.csv, step2b_posthoc_holder_shiftshare.csv, step2b_posthoc_checks.csv.
# Run from the repository root (single R process, after no other R is running):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/step2b_posthoc_reads.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
el <- function() proc.time()[["elapsed"]] - t00
say <- function(...) cat(sprintf("[%6.0fs] ", el()), sprintf(...), "\n", sep = "")

# fpl400_decomp() and cov_all_esi(): the runner's own definitions, evaluated from its source (the runner executes on source).
rx <- parse(file.path(root, "choice_model/analysis/run_step2b_oep_trim_decomp.R"))
for (e in rx) if (is.call(e) && identical(e[[1]], as.name("<-")) && as.character(e[[2]]) %in% c("fpl400_decomp", "cov_all_esi")) eval(e, globalenv())
stopifnot(is.function(fpl400_decomp), is.function(cov_all_esi))

scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_enh <- scheds$enhanced
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/step2b_oep_trim_decomp_2026-12")
bf <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
M <- function(x) sum(x) / 1e6
mkt_s <- c("mB", "mS", "mG")
mkt_f <- c("mB", "mS", "mG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")   # family alternatives with marketplace members

arms <- list(
  list(id = "A3", base = "v5_notrim", ov = list(), resolve = TRUE),
  list(id = "A4", base = "v5",        ov = list(), resolve = TRUE),
  list(id = "D3", base = "v5_notrim", ov = list(cells_on_proj_income = FALSE), resolve = FALSE),
  list(id = "D4", base = "v5",        ov = list(cells_on_proj_income = FALSE), resolve = FALSE))

# ---- eo_wtp() recorder (analysis-side wrapper; the model function is called unchanged) ----
eo_wtp_orig <- eo_wtp
wtp_log <- list()
eo_wtp <- function(S, F, V0, prm, sched, phi) {
  cl <- paste(deparse(sys.call()), collapse = "")
  out <- eo_wtp_orig(S, F, V0, prm, sched, phi)
  wtp_log[[length(wtp_log) + 1L]] <<- list(call = cl, S = S, F = F, V0 = V0, sched = sched, phi = phi, out = out)
  out
}

# ---- Per-state evaluation with V, A, P, logsum/beta (mirrors eo_s_eval / eo_f_eval exactly) ----
s_state <- function(S, d, prm, sched, phi, no_offer) {
  e <- eo_s_eval(S, d, prm, sched, phi, no_offer, need_P = TRUE, need_L = TRUE)
  A <- cm_availability(d, prm, e$sp); if (no_offer) A[, "ESI"] <- FALSE
  V <- cm_base_utility(d, prm, e$sp, S$mom) + cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  P <- e$P; if (is.null(colnames(P))) colnames(P) <- colnames(V)
  stopifnot(identical(colnames(P), colnames(V)), identical(colnames(A), colnames(V)))
  list(V = V, A = A, P = P, Lb = e$L / prm$beta, ptc = e$sp$ptc)
}
f_state <- function(F, fam, prm, sched, phi, dropped) {
  if (!is.null(F$k)) stop("posthoc: mk_family_alt state not supported.", call. = FALSE)
  e <- eo_f_eval(F, fam, prm, sched, phi, dropped, need_P = TRUE, need_L = TRUE)
  fp <- e$fp
  A <- fm_availability(fam, prm, fp); A[fm_force_index(F, nrow(A))] <- TRUE
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
  if (isTRUE(prm$off_dominance)) A[fp$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  V <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
  P <- e$P; if (is.null(colnames(P))) colnames(P) <- colnames(V)
  stopifnot(identical(colnames(P), colnames(V)), identical(colnames(A), colnames(V)))
  list(V = V, A = A, P = P, Lb = e$L / prm$beta, ptc = fp$ptc)
}
# Trapezoid expansion of a logsum change between schedule 0 and 1 (same rows): d(L/beta)/dV_j = P_j.
expand <- function(s0, s1, rows, mk) {
  both <- s0$A[rows, , drop = FALSE] & s1$A[rows, , drop = FALSE]
  dV <- s1$V[rows, , drop = FALSE] - s0$V[rows, , drop = FALSE]; dV[!both] <- 0
  Pm <- 0.5 * (s0$P[rows, , drop = FALSE] + s1$P[rows, , drop = FALSE]); Pm[!both] <- 0
  tm <- Pm * dV
  list(exact = s1$Lb[rows] - s0$Lb[rows], mkt = rowSums(tm[, mk, drop = FALSE]), oth = rowSums(tm[, setdiff(colnames(tm), mk), drop = FALSE]),
       pmkt0 = rowSums(s0$P[rows, mk, drop = FALSE] * s0$A[rows, mk, drop = FALSE]), pmkt1 = rowSums(s1$P[rows, mk, drop = FALSE] * s1$A[rows, mk, drop = FALSE]),
       ptc0 = s0$ptc[rows], ptc1 = s1$ptc[rows])
}
holder_channel <- function(h, st0, st1, prm) {
  # st0 / st1: list(S, F, V0, sched, phi) of the base and final-pass scenario WTP evaluations
  out <- list()
  for (sv in c("s", "f1", "f2")) {
    hr <- h[h$src == sv]; if (!nrow(hr)) next   # loop variable must not be a column name of h
    if (sv == "s") {
      w0 <- s_state(st0$S, st0$S$d, prm, st0$sched, st0$phi, FALSE); n0 <- s_state(st0$S, st0$V0$d0, prm, st0$sched, st0$phi, TRUE)
      w1 <- s_state(st1$S, st1$S$d, prm, st1$sched, st1$phi, FALSE); n1 <- s_state(st1$S, st1$V0$d0, prm, st1$sched, st1$phi, TRUE)
      mk <- mkt_s
    } else {
      k <- if (sv == "f1") "1" else "2"; nf0 <- if (sv == "f1") st0$V0$f01 else st0$V0$f10; nf1 <- if (sv == "f1") st1$V0$f01 else st1$V0$f10
      w0 <- f_state(st0$F, st0$F$fam, prm, st0$sched, st0$phi, character(0)); n0 <- f_state(st0$F, nf0, prm, st0$sched, st0$phi, k)
      w1 <- f_state(st1$F, st1$F$fam, prm, st1$sched, st1$phi, character(0)); n1 <- f_state(st1$F, nf1, prm, st1$sched, st1$phi, k)
      mk <- mkt_f
    }
    ew <- expand(w0, w1, hr$row, mk); en <- expand(n0, n1, hr$row, mk)
    out[[sv]] <- data.table::data.table(src = sv, row = hr$row, pid = hr$pid,
      dW_exact = ew$exact - en$exact, w_mkt = ew$mkt, w_oth = ew$oth, n_mkt = en$mkt, n_oth = en$oth,
      pmkt_n0 = en$pmkt0, pmkt_n1 = en$pmkt1, pmkt_w0 = ew$pmkt0, pmkt_w1 = ew$pmkt1, ptc_n0 = en$ptc0, ptc_n1 = en$ptc1)
  }
  data.table::rbindlist(out)
}

sh_tab <- function(cal, unit, id) data.table::rbindlist(lapply(names(cal$delta), function(g) {   # as in the runner
  dl <- cal$delta[[g]]; tg <- cal$targets[[g]]
  data.table::data.table(arm = id, unit = unit, group = g, cell = names(dl), delta = unname(dl),
                         target = if (!is.null(tg) && !is.null(names(tg))) unname(tg[names(dl)]) else NA_real_)
}))

price_rows <- list(); chan_rows <- list(); checks <- list()
for (a in arms) {
  t1 <- el()
  ex <- readRDS(file.path(out_dir, sprintf("step2b_extract_%s.rds", a$id)))
  prm <- do.call(cm_params, c(list(preset = "p4s14"), a$ov))
  bc <- calibrate_baseline(readRDS(bf(a$base)), prm, sched_cl)

  # Check 1: recalibrated shifters identical to the saved extract
  shf <- rbind(sh_tab(bc$S$cal, "single", a$id), sh_tab(bc$F$cal, "family", a$id))
  # Values, not attributes: identical() on whole data.tables also compares .internal.selfref (live vs nil after readRDS).
  kx <- c("arm", "unit", "group", "cell")
  x1 <- data.table::copy(shf); x0 <- data.table::copy(ex$shifters)
  data.table::setorderv(x1, kx); data.table::setorderv(x0, kx)
  ok_sh <- identical(names(x1), names(x0)) && identical(as.list(x1), as.list(x0))
  cat("  all.equal(shifters, check.attributes = FALSE): ", paste(all.equal(x1, x0, check.attributes = FALSE), collapse = "; "), "\n", sep = "")
  if (!ok_sh && identical(names(x1), names(x0)) && nrow(x1) == nrow(x0)) {
    bad <- which(!(x1$cell == x0$cell & x1$group == x0$group & x1$unit == x0$unit & x1$delta == x0$delta & (x1$target == x0$target | (is.na(x1$target) & is.na(x0$target)))))
    print(cbind(x1[bad, .(unit, group, cell, delta_now = delta, target_now = target)], x0[bad, .(delta_saved = delta, target_saved = target)]))
    data.table::fwrite(cbind(x1[bad], x0[bad, .(delta_saved = delta, target_saved = target)]), file.path(res_dir, sprintf("step2b_posthoc_shifter_mismatch_%s.csv", a$id)))
  }
  checks[[length(checks) + 1L]] <- data.table::data.table(arm = a$id, check = "shifters_identical_to_extract", value = as.numeric(ok_sh), pass = ok_sh)
  say("%s shifters identical to extract: %s", a$id, ok_sh)
  if (!ok_sh) { data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_checks.csv")); stop("SHIFTER MISMATCH for ", a$id, call. = FALSE) }

  # ---- Read 1: current-law net premium of MKT choosers per MKT cell (base state; per MKT member) ----
  be <- bc$base_eval
  stopifnot(!is.null(bc$S$cal$cells[["MKT"]]), !is.null(bc$F$cal$cells[["MKT"]]), !is.null(bc$F$tc$W))
  sP <- be$sP; sC <- be$sp$C; cs <- bc$S$cal$cells[["MKT"]]; w <- bc$S$d$wgt
  s_cell <- data.table::data.table(cell = cs, mass = w * rowSums(sP[, mkt_s]), dol = w * rowSums(sP[, mkt_s] * sC[, mkt_s]))[
    , .(mass = sum(mass), dol = sum(dol)), by = cell][, unit := "single"]
  fP <- be$fP; fC <- be$fp$C; cf <- bc$F$cal$cells[["MKT"]]; Nm <- bc$F$tc$N[["MKT"]]; Wm <- bc$F$tc$W[["MKT"]]
  fm3 <- c("mB", "mS", "mG")   # pure marketplace alternatives (SMk mixes the taker's ESI contribution into C)
  per_mem <- ifelse(Nm[, fm3] > 0, fC[, fm3] / Nm[, fm3], 0)
  f_cell <- data.table::data.table(cell = cf, mass = rowSums(fP[, fm3] * Wm[, fm3]), dol = rowSums(fP[, fm3] * Wm[, fm3] * per_mem))[
    , .(mass = sum(mass), dol = sum(dol)), by = cell][, unit := "family"]
  pc <- rbind(s_cell, f_cell)[, .(arm = a$id, unit, cell, mkt_mass_m = mass / 1e6, cl_net_prem_per_member = dol / mass)]
  dl <- shf[group == "MKT", .(unit, cell, delta, target)]
  price_rows[[a$id]] <- merge(pc, dl, by = c("unit", "cell"), all = TRUE)

  # ---- Read 2: holder channel (A3, A4 only; re-solve with the recorder) ----
  if (a$resolve) {
    wtp_log <- list()
    res <- score_policy(bc, list(label = paste0(a$id, "_perm"), sched_scen = sched_enh, offers = list(mode = "perm")), include = c("state", "eval"))
    calls <- vapply(wtp_log, `[[`, "", "call")
    ib <- which(startsWith(calls, "eo_wtp(base_state$S")); is <- which(calls == "eo_wtp(S, F, V0, prm, sched_scen, phi)")
    if (length(ib) != 1 || !length(is)) stop("posthoc: unexpected eo_wtp call pattern: ", paste(calls, collapse = " | "), call. = FALSE)
    st0 <- wtp_log[[ib]]; st1 <- wtp_log[[max(is)]]
    say("%s re-solved: %d eo_wtp calls; final-pass factors %s", a$id, length(calls), paste(sprintf("%s=%.6f", names(tier_factor(st1$phi)), unlist(tier_factor(st1$phi))), collapse = " "))

    # Check 2: scorecard row reproduces (columns the runner compares to Step 2)
    cp <- cov_all_esi(res); dec <- fpl400_decomp(bc, res, sched_enh)
    rep <- c(dUN_perm_m = cp[["UN"]], dESI_perm_m = cp[["ESI"]], dMKT_perm_m = cp[["MKT"]], dOFF_perm_m = cp[["OFF"]], dMCD_perm_m = cp[["MCD"]],
             dphi_perm_pct = res$premiums$bench_pct, offers_lost_perm_m = res$offers$offers_lost_m, mean_dW = res$offers$passes[.N]$mean_dW,
             dMKT_lt400_m = dec$dMKT_lt400_m, dMKT_ge400_m = dec$dMKT_ge400_m, dPTC_B = dec$dPTC_B, net_federal_B = res$ledger$net_change_B)
    sv <- unlist(ex$score[, names(rep), with = FALSE])
    d_sc <- max(abs(rep - sv))
    cat("  all.equal(scorecard, check.attributes = FALSE): ", paste(all.equal(unname(rep), unname(sv), check.attributes = FALSE), collapse = "; "), "\n", sep = "")
    if (!(d_sc < 1e-6)) print(data.table::data.table(col = names(rep), now = rep, saved = sv, diff = rep - sv)[abs(diff) >= 1e-6])
    checks[[length(checks) + 1L]] <- data.table::data.table(arm = a$id, check = "scorecard_max_abs_diff", value = d_sc, pass = d_sc < 1e-6)
    say("%s scorecard reproduction: max |diff| = %.3e", a$id, d_sc)

    # Check 3: dW reproduces (holder order as in the extract)
    hx <- ex$holders
    hc <- holder_channel(hx, st0, st1, bc$prm)
    hc <- hc[match(paste(hx$src, hx$row), paste(src, row))]
    stopifnot(identical(hc$pid, hx$pid))
    d_dw <- max(abs(hc$dW_exact - hx$dW))
    cat("  all.equal(dW, check.attributes = FALSE): ", paste(all.equal(hc$dW_exact, hx$dW, check.attributes = FALSE), collapse = "; "), "\n", sep = "")
    if (!(d_dw < 1e-9)) {
      bw <- which(abs(hc$dW_exact - hx$dW) >= 1e-9)
      cat(sprintf("  dW mismatches: %d of %d holders\n", length(bw), nrow(hx)))
      data.table::fwrite(data.table::data.table(src = hx$src[bw], row = hx$row[bw], pid = hx$pid[bw], dW_now = hc$dW_exact[bw], dW_saved = hx$dW[bw]),
                         file.path(res_dir, sprintf("step2b_posthoc_dW_mismatch_%s.csv", a$id)))
    }
    checks[[length(checks) + 1L]] <- data.table::data.table(arm = a$id, check = "dW_max_abs_diff", value = d_dw, pass = d_dw < 1e-9)
    say("%s dW reproduction: max |diff| = %.3e", a$id, d_dw)
    if (!(d_sc < 1e-6 && d_dw < 1e-9)) { data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_checks.csv")); stop("REPRODUCTION FAILURE (posthoc) for ", a$id, call. = FALSE) }

    hc[, `:=`(arm = a$id, wtp_w = hx$wtp_w, wgt = hx$wgt, annual_band = hx$annual_band, d = hx$d,
              approx = w_mkt + w_oth - n_mkt - n_oth)]
    hc[, resid := dW_exact - approx]
    chan_rows[[a$id]] <- hc
    rm(res, wtp_log, st0, st1); gc()
  }
  say("%s done [%.0fs]", a$id, el() - t1)
  rm(bc); gc()
}
eo_wtp <- eo_wtp_orig

# ---- Read 1 outputs ----
pr <- data.table::rbindlist(price_rows)
pairs <- list(c("A3", "A4"), c("D3", "D4"))
pcell <- data.table::rbindlist(lapply(pairs, function(pp) {
  x <- merge(pr[arm == pp[1]], pr[arm == pp[2]], by = c("unit", "cell"), suffixes = c("_0", "_1"))
  x[, .(pair = paste(pp, collapse = "->"), unit, cell, target_m_0 = target_0 / 1e6, target_m_1 = target_1 / 1e6,
        delta_0, delta_1, d_delta = delta_1 - delta_0,
        cl_net_prem_0 = cl_net_prem_per_member_0, cl_net_prem_1 = cl_net_prem_per_member_1,
        d_cl_net_prem = cl_net_prem_per_member_1 - cl_net_prem_per_member_0)]
}))
slope <- function(x) {
  x <- x[is.finite(d_delta) & is.finite(d_cl_net_prem) & target_m_1 > 0]
  if (nrow(x) < 3) return(data.table::data.table(n_cells = nrow(x), slope = NA_real_, intercept = NA_real_, r2_w = NA_real_))
  f <- stats::lm(d_delta ~ d_cl_net_prem, data = x, weights = target_m_1)
  data.table::data.table(n_cells = nrow(x), slope = unname(coef(f)[2]), intercept = unname(coef(f)[1]), r2_w = summary(f)$r.squared,
                         wmean_d_delta = stats::weighted.mean(x$d_delta, x$target_m_1), wmean_d_cl_net_prem = stats::weighted.mean(x$d_cl_net_prem, x$target_m_1))
}
pslope <- rbind(pcell[, slope(.SD), by = .(pair, unit)], pcell[, slope(.SD), by = .(pair)][, unit := "pooled"], fill = TRUE)
data.table::fwrite(pcell, file.path(res_dir, "step2b_posthoc_price_by_cell.csv"))
data.table::fwrite(pslope, file.path(res_dir, "step2b_posthoc_price_slopes.csv"))

# ---- Read 2 outputs ----
ch <- data.table::rbindlist(chan_rows)
wm <- function(x, w) sum(w * x) / sum(w)
band_tab <- function(x) x[, .(holders_m = M(wgt), mean_dW = wm(dW_exact, wtp_w),
  with_mkt = wm(w_mkt, wtp_w), with_oth = wm(w_oth, wtp_w), noof_mkt = -wm(n_mkt, wtp_w), noof_oth = -wm(n_oth, wtp_w), resid = wm(resid, wtp_w),
  p_mkt_nooffer_base = wm(pmkt_n0, wtp_w), p_mkt_nooffer_eptc = wm(pmkt_n1, wtp_w), p_mkt_with_base = wm(pmkt_w0, wtp_w), p_mkt_with_eptc = wm(pmkt_w1, wtp_w),
  own_ptc_nooffer_base = wm(ptc_n0, wtp_w), own_ptc_nooffer_eptc = wm(ptc_n1, wtp_w), d_own_ptc_nooffer = wm(ptc_n1 - ptc_n0, wtp_w))]
cb <- rbind(ch[, band_tab(.SD), by = .(arm, annual_band)], ch[, band_tab(.SD), by = .(arm)][, annual_band := "all"])
cb[, `:=`(share_noof_mkt = noof_mkt / mean_dW, share_noof_oth = noof_oth / mean_dW, share_with_mkt = with_mkt / mean_dW,
          share_with_oth = with_oth / mean_dW, share_resid = resid / mean_dW)]
data.table::setorder(cb, arm, annual_band)
data.table::fwrite(cb, file.path(res_dir, "step2b_posthoc_holder_channel_by_band.csv"))

# Shift-share A3 -> A4 of the no-offer marketplace term per holder (same persons in both arms):
#   n_mkt = sum_j Pbar_j dV_j = Pbar_MKT x v, v = Pbar-weighted dV over MKT alternatives (the marketplace net-price change, utility dollars).
#   Midpoint split: d(P v) = dP x vbar + Pbar x dv (exact).
m3 <- ch[arm == "A3"]; m4 <- ch[arm == "A4"]
stopifnot(identical(paste(m3$src, m3$pid), paste(m4$src, m4$pid)))
pb <- function(x) 0.5 * (x$pmkt_n0 + x$pmkt_n1)
P3 <- pb(m3); P4 <- pb(m4); v3 <- ifelse(P3 > 0, m3$n_mkt / P3, 0); v4 <- ifelse(P4 > 0, m4$n_mkt / P4, 0)
ss <- data.table::data.table(annual_band = m4$annual_band, wtp_w = 0.5 * (m3$wtp_w + m4$wtp_w),
  d_dW = m4$dW_exact - m3$dW_exact, d_noof_mkt = -(m4$n_mkt - m3$n_mkt),
  via_p_mkt = -(P4 - P3) * 0.5 * (v3 + v4), via_net_price = -0.5 * (P3 + P4) * (v4 - v3),
  d_noof_oth = -(m4$n_oth - m3$n_oth), d_with = (m4$w_mkt + m4$w_oth) - (m3$w_mkt + m3$w_oth), d_resid = m4$resid - m3$resid,
  d_own_ptc = (m4$ptc_n1 - m4$ptc_n0) - (m3$ptc_n1 - m3$ptc_n0))
ssb <- function(x) x[, .(holders_m = NA_real_, d_mean_dW = wm(d_dW, wtp_w), d_noof_mkt = wm(d_noof_mkt, wtp_w), via_p_mkt_nooffer = wm(via_p_mkt, wtp_w),
                         via_net_price = wm(via_net_price, wtp_w), d_noof_oth = wm(d_noof_oth, wtp_w), d_with_offer = wm(d_with, wtp_w), d_resid = wm(d_resid, wtp_w),
                         d_own_ptc_change = wm(d_own_ptc, wtp_w))]
sst <- rbind(ss[, ssb(.SD), by = annual_band], ss[, ssb(.SD)][, annual_band := "all"])
sst[, `:=`(holders_m = NULL, share_via_p_mkt = via_p_mkt_nooffer / d_mean_dW, share_via_net_price = via_net_price / d_mean_dW,
           share_other = (d_noof_oth + d_with_offer) / d_mean_dW, share_resid = d_resid / d_mean_dW)]
sst[, pair := "A3->A4"]; data.table::setcolorder(sst, "pair"); data.table::setorder(sst, annual_band)
data.table::fwrite(sst, file.path(res_dir, "step2b_posthoc_holder_shiftshare.csv"))
data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_checks.csv"))

print(pslope); print(cb[, .(arm, annual_band, mean_dW, noof_mkt, with_mkt, resid, p_mkt_nooffer_base, p_mkt_nooffer_eptc, d_own_ptc_nooffer)]); print(sst)
say("DONE step2b post-hoc reads")
