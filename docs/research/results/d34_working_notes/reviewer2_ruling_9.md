# Reviewer2 ruling 9: ACS age-by-income test results

2026-12-07. Read the decisions file (addendum and model JK result), the expectations, the post-commit diff, the log and all eight output CSVs. No R run. Figures marked [R2] are my arithmetic from the CSVs, post hoc.

## Script fix: agree, no arithmetic change

`se` is the same expression wrapped in `setNames(..., names(full))`. `se_paired` now builds the same k x 81 matrix before subtracting column 1; column-major recycling of a length-k vector gives the same result, and the k = 1 case no longer errors. Unnamed vectors fail on name indexing, so nothing was computed before the fix. **Must do:** commit the fix with a dated one-line implementation note in the decisions file before the memo, and give the run's script hash in the memo.

## 1. Verdicts: agree

A1: diff -0.00089, combined SE 0.00997, interval [-0.0173, 0.0155] inside ±0.05: **pass** (ACS-only [-0.0041, 0.0023], pass). Both years pass on their own. Vintage note correct as registered: the model is biased older, which cannot turn this pass into a fail high. A2: 148,598 / 360,026 = 0.413, combined SE 0.0800, [-0.057, 0.206] crosses +0.10: **inconclusive**; precondition met (increase 90% CI [245k, 475k]). Missing POVPIP cannot flip A1: even with all 1.50M missing-POVPIP primary direct purchasers in 2023-24 counted at 400%+, the ACS share is 0.324, diff +0.028, upper end +0.045 [R2]. Cosmetic: label the A2 years "2019 to 2023", not "2023+2019". Scorecard: A1 expectation hit; A2 expectation (pass) not confirmed, not a miss.

## 2. "Too old" (H1): partly agree

The conflict is mostly population, not noise. In the primary window, 213k of the 360k increase (59%) is population growth, all of it under 50 (0-18 +55k, 19-34 +52k, 35-49 +94k, 50-64 -14k). The model's net change holds population fixed, so the raw ACS shares (0.25 to 0.34 in three variants) mix demographic growth with take-up. Holding 2019 population fixed, the rate effects are 163k at 50-64 and near zero elsewhere, concentrated at 55-64 (81k and 74k, each about 5 SE). Both readings carry known biases in opposite directions. The raw variants are biased young by population growth. The age-standardized share (0.895) is biased old by 2023 prices and early retirements at 55-64, both registered. Its delta interval is also too narrow: the denominator has a CV of 35%, so a Fieller interval would be wider and asymmetric.

**Miss to report:** the decisions file and expectations said population aging would *raise* the observed 50-64 share. It lowered it: the 50-64 population at 400%+ fell by 0.16M while the under-50 population rose by 3.2M.

**Lead with** the registered verdict (inconclusive), then the decomposition, which explains the split. Do not lead with A2 2019-2024 (0.252, tight interval). It is the most contaminated variant: the 2023-to-2024 step added 588k, only about 90k of it at 50-64, and the ACS weighted total rose 5.2M in one year. Note that 450% (0.508) does not fit the "model older" pattern. **Cheapest check:** run the existing `decomp_a2()` for 2024 vs 2019 and for the bound universe (post hoc, descriptive). If their population effects are also young and large, the raw "model older" signals are explained.

## 3. Band composition: agree it is reportable, as a registered descriptive with no verdict

Bands were registered as reported for both endpoints. The intervals exclude zero widely: 0-18 +7.2 points [5.8, 8.6], 19-34 -4.7 [-6.2, -3.2], 35-49 -2.4 [-3.7, -1.2]. The memo must say that A1 passes on the 50-64 share only, and that the age mix below 50 differs. Leading explanations, in order: (a) income unit. A non-dependent adult child aged 19-25 living with parents has the parents' POVPIP, so ACS places them at 400%+, but their own tax-unit MAGI places them lower in the model. This alone would leave the model short at 19-34. (b) Insurance-unit construction. The model covers children with their parents' unit choice (current-law marketplace base at 400%+ is 34% children), while in ACS some of these children hold ESI or CHIP and drop out of the primary universe. This links to H3, which has an uncosted error for insurance units spanning tax families, more than to H1. Family pricing matters for dollars only if units with children carry a large share of 400%+ credits; the trace says units whose oldest member is 50-64 carry 82%. **Cheapest checks:** in ACS 2023-24, the share of 19-34 direct purchasers at 400%+ who are adult children of the householder (`RELSHIPP`); in the model, the share of 400%+ credit dollars in units with children.

## 4. Level observation: partly agree. Report it, labelled; H2 status unchanged

The memo may report it in a separate section headed "Unregistered descriptive observation (post hoc, no verdict)", never in the headline. Suggested wording: "The model's enhanced-minus-current-law change in individual coverage at or above 400% FPL is +2.61M on a current-law base of 4.68M (+56%). In ACS, under-65 direct purchase at or above 400% rose by 0.36M from 2019 to 2023 (+4.8%), of which 0.15M (SE 0.06M) was a change in rates at the 2019 population (6.81% to 6.94%). These are not comparable as a test." Required caveats:
- Not a policy contrast: the pandemic, labor-market changes and moves between ESI and individual coverage all fall in the window.
- Price vintage: 2023 benchmarks are about 30% below 2026, so far fewer people at 400%+ are eligible for a credit at 2023 prices, especially younger people. This biases the ACS change down, possibly a lot.
- ACS direct purchase includes non-ACA and off-exchange plans: 7.85M in 2023, against 1.56M observed on-exchange 400%+ selections in PY2025. Switches between non-ACA and ACA plans net to zero in ACS.
- Income is POVPIP family income rather than tax-unit MAGI, and coverage is measured at the interview.
- The comparison was chosen after seeing the results.

It must also be set beside E1 (registered, administrative), where the model's 400%+ response was 1.4 to 2.5 times the observed decline. The ACS gap implies roughly 7x (raw) to 18x (rate effect). Until that tension is reconciled, the ACS gap points more to measurement than to the model. **Tracker:** add the observation to H2's evidence as "unregistered, consistent in direction with the stock test"; status unchanged. **Cheapest pre-registerable follow-up:** ACS 2019 to 2022. 2022 is unread, a full enhanced year, before the unwinding and the Vintage 2024 population controls. Endpoint: the age-standardized change in the under-65 individual-coverage rate at 400%+, in points of population, against the model's enhanced-minus-current-law change in the same rate (on- plus off-exchange, annual FPL). Use a ratio band as in E1, with the vintage bias registered as pushing the ACS change down, and disclose that 2019 and 2023 were seen. The clean held-out version is ACS 2025 to 2026, available about September 2027. CMS OEP 400%+ counts before ARPA are a weaker cross-check, because most 400%+ enrollees then did not report income (`FPL_OTHR`); bound the change between the reported 400%+ change and the change in reported 400%+ plus `FPL_OTHR`.

## 5. Also in the memo

- The A2 SE is large because the increase is small relative to the stock (0.36M on 7.5M; the denominator has a CV of 20%).
- Missing POVPIP: 0.66M, 0.70M and 0.80M primary direct purchasers a year, about two-thirds aged 19-34. Excluding them biases the ACS 400%+ group older relative to the model's tax units; this is bounded above for A1.
- A1 by year: the ACS 50-64 share fell from 0.361 in 2023 to 0.346 in 2024 (about 3.7 SE). Report it, and do not interpret it.
- No outcome changes a parameter or default (registered).
