# Session 15, task 6: plan-generosity spending adjustment (and `spend_scale` = 1)

Agent report for the lead. Nothing was committed. No default was changed: `spend_scale` is still 1/1.1253, the new switch is OFF by default.

## 0. Bottom line

1. **Built and tested.** `HISIM_GENEROSITY=1` makes spending under plan k equal to reference spending times m(AV_k). Default OFF, bit-identical when off (identity check IDENTICAL, `test_core.R` and the new `test_generosity.R` pass).
2. **CBO does not publish its form.** The 2019 data-sources paper says CBO takes "additional steps in its behavioral model" for moral hazard and gives no functional form or elasticity. The 2021 deck says HISIM2 holds the spending distribution fixed across coverage options and scales uninsured spending down for low incomes. So the form below is mine, literature-based, not CBO's. Citations are limited to what I could verify (section 2).
3. **The adjustment does NOT replace the 11% scale-down at literature-based parameters.** With `spend_scale` = 1 the base pool loss ratio R0 is 1.195 (no adjustment), 1.243 with the default adjustment (eps 0.2, reference AV = ESI design, 0.819). It goes UP, because 1.96M of the 2.7M silver enrollees are in the 94% CSR variant, whose spending is pushed up (m = 1.21) while bronze and standard silver go down (m about 0.88 to 0.90). theta cannot repair a 0.2 gap in R0 (theta moves R0 by about 0.002 per 0.001).
   - R0 reaches about 1.04 only with the price form, eps 0.3 to 0.4 AND a reference AV of 0.90 (above any typical private plan). The "av" form (milder at high AV) never gets below 1.12.
   - So the lead should tell the owner: spending that varies with plan AV is built, but the marketplace pool being cheaper than typical-plan spending predicts is not explained by generosity alone. Returning `spend_scale` to 1 is possible only with the reference AV tuned to R0 (a calibrated stand-in again).
4. **What it does to the open miss (benchmark premium response): it overshoots rather than undershoots.** In the calibrated configuration (V2 below) the benchmark falls 9.0% to 13.1% (CBO: 7.6% to 9.0%), against 4.9% to 5.6% at current defaults. The extra response comes mostly from the CSR load on silver diluting (index rate only -4.8%, benchmark -12.4%), which is driven by the induced spending on 87/94 CSR plans. Coverage composition gets worse in two places: insured under-shoots (+3.06M permanent vs CBO +3.4M with beta 2.6e-3; +2.4M at beta 1.05e-3) and outside-marketplace changes sign (+0.22M vs CBO -0.5M, current default -0.19M).
5. **Not a recommendation to flip.** I could not fit all CBO targets at once in this configuration. It is a mixed result: premium gap closed (even overshot), coverage composition and outside-marketplace worse. The lead should present both.

## 1. What I built (design and spec)

### Functional form (R/01_plan_design.R, `cm_generosity_m`)

For plan k (B, S, G, S73, S87, S94, ESI) with AV_k on the privately insured under-65 population at reference spending (`plans$av_our_pop`):

- default form `price`: m_k = ((1 - AV_k) / (1 - AV_ref))^(-eps), m_ref = 1. Constant elasticity of total spending w.r.t. the average enrollee cost share (1 - AV). `HISIM_GEN_EPS`, default 0.2.
- alternative form `av` (`HISIM_GEN_FORM=av`): m_k = (AV_k / AV_ref)^eta, `HISIM_GEN_ETA` default 0.3. Milder at high AV.
- AV_ref (`HISIM_GEN_AVREF`): default NA = the model's ESI design on our population. That is 0.819 at spend_scale 1 (0.805 at 0.889). Chosen because the base-file spending is "typical private plan" spending (CBO: "typical private health insurance plan"; MEPS 12-month privately insured), and the ESI design is the model's typical plan; 0.82 sits inside the 0.80 to 0.85 range for large-employer plans. FLAGGED: judgment, not data.
- Plan AVs on our population (spend_scale 1, `s15_t6_av_profile_ss1.000.csv`): B 0.659, S 0.686, S73 0.727, G 0.787, ESI 0.819, S87 0.869, S94 0.929. m at default (eps 0.2): B 0.881, S 0.896, S73 0.921, G 0.968, ESI 1.000, S87 1.067, S94 1.206.

### Where m enters (`HISIM_GEN_SCOPE`)

- Always: **insurer claims** per nongroup tier become E[S m_k] - E[OOP_k(S m_k)] (singles `cm_claims` via `mom$gen_claims`; families `fm_plan_claims`). So premiums, adverse selection and the loss ratio see induced demand. This applies to the premium loop, `silver_components`, and the employer-offer module (it reuses `cm_claims`/`F$ca`).
- scope `claims` (default when ON): the consumer's utility keeps OOP at REFERENCE spending. Reason: by the envelope theorem, care induced by a lower price is valued by the consumer at about its price, so to first order choice depends on the price change at reference spending, not on the extra OOP on induced care. Charging the extra OOP with no credit for the benefit would double-penalize generous plans.
- scope `both` (`HISIM_GEN_SCOPE=both`): OOP moments (singles, families, 2021 form) also use induced spending. A sensitivity; not run in this session (flagged as untested beyond unit tests).

### Interaction with the uninsured cost rule (no double count)

Uninsured and Medicaid spending are NOT multiplied by m. The uninsured rule (MEPS-fitted payment shares k0, k1 and the theta-weighted debt term) was fitted to what MEPS uninsured people actually PAY and is unchanged, so the observed "uninsured spend less" is already inside the paid share; scaling their spending again would double count. The debt term still uses reference spending; with m_UN = (1/(1-0.819))^(-0.2) = 0.71 it would be 29% lower, a change that theta absorbs (theta is identified from the premium response, not from MEPS). `kappa` is divided by `spend_scale` as before, so with spend_scale 1 it is used as fitted. At spend_scale 1 the uninsured debt term is 12.5% larger than at 0.889, which also changes the meaning of theta.

### Other small additions

- `HISIM_SPEND_SCALE` env override in `cm_params()` (unset = 1/1.1253, bit-identical). Needed because `fit_offers.R` has no scale argument. It does not change the default.

## 2. Sources (only what I could verify) and what is from memory

- CBO, HISIM2 data sources paper (55087, 2019), pp. 23-27 of the extracted text: "CBO's imputed spending measure is meant to serve as a reference point ... The agency takes additional steps in its behavioral model to account for how health spending changes in response to insurance coverage provisions, often referred to as moral hazard." No parameters. Verified in `references/model_docs`.
- CBO, HISIM2 deck 2021-07 (57205), slide 21: HISIM2 does not let the spending distribution differ across coverage options; uninsured spending scaled down for lower incomes (slide 26). Verified.
- CBO, HISIM2 deck 2019-04 (55097), slide 21 footnotes cite Manning and Marquis (1996, JHE) on risk pooling vs moral hazard. Verified as cited.
- CBO original HISIM technical description (2007, 19224): uses a "relative plan value" elasticity of -0.35 for plan generosity w.r.t. price (similar to Gruber and Lettau) and a nongroup relative plan value about 60% of ESI. That is about choosing generosity, not about spending by AV. Verified.
- RAND HIE: elasticity of spending w.r.t. out-of-pocket price about -0.2. Verified by web search (restated in Aron-Dine, Einav and Finkelstein, JEP 2013, which also stresses that nonlinear contracts make a single price elasticity ill-posed; Einav and Finkelstein 2018, NBER w24055 review). That is the basis for eps = 0.2.
- NOT verified (from memory, flagged): Brot-Goldberg, Chandra, Handel and Kolstad (2017, QJE, "What does a deductible do?"), roughly 11-15% lower spending under HDHP; the federal risk-adjustment CSR induced-utilization factors (roughly 1.00 silver 70, 1.03 for 73, 1.08 for 87, 1.15 for 94, as I recall); Oregon Health Insurance Experiment (Medicaid raised spending about 25%, uninsured vs insured, not used). I used the federal factors only to motivate the milder `av` form (eta 0.3), not as a source. Do not cite them without checking.

## 3. Runs (all from project root, threads pinned, one R process at a time, never more than 2 workers)

Times are from the progress files (EST, 2026-11-26). None was avoidable except the first R0 profile (the two R0 grids partly overlap; the second added the `av` form).

| Run | Command (env prefix `HISIM_...`) | Start-end | Wall |
|---|---|---|---|
| Identity check (code with generosity, switch off vs HEAD archive) | `check_defaults_identity.R <ref> new` | ~19:45-19:50 | 317 s |
| test_core, AV profile x2 | `test_core.R`; `analysis/t6_av_profile.R` | ~20:12-20:18 | about 5 min |
| V1 point (eps .2, ESI ref, theta .030, beta 1.05e-3, scale 1) | `GENEROSITY=1 SPEND_SCALE=1 fit_joint.R point 1.05e-3 0.030 1` | 20:19:31-20:22:52 | 199 s |
| R0 grid, price form (16 cells + claims decomposition) | `SPEND_SCALE=1 analysis/t6_r0_grid.R` | ~20:24-20:28 | about 4 min |
| R0 grid, price + av forms (32 cells) | same script, edited | ~20:28-20:34 | about 6 min |
| V2 theta pairs (0.024, 0.027) | `GEN_EPS=0.3 GEN_AVREF=0.90 ... fit_joint.R pairs 1.05e-3,1.05e-3 0.024,0.027` | 20:35:52-20:40:57 | 5 min (2 workers) |
| V2 kappa fits, beta 1.05e-3 | `fit_offers.R fit -3.5 ...; fit -2.1 ...` | 20:41:08-21:02:37 | 21 min |
| V2 kappa fits, beta 1.5e-3 | same | 21:02:44-21:25:47 | 23 min |
| V2 kappa fits, beta 2.6e-3 | same | 21:25:53-21:50:22 | 24 min |
| validate.R perm and temp, beta 2.6e-3 theta .024 | `OFFERS=1|temp OFFER_KAPPA=... validate.R 2.6e-3 0.024 1` | 21:50-21:58 | about 8 min total |
| Credit checks (generosity V2; current default) | `analysis/t6_credit_check.R` | 21:58-22:05 | about 7 min |
| Final identity + test_core + test_generosity | as above | 22:1x | see section 6 |

Parameter configurations: **V1** = eps 0.2, AV_ref = ESI (0.819), form price (the literature-based default). **V2** = eps 0.3, AV_ref 0.90, form price, theta 0.024 (tuned only to bring R0 back to about 1.04; FLAGGED as a calibrated stand-in, AV_ref 0.90 is not a literature value).

## 4. Results

### 4a. Base pool loss ratio R0 at spend_scale 1 (theta 0.030, beta 1.05e-3; `s15_t6_r0_grid_*.csv`)

| Configuration | R0 |
|---|---|
| Current default (scale 0.8887, no generosity), theta .030 | 1.035 |
| scale 1, no generosity | 1.195 |
| scale 1, V1 (price, eps .2, AV_ref .819) | **1.243** |
| price eps .2, AV_ref .75 / .85 / .90 | 1.336 / 1.191 / 1.087 |
| price eps .3, AV_ref .90 | 1.046 |
| price eps .4, AV_ref .90 | 1.013 |
| av form eta .3, AV_ref .819 / .90 | 1.184 / 1.147 |
| av form, best cell (eta .5, AV_ref .90) | 1.117 |
| V2 (price eps .3, AV_ref .90), theta .024 / .027 / .030 | 1.036 / 1.041 / ~1.046 |

Insurers' 2024 experience: 1.03. Mean claims per enrollee (singles, scale 1, default V1; `s15_t6_claims_decomp_ss1.000.csv`): mB 4,365 to 3,732; mS 16,178 to 18,895 (silver is 73% S94, 26% S87); mG 10,416 to 10,047. Silver enrollees are very costly and mostly in the 94% CSR plan, so raising their spending raises R0.

### 4b. Coverage composition and premium response (enhanced credits vs current law, millions; household plus offers where marked)

Current default values from session 14 (DeepSeek second round, D19). V2 values from this session's fits. CBO from 60437 (permanent) and S.3385 2028 (temporary).

| | CBO perm | Default perm | V2 b1.05e-3 perm | V2 b1.5e-3 perm | V2 b2.6e-3 perm |
|---|---|---|---|---|---|
| kappa | | 2.45e-4 | 3.42e-4 | 3.60e-4 | 3.68e-4 |
| Employer | -3.5 | -3.50 | -3.51 | -3.50 | -3.50 |
| Insured | +3.4 | +3.41 | +2.40 | +2.69 | +3.06 |
| Marketplace | +6.9 | +6.60 | +5.61 | +5.73 | +5.84 |
| Medicaid/CHIP | +0.5 | +0.50 | +0.48 | +0.50 | +0.51 |
| Outside | -0.5 | -0.19 | -0.18 | -0.04 | +0.22 |
| Benchmark premium | -7.6% (61734) | -4.87% | -9.01% | -10.35% | -12.41% |
| R0 | 1.03 | 1.035 | 1.036 | 1.040 | 1.043 |

| | CBO temp | Default temp | V2 b1.05e-3 temp | V2 b1.5e-3 temp | V2 b2.6e-3 temp |
|---|---|---|---|---|---|
| kappa | | 9.75e-5 | 1.43e-4 | 1.405e-4 | 1.117e-4 |
| Employer | -2.1 | -2.10 | -2.10 | -2.10 | -2.10 |
| Insured | +4.0 | +4.04 | +3.13 | +3.43 | +3.84 |
| Marketplace | +6.2 | +5.96 | +5.05 | +5.20 | +5.32 |
| Medicaid/CHIP | +0.4 | +0.41 | +0.39 | +0.40 | +0.41 |
| Outside | -0.5 | -0.23 | -0.22 | -0.07 | +0.22 |
| Benchmark premium | -9.0% | -5.57% | -9.51% | -10.91% | -13.06% |

Beta in the V2 columns is 1.05e-3, 1.5e-3, 2.6e-3 (theta 0.024 throughout; the R0 row drifts to 1.043 as beta rises, so theta would need about 0.0215 at 2.6e-3, not refit). The beta 2.6e-3 column is the closest to CBO on insured and the one validated (section 4d). It is a partial refit: beta was bracketed at three values, not solved, and theta was not re-solved for R0 1.035 at each beta (R0 1.036 / 1.040 / 1.043). Beta 1.05e-3 (the current value) now under-delivers the insured response by 1.0M; higher beta fixes insured but pushes premiums further past CBO and turns outside-marketplace positive. FLAGGED: CBO's insured, employer, Medicaid and benchmark cannot all be hit at once here.

V1 (eps 0.2, ESI reference), single household-only point at beta 1.05e-3, theta .030, scale 1 (`fit_joint_point_20261126_201931.csv`): R0 1.243, benchmark -9.17%, marketplace +4.82M, insured +4.38M static / +3.79M with the premium loop, CSR load on silver 0.70. Current-default household-only (`s15_t6_credit_check_*default.csv`, model row): benchmark -6.04%, marketplace +5.55M, insured +4.45M. Not refit further, because R0 1.243 is outside anything theta can fix.

### 4c. Does generosity-dependent spending change adverse selection and the premium response? Yes, a lot.

- Household-only benchmark response: -6.0% (current default) to -9.2% (V1) to -9.9% (V2, beta 1.05e-3). R0 is not the driver of the difference, because V1 (R0 1.243) and V2 (R0 1.036) both show a -9% to -10% response.
- Mechanism (V2, beta 2.6e-3, `validate.R` log): the standard-tier index rate falls only 4.75% (permanent) / 5.59% (temporary); the rest of the benchmark decline comes from the silver CSR load falling from 0.917 to 0.763. Induced spending in 87/94 CSR plans makes the CSR load a large share of silver claims; enhanced credits dilute it with new enrollees. I did not run a decomposition that holds the CSR m at 1 (not done; recommended).
- So the premium gap closes through the CSR channel, not through stronger adverse selection by tier. That channel is sensitive to the CSR enrollment shares the model already struggles with (silver is 73% S94 in the base year) and I would not take it as validation.

### 4d. validate.R (held out) at V2, beta 2.6e-3, theta 0.024; `s15_t6_validate_perm.log`, `s15_t6_validate_temp.log`

Temporary offers (kappa 1.117e-4) vs S.3385 2028, millions: insured +3.84 (CBO +4.0), marketplace +5.32 (+6.2), Medicaid +0.41 (+0.4), outside +0.22 (-0.5), employer -2.10 (-2.1), benchmark -13.06% (-9.0%), R0 1.043. Permanent offers (kappa 3.676e-4), vs the same S.3385 column for reference: insured +3.06, marketplace +5.84, Medicaid +0.51, outside +0.22, employer -3.50, benchmark -12.41%. (Compare the permanent run with 60437 in 4b, not with S.3385.) OEP income/age pattern correlation with CMS 2025 to 2026: 0.54 (perm), 0.62 (temp) vs 0.35 (my recomputation of the current-default perm validation CSV; session 14 quotes 0.41 for the base-year pattern, a different calculation). The OEP pattern is a first-year comparison; treat as indicative.

### 4e. Credit outlays (`analysis/t6_credit_check.R`; annual, $B, base-year 2026 dollars, singles plus families' own marketplace choices, model pool, not CBO's population)

| Scenario (enhanced credits, offers on) | Current default | V2 b2.6e-3 |
|---|---|---|
| Base-year outlay, current law | 89.1 | 88.8 |
| Static (premiums fixed) change | +46.2 | +53.9 |
| Model's own solved premiums, change | +37.0 | +23.9 |
| Premiums forced to CBO -7.6% | +32.6 | +31.4 |
| Premiums forced to CBO -9.0% | +30.4 | +29.2 |

Household-only rows are in the CSVs. At the model's own solved premium path the generosity configuration lowers the credit increase by $13B a year because the benchmark falls 12.4% instead of 4.9%; at forced CBO premiums both configurations give nearly the same outlay (within $1.5B), so the outlay difference is the premium response. CBO's dollar figures are task 2's, not compared here; the base outlay is not CBO's.

## 5. Decisions made (for "DECIDED (AI, delegated)") and flags

1. **Form**: constant elasticity in the enrollee cost share (1 - AV), eps 0.2 (RAND), alternative `av` form. Reason: RAND measures elasticity w.r.t. price, and 1 - AV is the average price. CHANGES EMPIRICAL MEANING when ON (insurer claims by tier).
2. **Reference AV** = the ESI design's AV on our population (0.819 at scale 1). Judgment, flagged. A tuned 0.90 was used only for the calibrated V2.
3. **Scope**: claims only by default (envelope argument); utility OOP at reference spending. `both` is built, not run.
4. **Uninsured/Medicaid spending left unscaled** (uninsured rule already MEPS-fitted; theta absorbs the debt term). Flagged double-count risk handled by not applying m.
5. **V2 = calibrated variant** (eps 0.3, AV_ref 0.90, theta 0.024): chosen only because it restores R0 to about 1.04 at spend_scale 1. It is a new stand-in, not a literature value. FLAGGED. theta moved from 0.030 to 0.024 for R0 1.036.
6. **beta 2.6e-3** for the validation: closest to CBO insured among three bracketed betas; not solved, and it is 2.5 times the current default. Flagged.
7. **Did not flip** `spend_scale` or turn the switch on by default. Not done: full simultaneous refit, scope `both`, a CSR-m=1 decomposition, projection years.

## 6. Verification

- `check_defaults_identity.R new` against a `git archive HEAD choice_model/R` copy taken before my edits: IDENTICAL (first run, 317 s, before `gen_form` and `HISIM_SPEND_SCALE` were added). The final re-run is in `s15_t6_identity_final.log`, `s15_t6_test_core_final.log`, `s15_t6_test_generosity.log` (see end of this file for the result).
- `choice_model/tests/test_generosity.R`: 19 unit tests (m formula, reference m = 1, eps 0, explicit AV_ref, both-scope, claims closed form, uninsured/Medicaid unchanged, families), all pass.
- `test_core.R`: All tests passed (first run, after generosity edits).
- Another agent had edited `00_params.R` (family glitch switch, `07_family_data.R`) while I worked; my identity checks therefore ran with their hunk present. Their change is theirs to verify.

## 7. Files

Changed (small, additive, switch OFF by default):
- `choice_model/R/00_params.R`: `generosity`, `gen_eps`, `gen_av_ref`, `gen_scope`, `gen_form`, `gen_eta`; `HISIM_SPEND_SCALE` env override of `spend_scale` (default value unchanged); stopifnot on the new enums.
- `choice_model/R/01_plan_design.R`: `cm_generosity_m()`.
- `choice_model/R/03_singles_data.R`: `build_plan_designs()` calls it when ON.
- `choice_model/R/04_utility.R`: `cm_oop_moments` (`gen_claims`, OOP multiplier).
- `choice_model/R/08_family_utility.R`: `fm_oop_moments` OOP multiplier.
- `choice_model/R/10_premium_loop.R`: `cm_claims`, `fm_plan_claims`.

New: `choice_model/tests/test_generosity.R`; `choice_model/analysis/t6_av_profile.R`, `t6_r0_grid.R`, `t6_credit_check.R`; outputs `choice_model/output/s15_t6_*` and the tagged `fit_joint_*s15_t6*`, `fit_offers_*s15_t6*` files; `validation_cbo2028_/validation_oep_20261126_2150*, 2155*`.

## 8. Commands to switch to the generosity configuration (nothing below is a default)

V2 (calibrated; theta and kappa from this session; beta 2.6e-3):

```
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
export HISIM_GENEROSITY=1 HISIM_GEN_EPS=0.3 HISIM_GEN_AVREF=0.90 HISIM_SPEND_SCALE=1
HISIM_OFFERS=1    HISIM_OFFER_KAPPA=3.676e-4 Rscript choice_model/validation/validate.R 2.6e-3 0.024 1
HISIM_OFFERS=temp HISIM_OFFER_KAPPA=1.117e-4 Rscript choice_model/validation/validate.R 2.6e-3 0.024 1
```

Literature defaults (V1) only need `HISIM_GENEROSITY=1 HISIM_SPEND_SCALE=1` (R0 1.243; do not use for fits without a different calibration of R0). Other fits: `HISIM_FIT_BETA=... HISIM_FIT_THETA=... fit_offers.R fit ...` and `fit_joint.R pairs ...` with the same env.

## 9. Still open

- R0 anchor: a reference AV of 0.90 is the price of getting back to R0 1.035 at spend_scale 1. Either keep `spend_scale` 0.889 (generosity-ON gives similar R0 only if AV_ref about 0.85, not run) or accept a different stand-in. Run `HISIM_GENEROSITY=1` at default spend_scale (0.889) as a variant: not done.
- Silver is 73% S94 in the base year; the CSR share and the CSR cost drive both R0 and the premium response. Worth checking against CMS CSR enrollment before trusting the premium result.
- Joint refit to all CBO targets incomplete: insured 3.06M (perm) vs 3.4M; outside +0.22M vs -0.5M; premiums overshoot.
- Decomposition of the premium response with CSR m = 1; scope `both`; projection years; the 2021 form with generosity; no check of `HISIM_GENEROSITY` under `HISIM_DEFAULTS=p2`.

## 10. Final verification result (22:1x-22:24, after the last code edit)

`check_defaults_identity.R new` against the pre-edit `git archive HEAD` copy: IDENTICAL (dR 0, dP 0 at current law and enhanced, factors 1 and 0.95). `test_core.R`: "All tests passed." `test_generosity.R`: "All generosity tests passed." (logs: `s15_t6_identity_final.log`, `s15_t6_test_core_final.log`, `s15_t6_test_generosity.log`). The run-time column in section 3 for the first four rows is approximate (reconstructed from file stamps, not logged).
