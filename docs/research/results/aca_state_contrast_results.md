# D34 state-level paid-enrollment contrast, February 2025 to February 2026

December 7, 2026. Protocol: `docs/research/decisions/aca_state_contrast_decisions.md` (`bf5d5ef`, implementation addendum `aa4a331`) and `docs/research/preregistrations/aca_state_contrast_expectations.md`; script `choice_model/analysis/state_contrast.R` committed before running (`aa4a331`, md5 `f9414f1d`). Outputs: `results/aca_ptc_reconciliation/state_contrast/`. Reviewed by Reviewer2 (`d34_working_notes/reviewer2_ruling_5.md`): verdicts stand; interpretation revised below.

## Result

| Endpoint | Value | Verdict | Pre-registered expectation |
|---|---|---|---|
| S1 national ratio, 40 included states | Model decline 29.1% vs observed 13.2% in paid enrollment; R = 2.21 [2.16, 2.26] | **Pass** (band [1, 3]) | Pass, R between 2 and 3: **hit** |
| S2 cross-state slope (split-half IV) | 0.467, 90% interval [0.10, 0.83] (reverse IV direction 0.318); first-stage F 116; raw split-half r 0.87 | **Inconclusive** (interval crosses 0.33) | Inconclusive most likely, point 0.4 to 0.7: **hit** |

All 51 states (descriptive): R = 2.61. Exclusions removed 17% of observed February 2025 enrollment (backfill states 13%, BHP states 2%, IL 2%, ME 0.3%). The restated CMS edition is byte-identical to the file on hand. Sensitivities do not change either verdict: S1 R ranges 2.12 to 2.30; S2 IV ranges 0.43 to 0.70, except the unweighted slope (0.11, F 28, r 0.65), where noisy small states get full weight.

## Fragility of S2

- **IV direction.** The protocol did not fix which half instruments the other; the two directions give 0.318 and 0.467, so the point estimate is 0.32 to 0.47 (Reviewer2's design miss). The verdict is unchanged.
- **Leverage.** Inverse-variance weights put 20% on Texas and 14% on Florida; six Southern non-expansion HealthCare.gov states carry about 51%. Dropping Texas moves the slope to 0.07 to 0.22; the unweighted slope is 0.11. The point estimate is mostly a Texas and Florida result [Reviewer2 arithmetic, post hoc].

## Descriptive (no verdict; not used for hypothesis status)

A two-component regression (observed decline on the model's below-400% and 400%+ contributions) gives 1.14 (SE 0.33) and -0.09 (SE 0.21), and S2 residuals correlate -0.30 with a state's 400%+ share and +0.43 with its 100-150% share. Reviewer2 ruled this overstated: with a free intercept the 1.14 is not a muting ratio (in levels the ratio is about 0.65); the 400%+ component rests on 10 to 40 CPS persons per state, so measurement error alone would attenuate it to zero; and states with many 100-150% enrollees likely lost improper $0-premium enrollments that stopped paying, which a CPS-based model cannot reproduce. It is consistent with, but not evidence for, a high-income over-response.

## What it means

- **In paid enrollment the national level is within the first-year band (a weakened pass), so most of the 8x open-enrollment gap below 400% was muting.** The band [1, 3] cannot detect a 10% to 30% over-response: R = 2.2 against CBO's implied first-year R of about 1.7 is consistent with a model about 1.3 times too large, and the reconciliation's below-400% count term is only about 10% of the model's below-400% entrants. The below-400% credit term ($3.31B) is untouched by every enrollment test.
- **Hypothesis status.** Hypothesis 8 (below 400%): "partly tested; weakened pass in paid enrollment." Hypothesis 2 (high-income entry): stays leading, with no new support from this test.
- **Next: ACS PUMS age by income (held out).** Stock: the 50-64 share of under-65 direct purchasers at or above 400% of poverty in ACS 2023-24 against the model's enhanced stock on annual FPL. Change: ACS 2019 (pre-ARPA) vs 2023, the age mix of the increase at or above 400%, against the model's entrant share aged 50-64 (51%), the only observed test of "too old". Caveats to register: off-exchange and non-ACA plans in direct purchase, family rather than tax-unit income, pandemic-era Medicaid continuous enrollment; ACS provenance check first.

## Not established

Whether the high-income component's null coefficient survives a registered test; the age of high-income entrants (ACS, next); credit per entrant below 400% (the reconciliation's credit term, $3.31B, is untouched by enrollment tests). No parameter or default changes. D34 stays open.
