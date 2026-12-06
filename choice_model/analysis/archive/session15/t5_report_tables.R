# Session 15 t5: tables of the baseline variants vs CBO (changes since 2026, under 65, millions).
# Rscript choice_model/analysis/t5_report_tables.R   (run from the project root, after t5_run_variants.sh)
suppressPackageStartupMessages(library(data.table))
source("choice_model/R/13_projection.R")
cbo <- proj_cbo_baseline("targets/coverage_targets_long.csv")
tags <- c("ref", "mcdonly", "mktonly", "share005", "share011", "share013", "emp", "emp_share011", "allalign")
G <- c("ESI", "MCD", "MKT", "OFF", "UN")
res <- rbindlist(lapply(tags, function(tg) {
  f <- sprintf("choice_model/output/projection_aligned_s15_t5_%s.csv", tg)
  if (!file.exists(f)) return(NULL)
  d <- fread(f)[scenario == "baseline"]
  w <- dcast(d, year ~ measure, value.var = "value")
  l <- w[, c("year", paste0("level_", G), "align_MCD", "align_MKT", "bench_factor", "pop_u65"), with = FALSE]
  setnames(l, paste0("level_", G), G)
  l[, (paste0("d", G)) := lapply(G, function(g) get(g) - get(g)[year == 2026])][, tag := tg][]
}))
cb <- copy(cbo)[, (paste0("d", G)) := lapply(G, function(g) get(g) - get(g)[year == 2026])]
cb[, tag := "CBO"]
all <- rbind(res, cb, fill = TRUE)
fwrite(all, "choice_model/output/s15_t5_variants_vs_cbo.csv")
pr <- function(x, d) { x <- as.data.frame(x); x[-1] <- round(x[-1], d); print(x) }
yrs <- c(2027, 2028, 2030, 2032, 2034, 2036)
for (g in G) { cat("\n== change since 2026,", g, "(M)\n"); pr(dcast(all[year %in% yrs], tag ~ year, value.var = paste0("d", g)), 2) }
cat("\n== alignment constants (2026 income-equivalent $/yr)\n")
pr(dcast(res[year %in% yrs], tag ~ year, value.var = "align_MCD"), 0)
pr(dcast(res[year %in% yrs], tag ~ year, value.var = "align_MKT"), 0)
cat("\n== benchmark factor\n"); pr(dcast(res[year %in% yrs], tag ~ year, value.var = "bench_factor"), 4)
# employment reweighting factors
if (file.exists("choice_model/output/projection_aligned_s15_t5_emp.csv")) {
  cat("\nCBO employment index:\n"); print(proj_emp_growth())
}
