# Calibration A (D85), registered in docs/research/preregistrations/calibration_a_decisions.md. Solves the shared 2021 beta so
# graded Backcast 1's individual-market change equals -18.0%, everything else at L (D89). Each evaluation runs the graded
# Backcast 1 code unchanged: 02_backcast_real_world.R --beta VALUE --backcast1-only, one subprocess per beta.
# On success writes OUTPUT_DIR/v02_anchored_2026.R (L's file with only the two beta literals replaced) and A's Tier 1 report.
# Each evaluation uses beta rounded to 15 significant digits (the precision the config stores), so the final value is a
# cache hit. The parent process loads no model until the search ends; with --jobs=2 (owner exception to the one-R-process
# rule, December 12, 2026) at most two 02 subprocesses run at once and nothing else in R may run alongside.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/14_calibration_a.R OUTPUT_DIR [--jobs=2]
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
out <- args[!startsWith(args, "--")]
jobs <- as.integer(sub("^--jobs=", "", grep("^--jobs=[12]$", args, value = TRUE)))
if (!length(jobs)) jobs <- 1L
stopifnot(length(out) == 1L, !dir.exists(out))
dir.create(file.path(out, "runs"), recursive = TRUE)
target <- -18.0
tol_pp <- 0.1
L_beta <- 58.0942365471909
L_lit <- "58.0942365471909"
config <- "choice_model/config/v02_literature.R"

# Registered preconditions: L as locked under D89, A's preregistration committed, a clean tree, the L fixture passing.
records <- c(config, "choice_model/config/v02_literature.sha256",
             file.path("docs/research/preregistrations", c("calibration_a_decisions.md", "calibration_a_expectations.md")),
             "choice_model/tests/fixtures_v02/L/fingerprint.rds")
code_files <- c(sort(Sys.glob("choice_model/R/*.R")), sort(Sys.glob("choice_model/validation_v2/tier1_*.R")),
                "choice_model/validation_v2/tier1_gnl.cpp", "choice_model/validation_v2/02_backcast_real_world.R",
                "choice_model/validation_v2/14_calibration_a.R")
stopifnot(setequal(system2("git", c("ls-files", "--", records), stdout = TRUE), records),
          !length(system2("git", c("status", "--porcelain", "--", records, code_files), stdout = TRUE)),
          system2("shasum", c("-a", "256", "-c", "choice_model/config/v02_literature.sha256"), stdout = FALSE) == 0L,
          startsWith(readLines("choice_model/config/v02_literature.sha256"), "88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935"))
head <- system2("git", c("rev-parse", "HEAD"), stdout = TRUE)
message("HEAD ", head)
fx <- system2("Rscript", "choice_model/tests/check_v02_fixture.R", stdout = file.path(out, "fixture_check.log"), stderr = file.path(out, "fixture_check.err"))
stopifnot(fx == 0L)

trace <- data.table()
run_one <- function(b) {
  dir <- file.path(out, "runs", sprintf("beta_%.15g", b))
  rc <- system2("Rscript", c("choice_model/validation_v2/02_backcast_real_world.R", dir, "--beta", sprintf("%.15g", b), "--backcast1-only"),
                stdout = paste0(dir, ".log"), stderr = paste0(dir, ".err"))
  if (rc != 0L) return(NA_real_)
  d <- fread(file.path(dir, "backcast_1.csv"))
  d[metric == "individual_market", value]
}
record <- function(b, v) {
  if (!is.finite(v)) stop(sprintf("Evaluation failed at beta %.15g: stop and go to the owner (registered).", b))
  trace <<- rbind(trace, data.table(beta = b, individual_market = v, f = v - target))
  setorder(trace, beta)
  fwrite(trace, file.path(out, "a_trace.csv"))
  message(sprintf("%s beta %.10g individual market %.6f f %.6f", format(Sys.time(), "%H:%M:%S"), b, v, v - target))
  v
}
r15 <- function(b) as.numeric(sprintf("%.15g", b))
cache <- function(b) trace[beta == r15(b), individual_market]
f <- function(b) { b <- r15(b); v <- cache(b); if (!length(v)) v <- record(b, run_one(b)); v - target }
evaluate_grid <- function(bs) {
  bs <- setdiff(r15(bs), trace$beta)
  vals <- if (jobs > 1L) unlist(parallel::mclapply(bs, run_one, mc.cores = jobs)) else vapply(bs, run_one, numeric(1))
  for (i in seq_along(bs)) record(bs[i], vals[i])
}

# Reproduction: L's beta must give the D89 new-L Backcast 1 number.
ref <- fread("results/validation_v2/d89_refit/d89_backcast_1_three_columns.csv")[metric == "individual_market", fixed_new_beta]
evaluate_grid(L_beta)
stopifnot(abs(cache(L_beta) - ref) < 1e-8)

evaluate_grid(c(5, 10, 20, 30, 40, 50))
brackets <- function() {
  g <- trace[beta %in% c(1, 2.5, 5, 10, 20, 30, 40, 50, L_beta)]
  w <- which(head(sign(g$f), -1) * tail(sign(g$f), -1) <= 0)
  if (!length(w)) return(NULL)
  lapply(w, function(j) g$beta[j + 0:1])
}
br <- brackets()
if (is.null(br)) { evaluate_grid(c(1, 2.5)); br <- brackets() }
if (is.null(br)) {
  writeLines("No grid interval in [1, L's beta] brackets -18.0%. Stop rule: no A; go to the owner.", file.path(out, "a_status.log"))
  print(trace); quit(status = 3L)
}
chosen <- br[[which.max(vapply(br, `[`, numeric(1), 2))]]   # the bracket nearest L's beta
if (length(br) > 1L) message("Other brackets: ", paste(vapply(br, paste, character(1), collapse = "-"), collapse = "; "))
if (any(trace[beta %in% chosen, f] == 0)) {
  b_sel <- trace[beta %in% chosen & f == 0, beta][1]
} else {
  uniroot(f, chosen, tol = 0.001, check.conv = TRUE)
  inside <- trace[beta >= min(chosen) & beta <= max(chosen)]
  b_sel <- inside[which.min(abs(f)), beta]
}
b <- r15(b_sel)
fb <- f(b)
stopifnot(nrow(trace[beta == b]) == 1L)
pass <- abs(fb) <= tol_pp
writeLines(c(sprintf("HEAD %s", head), sprintf("Chosen bracket [%.10g, %.10g]; selected beta %.15g; f = %.6f pp.", chosen[1], chosen[2], b, fb),
             sprintf("%d evaluations. Accepted (|f| <= %.1f pp): %s.", nrow(trace), tol_pp, pass)), file.path(out, "a_status.log"))
if (!pass) quit(status = 2L)

txt <- readLines(config)
stopifnot(sum(lengths(regmatches(txt, gregexpr(L_lit, txt, fixed = TRUE)))) == 2L)
writeLines(gsub(L_lit, sprintf("%.15g", b), txt, fixed = TRUE), file.path(out, "v02_anchored_2026.R"))

# A's Tier 1 report (band status shown, not a grade): same harness and held slopes as 13_d89_beta_refit.R.
for (fl in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(fl)
for (fl in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
             "tier1_diagnostic_helpers.R", "tier1_gnl.R")) source(file.path("choice_model", "validation_v2", fl))
stopifnot(tier1_enable_gnl_kernel())
prm <- cm_params_from_config(file.path(out, "v02_anchored_2026.R"))
chk <- cm_params_from_config(config); chk$beta <- chk$beta_single_2021 <- chk$beta_family_2021 <- b
stopifnot(identical(prm, chk), prm$beta == b)
people <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(people, prm)
firms <- readRDS(prm$synthetic_firms_file)
sched <- applicable_pct_schedules()$current_law_2026
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
bc <- calibrate_baseline(people, prm, sched, plans)
m <- tier1_household_moments(bc$S, bc$F, prm, sched, bc$base_eval)
young <- names(age_w)[1:2]; old <- names(age_w)[4:5]
m <- c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
       tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) - abs(weighted.mean(m[old], age_w[old])))
k <- setNames(unname(prm$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), c("kappa_lt100", "kappa_100_999", "kappa_1000p"))
m <- c(m, tier1_offer_moments(tier1_firm_signal(people, bc$S, bc$F, prm, sched, firms), k, firms,
                              tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")),
       worker_esi_takeup = worker_takeup(bc$S, bc$F, bc$base_eval, bc$prm),
       child_chip_crowdout = child_crowdout(bc, people, file.path(out, "tier1_child_coverage_A.csv")))
res <- spec[moment %in% names(m), .(moment, role, lower, upper)]
res[, A := unname(m[moment])]
lref <- fread("results/validation_v2/d89_refit/tier1_elasticities.csv")[, .(moment, L = value)]
res <- merge(res, lref, by = "moment", all.x = TRUE)
res[, band_status_A := fifelse(is.finite(lower) & is.finite(upper), fifelse(A >= lower & A <= upper, "in band", "outside band"), NA_character_)]
res[moment == "tebaldi_age_gradient", band_status_A := fifelse(A > 0, "in band", "outside band")]
fwrite(res, file.path(out, "tier1_A.csv"))
print(res, digits = 8)
message("Candidate A config: ", file.path(out, "v02_anchored_2026.R"))
