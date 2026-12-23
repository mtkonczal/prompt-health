# =============================================================================
# choice_model/validation_v2/23_v0315_budget_rule.R
# Does nongroup take-up fall at 30% of income, as budget_frac = 0.30 assumes? (docs/prereg_v0315_refit.md)
# Observed 2026 CPS base-file choices only. No policy score is used.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/23_v0315_budget_rule.R OUT_CSV
# =============================================================================
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
out <- commandArgs(TRUE)[1]; stopifnot(!is.na(out)); dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
prm <- cm_params_from_config("choice_model/config/v0315_fast.R"); cl <- applicable_pct_schedules()$current_law_2026
p <- readRDS(cm_base_file(normalizePath("."), prm$base_file)); plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, cl, plans); F <- setup_families(p, prm, cl, plans)
d <- S$d; hu <- F$fam$hiu; mem <- F$fam$mem
ng <- function(C, on, off) { C <- C[, c("mB", "mS", "mG", "oB", "oS", "oG")]; C[!on, 1:3] <- Inf; C[!off, 4:6] <- Inf; do.call(pmin, as.data.frame(C)) }
# Families: observed nongroup if any modeled member reports it.
fam_ng <- as.vector(rowsum(as.numeric(mem$obs_type %in% c("MKT", "OFF")), mem$h)) > 0
u <- rbind(
  data.table(type = "singles", keep = !d$elig_esi & !d$elig_mcd, w = d$wgt, inc = d$income, fpl = d$fpl_proj, C = ng(S$prem0$C, d$elig_mkt, rep(TRUE, nrow(d))), ng = d$obs %in% c("MKT", "OFF"), ins = d$obs != "UN"),
  data.table(type = "families", keep = !hu$offer1 & !hu$offer2 & hu$n_pub == 0, w = hu$W, inc = hu$income, fpl = hu$fpl_proj, C = ng(F$prem0$C, hu$n_on > 0, hu$n_off > 0), ng = fam_ng, ins = NA))
u <- u[keep & is.finite(C)]
u[, r := fifelse(inc > 0, C / inc, Inf)]
u[, bin := cut(r, c(-Inf, 0, .05, .10, .15, .20, .25, .30, .35, .40, .60, 1, Inf), right = FALSE)]
u[C == 0, bin := levels(bin)[1]]
tab <- function(x, by) x[, .(n = .N, people_m = sum(w) / 1e6, observed_takeup = sum(w * ng) / sum(w)), keyby = by]
res <- rbind(cbind(sample = "all", tab(u, c("type", "bin"))), cbind(sample = "above 400% FPL", tab(u[fpl > 400], c("type", "bin"))), cbind(sample = "all", type = "both", tab(u, "bin")), fill = TRUE)
fwrite(res, out); print(res, nrows = 200)
near <- function(x) { a <- x[r >= .2 & r < .3]; b <- x[r >= .3 & r < .4]; s <- function(z) sum(z$w * z$ng) / sum(z$w); c(below = s(a), above = s(b), ratio = s(b) / s(a), n_below = nrow(a), n_above = nrow(b)) }
set.seed(20261223L)
boot <- replicate(1000, near(u[sample.int(.N, replace = TRUE)])[["ratio"]])
v <- near(u); print(v); print(quantile(boot, c(.025, .975))); print(near(u[type == "singles"])); print(near(u[type == "families"])); print(near(u[fpl > 400]))
fwrite(data.table(measure = c(names(v), "ratio_lo95", "ratio_hi95"), value = c(v, quantile(boot, c(.025, .975)))), sub("[.]csv$", "_decision.csv", out))
cat(if (v[["ratio"]] >= 0.5) "DECISION: cutoff rejected, budget_frac = Inf\n" else "DECISION: keep budget_frac = 0.30\n")
