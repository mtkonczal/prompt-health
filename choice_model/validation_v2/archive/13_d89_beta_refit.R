# D89 beta-only Tier 1 refit on the D87 code. Registered in docs/research/preregistrations/tier1_fit_decisions.md
# ("December 12 addendum under D89"). Same household search, targets, weights and gates as 01_fit_literature_elasticities.R
# (D82a); theta, mu and the offer slopes are held at the locked v02_literature.R values instead of re-solved. No Tier 2 evidence.
# On a pass writes OUTPUT_DIR/v02_literature.R (only the two beta values changed) for installation; never touches the locked file.
# One-shot: it asserts the old beta and old config hash, so it stops once new L is installed (rerun from e72b4b8's tree).
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/13_d89_beta_refit.R OUTPUT_DIR
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
if (length(args) != 1L) stop("Usage: Rscript 13_d89_beta_refit.R OUTPUT_DIR")
out <- args[1]
stopifnot(!dir.exists(out))
dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
stopifnot(startsWith(system2("shasum", c("-a", "256", "choice_model/validation_v2/child_income_limits_2026.csv"),
                            stdout = TRUE),
                     "df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8"))
# Registered code digest (model code plus Tier 1 harness) and the locked L config.
code_files <- c(sort(Sys.glob("choice_model/R/*.R")), sort(Sys.glob("choice_model/validation_v2/tier1_*.R")),
                "choice_model/validation_v2/tier1_gnl.cpp")
digest <- system(paste("cat", paste(shQuote(code_files), collapse = " "), "| shasum -a 256"), intern = TRUE)
stopifnot(startsWith(digest, "0718207ddac78403acdbd9ceb580f8cbea9c5fc9ce4c3cc45ee4bb7cd712bcd6"))
config <- "choice_model/config/v02_literature.R"
stopifnot(system2("shasum", c("-a", "256", "-c", "choice_model/config/v02_literature.sha256"), stdout = FALSE) == 0L)
old_beta <- 58.6222265538123

defaults <- cm_params_from_config(config)
stopifnot(isTRUE(defaults$fam_obs_tie2), isTRUE(defaults$fam_pub_dominance),
          defaults$beta_single_2021 == old_beta, defaults$beta_family_2021 == old_beta,
          defaults$un_debt_theta_2021 == 0.025, defaults$un_debt_theta == 0.025,
          defaults$mu[["MKT"]] == 0.5, defaults$mu_family[["MKT"]] == 0.5)
people <- readRDS(cm_base_file(file = defaults$base_file))
plans <- build_plan_designs(people, defaults)
firms <- readRDS(defaults$synthetic_firms_file)
sched <- applicable_pct_schedules()$current_law_2026
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
fitted <- spec[role == "fit"]
fitted[, block := fifelse(startsWith(moment, "offer_"), "offer", "household")]
fitted[, scale := fifelse(moment == "tebaldi_overall", upper - target, se)]
fitted[, weight := 1 / (.N * scale^2), by = block]
weights <- setNames(fitted$weight, fitted$moment)
targets <- setNames(fitted$target, fitted$moment)
stopifnot(abs(weighted.mean(age$target, age_w) - targets[["tebaldi_overall"]]) < 1e-12)
kappa_names <- c("kappa_lt100", "kappa_100_999", "kappa_1000p")
# Held at L's locked values (D89). The <100 slope covers both small-firm bins, as in the locked config.
k_held <- setNames(unname(defaults$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), kappa_names)
stopifnot(defaults$offer_kappa_size[["lt25"]] == defaults$offer_kappa_size[["s25_99"]])

# Functions below are copied unchanged from 01_fit_literature_elasticities.R.
with_aggregate <- function(m) {
  young <- names(age_w)[1:2]
  old <- names(age_w)[4:5]
  c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
    tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) -
      abs(weighted.mean(m[old], age_w[old])))
}
loss <- function(m) sum(weights[names(m)] * (m - targets[names(m)])^2)
household_loss <- function(m) loss(m[fitted[block == "household", moment]])
household_margin <- function(m) {
  x <- m[fitted[block == "household", moment]]
  h <- fitted[block == "household"]
  c(x - h$lower, h$upper - x, m[["tebaldi_age_gradient"]])
}
household_pass <- function(m) {
  g <- household_margin(m)
  all(head(g, -1) >= 0) && tail(g, 1) > 0
}
evaluate <- function(beta, full = FALSE) {
  prm <- defaults
  prm$beta <- prm$beta_single_2021 <- prm$beta_family_2021 <- beta
  if (full) {
    bc <- calibrate_baseline(people, prm, sched, plans)
    S <- bc$S; F <- bc$F; e <- bc$base_eval
  } else {
    S <- setup_singles(people, prm, sched, plans)
    F <- setup_families(people, prm, sched, plans)
    e <- eval_both(S, F, prm, sched, 1)
  }
  m <- with_aggregate(tier1_household_moments(S, F, prm, sched, e))
  if (!full) return(m)
  list(m = m, signal = tier1_firm_signal(people, S, F, prm, sched, firms), bc = bc)
}

trace <- data.table()
live <- new.env(parent = emptyenv())
key <- function(b) sprintf("%.12g", b)
record <- function(b, m) {
  stopifnot(all(is.finite(m)))
  row <- as.data.table(c(list(beta = b, loss = household_loss(m), source = "live",
                              household_pass = household_pass(m)), as.list(m)))
  trace <<- rbind(trace, row)
  fwrite(trace, file.path(out, "tier1_trace.csv"))
  live[[key(b)]] <- m
  message(sprintf("%s Beta %.6f, household loss %.8f, CommCare %.6f, Tebaldi %.6f, pass %s",
                  format(Sys.time(), "%H:%M:%S"), b, row$loss, m[["commcare_any_beta"]],
                  m[["tebaldi_overall"]], row$household_pass))
  m
}
measure <- function(b) {
  entry <- live[[key(b)]]
  if (!is.null(entry)) return(entry)
  record(b, evaluate(b))
}

# Reproduction check (registered): Addendum 2 flags-on moments at the old beta, full evaluation as in 12_d87_tier1_check.R.
ref <- fread("choice_model/output/d87_check/tier1_check.csv")
ref <- setNames(ref$on, ref$moment)
offer <- function(s, k) tier1_offer_moments(s$signal, k, firms, crosswalk)
old_state <- evaluate(old_beta, full = TRUE)
old_center <- c(old_state$m, offer(old_state, k_held))
repro <- max(abs(old_center[names(ref)] - ref))
message(sprintf("Reproduction of Addendum 2 flags-on moments at beta %.13g: max abs difference %.3g", old_beta, repro))
stopifnot(repro < 1e-8)

grid <- sort(c(seq(35, 85, 5), 57.58087))
by_grid <- vapply(grid, function(b) household_margin(measure(b)), numeric(5))
limits <- c(min(grid), max(grid))
for (i in seq_len(nrow(by_grid))) {
  g <- by_grid[i, ]
  limits <- c(limits, grid[g == 0])
  for (j in which(head(g, -1) * tail(g, -1) < 0)) {
    boundary <- uniroot(function(b) household_margin(measure(b))[i],
                        grid[j + 0:1], tol = 0.002, check.conv = TRUE)
    limits <- c(limits, boundary$root)
  }
}
limits <- sort(unique(limits))
admissible <- vapply(seq_len(length(limits) - 1L), function(i) {
  household_pass(measure(mean(limits[i + 0:1])))
}, logical(1))
for (b in limits) measure(b)
if (any(admissible)) {
  for (i in which(admissible)) {
    optimize(function(b) household_loss(measure(b)), limits[i + 0:1], tol = 0.01)
  }
} else {
  optimize(function(b) household_loss(measure(b)), range(grid), tol = 0.01)
}
qualified <- trace[household_pass == TRUE]
best <- if (nrow(qualified)) qualified[which.min(loss)] else trace[which.min(loss)]
# Registered: round to the 15 significant digits the config stores, then evaluate there.
b <- as.numeric(sprintf("%.15g", best$beta))
message(sprintf("Selected beta %.15g (search value %.17g)", b, best$beta))
state <- evaluate(b, full = TRUE)
if (key(b) %in% ls(live)) stopifnot(max(abs(state$m - live[[key(b)]])) < 1e-8)
center <- c(state$m, offer(state, k_held))
offer_loss <- loss(offer(state, k_held))

# Local Jacobian in beta and the three held slopes, as in 01 (finite differences, same steps and scaling).
m_at <- function(s, k) c(s$m, offer(s, k))
h <- 0.01 * b
db <- (m_at(evaluate(b + h, full = TRUE), k_held) - m_at(evaluate(b - h, full = TRUE), k_held)) / (2 * h)
derivatives <- lapply(seq_along(k_held), function(i) {
  a <- z <- k_held
  a[i] <- max(0, a[i] - 1e-6)
  z[i] <- z[i] + 1e-6
  (m_at(state, z) - m_at(state, a)) / (z[i] - a[i])
})
J <- do.call(cbind, c(list(db), derivatives))
colnames(J) <- c("beta", kappa_names)
sensitivity <- sweep(J[names(weights), , drop = FALSE], 2, c(27, rep(0.0001, 3)), "*")
sensitivity <- sweep(sensitivity, 1, sqrt(weights), "*")
singular <- svd(sensitivity, nu = 0, nv = 0)$d
rank <- sum(singular > sqrt(.Machine$double.eps) * singular[1])
condition <- if (rank == 4L) max(singular) / min(singular) else Inf

bc <- state$bc
m <- c(center, worker_esi_takeup = worker_takeup(bc$S, bc$F, bc$base_eval, bc$prm),
       child_chip_crowdout = child_crowdout(bc, people, file.path(out, "tier1_child_coverage.csv")))
result <- spec[moment %in% names(m), .(moment, role, target, lower, upper, se, units)]
result[, `:=`(value = unname(m[moment]), delta_from_target = unname(m[moment]) - target,
              old_beta_fixed_code = unname(old_center[moment]))]
result[, within_band := fifelse(is.finite(lower) & is.finite(upper), value >= lower & value <= upper, NA)]
result[moment == "tebaldi_age_gradient", within_band := value > 0]
# D89: offer moments graded on their registered bands at the held slopes (they are role "fit", so included here).
passes <- all(result[role %in% c("fit", "gate"), within_band]) && rank == 4L && household_pass(state$m)
fwrite(result, file.path(out, "tier1_elasticities.csv"))
fwrite(as.data.table(J, keep.rownames = "moment"), file.path(out, "tier1_jacobian.csv"))
fwrite(as.data.table(sensitivity, keep.rownames = "moment"), file.path(out, "tier1_scaled_sensitivity.csv"))
fwrite(as.data.table(as.list(c(beta = b, theta = 0.025, k_held, loss = household_loss(center) + offer_loss,
                               offer_loss = offer_loss))),
       file.path(out, "tier1_parameters.csv"))
writeLines(c(sprintf("Code digest %s", substr(digest, 1, 64)),
             sprintf("Reproduction of Addendum 2 at the old beta: max abs difference %.3g.", repro),
             sprintf("Selected beta %.15g; %d live evaluations.", b, nrow(trace)),
             "Scalar boundary and interval search completed at the preregistered tolerances.",
             sprintf("Local rank %d of 4. Condition number %.8g.", rank, condition),
             sprintf("Offer block loss at held slopes %.12g.", offer_loss),
             sprintf("All D89 Tier 1 gates clear: %s.", passes)), file.path(out, "tier1_fit_status.log"))
print(result, digits = 10)
if (!passes) quit(status = 2L)

# Candidate config: the locked file with only the two beta literals replaced.
txt <- readLines(config)
old_lit <- "58.6222265538123"
stopifnot(sum(lengths(regmatches(txt, gregexpr(old_lit, txt, fixed = TRUE)))) == 2L)
new_lit <- sprintf("%.15g", b)
writeLines(gsub(old_lit, new_lit, txt, fixed = TRUE), file.path(out, "v02_literature.R"))
cand <- cm_params_from_config(file.path(out, "v02_literature.R"))
stopifnot(cand$beta_single_2021 == b, cand$beta_family_2021 == b)
chk <- defaults; chk$beta <- chk$beta_single_2021 <- chk$beta_family_2021 <- b
stopifnot(identical(cand, chk))
message("Candidate config written: ", file.path(out, "v02_literature.R"))
