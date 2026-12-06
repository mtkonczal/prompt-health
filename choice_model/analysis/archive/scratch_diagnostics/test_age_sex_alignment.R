# Scratch: test whether releasing the age x sex rake in the high-cost step lets
# the alignment shift spending toward older groups (CBO's shape: male 40-64 up,
# young adults down). We re-implement align_meps_year with a flag to drop the
# age x sex fixed margin in step 2, and with optional age-targeted upweights.
suppressPackageStartupMessages({library(data.table); library(haven)})
root <- normalizePath(".")
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)

read_nhe_clean <- function(csv) {
  raw <- fread(csv, header=FALSE, skip=1, colClasses="character", fill=TRUE, strip.white=FALSE, encoding="UTF-8")
  years <- suppressWarnings(as.integer(unlist(raw[1,-1]))); raw <- raw[-1]
  section <- NA_character_; parent <- NA_character_; out <- vector("list", nrow(raw))
  for (i in seq_len(nrow(raw))) {
    lab <- raw[[1]][i]; indent <- nchar(lab) - nchar(sub("^ +","",lab)); name <- trimws(gsub('"',"",lab))
    if (name=="") next
    if (indent==0) { section<-name; parent<-NA_character_; next }
    if (name %in% c("Federal","State and Local")) key<-paste0(parent,"|",name) else { key<-name; parent<-name }
    vals <- suppressWarnings(as.numeric(gsub(",","",unlist(raw[i,-1]))))
    out[[i]] <- data.table(section=section,payer=key,year=years,value_m=vals)
  }
  d <- rbindlist(out); d[!is.na(year)]
}
nhe <- read_nhe_clean("scratch/NHE2024_utf8.csv")
f15 <- tail(sort(Sys.glob(file.path(root,"data/raw/meps/h181_*/h181.ssp"))),1)
d15 <- env$read_meps_fyc(f15, "15")
bench <- env$nhea_phc_benchmarks(nhe, 2015L)

grp_means <- function(d, spend, w) {
  x <- data.table(mg=as.character(env$model_group(d$age,d$female)), s=spend, w=w)[d$age<65 & d$full_year_private]
  rbind(x[,.(group="total",mean=sum(s*w)/sum(w))], x[,.(mean=sum(s*w)/sum(w)),by=.(group=mg)])
}

# Variant align: high-cost upweight by AGE x SEX group instead of coverage group,
# closing the PHC gap, without raking age x sex back down.
align_by_agesex <- function(d, bench, gap_close=0.40, top_share=0.03) {
  d <- data.table::copy(d); w0 <- d$PERWT
  cells <- env$cell_names(); agesex <- env$meps_age_sex(d$age, d$female)
  bench[, payer_group := names(env$bsp_payer_groups)[match(payer, sapply(env$bsp_payer_groups, function(z) z$bsp[1]))]]
  bench[payer %in% env$bsp_payer_groups$other$bsp, payer_group := "other"]
  bcell <- bench[, .(bench_b=sum(bench_b)), by=.(service,payer_group)]
  bcell[, cell := paste(service,payer_group,sep="__")]; bpay <- stats::setNames(bcell[,sum(bench_b),by=payer_group]$V1, bcell[,sort(unique(payer_group))])
  tab <- function(x,w) tapply(w, as.character(x), sum)
  # step 1 Medicaid upweight (unchanged)
  mcd <- d$MCDEV==1; tgt<-tab(mcd,w0); tgt["TRUE"]<-tgt["TRUE"]*1.11; tgt["FALSE"]<-sum(w0)-tgt["TRUE"]
  w1 <- env$rake_weights(w0, list(list(x=agesex,target=tab(agesex,w0)), list(x=d$POVCAT,target=tab(d$POVCAT,w0)),
                                 list(x=d$MCREV==1,target=tab(d$MCREV==1,w0)), list(x=d$UNINS==1,target=tab(d$UNINS==1,w0)),
                                 list(x=mcd,target=tgt)))
  # step 2 high-cost upweight BY AGE x SEX, closing gap in total per age-sex
  top <- env$top_share_flag(d$TOTEXP, w1, agesex, top_share)  # top 3% within each age-sex cell
  at <- paste(agesex, top, sep="_")
  base_as <- tab(agesex, w1); base_top <- tab(agesex[top], w1[top])
  # target: raise each age-sex cell's total spending toward NHEA by closing gap_close
  raw_as <- tapply(d$TOTEXP*w1, as.character(agesex), sum)
  # NHEA age-sex target unavailable; instead scale all cells to PHC by a common factor,
  # then solve weights so the upweight raises total spending by gap_close of the PHC gap.
  phc_gap <- (sum(bpay) - sum(raw_as)/1e9)
  # per-age-sex gap proportional to its raw total
  tgt_spend <- raw_as + gap_close * phc_gap*1e9 * raw_as/sum(raw_as)
  w_step2 <- function(a) {
    tg <- c(); for (g in unique(agesex)) {
      tg[paste0(g,"_TRUE")] <- base_top[g]*(1+a); tg[paste0(g,"_FALSE")] <- base_as[g]-base_top[g]*(1+a)
    }
    env$rake_weights(w1, list(list(x=at,target=tg)), tol=1e-7)
  }
  obj <- function(a) { m <- tapply(d$TOTEXP*w_step2(a), as.character(agesex), sum); sum(((m-tgt_spend)/tgt_spend)^2) }
  a0 <- optim(rep(0.1, length(unique(agesex))), obj, method="L-BFGS-B", lower=0, upper=5)$par
  w2 <- w_step2(a0)
  # step 3 cell scaling (unchanged)
  mcell <- colSums(d[, ..cells]*w2)/1e9
  fac <- bcell[match(cells, cell), bench_b]/mcell; fac[!is.finite(fac)]<-1
  for (k in seq_along(cells)) data.table::set(d, j=cells[k], value=d[[cells[k]]]*fac[k])
  d[, tot_al := rowSums(.SD), .SDcols=cells]; d[, w_al := w2]
  d
}

for (gc in c(0.40, 0.60, 1.0)) {
  d2 <- align_by_agesex(d15, bench, gap_close=gc)
  m <- grp_means(d2, d2$tot_al, d2$w_al); setnames(m, "mean", paste0("agesex_gap",gc*100))
  if (gc==0.40) res <- m else res <- merge(res, m, by="group")
}
cbo <- c(total=6962,kids_0_18=3257,male_19_39=2896,female_19_39=5471,male_40_64=9905,female_40_64=10110)
res <- cbind(res, cbo=as.numeric(cbo[res$group]))
print(res)
for (cn in c("agesex_gap40","agesex_gap60","agesex_gap100"))
  cat(sprintf("%-14s total %.0f (%.2f) | m40-64 %.0f (%.2f) | m19-39 %.0f (%.2f)\n", cn,
      res[1][[cn]], res[1][[cn]]/6962, res[group=="male_40_64"][[cn]], res[group=="male_40_64"][[cn]]/9905,
      res[group=="male_19_39"][[cn]], res[group=="male_19_39"][[cn]]/2896))
