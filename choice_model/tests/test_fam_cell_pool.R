# =============================================================================
# test_fam_cell_pool.R   (Step 2, D69)
# Tests fm_pool_zero_cells() (choice_model/R/09_family_calibrate.R):
#   1. Synthetic: no zero cells -> NULL (calibration path untouched; this is what keeps v4 / s14 bit-identical,
#      which the ident_legacy / ident_new / projid gates check end to end).
#   2. Synthetic: a zero-target residual cell is merged with its FPL-band siblings into the band key; a band with zero total
#      goes to "all"; other types are unchanged; a zero "all" is left alone so calibrate_member_shifters() still stops on it.
#   3. Live: v5_notrim + p4 (the arm that failed with "Cells with zero target: OFF f_250_400") now calibrates, with
#      the OFF f_250_400 band calibrated as one cell and every family cell target positive.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_fam_cell_pool.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]

# ---- 1-2. Synthetic ----
types <- c("ESI", "OFF")
cells <- list(ESI = c("f_lt100", "f_lt100|a_51p", "all", "all"), OFF = c("f_250_400", "f_250_400|a_51p", "f_250_400", "f_gt400"))
obs_ok <- list(ESI = c(2, 3, 1, 1), OFF = c(1, 2, 0, 4))
ok(is.null(fm_pool_zero_cells(cells, obs_ok, types)), "no zero-target cell -> NULL (no-op)")

obs_z <- obs_ok; obs_z$OFF <- c(0, 2, 0, 4)          # residual band key empty, sibling age cell positive
pz <- fm_pool_zero_cells(cells, obs_z, types)
ok(identical(pz$cells$OFF, c("f_250_400", "f_250_400", "f_250_400", "f_gt400")), "zero residual merged with its band siblings into the band key")
ok(identical(pz$cells$ESI, cells$ESI), "other types untouched")
ok(grepl("OFF f_250_400 -> f_250_400", pz$note), "diagnostic note names the merged cell")

obs_b <- obs_ok; obs_b$OFF <- c(0, 0, 0, 4)          # whole band empty -> "all"
pb <- fm_pool_zero_cells(cells, obs_b, types)
ok(identical(pb$cells$OFF, c("all", "all", "all", "f_gt400")), "band with zero total target goes to \"all\"")

obs_a <- obs_ok; obs_a$ESI <- c(2, 3, 0, 0)
ok(is.null(fm_pool_zero_cells(cells, obs_a, types)), "zero \"all\" is not pooled (stop() guard still fires)")

# ---- 3. Live: v5_notrim + p4 ----
v5nt <- file.path(root, "data/processed/base_file/asec2026_persons_v5_notrim.rds")
if (!file.exists(v5nt)) stop("missing ", v5nt, " (build with base_file/build_v5.R)", call. = FALSE)
msgs <- character(0)
bc <- withCallingHandlers(calibrate_baseline(readRDS(v5nt), cm_params("p4"), applicable_pct_schedules()$current_law_2026),
                          message = function(m) { msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage") })
pool_msg <- grep("Pooled zero-target member cells", msgs, value = TRUE)
ok(length(pool_msg) >= 1L && grepl("OFF f_250_400 -> f_250_400", pool_msg[1]), "v5_notrim + p4: OFF f_250_400 band calibrated as one cell")
fcal <- bc$F$cal
if (is.null(fcal)) fcal <- bc$fcal
if (!is.null(fcal$targets)) {
  ok(all(unlist(fcal$targets) > 0), "v5_notrim + p4: every family member-cell target positive")
  ok(!any(startsWith(names(fcal$targets$OFF), "f_250_400|")), "v5_notrim + p4: no OFF f_250_400 age sub-cells left")
  cat("OFF cell targets (M persons):\n"); print(round(fcal$targets$OFF / 1e6, 4))
} else cat("NOTE: family calibration object not found on bc; positivity checked by calibrate_member_shifters()' stop() guard\n")
ok(is.finite(bc$R0), sprintf("v5_notrim + p4 baseline calibrated (R0 = %.4f)", bc$R0))
cat(sprintf("ALL PASS test_fam_cell_pool (%.0fs)\n", proc.time()[["elapsed"]] - t0))
