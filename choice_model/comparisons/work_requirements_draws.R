# =============================================================================
# work_requirements_draws.R: the work requirements score averaged over 32 draws of who is caught by paperwork and eligibility reviews. Under review; don't cite.
# One score depends on which people the two lotteries pick, and premiums move most. Each draw is a complete score with its own premiums and employer
# response. The first uses the default seeds, so it is the score run_policy.R gives. Family spending draws stay the same.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/work_requirements_draws.R [OUT_DIR]     about an hour
# =============================================================================
suppressPackageStartupMessages({library(data.table); library(Matrix)}); setDTthreads(1L); options(width = 170)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(TRUE); out <- if (length(args)) args[1] else "results/v044"; dir.create(out, showWarnings = FALSE, recursive = TRUE)
bc <- policy_base(); seed0 <- c(eval(formals(p3_switch_b)$seed), eval(formals(p3_switch_redeterm)$seed)); draws <- list()
for (k in 0:31) {
  formals(p3_switch_b)$seed <- as.integer(seed0[1] + 1000L * k); formals(p3_switch_redeterm)$seed <- as.integer(seed0[2] + 1000L * k)
  r <- run_policy(bc, "work_requirements", "full")$row; stopifnot(isTRUE(r$converged), abs(r$coverage_sum_check) < 1e-6)   # a failed draw stops the average
  draws[[k + 1L]] <- r[, .(draw = k, insured_m, employer_m, medicaid_m, marketplace_m, other_nongroup_m, benchmark_pct, credits_b, medicaid_b, net_federal_b)]; invisible(gc())
}
x <- rbindlist(draws); v <- setdiff(names(x), "draw")
s <- rbindlist(lapply(v, function(k) { z <- x[[k]]; data.table(measure = k, mean = mean(z), std_error = sd(z) / sqrt(length(z)), sd = sd(z), min = min(z), max = max(z), default_draw = z[1]) }))
fwrite(x, file.path(out, "work_requirements_draws.csv")); fwrite(s, file.path(out, "work_requirements_average.csv")); print(s, digits = 4)
