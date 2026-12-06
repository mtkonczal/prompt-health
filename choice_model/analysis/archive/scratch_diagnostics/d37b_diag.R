suppressMessages(library(data.table))
p <- readRDS("data/processed/base_file/asec2026_persons_v4.rds"); setDT(p)
cat("cols:", paste(grep("hiu|HIU|PH_SEQ|medicaid|esi|pe_", names(p), value=TRUE), collapse=" "), "\n")
k <- p[A_AGE<=18]
k[, rep_dual := cov_medicaid==1 & cov_esi==1]
k[, imp_dual := medicaid_imputed & cov_esi==1 & !esi_replaced]
cat("reported dual children (M):", k[, sum(wgt*rep_dual)/1e6], " imputed dual (M):", k[, sum(wgt*imp_dual)/1e6], "\n")
hid <- intersect(c("hiu_id","HIU_ID","hiu"), names(p)); cat("hiu col:", hid, "\n")
key <- if(length(hid)) hid[1] else "PH_SEQ"
# family coherence among ESI children, by number of ESI kids in unit
e <- k[cov_esi==1 & !esi_replaced | rep_dual]
e[, `:=`(n=.N, nd = sum(rep_dual|imp_dual)), by=key]
e <- e[n>=2]
e[, status := fifelse(nd==0,"none",fifelse(nd==n,"all","split"))]
cat("\nESI families with >=2 children: share of FAMILIES (weighted by first child) by dual status\n")
f <- e[, .(status=status[1], w=wgt[1], imp_only = any(imp_dual) & !any(rep_dual)), by=key]
print(f[, .(w=sum(w)/1e6), by=status][, share:=w/sum(w)][])
cat("\nOnly among families with any reported dual child: status\n")
g <- e[, .(rd=any(rep_dual), status=status[1], w=wgt[1]), by=key][rd==TRUE]
print(g[, .(w=sum(w)/1e6), by=status][, share:=w/sum(w)][])
cat("\nIncome (FPL) of dual vs non-dual ESI kids\n")
fp <- grep("fpl|FPL", names(k), value=TRUE); print(fp)
