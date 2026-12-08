# CBO 60437 at CBO's own vintage, static 2026: expectations

December 7, 2026. Registered before running, with `docs/research/decisions/vintage60437_decisions.md`. Lead's expectations; the adversarial reviewer's dissents are noted where they differ.

## Mechanisms

1. **Schedule swap (S0).** CBO's 2026 current law is cheaper than actual 2026 in every band, so the enhanced schedule's price cut shrinks: at 300-400% FPL from 1.46 to 0.20 points; below 133% from 2.10 to 1.83 points. Shifters are re-solved against the same observed 2026 coverage, so households look less eager at a cheaper price, which lowers the response further. Above 400% nothing changes in the price cut (no credit under either current law), so 400%+ entrants move little. Employers see a smaller gain for their workers and drop fewer offers.
2. **Premium level with claims (A0).** A lower benchmark shrinks the enhanced credit above 400% (benchmark minus 8.5% of income), so fewer people above 400% clear the gap. Below 400% the credit shrinks dollar for dollar with the benchmark while net premiums do not change, so counts move little.
3. **Refit (A1).** To restore +3.4M insured, beta must rise; to restore -3.5M employer, kappa must rise. Higher kappa adds employer droppers, who have higher incomes, so the 400%+ count rises. Higher beta scales everyone's price response but does not change who has a large benchmark-minus-contribution gap above 400%, so credit per 400%+ entrant stays high: entry above the cliff is still selected on older people in high-premium areas.

## Numbers (central, range)

| Quantity | G0 (known) | S0 | A0 | A1 | A2 |
|---|---:|---:|---:|---:|---:|
| Insured (M) | 3.39 | 2.9 (2.6-3.2) | 2.9 (2.5-3.2) | 3.40 fitted | 3.78 fitted |
| Employer (M) | -3.50 | -3.1 (-3.4 to -2.8) | -2.6 (-3.0 to -2.2) | -3.50 fitted | -3.50 fitted |
| Below-400% entrants (M) | 4.15 | 3.6 (3.3-3.9) | 3.6 (3.3-3.9) | 3.9 (3.6-4.2) | 4.1 (3.8-4.4) |
| 400%+ entrants (M) | 2.5 | 2.4 (2.2-2.6) | 1.9 (1.7-2.1) | 2.4 (2.1-2.8) | 2.6 (2.2-3.0) |
| 400%+ share of entrants | 0.38 | 0.40 | 0.35 | 0.38 (0.34-0.42) | 0.39 |
| 400%+ credit per entrant ($) | 5,215 | 5,100 | 4,400 | 4,300 (3,700-4,800) | 4,300 |
| beta (x 1e-3) | 0.83 | | | 1.2 (1.0-1.6) | 1.4 (1.1-1.9) |
| kappa (x 1e-4) | 1.69 | | | 2.6 (2.0-3.5) | 2.5 |

G0's 400%+ entrants (2.5M, proxy definition: positive HIU marketplace gains) and credit ($5,215) are from the committed scale-1 reconciliation; D72's 2.96M is a different count. S0 and A0 are new. The verdict is A1 at scale 0.89 and index 1.212 only.

## Stop-rule prediction

- Item 1 (below-400% entrants 3.40M ± 0.20M at A1): fail, central 3.9M (range 3.6-4.2M).
- Item 2 (400%+ share 41% to 61%): fail, central 38%.
- Item 3 (400%+ credit per entrant within 25% of $2,692): fail, central about 1.6 times CBO's.
- Overall: **fail**. The schedule vintage explains much of the below-400% count excess. It does not explain the 400%+ pattern (too few entrants, each with too large a credit), which survives CBO's inputs and the refit.

## Surprises that would change the reading

- 400%+ credit per entrant under $3,365 at A1: the selection pattern is a vintage artifact, contrary to the mechanism above.
- beta hits its box (3e-3) or the refit fails to converge: at CBO's inputs, the model cannot produce +3.4M insured with any plausible price response. Report as a finding.
- Below-400% entrants under 3.2M at A1: the schedule swap over-corrects; the old excess was entirely vintage.
- A0 insured below 2.5M: the fitted parameters are far more vintage-dependent than the D72 Jacobian implies.

## Adversarial reviewer's dissents (recorded, not adopted)

- The base year should also be aligned to CBO's June 2024 baseline enrollment before the refit; otherwise the shifters absorb part of the vintage. Lead: deferred to the path run, which needs the alignment code anyway; the static base is 1.2M above CBO's 2024-vintage steady-state marketplace, disclosed.
- A 2024 microdata bracket (re-map marketplace incomes to the PY2024 CMS distribution) should accompany the result. Lead: not in this run; requires a variant base file and a second refit. Registered as a follow-up if item 1 or 2 is within 0.2M or 3 points of passing.
