#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v035_phase3_po.R
# Phase 3 Public Option Runner:
#   1. Attribution ladder (E0_R3b, E0_R3c ref, E1, E2a, E2b, E3b, E4_r0_conv)
#      using unmodified score_policy().
#   2. Primary 10-year r_w persistence path + preregistered persistence
#      sensitivities (abraham_r_est, ex2_boundA/B, vistnes_strict/paired A,
#      bds_replacement) using precomputed immutable PO base objects &
#      warm-started phi (self-verified <1e-6 against score_policy() on E4_r0_conv).
# Saves every completed rung and year immediately to results/validation_v2/v035/.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) {
  source(f)
}

out_dir <- file.path(root, "results/validation_v2/v035")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
ladder_csv <- file.path(out_dir, "ladder_v035_po.csv")
paths_csv  <- file.path(out_dir, "persistence_paths_v035_po.csv")
psens_csv  <- file.path(out_dir, "persistence_sensitivities_v035_po.csv")

upsert_csv <- function(dt, path, key_cols) {
  if (file.exists(path)) {
    old <- fread(path, colClasses = list(character = intersect(c("policy_id", "rung", "arm", "note"), names(dt))))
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

extract_po_row <- function(res, rung, elapsed_s, note = "") {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  get_c <- function(g) { v <- cov[group == g, change]; if (length(v) == 1L) as.numeric(v) else 0 }
  cy <- res$ledger$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  ptc_g <- get_cy("^PTC gross")
  mcd_b <- as.numeric(res$ledger$medicaid$change_B)
  esi_b <- -as.numeric(res$ledger$esi$revenue_gain_B)
  bhp_b <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b  <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net_b <- get_cy("^Net federal cost")
  on_b  <- if (!is.null(res$ledger$esi$on_budget_gain_B)) -as.numeric(res$ledger$esi$on_budget_gain_B) else NA_real_
  off_b <- if (!is.null(res$ledger$esi$off_budget_gain_B)) -as.numeric(res$ledger$esi$off_budget_gain_B) else NA_real_
  data.table(
    policy_id = "public_option", rung = rung,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"), d_mbi_m = 0,
    offers_lost_m = as.numeric(res$offers$offers_lost_m),
    offers_gained_m = if (!is.null(res$offers$passes) && "gained_m" %in% names(res$offers$passes)) as.numeric(tail(res$offers$passes$gained_m, 1L)) else 0,
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_gross_b = ptc_g, mcd_fed_b = mcd_b, esi_excl_b = esi_b,
    esi_on_budget_b = on_b, esi_off_budget_b = off_b,
    bhp_1332_b = bhp_b, po_net_b = po_b, mbi_pool_b = 0, net_fed_b = net_b,
    cov_cons_m = sum(cov$change),
    ledger_residual_b = net_b - (ptc_g + mcd_b + esi_b + bhp_b + po_b),
    outer_passes = if (!is.null(res$offers$passes)) nrow(res$offers$passes) else NA_integer_,
    outer_gap = if (!is.null(res$offers$outer_gap)) as.numeric(res$offers$outer_gap) else NA_real_,
    elapsed_s = round(elapsed_s, 1),
    note = note
  )
}

sch <- applicable_pct_schedules()
prm_v03 <- cm_params_from_config(file.path(root, "choice_model/config/v03_literature.R"))
bf <- cm_base_file(root, prm_v03$base_file)
p_master <- readRDS(bf)
r_w   <- 1 - 1.50 / 84.9 - 0.73 / (100 - 84.9)
r_est <- 1 - 3.45 / (46.38 + 3.45) - 1.10 / (49.08 + 1.10)
bds <- fread(file.path(root, "choice_model/data/bds_firm_deaths_2017_2022.csv"))[period == "2017-2022"]
delta_s <- setNames(bds$emp_death_rate[match(c("lt25", "s25_99", "s100_999", "s1000p"), bds$size_bin)],
                    c("lt25", "s25_99", "s100_999", "s1000p"))

cat("[P3-PO] Calibrating Core v0.3 baseline once...\n")
t_cal <- proc.time()[["elapsed"]]
bc0 <- calibrate_baseline(copy(p_master), prm_v03, sch$current_law_2026)
bc0$p_file <- bf
cat(sprintf("[P3-PO] Baseline calibrated in %.1fs (R0 = %.6f)\n", proc.time()[["elapsed"]] - t_cal, bc0$R0))

bc_with <- function(...) {
  ov <- list(...)
  bc <- bc0; bc$prm <- bc0$prm
  for (k in names(ov)) bc$prm[[k]] <- ov[[k]]
  bc
}

# Record verified E0_R3c from scorecard_v03
v03_po <- fread(file.path(root, "results/scorecard_v03/policy_scores.csv"))[policy_id == "public_option"]
upsert_csv(data.table(
  policy_id = "public_option", rung = "E0_R3c",
  d_insured_m = v03_po$d_insured_m, d_mkt_m = v03_po$d_mkt_m, d_esi_m = v03_po$d_esi_m,
  d_mcd_m = v03_po$d_mcd_m, d_off_m = v03_po$d_off_m, d_mbi_m = 0,
  offers_lost_m = v03_po$offers_lost_m, offers_gained_m = NA_real_,
  bench_pct = v03_po$bench_pct, ptc_gross_b = v03_po$ptc_gross_b,
  mcd_fed_b = v03_po$mcd_fed_b, esi_excl_b = v03_po$esi_excl_b,
  esi_on_budget_b = NA_real_, esi_off_budget_b = NA_real_,
  bhp_1332_b = v03_po$bhp_1332_b, po_net_b = v03_po$po_net_b, mbi_pool_b = 0,
  net_fed_b = v03_po$net_fed_1yr_b, cov_cons_m = 0, ledger_residual_b = v03_po$ledger_residual_b,
  outer_passes = 2L, outer_gap = NA_real_, elapsed_s = v03_po$elapsed_s,
  note = "Locked Core v0.3 R3c (from verified scorecard_v03)"
), ladder_csv, c("policy_id", "rung"))

# ---- 1. Static Attribution Ladder on Public Option (exact unmodified score_policy) ----
# Note: E3b is purely fiscal on E2b; compute E3b via ledger_compute() on E2b's solved eval AND verify full score_policy() on E4_r0_conv!
po_rungs <- list(
  E0_R3b     = list(ov = list(offer_public_freeze = FALSE), note = "Core v0.3 R3b (public offers unfrozen, legacy 2-pass)"),
  E1         = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE), note = "+ E1 nonworker COW0/PEMLR5-7 freeze"),
  E2a        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_only"), note = "+ E2a unmatched priv dWbar donor impute"),
  E2b        = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0"), note = "+ E2b unmatched priv dWbar+P0 donor impute"),
  E4_r0_conv = list(ov = list(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE, offer_unmatched_priv_impute = "dw_and_p0",
                              ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE,
                              offer_outer_tol = 1e-8),
                    note = "Long-run limit r=0 jointly converged (outer_tol=1e-8, E3b active)")
)

done_po <- if (file.exists(ladder_csv)) fread(ladder_csv) else data.table(policy_id = character(), rung = character())
e4_ref_row <- NULL
for (rg in names(po_rungs)) {
  if (nrow(done_po[policy_id == "public_option" & rung == rg]) > 0L) {
    cat(sprintf("[P3-PO] Skipping already-saved public_option | %s\n", rg))
    if (rg == "E4_r0_conv") e4_ref_row <- done_po[policy_id == "public_option" & rung == rg][1]
    next
  }
  cat(sprintf("\n[P3-PO] Running public_option | %s...\n", rg))
  t0 <- proc.time()[["elapsed"]]
  bc_r <- do.call(bc_with, po_rungs[[rg]]$ov)
  inc <- if (rg == "E2b") c("state", "eval") else character(0)
  res <- score_policy(bc_r, list(label = paste("public_option", rg), sched_scen = sch$current_law_2026,
                                 offers = list(mode = "perm"), po = po_config()), include = inc)
  el <- proc.time()[["elapsed"]] - t0
  row <- extract_po_row(res, rg, el, note = po_rungs[[rg]]$note)
  if (abs(row$cov_cons_m) >= 1e-12) warning(sprintf("PO %s: |cov_cons_m| = %.3e", rg, abs(row$cov_cons_m)), call. = FALSE)
  stopifnot(abs(row$cov_cons_m) < 1e-11, abs(row$ledger_residual_b) < 1e-9)
  upsert_csv(row, ladder_csv, c("policy_id", "rung"))
  cat(sprintf("  -> PO %s: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM bench=%+.2f%% net=$%+.2fB cons=%+.2e (%.1fs)\n",
              rg, row$d_insured_m, row$d_esi_m, row$offers_lost_m, row$bench_pct, row$net_fed_b, row$cov_cons_m, el))
  if (rg == "E4_r0_conv") e4_ref_row <- row

  # Compute exact fiscal-only E3b on solved E2b state (zero coverage/premium change by construction)
  if (rg == "E2b") {
    bc_e3 <- bc_with(offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
                     offer_unmatched_priv_impute = "dw_and_p0",
                     ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE, ledger_holder2_mtr = FALSE)
    fac_2 <- res$premiums$factors_scen
    ptc_2 <- proj_ptc_full(res$state$S, res$state$F, bc_e3$prm, res$state$V0, sch$current_law_2026, fac_2, res$offers$drop_vectors)
    led_3 <- ledger_compute(bc_e3, res$state, res$eval, fac_2, res$offers$drop_vectors, sch$current_law_2026, ptc_2)
    res_e3 <- res; res_e3$ledger <- led_3
    row_e3 <- extract_po_row(res_e3, "E3b", 1.0, note = "+ E3b OASDI cap proration (fiscal-only on E2b; E3a refused on PO per S12/SPO12 guard)")
    stopifnot(abs(row_e3$ledger_residual_b) < 1e-9)
    upsert_csv(row_e3, ladder_csv, c("policy_id", "rung"))
    cat(sprintf("  -> PO E3b (fiscal): esi_excl=$%+.3fB (on=$%+.3fB, off=$%+.3fB) net=$%+.3fB\n",
                row_e3$esi_excl_b, row_e3$esi_on_budget_b, row_e3$esi_off_budget_b, row_e3$net_fed_b))
  }
}

# ---- 2. Precompute immutable Public Option base objects once for all 10-year persistence paths ----
cat("\n[P3-PO] Precomputing immutable PO state, gain universe, and base WTP once...\n")
t_pre <- proc.time()[["elapsed"]]
prm_po0 <- bc_with(
  offer_public_freeze = TRUE, offer_nonworker_freeze = TRUE,
  offer_unmatched_priv_impute = "dw_and_p0",
  ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE,
  ledger_holder2_mtr = FALSE, offer_outer_tol = 1e-8
)$prm
prm_po0$offer_temp_mult[] <- 1
po_cfg <- po_config()
S_po <- po_attach_singles(bc0$S, po_cfg, bc0$b0$L)
F_po <- po_attach_families(bc0$F, po_cfg, bc0$b0$L)
V0_po <- bc0$V0
firms_p <- readRDS(file.path(root, prm_po0$synthetic_firms_file))
h_p <- eo_firm_rates(copy(bc0$holders), firms_p)
gain_po <- eo_gain_universe(S_po, F_po, p_master, prm_po0, bc0$plans)
gain_po$base <- p2_gain_base(gain_po, bc0, same_world = TRUE, po = TRUE)
gain_po$nh <- eo_gain_cells(gain_po$nh, h_p, prm_po0)
w_base_po <- eo_wtp(bc0$S, bc0$F, bc0$V0, prm_po0, sch$current_law_2026, bc0$phi_base)
wb_po <- c(w_base_po$s[h_p[src == "s", row]], w_base_po$f1[h_p[src == "f1", row]], w_base_po$f2[h_p[src == "f2", row]])
ord_p <- c(which(h_p$src == "s"), which(h_p$src == "f1"), which(h_p$src == "f2"))
w0_nh_po <- eo_wtp(gain_po$base$S, gain_po$base$F, gain_po$base$V0, prm_po0, sch$current_law_2026, bc0$phi_base, targets = gain_po$nh)
wb_nh_po <- ifelse(gain_po$nh$src == "s", w0_nh_po$s[gain_po$nh$row],
                   ifelse(gain_po$nh$src == "f1", w0_nh_po$f1[gain_po$nh$row], w0_nh_po$f2[gain_po$nh$row]))
chg_s0 <- rep(FALSE, nrow(bc0$S$d)); chg_h0 <- rep(FALSE, nrow(bc0$F$fam$hiu))
cov_base_p <- p2_coverage(bc0$S, bc0$F, bc0$base_eval, chg_s0, chg_h0)
ss_po <- list(S = gain_po$S, F = gain_po$F, V0 = gain_po$V0, fast_path = TRUE,
              chg_s = chg_s0, chg_h = chg_h0, esi_fixed_offers = list(S = S_po, F = F_po))
cat(sprintf("[P3-PO] PO precompute complete in %.1fs\n", proc.time()[["elapsed"]] - t_pre))

solve_po_year <- function(prm_r, P_prev, P0_override, phi_start, rung_label, note_str) {
  bc_r <- bc0; bc_r$prm <- prm_r
  kappa_p <- eo_kappa(prm_r, "perm")
  phi <- phi_start; last_resp <- NULL; last_dv <- NULL; outer_gap <- NA_real_; outer_conv <- FALSE
  lp <- NULL; pass_cnt <- 0L
  ty <- proc.time()[["elapsed"]]
  for (pass in seq_len(prm_r$offer_outer_maxit)) {
    w_s <- eo_wtp(S_po, F_po, V0_po, prm_r, sch$current_law_2026, phi)
    ws <- c(w_s$s[h_p[src == "s", row]], w_s$f1[h_p[src == "f1", row]], w_s$f2[h_p[src == "f2", row]])
    dW <- numeric(nrow(h_p)); dW[ord_p] <- ws - wb_po
    w1 <- eo_wtp(gain_po$S, gain_po$F, gain_po$V0, prm_r, sch$current_law_2026, phi, targets = gain_po$nh)
    dWn <- ifelse(gain_po$nh$src == "s", w1$s[gain_po$nh$row],
                  ifelse(gain_po$nh$src == "f1", w1$f1[gain_po$nh$row], w1$f2[gain_po$nh$row])) - wb_nh_po
    resp <- eo_offer_response(h_p, gain_po$nh, dW, dWn, firms = firms_p, prm = prm_r, kappa = kappa_p,
                              P_prev = P_prev, P0_override = P0_override)
    hd <- resp$holders; nhp <- resp$gainers
    if (!is.null(last_resp)) {
      outer_gap <- max(max(abs(hd$d - last_resp$holders$d)), max(abs(hd$P_eff - last_resp$holders$P_eff)),
                       max(abs(nhp$g - last_resp$gainers$g)), max(abs(nhp$P_eff - last_resp$gainers$P_eff)))
      if (pass %% 3L == 0L || outer_gap < prm_r$offer_outer_tol) {
        cat(sprintf("    [%s pass %d] outer_gap=%.2e (tol=%.0e)\n", rung_label, pass, outer_gap, prm_r$offer_outer_tol))
        flush.console()
      }
      if (outer_gap < prm_r$offer_outer_tol) { outer_conv <- TRUE; break }
    }
    dv <- eo_drop_vectors(rbind(hd[, .(src, row, d)], nhp[, .(src, row, d = 1 - g)]), gain_po$S, gain_po$F)
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, gain_po$V0, dv)
    lp <- solve_premiums(gain_po$S, gain_po$F, prm_r, sch$current_law_2026, bc0$R0, verbose = FALSE, eval_fun = ef, base = bc0$base_eval, b0 = bc0$b0)
    last_resp <- resp; last_dv <- dv; pass_cnt <- pass
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  stopifnot(outer_conv)
  fac <- if (!is.null(lp$factors)) lp$factors else tier_factor(lp$phi)
  cov_s <- p2_coverage(gain_po$S, gain_po$F, lp, chg_s0, chg_h0)
  cov <- merge(cov_base_p[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)],
               cov_s[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
               by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
  cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
  ct <- cov[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  get_c <- function(g) { v <- ct[group == g, change]; if (length(v)) as.numeric(v) else 0 }
  ptc_f <- proj_ptc_full(gain_po$S, gain_po$F, prm_r, gain_po$V0, sch$current_law_2026, fac, last_dv)
  led <- ledger_compute(bc_r, ss_po, lp, fac, last_dv, sch$current_law_2026, ptc_f)
  cy <- led$cy
  get_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) as.numeric(cy$change_B[i[1]]) else NA_real_ }
  sum_cy <- function(pat) { i <- grep(pat, cy$line, ignore.case = TRUE); if (length(i)) sum(as.numeric(cy$change_B[i])) else 0 }
  ptc_g <- get_cy("^PTC gross"); mcd_b <- as.numeric(led$medicaid$change_B)
  esi_b <- -as.numeric(led$esi$revenue_gain_B)
  bhp_b <- sum_cy("^Basic Health Program PTC component|^Section 1332 pass-through proxy")
  po_b  <- sum_cy("^Public plan backstop|^Public plan start-up outlay")
  net_b <- get_cy("^Net federal cost")
  el_t <- proc.time()[["elapsed"]] - ty
  row <- data.table(
    policy_id = "public_option", rung = rung_label,
    d_insured_m = -get_c("UN"), d_mkt_m = get_c("MKT"), d_esi_m = get_c("ESI"),
    d_mcd_m = get_c("MCD"), d_off_m = get_c("OFF"), d_mbi_m = 0,
    offers_lost_m = sum(last_resp$holders$wgt * last_resp$holders$d) / 1e6,
    offers_gained_m = sum(last_resp$gainers$wgt * last_resp$gainers$g) / 1e6,
    bench_pct = 100 * (unname(fac[["S"]]) / unname(bc0$factors_base[["S"]]) - 1),
    ptc_gross_b = ptc_g, mcd_fed_b = mcd_b, esi_excl_b = esi_b,
    esi_on_budget_b = -as.numeric(led$esi$on_budget_gain_B),
    esi_off_budget_b = -as.numeric(led$esi$off_budget_gain_B),
    bhp_1332_b = bhp_b, po_net_b = po_b, mbi_pool_b = 0, net_fed_b = net_b,
    cov_cons_m = sum(ct$change),
    ledger_residual_b = net_b - (ptc_g + mcd_b + esi_b + bhp_b + po_b),
    outer_passes = pass_cnt, outer_gap = outer_gap, elapsed_s = round(el_t, 1),
    note = note_str
  )
  list(row = row, P_state = last_resp$P_state, P0_state = last_resp$P0_state, fac = fac)
}

# Self-verify solve_po_year() at r = NULL against unmodified score_policy() E4_r0_conv (< 1e-6)
cat("[P3-PO] Self-verifying cached PO solver against score_policy() E4_r0_conv...\n")
chk_po <- solve_po_year(prm_po0, NULL, NULL, bc0$phi_base, "verify_r0", "verify")
diff_po <- max(abs(chk_po$row$d_insured_m - e4_ref_row$d_insured_m),
               abs(chk_po$row$d_esi_m - e4_ref_row$d_esi_m),
               abs(chk_po$row$offers_lost_m - e4_ref_row$offers_lost_m),
               abs(chk_po$row$net_fed_b - e4_ref_row$net_fed_b))
cat(sprintf("  [VERIFY PO cached vs score_policy] max diff = %.3e\n", diff_po))
stopifnot(diff_po < 1e-6)

po_r_arms <- list(
  primary_rw            = list(r = r_w, tol = 1e-8, note = "Primary employee-weighted Abraham r_w=0.933988"),
  abraham_r_est         = list(r = r_est, tol = 1e-8, note = "Abraham Ex 1 establishment-pooled (0.908844, strict 1e-8)"),
  abraham_ex2_boundA    = list(r = c(lt25 = 0.872919, s25_99 = 0.867028, s100_999 = 0.867028, s1000p = 0.867028),
                               tol = 1e-4, note = "Synthetic Ex 2 (<50 on lt25 only; 50+ on 25+)"),
  abraham_ex2_boundB    = list(r = c(lt25 = 0.872919, s25_99 = 0.872919, s100_999 = 0.867028, s1000p = 0.867028),
                               tol = 1e-4, note = "Synthetic Ex 2 (<50 on lt25+s25_99; 50+ on 100+)"),
  vistnes_strict_boundA = list(r = c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0),
                               tol = 1e-4, note = "Vistnes <=50 (0.799 on lt25; strict r=0 on 25+)"),
  vistnes_paired_boundA = list(r = c(lt25 = 0.799, s25_99 = r_w, s100_999 = r_w, s1000p = r_w),
                               tol = 1e-4, note = "Vistnes <=50 (0.799 on lt25; paired r_w on 25+)"),
  bds_replacement       = list(r = (1 - delta_s) * r_w, tol = 1e-4, note = "BDS constant-mass replacement (1 - delta_s) * r_w")
)

po_primary_dt <- NULL
po_rest_1e8_dt <- NULL
use_1e4_po <- TRUE

for (anm in names(po_r_arms)) {
  tol_a <- if (po_r_arms[[anm]]$tol < 1e-4 || !use_1e4_po) 1e-8 else po_r_arms[[anm]]$tol
  cat(sprintf("\n[P3-PO] Running Public Option 10-yr persistence path (%s, tol=%.0e)...\n", anm, tol_a))
  t0 <- proc.time()[["elapsed"]]
  prm_a <- prm_po0; prm_a$offer_persistence_r <- po_r_arms[[anm]]$r; prm_a$offer_outer_tol <- tol_a
  P_prev <- NULL; P0_ov <- NULL; phi_st <- bc0$phi_base
  yr_list <- vector("list", 10L)
  for (t in 1:10) {
    res_t <- solve_po_year(prm_a, P_prev, P0_ov, phi_st,
                           sprintf("E4_%s_y%d", anm, t), po_r_arms[[anm]]$note)
    P_prev <- res_t$P_state
    if (is.null(P0_ov)) P0_ov <- res_t$P0_state
    phi_st <- res_t$fac
    r_t <- copy(res_t$row); r_t[, `:=`(arm = anm, year = t, in_force = TRUE, outer_tol = tol_a)]
    if (abs(r_t$cov_cons_m) >= 1e-12) warning(sprintf("PO %s yr %d: |cov_cons_m| = %.3e", anm, t, abs(r_t$cov_cons_m)), call. = FALSE)
    stopifnot(abs(r_t$cov_cons_m) < 1e-11, abs(r_t$ledger_residual_b) < 1e-9, r_t$outer_gap < tol_a)
    yr_list[[t]] <- r_t
    if (anm == "primary_rw") upsert_csv(r_t, paths_csv, c("policy_id", "arm", "year"))
    cat(sprintf("  -> PO %s yr %2d: dIns=%+.3fM dESI=%+.3fM offLost=%.3fM bench=%+.2f%% net=$%+.2fB gap=%.2e (%.0fs)\n",
                anm, t, r_t$d_insured_m, r_t$d_esi_m, r_t$offers_lost_m, r_t$bench_pct, r_t$net_fed_b, r_t$outer_gap, r_t$elapsed_s))
  }
  el <- proc.time()[["elapsed"]] - t0
  yr_dt <- rbindlist(yr_list)
  if (anm == "primary_rw") {
    po_primary_dt <- copy(yr_dt)
    for (yr in c(1L, 3L, 5L, 10L)) {
      r_sv <- copy(yr_dt[year == yr, setdiff(names(yr_dt), c("arm", "year", "in_force", "outer_tol")), with = FALSE])
      r_sv[, rung := sprintf("E4_persist_rw_y%d", yr)]
      upsert_csv(r_sv, ladder_csv, c("policy_id", "rung"))
    }
    avg_row <- yr_dt[, .(
      policy_id = "public_option", rung = "E4_persist_rw_10yr_avg",
      d_insured_m = mean(d_insured_m), d_mkt_m = mean(d_mkt_m), d_esi_m = mean(d_esi_m),
      d_mcd_m = mean(d_mcd_m), d_off_m = mean(d_off_m), d_mbi_m = 0,
      offers_lost_m = mean(offers_lost_m), offers_gained_m = mean(offers_gained_m),
      bench_pct = mean(bench_pct), ptc_gross_b = mean(ptc_gross_b), mcd_fed_b = mean(mcd_fed_b),
      esi_excl_b = mean(esi_excl_b), esi_on_budget_b = mean(esi_on_budget_b),
      esi_off_budget_b = mean(esi_off_budget_b), bhp_1332_b = mean(bhp_1332_b),
      po_net_b = mean(po_net_b), mbi_pool_b = 0, net_fed_b = mean(net_fed_b),
      cov_cons_m = max(abs(cov_cons_m)), ledger_residual_b = max(abs(ledger_residual_b)),
      outer_passes = as.integer(round(mean(outer_passes))), outer_gap = max(outer_gap),
      elapsed_s = round(el, 1), note = "10-yr fixed-2026-economy avg (primary r_w)"
    )]
    upsert_csv(avg_row, ladder_csv, c("policy_id", "rung"))
  } else {
    rv <- po_r_arms[[anm]]$r
    out_r <- data.table(
      policy_id = "public_option", arm = anm, outer_tol = tol_a,
      r_lt25 = if (length(rv) == 1L) rv else rv[["lt25"]],
      r_s25_99 = if (length(rv) == 1L) rv else rv[["s25_99"]],
      r_s100_999 = if (length(rv) == 1L) rv else rv[["s100_999"]],
      r_s1000p = if (length(rv) == 1L) rv else rv[["s1000p"]],
      y1_d_ins_m = yr_dt[year == 1L, d_insured_m], y1_d_esi_m = yr_dt[year == 1L, d_esi_m],
      y1_off_lost_m = yr_dt[year == 1L, offers_lost_m], y1_net_fed_b = yr_dt[year == 1L, net_fed_b],
      y3_d_ins_m = yr_dt[year == 3L, d_insured_m], y3_d_esi_m = yr_dt[year == 3L, d_esi_m],
      y3_off_lost_m = yr_dt[year == 3L, offers_lost_m], y3_net_fed_b = yr_dt[year == 3L, net_fed_b],
      y5_d_ins_m = yr_dt[year == 5L, d_insured_m], y5_d_esi_m = yr_dt[year == 5L, d_esi_m],
      y5_off_lost_m = yr_dt[year == 5L, offers_lost_m], y5_net_fed_b = yr_dt[year == 5L, net_fed_b],
      y10_d_ins_m = yr_dt[year == 10L, d_insured_m], y10_d_esi_m = yr_dt[year == 10L, d_esi_m],
      y10_off_lost_m = yr_dt[year == 10L, offers_lost_m], y10_net_fed_b = yr_dt[year == 10L, net_fed_b],
      avg10_d_ins_m = mean(yr_dt$d_insured_m), avg10_d_mkt_m = mean(yr_dt$d_mkt_m),
      avg10_d_esi_m = mean(yr_dt$d_esi_m), avg10_d_mcd_m = mean(yr_dt$d_mcd_m),
      avg10_d_off_m = mean(yr_dt$d_off_m), avg10_off_lost_m = mean(yr_dt$offers_lost_m),
      avg10_bench_pct = mean(yr_dt$bench_pct), avg10_net_fed_b = mean(yr_dt$net_fed_b),
      max_cons_m = max(abs(yr_dt$cov_cons_m)), max_outer_gap = max(yr_dt$outer_gap, na.rm = TRUE),
      elapsed_s = round(el, 1), note = po_r_arms[[anm]]$note
    )
    upsert_csv(out_r, psens_csv, c("policy_id", "arm"))

    # Opus/Codex paired 1e-8 vs 1e-4 accuracy audit on PO abraham_r_est
    if (anm == "abraham_r_est") {
      po_rest_1e8_dt <- copy(yr_dt)
      cat("\n[P3-PO] Running paired 1e-4 accuracy check on PO abraham_r_est...\n")
      prm_chk <- prm_po0; prm_chk$offer_persistence_r <- r_est; prm_chk$offer_outer_tol <- 1e-4
      Pp <- NULL; P0c <- NULL; phc <- bc0$phi_base
      chk_list <- vector("list", 10L)
      for (t in 1:10) {
        rt <- solve_po_year(prm_chk, Pp, P0c, phc, sprintf("chk_1e4_y%d", t), "1e-4 audit")
        Pp <- rt$P_state; if (is.null(P0c)) P0c <- rt$P0_state; phc <- rt$fac
        chk_list[[t]] <- copy(rt$row)[, year := t]
      }
      chk_dt <- rbindlist(chk_list)
      metrics <- c("d_insured_m", "d_mkt_m", "d_esi_m", "d_mcd_m", "d_off_m", "offers_lost_m", "net_fed_b")
      audit_po <- rbindlist(lapply(metrics, function(m) {
        err <- max(abs(chk_dt[[m]] - po_rest_1e8_dt[[m]]))
        dist <- max(abs(po_rest_1e8_dt[[m]] - po_primary_dt[[m]]))
        data.table(policy_id = "public_option", arm = "abraham_r_est", metric = m,
                   max_abs_diff_1e4_vs_1e8 = err, max_dist_from_primary = dist,
                   pct_of_dist = if (dist > 0) 100 * err / dist else 0,
                   pass_1pct = (dist == 0) || (err <= 0.01 * dist))
      }))
      fwrite(audit_po, file.path(out_dir, "tol_audit_v035_po.csv"))
      print(audit_po)
      use_1e4_po <- all(audit_po$pass_1pct)
      cat(sprintf("[P3-PO] Paired 1e-4 audit pass_1pct = %s -> remaining secondary arms tol = %.0e\n",
                  use_1e4_po, if (use_1e4_po) 1e-4 else 1e-8))
    }
  }
}

cat("\n[P3-PO] DONE.\n")
