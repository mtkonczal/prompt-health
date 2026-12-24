# Draft runs of four policies: results

*December 24, 2026: for every policy in one place, including Medicare for America and CHOICE with the gradual employer response, see [what the model covers](../policies.md).*

December 23, 2026. **Drafts, not for citing, and not a ranking.** One year, full response, 2026 dollars, v0.3.15 settings. A second agent reviewed the code before any run. We wrote down [what we expected](breadth_expectations.md) first. The numbers are in [results/policies](../../results/policies/all.csv).

**These employer losses are long-run figures.** They leave out the slow employer response that earlier public option runs included. The gradual versions are in [what the model covers](../policies.md).

## Side by side, employers responding

| | Insured (M) | Employer (M) | Marketplace (M) | Private benchmark premium | Net federal cost ($B) |
|---|---:|---:|---:|---:|---:|
| Mandate, full penalty | +4.5 | +2.7 | +1.4 | -0.1% | +5.6, after $7.8B in penalties |
| Mandate, half penalty | +2.6 | +1.6 | +0.8 | -0.2% | +2.3, after $5.0B in penalties |
| CHOICE Act, Medicare rates | +2.5 | -3.5 | +6.0 | -7.8% | -11.3 |
| CHOICE Act, 125% / 110% of Medicare | +1.6 | -2.1 | +3.6 | -7.7% | -7.5 |
| Medicare buy-in, 50 to 64 | +1.2 | -1.7 | -1.6 | +6.6% | +7.5 |
| MediKids under 26, middle case (offers fixed) | +3.6 | -3.3 | -0.3 | not modeled | +33 (11 to 46) |
| *Permanent enhanced credits, for reference* | +3.2 | -3.5 | +6.6 | -3.4% | +41.3 |

**CHOICE rerun December 23, 2026.** The first draft also sold the public plan off the exchange, which the bill bars. That gave +3.4M insured, -6.4M employer and -$16.3B. [First-draft numbers](../../results/policies/choice_act_first_draft.csv) are kept for the record.

## CHOICE Act with permanent enhanced credits

Added December 23, 2026, at Medicare rates. This combination did not solve before.

| | Insured (M) | Employer (M) | Marketplace (M) | Net federal cost ($B) |
|---|---:|---:|---:|---:|
| Offers fixed: credits alone | +3.6 | -0.8 | +4.7 | +37.8 |
| Offers fixed: credits plus public plan | +5.8 | -1.9 | +8.3 | +34.5 |
| Employers responding: credits alone | +3.1 | -3.5 | +6.6 | +41.3 |
| Employers responding: credits plus public plan | +5.2 | -8.4 | +13.6 | +41.1 |

Alone, the public plan saves $11.3B with employers responding. On top of enhanced credits it saves $0.2B, because 5.1M workers lose offers in all, 3.0M more than under the credits alone, and many of them move to larger credits. With offers fixed it still saves $3.3B. So the savings here depend on the untested employer response.

**Why it failed.** The cause is open. This page first blamed a 30%-of-income budget cutoff, but v0.3.15 sets that limit at 100% of income. The solver came within 0.0014%, over its 0.001% limit, and passed the problem to an older solver that needs far more precision. These rows now use the looser limits already used for ten-year runs and are flagged `price_jump`. Two or three starting points agree within 0.002M people and $0.05B. A run that solved before gives the same score under the new limits.

## Where employer losses come from

The [diagnosis](employer_diagnosis.md) explains these. Whether firms respond to a better outside option this strongly is [untested](offer_test_plan.md), so read each total as one end of a range, with offers fixed as the other.

| | Offers held fixed (M) | Added when employers respond (M) | Total (M) | Outside estimates (M) |
|---|---:|---:|---:|---|
| CHOICE Act, Medicare rates | -1.3 | -2.2 | -3.5 | RAND: -0.1 to -0.4 |
| Medicare buy-in, 50 to 64 | -0.5 | -1.2 | -1.7 | RAND: -0.4 for 50 to 64 |
| Permanent enhanced credits | -0.8 | -2.7 | -3.5 | CBO: -3.5 |

The employer response is the larger part each time. On credits the total matches CBO. On the CHOICE Act, even the part with offers fixed is three times RAND's top figure. Part of that gap is policy: RAND ties credits to the public plan's price and the bill doesn't.

## Against what we expected

| | In range | Outside |
|---|---|---|
| Mandate | Insured, Marketplace, cost | Premiums hardly fall (expected 3% to 10%). Employer gain above 2M |
| CHOICE Act, after the rerun | Employer loss, cost | Insured slightly above 2M. Marketplace gain twice the top of our range. Premium drop smaller than 10% |
| Buy-in | Employer, Marketplace, cost | Insured slightly above 1M. Premiums up more than 5% |
| MediKids, middle case | Insured, employer, cost | Marketplace loss smaller |

## What to make of each

- **Mandate: the most believable.** Just above 138% of poverty in states that didn't expand Medicaid, coverage rises 1.9 points with the full penalty and 1.1 with half. Lurie, Sacks and Heim found about 1 point in 2015 and 2.5 in 2016. The measures differ, so this is a loose check.
- **CHOICE Act: closer, still not usable.** The off-exchange error is fixed. The employer loss still rests on an untested assumption (8.4M when combined with enhanced credits).
- **Buy-in: not settled.** Marketplace premiums rise 6.6% with traditional Medicare alone and fall 0.6% with supplemental coverage. The bill's cost-sharing help for low incomes is missing.
- **MediKids: the sign-up assumption decides it.** No study covers free coverage at these ages and incomes.

## Changed after seeing a result

The first CHOICE runs assumed private insurers cut provider payments in response. The spec leaves that out of the main case. The equal-price check moved coverage by 0.17M, and we read that as a mistake. It was not a fair test: with the response on, private prices fall even when the public plan matches them. With the response off, and the plan sold only on the exchange, it moves 0.064M, still just over the spec's 0.05M limit. The insurer response is kept as an alternative, where the public plan saves more ($22.3B) and covers fewer people (+1.9M).
