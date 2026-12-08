# CBO 61734 path test, addendum (December 8, 2026): premium-level arms (reported, not scored)

Dated addendum to `vintage61734_decisions.md` and `vintage61734_expectations.md` (`d6f365f`). Registered before running; revised once before running after adversarial review (a false premise removed, a matched-scale proxy added). Owner direction 2026-12-08: size the 2026-premium source of the 61734 level gap (1.36) before the grid. Script: `choice_model/analysis/vintage61734_prem.sh`.

## What premium level did 61734 assume?

61734 does not publish it, and no CBO table on file gives a 2025-vintage benchmark premium. Two proxies:

1. **June 2024 equivalence (D29, t8b).** CBO's 2024-vintage 2026 benchmark is about 0.85 of actual 2026, which gives a base scale of 0.89 (0.85-0.92). This is the wrong vintage for 61734 and is proxy-based.
2. **CBO's own revision, January 2025 to February 2026 (62380 data, Figures 10 and 11; 2026-35 totals).** 61734's baseline is CBO's January 2025 projections updated for legislation and administrative actions through August 22, 2025. That is approximately the February 2026 projections minus their "technical: other" update, which is where actual 2026 premiums and enrollment entered:

   | | Net PTC and related ($B) | Marketplace and BHP enrollment (M, average) | Per enrollee-year |
   |---|---:|---:|---:|
   | January 2025 | 1,330.5 | 17.50 | $7,603 |
   | + legislative (P.L. 119-21) and marketplace rule | -182.5 | -2.05 | |
   | = approximate 61734 baseline | 1,148.0 | 15.45 | **$7,430** |
   | + technical, other | -65.1 | -0.37 | |
   | = February 2026 | 1,082.9 | 15.08 | **$7,180** |

   Credit per enrollee in the approximate 61734 baseline is 3.5% **above** February 2026's. Since the credit moves about 1.2 times the benchmark (benchmark $8,427 against a credit of about $7,000 per below-400% entrant at d72), this points to a matched scale of about **1.0 to 1.03**, not below 1. Confounders: income and subsidized-share composition, BHP, risk adjustment and 1332 waivers are all inside these totals, and "technical: other" includes more than premiums.

Context, not a test: the model's 2026 current-law credit total ($102B nominal, scored run) is close to CBO's February 2026 figure for 2026 ($88B outlays plus $17B revenue reductions = $105B, 62380 Table 6).

Proxy 1 says 61734's premiums were well below actual 2026; proxy 2, CBO's own figures for the right vintage, says they were not. Proxy 2 is preferred. (Correction from review: the first draft said P.L. 119-21 raised premiums; CBO 61506 says it lowers benchmark premiums 0.6% in 2034.)

## Arms

`d72`, aligned 2026-35 path, as the scored run, with `prem_scale = s` and `spend_scale = s / 1.1253` (claims scale with premiums, as in the 60437 vintage runs), s in {0.95, 0.89}. Tags `v61734_d72_s095`, `v61734_d72_s089`. 0.89 is the June 2024 equivalence (an over-correction for 61734 under proxy 2); 0.95 covers the space between it and the scored run. No arm at 1.03: by the static slope it would raise gross by about 4%. Scored with `vintage61734_path_score.R <tag>` on the four registered items, **reported only; no verdict changes**.

## Expectations

Mechanism: a lower benchmark cuts the credit per enrollee by more than in proportion (static d72: gross change $48.6B at scale 1, $40.2B at 0.89); coverage barely moves; employer losses shrink.

| 2028-35 | Scored (s = 1) | s = 0.95 | s = 0.89 |
|---|---:|---:|---:|
| Ratio to CBO inferred gross | 1.36 | 1.26 (1.20-1.31) | 1.13 (1.05-1.20) |
| Insured, average (M) | 3.75 | 3.7-3.8 | 3.7-3.8 |
| Employer, average (M) | -3.31 | -3.1 (-3.4 to -2.8) | -2.9 (-3.2 to -2.6) |
| Benchmark, 2027-35 average | -7.32% | within 0.5 points | within 0.5 points |
| Growth | 7.09% | within 0.4 points | within 0.4 points |

Reading if it goes as expected: at the matched proxy scale (about 1.0-1.03), premiums explain none of the 1.36. Even at the June 2024 level, which over-corrects for 61734, about 1.13 remains. The gap then sits with what the static test already flagged: credit per entrant (too few 400%+ entrants with about 1.6 times CBO's credit each), the rising insured gain, and the gross inference. Surprises: s = 0.89 at or below 1.05, or above 1.20.
