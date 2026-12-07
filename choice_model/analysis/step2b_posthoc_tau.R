# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# step2b_posthoc_tau.R   (Step 2b; POST HOC, DESCRIPTIVE. Not pre-registered; requested by the Conductor after the end-of-cycle
# review, neon_kappa_review.md section 4 item 1.) No policy solve: calibrate_baseline() only, for A3, A4, A4p, D3, D4.
# Hypothesis under test: the OEP trim moves enrollees out of the S94 CSR band, so holding tier_share_target pushes the
# national tier offsets tau[B], tau[G] (tau[S] = 0: 05_calibrate.R:99, 09_family_calibrate.R:324) down; the MKT delta
# rises partly to offset tau; in families delta multiplies N_MKT (09:134) while tau enters once per HIU (09:140), so
# larger families net a windfall.
# Reads:
#   1. cal$tau, singles and families, per arm                                   -> step2b_posthoc_tau_tau.csv
#   2. per MKT and OFF cell, change in delta vs change in (delta + tau[t]) per tier alternative, singles (per member) and
#      families per member (delta + tau[t] / Nbar) and per HIU at mean N (Nbar x delta + tau[t]); Nbar = base P-weighted
#      mean member count of the group in the cell's pure-tier alternatives                 -> step2b_posthoc_tau_cells.csv
#   3. which alternatives carry a tier (so receive tau)                          -> step2b_posthoc_tau_alts.csv
#   4. holder dW change A3 -> A4 and A3 -> A4p (saved extracts) by single / family and by N_MKT of the mS alternative
#      (the no-offer marketplace alternative; mS does not use the offer, so its member count is the same with or without it)
#                                                                                -> step2b_posthoc_tau_holder_dW.csv
#   5. Read 1 weighting: net premium per MKT member by cell weighted by base predicted P(MKT) over all units (as in
#      step2b_posthoc_reads.R) vs over observed MKT choosers only (conditional on MKT)       -> step2b_posthoc_tau_read1_weighting.csv
# Check: recalibrated shifters value-identical to the saved extracts (sorted; identical(names) + identical(as.list)).
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/step2b_posthoc_tau.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
el <- function() proc.time()[["elapsed"]] - t00
say <- function(...) cat(sprintf("[%6.0fs] ", el()), sprintf(...), "\n", sep = "")
rx <- parse(file.path(root, "choice_model/analysis/step2b_posthoc_reads.R"))
for (e in rx) if (is.call(e) && identical(e[[1]], as.name("<-")) && as.character(e[[2]])[1] %in% "sh_tab") eval(e, globalenv())

scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/step2b_oep_trim_decomp_2026-12")
bf <- function(x) file.path(root, "data/processed/base_file", sprintf("asec2026_persons_%s.rds", x))
wm <- function(x, w) if (sum(w) > 0) sum(w * x) / sum(w) else NA_real_
checks <- list()
arms <- list(A3 = list(base = "v5_notrim", ov = list()), A4 = list(base = "v5", ov = list()), A4p = list(base = "v5_trim150250", ov = list()),
             D3 = list(base = "v5_notrim", ov = list(cells_on_proj_income = FALSE)), D4 = list(base = "v5", ov = list(cells_on_proj_income = FALSE)))
tiers <- c("B", "S", "G")
grp_alts <- list(MKT = c(B = "mB", S = "mS", G = "mG"), OFF = c(B = "oB", S = "oS", G = "oG"))

tau_rows <- list(); cell_rows <- list(); r1_rows <- list(); nmkt <- NULL
for (id in names(arms)) {
  a <- arms[[id]]; t1 <- el()
  ex <- readRDS(file.path(out_dir, sprintf("step2b_extract_%s.rds", id)))
  prm <- do.call(cm_params, c(list(preset = "p4s14"), a$ov))
  bc <- calibrate_baseline(readRDS(bf(a$base)), prm, sched_cl)
  x1 <- rbind(sh_tab(bc$S$cal, "single", id), sh_tab(bc$F$cal, "family", id)); x0 <- data.table::copy(ex$shifters)
  kx <- c("arm", "unit", "group", "cell"); data.table::setorderv(x1, kx); data.table::setorderv(x0, kx)
  ok <- identical(names(x1), names(x0)) && identical(as.list(x1), as.list(x0))
  cat("  all.equal(shifters, check.attributes = FALSE): ", paste(all.equal(x1, x0, check.attributes = FALSE), collapse = "; "), "\n", sep = "")
  checks[[id]] <- data.table::data.table(arm = id, check = "shifters_value_identical", pass = ok); say("%s shifters value-identical: %s", id, ok)
  if (!ok) { data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_tau_checks.csv")); stop("SHIFTER MISMATCH ", id, call. = FALSE) }

  tS <- bc$S$cal$tau; tF <- bc$F$cal$tau
  tau_rows[[id]] <- data.table::data.table(arm = id, unit = c("single", "family"), tau_B = c(tS[["B"]], tF[["B"]]), tau_S = c(tS[["S"]], tF[["S"]]), tau_G = c(tS[["G"]], tF[["G"]]))
  say("%s tau singles B %.1f S %.1f G %.1f | families B %.1f S %.1f G %.1f", id, tS[["B"]], tS[["S"]], tS[["G"]], tF[["B"]], tF[["S"]], tF[["G"]])

  be <- bc$base_eval; Sd <- bc$S$d; hu <- bc$F$fam$hiu
  for (g in names(grp_alts)) {
    al <- grp_alts[[g]]
    # singles: one member; base predicted mass in the group's tier alternatives
    cs <- bc$S$cal$cells[[g]]; ms <- Sd$wgt * rowSums(be$sP[, al])
    s_c <- data.table::data.table(cell = cs, m = ms)[, .(mass_m = sum(m) / 1e6, nbar = 1), by = cell][, unit := "single"]
    # families: member count of type g in the tier alternatives, HIU weight = W / N
    N <- bc$F$tc$N[[g]][, al]; W <- bc$F$tc$W[[g]][, al]; P <- be$fP[, al]; wh <- ifelse(N > 0, W / N, 0)
    cf <- bc$F$cal$cells[[g]]
    f_c <- data.table::data.table(cell = cf, hm = rowSums(P * wh), mm = rowSums(P * W))[, .(mass_m = sum(mm) / 1e6, nbar = sum(mm) / sum(hm)), by = cell][, unit := "family"]
    cc <- rbind(s_c, f_c)
    cc[, `:=`(arm = id, group = g)]
    cc[unit == "single", delta := bc$S$cal$delta[[g]][cell]]; cc[unit == "family", delta := bc$F$cal$delta[[g]][cell]]
    for (t in tiers) {
      tv_s <- tS[[t]]; tv_f <- tF[[t]]
      cc[, (paste0("tau_", t)) := ifelse(unit == "single", tv_s, tv_f)]
    }
    cell_rows[[paste(id, g)]] <- cc
  }

  # Read 1 weighting (MKT, per member): base predicted P(MKT) over all units vs observed MKT choosers (conditional on MKT)
  fm3 <- grp_alts$MKT
  sP <- be$sP[, fm3]; sC <- be$sp$C[, fm3]; csM <- bc$S$cal$cells[["MKT"]]
  pc <- rowSums(sP * sC) / pmax(rowSums(sP), 1e-300)          # conditional on choosing MKT
  s1 <- data.table::data.table(cell = csM, w_p = Sd$wgt * rowSums(sP), w_o = Sd$wgt * (Sd$obs == "MKT"), c = pc)[
    , .(prem_pmkt_weighted = wm(c, w_p), prem_obs_mkt = wm(c, w_o), pmkt_mass_m = sum(w_p) / 1e6, obs_mkt_m = sum(w_o) / 1e6), by = cell][, unit := "single"]
  N <- bc$F$tc$N[["MKT"]][, fm3]; W <- bc$F$tc$W[["MKT"]][, fm3]; P <- be$fP[, fm3]; C <- be$fp$C[, fm3]
  per_mem <- ifelse(N > 0, C / N, 0)
  pcf <- rowSums(P * W * per_mem) / pmax(rowSums(P * W), 1e-300)     # per MKT member, conditional on a pure-MKT choice
  Wobs <- c(rowsum(bc$F$fam$mem$wgt * (bc$F$fam$mem$obs_type == "MKT"), bc$F$fam$mem$h, reorder = TRUE))
  f1 <- data.table::data.table(cell = bc$F$cal$cells[["MKT"]], w_p = rowSums(P * W), w_o = Wobs, c = pcf)[   # w_o: members whose observed type is MKT
    , .(prem_pmkt_weighted = wm(c, w_p), prem_obs_mkt = wm(c, w_o), pmkt_mass_m = sum(w_p) / 1e6, obs_mkt_m = sum(w_o) / 1e6), by = cell][, unit := "family"]
  r1_rows[[id]] <- rbind(s1, f1)[, arm := id]

  if (id == "A3") nmkt <- data.table::data.table(row = seq_len(nrow(hu)), n_mkt_mS = bc$F$tc$N[["MKT"]][, "mS"])
  say("%s done [%.0fs]", id, el() - t1)
  rm(bc, be); gc()
}

# ---- 1. tau ----
tau <- data.table::rbindlist(tau_rows)
data.table::fwrite(tau, file.path(res_dir, "step2b_posthoc_tau_tau.csv"))

# ---- 3. alternatives that carry a tier (receive tau) ----
alts <- rbind(data.table::data.table(unit = "single", alt = names(cm_tier), tier = unname(cm_tier), group = unname(cm_group[names(cm_tier)])),
              data.table::data.table(unit = "family", alt = names(fm_tier), tier = unname(fm_tier), group = NA_character_))
data.table::fwrite(alts[!is.na(tier)], file.path(res_dir, "step2b_posthoc_tau_alts.csv"))

# ---- 2. per cell: delta change vs (delta + tau) change ----
cl <- data.table::rbindlist(cell_rows)
pairs <- list(c("A3", "A4"), c("A3", "A4p"), c("D3", "D4"))
cells <- data.table::rbindlist(lapply(pairs, function(pp) {
  x <- merge(cl[arm == pp[1]], cl[arm == pp[2]], by = c("unit", "group", "cell"), suffixes = c("_0", "_1"))
  x[, pair := paste(pp, collapse = "->")]
  x[, d_delta := delta_1 - delta_0]
  for (t in tiers) {
    t0 <- x[[paste0("tau_", t, "_0")]]; t1 <- x[[paste0("tau_", t, "_1")]]
    x[, (paste0("d_member_", t)) := (delta_1 + t1 / nbar_1) - (delta_0 + t0 / nbar_0)]        # per member (singles: nbar = 1)
    x[, (paste0("d_hiu_", t)) := (nbar_1 * delta_1 + t1) - (nbar_0 * delta_0 + t0)]          # per HIU at mean N (singles: = per member)
  }
  x[, .(pair, unit, group, cell, mass_m_0, mass_m_1, nbar_0, nbar_1, delta_0, delta_1, d_delta,
        d_member_B, d_member_S, d_member_G, d_hiu_B, d_hiu_S, d_hiu_G)]
}))
data.table::setorder(cells, pair, group, unit, cell)
data.table::fwrite(cells, file.path(res_dir, "step2b_posthoc_tau_cells.csv"))
csum <- cells[, .(n_cells = .N, mass_m_1 = sum(mass_m_1), wmean_nbar_1 = wm(nbar_1, mass_m_1), d_delta = wm(d_delta, mass_m_1),
                  d_member_B = wm(d_member_B, mass_m_1), d_member_S = wm(d_member_S, mass_m_1), d_member_G = wm(d_member_G, mass_m_1),
                  d_hiu_S = wm(d_hiu_S, mass_m_1), d_hiu_B = wm(d_hiu_B, mass_m_1), d_hiu_G = wm(d_hiu_G, mass_m_1)), by = .(pair, group, unit)]
data.table::fwrite(csum, file.path(res_dir, "step2b_posthoc_tau_cells_summary.csv"))

# ---- 4. holder dW by single / family and N_MKT of mS ----
ld <- function(id) readRDS(file.path(out_dir, sprintf("step2b_extract_%s.rds", id)))$holders
h0 <- ld("A3")
hw <- data.table::rbindlist(lapply(c("A4", "A4p"), function(id) {
  h1 <- ld(id); stopifnot(identical(paste(h0$src, h0$pid), paste(h1$src, h1$pid)))
  x <- data.table::data.table(pair = paste0("A3->", id), src = h0$src, row = h0$row, wtp_w = h0$wtp_w, wgt = h0$wgt, annual_band = h0$annual_band, dW_0 = h0$dW, dW_1 = h1$dW)
  x[, n_mkt := data.table::fifelse(src == "s", 1, nmkt$n_mkt_mS[match(row, nmkt$row)])]
  x[, unit := data.table::fifelse(src == "s", "single", "family")]
  x[, n_bucket := data.table::fcase(n_mkt == 0, "0", n_mkt == 1, "1", n_mkt == 2, "2", n_mkt == 3, "3", default = "4+")]
  x
}))
hagg <- function(x) x[, .(holders_m = sum(wgt) / 1e6, mean_dW_A3 = wm(dW_0, wtp_w), mean_dW_arm = wm(dW_1, wtp_w), d_mean_dW = wm(dW_1 - dW_0, wtp_w),
                          pct_change = 100 * (wm(dW_1, wtp_w) / wm(dW_0, wtp_w) - 1))]
hd <- rbind(hw[, hagg(.SD), by = .(pair, unit, n_bucket)], hw[, hagg(.SD), by = .(pair, unit)][, n_bucket := "all"],
            hw[annual_band == "d_gt400", hagg(.SD), by = .(pair, unit, n_bucket)][, n_bucket := paste0(n_bucket, "|gt400")], fill = TRUE)
data.table::setorder(hd, pair, unit, n_bucket)
data.table::fwrite(hd, file.path(res_dir, "step2b_posthoc_tau_holder_dW.csv"))

# ---- 5. Read 1 weighting ----
r1 <- data.table::rbindlist(r1_rows)
data.table::fwrite(r1, file.path(res_dir, "step2b_posthoc_tau_read1_weighting.csv"))
r1s <- rbindlist(lapply(pairs, function(pp) {
  x <- merge(r1[arm == pp[1]], r1[arm == pp[2]], by = c("unit", "cell"), suffixes = c("_0", "_1"))
  x[, .(pair = paste(pp, collapse = "->"), d_prem_pmkt_weighted = wm(prem_pmkt_weighted_1 - prem_pmkt_weighted_0, pmkt_mass_m_1),
        d_prem_obs_mkt = wm(prem_obs_mkt_1 - prem_obs_mkt_0, obs_mkt_m_1)), by = unit]
}))
data.table::fwrite(data.table::rbindlist(checks), file.path(res_dir, "step2b_posthoc_tau_checks.csv"))

print(tau); print(csum); print(hd[n_bucket %in% c("all", "0", "1", "2", "3", "4+")]); print(r1s)
say("DONE step2b post-hoc tau")
