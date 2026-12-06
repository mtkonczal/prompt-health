# ARCHIVED 2026-11-28 (NewPath Phase 1, task 3). Do not run or source. This file belongs to the session 15d "config A" machinery (t9_prelude.R masked base::readRDS() and base::source() in the global environment to scale pe_slcsp_tu and to override beta, theta and kappa). That pattern is retired: no production or analysis script may mask readRDS() or source().
# Replacement, explicit and with no masking: cm_params(prem_scale = 0.89, spend_scale = 0.7909, fam_segment = TRUE, un_debt_theta = 0.0528, beta = 1.085e-3, offer_kappa = 2.304e-4, offer_kappa_temp = 5.173e-5) (config A as recorded in PROGRESS_PLAN.md D29; verify the numbers there before use). prem_scale is applied in person_benchmark() (choice_model/R/03_singles_data.R), the same device the prelude used. choice_model/run_projection.R accepts the same overrides as --set=name=value,... . Config A is a sensitivity-bracket endpoint, not a default (NewPath section 0).
# =============================================================================
# t9_prelude.R  (session 15d, task t9: joint refit, config A)
# ANALYSIS ONLY. Sourced by the t9_* wrappers. Masks readRDS() in the global
# environment so that any person file with a pe_slcsp_tu column has it multiplied by
# HISIM_PREM_SCALE (default 1) right after loading: the same device as
# t8b_prem_scale.R (person_benchmark() then scales state base21, singles' bench_own
# and families' base21 identically; contributions are not scaled). The shared
# scripts (fit_joint.R, fit_offers.R, validate.R, t2/t3, run_projection.R) are
# sourced unchanged. With HISIM_PREM_SCALE=1 the masked function is a no-op.
# Spending: set HISIM_SPEND_SCALE = (1/1.1253) * scale for config A (ANALYSIS
# configuration; spend_scale default is unchanged, owner decision D1).
# =============================================================================
.t9_scale <- as.numeric(Sys.getenv("HISIM_PREM_SCALE", "1")); stopifnot(is.finite(.t9_scale), .t9_scale > 0)
readRDS <- function(file, ...) {
  x <- base::readRDS(file, ...)
  if (.t9_scale != 1 && is.data.frame(x) && "pe_slcsp_tu" %in% names(x)) {
    x <- data.table::copy(data.table::as.data.table(x))
    x[, pe_slcsp_tu := pe_slcsp_tu * .t9_scale]
    cat(sprintf("[t9] PREMIUM SCALE %.4f applied to pe_slcsp_tu in %s\n", .t9_scale, basename(file)))
  }
  x
}
.t9_run <- function(script) {
  root <- normalizePath(".")
  source(file.path(root, "choice_model", script), echo = FALSE)
}

# Parameter overrides for scripts that take beta, theta and kappa from cm_params() defaults (t2, t3, run_projection):
# T9_BETA, T9_THETA (un_debt_theta), T9_KAPPA (offer_kappa), T9_KAPPA_TEMP (offer_kappa_temp). Unset = no change.
# Implemented by masking source() so that cm_params() is wrapped as soon as R/00_params.R has been sourced.
source <- function(file, ...) {
  r <- base::source(file, ...)
  if (is.character(file) && grepl("00_params[.]R$", file) && !exists(".t9_cm_orig", envir = globalenv())) {
    assign(".t9_cm_orig", get("cm_params", envir = globalenv()), envir = globalenv())
    assign("cm_params", function(...) {
      prm <- .t9_cm_orig(...)
      ov <- function(v) { x <- Sys.getenv(v); if (nzchar(x)) as.numeric(x) else NULL }
      if (!is.null(b <- ov("T9_BETA"))) prm$beta <- b
      if (!is.null(t <- ov("T9_THETA"))) prm$un_debt_theta <- t
      if (!is.null(k <- ov("T9_KAPPA"))) prm$offer_kappa <- k
      if (!is.null(k <- ov("T9_KAPPA_TEMP"))) prm$offer_kappa_temp <- k
      prm
    }, envir = globalenv())
  }
  invisible(r)
}
