# CBO 60437 vintage test, addendum (December 7, 2026): baseline-alignment arm

Dated addendum to `vintage60437_decisions.md` and `vintage60437_expectations.md` (`c4d4b67`). Registered before running. Owner direction (2026-12-07): close D34 as bounded (D34c) and run the reviewer's baseline-alignment dissent as the first step of the path work. Script: `choice_model/analysis/vintage60437_aligned.R`, committed with this file.

## Correction to the original registration

The decisions file and the expectations' dissent note say the static base (16.6M marketplace under 65) is "1.2M above CBO's 2024-vintage steady-state marketplace" (about 15.4M under 65 in 2027-34). That compared a 2026 level with a 2027-34 average. Compared year for year, CBO's June 2024 baseline has **more** marketplace enrollment than its February 2026 baseline, which our base matches: 18.9M against 16.9M in 2026, and a 15.70M against 13.67M average over 2027-34 (all ages). The alignment therefore raises the base, by about 2.0M under 65, rather than lowering it. The A1 result and verdict are unaffected; only the description of the untested dissent was wrong.

## New code (default OFF)

`cm_params(base_align_mkt_u65 = <millions>)`, default `NA`. When set, `calibrate_baseline()` adds one constant (annual dollars) to the marketplace shifter of every singles cell and every family member cell and solves it so that the base-year under-65 marketplace level (modeled plus held-constant, the same count as `run_projection.R`'s `level_MKT`) equals the target. The family shift matrix is rebuilt from the parts, so the offer response keeps the alignment. With `NA` the code does not run; `test_params.R` and the current-scope gates must pass, with `d72` bit-identical, before this arm runs.

## Arm A3

- Inputs as A1 (CBO 2026 schedule, f = 0.915616; `prem_scale` 0.89; `spend_scale` 0.89 / 1.1253; affordability 8.698%).
- Base alignment target = L0 + DELTA. L0 is the unaligned base level at those inputs. DELTA = 0.982 x (mean 2027-34 marketplace, June 2024 extract `references/baselines/2024-06_cbo_60039/`, 15.70M, minus mean 2027-34, `targets/coverage_targets_long.csv` edition 62539, 13.67M) = +1.998M. Using the 2027-34 difference, not the 2026 one (+1.97M), because 2026 is a transition year in both vintages.
- Only the marketplace is aligned. The June 2024 extract has no Medicaid row; uninsured and employer levels are not aligned and are reported.
- Refit as A1 (same tolerances, boxes, budgets, step caps), starting from A1's solution. Guard: the unaligned L0 calibration must reproduce A0's base R0 (1.009408, tolerance 1e-5).
- A3_0: aligned base with `d72` parameters, no refit, reported.
- **Source decomposition (reviewer must-fix).** Base levels under 65 (employer, Medicaid, marketplace, outside-marketplace nongroup, uninsured; singles' and families' marketplace separately) are reported unaligned and aligned, at `d72` parameters and at A3's final parameters (`base_decomposition.csv`). A uniform marketplace shifter is expected to draw mostly from outside-marketplace nongroup, its close substitute, while CBO's June 2024 baseline has more outside-marketplace enrollment (3.9 to 4.3M all ages), not less. **Rule:** if more than half of the +2.0M at A3's final parameters comes out of outside-marketplace nongroup, the arm does not represent CBO's 2024 base; the dissent is reported as untestable with a one-constant alignment, and A3's stop-rule result is reported without a verdict.
- Seen before registration: one exploratory calibration (no scoring) aligned the `d72` base at 2026 inputs to 15.42M; it converged in 3 evaluations (c = +50.4) from an unaligned 15.22M under 65 by this count. That run was a code check and is not part of the results.

## Verdict rule for A3

Same three items and bands as A1 (below-400% entrants 3.40M ± 0.20M; 400%+ share 41% to 61%; 400%+ credit per entrant $2,019 to $3,365 at index 1.212), subject to the decomposition rule above. If A3 passes all three, the A1 fail is attributed to the base *marketplace level*, and D34c goes back to the owner. If A3 fails any item, D34c stands, and only the marketplace-level part of the dissent closes: employer and uninsured levels, and the absorption of the cheaper schedule into the shifters, stay unaligned and untested. A refit failure is reported as "no fit at CBO inputs with an aligned base." No other arm can change this verdict.

## Expectations

Mechanism. A uniform rise in marketplace tastes raises marketplace probabilities roughly in proportion everywhere, so the price response per unit of `beta` rises, and the refit needs less `beta` than A1. Composition is set by who has a large price change, and that does not change, so the 400%+ pattern stays. The larger base marketplace adds incumbents who receive the enhanced credit, which raises the gross credit change.

| Quantity | A1 (known) | A3_0 | A3 |
|---|---:|---:|---:|
| Base marketplace, under 65 (M) | L0 | L0 + 2.0 | L0 + 2.0 |
| Insured (M) | 3.40 | 3.0 (2.8-3.3) | 3.40 fitted |
| beta (x 1e-3) | 1.34 | 0.83 | 1.15 (0.95-1.35) |
| kappa (x 1e-4) | 2.30 | 1.69 | 2.3 (1.9-2.8) |
| Below-400% entrants (M) | 4.09 | 3.5 (3.3-3.8) | 4.0 (3.7-4.3) |
| 400%+ entrants (M) | 2.20 | 2.0 (1.8-2.3) | 2.3 (2.0-2.6) |
| 400%+ share | 35.0% | 36% | 36% (33-40%) |
| 400%+ credit per entrant | $4,204 | $4,400 | $4,200 (3,800-4,600) |
| Gross credit change ($B) | 36.9 | | 39-43 |

Stop-rule prediction for A3: fail on all three items; the dissent does not change the reading.

Surprises: `beta` above A1's (the alignment adds to the needed price response rather than reducing it); A3's 400%+ share at or above 41%; alignment not converging.
