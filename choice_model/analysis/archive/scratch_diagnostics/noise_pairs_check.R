# Noise prereg addendum 1 item 2: pair check before scoring
suppressMessages(library(data.table)); d <- "data/processed/base_file/"
v4 <- as.data.table(readRDS(paste0(d, "asec2026_persons_v4.rds")))
ok <- TRUE
for (sd in c("s507","s508","s509")) {
  p <- as.data.table(readRDS(paste0(d, "asec2026_persons_v4_", sd, "p.rds"))); h <- as.data.table(readRDS(paste0(d, "asec2026_persons_v4_", sd, "h.rds")))
  stopifnot(identical(names(p), names(h)))
  diffcols <- names(p)[!mapply(function(a, b) isTRUE(all.equal(a, b)), p, h)]
  w <- identical(readRDS(paste0(d, "asec2026_hiu_wealth_v4_", sd, "p.rds")), readRDS(paste0(d, "asec2026_hiu_wealth_v4_", sd, "h.rds")))
  dv4 <- sum(p$medicaid_imputed != v4$medicaid_imputed | p$esi_replaced != v4$esi_replaced)
  r <- fread(paste0("base_file/output/", sd, "p/medicaid_adjustment_rates_v3.csv"))
  cat(sprintf("%s: person vs hiu differ only in {%s}; wealth identical %s; person file differs from v4 in %d rows; seed in rates csv %s\n", sd, paste(diffcols, collapse=","), w, dv4, paste(unique(r$seed), collapse=",")))
  ok <- ok && all(diffcols %in% c("esi_replaced","cov_esi_adj")) && w && dv4 > 0
}
cat("PAIR CHECK", if (ok) "PASSED" else "FAILED", "\n"); quit(status = if (ok) 0 else 1)
