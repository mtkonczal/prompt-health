# helpers.R: loaded by every test. Reads the engine and defines the checks.
suppressWarnings(suppressPackageStartupMessages({library(data.table); library(Matrix)})); data.table::setDTthreads(1L)
if (!file.exists("choice_model/settings.R")) stop("Run tests from the top folder of the repository.", call. = FALSE)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAILED: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
near <- function(a, b, tol = 1e-9) length(a) == length(b) && !anyNA(a) && !anyNA(b) && all(abs(as.numeric(a) - as.numeric(b)) < tol)
errs <- function(expr, pattern = NULL) {
  r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e))
  !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE))
}

# The calibrated 2026 baseline. It takes about a minute to build, so run_slow_tests.sh builds it once, saves it, and gives every test the file's name.
base_2026 <- function() {
  f <- Sys.getenv("PROMPT_TEST_BASELINE")
  if (nzchar(f) && file.exists(f)) readRDS(f) else policy_base()
}

# Settings plain enough to check by hand: one price sensitivity for everyone, no household wealth, one worker premium, employers that only drop
# coverage, simple solvers. Tests of a single rule start here and switch on only what they test. These aren't the model's settings; cm_params() is.
simple_params <- function(...) {
  plain <- list(
    beta_age_knots = NULL, beta_age_values = NULL, beta_fpl_eta = 0,
    mu = c(UN = 1, MCD = 1, ESI = 1, MKT = 0.5, OFF = 0.5), mu_family = c(ESI = 0.5, MKT = 0.5, OFF = 0.5, PUB = 0.5, UN = 1),
    budget_frac = 0.3, mcd_oop_share = 0.02, un_wealth = FALSE, fam_split_dedupe = FALSE,
    shifter_age_cuts = NULL, shifter_age_cuts_groups = NULL, shifter_pool_adjacent = FALSE, regularize_shifters = FALSE,
    fam_segment = FALSE, fam_ecd_shifter = FALSE,
    esi_contrib_mode = "flat", esi_prem_growth_2026 = 1.06, esi_contrib_growth_2026 = NULL, esi_plan = list(D = 1900, c1 = 0.2, M = 5000),
    esi_ee1_tier = FALSE, esi_passthrough = FALSE, esi_passthrough_oasdi_cap = FALSE,
    offer_kappa_size = c(lt25 = 8e-4, s25_99 = 8e-4, s100_999 = 6e-4, s1000p = 5e-4), synthetic_firms_file = NULL,
    offer_two_way = FALSE, offer_public_freeze = FALSE, offer_nonworker_freeze = FALSE, offer_unmatched_priv_impute = "none",
    ledger_state_fmap = FALSE, ledger_bhp_1332 = FALSE, ledger_esi_budget_split = FALSE, ledger_oasdi_cap_prorate = FALSE, ledger_liab_once = FALSE,
    mbi_av_basis = "mixed", prem_solver = "nested", prem_root_tol = NULL, prem_inner_tol = NULL, offer_outer_tol = NULL, offer_cv_tol = NULL,
    po_solver = "damped", po_fast_cache = FALSE, po_warm_start = FALSE, cov_stable_sum = FALSE, mbi_stable_sum = FALSE)
  x <- list(...); for (n in names(x)) plain[n] <- list(x[[n]])
  do.call(cm_params, plain)
}
