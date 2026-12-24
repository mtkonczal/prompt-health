# Can the 2021 credits test the employer response? No, not with public data

December 23, 2026. **Stopped before looking at any offer rate from 2020 on.** No parameter changed.

## The question

The model assumes firms respond to a better outside option the way they respond to the tax price of insurance. Credits rose in 2021. If the assumption holds, employer offers should have fallen more where the model predicts bigger losses.

## The test we planned

- **Data:** share of private workers at establishments that offer coverage, by state and firm size, from the Medical Expenditure Panel Survey Insurance Component. Tables exist for every year from 2021 to 2025. We did not open them.
- **Design:** change in offer rates before and after 2021, regressed on the change the model predicts. A slope of 1 supports the model and 0 rejects it.
- **Rule set in advance:** if the test probably couldn't detect the model's own prediction, stop.

## What the check found

The noise comes from the same comparison run on earlier years (2017-19 against 2013-15), when these credits didn't exist.

| | Chance of detecting it |
|---|---:|
| Full response right away | 43% (about 70% if the predictions had no noise) |
| Gradual response, as in the locked model | 7% |
| No response (false alarms) | 5% |

Best design, private wage workers whose employers can respond.

The locked model has firms adjusting slowly, reaching on average 21% of the full response over 2022 to 2025. That is far too small for this survey to pick up. A slope near zero couldn't tell "firms don't respond" from "firms respond slowly".

The second agent tried several other designs: more years, an annual panel, smoothed predictions, and eligibility instead of offers. None caught the gradual response more than about 8% of the time. Counting only the survey's own sampling error, the most favorable case possible, gives 24%.

## What this means

- **The assumption is untested. It has not passed.** This result supports neither side.
- **Show the range.** Until there is better evidence, report coverage effects with offers fixed, gradual and full.
- **What could settle it:** data that follow the same firms over time, linked to their workers' ages, incomes and local premiums. Workers above 400% of the poverty line are the sharpest case, since they gained credits in 2021 and lost them in 2026. The survey's restricted microdata are the natural place to look. We haven't checked access, whether firms can be followed, or whether it would have enough power.

## Limits of this check

- Predictions use the 2026 credits as a stand-in for 2021. Only their spread across states matters here.
- State predictions rest on small samples, which weakens the test further. The adjustment for that is approximate.
- The earlier window overlaps the 2014 ACA rollout, so its noise may not match 2021's.

[Script](../../choice_model/diagnosis/offer_test_power.R) and [results](../../results/diagnosis/offer_test_power.csv).
