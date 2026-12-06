# t8b_tables.R: tables for session15c_t8b_report.md from the s15_t8b_* CSVs (analysis only).
suppressPackageStartupMessages(library(data.table)); options(width=250)
od <- "choice_model/output"; sc <- c("1.0","0.9","0.85","0.8")
rd <- function(k, s) fread(list.files(od, sprintf("s15_t8b_%s_.*_x%s[.]csv$", k, s), full.names=TRUE))
H <- 1.2125; I <- 1.1627
cbo <- data.table(band=c("<400","400-499","500-599","600-749","750+"), cbo_n=c(3.4,1.4,1.0,.7,.4), cbo_avg=c(7510,4190,2980,2560,2030))
all <- list()
for (s in sc) {
  ex <- rd("extras", s); sm <- rd("summary", s); b <- rd("bands", s)[path=="model_path"]
  b[, g := fifelse(band %in% c("400-499","500-599","600-749","750+"), band, fifelse(band=="ALL","ALL","<400"))]
  g <- b[band!="ALL", .(new_m=sum(new_enrollees_m), cost=sum(new_cost_b), bm=sum(avg_new_benchmark*new_enrollees_m)/sum(new_enrollees_m)), by=g]
  g[, avg := cost*1e9/(new_m*1e6)]
  g <- merge(g, cbo, by.x="g", by.y="band")
  # CBO per-person credit in 2026$: nominal / H (H only) ; model scaled up by H (equivalent). ratio = model avg / (CBO avg / H)
  g[, `:=`(scale=as.numeric(s), ratio_H = avg/(cbo_avg/H), model_nominal_HI = (bm*H - (bm-avg)*I))]
  g[, ratio_HI := model_nominal_HI / cbo_avg]
  all[[s]] <- g
  cat("\n#### scale", s, "\n"); print(ex, digits=4); print(sm[path %in% c("model_path","cbo_premium_path"), .(path,new_enrollees_m,avg_new_credit,new_cost_b,incumbent_change_b,total_change_b,base_outlay_b,enh_outlay_b)], digits=5)
  print(g[order(factor(g,c("<400","400-499","500-599","600-749","750+")))][, .(g,new_m,cbo_n,avg=round(avg),bm=round(bm),cbo_avg,ratio_H=round(ratio_H,2),ratio_HI=round(ratio_HI,2))])
  tot <- sm[path=="model_path", new_cost_b]; cat("new cost model $B (2026$):", round(tot,1), " CBO annual 2026$ (cnt x avg/H, no divisor):", round(6.9*5370/1e3/H,1), " 9-yr reading (369/9/H):", round(368.5/9/H,1), "\n")
}
fwrite(rbindlist(all), file.path(od, "s15_t8b_band_ratios.csv"))
