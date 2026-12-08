# CBO 61734 path test: expectations (D28)

December 8, 2026. Companion to `docs/research/decisions/vintage61734_decisions.md`. Registered before running.

## Mechanism

Start from the `d72` static 2026 year: insured +3.39M, benchmark -5.1%, gross credit change $48.6B. Along the path, four things move.

1. **Base marketplace level (down, then partly back).** Alignment to CBO's February 2026 baseline takes the under-65 marketplace from 16.6M in 2026 to 12.2M in 2028 and 14.5M in 2035. The 60437 alignment arm put the gross change's elasticity to the base level near 0.6: about -16% in 2028, easing to about -8% by 2035.
2. **Premium growth (up).** PGM's 2026 baseline grows the benchmark 4.4% to 5.3% a year. The credit scales with it.
3. **Pool health (deeper premium effect).** In the 60437 path, a shrinking base marketplace left a sicker pool (R rose from 1.01 to about 1.05 at `d72` parameters), and the enhanced credit's healthier entrants moved premiums more: the benchmark effect deepened by about 1.5 points. The same should happen here in 2027-29 and partly reverse as the base recovers.
4. **Coverage (flat).** With fixed parameters, the 60437 path kept the insured gain within about 0.15M of its 2026 value. Here the static value is +3.39M; a recovering base adds a little late in the window.

## Predictions

| Item | CBO | Expected | Predicted verdict |
|---|---:|---:|---|
| 1. Insured, 2028-35 average (M) | 3.66 | 3.35 (3.10-3.60) | borderline (pass band starts at 3.30) |
| 2. Benchmark, 2027-35 average | -8.18% | -6.2% (-5.3 to -7.2) | fail, short |
| 3. Gross 2028-35 ($B) / CBO inferred $362.8-364.7B | 1.00 | 1.22 (1.08-1.38), about $445B | fail, high |
| 4. Gross growth 2028-35 | 5.41-5.78% | 6.0% (5.0-7.0) | pass |
| Growth net of base level (reported) | | 4.6% (3.6-5.6) | |

Reported expectations: 2026-35 insured average 3.33M against CBO's 3.48M; employer about -3.4M to -3.6M; baseline R from about 1.01 rising to 1.03-1.06 in 2027-29.

**Reading if it goes as expected.** The level is high for the reason already seen statically: actual 2026 premiums sit above CBO's 2025-vintage premiums, and the credit scales with the benchmark. Growth passes, but by less than the 1.4 points the February 2026 baseline's recovering marketplace contributes, so the pass is not credit to the projection layer. The P.L. 119-21 eligibility gap adds to the high level. The benchmark effect stays short of CBO's, the standing D72 miss. Insured sits near CBO's lower edge because `d72` is fit to 60437's diluted ten-year average (3.4M) rather than a steady state (61734's 3.6-3.8M).

## Surprises (any one is reported as such)

- Insured above 3.6M or below 3.1M.
- Benchmark deeper than -7.2%.
- Gross ratio below 1.08 or above 1.38.
- Growth above 7.28% (fail high), which would point at the February 2026 baseline's marketplace recovery.
- Alignment not converging in any year.
