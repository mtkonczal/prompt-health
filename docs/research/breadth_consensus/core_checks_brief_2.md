# Review brief 2: corrected conclusions, credits against CBO, Medicaid exits, Medicare for America stage 1

December 23, 2026. Diagnosis on locked v0.3.15, not scores.

## 1. RAND, corrected

You were both right and the rejection is withdrawn. New wording:

> Tying credits to the public plan changes coverage by -0.9M to +1.6M with employer offers fixed, depending on two settings with no source (rho and lambda). RAND finds +0.1M to +1.2M. We can't say which mechanism explains the difference. Smaller credits and the model's plan-choice term could both contribute. At lambda 0.05, coverage still falls by 0.15M at 138-200% of poverty. The rho 1 case isn't a test of the credit rule, because it also cuts private prices.

One look was agreed, so this stops as unresolved.

## 2. Mandate, corrected

> The mandate's net enrollment and plan-mix changes lower the model's pooled claims-to-premium ratio by 0.4%, against 3.1% for enhanced credits. With offers fixed, the solved benchmark falls 0.2% and 4.1%. Disclose the weak response. No new version for this alone.

`choice_model/diagnosis/mandate_pool_split.R` is queued. It prices everyone in one silver plan, separates singles who join from those who leave, and shows the silver load.

## 3. Credits against CBO (core check c)

Scripts `core_checks_cd.R` and `credit_cost_matched.R` in `choice_model/diagnosis/`; results `credit_per_new_enrollee.csv` and `credit_cost_matched.csv`.

| | CBO, 2025-2034 | Model, 2026 | Model, 2027-2036 |
|---|---:|---:|---:|
| Benchmark, $ a month | about 671 (proxy) | 625 | about 780 |
| Credit per new enrollee, offers respond | $5,370 | $6,440 | $7,917 |
| Below 400% of poverty, offers fixed | $7,510 | $7,625 | |
| 400% and above, offers fixed | $3,230 | $5,470 | |
| Share of new enrollees at 400% and above, offers fixed | 51% | 29% | |

Proposed conclusion: about half of the 47% gap reflects years and premium levels. At similar premiums the model is about 20% higher. With offers fixed, most of the gap is at 400% and above, where the model adds fewer people with larger credits. Below 400% the averages match, but CBO's is a ten-year average and incomes differ, so that isn't validation.

Known weaknesses: CBO hasn't published premium dollars, so 671 is KFF's 2024 benchmark grown at CBO's September 2023 rates, which assume credits expire. The income split holds offers fixed and CBO's doesn't. Letting employers respond could add higher-income people with smaller credits.

## 4. Medicaid exits (core check d)

Results `medicaid_exit_destinations.csv`. Our test ends the ACA expansion and keeps premiums solved.

| Group losing Medicaid | People (M) | Uninsured | Employer | Marketplace | Has a job offer |
|---|---:|---:|---:|---:|---:|
| All | 9.8 | 69% | 5% | 24% | 13% |
| Under 100% of poverty | 6.1 | 93% | 3% | 1% | 10% |
| 100% and above | 3.7 | 29% | 7% | 62% | 18% |
| With an offer | 1.3 | 45% | 37% | 12% | 100% |
| KFF, adults dropped in 2023-24 and not back on Medicaid | | 43% | 30% | 15% | |

KFF surveyed 1,227 adults who had Medicaid in early 2023 ([methodology](https://kff.org/report-section/kff-survey-of-medicaid-unwinding-methodology)). About 19% said they were dropped and about half of those were back on Medicaid, so the last row rests on roughly 120 people (my arithmetic).

Proposed conclusion: the two aren't the same experiment, so 69% against 43% isn't evidence of a model failure, or of success. People in our test keep their old jobs and incomes, and most are under the poverty line, where there are no credits. Even at 100% offers the model puts only 37% on employer coverage, which could matter for policies that end Medicaid. Proposed action: relabel the row as not comparable. A fair test would need people whose income or job changed.

## 5. Medicare for America stage 1 (code)

`choice_model/R/32_m4a.R`, `choice_model/tests/test_m4a_assign.R` (passes), `choice_model/breadth/08_m4a_stage1.R` (running now; results to follow). Accounting only.

Choices to check:
- Held-constant people with two sources are placed once: employer, then Medicare, then military and other, then Medicaid.
- Medicaid dollars follow who reports Medicaid, not the place above, so they match the ledger.
- People with only Indian Health Service coverage stay put and are taken out of the uninsured.
- Employer premiums cover modeled enrollees only. Held-constant people on employer plans are counted, not priced. Is that acceptable before stage 4?
- Under-65 Medicare spending isn't priced yet, and 8% payments wait for whole firms.

## Questions

1. Do you accept the wording in 1 and 2?
2. Is "about half" in 3 supported, and is the premium proxy fair?
3. Is 4 right that the comparison should be relabeled? What does it still tell us about the model?
4. Any error in the stage 1 code or its checks? Can any check pass while the accounting is wrong?
