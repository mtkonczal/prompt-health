# CBO 60437 vintage test, addendum (December 8, 2026): the 2026-34 path

Dated addendum to `vintage60437_decisions.md` and `vintage60437_expectations.md` (`c4d4b67`) and the alignment addendum of December 7. Registered before running. Owner direction (2026-12-07): build and run the path. Scripts: `choice_model/analysis/vintage60437_path.sh` (runs) and `choice_model/analysis/vintage60437_path_score.R` (scoring), committed with this file.

## What the path adds to the static test

The static test compared one 2026 year with CBO's averages, through a premium index (1.212) and a nine- or ten-year reading. The path removes both conversions: the model produces a nominal credit change for each calendar year 2026-34, which is compared with 60437's dollars directly. It tests whether PROMPT's projection layer (income, premium and schedule indexing, population, the premium loop each year, and baseline alignment) carries the 2026 result forward the way CBO's own projection did.

## New code (default OFF)

`run_projection.R` options, all absent by default, so `d72` runs are unchanged (checked: `test_params.R`; `check_projection_identity.R` 2027-28 against the `d72` fixtures):

- `--sched=cbo2024`: current-law schedule for 2026 = statutory 2014 values x CBO's 2026 index (0.915616, linear between 60437 Table 1's 0.9102 for 2025 and 9.11/9.5 for 2034), and the schedule index path a_t = index(t) / index(2026) on the same line. The enhanced schedule is statutory and not indexed, as before.
- `--vintage=b241204f`: macro inputs (population, per capita income) from the December 2024 vintage. The repository's earlier vintage, `b231205e` (the December 2023 forecast behind the February 2024 baseline), lacks per capita income and cannot be used; no June 2024 macro vintage is on file.
- `--hgrowth=growth_b2025_pct`: premium growth path from PGM's 2025 baseline column instead of the 2026 one.
- `--align_source=60039`: align the marketplace (only) to the June 2024 baseline's "Subtotal, purchased through marketplaces" (`references/baselines/2024-06_cbo_60039/`), times 0.982 for the under-65 share, **as changes from 2026**: target(t) = model 2026 level + 0.982 x (CBO(t) - CBO(2026)). That file has no Medicaid row, so `--align=MKT` is required. Employer, Medicaid and uninsured paths are not aligned. Refused with `offer_two_way` on, since that path rebuilds family shifters from `delta` and would drop the alignment (reviewer's latent `proj_align` defect).

**What the alignment does and does not impose (correction from review).** CBO's June 2024 marketplace falls from 18.9M (2026, a transition year) to a 15.70M average in 2027-34 (all ages). Its February 2026 baseline falls by about the same amount, 16.9M to 13.67M. So aligning changes from our 2026 base, which matches February 2026, puts the 2027-34 marketplace near the February 2026 path (about 12M under 65 by this run's count, from about 15.2M in 2026), **not** 2.0M above it. The 2024 vintage's higher marketplace *level* is not imposed. That is deliberate: A1's parameters were fit on the unaligned base, and the only aligned-base parameters (A3) do not exist, because the A3 refit hit the theta box. What this run takes from the 2024 vintage is the schedule, the premium level, the schedule index path and the shape of the marketplace path; the level gap is a known, signed bias against the model (below).

## Runs

All at A1 inputs (CBO 2026 schedule, affordability 8.698%), aligned mode, 2026-34, scenarios baseline and `perm_offers`; one R process at a time.

| Run | Parameters | `prem_scale` | Role |
|---|---|---:|---|
| P1 | A1 refit (beta 1.336e-3, theta 0.0417, kappa 2.30e-4) | 0.89 | central, scored |
| P2 | A1 | 0.85 | knob band, low |
| P3 | A1 | 0.92 | knob band, high |
| P4 | `d72` | 0.89 | sensitivity, reported |

`spend_scale` = `prem_scale` / 1.1253 in each, as in the static test. Parameters are A1's as fitted to 2026; nothing is refit by year. Theta is fixed, so the uninsured-debt ratio R drifts with the path; R by year is reported.

## Scored items (two, each with its own verdict)

**1. Level: gross premium tax credit change, nominal, summed over 2028-34**, P1 (`perm_offers`, `d_ptc_full_nominal_b`). 60437 prints $415B gross PTC for FY2025-34 (outlays $250B plus revenue loss $164B) but no gross path by year, so it is allocated two ways from Table 2:

- by the deficit path (FY2028-34 share 279.497 / 335.045 = 0.8342): **$346.2B**;
- by the outlay path, which includes Medicaid and CHIP (221.490 / 274.838 = 0.8059): **$334.4B**.

Window: the original registration scores 2028-34 and reports 2026-27 as ramp (CBO's take-up phases in; the model has no ramp). **Pass** if P1 is within ±10% of both allocations **and** both lie inside the range spanned by P1, P2 and P3. **Fail** if P1 is outside ±10% of both. **Indeterminate** otherwise: the two allocations disagree, or P1 is within ±10% of both but they lie outside the P1-P3 range.

**2. Growth: CY2028-34 annual growth of P1's gross change** (2034 over 2028, sixth root) against CBO's, which lies between 4.84% (outlays) and 5.06% (deficit), FY2028 to FY2034. **Pass** if P1 is between 3.34% and 6.56% (±1.5 points around that range; the scoring script computes the band from Table 2 and is authoritative). The level is close to fixed in advance (the premium knob is chosen, coverage is fit, the static ratio was 0.97); the growth rate is what tests the projection layer.

No other run changes either verdict.

## Reported, not scored

- Year by year: model gross change against CBO's deficit by year, as a shape check (the ratio should be roughly flat if growth matches; CBO's deficit grows 5.06% a year and its outlays 4.84% a year, 2028-34).
- 2026-34 sum against $415B (nine model years against ten FY; the FY2025 entry is $0.2B).
- Coverage path: insured, employer, marketplace, Medicaid changes by year, against 60437's +3.4M insured and -3.5M employer (ten-year averages; the model is fit to these in 2026 only).
- Baseline R by year, the aligned marketplace level and the alignment constant.
- P4 against P1: how much of the path depends on the refit.

## Expectations

Mechanism. The static A1 gross change was $36.9B in 2026 income units against CBO's $38.05B (nine-year average deflated by its premium index 1.212), ratio 0.97. Three things move that ratio on the path:

1. **Base level (down).** The aligned base marketplace falls by about 3.2M under 65 from 2026 to 2028-34 (about -21%), following CBO's own decline, while CBO's average sits on a base about 2.0M higher than ours. A3_0 measured the gross change's sensitivity to the base: +2.0M (+13%) raised it 7.6%, an elasticity near 0.6. That implies about -12% relative to the static comparison.
2. **Premium growth (neutral).** Credits scale with the benchmark premium. PGM's 2025-baseline premium growth runs 4.3% to 4.6% a year in 2028-34; its cumulative growth from 2026 to the window's midpoint (about 1.24) is close to the index CBO's dollars were deflated by. So the nominal comparison is about neutral to the static deflation.
3. **Schedule index (slightly up).** a_t rises about 0.6% a year and shrinks the current-law credit, widening the enhanced-minus-current gap.

Fixed theta lets R drift as income and premiums move; R and the uninsured-debt channel are reported.

| Quantity | Expected |
|---|---:|
| P1 gross change 2028-34 ($B) | 290 (260-325) |
| P1 / CBO (deficit allocation) | 0.84 (0.75-0.94) |
| P1 / CBO (outlay allocation) | 0.87 (0.78-0.97) |
| P1 growth 2028-34 (%/yr) | 4.7 (4.0-5.5) |
| P2 to P3 range (ratio to deficit allocation) | about 0.78 to 0.91 |
| Insured change, 2028-34 average (M) | 2.9 (2.5-3.4) |
| Employer change, 2028-34 average (M) | -3.2 (-3.8 to -2.6) |
| Baseline R, 2027-34 | 0.98 to 1.06 |
| P4 / P1 gross | 0.85 to 1.0 |

Verdict prediction: **level fails low** at the deficit allocation and probably at the outlay allocation, because the 2024 vintage's higher marketplace level is not imposed; **growth passes**. A level fail with a growth pass reads as: the projection layer carries the credit forward at CBO's rate, and the level gap is the base-level gap carried over from the 2026 calibration, plus the composition miss the static test found. A level pass would mean the composition gaps offset by more on the path than in 2026; it would not repair the composition fail.

Surprises: P1 above 0.94 or below 0.75 (deficit allocation); the ratio to CBO's deficit drifting by more than 10 points from 2028 to 2034; R outside 0.98-1.06; alignment not converging in any year.

## Disclosed limitations

Macro and premium growth inputs are the December 2024 and 2025-baseline vintages, six months after 60437 (no June 2024 macro vintage with income is on file). Population ratios come from the 2026-vintage file. Only the marketplace is aligned. The model is calendar year and CBO fiscal year; most of the credit's revenue loss arrives at filing, the year after coverage, so CBO's FY2028-34 gross partly reflects CY2027-33 coverage (about 1-2% on the window total, direction: CBO's window is earlier, so lower than a CY window). The projection has no tax-revenue ledger, so the deficit is not scored; the gross credit is. CBO's gross by year is inferred two ways, which is why the level item has an "indeterminate" outcome. The 2024 marketplace level is not imposed (above).
