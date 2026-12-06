# =============================================================================
# credit_check.R
# Does the CMS-calibrated projected income (base file v4, session 6) give
# marketplace enrollees the premium tax credits CMS actually reports?
#
# Compares, for base-year (2026, current law) observed lawful marketplace
# enrollees under 65, the model's credits and premiums with CMS's 2026 OEP
# state-level PUF (plan selections as of Jan 15, 2026):
#   - share of enrollees with a credit > 0          (APTC_Cnsmr / Cnsmr)
#   - average monthly credit among recipients       (APTC_Cnsmr_Avg_APTC)
#   - average monthly gross premium per enrollee    (Avg_Prm)
#   - average premium after credit, all enrollees   (Avg_Prm_Aftr_APTC)
#   - CSR mix among CSR recipients (73 / 87 / 94)   (CSR_Cnsmr_73/87/94)
# No calibration or choice is involved: the model's premium and credit
# functions are applied to people observed in the marketplace. The model's
# metal tier is unknown per person, so credits and premiums are averaged over
# CMS's 2026 tier shares (bronze 39.85%, silver 42.87%, gold 17.28%), and the
# credit received is capped at the plan's premium. Family credits are split
# equally over members on the plan. CSR levels in the model are eligibility
# (all credit recipients at <= 250% FPL); CMS counts silver buyers only, so
# only the mix across levels is compared.
#
# Configurations: v4 with the income map (default), v4 without it (legacy
# clamp rule), v3 (legacy), all at the default parameters; and (session 10)
# v4 with the map and real 2026 tier prices (state ratios of lowest bronze
# and lowest gold to the benchmark, cm_apply_real_plans()). Plan designs do
# not enter this check. If HISIM_REAL_PLANS=1 is set, the "default" rows
# already use real prices.
#   OMP_NUM_THREADS=1 Rscript choice_model/validation/credit_check.R
# CM_R_DIR (optional) points at a copy of choice_model/R to source instead.
# Writes choice_model/output/credit_check_<stamp>.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
rdir <- Sys.getenv("CM_R_DIR", file.path(root, "choice_model/R"))
for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
sched <- applicable_pct_schedules()$current_law_2026
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
nonexp <- c("AL", "FL", "GA", "KS", "MS", "SC", "TN", "TX", "WI", "WY")

# ---- CMS 2026 -----------------------------------------------------------------------------
x <- fread(Sys.glob(file.path(root, "data/raw/cms_oep_2026_*/unzipped/2026 OEP State-Level Public Use File.csv"))[1], encoding = "UTF-8", header = TRUE)
setnames(x, sub("^﻿", "", names(x)))
x <- x[State_Abrvtn %in% c(state.abb, "DC")]
num <- function(v) suppressWarnings(as.numeric(gsub("[$,%]", "", v)))
cc <- c("Cnsmr", "APTC_Cnsmr", "APTC_Cnsmr_Avg_APTC", "Avg_Prm", "Avg_Prm_Aftr_APTC", "CSR_Cnsmr_73", "CSR_Cnsmr_87", "CSR_Cnsmr_94")
x[, (cc) := lapply(.SD, num), .SDcols = cc]
x[, grp := fifelse(State_Abrvtn %in% nonexp, "nonexp", "exp")]
cms_tab <- function(z) z[, .(share_with_credit = sum(APTC_Cnsmr, na.rm = TRUE) / sum(Cnsmr),
                            avg_credit_recipients = sum(APTC_Cnsmr * APTC_Cnsmr_Avg_APTC, na.rm = TRUE) / sum(APTC_Cnsmr[!is.na(APTC_Cnsmr_Avg_APTC)], na.rm = TRUE),
                            avg_gross_premium = sum(Cnsmr * Avg_Prm, na.rm = TRUE) / sum(Cnsmr[!is.na(Avg_Prm)]),
                            avg_net_premium = sum(Cnsmr * Avg_Prm_Aftr_APTC, na.rm = TRUE) / sum(Cnsmr[!is.na(Avg_Prm_Aftr_APTC)]),
                            csr94_share = sum(CSR_Cnsmr_94, na.rm = TRUE) / sum(CSR_Cnsmr_73 + CSR_Cnsmr_87 + CSR_Cnsmr_94, na.rm = TRUE),
                            csr87_share = sum(CSR_Cnsmr_87, na.rm = TRUE) / sum(CSR_Cnsmr_73 + CSR_Cnsmr_87 + CSR_Cnsmr_94, na.rm = TRUE),
                            csr73_share = sum(CSR_Cnsmr_73, na.rm = TRUE) / sum(CSR_Cnsmr_73 + CSR_Cnsmr_87 + CSR_Cnsmr_94, na.rm = TRUE),
                            enrollees_m = sum(Cnsmr) / 1e6)]
cms <- rbind(cbind(source = "CMS 2026 OEP", grp = "all", cms_tab(x)), cbind(source = "CMS 2026 OEP", grp = x[, sort(unique(grp))],
             rbindlist(lapply(x[, sort(unique(grp))], function(g) cms_tab(x[grp == g])))))

# ---- Model --------------------------------------------------------------------------------
tw <- c(B = 0.3985, S = 0.4287, G = 0.1728)
model_tab <- function(p, prm, label) {
  # Singles observed in the marketplace.
  sg <- build_singles(p, prm); d <- sg$d
  sp <- cm_premiums(d, prm, sched)
  i <- d$obs == "MKT"
  gross <- sp$gross[i, , drop = FALSE]; cr <- sp$ptc[i]
  s <- data.table(w = d$wgt[i], grp = fifelse(d$GESTFIPS[i] %in% c(1, 12, 13, 20, 28, 45, 47, 48, 55, 56), "nonexp", "exp"),
                  credit = rowSums(sweep(pmin(gross, cr), 2, tw, `*`)), gross = rowSums(sweep(gross, 2, tw, `*`)),
                  csr = sp$csr[i])
  # Family members observed in the marketplace; HIU credit split over members on the plan.
  fam <- build_families(p, prm); hu <- fam$hiu; mem <- fam$mem
  fp <- fm_premiums(fam, prm, sched)
  g_on <- tier_mult(hu$base21 * hu$rate_on, tier_ratio(hu$GESTFIPS, prm))
  per <- pmax(hu$n_on, 1)
  h_credit <- rowSums(sweep(pmin(g_on, fp$ptc), 2, tw, `*`)) / per
  h_gross <- rowSums(sweep(g_on, 2, tw, `*`)) / per
  j <- mem$obs_type == "MKT"
  f <- data.table(w = mem$wgt[j], grp = fifelse(mem$GESTFIPS[j] %in% c(1, 12, 13, 20, 28, 45, 47, 48, 55, 56), "nonexp", "exp"),
                  credit = h_credit[mem$h[j]], gross = h_gross[mem$h[j]], csr = fp$csr[mem$h[j]])
  a <- rbind(s, f)
  tab <- function(z) z[, .(share_with_credit = sum(w * (credit > 0)) / sum(w),
                           avg_credit_recipients = sum(w * credit * (credit > 0)) / sum(w * (credit > 0)) / 12,
                           avg_gross_premium = sum(w * gross) / sum(w) / 12,
                           avg_net_premium = sum(w * (gross - credit)) / sum(w) / 12,
                           csr94_share = sum(w * (csr == "S94")) / sum(w * (csr != "S")),
                           csr87_share = sum(w * (csr == "S87")) / sum(w * (csr != "S")),
                           csr73_share = sum(w * (csr == "S73")) / sum(w * (csr != "S")),
                           enrollees_m = sum(w) / 1e6)]
  rbind(cbind(source = label, grp = "all", tab(a)),
        cbind(source = label, grp = c("exp", "nonexp"), rbindlist(lapply(c("exp", "nonexp"), function(g) tab(a[grp == g])))))
}

prm <- cm_params_from_env()
p4 <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v4.rds"))
p3 <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v3.rds"))
prm_legacy <- prm; prm_legacy$mkt_proj_income <- FALSE
out <- rbind(cms,
             model_tab(p4, prm, "model v4, CMS income map (default)"),
             model_tab(p4, cm_apply_real_plans(prm), "model v4, CMS income map, real 2026 tier prices"),
             model_tab(p4, prm_legacy, "model v4, legacy income rule"),
             model_tab(p3, prm_legacy, "model v3 (session 5)"))
num_cols <- setdiff(names(out), c("source", "grp"))
out[, (num_cols) := lapply(.SD, function(v) round(v, 3)), .SDcols = num_cols]
out[, c("avg_credit_recipients", "avg_gross_premium", "avg_net_premium") := lapply(.SD, round), .SDcols = c("avg_credit_recipients", "avg_gross_premium", "avg_net_premium")]
options(width = 200)
print(out[order(grp, source)])
fn <- file.path(root, sprintf("choice_model/output/credit_check_%s.csv", stamp))
fwrite(out, fn)
cat("Wrote", fn, "\n")
