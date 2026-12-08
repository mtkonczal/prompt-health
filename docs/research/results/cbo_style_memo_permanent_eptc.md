> **PROMPT model estimate. Not a product of the Congressional Budget Office.** This letter follows the form of CBO's cost estimates and letters (`cbo_memo_template.md`) so that its numbers can be read beside CBO's. The estimates are PROMPT v0.1.10 (`d72`), an experimental, unreleased model. Annexes A and B, which compare the model with CBO and assess it, are outside that form. **For the same policy, CBO estimated a deficit increase of $350 billion over 2026-2035 (publication 61734), against PROMPT's $475 billion here; Annex A explains the gap.**

# Budgetary and Coverage Effects of Permanently Extending the Expanded Premium Tax Credit

**Re:** Estimated effects of permanently extending the expanded premium tax credit, and of three alternatives, on the federal deficit, health insurance coverage and benchmark premiums
**Date:** December 8, 2026
**Window:** Fiscal years 2026-2035 (budget); calendar years 2026-2035 (coverage and premiums)

This letter responds to a request from the PROMPT project lead for an estimate, made with the PROMPT microsimulation model, of the effects of permanently extending the expanded premium tax credit (PTC) that was available from 2021 through 2025. The questions were:

- How would a permanent extension change the federal deficit and the number of people with health insurance?
- How would it change benchmark premiums in the marketplaces?
- How would new coverage and credits be distributed by income?
- How would a temporary extension through 2028, and two less generous designs, compare?

The estimates are relative to current law as reflected in CBO's February 2026 projections of health insurance coverage.[^1] PROMPT estimates that permanently extending the expanded credit would increase federal deficits by $475 billion over the 2026-2035 period. The number of people with health insurance would increase by 3.7 million in each year, on average, rising from 3.4 million in 2026 to 4.0 million in 2035.

The estimate assumes the policy is in effect for all of calendar year 2026 and that people, insurers and employers respond fully in that year.[^2] Budget estimates are in nominal dollars by fiscal year; coverage and premium estimates are by calendar year and cover people under age 65.

## Policy

Under current law, people with income from 100 percent to 400 percent of the federal poverty guidelines (FPL) who buy coverage through a marketplace receive a credit that limits what they pay for a benchmark plan to a set share of income, from 2.10 percent to 9.96 percent in 2026. People with income above 400 percent of FPL receive no credit. The expanded credit lowers those shares at every income level, to zero for people with income up to 150 percent of FPL, and caps the share at 8.5 percent of income with no upper income limit. Under a permanent extension the expanded shares are fixed and are not indexed.

**Table 1. Maximum Contribution for a Benchmark Plan, 2026**
Percentage of household income

| Income (percentage of FPL) | Current law | Expanded credit |
|---|---:|---:|
| 100 to 133 | 2.10 | 0 |
| 133 to 150 | 3.14 to 4.19 | 0 |
| 150 to 200 | 4.19 to 6.60 | 0 to 2.0 |
| 200 to 250 | 6.60 to 8.44 | 2.0 to 4.0 |
| 250 to 300 | 8.44 to 9.96 | 4.0 to 6.0 |
| 300 to 400 | 9.96 | 6.0 to 8.5 |
| 400 and above | not eligible | 8.5 |

## Budget Effects

The $475 billion increase in the deficit over 2026-2035 has three parts (see Table 2):

- **Premium tax credits** would rise by $572 billion. People already enrolled would receive larger credits, and more people would enroll.
- **Medicaid and CHIP outlays** would rise by $14 billion. Most of the increase is for children who are already enrolled in Medicaid or CHIP alongside a parent's employment-based plan and whose primary coverage becomes Medicaid or CHIP when the family leaves that plan. The estimate prices them at the full federal cost per enrollee, so it is an upper bound.
- **Revenues** would rise by $111 billion, which reduces the deficit. Some employers would stop offering health insurance, and compensation would shift from tax-excluded health benefits to taxable wages, raising income and payroll taxes.

Over the first five years, 2026-2030, the deficit would increase by $198 billion. Annual costs grow over the decade because premiums and incomes grow and because enrollment in the marketplaces recovers in later years of CBO's baseline.

**Table 2. Estimated Budgetary Effects of Permanently Extending the Expanded Premium Tax Credit**
Billions of dollars, by fiscal year

| | 2026 | 2027 | 2028 | 2029 | 2030 | 2031 | 2032 | 2033 | 2034 | 2035 | 2026-2030 | 2026-2035 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Premium tax credit | 36.4 | 47.1 | 47.6 | 50.4 | 54.0 | 58.5 | 62.8 | 66.7 | 71.7 | 76.4 | 235.5 | 571.6 |
| Medicaid and CHIP | 1.1 | 1.1 | 1.1 | 1.2 | 1.3 | 1.4 | 1.5 | 1.7 | 1.8 | 2.0 | 5.8 | 14.2 |
| Revenues from the shift to taxable wages | 6.9 | 8.6 | 8.6 | 9.4 | 10.2 | 11.3 | 12.4 | 13.5 | 14.4 | 15.6 | 43.7 | 111.0 |
| **Increase in the deficit** | **30.6** | **39.6** | **40.1** | **42.2** | **45.1** | **48.6** | **51.9** | **54.9** | **59.1** | **62.8** | **197.5** | **474.7** |
| *Memorandum: debt service* | | | | | | | | | | | | not estimated |

Sources: PROMPT v0.1.10; `results/cbo_memo/budget_fy.csv`.
The premium tax credit line combines outlays and the reduction in revenues; the model does not separate them. Revenues combine income and payroll taxes, on-budget and off-budget. Fiscal year amounts are 75 percent of the same calendar year plus 25 percent of the prior calendar year, so 2026 holds three quarters of a year of effects. Medicaid and CHIP are priced at CBO's federal cost per enrollee by eligibility group; the value of the tax exclusion per worker grows with JCT's projection.[^3] Payments to the Basic Health Program and section 1332 waiver states are not estimated. Components may not sum to totals because of rounding.

## Coverage Effects

PROMPT estimates that, in each year from 2026 to 2035, 3.7 million more people would have health insurance, on average. By source of coverage:[^4]

- 6.7 million more people would enroll through the marketplaces;
- 0.4 million more would be enrolled in Medicaid or CHIP;
- 0.1 million fewer would buy nongroup coverage outside the marketplaces; and
- 3.3 million fewer would have employment-based coverage.

The marketplace increase is the largest component because lower net premiums draw in people who would otherwise be uninsured or covered by an employer. About 2.6 million workers would lose an employer's offer of coverage in 2026. The decline in employment-based coverage comes from firms that stop offering coverage, because the marketplace option becomes more valuable to their workers, and from workers and family members who leave an employer plan for the marketplace.

**Table 3. Estimated Changes in Coverage Under a Permanent Extension**
Millions of people under age 65, by calendar year

| | 2026 | 2028 | 2030 | 2035 | Average, 2026-2035 |
|---|---:|---:|---:|---:|---:|
| Marketplace | 6.7 | 6.0 | 6.4 | 7.4 | 6.7 |
| Medicaid and CHIP | 0.5 | 0.4 | 0.4 | 0.5 | 0.4 |
| Nongroup outside the marketplaces | -0.2 | * | -0.1 | -0.2 | -0.1 |
| Employment-based | -3.5 | -2.9 | -3.1 | -3.7 | -3.3 |
| **Insured** | **3.4** | **3.5** | **3.6** | **4.0** | **3.7** |

Source: PROMPT v0.1.10; `results/cbo_memo/coverage_cy.csv`. * = between -50,000 and zero.

## Premium Effects

Benchmark premiums in the marketplaces would be 7.1 percent lower, on average, over 2026-2035: 5.1 percent lower in 2026, 8.3 percent lower in 2028 and 6.7 percent lower in 2035. The expanded credit draws healthier people into the marketplaces, which lowers insurers' average costs. The effect is largest in 2028 and 2029, when marketplace enrollment under current law is smallest and the people who remain are, on average, less healthy.

## Distribution by Income

In 2026, 37 percent of the added credits ($17.8 billion) and 32 percent of the increase in the number of insured people (1.1 million) would go to people with income at or above 400 percent of FPL (see Table 4). The credits to that group are large relative to its coverage gain because, under current law, people at that income receive no credit: those who already buy marketplace coverage would receive one, and about half of the group's 3.0 million increase in marketplace enrollment is matched by a decline in employment-based coverage.[^5]

**Table 4. Estimated Effects of a Permanent Extension by Income, 2026**

| Income (percentage of FPL) | Change in insured (millions) | Change in marketplace enrollment (millions) | Change in credits (billions of dollars) | Share of the change in credits (percent) |
|---|---:|---:|---:|---:|
| Below 138 | 0.3 | 0.3 | 2.3 | 5 |
| 138 to 200 | 0.6 | 0.9 | 8.8 | 18 |
| 200 to 400 | 1.4 | 2.5 | 19.6 | 40 |
| 400 to 600 | 0.7 | 1.6 | 10.7 | 22 |
| 600 and above | 0.4 | 1.3 | 7.2 | 15 |
| **Total** | **3.4** | **6.7** | **48.6** | **100** |

Source: PROMPT v0.1.10, static 2026 estimate; `results/grid/grid_static_bands.csv`. At the 2026 inputs used here, the estimated credit per new enrollee above 400 percent of FPL is about 1.9 times CBO's comparable 2024 estimate (about 1.6 times at CBO's 2024 inputs), so the dollar amounts in the two highest bands are the least certain in this letter. Income is annual modified adjusted gross income; eligibility for the credit depends on projected income, so some people in the lowest band receive credits. Changes in credits include larger credits to people who would be enrolled under current law.

## Temporary Extension Through 2028

A version of the policy that expires after 2028 (as in S. 3385) would increase deficits by $114 billion over 2026-2035. In 2028, 4.1 million more people would be insured:

- 5.5 million more would enroll through the marketplaces;
- 0.3 million more would be enrolled in Medicaid or CHIP;
- 0.1 million fewer would buy nongroup coverage outside the marketplaces; and
- 1.6 million fewer would have employment-based coverage.

Benchmark premiums would be 8.9 percent lower in 2028. Following CBO's estimate for S. 3385, the estimate assumes that fewer employers would stop offering coverage than under a permanent extension. As a result, fewer workers would lose an employer offer and become uninsured, and the coverage gain in 2028 would be larger than under the permanent extension (3.5 million) even though the cost is lower. The estimate assumes the policy is in effect for all of 2026 and that no effects persist after 2028.

## Less Generous Designs

Two designs between current law and the expanded credit were also estimated. The **low** design restores the contribution percentages originally set in 2014 (2.0 percent to 9.5 percent), without later indexing, and keeps the 400 percent of FPL limit. The **medium** design sets each percentage halfway between the low design and the expanded credit and extends eligibility to 600 percent of FPL, with contributions capped at 9.0 percent of income above 400 percent. Both are fixed over the decade.

**Table 5. Estimated Effects of Alternative Designs**

| | Low | Medium | Expanded credit |
|---|---:|---:|---:|
| Change in insured, 2026 (millions) | 0.2 | 1.7 | 3.4 |
| Change in insured, average 2028-2034 (millions) | 0.5 | 2.0 | 3.7 |
| Change in employment-based coverage, 2026 (millions) | -0.1 | -2.1 | -3.5 |
| Change in benchmark premium, 2026 (percent) | -0.4 | -2.9 | -5.1 |
| Increase in the deficit, 2026-2034 (billions of dollars) | 32 | 216 | 412 |

Source: PROMPT v0.1.10; `results/grid/` (`grid_results.md`). Budget amounts are by fiscal year; the estimates for the alternatives end in 2034.

The low design's effect grows over time because current-law percentages rise with premium growth while the low design's are fixed. The medium design produces about half of the coverage gain of the expanded credit for about half of the cost, but a larger share of its employment-based decline, because its eligibility above 400 percent of FPL leads some employers to stop offering coverage.

## Timing

Effects in the first year of a policy enacted after insurers set premiums and after open enrollment begins are usually smaller than in later years, and some effects of a temporary policy persist for a year or more after it ends. These estimates include neither: every year is a full-effect year. For a policy enacted in 2027 or later, the first-year cost and coverage effects would be smaller than shown here, and a temporary extension would have some effects after it expires.

I hope this information is helpful.

PROMPT project, model version 0.1.10

[^1]: CBO, *Federal Subsidies for Health Insurance: 2026 to 2036* (February 2026; publication 62539). PROMPT aligns its baseline marketplace and Medicaid enrollment to those projections in each year.
[^2]: CBO's comparable estimates assumed enactment on September 30, 2025 (permanent extension, publication 61734) and December 15, 2025 (S. 3385), with smaller effects in 2026.
[^3]: Methods: `choice_model/README.md`; the federal ledger is `choice_model/R/18_ledger.R`. Medicaid prices are from CBO publication 62539, Tables A-1 and A-2.
[^4]: Changes in coverage are counted by each person's primary source, so the components sum to the change in the number of insured people. People with both employment-based coverage and Medicaid or CHIP are counted as having employment-based coverage.
[^5]: In that income group, marketplace enrollment rises by 3.0 million and employment-based coverage falls by 1.5 million. Eligibility for the credit depends on projected income, so some of the 400-percent-and-above group under current law already receive a credit.

---

## Annex A. Where PROMPT Is Similar to CBO and Where It Differs

This annex is outside the letter's form. It compares the estimate above with CBO's and with how CBO builds its estimates.

### The numbers side by side

| | PROMPT v0.1.10 | CBO | Ratio | What it tests |
|---|---:|---:|---:|---|
| Deficit, permanent extension, 2026-2035 | $475B | $350B (61734) | 1.36 | Held out, but PROMPT's 2026 is a full year |
| Deficit, permanent extension, 2028-2035 | $405B | $294B (61734) | 1.37 | Held out; **fail** |
| Insured, permanent, average 2028-2035 | 3.75M | 3.66M (61734) | 1.03 | Mostly fitted (see below); pass |
| Benchmark premium, average 2027-2035 | -7.3% | about -8.2% (61734, derived) | | Held out; pass |
| Insured, temporary, 2028 | 4.06M | 4.0M (S. 3385) | 1.02 | Largely implied by the fit; pass |
| Marketplace, temporary, 2028 | 5.50M | 6.2M | 0.89 | Held out; **fail, narrowly** |
| Benchmark premium, temporary, 2028 | -8.9% | -9.0% | | Held out; pass |
| Employment-based, temporary, 2028 | -1.65M | -2.1M | 0.78 | Fitted statically to -2.1M; drifts on the path |
| Nongroup outside marketplaces, temporary, 2028 | -0.06M | -0.5M | | Held out; miss |
| Deficit, temporary, credit years 2027-2028 | $75.7B | $60.5-66.1B (S. 3385, two window readings) | 1.14-1.25 | Held out; indeterminate |
| Net cost relative to gross credit cost, 2028-2035 | 0.83 | about 0.81 (60437's ratio, assumed for 61734) | | Inferred, not a test |

All rows were registered before the runs (`cbo_comparison_results.md`, `vintage61734_path_results.md`). **The headline difference is cost: PROMPT's deficit is about 35 to 37 percent above CBO's for the same policy.** CBO does not publish the gross credit cost for 61734. If its offsets are the same share of gross cost as in its 2024 estimate (60437), the gap is in the credit itself, not the offsets; that is an inference, not a test. Coverage and premiums are close.

### Similar

1. **Model structure.** Like CBO's HISIM2, PROMPT is a microsimulation of health insurance units built on the CPS ASEC. It uses nested logit choice for single people and a generalized nested logit for families, reprices nongroup premiums as the risk pool changes, and lets employers drop coverage while holding total compensation fixed, so wages rise.
2. **Counting.** Coverage changes are counted by primary source, so the components sum to the net change, as in CBO's letters.
3. **Baseline and prices.** PROMPT aligns marketplace and Medicaid enrollment to CBO's February 2026 projections each year. It prices Medicaid at CBO's cost per enrollee and grows the value of the tax exclusion with JCT's projection.
4. **Health spending.** Spending is benchmarked, as in HISIM2, to National Health Expenditure Accounts totals and MEPS distributions, at about $6,700 per person under 65 in 2015. The choice model then divides that spending by 1.1253 (D1), a departure from HISIM2.

### Different

1. **PROMPT's behavioral parameters are fitted to CBO's answers; CBO's are not.** The price coefficient (`beta`) and the employer-offer response (`offer_kappa`) are set so the model reproduces CBO's June 2024 estimate of a permanent extension: 3.4 million more insured and 3.5 million fewer with employment-based coverage. The temporary-policy employer response is fitted to S. 3385's -2.1 million. CBO sets its price coefficient from the economic literature. **Agreement with CBO on coverage totals is therefore calibration, not validation.** It is the most important thing to know about the model.
2. **The fit target understates steady state.** CBO's 3.4 million averages in a year with no effect; its steady state is about 3.6 to 4.0 million (D40). PROMPT's fitted price coefficient (8.3e-4) is far below the roughly 2.3e-3 implied by Finkelstein, Hendren and Shepard (2019) for low-income Massachusetts enrollees.
3. **The fitted parameters depend on the input vintage.** Reproducing CBO's coverage totals at CBO's June 2024 schedule and premiums required a price coefficient 61 percent larger and an employer response 36 percent larger (`vintage60437_static_results.md`). The price response is not a stable structural estimate, and the low and medium designs extrapolate it.
4. **Specification departures from HISIM2:**
   - one price coefficient where HISIM2 has two (single and multiperson units);
   - an uninsured bad-debt term that matches neither published HISIM2 version, with its parameter fitted under it;
   - charity-care scaling at all incomes, where CBO's 2021 description limits it to lower-income people;
   - lowest-price bronze and gold plans by state, where CBO used state-average tier prices;
   - employer decisions made by worker wage cells, where CBO builds synthetic firms and uses the firm-average value of coverage (CBO warns that worker-level targeting is too responsive);
   - employers can drop coverage but not add it.
5. **Timing.** Each PROMPT year is a static equilibrium: no first-year ramp and no persistence after a temporary policy ends. CBO handles timing outside HISIM2. PROMPT's 2026 is high relative to CBO's by construction.
6. **Baseline and law vintage.** CBO's 61734 used its August 2025 baseline; PROMPT aligns to February 2026. Of P.L. 119-21's marketplace provisions, PROMPT models only the section 71301 eligibility bar, off by default; the rest enter through the alignment to CBO's enrollment levels.
7. **Ledger scope.** PROMPT does not estimate Basic Health Program or section 1332 pass-through payments (about 5 percent of CBO's deficit in 60437), employer penalties, or other small outlay changes. It does not split the credit into outlays and revenues, holds marginal tax rates at 2026 levels, prices Medicaid at average cost, and converts calendar to fiscal years with a fixed 75/25 rule. CBO's timing convention is not published.
8. **Medicaid mechanism.** CBO attributes its Medicaid gain primarily to fewer employer offers. In PROMPT (measured at the earlier `s14` version, not re-run at `d72`) about 83 percent of the family Medicaid gain is children already enrolled in Medicaid alongside employer coverage whose primary source changes (`p3_dual_convention.md`). Without that reclassification the model's Medicaid gain is about 0.1 million, not 0.5 million.
9. **Base-year marketplace.** PROMPT's 2026 marketplace population is calibrated to CMS enrollment, which includes people CBO estimates overstated their income (2.3 million in 2025, publication 61506). The model does not remove them (D9).
10. **Population and taxes.** PROMPT reweights to the Social Security area population under 65 (283.4 million in 2026). HISIM2 models the civilian noninstitutionalized population (about 275 million), so PROMPT's responses apply to about 3 percent more people. PROMPT computes taxes with PolicyEngine; CBO uses TAXSIM and its own tax-data income adjustments.

## Annex B. Strengths and Weaknesses of the Model

### Strengths

1. **It tracks CBO's coverage and premium paths without refitting.** On the 61734 path for 2028-2035, insured is 3.75 million against 3.66 million and the benchmark premium is 7.3 percent lower against about 8.2 percent. For the temporary extension in 2028, insured (4.06 against 4.0 million) and the premium (-8.9 against -9.0 percent) pass. The premium results are held out but path-dependent: statically the benchmark effect misses (-5.1 against -7.6 percent), and the path reaches CBO's range because the aligned baseline pool in 2027-2029 is small and less healthy. The insured results mostly test drift over time, because the level is fitted.
2. **Cost growth matches CBO.** Credit growth over 2028-2035 is 7.1 percent a year, a narrow pass against CBO's 5.4 to 5.8 percent. An exploratory adjustment that removes the baseline's marketplace recovery gives 5.4 percent, the same as CBO's deficit growth.
3. **The offsets look proportionate (inferred).** Net cost is 83 percent of gross credit cost, against 81 percent if 61734 has 60437's ratio. CBO does not publish 61734's gross cost, so this is not a test.
4. **The cost level brackets CBO.** At CBO's June 2024 premiums and schedule, with parameters refit to CBO's coverage totals at those inputs, PROMPT's credit cost is 10 to 13 percent below CBO's; at actual 2026 inputs it is 36 percent above. Premium levels explain little of the high side: CBO's own revision of its premium projections points to a matched scale near 1.0. Baseline credits under current law in 2026 match CBO's closely ($102 billion against $105 billion).
5. **Other held-out tests.** The family-glitch fix's nongroup, employer and uninsured effects (58313) pass, the employer effect at the edge of its band, though too large a share of the coverage gain comes from the uninsured (0.74 against CBO's 0.44). The uninsured share of people losing Medicaid under work requirements (61837) passes. Medicaid's response to a permanent extension matches CBO (+0.48 million against +0.5 million), but through reclassification of already-enrolled children (Annex A, item 8), not CBO's mechanism.
6. **Process.** Every comparison with CBO is registered before it runs, including the expected mechanism, and misses are reported rather than refit. The default model is frozen behind bit-identity tests.

### Weaknesses

1. **The cost is too high at current inputs.** The ten-year deficit is $475 billion against CBO's $350 billion. The causes are named but not sized: credits per enrollee above 400 percent of FPL, the insured gain rising to 4.0 million by 2035 while CBO's stays near 3.8 million, and, to a small degree at most, 2026 premium levels. The section 71301 eligibility bar is ruled out as a cause.
2. **The income mix of new enrollees is wrong where the policy is most contested.** At CBO's 2024 inputs, people at or above 400 percent of FPL are 35 percent of new enrollees in PROMPT against 51 percent in CBO's estimate, and the credit per such enrollee is 1.56 times CBO's. Table 4's upper-income dollars are where the letter is most likely to overstate. The owner closed this as bounded, not resolved (D34c).
3. **Coverage agreement is built in.** The insured and employer totals are fitted, the fit target understates CBO's steady state, and the fitted parameters move by 36 to 63 percent across input vintages.
4. **Composition misses.** Nongroup coverage outside the marketplaces falls by 0.25 million in 2026 against CBO's 0.5 million, and by 0.06 million in 2028 under the temporary extension. The family-glitch fix's Medicaid effect is 2.2 times CBO's. Under a repeal of the Medicaid expansion, the uninsured share of people losing Medicaid is 0.63, above CBO's implied 0.38 to 0.56. The static 2026 benchmark effect (-5.1 percent) is short of CBO's (-7.6 percent) and reaches CBO's range only on the projection path.
5. **No uncertainty ranges yet.** Every number in the letter is a point estimate from an unreleased model version. Ranges (finish line item 4) are not done.
6. **No timing model.** First-year ramps and persistence after expiry, which drive CBO's early-year and post-expiry numbers, are absent.

### How to read the letter

Read the coverage and premium numbers as close to what CBO's method would produce, partly by construction. Read the dollar numbers as upper-leaning: about a third above CBO's for the same policy, most likely concentrated in credits to people above 400 percent of FPL. Comparisons across designs (Table 5) are more reliable than any single level if the level gap is roughly proportional across designs, which has not been tested; the low and medium designs also extrapolate a fitted price response. Medicaid dollars are an upper bound.
