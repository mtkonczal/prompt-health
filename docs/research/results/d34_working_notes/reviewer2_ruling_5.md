# Reviewer2 ruling 5: state-level paid-enrollment contrast results

2026-12-07. I reviewed the protocol (`bf5d5ef`), the addendum and script (`aa4a331`), `results/aca_ptc_reconciliation/state_contrast/*.csv` and the uncommitted draft memo. Figures marked **[R2]** are my own arithmetic on `state_table.csv` and `s2_residuals_descriptive.csv`: weighted IV slopes, weight shares and leave-one-out estimates, computed in Python. They are post hoc and descriptive. I ran no R.

## Verdicts

The verdicts stand as registered: **S1 pass** (R 2.21 [2.16, 2.26]) and **S2 inconclusive** (IV 0.467 [0.10, 0.83]). The weak-instrument rule is met (F 116, split-half r 0.87), and the restated data edition is byte-identical to the file on hand. Both expectations were hits.

## Fragility of S2 that the memo must report

- **IV direction.** The IV estimate depends on which half instruments the other. Using half A instrumented by half B gives **0.318**, which is the `iv_reverse_slope` already in `s2.csv`. Half B instrumented by half A gives 0.467. My design did not specify a direction or a symmetric estimator. That was my miss. Report both and give the point estimate as 0.32 to 0.47. The verdict is unchanged.
- **Leverage [R2].** Inverse-variance weights concentrate on TX (20% of weight) and FL (14%). Six Southern HealthCare.gov states that have not expanded Medicaid (TX, FL, MS, SC, GA, TN) carry about 51%. Dropping TX alone moves the slope to **0.07 to 0.22**, depending on IV direction. The unweighted slope is 0.11. The point estimate is therefore mostly a TX and FL result.

## The two-component regression is overstated: do not use it for hypothesis status

1. **The c_lo slope of about 1.1 does not mean there is no muting below 400%.** The intercept is free (-0.076), so the slope is not a level ratio. In levels, the observed decline in included states is 13.2%, while the mean model contribution below 400% is about 0.2, a ratio of about 0.65.
2. **Errors in variables.** Both components come from the same noisy state samples and enter by OLS without instruments. The 400%+ component rests on 10 to 40 expected CPS persons per state, so it is the noisier of the two and is attenuated toward zero. Shared denominator noise also makes the two components' errors correlated. A null on c_hi with an inflated c_lo is what measurement error alone would produce.
3. **A confounder correlated with c_lo.** States with more enrollees at 100-150% lost more than the model predicts (residual correlation +0.43; the 400%+ share's -0.30 is largely the same fact). That is where improper or phantom $0-premium enrollments were concentrated. Such people stop paying once a premium appears. That is a real effect of expiration, but it is not coverage, and a CPS-based model cannot reproduce it. TX and FL carry the weight.

**Ruling.** The two-component result and the residual correlations are consistent with an over-response at high income, but they do not support it. If the team wants to keep them, add a split-half IV version, instrumenting each component with the other half, and a version that excludes TX, both labeled descriptive.

## Hypothesis moves

- **H8 (below 400%): do not move it to "not supported."** Use: "partly tested; in paid enrollment the level is within the first-year band (a weakened pass), so most of the 8x open-enrollment gap was muting." Three reasons:
  - With the band at [1, 3], the test cannot detect a 10% to 30% over-response. D34's below-400% count term, $2.32B at about $6,200 each, is roughly 0.4M people, or about 10% of the model's 4.15M below-400% entrants.
  - R = 2.2 against CBO's implied first-year R of about 1.7 is consistent with a model that is about 1.3 times too large.
  - The below-400% credit term ($3.31B) is untouched by every enrollment test so far.
- **H2 (high-income entry): it stays leading, but with no new support.** Remove "new descriptive support." The memo's link to the stock test and the reconciliation is fine as context.

## Next step: ACS age by income, not a registered high-income gradient test

- **Why not a gradient test now.** A state-level high-income gradient test would reuse data the team has now seen, and the model's per-state 400%+ samples are too small. A within-band state slope from the OEP state PUFs would be held out, but it would be just as noisy.
- **ACS PUMS: held out, with a joint age-by-income distribution and a large sample.** It addresses the larger part of the high-income dollar gap, the credit-per-entrant term ($6.34B), which is driven by age.
- **Register two endpoints:**
  1. **Stock:** the age 50-64 share among direct purchasers under 65 at or above 400% of poverty (POVPIP), in ACS 2023 and 2024. Compare it with the model's enhanced stock on *annual* FPL.
  2. **Change:** ACS 2019, before ARPA with the 400% cliff, against ACS 2023, enhanced credits. Measure the age composition of the increase in direct purchase at or above 400%, and compare it with the model's entrant own-age share (51% aged 50-64). This is the only observed contrast that tests "too old."
- **Caveats to register.** Direct purchase includes off-exchange and non-ACA plans, and there is no marketplace flag. Exclude people who also report ESI, or bound them. POVPIP uses family income, not tax-unit or HIU income. 2020 to 2023 Medicaid continuous enrollment and the pandemic affect the change endpoint. Before anything else, check that ACS has not entered the v4 build.

No parameter or default changes. D34 stays open.
