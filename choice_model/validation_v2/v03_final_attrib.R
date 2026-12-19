#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v03_final_attrib.R
# Resolves referee t5w final-audit items #2 and #3 with direct measurements:
#   1. Tebaldi Table 3 row 4 decomposition across R0 (v0.2.5: mu=0.50, eta=0),
#      R2 (mu=0.35, eta=0), and Core v0.3 (mu=0.35, eta=0.8767).
#   2. Public option solver-only attribution: v0.2.5 L + po_solver="anderson"
#      vs. legacy v0.2.5 L (po_solver="damped") and Core v0.3.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R")) {
  source(file.path("choice_model", "validation_v2", f))
}
stopifnot(tier1_enable_gnl_kernel())

sch <- applicable_pct_schedules()
cl26 <- sch$current_law_2026
prm_v25 <- cm_params_from_config("choice_model/config/v02_literature.R")
bf <- cm_base_file(file = prm_v25$base_file)
p_master <- readRDS(bf)

eval_row4 <- function(bc, prm) {
  S <- bc$S; F <- bc$F; base <- bc$base_eval
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
  hc <- F$fam$held_constant
  if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
  in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
  us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
  uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]
  bins <- function(age, w, keep) vapply(seq_len(nrow(V025_TB)), function(i) w * keep * (age >= V025_TB$start[i] & age <= V025_TB$end[i]), numeric(length(age)))
  silver_f <- intersect(c("mS", grep("^SM[12]S$", fm_alts, value = TRUE)), colnames(base$fP))
  member_silver <- vapply(silver_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  sw <- bins(s$A_AGE, s$wgt, us); fw0 <- bins(m$A_AGE, m$wgt, uf)
  fw <- lapply(seq_along(silver_f), function(j) rowsum(fw0 * member_silver[, j], m$h, reorder = FALSE))
  silver_enrolled <- function(e) colSums(sw * e$sP[, "mS"]) +
    Reduce(`+`, lapply(seq_along(silver_f), function(j) colSums(fw[[j]] * e$fP[, silver_f[j]])))
  sA <- cm_availability(s, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
  fA <- fm_pub_dominance(fA, F, prm)
  s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
  s_charge[, "mS"] <- 0.01 * base$sp$C[, "mS"]
  f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]
  after <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  b0 <- silver_enrolled(base); b1 <- silver_enrolled(after)
  list(pct = 100 * (b1 / b0 - 1), base_silver = b0)
}

# ---- 1. Tebaldi row 4 decomposition: R2 (mu=0.35, eta=0) vs R0 (v0.2.5) and Core v0.3 ----
cat(sprintf("[%s] Computing Tebaldi row 4 at R2 (mu=0.35, eta=0)...\n", format(Sys.time(), "%H:%M:%S")))
r2_beta <- fread("results/validation_v2/v03_fit/trace_r2.csv")
r2_best <- r2_beta[which.min(loss)]
prm_r2 <- cm_params_from_config(
  "choice_model/config/v03_literature.R",
  beta_fpl_eta = 0,
  beta_age_values = as.numeric(r2_best[, paste0("beta_", 1:7), with = FALSE])
)
bc_r2 <- calibrate_baseline(copy(p_master), prm_r2, cl26)
r4_r2 <- eval_row4(bc_r2, prm_r2)
r4_v25 <- fread("results/validation_v2/v025_fit/heldout/tebaldi_row4_silver.csv")
r4_v03 <- fread("results/validation_v2/v03_fit/heldout/tebaldi_row4_silver.csv")
r4_decomp <- data.table(
  bin = r4_v03$bin,
  tebaldi = r4_v03$tebaldi,
  v025_mu50_eta0 = r4_v25$prompt,
  r2_mu35_eta0 = r4_r2$pct,
  v03_mu35_eta88 = r4_v03$prompt,
  base_silver_v025 = r4_v25$base_silver,
  base_silver_r2 = r4_r2$base_silver,
  base_silver_v03 = r4_v03$base_silver
)
r4_decomp[, `:=`(d_from_mu_const = r2_mu35_eta0 - v025_mu50_eta0,
                 d_from_eta = v03_mu35_eta88 - r2_mu35_eta0)]
fwrite(r4_decomp, "results/validation_v2/v03_fit/heldout/tebaldi_row4_decomp_r0_r2_r3.csv")
print(r4_decomp, digits = 3)
rm(bc_r2); invisible(gc())

# ---- 2. Public option solver-only attribution: v0.2.5 L + po_solver = "anderson" ----
cat(sprintf("[%s] Running v0.2.5 L + po_solver='anderson' public_option...\n", format(Sys.time(), "%H:%M:%S")))
prm_v25_aa <- cm_params_from_config("choice_model/config/v02_literature.R", po_solver = "anderson")
bc_v25_aa <- calibrate_baseline(copy(p_master), prm_v25_aa, cl26)
bc_v25_aa$p_file <- bf
res_po <- score_policy(bc_v25_aa, list(
  label = "PO v0.2.5 + Anderson",
  sched_scen = cl26,
  offers = list(mode = "perm"),
  po = po_config()
))
cov <- res_po$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                         convention == "esi_priority" & band == "ALL"]
gc <- function(g) as.numeric(cov[group == g, change][1])
sc_v25 <- fread("results/scorecard_v025/policy_scores.csv")[calibration == "L" & policy_id == "public_option"]
sc_v03 <- fread("results/scorecard_v03/policy_scores.csv")[calibration == "L" & policy_id == "public_option"]
sc_r3b <- fread("results/scorecard_v03/policy_scores_r3b_unfrozen.csv")[policy_id == "public_option"]
po_attr <- data.table(
  arm = c("v025_damped_legacy", "v025_anderson_solver_only", "v03_R3b_unfrozen", "v03_R3c_core"),
  d_insured_m = c(sc_v25$d_insured_m, -gc("UN"), sc_r3b$d_insured_m, sc_v03$d_insured_m),
  d_mkt_m = c(sc_v25$d_mkt_m, gc("MKT"), sc_r3b$d_mkt_m, sc_v03$d_mkt_m),
  d_esi_m = c(sc_v25$d_esi_m, gc("ESI"), sc_r3b$d_esi_m, sc_v03$d_esi_m),
  d_off_m = c(sc_v25$d_off_m, gc("OFF"), sc_r3b$d_off_m, sc_v03$d_off_m),
  bench_pct = c(sc_v25$bench_pct, as.numeric(res_po$premiums$bench_pct), sc_r3b$bench_pct, sc_v03$bench_pct),
  net_fed_1yr_b = c(sc_v25$net_fed_1yr_b, as.numeric(res_po$ledger$net_change_B), sc_r3b$net_fed_1yr_b, sc_v03$net_fed_1yr_b),
  offers_lost_m = c(sc_v25$offers_lost_m, as.numeric(res_po$offers$offers_lost_m), sc_r3b$offers_lost_m, sc_v03$offers_lost_m),
  any_cap_hit = c(TRUE, isTRUE(res_po$public_option$any_cap_hit), FALSE, FALSE),
  inner_gap = c(6.3e-5, as.numeric(res_po$public_option$inner_gap), NA_real_, 1.12e-10)
)
fwrite(po_attr, "results/scorecard_v03/po_solver_vs_cal_attrib.csv")
print(po_attr)
cat("DONE v03_final_attrib.R\n")
