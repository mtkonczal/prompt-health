# t7b: CMS 2026 OEP silver CSR shares (state x metal file), national, consumer-weighted.
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
f <- "data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP State, Metal Level, and Enrollment Status Public Use File.csv"
x <- fread(f, na.strings = c("N/A", "", "NR"), encoding = "UTF-8")
setnames(x, 1, "State_Abrvtn")
num <- function(v) as.numeric(gsub("[$,]", "", v))
x <- x[State_Abrvtn != "Total"]   # drop the national total row (it holds counts and would double count)
x[, Cnsmr_n := num(Cnsmr)]
print(x[, .(n = .N, cons = sum(Cnsmr_n, na.rm = TRUE)), by = .(Metal_Lvl, Enrlmt_Stus)])
cols <- c("Cnsmr_Wth_APTC_CSR","CSR_Cnsmr","CSR_Cnsmr_73","CSR_Cnsmr_87","CSR_Cnsmr_94","CSR_Cnsmr_AIAN","APTC_Cnsmr",
          "FPL_LT100","FPL_100_138","FPL_100_150","FPL_150_200","FPL_200_250","FPL_250_300","FPL_300_400","FPL_400_500","FPL_GT500","FPL_OTHR")
wm <- function(d) { r <- sapply(cols, function(cc) { v <- num(d[[cc]]); ok <- !is.na(v) & !is.na(d$Cnsmr_n); sum(v[ok] * d$Cnsmr_n[ok]) / sum(d$Cnsmr_n[ok]) }); r }
# HealthCare.gov states only: SBE states report CSR level as NR. Shares are consumer-weighted across state rows.
x <- x[Pltfrm == "HC.gov"]
res <- rbindlist(lapply(c("S","B","G"), function(m) { d <- x[Metal_Lvl == m & Enrlmt_Stus == "All"]
  data.table(metal = m, consumers_m = sum(d$Cnsmr_n, na.rm = TRUE) / 1e6, t(wm(d))) }))
print(t(res), quote = FALSE)
fwrite(res, "choice_model/output/s15_t7b_cms_silver_csr_shares.csv")
print(unique(x$Metal_Lvl)); print(unique(x$Enrlmt_Stus))
