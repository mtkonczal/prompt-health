# =============================================================================
# exchange_puf_2026.R
# Real 2026 marketplace prices and plan designs from CMS's plan-year 2026
# Exchange public use files (HealthCare.gov states only) and the 2026 OEP plan
# design PUF. Session 10 (step 3 of PROGRESS_PLAN.md section 7).
#
#   Rscript choice_model/data_build/exchange_puf_2026.R
#   Rscript choice_model/data_build/exchange_puf_2026.R YEAR PLAN_DIR OEP_DIR DEDUCTIBLE_WORKBOOK OUTPUT_DIR
#
# Inputs (provenance in each folder's download_info.txt):
#   data/raw/cms_exchange_puf_py2026_*/unzipped/plan-attributes-puf.csv
#   data/raw/cms_exchange_puf_py2026_*/unzipped/rate-puf.csv
#   data/raw/cms_oep_2026_*/unzipped/2014-2026 OEP Plan Design Public Use File.xlsx
#   data/raw/cms_oep_2026_*/unzipped/2026 OEP State-Level Public Use File.csv
# Outputs (small, committed; read by the choice model when HISIM_REAL_PLANS=1):
#   choice_model/data/exchange_py2026_rating_areas.csv  prices by rating area
#   choice_model/data/exchange_py2026_state_tiers.csv   tier price ratios by state (51 rows)
#   choice_model/data/exchange_py2026_designs.csv       plan designs by metal and CSR level
#
# Choices (each documented in choice_model/README.md, "Real plan prices and designs"):
#  1. Plans: individual market, medical (not dental-only), not child-only,
#     offered on the exchange (has a "Standard ... On Exchange Plan" variant).
#     Bronze includes expanded bronze (AV up to 65%). Catastrophic and platinum
#     are not model tiers and are dropped.
#  2. Prices: age-21, non-tobacco IndividualRate (monthly) per plan and rating
#     area. CSR variants share the standard plan's premium. Rates of 0 or
#     >= 9999 (placeholders) are dropped.
#  3. Benchmark = second-lowest silver premium in the rating area; lowest
#     bronze and lowest gold likewise. Plans are counted separately even when
#     premiums tie. LIMITATION: the rate PUF has no county detail, so a plan
#     is treated as available everywhere in a rating area. Where service areas
#     cover only part of a rating area, rating-area minimums are below what a
#     resident of any one county sees (biases levels down more than ratios).
#  4. State tier ratios = unweighted mean over the state's rating areas of
#     lowest bronze / benchmark and lowest gold / benchmark. There is no
#     county-to-rating-area crosswalk in the downloaded files, so rating areas
#     cannot be weighted by enrollment. The state's mean age-21 benchmark is
#     kept for comparison with the PolicyEngine-imputed benchmark.
#  5. The 21 state-based-exchange states (not in the PUF) get the
#     HealthCare.gov average ratios, weighted by state 2026 OEP plan selections.
#  6. Designs (one national design per metal and CSR level): the deductible is
#     CMS's enrollment-weighted 2026 average combined medical + drug
#     deductible for HealthCare.gov plan selections (OEP plan design PUF,
#     Table 4). Coinsurance and the out-of-pocket maximum are plan-count medians
#     from the plan attributes PUF, from whichever plan set's mean deductible
#     is closest to CMS's enrollment-weighted average: all on-exchange plans,
#     or the three cheapest plans of each metal in each rating area. (Run
#     2026-11-26: all on-exchange plans; the cheapest-3 set has higher
#     deductibles than what people buy. The two sets' medians are within $200.) Coinsurance is the in-network tier-1
#     coinsurance after the deductible (integrated medical and drug, or the
#     medical one when separate); MOOP is the in-network tier-1 individual
#     maximum (integrated). Copays are not representable in the model's
#     out-of-pocket function (deductible, coinsurance, maximum) and are ignored.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
args <- commandArgs(TRUE)
if (!length(args)) {
  args <- c("2026", Sys.glob(file.path(root, "data/raw/cms_exchange_puf_py2026_*/unzipped"))[1],
            Sys.glob(file.path(root, "data/raw/cms_oep_2026_*/unzipped"))[1],
            "2014-2026 OEP Plan Design Public Use File.xlsx", file.path(root, "choice_model/data"))
  args[4L] <- file.path(args[3L], args[4L])
}
stopifnot(length(args) == 5L, grepl("^20[0-9]{2}$", args[1L]))
year <- args[1L]
pdir <- args[2L]
odir <- args[3L]
deductibles <- args[4L]
out_dir <- args[5L]
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
out_file <- function(suffix) file.path(out_dir, sprintf("exchange_py%s_%s.csv", year, suffix))
options(width = 200)

fips <- c(AL = 1, AK = 2, AZ = 4, AR = 5, CA = 6, CO = 8, CT = 9, DE = 10, DC = 11, FL = 12, GA = 13, HI = 15, ID = 16,
          IL = 17, IN = 18, IA = 19, KS = 20, KY = 21, LA = 22, ME = 23, MD = 24, MA = 25, MI = 26, MN = 27, MS = 28,
          MO = 29, MT = 30, NE = 31, NV = 32, NH = 33, NJ = 34, NM = 35, NY = 36, NC = 37, ND = 38, OH = 39, OK = 40,
          OR = 41, PA = 42, RI = 44, SC = 45, SD = 46, TN = 47, TX = 48, UT = 49, VT = 50, VA = 51, WA = 53, WV = 54,
          WI = 55, WY = 56)
money <- function(v) suppressWarnings(as.numeric(gsub("[$,]|per (person|group)", "", v)))
pct <- function(v) {
  v <- trimws(v)
  out <- suppressWarnings(as.numeric(sub("%.*$", "", v)) / 100)
  out[grepl("^No Charge", v)] <- 0
  out
}

# ---- 1. Plan attributes ---------------------------------------------------------------------
pa <- fread(file.path(pdir, "plan-attributes-puf.csv"), encoding = "UTF-8")
setnames(pa, sub("^﻿", "", names(pa)))
stopifnot(all(pa$BusinessYear == as.integer(year)))
pa <- pa[MarketCoverage == "Individual" & DentalOnlyPlan == "No" & ChildOnlyOffering != "Allows Child-Only" &
           MetalLevel %in% c("Bronze", "Expanded Bronze", "Silver", "Gold")]
pa[, `:=`(scid = substr(PlanId, 1, 14), metal = substr(sub("Expanded ", "", MetalLevel), 1, 1))]
on_ex <- pa[grepl("On Exchange Plan$", CSRVariationType), unique(scid)]
pa <- pa[scid %in% on_ex]
# Variant code: standard on-exchange (-01) and silver CSR variants (-04, -05, -06).
pa[, variant := fcase(grepl("On Exchange Plan$", CSRVariationType), metal,
                      CSRVariationType == "73% AV Level Silver Plan", "S73",
                      CSRVariationType == "87% AV Level Silver Plan", "S87",
                      CSRVariationType == "94% AV Level Silver Plan", "S94", default = NA_character_)]
des <- pa[!is.na(variant)]
des[, integ := MedicalDrugDeductiblesIntegrated == "Yes"]
des[, D := fifelse(integ, money(TEHBDedInnTier1Individual),
                   money(MEHBDedInnTier1Individual) + fcoalesce(money(DEHBDedInnTier1Individual), 0))]
des[, c1 := fifelse(integ, pct(TEHBDedInnTier1Coinsurance), pct(MEHBDedInnTier1Coinsurance))]
des[, M := fcoalesce(money(TEHBInnTier1IndividualMOOP), money(MEHBInnTier1IndividualMOOP))]
des[, av := pct(IssuerActuarialValue)]
cat(sprintf("Plan variants with designs: %d (%d standard components); missing D %d, c1 %d, M %d\n",
            nrow(des), uniqueN(des$scid), des[is.na(D), .N], des[is.na(c1), .N], des[is.na(M), .N]))

# ---- 2. Rates at age 21 ---------------------------------------------------------------------
r <- fread(file.path(pdir, "rate-puf.csv"), select = c("StateCode", "PlanId", "RatingAreaId", "Age", "IndividualRate"))
r <- r[Age == "21" & IndividualRate > 0 & IndividualRate < 9999]
plan_metal <- unique(pa[, .(scid, metal)])
r <- merge(r, plan_metal, by.x = "PlanId", by.y = "scid")
stopifnot(r[, .N, by = .(PlanId, RatingAreaId)][, max(N)] == 1)
cat(sprintf("Age-21 rates: %d plan x rating-area cells, %d plans, %d states, %d rating areas\n",
            nrow(r), uniqueN(r$PlanId), uniqueN(r$StateCode), uniqueN(r[, paste(StateCode, RatingAreaId)])))

nth <- function(x, k) { x <- sort(x); if (length(x) >= k) x[k] else NA_real_ }
ra <- r[, .(n_B = sum(metal == "B"), n_S = sum(metal == "S"), n_G = sum(metal == "G"),
            B_min = nth(IndividualRate[metal == "B"], 1), B_med = median(IndividualRate[metal == "B"]),
            S_min = nth(IndividualRate[metal == "S"], 1), S_2nd = nth(IndividualRate[metal == "S"], 2),
            S_med = median(IndividualRate[metal == "S"]),
            G_min = nth(IndividualRate[metal == "G"], 1), G_med = median(IndividualRate[metal == "G"])),
        by = .(state = StateCode, rating_area = RatingAreaId)]
# A rating area with one silver plan: that plan is the benchmark (flagged).
ra[, bench_one_silver := is.na(S_2nd)]
ra[is.na(S_2nd), S_2nd := S_min]
ra[, `:=`(ratio_B = B_min / S_2nd, ratio_G = G_min / S_2nd, ratio_Smin = S_min / S_2nd,
          ratio_Bmed = B_med / S_2nd, ratio_Gmed = G_med / S_2nd)]
cat(sprintf("Rating areas: %d; with one silver plan: %d; missing bronze %d, gold %d\n", nrow(ra),
            ra[bench_one_silver == TRUE, .N], ra[is.na(B_min), .N], ra[is.na(G_min), .N]))
setorder(ra, state, rating_area)
fwrite(ra, out_file("rating_areas"))

# ---- 3. State tier ratios -------------------------------------------------------------------
oep <- fread(file.path(odir, sprintf("%s OEP State-Level Public Use File.csv", year)), encoding = "UTF-8", header = TRUE)
setnames(oep, sub("^﻿", "", names(oep)))
oep <- oep[State_Abrvtn %in% names(fips), .(state = State_Abrvtn, platform = Pltfrm, cms_selections = as.numeric(gsub(",", "", Cnsmr)))]
st <- ra[, .(n_rating_areas = .N, ratio_B = mean(ratio_B, na.rm = TRUE), ratio_G = mean(ratio_G, na.rm = TRUE),
             ratio_Smin = mean(ratio_Smin), ratio_Bmed = mean(ratio_Bmed, na.rm = TRUE), ratio_Gmed = mean(ratio_Gmed, na.rm = TRUE),
             ratio_B_sd = sd(ratio_B, na.rm = TRUE), ratio_G_sd = sd(ratio_G, na.rm = TRUE),
             bench21_monthly = mean(S_2nd)), by = state]
st <- merge(data.table(state = names(fips), GESTFIPS = unname(fips)), st, by = "state", all.x = TRUE)
st <- merge(st, oep, by = "state", all.x = TRUE)
st[, source := fifelse(is.na(ratio_B), "HealthCare.gov average (state-based exchange, not in PUF)", paste("Exchange PUF PY", year, sep = ""))]
hc <- st[!is.na(ratio_B)]
fill <- c(ratio_B = hc[, weighted.mean(ratio_B, cms_selections)], ratio_G = hc[, weighted.mean(ratio_G, cms_selections)],
          ratio_Smin = hc[, weighted.mean(ratio_Smin, cms_selections)], ratio_Bmed = hc[, weighted.mean(ratio_Bmed, cms_selections)],
          ratio_Gmed = hc[, weighted.mean(ratio_Gmed, cms_selections)])
for (v in names(fill)) st[is.na(get(v)), (v) := fill[[v]]]
cat(sprintf("\nHealthCare.gov average (weighted by %s OEP plan selections): lowest bronze / benchmark %.3f, lowest gold / benchmark %.3f, lowest silver / benchmark %.3f\n",
            year, fill[["ratio_B"]], fill[["ratio_G"]], fill[["ratio_Smin"]]))
cat(sprintf("  median plans: bronze %.3f, gold %.3f. Model's representative ratios: B 0.80, S 1.00, G 1.05\n", fill[["ratio_Bmed"]], fill[["ratio_Gmed"]]))
cat(sprintf("  across states: bronze %.3f-%.3f, gold %.3f-%.3f; states with gold below the benchmark: %d of %d\n",
            hc[, min(ratio_B)], hc[, max(ratio_B)], hc[, min(ratio_G)], hc[, max(ratio_G)], hc[ratio_G < 1, .N], nrow(hc)))
setorder(st, GESTFIPS)
fwrite(st, out_file("state_tiers"))

# ---- 4. Plan designs ------------------------------------------------------------------------
# Plan sets: all on-exchange plans, and the 3 cheapest plans of each metal in
# each rating area (CSR variants inherit their standard plan's rank).
r[, rk := frank(IndividualRate, ties.method = "first"), by = .(StateCode, RatingAreaId, metal)]
cheap3 <- r[rk <= 3, .(n_cells = .N), by = PlanId]          # weight: number of rating areas where it is a cheapest-3 plan
des <- merge(des, cheap3, by.x = "scid", by.y = "PlanId", all.x = TRUE)
des[is.na(n_cells), n_cells := 0L]
summ <- function(z, w, set) data.table::copy(z)[, w := w][, .(set = set, n_plans = .N, D_mean = weighted.mean(D, w, na.rm = TRUE),
                                   c1_mean = weighted.mean(c1, w, na.rm = TRUE), c1_median = median(rep(c1, w), na.rm = TRUE),
                                   M_mean = weighted.mean(M, w, na.rm = TRUE), M_median = median(rep(M, w), na.rm = TRUE),
                                   av_issuer = weighted.mean(av, w, na.rm = TRUE)), by = variant]
d_all <- summ(des, rep(1L, nrow(des)), "all on-exchange plans")
d_ch <- summ(des[n_cells > 0], des[n_cells > 0, n_cells], "3 cheapest per rating area")

# CMS enrollment-weighted average deductible (medical + drug), HealthCare.gov 2026 plan selections.
pd <- suppressMessages(readxl::read_excel(deductibles, sheet = "Deductibles", col_names = FALSE))
pd <- as.matrix(pd)
hdr <- which(pd[, 1] == "Plan Year")
t4 <- hdr[2]                               # Table 4: averages (Table 3 medians, header hdr[1])
stopifnot(grepl("Table 4", pd[t4 - 2, 2]))
row_year <- t4 + which(pd[(t4 + 1):(t4 + 20), 1] == year)
stopifnot(length(row_year) == 1L)
cols <- pd[t4, ]; md <- which(cols == "Bronze")[2]                # second block: medical + drug
stopifnot(grepl("Medical \\+ Drug", pd[t4 - 1, md - 1]) || grepl("Medical \\+ Drug", paste(pd[t4 - 1, ], collapse = " ")))
lab <- c(Bronze = "B", Silver = "S", `73% AV CSR` = "S73", `87% AV CSR` = "S87", `94% AV CSR` = "S94", Gold = "G")
cms_d <- data.table(variant = unname(lab), D_cms = sapply(names(lab), function(k) as.numeric(pd[row_year, md - 1 + which(cols[md:(md + 8)] == k)[1]])))
stopifnot(!anyNA(cms_d$D_cms))
cat(sprintf("\nCMS %s enrollment-weighted average deductible (medical + drug, HealthCare.gov plan selections):\n", year)); print(cms_d)

cmp <- merge(rbind(d_all, d_ch), cms_d, by = "variant")
cat("\nPlan attributes by plan set vs CMS's enrollment-weighted deductible:\n")
print(cmp[order(variant, set), .(variant, set, n_plans, D_mean = round(D_mean), D_cms, c1_mean = round(c1_mean, 3), c1_median,
                                 M_mean = round(M_mean), M_median, av_issuer = round(av_issuer, 3))])

# Chosen design: CMS's enrollment-weighted deductible; coinsurance and MOOP
# (plan-count medians) from the plan set whose mean deductible is closest to
# CMS's enrollment-weighted average (sum of absolute gaps over the six
# variants), i.e. the set that looks most like what people buy. Rounded to $50
# and to 0.05.
gap <- cmp[, .(gap = sum(abs(D_mean - D_cms))), by = set][order(gap)]
cat("\nMean absolute deductible gap to CMS by plan set:\n"); print(gap)
pick <- gap$set[1]
cat(sprintf("Using coinsurance and MOOP from: %s\n", pick))
ord <- c("B", "S", "G", "S73", "S87", "S94")
out <- merge(cms_d, cmp[set == pick, .(variant, c1 = c1_median, M = M_median, M_mean, av_issuer, n_plans)], by = "variant")
out <- out[match(ord, variant)]
out[, `:=`(D = round(D_cms / 50) * 50, c1 = round(c1 / 0.05) * 0.05, M = round(M / 50) * 50)]
out[, D := pmin(D, M)]
out <- out[, .(plan = variant, D, c1, M, D_cms_enrollment_weighted = D_cms, M_mean = round(M_mean),
               av_issuer = round(av_issuer, 3), n_plans = n_plans, plan_set = pick)]
cat("\nChosen designs (deductible, coinsurance, out-of-pocket maximum):\n"); print(out)
cat("Current representative designs in 00_params.R: D B 7500, S 5300, G 1600, S73 4500, S87 800, S94 100; c1 B .40, S .30, G .20, S73 .25, S87 .15, S94 .10; M B/S 10600, G 8000, S73 8450, S87/S94 3500\n")
fwrite(out, out_file("designs"))
cat("Wrote", out_file("{rating_areas,state_tiers,designs}"), "\n")
