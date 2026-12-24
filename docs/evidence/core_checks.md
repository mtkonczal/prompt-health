# Four core checks and the RAND conflict

December 23, 2026. Diagnosis on locked v0.3.15. Nothing here is a score, and no setting was changed. Reviewed by Codex and Gemini; their objections changed the conclusions on RAND, the mandate and credits.

## 1. RAND's credit rule: unresolved

RAND ties credits to the public plan's price and finds 0.1M to 1.2M more people insured. With employer offers fixed, our model gives anything from 0.9M fewer to 1.6M more, depending on two settings with no source: how far private insurers match the public price, and how readily buyers switch plans. Smaller credits and the model's plan-choice step could both contribute, and this test can't separate them. The generic option and CHOICE Act use current-law credits, so their main results don't rest on this rule. [Results](../../results/diagnosis/rand_credit_rule.csv).

## 2. Offers tied to the wrong person's job: too small to matter

In 1.8M families, employer coverage comes from someone the model holds constant, usually a spouse, and the model assigns the offer to another adult. About 1.8M offers are affected out of 102M, and 0.8M of those already can't be dropped. Stopping employers from dropping any of them moves the enhanced-credits result by 0.008M insured, 0.034M on employer coverage and $0.11B of $41.3B. That tests how much it could matter. It doesn't measure the true error. For the CHOICE Act (full employer response, private plans matching 25% of the cost advantage) it moves 0.006M insured, 0.039M on employer coverage and $0.09B of $22.3B. [Results](../../results/diagnosis/imputed_offers_effect.csv).

## 3. The mandate barely moves premiums: a weakness to disclose

With offers fixed, the solved benchmark falls 0.2% under a restored mandate and 4.1% under enhanced credits. The model does bring in healthier people: singles who join under the mandate have about 12% lower claims per premium dollar than current single enrollees, with everyone priced in the same silver plan. But only 1.0M singles join a pool of 7.3M, which lowers the ratio for singles by 1.3%. With families and movement between plan tiers included, the drop is 0.4%, and a slightly larger silver load brings the first-round price change to 0.2%. CBO expected premiums about 10% higher without a mandate in 2017, in a different market and with a different measure. [Results](../../results/diagnosis/mandate_pool_split.csv).

## 4. Credits cost more than CBO: with offers fixed, the gap is mostly above 400% of poverty

| | CBO, 2025-2034 | Model, 2026 |
|---|---:|---:|
| Credit per new enrollee, offers respond | $5,370 | $6,440 |
| Below 400% of poverty, offers fixed | $7,510 | $7,625 |
| 400% and above, offers fixed | $3,230 | $5,470 |
| Share of new enrollees at 400% and above, offers fixed | 51% | 29% |

The earlier $7,900 covered 2027 to 2036. In 2026 the gap is 20% instead of 47%, but that changes years, incomes and premiums together, so we can't say how much each explains. With offers fixed, the model adds fewer people than CBO above 400% of poverty, and each gets a larger credit. We have no income breakdown for the $6,440. That fits its known miss on that group when credits expired. The income rows hold employer offers fixed and CBO's don't. [Results](../../results/diagnosis/credit_cost_matched.csv).

## 5. Where people go after losing Medicaid: the comparison wasn't like for like

We had listed 69% uninsured against KFF's 43% as a miss. Our test ends the ACA's Medicaid expansion. KFF surveyed adults dropped in the 2023-24 eligibility reviews ([methodology](https://kff.org/report-section/kff-survey-of-medicaid-unwinding-methodology)). In our test 62% of those losing Medicaid are under the poverty line, where 93% end up uninsured, and nobody's job or income changes. At 100% of poverty and above, 29% are uninsured. The row should be marked not comparable: it shows neither a failure nor a success.

It leaves one warning. Only 13% of the people losing Medicaid have a job offer in the model, and only 37% of those with an offer end up on employer coverage. That could overstate uninsurance in any policy that ends Medicaid. Medicare for America's main case isn't exposed, because it enrolls people automatically. [Results](../../results/diagnosis/medicaid_exit_destinations.csv).
