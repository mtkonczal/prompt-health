# D37b diagnostic: within-HIU coherence of Medicaid imputation for ESI children (base file v4)
suppressMessages(library(data.table))
p <- readRDS("data/processed/base_file/asec2026_persons_v4.rds"); setDT(p)
k <- p[A_AGE<=18 & cov_esi==1 & (medicaid_imputed | cov_medicaid==1)]
k[, st := fifelse(cov_medicaid==1,"rep_dual", fifelse(esi_replaced,"repl","imp_dual"))]
k[, n:=.N, by=hiu_id]
h <- k[n>=2, .(pat=paste(sort(unique(st)), collapse="+"), w=sum(wgt)), by=hiu_id]
cat("children (M) in HIUs with >=2 ESI-reported kids with Medicaid, by status pattern\n")
print(h[, .(M=sum(w)/1e6), by=pat][order(-M)][, share:=round(M/sum(M),3)][])
io <- k[n>=2][, .(mixed = uniqueN(st)>1, w=sum(wgt), only_imp = all(st!="rep_dual")), by=hiu_id][only_imp==TRUE]
cat("\nimputed-only HIUs: share of children in mixed (dual + replaced) HIUs:\n")
print(io[, .(M=sum(w)/1e6), by=mixed][, share:=round(M/sum(M),3)][])
