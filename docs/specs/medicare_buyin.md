# Medicare buy-in: draft spec

**Question.** What happens if people aged 50 to 64 can pay a premium to join Medicare?

## The policy

Start from the Medicare at 50 Act ([S. 5700](https://www.govinfo.gov/content/pkg/BILLS-119s5700is/html/BILLS-119s5700is.htm)). The House bill, [H.R. 7909](https://www.govinfo.gov/content/pkg/BILLS-119hr7909ih/html/BILLS-119hr7909ih.htm), is similar but adds reinsurance, expanded credits and a repeal of the 2025 health cuts, which would hide the buy-in's own effect.

| | Proposed, following S. 5700 | Current PROMPT |
|---|---|---|
| Ages | 50 to 64 | 55 to 64 |
| Benefits | Medicare Parts A, B and D, with Medicare's cost sharing | A Medicare Advantage-style plan |
| Premium | The average cost of the people who join, the same at every age | Same idea |
| Risk pool | Separate trust fund, apart from Medicare and the Marketplaces | Separate pool |
| Credits | Usable, at the amount the person would get on the Marketplace. Cost-sharing help too, treated as a silver plan | Usable |
| People eligible for Medicaid | Cannot join (about 10.7M people aged 50 to 64) | Can join |
| Supplemental coverage | Must be sold to anyone who joins | Not in the main version |
| Employers | The bill is silent | Employers can respond |

In our data, 59.9M people are aged 50 to 64: about 37.4M have employer coverage, 5.4M Marketplace coverage, and 5.2M are uninsured. Moving the starting age from 55 to 50 adds 19.3M people.

## First version

1. One new plan for people 50 to 64: Medicare prices, Medicare cost sharing, one premium.
2. The premium is solved so it equals the average cost of those who join. If no premium works, say the pool fails.
3. Marketplace premiums are solved in the same step by the shared engine.
4. Employers respond as they do to any other change. Nobody uses an employer's money to pay the premium.
5. Supplemental coverage is one alternative, not the main case. Medicare has no cap on out-of-pocket costs, so this could matter a lot.

This drops the separate solver and employer code, and with them the known error that zeroes out some families' credits (item 1A.3 of the swarm review).

## What it will be compared with

| | Join (M) | Marketplace premiums | Net insured | Federal |
|---|---:|---|---|---|
| RAND 2019, ages 50 to 64, for 2022 | 6.0 (2.8 to 7.0) | Bronze up 9% (2% to 10%) | 0 to +1.0M | Credits fall $4B (from -$6B to +$1B) |
| RAND 2019, ages 55 to 64, for 2022 | 4.8 | | +0.1M | |
| Urban 2021, ages 50 to 64, for 2020 | 2.1, under 3 in every version | Up modestly | +0.07M | +$0.1B |
| Current PROMPT, ages 55 to 64 | 2.6 | Benchmark up 1.9% | +0.7M | +$5.6B |

RAND and Urban differ almost threefold on how many people join, so landing between them proves little. The better comparison is where people come from. At ages 50 to 64, individual coverage falls 5.0M in RAND against 6.0M joining, and Urban gets 1.9M of its 2.1M from the Marketplace and other nongroup plans. At ages 55 to 64, employer coverage falls 0.2M in RAND and 0.8M in PROMPT. PROMPT takes too much from employers and too little from the individual market by this measure, the same pattern as the public option.

## Reasons not to trust a result

- The pool's premiums don't cover its costs.
- Joining is common among people with a cheap employer offer.
- The answer flips between Medicare's cost sharing alone and with supplemental coverage. Then the policy isn't defined well enough to score.

## Decisions for you

1. **Base bill and ages.** Recommend S. 5700, ages 50 to 64, with 55 and 60 as alternatives.
2. **Benefits.** Recommend traditional Medicare, not a Medicare Advantage-style plan. The current choice came from matching a generosity target halfway between Urban's and RAND's, not from a bill.
3. **Supplemental coverage.** Recommend leaving it out of the main case and showing it beside.
