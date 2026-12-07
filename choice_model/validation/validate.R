# =============================================================================
# D72 (2026-12-06): cm_params_from_env() resolves to the frozen s14 preset (HISIM_DEFAULTS unset), not the d72 cm_params() default.
# validate.R
# Held-out checks at a chosen parameter set (not used in fitting):
#  (a) CBO S. 3385 / H.R. 1834 (extension through 2028), 2028 effects:
#      insured +4.0M; marketplace +6.2M; Medicaid/CHIP +0.4M; outside
#      marketplace -0.5M; employer -2.1M; benchmark premiums -9.0%.
#      (A temporary extension triggers fewer employer offer changes than a
#      permanent one, so the employer decline is mostly household behavior.)
#  (b) CMS open enrollment 2025 -> 2026 (enhanced credits expired): change in
#      marketplace plan selections by income (FPL) and age band
#      (choice_model/validation/oep_2025_2026_change.R). The model's analogue
#      is current law relative to enhanced credits, in steady state; the
#      first-year data are muted by automatic re-enrollment, so compare the
#      pattern across groups, not the level.
#
#   OMP_NUM_THREADS=1 Rscript choice_model/validation/validate.R beta theta spend_scale [mkt_proj_income 1|0] [cells_on_proj_income 1|0]
# 2021 log-utility form: prefix HISIM_UTILITY_FORM=2021 (beta is then on the log scale).
# Base file: cm_base_file() (v4 by default; HISIM_BASE_FILE overrides).
# HISIM_OFFERS=1 adds the employer offer response with the permanent-policy
# kappa; HISIM_OFFERS=temp with the temporary-policy kappa (session 11, D12);
# HISIM_OFFER_KAPPA overrides either.
# Session 11 defaults (D17): real 2026 plans and silver-only CSR loading are
# ON (HISIM_REAL_PLANS=0, HISIM_SILVER_LOAD=0 turn them off), beta 1.05e-3,
# theta 0.027; HISIM_DEFAULTS=p2 restores the session 6-10 default (P2).
# With no arguments, the default beta, theta and spend_scale are used.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- as.numeric(commandArgs(trailingOnly = TRUE))
prm <- cm_params_from_env(); sched <- applicable_pct_schedules()
if (length(args) >= 3) { prm$beta <- args[1]; prm$un_debt_theta <- args[2]; prm$spend_scale <- args[3] }
if (length(args) >= 4) prm$mkt_proj_income <- args[4] == 1
if (length(args) >= 5) prm$cells_on_proj_income <- args[5] == 1
cat(sprintf("Utility form %s (HISIM_UTILITY_FORM); real 2026 plans %s; silver-only CSR loading %s\n", prm$utility_form,
            isTRUE(prm$real_plans), isTRUE(prm$silver_load)))
cat(sprintf("Parameters: beta %.3g, theta %.3f, spend_scale %.4f, mkt_proj_income %s, cells_on_proj_income %s\nBase file: %s\n", prm$beta, prm$un_debt_theta,
            prm$spend_scale, prm$mkt_proj_income, prm$cells_on_proj_income, cm_base_file_from_env(root)))
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
p <- readRDS(cm_base_file_from_env(root))   # v4 default; HISIM_BASE_FILE overrides
plans <- build_plan_designs(p, prm)
print(plans[, .(plan, D, c1, M, av_our_pop = round(av_our_pop, 3))])
S <- setup_singles(p, prm, sched$current_law_2026, plans)
F <- setup_families(p, prm, sched$current_law_2026, plans)
b <- eval_both(S, F, prm, sched$current_law_2026, 1)
use_offers <- Sys.getenv("HISIM_OFFERS") %in% c("1", "temp")
if (use_offers) {
  # Employer offer response (R/11_employer_offers.R, session 9): long-run,
  # permanent-policy kappa (HISIM_OFFER_KAPPA overrides prm$offer_kappa).
  kap <- as.numeric(Sys.getenv("HISIM_OFFER_KAPPA", if (Sys.getenv("HISIM_OFFERS") == "temp") prm$offer_kappa_temp else prm$offer_kappa))
  e <- eo_scenario(S, F, prm, sched$current_law_2026, sched$enhanced, b$R, kap, h = eo_holders(p, S, F, prm), base = b)
  cat(sprintf("Employer offer response on: kappa %.3e, offers lost %.2fM of %.1fM holders\n", kap, e$passes[.N, offers_lost_m], e$passes[.N, holders_m]))
} else e <- solve_premiums(S, F, prm, sched$enhanced, b$R, verbose = FALSE, base = b)

# ---- (a) CBO held-out composition --------------------------------------------------------
tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
a <- data.table(measure = c("insured", "marketplace", "medicaid_chip", "outside_marketplace", "employer", "benchmark_premium_pct"),
                cbo_2028 = c(4.0, 6.2, 0.4, -0.5, -2.1, -9.0),
                model = c(-(tot(e, "UN") - tot(b, "UN")), tot(e, "MKT") - tot(b, "MKT"), tot(e, "MCD") - tot(b, "MCD"),
                          tot(e, "OFF") - tot(b, "OFF"), tot(e, "ESI") - tot(b, "ESI"), 100 * (e$phi - 1)))
a[, gap := model - cbo_2028]
cat("\n(a) Enhanced credits, model (static steady state with premium feedback) vs CBO S.3385/H.R.1834 in 2028:\n"); print(a, digits = 3)
cat(sprintf("Base loss ratio R0 %.3f (insurers' 2024 experience: 1.03)\n", b$R))
if (isTRUE(prm$silver_load)) cat(sprintf("Silver-only CSR loading: index rate %+.2f%%, CSR load on silver %.3f (base %.3f), benchmark %+.2f%%\n",
                                          100 * (e$phi_std - 1), e$csr_load, e$csr_load_base, 100 * (e$phi - 1)))

# ---- (b) By income and age: marketplace enrollment, current law vs enhanced ---------------------
fpl_band <- function(f) cut(f, c(-Inf, 100, 150, 200, 250, 300, 400, 500, Inf), right = FALSE,
                            labels = c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500"))
age_band <- function(a) cut(a, c(-Inf, 18, 26, 35, 45, 55, 65), right = FALSE,
                            labels = c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64"))
person_mkt <- function(x) {
  d <- S$d
  s <- data.table(w = d$wgt, fpl = d$fpl_proj, age = d$A_AGE, pm = rowSums(x$sP[, c("mB", "mS", "mG")]))
  mem <- F$fam$mem; pm <- numeric(nrow(mem))
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a))
    pm <- pm + x$fP[mem$h, a] * (ty == "MKT")
  }
  f <- data.table(w = mem$wgt, fpl = F$fam$hiu$fpl_proj[mem$h], age = mem$A_AGE, pm = pm)
  rbind(s, f)
}
pb <- person_mkt(b); pe <- person_mkt(e)
tab <- function(by_fun, col) {
  x <- data.table(g = by_fun(pb[[col]]), base = pb$w * pb$pm, enh = pe$w * pe$pm)[, .(current_law_m = sum(base) / 1e6, enhanced_m = sum(enh) / 1e6), by = g]
  x[, model_pct_change := round(100 * (current_law_m / enhanced_m - 1), 1)][order(g)]
}
oep <- fread(file.path(root, "choice_model/output/oep_2025_2026_change.csv"))
bt <- rbind(tab(fpl_band, "fpl"), tab(age_band, "age"))
bt[, g := as.character(g)]
bt <- merge(bt, oep[, .(g = group, oep_pct_change = pct_change)], by = "g", all.x = TRUE, sort = FALSE)
tt <- data.table(g = "total", current_law_m = sum(pb$w * pb$pm) / 1e6, enhanced_m = sum(pe$w * pe$pm) / 1e6)
tt[, model_pct_change := round(100 * (current_law_m / enhanced_m - 1), 1)][, oep_pct_change := oep[group == "total", pct_change]]
bt <- rbind(tt, bt)
cat("\n(b) Marketplace enrollment, current law relative to enhanced credits: model (steady state) vs CMS OEP 2025 -> 2026 (first year):\n")
print(bt[, .(group = g, model_current_law_m = round(current_law_m, 2), model_enhanced_m = round(enhanced_m, 2), model_pct_change, oep_pct_change)])
cat(sprintf("Correlation of model and OEP %% changes across income and age bands: %.2f\n",
            bt[g != "total" & !is.na(oep_pct_change), cor(model_pct_change, oep_pct_change)]))
# Base-year (current law) modeled marketplace by projected income vs CMS 2026 plan selections.
oep26 <- oep[grepl("^FPL_", group) & group != "FPL_100_138", .(g = group, cms_2026_m = y2026_m)]
oep26[g %in% c("FPL_400_500", "FPL_GT500"), cms_2026_m := cms_2026_m + oep[group == "FPL_OTHR", y2026_m] * cms_2026_m / sum(cms_2026_m)]
oep26 <- oep26[g != "FPL_OTHR"][, cms_share := cms_2026_m / sum(cms_2026_m)]
mix <- merge(bt[g %in% oep26$g, .(g, model_m = current_law_m)], oep26, by = "g")[, model_share := model_m / sum(model_m)]
cat(sprintf("\nBase-year modeled marketplace %.2fM; by projected income vs CMS 2026 (other/unknown allocated above 400%%):\n", tt$current_law_m))
print(mix[, .(g, model_m = round(model_m, 2), model_share = round(model_share, 3), cms_share = round(cms_share, 3))])
tag <- sub("[.]rds$", "", basename(cm_base_file_from_env(root)))
stamp <- paste0(stamp, "_", tag, if (isTRUE(prm$mkt_proj_income)) "" else "_noproj", if (isTRUE(prm$cells_on_proj_income)) "" else "_annualcells",
                if (use_offers) sprintf("_offers%.2g", kap) else "", if (isTRUE(prm$silver_load)) "_silverload" else "",
                if (isTRUE(prm$real_plans)) paste0("_real", if (length(prm$real_plan_parts) == 2) "plans" else prm$real_plan_parts) else "",
                if (prm$utility_form == "2021") "_u2021" else "",
                sprintf("_b%.3g_t%.2g_s%.3f", prm$beta, prm$un_debt_theta, prm$spend_scale))
fwrite(a, file.path(root, sprintf("choice_model/output/validation_cbo2028_%s.csv", stamp)))
fwrite(bt, file.path(root, sprintf("choice_model/output/validation_oep_%s.csv", stamp)))
cat("Wrote validation outputs stamped", stamp, "\n")
