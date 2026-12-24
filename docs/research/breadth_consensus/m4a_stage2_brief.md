# Review brief: Medicare for America stage 2, plan design, cost and premium

December 23, 2026. Design for your objections before any result is read. Stage 1 is committed (96652bc). Same case: no employer drops, workers held in place, 105.5M people on the public plan, 2026 dollars, long-term care left out. H.R. 10924 text: `/private/tmp/claude-501/s/632647589482/scratchpad/bill/hr10924.htm`, secs. 2203-2206 from line 453.

## What I found in the data

1. **The spending states are private-plan spending for everyone.** They come from a model fit to privately insured people, at private prices, with dental, vision and equipment already in them (`docs/methods.md` 2.5; MEPS services in `base_file/R/health_spending/02_meps_read.R`).
2. **That may be too low for people leaving Medicaid.**

| Medicaid movers | People (M) | Our private-plan spending | Medicaid's total cost per person (ledger) |
|---|---:|---:|---:|
| Expansion adults | 10.3 | $14,200 | $11,100 |
| Other adults | 13.3 | $11,800 | $8,600 |
| Children | 24.1 | $4,900 | $4,900 |
| Disabled | 2.4 | $28,600 | $43,300 |

Repricing our column to Medicare rates cuts it by roughly a quarter to a third. It would then sit below what Medicaid spends for children and the disabled, though Medicaid generally pays providers less than Medicare. Medicaid's column includes long-term care and plan administration. MACPAC's FY2023 Exhibit 19 shows $10,225 of $27,361 per disabled enrollee as long-term care outside managed care.

## Proposed design

| Piece | Main | Beside it |
|---|---|---|
| Cost basis | A: private-plan spending repriced to the bill's rates | B: for Medicaid movers only, Medicaid's actual cost less long-term care, with no price increase. Report both; if they differ a lot, the range is the result |
| Hospital price | 110% of Medicare against employer-plan prices (inpatient 1.10/1.82, outpatient and ER 1.10/2.40) | none |
| Professional price | 1/1.29, plus 30% on half of it (primary care, mental health and other visits; MedPAC's July 2026 data book puts visits at over half of fee schedule charges) | No increase; 30% on all |
| Drugs, dental, vision, equipment | Today's prices. No savings from negotiation | none |
| Use of care | CMS's induced-demand factors, already in the model as `gen_form = "csr"`, against the employer plan | No change |
| Cost sharing | 20% on hospital, professional, dental, vision and equipment. Free: under 21, frail, emergency facility, all prescriptions (sec. 2205(a)(3) reads "generic drugs, and prescription drugs if medically necessary") | none |
| Out-of-pocket limit | Zero below 200% of poverty, rising in a line to $3,500 a person and $5,000 a household at 600% | none |
| Medically frail | Any of the six CPS disability questions, disability Medicaid, SSI, or Medicare under 65 | Add fair or poor health |
| Premium scale | Percent of income from 0 at 200% to 8% at 600% of poverty; 8% above that; never more than the full premium | Dollar premium rising in a line to the full premium at 600%, capped at 8% |
| Full premium | Average cost per enrollee with administration, times enrollees in the household | none |
| Administration | 3% of claims (the buy-in's setting) | 8% (the public option's) |
| Medicare under 65 | Lower of the new premium and the 2026 Part B premium. Costs shown on their own line, because current Medicare spending isn't priced yet | |

Household = the model's health insurance unit. Income = projected 2026 ACA income, standing in for adjusted gross income.

## Gaps we would state

Preventive and pregnancy care are free in the bill but can't be separated, so cost sharing is a little high. "Serious and complex conditions" can't be seen. No effect of ending prior authorization. No teaching payments, extra money for underserved hospitals, or site-neutral cuts.

## Checks that can fail

- Spending equals plan payments plus out-of-pocket costs, person by person.
- Nobody under 200% of poverty pays a premium or cost sharing. Nobody pays over 8% of income, the full premium or the limit.
- With employer-plan prices and no use change, spending equals the stage 1 people times their base spending.
- Plan cost with administration equals premiums plus federal money.
- Service shares by age add to one and reproduce MEPS spending by service.

## Expectations, written before the run

Cost per person on basis A of $7,000 to $9,000, or $750B to $950B in total. Premiums cover under 15% of it. Basis B higher than A for Medicaid movers. Average share of costs paid by the plan above 95%.

## Questions

1. Is the two-basis approach right, and which should lead? Should B carry a price increase from Medicaid to the bill's rates, and from what source?
2. Any setting in the table you would change, from the bill text or evidence?
3. Is the frail rule reasonable?
4. Does anything here bias the federal cost in a direction we aren't stating?
