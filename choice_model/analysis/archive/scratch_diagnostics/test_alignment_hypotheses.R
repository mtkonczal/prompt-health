# Scratch: test alternative alignment hypotheses on MEPS 2015 against CBO's
# Figure 9 aligned-MEPS actual (total 6,962; kids 3,257; m19-39 2,896;
# f19-39 5,471; m40-64 9,905; f40-64 10,110). Reads NHE from a CP1252-clean
# copy to avoid the em-dash encoding crash in read_nhe_service_source().
suppressPackageStartupMessages({library(data.table); library(haven)})

root <- normalizePath(".")
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)

# --- read NHE (clean) -------------------------------------------------------
read_nhe_clean <- function(csv) {
  raw <- fread(csv, header = FALSE, skip = 1, colClasses = "character", fill = TRUE,
               strip.white = FALSE, encoding = "UTF-8")
  years <- suppressWarnings(as.integer(unlist(raw[1, -1]))); raw <- raw[-1]
  section <- NA_character_; parent <- NA_character_
  out <- vector("list", nrow(raw))
  for (i in seq_len(nrow(raw))) {
    lab <- raw[[1]][i]
    indent <- nchar(lab) - nchar(sub("^ +", "", lab))
    name <- trimws(gsub('"', "", lab))
    if (name == "") next
    if (indent == 0) { section <- name; parent <- NA_character_; next }
    if (name %in% c("Federal", "State and Local")) key <- paste0(parent, "|", name) else { key <- name; parent <- name }
    vals <- suppressWarnings(as.numeric(gsub(",", "", unlist(raw[i, -1]))))
    out[[i]] <- data.table(section = section, payer = key, year = years, value_m = vals)
  }
  d <- rbindlist(out); d[!is.na(year)]
}

nhe <- read_nhe_clean("scratch/NHE2024_utf8.csv")
f15 <- tail(sort(Sys.glob(file.path(root, "data/raw/meps/h181_*/h181.ssp"))), 1)
d15 <- env$read_meps_fyc(f15, "15")

cbo <- c(total = 6962, kids_0_18 = 3257, male_19_39 = 2896, female_19_39 = 5471, male_40_64 = 9905, female_40_64 = 10110)

grp_means <- function(d, spend, w) {
  x <- data.table(mg = as.character(env$model_group(d$age, d$female)), s = spend, w = w)[d$age < 65 & d$full_year_private]
  rbind(x[, .(group = "total", mean = sum(s * w) / sum(w))], x[, .(mean = sum(s * w) / sum(w)), by = .(group = mg)])
}

report <- function(name, d, spend, w) {
  m <- grp_means(d, spend, w)
  setnames(m, "mean", name)
  m
}

res <- report("raw", d15, d15$TOTEXP, d15$PERWT)

run <- function(label, bench, gap_close = 0.40, top_share = 0.03, max_top = 2, medicaid_up = 0.11) {
  al <- env$align_meps_year(d15, bench, medicaid_upweight = medicaid_up, top_share = top_share,
                            gap_close = gap_close, max_top_upweight = max_top)
  r <- report(label, al$d, al$d$tot_al, al$d$w_al)
  list(res = r, top = al$top_upweight)
}

bench_phc <- env$nhea_phc_benchmarks(nhe, 2015L)
bench_full <- env$nhea_full_benchmarks(nhe, 2015L)
bench_bsp <- env$meps_consistent_benchmarks(nhe, 2015L, "base_file/R/health_spending/bsp2010_table1.csv")

# Baseline (reproduce nhea_phc)
a <- run("phc_gap40", bench_phc); res <- merge(res, a$res, by = "group"); cat("top upweights gap40:", a$top, "\n")

# H1: close more of the gap with high-cost weights
a <- run("phc_gap100", bench_phc, gap_close = 1.0); res <- merge(res, a$res, by = "group"); cat("top upweights gap100:", a$top, "\n")

# H1b: top 5% share
a <- run("phc_top5", bench_phc, top_share = 0.05); res <- merge(res, a$res, by = "group"); cat("top upweights top5:", a$top, "\n")

# H1c: higher cap
a <- run("phc_cap3", bench_phc, gap_close = 1.0, max_top = 3); res <- merge(res, a$res, by = "group"); cat("top upweights cap3:", a$top, "\n")

# Reference: CBO
res <- cbind(res, cbo = as.numeric(cbo[res$group]))

cat("\n=== Figure 9 group means, 2015 aligned MEPS (CBO actual total 6,962) ===\n")
print(res, row.names = FALSE)

cat("\n=== ratios to CBO (last four columns) ===\n")
for (cn in c("raw", "phc_gap40", "phc_gap100", "phc_top5", "phc_cap3"))
  cat(sprintf("%-12s total ratio %.3f | m40-64 ratio %.3f | f19-39 ratio %.3f\n",
              cn, res[1][[cn]]/6962, res[group=="male_40_64"][[cn]]/9905, res[group=="female_19_39"][[cn]]/5471))
