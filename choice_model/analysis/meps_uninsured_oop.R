# =============================================================================
# meps_uninsured_oop.R
# Empirical targets for the uninsured alternative: out-of-pocket payments and
# total payments of full-year uninsured people ages 19-64 in MEPS-HC 2023 and
# 2024, by family income relative to poverty (POVCAT), in 2026 dollars.
#
#   Rscript choice_model/analysis/meps_uninsured_oop.R
#
# MEPS records payments, not charges: care given free or never paid (charity,
# bad debt) is missing from TOTEXP. So these are what the uninsured pay and
# what is paid for them, not the full cost of their care.
# Aging to 2026 uses the same PGM series as the spending imputation.
# Writes choice_model/output/meps_uninsured_oop_targets.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = env)
inp <- env$hs_inputs(root)
prem <- env$pgm_level(inp$pgm, c(2023, 2024, 2026))

files <- list(`23` = Sys.glob("data/raw/meps/h251_*/h251.dta"), `24` = Sys.glob("data/raw/meps/h256_*/h256.dta"))
d <- rbindlist(lapply(names(files), function(yy) {
  v <- c("AGELAST", paste0(c("PERWT", "INSCOV", "POVCAT", "TOTSLF", "TOTEXP", "FAMSZE"), yy, c("F", "", "", "", "", "")))
  x <- as.data.table(haven::zap_labels(haven::read_dta(files[[yy]], col_select = dplyr::all_of(v))))
  setnames(x, sub(paste0(yy, "F?$"), "", names(x)))
  x[, `:=`(year = 2000L + as.integer(yy), to2026 = unname(prem["2026"] / prem[paste0("20", yy)]))]
  x[PERWT > 0]
}))
d[, `:=`(oop26 = TOTSLF * to2026, exp26 = TOTEXP * to2026, w = PERWT / 2)]   # two years pooled: half weights
d[, band := factor(POVCAT, 1:5, c("lt100", "100_125", "125_200", "200_400", "ge400"))]
wq <- function(x, w, q) { o <- order(x); x <- x[o]; w <- w[o]; x[which(cumsum(w) >= q * sum(w))[1]] }
summ <- function(x) x[, .(n = .N, pop_m = sum(w) / 1e6,
                          mean_oop = weighted.mean(oop26, w), mean_exp = weighted.mean(exp26, w),
                          oop_share_of_payments = sum(w * oop26) / sum(w * exp26),
                          share_oop_gt1000 = weighted.mean(oop26 > 1000, w),
                          p90_oop = wq(oop26, w, 0.90), p99_oop = wq(oop26, w, 0.99),
                          sd_oop = sqrt(weighted.mean((oop26 - weighted.mean(oop26, w))^2, w)))]
un <- d[INSCOV == 3 & AGELAST >= 19 & AGELAST <= 64]
pv <- d[INSCOV == 1 & AGELAST >= 19 & AGELAST <= 64]
out <- rbind(
  cbind(group = "uninsured_fullyear", rbind(cbind(band = "all", summ(un)), un[, summ(.SD), by = band][order(band)][, band := as.character(band)])),
  cbind(group = "any_private", rbind(cbind(band = "all", summ(pv)), pv[, summ(.SD), by = band][order(band)][, band := as.character(band)]))
)
print(out[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 3) else z)], nrows = 50)
cat(sprintf("\nAging factors to 2026: 2023 %.3f, 2024 %.3f\n", prem["2026"] / prem["2023"], prem["2026"] / prem["2024"]))
fwrite(out, "choice_model/output/meps_uninsured_oop_targets.csv")
