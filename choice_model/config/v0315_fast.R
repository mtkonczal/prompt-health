# =============================================================================
# choice_model/config/v0315_fast.R
# v0.3.15 working config: locked v0.3.10 (v0310_literature.R) with the fast solver. No behavioral parameter differs.
# Only how the same equilibrium is computed, and how tightly:
#   prem_solver = "joint"     all prices solved together (R/10 joint_solve), nested solver as fallback
#                             This also loosens the premium tolerance: 1e-7 replaces prem_root_tol = 1e-10 and
#                             prem_inner_tol = 1e-11, and a point beside a jump is accepted up to 1e-5 and flagged
#                             prem_discontinuous. The nested fallback keeps the tight tolerances.
#   offer_cv_tol = 0.01       each worker's value of an employer offer to the cent (was 1e-8 dollars)
#   offer_outer_tol = 1e-5    largest change in any offer probability between passes (was 1e-8)
# Checked against the locked scores in docs/v0315_stage2.md. Not a lock: v0.3.10 stays the reference.
# =============================================================================
local({
  cfg <- eval(parse(file = "choice_model/config/v0310_literature.R"))
  cfg$overrides[c("prem_solver", "offer_cv_tol", "offer_outer_tol")] <- list("joint", 0.01, 1e-5)
  cfg
})
