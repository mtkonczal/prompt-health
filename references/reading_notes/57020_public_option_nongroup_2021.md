# CBO 57020, A Public Option for Health Insurance in the Nongroup Marketplaces: Key Design Considerations and Implications (April 2021)

File: `references/single_payer_public_option/57020_public_option_nongroup_design_2021-04.pdf` (39 PDF pages; printed page = PDF page - 4 from chapter pages on; cited by PDF page). Extract: `references/text_extracts/57020_public_option_nongroup_design_2021-04.txt`.

> **Provenance (Reader, 2026-11-28; review tier C):** read by the Reader in this window with a targeted pass over every sentence containing numbers or modeling/behavioral statements (premiums, payment rates, enrollment, selection, benchmark, employer, federal outlays), under the owner's low-token shortcut; descriptive design chapters were not read line by line. Quotes machine-checked against the extracts. **No coverage or budget estimates in the report** (design options only).

## (a) Verbatim quotes
- PDF p.7: "A low-premium public option would have the largest effect on the uninsured rate of people who are ineligible for marketplace subsidies because their income is above 400 percent of the federal poverty guidelines"
- PDF p.13: "The availability of a public option could have a pronounced effect in the smallgroup market, because the decision of small employers to offer health insurance is more sensitive to premiums than that of large employers."
- PDF p.13: "The Congressional Budget Office expects that if the public option was offered by employers in the group market at premiums below current private premiums, employers would increase wages, which would increase taxable compensation and, in turn, federal tax revenues."
- PDF p.15: "In CBO’s projections for 2020 to 2030, Medicare’s payment rates grow by 2.3 percent per year for hospitals and by 0.3 percent per year for physicians, while commercial payment rates increase by 4.2 percent per year for hospitals and by 2.9 percent per year for physicians."
- PDF p.16: "Administrative costs in the nongroup market accounted for an average of 17 percent of total premiums from 2015 to 2018."
- PDF p.16: "CBO estimates that in 2020, administrative costs accounted for 8 percent of total spending for Medicaid, 2 percent of Medicare’s fee-for-service (FFS) program spending, 7 percent of all spending for Medicare (including spending for FFS, Medicare Advantage, and Part D), and 12 percent of private plans’ spending, on average."
- PDF p.18: "It could use the Medicare fee-for-service rates, a multiplier of Medicare rates, or a new fee schedule."
- PDF p.31: "attracted healthier enrollees and did not participate in risk adjustment, the public option’s premiums would be lower, and private insurers’ premiums higher, than they would be without such selection."
- PDF p.32: "If the public option entered a marketplace in the silver tier and offered the lowest or second-lowest premiums in that tier, the benchmark premium and subsidy would fall (see Figure 3-1). If the public option entered a marketplace with premiums that were higher than those of the second-lowest-cost silver plan, the subsidy would not change unless competition from the public option or the change in the mix of enrollees’ health status caused the lower-premium private insurers to reduce their premiums."
- PDF p.34: "In 2019, that group accounted for an estimated 9 percent of the uninsured population, or 2.6 million individuals."
- PDF p.34: "Even if the public option offered lower premiums than private plans, its entry into the nongroup market would have only a limited effect on the coverage rate of people with income less than 400 percent of the FPL who are currently uninsured but eligible for subsidies."
- PDF p.36: "The effect that the establishment of a nongroup public option would have on federal spending and revenues would depend primarily on how it affected the premiums of the benchmark plan and on the number of people who were eligible for subsidies who ultimately purchased insurance through the marketplaces."

## (b) Numbers
| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| 2.3 percent; 0.3 percent; 4.2 percent; 2.9 percent | annual payment-rate growth: Medicare hospital, Medicare physician, commercial hospital, commercial physician | 2020-2030 projection | | 15 | stated |
| 17 percent | nongroup administrative share of premiums | 2015-2018 | | 16 | stated |
| 8 percent; 2 percent; 7 percent; 12 percent | admin share: Medicaid, Medicare FFS, all Medicare, private plans | 2020 | | 16 | stated |
| 120 percent or 150 percent | example multipliers of Medicare FFS rates | | | 18 | stated |
| 5.4 percent; 16 percent | SLCSP reduction if United Healthcare had entered all FFMs with 16 percent share (cited research) | 2014 | | 11 | stated |
| 11.1 percent | benchmark lower if all individual-market insurers sold in every rating area (cited research) | | | 11 | stated |
| 22 percent | enrollees in counties with one or two insurers | 2021 | | 11 | stated |
| 9 percent; 2.6 million | uninsured above 400% FPL without ESI access | 2019 | | 34 | stated |
| 19 percent; 5.5 million | uninsured, subsidy-eligible below 400% FPL | 2019 | | 34 | stated |
| 11 percent; 3.2 million | uninsured below FPL in non-expansion states | 2019 | | 35 | stated |
| 13 percent; 4.0 million | uninsured not lawfully present | 2019 | | 35 | stated |

## (c) Methodology relevant to us
- Effects flow through two channels: the benchmark (SLCSP) premium and hence subsidies, and enrollment of the subsidy-eligible; the largest coverage effect is on unsubsidized people above 400% FPL (pre-ARPA schedule).
- Public-option premium depends on payment rates (Medicare-based or multiples), administrative costs, network breadth and care management, risk selection and whether it joins risk adjustment.
- Employer channel: small-firm offers more premium-sensitive; lower group premiums raise wages (fixed total compensation, same as 53571).

## (d) NOT STATED
Any elasticity, take-up rate, premium discount, or coverage/budget estimate; how HISIM2 would represent a public option (as a new alternative, a tier, or a premium change).

## (e) Conflicts / confirmations
1. Confirms NewPath Module D's grid axes (premium discount from payment rates and admin costs; public-plan preference/network; risk pool and risk adjustment; employer access) and its emphasis on the benchmark-SLCSP channel as the main federal-cost mechanism (PDF pp.31-32, 36). MEDIUM (confirmation; no numbers to calibrate).
2. Payment-rate growth differentials (Medicare vs commercial, PDF p.15) are a usable input for Module C/D price-ratio paths (currently "exogenous ... bracketed" in NewPath). MEDIUM.
3. Uninsured composition 2019 (2.6M above 400% without ESI; 5.5M subsidy-eligible; 3.2M gap; 4.0M not lawfully present) matches 56620's Figure 1; a base-year check of the uninsured pool. LOW.
4. Wage pass-through when employer premiums fall (PDF p.13) confirms the fixed-total-compensation rule for Phase 4. LOW (confirmation).
