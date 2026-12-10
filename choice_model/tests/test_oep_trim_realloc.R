# =============================================================================
# test_oep_trim_realloc.R   (Step 2b, D6; pre-registration 3255f97)
# Tests the oep_trim_realloc argument of cms_marketplace_targets() (base_file/R/11_marketplace_adjust.R):
#   1. Default: no argument == "proportional" (identical targets, with and without a trim); no trim ignores the argument.
#   2. "150_250": pooled 100-150% share hits the target; per state group the total, the below-100% band and every
#      band from 250% up keep their raw CMS counts; only 150-200% and 200-250% gain, pro rata to their raw counts.
#   3. A target above the raw 100-150% share is refused under "150_250".
#   4. The Phase 2 improper enrollment switch removes 2.3M from the 2025
#      proxy income band and the modeled enrollment level.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_oep_trim_realloc.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
source(file.path(root, "base_file/R/11_marketplace_adjust.R"))
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }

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
cat("ALL PASS test_oep_trim_realloc\n")
