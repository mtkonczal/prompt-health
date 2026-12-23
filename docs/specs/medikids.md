# MediKids: draft spec

**Question.** What does it cost, and who gains coverage, if everyone under 26 can enroll in Medicaid whatever their income?

## The policy

The MediKids Act ([S. 5037](https://www.govinfo.gov/content/pkg/BILLS-119s5037is/html/BILLS-119s5037is.htm), July 2026).

| | In the bill | Current PROMPT |
|---|---|---|
| Ages | Under 26 | 0 to 18 |
| Income test | None | None |
| Immigration status | Doesn't matter | Same |
| Automatic enrollment | Only babies born two or more years after enactment | Not included |
| Everyone else | Eligible, but must sign up | Families choose |
| Opting out | Allowed for automatically enrolled children with other coverage that includes essential health benefits | Not included |
| Marketplace credits | Kept by people who are eligible but don't enroll | Same |
| Federal share | 100% for people who would not have qualified on January 1, 2025 | Same |
| Provider rates, premiums, new financing | Not mentioned | Medicaid average cost |

The bill contradicts itself on when eligibility starts: two years after enactment in one place, on enactment in another. This spec uses two years.

In our data, about 38M people aged 0 to 18 and 20M aged 19 to 25 are not eligible for Medicaid today. Of those, 2.1M and 3.5M are uninsured. Another 2.6M under 26 are uninsured but already eligible. **The current score leaves out the ages with more uninsured people.**

## First version

Count people in three groups. Do not ask families to choose among plans.

1. **Babies born after the start date.** All enrolled, less a share who opt out. If enactment is in early 2027, that is about eight birth years by the end of 2036.
2. **Newly eligible people who must sign up.** Apply published sign-up rates, separately for those who are uninsured and those with private coverage.
3. **People already eligible.** No change in the main case. Show one alternative where publicity brings more of them in. The 100% federal share does not cover them.

Then: cost per person by age, the federal share, revenue from lower employer premiums, and any effect on Marketplace premiums from the shared engine. Employers keep offering coverage in the main case.

## What it will be compared with

We have no CBO, RAND or Urban score of this bill. The check is on the pieces:

- **Leaving private coverage.** Research on past expansions of children's coverage is the natural source, but no paper on it is in `references/`. File those papers and record their estimates before any score.
- **The limits of that research.** Past expansions covered lower-income children. Here most newly eligible people have higher incomes and private coverage, so their behavior is a real unknown. Show a wide range.

## Reasons not to trust a result

- The cost depends mostly on the assumed share leaving private coverage. That is likely, and it should be the headline uncertainty.
- Children keep employer coverage and Medicaid at once, and the model charges full cost for both.
- Coverage losses appear in families with nobody under 26.

## Decisions for you

1. **Ages.** Recommend the full bill, under 26, with 0 to 18 shown separately.
2. **Method.** Recommend published sign-up rates over the family choice model. It is easier to explain and check, but it can't show how families trade off price.
3. **Federal share for children now in separate CHIP programs.** The bill is unclear on whether they count as newly eligible. Recommend showing both.
4. **Start.** Recommend enactment in early 2027 and coverage from 2029.
