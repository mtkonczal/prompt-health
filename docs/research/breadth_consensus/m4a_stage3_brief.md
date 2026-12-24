# Review brief: Medicare for America stage 3, worker choice

December 23, 2026. For your objections before any result is read. Employer case 1: every firm that offers today keeps offering. Stage 2 is committed (de56d45). Bill text: `/private/tmp/claude-501/s/632647589482/scratchpad/bill/text.txt`, secs. 2202(b), 2204(b)(5), 125.

## Setup

People without an employer offer are on the public plan, as in stage 2. Nobody can be uninsured: only people with qualified coverage can opt out (sec. 2202(b)(4)). The choice is for modeled households with an offer. The 21.9M people on employer plans whom the model holds constant stay put, shown as a count.

| Piece | Main | Beside it |
|---|---|---|
| Alternatives, families | All public; all on worker 1's or 2's plan; workers on self-only plans and the rest public; Medicaid-eligible children public and the rest on the plan (the existing split alternative) | none |
| Alternatives, singles | Employer plan or public plan | none |
| Utility | The locked expected log utility, income sensitivity and spending draws, unchanged | none |
| **Liking for the public plan** | Neutral: the household's own calibrated employer-plan value, so premiums and cost sharing decide | Its Marketplace value; its Medicaid value |
| Nests | Families: employer and public nests at the locked 0.5, mixed alternatives allocated by where members are, as now. Singles: none | none |
| Public premium | For each alternative, what that set of members would owe: lesser of the income scale, or the full premium minus the employer's contribution (sec. 2204(b)(5)). After tax | none |
| Contribution that follows the worker | 70% of the employer plan's premium, the bill's minimum (sec. 125(c)): family tier if dependents come too. Paid only when the worker is on the public plan. A second worker brings a single contribution | Today's employer share |
| Employer plan price | Repriced to the bill's rates, service by service, on the claims part of the premium. Worker share scaled with it and capped at 30% | Today's prices; 6% added for dental, vision and hearing |
| Employer plan cost sharing | Same design, on repriced spending | none |
| Full premium | Solved: average cost of everyone who ends up on the public plan | none |

## Output

People who leave employer plans, by income. Public plan cost, premiums, contributions that follow workers and federal money, compared with stage 2. **Not in this stage:** tax effects, the 8%, firms dropping, part-time proration.

## Checks that can fail

- With today's prices and contributions, my utilities for the employer alternatives equal the locked model's, column by column.
- For singles, a public plan worth exactly what all of a person's non-employer options are worth now returns today's employer coverage.
- A public plan nobody likes leaves no one with an offer on it.
- Every person is in one place; premiums plus contributions plus federal money equal plan cost with administration.
- The full premium settles within $1, from two starting points.
- Raising the employer contribution or cutting the public premium moves people the right way.

## Expectations, written before the run

About 141M modeled people have employer coverage now.

- **Neutral:** 45M to 65M leave. Nearly everyone with an offer below 200% of poverty, where the public plan is free, and most from 200% to 400%. Few above 600%, where 8% of income or the full premium less the contribution costs more than the worker's share.
- **Marketplace or Medicaid value:** 10M to 30M leave.
- The full premium falls a little, because workers are healthier than people leaving Medicaid and Medicare.
- **I expect the stop rule to bind** ("stop if results hinge mainly on the unsourced preference term, then report the range"). If the range across the three values is wider than the range across all other settings, we report the range and lead with no point estimate.

## Questions

1. Is "neutral" the right definition, and are these three values the right range? Is there evidence that would narrow it?
2. Is the contribution rule right, including two-worker households and workers who take self-only coverage while dependents go public?
3. Any setting you would change?
4. Is the stop rule test above the right one?
