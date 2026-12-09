# Run from the repository root with the staged v5 base and the MEPS/NHEA inputs.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript base_file/build_v6.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
source(file.path(root, "base_file/R/08_health_spending.R"))

data_dir <- file.path(root, "data/processed/base_file")
input <- file.path(data_dir, "asec2026_persons_v5.rds")
p <- readRDS(input)
reweight <- attr(p, "reweight_meta")
v5 <- attr(p, "v5_meta")
stopifnot(identical(reweight$stage2_ss_area, FALSE), identical(v5$dual_draw, "hiu"),
          identical(p$wgt, p$wgt_cbo_civ))

# Reimpute on the civilian-weighted base without the scalar that targeted CBO's
# $6,700 mean. Step 08 still aligns MEPS to NHEA by age and sex.
v6 <- add_health_spending(p, root, alignment = "nhea_phc", calibrate = "meps_by_group",
                          checks_file = "health_spending_checks_v6.csv")
stopifnot(identical(v6$pid, p$pid), identical(v6$wgt, p$wgt), identical(attr(v6, "hs_meta")$level_scalar, 1))
data.table::setattr(v6, "reweight_meta", reweight)
data.table::setattr(v6, "v6_meta", list(parent = basename(input), dual_draw = v5$dual_draw,
                                     dual_seed = v5$dual_seed, stage2_ss_area = FALSE))

bridge <- reweight$non_hisim_ss_pop
stopifnot(isTRUE(all.equal(bridge[, sum(cps_pop)], sum(v6$wgt), tolerance = 1e-12)),
          all(abs(bridge$ss_pop - bridge$cps_pop - bridge$non_hisim_pop) < 1e-6))
data.table::fwrite(bridge, file.path(root, "base_file/output/population_scope_bridge_v6.csv"))

output <- file.path(data_dir, "asec2026_persons_v6.rds")
tmp <- tempfile(pattern = ".asec2026_persons_v6-", tmpdir = data_dir)
saveRDS(v6, tmp)
if (!file.rename(tmp, output)) stop("Unable to publish ", output, call. = FALSE)
cat(sprintf("Saved %s with %.2fM civilians under 65 and a %.2fM SS-area bridge.\n", output,
            v6[A_AGE <= 64, sum(wgt)] / 1e6, bridge[g <= 12L, sum(non_hisim_pop)] / 1e6))
