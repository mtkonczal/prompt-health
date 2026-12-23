# Draft runs of four policies: results

December 23, 2026. **Drafts, not for citing, and not a ranking.** One year, full response, 2026 dollars, v0.3.15 settings. A second agent reviewed the code before any run. We wrote down [what we expected](breadth_expectations.md) first. The numbers are in [results/breadth](../results/breadth/all.csv).

## Side by side, employers responding

| | Insured (M) | Employer (M) | Marketplace (M) | Private benchmark premium | Net federal cost ($B) |
|---|---:|---:|---:|---:|---:|
| Mandate, full penalty | +4.5 | +2.7 | +1.4 | -0.1% | +5.6, after $7.8B in penalties |
| Mandate, half penalty | +2.6 | +1.6 | +0.8 | -0.2% | +2.3, after $5.0B in penalties |
| CHOICE Act, Medicare rates | +3.4 | -6.4 | +5.4 | -8.0% | -16.3 |
| CHOICE Act, 125% / 110% of Medicare | +2.2 | -3.9 | +3.4 | -7.5% | -10.2 |
| Medicare buy-in, 50 to 64 | +1.2 | -1.7 | -1.6 | +6.6% | +7.5 |
| MediKids under 26, middle case (offers fixed) | +3.6 | -3.3 | -0.3 | not modeled | +33 (11 to 46) |
| *Permanent enhanced credits, for reference* | +3.2 | -3.5 | +6.6 | -3.4% | +41.3 |

## Where employer losses come from

**Since diagnosed:** 2.9M of CHOICE's 6.4M comes from selling the public plan off the exchange, which the bill bars. See the [diagnosis](employer_diagnosis.md).

| | Offers held fixed (M) | Added when employers respond (M) | Total (M) | Outside estimates (M) |
|---|---:|---:|---:|---|
| CHOICE Act, Medicare rates | -2.9 | -3.5 | -6.4 | RAND: -0.1 to -0.4 |
| Medicare buy-in, 50 to 64 | -0.5 | -1.2 | -1.7 | RAND: -0.4 for 50 to 64 |
| Permanent enhanced credits | -0.8 | -2.7 | -3.5 | CBO: -3.5 |

The employer response is the larger part each time. On credits the total matches CBO. On the CHOICE Act, even the part with offers fixed is several times RAND's total.

## Against what we expected

| | In range | Outside |
|---|---|---|
| Mandate | Insured, Marketplace, cost | Premiums hardly fall (expected 3% to 10%). Employer gain above 2M |
| CHOICE Act | Cost | Insured, employer loss and Marketplace all too large. Premium drop smaller than 10% |
| Buy-in | Employer, Marketplace, cost | Insured slightly above 1M. Premiums up more than 5% |
| MediKids, middle case | Insured, employer, cost | Marketplace loss smaller |

## What to make of each

- **Mandate: the most believable.** Just above 138% of poverty in states that didn't expand Medicaid, coverage rises 1.9 points with the full penalty and 1.1 with half. Lurie, Sacks and Heim found about 1 point in 2015 and 2.5 in 2016. The measures differ, so this is a loose check.
- **CHOICE Act: don't use it.** Beyond the employer loss, 4.1M of the gain is in plans bought off the exchange, where the bill doesn't sell the public plan. The public plan with enhanced credits does not solve.
- **Buy-in: not settled.** Marketplace premiums rise 6.6% with traditional Medicare alone and fall 0.6% with supplemental coverage. The bill's cost-sharing help for low incomes is missing.
- **MediKids: the sign-up assumption decides it.** No study covers free coverage at these ages and incomes.

## Changed after seeing a result

The first CHOICE runs assumed private insurers cut provider payments in response. The spec leaves that out of the main case. The equal-price check exposed the mistake: a public plan priced like private ones moved coverage by 0.17M. With the response off it moves 0.055M, still just over the spec's 0.05M limit. The first runs are kept as an alternative, and there the public plan saves more ($25.8B) and covers fewer people (+2.7M).
