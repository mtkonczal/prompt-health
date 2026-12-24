# Review brief: Medicare for America stage 2 results

**Superseded** by `m4a_stage2_results_brief_2.md`.

December 23, 2026. Code: `choice_model/R/32_m4a.R` (stage 2 part), `choice_model/breadth/09_m4a_stage2.R`, `choice_model/data_build/meps_m4a_services.R`. Results: `results/breadth/m4a_stage2_*.csv`. No employer drops, workers held in place, 2026 dollars, no long-term care. Not a score.

## How your objections were handled

- **Long-term care** is out of both sides, using MACPAC Exhibit 19 shares (disabled 37%, others 2% to 3%). Long-term care inside managed care isn't separated there, so the disabled share is a floor.
- **Use of care:** the inactive CMS switch is not used. Main is (plan share of costs / employer plan share)^0.3, applied only to the new plan. "None" is beside it. You disagreed on which leads.
- **Household premiums and limits** are computed for each combination of family members on the plan and 100 spending draws, then averaged.
- **Emergency doctors** are free, split out with raw MEPS payments. Home health and other providers are mapped.
- **Income** is annual ACA income, not the projected Marketplace column. **Full premium** has an adult and a child rate. **Frail** uses Codex's narrower rule, with the others beside it.
- **Basis B** is repriced: hospitals at 110%, assuming Medicaid matches Medicare after supplemental payments, and physicians from the 0.72 fee index plus the visit raise. Medicaid plan administration is NOT removed; I have no sourced share.

## Results, $B a year, people not on Medicare (99.4M)

| | Cost | Out of pocket | Premiums | Federal |
|---|---:|---:|---:|---:|
| Main | 824.7 | 14.4 | 105.4 | 729.2 |
| No extra use | 780.1 | 14.1 | 103.2 | 685.7 |
| Administration 8% | 824.7 | 14.4 | 107.2 | 767.9 |
| No raise for visits | 777.6 | 13.8 | 103.2 | 683.5 |
| 30% raise for all professionals | 871.8 | 15.0 | 107.5 | 775.0 |
| Hospitals at 120% | 841.9 | 14.5 | 106.2 | 746.0 |
| Broader frail rules | 824.9 to 825.4 | 12.3 to 13.8 | 105.4 to 105.5 | 730.0 to 731.9 |
| Premium rises in dollars | 824.7 | 14.4 | 141.0 | 693.6 |
| Today's employer prices | 1,030.7 | 15.3 | 113.9 | 931.8 |

People leaving Medicaid (56.1M): basis A $443.9B, basis B $526.4B, Medicaid today without long-term care $429.6B ($287.4B federal).

Money that ends for the same people, without long-term care: $92.6B credits, $14.4B Basic Health Program and waivers, $287.4B federal Medicaid. Total $394.4B federal, plus $142.2B state.

## Against what I wrote down first

- Cost per person $7,000 to $9,000: **missed, $9,140** including people on Medicare.
- Total $750B to $950B: **missed, $965B**.
- Premiums under 15% of cost: yes, 11%. Basis B above A: yes. Plan pays over 95%: yes, 98.5%.

## What I would conclude

1. The full premium settles with no iteration: $11,600 an adult, $4,600 a child.
2. No single setting dominates. Medicaid's cost basis (+$83B), the visit raise, extra use and administration (each about $39B to $46B) all matter. The premium's shape is worth $36B.
3. New federal spending on these people runs about $335B a year above what ends in the main case, before state payments. That is not the bill's cost.
4. The uninsured cost $8,900 each because the model gives them privately insured people's spending. MEPS has the uninsured spending far less today ($800 to $4,200 by age and disability). That could overstate cost.

## Questions

1. Any coding or accounting error? Look hard at `m4a_plan()` (combinations, caps, premium split, Medicare cap) and the Medicaid basis.
2. Which conclusions are unsupported?
3. Should the main case include extra use of care, and should 3% or 8% administration lead? One recommendation each.
4. Is stage 2's stop rule met ("stop if the full premium doesn't settle")? May stage 3 (worker choice) start?
