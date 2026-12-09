# Income composition under uninsured payment and employer offer sensitivities

Exploratory static 2026 diagnostics, December 8, 2026. PROMPT v0.1.10 (`d72`) with opt-in sensitivities. The A1 arm uses the June 2024 vintage schedule and premium approximation, 2026 v4 microdata and the committed A1 behavioral parameters. The comparator is the registered ten-year reading of CBO 60437. Each arm recalibrates household choice shifters to baseline enrollment. No behavioral parameter is refit to the entrant comparison.

## Uninsured payment share

Percent of scaled medical spending paid before the cap. The wealth specification caps payment per uninsured member at 1.042153 times nonnegative HIU income plus nonnegative HIU liquid assets. The separate debt penalty still enters effective cost. The share override is keyed to annual HIU FPL strictly above 400. Entrants are reported by projected HIU FPL, including exactly 400 in the upper band.

| Annual FPL (%) | Default d72 | A1 | A1 with wealth | 35% arm | 45% arm |
|---:|---:|---:|---:|---:|---:|
| 100 | 5.24 | 5.89 | 7.25 | 7.25 | 7.25 |
| 200 | 5.76 | 6.47 | 7.64 | 7.64 | 7.64 |
| 300 | 6.28 | 7.06 | 8.03 | 8.03 | 8.03 |
| 400 | 6.81 | 7.65 | 8.43 | 8.43 | 8.43 |
| 500 | 7.33 | 8.24 | 8.82 | 35 | 45 |
| 600 | 7.85 | 8.83 | 9.21 | 35 | 45 |
| 750 | 8.64 | 9.71 | 9.80 | 35 | 45 |

| Permanent extension minus current law | Entrants below 400% (M) | Entrants at 400%+ (M) | Net insured (M) | Net ESI (M) | Base claims / premium |
|---|---:|---:|---:|---:|---:|
| A1 | 4.094 | 2.203 | +3.398 | −3.502 | 1.0350 |
| Wealth only | 4.091 | 2.221 | +3.356 | −3.541 | 1.0353 |
| Wealth and 35% | 3.932 | 2.695 | +2.840 | −4.426 | 1.0954 |
| Wealth and 45% | 3.933 | 2.675 | +2.612 | −4.567 | 1.0958 |

Relative to A1, the 35% arm closes 39% of the 400%+ shortfall and 23% of the below-400% excess. The 45% arm closes 37% and 23%. Against wealth alone, the 35% arm adds 0.474M upper-band entrants and removes 0.159M lower-band entrants. Within the upper band it reduces the net insured gain from 0.678M to 0.543M and increases net ESI losses from 1.393M to 1.940M. The payment-share assumptions move entrant composition closer to CBO while moving both fitted coverage totals and the baseline risk-pool ratio away from their targets. These are stress values. The existing MEPS fit targets cash payment moments among full-year uninsured adults using modeled typical-plan spending.

## Where employer losses occur

A1 loses 2.120M ESI enrollees below 400% of projected FPL and 1.382M at 400%+. Grouping by annual FPL gives 2.002M and 1.500M. Both cuts sum to 3.502M people, including dependents, under ESI-priority coverage accounting. The offer-holder count is smaller, 2.419M workers. Below 400% projected FPL, 0.452M lost offers are held by workers earning under $30,000, 0.608M by workers earning $30,000 to under $70,000, and 0.118M by workers earning at least $70,000. The corresponding upper-band counts are 0.158M, 0.265M and 0.817M.

| Positive HIU marketplace gains, millions of people | Below 400% | 400%+ |
|---|---:|---:|
| Hold employer offers fixed, solve for premiums | 3.548 | 1.737 |
| Hold employer offers fixed at full-response premiums | 3.537 | 1.686 |
| Add drops by workers earning under $30,000 at those premiums | +0.147 | +0.076 |
| Add drops by other workers at those premiums | +0.410 | +0.441 |
| Full employer response | 4.094 | 2.203 |

The two wage contributions average the two possible orderings of the wage groups to allocate interactions in two-offer households and in the positive-gain measure. The wage bands refer to the offer holder's earnings. PROMPT uses synthetic firm cells. Whole-firm mean wages are unobserved. With premiums re-solved in both comparisons, the incremental employer response is 0.546M lower-band and 0.466M upper-band entrants. Of the full lower-band entrant gain, 1.012M is in HIUs labeled uninsured in the observed base. That classification overlaps the employer decomposition. Marginal probabilities do not identify person-level prior-to-new coverage flows.

## Reproduction

From the repository root, run one R process at a time.

```sh
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/structural_income_diagnostics.R A1 wealth k35 k45 tangent tangent_d72
```

The runner writes detailed tables to `choice_model/output/structural_income/`. It checks net ESI, uninsured and marketplace counts against policy accounting, positive marketplace gains against the vintage accounting function, and A1 against the committed vintage result. Changes in this memo are for the modeled singles and family population, weighted to people, in a static annual comparison. The original vintage and remaining microdata limitations apply. [Registered vintage result](vintage60437_static_results.md)
