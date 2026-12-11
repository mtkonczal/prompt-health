# =============================================================================
# test_scenario_projected_bench.R   (Addendum 1 to D81, December 11, 2026)
# On a projected year, a scenario that rebuilds singles and families from the projected person file must see the same benchmark
# premiums as proj_build(): (1) proj_inputs() scales ra_bench21 and ra_s_min by r_t, so the rebuild reproduces proj_build's bench_own
# and base21 on rows with a rating-area or own benchmark; (2) build_scenario_state() restores the base benchmark columns when the
# modifier leaves the benchmark inputs unchanged (a no-op modifier with force_full = TRUE reproduces the base exactly), and keeps the
# rebuilt values when it changes them. Takes about 5-8 min (one base calibration, one projected build, two scenario rebuilds).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_scenario_projected_bench.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
relmax <- function(a, b) max(abs(a - b) / pmax(abs(b), 1e-12))

prm <- cm_params_from_config("choice_model/config/v02_literature.R", ptc_bar_71301_from = 2027L)
bf <- cm_base_file(file = prm$base_file)
if (!file.exists(bf)) { cat("SKIP: person file not found:", bf, "\n"); quit(status = 0) }
p26 <- readRDS(bf)
p26[, ptc_bar_71301 := cm_ptc_bar_71301(p26, prm)]
sched <- applicable_pct_schedules(); cl26 <- sched$current_law_2026
bc <- calibrate_baseline(p26, prm, cl26)
ix <- proj_indices()[year == 2027L]
inp <- proj_inputs(p26, prm, sched, ix, proj_pop_ratios())
r <- inp$ix$r
ok(abs(r - 1) > 1e-3 && "ra_bench21" %in% names(p26), sprintf("test has power: benchmark factor r = %.4f and the person file carries ra_bench21", r))
ok(relmax(inp$p$ra_bench21[is.finite(inp$p$ra_bench21)], r * p26$ra_bench21[is.finite(p26$ra_bench21)]) < 1e-12 &&
     (!"ra_s_min" %in% names(p26) || relmax(inp$p$ra_s_min[is.finite(inp$p$ra_s_min)], r * p26$ra_s_min[is.finite(p26$ra_s_min)]) < 1e-12) &&
     identical(inp$p$ra_ratio_s, p26$ra_ratio_s),
   "proj_inputs scales ra_bench21 and ra_s_min by r and leaves the ra_ratio_* columns alone")
year <- proj_build(inp, bc$S, bc$F)

# ---- (1) rebuild from the projected person file reproduces proj_build's benchmarks -----------------------------------
prm_t <- inp$prm; prm_t$pov_scale <- 1 / inp$ix$k
sg <- build_singles(inp$p, prm_t); ds <- sg$d; d0 <- year$S$d
stopifnot(identical(ds$pid, d0$pid))
ra_s <- is.finite(ds$ra_bench21); own_s <- !ra_s & ds$tax_unit_size == 1 & ds$pe_slcsp_tu > 0
ok(sum(ds$wgt[ra_s]) / sum(ds$wgt) > 0.3, sprintf("rating-area rows carry %.0f%% of modeled singles weight", 100 * sum(ds$wgt[ra_s]) / sum(ds$wgt)))
ok(relmax(ds$bench_own[ra_s], d0$bench_own[ra_s]) < 1e-5, "singles: rebuilt bench_own = proj_build bench_own (rating-area rows, 1e-5 relative)")
ok(relmax(ds$bench_own[own_s], d0$bench_own[own_s]) < 1e-5, "singles: rebuilt bench_own = proj_build bench_own (own-SLCSP rows, 1e-5 relative)")
cat(sprintf("MEASURED singles imputed-benchmark rows (state median re-estimated on the reweighted file): max relative gap %.4f\n", relmax(ds$bench_own[!ra_s & !own_s], d0$bench_own[!ra_s & !own_s])))
prm_f <- prm_t; prm_f$family_draws <- 2L                                   # the HIU benchmark does not depend on the spending draws
fam <- build_families(inp$p, prm_f); hs <- fam$hiu; h0 <- year$F$fam$hiu
stopifnot(identical(hs$hiu_id, h0$hiu_id))
ra_h <- is.finite(hs$ra_bench21)
ok(sum(ra_h) > 0 && relmax(hs$base21[ra_h], h0$base21[ra_h]) < 1e-5, "families: rebuilt base21 = proj_build base21 (rating-area HIUs, 1e-5 relative)")
cat(sprintf("MEASURED family non-rating-area HIUs (state median): max relative gap %.4f\n", relmax(hs$base21[!ra_h], h0$base21[!ra_h])))

# ---- (2) the guarded restore in build_scenario_state ---------------------------------------------------------------------
p27 <- inp$prm; p27$pov_scale <- 1 / inp$ix$k
baseline <- list(S = year$S, F = year$F, p_base = inp$p, plans = year$plans, prm = p27, sched_base = inp$sched$current_law, donor = p2_donor_cells(year$S, year$F, p27))
nop <- build_scenario_state(baseline, elig_modifier = function(p) p, force_full = TRUE)
ok(!nop$fast_path, "no-op modifier with force_full runs the rebuild path")
same_cols <- function(a, b) { nm <- intersect(names(a), names(b)); nm[!vapply(nm, function(k) identical(a[[k]], b[[k]]), NA)] }
ok(identical(nop$S$d$bench_own, d0$bench_own) && identical(nop$S$d$bench_share, d0$bench_share), "no-op scenario: singles bench_own and bench_share are exactly the base's")
cat("MEASURED no-op scenario columns that differ from the base (singles):", paste(same_cols(nop$S$d, d0), collapse = ", "), "\n")
# A no-op leaves every HIU unchanged, so build_scenario_state keeps the base family table (F$fam = F0$fam) and the family restore is not
# exercised. Removing Medicaid eligibility from children in 60 HIUs makes it adopt the rebuilt table, which is where base21 must be restored.
mem0 <- year$F$fam$mem
kid_pids <- mem0[h %in% head(mem0[pub == TRUE & A_AGE < 19, unique(h)], 60L) & pub == TRUE & A_AGE < 19, pid]
mod_kids <- function(p) { p[pid %in% kid_pids, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; p }
bump <- function(p) { p[is.finite(ra_bench21), ra_bench21 := ra_bench21 * 1.1]; p }
res <- build_scenario_state(baseline, elig_modifier = mod_kids)
ok(!res$fast_path && res$n_changed_hiu > 0L, sprintf("eligibility scenario changes %d HIUs, so the rebuilt family table is adopted", res$n_changed_hiu))
ok(identical(res$S$d$bench_own, d0$bench_own) && identical(res$S$d$bench_share, d0$bench_share), "eligibility scenario: singles benchmarks are exactly the base's")
ok(identical(res$F$fam$hiu$base21, h0$base21), "eligibility scenario: HIU base21 is exactly the base's")
chg <- build_scenario_state(baseline, elig_modifier = function(p) mod_kids(bump(p)))
ok(relmax(chg$S$d$bench_own[ra_s], d0$bench_own[ra_s]) > 0.05 && relmax(chg$F$fam$hiu$base21[ra_h], h0$base21[ra_h]) > 0.05,
   "a modifier that also changes ra_bench21 keeps the rebuilt benchmarks (no restore)")
cat("PASS: test_scenario_projected_bench\n")
