# Phase 2 accounting and high-FPL clean Medicaid shifter gate.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_config("choice_model/config/rebaseline_phase2.R")
sched <- applicable_pct_schedules()$current_law_2026
p <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sched, plans)
F <- setup_families(p, prm, sched, plans)
stopifnot(!is.null(S$cal$delta$MCD_elig), !is.null(F$cal$delta$MCD_elig),
          all(F$tc$N$MCD_elig + F$tc$N$MCD_rep == F$tc$N$MCD),
          all(abs(F$tc$W$MCD_elig + F$tc$W$MCD_rep - F$tc$W$MCD) < 1e-8))

# Convert a positive index shifter to its annual, per-member cash equivalent
# at zero medical spending. Holding spending fixed at zero gives an upper
# bound for positive shifters at the HIU's income.
cash <- function(x, beta, y) y * -expm1(-pmax(x, 0) / beta)
s <- cash(cm_cell_value(S$cal$delta$MCD_elig, S$cal$cells$MCD_elig), prm$beta_single_2021, S$d$income)
hu <- F$fam$hiu
f <- cash(cm_cell_value(F$cal$delta$MCD_elig, F$cal$cells$MCD_elig), prm$beta_family_2021, hu$income)
cat("High-FPL rows with empirical Medicaid shifter support
")
print(c(singles = sum(S$d$fpl >= 400 & !is.na(S$cal$cells$MCD_elig)),
        families = sum(hu$fpl >= 400 & !is.na(F$cal$cells$MCD_elig))))
ans <- c(singles = max(s[S$d$fpl >= 400]), families = max(f[hu$fpl >= 400]))
print(ans)
stopifnot(all(is.finite(ans)), all(ans < 1000))

# Production-row CV verification, with a fixed random sample and scalar
# bracketing. Report households for which the floor precludes a finite root.
V0 <- eo_setup(S, F, prm)
s1 <- eo_s_eval(S, S$d, prm, sched, 1, FALSE, need_P = FALSE, cv = TRUE)
s0 <- eo_s_eval(S, V0$d0, prm, sched, 1, TRUE, need_P = FALSE, cv = TRUE)
f1 <- eo_f_eval(F, F$fam, prm, sched, 1, character(), need_P = FALSE, cv = TRUE)
f01 <- eo_f_eval(F, V0$f01, prm, sched, 1, "1", need_P = FALSE, cv = TRUE)
f10 <- eo_f_eval(F, V0$f10, prm, sched, 1, "2", need_P = FALSE, cv = TRUE)
set.seed(20261209)
verify <- function(with, without, eligible, n) {
  floor <- prm$log_cons_floor
  i <- head(sample(which(eligible)), 2L * n)
  target <- eo_log_value(without, i, 0, floor, derivative = FALSE)$L
  at_zero <- eo_log_value(with, i, 0, floor)
  Y <- with$income[i]
  at_ceiling <- eo_log_value(with, i, Y, floor, derivative = FALSE)$L
  unique_root <- which(target > at_ceiling + 1e-11 & at_zero$marginal > 1e-9)
  k <- head(unique_root, n)
  stopifnot(length(k) == n)
  actual <- eo_log_cv(with, without, i[k], floor)
  expected <- vapply(k, function(j) {
    f <- function(x) eo_log_value(with, i[j], x, floor, derivative = FALSE)$L - target[j]
    uniroot(f, c(-64 * max(Y[j], 10000), Y[j]), tol = 1e-9)$root
  }, numeric(1))
  c(workers = n, max_abs_error = max(abs(expected - actual)),
    sampled_below_floor = sum(target < at_ceiling - 1e-11))
}
check <- rbind(singles = verify(s1, s0, S$d$elig_esi, 250L),
               first_family_offer = verify(f1, f01, F$fam$hiu$offer1, 200L),
               second_family_offer = verify(f1, f10, F$fam$hiu$offer2, 50L))
print(check)
stopifnot(all(check[, "max_abs_error"] < 1e-6))
