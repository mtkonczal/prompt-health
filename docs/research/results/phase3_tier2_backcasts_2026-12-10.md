# Phase 3 Tier 2 backcast results

**All three graded Tier 2 magnitudes failed.** The model's individual-market decline is about 5 pp steeper than the registered band, its Marketplace decline above 400% FPL is about 4 pp smaller, and its silver-loading response at 250–400% FPL is about 3.7 times the transported upper edge. Backcast 3 is deferred under D80 and Backcast 4 is ungraded. Nothing was refit. Grading follows the D80 bands as registered, and no parameter changed after the lock. [Decisions](../preregistrations/tier2_backcasts_decisions.md) · [Expectations](../preregistrations/tier2_backcasts_expectations.md)

## Run record

| Item | Value |
|---|---|
| Script | `choice_model/validation_v2/02_backcast_real_world.R` |
| Config | `choice_model/config/v02_literature.R`, SHA-256 `9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079` (matches the committed digest) |
| Commit | `61e9391` (preregistrations `5e38760`, lock `ccbdbc5`) |
| Output | `choice_model/output/phase3-tier2-backcasts-20261210/` and `.log` (gitignored) |
| Wall time | 444.5 s |
| Copies | [Backcast 1](../../../results/validation_v2/tier2_backcast_1.csv) · [Backcast 2](../../../results/validation_v2/tier2_backcast_2.csv) · [Scorecard](../../../results/validation_v2/tier2_real_world_scorecard.csv), byte-identical to the run output |

## Graded results

| Metric | Model | Registered band | Reference | Result |
|---|---:|---:|---:|---|
| B1 individual market (MKT + OFF), % | −26.9 (18.25M to 13.35M) | [−22, −10] | KFF June −18 | **Fail**, 4.9 pp below the lower edge |
| B1 Marketplace above 400% projected FPL, % | −31.1 | [−55, −35] | Families USA OEP −34.7 | **Fail**, 3.9 pp above the upper edge |
| B2 250–400% FPL Marketplace, % | +52.3 | [8, 14] | Drake et al. transported | **Fail**, 3.7 times the upper edge |
| B2 gross silver premium, % | +10.6 | 11.4 ± 3 pp | memo mechanical value | In range (mechanical check only) |
| B2 metal sign checks | Silver −14.2 pp, Gold +27.9 pp, Bronze −13.7 pp | Silver −, Gold +, Bronze + | | 2 of 3 match; Bronze **misses** |
| B3 ARPA | | | | Deferred by D80 |
| B4 unwinding destinations | see below | none | KFF approximate points | Ungraded, pending KFF conditional intervals |

The Families USA OEP figure is 3.6 pp from the model's above-400% result. The registered band was centered on effectuation expectations, not on that figure. The 250–300% and 300–400% sub-bins are +52.1% and +52.6%.

## Diagnostics (not graded)

| Diagnostic | Model | Comparison |
|---|---:|---|
| B1 Marketplace only (MKT), % | −28.5 (16.87M to 12.06M) | KFF February matched −11.9 (21.8M to 19.2M) |
| B1 individual market above 400%, % | −26.9 | |
| B1 HealthCare.gov / SBM Marketplace, % | −25.7 / −33.5 | |
| B1 metal shares, pp (confounded) | Bronze +10.6, Silver −7.2, Gold −3.4; CSR share −9.1 | |
| B2 direct CSR funding vs loaded arm, % | Gross silver −19.5, Marketplace −19.1 | |
| B2 Gold share, % | 17.9 to 45.8 | |

**Baseline level.** The 2025 enhanced-arm baseline is 16.87M Marketplace and 18.25M MKT + OFF. The base file labels 21.624M under-65 people as Marketplace against a 21.710M CMS level target, which is February 2025 effectuated enrollment times the under-65 share (`base_file/R/11_marketplace_adjust.R:185-189`; `phase2_structural_verification.md`). A read-only tabulation of the input file with the held-constant rules (`R/03_singles_data.R:115`, `R/07_family_data.R:18`) puts 0.82M of that 21.624M in people the model holds constant and excludes from its choice counts, leaving 20.80M. The baseline is 3.93M below that. The run applies no level alignment (`base_align_mkt_u65 = NA`, script line 39). Neither the code nor the output explains the gap, and it was not investigated.

**Unwinding.** The cohort is adults 19–64 with Medicaid whose eligibility is removed in all expansion states (`p3_switch_a`). Those not remaining on Medicaid total 9.82M.

| Destination, % | Model | KFF approximate point |
|---|---:|---:|
| Uninsured | 69.9 | 43.4 |
| Employer | 4.1 | 30.2 |
| Marketplace | 24.0 | 15.1 |
| Off-exchange | 2.0 | none |

| FPL bin (CPS annual income) | Millions | Share of cohort, % | Uninsured, % | Marketplace, % |
|---|---:|---:|---:|---:|
| Below 100 | 6.14 | 62.5 | 94.3 | 1.1 |
| 100 to below 138 | 2.80 | 28.5 | 22.8 | 67.3 |
| 138 to below 200 | 0.40 | 4.1 | 18.6 | 71.2 |
| 200 and above | 0.48 | 4.9 | 75.3 | 24.5 |

The first three bins in the scorecard sum to 3.68M. The fourth, below 100%, holds the other 6.14M and supplies 5.79M of the 6.87M uninsured. Premium credit eligibility in the code requires projected FPL of at least 100% unless the person reports subsidized coverage (`R/03_singles_data.R:100`, `R/07_family_data.R:184`). Outside the below-100% bin the model shares are 29.2% uninsured, 6.2% employer, 62.1% Marketplace and 2.5% off-exchange (arithmetic on the scorecard rows, not a registered comparison). The bins use annual CPS income and the credit rule uses projected income, so the match is not exact. KFF's cohort composition by income is not in this scorecard.

## Exit gate from the memo

The memo's gate is on line 11 of `rebaselining/prompt-rebaseline-03-calibration-and-backcasts.md`.

| Memo item | Status |
|---|---|
| Tier 1 elasticities inside peer-reviewed bands | Met under the D82a amended gate, 6 of 6 |
| Above-400% cliff drop within ±25% | **Ambiguous.** Read as ±25% relative of the −34.7% reference, the band is about [−43.4%, −26.0%] and −31.1% is inside. Read as ±25 pp, it is [−59.7%, −9.7%] and also inside. Under D80's registered [−55%, −35%] it fails. D80 governs grading (D28). |
| Silver to Bronze migration within ±4 pp | Ungraded. D80 classed metal shares as confounded diagnostics and registered no reference value. Model shifts are Bronze +10.6 pp (B1) and −13.7 pp (B2). |
| Silver loading +11.4% within ±3 pp | Met, +10.6% (mechanical) |
| Zero refitting to Tier 2 or CBO | Met. No parameter changed after the lock. |

## Interpretation

The model is too responsive overall and not responsive enough above 400% FPL. Relative to the observed record, its losses sit below the cliff. The Marketplace-only decline (−28.5%) is more than twice the KFF matched February change (−11.9%), though the universes differ in age and timing. In Backcast 2 the cohort moves heavily into Gold once Gold falls below the loaded benchmark. That is an observation of the output and is not attributed to any parameter. The Bronze sign miss and the 250–400% magnitude miss are in the same experiment. In Backcast 4 the model's destination mix differs from the KFF points, and 62.5% of its cohort sits below 100% FPL.

## Not inferred

- Which parameter, structural assumption, or data input produces any miss.
- Whether the 3.93M baseline gap contributes to the Backcast 1 or 2 results.
- Whether the Backcast 4 divergence reflects the model or the different cohort definitions.
- Whether the Drake et al. band transports to a 2026 vintage. The registered band carries that caveat.
- Any grade for the metal shares, the HealthCare.gov and SBM splits, or Backcast 4.
- Anything about the 2027 prospective forecasts, which were frozen in `c3ff448` before these runs.

## Owner decision needed

The D80 graded magnitudes failed 3 of 3, while the memo's literal exit-gate items are met, ambiguous, or unscoreable. Phase 3 cannot be declared closed without a ruling. The options are:

1. Close Phase 3 on the memo gate and carry the Tier 2 misses into Phase 4 uncertainty reporting.
2. Treat the misses as a blocking finding and require a new, separately preregistered structural revision, which would reopen the lock.

The ruling also needs a reading of the memo's "within ±25%" cliff criterion.

## Addendum 1 results (December 11, 2026)

Preregistered in `50e0f88` (decisions and expectations addenda) before the code change and reruns. Config SHA-256 `9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079` is unchanged, and no parameter value changed.

**What changed.** (1) Projected years: `proj_inputs` scales `ra_bench21` and `ra_s_min` by the year-t benchmark factor, and `build_scenario_state` restores the base benchmark columns when the modifier leaves the benchmark inputs unchanged. (2) The 2025 backcast uses the 2024 HHS poverty guideline (`pov_guideline_year = 2024`) in both arms, with a load-time check of the file's implied size-1 poverty line. Code commit `8a08b0e`.

**Gates.** `run_gates.sh` on the corrected code: 38 of 38 steps exit 0, no failures (`choice_model/output/gates-addendum1-20261211`). The new `test_scenario_projected_bench.R` was added to the runner after that run; it passed standalone on the same code. Load-time check, implied size-1 line against table: 2026 file 15,681 against 15,650 (+0.20%, passes under 2025); 2025 file 15,087 against 15,060 (+0.18%, passes under 2024); 2025 file under 2025 fails (-3.60%); 2026 file under 2024 fails (+4.12%).

**Default 2026 output.** The 2026 base-year path is unchanged. The new default guideline year 2025 reproduces the old poverty lines exactly (checked with `identical()` on sizes 1 to 14 in the 48 states, AK and HI, with and without a scale factor). Backcasts 2 and 4 (2026 base) match the original to the last digit in all 29 rows. The national 2027 forecasts match to all 15 printed digits.

### Backcasts 1, 2 and 4: original against corrected

Values are percent change, or percentage points for the Bronze, Silver, Gold and CSR share rows. No status flipped.

| Case | Metric | Value, original | Value, corrected | Status, original | Status, corrected |
|---|---|---|---|---|---|
| 1_expiration | individual_market | -26.86 | -26.48 | fail | fail |
| 1_expiration | marketplace | -28.53 | -28.14 | diagnostic | diagnostic |
| 1_expiration | marketplace_gt400 | -31.12 | -31.42 | fail | fail |
| 1_expiration | individual_market_gt400 | -26.85 | -27.03 | diagnostic | diagnostic |
| 1_expiration | bronze | 10.61 | 10.52 | diagnostic | diagnostic |
| 1_expiration | silver | -7.22 | -7.12 | diagnostic | diagnostic |
| 1_expiration | gold | -3.39 | -3.40 | diagnostic | diagnostic |
| 1_expiration | csr | -9.07 | -8.89 | diagnostic | diagnostic |
| 1_expiration | marketplace_HC.gov | -25.72 | -25.35 | diagnostic | diagnostic |
| 1_expiration | marketplace_gt400_HC.gov | -28.37 | -28.53 | diagnostic | diagnostic |
| 1_expiration | individual_market_HC.gov | -24.37 | -24.02 | diagnostic | diagnostic |
| 1_expiration | marketplace_SBM | -33.51 | -33.06 | diagnostic | diagnostic |
| 1_expiration | marketplace_gt400_SBM | -34.13 | -34.57 | diagnostic | diagnostic |
| 1_expiration | individual_market_SBM | -31.21 | -30.76 | diagnostic | diagnostic |
| 2_silver_loading | gross_silver_premium | 10.64 | 10.64 | mechanical_in_range | mechanical_in_range |
| 2_silver_loading | bronze | -13.72 | -13.72 | direction_misses | direction_misses |
| 2_silver_loading | silver | -14.15 | -14.15 | direction_matches | direction_matches |
| 2_silver_loading | gold | 27.87 | 27.87 | direction_matches | direction_matches |
| 2_silver_loading | reverse_gross_silver_premium | -19.46 | -19.46 | diagnostic | diagnostic |
| 2_silver_loading | reverse_marketplace | -19.08 | -19.08 | diagnostic | diagnostic |
| 2_silver_loading | marketplace_250_300 | 52.09 | 52.09 | diagnostic | diagnostic |
| 2_silver_loading | marketplace_300_400 | 52.56 | 52.56 | diagnostic | diagnostic |
| 2_silver_loading | marketplace_250_400 | 52.35 | 52.35 | fail | fail |
| 4_unwinding | UN_all | 69.92 | 69.92 | ungraded_pending_KFF_conditional_CI | ungraded_pending_KFF_conditional_CI |
| 4_unwinding | ESI_all | 4.10 | 4.10 | ungraded_pending_KFF_conditional_CI | ungraded_pending_KFF_conditional_CI |
| 4_unwinding | MKT_all | 24.01 | 24.01 | ungraded_pending_KFF_conditional_CI | ungraded_pending_KFF_conditional_CI |
| 4_unwinding | OFF_all | 1.98 | 1.98 | diagnostic | diagnostic |

Backcast 1 baselines (millions): individual market 18.247 original, 18.247 corrected (18.24691 and 18.24687); Marketplace 16.872 original, 16.872 corrected (16.87204 and 16.87175). The remaining Backcast 4 rows (by baseline FPL band) are identical to three decimals in both runs, with the same statuses. Backcast 3 remains `DEFERRED_BY_D80`. The three graded Tier 2 magnitudes (individual market, Marketplace above 400% FPL, Marketplace at 250 to 400% FPL) remain `fail`.

### D81 forecast: original against corrected

Original `results/validation_v2/prospective_2027_forecasts.csv` (superseded) and corrected `results/validation_v2/prospective_2027_forecasts_addendum1.csv` (graded record).

| Metric | Original | Corrected |
|---|---|---|
| US Marketplace 2027 (M) | 14.5317 | 14.5317 |
| US individual market, MKT + OFF, 2027 (M) | 17.7255 | 17.7255 |
| US Marketplace 2026 level (M) | not recorded | 15.2180 |
| US individual market, MKT + OFF, 2026 level (M) | not recorded | 18.4875 |
| IA work-requirement change (M, % of applicable-adult baseline) | -0.05603, -40.19% | -0.05603, -40.19% |
| MT | -0.01656, -35.11% | -0.01655, -35.11% |
| NE | -0.01533, -34.06% | -0.01533, -34.06% |

State rows at more digits: IA -0.0560343 to -0.0560310 (-40.1900% to -40.1876%), MT -0.0165558 to -0.0165529 (-35.1130% to -35.1069%), NE -0.0153342 to -0.0153342 (-34.0602% to -34.0601%). The baselines are unchanged. The model's 2026 levels are in the same universe as the 2027 forecasts (modeled plus held-constant people under 65, unaligned 2026 base calibration), so the model's same-month direction is -0.69M for Marketplace and -0.76M for the individual market.

### Runtimes

`predict_2027.R`: 97 s. `02_backcast_real_world.R`: 148 s. Gates: 35 min 29 s wall time.

### Disclosed, not fixed

The observed-OFF relabel hardcodes `current_law_2026` and moves zero people in the 2025 file, because no observed-OFF singles there are lawfully present.

- **State-median benchmarks in 2025 (verified from code).** The 2025 file has no rating-area columns, so the 2025 backcast does not use the rating-area benchmarks of the 2026 base. `person_benchmark` uses `ra_bench21` only if the column exists (`R/03_singles_data.R:52`) and otherwise keeps the state weighted median of `pe_slcsp_tu` over the age curve (`R/03_singles_data.R:44-47`), with each single filer's own `pe_slcsp_tu` where positive (`:49-50`). The family path has the same guard (`R/07_family_data.R:67`). `base_file/build_2025_v6.R` adds no `ra_*` or `RatingAreaId` column, and `choice_model/data_build/assign_rating_areas.R` reads only PY2026 inputs and defaults to the 2026 file. The 2025 RDS was not opened for this note, so the absence of the columns is inferred from the build code.
- **Unwinding denominator and destinations (verified from code).** Held-constant people are split out before choice sets are built (`R/03_singles_data.R:121-122`, `R/07_family_data.R:34-35`). `destinations()` keeps only modeled singles and family members (`02_backcast_real_world.R:210-211`) and inner-merges them to the target (`:220`), so a target adult who is held constant is dropped. The 9.82M denominator (`:239`) and every destination share therefore cover modeled adults only. The script does not count the dropped adults, so their size is not reported anywhere.
- **Backcast 1 held-constant enrollees (arithmetic verified; the 0.82M is reported in review, not independently verified).** The 0.82M figure appears only in the Baseline level paragraph above. It comes from a read-only tabulation with no committed script or output, and it was not reproduced for this note. Taking it as given, and as unchanged in both arms, the arithmetic is: corrected run, 18.2469M to 13.4154M (`results/validation_v2/tier2_backcast_1_addendum1.csv`) gives −26.48% as reported and −25.34% with 0.82M added to both. The original run (`tier2_backcast_1.csv`, 18.2469M to 13.3453M) gives −26.86% and −25.71%. So the "about −25.7%" figure matches the original run, not the corrected −26.48%. The 0.82M counts Marketplace-labeled people, not off-exchange, so the adjustment is approximate for MKT + OFF. Both adjusted values are still below the lower edge of [−22, −10], by 3.3 pp (corrected) and 3.7 pp (original).
- **Observed-OFF relabel (hardcoding verified; the zero-mover count is reported in review, not independently verified).** `R/03_singles_data.R:166` sets `cl` from `applicable_pct_schedules()$current_law_2026` and `:169` relabels observed-OFF singles to MKT. It runs whenever `prm$off_dominance` is true. The zero-mover claim for the 2025 file was not recomputed (no R run).

None of these items changes a graded status as recorded. Items 2 and 4 touch only ungraded or zero-effect paths. For item 3 the three graded Tier 2 magnitudes stay `fail` under both adjusted values. Item 1 is a disclosed input limitation whose effect on the 2025 magnitudes was not tested, so this memo cannot say how far rating-area benchmarks would move them.
