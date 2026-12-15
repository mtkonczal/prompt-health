# Run after choosing the best registered Tier 1 vector. This program reads
# neither Tier 2 inputs nor outside scores and never changes the fit.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
if (length(args) != 1L) stop("Usage: Rscript tier1_diagnostics.R FIT_DIR")
run <- args[1]
x <- fread(file.path(run, "tier1_parameters.csv"))
stopifnot(nrow(x) == 1L)
prm <- cm_params_from_config("choice_model/config/rebaseline_phase2.R",
                             beta_single_2021 = x$beta, beta_family_2021 = x$beta,
                             un_debt_theta_2021 = x$theta)
prm$mu["MKT"] <- prm$mu_family["MKT"] <- 0.50
people <- readRDS(cm_base_file(file = prm$base_file))
sched <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prm, sched)
S <- bc$S
F <- bc$F
base <- bc$base_eval

source("choice_model/validation_v2/tier1_diagnostic_helpers.R")

offer_diagnostics <- function(people, S, F, prm, sched, x, run) {
  firms <- readRDS(prm$synthetic_firms_file)
  crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
  workers <- firms$workers
  ranks <- cm_esi_u_of(people$pid, prm$esi_contrib_seed)
  noemp <- people$NOEMP[match(workers$pid, people$pid)]
  stopifnot(!anyNA(noemp))
  contributions <- cm_esi_contrib(prm, noemp, ranks(workers$pid))
  signal <- eo_firm_changes(firms, workers$pid, -0.1 * (contributions$s_tot - contributions$s_ee))
  kappa <- c(x$kappa_lt100, x$kappa_100_999, x$kappa_1000p)
  gross_census <- tier1_offer_moments(signal, kappa, firms, crosswalk)
  bins <- rownames(crosswalk)
  identity <- diag(length(bins))
  dimnames(identity) <- list(bins, bins)
  gross_sizes <- tier1_offer_moments(signal, kappa, firms, identity)

  gl <- cbind(lt100 = c(1, 1, 0, 0), s100_999 = c(0, 0, 1, 0), s1000p = c(0, 0, 0, 1))
  rownames(gl) <- bins
  tax_price <- tier1_firm_signal(people, S, F, prm, sched, firms)
  tax_sizes <- tier1_offer_moments(tax_price, kappa, firms, gl)
  comparisons <- rbind(
    data.table(benchmark = "Urban HIPSM", size_group = bins, price = "gross employer cost",
               model = as.numeric(gross_sizes), reference_lower = c(-1.16, -0.40, -0.21, NA),
               reference_upper = c(-0.45, -0.30, -0.047, NA)),
    data.table(benchmark = "Gruber and Lettau WP Table 4", size_group = colnames(gl),
               price = "after-tax price", model = as.numeric(tax_sizes),
               reference_lower = c(-0.617, -0.047, NA), reference_upper = c(-0.617, -0.047, NA))
  )
  fwrite(comparisons, file.path(run, "tier1_offer_comparisons.csv"))
  gross_census
}

# The child diagnostic requires the exact external threshold input. The other
# diagnostic outputs are saved first so they survive an unavailable input.
gross <- offer_diagnostics(people, S, F, prm, sched, x, run)
results <- data.table(moment = c("worker_esi_takeup", paste0("gross_cost_", names(gross))),
                      value = c(worker_takeup(S, F, base, prm), unname(gross)),
                      lower = c(-0.10, NA_real_, NA_real_, NA_real_),
                      upper = c(-0.03, NA_real_, NA_real_, NA_real_))
path <- file.path(run, "tier1_diagnostics.csv")
fwrite(results, path)
child <- child_crowdout(bc, people, file.path(run, "tier1_child_coverage.csv"))
fwrite(rbind(results, data.table(moment = "child_chip_crowdout", value = child,
                               lower = 0.25, upper = 0.55)), path)
