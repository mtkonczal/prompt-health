# CBO 60437 vintage test: the 2026-34 path (results)

December 8, 2026. PROMPT v0.1.10 (`d72` code) at A1 parameters. Pre-registered at `cda8617` (`docs/research/preregistrations/vintage60437_addendum_2026-12-08_path.md`, cleared by adversarial review). Scripts: `choice_model/analysis/vintage60437_path.sh` and `vintage60437_path_score.R`. Outputs: `results/vintage60437/path/` (`verdict.csv`, `summary.csv`, `path_by_year.csv`, `run_log.txt`).

**Bottom line.** Level: **indeterminate** under the registered rule, and low either way. Growth: **pass**. At CBO's June 2024 schedule, premium level and schedule index path, with A1's 2026 fit held fixed for nine years, PROMPT's gross credit change over 2028-34 is $302B. CBO's $415B allocated to FY2028-34 is $346B by the deficit path and $334B by the outlay path, so PROMPT is 13% and 10% low. The deficit reading fails ±10%. The outlay reading clears ±10% narrowly, but $334B lies above the whole premium-knob range ($278-322B). The rule calls that "indeterminate", not "pass". PROMPT's credit grows 5.7% a year against CBO's 4.8-5.1%, inside the ±1.5-point band. Coverage effects stay close to the 2026 fit without refitting: insured +3.3M and employer -3.1M a year on average. The low level was predicted (registered 0.84 and 0.87; actual 0.87 and 0.90) and has a known, signed source: the run does not impose the 2024 vintage's higher marketplace level.

## Scored items

| Item | Registered rule | Result | Verdict |
|---|---|---|---|
| Level, gross change CY2028-34 (P1) | Within ±10% of both allocations, both inside the P1-P3 range | $302.1B; 0.873 of $346.2B (deficit allocation), 0.903 of $334.4B (outlay allocation); P1-P3 range $277.6-321.6B | **Indeterminate** (deficit: fail; outlay: within 10%, outside range) |
| Growth, CY2028-34 annual rate (P1) | 3.34% to 6.56% | 5.69% (CBO 4.84% outlays, 5.06% deficit) | **Pass** |

## Path by year (P1, $B nominal; coverage in millions, under 65)

| Year | Gross change | CBO deficit | Ratio | CBO outlays | Ratio | Insured | Employer | Marketplace | Medicaid | Base marketplace | Base R | Benchmark |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2026 | 36.9 | 23.3 | ramp | 26.6 | ramp | +3.40 | -3.50 | +6.28 | +0.51 | 15.16 | 1.035 | -6.6% |
| 2027 | 36.2 | 32.0 | ramp | 26.0 | ramp | +3.34 | -3.10 | +5.84 | +0.41 | 12.31 | 1.099 | -8.8% |
| 2028 | 37.0 | 34.2 | 1.08 | 27.4 | 1.35 | +3.31 | -3.10 | +5.81 | +0.40 | 12.12 | 1.099 | -9.1% |
| 2029 | 39.1 | 36.0 | 1.09 | 28.7 | 1.36 | +3.31 | -3.10 | +5.87 | +0.40 | 12.02 | 1.088 | -8.7% |
| 2030 | 40.1 | 37.8 | 1.06 | 30.2 | 1.33 | +3.27 | -3.02 | +5.78 | +0.38 | 11.72 | 1.097 | -9.1% |
| 2031 | 41.9 | 40.5 | 1.03 | 32.5 | 1.29 | +3.29 | -3.05 | +5.84 | +0.37 | 11.72 | 1.100 | -9.3% |
| 2032 | 44.3 | 41.5 | 1.07 | 32.3 | 1.37 | +3.31 | -3.10 | +5.94 | +0.38 | 11.72 | 1.100 | -9.3% |
| 2033 | 48.2 | 43.4 | 1.11 | 34.2 | 1.41 | +3.37 | -3.21 | +6.15 | +0.39 | 12.21 | 1.088 | -8.7% |
| 2034 | 51.6 | 46.0 | 1.12 | 36.3 | 1.42 | +3.38 | -3.28 | +6.28 | +0.40 | 12.31 | 1.086 | -8.4% |

Ratios to CBO's deficit and outlays are shape checks only: gross credits exceed both by construction (CBO: $415B gross against $335B deficit and $275B outlays). The ratio to the deficit stays between 1.03 and 1.12 over 2028-34, with no trend larger than the registered 10-point surprise threshold. The rise in 2033-34 tracks CBO's own marketplace baseline, which grows from 15.4M to 16.0M in those years and is passed through by the alignment. Over 2026-34 the model sums to $375B, 0.90 of CBO's $415B, with no ramp in 2026-27.

## Runs

| Run | Parameters | Premium scale | Gross 2028-34 ($B) | / deficit alloc. | / outlay alloc. | Growth | Insured avg 2028-34 | Base R |
|---|---|---:|---:|---:|---:|---:|---:|---|
| P1 | A1 | 0.89 | 302.1 | 0.873 | 0.903 | 5.69% | 3.32 | 1.035-1.100 |
| P2 | A1 | 0.85 | 277.6 | 0.802 | 0.830 | 5.78% | 3.41 | 1.025-1.090 |
| P3 | A1 | 0.92 | 321.6 | 0.929 | 0.962 | 5.77% | 3.27 | 1.042-1.107 |
| P4 | `d72` | 0.89 | 277.2 | 0.801 | 0.829 | 5.73% | 2.85 | 1.009-1.054 |

Even the top of the premium band (P3) stays below both allocations. P4 at `d72`'s parameters gives 0.92 of P1's dollars, inside the registered 0.85-1.0. The refit adds dollars mainly through a larger insured response (+3.3M against +2.9M).

## Against the registered expectations

| Quantity | Expected | Actual | |
|---|---:|---:|---|
| P1 gross 2028-34 ($B) | 290 (260-325) | 302.1 | hit |
| P1 / deficit allocation | 0.84 (0.75-0.94) | 0.873 | hit |
| P1 / outlay allocation | 0.87 (0.78-0.97) | 0.903 | hit |
| P1 growth (%/yr) | 4.7 (4.0-5.5) | 5.69 | **miss, faster** |
| P2-P3 range (deficit ratio) | about 0.78-0.91 | 0.80-0.93 | hit |
| Insured, 2028-34 average (M) | 2.9 (2.5-3.4) | 3.32 | hit, high end |
| Employer, 2028-34 average (M) | -3.2 (-3.8 to -2.6) | -3.12 | hit |
| Base R, 2027-34 | 0.98-1.06 | 1.086-1.100 | **miss, registered surprise** |
| P4 / P1 gross | 0.85-1.0 | 0.917 | hit |
| Verdict | level fails low; growth passes | level indeterminate (low); growth passes | level: close; growth: hit |

## Reading

1. **The level gap is the base-level gap, as registered; the dollars are not evidence of a pricing error.** The alignment imposes CBO's 2024 *changes* from 2026, so the 2027-34 base marketplace runs 11.7-12.3M under 65, about 3M below CBO's June 2024 level (about 15.1-15.7M under 65 at 0.982). A3_0 put the gross change's elasticity to the base level near 0.6. Imposing the level (a gap of 25-28%) would add roughly 15% at that elasticity and land near CBO's allocations. That is inference, not a run: no parameters fit an aligned base (A3 hit the theta box), so the level-aligned path cannot be run at fitted parameters without a new registration.
2. **The projection layer carries the credit forward at about CBO's rate, a bit faster.** 5.7% a year against 4.8-5.1%. The miss against our own expectation (4.7%) comes from two things we underweighted: CBO's baseline marketplace grows in 2033-34 and the alignment passes that through, and the benchmark effect deepens from -6.6% in 2026 to about -9% in a smaller market. Over six years, a 0.6-0.9 point gap compounds to 4-5% on the 2034 level.
3. **Coverage effects are stable on the path without refitting.** The model was fit to +3.4M insured and -3.5M employer in 2026 only. Over 2028-34 it gives +3.32M and -3.12M against CBO's ten-year averages of +3.4M and -3.5M. The employer response falls from -3.50M in 2026 to about -3.1M as the base marketplace shrinks.
4. **R and the benchmark move with the alignment (registered surprise).** Base R jumps from 1.035 to about 1.10 in 2027 and stays there; the baseline benchmark factor rises 7%. This is consistent with the mirror image of A3 (not decomposed here): raising the marketplace with a uniform shifter drew healthier people in from the uninsured (R0 fell 1.009 to 0.990); lowering it by 2.85M sends them out, and the remaining pool is sicker. Theta is fixed, as registered, so the premium loop absorbs it. The deeper benchmark effect (-8.4% to -9.3% against -6.6% in 2026) follows from the same channel: in a smaller, sicker baseline pool, the enhanced credit's healthier entrants move premiums more.

## What this does and does not establish

Allowed claim: given approximations to CBO's June 2024 schedule, premium level, schedule index and marketplace baseline path (2026 microdata, A1 parameters fit to 60437's coverage totals in 2026), PROMPT's 2028-34 gross credit change is 10-13% below CBO's, which is within what the unimposed base level predicts, and grows at about CBO's rate (5.7% against 4.8-5.1%).

Not established: that the level gap closes with the base level imposed (no fitted parameters exist for that); net federal cost (no tax ledger in the projection); the FY2026-27 ramp (none in the model). The static composition miss (too few 400%+ entrants, each with 1.56 times CBO's credit) is untouched by the path and carries through every year. D34c stands.

Disclosed limitations, as registered: macro and premium growth from the December 2024 and 2025-baseline vintages; population ratios from the 2026 vintage; marketplace-only alignment; calendar against fiscal years (the filing lag makes CBO's FY window slightly earlier, so lower, than a CY window, about 1-2%); CBO's gross path inferred two ways.
