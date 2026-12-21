#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_sensitivities.R
# Phase 3 Preregistered Sensitivities:
#   1. Persistence sensitivities on eptc_perm & eptc_temp (Abraham Ex 1 r_est
#      + CI 0.901/0.917, synthetic Ex 2 both 25-99 bounds, Vistnes <=50 strict &
#      paired both 25-99 bounds, BDS constant-mass replacement).
#   2. Unmatched COW 6/7 self-employed freeze arms (all, inc, uninc).
#   3. MEPS-IC I.B.2 P0 sensitivity arm: old-kappa decomposition + AFG kappa
#      re-solve (< 1e-4) + scored drop (eptc_perm) & offer-gain (pl119_wr_rd).
#   4. Large-firm 1,000+ bracket: AFG 500+ 95% CI (-0.215212, -0.030188) jointly
#      re-solved + kappa_1000p = 0 stress arm (displaying broken AFG residual).
# Incremental/resumable: upserts every completed arm to results/validation_v2/v035/.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R", "tier1_v025.R", "tier1_v03.R")) {
  source(file.path(root, "choice_model/validation_v2", f))
}

args <- commandArgs(trailingOnly = TRUE)
part_arg <- grep("^--part=", args, value = TRUE)
parts <- if (length(part_arg)) strsplit(sub("^--part=", "", part_arg[1]), ",", fixed = TRUE)[[1]] else c("emp", "persist")

out_dir <- file.path(root, "results/validation_v2/v035")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
psens_csv <- file.path(out_dir, "persistence_sensitivities_v035.csv")
esens_csv <- file.path(out_dir, "employer_sensitivities_v035.csv")
kfit_csv  <- file.path(out_dir, "afg_kappa_refits_v035.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "arm", "note", "regime"), names(dt))))
    for (k in key_cols) if (k %in% names(old) && is.character(dt[[k]])) old[, (k) := as.character(get(k))]
    keep <- rep(TRUE, nrow(old))
    for (i in seq_len(nrow(dt))) {
      m <- rep(TRUE, nrow(old))
      for (k in key_cols) m <- m & (old[[k]] == dt[[k]][i])
      keep <- keep & !m
    }
    out <- rbindlist(list(old[keep], dt), fill = TRUE)
  } else {
    out <- dt
  }
  fwrite(out, path)
}

extract_row <- function(res, policy_id, arm, regime, elapsed_s, note = "") {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  get_c <- function(g) { v <- cov[group == g, change]; if (length(v) == 1L) as.numeric(v) else 0 }
  cy <- res$ledger$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  hd <- if (!is.null(res$eval)) res$eval$holders else res$offers$holders
  off_1000p <- if (!is.null(hd) && "firm_size" %in% names(hd)) sum(hd[firm_size == "s1000p", wgt * d]) / 1e6 else NA_real_
  data.table(
    policy_id = policy_id, arm = arm, regime = regime,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
    offers_lost_m = as.numeric(res$offers$offers_lost_m),
    offers_lost_1000p_m = off_1000p,
    offers_gained_m = if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0,
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_gross_b = get_cy("^PTC gross"),
    mcd_fed_b = as.numeric(res$ledger$medicaid$change_B),
    esi_excl_b = -as.numeric(res$ledger$esi$revenue_gain_B),
    bhp_1332_b = sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy"),
    net_fed_b = get_cy("^Net federal cost"),
    cov_cons_m = sum(cov$change),
    ledger_residual_b = get_cy("^Net federal cost") - (get_cy("^PTC gross") + as.numeric(res$ledger$medicaid$change_B) -
                        as.numeric(res$ledger$esi$revenue_gain_B) + sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy") +
                        sum_cy("^Public plan backstop|^Public plan start-up outlay")),
    elapsed_s = round(elapsed_s, 1),
    note = note
  )
}

sch <- applicable_pct_schedules()
prm_base <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"),
                                  offer_nonworker_freeze = TRUE,
                                  offer_unmatched_priv_impute = "dw_and_p0",
                                  ledger_esi_budget_split = TRUE,
                                  ledger_oasdi_cap_prorate = TRUE,
                                  ledger_holder2_mtr = FALSE,
                                  offer_outer_tol = 1e-8)
bf <- cm_base_file(root, prm_base$base_file)
p_master <- readRDS(bf)

cat("[P3-SENS] Calibrating v0.3.5 baseline...\n")
t_cal <- proc.time()[["elapsed"]]
bc0 <- calibrate_baseline(copy(p_master), prm_base, sch$current_law_2026)
bc0$p_file <- bf
cat(sprintf("[P3-SENS] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t_cal, bc0$R0))

bc_with <- function(...) {
  ov <- list(...)
  bc <- bc0; bc$prm <- bc0$prm
  for (k in names(ov)) bc$prm[[k]] <- ov[[k]]
  bc
}

# ---- 1. Unmatched COW 6/7 self-employed freeze sensitivities (fast: 3 runs on eptc_perm) ----
done_esens <- if (file.exists(esens_csv)) fread(esens_csv) else data.table(policy_id = character(), arm = character(), regime = character())
if ("emp" %in% parts) {
cat("\n[P3-SENS-1] Running unmatched COW 6/7 self-employed freeze arms on eptc_perm (r=0 converged)...\n")
for (m in c("all", "inc", "uninc")) {
  anm <- paste0("cow67_freeze_", m)
  if (nrow(done_esens[policy_id == "eptc_perm" & arm == anm & regime == "r0_conv"]) > 0L) {
    cat(sprintf("  [skip] already saved %s\n", anm)); next
  }
  t0 <- proc.time()[["elapsed"]]
  bc_m <- bc_with(offer_selfemp_freeze = m)
  res <- score_policy(bc_m, list(label = paste0("eptc_perm cow67_", m), sched_scen = sch$enhanced, offers = list(mode = "perm")), include = "eval")
  el <- proc.time()[["elapsed"]] - t0
  row <- extract_row(res, "eptc_perm", anm, "r0_conv", el,
                     note = sprintf("offer_selfemp_freeze=%s (unmatched only)", m))
  stopifnot(abs(row$cov_cons_m) < 1e-11, abs(row$ledger_residual_b) < 1e-9)
  upsert_csv(row, esens_csv, c("policy_id", "arm", "regime"))
  cat(sprintf("  -> cow67_%s: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM net=$%+.2fB (%.1fs)\n",
              m, row$d_insured_m, row$d_esi_m, row$offers_lost_m, row$net_fed_b, el))
}

# ---- 2. AFG kappa re-solves: I.B.2 P0 + AFG 500+ 95% CI + kappa_1000p=0 ----
cat("\n[P3-SENS-2] Running AFG kappa re-solves (I.B.2 & AFG 500+ 95% CI)...\n")
spec_all <- fread(file.path(root, "choice_model/validation_v2/tier1_target_spec.csv"))
offer_spec_base <- spec_all[moment %in% c("offer_0_49", "offer_50_499", "offer_500_plus")]
crosswalk <- tier1_offer_crosswalk(file.path(root, "data/raw/susb_2022_2026-12-09/enterprise_sizes.txt"))
firms_ia2 <- readRDS(file.path(root, "data/processed/base_file/synthetic_firms_M_v6.rds"))
firms_ib2 <- readRDS(file.path(root, "data/processed/base_file/synthetic_firms_M_v6_ib2.rds"))
k_v03 <- c(prm_base$offer_kappa_size[["lt25"]], prm_base$offer_kappa_size[["s100_999"]], prm_base$offer_kappa_size[["s1000p"]])

# Precompute holders signals once for I.A.2 and I.B.2
hsig_ia2 <- tier1_v03_holders_signal(p_master, bc0$S, bc0$F, prm_base, sch$current_law_2026, firms_ia2)
hsig_ib2 <- tier1_v03_holders_signal(p_master, bc0$S, bc0$F, prm_base, sch$current_law_2026, firms_ib2)

fit_kappa_from_hsig <- function(hsig, tgt_vec, se_vec, k_init, label) {
  ev <- function(k) tier1_v03_holders_elasticities(hsig, stats::setNames(k, c("kappa_lt100", "kappa_100_999", "kappa_1000p")), crosswalk)[names(tgt_vec)]
  loss <- function(k) sum(((ev(k) - tgt_vec) / se_vec)^2)
  opt <- stats::optim(k_init, loss, method = "L-BFGS-B", lower = rep(0, 3),
                      control = list(factr = 1e1, parscale = pmax(k_init, 1e-5), maxit = 500))
  k_hat <- opt$par
  m_hat <- ev(k_hat)
  rel_err <- max(abs((m_hat - tgt_vec) / tgt_vec))
  dt <- data.table(
    arm = label,
    tgt_lt50 = tgt_vec[[1]], tgt_50_499 = tgt_vec[[2]], tgt_500p = tgt_vec[[3]],
    k_lt100 = k_hat[[1]], k_100_999 = k_hat[[2]], k_1000p = k_hat[[3]],
    fit_lt50 = m_hat[[1]], fit_50_499 = m_hat[[2]], fit_500p = m_hat[[3]],
    max_rel_err = rel_err, loss = loss(k_hat), convergence = opt$convergence,
    feasible_1e4 = rel_err < 1e-4
  )
  print(dt)
  dt
}

tgt_base <- setNames(offer_spec_base$target, offer_spec_base$moment)
se_base  <- setNames(offer_spec_base$se, offer_spec_base$moment)

# Check baseline I.A.2 and old-kappa I.B.2
m_ia2_old <- tier1_v03_holders_elasticities(hsig_ia2, setNames(k_v03, c("kappa_lt100", "kappa_100_999", "kappa_1000p")), crosswalk)[names(tgt_base)]
m_ib2_old <- tier1_v03_holders_elasticities(hsig_ib2, setNames(k_v03, c("kappa_lt100", "kappa_100_999", "kappa_1000p")), crosswalk)[names(tgt_base)]
m_k0      <- tier1_v03_holders_elasticities(hsig_ia2, setNames(c(k_v03[1], k_v03[2], 0), c("kappa_lt100", "kappa_100_999", "kappa_1000p")), crosswalk)[names(tgt_base)]

# Re-solve I.B.2, AFG 500+ CI low (-0.215212), AFG 500+ CI high (-0.030188)
fit_ib2 <- fit_kappa_from_hsig(hsig_ib2, tgt_base, se_base, k_v03, "ib2_refit")
stopifnot(fit_ib2$feasible_1e4)

tgt_ci_lo <- tgt_base; tgt_ci_lo[[3]] <- -0.1227 - 1.96 * 0.0472   # -0.215212
tgt_ci_hi <- tgt_base; tgt_ci_hi[[3]] <- -0.1227 + 1.96 * 0.0472   # -0.030188
fit_ci_lo <- fit_kappa_from_hsig(hsig_ia2, tgt_ci_lo, se_base, k_v03, "afg_500p_ci_lo")
fit_ci_hi <- fit_kappa_from_hsig(hsig_ia2, tgt_ci_hi, se_base, k_v03, "afg_500p_ci_hi")

kfit_tab <- rbind(
  data.table(arm = "ia2_locked_v03", tgt_lt50 = tgt_base[[1]], tgt_50_499 = tgt_base[[2]], tgt_500p = tgt_base[[3]],
             k_lt100 = k_v03[1], k_100_999 = k_v03[2], k_1000p = k_v03[3],
             fit_lt50 = m_ia2_old[[1]], fit_50_499 = m_ia2_old[[2]], fit_500p = m_ia2_old[[3]],
             max_rel_err = max(abs((m_ia2_old - tgt_base) / tgt_base)), loss = sum(((m_ia2_old - tgt_base) / se_base)^2),
             convergence = 0L, feasible_1e4 = TRUE),
  data.table(arm = "ib2_old_kappa", tgt_lt50 = tgt_base[[1]], tgt_50_499 = tgt_base[[2]], tgt_500p = tgt_base[[3]],
             k_lt100 = k_v03[1], k_100_999 = k_v03[2], k_1000p = k_v03[3],
             fit_lt50 = m_ib2_old[[1]], fit_50_499 = m_ib2_old[[2]], fit_500p = m_ib2_old[[3]],
             max_rel_err = max(abs((m_ib2_old - tgt_base) / tgt_base)), loss = sum(((m_ib2_old - tgt_base) / se_base)^2),
             convergence = NA_integer_, feasible_1e4 = FALSE),
  fit_ib2, fit_ci_lo, fit_ci_hi,
  data.table(arm = "kappa_1000p_zero_stress", tgt_lt50 = tgt_base[[1]], tgt_50_499 = tgt_base[[2]], tgt_500p = tgt_base[[3]],
             k_lt100 = k_v03[1], k_100_999 = k_v03[2], k_1000p = 0,
             fit_lt50 = m_k0[[1]], fit_50_499 = m_k0[[2]], fit_500p = m_k0[[3]],
             max_rel_err = max(abs((m_k0 - tgt_base) / tgt_base)), loss = sum(((m_k0 - tgt_base) / se_base)^2),
             convergence = NA_integer_, feasible_1e4 = FALSE)
)
fwrite(kfit_tab, kfit_csv)

# Helper for 4-bin kappa vector
k4 <- function(k3) c(lt25 = k3[1], s25_99 = k3[1], s100_999 = k3[2], s1000p = k3[3])

# Score I.B.2 old-kappa & re-solved kappa on eptc_perm (drop) and pl119_wr_rd (gain)
mod_pl119 <- p3_pl119_compose(WR = p3_switch_b(), RD = p3_switch_redeterm())
ib2_arms <- list(
  list(arm = "ib2_old_kappa", firms = "data/processed/base_file/synthetic_firms_M_v6_ib2.rds",
       k = prm_base$offer_kappa_size, note = "I.B.2 P0 at locked I.A.2 kappa (decomposition)"),
  list(arm = "ib2_refit_kappa", firms = "data/processed/base_file/synthetic_firms_M_v6_ib2.rds",
       k = k4(c(fit_ib2$k_lt100, fit_ib2$k_100_999, fit_ib2$k_1000p)), note = "I.B.2 P0 with re-solved AFG kappa (<1e-4)"),
  list(arm = "afg_500p_ci_lo", firms = prm_base$synthetic_firms_file,
       k = k4(c(fit_ci_lo$k_lt100, fit_ci_lo$k_100_999, fit_ci_lo$k_1000p)),
       note = sprintf("AFG 500+ 95%% CI low (-0.2152), feasible=%s", fit_ci_lo$feasible_1e4)),
  list(arm = "afg_500p_ci_hi", firms = prm_base$synthetic_firms_file,
       k = k4(c(fit_ci_hi$k_lt100, fit_ci_hi$k_100_999, fit_ci_hi$k_1000p)),
       note = sprintf("AFG 500+ 95%% CI high (-0.0302), feasible=%s", fit_ci_hi$feasible_1e4)),
  list(arm = "kappa_1000p_zero", firms = prm_base$synthetic_firms_file,
       k = k4(c(k_v03[1], k_v03[2], 0)),
       note = sprintf("Stress arm kappa_1000p=0 (AFG 500+ fit=%.4f vs -0.1227)", m_k0[[3]]))
)

for (a in ib2_arms) {
  cat(sprintf("\n[P3-SENS-2] Scoring %s on eptc_perm (r=0 converged)...\n", a$arm))
  t0 <- proc.time()[["elapsed"]]
  bc_a <- bc_with(synthetic_firms_file = a$firms, offer_kappa_size = a$k)
  res <- score_policy(bc_a, list(label = paste("eptc_perm", a$arm), sched_scen = sch$enhanced, offers = list(mode = "perm")), include = "eval")
  el <- proc.time()[["elapsed"]] - t0
  row <- extract_row(res, "eptc_perm", a$arm, "r0_conv", el, note = a$note)
  stopifnot(abs(row$cov_cons_m) < 1e-11, abs(row$ledger_residual_b) < 1e-9)
  upsert_csv(row, esens_csv, c("policy_id", "arm", "regime"))
  cat(sprintf("  -> %s eptc_perm: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM (1000+=%.3fM) net=$%+.2fB (%.1fs)\n",
              a$arm, row$d_insured_m, row$d_esi_m, row$offers_lost_m, row$offers_lost_1000p_m, row$net_fed_b, el))

  # Score offer-gain shock (pl119_wr_rd) for I.B.2 arms (and headline baseline for clean comparison)
  if (a$arm %in% c("ib2_old_kappa", "ib2_refit_kappa")) {
    cat(sprintf("[P3-SENS-2] Scoring %s on pl119_wr_rd (offer-gain shock, r=0 converged)...\n", a$arm))
    t1 <- proc.time()[["elapsed"]]
    res_g <- score_policy(bc_a, list(label = paste("pl119_wr_rd", a$arm), sched_scen = sch$current_law_2026,
                                     elig_modifier = mod_pl119, offers = list(mode = "perm"), force_full = TRUE), include = "eval")
    el_g <- proc.time()[["elapsed"]] - t1
    row_g <- extract_row(res_g, "pl119_wr_rd", a$arm, "r0_conv", el_g, note = a$note)
    stopifnot(abs(row_g$cov_cons_m) < 1e-11, abs(row_g$ledger_residual_b) < 1e-9)
    upsert_csv(row_g, esens_csv, c("policy_id", "arm", "regime"))
    cat(sprintf("  -> %s pl119_wr_rd: dIns=%+.3fM dESI=%+.3fM offGain=%.3fM net=$%+.2fB (%.1fs)\n",
                a$arm, row_g$d_insured_m, row_g$d_esi_m, row_g$offers_gained_m, row_g$net_fed_b, el_g))
  }
}

# Headline I.A.2 reference on pl119_wr_rd for direct I.B.2 comparison
cat("\n[P3-SENS-2] Scoring headline I.A.2 on pl119_wr_rd (r=0 converged) for I.B.2 comparison...\n")
t1 <- proc.time()[["elapsed"]]
res_g0 <- score_policy(bc0, list(label = "pl119_wr_rd ia2_headline", sched_scen = sch$current_law_2026,
                                 elig_modifier = mod_pl119, offers = list(mode = "perm"), force_full = TRUE), include = "eval")
row_g0 <- extract_row(res_g0, "pl119_wr_rd", "ia2_headline", "r0_conv", proc.time()[["elapsed"]] - t1,
                      note = "Headline I.A.2 P0 (v0.3.5 E1+E2+E3b+r0_conv)")
upsert_csv(row_g0, esens_csv, c("policy_id", "arm", "regime"))
}

# ---- 3. Persistence sensitivities on eptc_perm and eptc_temp (10-year paths) ----
if ("persist" %in% parts) {
r_w   <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)   # 0.9339877846
r_est <- 1 - 3.45 / (46.38 + 3.45) - 1.10 / (49.08 + 1.10)   # 0.9088435155
bds <- fread(file.path(root, "choice_model/data/bds_firm_deaths_2017_2022.csv"))[period == "2017-2022"]
delta_s <- setNames(bds$emp_death_rate[match(c("lt25", "s25_99", "s100_999", "s1000p"), bds$size_bin)],
                    c("lt25", "s25_99", "s100_999", "s1000p"))
stopifnot(all(is.finite(delta_s)))

# Precompute immutable ePTC base objects once across all persistence arms (exact zero math change vs eo_persistence_path)
cat("\n[P3-SENS-3] Precomputing shared ePTC gain universe & base WTP once across all persistence arms...\n")
t_pre <- proc.time()[["elapsed"]]
prm_p0 <- bc0$prm; prm_p0$offer_temp_mult[] <- 1
firms_p <- readRDS(file.path(root, prm_p0$synthetic_firms_file))
h_p <- eo_firm_rates(copy(bc0$holders), firms_p)
gain_p <- eo_gain_universe(bc0$S, bc0$F, p_master, prm_p0, bc0$plans)
gain_p$nh <- eo_gain_cells(gain_p$nh, h_p, prm_p0)
w_base_p <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_p0, sch$current_law_2026, bc0$phi_base)
wb_p <- c(w_base_p$s[h_p[src == "s", row]], w_base_p$f1[h_p[src == "f1", row]], w_base_p$f2[h_p[src == "f2", row]])
ord_p <- c(which(h_p$src == "s"), which(h_p$src == "f1"), which(h_p$src == "f2"))
w0_nh_p <- eo_wtp(gain_p$S, gain_p$F, gain_p$V0, prm_p0, sch$current_law_2026, bc0$phi_base, targets = gain_p$nh)
wb_nh_p <- ifelse(gain_p$nh$src == "s", w0_nh_p$s[gain_p$nh$row],
                  ifelse(gain_p$nh$src == "f1", w0_nh_p$f1[gain_p$nh$row], w0_nh_p$f2[gain_p$nh$row]))
chg_s0 <- rep(FALSE, nrow(bc0$S$d)); chg_h0 <- rep(FALSE, nrow(bc0$F$fam$hiu))
cov_base_p <- p2_coverage(bc0$S, bc0$F, bc0$base_eval, chg_s0, chg_h0)
ss_p <- list(S = gain_p$S, F = gain_p$F, V0 = gain_p$V0, fast_path = TRUE,
             chg_s = chg_s0, chg_h = chg_h0, esi_fixed_offers = list(S = bc0$S, F = bc0$F))
cat(sprintf("[P3-SENS-3] Shared precompute complete in %.1fs\n", proc.time()[["elapsed"]] - t_pre))

# Exact cached 10-year persistence solver for eptc_perm & eptc_temp (verified <1e-6 vs eo_persistence_path on primary_rw)
run_cached_eptc_pair <- function(r_val, arm_label, arm_note) {
  prm_r <- prm_p0; prm_r$offer_persistence_r <- r_val; prm_r$offer_outer_tol <- 1e-8
  bc_r <- bc0; bc_r$prm <- prm_r
  kappa_p <- eo_kappa(prm_r, "perm")

  solve_year <- function(t, sched_t, P_prev, P0_override, phi_start) {
    phi <- phi_start; last_resp <- NULL; last_dv <- NULL; outer_gap <- NA_real_; outer_conv <- FALSE
    lp <- NULL; pass_cnt <- 0L
    for (pass in seq_len(prm_r$offer_outer_maxit)) {
      w_s <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_r, sched_t, phi)
      ws <- c(w_s$s[h_p[src == "s", row]], w_s$f1[h_p[src == "f1", row]], w_s$f2[h_p[src == "f2", row]])
      dW <- numeric(nrow(h_p)); dW[ord_p] <- ws - wb_p
      w1 <- eo_wtp(gain_p$S, gain_p$F, gain_p$V0, prm_r, sched_t, phi, targets = gain_p$nh)
      dWn <- ifelse(gain_p$nh$src == "s", w1$s[gain_p$nh$row],
                    ifelse(gain_p$nh$src == "f1", w1$f1[gain_p$nh$row], w1$f2[gain_p$nh$row])) - wb_nh_p
      resp <- eo_offer_response(h_p, gain_p$nh, dW, dWn, firms = firms_p, prm = prm_r, kappa = kappa_p,
                                P_prev = P_prev, P0_override = P0_override)
      hd <- resp$holders; nhp <- resp$gainers
      if (!is.null(last_resp)) {
        outer_gap <- max(max(abs(hd$d - last_resp$holders$d)), max(abs(hd$P_eff - last_resp$holders$P_eff)),
                         max(abs(nhp$g - last_resp$gainers$g)), max(abs(nhp$P_eff - last_resp$gainers$P_eff)))
        if (outer_gap < prm_r$offer_outer_tol) { outer_conv <- TRUE; break }
      }
      dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain_p$S, gain_p$F)
      ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, gain_p$V0, dv)
      lp <- solve_premiums(gain_p$S, gain_p$F, prm_r, sched_t, bc0$R0, verbose = FALSE, eval_fun = ef, base = bc0$base_eval, b0 = bc0$b0)
      last_resp <- resp; last_dv <- dv; pass_cnt <- pass
      phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
    }
    stopifnot(outer_conv)
    fac <- if (!is.null(lp$factors)) lp$factors else tier_factor(lp$phi)
    cov_s <- p2_coverage(gain_p$S, gain_p$F, lp, chg_s0, chg_h0)
    cov <- merge(cov_base_p[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)],
                 cov_s[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
                 by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
    cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
    ct <- cov[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
    get_c <- function(g) { v <- ct[group == g, change]; if (length(v)) as.numeric(v) else 0 }
    ptc_f <- proj_ptc_full(gain_p$S, gain_p$F, prm_r, gain_p$V0, sched_t, fac, last_dv)
    led <- ledger_compute(bc_r, ss_p, lp, fac, last_dv, sched_t, ptc_f)
    list(
      row = data.table(
        year = t, d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
        d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"),
        offers_lost_m = sum(last_resp$holders$wgt * last_resp$holders$d) / 1e6,
        bench_pct = 100 * (unname(fac[["S"]]) / unname(bc0$factors_base[["S"]]) - 1),
        net_fed_B = as.numeric(led$net_change_B),
        cov_cons_m = sum(ct$change), outer_gap = outer_gap, passes = pass_cnt
      ),
      P_state = last_resp$P_state, P0_state = last_resp$P0_state, fac = fac
    )
  }

  # Run permanent ePTC t = 1..10
  t0 <- proc.time()[["elapsed"]]
  P_prev <- NULL; P0_ov <- NULL; phi_st <- bc0$phi_base
  perm_rows <- vector("list", 10L); y3_state <- NULL
  for (t in 1:10) {
    res_t <- solve_year(t, sch$enhanced, P_prev, P0_ov, phi_st)
    P_prev <- res_t$P_state
    if (is.null(P0_ov)) P0_ov <- res_t$P0_state
    phi_st <- res_t$fac
    perm_rows[[t]] <- res_t$row
    if (t == 3L) y3_state <- list(P_state = P_prev, P0_state = P0_ov)
  }
  el_perm <- proc.time()[["elapsed"]] - t0
  sm_perm <- rbindlist(perm_rows)

  # Run temporary ePTC: reuse t = 1..3 (exact identical policy/state), solve decay t = 4..10
  t1 <- proc.time()[["elapsed"]]
  temp_rows <- perm_rows[1:3]
  P_prev_t <- y3_state$P_state; P0_ov_t <- y3_state$P0_state; phi_st_t <- bc0$phi_base
  for (t in 4:10) {
    res_t <- solve_year(t, sch$current_law_2026, P_prev_t, P0_ov_t, phi_st_t)
    P_prev_t <- res_t$P_state; phi_st_t <- res_t$fac
    temp_rows[[t]] <- res_t$row
  }
  el_temp <- proc.time()[["elapsed"]] - t1
  sm_temp <- rbindlist(temp_rows)

  summarize_sm <- function(pol, sm, el) {
    if (max(abs(sm$cov_cons_m)) >= 1e-12) {
      warning(sprintf("%s %s: max |cov_cons_m| = %.3e >= 1e-12 M", pol, arm_label, max(abs(sm$cov_cons_m))), call. = FALSE)
    }
    stopifnot(max(abs(sm$cov_cons_m)) < 1e-11, max(sm$outer_gap, na.rm = TRUE) < 1e-8)
    data.table(
      policy_id = pol, arm = arm_label,
      r_lt25 = if (length(r_val) == 1L) r_val else r_val[["lt25"]],
      r_s25_99 = if (length(r_val) == 1L) r_val else r_val[["s25_99"]],
      r_s100_999 = if (length(r_val) == 1L) r_val else r_val[["s100_999"]],
      r_s1000p = if (length(r_val) == 1L) r_val else r_val[["s1000p"]],
      y1_d_ins_m = sm[year == 1L, d_insured_m], y1_d_esi_m = sm[year == 1L, d_esi_m],
      y1_off_lost_m = sm[year == 1L, offers_lost_m], y1_net_fed_b = sm[year == 1L, net_fed_B],
      y3_d_ins_m = sm[year == 3L, d_insured_m], y3_d_esi_m = sm[year == 3L, d_esi_m],
      y3_off_lost_m = sm[year == 3L, offers_lost_m], y3_net_fed_b = sm[year == 3L, net_fed_B],
      y5_d_ins_m = sm[year == 5L, d_insured_m], y5_d_esi_m = sm[year == 5L, d_esi_m],
      y5_off_lost_m = sm[year == 5L, offers_lost_m], y5_net_fed_b = sm[year == 5L, net_fed_B],
      y10_d_ins_m = sm[year == 10L, d_insured_m], y10_d_esi_m = sm[year == 10L, d_esi_m],
      y10_off_lost_m = sm[year == 10L, offers_lost_m], y10_net_fed_b = sm[year == 10L, net_fed_B],
      avg10_d_ins_m = mean(sm$d_insured_m), avg10_d_mkt_m = mean(sm$d_mkt_m),
      avg10_d_esi_m = mean(sm$d_esi_m), avg10_d_mcd_m = mean(sm$d_mcd_m),
      avg10_d_off_m = mean(sm$d_off_m), avg10_off_lost_m = mean(sm$offers_lost_m),
      avg10_bench_pct = mean(sm$bench_pct), avg10_net_fed_b = mean(sm$net_fed_B),
      max_cons_m = max(abs(sm$cov_cons_m)), max_outer_gap = max(sm$outer_gap, na.rm = TRUE),
      elapsed_s = round(el, 1), note = arm_note
    )
  }
  list(perm = summarize_sm("eptc_perm", sm_perm, el_perm),
       temp = summarize_sm("eptc_temp", sm_temp, el_temp),
       sm_perm = sm_perm, sm_temp = sm_temp)
}

# Self-verification gate against unmodified eo_persistence_path() if primary_rw path exists
p_ref_file <- file.path(out_dir, "persistence_paths_v035.csv")
if (file.exists(p_ref_file)) {
  cat("[P3-SENS-3] Self-verifying cached persistence solver against unmodified eo_persistence_path() on primary_rw...\n")
  ref_p <- fread(p_ref_file)[policy_id == "eptc_perm" & arm == "primary_rw"][order(year)]
  ref_t <- fread(p_ref_file)[policy_id == "eptc_temp" & arm == "primary_rw"][order(year)]
  if (nrow(ref_p) == 10L && nrow(ref_t) == 10L) {
    chk <- run_cached_eptc_pair(r_w, "primary_rw_verify", "verification")
    d_p <- max(abs(chk$sm_perm$d_insured_m - ref_p$d_insured_m), abs(chk$sm_perm$d_esi_m - ref_p$d_esi_m),
               abs(chk$sm_perm$offers_lost_m - ref_p$offers_lost_m), abs(chk$sm_perm$net_fed_B - ref_p$net_fed_b))
    d_t <- max(abs(chk$sm_temp$d_insured_m - ref_t$d_insured_m), abs(chk$sm_temp$d_esi_m - ref_t$d_esi_m),
               abs(chk$sm_temp$offers_lost_m - ref_t$offers_lost_m), abs(chk$sm_temp$net_fed_B - ref_t$net_fed_b))
    cat(sprintf("  [VERIFY cached vs eo_persistence_path] max diff perm=%.2e, temp=%.2e\n", d_p, d_t))
    stopifnot(d_p < 1e-6, d_t < 1e-6)
  }
}

r_arms <- list(
  abraham_r_est         = list(r = r_est, note = "Abraham Ex 1 establishment-pooled (0.908844)"),
  abraham_r_est_ci_lo   = list(r = 0.901, note = "Abraham Ex 1 95% CI low (0.901)"),
  abraham_r_est_ci_hi   = list(r = 0.917, note = "Abraham Ex 1 95% CI high (0.917)"),
  abraham_ex2_boundA    = list(r = c(lt25 = 0.872919, s25_99 = 0.867028, s100_999 = 0.867028, s1000p = 0.867028),
                               note = "Synthetic Ex 2 (<50 on lt25 only; 50+ on 25+)"),
  abraham_ex2_boundB    = list(r = c(lt25 = 0.872919, s25_99 = 0.872919, s100_999 = 0.867028, s1000p = 0.867028),
                               note = "Synthetic Ex 2 (<50 on lt25+s25_99; 50+ on 100+)"),
  vistnes_strict_boundA = list(r = c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0),
                               note = "Vistnes <=50 (0.799 on lt25; strict r=0 on 25+)"),
  vistnes_strict_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = 0, s1000p = 0),
                               note = "Vistnes <=50 (0.799 on lt25+s25_99; strict r=0 on 100+)"),
  vistnes_paired_boundA = list(r = c(lt25 = 0.799, s25_99 = r_w, s100_999 = r_w, s1000p = r_w),
                               note = "Vistnes <=50 (0.799 on lt25; paired r_w on 25+)"),
  vistnes_paired_boundB = list(r = c(lt25 = 0.799, s25_99 = 0.799, s100_999 = r_w, s1000p = r_w),
                               note = "Vistnes <=50 (0.799 on lt25+s25_99; paired r_w on 100+)"),
  bds_replacement       = list(r = (1 - delta_s) * r_w,
                               note = "BDS constant-mass replacement (1 - delta_s) * r_w")
)

for (anm in names(r_arms)) {
  cat(sprintf("\n[P3-SENS-3] Running %s (eptc_perm + eptc_temp 10-yr pair)...\n", anm))
  pair <- run_cached_eptc_pair(r_arms[[anm]]$r, anm, r_arms[[anm]]$note)
  upsert_csv(pair$perm, psens_csv, c("policy_id", "arm"))
  upsert_csv(pair$temp, psens_csv, c("policy_id", "arm"))
  cat(sprintf("  -> perm %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$perm$y1_d_esi_m, pair$perm$y1_off_lost_m, pair$perm$avg10_d_ins_m,
              pair$perm$avg10_d_esi_m, pair$perm$avg10_off_lost_m, pair$perm$avg10_net_fed_b, pair$perm$elapsed_s))
  cat(sprintf("  -> temp %s: Yr1 dESI=%+.2fM offLost=%.2fM | 10yrAvg dIns=%+.2fM dESI=%+.2fM offLost=%.2fM net=$%+.2fB (%.0fs)\n",
              anm, pair$temp$y1_d_esi_m, pair$temp$y1_off_lost_m, pair$temp$avg10_d_ins_m,
              pair$temp$avg10_d_esi_m, pair$temp$avg10_off_lost_m, pair$temp$avg10_net_fed_b, pair$temp$elapsed_s))
}
}

cat("\n[P3-SENS] DONE.\n")
