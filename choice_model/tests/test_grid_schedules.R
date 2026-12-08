# Unit test: scenario grid schedules (docs/research/decisions/grid_decisions.md). No model run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_grid_schedules.R
suppressPackageStartupMessages(library(data.table))
source("choice_model/R/00_params.R"); source("choice_model/R/01_plan_design.R")
g <- grid_schedules()
stopifnot(identical(g$high, applicable_pct_schedules()$enhanced))
at <- function(s, x) applicable_pct(x, s)
x <- c(90, 120, 133, 140, 150, 175, 200, 250, 300, 350, 400, 450, 600, 650)
lo <- at(g$low, x); mi <- at(g$mid, x); hi <- at(g$high, x)
stopifnot(all.equal(lo[1:11], c(2.0, 2.0, 3.0, 3 + 7 / 17, 4.0, 5.15, 6.3, 8.05, 9.5, 9.5, 9.5)), all(is.na(lo[12:14])))
stopifnot(all.equal(mi[1:11], (lo[1:11] + hi[1:11]) / 2))                  # midpoint everywhere below 400% (linear pieces share breakpoints)
stopifnot(all.equal(mi[12:13], c(9.0, 9.0)), is.na(mi[14]))                # flat 9.00 to the 600% cap
stopifnot(all.equal(g$mid$pct, c(1.5, 2.0, 4.15, 6.025, 7.75, 9.0)), g$mid$below_pct == 1.0)
stopifnot(all(lo[1:11] <= at(applicable_pct_schedules()$current_law_2026, x)[1:11]))   # low never above current law 2026
cat("test_grid_schedules: all passed\n")
