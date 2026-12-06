suppressMessages(library(data.table))
p <- readRDS("data/processed/base_file/asec2026_persons_v4.rds"); setDT(p)
k <- p[A_AGE<=18 & cov_esi==1]
k[, grp := fcase(cov_medicaid==1,"reported dual", medicaid_imputed & !esi_replaced,"imputed dual", medicaid_imputed & esi_replaced,"imputed, ESI replaced", medicaid_chip_elig_rules,"eligible, no Medicaid", default="ineligible ESI")]
k[, band := cut(pe_aca_magi_fpl_pct, c(-Inf,138,200,300,400,Inf))]
print(k[, .(M=sum(wgt)/1e6), by=grp][order(-M)])
print(dcast(k[, .(M=sum(wgt)/1e6), by=.(grp,band)], grp~band, value.var="M")[, lapply(.SD, function(x) round(x,2)), by=grp])
cat("\nESI-stratum eligible nonreporter kids: drawn vs not, by FPL band (M)\n")
s <- k[medicaid_impute_stratum=="esi" & cov_medicaid==0]
print(dcast(s[, .(M=sum(wgt)/1e6), by=.(imp=medicaid_imputed, band)], imp~band, value.var="M"))
