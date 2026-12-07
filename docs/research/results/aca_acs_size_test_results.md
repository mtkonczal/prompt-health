# D34 ACS size-of-entry test, 2019 to 2022: can ACS measure high-income entry?

December 7, 2026. Protocol: `docs/research/decisions/aca_acs_size_test_decisions.md` (`217b7dd`; data and script note `4c80f1f`) and `docs/research/preregistrations/aca_acs_size_test_expectations.md`. Model side: `choice_model/analysis/acs_size_model_side.R` (committed with the protocol). Test script: `choice_model/analysis/acs_size_test.R`, committed before running (`4c80f1f`). It ran once, cleanly, and all 34 guards passed, including reproduction of the 2019 cells from the age test at 1e-9 before 2022 was opened. Outputs: `results/aca_ptc_reconciliation/acs_test/size_*.csv`. The registered rows are in `size_endpoint_2022.csv`, which was written before the disclosed 2023 and 2024 files were read. Reviewer2: ruling 10 on the protocol, 11 on the code, 12 on the interpretation.

## Result

**ACS 2019 to 2022 (registered, held out): fail high, measurement-limited, capture-sensitive.**
- **Primary endpoint.** Among people under 65 at or above 400% of poverty, the age-standardized direct-purchase rate rose 0.33 points (SE 0.06). PROMPT's rise is 2.22 points, so the ratio is 6.8 (90% interval 5.3 to 9.4). The 50-64 band also fails high (ratio 7.2).
- **Capture check.** The registered capture check failed. Direct purchase alone picked up 0.43 (0.39 to 0.48) of the 3.67M rise in CMS effectuated enrollment, below the 0.5 threshold. The fail high does not survive the capture adjustment.
- **Reading under the pre-registered rules.** This is no evidence either way: the ACS cannot measure the size of high-income entry.
- **Expectation miss.** We expected capture between 0.5 and 1.
- **Wider universe.** Counting everyone who reports direct purchase lowers the ratio to 2.6. That is a sensitivity with no verdict, on a wider concept than the model's.

| Endpoint (400%+, under 65, points of population) | Model | ACS 2019 to 2022 | Ratio [90% Fieller] | Verdict (k = 3) |
|---|---:|---:|---|---|
| S, primary (model age weights) | 2.222 (JK 0.067) | 0.328 (0.056) | 6.8 [5.3, 9.4] | Fail high (D3 lower bound 0.94) |
| 50-64 band (vintage-robust check) | 3.953 (0.207) | 0.551 (0.090) | 7.2 [5.6, 9.9] | Fail high |
| Without the employer-offer response (sensitivity) | 1.481 (0.067) | 0.328 | 4.5 [3.5, 6.3] | Fail high |

| Capture check (under 65, all incomes) | ACS change | CMS change (full-year effectuated) | Capture [90%] |
|---|---:|---:|---|
| Direct purchase only (registered) | +1.59M (SE 0.10M) | +3.67M (9.81M to 13.48M) | 0.433 [0.386, 0.479]: measurement-limited; capture-adjusted D3 lower bound -1.05, does not survive |
| Any direct purchase (sensitivity) | +3.33M (0.14M) | +3.67M | 0.908 [0.848, 0.969] |

**Expectations scorecard.**
- Fail high: **hit**.
- 50-64 fails high: **hit**.
- Capture between 0.5 and 1: **miss** (0.43). This also falsifies the stated mechanism, which said that marketplace growth below 400% came from people ACS records as new direct purchasers.
- Change concentrated at 50-64: **miss**. That band is 46% of the ACS change against 49% of the model's [Reviewer2].
- 50-64 fails high with less margin than overall: **miss**. Its ratio is 7.2 against 6.8.

## Sensitivities (no verdict)

All direct-purchase-only variants fail high:
- 350% cutoff: ratio 6.3;
- 450% cutoff: 8.5;
- ACS's own 2019 age mix: 6.7;
- raw change: 7.1;
- marketplace-only model: 7.7;
- k = 2: fail high.

On the bound universe (any direct purchase), dR is 0.856 (SE 0.068), ratio 2.60 [2.27, 3.01]: inconclusive at k = 3, fail high at k = 2.

**Why the bound universe cannot carry a conclusion** [Reviewer2 arithmetic, post hoc]:
- **Wider concept.** It is wider than the model's individual coverage. 62% of its 0.86-point change at 400%+ comes from people reporting direct purchase plus another coverage type.
- **Contamination.** At all incomes that multi-coverage group grew 1.74M (+25%), against +8% for direct purchase only. Medicaid continuous enrollment and pandemic churn in employer coverage are the likely sources, and neither is high-income marketplace entry.
- **Capture too high.** A clean instrument should capture less than all of the CMS change, because CMS counts people 65 and over and on-exchange moves from off-exchange plans. A capture of 0.91 looks more like contamination than clean capture.
- **Overlap with E1.** Its interval overlaps E1's 1.4 to 2.5 only at the top. It is "near the upper end of E1", not "in line with" it.

**Conductor and Reviewer2.** The Conductor first read the bound result as showing that the age test's large gap was mostly measurement. Reviewer2 ruled that overreach from a no-verdict sensitivity. The Conductor agrees. The large gap no longer counts as support for hypothesis 2 because the registered capture check labels its instrument measurement-limited, not because the bound universe shows a ratio of 2.6.

**Disclosed years (seen in the age test, not held out).**
- 2019 to 2023: ratio 14.1, and 7.9 at 50-64. This matches the values disclosed in the protocol, so it doubles as a code check.
- 2019 to 2024: ratio 5.8.
- The ACS 400%+ rate was 7.04 (2022), 6.87 (2023) and 7.10 (2024). The age test's post hoc ratio of about 14 came from 2023, the lowest of the three years, so that figure partly reflected the choice of year.

**Rate levels (descriptive).**
- PROMPT's current-law individual-coverage rate at or above 400% is 4.0%, against an ACS 2019 direct-purchase rate of 6.7% at the same age mix. With enhanced credits it is 6.2%, against 7.0% in ACS 2022.
- The two gaps differ by exactly the size gap. The concepts also differ: ACS includes non-ACA plans and misreported coverage, and it uses family income.
- So the levels cannot say whether the model's base is too low (rival c) or its enhanced level too high (rival a). ACS under-65 direct purchase is about twice CMS effectuated enrollment, so the concept wedge is plausibly large.

## What it means

- **Hypothesis 2 (high-income entry).** Status unchanged: tested, leading, not settled. It loses its ACS observation. The age test's unregistered 7x-to-18x gap used the same direct-purchase-only instrument, which the registered capture check now labels measurement-limited. On held-out 2022 the gap replicates at 6.8x, but the instrument cannot carry it. Hypothesis 2 rests on the PY2024 stock test (18.9% vs 7.3% at 400%+), against the passed expiration contrast (E1).
- **Employer-offer response.** It is about a third of PROMPT's 400%+ coverage change: 2.22 points with it, 1.48 without. That is worth knowing for any later change to high-income entry.
- **The ACS line on size is closed** as uninformative. This result triggers no change to preferences. No parameter, default or fixture changes. D34 stays open.

## Next

- **Rival (c), if cheap.** A same-concept check on the current-law level: PROMPT's current-law 400%+ marketplace count against the PY2026 OEP count of 1.07M. A model count above 1.07M rejects rival (c); a count below it is ambiguous because of inertia.
- **Then queue item 1:** the below-400% credit per enrollee ($3.31B).
- **Optional diagnostic, not pre-registered:** the bound-minus-primary change by overlap type and income band. Run it only if the 2.6 is ever to be cited, and fix its reading rule in advance.

## Addendum, 2026-12-07: PY2026 current-law level check (rival c), descriptive and post hoc

This is not a test, and it uses no new run. Base file v4 maps enrollees' projected income onto the PY2026 OEP distribution within each state group, and it places all unknown-income selections (`FPL_OTHR`) above 400% (`base_file/R/11_marketplace_adjust.R:105-107`).

- **The share is set by construction.** The model's current-law share at 400%+ is 10.4%. That sits at the OEP upper bound of 9.45% of under-65 selections (51 states) because of the mapping.
- **The count gap is an allocation artifact.** The model's count is 1.52M against 1.07M reported. The gap comes from the allocation, not from behavior.
- **The total level is CBO's.** It is 14.6M modeled on-exchange, against 18.8M under 65 paid in February 2026, and it applies to every band.
- **Neither form of rival (c) can be tested here.** OEP cannot test (c). The ACS form of (c) remains a question about the gap between the two coverage concepts.

Reviewer2 ruling 13 withdrew the ruling 12 rule ("a model count above 1.07M rejects (c)") as ill-posed. The mapping fixed its outcome: with `FPL_OTHR` spread in proportion, the model count would be about 0.71M [Reviewer2 arithmetic]. The figures used here are from the 51-state OEP file, not E1's 47-state table.
