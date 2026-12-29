# Results and known problems

The behavioral settings behind these results were approved on December 23, 2026 and haven't changed since. Version 0.4.1 corrected one budget line: the tax value of employer plans that cover two people. It changed costs, not coverage or premiums. Version 0.4.2 changes no results. The settings are in `choice_model/settings.R`.

## Rerunning the ten-year results

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers full
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers gradual --employers=gradual
```

The gradual path must start in 2026. Projections use slightly looser solver limits than one-year scores, because 2033 has no exact solution at the tighter ones. `choice_model/comparisons/ten_year_tables.R` turns the output into the saved tables, which it writes to `results/v041/` unless you add `--out=FOLDER`.

## What the last refit changed (0.3.10 to 0.3.15)

1. **Ten-year hand-offs between years are fixed.** [Stage 1](evidence/v0315_stage1.md)
2. **It runs 6 to 20 times faster**, with all prices solved together. [Stage 2](evidence/v0315_stage2.md)
3. **Two bug fixes, a new affordability limit and a refit.** A family choice that repeated another is gone, and a shared tax liability is counted once. A plan is now ruled out only if it costs all of a household's income, not 30%. No parameter moves by more than 1.4%. [Stage 3](evidence/v0315_stage3.md)
4. **There is a ten-year baseline and a ten-year credits score beside CBO.** [Stage 4](evidence/v0315_stage4.md)

## Results that can be cited

One year, 2026 dollars. Employers respond fully to the permanent policies and partly to the temporary one:

| | Insured (M) | Net federal cost ($B) |
|---|---:|---:|
| Permanent enhanced credits | +3.15 | +41.7 |
| Temporary enhanced credits | +3.45 | +39.6 |

Medicaid work requirements and redeterminations (-5.30M insured, -$57.6B) is under review and shouldn't be cited. The model's test is stricter than the law and the federal rule: it ignores school enrollment, household income and the SNAP exclusion.

Nine fiscal years, 2027 to 2035:

| | PROMPT | CBO |
|---|---:|---:|
| Credits under current law | $850B | $853B |
| Permanent enhanced credits, net cost | $467B | $326B |
| Same, gradual employer response | $444B | $326B |

The close baseline match hides two offsetting misses: 9% fewer enrollees and 9% more spent on each.

**Do not cite the public option, Medicare buy-in, MediKids, mandate or Medicare for America results.** Older public option, buy-in and MediKids scores didn't match the bills. New versions that follow the bills have been run on these settings, but they are drafts. [What the model covers](policies.md) has every policy, its result and how it was modeled.

## Known problems

1. **Permanent credits cost about 43% more than CBO's estimate**, $467B against $326B. Coverage is close. *Updated December 26, 2026:* higher premiums in PROMPT than in CBO's 2025 baseline explain about 57% to 69% of the gap. Part of that is our own faster growth after 2026. CBO hasn't published the premiums it used, so we reconstructed them two ways. The best lead on the rest is the tax recovered when people leave employer plans, where we appear to count much less than CBO. If CBO changed only its premiums, and kept its enrollment and employer estimates, we calculate its cost would be about $406B to $476B. If its employer tax offset also rose the way ours does, that would be about $390B to $446B. Neither is a forecast of what CBO would publish. [Would CBO get our number?](cbo_and_our_number.html)
2. **Two of three graded backcasts still fail.** Marketplace enrollment above 400% of poverty falls 28.6% when credits expire (observed 35%). Silver loading raises enrollment at 250-300% of poverty by 23.4%, against 7.9% (standard error 3.5) in the study's preferred design. At 300-400% it's 26.6% against 16.5% (8.4), inside a wide margin of error. *Updated December 25, 2026:* the earlier 47.5% came from a test that was set up wrong.
3. **Benchmark premiums respond less than CBO's**, 3.4% in the one-year score and 4.4% to 5.9% in 2027 to 2036, against 7.6%.
4. **After people lose Medicaid, too many end up uninsured** (69%, against 43% in KFF's survey) and too few move to employer coverage (5%, against 30%). *Updated:* the two aren't comparable. Our test ends the Medicaid expansion; KFF surveyed people dropped in the 2023-24 reviews ([core checks](evidence/core_checks.md)).
5. **Some employer offers may follow the wrong person's employer.** About 1.8M offers are affected, and blocking employers from dropping them moves the credits result by 0.008M insured and $0.11B. Too small to matter ([core checks](evidence/core_checks.md)).
6. **The $1,000 consumption floor** still affects 1.61M single buyers in the baseline. The new affordability limit doesn't fix this: it rules out only plans that cost all of income, so a plan that leaves a household under $1,000 is still allowed, and there its price stops mattering.
7. **The gradual employer path may be too slow.** Its speed comes from ordinary year-to-year changes in firms' offers, not from how firms respond to a lasting policy change.
8. **Unexamined:** how `build_families` calls the rule for employer-only plans, and how small calibration cells are pooled.
9. **A public plan that costs the same as private ones still moves premiums a little.** They should stay within 0.2%. They do with the starting public share the policies use (0.1%), but not with a constant 20% share, which no policy uses (0.3%).
10. **Our 2026 Marketplace enrollment is probably too low.** Our 2026 average is 15.4M people under 65, against 16.6M in CBO's February 2026 baseline. After 2026 we follow CBO's changes, not its level. CMS counted 20.2M in January and 19.2M in February. People drop out during the year, so the average will be lower than those counts. We can't yet say how a higher starting point would change the scores.
11. **Couples choose between plans using the full family premium.** The budget now values their employer plans correctly, but the choice step still charges them the worker's share of a family plan, about $7,920 a year instead of $5,170. That makes employer coverage look too expensive for about 17M people. When an employer drops coverage, these couples' wage gain is also based on the full family premium. Fixing both means recalibrating, and could move coverage as well as cost. It's first in line for the next version.
12. **The MediKids draft leaves out a tax offset.** About 3.25M people leave employer plans, and the net cost counts no tax recovered from them. Counting it would lower the cost from $33.1B to about $31B to $32B.

A code review in December 2026 found problems 13 to 17. All of them touch the scores that can be cited. They aren't fixed yet.

13. **Price sensitivity drifts in the ten-year scores.** It should stay at each person's 2026 value. Each later year recomputes it from that year's income, so it moves as incomes grow. One-year scores aren't affected unless a policy changes eligibility.
14. **The Basic Health Program credit is too high under current law.** The calculation spreads a parent's required contribution over children who are on Medicaid or CHIP. Fixing it adds about $0.2B to the 2026 cost of enhanced credits, and about $0.3B a year after that, before anyone changes coverage in response.
15. **Dropped employer plans return slightly too much tax**, about 2% on the premium involved. The worker's share of the premium is taxed as if the employer's payroll tax didn't come out of it.
16. **PolicyEngine's marginal tax rate includes state payroll taxes in 14 states.** The model treats it as federal, so it overstates what the government recovers there. Take-home income has the opposite gap: it leaves those state taxes out.
17. **Some people in the population files are misclassified.** About 0.33M naturalized citizens are coded as undocumented, which bars them from credits and Medicaid. About 2.7M families and single adults under 65 who live in someone else's home are coded as homeowners, which raises the savings they're assumed to have.

## Changes made after seeing results

The refit plan called for one fit. There were three: the first dropped the affordability limit and broke the work requirements score, and the second included a bug fix that turned out to be wrong. [Stage 3](evidence/v0315_stage3.md) gives the details.
