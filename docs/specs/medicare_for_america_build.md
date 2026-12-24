# Medicare for America: build plan (draft)

December 23, 2026. Goes with the [spec](medicare_for_america.md). Mike approved the plan on December 23, 2026. No score until the shared checks in the [round plan](../research/breadth_consensus/agreed_plan.md) (step 5) are done.

**What the first score covers:** people under 65, one year, fully phased in, 2026 dollars, locked v0.3.15. Coverage and federal health cost. Not the cost of the bill.

## What rereading the bill changed

Read from the text of [H.R. 10924](https://www.govinfo.gov/content/pkg/BILLS-119hr10924ih/html/BILLS-119hr10924ih.htm) on December 23, 2026, and checked by both reviewers. The bill's cross-references are off: it cites section 126 for employer rules that are in section 125.

1. **Employer plans get the public rates too.** Participating providers must accept them from employer plans (sec. 2206(b)(3)(D)). The spec leaves this out. It lowers the cost of offering.
2. **Employer plans must also get better.** At least 80% as generous as the public plan, with dental, vision and hearing, at least 70% of the premium paid by the employer for family tiers too, and no prior authorization or step therapy (secs. 125(a), 126). That raises the cost of offering. Government plans are exempt from the first three.
3. **The 8% is charged on the whole firm's wages,** including part-time and uncovered workers, with related firms combined (sec. 125(b)(2), (e)). The spec compared 8% of each covered worker's own pay.
4. **The duty to offer or pay covers full-time workers** (30 hours or more). Contributions for part-time workers are prorated. That doesn't shrink the payroll the 8% applies to.
5. **Large and small overlap.** Small means under 100 workers *or* payroll up to $2M. Large means 100 or more workers *or* payroll above $2M. A 50-person firm with a $5M payroll is both.
6. **A worker who leaves an employer plan takes the contribution along** and pays the lesser of the income-based premium or the full premium minus that contribution (sec. 2204(b)(5)). Workers who turn down coverage today could now trigger a contribution, which raises firms' costs. The bill doesn't say whether anything above the 70% minimum follows the worker.
7. **Premiums** vary only by family makeup, include administrative costs, and are zero below 200% of poverty, rising in a line to 600%, never above 8% of adjusted gross income. The bill doesn't say what the line measures.
8. **Some people pay nothing for care:** under 21, medically frail, or with serious or complex conditions (sec. 2205(a)). Drugs, emergencies and pregnancy are also free to everyone.

## Is paying the 8% cheaper than offering?

For large private employers as a group, yes today. The advantage is gone if employer plan prices fall about 17%.

| Employer plan prices | 8% of all wages, as a share of what employers pay for coverage |
|---|---:|
| Today's | 83% |
| 15% lower | 98% |
| 25% lower | 111% |
| 30% lower | 119% |

Private employers with 100 or more workers, 2025 wages and contributions: 85.1M workers, 50.0M on their own employer's plan. The 8% comes to $561B and coverage to $676B. Workers not on the plan earn 27% of the payroll. Using current job and all wages instead gives a break-even cut of 16.6%.

**How far would prices fall?** The model's price ratios give 23% to 30% for provider rates alone, depending on what doctors are paid. The benefit rules in point 2 push back up by an amount we haven't measured. So the group could land on either side of break-even, and individual firms will fall on both. **We can't say how many,** because no file we have shows whole firms. The model's synthetic firms give workers with offers only coworkers with offers, which leaves out the uncovered payroll. They need rebuilding for this policy.

This replaces the spec's 84%, which used each worker's own pay. Coverage is measured in early 2026 and jobs in 2025. [Script](../../choice_model/diagnosis/m4a_payroll_rule.R), [results](../../results/diagnosis/m4a_payroll_rule.csv).

## How it would work

| Piece | Rule | Reuse | New |
|---|---|---|---|
| Who goes where | Uninsured, Medicaid, CHIP, Marketplace and other individual coverage move to the public plan by rule. People on TRICARE, VA, federal employee or Indian Health Service coverage stay put in the first version, though the bill lets them join and brings the employer contribution along ("Enrollee choice") | Person file, coverage tables | Assignment rule |
| Public plan | No deductible, 20% cost sharing with the bill's exemptions, out-of-pocket limit by income | Spending draws, out-of-pocket code | Plan design by income and age |
| Premium | Lesser of the full premium and the income scale. The full premium is average cost with administration; federal money covers the gap | Family and poverty measures | Scale, plus one number to solve for |
| Worker with an offer | Compares the employer plan with the public plan, with the contribution following them | Household utility, offer states | Public plan as an alternative to the employer plan |
| Employer | Offer, or pay 8%. Small firms can stop offering and pay nothing. Large firms that don't offer now start paying | Wage pass-through, on savings after the 8% | Firms rebuilt with all their workers; firm-level cost test |
| Employer plan prices | Repriced to the bill's rates, plus the added benefits | Public option price ratios (`commercial_esi`) | Pass-through to premiums and worker shares |
| Budget | Public plan cost, less premiums, employer contributions and 8% payments, less Medicaid, CHIP and credits that end, plus the tax effect of changed employer coverage | Ledger pieces | Public plan and payroll lines |

**One engine.** Household preferences, population, firms and accounting are shared. The Marketplace premium solver isn't used, because the Marketplace is gone; one full-premium number replaces it. That bends the "no separate solver" rule in the specs, and we should say so. New code goes in one file and leaves the locked settings alone.

## Employer cases

1. **None drop.** Offers stay. Workers can still move.
2. **Drop if it saves a lot.** A firm drops only if the 8% (or zero, if small) saves more than a set share of its coverage cost. Shown at 25% and 10%.
3. **Drop if it saves anything.**

These are cost rules, not predictions. We leave out the model's own employer response: it was measured on small price changes, and both reviewers judged that stretching it here has no basis. The range is the result.

## Assumptions with no source

| Assumption | First version |
|---|---|
| How much workers like the public plan apart from price and coverage | Neutral, with the Marketplace and Medicaid values beside it |
| How far employer premiums fall when provider rates do | Full, with half beside it |
| Shape of the premium scale | Percent of income rising from 0 to 8% between 200% and 600% of poverty |
| Extra care used when cost sharing falls and prior authorization ends | The model's existing response to cost sharing. Nothing for prior authorization, stated as a gap |
| Cost of dental, vision and hearing | Needs a source before scoring |
| Who counts as medically frail | Needs a rule from the health data we have |
| Unpaid premiums | None. The bill has no enforcement |
| People on TRICARE, VA, federal employee or Indian Health Service coverage who join | None. Size of the group shown, so readers can see what is left out |
| Who pays when a firm switches to the 8% | Workers, through wages, as in the current pass-through |
| State Medicaid money | Federal cost shown before and after state payments. The bill has states paying in from 2038 |

## Checks before any result is read

- Everyone under 65 is in exactly one place, before and after.
- With the public plan closed and the 8% off, the baseline comes back exactly.
- With offers fixed and the public plan unattractive, employer coverage doesn't move.
- Employer coverage should fall from case 1 to 2 to 3. If it doesn't, explain why before going on.
- Worker shares of employer premiums stay pretax; public plan premiums are paid after tax.
- Every employer dollar appears once: as a plan cost, a contribution that follows a worker, or an 8% payment.
- Under-65 people on Medicare move to the public plan. Their current Medicare and Medicaid spending is subtracted, and Part B enrollees keep the lower of their old and new premium (sec. 2204(a)(2)). Shown on their own line.
- Public plan cost equals premiums, contributions and federal money.
- Total health spending is explained by three parts: prices, more care used, and newly covered people.

## Order, with stop rules

1. **Assignment and accounting,** case 1 with workers held in place. Stop if people or dollars don't add up.
2. **Public plan design and premium.** Stop if the full premium doesn't settle.
3. **Worker choice.** Stop if results hinge mainly on the unsourced preference term. Then report the range.
4. **Rebuild the firms,** with everyone on the payroll. Stop if they don't match published offer rates, coverage and payroll by firm size.
5. **Employer cases** 1 and 3, then 2.
6. **Compare** with Avalere's Medicare Extra estimate, with the design differences listed. No tuning to it.

Write down expectations before stage 3. Stage 3 must price each worker's choice from the premium they'd owe under each family alternative; stage 2's split of a tax unit's premium among members isn't a marginal price. Each stage is reviewed before the next.

## Stage 1 result (accounting only, not a score)

Case 1, no employer drops, workers held in place, full enrollment. [Script](../../choice_model/breadth/08_m4a_stage1.R), [people](../../results/breadth/m4a_stage1_people.csv), [dollars](../../results/breadth/m4a_stage1_dollars.csv).

- **People add up.** All 275.5M people under 65 are counted once. 105.5M move to the public plan: 56.1M from Medicaid, 25.4M uninsured, 17.9M from individual coverage and 6.1M from Medicare. 163.3M stay on employer plans and 6.7M on military or Indian Health Service coverage.
- **Dollars add up.** Programs that end for people who move: $92.6B in Marketplace credits, $14.4B in Basic Health Program and state waiver payments, $350.8B in federal Medicaid and CHIP and $183.2B in state.
- **Needs a rule:** 9.2M people have Medicaid along with an employer, military or tribal plan they keep. Their $79.9B federal and $30.1B state is shown apart, not as savings. Both reviewers' proposed default: Medicaid ends, they keep the other plan, and they may choose the public plan. The dollars use the average cost per enrollee, about $12,000 a person, which probably overstates what Medicaid pays when it is second. That needs a source before any savings are counted.
- **Not priced yet:** the public plan, Medicare spending for people under 65, employer plans of 21.9M people the model holds constant, and the 8% payments.

## Stage 2 result (plan cost and premium, not a score)

Same case and people as stage 1. 2026 dollars. [Script](../../choice_model/breadth/09_m4a_stage2.R), [cases](../../results/breadth/m4a_stage2_cases.csv), [Medicaid basis](../../results/breadth/m4a_stage2_medicaid_basis.csv).

**Main case.** Private-plan spending is repriced to the bill's rates: hospitals at 110% of Medicare, and 30% more for half of professional spending. Fee-for-service-style administration is 3%. People use 5.8% more care on average because the plan pays 98% of costs. That response is an assumed exponent of 0.3. Premiums are charged once per tax unit. Out-of-pocket limits apply within each insurance unit, so a tax unit split across two can face two limits. The bill doesn't define a household.

| $B a year, 99.4M people not on Medicare | Cost | Premiums | Federal |
|---|---:|---:|---:|
| Main | 765 | 97 | 677 |
| No extra use of care | 724 | 95 | 637 |
| Administration 8% | 765 | 98 | 713 |
| No raise for visits | 722 | 94 | 636 |
| 30% raise for all professional care | 808 | 98 | 719 |
| Premium rises in dollars, not percent of income | 765 | 129 | 645 |

The full premium is $10,800 an adult and $4,240 a child.

- **Premium.** With enrollment fixed, the full premium is a direct calculation. Stage 3 needs a loop.
- **Against what ends.** Credits, Basic Health Program and waiver payments, and federal Medicaid for these people come to $394B, plus $142B in state Medicaid money. Medicaid here leaves out fee-for-service long-term care only. New federal spending exceeds that $394B by about $283B, before any money states must pay in under the bill. **This isn't the bill's cost.** It leaves out people under 65 on Medicare, the 9.2M with second Medicaid coverage, long-term care, taxes and all employer coverage.
- **Medicaid basis.** Pricing people leaving Medicaid from what Medicaid spends today adds $79B, for a gap of $362B. If half of managed care spending on disabled people is long-term care and comes out of both sides, the gap is $351B. Premiums and the plan's share of costs are held at the main case.
- **Size of the assumptions.** The Medicaid basis is the largest single step from the main case we tested. Extra use, administration, the visit raise and the premium's shape each move federal cost $32B to $42B; the visit raise spans $84B end to end.
- **Uninsured.** They are priced like insured people of the same age and health. Whether newly insured people use that much care is open, and we don't test it.

**Not modeled:** drug price negotiation, site-neutral payment, teaching payments, the end of prior authorization, unpaid premiums, and free preventive, chronic-disease and pregnancy care for people who aren't otherwise exempt.

## Stage 3 result (worker choice, not a score)

Every firm that offers today keeps offering. 2026 dollars, people under 65, no long-term care. [Script](../../choice_model/breadth/10_m4a_stage3.R), [cases](../../results/breadth/m4a_stage3_cases.csv), [by income](../../results/breadth/m4a_stage3_by_income.csv), [stop rule](../../results/breadth/m4a_stage3_stop_rule.csv).

**Employer enrollment falls by 39M to 73M, on net, out of 141M in the model.** The low end gives the public plan each household's calibrated Marketplace value, the high end its employer-plan value ("neutral"). These are scenarios, not bounds. If people liked the public plan more than their own by as much as they like the Marketplace less, it would be 97M. We give no point estimate, because this preference moves enrollment more than any other setting and nothing in our data pins it down.

| $B a year, people not on Medicare | Stage 2, workers held | Marketplace value | Neutral |
|---|---:|---:|---:|
| Change in employer enrollment (M) | 0 | -39 | -73 |
| People on the public plan (M) | 99 | 138 | 173 |
| Plan cost | 751 | 1,066 | 1,309 |
| Administration | 23 | 32 | 39 |
| Premiums | 97 | 107 | 146 |
| Employer contributions | 0 | 286 | 449 |
| Federal money | 677 | 705 | 754 |

- **Rules used.** A worker who opts out brings 70% of the employer premium, the bill's minimum. The family amount comes only if dependents come too, and a second worker brings a single amount. Firms under 100 workers bring nothing. Employer plans get the bill's provider rates and added benefits, which leaves their premiums 14% lower.
- **Who moves.** Below 400% of poverty, the public plan costs more than the employer plan for about 1% or fewer of families with an offer. Employer enrollment there falls 53% at the Marketplace value and 83% at neutral.
- **Weak spot.** Above 600% of poverty, the public plan costs more for more than 60% of families, yet enrollment still falls 11% to 31%. At high incomes the model's choices respond little to dollars.
- **Federal money moves less than enrollment,** because employer contributions follow workers. Some of that money would come for people who turn down their employer's plan today, a new cost to firms. Splitting contributions in proportion to each person's net fall in employer coverage puts it at $80B to $89B, but the model gives net changes, so that is an allocation and not a finding. Stage 4 needs costs worker by worker.
- **Other settings.** At neutral, today's employer prices give a 91M drop, and a public premium that rises in dollars gives 55M. Small firms contributing too cuts federal money by $91B. A lower premium tier for two-person households gives 69M.

**Left out:** switching costs, tax effects, the 8%, firms' decisions, and the 21.9M people on employer plans whom the model holds constant. Both ends of the range go into stages 4 and 5.

## Decisions, approved by Mike on December 23, 2026

1. **Version.** H.R. 10924.
2. **Scope.** People under 65 first. People 65 and over and long-term care come later.
3. **Enrollment.** Full automatic enrollment is the main case, as the bill says. Partial enrollment gets equal prominence. Gemini would have led with partial.
4. **Taxes.** Left out, and we say so. Tax effects of changes in employer coverage and wages stay in.
5. **Employer plans at public rates.** Yes in the main case, with today's prices beside it.
6. **Firms that count as both large and small.** Small, with the other reading beside it. Gemini would have led with large.
7. **State Medicaid money.** Federal cost is shown both before and after state payments. Codex wanted them in the main number; the bill starts them in 2038.

Scoring still waits on the four core checks.
