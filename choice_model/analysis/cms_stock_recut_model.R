# =============================================================================
# cms_stock_recut_model.R
# POST HOC, DESCRIPTIVE (no verdict): recuts of the model's on-exchange stock on CMS
# bins after the D34 PY2024 stock test (Reviewer2 ruling 1, section 4 (ii)). Model only;
# reads no CMS file. Both sides: base = current-law 2026, scen = enhanced 2026.
#
# Outputs (results/aca_ptc_reconciliation/cms_test/):
#   recut_composition.csv  people by side x PUF FPL band x coverage (single / family /
#                          split ESI+marketplace) x credit status (positive / zero) x tier
#   recut_p1.csv           P1 variants by side: all people (as registered); positive-credit
#                          people only; all people excluding zero-credit split-ESI members;
#                          zero-credit split-ESI members shown separately
#   recut_tier_by_fpl.csv  tier shares within each PUF FPL band, by side, all and positive-credit
# Credit status is per unit-alternative (people on credit-receiving alternatives).
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/cms_stock_recut_model.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
units_rds <- "choice_model/output/trace_aca_ptc_terms_units.rds"
out_dir <- "results/aca_ptc_reconciliation/cms_test"
tr <- readRDS(units_rds)
units <- tr$units; rows <- tr$rows
puf_fpl <- function(f) fcase(is.na(f), "FPL_OTHR", f < 100, "FPL_LT100", f <= 150, "FPL_100_150", f <= 200, "FPL_150_200",
                             f <= 250, "FPL_200_250", f <= 300, "FPL_250_300", f <= 400, "FPL_300_400", f <= 500, "FPL_400_500",
                             default = "FPL_GT500")
units[, puf_fpl := puf_fpl(fpl_proj)]
bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
hiset <- c("FPL_400_500", "FPL_GT500")

long <- rbindlist(lapply(c("base", "scen"), function(sd) {
  s <- if (sd == "base") 0 else 1
  r <- rows[, .(type, u, tier, coverage, people = get(paste0("p", s)) * get(paste0("pw", s)), C = get(paste0("C", s)))][people > 0]
  r[units, on = c("type", "u"), puf_fpl := i.puf_fpl]
  r[, `:=`(side = sd, credit = fifelse(C > 0, "positive", "zero"))]
}))
comp <- long[, .(people_m = sum(people) / 1e6), keyby = .(side, puf_fpl, coverage, credit, tier)]

p1 <- function(x) x[puf_fpl %in% hiset, sum(people)] / x[puf_fpl %in% bands, sum(people)]
zsplit <- function(x) x[coverage == "split_esi_mkt" & credit == "zero"]
recut <- rbindlist(lapply(c("base", "scen"), function(sd) {
  x <- long[side == sd]
  data.table(side = sd,
             metric = c("P1_all_people (registered definition)", "P1_positive_credit_only", "P1_excluding_zero_credit_split_esi",
                        "people_total_m", "people_ge400_m", "people_positive_m", "people_ge400_positive_m",
                        "zero_credit_split_esi_people_m", "zero_credit_split_esi_ge400_m", "zero_credit_people_ge400_m",
                        "share_of_ge400_zero_credit", "share_of_ge400_split_esi"),
             value = c(p1(x), p1(x[credit == "positive"]), p1(x[!(coverage == "split_esi_mkt" & credit == "zero")]),
                       x[, sum(people)] / 1e6, x[puf_fpl %in% hiset, sum(people)] / 1e6, x[credit == "positive", sum(people)] / 1e6,
                       x[puf_fpl %in% hiset & credit == "positive", sum(people)] / 1e6,
                       zsplit(x)[, sum(people)] / 1e6, zsplit(x)[puf_fpl %in% hiset, sum(people)] / 1e6,
                       x[puf_fpl %in% hiset & credit == "zero", sum(people)] / 1e6,
                       x[puf_fpl %in% hiset, sum(people * (credit == "zero")) / sum(people)],
                       x[puf_fpl %in% hiset, sum(people * (coverage == "split_esi_mkt")) / sum(people)]))
}))
tier <- rbind(
  long[, .(people = sum(people)), keyby = .(side, puf_fpl, tier)][, `:=`(subset = "all", share = people / sum(people)), by = .(side, puf_fpl)],
  long[credit == "positive", .(people = sum(people)), keyby = .(side, puf_fpl, tier)][, `:=`(subset = "positive_credit", share = people / sum(people)), by = .(side, puf_fpl)])
tier[, people_m := people / 1e6][, people := NULL]
fwrite(comp, file.path(out_dir, "recut_composition.csv"))
fwrite(recut[, units_rds_md5 := unname(tools::md5sum(units_rds))], file.path(out_dir, "recut_p1.csv"))
fwrite(tier, file.path(out_dir, "recut_tier_by_fpl.csv"))
print(recut)
