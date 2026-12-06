# Scratch: decompose the alignment multiple by service and age, to see whether
# cell-level scaling can explain CBO's inverted age profile (male 40-64 1.87x
# vs male 19-39 1.36x). Uses nhea_phc cell factors.
suppressPackageStartupMessages({library(data.table); library(haven)})
root <- normalizePath(".")
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)

read_nhe_clean <- function(csv) {
  raw <- fread(csv, header = FALSE, skip = 1, colClasses = "character", fill = TRUE, strip.white = FALSE, encoding = "UTF-8")
  years <- suppressWarnings(as.integer(unlist(raw[1, -1]))); raw <- raw[-1]
  section <- NA_character_; parent <- NA_character_; out <- vector("list", nrow(raw))
  for (i in seq_len(nrow(raw))) {
    lab <- raw[[1]][i]; indent <- nchar(lab) - nchar(sub("^ +", "", lab)); name <- trimws(gsub('"', "", lab))
    if (name == "") next
    if (indent == 0) { section <- name; parent <- NA_character_; next }
    if (name %in% c("Federal","State and Local")) key <- paste0(parent,"|",name) else { key <- name; parent <- name }
    vals <- suppressWarnings(as.numeric(gsub(",","",unlist(raw[i,-1]))))
    out[[i]] <- data.table(section=section,payer=key,year=years,value_m=vals)
  }
  d <- rbindlist(out); d[!is.na(year)]
}
nhe <- read_nhe_clean("scratch/NHE2024_utf8.csv")
f15 <- tail(sort(Sys.glob(file.path(root,"data/raw/meps/h181_*/h181.ssp"))),1)
d15 <- env$read_meps_fyc(f15, "15")
bench <- env$nhea_phc_benchmarks(nhe, 2015L)
al <- env$align_meps_year(d15, bench)
fac <- al$cell_factors
cat("=== nhea_phc 2015 cell factors (service x payer) ===\n")
print(dcast(fac[, .(service = sub("__.*","",cell), payer_group = sub(".*__","",cell), factor)], service ~ payer_group, value.var = "factor"))

# Service-level spending mix and the implied service multiple, by age/sex group.
d <- al$d
cells <- env$cell_names()
svc <- sub("__.*","",cells)
d[, mg := env$model_group(age, female)]
sel <- d$age < 65 & d$full_year_private
tab <- data.table::melt(d[sel, .(mg, w = w_al)][, c(cells) := d[sel, ..cells]], id.vars = c("mg","w"),
                        variable.name = "cell", value.name = "s")
tab[, svc := sub("__.*","",cell)]
tab[, fac := fac$factor[match(cell, fac$cell)]]
tab[, raw := s/fac]   # back out raw dollars (aligned = raw * fac)
# weighted mean raw and aligned per service per group
raw_svc <- tab[, .(raw = sum(raw*w)/sum(w)), by = .(mg, svc)]
aln_svc <- tab[, .(aln = sum(s*w)/sum(w)), by = .(mg, svc)]
m <- merge(raw_svc, aln_svc, by = c("mg","svc"))
m[, multiple := aln/raw]
cat("\n=== implied service-level multiple, by age/sex group (nhea_phc) ===\n")
print(dcast(m[,.(mg,svc,multiple)], mg ~ svc, value.var = "multiple"))
cat("\n=== raw service mix (share of group total spending), by group ===\n")
mix <- m[, .(svc, share_raw = raw/sum(raw)), by = mg]
print(dcast(mix, mg ~ svc, value.var = "share_raw"))
