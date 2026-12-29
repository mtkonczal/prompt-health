# Results and known problems

Version 0.4.4 rebuilt the population files, fixed what couples pay when they choose coverage, and fit the behavioral settings once more to the same published estimates. The headline scores barely moved. [The changelog](../CHANGELOG.md) has every fix and the settings before and after. The settings are in `choice_model/settings.R`.

## Rerunning the ten-year results

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers full
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers gradual --employers=gradual
```

The gradual path must start in 2026. Projections use slightly looser solver limits than one-year scores, because 2033 has no exact solution at the tighter ones. `choice_model/comparisons/ten_year_tables.R` turns the output into the saved tables, which it writes to `results/v044/` unless you add `--out=FOLDER`.

## What the December 23 refit changed (0.3.10 to 0.3.15)

1. **Ten-year hand-offs between years are fixed.** [Stage 1](evidence/v0315_stage1.md)
2. **It runs 6 to 20 times faster**, with all prices solved together. [Stage 2](evidence/v0315_stage2.md)
3. **Two bug fixes, a new affordability limit and a refit.** A family choice that repeated another is gone, and a shared tax liability is counted once. A plan is now ruled out only if it costs all of a household's income, not 30%. No parameter moves by more than 1.4%. [Stage 3](evidence/v0315_stage3.md)
4. **There is a ten-year baseline and a ten-year credits score beside CBO.** [Stage 4](evidence/v0315_stage4.md)

## Results that can be cited

One year, 2026 dollars. Employers respond fully to the permanent policies and partly to the temporary one:

| | Insured (M) | Net federal cost ($B) |
|---|---:|---:|
| Permanent enhanced credits | +3.07 | +42.1 |
| Temporary enhanced credits | +3.40 | +39.8 |

Medicaid work requirements and redeterminations (-5.30M insured, -$57.6B) is under review and shouldn't be cited. The model's test is stricter than the law and the federal rule: it ignores school enrollment, household income and the SNAP exclusion.

Nine fiscal years, 2027 to 2035:

| | PROMPT | CBO |
|---|---:|---:|
| Credits under current law | $861B | $853B |
| Permanent enhanced credits, net cost | $468B | $326B |
| Same, gradual employer response | $442B | $326B |

The close baseline match hides two offsetting misses: 8% fewer enrollees and 10% more spent on each.

**Do not cite the public option, Medicare buy-in, MediKids, mandate or Medicare for America results.** Older public option, buy-in and MediKids scores didn't match the bills. New versions that follow the bills have been run on these settings, but they are drafts. [What the model covers](policies.md) has every policy, its result and how it was modeled.

## Known problems

1. **Permanent credits cost about 43% more than CBO's estimate**, $468B against $326B. Coverage is close. *Updated December 26, 2026:* higher premiums in PROMPT than in CBO's 2025 baseline explain about 57% to 69% of the gap. Part of that is our own faster growth after 2026. CBO hasn't published the premiums it used, so we reconstructed them two ways. The best lead on the rest is the tax recovered when people leave employer plans, where we appear to count much less than CBO. If CBO changed only its premiums, and kept its enrollment and employer estimates, we calculate its cost would be about $406B to $476B. If its employer tax offset also rose the way ours does, that would be about $390B to $446B. Neither is a forecast of what CBO would publish. (Those figures were worked out with the 0.4.1 score, $467B.) [Would CBO get our number?](cbo_and_our_number.html)
2. **Two of three graded backcasts still fail.** Marketplace enrollment above 400% of poverty falls 30.9% when credits expire (observed 35%). Silver loading raises enrollment at 250-300% of poverty by 23.7%, against 7.9% (standard error 3.5) in the study's preferred design. At 300-400% it's 27.0% against 16.5% (8.4), inside a wide margin of error. *Updated December 25, 2026:* the earlier 47.5% came from a test that was set up wrong.
3. **Benchmark premiums respond less than CBO's**, 3.3% in the one-year score and 4.1% to 5.7% in 2027 to 2036, against 7.6%.
4. **After people lose Medicaid, too many end up uninsured** (69%, against 43% in KFF's survey) and too few move to employer coverage (5%, against 30%). *Updated:* the two aren't comparable. Our test ends the Medicaid expansion; KFF surveyed people dropped in the 2023-24 reviews ([core checks](evidence/core_checks.md)).
5. **Some families are charged too much for leaving a plan's holder behind.** When a family's plan comes from someone the model holds constant (1.4% of plan holders), dependents who stay on it are charged the full worker contribution. The household pays for the holder's own coverage either way, so the extra cost of staying is smaller. This can exaggerate switching when employer premiums change. Fixing it means modeling the holder's choice too.
6. **The $1,000 consumption floor** still affects some single buyers in the baseline (1.61M when last counted, in 0.3.15). The new affordability limit doesn't fix this: it rules out only plans that cost all of income, so a plan that leaves a household under $1,000 is still allowed, and there its price stops mattering.
7. **The gradual employer path may be too slow.** Its speed comes from ordinary year-to-year changes in firms' offers, not from how firms respond to a lasting policy change.
8. **Unexamined:** how `build_families` calls the rule for employer-only plans, and how small calibration cells are pooled.
9. **A public plan that costs the same as private ones still moves premiums a little.** They should stay within 0.2%. They do with the starting public share the policies use (0.1%), but not with a constant 20% share, which no policy uses (0.3%).
10. **Our 2026 Marketplace enrollment is probably too low.** Our 2026 average is 15.5M people under 65, against 16.6M in CBO's February 2026 baseline. After 2026 we follow CBO's changes, not its level. CMS counted 20.2M in January and 19.2M in February. People drop out during the year, so the average will be lower than those counts. We can't yet say how a higher starting point would change the scores.
11. **One mandate case has no settled answer.** At half the penalty with employers responding, the solver flips between two states about 0.001M insured apart. Scoring that case alone stops with an error, and `mandate.R` leaves it out of its table.
12. **Savings don't affect anyone's choice.** They limit what an uninsured household can be billed, but on current settings an unpaid bill carries no cost, so the limit doesn't matter.
13. **Work requirements depends on who the lottery picks.** The people who lose coverage over paperwork or a review are drawn at random, and one draw can move premiums and cost. The average over 32 draws is in `results/v044/work_requirements_average.csv`.
14. **An option for small employers misprices some couples.** If small firms can buy the public plan, only the second worker's firm qualifies, and that worker is newly offered a plan, the model splits the public plan's share evenly between the two. That misstates their tax near the Social Security cap. No published score uses the option.
15. **A tiny credit can remove a family's off-exchange choices.** The model drops off-exchange plans as soon as a household qualifies for any credit, on the logic that the same plan with a credit is better. When a premium change moves the credit from $0 to about $1, that choice disappears at once, and the family's options look much worse than they are. We haven't counted how many people this affects. In the one case we traced, a single survey family kept the solver from settling. Fixing it needs its own design and another fit.

## Changes made after seeing results

The refit plan called for one fit. There were three: the first dropped the affordability limit and broke the work requirements score, and the second included a bug fix that turned out to be wrong. [Stage 3](evidence/v0315_stage3.md) gives the details.
