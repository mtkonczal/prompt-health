# =============================================================================
# STALE UNDER D72 (2026-12-06): fitted under fam_tau_scale = "hiu" on the s14 preset; not refit under the d72 default.
# configA.R: "config A" of session 15d (joint refit under the D28 protocol). One end of the sensitivity
# bracket, NOT a default (NewPath section 0, PROGRESS_PLAN.md D29a). Source: choice_model/output/session15d_t9_report.md,
# section 2 ("Config A", the "Fitted config A" table):
#   premium level x 0.89 (CBO June 2024 vintage rule, set externally, not fitted)    -> prem_scale
#   spending scaled with premiums, (1/1.1253) x 0.89 = 0.790900                       -> spend_scale
#   exposed-segment family calibration ON (HISIM_FAM_SEGMENT=1); generosity OFF        -> fam_segment
#   theta 0.0528 (R0), beta 1.085e-3 (insured +3.4M), permanent kappa 2.304e-4 (employer -3.5M),
#   temporary kappa 5.173e-5 (employer -2.1M)
# Everything else is the s14 preset. prem_scale acts only in person_benchmark() (benchmark premium;
# contributions are not scaled), as the retired t9_prelude.R did.
# =============================================================================
list(
  preset = "s14",
  overrides = list(
    prem_scale = 0.89,
    spend_scale = 0.790900,
    fam_segment = TRUE,
    un_debt_theta = 0.0528,
    beta = 1.085e-3,
    offer_kappa = 2.304e-4,
    offer_kappa_temp = 5.173e-5
  )
)
