# CBO 61734 path test: decisions (D28)

December 8, 2026. PROMPT v0.1.10 (`d72`). Finish line item 1 (vintage test and scorecard): the 61734 row. Owner direction 2026-12-08: "61734 next." Registered before running, with `vintage61734_expectations.md`. Script: `choice_model/analysis/vintage61734_path_score.R`.

## What is compared

CBO/JCT 61734 (letter of September 18, 2025), policy 1: permanently extend the expanded premium tax credit, enacted September 30, 2025, against a baseline with legislation through August 22, 2025 (so including P.L. 119-21). It prints:

- Table 1, by fiscal year 2026-35 ($M): outlays 24,639; 26,266; 24,098; 26,598; 28,304; 29,869; 31,999; 33,470; 34,745; 35,714 (total 295,702). Revenues 1,222; -5,653; -6,284; -4,556; -4,510; -5,251; -6,755; -6,815; -7,299; -8,208 (total -54,109). Deficit 23,417; 31,919; 30,382; 31,154; 32,814; 35,120; 38,754; 40,285; 42,044; 43,922 (total 349,811).
- Table 2, insured increase by calendar year 2026-35 (M): 2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8.
- Text: gross benchmark premiums 7.6% lower "on average, in each year from 2026 to 2035", and 2.4% lower in 2026 (a 50% chance insurers do not reprice for 2026).

No gross PTC, no employer, Medicaid or marketplace effect, no income detail.

## Run (one)

`d72` as is, the default projection: `run_projection.R aligned 2026:2035 baseline,perm_offers v61734_d72 --preset=d72`. No `--set`, no knobs, no refit. 2026 inputs throughout: statutory 2026 schedule, 2026 premiums (premium scale 1), the default macro vintage (`b251028i`, October 2025), PGM's 2026-baseline premium growth, and Medicaid and marketplace alignment to CBO's 2026 baseline (62539 edition, February 2026 projections).

## What is fitted, held out and already seen

- `d72`'s `beta` and `kappa` are fit to 60437's +3.4M insured and -3.5M employer in a static 2026 year. 61734 was a held-out check in the `d72` registration and has never been a fitting target.
- **Already seen (disclosed):** the `d72` static 2026 results (insured +3.39M, benchmark -5.1%, gross PTC $48.6B); earlier presets' paths against 61734 (`s14`, November 2026, `projection_report.R`); `aca_credit_vintage_results.md` (net cost 1.18-1.25 of 61734 with premiums scaled). The `d72` gate fixture (`choice_model/tests/fixtures/d72/proj_2027_2028_baseline.csv`) holds `perm_offers` rows for 2027-28; their values have not been read for this test. No `d72` path beyond 2028 has been run.

## Scored items (four, each its own verdict; window CY2028-35)

2026-27 are reported as ramp. CBO's 2026 reflects enactment timing (2.0M insured, -2.4% premiums); the model has no ramp. Using 2028 as the start, as in the 60437 path, keeps the windows parallel.

1. **Insured, 2028-35 average.** CBO: 3.6625M. Pass if the model is within ±10% (3.296M to 4.029M). *What this tests (review):* `beta` is fit to +3.40M at these same 2026 inputs, and 3.39 / 3.66 = 0.93 is already inside the band statically. The item tests only drift along the path plus the gap between 60437's diluted ten-year average and 61734's steady state (D40), not out-of-sample price response.
2. **Benchmark premium, 2027-35 average.** CBO's 2027-35 average is derived: (10 x -7.6 - (-2.4)) / 9 = -8.18%, assuming "on average, in each year" is a simple mean over 2026-35 (rounding of the printed figures adds about ±0.06 points). Pass if the model is within ±1.5 points (-9.68% to -6.68%). The window starts in 2027 because CBO prints 2026 on its own.
3. **Gross credit level, CY2028-35 sum** of `perm_offers` `d_ptc_full_nominal_b`. 61734 prints no gross credit, so it is inferred from 61734's FY2028-35 deficit ($294.5B) with the gross-to-deficit ratio of the two CBO vintages that print both: 1.232 (58313: $305.5B on $247.9B) and 1.239 (60437: $415B on $335.0B). That gives **$362.9B to $364.7B**. Pass if the model is within ±10% of both ends ($328.3B to $399.2B); fail if outside ±10% of both; indeterminate otherwise. An outlay-based inference is not used: gross-to-outlays moves from 1.684 (58313) to 1.510 (60437), while gross-to-deficit is stable (review). P.L. 119-21 in 61734's baseline may shift the ratio by an unknown amount.
4. **Gross credit growth, CY2028-35 annual rate** (2035 over 2028, seventh root). CBO: 5.41% (deficit) to 5.78% (outlays). Pass if within 1.5 points of that range (3.91% to 7.28%).

Reported, not scored: growth net of the base-level channel (gross change divided by base marketplace level^0.6, the elasticity from the 60437 alignment arm; the February 2026 baseline's marketplace recovery of 2.4% a year is worth about 1.4 points of growth through that channel, so a growth pass by less than that margin is not attributable to the projection layer); the path by year, the 2026-35 insured average against CBO's 3.48M, employer, marketplace and Medicaid changes, baseline R, alignment constants, ratios by year to CBO's deficit and outlays.

## Disclosed limitations

- 61734's baseline (law through August 22, 2025, on CBO's January 2025 projections) is not on file. The model aligns to CBO's February 2026 projections, which add what CBO learned about 2026 enrollment. Its marketplace falls from 16.6M under 65 in 2026 to 12.2M in 2028, then recovers to 14.5M in 2035 (+2.4% a year). Whether 61734's baseline has the same recovery is unknown; any difference flows into growth and level.
- 2026 premiums are actual 2026 rates, which embed the expiration's repricing. 61734's premium baseline is not published (the 0.85-0.92 scale band was derived for the June 2024 vintage only and is not applied).
- **PTC eligibility (P.L. 119-21, sections 71301-71302).** 61734's baseline removes credit eligibility for many lawfully present immigrants (from 2027) and for some people below 100% FPL. PROMPT treats every lawfully present person as eligible and has no switch for these sections; the marketplace alignment moves only taste shifters. So the model gives enhanced credits to people CBO treats as ineligible, which biases gross and insured upward. Size not estimated.
- No tax ledger: the deficit is not scored. Calendar against fiscal years, as in the 60437 path.
- 61734's FY2028 outlays dip ($24.1B after $26.3B) while insured rises. CBO does not say why, and the dip raises CBO's outlay-based growth rate.
