# =============================================================================
# p2_memory_profile.R   (NewPath Phase 2): MEASURES the memory of the base calibration and of one scenario state.
# No policy outcome is computed. Prints resident (gc "used") and peak (gc "max used", reset before each stage) in MB,
# and the size of each component (object.size, MB; it does not de-duplicate shared objects, so shared parts are counted
# again and a lobstr-style total is reported when lobstr is installed).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p2_memory_profile.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
mb <- function(x) round(as.numeric(utils::object.size(x)) / 1e6, 1)
stage <- function(label, expr) {
  g0 <- gc(reset = TRUE); t0 <- proc.time()[["elapsed"]]; v <- force(expr); g1 <- gc()
  cat(sprintf("STAGE %-34s %6.1fs  resident %7.0f MB (was %7.0f)  peak %7.0f MB\n", label, proc.time()[["elapsed"]] - t0, sum(g1[, 2]), sum(g0[, 2]), sum(g1[, ncol(g1)])))
  v
}
prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
p <- stage("readRDS person file", readRDS(cm_base_file(root)))
plans <- stage("build_plan_designs", build_plan_designs(p, prm))
S <- stage("setup_singles", setup_singles(p, prm, cl, plans))
F <- stage("setup_families", setup_families(p, prm, cl, plans))
bc <- stage("calibrate_baseline, p_file (no p_base kept)", calibrate_baseline(p, prm, cl, p_file = cm_base_file(root)))
rm(p); invisible(gc())
rm(S, F); invisible(gc())
cat("\nCOMPONENT SIZES of base_cal (MB, object.size):\n")
sz <- function(l) vapply(l, mb, 0)
print(sort(sz(bc[setdiff(names(bc), "timing_s")]), decreasing = TRUE))
cat("\nbase_cal$S parts:\n"); print(sort(sz(bc$S), decreasing = TRUE))
cat("\nbase_cal$F parts:\n"); print(sort(sz(bc$F), decreasing = TRUE))
cat("\nbase_cal$F$fam parts:\n"); print(sort(sz(bc$F$fam), decreasing = TRUE))
cat("\nbase_cal$V0 (employer-offer state variants) parts:\n"); print(sz(bc$V0))
cat(sprintf("\nperson file p_base: %.1f MB (NULL when calibrate_baseline is given p_file); one V0 family variant now carries hiu only: %.1f MB\n", mb(bc$p_base), mb(bc$V0$f01$hiu)))
if (requireNamespace("lobstr", quietly = TRUE)) cat(sprintf("lobstr::obj_size(base_cal) = %.1f MB (shared objects counted once)\n", as.numeric(lobstr::obj_size(bc)) / 1e6))
modAll <- function(x) { x[, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x }
ss <- stage("build_scenario_state (all eligibility off)", build_scenario_state(bc, modAll))
cat("\nscenario state parts (MB, object.size):\n"); print(c(S = mb(ss$S), F = mb(ss$F), V0 = mb(ss$V0)))
if (requireNamespace("lobstr", quietly = TRUE)) cat(sprintf("lobstr: scenario state alone %.1f MB; base_cal + scenario state together %.1f MB\n", as.numeric(lobstr::obj_size(ss)) / 1e6, as.numeric(lobstr::obj_size(bc, ss)) / 1e6))
ev <- stage("eval_both on the scenario state", eval_both(ss$S, ss$F, prm, cl, 1))
rm(ev); g <- gc(); cat(sprintf("\nFINAL resident %.0f MB, peak since last reset %.0f MB\n", sum(g[, 2]), sum(g[, ncol(g)])))
