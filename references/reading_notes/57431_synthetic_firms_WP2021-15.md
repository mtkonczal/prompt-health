# CBO Working Paper 2021-15 (pub. 57431), Data and Methods for Constructing Synthetic Firms in HISIM2 (Goodman, Hopkins, Minicozzi, Molloy; December 2021)

File: `references/model_docs/57431_synthetic_firms_WP2021-15.pdf` (47 PDF pages). Text extract: `references/text_extracts/57431_synthetic_firms_WP2021-15.txt`. Read in full (figures are images; their captions and the text describing them were read). Reader: Claude Opus 5.5, 2026-11-28.

**Page convention:** printed page = PDF page - 3 (PDF p4 = printed 1). Cited "p. printed (PDF n)".

## (a) Verbatim quotes (methodological)

- p. 1 (PDF 4): "CBO and the staff of the Joint Committee on Taxation (JCT) estimate that in 2021, about 159 million people under age 65 in the United States (59%) obtained health insurance through their employer or that of a family member." "CBO estimates that small and medium-sized firms (those with fewer than 100 employees) employed 52 million Americans under age 65 (33% of total employment) in 2021." fn 5: "CBO's assumptions regarding the elasticity of firms' offer decisions are based in part on Jonathan Gruber and Michael Lettau, 'How Elastic Is the Firm's Demand for Health Insurance,' Journal of Public Economics, vol. 88, no. 7–8 (July 2004)".
- p. 2 (PDF 5): "A higher-income worker at a firm with mostly lower-income coworkers (who would be newly eligible for the free insurance) might lose his or her offer of employment-based coverage because the policy caused the collective demand for employment-based insurance to decline substantially. Conversely, a higher-income worker at a firm with mostly higher-wage workers (ineligible for the free alternative) would likely retain his or her employment-based insurance offer". fn 8: "In CBO's model, firms make decisions by maximizing an objective function that depends on their employees' willingness to pay for health insurance, the tax benefit of offering employment-based insurance, the switching costs incurred by altering offer decisions from the previous year, and firms' preferences that are unobserved."
- p. 3 (PDF 6): "CBO focuses on age, earnings, eligibility for employment-based insurance, marital status, health care spending, and state of residence when building synthetic firms." fn 12: "the agency's health insurance simulation model is not representative at the state level and cannot be used to generate state-level predictions".
- p. 5 (PDF 8): "by conditioning the selection probability on the size of the firm and whether or not it offers health insurance, CBO ensures that synthetic coworkers will be similar along dimensions affecting demand other than the traits directly chosen".
- p. 8 (PDF 11): W-2s under $5,000 and workers under 18 dropped: "Because ineligible employees do not affect an employer's decision to offer health insurance in CBO's analysis, excluding W-2s for those types of employees from the tax-filing data set has a limited effect on simulations of employers' decisions."
- p. 13 (PDF 16): "an employer with mostly high-income employees is unlikely to change its health insurance benefits in response to changes in the subsidy design for the ACA marketplaces. Even if subsidies were extended to households with higher incomes, those subsidies would probably be worth less than the value of the tax exclusion for higher-income employees. However, an employer might stop offering health insurance if it employed many lower-income workers who could access larger subsidies in the ACA marketplace if they were not offered affordable employment-based insurance."
- p. 13 (PDF 16): "CBO constructs synthetic firms for each of the 86,667 workers in the CPS in three steps."
- p. 14 (PDF 17): "While the agencies did not use industry to distinguish firm types because the CPS sample size is insufficient to allow for doing so, the characteristics used to identify different types of firms capture differences in workforces in different industries". Types via k-means on each firm's joint CDF grid of worker earnings and ages (fn 29), within firm size x offer status.
- p. 16 (PDF 19): coworkers' age, earnings and marital status specified "on the basis of their own age, earnings, and marital status, as well as the size of their firm, whether or not they were offered health insurance, and the type of firm they were assigned." Age bins 18-29, 30-54, 55-64, 65+ (fn 30); 11 earnings bins from <$10,000 to $90,000+ (fn 31); marital status: "unmarried, married to someone who does not have an offer of employment-based insurance, and married to someone who does have an offer" (fn 32); firm size small <25, medium 25-99, large 100+ (fn 33).
- p. 19 (PDF 22): coworkers' spending assigned from HCCI by own age and spending, coworkers' ages, size and offer status; small-group distribution for <25, large-group for 25+; "For firms that do not offer health insurance, selection of coworkers is independent of the coworkers' health care spending."
- p. 20 (PDF 23): "The probability that a particular person in the CPS is sampled is proportional to his or her CPS sample weight. CBO caps the size of synthetic firms at 300 employees." Trait priority: "(1) firm size and offer status, (2) age and earnings, (3) marital status, (4) health care spending, and (5) state of residence."
- p. 20-21 (PDF 23-24): "CBO imputes whether coworkers are eligible for employment-based insurance, because in its analysis, employers do not consider the preferences of ineligible employees when deciding whether to offer health insurance to employees. ... Imputing whether synthetic firms' employees are eligible for employment-based insurance improves HISIM2's simulations of employers' behavior by making employers less sensitive to policies affecting young, low-income employees, who tend to be ineligible for employment-based insurance."
- p. 39 (PDF 42) fn 51: "Willingness to pay for employment-based health insurance is estimated as the difference in a worker's expected utility with that offer and his or her utility without the offer."
- p. 39 (PDF 42): "Modeling firms' behavior in offering insurance or not offering it using only a single worker may result in firms that are too responsive to a narrowly targeted policy that substantially affects only a small number of workers. Using a synthetic firm approach without sufficient variation in firm types may result in firms that are too unresponsive to such a policy that substantially affects only a small number of firms."
- p. 40 (PDF 43): (Medicaid expansion test) "Overall, the naïve approach to evaluating the policy to expand Medicaid leads to the conclusion that the policy would have a large effect on a small group of firms, while the synthetic firm approach reveals that the policy would have a more modest effect on a larger group of firms." fn 52: workers at 100-138% FPL in nonexpansion states have negative WTP for ESI under current law "because an employer's affordable offer would block them from that subsidized marketplace coverage"; with expansion their WTP "shifts from strongly negative to weakly positive."
- p. 42 (PDF 45): (5:1 age rating test) "most firms would see little change in the average willingness to pay because their employees are not concentrated in any specific age group."

## (b) Numbers

| Value | Units | Year | Page | Stated / derived |
|---|---|---|---|---|
| ESI under 65: ~159M (59%) | million | 2021 | 1 | stated |
| Employment at firms <100: 52M (33%) | million | 2021 | 1 | stated |
| Tax data set: 0.4M employers, 13.5M employees (10% sample, all large non-offerers retained) | | 2017 | 7 | stated |
| Firms dropped for bad data employed 8M of 158M | million | 2017 | 7 | stated |
| Employers reclassified as offering to match MEPS-IC: 8.0% (<25), 8.2% (25-99), 1.1% (100+) | percent | 2017 | 9 | stated |
| HCCI: ~45M enrollees, 24M policyholders (~1/4 of ESI enrollees); analysis file 19.1M policyholders, 0.3M group IDs | | 2017 | 11-12 | stated |
| CPS workers with synthetic firms: 86,667 | records | | 13 | stated |
| Firm types: offering 28 (<25), 40 (25-99), 117 (100+); non-offering 33, 9, 14; total 241 | count | 2017 | 16 Table 1 | stated |
| Synthetic firm size cap: 300 | employees | | 20 | stated |
| ~2/3 of synthetic firms single-state (from 55087 p. 30, not this paper) | | | | not in this doc |

## (c) Methodology relevant to us

1. **Firm unit:** each CPS worker gets a synthetic firm (cap 300) built within firm size (<25, 25-99, 100+) x offer status, of a k-means "type" defined on the joint age-earnings distribution; industry is **not** used.
2. **Coworkers mix across earnings:** coworkers' earnings are drawn conditional on the worker's own earnings, firm size, offer status and type, so higher-earning workers can have lower-earning coworkers and vice versa (cross-firm heterogeneity is the point of the method).
3. **Traits that matter for demand:** age, earnings, ESI eligibility, marital status including spouse's offer, health spending (HCCI, small vs large group), state.
4. **Only eligible coworkers' preferences enter the firm's decision;** eligibility imputed from tax data by age, earnings, marital status, size, offer status.
5. **Firm decision uses the average WTP across employees** (with the objective in the 2020 deck: WTP, tax benefit, switching costs, unobserved preferences). WTP = expected utility with vs without the offer.
6. **Elasticity anchored partly to Gruber and Lettau (2004).**
7. Not state-representative.

## (d) NOT STATED

1. Parameter values of the firm objective (weights on WTP and tax benefit, switching costs, disturbance variance).
2. Whether the firm average WTP is weighted (the 2020 deck / spec gives wage-percentile weights; this paper says "averaging the willingness to pay across all employees").
3. Any coverage result from the synthetic-firm method (only WTP distributions).
4. How synthetic firms evolve over the projection period.

## (e) Conflicts and confirmations vs our plan and code

1. **Our offer cells pool workers by own wage band, so coworkers never mix across wage bands; CBO's synthetic firms do mix**, MEDIUM-HIGH for Phase 4. Our module uses coworker CELLS of "firm size class x major industry (A_MJIND) x wage band (annual wages <$30k, $30-70k, $70k+) x state group" (`choice_model/R/11_employer_offers.R:24-30`). CBO's firm types are defined on the joint age-earnings distribution within size x offer status, coworkers' earnings are drawn conditional on own earnings **with cross-firm variation** (p. 13-16), and CBO explicitly chose **not** to use industry (p. 14). In our cells a $70k+ worker's firm WTP is the mean over $70k+ workers only, so a richer marketplace subsidy for low-wage coworkers cannot reach high-wage workers' offers; CBO's own example (p. 2) is exactly that channel ("A higher-income worker at a firm with mostly lower-income coworkers ... might lose his or her offer"). This is a documented structural candidate for the Phase 4 above-400% entrant shortfall (`p4_offer_diag_report.md` item 1: 2.12M vs CBO 3.5M above 400%; drops assigned by cell). **Decision to revisit in Phase 4 design (NewPath §6 task 1-3).**
2. **Caution on the Phase 4 remedy "target drops at workers' own gain"**, MEDIUM-HIGH. `p4_offer_diag_report.md:161` lists as an option "income-weighted offer-drop probabilities (the cell mean dilutes a worker's own gain)". CBO deliberately uses the **firm-average** WTP and argues the single-worker ("naïve") approach makes firms "too responsive to a narrowly targeted policy" (p. 39-40). CBO's dilution is by design; what CBO adds is realistic **heterogeneity of coworker mixes**, not targeting. A CBO-faithful fix is richer, mixed coworker composition (age x earnings types, spouse offer, eligibility weighting), not individual targeting. Flag before Phase 4 design is fixed.
3. **Eligibility weighting of coworkers** (p. 20-21): CBO ignores ineligible employees' preferences, which damps responses to policies hitting young low-income workers. Our cells use holders/eligible workers ("share of wage-and-salary workers 19-64 who hold or are eligible", `11_employer_offers.R:33-35`) for P0; whether dW averages over eligible workers only is not re-checked here. MEDIUM (check in Phase 4).
4. **Spouse's offer and marital status enter firm composition** (p. 16): our cells do not carry marital status or spouse offer; two-offer families have independent drops (`11_employer_offers.R:44-46`). MEDIUM for Phase 4 (family entrant mix).
5. **Firm size classes:** CBO <25, 25-99, 100+ for types; our cells use <100, 100-999, 1000+ from NOEMP. LOW-MEDIUM.
6. **CONFIRMS** WTP definition as the utility difference with vs without the offer (fn 51) and the firewall channel (fn 52: affordable offer blocks PTC, so WTP can be negative), matching `11_employer_offers.R:16-23`. LOW (confirmation).
7. **CONFIRMS** switching costs are part of CBO's firm objective (fn 8), supporting D12/D22's distinction between temporary and permanent responses. LOW-MEDIUM.
8. **Offer gains**: CBO's objective is symmetric in principle (fn 8), consistent with NewPath Phase 4 task 3 (replace the one-way clamp, `11_employer_offers.R:39-42` in the header; `:198` per NewPath). LOW-MEDIUM confirmation.
9. **Elasticity anchor Gruber and Lettau (2004)** (fn 5): an external benchmark for κ (D12, D17) we have not used; checking our implied firm offer elasticity against it is a cheap held-out check. MEDIUM. (I have not verified the paper's numbers here.)
