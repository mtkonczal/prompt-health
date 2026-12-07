# D34 expiration contrast: PROMPT's response vs the observed PY2025 to PY2026 change

December 7, 2026. Protocol: `docs/research/decisions/aca_expiration_contrast_decisions.md` (`cc155b2`, addendum `d54c592`) and `docs/research/preregistrations/aca_expiration_contrast_expectations.md`; script `choice_model/analysis/expiration_contrast.R` committed before running (`326ec47`). Outputs: `results/aca_ptc_reconciliation/expiration_contrast/`. Data previously inspected, not held out. Reviewed by Reviewer2 (`d34_working_notes/reviewer2_ruling_3.md`): verdicts stand; interpretation below follows its required wording.

## Result

| Endpoint | PROMPT decline, enhanced to current law | Observed decline, PY2025 to PY2026 OEP | R = model / observed | Verdict, band [1, 3] | k = 2 sensitivity | Pre-registered expectation |
|---|---:|---:|---:|---|---|---|
| E1 selections at or above 400% FPL | 62.3% | 25.0% to 43.2% | 1.44 to 2.49 (point 2.49) | **Pass** | Inconclusive | Fail high or inconclusive: **miss** |
| E2 total selections | 31.3% | 4.9% to 5.0% | 6.28 to 6.40 | **Fail high** | Fail high | Pass near upper edge: **miss** |

E1: 400%+ selections fell from 1.56M to 1.07M, while unknown-income selections rose by 0.11M; DC, MN, NY and RI were dropped under the missing-cell rule (1.8% of selections). E2: OEP selections fell from 24.32M to 23.13M; no states dropped. Descriptive: February effectuated enrollment fell 12.0% (21.78M to 19.17M), so measured against paid enrollment the total ratio would be about 2.6 [post hoc, descriptive, no verdict].

## What it means

- **E1 passes as registered, but both known biases push R1 down, so the pass cannot exclude fail high.** Premium growth (about 26%, pre-registered) inflates the observed decline at or above 400%. Re-attestation into 300-400% (post hoc): `FPL_300_400` is the only reported band that rose (+7.9%, +0.13M) while every other band from 100% to 400% fell 2% to 7%, the signature of people reporting income just under the restored 400% cliff. If 300-400% had fallen like its neighbors, roughly 0.2M of the 0.50M reported 400%+ decline is reclassification, which would put R1 at about 3.5 or higher [Reviewer2 arithmetic, post hoc]. **Hypothesis 2 is unchanged** (leading, not supported, not weakened). The registered rule that an E1 pass attributes the stock-test excess to price vintage or income concept was too strong; Reviewer2 records it as its design miss, and it is applied here as registered, not as a finding.
- **E2 fails high against OEP selections.** On a crude paid-enrollment bound (post hoc), the February effectuated decline of 12.0% would put the total ratio near 2.6. February counts are still muted, since non-payment continues later in the year.
- **Below 400%, the model's decline is about 8x the observed OEP decline, and about 2.5x on a crude paid-enrollment bound.** Muting, re-attestation and confounders cannot yet be separated from over-response. The model's decline rises with income and is as large for children (32%) as for adults, while the observed decline is flat and children's selections rose 3.4%. (Reviewer2's draft wording said children are hit hardest; ages 45-64 fall slightly more in the model.) This is a lead consistent with the reconciliation's below-400% count excess, not yet the strongest one.

**Shape of the response (descriptive).**

| Band | PROMPT decline, enhanced to current law | Observed OEP decline, PY2025 to PY2026 |
|---|---:|---:|
| 100-150% FPL | 10.4% | 1.8% |
| 150-200% | 26.6% | 5.1% |
| 200-250% | 37.3% | 5.3% |
| 250-300% | 37.1% | 7.4% |
| 300-400% | 35.6% | -7.9% (rose) |
| 400%+ | 62.3% | 31.8% (reported bands) |
| Ages 0-17 | 31.8% | -3.4% (rose) |
| Ages 18-25 | 24.1% | 7.4% |
| Ages 26-34 | 28.9% | 8.5% |
| Ages 35-44 | 32.4% | 3.2% |
| Ages 45-54 | 34.1% | 5.9% |
| Ages 55-64 | 34.3% | 5.9% |

Observed bands exclude unknown income (`FPL_OTHR` rose 13.9%); model rows are all people under 65.

## Misses

Both expectations missed. E1: I expected the high-income response to be too large; it is within the band. E2: I expected most of the model's total decline to be a fitted, plausible response among subsidized enrollees; against OEP selections it is about six times the observed first-year decline.

## Not established

Whether the below-400% excess is a behavioral over-response, OEP muting, re-attestation, or a mix (effectuated data have no income split); why the model's decline is steepest for children; credit per entrant by age above 400% (needs ACS); the high-income response at PY2024 prices. No parameter or default changes. D34 stays open.

**Next test (Reviewer2 ruling 3):** a state-level paid-enrollment contrast, February 2025 to February 2026 effectuated enrollment and APTC recipients by state against the model's state-by-state change (national R; cross-state slope; residual against each state's 400%+ share), with state subsidy backfills, platform moves and auto re-enrollment rules registered in advance. Then ACS age by income above 400%. PY2024-price bridge held in reserve.
