# v0.3.15 Stage 1: projection fixes and the 2027 companion forecast

December 22, 2026. Branch `v0315-stage1-projection`. Source of the bug reports: `swarm_review/swarm_results.md`. Each one was checked against the code before it was fixed.

No config, behavioral parameter or calibration changed. Locked v0.3.10 scores come from `score_policy()`, and they should not move: it already replaced the wrong offer states itself, and rebuilt benchmarks are identical in 2026. The locked scorecard was not rerun. The evidence is the 2026 match below and the slow tests.

## What was wrong

| Bug | Fix | Swarm item |
|---|---|---|
| `proj_build()` set the year-t poverty guideline on a local copy. Every later caller used the 2026 guideline: too high relative to incomes by 1% in 2027, 5% in 2030 and 16% in 2036. | `proj_inputs()` sets `pov_scale`; `proj_build()` checks it. | 1A.1 |
| `eo_scenario()` returned the offer states from before new offers were added, next to drop rates that include them. Credit costs and the `--fixprem` rows mixed the two. | It returns the states its solution used. | 1A.2 |
| `eo_gain_universe()` re-estimated state benchmark medians on year-t weights. | It keeps the benchmarks of the state it was given. | 1A.4 |
| `--ledger` paired one spouse's marginal tax rate with the other's wages when only the second spouse gained an offer. | Rates and wages come from the same population. | 1B.1 |
| `--ledger` left the public option's backstop and start-up outlay out of net federal cost. | Backstop every year, start-up outlay in the first year only. | 1B.2 |
| `--ledger` grew ESI premiums in nominal dollars but held wages and the OASDI cap at 2026 levels. Section 1332 awards grew with income. | Wages and the cap grow with CBO per capita income; 1332 awards grow with premiums. | 1B.9 |
| A misspelled scenario name ran the baseline only and exited cleanly. | The run stops, as it does for a year outside 2026-2036. | 1A.22, in part |

Growing the OASDI cap with per capita income is an assumption. The law indexes it to average wages. CBO's projected taxable maximum should replace it. The public option's start-up outlay is read as 2026-income dollars and grown the same way; it is zero by default. The other guards listed under 1A.22 (duplicate warnings, one-row inputs, contiguous years, offer-vector lengths) were not added.

## Before and after

Permanent enhanced credits with the employer response, `drift` mode, v0.3.10 literature config. Both columns use the same scratch solver (joint Newton-type solve, offer tolerance 1e-4), so only the fixes differ. That solver is not in the repo yet.

| | 2026 before | 2026 after | Locked scorecard | 2030 before | 2030 after |
|---|---:|---:|---:|---:|---:|
| Insured (M) | 3.1368 | 3.1368 | 3.1368 | 3.4229 | 3.4724 |
| Marketplace (M) | 6.6344 | 6.6344 | 6.6344 | 7.1343 | 7.2029 |
| Employer (M) | -3.5359 | -3.5359 | -3.5359 | -3.6916 | -3.7095 |
| Benchmark premium (%) | -3.3460 | -3.3460 | -3.3460 | -4.3770 | -4.3975 |
| Net federal cost ($B, nominal) | 41.2450 | 41.2395 | 41.2395 | 49.8618 | 49.9914 |

The projection now reproduces the scorecard in 2026. Baseline rows did not change in either year. The effects are small through 2030; later years, where the poverty-line error is larger, were not compared.

These are steady states for each year. They are not a ten-year score: the projection still has no employer persistence, enrollment inertia or Medicare buy-in.

## 2027 forecast

The graded 2027 forecast stays the v0.2 file frozen on December 11 (`results/forecasts_2027/prospective_2027_forecasts_addendum1.csv`). `prospective_2027_v0310_ungraded.csv` is an ungraded companion from the same script and definitions, run without looking up any 2027 enrollment figures. It has the Marketplace at 14.71M in 2027, from 15.42M in 2026.

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/predict_2027.R --config=choice_model/config/v0310_literature.R results/evidence/validation_v2/prospective_2027_v0310_ungraded.csv
```

Without `--config` the script uses the v0.2 config and gives a different number. The file matches the v0.3 companion to about nine digits. The versions since then changed employer offers and numerics, and this forecast uses neither, so it is not separate evidence for v0.3.10.

## Tests

Two tests are new. `test_projection_seams.R` (fast suite, no data) failed nine checks on the old code; checks for the spouse pairing, the arguments `run_projection.R` passes and the year guard were added after review. `test_projection_seams_full.R` (slow suite) checks benchmarks and credit incomes on the real 2030 population.

All 19 fast tests pass, and so do all 12 in the slow list, plus `test_scenario_projected_bench`. After the slow tests ran, the only model-code edits were one comment and the year guard in `run_projection.R`. The full MediKids `score_policy()` section is off by default and was not run.

A public option projection for 2028 and 2029 with a forced backstop and a $2B start-up outlay closed: net cost equals the sum of its lines, with the start-up booked in 2028 only. That was the arm without employer offers. No public option projection with offers was run.

`test_po_report.R` fails, on the old code as well. It is outside the slow list and uses default parameters, where `score_policy()` hits a missing value when the public option and the offer response run together. Not fixed.

A second agent reviewed the diff independently and found no blocking defect. Its test and wording gaps are closed here.

## Known problem, not fixed

The ledger and the model grow employer premiums at different rates. The ledger uses JCT's exclusion value per enrollee, which is a tax amount; the model uses the PGM premium path. Relative to income, the ledger's premium is 2% higher in 2027, 5% in 2030 and 8% in 2036. That overstates the revenue from lost employer coverage against the model's own premiums, so it understates net cost. Choosing one path is a modeling decision for the ten-year baseline (Stage 4).

## Left for later stages

Bugs that change 2026 scores wait for Stage 3 and one refit: duplicated family alternatives (1A.6), imputed offers (1A.11), tax-unit contributions and liability (1A.7, 1A.12), cell pooling (1A.5) and the other calibration items. The buy-in credit bug (1A.3) and the P.L. 119-21 draw pools (1A.8) are fixed with those policies in Stage 5.
