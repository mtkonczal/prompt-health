suppressMessages(library(data.table)); d <- "data/processed/base_file/"
for (k in c("persons_v4","hiu_wealth_v4")) {
  a <- readRDS(paste0(d,"asec2026_",k,".rds")); b <- readRDS(paste0(d,"asec2026_",k,"_chk.rds"))
  cat(k, "chk chain identical to committed:", isTRUE(all.equal(a, b, check.attributes=FALSE)), "\n") }
v4 <- as.data.table(readRDS(paste0(d,"asec2026_persons_v4.rds"))); v5 <- as.data.table(readRDS(paste0(d,"asec2026_persons_v4_v5a.rds")))
f <- function(p) p[A_AGE<=18, .(medicaid=sum(wgt*cov_medicaid_adj)/1e6, esi=sum(wgt*cov_esi_adj)/1e6, unins=sum(wgt*uninsured_adj)/1e6, dual=sum(wgt*(cov_medicaid_adj==1&cov_esi_adj==1))/1e6, mkt=sum(wgt*cov_marketplace_adj)/1e6)]
print(rbind(cbind(f="v4",f(v4)), cbind(f="v5a",f(v5))))
g <- function(p) p[A_AGE>=19&A_AGE<65, .(medicaid=sum(wgt*cov_medicaid_adj)/1e6, esi=sum(wgt*cov_esi_adj)/1e6, unins=sum(wgt*uninsured_adj)/1e6)]
print(rbind(cbind(f="v4 adults",g(v4)), cbind(f="v5a adults",g(v5))))
