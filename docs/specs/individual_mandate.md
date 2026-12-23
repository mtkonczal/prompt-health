# Individual mandate: draft spec

**Question.** What happens to coverage, premiums and federal cost if the ACA's penalty for being uninsured comes back as it stood in 2018?

Nobody is proposing this now. It is here because it tests the model: the penalty ended in 2019, researchers studied it, and none of our settings come from a mandate study.

## The policy

| | 2018 rule | In the model |
|---|---|---|
| Penalty | The larger of $695 an adult (half for a child, at most $2,085 a family) or 2.5% of income above the tax filing threshold | Same formula, with the flat amount raised for inflation to 2026. The exact figure still has to be worked out from the statute |
| Cap | The national average bronze premium | Same, 2026 premiums |
| Who pays | Tax filers with an uninsured member | By tax unit, for each member without coverage |
| Exempt: low income | Below the tax filing threshold | Coded |
| Exempt: unaffordable | Cheapest coverage above 8.05% of income | Coded, with 8.05% held fixed |
| Exempt: immigration | Not lawfully present | Coded |
| Exempt: Medicaid gap | Below 138% of poverty in states that did not expand | Coded |
| Exempt: other | Short gaps, hardship, religion, tribe | Not possible with our data |

California, D.C., Massachusetts, New Jersey and Rhode Island have their own mandates. Their effects are already in our 2026 data, so no federal penalty is added there in the main version.

## First version

1. The penalty reduces the income of anyone who is uninsured. Families pay for each uninsured member who isn't exempt, including when only some members are covered.
2. Premiums and employer offers respond through the shared engine.
3. **Two versions, set before running:** the full penalty, and half of it. People paid less than half of the statutory penalty on average (Lurie, Sacks and Heim), and CBO's model also counts only part of it.
4. Penalty revenue is its own budget line.

**What this leaves out:** people also got covered because it was the law, or because they expected others to. A dollar penalty misses that. CBO thinks those effects are real, but has lowered them over time.

## What it will be compared with

All of these estimate the penalty as it was, or its repeal, so none matches a 2026 restoration exactly.

| Source | Finding |
|---|---|
| [Lurie, Sacks and Heim](https://danielwsacks.com/wp-content/uploads/2019/09/hslmandate.pdf) (2019 draft), tax records | Coverage up about 1 point in 2015 and 2.5 points in 2016 where the penalty starts, near 138% of poverty in states that did not expand Medicaid. **The best test**, because we can apply their sample and penalty |
| CBO, May 2018 (53826, in our files) | Repeal cuts employer coverage by about 2M in most years and is the main reason nongroup enrollment falls |
| [CBO, November 2017](https://www.cbo.gov/publication/53300) | Repeal leaves 4M more uninsured in 2019 and 13M in 2027. CBO later lowered its estimate. Read only through a search summary |
| [Hackmann, Kolstad and Kowalski](https://pmc.ncbi.nlm.nih.gov/articles/PMC4408001), Massachusetts | Large gains in individual coverage and lower premiums. A different market, without ACA credits |

Saltzman's work is not an independent test: it supplies one of our settings.

## What we expect

Written before any run. Uninsured down, premiums down, Marketplace and employer coverage up. The half-penalty version has a smaller effect. We expect the total to fall below CBO's 2017 estimate.

## Reasons not to trust a result

- Coverage falls for any group.
- Most of the gain comes from people who should be exempt.
- The total looks right but the response near 138% of poverty is far from Lurie, Sacks and Heim. Then two errors are offsetting.

## Decisions for you

1. **Purpose.** Recommend treating this as a model test, not a headline policy.
2. **States with their own mandates.** Recommend no added penalty there.
