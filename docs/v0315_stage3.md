# v0.3.15 Stage 3: bug fixes, the 30% rule and a candidate refit

December 23, 2026. Branch `v0315-stage3-core`. The candidate (`choice_model/config/v0315_candidate.R`) is provisional until the owner approves it. v0.3.10 stays the reference.

## Main result

The candidate gives nearly the same policy scores as v0.3.10. The 30%-of-income rule is not why PROMPT's premium response is smaller than CBO's.

Earlier runs suggested otherwise: with no cutoff, permanent credits lower the benchmark premium by about 4.7%, against 3.4% with it. That came from a flaw. Utility has a $1,000 floor under consumption, so once a premium uses up someone's income, a higher premium costs them nothing. With no cutoff, people with almost no income bought full-price plans. Require only that a plan cost less than all of income, and the effect goes away.

| Permanent credits | v0.3.10 | 30% cutoff kept, refit | No cutoff, refit | Candidate: under 100% of income |
|---|---:|---:|---:|---:|
| Insured (M) | 3.14 | 3.14 | 2.82 | 3.15 |
| Marketplace (M) | 6.63 | 6.64 | 6.23 | 6.65 |
| Employer (M) | -3.54 | -3.55 | -3.42 | -3.55 |
| Benchmark premium (%) | -3.35 | -3.35 | -4.72 | -3.36 |
| Net federal cost, one year ($B) | 41.2 | 41.3 | 36.5 | 41.3 |

The no-cutoff column is from an earlier version that also had the withdrawn fix described below. It was already rejected, so it was not rerun.

The `budget_frac = Inf` sensitivity in v0.3.10 (S1) has the same flaw and should not be cited as evidence about premiums.

## The 30% rule

The rule for deciding was written before the test (`docs/prereg_v0315_refit.md`). Among units with no employer offer and no Medicaid eligibility, 20% hold nongroup coverage when the cheapest plan costs 30-40% of income, against 27% at 20-30%. A real cutoff would push the first number near zero, so 30% was rejected.

The evidence is thin. There are 134 units above the line; the ratio is 0.77 with a 95% interval of 0.45 to 1.22, which reaches below the 0.5 pass mark. Misreported income could also blur a real cliff. It matters little: keeping 30% or moving to 100% changes permanent credits by $0.02B.

**The plan was changed twice after results were seen.** This is the first; the second is under bug fixes. The plan called for no cutoff and one fit. That version was run and scored, and it broke in the work-requirements score: 2.33M of the 2.41M single adults who bought coverage after losing Medicaid paid more than their entire income. The 100% limit and a second fit followed. With the limit, 0.43M buy, none of them above 30% of income.

## Bug fixes, each behind its own switch

Effect on permanent credits with v0.3.10 parameters held fixed:

| Switch | What it fixes | Net cost ($B) |
|---|---|---:|
| v0.3.10 | | 41.24 |
| `fam_split_dedupe` | A family choice that repeated another one | 41.22 |
| `ledger_liab_once` | A shared tax liability was counted once per unit | 41.24 |
| `fam_imputed_offer_real = FALSE` (withdrawn) | Meant for a child's own job coverage blocking the family's credits | 41.41 |
| `single_contrib_full` (not adopted) | Singles in shared tax units pay the full contribution | 42.35 |

After review, liability is split only among units that can get a credit. The `ledger_liab_once` and withdrawn rows are from before the reviews. Table: `results/v0315_stage3/one_switch_at_a_time.csv`.

**One fix was wrong and is off.** I assumed that when a family has employer coverage but no head has an offer, the coverage is a child's own job. A second review found otherwise, and a count confirmed it. Of 772 such families (3.5M people), 4% have a child or other dependent with their own job coverage. In 75% it comes from a member the model holds constant, usually a spouse. That is a real offer and should block credits when it is affordable. I turned the fix off, corrected `fam_split_dedupe` for these families, refit, and reran everything here except the no-cutoff column and the rows noted above.

`single_contrib_full` is right when nobody else in the tax unit buys and wrong when they do. Neither setting is a fix, so it stays off, and the $1.1B gap is a known range.

## Refit

All twelve targets are matched and every stop rule passed. No parameter moves by more than 1.4%. An earlier version moved price sensitivity at ages 62-64 by 5.5%; that came from the withdrawn fix and is gone.

The first attempt failed the solver rule. The optimizer for the three employer parameters stopped with a line-search code, though three starting points agreed to seven digits. The script now restarts once from the optimizer's own answer; the rule is unchanged.

## All six policies

| | Insured (M) | | Net federal cost, one year ($B) | |
|---|---:|---:|---:|---:|
| | v0.3.10 | Candidate | v0.3.10 | Candidate |
| Permanent credits | 3.14 | 3.15 | 41.2 | 41.3 |
| Temporary credits | 3.44 | 3.45 | 39.4 | 39.4 |
| Public option | 1.50 | 1.50 | -19.0 | -19.1 |
| Medicare buy-in | 0.68 | 0.67 | 5.6 | 5.6 |
| MediKids | 1.18 | 1.07 | 30.6 | 30.0 |
| Work requirements and redeterminations | -5.27 | -5.30 | -57.4 | -57.6 |

Each now runs in 1 to 3.5 minutes, plus calibration. Full table: `results/v0315_stage3/policy_comparison.csv`.

## Backcasts

No grade changed.

| | Observed or band | v0.3.10 | Candidate | |
|---|---:|---:|---:|---|
| Credits expire: individual market | -18% (-22 to -10) | -21.2% | -21.2% | Pass |
| Credits expire: Marketplace above 400% of poverty | -35% (-55 to -35) | -28.5% | -28.6% | Fail |
| Silver loading: Marketplace at 250-400% of poverty | 8% to 14% | 47.6% | 47.5% | Fail |

After Medicaid unwinding, 69% of those who lose coverage end up uninsured in the model, against 43% in KFF's survey, and 5% move to employer coverage, against 30%. These rows are ungraded.

## Tests

The fast suite passes, including the new `test_v0315_switches.R`. All 12 slow tests passed on the corrected code. They use the default settings, so they show that nothing changed with the switches off. Afterward the imputed-offer rule was moved into a small function so it could be tested. The slow tests were not rerun for that; the family data and the permanent credits score came out identical.

A second agent reviewed the code twice. The second review found the wrong imputed-offer fix. The correction to `fam_split_dedupe` that followed was checked on the full base file but has not had its own review.

## Still wrong

- **Premium response.** The benchmark falls 3.4% under permanent credits; CBO has 7.6%. The 30% rule is ruled out. The next place to look is who joins the risk pool.
- **Silver loading** misses by a wide margin.
- **The consumption floor** still bites for people whose premium leaves them under $1,000. In the baseline, 1.61M single buyers are there, and 0.66M hold plans priced at or above their whole reported income, because the model keeps every observed choice available. Reported income is probably too low for many of them.
- **Cell pooling** (swarm item 1A.5) was not examined.
