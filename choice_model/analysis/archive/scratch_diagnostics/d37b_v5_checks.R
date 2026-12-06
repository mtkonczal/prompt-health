# D37b acceptance checks: identity of default path, v5a expectations 1-3 (base_file/v5_dual_decisions.md)
suppressMessages(library(data.table))
d <- "data/processed/base_file/"
v2 <- readRDS(paste0(d,"asec2026_persons_v2.rds")); chk <- readRDS(paste0(d,"asec2026_persons_chk.rds")); v5 <- readRDS(paste0(d,"asec2026_persons_v5a.rds"))
setDT(v2); setDT(chk); setDT(v5)
cat("default path identical to committed v2 persons:", isTRUE(all.equal(v2, chk, check.attributes=FALSE)), "\n")
tot <- function(p) p[A_AGE<=18, .(medicaid=sum(wgt*cov_medicaid_adj)/1e6, esi=sum(wgt*cov_esi_adj)/1e6,
   unins=sum(wgt*uninsured_adj)/1e6, dual=sum(wgt*(cov_medicaid_adj==1&cov_esi_adj==1))/1e6)]
res <- rbind(cbind(file="v2",tot(v2)), cbind(file="v5a_hiu",tot(v5))); print(res)
coh <- function(p){ k <- p[A_AGE<=18 & cov_esi==1 & medicaid_imputed==TRUE]
  k[, st := fifelse(esi_replaced,"repl","imp_dual")]; k[, n:=.N, by=hiu_id]
  k[n>=2, .(mixed=uniqueN(st)>1, w=sum(wgt)), by=hiu_id][, .(M=sum(w)/1e6), by=mixed][, share:=round(M/sum(M),3)][] }
cat("\nmixed share among multi-child imputed ESI HIUs (children, M)\nv2:\n"); print(coh(v2)); cat("v5a:\n"); print(coh(v5))
h <- v5[A_AGE<=18 & cov_esi==1 & medicaid_imputed==TRUE & esi_replaced==FALSE | A_AGE<=18 & cov_esi==1 & medicaid_imputed==TRUE & esi_replaced==TRUE]
hh <- h[, .(dual=all(!esi_replaced), w=wgt[1]), by=hiu_id]
cat("\nv5a HIU-weighted all-dual share:", round(hh[dual==TRUE, sum(w)]/hh[, sum(w)],3), "\n")
