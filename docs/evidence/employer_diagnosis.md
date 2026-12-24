# Why so many people leave employer coverage: diagnosis

December 23, 2026. Diagnosis only: no model code or locked setting changes, and nothing here is a score.

## Answer

**Both, and they can be separated.** Nearly half of CHOICE's employer loss is a CHOICE error: the model sells the public plan off the exchange, which the bill bars. The rest comes from a deep price cut, current law's credit rule, and an employer response that every policy shares. We found no arithmetic error in the shared part, but it rests on an assumption no study we have tests.

A second agent reviewed the code separately and got the same fixed-offer results.

## Results

Millions of people, one year, full response. Diagnosis, not scores.

| CHOICE Act at Medicare rates (public plan 32% cheaper) | Employer, offers fixed | Employer, employers responding | Insured, employers responding |
|---|---:|---:|---:|
| As first run | -2.89 | -6.41 | +3.41 |
| Sold only on the exchange | -1.30 | -3.54 | +2.48 |
| Same, with credits tied to the public plan's price | -0.36 | -1.14 | -1.10 |

| Exchange only, smaller discounts | Employer, offers fixed | Employer, employers responding |
|---|---:|---:|
| 20% cheaper | -0.54 | -1.45 |
| 10% cheaper | -0.10 | -0.27 |
| 20% cheaper, credits tied to the public plan | +0.05 | +0.01 |

**1. The off-exchange error.** People with no credit could buy the same cheap plan in two places, and the model treats those as two different products. Removing it cuts lost offers from 2.65M workers to 1.66M.

**2. The gap with RAND is partly a difference in policy.** In [RAND's report](https://www.rand.org/content/dam/rand/pubs/research_reports/RR3100/RR3153/RAND_RR3153.pdf) (Tables 2.1 and 3.1, Figure 3.1), exchange plans 27% and 10% cheaper cost employers 0.4M and 0.1M people. (The second agent read the 27% and 10% from a chart.) RAND ties credits to the public plan. S. 3599 leaves current law in place, which sets credits by the second-lowest silver plan. Under RAND's rule our loss runs from none to 1.1M for discounts of 20% to 32%, a range that includes RAND's 0.4M.

**That is not a match.** Under the same rule our insured count falls by about 1M, while RAND's uninsured fall by 1.2M. Smaller credits outweigh the cheaper plan in our model and not in RAND's. We don't know why. RAND also makes its public plan less attractive in proportion to its lower payment rates; ours has no such penalty.

**3. The employer response.** The code does what it says: dollars are annual, signs are right, and nothing is counted twice. Averaging across coworkers lowers lost offers rather than raising them.

| | Average change in an offer's value | Offers lost (M workers) | Share at firms under 25 |
|---|---:|---:|---:|
| CHOICE, exchange only | -$481 | 1.66 | 55% |
| Enhanced credits | -$581 | 2.05 | 55% |

The average covers workers whose employers can respond.

The two behave alike, so nothing about CHOICE is special here. The response is matched to Abraham, Feldman and Graven, who measured what firms do when **employer coverage** gets more expensive. We apply it when the **alternative** gets better. That is reasonable if firms weigh what coverage is worth to their workers, but the study didn't test it.

The same goes for workers who turn down an offer they still have. That response comes from people buying their own coverage, not from people with job offers.

## What this means for the core model

- **Fixing CHOICE changes nothing else.** The off-exchange rule is only in the public plan code. Now fixed, and the [rerun](breadth_results.md) matches the table above.
- **Changing the employer response would move the credits score.** It supplies 2.7M of that policy's 3.5M loss. It would need a new version and owner approval.
- **There is no evidence yet that it needs changing.** Matching CBO on credits doesn't prove it right, and missing RAND on CHOICE doesn't prove it wrong.

## A test that doesn't use CBO or RAND

Credits rose in 2021. Did firms drop coverage where the model says they should have? Compare the change in offer rates by state and firm size (MEPS-IC, through 2024) with the change the model predicts from earlier data. Report the result and don't refit to it.

**Outcome: stopped.** The data exist through 2025, but the test would almost never detect the model's gradual response. See the [power check](offer_test_plan.md). The steps we set:

1. Check that the data exist at that detail. Our state file stops in 2019.
2. Work out whether the test could detect the effect before looking at any outcome. If it can't, stop.
3. Two weak points: the credits were temporary, and firms adjust slowly. A small response could mean slow rather than none.

## Buy-in

Not examined here. The [comparison](breadth_results.md) used RAND's estimate for ages 55 to 64 (-0.2M). For 50 to 64, our policy, RAND has -0.4M across everyone under 65 (RR-4246, Table 3.1), against our -1.7M.

## Files

[Script](../../choice_model/diagnosis/employer_loss.R) and [results](../../results/diagnosis/). The plan below is as written before the runs, except that test 5 was done by the second agent as a code review, and the credit rule test was added after it pointed out RAND's rule.

## The question we started with

The model takes 6.4M people out of employer coverage under the CHOICE Act, 1.7M under the buy-in and 3.5M under permanent enhanced credits. Is that a CHOICE problem or a problem in the shared model?

## Plan, written before any run

| | Test | What it tells us |
|---|---|---|
| 1 | Offers fixed, CHOICE: count who leaves employer coverage, by whether they go on or off the exchange, whether a credit is open to them, and income | Where the 2.9M comes from |
| 2 | CHOICE with the public plan sold only on the exchange, offers fixed and responding | Size of the off-exchange error |
| 3 | CHOICE at smaller price discounts | Whether the public plan's price cut is simply larger than the one RAND studied |
| 4 | Lost offers by firm size and by how much the outside option improved, for CHOICE and for enhanced credits | Whether the employer response behaves the same way in both |
| 5 | Employer response recomputed by hand from its own formula | Whether the code does what it says |

## What we expected

- Test 2: most of the fixed-offer loss goes off the exchange or to people with no credit. But someone denied off-exchange sales can usually buy the same plan at full price on the exchange, so closing the off-exchange door may recover less than the 4.1M suggests.
- Test 3: losses rise faster than the discount.
- Test 4: the response per dollar is the same in both policies, by construction. CHOICE differs because it improves the outside option for nearly every worker, while credits improve it mainly for those who qualify.

RAND and CBO numbers are for comparison only. No setting gets tuned to them.
