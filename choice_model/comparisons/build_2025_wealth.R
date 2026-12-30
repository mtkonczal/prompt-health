# Attach the existing SCF hot deck to the actual 2025 ASEC household keys.
# Use 2025 dollars for wealth, the coverage and medical-spending year.
library(data.table)
setDTthreads(1L)
source("base_file/R/01_read_asec.R")
source("base_file/R/12_wealth.R")
root <- normalizePath(".")
args <- commandArgs(TRUE)
out <- if (length(args)) args[1L] else "data/processed/base_file/asec2025_hiu_wealth.rds"
p <- readRDS("data/processed/base_file/asec2025_persons_v6.rds")
donors <- wealth_scf_donors(root)
recipient <- wealth_cps_hius(p, root, household_file =
  "data/raw/census_asec/asec2025_2026-11-24/csv/hhpub25.csv")
reference <- recipient[has_ref == TRUE]
recipient[, `:=`(
  inc = wealth_rank_align(inc, reference$inc, reference$w, donors$inc, donors$w),
  intdiv = wealth_rank_align(intdiv, reference$intdiv, reference$w, donors$intdiv, donors$w),
  wage_share = pmin(pmax(wageinc / pmax(inc, 1), 0), 1)
)]
recipient[, wageinc := wage_share * pmax(inc, 1)]
fit <- wealth_fit(donors)
i <- wealth_pmm(donors, recipient, wealth_predict(fit, donors), wealth_predict(fit, recipient))
recipient[, `:=`(networth = donors$networth[i], liq = donors$liq[i],
                 donor_yy1 = donors$yy1[i], donor_y1 = donors$y1[i])]
output <- recipient[, .(hiu_id, networth, liq, donor_yy1, donor_y1)]
stopifnot(!anyDuplicated(output$hiu_id), setequal(output$hiu_id, p$hiu_id),
          all(is.finite(output$liq)), all(is.finite(output$networth)))
saveRDS(output, out)
cat(sprintf("Wrote wealth for %d 2025 ASEC HIUs.\n", nrow(output)))
