# =============================================================================
# cms_stock_compare_model.R
# MODEL SIDE ONLY of a planned PROMPT vs CMS marketplace stock comparison (D34).
# Reads the unit-level trace (choice_model/analysis/trace_aca_ptc_terms.R output)
# and tabulates the model's on-exchange person stock on CMS OEP PUF bins. It reads
# no CMS file and makes no comparison; the comparison waits for a committed
# pre-registration.
#
# Universe: modeled under-65 people on a marketplace (on-exchange) alternative:
# singles mB/mS/mG; families' own marketplace plans (mB/mS/mG) and the marketplace
# members of split worker-ESI + family-marketplace alternatives (SM1*, SM2*). People
# are probability-weighted person weights (the reconciliation's p x tc$W$MKT).
# Off-exchange, BHP, Medicare and 65+ are outside the universe by construction.
#
# Side: "scen" = enhanced schedule, CY2026, solved premiums and perm offer response
# (default); "base" = current-law 2026 (optional, --side=base).
#
# Credits: annual dollars per person, also /12 for monthly. A family's credit is
# allocated to its eligible covered members in proportion to their own age-rated
# benchmark (as in the trace's member table), so per-person means by age are
# allocation-dependent; per-person means by FPL band are not (all covered members
# of a unit share its FPL band). "Positive-credit people" are people on
# credit-receiving alternatives (for mixed families this includes covered members
# who are themselves barred, e.g. a worker on the family marketplace plan).
#
# FPL bins (projected income, fpl_proj, the model's credit income) follow the PUF
# definitions: <100; >=100 and <=150; >150 and <=200; >200 and <=250; >250 and <=300;
# >300 and <=400; >400 and <=500; >500; missing -> "other". FPL_100_138 is also
# reported (>=100 and <=138) as an overlapping bin, as in the PUF.
# Age bins (own age): 0-17, 18-25, 26-34, 35-44, 45-54, 55-64.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/cms_stock_compare_model.R \
#   [--units-rds=choice_model/output/trace_aca_ptc_terms_units.rds] [--out-dir=results/aca_ptc_reconciliation/cms_test] [--side=scen]
#
# Endpoints (docs/research/decisions/aca_cms_stock_test_decisions.md): written to model_side.csv (scen side)
#   P1 = people >400% FPL (FPL_400_500 + FPL_GT500) / people in all reported FPL bands (FPL_100_138 not used; missing -> FPL_OTHR, excluded)
#   P2 = people own age 55-64 / people 0-64 (all model people are under 65)
#   P3 = bronze people / (bronze + silver + gold) people at >400% FPL (model tiers are B/S/G only)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
opt <- function(name, default) {
  hit <- grep(paste0("^--", name, "="), args, value = TRUE)
  if (length(hit)) sub(paste0("^--", name, "="), "", hit[1]) else default
}
units_rds <- opt("units-rds", "choice_model/output/trace_aca_ptc_terms_units.rds")
out_dir <- opt("out-dir", "results/aca_ptc_reconciliation/cms_test")
side <- opt("side", "scen")
stopifnot(side %in% c("scen", "base"), file.exists(units_rds))
s <- if (side == "base") 0 else 1

tr <- readRDS(units_rds)
units <- tr$units; rows <- tr$rows; members <- tr$members
stopifnot(all(c("type", "u", "fpl_proj") %in% names(units)), nrow(rows) > 0, nrow(members) > 0)

puf_fpl <- function(f) fcase(is.na(f), "FPL_OTHR", f < 100, "FPL_LT100", f <= 150, "FPL_100_150", f <= 200, "FPL_150_200",
                             f <= 250, "FPL_200_250", f <= 300, "FPL_250_300", f <= 400, "FPL_300_400", f <= 500, "FPL_400_500",
                             default = "FPL_GT500")
puf_age <- function(a) fcase(a <= 17, "Age_0_17", a <= 25, "Age_18_25", a <= 34, "Age_26_34", a <= 44, "Age_35_44",
                             a <= 54, "Age_45_54", default = "Age_55_64")
units[, `:=`(puf_fpl = puf_fpl(fpl_proj), fpl_100_138 = !is.na(fpl_proj) & fpl_proj >= 100 & fpl_proj <= 138)]

# Unit-alternative rows of the chosen side.
r <- rows[, .(type, u, tier, coverage, p = get(paste0("p", s)), pw = get(paste0("pw", s)), wd, C = get(paste0("C", s)))]
r <- r[p > 0]
r[units, on = c("type", "u"), `:=`(puf_fpl = i.puf_fpl, fpl_100_138 = i.fpl_100_138)]
r[, `:=`(people = p * pw, pos_people = p * pw * (C > 0), dollars = p * wd * C)]

# Members of the chosen side (dollars allocated within units; people = covered members).
m <- members[side == (if (s == 0) "base" else "scen")]
m[units, on = c("type", "u"), `:=`(puf_fpl = i.puf_fpl, fpl_100_138 = i.fpl_100_138)]
m[, puf_age := puf_age(age)]

# Consistency: unit rows and member allocation give the same totals.
tot_r <- r[, .(people = sum(people), pos_people = sum(pos_people), dollars = sum(dollars))]
tot_m <- m[, .(people = sum(people), pos_people = sum(pos_people), dollars = sum(dollars))]
rel <- function(a, b) abs(a - b) / max(abs(b), 1)
if (rel(tot_m$people, tot_r$people) > 1e-9 || rel(tot_m$dollars, tot_r$dollars) > 1e-9 || rel(tot_m$pos_people, tot_r$pos_people) > 1e-9)
  stop("Member allocation does not reproduce unit-row totals.", call. = FALSE)

fin <- function(x) {
  x[, `:=`(people_m = people / 1e6, share_of_stock = people / tot_r$people, dollars_B = dollars / 1e9,
           share_pos = pos_people / people,
           credit_per_enrollee_annual = dollars / people, credit_per_pos_person_annual = dollars / pos_people,
           credit_per_enrollee_monthly = dollars / people / 12, credit_per_pos_person_monthly = dollars / pos_people / 12)][]
}
agg <- function(x, by) fin(x[, .(people = sum(people), pos_people = sum(pos_people), dollars = sum(dollars)), keyby = by])

by_fpl <- rbind(agg(r, "puf_fpl"),
                agg(r[fpl_100_138 == TRUE], character(0))[, puf_fpl := "FPL_100_138 (overlapping)"],
                agg(r, character(0))[, puf_fpl := "Total"], use.names = TRUE)
by_age <- rbind(agg(m, "puf_age"), agg(m, character(0))[, puf_age := "Total"], use.names = TRUE)
by_fpl_tier <- agg(r, c("puf_fpl", "tier"))
by_fpl_tier[, share_within_fpl := people / sum(people), by = puf_fpl]
ge400 <- r[puf_fpl %in% c("FPL_400_500", "FPL_GT500")]
bronze_ge400 <- rbind(
  ge400[, .(people = sum(people), bronze_people = sum(people * (tier == "B"))), keyby = puf_fpl],
  ge400[, .(puf_fpl = "FPL_GT400 (400_500 + GT500)", people = sum(people), bronze_people = sum(people * (tier == "B")))])
bronze_ge400[, bronze_share := bronze_people / people]
by_coverage <- agg(r, c("puf_fpl", "coverage"))

meta <- data.table(field = c("units_rds", "units_rds_md5", "side", "schedule", "universe", "fpl_definition", "age_definition", "credit_allocation_by_age"),
                   value = c(units_rds, unname(tools::md5sum(units_rds)), side, if (s == 1) "enhanced (CY2026)" else "current_law_2026",
                             "modeled under-65, on-exchange marketplace alternatives (m*, SM* marketplace members)",
                             "projected income fpl_proj, PUF intervals (right-closed); NA -> FPL_OTHR",
                             "own age; PUF bands 0-17 ... 55-64", "family credit split by eligible members' own age-rated benchmark"))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
pre <- paste0("model_", side, "_")
outs <- list(by_fpl = by_fpl, by_age = by_age, by_fpl_tier = by_fpl_tier, bronze_ge400 = bronze_ge400, by_fpl_coverage = by_coverage, meta = meta)
for (nm in names(outs)) fwrite(outs[[nm]], file.path(out_dir, paste0(pre, nm, ".csv")))
# Endpoint and secondary values (model side only).
bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
fp <- by_fpl[puf_fpl %in% bands]
known <- fp[, sum(people)]
hi <- fp[puf_fpl %in% c("FPL_400_500", "FPL_GT500"), sum(people)]
ag <- by_age[puf_age != "Total"]
p2 <- ag[puf_age == "Age_55_64", people] / ag[, sum(people)]
p3 <- bronze_ge400[puf_fpl == "FPL_GT400 (400_500 + GT500)", bronze_share]
tot <- by_fpl[puf_fpl == "Total"]
model_side <- rbind(
  data.table(kind = "endpoint", metric = c("P1_share_ge400_of_reported_fpl", "P2_share_age_55_64_of_0_64", "P3_bronze_share_within_ge400"),
             value = c(hi / known, p2, p3)),
  data.table(kind = "secondary", metric = c("people_ge400_m", "people_total_m", "people_fpl_other_m", "share_age_45_54_of_0_64",
                                             "credit_per_pos_person_monthly_all", "credit_per_enrollee_monthly_all", "share_pos_all"),
             value = c(hi / 1e6, tot$people / 1e6, by_fpl[puf_fpl == "FPL_OTHR", sum(people)] / 1e6,
                       ag[puf_age == "Age_45_54", people] / ag[, sum(people)],
                       tot$credit_per_pos_person_monthly, tot$credit_per_enrollee_monthly, tot$share_pos)),
  data.table(kind = "fpl_distribution", metric = paste0("share_", fp$puf_fpl), value = fp$people / known),
  data.table(kind = "age_distribution", metric = paste0("share_", ag$puf_age), value = ag$people / ag[, sum(people)]))
model_side[, `:=`(side = side, units_rds_md5 = unname(tools::md5sum(units_rds)))]
fwrite(model_side, file.path(out_dir, if (side == "scen") "model_side.csv" else "model_side_base.csv"))
cat("Wrote", length(outs) + 1L, "tables to", out_dir, "\n")
print(model_side[kind %in% c("endpoint", "secondary")])
