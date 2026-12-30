# What's new in PROMPT

What changed in each public version, and whether it moved the numbers. The [full changelog](CHANGELOG.md) has every fix and setting.

Our main score is making the enhanced premium tax credits permanent, with employers fully adjusted. Here it is in each version:

| Version | More people insured, 2026 | Net federal cost, 2026 | Net federal cost, fiscal 2027 to 2035 |
|---|---:|---:|---:|
| 0.4.0 | 3.15 million | $41.3 billion | $462 billion |
| 0.4.1 and 0.4.2 | 3.15 million | $41.7 billion | $467 billion |
| 0.4.3 | 3.15 million | $42.0 billion | $468 billion |
| 0.4.4 | 3.07 million | $42.1 billion | $468 billion |

These are PROMPT's estimates, not CBO's. CBO's nine-year figure is $326 billion. [Would CBO get our number?](docs/cbo_and_our_number.html) looks at why ours is higher.

Only the permanent and temporary credits scores are ready to cite. Work requirements is under review, and everything else is a draft.

## 0.4.4 (December 29, 2026)

We rebuilt the population data and refit the model to the same published studies. The credits scores barely moved.

- **Two people on one job plan now pay a two-person price.** The model had charged them the full family premium when they chose coverage. This affects about 17 million people.
- **About 330,000 naturalized citizens are counted correctly.** The model had treated them as undocumented, so it left them out of credits and Medicaid.
- **New job coverage isn't free.** When a firm starts offering a plan, the pay of workers who sign up now falls to cover the firm's share. The individual mandate (draft) adds 2.5 million people to job plans. Without this fix it would be 3 million.
- **Random draws matter less.** The model uses random draws to simulate things like families' medical bills. In our tests, new draws now move the 2026 cost of permanent credits by less than $0.1 billion. It used to be about $1.6 billion.
- **Medicare for America (draft) costs more.** The net federal cost for people under 65, before state payments, is now $224 billion to $288 billion a year. It was $213 billion to $284 billion.

The model still passes only one of its three graded tests against history.

## 0.4.3 (December 29, 2026)

This version fixed errors we found in a full review of the code.

- **Ten-year credits:** people's sensitivity to prices had been drifting as incomes grew. It now stays at its 2026 level, so permanent credits cover 3.64 million more people in 2035, not 3.78 million.
- **MediKids (draft)**, covering everyone under 26 with employers not responding, costs $31.5 billion a year, down from $33.1 billion. We had left out the tax the government collects when people leave job plans.

## 0.4.2 (December 29, 2026)

No scores changed. The model now stops when it's given a bad input, says so when it can't find a stable answer, and runs its fast tests on GitHub after every change. We also listed the errors the code review found, and fixed them in the next two versions.

## 0.4.1 (December 26, 2026)

- **Permanent credits cost a little more:** $467 billion over fiscal 2027 to 2035, up from $462 billion. The model had overstated the tax the government recovers when couples leave job plans.
- **We put Medicaid work requirements under review.** Our rules were stricter than the law. With them corrected, 1.4 million to 3.0 million more people would be uninsured, not 5.3 million. Please don't cite either number yet. (In 0.4.4 the corrected range is 1.4 million to 3.1 million.)
- **We asked whether CBO would get our number.** Higher premiums in PROMPT than in CBO's 2025 baseline explain more than half of the gap.

## 0.4.0 (December 24, 2026)

The first public beta.
