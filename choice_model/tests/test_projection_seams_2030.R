# test_projection_seams_2030.R: projection years pass the right prices, incomes and rules from one step to the next, on the 2030 population.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_projection_seams_2030.R
source("choice_model/tests/helpers.R")
prm <- cm_params(); sch <- applicable_pct_schedules()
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
b26 <- list(s = data.table::copy(S26$d$fpl_proj_base), f = data.table::copy(F26$fam$hiu$fpl_proj_base), h = data.table::copy(F26$fam$hiu$beta_hiu))
inp <- proj_inputs(p26, prm, sch, proj_indices()[year == 2030], proj_pop_ratios())
yr <- suppressWarnings(proj_build(inp, S26, F26)); rm(p26, S26, F26); invisible(gc())
same(yr$S, yr$F, inp$p, inp$prm, yr$plans, 2030)
# Price sensitivity stays with the person: the projection year and its gain universe both use 2026 income relative to poverty.
keeps <- function(S, F, what) ok(identical(as.numeric(S$d$fpl_proj_base), as.numeric(b26$s)) && identical(as.numeric(F$fam$hiu$fpl_proj_base), as.numeric(b26$f)) &&
                                   identical(as.numeric(F$fam$hiu$beta_hiu), as.numeric(b26$h)), paste(what, "keeps 2026 price sensitivity"))
keeps(yr$S, yr$F, "2030"); g30 <- eo_gain_universe(yr$S, yr$F, inp$p, inp$prm, yr$plans); keeps(g30$S, g30$F, "2030 gain universe")
ok(any(yr$S$d$fpl_proj != b26$s), "2030 income relative to poverty does differ from 2026, so the check can fail")
cat("test_projection_seams_2030: all passed\n")
