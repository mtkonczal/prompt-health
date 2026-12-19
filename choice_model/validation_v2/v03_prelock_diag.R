# =============================================================================
# choice_model/validation_v2/v03_prelock_diag.R
# Referee-requested pre-lock diagnostics on locked choice_model/config/v03_literature.R:
#   1. Committed-tree reproduction of R3c Tier 1 moments + eptc_perm vs ladder.csv.
#   2. Parameter SEs & 95% CIs from jacobian_9x8.csv + eptc_perm at eta +/- 1.96 SE.
#   3. eptc_perm R2 vs R3a vs R3c coverage change by FPL band (<138, 138-250, 250-400, >400).
#   4. offers_lost_m 4-way split (matched private, unmatched private PEIO1COW 4-5,
#      unmatched public PEIO1COW 1-3, remaining unmatched PEIO1COW 0/6-8) + composition
#      of the 5.54M non-1-5 unmatched holders.
#   5. Zero-alpha share cross-tabulated by |ln(fpl_proj / fpl)| in Tebaldi universe.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/v03_prelock_diag.R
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
stopifnot(tier1_enable_gnl_kernel())

out_dir <- "results/validation_v2/v03_fit"
prm3 <- cm_params_from_config("choice_model/config/v03_literature.R")
prm0 <- cm_params_from_config("choice_model/config/v02_literature.R")
bf <- cm_base_file(file = prm3$base_file)
people <- readRDS(bf)
firms <- readRDS(prm3$synthetic_firms_file)
sch <- applicable_pct_schedules()
cl26 <- sch$current_law_2026

# 1. Parameter SEs from (J'J)^-1
J_dt <- fread(file.path(out_dir, "jacobian_9x8.csv"))
J <- as.matrix(J_dt[, -1, with = FALSE]); rownames(J) <- J_dt$moment
cov_p <- solve(crossprod(J))
se_p <- sqrt(diag(cov_p))
est_p <- c(log(prm3$beta_age_values), prm3$beta_fpl_eta)
se_tbl <- data.table(
  param = colnames(J),
  estimate = est_p,
  se = se_p,
  ci_lo = est_p - 1.96 * se_p,
  ci_hi = est_p + 1.96 * se_p,
  level_est = c(prm3$beta_age_values, prm3$beta_fpl_eta)
)
fwrite(se_tbl, file.path(out_dir, "parameter_se.csv"))
print(se_tbl)

# 2. Frozen reference & zero-alpha vs |ln(fpl_proj / fpl)| cross-tab
bc0 <- calibrate_baseline(people, prm0, cl26)
frozen_ref <- v03_build_frozen_ref(bc0$S, bc0$F, bc0$base_eval, prm_ref = prm0)
sp0 <- frozen_ref$sp; sp1 <- sp0; sp1$C[, "mS"] <- sp1$C[, "mS"] + V025_TB_SHOCK
al_s <- -(cm_base_utility(bc0$S$d, prm0, sp1, bc0$S$mom)[frozen_ref$s_idx, "mS"] -
          cm_base_utility(bc0$S$d, prm0, sp0, bc0$S$mom)[frozen_ref$s_idx, "mS"]) / 0.120
fp0 <- frozen_ref$fp; fp1 <- fp0; fp1$C[, "mS"] <- fp1$C[, "mS"] + V025_TB_SHOCK * frozen_ref$n_mkt_mS
al_f <- (-(fm_base_utility(bc0$F$fam, prm0, fp1, bc0$F$mom)[, "mS"] -
           fm_base_utility(bc0$F$fam, prm0, fp0, bc0$F$mom)[, "mS"]) / (0.120 * pmax(frozen_ref$n_mkt_mS, 1)))[frozen_ref$m_h]
fpl_ann <- c(bc0$S$d$fpl[frozen_ref$s_idx], bc0$F$fam$hiu$fpl[frozen_ref$m_h])
fpl_pr <- c(frozen_ref$s_fpl, frozen_ref$m_fpl)
w_tb <- c(frozen_ref$s_w, frozen_ref$m_w)
al_tb <- c(al_s, al_f)
ratio_abs <- ifelse(fpl_ann > 0, abs(log(fpl_pr / fpl_ann)), Inf)
zdt <- data.table(w = w_tb, zero_alpha = !(is.finite(al_tb) & al_tb > 0),
                  gap_bin = fcase(ratio_abs < 1e-6, "0_exact_match",
                                  ratio_abs < 0.25, "1_lt_0.25",
                                  ratio_abs < 0.75, "2_0.25_0.75",
                                  default = "3_ge_0.75_or_zero_ann"))
ztab <- zdt[, .(mkt_w_m = sum(w) / 1e6, share_of_univ = sum(w) / sum(w_tb),
                zero_alpha_share = sum(w[zero_alpha]) / sum(w),
                share_of_all_zero = sum(w[zero_alpha]) / sum(w_tb[zdt$zero_alpha])), by = gap_bin][order(gap_bin)]
fwrite(ztab, file.path(out_dir, "zero_alpha_by_fpl_gap.csv"))
print(ztab)
rm(bc0); invisible(gc())

# 3. Committed-tree R3c verification + offers_lost_m 4-way split + FPL-band breakdown
bc3 <- calibrate_baseline(people, prm3, cl26)
bc3$p_file <- bf
m3 <- v03_moments(bc3$S, bc3$F, prm3, cl26, bc3$base_eval, frozen_ref, takeup = TRUE)
lad <- fread(file.path(out_dir, "ladder.csv"))
r3c_lad <- lad[rung == "R3c_v03_candidate"]

res3 <- score_policy(bc3, list(label = "v0.3 locked eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")))
c_all <- res3$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority"]
c_tot <- c_all[band == "ALL"]
d_ins <- -c_tot[group == "UN", change]
d_esi <- c_tot[group == "ESI", change]
d_mkt <- c_tot[group == "MKT", change]
cat(sprintf("Committed-tree R3c diff vs ladder.csv: dIns %.2e, dMKT %.2e, dESI %.2e, loss9 %.2e\n",
            abs(d_ins - r3c_lad$eptc_d_ins_m), abs(d_mkt - r3c_lad$eptc_d_mkt_m),
            abs(d_esi - r3c_lad$eptc_d_esi_m), abs(v03_loss(m3$m, frozen_ref) - r3c_lad$loss_9)))
stopifnot(abs(d_ins - r3c_lad$eptc_d_ins_m) < 1e-10, abs(d_esi - r3c_lad$eptc_d_esi_m) < 1e-10)

# FPL band breakdown for R3c and R2 (re-run R2 quickly for R2->R3a attribution by FPL band)
fpl_r3c <- dcast(c_all[band != "ALL"], band ~ group, value.var = "change")
fpl_r3c[, `:=`(rung = "R3c_v03", d_insured_m = -UN)]

# Offers lost 4-way split using res3$offers$drop_vectors mapped onto bc3$holders
dv3 <- res3$offers$drop_vectors
h_res <- eo_firm_rates(copy(bc3$holders), firms)
h_res[, d := ifelse(src == "s", dv3$ds[row], ifelse(src == "f1", dv3$d1[row], dv3$d2[row]))]
j_f <- match(h_res$pid, firms$workers$pid)
h_res[, matched_firms := !is.na(j_f)]
h_res[, private_firms := ifelse(matched_firms, firms$workers$private[j_f] %in% TRUE, NA)]
h_res[, bucket := fcase(
  matched_firms & private_firms == TRUE, "1_matched_private",
  matched_firms & private_firms == FALSE, "2_matched_public_frozen",
  !matched_firms & PEIO1COW %in% 4:5, "3_unmatched_private_cow45",
  !matched_firms & PEIO1COW %in% 1:3, "4_unmatched_public_cow13_frozen",
  default = "5_unmatched_other_cow0_6_8"
)]
# Also inspect who bucket 5 is (PEIO1COW, PEMLR, WSAL_VAL)
p_sub <- people[, .(pid, PEMLR, WSAL_VAL, NOW_OWNGRP, ESICOULD)]
h_res[p_sub, on = "pid", `:=`(PEMLR = i.PEMLR, NOW_OWNGRP = i.NOW_OWNGRP, ESICOULD = i.ESICOULD)]
off_split <- h_res[, .(
  holders_m = sum(wgt) / 1e6,
  offers_lost_m = sum(wgt * d) / 1e6,
  share_of_lost = sum(wgt * d) / sum(h_res$wgt * h_res$d),
  mean_d = weighted.mean(d, wgt),
  mean_P0 = weighted.mean(P0, wgt)
), by = bucket][order(bucket)]
fwrite(off_split, file.path(out_dir, "offers_lost_4way_split.csv"))
print(off_split)

b5 <- h_res[bucket == "5_unmatched_other_cow0_6_8", .(
  holders_m = sum(wgt) / 1e6,
  offers_lost_m = sum(wgt * d) / 1e6,
  mean_wsal = weighted.mean(WSAL_VAL, wgt)
), by = .(PEIO1COW, PEMLR)][order(-holders_m)]
fwrite(b5, file.path(out_dir, "unmatched_other_holders_profile.csv"))
print(head(b5, 12))

# R2 by FPL band (to isolate R2 -> R3a/R3c by FPL band)
prm2 <- prm3
prm2$beta_fpl_eta <- 0
prm2$beta_age_values <- c(33.5226792726403, 34.618, 35.190, 28.7599399508302, 32.330, 25.380, 25.5900372783762)
# Exact R2 beta from trace_r2.csv
tr2 <- fread(file.path(out_dir, "trace_r2.csv"))
best_r2 <- tr2[which.min(loss)]
prm2$beta_age_values <- as.numeric(best_r2[, paste0("beta_", 1:7), with = FALSE])
r2_lad <- lad[rung == "R2_mu035"]
prm2$offer_kappa_size <- c(lt25 = r2_lad$kappa_lt100, s25_99 = r2_lad$kappa_lt100, s100_999 = r2_lad$kappa_100_999, s1000p = r2_lad$kappa_1000p)
prm2$offer_public_freeze <- FALSE
bc2 <- calibrate_baseline(people, prm2, cl26); bc2$p_file <- bf
res2 <- score_policy(bc2, list(label = "R2 eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")))
fpl_r2 <- dcast(res2$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band != "ALL"], band ~ group, value.var = "change")
fpl_r2[, `:=`(rung = "R2_mu035", d_insured_m = -UN)]
rm(bc2, res2); invisible(gc())

# R3a by FPL band (exact same R3a parameters, legacy kappa, public_freeze FALSE)
prm3a <- prm3
r3a_lad <- lad[rung == "R3a_eta_legacy_k"]
prm3a$offer_kappa_size <- c(lt25 = r3a_lad$kappa_lt100, s25_99 = r3a_lad$kappa_lt100, s100_999 = r3a_lad$kappa_100_999, s1000p = r3a_lad$kappa_1000p)
prm3a$offer_public_freeze <- FALSE
bc3a <- bc3; bc3a$prm <- prm3a
res3a <- score_policy(bc3a, list(label = "R3a eptc_perm", sched_scen = sch$enhanced, offers = list(mode = "perm")))
fpl_r3a <- dcast(res3a$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band != "ALL"], band ~ group, value.var = "change")
fpl_r3a[, `:=`(rung = "R3a_eta_legacy_k", d_insured_m = -UN)]
fwrite(rbindlist(list(fpl_r2, fpl_r3a, fpl_r3c), fill = TRUE), file.path(out_dir, "eptc_by_fpl_r2_r3a_r3c.csv"))

# 4. Labeled sensitivity: eta +/- 1.96 SE (holding other parameters at locked v0.3; reported only, not refit)
eta_ci_rows <- list()
for (nm in c("eta_ci_lo", "eta_ci_hi")) {
  ev <- if (nm == "eta_ci_lo") se_tbl[param == "eta", ci_lo] else se_tbl[param == "eta", ci_hi]
  p_e <- prm3; p_e$beta_fpl_eta <- ev
  bc_e <- calibrate_baseline(people, p_e, cl26); bc_e$p_file <- bf
  r_e <- score_policy(bc_e, list(label = nm, sched_scen = sch$enhanced, offers = list(mode = "perm")))
  ct <- r_e$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  net_e <- r_e$ledger$cy$change_B[grep("^Net federal cost", r_e$ledger$cy$line)[1]]
  eta_ci_rows[[length(eta_ci_rows) + 1L]] <- data.table(
    arm = nm, eta = ev,
    d_insured_m = -ct[group == "UN", change],
    d_mkt_m = ct[group == "MKT", change],
    d_esi_m = ct[group == "ESI", change],
    bench_pct = as.numeric(r_e$premiums$bench_pct),
    net_fed_b = as.numeric(net_e),
    offers_lost_m = as.numeric(r_e$offers$offers_lost_m)
  )
}
eta_ci_dt <- rbindlist(eta_ci_rows)
fwrite(eta_ci_dt, file.path(out_dir, "eta_ci_sensitivity.csv"))
print(eta_ci_dt)
cat("DONE v03_prelock_diag.R\n")
