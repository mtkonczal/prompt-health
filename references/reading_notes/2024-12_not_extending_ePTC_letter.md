# CBO letter to Wyden, Neal, Shaheen and Underwood, December 5, 2024: effects of not extending the expanded PTC on the uninsured and premiums

File: `references/external/other_models/cbo_not_in_cost_estimates/2024-12-05_cbo_not_extending_ePTC_uninsured_premiums_letter_MIRROR_shaheen_senate.pdf` (4 pages). Text extract: `references/text_extracts/2024-12-05_cbo_not_extending_ePTC_uninsured_premiums_letter_MIRROR_shaheen_senate.txt`. Printed page = PDF page. Read in full. Reader: Claude Opus 5.5, 2026-11-28.

## (a) Verbatim quotes

- p1: "CBO expects that not extending the credit will increase the number of people without health insurance and raise the average gross benchmark premiums for plans purchased through the marketplaces."
- p2 (PTC structure): "The credit is calculated as the difference between the benchmark premium (that is, the premium for the second-lowest-cost silver plan available in a region) and a maximum contribution per household, calculated as a percentage of household income and adjusted over time." Pre-2021 criteria: MAGI 100-400% FPL, lawfully present, "not eligible for public coverage, such as Medicaid", no "affordable offer of employment-based coverage".
- p3: "CBO estimates that, relative to extending the tax credits, not extending them—either for a year or permanently—will increase the number of people without health insurance. The agency expects some people will exit the marketplaces and become uninsured because of higher out-of-pocket costs for health insurance premiums."
- p3: "Without an extension through 2026, CBO estimates, the number of people without insurance will rise by 2.2 million in that year."
- p3: "Without a permanent extension, CBO estimates, the number of uninsured people will rise by 2.2 million in 2026, by 3.7 million in 2027, and by 3.8 million, on average, in each year over the 2026-2034 period. (The initial increase is significantly smaller because CBO expects that some people will remain temporarily enrolled after the expanded credits expire at the end of 2025. CBO assumes enrollees would need time to fully respond to the expiration, for example, because of automatic renewal policies.)"
- p3: "CBO expects that healthier-than-average people will exit the marketplaces if the expanded credits are no longer available and, in response, insurers will raise premiums for the remaining enrollees."
- p3: "Without an extension through 2026, CBO estimates, gross benchmark premiums will increase by 4.3 percent, on average, for that year. Without a permanent extension, CBO estimates, gross benchmark premiums will increase by 4.3 percent in 2026, by 7.7 percent in 2027, and by 7.9 percent, on average, over the 2026-2034 period." p4: "the initial increase is significantly smaller because some people will remain temporarily enrolled."
- p3 fn 3: "Because of rounding, the effects of not extending the policy in 2026 appear to be the same as those estimated to occur without a permanent extension. **CBO estimates that a larger number of employers will not offer health insurance in response to a permanent extension than would be the case under a temporary one.**"

## (b) Numbers

| Value | Units | Year | Page | Stated / derived |
|---|---|---|---|---|
| Uninsured +2.2 (one-year non-extension, 2026) | million | 2026 | 3 | stated |
| Uninsured +2.2 (2026), +3.7 (2027), +3.8 average 2026-2034 (permanent non-extension) | million | 2026-2034 | 3 | stated |
| Implied average 2028-2034: (3.8 x 9 - 2.2 - 3.7)/7 = 4.04; range with rounding of the three printed values about 3.96 to 4.12 | million | 2028-2034 | 3 | **derived** |
| 3.8 x 9/10 = 3.42, matching 60437's 3.4M average over 2025-2034 if 2025's effect is zero | million | | 3; 60437 p5 | **derived** (consistency check, not a CBO statement) |
| Gross benchmark premium +4.3% (2026), +7.7% (2027), +7.9% average 2026-2034 | percent | | 3 | stated |
| Implied 2028-2034 average premium effect (7.9 x 9 - 4.3 - 7.7)/7 = 8.4% | percent | | 3 | **derived** |

Baseline vintage: **not stated**. CBO's June 2024 baseline was the latest published before December 2024 (60437 p4 fn names it for 60437); that this letter uses it is my inference.

## (c) Methodology relevant to us

1. **Transition dynamics are part of CBO's scores:** first-year responses are damped because enrollees stay enrolled (automatic renewal). Both coverage and premiums ramp: 2026 is about 55% of later years (derived: 2.2/4.0 coverage; 4.3/8.4 premiums).
2. **Permanent vs temporary employer response:** CBO's employer offer response is larger for permanent policies (fn 3).
3. **Premium mechanism:** healthier-than-average enrollees exit, insurers reprice; the same adverse-selection channel as our premium loop.
4. Ten-year "average" figures in CBO letters mix transition years with steady-state years.

## (d) NOT STATED

1. Baseline vintage.
2. Coverage by source (marketplace, ESI, Medicaid) or by income.
3. Size of the employer response, or the temporary-vs-permanent difference.
4. Net premium effect vs gross (only gross benchmark given).

## (e) Conflicts and confirmations

1. **CONFLICT with the premise of D17 (and D19's refit, which kept the rule): 60437's +3.4M is not a steady-state number**, HIGH. D17 (PROGRESS_PLAN line 431): "β and the permanent κ to CBO 60437 (insured +3.4M, employer -3.5M), because it is the permanent-policy score with full composition, matching a static steady state". 60437 p5 says the 3.4M is "in each year, on average, over the 2025-2034 period"; its Table 1 shows FY2025 outlays of $662M of $274.8B total (so the 2025 coverage effect is about zero; the enhanced credit is in force in 2025 under current law). This letter shows 2026 is a damped ramp year (2.2M) and the 2026-2034 average is 3.8M. Derived: 3.8 x 9/10 = 3.42, so the two letters are consistent with a zero 2025, a ramp in 2026-2027, and roughly 4.0M a year in 2028-2034. The static-model analog of 60437 insured is therefore about 4.0M, not 3.4M, if both letters share a vintage (likely, not stated). Likely implication: β and the permanent κ are fitted to a diluted target, so permanent-policy responses are understated by up to roughly 15% (derived order of magnitude, assuming the employer -3.5M is diluted similarly, which no document states). D25 already divides 60437's cost by 9 to remove 2025, but the coverage targets were not adjusted: an internal inconsistency. **Counterweight:** 61734 (September 2025 vintage, after P.L. 119-21) has a permanent path of 3.5-3.8M for 2027-2035 (from `score_matching_inventory.md:117`, not re-read here), which the model matches held out (+3.64M average, PROGRESS_PLAN line 104). Which vintage is the right steady-state target for a 2026-base model is a decision. **Decision to revisit: D17/D19 fit targets (and D28 bookkeeping of what is fitted vs held out); a refit may follow; reported to the lead immediately.**
2. **CONFIRMS D12 (permanent κ larger than temporary κ)**, MEDIUM. fn 3 states the direction explicitly.
3. **CONFIRMS D22's motivation (a transition layer for timing)**, MEDIUM. CBO attributes damped first-year coverage and premium effects to temporary continued enrollment (auto-renewal). D22's layer is fitted to S.3385; this letter gives a second, permanent-policy path (2.2, 3.7, then ~4.0) usable as a held-out check of the transition layer if the vintage issue is handled.
4. **Premium response:** derived steady-state gross benchmark effect about 8.4% (2028-2034) vs 7.9% decade average; the model's permanent premium response (-6.1% to -7.1%, PROGRESS_PLAN line 104, vs 61734) compares with CBO's steady state, not the average. LOW-MEDIUM; sharpens the premium-gap comparison.
