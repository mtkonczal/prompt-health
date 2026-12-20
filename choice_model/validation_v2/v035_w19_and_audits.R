# =============================================================================
# choice_model/validation_v2/v035_w19_and_audits.R
# PROMPT Core v0.3.5 non-model-mutating W19 held-outs & hygiene/diagnostic audits:
#   1. W19 CMS OEP 2025 -> 2026 plan selections by age band (common geography,
#      reconciling suppressed & 65+ counts, vs Core v0.3 model 2025->2026).
#   2. W19 D34 ACS >=400% (post-revision) & strict >400% age 50-64 share among
#      under-65 direct purchasers vs Core v0.3 MKT+OFF.
#   3. Read-only diagnostics: budget_frac = 0.30 exclusion/override tabulation,
#      Arkansas denominator audit, MediKids ECD dual-stacking audit, orphan
#      test inventory, and provenance check.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/v035_w19_and_audits.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

out_dir <- "results/validation_v2/v035"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. W19 CMS OEP 2025 -> 2026 by Age Band (Data Side) --------------------
parse_num <- function(x) {
  x <- trimws(as.character(x))
  x[x %in% c("", "*", "+", "--", "N/A", "NA")] <- NA_character_
  as.numeric(gsub("[$,%]", "", x))
}

oep25 <- fread("data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv", colClasses = "character", header = TRUE, fill = TRUE)
oep26 <- fread("data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP State-Level Public Use File.csv", colClasses = "character", header = TRUE, fill = TRUE)
# Strip BOM from column 1 if present
setnames(oep25, 1, sub("^\ufeff", "", names(oep25)[1]))
setnames(oep26, 1, sub("^\ufeff", "", names(oep26)[1]))

age_cols <- c("Cnsmr", "Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64", "Age_GE65",
              "Auto_Renrl", "Actv_Renrl", "New_Cnsmr")
for (col in age_cols) {
  data.table::set(oep25, j = col, value = parse_num(oep25[[col]]))
  data.table::set(oep26, j = col, value = parse_num(oep26[[col]]))
}

# Common state geography (excluding Total/summary rows; verify all 51 jurisdictions)
st25 <- oep25[!State_Abrvtn %in% c("Total", "HC.gov", "SBM", "") & nchar(State_Abrvtn) == 2]
st26 <- oep26[!State_Abrvtn %in% c("Total", "HC.gov", "SBM", "") & nchar(State_Abrvtn) == 2]
common_st <- intersect(st25$State_Abrvtn, st26$State_Abrvtn)
st25 <- st25[State_Abrvtn %in% common_st]
st26 <- st26[State_Abrvtn %in% common_st]

cms_age <- rbindlist(lapply(c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64", "Age_GE65"), function(col) {
  v25 <- st25[[col]]; v26 <- st26[[col]]
  ok <- is.finite(v25) & is.finite(v26)
  data.table(
    age_band = col,
    n_states_valid = sum(ok),
    n_states_suppressed = sum(!ok),
    oep_2025 = sum(v25[ok]),
    oep_2026 = sum(v26[ok]),
    pct_change = 100 * (sum(v26[ok]) / sum(v25[ok]) - 1)
  )
}))
# Add under-65 sum and reported total
u65_25 <- sum(cms_age[age_band != "Age_GE65", oep_2025])
u65_26 <- sum(cms_age[age_band != "Age_GE65", oep_2026])
tot_25 <- sum(st25$Cnsmr, na.rm = TRUE)
tot_26 <- sum(st26$Cnsmr, na.rm = TRUE)
cms_age <- rbind(cms_age, data.table(
  age_band = c("Under65_sum", "Total_Cnsmr_all_states", "Residual_Cnsmr_minus_age_sum"),
  n_states_valid = length(common_st),
  n_states_suppressed = 0L,
  oep_2025 = c(u65_25, tot_25, tot_25 - sum(cms_age$oep_2025)),
  oep_2026 = c(u65_26, tot_26, tot_26 - sum(cms_age$oep_2026)),
  pct_change = c(100 * (u65_26 / u65_25 - 1), 100 * (tot_26 / tot_25 - 1), NA_real_)
))
fwrite(cms_age, file.path(out_dir, "w19_cms_oep_2025_2026_by_age.csv"))
cat("=== W19 CMS OEP 2025 -> 2026 PLAN SELECTIONS BY AGE BAND (n_states =", length(common_st), ") ===\n")
print(cms_age[, .(age_band, valid = n_states_valid, supp = n_states_suppressed,
                  y25_m = round(oep_2025 / 1e6, 3), y26_m = round(oep_2026 / 1e6, 3),
                  pct_chg = round(pct_change, 2))])

# ---- 2. Orphan Test Inventory -----------------------------------------------
all_tests <- sub("[.]R$", "", sort(list.files("choice_model/tests", "^(test_|check_).*[.]R$")))
fast_txt <- paste(readLines("choice_model/ops/run_fast_tests.sh"), collapse = "\n")
slow_txt <- paste(readLines("choice_model/ops/run_slow_tests.sh"), collapse = "\n")
test_inv <- data.table(
  test_name = all_tests,
  in_fast = vapply(all_tests, function(x) grepl(paste0("\\b", x, "\\b"), fast_txt), logical(1)),
  in_slow = vapply(all_tests, function(x) grepl(paste0("\\b", x, "\\b"), slow_txt), logical(1)),
  first_comment = vapply(all_tests, function(x) {
    ls <- readLines(file.path("choice_model/tests", paste0(x, ".R")), n = 6, warn = FALSE)
    ls <- ls[grepl("^#", ls) & !grepl("^# ===", ls)]
    if (length(ls)) substr(sub("^#\\s*", "", ls[1]), 1, 110) else ""
  }, character(1))
)
test_inv[, suite := fifelse(in_fast, "fast", fifelse(in_slow, "slow", "orphan"))]
fwrite(test_inv, file.path(out_dir, "orphan_test_inventory.csv"))
cat("\n=== TEST SUITE INVENTORY ===\n")
print(test_inv[, .N, by = suite])
cat("Orphans:", paste(test_inv[suite == "orphan", test_name], collapse = ", "), "\n")

# ---- 3. Read-only Core v0.3 Model Diagnostics (budget_frac, MediKids ECD, D34 ACS, CMS OEP model side) ----
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

prm <- cm_params_from_config("choice_model/config/v03_literature.R")
p <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(p, prm)
sched_cl <- applicable_pct_schedules()$current_law_2026
sched_ep <- applicable_pct_schedules()$enhanced
bc <- calibrate_baseline(p, prm, sched_cl, plans)
S <- bc$S; F <- bc$F; base <- bc$base_eval

# 3a. budget_frac = 0.30 tabulation (singles & families)
sp <- base$sp; d <- S$d
s_over <- sp$C >= prm$budget_frac * d$income & sp$C > 0
s_obs_idx <- match(d$obs, cm_alts_of(d))
s_obs_over <- s_over[cbind(seq_len(nrow(d)), s_obs_idx)]
bf_s <- data.table(
  unit = "singles",
  fpl_band = fcase(d$fpl < 138, "<138", d$fpl < 250, "138-249", d$fpl < 400, "250-399", default = ">=400"),
  wgt = d$wgt,
  any_ng_blocked = rowSums(s_over[, c("mB", "mS", "mG", "oB", "oS", "oG"), drop = FALSE]) > 0,
  all_ng_blocked = rowSums(s_over[, c("mB", "mS", "mG", "oB", "oS", "oG"), drop = FALSE]) == 6L,
  mS_blocked = s_over[, "mS"],
  mB_blocked = s_over[, "mB"],
  obs_override = s_obs_over
)[, .(pop_m = sum(wgt) / 1e6,
      any_ng_blocked_m = sum(wgt[any_ng_blocked]) / 1e6,
      all_ng_blocked_m = sum(wgt[all_ng_blocked]) / 1e6,
      mS_blocked_m = sum(wgt[mS_blocked]) / 1e6,
      mB_blocked_m = sum(wgt[mB_blocked]) / 1e6,
      obs_override_m = sum(wgt[obs_override %in% TRUE]) / 1e6), by = .(unit, fpl_band)]

fp <- base$fp; hu <- F$fam$hiu
f_over <- fp$C >= prm$budget_frac * hu$income & fp$C > 0
f_obs_over <- f_over[cbind(seq_len(nrow(hu)), F$oa$idx)]
bf_f <- data.table(
  unit = "families_hiu",
  fpl_band = fcase(hu$fpl < 138, "<138", hu$fpl < 250, "138-249", hu$fpl < 400, "250-399", default = ">=400"),
  wgt = hu$W,
  any_ng_blocked = rowSums(f_over[, c("mB", "mS", "mG", "oB", "oS", "oG"), drop = FALSE]) > 0,
  all_ng_blocked = rowSums(f_over[, c("mB", "mS", "mG", "oB", "oS", "oG"), drop = FALSE]) == 6L,
  mS_blocked = f_over[, "mS"],
  mB_blocked = f_over[, "mB"],
  obs_override = f_obs_over
)[, .(pop_m = sum(wgt) / 1e6,
      any_ng_blocked_m = sum(wgt[any_ng_blocked]) / 1e6,
      all_ng_blocked_m = sum(wgt[all_ng_blocked]) / 1e6,
      mS_blocked_m = sum(wgt[mS_blocked]) / 1e6,
      mB_blocked_m = sum(wgt[mB_blocked]) / 1e6,
      obs_override_m = sum(wgt[obs_override %in% TRUE]) / 1e6), by = .(unit, fpl_band)]

bf_tab <- rbind(bf_s, bf_f)[order(unit, fpl_band)]
fwrite(bf_tab, file.path(out_dir, "budget_frac_30pct_audit.csv"))
cat("\n=== BUDGET_FRAC = 0.30 EXCLUSION & OVERRIDE AUDIT (current law 2026, millions of persons) ===\n")
print(bf_tab[, .(unit, fpl_band, pop = round(pop_m, 2), any_ng = round(any_ng_blocked_m, 2),
                 all_ng = round(all_ng_blocked_m, 2), mS = round(mS_blocked_m, 2),
                 mB = round(mB_blocked_m, 2), obs_ov = round(obs_override_m, 2))])

# 3b. MediKids ECD dual-stacking audit (base calibration + fitted dual shifter g)
dual_g <- F$cal$dual$g
fam_mem <- F$fam$mem
n_kids_hiu <- fam_mem[, .(n_kids = sum(A_AGE < 19), n_dual_obs = sum(cov_esi_adj == 1 & cov_medicaid_adj == 1 & A_AGE < 19),
                          n_dual_rep = sum(cov_esi == 1 & cov_medicaid == 1 & A_AGE < 19)), by = h]
hu_diag <- copy(hu)[, .(h = .I, W, n_mod, offer1, offer2, obs_alt = fm_alts[F$oa$idx],
                        p_EF = base$fP[, "EF1"] + base$fP[, "EF2"],
                        p_ECD = base$fP[, "ECD1"] + base$fP[, "ECD2"],
                        p_EPO = base$fP[, "EPO1"] + base$fP[, "EPO2"])]
hu_diag <- merge(hu_diag, n_kids_hiu, by = "h", all.x = TRUE)
hu_diag[is.na(n_kids), `:=`(n_kids = 0L, n_dual_obs = 0L, n_dual_rep = 0L)]
mk_audit <- hu_diag[n_kids > 0, .(
  hiu_pop_m = sum(W) / 1e6,
  obs_ECD_m = sum(W[obs_alt %in% c("ECD1", "ECD2")]) / 1e6,
  pred_EF_m = sum(W * p_EF) / 1e6,
  pred_ECD_m = sum(W * p_ECD) / 1e6,
  pred_EPO_m = sum(W * p_EPO) / 1e6,
  obs_dual_kids_m = sum((W / n_mod) * n_dual_obs) / 1e6,
  rep_dual_kids_m = sum((W / n_mod) * n_dual_rep) / 1e6
), by = .(kid_cnt = pmin(n_kids, 4L))][order(kid_cnt)]
mk_audit[, fitted_dual_g := if (is.null(dual_g)) NA_real_ else as.numeric(dual_g[1])]
fwrite(mk_audit, file.path(out_dir, "medikids_ecd_base_audit.csv"))
cat("\n=== MEDIKIDS ECD BASE AUDIT (fitted dual shifter g =", round(as.numeric(dual_g), 4), ") ===\n")
print(mk_audit[, .(kid_cnt, pop = round(hiu_pop_m, 2), obs_ECD = round(obs_ECD_m, 2),
                   pred_EF = round(pred_EF_m, 2), pred_ECD = round(pred_ECD_m, 2),
                   obs_dual_k = round(obs_dual_kids_m, 2), rep_dual_k = round(rep_dual_kids_m, 2))])

# 3c. W19 D34 ACS >=400% (post-revision) & strict >400% model-side share aged 50-64
# Enhanced-credit baseline (offers fixed vs perm): use saved eptc_perm_L.rds and base_eval
ep_lp <- solve_premiums(S, F, prm, sched_ep, bc$R0, base = base)
ng_s <- c("mB", "mS", "mG", "oB", "oS", "oG")
d34_share <- function(eval_obj, fpl_cut, strict = FALSE) {
  # Singles under 65
  ok_s <- if (strict) d$fpl > fpl_cut else d$fpl >= fpl_cut
  p_ng_s <- rowSums(eval_obj$sP[, ng_s, drop = FALSE])
  n_all_s <- sum(d$wgt[ok_s] * p_ng_s[ok_s])
  n_50_s <- sum(d$wgt[ok_s & d$A_AGE >= 50] * p_ng_s[ok_s & d$A_AGE >= 50])
  # Family members under 65 on MKT or OFF (cover in F, O)
  m <- F$fam$mem; hu_fpl <- hu$fpl[m$h]
  ok_m <- (if (strict) hu_fpl > fpl_cut else hu_fpl >= fpl_cut) & m$A_AGE < 65
  p_ng_m <- numeric(nrow(m))
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(m, a))
    hit <- ty %in% c("MKT", "OFF")
    if (any(hit)) p_ng_m[hit] <- p_ng_m[hit] + eval_obj$fP[m$h[hit], a]
  }
  w_m <- m$wgt
  n_all_f <- sum(w_m[ok_m] * p_ng_m[ok_m])
  n_50_f <- sum(w_m[ok_m & m$A_AGE >= 50] * p_ng_m[ok_m & m$A_AGE >= 50])
  c(total_m = (n_all_s + n_all_f) / 1e6, age50_64_m = (n_50_s + n_50_f) / 1e6,
    share_50_64 = (n_50_s + n_50_f) / (n_all_s + n_all_f))
}

# Read archived ACS endpoints (from v0.2 portcheck, verified on disk)
acs_ep <- fread("choice_model/output/acs_age_test_v02/portcheck/acs_endpoints.csv")
acs_a1_400 <- acs_ep[endpoint == "A1" & universe == "primary" & cutoff == 400]
acs_a2_400 <- acs_ep[endpoint == "A2" & universe == "primary" & cutoff == 400]

m_ep_ge400 <- d34_share(ep_lp, 400, strict = FALSE)
m_cl_ge400 <- d34_share(base, 400, strict = FALSE)
m_ep_gt400 <- d34_share(ep_lp, 400, strict = TRUE)
m_cl_gt400 <- d34_share(base, 400, strict = TRUE)

a2_num <- m_ep_ge400[["age50_64_m"]] - m_cl_ge400[["age50_64_m"]]
a2_den <- m_ep_ge400[["total_m"]] - m_cl_ge400[["total_m"]]
a2_gt_num <- m_ep_gt400[["age50_64_m"]] - m_cl_gt400[["age50_64_m"]]
a2_gt_den <- m_ep_gt400[["total_m"]] - m_cl_gt400[["total_m"]]

d34_tbl <- data.table(
  endpoint = c("A1_ge400_post_revision", "A2_ge400_post_revision", "A1_strict_gt400", "A2_strict_gt400"),
  model_v03_offers_none = c(m_ep_ge400[["share_50_64"]], a2_num / a2_den,
                            m_ep_gt400[["share_50_64"]], a2_gt_num / a2_gt_den),
  acs_ref = c(acs_a1_400$acs[1], acs_a2_400$acs[1], NA_real_, NA_real_),
  acs_se = c(acs_a1_400$se_acs[1], acs_a2_400$se_acs[1], NA_real_, NA_real_),
  margin = c(0.05, 0.10, 0.05, 0.10),
  note = c("Enhanced stock 50-64 share >=400% FPL (MKT+OFF), labeled post-revision",
           "Enhanced minus current-law 50-64 share >=400% FPL, labeled post-revision",
           "Strict >400% FPL stock share", "Strict >400% FPL delta share")
)
d34_tbl[, diff_vs_acs := model_v03_offers_none - acs_ref]
fwrite(d34_tbl, file.path(out_dir, "w19_d34_acs_age_share_v035.csv"))
cat("\n=== W19 D34 ACS >=400% & >400% AGE 50-64 SHARE (Core v0.3 / v0.3.5 locked HH) ===\n")
print(d34_tbl[, .(endpoint, model = round(model_v03_offers_none, 4), acs = round(acs_ref, 4),
                  acs_se = round(acs_se, 4), diff = round(diff_vs_acs, 4))])

# 3d. Model 2025 -> 2026 (enhanced -> current law) MKT change by CMS OEP age bands (offers fixed, locked HH)
cms_band <- function(age) fcase(
  age <= 17, "Age_0_17", age <= 25, "Age_18_25", age <= 34, "Age_26_34",
  age <= 44, "Age_35_44", age <= 54, "Age_45_54", age <= 64, "Age_55_64", default = "Age_GE65"
)
mkt_by_age <- function(eval_obj) {
  mkt_s <- c("mB", "mS", "mG")
  ps <- rowSums(eval_obj$sP[, mkt_s, drop = FALSE])
  ts <- data.table(age_band = cms_band(d$A_AGE), w = d$wgt * ps)[, .(m = sum(w) / 1e6), by = age_band]
  m <- F$fam$mem
  pm <- numeric(nrow(m))
  for (a in fm_alts) {
    hit <- fm_member_type(a, fm_member_cover(m, a)) == "MKT"
    if (any(hit)) pm[hit] <- pm[hit] + eval_obj$fP[m$h[hit], a]
  }
  tf <- data.table(age_band = cms_band(m$A_AGE), w = m$wgt * pm)[, .(m = sum(w) / 1e6), by = age_band]
  rbind(ts, tf)[, .(mkt_m = sum(m)), by = age_band]
}
mod_age <- merge(mkt_by_age(ep_lp), mkt_by_age(base), by = "age_band", suffixes = c("_ep26", "_cl26"))
mod_age[, model_exp_pct_chg := 100 * (mkt_m_cl26 / mkt_m_ep26 - 1)]
w19_age <- merge(cms_age[age_band %in% mod_age$age_band, .(age_band, cms_oep_25_m = oep_2025 / 1e6,
                                                            cms_oep_26_m = oep_2026 / 1e6,
                                                            cms_oep_pct_chg = pct_change)],
                 mod_age, by = "age_band")
w19_age[, gap_pp := model_exp_pct_chg - cms_oep_pct_chg]
fwrite(w19_age, file.path(out_dir, "w19_cms_oep_vs_model_by_age.csv"))
cat("\n=== W19 CMS OEP 2025->2026 SELECTIONS VS PROMPT EXPIRATION BY AGE BAND ===\n")
print(w19_age[, .(age_band, cms25 = round(cms_oep_25_m, 2), cms26 = round(cms_oep_26_m, 2),
                  cms_pct = round(cms_oep_pct_chg, 2), mod_ep = round(mkt_m_ep26, 2),
                  mod_cl = round(mkt_m_cl26, 2), mod_pct = round(model_exp_pct_chg, 2),
                  gap_pp = round(gap_pp, 2))])

# 3e. Arkansas work-rule denominator audit (read-only inspection of p3_switch_b on AR 30-49 vs national)
sw_ar <- p3_switch_b(states = "AR", procedural_ratio = 1)
sw_nat <- p3_switch_b(states = "all_adult_group", procedural_ratio = 1)
ar_d <- attr(sw_ar, "describe")(p)
nat_d <- attr(sw_nat, "describe")(p)
# Direct AR 30-49 vs 19-64 breakdown
p_ar <- p[GESTFIPS == 5L]
app_ar <- p3_applicable_adult(p_ar)
ar_audit <- data.table(
  group = c("AR_19_64_applicable", "AR_30_49_applicable", "AR_30_49_reporting_mcd", "AR_30_49_adj_mcd",
            "National_19_64_applicable", "National_30_49_applicable"),
  raw_n = c(sum(app_ar), sum(app_ar & p_ar$A_AGE %between% c(30, 49)),
            sum(app_ar & p_ar$A_AGE %between% c(30, 49) & p_ar$cov_medicaid == 1),
            sum(app_ar & p_ar$A_AGE %between% c(30, 49) & p_ar$cov_medicaid_adj == 1),
            sum(p3_applicable_adult(p)), sum(p3_applicable_adult(p) & p$A_AGE %between% c(30, 49))),
  wgt_m = c(sum(p_ar$wgt[app_ar]) / 1e6,
            sum(p_ar$wgt[app_ar & p_ar$A_AGE %between% c(30, 49)]) / 1e6,
            sum(p_ar$wgt[app_ar & p_ar$A_AGE %between% c(30, 49) & p_ar$cov_medicaid == 1]) / 1e6,
            sum(p_ar$wgt[app_ar & p_ar$A_AGE %between% c(30, 49) & p_ar$cov_medicaid_adj == 1]) / 1e6,
            sum(p$wgt[p3_applicable_adult(p)]) / 1e6,
            sum(p$wgt[p3_applicable_adult(p) & p$A_AGE %between% c(30, 49)]) / 1e6)
)
fwrite(ar_audit, file.path(out_dir, "arkansas_denominator_audit.csv"))
cat("\n=== ARKANSAS WORK-RULE DENOMINATOR AUDIT ===\n")
print(ar_audit)
cat("AR switch describe: noncompliers =", round(ar_d$noncomplier_persons_m, 4), "M; procedural =",
    round(ar_d$procedural_persons_m, 4), "M; denied =", round(ar_d$denied_persons_m, 4),
    "M; applicable =", round(ar_d$applicable_persons_m, 4), "M\n")
cat("Nat switch describe: noncompliers =", round(nat_d$noncomplier_persons_m, 4), "M; procedural =",
    round(nat_d$procedural_persons_m, 4), "M; denied =", round(nat_d$denied_persons_m, 4),
    "M; applicable =", round(nat_d$applicable_persons_m, 4), "M\n")
