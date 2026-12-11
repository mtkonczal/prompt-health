# =============================================================================
# cms_stock_compare_model_v02.R  (NEW file; replaces the model side of the archived cms_stock_compare_model.R)
# Model side of the D34 CMS PY2024 stock test on v0.2. Reads the shared person table written by
# choice_model/validation_v2/06_d34_person_level_2026.R and writes model_side.csv in the schema that the archived
# cms_stock_compare_cms.R reads (same metric names). Registered choices: docs/research/preregistrations/
# validation_scorecard_d34_wave1_decisions.md.
#   Universe: modeled people under 65 with Marketplace mass, enhanced arm (scen), CY2026, offers held fixed.
#   Bins: projected income fpl_proj, right-closed (">400" top bands), as in the archived script. Own age bands.
#   P1, P2, P3 as in the archived header. puf_fpl() and puf_age() are copied verbatim from the archived script.
#   The credit-per-person secondaries have no v0.2 source and are written as NA (dropped by registration).
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/d34_v02/cms_stock_compare_model_v02.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
person_csv <- "choice_model/output/d34_v02/person_level_2026.csv"
out_dir <- "choice_model/output/d34_v02/stock"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
pl <- fread(person_csv)
stopifnot(all(c("age", "fpl_proj", "mkt_B_scen", "mkt_S_scen", "mkt_G_scen", "mkt_scen") %in% names(pl)))

# Verbatim from cms_stock_compare_model.R (archive/v0.1.10-d72).
puf_fpl <- function(f) fcase(is.na(f), "FPL_OTHR", f < 100, "FPL_LT100", f <= 150, "FPL_100_150", f <= 200, "FPL_150_200",
                             f <= 250, "FPL_200_250", f <= 300, "FPL_250_300", f <= 400, "FPL_300_400", f <= 500, "FPL_400_500",
                             default = "FPL_GT500")
puf_age <- function(a) fcase(a <= 17, "Age_0_17", a <= 25, "Age_18_25", a <= 34, "Age_26_34", a <= 44, "Age_35_44",
                             a <= 54, "Age_45_54", default = "Age_55_64")
r <- pl[mkt_scen > 0]
r[, `:=`(puf_fpl = puf_fpl(fpl_proj), puf_age = puf_age(age))]
stopifnot(all(r$age <= 64))
tot <- r[, sum(mkt_scen)]
by_fpl <- r[, .(people = sum(mkt_scen)), keyby = puf_fpl]
by_age <- r[, .(people = sum(mkt_scen)), keyby = puf_age]
ge400 <- r[puf_fpl %in% c("FPL_400_500", "FPL_GT500")]
bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
fp <- by_fpl[puf_fpl %in% bands]
known <- fp[, sum(people)]
hi <- fp[puf_fpl %in% c("FPL_400_500", "FPL_GT500"), sum(people)]
p2 <- by_age[puf_age == "Age_55_64", people] / by_age[, sum(people)]
p3 <- ge400[, sum(mkt_B_scen)] / ge400[, sum(mkt_B_scen + mkt_S_scen + mkt_G_scen)]
model_side <- rbind(
  data.table(kind = "endpoint", metric = c("P1_share_ge400_of_reported_fpl", "P2_share_age_55_64_of_0_64", "P3_bronze_share_within_ge400"),
             value = c(hi / known, p2, p3)),
  data.table(kind = "secondary", metric = c("people_ge400_m", "people_total_m", "people_fpl_other_m", "share_age_45_54_of_0_64",
                                             "credit_per_pos_person_monthly_all", "credit_per_enrollee_monthly_all", "share_pos_all"),
             value = c(hi / 1e6, tot / 1e6, by_fpl[puf_fpl == "FPL_OTHR", sum(people)] / 1e6,
                       by_age[puf_age == "Age_45_54", people] / by_age[, sum(people)], NA_real_, NA_real_, NA_real_)),
  data.table(kind = "fpl_distribution", metric = paste0("share_", fp$puf_fpl), value = fp$people / known),
  data.table(kind = "age_distribution", metric = paste0("share_", by_age$puf_age), value = by_age$people / by_age[, sum(people)]))
model_side[, `:=`(side = "scen", person_csv_md5 = unname(tools::md5sum(person_csv)))]
fwrite(model_side, file.path(out_dir, "model_side.csv"))
fwrite(by_fpl, file.path(out_dir, "model_scen_by_fpl.csv"))
fwrite(by_age, file.path(out_dir, "model_scen_by_age.csv"))
print(model_side[kind %in% c("endpoint", "secondary")])
