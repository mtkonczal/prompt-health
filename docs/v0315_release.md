# PROMPT Core v0.3.15: release note

Approved by the owner on December 23, 2026. It replaces v0.3.10 as the reference version. v0.3.10 and earlier stay available under their tags.

## What to use

| Use | Settings | SHA-256 |
|---|---|---|
| One-year scores and the main ten-year path | `choice_model/config/v0315_literature.R` | `d980b1f6d52a39d9f7e069209ec0484603019be7d3ac5969b5702dfecbba37e9` |
| Ten-year path with gradual employer response | `choice_model/config/v0315_persistence.R` | `03a5613b5fac349f0925c8ab431fcf8e21ff0280d9c9fa2c9be2d0882491cefd` |

The write-ups and result files were made with `v0315_candidate.R` and `v0315_candidate_persistence.R`. The locked files hold the same values, and `test_v0315_switches.R` checks that.

### Rerunning the ten-year results

The locked settings alone don't reproduce the ten-year table: 2033 fails to solve at the default tolerances. The published runs loosened two of them and put the budget ledger on the model's own employer premium path. Leaving out `--esi_path=model` gives different budget numbers without any error.

```bash
Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers <tag> --config=choice_model/config/v0315_literature.R --ledger --esi_path=model --set=prem_joint_stall_tol=1e-4,offer_outer_tol=5e-4
```

For the gradual path, use `v0315_persistence.R`, add `--persist`, and start in 2026.

## What changed from v0.3.10

1. **Ten-year hand-offs between years are fixed.** [Stage 1](v0315_stage1.md)
2. **It runs 6 to 20 times faster**, with all prices solved together. [Stage 2](v0315_stage2.md)
3. **Two bug fixes, a new affordability limit and a refit.** A family choice that repeated another is gone, and a shared tax liability is counted once. A plan is now ruled out only if it costs all of a household's income, not 30%. No parameter moves by more than 1.4%. [Stage 3](v0315_stage3.md)
4. **There is a ten-year baseline and a ten-year credits score beside CBO.** [Stage 4](v0315_stage4.md)

## Results that can be cited

One year, 2026 dollars, full long-run response:

| | Insured (M) | Net federal cost ($B) |
|---|---:|---:|
| Permanent enhanced credits | +3.15 | +41.3 |
| Temporary enhanced credits | +3.45 | +39.4 |
| Work requirements and redeterminations | -5.30 | -57.6 |

Ten-year window, fiscal years 2027 to 2035:

| | PROMPT | CBO |
|---|---:|---:|
| Credits under current law | $850B | $853B |
| Permanent enhanced credits, net cost | $462B | $326B |
| Same, gradual employer response | $442B | $326B |

The close baseline match hides two offsetting misses: 9% fewer enrollees and 9% more spent on each.

**Do not cite the public option, Medicare buy-in, MediKids, mandate or Medicare for America results.** Older public option, buy-in and MediKids scores didn't match the bills. New versions that follow the bills have been run on these settings, but they are drafts. *Updated December 24, 2026:* [what v0.3.15 covers](v0315_policies.md) has every policy, its result and how it was modeled.

## Known problems

1. **Permanent credits cost about 40% more than CBO's estimate.** Coverage is close. The best lead is the credit per new enrollee, about $7,900 against CBO's $5,370, with different years and premium levels behind the two numbers. *Updated:* measured in 2026 it is $6,440, a 20% gap. With offers fixed, most of the gap is above 400% of poverty ([core checks](core_checks.md)).
2. **Two of three graded backcasts still fail.** Marketplace enrollment above 400% of poverty falls 28.6% when credits expire (observed 35%). Silver loading raises enrollment at 250-400% of poverty by 47.5% (observed 8% to 14%).
3. **Benchmark premiums respond less than CBO's**, 3.4% in one year and 4% to 5% over ten, against 7.6%.
4. **After people lose Medicaid, too many end up uninsured** (69%, against 43% in KFF's survey) and too few move to employer coverage (5%, against 30%). *Updated:* the two aren't comparable. Our test ends the Medicaid expansion; KFF surveyed people dropped in the 2023-24 reviews ([core checks](core_checks.md)).
5. **Some employer offers may follow the wrong person's employer.** A reviewer puts it at about 1.8M families. v0.3.10 has the same problem. *Updated:* about 1.8M offers are affected, and blocking employers from dropping them moves the credits result by 0.008M insured and $0.11B. Too small to matter ([core checks](core_checks.md)).
6. **The $1,000 consumption floor** still affects 1.61M single buyers in the baseline. The new affordability limit doesn't fix this: it rules out only plans that cost all of income, so a plan that leaves a household under $1,000 is still allowed, and there its price stops mattering.
7. **The gradual employer path may be too slow.** Its speed comes from ordinary year-to-year changes in firms' offers, not from how firms respond to a lasting policy change.
8. **MediKids can't yet run on these settings with parents' plans split out.** `ledger_liab_once` stops with an error when `sg_par` is on.
9. **Untested or unexamined:** how `build_families` calls the EPO rule; cell pooling (swarm item 1A.5). `test_po_report.R` fails on old and new code.

## Changes made after seeing results

The refit plan called for one fit. There were three: the first dropped the affordability limit and broke the work requirements score, and the second included a bug fix that turned out to be wrong. [Stage 3](v0315_stage3.md) and the [overnight log](v0315_overnight.md) give the details.

## Tests

On December 23, 2026, on the final code, all 21 fast tests and all 12 slow tests run for the release passed. The slow set includes the check that v0.2 still reproduces its stored results. `test_po_report.R`, which covers the old public option report, is not in that set and still fails; it is on the list in the [breadth plan](breadth_plan.md).

## Next

The draft policy runs are done: see [what v0.3.15 covers](v0315_policies.md). Next steps are in the [handoff](handoff_2026_12_24.md), and the full list of open problems is in the [breadth plan](breadth_plan.md).
