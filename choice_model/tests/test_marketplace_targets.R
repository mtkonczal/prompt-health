# test_marketplace_targets.R: moving Marketplace enrollees from 100-150% of poverty to higher bands in the CMS targets (base_file/R/11_marketplace_adjust.R).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_marketplace_targets.R
source("choice_model/tests/helpers.R"); root <- normalizePath(".")
source(file.path(root, "base_file/R/01_read_asec.R"))

source(file.path(root, "base_file/R/11_marketplace_adjust.R"))

# The CMS enrollment tables come with the source files, not with the three population files.
have <- function(year) length(Sys.glob(sprintf("data/raw/cms_oep_%d_*/unzipped/%d OEP State-Level Public Use File.csv", year, year))) > 0
if (!have(2026L)) { cat("skipped: needs the CMS 2026 enrollment table, which only a rebuild uses (Rscript get_data.R rebuild --download-only)\n"); quit(status = 0) }

raw <- cms_marketplace_targets(root)
ok(identical(raw, cms_marketplace_targets(root, oep_trim_realloc = "150_250")), "no trim: oep_trim_realloc has no effect")
pr <- cms_marketplace_targets(root, oep_100_150_target = 0.30)
ok(identical(pr, cms_marketplace_targets(root, oep_100_150_target = 0.30, oep_trim_realloc = "proportional")), "default == \"proportional\"")
ok(is.null(pr$oep_trim$realloc), "proportional oep_trim record unchanged (no realloc field)")

md <- cms_marketplace_targets(root, oep_100_150_target = 0.30, oep_trim_realloc = "150_250")
r <- raw$income; m <- md$income
ok(identical(r[, .(state_group, band)], m[, .(state_group, band)]), "same band rows")
low <- m$band %in% c("100_138", "138_150"); mid <- m$band %in% c("150_200", "200_250"); keep <- !(low | mid)
ok(abs(sum(m$people[low]) / sum(m$people) - 0.30) < 1e-12, "pooled 100-150% share = 0.30")
ok(abs(md$oep_trim$realized_share - 0.30) < 1e-12 && identical(md$oep_trim$realloc, "150_250"), "oep_trim record")
ok(isTRUE(all.equal(r[, sum(people), by = state_group]$V1, m[, sum(people), by = state_group]$V1, tolerance = 1e-12)), "state-group totals preserved")
ok(identical(r$people[keep], m$people[keep]), "below-100% and 250%+ bands keep raw counts (400%+ included)")
ok(isTRUE(all.equal(m$people[low], r$people[low] * md$oep_trim$alpha, tolerance = 1e-12)), "100-150% bands scaled by pooled alpha")
gain <- (m$people - r$people)[mid]; base <- r$people[mid]; g <- m$state_group[mid]
ok(all(gain > 0) && all(tapply(gain / base, g, function(x) diff(range(x))) < 1e-12), "150-250% gains pro rata within each state group")
ok(isTRUE(all.equal(m[, sum(people[band %in% c("150_200", "200_250")]), by = state_group]$V1 - r[, sum(people[band %in% c("150_200", "200_250")]), by = state_group]$V1,
                    r[, sum(people[band %in% c("100_138", "138_150")]), by = state_group]$V1 * (1 - md$oep_trim$alpha), tolerance = 1e-12)), "removed mass = added mass per group")
ok(inherits(tryCatch(cms_marketplace_targets(root, oep_100_150_target = 0.60, oep_trim_realloc = "150_250"), error = function(e) e), "error"),
   "target above the raw share is refused")
ok(inherits(tryCatch(cms_marketplace_targets(root, oep_trim_realloc = "bogus"), error = function(e) e), "error"), "unknown realloc refused")

if (!have(2025L)) { cat("skipped: the 2025 checks need the CMS 2025 enrollment table, which no current build uses\n"); quit(status = 0) }
raw25 <- cms_marketplace_targets(root, year = 2025L)
trim25 <- cms_marketplace_targets(root, year = 2025L, improper_enr_trim = 2.3e6)
band25 <- raw25$income$band == "100_138"
removed25 <- raw25$income$people - trim25$income$people
ok(identical(raw25$year, 2025L) && raw25$improper_enr_trim == 0,
   "2025 backcast defaults to untrimmed CMS controls")
ok(all(removed25[!band25] == 0) && abs(sum(removed25[band25]) - 2.3e6) < 1e-8,
   "improper enrollment trim removes 2.3M selections from the 100-138% FPL proxy band")
ok(abs(mkt_level_target(root, raw25, "cms") - mkt_level_target(root, trim25, "cms") - 2.3) < 1e-12,
   "improper enrollment trim lowers the 2025 effectuated level target by 2.3M")
cat("ALL PASS test_marketplace_targets\n")
