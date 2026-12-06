# Scratch: coverage-concept (A4) and external-benchmark (B5) checks on 2015.
suppressPackageStartupMessages({library(data.table); library(haven)})
root <- normalizePath(".")
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)

f15 <- tail(sort(Sys.glob(file.path(root, "data/raw/meps/h181_*/h181.ssp"))), 1)
d15 <- env$read_meps_fyc(f15, "15")

gm <- function(d, w, sel) {
  x <- data.table(mg = as.character(env$model_group(d$age, d$female)), s = d$TOTEXP, w = w)[d$age < 65 & sel]
  rbind(x[, .(group = "total", mean = sum(s*w)/sum(w))], x[, .(mean = sum(s*w)/sum(w)), by = .(group = mg)])
}
fy <- gm(d15, d15$PERWT, d15$full_year_private)
an <- gm(d15, d15$PERWT, d15$any_private)
cat("=== raw MEPS 2015: full-year vs any private, under 65 (total spending, all payers) ===\n")
print(merge(fy, an, by = "group", suffixes = c("_fullyear", "_anypriv")))

# NHEA PHI per enrollee, 2015, from the state-residence file (US total).
st <- env$read_state_phi_per_enrollee(pick <- tail(sort(Sys.glob(file.path(root,"data/raw/nhe/nhe_state_residence_*/PHI_PER_ENROLLEE20.CSV"))),1), years = 2015:2015)
# read the raw file to get the US total PHI per enrollee for 2015
raw <- fread(pick)
cat("\n=== state PHI per enrollee file: US row, 2015 col ===\n")
print(raw[Group == "United States", .(Y2014, Y2015, Y2016, Y2017, Y2018, Y2019)])

# Under-65 private enrollees in 2015 (CPS ~): report count if available
cat("\nRaw MEPS 2015 weighted count: full-year private <65 =", round(sum(d15$PERWT[d15$age<65 & d15$full_year_private])/1e6,1), "M; any private <65 =",
    round(sum(d15$PERWT[d15$age<65 & d15$any_private])/1e6,1), "M\n")
