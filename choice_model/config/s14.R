# =============================================================================
# s14.R: the Session 14 configuration (the v0.9 anchor). Source: PROGRESS_PLAN.md D19
# (beta 1.05e-3, theta 0.030, offer kappa 2.45e-4 / 9.75e-5, M4 Medicaid-credit bar and O4
# off-exchange dominance ON, real 2026 plans, silver-only CSR loading, spend_scale 1/1.1253,
# base file v4). These are the cm_params(preset = "s14") values, so no override is needed. Since D72 (2026-12-06) s14 is a
# FROZEN legacy preset (fam_tau_scale = "hiu"); the cm_params() default is "d72" (choice_model/config/d72.R).
# Format of every config file: an R expression returning list(preset = <"s14"|"p2">, overrides = <named list>).
# Read with cm_params_from_config(path, ...).
# =============================================================================
list(preset = "s14", overrides = list())
