# Medicare for America: build plan (draft)

The stage results below are from when each stage was built. The current numbers are in [the result tables](../../results/policies/README.md).

December 23, 2026. Goes with the [spec](medicare_for_america.md). Mike approved the plan on December 23, 2026. No score until the shared checks in the [round plan](../evidence/agreed_plan.md) (step 5) are done.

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

Case 1, no employer drops, workers held in place, full enrollment. [Script](../../choice_model/policies/m4a_stage1.R), [people](../../results/policies/m4a_stage1_people.csv), [dollars](../../results/policies/m4a_stage1_dollars.csv).

- **People add up.** All 275.5M people under 65 are counted once. 105.5M move to the public plan: 56.1M from Medicaid, 25.4M uninsured, 17.9M from individual coverage and 6.1M from Medicare. 163.3M stay on employer plans and 6.7M on military or Indian Health Service coverage.
- **Dollars add up.** Programs that end for people who move: $92.6B in Marketplace credits, $14.4B in Basic Health Program and state waiver payments, $350.8B in federal Medicaid and CHIP and $183.2B in state.
- **Needs a rule:** 9.2M people have Medicaid along with an employer, military or tribal plan they keep. Their $79.9B federal and $30.1B state is shown apart, not as savings. Both reviewers' proposed default: Medicaid ends, they keep the other plan, and they may choose the public plan. The dollars use the average cost per enrollee, about $12,000 a person, which probably overstates what Medicaid pays when it is second. That needs a source before any savings are counted.
- **Not priced yet:** the public plan, Medicare spending for people under 65, employer plans of 21.9M people the model holds constant, and the 8% payments.

## Stage 2 result (plan cost and premium, not a score)

Same case and people as stage 1. 2026 dollars. [Script](../../choice_model/policies/m4a_stage2.R), [cases](../../results/policies/m4a_stage2_cases.csv), [Medicaid basis](../../results/policies/m4a_stage2_medicaid_basis.csv).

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

Every firm that offers today keeps offering. 2026 dollars, people under 65, no long-term care. [Script](../../choice_model/policies/m4a_stage3.R), [cases](../../results/policies/m4a_stage3_cases.csv), [by income](../../results/policies/m4a_stage3_by_income.csv), [stop rule](../../results/policies/m4a_stage3_stop_rule.csv).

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
- **Other settings.** At neutral, today's employer prices give a 91M drop, and a public premium that rises in dollars gives 55M. Small firms contributing too cuts federal money by $91B. A lower premium tier for two-person households gives 67M.

**Left out:** switching costs, tax effects, the 8%, firms' decisions, and the 21.9M people on employer plans whom the model holds constant. Both ends of the range go into stages 4 and 5.

## Stage 4 result (firms, not a score)

The CPS says how big a worker's employer is, but not who else works there. An 8% payroll charge depends on everyone's pay, so stage 4 builds each firm: every wage worker anchors one and draws up to 149 coworkers of the same size class, sector and offer status. [Script](../../choice_model/policies/m4a_stage4.R), [comparison](../../results/policies/m4a_stage4_firms.csv), [pay clustering](../../results/policies/m4a_stage4_rho.csv).

**Offers, eligibility and payroll match. Coverage is close but misses at the largest firms.** The first three are within 2 points of published figures in all three size groups. Offers are targeted directly; eligibility and payroll are independent checks.

| Published / model, % | Under 100 workers | 100 to 999 | 1,000 or more |
|---|---:|---:|---:|
| Workers at firms that offer | 58.1 / 58.7 | 96.4 / 96.4 | 96.3 / 96.3 |
| Eligible, at those firms | 77.6 / 77.1 | 78.5 / 76.8 | 80.9 / 81.1 |
| Covered, at those firms | 51.3 / 53.2 | 52.5 / 56.4 | 56.3 / 61.5 |
| Share of private payroll | 25.2 / 24.4 | 19.0 / 20.2 | 55.8 / 55.4 |

- **We went on despite a coverage miss.** The approved plan said to stop if offers, coverage or payroll didn't match. The later design note set a 5-point limit but took coverage out of it, because the CPS counts people and MEPS-IC counts jobs. Coverage runs 1.9, 3.9 and 5.2 points high, so it would have failed that limit at 1,000 or more workers. Codex wanted coverage kept in the rule. Both reviewers agreed to go on with the miss stated.
- **Low-wage large employers are the weak spot.** At 1,000 or more workers, 83% of workers at low-wage employers are at one that offers coverage, against 98% in MEPS-IC. The model has 6.0M workers at low-wage employers that size, against 13.2M. Part of that gap is firms against single locations.
- **How much pay clusters by firm** is matched to a published fact. At 100 or more workers, 41% of the variance of log earnings lies between firms ([Song et al., conference draft](https://conference.nber.org/conf_papers/f89043/f89043.pdf), Table 2, men 20 to 60, 2007 to 2013). We apply that one figure to both large size groups and to all workers, which stretches it. It also departs from the design, which used MEPS-IC's low-wage locations; that put 75% to 84% of the variance between firms. Stage 5 shows the original version as "strong clustering."
- **Wages** are raised 3.2% from 2025 to 2026, CBO's forecast [as reported by Fortune](https://fortune.com/2026/12/18/cbo-economic-forecast-2027-inflation-fed-rate-hikes-labor-force/). We could not open CBO's own file.

## Stage 5 result (employer decisions, not a score)

Each firm compares what offering costs it with what dropping costs: 8% of payroll at large firms, nothing at small ones. These are cost rules, not predictions. They leave out hiring, retention, unions and habit. [Script](../../choice_model/ops/run_m4a_stage5.sh), [cases](../../results/policies/m4a_stage5_cases.csv), [firms](../../results/policies/m4a_stage5_firms.csv), [by pay](../../results/policies/m4a_stage5_by_pay.csv), [partial enrollment](../../results/policies/m4a_stage5_enrollment.csv), [other settings](../../results/policies/m4a_stage5_sensitivity.csv).

**What employers do moves coverage far more than it moves the federal cost.** Employer coverage falls from 163M to between 129M and 50M. The net new federal cost stays between $212B and $284B a year.

| $B a year, 2026 | Marketplace value: none drop | Drops if it saves 25% | 10% | Anything | Neutral: none drop | Drops if it saves 25% | 10% | Anything |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Employer coverage after (M; 163 today) | 129 | 87 | 73 | 66 | 94 | 64 | 55 | 50 |
| Public plan, with administration | 1,053 | 1,380 | 1,487 | 1,545 | 1,305 | 1,553 | 1,632 | 1,675 |
| Less premiums | 106 | 247 | 305 | 342 | 150 | 283 | 337 | 372 |
| Less employer contributions | 287 | 175 | 131 | 113 | 446 | 290 | 222 | 193 |
| Less 8% charge, workers under 65 | 9 | 170 | 268 | 325 | 9 | 170 | 270 | 326 |
| Less added income and payroll tax, under 65 | 43 | 117 | 129 | 133 | 67 | 130 | 140 | 143 |
| Less federal programs that end | 394 | 394 | 394 | 394 | 394 | 394 | 394 | 394 |
| **Net new federal cost** | **212** | **275** | **259** | **237** | **237** | **284** | **267** | **246** |

The table also nets out $0.5B to $1.8B of contributions above what the plan charges. "Marketplace value" and "neutral" are the two preference settings from stage 3.

- **Why the cost barely moves.** When a firm drops, the plan covers more people and loses that firm's contributions. Household premiums, the 8% and taxes on higher wages offset most of it.
- **The federal cost peaks at the 25% rule.** The firms that leave there are small ones, which owe nothing, and low-wage large ones, which owe little. That reading fits the numbers, but we have not broken the change down firm by firm.
- **Large firms sort by pay.** At neutral, if any saving is enough, all covered workers at large private firms averaging under $80,000 in pay lose their firm's offer. Nobody at firms averaging above $125,000 does. The sharp line comes from the cost rule and the simulated firms. Real firms would not split so cleanly.
- **All covered workers at small private firms lose their offer under every savings rule,** because those firms owe nothing. Treat that as an extreme assumption.
- **State payments.** States would stop spending $142B on programs that end. The bill has them paying in from 2038. If they paid that same $142B, the net federal cost would be $70B to $142B.

**If automatic enrollment falls short.** With nobody uninsured today signing up, 24M to 25M stay uninsured and the net federal cost is $72B to $128B. With half, 12M to 13M and $148B to $206B. This is arithmetic only: premiums, choices, firms' decisions and taxes stay fixed.

**Other settings.** Changing one thing at a time, with no drops and with drops for any saving, gives $190B to $290B. The low end counts a firm as large if it has 100 workers or a $2M payroll. The high end is strong pay clustering. Employer coverage ends as low as 32M, with today's employer prices and no added benefits.

**Against what we expected.** The 8% raises $346B to $348B across all ages if any saving is enough ($325B to $326B for workers under 65), inside the expected $200B to $400B. At neutral, 70.3% of covered workers at large private firms have an employer that drops, just above the expected 40% to 70%. We expected drops to lower the federal cost. They raise it, by $9B to $63B.

**Scope.**
- Plan costs rest on stage 2's private spending basis and 3% administration. In stage 2, with employer enrollment fixed, the Medicaid basis added $79B and 8% administration added $36B. We haven't rerun either with employer decisions.
- Income and payroll taxes assume lower employer costs become wages in full, at once. Without that offset the net cost would be $43B to $143B higher.
- The 8% paid on workers 65 and over, and tax on their wages, are left out because their coverage costs are too. Counting them lowers the net cost by $3B to $29B.
- Not subtracted or modeled: Medicare spending on people under 65, Medicaid spending on 9.2M people who also have employer, military or tribal coverage, long-term care, the end of the ACA employer penalty, and firms splitting or outsourcing to stay under 100 workers.
- Uncovered full-time workers at large firms that offer bring a contribution but get no employer-plan choice. People covered from outside the household never lose coverage.
- Two-person families are priced at 70% of the family premium here, so the no-drop case differs a little from stage 3.

## Stage 6 result (beside Avalere)

[Avalere's 2019 estimate](https://www.americanprogress.org/article/medicare-extra/) for the Center for American Progress is the closest outside number we found. It scored Medicare Extra, a similar plan, for 2031. Nothing here was tuned to it. [Script](../../choice_model/policies/m4a_stage6.R), [table](../../results/policies/m4a_stage6_avalere.csv).

| Share of employer coverage lost, % | Total | Workers choose the public plan | Small firms drop | Large firms drop |
|---|---:|---:|---:|---:|
| Avalere, Medicare Extra | 21 | 12 | 6 | 3 |
| Ours, Marketplace value, none drop | 21 | 21 | 0 | 0 |
| Ours, Marketplace value, any saving | 60 | 21 | 12 | 26 |
| Ours, neutral, none drop | 42 | 42 | 0 | 0 |
| Ours, neutral, any saving | 70 | 42 | 9 | 18 |

**Our lowest case rounds to Avalere's total, but that is not agreement.** All of ours is workers choosing; Avalere has 12 points from choice and 9 from firms. Our other cases are about two to more than three times as large.

Two kinds of difference are mixed together, and we can't separate them:
- **Method.** Avalere applied CBO's price response to the gap in cost. Ours lets workers move with no cost of switching, and firms follow a cost rule.
- **Policy.** Medicare Extra charges employers 10% of payroll, not 8%, exempts firms under 100 full-time workers, and charges premiums up to 9% of income above 400% of poverty. It is also a different year and counts all ages.

We don't compare federal costs. Avalere's $2.8T to $4.5T covers ten years and includes about $1T for people already on Medicare. Our recommended next step is to test a smaller response to cost, for workers and firms, before anyone cites these numbers.

## Decisions, approved by Mike on December 23, 2026

1. **Version.** H.R. 10924.
2. **Scope.** People under 65 first. People 65 and over and long-term care come later.
3. **Enrollment.** Full automatic enrollment is the main case, as the bill says. Partial enrollment gets equal prominence. Gemini would have led with partial.
4. **Taxes.** Left out, and we say so. Tax effects of changes in employer coverage and wages stay in.
5. **Employer plans at public rates.** Yes in the main case, with today's prices beside it.
6. **Firms that count as both large and small.** Small, with the other reading beside it. Gemini would have led with large.
7. **State Medicaid money.** Federal cost is shown both before and after state payments. Codex wanted them in the main number; the bill starts them in 2038.

Scoring still waits on the four core checks.
