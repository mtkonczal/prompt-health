# =============================================================================
# run_wealth_impute.R
# Impute net worth and liquid assets onto the HIUs of base file v4 from the
# SCF 2022 (method in base_file/R/12_wealth.R). Session 10, 2026-11-26.
#   Rscript base_file/run_wealth_impute.R
# Reads  data/processed/base_file/asec2026_persons_v4.rds,
#        data/raw/scf_2022_*/rscfp2022.dta, data/raw/bls_cpiu_*/...,
#        data/raw/census_asec/asec2026_*/csv/hhpub26.csv (H_TENURE).
# Writes data/processed/base_file/asec2026_hiu_wealth_v4.rds (one row per HIU:
#        hiu_id, networth, liq, fin_nr, donor ids), and validation tables
#        base_file/output/wealth_*.csv. Deterministic (seed in wealth_pmm).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
source(file.path(root, "base_file/R/01_read_asec.R"))
source(file.path(root, "base_file/R/12_wealth.R"))
t0 <- Sys.time()
tag <- Sys.getenv("HISIM_BASE_TAG", "v2"); tg <- if (tag == "v2") "" else paste0("_", tag)
out_dir <- if (tag == "v2") file.path(root, "base_file/output") else file.path(root, "base_file/output", tag)
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

don <- wealth_scf_donors(root)
p <- readRDS(file.path(root, paste0("data/processed/base_file/asec2026_persons_v4", tg, ".rds")))
rec <- wealth_cps_hius(p, root)
cat(sprintf("SCF: %d records (%d households), %.1fM PEUs; CPS: %d HIUs, %.1fM (%.1fM containing the reference person); CPI factor 2022->2025 %.4f\n",
            nrow(don), uniqueN(don$yy1), sum(don$w) / 1e6, nrow(rec), sum(rec$w) / 1e6, sum(rec[has_ref == TRUE, w]) / 1e6,
            wealth_cpi_factor(root)))

# ---- 1. Covariates: SCF PEUs vs CPS HIUs containing the reference person ---------
cov_tab <- function(d, src) d[, .(source = src, pop_m = sum(w) / 1e6,
  age_mean = sum(w * age) / sum(w), couple = sum(w * couple) / sum(w), kids_mean = sum(w * kids) / sum(w),
  owner = sum(w * owner) / sum(w), ba_plus = sum(w * (educ == 4)) / sum(w),
  inc_p25 = wealth_wq(inc, w, .25), inc_p50 = wealth_wq(inc, w, .5), inc_p75 = wealth_wq(inc, w, .75), inc_p90 = wealth_wq(inc, w, .9),
  any_intdiv = sum(w * (intdiv > 0)) / sum(w), intdiv_ge1k = sum(w * (intdiv >= 1000)) / sum(w),
  intdiv_ge10k = sum(w * (intdiv >= 1e4)) / sum(w), any_bus = sum(w * bus) / sum(w),
  any_ssret = sum(w * (ssret > 0)) / sum(w))]
covs_raw <- rbind(cov_tab(don, "SCF 2022 PEUs"), cov_tab(rec[has_ref == TRUE], "CPS 2026 HIUs with ref person, raw"))
# Rank-align CPS income and interest + dividends to the SCF (12_wealth.R, step 0).
rec[, `:=`(inc_raw = inc, intdiv_raw = intdiv, wageinc_raw = wageinc)]
ref <- rec[has_ref == TRUE]
rec[, inc := wealth_rank_align(inc_raw, ref$inc_raw, ref$w, don$inc, don$w)]
rec[, intdiv := wealth_rank_align(intdiv_raw, ref$intdiv_raw, ref$w, don$intdiv, don$w)]
rec[, wageinc := pmin(pmax(wageinc_raw / pmax(inc_raw, 1), 0), 1) * pmax(inc, 1)]   # keep the CPS wage share
covs <- rbind(covs_raw, cov_tab(rec[has_ref == TRUE], "CPS 2026 HIUs with ref person, aligned"),
              cov_tab(rec, "CPS 2026 all HIUs, aligned"))
cat("\nCovariates (dollars 2025):\n"); print(covs, digits = 3)

# ---- 2. Fit on SCF and impute ------------------------------------------------------
fit <- wealth_fit(don)
r2 <- function(f, y) { e <- y - drop(fit$X %*% replace(f$coefficients, is.na(f$coefficients), 0)); 1 - sum(don$w * e^2) / sum(don$w * (y - weighted.mean(y, don$w))^2) }
cat(sprintf("\nSCF regressions: R2 asinh(net worth) %.3f, asinh(liquid) %.3f\n",
            r2(fit$nw, asinh(don$networth / 1000)), r2(fit$liq, asinh(don$liq / 1000))))
pd <- wealth_predict(fit, don); pr <- wealth_predict(fit, rec)
pick <- wealth_pmm(don, rec, pd, pr)
rec[, `:=`(networth = don$networth[pick], liq = don$liq[pick], fin_nr = don$fin_nr[pick],
           homeeq = don$homeeq[pick], donor_yy1 = don$yy1[pick], donor_y1 = don$y1[pick])]

# ---- 3. Cross-validation inside the SCF: impute odd households from even ones ------
set.seed(1)
tr <- don[yy1 %% 2 == 0]; te <- don[yy1 %% 2 == 1]
tr[, w := w * sum(don$w) / sum(w)]; te[, w := w * sum(don$w) / sum(w)]
fit_cv <- wealth_fit(tr)
pk <- wealth_pmm(tr, te, wealth_predict(fit_cv, tr), wealth_predict(fit_cv, te), seed = 7L)
te_imp <- copy(te)[, `:=`(networth = tr$networth[pk], liq = tr$liq[pk])]
cat(sprintf("Cross-validation (SCF odd households imputed from even): Spearman, net worth %.3f, liquid %.3f\n",
            cor(te$networth, te_imp$networth, method = "spearman"), cor(te$liq, te_imp$liq, method = "spearman")))

# ---- 4. Validation tables -----------------------------------------------------------
cuts <- wealth_wq(don$inc, don$w, c(.2, .4, .6, .8))      # SCF income quintile cutpoints (2025 $)
grp <- function(d) d[, `:=`(
  age_class = cut(age, c(-Inf, 34, 44, 54, 64, 74, Inf), c("<35", "35-44", "45-54", "55-64", "65-74", "75+")),
  inc_q = cut(inc, c(-Inf, cuts, Inf), paste0("Q", 1:5)), owner_f = ifelse(owner == 1, "owner", "not owner"),
  couple_f = ifelse(couple == 1, "couple", "single"))]
grp(don); grp(rec); grp(te); grp(te_imp)
val <- function(by) rbind(
  cbind(source = "SCF actual", wealth_summary(don, by)),
  cbind(source = "CPS imputed, HIUs with ref person", wealth_summary(rec[has_ref == TRUE], by)),
  cbind(source = "CPS imputed, all HIUs", wealth_summary(rec, by)),
  cbind(source = "SCF CV actual (odd)", wealth_summary(te, by)),
  cbind(source = "SCF CV imputed (odd from even)", wealth_summary(te_imp, by)))
v_all <- val(NULL); v_age <- val("age_class"); v_inc <- val("inc_q"); v_own <- val("owner_f"); v_cpl <- val("couple_f")
cat("\nAll units:\n"); print(v_all, digits = 3)
cat("\nBy age of head:\n"); print(v_age[order(age_class, source)], digits = 3)
cat("\nBy income quintile (SCF cutpoints):\n"); print(v_inc[order(inc_q, source)], digits = 3)
cat("\nBy homeownership:\n"); print(v_own[order(owner_f, source)], digits = 3)

# The population the uninsured cost applies to: under-65 HIUs by coverage of the head.
hd <- p[hiu_member_type %in% c(1L, 2L)][order(hiu_id, -A_AGE)][!duplicated(hiu_id), .(hiu_id, head_unins = uninsured_adj == 1,
                                                                                   head_mkt = cov_marketplace_adj == 1, fpl = pe_aca_magi_fpl_pct)]
u65 <- rec[age <= 64][hd, on = "hiu_id", nomatch = 0]
u65[, cov := fcase(head_unins, "head uninsured", head_mkt, "head in marketplace", default = "head other coverage")]
u65[, fpl_band := cut(fpl, c(-Inf, 100, 138, 250, 400, Inf), c("<100", "100-138", "138-250", "250-400", "400+"))]
v_un <- rbind(wealth_summary(u65, "cov"), wealth_summary(u65[cov == "head uninsured"], "fpl_band"), fill = TRUE)
cat("\nUnder-65 HIUs (head age <= 64), imputed:\n"); print(v_un, digits = 3)

fwrite(covs, file.path(out_dir, "wealth_covariates_scf_vs_cps.csv"))
fwrite(rbindlist(list(cbind(dim = "all", v_all), cbind(dim = "age", v_age), cbind(dim = "income_quintile", v_inc),
                      cbind(dim = "owner", v_own), cbind(dim = "couple", v_cpl)), fill = TRUE),
       file.path(out_dir, "wealth_validation.csv"))
fwrite(v_un, file.path(out_dir, "wealth_under65_by_coverage.csv"))
saveRDS(rec[, .(hiu_id, networth, liq, fin_nr, homeeq, has_ref, owner, donor_yy1, donor_y1)],
        file.path(root, paste0("data/processed/base_file/asec2026_hiu_wealth_v4", tg, ".rds")))
cat(sprintf("\nWrote data/processed/base_file/asec2026_hiu_wealth_v4.rds (%d HIUs) in %.1f s\n", nrow(rec),
            as.numeric(difftime(Sys.time(), t0, units = "secs"))))
