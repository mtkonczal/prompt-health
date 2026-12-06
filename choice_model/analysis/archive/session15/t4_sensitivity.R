suppressPackageStartupMessages(library(data.table))
Sys.setenv(HISIM_TRANSITION="1")
for (f in c("R/00_params.R","R/15_transition.R")) source(file.path("choice_model",f))
x <- rbindlist(lapply(c("choice_model/output/projection_aligned_s15t4a.csv","choice_model/output/projection_aligned_s15t4b.csv"), fread))
W <- dcast(x[year %in% 2026:2035], year+scenario ~ measure, value.var="value")
d <- W[scenario=="perm_offers"][order(year)]
S <- data.table(year=d$year,D_ss=d$d_insured,D_fix=d$d_insured_fixprem,b_ss=d$bench_pct,c_ss=d$d_ptc_full_nominal_b)
cbo <- c(2.0,3.5,3.7,3.6,3.6,3.5,3.6,3.7,3.8,3.8)
best <- NULL
for (lc in seq(.5,1,.01)) { r <- trans_path(S,Inf,1,0.32,lc,0.61); e <- mean(abs(r$X-cbo)); if (is.null(best)||e<best[2]) best <- c(lc,e) }
cat("61734 in-sample best lambda_c (sensitivity only, NOT used):",best,"\n")
for (lc in c(0.72,0.9,1)) { r <- trans_path(S,Inf,1,0.32,lc,0.61); cat("lc",lc,"X:",round(r$X[1:5],2),"\n") }
# 2026 phi sensitivity: 61734 with v<1
for (v in c(0.6,0.8,1)) { r <- trans_path(S,Inf,v,0.32,0.72,0.61); cat("v",v,"X2026",round(r$X[1],2),"\n") }
