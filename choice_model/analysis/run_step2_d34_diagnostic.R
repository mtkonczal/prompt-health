# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# run_step2_d34_diagnostic.R   (Step 2, Part C)
# 1. Block 1: 2x2+1 D34 ePTC Scorecard (v4 vs v5_notrim vs v5 x s14 vs p4), 60437 perm & S.3385 temp.
# 2. Block 2: Scoped Option 4A 2021 Expected Log Utility Diagnostic (ePTC, offers OFF, v4 & v5 & v5+wealth).
# 3. Block 3: 10-Year p4 Projection Smoke Test (2026-2036, v5 + cm_params("p4"), drift path, permanent ePTC).
# Run from repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_step2_d34_diagnostic.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

scheds <- applicable_pct_schedules()
sched_cl <- scheds$current_law_2026
sched_enh <- scheds$enhanced
out_dir <- file.path(root, "choice_model/output")
res_dir <- file.path(root, "results/step2_v5_p4_2026-12")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
el <- function() proc.time()[["elapsed"]] - t00

v4_path <- file.path(root, "data/processed/base_file/asec2026_persons_v4.rds")
v5_nt_path <- file.path(root, "data/processed/base_file/asec2026_persons_v5_notrim.rds")
v5_path <- file.path(root, "data/processed/base_file/asec2026_persons_v5.rds")
w5_path <- "data/processed/base_file/asec2026_hiu_wealth_v5.rds"

# Unit-level <400% vs 400%+ FPL decomposition of MKT enrollees and PTC dollars (annual FPL).
fpl400_decomp <- function(bc, res, sched_sc) {
  Sb <- bc$S; Fb <- bc$F; be <- bc$base_eval; prm <- bc$prm
  Ss <- res$state$S; Fs <- res$state$F; V0s <- res$state$V0; e <- res$eval
  fac_s <- res$premiums$factors_scen
  dv <- if (is.null(res$offers)) NULL else res$offers$drop_vectors

  mkt_s0 <- rowSums(be$sP[, c("mB", "mS", "mG")]) * Sb$d$wgt / 1e6
  mkt_f0 <- p2_family_groups(Fb, be$fP, be$fk)$esi_priority[, "MKT"]
  mkt_s1 <- rowSums(e$sP[, c("mB", "mS", "mG")]) * Ss$d$wgt / 1e6
  mkt_f1 <- p2_family_groups(Fs, e$fP, e$fk)$esi_priority[, "MKT"]

  ptc_s0 <- ptcf_s_state(Sb, list(sp = be$sp, P = be$sP), 1)
  ptc_f0 <- ptcf_f_state(list(fp = be$fp, P = be$fP, fk = be$fk), Fb$fam, bc$factors_base, 1, bc$sched_base)

  if (is.null(dv)) {
    ptc_s1 <- ptcf_s_state(Ss, list(sp = e$sp, P = e$sP), 1)
    ptc_f1 <- ptcf_f_state(list(fp = e$fp, P = e$fP, fk = e$fk), Fs$fam, fac_s, 1, sched_sc)
  } else {
    ptc_s1 <- ptcf_s_state(Ss, eo_s_eval(Ss, Ss$d, prm, sched_sc, fac_s, FALSE), 1 - dv$ds)
    if (any(dv$ds > 0)) ptc_s1 <- ptc_s1 + ptcf_s_state(Ss, eo_s_eval(Ss, V0s$d0, prm, sched_sc, fac_s, TRUE), dv$ds)
    states <- list(list(f = Fs$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)),
                   list(f = V0s$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                   list(f = V0s$f10, k = "2", w = (1 - dv$d1) * dv$d2),
                   list(f = V0s$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
    ptc_f1 <- numeric(nrow(Fs$fam$hiu))
    for (st in states) {
      if (!any(st$w > 0)) next
      ptc_f1 <- ptc_f1 + ptcf_f_state(eo_f_eval(Fs, st$f, prm, sched_sc, fac_s, st$k), st$f, fac_s, st$w, sched_sc)
    }
  }

  # Base annual FPL classification (matching t7a convention)
  s_lt <- Sb$d$fpl <= 400; f_lt <- Fb$fam$hiu$fpl <= 400
  dMKT_lt400 <- sum((mkt_s1 - mkt_s0)[s_lt]) + sum((mkt_f1 - mkt_f0)[f_lt])
  dMKT_ge400 <- sum((mkt_s1 - mkt_s0)[!s_lt]) + sum((mkt_f1 - mkt_f0)[!f_lt])
  dPTC_lt400 <- (sum((ptc_s1 - ptc_s0)[s_lt]) + sum((ptc_f1 - ptc_f0)[f_lt])) / 1e9
  dPTC_ge400 <- (sum((ptc_s1 - ptc_s0)[!s_lt]) + sum((ptc_f1 - ptc_f0)[!f_lt])) / 1e9
  dPTC_tot <- dPTC_lt400 + dPTC_ge400
  if (!is.null(bc$base_ptc_full)) {
    stopifnot(abs(dPTC_tot - res$ptc$full$change_B) < 1e-5)
  }

  # Base MKT composition by projected FPL (shifter / OEP distribution)
  mkt_tot0 <- sum(mkt_s0) + sum(mkt_f0)
  s_fp <- Sb$d$fpl_proj; f_fp <- Fb$fam$hiu$fpl_proj
  base_mkt_lt150_pct <- 100 * (sum(mkt_s0[s_fp <= 150]) + sum(mkt_f0[f_fp <= 150])) / mkt_tot0
  base_mkt_150_400_pct <- 100 * (sum(mkt_s0[s_fp > 150 & s_fp <= 400]) + sum(mkt_f0[f_fp > 150 & f_fp <= 400])) / mkt_tot0
  base_mkt_gt400_pct <- 100 * (sum(mkt_s0[s_fp > 400]) + sum(mkt_f0[f_fp > 400])) / mkt_tot0

  list(
    base_mkt_m = mkt_tot0, base_mkt_lt150_pct = base_mkt_lt150_pct,
    base_mkt_150_400_pct = base_mkt_150_400_pct, base_mkt_gt400_pct = base_mkt_gt400_pct,
    dMKT_lt400_m = dMKT_lt400, dMKT_ge400_m = dMKT_ge400,
    share_ge400_pct = 100 * dMKT_ge400 / (dMKT_lt400 + dMKT_ge400),
    dPTC_B = dPTC_tot, dPTC_lt400_B = dPTC_lt400, dPTC_ge400_B = dPTC_ge400,
    avg_ptc_ge400_entrant = (dPTC_ge400 * 1e9) / (dMKT_ge400 * 1e6)
  )
}

cov_all_esi <- function(res) {
  x <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  stats::setNames(x$change, x$group)
}

# ---- Block 1: 2x2+1 D34 ePTC Scorecard ----
cat(sprintf("[%6.0fs] === Block 1: D34 ePTC Scorecard ===\n", el()))
arms <- list(
  list(arm = "A1_v4_s14", base_ver = "v4", path = v4_path, preset = "s14"),
  list(arm = "A2_v4_p4", base_ver = "v4", path = v4_path, preset = "p4"),
  list(arm = "A3_v5notrim_p4", base_ver = "v5_notrim", path = v5_nt_path, preset = "p4"),
  list(arm = "A4_v5_p4", base_ver = "v5", path = v5_path, preset = "p4"),
  list(arm = "A5_v5_s14", base_ver = "v5", path = v5_path, preset = "s14")
)

d34_rows <- list()
for (a in arms) {
  t1 <- el()
  prm <- cm_params(c(s14 = "s14", p4 = "p4s14")[[a$preset]])   # D72 pin: the arm label keeps "p4"
  bc <- calibrate_baseline(readRDS(a$path), prm, sched_cl)
  res_p <- score_policy(bc, list(label = paste0(a$arm, "_perm"), sched_scen = sched_enh, offers = list(mode = "perm")), include = c("state", "eval"))
  res_t <- score_policy(bc, list(label = paste0(a$arm, "_temp"), sched_scen = sched_enh, offers = list(mode = "temp")))
  cp <- cov_all_esi(res_p); ct <- cov_all_esi(res_t)
  dec <- fpl400_decomp(bc, res_p, sched_enh)
  mod_pop_m <- (sum(bc$S$d$wgt) + sum(bc$F$fam$mem$wgt)) / 1e6

  d34_rows[[a$arm]] <- data.table::data.table(
    arm = a$arm, base_ver = a$base_ver, preset = a$preset,
    modeled_pop_m = mod_pop_m, R0 = bc$R0, csr_load_base = bc$b0$L,
    base_mkt_m = dec$base_mkt_m, base_mkt_lt150_pct = dec$base_mkt_lt150_pct,
    base_mkt_150_400_pct = dec$base_mkt_150_400_pct, base_mkt_gt400_pct = dec$base_mkt_gt400_pct,
    dUN_perm_m = cp[["UN"]], dESI_perm_m = cp[["ESI"]], dMKT_perm_m = cp[["MKT"]],
    dOFF_perm_m = cp[["OFF"]], dMCD_perm_m = cp[["MCD"]],
    dphi_perm_pct = res_p$premiums$bench_pct, offers_lost_perm_m = res_p$offers$offers_lost_m,
    dMKT_lt400_m = dec$dMKT_lt400_m, dMKT_ge400_m = dec$dMKT_ge400_m, share_ge400_pct = dec$share_ge400_pct,
    dPTC_B = dec$dPTC_B, dPTC_lt400_B = dec$dPTC_lt400_B, dPTC_ge400_B = dec$dPTC_ge400_B,
    avg_ptc_ge400_entrant = dec$avg_ptc_ge400_entrant,
    esi_rev_gain_B = res_p$ledger$esi$revenue_gain_B,
    esi_on_budget_gain_B = if (is.null(res_p$ledger$esi$on_budget_gain_B)) NA_real_ else res_p$ledger$esi$on_budget_gain_B,
    esi_off_budget_gain_B = if (is.null(res_p$ledger$esi$off_budget_gain_B)) NA_real_ else res_p$ledger$esi$off_budget_gain_B,
    net_federal_B = res_p$ledger$net_change_B,
    dUN_temp_m = ct[["UN"]], dESI_temp_m = ct[["ESI"]], dMKT_temp_m = ct[["MKT"]],
    dphi_temp_pct = res_t$premiums$bench_pct, offers_lost_temp_m = res_t$offers$offers_lost_m,
    seconds = el() - t1
  )
  cat(sprintf("[%6.0fs] %s: R0=%.4f, dUN=%.2fM, dESI=%.2fM, dMKT=%.2fM (400+ %.1f%%), dPTC=$%.2fB, net=$%.2fB\n",
              el(), a$arm, bc$R0, cp[["UN"]], cp[["ESI"]], cp[["MKT"]], dec$share_ge400_pct, dec$dPTC_B, res_p$ledger$net_change_B))
}
d34_dt <- data.table::rbindlist(d34_rows)
data.table::fwrite(d34_dt, file.path(out_dir, "step2_d34_scorecard.csv"))
data.table::fwrite(d34_dt, file.path(res_dir, "step2_d34_scorecard.csv"))

# ---- Block 2: Scoped Option 4A 2021 Log Utility Diagnostic (offers OFF) ----
cat(sprintf("[%6.0fs] === Block 2: 2021 Log Utility Diagnostic (offers OFF) ===\n", el()))
u_arms <- list(
  list(arm = "U1_v4_2019_nooff", base_ver = "v4", path = v4_path, prm = cm_params("s14")),
  list(arm = "U2_v4_2021_nooff", base_ver = "v4", path = v4_path, prm = cm_params("s14", utility_form = "2021")),
  list(arm = "U3_v5_2019_nooff", base_ver = "v5", path = v5_path, prm = cm_params("s14")),
  list(arm = "U4_v5_2021_nooff", base_ver = "v5", path = v5_path, prm = cm_params("s14", utility_form = "2021")),
  list(arm = "U5_v5_2021w_nooff", base_ver = "v5", path = v5_path, prm = cm_params("s14", utility_form = "2021", un_wealth = TRUE, wealth_file = w5_path))
)

u_rows <- list()
for (u in u_arms) {
  t1 <- el()
  bc <- calibrate_baseline(readRDS(u$path), u$prm, sched_cl)
  res <- score_policy(bc, list(label = u$arm, sched_scen = sched_enh, offers = list(mode = "none")), include = c("state", "eval"))
  c1 <- cov_all_esi(res)
  dec <- fpl400_decomp(bc, res, sched_enh)
  u_rows[[u$arm]] <- data.table::data.table(
    arm = u$arm, base_ver = u$base_ver, utility_form = u$prm$utility_form, un_wealth = u$prm$un_wealth,
    beta = u$prm$beta, theta = u$prm$un_debt_theta, R0 = bc$R0, csr_load_base = bc$b0$L,
    dUN_m = c1[["UN"]], dESI_m = c1[["ESI"]], dMKT_m = c1[["MKT"]], dOFF_m = c1[["OFF"]], dMCD_m = c1[["MCD"]],
    dphi_pct = res$premiums$bench_pct,
    dMKT_lt400_m = dec$dMKT_lt400_m, dMKT_ge400_m = dec$dMKT_ge400_m, share_ge400_pct = dec$share_ge400_pct,
    dPTC_B = dec$dPTC_B, dPTC_lt400_B = dec$dPTC_lt400_B, dPTC_ge400_B = dec$dPTC_ge400_B,
    avg_ptc_ge400_entrant = dec$avg_ptc_ge400_entrant, seconds = el() - t1
  )
  cat(sprintf("[%6.0fs] %s: R0=%.4f, dUN=%.2fM, dMKT=%.2fM (400+ %.1f%%), dPTC=$%.2fB (400+ $%.0f/head)\n",
              el(), u$arm, bc$R0, c1[["UN"]], c1[["MKT"]], dec$share_ge400_pct, dec$dPTC_B, dec$avg_ptc_ge400_entrant))
}
u_dt <- data.table::rbindlist(u_rows)
data.table::fwrite(u_dt, file.path(out_dir, "step2_u2021_diagnostic.csv"))
data.table::fwrite(u_dt, file.path(res_dir, "step2_u2021_diagnostic.csv"))

# ---- Block 3: 10-Year p4 Projection Smoke Test (2026-2036, v5 + p4, drift path) ----
cat(sprintf("[%6.0fs] === Block 3: 10-Year p4 Projection Smoke Test (2026-2036, v5) ===\n", el()))
p_v5 <- readRDS(v5_path)
prm_p4 <- cm_params("p4s14")
bc_p4 <- calibrate_baseline(p_v5, prm_p4, sched_cl)
ix <- proj_indices(root)
pop <- proj_pop_ratios(root)
hom <- proj_hom_prepare(bc_p4$S, bc_p4$F, prm_p4)
stopifnot(!is.null(hom))

proj_rows <- list()
for (yr in proj_years) {
  t1 <- el()
  ix_y <- ix[year == yr]
  if (yr == 2026L) {
    inp_y <- list(year = yr, ix = ix_y, p = p_v5, prm = prm_p4, sched = list(current_law = sched_cl, enhanced = sched_enh))
    S_y <- bc_p4$S; F_y <- bc_p4$F; plans_y <- bc_p4$plans; fast_ok <- TRUE
    be_y <- bc_p4$base_eval; b0_y <- bc_p4$b0; V0_y <- bc_p4$V0; h_y <- bc_p4$holders
  } else {
    inp_y <- proj_inputs(p_v5, prm_p4, scheds, ix_y, pop)
    b_y <- proj_build(inp_y, bc_p4$S, bc_p4$F, fast = TRUE, hom = hom)
    if (!all(b_y$fast) || !identical(b_y$fast_note, "")) {
      stop("Projection fast path failed at year ", yr, ": ", b_y$fast_note, call. = FALSE)
    }
    S_y <- b_y$S; F_y <- b_y$F; plans_y <- b_y$plans; fast_ok <- all(b_y$fast)
    be_y <- eval_both(S_y, F_y, inp_y$prm, inp_y$sched$current_law, 1)
    b0_y <- silver_components(S_y, F_y, be_y)
    V0_y <- eo_setup(S_y, F_y, inp_y$prm)
    h_y <- eo_holders(inp_y$p, S_y, F_y, inp_y$prm)
  }
  gain_y <- eo_gain_universe(S_y, F_y, inp_y$p, inp_y$prm, plans_y)
  e_y <- eo_scenario(S_y, F_y, inp_y$prm, inp_y$sched$current_law, inp_y$sched$enhanced, be_y$R, inp_y$prm$offer_kappa,
                     V0 = V0_y, h = h_y, base = be_y, phi_base = 1, b0 = b0_y,
                     base_state = list(S = S_y, F = F_y, V0 = V0_y), gain = gain_y)
  ptc0 <- proj_ptc_full(S_y, F_y, inp_y$prm, V0_y, inp_y$sched$current_law, tier_factor(1))
  ptc1 <- proj_ptc_full(gain_y$S, gain_y$F, inp_y$prm, gain_y$V0, inp_y$sched$enhanced, e_y$factors, e_y$dv)
  m0 <- proj_modeled(be_y); m1 <- proj_modeled(e_y)
  dptc_26 <- ptc1$B - ptc0$B
  proj_rows[[as.character(yr)]] <- data.table::data.table(
    year = yr, fast_ok = fast_ok, r = ix_y$r, k = ix_y$k, a = ix_y$a, I = ix_y$I,
    base_R = be_y$R, dUN_m = m1[["UN"]] - m0[["UN"]], dESI_m = m1[["ESI"]] - m0[["ESI"]],
    dMKT_m = m1[["MKT"]] - m0[["MKT"]], dOFF_m = m1[["OFF"]] - m0[["OFF"]],
    dphi_pct = 100 * (e_y$factors[["S"]] - 1), offers_lost_m = e_y$passes[.N, offers_lost_m],
    dPTC_B_2026inc = dptc_26, dPTC_B_nominal = dptc_26 * ix_y$I, seconds = el() - t1
  )
  cat(sprintf("[%6.0fs] year %d: dUN=%.2fM, dESI=%.2fM, dMKT=%.2fM, dphi=%.2f%%, dPTC_26=$%.2fB, dPTC_nom=$%.2fB\n",
              el(), yr, m1[["UN"]] - m0[["UN"]], m1[["ESI"]] - m0[["ESI"]], m1[["MKT"]] - m0[["MKT"]],
              100 * (e_y$factors[["S"]] - 1), dptc_26, dptc_26 * ix_y$I))
}
proj_dt <- data.table::rbindlist(proj_rows)
data.table::fwrite(proj_dt, file.path(out_dir, "step2_p4_proj_2026_2036.csv"))
data.table::fwrite(proj_dt, file.path(res_dir, "step2_p4_proj_2026_2036.csv"))
cat(sprintf("DONE Step 2 diagnostics in %.0f s\n", el()))
