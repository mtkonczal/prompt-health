# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# step2b_posthoc_avail.R   (Step 2b; POST HOC, DESCRIPTIVE. Not pre-registered; requested by the Conductor after step2b_posthoc_reads.R.)
# Availability follow-up. No premium solve: calibrate_baseline() only, for A3, A4, D3, D4.
#   1. Holder residual split (A3, A4): the trapezoid residual of step2b_posthoc_reads.R, for holders whose availability set
#      (with-offer or no-offer state) changes between the current-law base and the ePTC final-pass evaluation vs those whose
#      set does not. The final-pass WTP factors c(B, S, G) are not saved: S is passes$phi_for_wtp (saved, exact) and
#      B = G = phi_std is recovered by a secant on the holders' dW from the printed start value; the script asserts the
#      re-evaluated dW matches the extract within 1e-9 before using it.
#   2. Read 1 availability (A3 -> A4, D3 -> D4): per MKT shifter cell (post-trim arm's cell), the weighted share of observed
#      MKT choosers and of all units whose current-law (base, phi = 1) availability set differs between the two arms, and
#      the share with OFF newly available (OFF blocked in the untrimmed arm, available in the trimmed arm), with the
#      current-law credit going from > 0 to 0. Joined to the shifter excess dDelta - dNetPrem of step2b_posthoc_price_by_cell.csv.
# Outputs (results/step2b_oep_trim_decomp_2026-12/): step2b_posthoc_avail_holder_resid.csv, step2b_posthoc_avail_by_cell.csv,
#   step2b_posthoc_avail_summary.csv, step2b_posthoc_avail_checks.csv, step2b_posthoc_price_units_{by_cell,slopes}.csv
#   (0: family shifter vs net premium on the per-member and the per-HIU basis).
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/step2b_posthoc_avail.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
el <- function() proc.time()[["elapsed"]] - t00
say <- function(...) cat(sprintf("[%6.0fs] ", el()), sprintf(...), "\n", sep = "")

# Helper definitions of step2b_posthoc_reads.R, evaluated from its source (that script executes on source).
rx <- parse(file.path(root, "choice_model/analysis/step2b_posthoc_reads.R"))
want <- c("s_state", "f_state", "expand", "sh_tab", "mkt_s", "mkt_f")
for (e in rx) if (is.call(e) && identical(e[[1]], as.name("<-")) && as.character(e[[2]])[1] %in% want) eval(e, globalenv())
stopifnot(all(vapply(want, exists, logical(1))))

scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_enh <- scheds$enhanced
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/step2b_oep_trim_decomp_2026-12")
bf <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
wm <- function(x, w) if (sum(w) > 0) sum(w * x) / sum(w) else NA_real_
checks <- list()
chk <- function(arm, what, value, pass) { checks[[length(checks) + 1L]] <<- data.table::data.table(arm = arm, check = what, value = value, pass = pass); say("%s %s: %s (%s)", arm, what, format(value), pass) }
stop_out <- function(msg) { data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_avail_checks.csv")); stop(msg, call. = FALSE) }

arms <- list(A3 = list(base = "v5_notrim", ov = list(), phis0 = 0.966754),
             A4 = list(base = "v5", ov = list(), phis0 = 0.970171),
             D3 = list(base = "v5_notrim", ov = list(cells_on_proj_income = FALSE)),
             D4 = list(base = "v5", ov = list(cells_on_proj_income = FALSE)))

# Holder states at one schedule / factor (rows of S$d, V0$d0, F$fam, V0$f01, V0$f10)
holder_states <- function(bc, sched, phi) {
  S <- bc$S; F <- bc$F; V0 <- bc$V0; prm <- bc$prm
  list(sw = s_state(S, S$d, prm, sched, phi, FALSE), sn = s_state(S, V0$d0, prm, sched, phi, TRUE),
       fw = f_state(F, F$fam, prm, sched, phi, character(0)),
       f1n = f_state(F, V0$f01, prm, sched, phi, "1"), f2n = f_state(F, V0$f10, prm, sched, phi, "2"))
}
dW_of <- function(h, b, s) {   # exact dW in extract holder order, from base (b) and scenario (s) holder states
  v <- numeric(nrow(h))
  i <- h$src == "s";  v[i] <- (s$sw$Lb[h$row[i]] - s$sn$Lb[h$row[i]]) - (b$sw$Lb[h$row[i]] - b$sn$Lb[h$row[i]])
  i <- h$src == "f1"; v[i] <- (s$fw$Lb[h$row[i]] - s$f1n$Lb[h$row[i]]) - (b$fw$Lb[h$row[i]] - b$f1n$Lb[h$row[i]])
  i <- h$src == "f2"; v[i] <- (s$fw$Lb[h$row[i]] - s$f2n$Lb[h$row[i]]) - (b$fw$Lb[h$row[i]] - b$f2n$Lb[h$row[i]])
  v
}

base_av <- list(); resid_rows <- list(); hiu_units <- list()
for (id in names(arms)) {
  a <- arms[[id]]; t1 <- el()
  ex <- readRDS(file.path(out_dir, sprintf("step2b_extract_%s.rds", id)))
  prm <- do.call(cm_params, c(list(preset = "p4s14"), a$ov))
  bc <- calibrate_baseline(readRDS(bf(a$base)), prm, sched_cl)
  x1 <- rbind(sh_tab(bc$S$cal, "single", id), sh_tab(bc$F$cal, "family", id)); x0 <- data.table::copy(ex$shifters)
  kx <- c("arm", "unit", "group", "cell"); data.table::setorderv(x1, kx); data.table::setorderv(x0, kx)
  ok <- identical(names(x1), names(x0)) && identical(as.list(x1), as.list(x0))
  chk(id, "shifters_value_identical", as.numeric(ok), ok); if (!ok) stop_out(paste("SHIFTER MISMATCH", id))

  # ---- (0) Units check for Read 1. Family utility is V_HIU - C_HIU (08_family_utility.R:212) plus N_MKT(alt) x delta_MKT[cell]
  # (fm_apply_shifters, 09_family_calibrate.R:129): delta is per MKT member, C per HIU. Read 1 compared delta with C / N_MKT
  # (per member), which is the same basis. Here also the per-HIU basis: cell means over pure-MKT HIU mass of C_HIU and of
  # the HIU's shifter N_MKT x delta. Singles: one member, both bases coincide.
  be <- bc$base_eval; fm3 <- c("mB", "mS", "mG")
  Nm <- bc$F$tc$N[["MKT"]][, fm3]; Wm <- bc$F$tc$W[["MKT"]][, fm3]; fP <- be$fP[, fm3]; fC <- be$fp$C[, fm3]
  wh <- ifelse(Nm > 0, Wm / Nm, 0)                     # HIU weight where the alternative has MKT members
  cf <- bc$F$cal$cells[["MKT"]]; dl_f <- unname(bc$F$cal$delta[["MKT"]][cf])
  hiu_units[[id]] <- data.table::data.table(cell = cf, hmass = rowSums(fP * wh), mmass = rowSums(fP * Wm),
      c_hiu = rowSums(fP * wh * fC), sh_hiu = rowSums(fP * wh * Nm) * dl_f, c_mem = rowSums(fP * wh * ifelse(Nm > 0, fC / pmax(Nm, 1), 0) * Nm))[
    , .(hiu_mass_m = sum(hmass) / 1e6, mem_mass_m = sum(mmass) / 1e6, cl_net_prem_per_hiu = sum(c_hiu) / sum(hmass), shifter_per_hiu = sum(sh_hiu) / sum(hmass),
        mean_n_mkt = sum(mmass) / sum(hmass), cl_net_prem_per_member = sum(c_mem) / sum(mmass)), by = cell][, `:=`(arm = id, delta = bc$F$cal$delta[["MKT"]][cell])]

  # Current-law base availability (phi = 1), units in table order, for read 2
  b <- holder_states(bc, sched_cl, 1)
  base_av[[id]] <- list(
    s = data.table::data.table(pid = bc$S$d$pid, wgt = bc$S$d$wgt, obs_mkt = bc$S$d$obs == "MKT", cell = bc$S$cal$cells[["MKT"]],
                               ptc_cl = b$sw$ptc),
    f = data.table::data.table(hiu_id = bc$F$fam$hiu$hiu_id, W_all = rowSums(bc$F$tc$W[["MKT"]] * 0) + c(rowsum(bc$F$fam$mem$wgt, bc$F$fam$mem$h, reorder = TRUE)),
                               W_obs_mkt = c(rowsum(bc$F$fam$mem$wgt * (bc$F$fam$mem$obs_type == "MKT"), bc$F$fam$mem$h, reorder = TRUE)),
                               cell = bc$F$cal$cells[["MKT"]], ptc_cl = b$fw$ptc),
    sA = b$sw$A, fA = b$fw$A)

  if (!is.null(a$phis0)) {
    # ---- Read 1: recover B = G factor, assert dW, residual split by availability change ----
    h <- ex$holders; S_fac <- ex$passes[.N]$phi_for_wtp
    gap <- function(ps) { s <- holder_states(bc, sched_enh, c(B = ps, S = S_fac, G = ps)); list(s = s, g = sum(h$wtp_w * (dW_of(h, b, s) - h$dW)) / sum(h$wtp_w)) }
    p0 <- a$phis0; r0 <- gap(p0); p1 <- p0 + 1e-6; r1 <- gap(p1)
    for (it in 1:6) {
      if (abs(r1$g) < 1e-12 || r1$g == r0$g) break
      p2 <- p1 - r1$g * (p1 - p0) / (r1$g - r0$g); p0 <- p1; r0 <- r1; p1 <- p2; r1 <- gap(p1)
    }
    s <- r1$s; dW <- dW_of(h, b, s); dmax <- max(abs(dW - h$dW))
    say("%s recovered B=G factor %.12f (S %.12f), %d secant steps", id, p1, S_fac, it)
    chk(id, "dW_max_abs_diff", dmax, dmax < 1e-9); if (!(dmax < 1e-9)) stop_out(paste("dW REPRODUCTION FAILURE", id))

    rows <- list()
    for (sv in c("s", "f1", "f2")) {
      i <- which(h$src == sv); r <- h$row[i]; if (!length(i)) next
      if (sv == "s") { w0 <- b$sw; w1 <- s$sw; n0 <- b$sn; n1 <- s$sn; mk <- mkt_s } else {
        w0 <- b$fw; w1 <- s$fw; n0 <- if (sv == "f1") b$f1n else b$f2n; n1 <- if (sv == "f1") s$f1n else s$f2n; mk <- mkt_f }
      ew <- expand(w0, w1, r, mk); en <- expand(n0, n1, r, mk)
      chg_w <- rowSums(w0$A[r, , drop = FALSE] != w1$A[r, , drop = FALSE]) > 0; chg_n <- rowSums(n0$A[r, , drop = FALSE] != n1$A[r, , drop = FALSE]) > 0
      offc <- intersect(c("oB", "oS", "oG"), colnames(w0$A))
      off_lost <- rowSums(n0$A[r, offc, drop = FALSE] & !n1$A[r, offc, drop = FALSE]) > 0 | rowSums(w0$A[r, offc, drop = FALSE] & !w1$A[r, offc, drop = FALSE]) > 0
      rows[[sv]] <- data.table::data.table(k = i, exact = ew$exact - en$exact, approx = ew$mkt + ew$oth - en$mkt - en$oth, avail_change = chg_w | chg_n, off_lost_eptc = off_lost)
    }
    rr <- data.table::rbindlist(rows)[order(k)]
    stopifnot(max(abs(rr$exact - h$dW)) < 1e-9)
    rr[, `:=`(resid = exact - approx, wtp_w = h$wtp_w, wgt = h$wgt, annual_band = h$annual_band, src = h$src)]
    tab <- function(x) x[, .(holders_m = sum(wgt) / 1e6, wtp_w_share = NA_real_, mean_dW = wm(exact, wtp_w), mean_resid = wm(resid, wtp_w),
                             resid_contrib = sum(wtp_w * resid))]
    tot <- rr[, .(W = sum(wtp_w)), by = annual_band]; totall <- sum(rr$wtp_w)
    g1 <- rbind(rr[, tab(.SD), by = .(annual_band, avail_change)], rr[, tab(.SD), by = .(avail_change)][, annual_band := "all"])
    g1 <- merge(g1, rbind(tot, data.table::data.table(annual_band = "all", W = totall)), by = "annual_band")
    g1[, `:=`(wtp_w_share = NULL, resid_contrib_per_holder = resid_contrib / W, W = NULL, resid_contrib = NULL)]   # contribution to the band's mean residual
    g2 <- rr[, .(holders_m = sum(wgt) / 1e6, mean_resid = wm(resid, wtp_w), resid_contrib_per_holder = sum(wtp_w * resid) / totall), by = .(off_lost_eptc)][, annual_band := "all"]
    resid_rows[[id]] <- rbind(g1[, split := "any_avail_change"][, flag := avail_change][, avail_change := NULL],
                              g2[, split := "off_blocked_under_eptc"][, flag := off_lost_eptc][, off_lost_eptc := NULL], fill = TRUE)[, arm := id]
  }
  say("%s done [%.0fs]", id, el() - t1)
  rm(bc, b); gc()
}
resid_tab <- data.table::rbindlist(resid_rows, fill = TRUE)
data.table::setcolorder(resid_tab, c("arm", "split", "annual_band", "flag"))
data.table::setorder(resid_tab, arm, split, annual_band, flag)
data.table::fwrite(resid_tab, file.path(res_dir, "step2b_posthoc_avail_holder_resid.csv"))

# ---- (0) Read 1 on both bases (families) ----
hu <- data.table::rbindlist(hiu_units)
pu <- data.table::rbindlist(lapply(list(c("A3", "A4"), c("D3", "D4")), function(pp) {
  x <- merge(hu[arm == pp[1]], hu[arm == pp[2]], by = "cell", suffixes = c("_0", "_1"))
  x[, .(pair = paste(pp, collapse = "->"), cell, hiu_mass_m_1, mem_mass_m_1, mean_n_mkt_0, mean_n_mkt_1,
        d_delta_per_member = delta_1 - delta_0, d_prem_per_member = cl_net_prem_per_member_1 - cl_net_prem_per_member_0,
        d_shifter_per_hiu = shifter_per_hiu_1 - shifter_per_hiu_0, d_prem_per_hiu = cl_net_prem_per_hiu_1 - cl_net_prem_per_hiu_0)]
}))
ufit <- function(x, yv, xv, wv) {
  y <- x[[yv]]; z <- x[[xv]]; w <- x[[wv]]; k <- is.finite(y) & is.finite(z) & w > 0
  f <- stats::lm(y[k] ~ z[k], weights = w[k])
  data.table::data.table(n_cells = sum(k), wmean_d_shifter = wm(y[k], w[k]), wmean_d_prem = wm(z[k], w[k]), offset_share = wm(z[k], w[k]) / wm(y[k], w[k]),
                         slope = unname(coef(f)[2]), intercept = unname(coef(f)[1]), r2_w = summary(f)$r.squared)
}
pslope_u <- rbind(pu[, ufit(.SD, "d_delta_per_member", "d_prem_per_member", "mem_mass_m_1"), by = pair][, basis := "family_per_member"],
                  pu[, ufit(.SD, "d_shifter_per_hiu", "d_prem_per_hiu", "hiu_mass_m_1"), by = pair][, basis := "family_per_hiu"])
data.table::fwrite(pu, file.path(res_dir, "step2b_posthoc_price_units_by_cell.csv"))
data.table::fwrite(pslope_u, file.path(res_dir, "step2b_posthoc_price_units_slopes.csv"))
print(pslope_u)

# ---- Read 2: availability change between arms, per MKT cell of the trimmed arm ----
offc <- c("oB", "oS", "oG")
pair_tab <- function(a0, a1) {
  s0 <- base_av[[a0]]$s; s1 <- base_av[[a1]]$s; stopifnot(identical(s0$pid, s1$pid))
  f0 <- base_av[[a0]]$f; f1 <- base_av[[a1]]$f; stopifnot(identical(f0$hiu_id, f1$hiu_id))
  A0 <- base_av[[a0]]$sA; A1 <- base_av[[a1]]$sA; B0 <- base_av[[a0]]$fA; B1 <- base_av[[a1]]$fA
  su <- data.table::data.table(unit = "single", cell = s1$cell, w_all = s1$wgt, w_obs = s1$wgt * s1$obs_mkt,
    chg = rowSums(A0 != A1) > 0, off_new = rowSums(!A0[, offc, drop = FALSE] & A1[, offc, drop = FALSE]) > 0,
    off_gone = rowSums(A0[, offc, drop = FALSE] & !A1[, offc, drop = FALSE]) > 0, ptc_lost = s0$ptc_cl > 0 & s1$ptc_cl == 0)
  fu <- data.table::data.table(unit = "family", cell = f1$cell, w_all = f1$W_all, w_obs = f1$W_obs_mkt,
    chg = rowSums(B0 != B1) > 0, off_new = rowSums(!B0[, offc, drop = FALSE] & B1[, offc, drop = FALSE]) > 0,
    off_gone = rowSums(B0[, offc, drop = FALSE] & !B1[, offc, drop = FALSE]) > 0, ptc_lost = f0$ptc_cl > 0 & f1$ptc_cl == 0)
  u <- rbind(su, fu)
  cel <- function(x) x[, .(obs_mkt_m = sum(w_obs) / 1e6, all_m = sum(w_all) / 1e6,
    sh_obs_avail_change = wm(chg, w_obs), sh_obs_off_new = wm(off_new, w_obs), sh_obs_off_new_ptc_lost = wm(off_new & ptc_lost, w_obs), sh_obs_off_gone = wm(off_gone, w_obs),
    sh_all_avail_change = wm(chg, w_all), sh_all_off_new = wm(off_new, w_all), sh_all_off_new_ptc_lost = wm(off_new & ptc_lost, w_all))]
  rbind(u[, cel(.SD), by = .(unit, cell)], u[, cel(.SD), by = .(unit)][, cell := "ALL"], u[, cel(.SD)][, `:=`(unit = "pooled", cell = "ALL")], fill = TRUE)[, pair := paste0(a0, "->", a1)]
}
av <- rbind(pair_tab("A3", "A4"), pair_tab("D3", "D4"))
pc <- data.table::fread(file.path(res_dir, "step2b_posthoc_price_by_cell.csv"))
pc[, excess := d_delta - d_cl_net_prem]
avc <- merge(av, pc[, .(pair, unit, cell, target_m_1, d_delta, d_cl_net_prem, excess)], by = c("pair", "unit", "cell"), all.x = TRUE)
data.table::setcolorder(avc, c("pair", "unit", "cell")); data.table::setorder(avc, pair, unit, cell)
data.table::fwrite(avc, file.path(res_dir, "step2b_posthoc_avail_by_cell.csv"))

# Summary: does the shifter excess line up with OFF re-entry across cells? Weighted fit of excess on the observed-MKT OFF-new share.
fitrow <- function(x, lab) {
  x <- x[cell != "ALL" & is.finite(excess) & is.finite(sh_obs_off_new) & target_m_1 > 0]
  f <- if (nrow(x) >= 3 && stats::var(x$sh_obs_off_new) > 0) stats::lm(excess ~ sh_obs_off_new, data = x, weights = target_m_1) else NULL
  data.table::data.table(group = lab, n_cells = nrow(x), wmean_excess = wm(x$excess, x$target_m_1), wmean_sh_obs_off_new = wm(x$sh_obs_off_new, x$target_m_1),
    wmean_sh_obs_avail_change = wm(x$sh_obs_avail_change, x$target_m_1), wcor = if (nrow(x) >= 3) stats::cov.wt(cbind(x$excess, x$sh_obs_off_new), wt = x$target_m_1, cor = TRUE)$cor[1, 2] else NA_real_,
    slope = if (is.null(f)) NA_real_ else unname(coef(f)[2]), intercept = if (is.null(f)) NA_real_ else unname(coef(f)[1]), r2_w = if (is.null(f)) NA_real_ else summary(f)$r.squared)
}
summ <- rbind(avc[, fitrow(.SD, "by_unit"), by = .(pair, unit)], avc[unit != "pooled", fitrow(.SD, "pooled"), by = .(pair)][, unit := "pooled"], fill = TRUE)
data.table::fwrite(summ, file.path(res_dir, "step2b_posthoc_avail_summary.csv"))
data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_avail_checks.csv"))

print(resid_tab); print(avc[cell == "ALL"]); print(summ)
say("DONE step2b post-hoc availability")
