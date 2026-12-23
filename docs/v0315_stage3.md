# v0.3.15 Stage 3: bug fixes, the 30% rule and a candidate refit

December 23, 2026. Branch `v0315-stage3-core`. The candidate (`choice_model/config/v0315_candidate.R`) is provisional until the owner approves it. v0.3.10 stays the reference.

## Main result

The candidate gives nearly the same policy scores as v0.3.10. The 30%-of-income rule is not why PROMPT's premium response is smaller than CBO's.

Earlier runs suggested otherwise: with no cutoff, permanent credits lower the benchmark premium by about 4.7%, against 3.4% with it. That came from a flaw. Utility has a $1,000 floor under consumption, so once a premium uses up someone's income, a higher premium costs them nothing. With no cutoff, people with almost no income bought full-price plans. Require only that a plan cost less than all of income, and the effect goes away.

| Permanent credits | v0.3.10 | 30% cutoff kept, refit | No cutoff, refit | Candidate: under 100% of income |
|---|---:|---:|---:|---:|
| Insured (M) | 3.14 | 3.17 | 2.82 | 3.18 |
| Marketplace (M) | 6.63 | 6.67 | 6.23 | 6.68 |
| Employer (M) | -3.54 | -3.55 | -3.42 | -3.55 |
| Benchmark premium (%) | -3.35 | -3.39 | -4.72 | -3.40 |
| Net federal cost, one year ($B) | 41.2 | 41.6 | 36.5 | 41.6 |

The `budget_frac = Inf` sensitivity in v0.3.10 (S1) has the same flaw and should not be cited as evidence about premiums.

## The 30% rule

The rule for deciding was written before the test (`docs/prereg_v0315_refit.md`). Among units with no employer offer and no Medicaid eligibility, 20% hold nongroup coverage when the cheapest plan costs 30-40% of income, against 27% at 20-30%. A real cutoff would push the first number near zero, so 30% was rejected.

The evidence is thin. There are 134 units above the line; the ratio is 0.77 with a 95% interval of 0.45 to 1.22, which reaches below the 0.5 pass mark. Misreported income could also blur a real cliff. It matters little: keeping 30% or moving to 100% changes permanent credits by $0.02B.

**The plan was changed after results were seen.** It called for no cutoff and one fit. That version was run and scored, and it broke in the work-requirements score: 2.33M of the 2.41M single adults who bought coverage after losing Medicaid paid more than their entire income. The 100% limit and a second fit followed. With the limit, 0.43M buy, none of them above 30% of income.

## Bug fixes, each behind its own switch

Effect on permanent credits with v0.3.10 parameters held fixed:

| Switch | What it fixes | Net cost ($B) |
|---|---|---:|
| v0.3.10 | | 41.24 |
| `fam_split_dedupe` | A family choice that repeated another one | 41.22 |
| `fam_imputed_offer_real = FALSE` | A child's own job coverage blocked the family's credits | 41.41 |
| `ledger_liab_once` | A shared tax liability was counted once per unit | 41.24 |
| `single_contrib_full` (not adopted) | Singles in shared tax units pay the full contribution | 42.35 |

After review, the second and third switches were tightened: a head can no longer take a child's job coverage alone, and liability is split only among units that can get a credit. The rows above are from before that. The candidate uses the final versions.

`single_contrib_full` is right when nobody else in the tax unit buys and wrong when they do. Neither setting is a fix, so it stays off, and the $1.1B gap is a known range.

## Refit

All twelve targets are matched and every stop rule passed. Most parameters move by less than 1%. The exception is price sensitivity at ages 62-64, down 5.5%, which comes from the bug fixes and appears with the 30% cutoff kept too.

The first attempt failed the solver rule. The optimizer for the three employer parameters stopped with a line-search code, though three starting points agreed to seven digits. The script now restarts once from the optimizer's own answer; the rule is unchanged.

## All six policies

| | Insured (M) | | Net federal cost, one year ($B) | |
|---|---:|---:|---:|---:|
| | v0.3.10 | Candidate | v0.3.10 | Candidate |
| Permanent credits | 3.14 | 3.18 | 41.2 | 41.6 |
| Temporary credits | 3.44 | 3.48 | 39.4 | 39.7 |
| Public option | 1.50 | 1.50 | -19.0 | -19.0 |
| Medicare buy-in | 0.68 | 0.68 | 5.6 | 5.6 |
| MediKids | 1.18 | 1.08 | 30.6 | 29.9 |
| Work requirements and redeterminations | -5.27 | -5.30 | -57.4 | -57.5 |

Each now runs in 1 to 3.5 minutes, plus calibration. Full table: `results/v0315_stage3/policy_comparison.csv`.

## Backcasts

No grade changed.

| | Observed or band | v0.3.10 | Candidate | |
|---|---:|---:|---:|---|
| Credits expire: individual market | -18% (-22 to -10) | -21.2% | -21.3% | Pass |
| Credits expire: Marketplace above 400% of poverty | -35% (-55 to -35) | -28.5% | -28.7% | Fail |
| Silver loading: Marketplace at 250-400% of poverty | 8% to 14% | 47.6% | 48.3% | Fail |

After Medicaid unwinding, 69% of those who lose coverage end up uninsured in the model, against 43% in KFF's survey, and 5% move to employer coverage, against 30%. These rows are ungraded.

## Tests

The fast suite passes, including the new `test_v0315_switches.R`. All 12 slow tests pass on this code. They use the default settings, so they show that nothing changed with the switches off.

A second agent reviewed the first version of the switches without running them. The final versions have tests but were not reviewed again.

## Still wrong

- **Premium response.** The benchmark falls 3.4% under permanent credits; CBO has 7.6%. The 30% rule is ruled out. The next place to look is who joins the risk pool.
- **Silver loading** misses by a wide margin.
- **The consumption floor** still bites for people whose premium leaves them under $1,000. In the baseline, 1.61M single buyers are there, and 0.66M hold plans priced at or above their whole reported income, because the model keeps every observed choice available. Reported income is probably too low for many of them.
- **Cell pooling** (swarm item 1A.5) was not examined.
