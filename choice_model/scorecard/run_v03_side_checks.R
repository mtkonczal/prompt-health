#!/usr/bin/env Rscript
# =============================================================================
# choice_model/scorecard/run_v03_side_checks.R
# Referee-required Core v0.3 side checks:
#   1. R3b (offer_public_freeze = FALSE) side-by-side Tier 3 scores on the
#      four offer-responsive policies: eptc_perm, eptc_temp, public_option,
#      medicare_buyin (pl119_wr_rd and medikids use offers="none", identical).
#   2. Fixed-offers (offers = "none") decomposition on Core v0.3 for eptc_perm,
#      public_option, and medicare_buyin (including BHP/1332 line on fixed-offer
#      MBI to document old vs. new net federal cost per referee item 3).
#   3. KFF ESI plan design check (referee F4): implied ESI AV on PROMPT
#      ESI-covered spending under D=1733 (primary) vs D=1955 (conditional),
#      plus D=1955 eptc_perm sensitivity (no refit, holding v0.3 params).
#
# Run from repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_v03_side_checks.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
dir.create("results/scorecard_v03", recursive = TRUE, showWarnings = FALSE)
dir.create("results/validation_v2/v03_fit", recursive = TRUE, showWarnings = FALSE)

cfg <- "choice_model/config/v03_literature.R"
sch <- applicable_pct_schedules()
prm_c <- cm_params_from_config(cfg)
bf <- cm_base_file(file = prm_c$base_file)
p_master <- readRDS(bf)

extract_sp <- function(res, pid, arm) {
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                        convention == "esi_priority" & band == "ALL"]
  gc <- function(g) as.numeric(cov[group == g, change][1])
  led <- res$ledger
  bhp <- if (!is.null(led$bhp_1332)) sum(led$bhp_1332$change) else 0
  data.table(
    arm = arm, policy_id = pid,
    d_insured_m = -gc("UN"), d_mkt_m = gc("MKT"), d_esi_m = gc("ESI"),
    d_mcd_m = gc("MCD"), d_off_m = gc("OFF"),
    bench_pct = as.numeric(res$premiums$bench_pct),
    ptc_b = as.numeric(led$ptc$change$total_B),
    mcd_b = as.numeric(led$medicaid$change_B),
    esi_excl_b = -as.numeric(led$esi$revenue_gain_B),
    bhp_1332_b = bhp,
    net_fed_1yr_b = as.numeric(led$net_change_B),
    offers_lost_m = if (!is.null(res$offers) && !is.null(res$offers$offers_lost_m)) as.numeric(res$offers$offers_lost_m) else 0
  )
}

extract_mbi <- function(sol, led, arm) {
  ch <- led$coverage$change_total
  gc <- function(g) if (g %in% names(ch)) as.numeric(ch[[g]]) else 0
  bhp <- if (!is.null(led$bhp_1332)) sum(led$bhp_1332$change) else 0
  data.table(
    arm = arm, policy_id = "medicare_buyin",
    d_insured_m = -gc("UN"), d_mkt_m = gc("MKT"), d_esi_m = gc("ESI"),
    d_mcd_m = gc("MCD"), d_off_m = gc("OFF"), d_mbi_m = gc("MBI"),
    bench_pct = 100 * (unname(sol$factors[["S"]]) - 1),
    ptc_b = as.numeric(led$ptc$change_B),
    mcd_b = as.numeric(led$medicaid_change_B),
    esi_excl_b = -as.numeric(led$esi$revenue_gain_B),
    bhp_1332_b = bhp,
    mbi_pool_b = as.numeric(led$mbi$net_federal_B),
    net_fed_1yr_b = as.numeric(led$net_federal_B),
    mbi_prem = as.numeric(led$mbi$premium),
    offers_lost_m = if (!is.null(sol$offers) && !is.null(sol$offers$passes) && nrow(sol$offers$passes)) {
      as.numeric(tail(sol$offers$passes$offers_lost_m, 1L))
    } else 0
  )
}

# ---- 1. Core v0.3 baseline + offers = "none" decomposition ----
cat(sprintf("[%s] Calibrating Core v0.3 (R3c) baseline...\n", format(Sys.time(), "%H:%M:%S")))
bc_c <- calibrate_baseline(copy(p_master), prm_c, sch$current_law_2026)
bc_c$p_file <- bf

none_rows <- list()
cat(sprintf("[%s] Running Core v0.3 offers=none: eptc_perm...\n", format(Sys.time(), "%H:%M:%S")))
r_ep0 <- score_policy(bc_c, list(label = "ePTC none (v0.3)", sched_scen = sch$enhanced, offers = list(mode = "none")))
none_rows[[1]] <- extract_sp(r_ep0, "eptc_perm", "v03_offers_none")

cat(sprintf("[%s] Running Core v0.3 offers=none: public_option...\n", format(Sys.time(), "%H:%M:%S")))
r_po0 <- score_policy(bc_c, list(label = "PO none (v0.3)", sched_scen = sch$current_law_2026, offers = list(mode = "none"), po = po_config()))
none_rows[[2]] <- extract_sp(r_po0, "public_option", "v03_offers_none")

cat(sprintf("[%s] Running Core v0.3 offers=none: medicare_buyin...\n", format(Sys.time(), "%H:%M:%S")))
pm_c <- cm_params_from_config(cfg, mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0)
B_none <- mbi_setup(bc_c, pm_c, sch$current_law_2026, offers = "none")
ref_n <- mbi_reference(B_none)
sol_n <- mbi_solve(B_none, ref = ref_n)
led_n <- mbi_ledger(B_none, sol_n, ref_n)
none_rows[[3]] <- extract_mbi(sol_n, led_n, "v03_offers_none")

# Also check v0.2.5 offers=none MBI BHP/1332 delta (referee item 3: old without BHP vs new with BHP)
cat(sprintf("[%s] Checking v0.2.5 offers=none MBI BHP/1332 output change...\n", format(Sys.time(), "%H:%M:%S")))
prm_v025 <- cm_params_from_config("choice_model/config/v02_literature.R")
bc_v025 <- calibrate_baseline(copy(p_master), prm_v025, sch$current_law_2026)
bc_v025$p_file <- bf
pm_v025 <- cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0)
B_v025 <- mbi_setup(bc_v025, pm_v025, sch$current_law_2026, offers = "none")
ref_25 <- mbi_reference(B_v025)
sol_25 <- mbi_solve(B_v025, ref = ref_25)
led_25 <- mbi_ledger(B_v025, sol_25, ref_25)
none_rows[[4]] <- extract_mbi(sol_25, led_25, "v025_offers_none_with_bhp")

none_dt <- rbindlist(none_rows, fill = TRUE)
fwrite(none_dt, "results/scorecard_v03/offers_none_decomp_v03.csv")
print(none_dt)
rm(B_none, ref_n, sol_n, led_n, bc_v025, B_v025, ref_25, sol_25, led_25); invisible(gc())

# ---- 2. R3b (offer_public_freeze = FALSE) side-by-side Tier 3 scores ----
cat(sprintf("[%s] Running R3b (offer_public_freeze = FALSE) side-by-side Tier 3...\n", format(Sys.time(), "%H:%M:%S")))
prm_b <- cm_params_from_config(cfg, offer_public_freeze = FALSE)
bc_b <- bc_c
bc_b$prm <- prm_b   # baseline calibration is identical (offers do not enter baseline)

r3b_rows <- list()
for (pid in c("eptc_perm", "eptc_temp", "public_option")) {
  cat(sprintf("[%s]   R3b %s...\n", format(Sys.time(), "%H:%M:%S"), pid))
  spec <- if (pid == "eptc_perm") {
    list(label = "ePTC perm (R3b)", sched_scen = sch$enhanced, offers = list(mode = "perm"))
  } else if (pid == "eptc_temp") {
    list(label = "ePTC temp (R3b)", sched_scen = sch$enhanced, offers = list(mode = "temp"))
  } else {
    list(label = "PO perm (R3b)", sched_scen = sch$current_law_2026, offers = list(mode = "perm"), po = po_config())
  }
  res <- score_policy(bc_b, spec)
  r3b_rows[[length(r3b_rows) + 1L]] <- extract_sp(res, pid, "R3b_unfrozen")
}
cat(sprintf("[%s]   R3b medicare_buyin...\n", format(Sys.time(), "%H:%M:%S")))
pm_b <- cm_params_from_config(cfg, offer_public_freeze = FALSE, mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0)
B_b <- mbi_setup(bc_b, pm_b, sch$current_law_2026, offers = "perm")
ref_b <- mbi_reference(B_b)
sol_b <- mbi_solve(B_b, ref = ref_b)
led_b <- mbi_ledger(B_b, sol_b, ref_b)
r3b_rows[[length(r3b_rows) + 1L]] <- extract_mbi(sol_b, led_b, "R3b_unfrozen")

r3b_dt <- rbindlist(r3b_rows, fill = TRUE)
fwrite(r3b_dt, "results/scorecard_v03/policy_scores_r3b_unfrozen.csv")
print(r3b_dt)
rm(B_b, ref_b, sol_b, led_b); invisible(gc())

# ---- 3. KFF ESI plan design AV check & D = 1955 sensitivity (referee F4) ----
cat(sprintf("[%s] Running KFF ESI AV check (D=1733 vs D=1955) & D=1955 eptc_perm sensitivity...\n", format(Sys.time(), "%H:%M:%S")))
compute_esi_av <- function(prm_x, label) {
  d <- bc_c$S$d
  idx <- which(d$cov_esi_adj == 1)
  S_mat <- bc_c$S$sg$S[idx, , drop = FALSE]
  P_mat <- bc_c$S$sg$P[idx, , drop = FALSE]
  w <- d$wgt[idx]
  pl <- prm_x$esi_plan
  oop_mat <- oop(S_mat, D = pl$D, c0 = 1, c1 = pl$c1, M = pl$M)
  exp_s <- rowSums(P_mat * S_mat)
  exp_o <- rowSums(P_mat * oop_mat)
  av_s <- 1 - sum(w * exp_o) / sum(w * exp_s)
  # Families: single-person deductible schedule applied per person in ESI-covered families
  m <- bc_c$F$fam$mem
  im <- which(m$cov_esi_adj == 1)
  Sp_m <- bc_c$F$fam$Sp[im, , drop = FALSE]
  oop_f <- oop(Sp_m, D = pl$D, c0 = 1, c1 = pl$c1, M = pl$M)
  av_f <- 1 - sum(m$wgt[im] * rowMeans(oop_f)) / sum(m$wgt[im] * rowMeans(Sp_m))
  av_all <- 1 - (sum(w * exp_o) + sum(m$wgt[im] * rowMeans(oop_f))) /
    (sum(w * exp_s) + sum(m$wgt[im] * rowMeans(Sp_m)))
  data.table(design = label, D = pl$D, c1 = pl$c1, M = pl$M,
             av_singles = av_s, av_families_indiv = av_f, av_combined = av_all)
}

prm_1955 <- cm_params_from_config(cfg, esi_plan = list(D = 1955, c1 = 0.20, M = 4573))
av_dt <- rbind(compute_esi_av(prm_c, "KFF_2026_uncond_D1733"),
               compute_esi_av(prm_1955, "KFF_2026_cond_D1955"))
bc_1955 <- calibrate_baseline(copy(p_master), prm_1955, sch$current_law_2026)
bc_1955$p_file <- bf
r_1955 <- score_policy(bc_1955, list(label = "ePTC perm (D=1955)", sched_scen = sch$enhanced, offers = list(mode = "perm")))
ep_1955 <- extract_sp(r_1955, "eptc_perm", "D1955_norefit")
av_dt[, `:=`(eptc_d_ins_m = c(NA_real_, ep_1955$d_insured_m),
             eptc_d_mkt_m = c(NA_real_, ep_1955$d_mkt_m),
             eptc_d_esi_m = c(NA_real_, ep_1955$d_esi_m),
             eptc_net_fed_b = c(NA_real_, ep_1955$net_fed_1yr_b),
             eptc_offers_lost_m = c(NA_real_, ep_1955$offers_lost_m))]
fwrite(av_dt, "results/validation_v2/v03_fit/esi_plan_design_check.csv")
print(av_dt)
cat("DONE run_v03_side_checks.R\n")
