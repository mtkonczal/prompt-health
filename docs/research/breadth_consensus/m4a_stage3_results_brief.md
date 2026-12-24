# Review brief: Medicare for America stage 3 results, worker choice

**Superseded:** both reviewers found errors, since fixed. Final numbers are in `docs/specs/medicare_for_america_build.md`.

December 23, 2026. Code: stage 3 part of `choice_model/R/32_m4a.R`, `choice_model/breadth/10_m4a_stage3.R`, `choice_model/tests/test_m4a_choice.R`. Results: `results/breadth/m4a_stage3_*.csv`. Every firm that offers today keeps offering. 2026 dollars, no long-term care. Not a score. All script checks and the fast suite pass.

## Settings after your design reviews

- **Alternatives:** all public, either worker's plan for everyone, or workers on self-only plans with the rest public. The Medicaid-based splits are gone. Identical assignments are dropped.
- **Liking for the public plan:** neutral (the household's own employer value), its Marketplace value, halfway, and a mirror case as far above neutral as the Marketplace value is below. No Medicaid value (Gemini). Mirror added (Codex).
- **Contribution:** 70% of the repriced premium. Family amount if dependents come; the second worker brings a single amount (Codex). Capped at the household's full premium in the money we count as used; the excess is reported apart. Firms under 100 workers bring nothing (Gemini; sec. 125(c) reaches only large employers). Government employers are treated like other large ones.
- **Employer plans:** claims are 83% of the premium, repriced on medical services only, with 6% added for dental, vision and hearing. Net price change: 14% lower. The deductible and limit fall with prices, so the plan pays 82% of costs against the public plan's 97%, above the 80% test.
- **Full premium** solved for adults and children together.

## Results: change in employer coverage, millions (141.4M modeled now)

| Setting | Marketplace value | Halfway | Neutral | Mirror |
|---|---:|---:|---:|---:|
| Main | -40 | -54 | -74 | -97 |
| No added benefits | -37 | -50 | -70 | -94 |
| Today's employer prices | -62 | -78 | -96 | -114 |
| Small firms also contribute | -42 | -57 | -78 | -103 |
| Today's employer share if above 70% | -45 | -61 | -82 | -105 |
| Public premium rises in dollars | -26 | -38 | -56 | -82 |

## Results: money, main setting, $B a year, people not on Medicare

| | Stage 2 | Marketplace value | Neutral |
|---|---:|---:|---:|
| People on the public plan (M) | 99 | 139 | 173 |
| Plan cost | 751 | 1,070 | 1,313 |
| Premiums | 97 | 108 | 147 |
| Contributions that follow workers | 0 | 296 | 461 |
| Federal money | 677 | 699 | 745 |

Neutral, by income: 88% leave below 200% of poverty, 82% from 200% to 400%, 40% from 400% to 600%, 31% above 600%. The full premium falls from $10,800 to $10,250 an adult.

## Against what I wrote first

- Neutral 45M to 65M: **missed, 74M.** I expected few to leave above 600% of poverty; 31% do.
- Marketplace value 10M to 30M: **missed, 40M.**
- Full premium falls a little: yes for adults; it rises for children.
- Stop rule binds: **no.** Marketplace to neutral moves enrollment by up to 37M and federal money by up to $51B. All other settings move them by up to 40M and $108B.

## Proposed conclusions

1. If every firm keeps offering, 40M to 74M people would leave employer plans, before firms respond. No point estimate.
2. Federal money moves much less than enrollment ($699B to $745B), because employer contributions follow workers from large firms. That depends on the bill's contribution rule and on our reading that small firms owe nothing.
3. Even at the Marketplace value, most people with offers under 400% of poverty would find the public plan cheaper and better. *(Not computed in the table above; tell me if you want it shown by preference before we say it.)*
4. These are long-run choices with no switching costs. Tax effects, the 8% and firms' decisions are not in them. Contributions this large change what offering costs a firm, so stage 4 has to use them.
5. Carry both endpoints into stages 4 and 5.

## Questions

1. Any coding or accounting error? Read the stage 3 code line by line, above all `m4a_choice_setup()`, `m4a_contributions()`, `m4a_choice_combos()` and how contributions enter `m4a_plan()`.
2. Is 31% leaving above 600% of poverty believable, or a sign of a problem?
3. Which conclusions would you reword or drop?
4. Did I apply the stop rule fairly? May stage 4 (rebuild the firms) start?
