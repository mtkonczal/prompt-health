# =============================================================================
# choice_model/validation_v2/20_v03_fit.R
# PROMPT Core v0.3 Phase 3: Attribution Ladder, Joint 8-Parameter Tier 1 Fit,
# Stop-Rule Verification, and Preregistered Sensitivities.
#
# Preregistration: docs/prereg_v03.md (Section 6).
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/20_v03_fit.R [ladder|sensitivities|all]
# Outputs: results/validation_v2/v03_fit/
# =============================================================================
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R", "tier1_v03.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
run_part <- if (length(args)) args[1] else "all"
stopifnot(run_part %in% c("ladder", "sensitivities", "all"))
stopifnot(tier1_enable_gnl_kernel())

out_dir <- "results/validation_v2/v03_fit"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
stamp <- function() format(Sys.time(), "%H:%M:%S")
t_start <- Sys.time()

v025_cfg_path <- "choice_model/config/v02_literature.R"
prm0 <- cm_params_from_config(v025_cfg_path)
bf <- cm_base_file(file = prm0$base_file)
people <- readRDS(bf)
firms <- readRDS(prm0$synthetic_firms_file)
sch <- applicable_pct_schedules()
cl26 <- sch$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
offer_spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")[startsWith(moment, "offer_")]
kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
k_v025 <- setNames(unname(prm0$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)

# ---- Helper: score eptc_perm for attribution ladder / sensitivities ----
score_eptc <- function(bc, label) {
  bc$p_file <- bf
  r <- score_policy(bc, list(label = label, sched_scen = sch$enhanced, offers = list(mode = "perm")))
  c1 <- r$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  g <- function(k) { v <- c1[group == k, change]; if (length(v)) as.numeric(v) else 0 }
  net <- r$ledger$cy$change_B[grep("^Net federal cost", r$ledger$cy$line)[1]]
  ptc <- r$ledger$cy$change_B[grep("^PTC gross", r$ledger$cy$line)[1]]
  esi_b <- -as.numeric(r$ledger$esi$revenue_gain_B)
  list(
    d_insured_m = -g("UN"),
    d_mkt_m = g("MKT"),
    d_esi_m = g("ESI"),
    d_mcd_m = g("MCD"),
    d_off_m = g("OFF"),
    bench_pct = as.numeric(r$premiums$bench_pct),
    ptc_gross_b = as.numeric(ptc),
    esi_excl_b = esi_b,
    net_fed_b = as.numeric(net),
    offers_lost_m = if (!is.null(r$offers$offers_lost_m)) as.numeric(r$offers$offers_lost_m) else 0
  )
}

# ---- Helper: fast household re-evaluation reusing prebuilt moments/alpha ----
build_rung_skeleton <- function(prm_base) {
  plans <- build_plan_designs(people, prm_base)
  S0 <- setup_singles(people, prm_base, cl26, plans)
  F0 <- setup_families(people, prm_base, cl26, plans)
  list(plans = plans, S0 = S0, F0 = F0)
}

eval_hh_fast <- function(skel, prm, frozen_ref, with_inc = FALSE) {
  S <- skel$S0; F <- skel$F0
  V0s <- cm_base_utility(S$d, prm, S$prem0, S$mom)
  S$cal <- cm_calibrate(S$d, V0s, S$A0, prm, verbose = FALSE)
  V0f <- fm_base_utility(F$fam, prm, F$prem0, F$mom)
  od <- if (isTRUE(prm$fam_ecd_shifter)) fm_obs_dual(F$fam$mem) else NULL
  F$cal <- calibrate_member_shifters(F$fam, V0f, F$A0, F$tc, F$probs, prm, obs_idx = F$oa$idx, verbose = FALSE, obs_dual = od)
  e <- eval_both(S, F, prm, cl26, 1)
  if (with_inc) v03_moments(S, F, prm, cl26, e, frozen_ref) else v025_moments(S, F, prm, cl26, e)
}

# ---- Damped Gauss-Newton / LM solver with Broyden updates ----
fit_hh_params <- function(skel, prm_template, x_init, lo, hi, frozen_ref, fit_eta = FALSE,
                          max_iter = 25L, trace_file = NULL) {
  make_prm <- function(x) {
    p <- prm_template
    p$beta_age_knots <- V025_TB$knot
    p$beta_age_values <- unname(exp(x[1:7]))
    p$beta_age_form <- "linear"
    p$beta_family_rule <- "adult_mean"
    p$beta_fpl_eta <- if (fit_eta) unname(x[8]) else 0
    p
  }
  resid <- function(m) if (fit_eta) v03_z(m, frozen_ref) else v025_z(m)
  loss_of <- function(m) sum(resid(m)^2)
  n_m <- if (fit_eta) 9L else 8L
  n_p <- length(x_init)
  step_h <- if (fit_eta) c(rep(0.03, 7L), 0.03) else rep(0.03, 7L)

  trace <- data.table()
  cache <- new.env(parent = emptyenv())
  measure <- function(x) {
    key <- paste(sprintf("%.10f", x), collapse = ",")
    if (!is.null(cache[[key]])) return(cache[[key]])
    m <- eval_hh_fast(skel, make_prm(x), frozen_ref, with_inc = fit_eta)
    stopifnot(all(is.finite(m)))
    cache[[key]] <- m
    rec <- c(list(eval = nrow(trace) + 1L, loss = loss_of(m)),
             as.list(setNames(exp(x[1:7]), paste0("beta_", 1:7))),
             if (fit_eta) list(eta = x[8]) else list(),
             as.list(m))
    trace <<- rbind(trace, as.data.table(rec))
    if (!is.null(trace_file)) fwrite(trace, trace_file)
    message(sprintf("  [%s] eval %2d loss=%.5f beta=%s%s",
                    stamp(), nrow(trace), loss_of(m),
                    paste(sprintf("%.2f", exp(x[1:7])), collapse = ","),
                    if (fit_eta) sprintf(" eta=%.4f inc=%.4f", x[8], m[["tb_inc_slope"]]) else ""))
    m
  }

  jac <- function(x, m, h_vec = step_h) {
    vapply(seq_len(n_p), function(k) {
      xk <- x; xk[k] <- xk[k] + h_vec[k]
      (resid(measure(xk)) - resid(m)) / h_vec[k]
    }, numeric(n_m))
  }

  x <- pmin(pmax(x_init, lo + 1e-4), hi - 1e-4)
  m <- measure(x); r <- resid(m); J <- jac(x, m)
  lambda <- 1e-3; stop_reason <- "iteration_limit"

  for (it in seq_len(max_iter)) {
    JtJ <- crossprod(J)
    d_jtj <- pmax(diag(JtJ), 1e-6)
    step <- tryCatch(-solve(JtJ + lambda * diag(d_jtj), crossprod(J, r))[, 1], error = function(e) rep(0, n_p))
    # Cap per-iteration step size for stability
    max_s <- if (fit_eta) c(rep(0.5, 7L), 0.4) else rep(0.5, 7L)
    sc <- max(abs(step) / max_s)
    if (sc > 1) step <- step / sc
    x_new <- pmin(pmax(x + step, lo), hi)
    m_new <- measure(x_new); r_new <- resid(m_new)
    if (sum(r_new^2) < sum(r^2)) {
      dx <- x_new - x; dr <- r_new - r
      if (sum(dx^2) > 1e-16) J <- J + outer(drop(dr - J %*% dx), dx) / sum(dx^2)
      improve <- sum(r^2) - sum(r_new^2)
      x <- x_new; m <- m_new; r <- r_new
      lambda <- max(lambda / 10, 1e-6)
      tb_gap <- max(abs(m[V025_TB$moment] - V025_TB$target))
      inc_z <- if (fit_eta) abs(v03_z(m, frozen_ref)[["tb_inc_slope"]]) else 0
      message(sprintf("  [%s] iter %2d ACC loss=%.6f max|tb_gap|=%.4f pp%s",
                      stamp(), it, sum(r^2), tb_gap,
                      if (fit_eta) sprintf(" |inc_z|=%.4f", inc_z) else ""))
      if (tb_gap < 0.01 && inc_z < 0.05) { stop_reason <- "converged"; break }
      if (improve < 1e-6 && tb_gap < 0.02 && inc_z < 0.15) { stop_reason <- "converged_tol"; break }
    } else {
      lambda <- lambda * 10
      if (lambda > 1e3) { J <- jac(x, m); lambda <- 1e-3 }
      if (it %% 6L == 0L) J <- jac(x, m)
    }
  }
  on_bound <- any(x <= lo + 1e-6 | x >= hi - 1e-6)
  if (on_bound) stop_reason <- paste0(stop_reason, ";ON_BOUND")

  # Exact finite-difference Jacobian at solution
  h_fin <- rep(0.02, n_p)
  Jfin <- jac(x, m, h_vec = h_fin)
  sv <- svd(Jfin, nu = 0, nv = 0)$d
  cond <- max(sv) / min(sv)
  cov_p <- tryCatch(solve(crossprod(Jfin)), error = function(e) matrix(NA_real_, n_p, n_p))
  corr_p <- tryCatch(stats::cov2cor(cov_p), error = function(e) matrix(NA_real_, n_p, n_p))
  pnames <- c(paste0("log_beta_", 1:7), if (fit_eta) "eta")
  rownames(corr_p) <- colnames(corr_p) <- pnames
  rownames(Jfin) <- names(resid(m)); colnames(Jfin) <- pnames

  list(x = x, prm = make_prm(x), moments = m, loss = sum(r^2), stop_reason = stop_reason,
       on_bound = on_bound, cond = cond, J = Jfin, corr = corr_p, n_eval = nrow(trace))
}

# ---- Rung 0: Locked v0.2.5 + Frozen Tebaldi Reference ----
message(sprintf("[%s] === Rung 0: Locked v0.2.5 baseline & frozen reference ===", stamp()))
plans0 <- build_plan_designs(people, prm0)
bc0 <- calibrate_baseline(people, prm0, cl26, plans0)
frozen_ref <- v03_build_frozen_ref(bc0$S, bc0$F, bc0$base_eval, prm_ref = prm0)
m0 <- v03_moments(bc0$S, bc0$F, prm0, cl26, bc0$base_eval, frozen_ref, takeup = TRUE)
message(sprintf("  Frozen Tebaldi target slope (full): %.5f (SE %.5f); pos-matched: %.5f (SE %.5f); years: %s",
                frozen_ref$tb_inc_target, frozen_ref$tb_inc_se,
                frozen_ref$tb_inc_target_pos, frozen_ref$tb_inc_se_pos,
                paste(sprintf("%s=%.5f", names(frozen_ref$tb_yr_slopes), frozen_ref$tb_yr_slopes), collapse = ", ")))
message(sprintf("  v0.2.5 model income slope: %.5f (zero_floor_share=%.4f, partial_floor_share=%.4f)",
                m0$m[["tb_inc_slope"]], m0$zero_floor_share, frozen_ref$partial_floor_share))
stopifnot(abs(frozen_ref$tb_inc_target - (-0.05803)) < 1e-4,
          abs(frozen_ref$tb_inc_se - 0.05834) < 1e-4)

saveRDS(frozen_ref, file.path(out_dir, "frozen_ref.rds"))

# ---- Helper: record one ladder rung ----
ladder_rows <- list()
record_rung <- function(rung_id, desc, prm_r, bc_r, m_r, kap_fit, eptc_r, cond = NA_real_, stop_reason = "fixed") {
  thin <- v03_thin_mkt_share(bc_r$S, bc_r$F, prm_r)
  z9 <- v03_z(m_r$m, frozen_ref)
  dt <- data.table(
    rung = rung_id,
    description = desc,
    mu_mkt = prm_r$mu[["MKT"]],
    mcd_oop_share = prm_r$mcd_oop_share,
    esi_D = prm_r$esi_plan$D,
    esi_M = prm_r$esi_plan$M,
    esi_growth = prm_r$esi_prem_growth_2026,
    eta = prm_r$beta_fpl_eta,
    fpl_hi = prm_r$beta_fpl_hi,
    public_freeze = isTRUE(prm_r$offer_public_freeze),
    beta_28 = prm_r$beta_age_values[1],
    beta_46 = prm_r$beta_age_values[4],
    beta_63 = prm_r$beta_age_values[7],
    kappa_lt100 = prm_r$offer_kappa_size[["lt25"]],
    kappa_100_999 = prm_r$offer_kappa_size[["s100_999"]],
    kappa_1000p = prm_r$offer_kappa_size[["s1000p"]],
    loss_8 = v025_loss(m_r$m[names(V025_TARGETS)]),
    loss_9 = sum(z9^2),
    max_tb_gap_pp = max(abs(m_r$m[V025_TB$moment] - V025_TB$target)),
    commcare = m_r$m[["commcare"]],
    tb_inc_slope = m_r$m[["tb_inc_slope"]],
    zero_floor_share = m_r$zero_floor_share,
    jac_cond = cond,
    thin_mkt_s = thin[["singles"]],
    thin_mkt_f = thin[["families"]],
    R0 = bc_r$R0,
    eptc_d_ins_m = eptc_r$d_insured_m,
    eptc_d_mkt_m = eptc_r$d_mkt_m,
    eptc_d_esi_m = eptc_r$d_esi_m,
    eptc_d_mcd_m = eptc_r$d_mcd_m,
    eptc_d_off_m = eptc_r$d_off_m,
    eptc_bench_pct = eptc_r$bench_pct,
    eptc_net_fed_b = eptc_r$net_fed_b,
    eptc_offers_lost_m = eptc_r$offers_lost_m,
    stop_reason = stop_reason
  )
  ladder_rows[[length(ladder_rows) + 1L]] <<- dt
  fwrite(rbindlist(ladder_rows, fill = TRUE), file.path(out_dir, "ladder.csv"))
  dt
}

if (run_part %in% c("ladder", "all")) {
  # Score Rung 0
  eptc0 <- score_eptc(bc0, "Rung 0 (v0.2.5)")
  record_rung("R0_v025", "Locked v0.2.5 baseline", prm0, bc0, m0, NULL, eptc0)

  # ---- Rung 0b: v0.2.5 + AFG holders_drop kappa only (isolates AFG fix before constants/mu/eta) ----
  message(sprintf("[%s] === Rung 0b: v0.2.5 + AFG holders_drop kappa only ===", stamp()))
  kap0b <- tier1_fit_kappa(people, bc0$S, bc0$F, prm0, cl26, firms, crosswalk, offer_spec, k_v025, mode = "holders_drop")
  prm0b <- prm0
  prm0b$offer_kappa_size <- c(lt25 = kap0b$kappa[[1]], s25_99 = kap0b$kappa[[1]], s100_999 = kap0b$kappa[[2]], s1000p = kap0b$kappa[[3]])
  bc0b <- bc0; bc0b$prm <- prm0b
  eptc0b <- score_eptc(bc0b, "Rung 0b (v0.2.5 + AFG holders_drop)")
  record_rung("R0b_v025_holders_drop", "v0.2.5 + AFG holders_drop kappa only", prm0b, bc0b, m0, kap0b, eptc0b)

  # ---- Rung 1: Bundled constants + W12 cell cuts ----
  message(sprintf("[%s] === Rung 1: Bundled constants (MEPS/KFF26) + W12 cells ===", stamp()))
  prm1_base <- prm0
  prm1_base$mcd_oop_share <- 0.0291
  prm1_base$esi_plan <- list(D = 1733, c1 = 0.20, M = 4573)
  prm1_base$esi_prem_growth_2026 <- 1.050
  prm1_base$esi_contrib_growth_2026 <- c(single = 1672 / 1440, family = 7471 / 6850)
  prm1_base$shifter_age_cuts_groups <- c("MKT", "ESI")
  skel1 <- build_rung_skeleton(prm1_base)
  fit1 <- fit_hh_params(skel1, prm1_base, log(prm0$beta_age_values), rep(log(5), 7), rep(log(150), 7),
                        frozen_ref, fit_eta = FALSE, trace_file = file.path(out_dir, "trace_r1.csv"))
  bc1 <- calibrate_baseline(people, fit1$prm, cl26, skel1$plans)
  kap1 <- tier1_fit_kappa(people, bc1$S, bc1$F, fit1$prm, cl26, firms, crosswalk, offer_spec, k_v025, mode = "legacy")
  prm1 <- fit1$prm
  prm1$offer_kappa_size <- c(lt25 = kap1$kappa[[1]], s25_99 = kap1$kappa[[1]], s100_999 = kap1$kappa[[2]], s1000p = kap1$kappa[[3]])
  bc1$prm <- prm1
  m1 <- v03_moments(bc1$S, bc1$F, prm1, cl26, bc1$base_eval, frozen_ref, takeup = TRUE)
  eptc1 <- score_eptc(bc1, "Rung 1 (constants+W12)")
  record_rung("R1_constants_w12", "MEPS 0.0291 + KFF26 + W12 cells", prm1, bc1, m1, kap1, eptc1, fit1$cond, fit1$stop_reason)
  rm(skel1, bc1); invisible(gc())

  # ---- Rung 2: + Saltzman mu = 0.35 on MKT/OFF ----
  message(sprintf("[%s] === Rung 2: + Saltzman mu = 0.35 on MKT/OFF ===", stamp()))
  prm2_base <- prm1
  prm2_base$mu[["MKT"]] <- 0.35; prm2_base$mu[["OFF"]] <- 0.35
  prm2_base$mu_family[["MKT"]] <- 0.35; prm2_base$mu_family[["OFF"]] <- 0.35
  skel2 <- build_rung_skeleton(prm2_base)
  fit2 <- fit_hh_params(skel2, prm2_base, fit1$x, rep(log(5), 7), rep(log(150), 7),
                        frozen_ref, fit_eta = FALSE, trace_file = file.path(out_dir, "trace_r2.csv"))
  bc2 <- calibrate_baseline(people, fit2$prm, cl26, skel2$plans)
  kap2 <- tier1_fit_kappa(people, bc2$S, bc2$F, fit2$prm, cl26, firms, crosswalk, offer_spec, kap1$kappa, mode = "legacy")
  prm2 <- fit2$prm
  prm2$offer_kappa_size <- c(lt25 = kap2$kappa[[1]], s25_99 = kap2$kappa[[1]], s100_999 = kap2$kappa[[2]], s1000p = kap2$kappa[[3]])
  bc2$prm <- prm2
  m2 <- v03_moments(bc2$S, bc2$F, prm2, cl26, bc2$base_eval, frozen_ref, takeup = TRUE)
  eptc2 <- score_eptc(bc2, "Rung 2 (+mu=0.35)")
  record_rung("R2_mu035", "+ Saltzman mu=0.35 (MKT/OFF)", prm2, bc2, m2, kap2, eptc2, fit2$cond, fit2$stop_reason)

  # ---- Rung 3a: + Income heterogeneity eta on [138, 400] (joint 8-parameter fit) ----
  message(sprintf("[%s] === Rung 3a: + Income heterogeneity eta ([138, 400]) ===", stamp()))
  prm3_base <- prm2
  prm3_base$beta_fpl_ref <- 214.2
  prm3_base$beta_fpl_lo <- 138
  prm3_base$beta_fpl_hi <- 400
  # Note: skel2 has the exact same plans, moments, alpha, mu as prm3_base!
  x_init_3a <- c(fit2$x, 0.75)
  fit3a <- fit_hh_params(skel2, prm3_base, x_init_3a,
                         lo = c(rep(log(5), 7), -0.5), hi = c(rep(log(150), 7), 1.5),
                         frozen_ref, fit_eta = TRUE, trace_file = file.path(out_dir, "trace_r3a.csv"))
  # Full baseline check vs fast evaluation
  bc3a <- calibrate_baseline(people, fit3a$prm, cl26, skel2$plans)
  m3a <- v03_moments(bc3a$S, bc3a$F, fit3a$prm, cl26, bc3a$base_eval, frozen_ref, takeup = TRUE)
  diff_fast_full <- max(abs(m3a$m - fit3a$moments[names(m3a$m)]))
  message(sprintf("  Full vs fast household check: max |diff| = %.3e", diff_fast_full))
  stopifnot(diff_fast_full < 1e-8)

  # Save Jacobian & parameter correlation matrix
  fwrite(as.data.table(fit3a$corr, keep.rownames = "param"), file.path(out_dir, "jacobian_corr.csv"))
  fwrite(as.data.table(fit3a$J, keep.rownames = "moment"), file.path(out_dir, "jacobian_9x8.csv"))

  # Legacy kappa on Rung 3a (for clean 3a -> 3b attribution)
  kap3a <- tier1_fit_kappa(people, bc3a$S, bc3a$F, fit3a$prm, cl26, firms, crosswalk, offer_spec, kap2$kappa, mode = "legacy")
  prm3a <- fit3a$prm
  prm3a$offer_kappa_size <- c(lt25 = kap3a$kappa[[1]], s25_99 = kap3a$kappa[[1]], s100_999 = kap3a$kappa[[2]], s1000p = kap3a$kappa[[3]])
  bc3a$prm <- prm3a
  eptc3a <- score_eptc(bc3a, "Rung 3a (+eta, legacy kappa)")
  record_rung("R3a_eta_legacy_k", "+ eta ([138,400]), legacy AFG kappa", prm3a, bc3a, m3a, kap3a, eptc3a, fit3a$cond, fit3a$stop_reason)

  # ---- Rung 3b: + AFG holders_drop Tier 1 offer fix ----
  message(sprintf("[%s] === Rung 3b: + AFG holders_drop offer fix ===", stamp()))
  kap3b <- tier1_fit_kappa(people, bc3a$S, bc3a$F, fit3a$prm, cl26, firms, crosswalk, offer_spec, kap3a$kappa, mode = "holders_drop")
  prm3b <- fit3a$prm
  prm3b$offer_kappa_size <- c(lt25 = kap3b$kappa[[1]], s25_99 = kap3b$kappa[[1]], s100_999 = kap3b$kappa[[2]], s1000p = kap3b$kappa[[3]])
  bc3b <- bc3a; bc3b$prm <- prm3b
  eptc3b <- score_eptc(bc3b, "Rung 3b (+AFG holders_drop)")
  record_rung("R3b_holders_drop", "+ AFG holders_drop kappa", prm3b, bc3b, m3a, kap3b, eptc3b, fit3a$cond, fit3a$stop_reason)
  fwrite(kap3b$extra$diag, file.path(out_dir, "afg_holders_diag.csv"))

  # ---- Rung 3c: + offer_public_freeze = TRUE (Core v0.3 candidate) ----
  message(sprintf("[%s] === Rung 3c: + offer_public_freeze = TRUE (Core v0.3 candidate) ===", stamp()))
  prm3c <- prm3b
  prm3c$offer_public_freeze <- TRUE
  prm3c$mbi_av_basis <- "covered"
  prm3c$po_solver <- "anderson"
  bc3c <- bc3a; bc3c$prm <- prm3c
  eptc3c <- score_eptc(bc3c, "Rung 3c (Core v0.3 candidate)")
  record_rung("R3c_v03_candidate", "+ offer_public_freeze (Core v0.3)", prm3c, bc3c, m3a, kap3b, eptc3c, fit3a$cond, fit3a$stop_reason)

  # Save final Tier 1 moments table & offer table
  tgt9 <- v03_targets(frozen_ref); se9 <- v03_se(frozen_ref)
  mtab <- data.table(
    moment = names(tgt9),
    target = unname(tgt9),
    se = unname(se9),
    v025 = unname(m0$m[names(tgt9)]),
    v03 = unname(m3a$m[names(tgt9)])
  )
  mtab[, `:=`(gap = v03 - target, z = (v03 - target) / se)]
  mtab[match(V025_TB$moment, moment), `:=`(takeup_q = m3a$q, base_enrollment = m3a$base_enrollment)]
  fwrite(mtab, file.path(out_dir, "moments_table.csv"))

  otab <- data.table(
    moment = offer_spec$moment,
    target = offer_spec$target,
    se = offer_spec$se,
    lower = offer_spec$lower,
    upper = offer_spec$upper,
    at_v025_legacy_eval = tier1_v03_holders_elasticities(kap3b$extra, k_v025, crosswalk)[offer_spec$moment],
    at_v03_holders_drop = kap3b$moments[offer_spec$moment]
  )
  fwrite(otab, file.path(out_dir, "offers_table.csv"))

  # Cross-checks: AFG including unmatched private holders & corrected all-workers-fixed
  kap_unm <- tier1_fit_kappa(people, bc3a$S, bc3a$F, fit3a$prm, cl26, firms, crosswalk, offer_spec, kap3b$kappa, mode = "holders_plus_unmatched")
  kap_all <- tier1_fit_kappa(people, bc3a$S, bc3a$F, fit3a$prm, cl26, firms, crosswalk, offer_spec, kap3b$kappa, mode = "all_workers_fixed")
  fwrite(data.table(
    mode = c("legacy", "holders_drop", "holders_plus_unmatched", "all_workers_fixed"),
    kappa_lt100 = c(kap3a$kappa[[1]], kap3b$kappa[[1]], kap_unm$kappa[[1]], kap_all$kappa[[1]]),
    kappa_100_999 = c(kap3a$kappa[[2]], kap3b$kappa[[2]], kap_unm$kappa[[2]], kap_all$kappa[[2]]),
    kappa_1000p = c(kap3a$kappa[[3]], kap3b$kappa[[3]], kap_unm$kappa[[3]], kap_all$kappa[[3]])
  ), file.path(out_dir, "afg_kappa_modes.csv"))

  # Disclose fpl_proj_base vs annual fpl log-beta difference (t5w non-blocking #1)
  lnb_diff <- function(f1, f2, prm_x) abs(log(cm_beta_fpl_mult(f1, prm_x)) - log(cm_beta_fpl_mult(f2, prm_x)))
  ds_all <- lnb_diff(bc3a$S$d$fpl_proj_base, bc3a$S$d$fpl, prm3c)
  df_all <- lnb_diff(bc3a$F$fam$hiu$fpl_proj_base, bc3a$F$fam$hiu$fpl, prm3c)
  w_all_pop <- c(bc3a$S$d$wgt, bc3a$F$fam$hiu$W)
  d_all_pop <- c(ds_all, df_all)
  d_tb <- c(ds_all[frozen_ref$s_idx], df_all[frozen_ref$m_h])
  w_tb <- c(frozen_ref$s_w, frozen_ref$m_w)
  fwrite(data.table(
    universe = c("tebaldi_mkt_weighted", "full_modeled_pop"),
    wmean_abs_dlnbeta = c(stats::weighted.mean(d_tb, w_tb), stats::weighted.mean(d_all_pop, w_all_pop)),
    max_abs_dlnbeta = c(max(d_tb), max(d_all_pop)),
    share_nonzero = c(sum(w_tb[d_tb > 1e-12]) / sum(w_tb), sum(w_all_pop[d_all_pop > 1e-12]) / sum(w_all_pop))
  ), file.path(out_dir, "fpl_proj_vs_annual_beta_diag.csv"))

  # Verify & assert hard stop rules BEFORE exporting candidate config (prereg Section 6.2)
  thin3 <- v03_thin_mkt_share(bc3a$S, bc3a$F, prm3c)
  z3 <- v03_z(m3a$m, frozen_ref)
  max_tb_gap <- max(abs(m3a$m[V025_TB$moment] - V025_TB$target))
  max_afg_rel <- max(abs((kap3b$moments - offer_spec$target) / offer_spec$target))
  gates <- c(
    solver_conv = fit3a$stop_reason %in% c("converged", "converged_tol") && identical(kap3b$convergence, 0L),
    tb_age_conv = max_tb_gap < 0.02,
    inc_slope_conv = abs(z3[["tb_inc_slope"]]) < 0.5,
    commcare_conv = abs(z3[["commcare"]]) < 2.0,
    afg_rel_conv = max_afg_rel < 1e-4,
    not_on_bound = !isTRUE(fit3a$on_bound) && min(exp(fit3a$x[1:7])) > 5 && max(exp(fit3a$x[1:7])) < 150 &&
                   fit3a$x[8] > -0.5 && fit3a$x[8] < 1.5 && min(kap3b$kappa) > 0,
    jac_cond_ok = is.finite(fit3a$cond) && fit3a$cond < 1e4,
    thin_mkt_ok = thin3[["singles"]] < 0.10 && thin3[["families"]] < 0.10
  )
  sr <- c(
    sprintf("PROMPT Core v0.3 Tier 1 Fit Summary (%.1f min)", as.numeric(difftime(Sys.time(), t_start, units = "mins"))),
    sprintf("Stop reason: %s | on_bound: %s | ALL GATES PASS: %s", fit3a$stop_reason, fit3a$on_bound, all(gates)),
    sprintf("Gate statuses: %s", paste(sprintf("%s=%s", names(gates), ifelse(gates, "PASS", "FAIL")), collapse = ", ")),
    sprintf("beta(age): %s", paste(sprintf("%.4f", exp(fit3a$x[1:7])), collapse = ", ")),
    sprintf("eta: %.5f (ref=214.2, clamp=[138, 400])", fit3a$x[8]),
    sprintf("kappa_size (holders_drop): lt25/25_99=%.6g, 100_999=%.6g, 1000p=%.6g", kap3b$kappa[[1]], kap3b$kappa[[2]], kap3b$kappa[[3]]),
    sprintf("Stop Rule 1 (convergence): max|tb_gap|=%.4f pp (<0.02), |inc_z|=%.4f (<0.5), |cc_z|=%.4f (<2.0), max|afg_rel|=%.2e (<1e-4)",
            max_tb_gap, abs(z3[["tb_inc_slope"]]), abs(z3[["commcare"]]), max_afg_rel),
    sprintf("Stop Rule 3 (bounds): beta in [%.2f, %.2f] inside (5,150); eta=%.4f inside (-0.5,1.5); min_kappa=%.2e > 0",
            min(exp(fit3a$x[1:7])), max(exp(fit3a$x[1:7])), fit3a$x[8], min(kap3b$kappa)),
    sprintf("Stop Rule 4 (Jacobian 9x8): cond=%.2f (<1e4); max|eta-knot corr|=%.4f",
            fit3a$cond, max(abs(fit3a$corr["eta", 1:7]))),
    sprintf("Stop Rule 5 (thin/pooled MKT 138-400): singles=%.2f%%, families=%.2f%% (<10%%)",
            100 * thin3[["singles"]], 100 * thin3[["families"]]),
    sprintf("Zero/floored alpha mass in income-slope WLS: zero=%.2f%%, partial_floor=%.2f%%; matched-pos Tebaldi target=%.5f vs full=%.5f",
            100 * m3a$zero_floor_share, 100 * frozen_ref$partial_floor_share, frozen_ref$tb_inc_target_pos, frozen_ref$tb_inc_target),
    sprintf("Unmatched holders (outside firms$workers): total=%.2fM, private(PEIO1COW 4-5)=%.2fM, public(PEIO1COW 1-3)=%.2fM",
            kap3b$extra$unmatched_m, kap3b$extra$unmatched_private_m, kap3b$extra$unmatched_public_m),
    sprintf("fpl_proj_base vs annual fpl |d ln beta|: Tebaldi wmean=%.4f max=%.4f; Full pop wmean=%.4f max=%.4f",
            stats::weighted.mean(d_tb, w_tb), max(d_tb), stats::weighted.mean(d_all_pop, w_all_pop), max(d_all_pop))
  )
  writeLines(sr, file.path(out_dir, "status.log"))
  cat(paste(sr, collapse = "\n"), "\n")
  if (!all(gates)) stop("Hard stop rule(s) FAILED: ", paste(names(gates)[!gates], collapse = ", "), call. = FALSE)

  # Write candidate config file only after every hard stop rule passes (cm_read_config permits only preset and overrides)
  cfg <- eval(parse(v025_cfg_path))
  ov <- cfg$overrides
  ov$mu <- c(UN = 1, MCD = 1, ESI = 1, MKT = 0.35, OFF = 0.35)
  ov$mu_family <- c(UN = 1, PUB = 0.5, ESI = 0.5, MKT = 0.35, OFF = 0.35)
  ov$mcd_oop_share <- 0.0291
  ov$esi_plan <- list(D = 1733, c1 = 0.20, M = 4573)
  ov$esi_prem_growth_2026 <- 1.050
  ov$esi_contrib_growth_2026 <- c(single = 1672 / 1440, family = 7471 / 6850)
  ov$shifter_age_cuts <- V025_CUTS
  ov$shifter_age_cuts_groups <- c("MKT", "ESI")
  ov$shifter_pool_adjacent <- TRUE
  ov$beta_single_2021 <- NULL; ov$beta_family_2021 <- NULL
  ov$beta_age_knots <- V025_TB$knot
  ov$beta_age_values <- unname(exp(fit3a$x[1:7]))
  ov$beta_age_form <- "linear"
  ov$beta_family_rule <- "adult_mean"
  ov$beta_fpl_eta <- unname(fit3a$x[8])
  ov$beta_fpl_ref <- 214.2
  ov$beta_fpl_lo <- 138
  ov$beta_fpl_hi <- 400
  ov$offer_kappa_size <- c(lt25 = kap3b$kappa[[1]], s25_99 = kap3b$kappa[[1]], s100_999 = kap3b$kappa[[2]], s1000p = kap3b$kappa[[3]])
  ov$offer_public_freeze <- TRUE
  ov$mbi_av_basis <- "covered"
  ov$po_solver <- "anderson"
  cfg$overrides <- ov
  cand_path <- file.path(out_dir, "v03_literature_candidate.R")
  dput(cfg, cand_path, control = c("keepNA", "keepInteger", "niceNames", "showAttributes", "digits17"))
  stopifnot(is.list(cm_params_from_config(cand_path)))
  rm(skel2, bc2, bc3a, bc3b, bc3c); invisible(gc())
}

# ---- Preregistered Sensitivities (prereg Section 6.3, reported only) ----
if (run_part %in% c("sensitivities", "all")) {
  cand_path <- file.path(out_dir, "v03_literature_candidate.R")
  stopifnot(file.exists(cand_path))
  prm_cand <- cm_params_from_config(cand_path)
  x_cand <- c(log(prm_cand$beta_age_values), prm_cand$beta_fpl_eta)
  k_cand <- setNames(unname(prm_cand$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)

  sens_rows <- list()
  run_sens <- function(sid, desc, mod_fn, refit_hh = TRUE, refit_k = TRUE) {
    message(sprintf("[%s] --- Sensitivity: %s (%s) ---", stamp(), sid, desc))
    p_s <- mod_fn(prm_cand)
    skel <- build_rung_skeleton(p_s)
    if (refit_hh) {
      ft <- fit_hh_params(skel, p_s, x_cand, c(rep(log(5), 7), -0.5), c(rep(log(150), 7), 1.5),
                          frozen_ref, fit_eta = TRUE, max_iter = 15L)
      p_s <- ft$prm
      cond_s <- ft$cond; sr_s <- ft$stop_reason
    } else {
      cond_s <- NA_real_; sr_s <- "fixed_hh"
    }
    bc_s <- calibrate_baseline(people, p_s, cl26, skel$plans)
    if (refit_k) {
      kf <- tier1_fit_kappa(people, bc_s$S, bc_s$F, p_s, cl26, firms, crosswalk, offer_spec, k_cand, mode = "holders_drop")
      p_s$offer_kappa_size <- c(lt25 = kf$kappa[[1]], s25_99 = kf$kappa[[1]], s100_999 = kf$kappa[[2]], s1000p = kf$kappa[[3]])
      bc_s$prm <- p_s
    }
    ms <- v03_moments(bc_s$S, bc_s$F, p_s, cl26, bc_s$base_eval, frozen_ref, takeup = TRUE)
    ep <- score_eptc(bc_s, paste0("Sens: ", sid))
    row <- data.table(
      sensitivity = sid,
      description = desc,
      eta = p_s$beta_fpl_eta,
      fpl_hi = p_s$beta_fpl_hi,
      mu_mkt = p_s$mu[["MKT"]],
      budget_frac = p_s$budget_frac,
      log_cons_floor = p_s$log_cons_floor,
      wtp_mode = p_s$offer_wtp_weight_mode,
      public_freeze = isTRUE(p_s$offer_public_freeze),
      beta_28 = p_s$beta_age_values[1],
      beta_46 = p_s$beta_age_values[4],
      beta_63 = p_s$beta_age_values[7],
      kappa_lt100 = p_s$offer_kappa_size[["lt25"]],
      kappa_100_999 = p_s$offer_kappa_size[["s100_999"]],
      kappa_1000p = p_s$offer_kappa_size[["s1000p"]],
      loss_9 = v03_loss(ms$m, frozen_ref),
      tb_inc_slope = ms$m[["tb_inc_slope"]],
      jac_cond = cond_s,
      eptc_d_ins_m = ep$d_insured_m,
      eptc_d_mkt_m = ep$d_mkt_m,
      eptc_d_esi_m = ep$d_esi_m,
      eptc_bench_pct = ep$bench_pct,
      eptc_net_fed_b = ep$net_fed_b,
      eptc_offers_lost_m = ep$offers_lost_m,
      stop_reason = sr_s
    )
    sens_rows[[length(sens_rows) + 1L]] <<- row
    fwrite(rbindlist(sens_rows, fill = TRUE), file.path(out_dir, "sensitivities.csv"))
    rm(skel, bc_s); invisible(gc())
  }

  # 1. beta_fpl_hi = 600 (refit hh in case >400% tier shares shift tau slightly, refit kappa, score eptc_perm)
  run_sens("fpl_hi_600", "Clamp ceiling 600% FPL (vs 400% primary)", function(p) { p$beta_fpl_hi <- 600; p }, refit_hh = TRUE, refit_k = TRUE)
  # 2. mu bracket {0.31, 0.405, 0.50}
  for (mv in c(0.31, 0.405, 0.50)) {
    run_sens(sprintf("mu_%03d", round(mv * 1000)), sprintf("mu MKT/OFF = %.3f", mv),
             function(p) { p$mu[["MKT"]] <- mv; p$mu[["OFF"]] <- mv; p$mu_family[["MKT"]] <- mv; p$mu_family[["OFF"]] <- mv; p },
             refit_hh = TRUE, refit_k = TRUE)
  }
  # 3. budget_frac {0.20, 0.50, Inf} (0.30 is primary)
  for (bfv in c(0.20, 0.50, Inf)) {
    run_sens(paste0("budget_", if (is.infinite(bfv)) "inf" else sprintf("%02d", round(bfv * 100))),
             sprintf("budget_frac = %s", if (is.infinite(bfv)) "Inf" else sprintf("%.2f", bfv)),
             function(p) { p$budget_frac <- bfv; p }, refit_hh = TRUE, refit_k = TRUE)
  }
  # 4. equal worker WTP weight in synthetic firms
  run_sens("wtp_equal", "Equal coworker WTP weight (vs HISIM2)", function(p) { p$offer_wtp_weight_mode <- "equal"; p }, refit_hh = FALSE, refit_k = TRUE)
  # 5. log_cons_floor {500, 2000} (1000 is primary)
  for (fv in c(500, 2000)) {
    run_sens(sprintf("floor_%d", fv), sprintf("log_cons_floor = $%d", fv),
             function(p) { p$log_cons_floor <- fv; p }, refit_hh = TRUE, refit_k = TRUE)
  }
  # 6. offer_public_freeze = FALSE (already Rung 3b, also include in sensitivities table for side-by-side)
  run_sens("public_unfrozen", "offer_public_freeze = FALSE (Rung 3b)", function(p) { p$offer_public_freeze <- FALSE; p }, refit_hh = FALSE, refit_k = FALSE)

  message(sprintf("[%s] All sensitivities written to %s/sensitivities.csv", stamp(), out_dir))
}
