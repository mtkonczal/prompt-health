# CBO 56620, Policies to Achieve Near-Universal Health Insurance Coverage (October 2020)

File: `references/cost_estimates/56620_near_universal_coverage_options_2020.pdf` (38 PDF pages). Text extract: `references/text_extracts/56620_near_universal_coverage_options_2020.txt`. Read in full, with the design and Approach 1 sections (where our model could apply) read closely; Approaches 2-4 (large public program, universal subsidies, single payer) read for statements about behavior and premiums only, since single payer is out of scope (owner exclusion covers the single-payer papers, not this one). Reader: Claude Opus 5.5, 2026-11-28.

**Page convention:** printed page = PDF page - 4 (PDF p5 = printed 1). Cited "p. printed (PDF n)".

**No budget or coverage estimates in this report** (p. 13, PDF 17: "The report also does not include estimates of the budgetary effects of any of the approaches"). Confirms `score_matching_inventory.md`: no target.

## (a) Verbatim quotes (methodological)

- p. 1 (PDF 5): near-universal = "close to 99 percent of citizens and noncitizens who are lawfully present in this country were insured either by enrolling in comprehensive major medical coverage or by receiving automatic coverage through a default plan."
- p. 8 (PDF 12): "CBO considers people who are not enrolled in such a plan or program to be uninsured—even if they are eligible to immediately enroll in a plan or government program that would pay for any previously incurred health care expenses retroactively upon enrollment. For example, people who are eligible for but not enrolled in Medicaid have an implicit protection against high-cost medical events ... However, CBO still classifies those people as uninsured."
- p. 10 (PDF 14), Figure 1 notes: "CBO classified uninsured people into mutually exclusive groups on the basis of the most heavily subsidized option available to them or the primary reason they were ineligible for subsidized coverage. CBO's estimates of the number of uninsured people and their options for coverage were drawn from its health insurance simulation model, HISIM2". Note b: "A small number of people in this group were self-employed and could receive a subsidy by deducting their premiums".
- p. 10-11 (PDF 14-15): "About two-thirds of the 30 million uninsured people under the age of 65 had access to some form of subsidized coverage but were not enrolled ... 17 percent were eligible for Medicaid or CHIP; 19 percent were eligible for subsidized coverage through the marketplaces ...; and 31 percent had access to coverage through an employer. Most of those people could have purchased health insurance that cost less than 10 percent of their income, but fewer people had an option that cost less than 5 percent of their income. Those people lacked health insurance coverage because they did not consider it to be worth the cost or because of the complexities of the enrollment process, among other reasons."
- p. 6 fn 3 (PDF 10): "Eligibility for premium tax credits in coverage year 2019 was based on poverty guidelines for 2018. In 2018, the FPL was $12,140 for a single person, and that amount increased by $4,320 for each additional person in a household."
- p. 14 (PDF 18): "many people may not be aware that they are eligible for Medicaid or CHIP, or that the presumptive and retroactive eligibility policies exist."
- p. 20 (PDF 24): "The default plan probably would draw a less costly group of people than the current nongroup market because, on average, those who do not enroll in coverage tend to spend less on health care."
- p. 6 (PDF 10) on removing the firewall: "Removing the employer firewall without imposing additional penalties or requirements on employers to offer generous coverage probably would lead some low-income people who currently receive employment-based coverage to switch to subsidized coverage through the nongroup market if they had the option of paying a lower premium. In addition, some employers might discontinue offering coverage".
- p. 23 (PDF 27) on a public option: gross premiums might fall "if the public option had lower costs—because of lower provider payment rates or administrative costs, for example ... [or] have higher premiums if it operated less efficiently, used ... [or attracted] enrollees who were less healthy in ways that were not [compensated]" (the sentence spans columns; read on the page, fragments joined here; wording between brackets is UNVERIFIED reconstruction across the column break).
- p. 24-25 (PDF 28-29): eliminating the firewall: lower-income workers "would be the most likely to choose" subsidized coverage; "Employers with [mostly higher-income workers would likely continue to offer] insurance even in the absence of the firewall" (column break; bracket UNVERIFIED); "Altogether, employers probably would have fewer incentives to offer coverage once the employer firewall was eliminated, but the number of employers that changed their offerings would depend on the generosity of the premium subsidies available to their workers."

## (b) Numbers

| Value | Units | Year | Page | Stated / derived |
|---|---|---|---|---|
| Uninsured under 65: ~30M (12%) | million | 2019 | 10 | stated |
| Eligible for subsidized coverage 20.0M (67%): ACA-expansion Medicaid 2.2M (7%); otherwise Medicaid/CHIP 2.9M (10%); marketplace 5.5M (19%); ESI 9.4M (31%) | million | 2019 | 10 Fig. 1 | stated |
| Not eligible 9.8M (33%): not lawfully present 4.0M (13%); <FPL non-expansion 3.2M (11%); income too high 2.6M (9%) | million | 2019 | 10 Fig. 1 | stated |
| 2018 FPL $12,140 + $4,320 (used for 2019 PTC) | dollars | 2018 | 6 fn 3 | stated |
| 2019 single filing threshold $12,200 | dollars | 2019 | 6 fn 3, 17 | stated |
| Affordability threshold 9.78% (2020); applicable percentage range 2.06% to 9.78% | percent | 2020 | 4 note a; 10 | stated |
| 400% FPL: $48,560 single, $100,400 family of four | dollars | 2019 | 18, 21 | stated |
| Premium-equivalent tax example: ~$5,700 for a 40-year-old just above 400% FPL; ~12% of income at 400%, ~8% at 600% | | 2019 | 18 | stated |
| Average bronze deductible ~$6,300; gold ~$1,300 | dollars | 2019 | 9 | stated (KFF) |

## (c) Methodology relevant to us

1. Uninsured classification by "most heavily subsidized option available"; HISIM2 is the source of the uninsured-by-option breakdown.
2. Eligible-but-unenrolled Medicaid people are uninsured.
3. Behavioral statements (qualitative): removing the firewall moves low-income workers to subsidized nongroup coverage and reduces employer offering depending on workforce income mix; a default plan's population is healthier than current nongroup enrollees; a public option's premium depends on payment rates, admin costs and risk selection.

## (d) NOT STATED

1. Any elasticity, take-up rate, or coverage estimate for any approach.
2. How HISIM2 would model a default plan or public option (no structure).

## (e) Conflicts and confirmations vs our plan and code

1. **No target** (confirms `score_matching_inventory.md`). LOW.
2. **Uninsured eligible for ESI = 31% of uninsured (9.4M, 2019)**: a base-year composition check (vintage 2019) for the uninsured pool our model starts from; relevant to the Phase 4 entrant mix and firewall work. LOW-MEDIUM diagnostic.
3. **PTC uses prior-year poverty guidelines** (p. 6 fn 3: 2019 coverage on 2018 guidelines). Confirms that `poverty_line_2025()` (`choice_model/R/00_params.R:497-501`) is the correct schedule for 2026 coverage, and complements the 62539 note's point that CBO's reporting tables use the coverage-year guideline. LOW (confirmation).
4. **Firewall removal and employer response depend on workforce income mix** (p. 24-25): same mechanism as the synthetic-firm paper; supports finding 1 of the 57431 note (our wage-band cells cannot mix incomes within a firm). For Module A cliff/firewall redesigns this channel matters. MEDIUM (Phase 4 / Module A design).
5. **Public option premium drivers** (payment rates, admin costs, selection) match NewPath §7 Module D's grid axes (premium discount, preference, risk pool, employer access). LOW (confirmation).
6. **"Did not consider it worth the cost or ... complexities of the enrollment process"** (p. 11): CBO attributes non-take-up partly to frictions, which in our model live in the shifters; consistent with D30's treatment. LOW.
