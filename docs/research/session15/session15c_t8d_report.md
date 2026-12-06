# Session 15c, t8d: consistent CSR/silver treatment of the generosity multiplier (PARTIAL REPORT)

STATUS: parts 1 and 2a done. The kappa fits and both validate.R runs were still running in the background when this was written (`choice_model/analysis/t8d_run_offers.sh`; progress in `s15_t8d_off_time.txt`, which ends with ALLDONE; logs `s15_t8d_fit_perm.log`, `s15_t8d_fit_temp.log`, `s15_t8d_validate_perm.log`, `s15_t8d_validate_temp.log`). Offer-mode results are NOT in this report. test_core.R and test_generosity.R were NOT re-run after my edits (only the identity check and my new test file).

## 1. Verified federal factors (my memory was wrong)
Source read: CMS, "HHS-Operated Risk Adjustment Technical Paper on Possible Model Changes", 26 Oct 2021, Appendix A, Tables A.1 and A.2 (pp. 72-74), text extracted from the PDF.
- Metal IDFs: catastrophic 1.00, bronze 1.00, silver 1.03, gold 1.08, platinum 1.15.
- CSR IDFs (silver variants): 94% AV 1.12, 87% AV 1.12, 73% AV 1.00, standard 1.00. The factors multiply; the paper says silver 87/94 (1.03 x 1.12) roughly equals the 1.15 platinum factor.
- So the recalled 1.03/1.08/1.15 for 73/87/94 is wrong. Relative to standard silver: S73 1.00, S87 1.12, S94 1.12.
- Same appendix: factors unchanged since 2014; CMS's 2017 EDGE test found CSR enrollees' spending 0.7% to 1.8% BELOW standard silver (73%: -1.38%, 87%: -0.74%, 94%: -1.81%), i.e. no evidence of CSR-induced demand.

## 2. Rule built (HISIM_GEN_FORM=csr, default OFF)
m_k = IDF_k / IDF(AV_ref), IDF_k = metal IDF x CSR IDF, with IDF(.) linearly interpolated in plan AV on our population through the six plan nodes (AVs computed from each plan's own design). AV_ref = ESI plan AV on our population (0.819), stated rule, not tuned. `HISIM_GEN_CSR_IDF` (default "1,1.12,1.12"; "1,1,1" = EDGE finding). Uses one scale for all plans, so CSR variants are no longer compared against a discounted standard silver beyond the federal 1.12.
m at default: B 0.902, S 0.929, G 0.974, S73 0.929, S87 1.041, S94 1.041, ESI 1.
Edits (additive): `R/00_params.R` (gen_csr_idf, enum), `R/01_plan_design.R` (csr branch in cm_generosity_m). Tests: `tests/test_generosity_csr.R` all pass. `check_defaults_identity.R new` vs a pre-edit `git archive HEAD` copy: IDENTICAL (log `s15_t8d_identity.log`, 06:24-06:28; other agents' hunks in the tree were present).

## 3. Results at spend_scale 1 (theta 0.030, beta 1.05e-3)
R0 (claims-scope grid, `s15_t8d_r0.csv`, 2.3 min):
| config | R0 |
|---|---|
| no generosity | 1.195 |
| csr, IDFs 1/1.12/1.12, AV_ref ESI | **1.170** |
| csr, IDFs 1/1/1 | 1.152 |
| csr AV_ref 0.80 / 0.85 / 0.90 (sensitivity only) | 1.190 / 1.137 / 1.118 |
Household-only fit_joint (`fit_joint_grid_20261127_063023.csv`, 2.8 min, 2 workers):
| theta | R0 | benchmark | marketplace | uninsured change (loop / static) | CSR load |
|---|---|---|---|---|---|
| 0.030 | 1.170 | -6.95% | +5.25M | -4.17M / -4.38M (insured +4.17M) | 0.473 |
| 0.000 | 1.100 | -4.25% | +5.18M | -4.08M | 0.470 |
Reference points (t6/t7b, household-only): current default R0 1.035, benchmark -6.04%, insured +4.45M; V2 R0 1.036, -9.92%, insured +3.65M; t7b variant A R0 1.037, -6.84%, insured +4.10M.
Theta solve for R0 1.035: INFEASIBLE with theta >= 0. R0 falls only 0.07 from theta 0.03 to 0, floor 1.10. So no calibrated pair exists; I used theta 0.030 for the offer runs.

## 4. Verdict (established vs conjecture)
Established: the physically consistent rule leaves R0 at 1.17 at spend_scale 1, versus 1.195 with no adjustment. The federal factors imply an AV elasticity of only about 0.1 (bronze to platinum, 1.15 over a 4x change in cost share), half of RAND's 0.2, so the adjustment cannot supply the 11% scale-down. It is NOT a defensible replacement for spend_scale (D1); any variant that hits R0 1.035 needs AV_ref 0.875 to 0.915, a tuned stand-in. The CSR-consistent variant does give a premium response (-6.95% household-only) near current default (-6.04%) and CBO (-7.6% perm), with the CSR load at 0.47 (vs 0.31 default, 0.88 V2), so it does not manufacture the V2 overshoot. Conjecture: the remaining R0 gap comes from the model's silver pool mix (75% in 94%, t7b) and the 1.12 CSR factor sits against EDGE evidence of no induced demand; the premium gap implication (about 1 point closed from default by the CSR channel) rests on a household-only run, offers not yet included.

## 5. Runs (EST, 2026-11-27)
identity 06:24-06:28 (3.8 min); R0 grid 06:28-06:30 (2.3 min); fit_joint pairs 06:30-06:33 (2.8 min); offers script started 06:33 (running). None avoidable.

## 6. Open
Offer-mode kappa fits (perm -3.5M, temp -2.1M) and validate.R perm/temp at theta 0.030, beta 1.05e-3: running; read the logs above. test_core.R and test_generosity.R re-run. The comparison of offers-mode results against default and V2 (use t6 report's b1.05e-3 columns).

Reproduce: `HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t8d_csr_r0.R`; `HISIM_GENEROSITY=1 HISIM_GEN_FORM=csr HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/fit_joint.R pairs 1.05e-3,1.05e-3 0.0,0.030`; `choice_model/analysis/t8d_run_offers.sh`.
