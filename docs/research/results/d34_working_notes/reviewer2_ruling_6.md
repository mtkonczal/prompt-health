# Reviewer2 ruling 6: ACS age-by-income test pre-registration

2026-12-07. I reviewed the uncommitted `aca_acs_age_test_decisions.md` and `aca_acs_age_test_expectations.md`, `acs_feasibility.md` and `acs_test/model_side.csv`. I read no ACS values.

**Verdict: approve with changes.** The provenance check, universe, primary and bound definitions, replicate-weight intervals, margins and age standardization are sound. Make the changes below before commit.

## Required changes

1. **Compute and disclose the model analogs as defined, before ACS is read.** A1 and A2 call for individual coverage on- and off-exchange, on annual FPL, under 65. Every disclosed model value (0.386, 0.485, 0.281) is on-exchange only (`acs_feasibility.md` section 3). A2 is defined as the **net** enhanced-minus-current-law change by age, so do not use the proportional entrant allocation (0.485) as the A2 analog. On-exchange only, the net-change share is about 0.49, from 0.640 × 0.386 × 5.853 / (5.853 − 2.890); give the exact value. Compute the combined on- and off-exchange values, commit them with the protocol and report the on-exchange values beside them.
2. **Register the direction of the price-vintage bias for each endpoint.**
   - **A1:** the model runs at 2026 benchmarks, about 30% above 2023-24. Above 400%, a positive credit reaches older people first, so higher prices add older enrollees. That biases the model *older* than ACS. A fail high is weakened; a pass or fail low is robust.
   - **A2:** at 2023 prices the observed ARPA increase above 400% is more concentrated among older people than it would be at 2026 prices. A second force pushes the same way: early retirements among 55-64 year-olds from 2020 to 2023, unrelated to ARPA. Both push the ACS increase *older*. A pass and a fail low are weakened; a fail high is robust.
   - State these directions in the decisions file and apply them in the interpretation rules.
3. **Specify the A2 variance.** The 2019 and 2023 ACS are independent samples, so do not pair replicate *r* across years. For each year, compute the replicate variances of the age-band and total counts. Sum them across years for each increase, then use the delta method for the share, including the covariance between the 50-64 increase and the total increase within each year. A per-replicate A2 that pairs years is acceptable only as a cross-check.
4. **Add a threshold sensitivity, with no verdict.** `POVPIP` uses official Census thresholds and family income, while the model uses HHS guidelines and tax-unit MAGI. Report A1 and A2 at cutoffs of 350% and 450% on both sides. Disclose the model values at those cutoffs before reading ACS.
5. **Add more sensitivities, with no verdict:** A2 for 2019 to 2024 (also an enhanced year), and A2 on the bound universe (any direct purchase).
6. **Correct the interpretation rule for A1 and A2 both passing.** Replace "credit per 400%+ entrant is high for real reasons" with "age composition does not explain the high credit per entrant above 400%." Benchmark level, family pricing and income concept remain untested, so a pass does not validate the credit.

No parameter or default changes. D34 stays open.
