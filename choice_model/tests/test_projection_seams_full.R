# =============================================================================
# test_projection_seams_full.R: projection-year hand-offs on the real 2030 population (docs/v0315_stage1.md).
# Calibrates the base (about 1 min). Synthetic version: test_projection_seams.R (fast suite).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_projection_seams_full.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
prm <- cm_params_from_config("choice_model/config/v0310_literature.R"); sch <- applicable_pct_schedules()
p26 <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(p26, prm)
S26 <- setup_singles(p26, prm, sch$current_law_2026, plans); F26 <- setup_families(p26, prm, sch$current_law_2026, plans)
# The universe where every working non-holder has an offer must carry the state's people, benchmarks and credit incomes unchanged.
same <- function(S, F, p, prm, plans, yr) {
  g <- eo_gain_universe(S, F, p, prm, plans); d <- g$S$d; h <- g$F$fam$hiu; d0 <- S$d; h0 <- F$fam$hiu
  ok(identical(d$bench_own, d0$bench_own) && identical(d$bench_share, d0$bench_share) && identical(h$base21, h0$base21), paste(yr, "gain universe keeps the state's benchmarks"))
  ok(identical(d$magi_proj, d0$magi_proj) && identical(h$magi_proj, h0$magi_proj), paste(yr, "gain universe keeps every unit's credit income"))
  ok(nrow(g$nh) > 0 && any(h$offer1 != h0$offer1 | h$offer2 != h0$offer2), paste(yr, "gain universe adds offers"))
}
same(S26, F26, p26, prm, plans, 2026)
S26$cal0 <- S26$cal; F26$cal0 <- F26$cal
inp <- proj_inputs(p26, prm, sch, proj_indices()[year == 2030], proj_pop_ratios())
yr <- suppressWarnings(proj_build(inp, S26, F26, fast = FALSE)); rm(p26, S26, F26); invisible(gc())
same(yr$S, yr$F, inp$p, inp$prm, yr$plans, 2030)
cat("test_projection_seams_full: all passed\n")
