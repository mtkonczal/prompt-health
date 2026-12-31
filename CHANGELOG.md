# Changelog

Each entry says what changed, why, and how the main results moved. Full files for any version are at its git tag. For a shorter version in plain English, see [What's new](WHATS_NEW.md).

## 0.5.0 (December 2026)

Historical validation and comparative methods. The engine, settings, population files, expected answers and frozen 2027 forecasts are unchanged from 0.4.4 (`15ba1d8`), so every score is too. Saved 0.4.4 results stay in `results/v044/`; the new tables are in `results/v05/`.

- **Protocol.** The tests, their comparability grades and the rules for reviewing a claim were fixed in `72d9a78` before the official runs. Most outcomes had been seen before, and each record says so. See `docs/plans/v05_stage1_test_records.md`.
- **Historical scorecard.** 14 records in `results/v05/scorecard.csv`, from `choice_model/comparisons/v05_official_scorecard.R`. A clean rebuild of the 2025 files matches the pinned ones. The [written record](docs/v05/historical_scorecard.md) has the detail, and the [page](docs/v05/historical_scorecard.html) is built by `v05_scorecard_page.R`.
    - The page leads with CBO, then history, then Urban. The eleven model comparisons were added on December 31, after the registered tests, and aren't graded.
    - Both triggers for reviewing demand below 400% of poverty fired: Marketplace enrollment for that group, -21.8%, past the -17% cutoff (plan selections fell 3.6%), and silver loading at 250 to 300% of poverty, +23.7% against +7.9% (SE 3.5).
    - Separately, February paid Marketplace enrollment at all incomes is a material discrepancy: -23.1% against -12.0%.
    - Worker take-up of employer coverage is -0.106, just outside the published range of -0.10 to -0.03. It was -0.087 in 0.3.
    - The 2021-22 credit expansion couldn't be simulated. The evidence table is there instead.
- **Enhanced credits case study.** Nine one-year runs and 13 nine-year runs, one of which doesn't converge and is reported as such. On our reconstructions of CBO's 2025 premiums, the FY2027 to 2035 cost falls from $468.1B to between $353.8B and $373.6B, which closes 67% to 81% of the $141.7B gap. Those runs land 0.9% to 2.1% under their premium targets. A rough correction gives 61% to 74%.
- **Employer tax offset.** Over similar years, PROMPT recovers about as much tax per person leaving employer coverage as CBO's June 2024 estimate implies ($2,846 against about $2,886 a year). That doesn't support the tax offset as the main lead on the rest of the gap, as earlier pages suggested.
- **Comparative methods.** A brief, a reader guide, two slide decks and a 53-claim source matrix on PROMPT, CBO's HISIM2, Urban's HIPSM and RAND's COMPARE.
- **Next steps.** Ten ranked proposals, with tests that could change our minds, in `results/v05/v06_proposals.csv` and the [decision memo](docs/v05/v06_decision_memo.md). The memo recommends keeping the two credits scores citable with three caveats. No citation status has changed.
- **Release manifest.** `results/v05/v05_release_manifest.csv` lists each 0.5 file with its SHA-256, command and versions.

## 0.4.4 (December 2026)

The population files are rebuilt, couples are charged the right premium when they choose coverage, and the model is fit once more. The published estimates it is fit to are the same. These are PROMPT's scores, not CBO's.

| | 0.4.3 | 0.4.4 |
|---|---:|---:|
| Permanent credits, 2026, employers respond fully | +3.15M, $42.0B | +3.07M, $42.1B |
| Permanent credits, year 5 of a gradual response | +3.49M, $39.2B | +3.44M, $39.0B |
| Permanent credits, FY2027 to 2035, full response | $468B | $468B |
| Permanent credits, FY2027 to 2035, gradual response | $445B | $442B |
| Permanent credits, insured in 2035, full response | +3.64M | +3.62M |
| Credits under current law, FY2027 to 2035 | $855B | $861B |
| Temporary credits, 2026 | +3.45M, $39.8B | +3.40M, $39.8B |
| Work requirements, one draw (under review) | -5.30M, -$57.6B | -5.45M, -$57.3B |
| Work requirements, average of 32 draws (under review) | not run | -5.43M, -$57.8B |
| Generic public option, year 10 (draft) | +1.77M, -$17.1B | +1.71M, -$16.7B |
| CHOICE Act, year 10 (draft) | +2.13M, -$19.8B | +2.05M, -$19.8B |
| Individual mandate (draft) | +4.58M, $5.6B | +4.63M, $5.7B |
| Medicare buy-in (draft) | +1.17M, $8.3B | +1.16M, $7.8B |
| MediKids (draft) | +3.64M, $31.5B | +3.64M, $31.5B |
| Medicare for America, under 65, net federal cost before state payments (draft) | $213B to $284B | $224B to $288B |
| Medicare for America, change in employer coverage (draft) | -114M to -34M | -113M to -42M |

**Settings changed by the refit.** The old settings missed every target by less than one standard error on the corrected code, so this is not evidence that the model predicts better. Don't read the ups and downs across ages as real differences in behavior.

| Setting | 0.4.3 | 0.4.4 |
|---|---:|---:|
| Price sensitivity at ages 28.5, 34.5, 40.5, 46.5 | 43.41, 43.24, 42.89, 38.09 | 43.03, 43.41, 44.81, 37.28 |
| Price sensitivity at ages 52.5, 58.5, 63 | 38.53, 31.94, 32.51 | 38.98, 32.25, 34.44 |
| How price sensitivity falls with income | 0.877 | 0.874 |
| Employer offer response, under 100 workers | 0.000319 | 0.000333 |
| Employer offer response, 100 to 999 workers | 0.000622 | 0.000665 |
| Employer offer response, 1,000 or more workers | 0.000357 | 0.000379 |

**Population files**

- **People who report citizenship are treated as citizens.** About 0.33M naturalized citizens had been coded as undocumented, which barred them from credits and Medicaid. Brazil now counts in South America in the legal status controls.
- **Federal tax rates leave out state payroll taxes**, and take-home income subtracts all payroll taxes, each worker's own. 66.7% of dividends are treated as qualified.
- **Only the householder's own unit is coded as owning the home.** About 2.7M others had been too. On current settings savings don't change anyone's choice.

**Employer plans**

- **Couples pay the two-person premium when they choose coverage**, not the family one. About 17M people are affected. The same rule now covers credit eligibility, the mandate and the pay that follows a dropped plan.
- **A worker whose employer starts offering a plan gives up the pay that covers it**, the mirror image of a dropped plan. This is why the mandate now adds less employer coverage (+2.50M, not +2.74M): without it the gain would be 2.98M, at the same net cost.
- **The mandate at half the penalty with employers responding now has a settled answer**, +2.68M insured and $2.4B.
- **When a family's plan comes from someone the model holds constant**, the offer uses that person's firm, pay, tax return and survey weight. If the family leaves the plan, the budget keeps that person on it.
- **The tax lost on a new plan is worked out from the lower pay**, which matters near the Social Security cap.

**Random draws**

- **Draws belong to people, not to rows**, so a rebuild that changes a few people no longer reshuffles everyone.
- **Family spending uses 200 draws, spread evenly.** Changing the seed moves the 2026 cost of permanent credits by under $0.1B, down from about $1.6B with the old method. A run now needs about 8 GB of memory.
- **Work requirements has an average over 32 draws** in `results/v044/work_requirements_average.csv`, from `choice_model/comparisons/work_requirements_draws.R`.
- **The corrected work requirements cases were rerun.** With the corrections on, 1.4M to 3.1M more people are uninsured (1.4M to 3.0M before) and net federal spending falls by $14B to $33B. The eight cases are in `results/v044/work_requirements_corrected.csv`. Three side cases from 0.4.1 were not rerun.

**Medicare for America (draft)**

- **It now prices employer plans the way the rest of the model does.** It had its own copy of the prices, which missed the two-person premium and people the model holds constant. A check that compares the two failed when 0.4.4 changed the main model, which is how this came to light.
- **Plans held by someone the model holds constant** now count in what their employer spends. When a firm drops a plan, its whole cost becomes pay at the same total cost to the employer. The tax on that was slightly too high.
- **Workers outside the choice model** have their share of the premium grown at the rate for worker contributions, not for premiums.
- The solver stops once the full premium has settled and fewer than one person is still moving. The allowance for random noise in one check went from $60 to $100.

**Not rerun:** the figures in [Would CBO get our number?](docs/cbo_and_our_number.html), which use the 0.4.1 score, and the count of buyers at the $1,000 floor, from 0.3.15.

## 0.4.3 (December 2026)

Fixes for errors the code review found, where no new fit was needed. No behavioral setting changed. These are PROMPT's scores, not CBO's.

| | 0.4.1 and 0.4.2 | 0.4.3 |
|---|---:|---:|
| Permanent credits, 2026, employers respond fully | +3.15M, $41.7B | +3.15M, $42.0B |
| Permanent credits, FY2027 to 2035, full response | $467B | $468B |
| Permanent credits, FY2027 to 2035, gradual response | $444B | $445B |
| Permanent credits, insured in 2035, full response | +3.78M | +3.64M |
| Credits under current law, FY2027 to 2035 | $850B | $855B |
| Temporary credits, 2026 | +3.45M, $39.6B | +3.45M, $39.8B |
| Generic public option, year 10 (draft) | +1.73M, -$17.0B | +1.77M, -$17.1B |
| Individual mandate (draft) | +4.53M, $5.3B | +4.58M, $5.6B |
| Medicare buy-in (draft) | +1.16M, $8.1B | +1.17M, $8.3B |
| MediKids (draft) | +3.64M, $33.1B | +3.64M, $31.5B |

Work requirements and the CHOICE Act barely move. Medicare for America costs about $0.2B more.

- **Price sensitivity stays at its 2026 value.** Later years were recomputing it as incomes grew. This is why coverage gains shrink in the ten-year credits scores.
- **The Basic Health Program credit is worked out for the adults who would be on the plan.** It had shared their required contribution with children on Medicaid or CHIP. This adds about $0.2B to the 2026 cost of enhanced credits.
- **Dropped employer plans are taxed at fixed total compensation**, worker's share included. The tax recovered falls by about 2%.
- **A return's tax liability is split by household unit, not by person.** This moves dollars between outlays and revenue, not net cost.
- **MediKids counts the tax recovered when people leave employer plans**, and a credit can't exceed the price of the plan it pays for.
- **The mandate charges each tax return on its own income**, and its receipts are a line in the federal budget. At half the penalty with employers responding, the solver finds no settled answer, so that case is left out of the table.
- **The public option follows the same rules as private plans** for off-exchange sales and for counting members. In the buy-in, people who leave a bronze or gold plan leave its preference behind.
- **Projection baselines must reach CBO's enrollment or the run stops.** The premium solvers also look further for the other side of a small price jump.
- **Not rerun:** the tests against history, and the figures in [Would CBO get our number?](docs/cbo_and_our_number.html), which use the 0.4.1 score.
- New tables are in `results/v043/` (ten-year credits, the public option and CHOICE) and `results/policies/` (MediKids, the mandate and Medicare for America).

## 0.4.2 (December 2026)

Cleanup after a full code review. No results changed. The review also found errors that do affect scores; they were listed as problems 13 to 17 in that version's [Results and known problems](docs/results_and_known_problems.md), and the next two versions fix them.

- **Bad inputs stop the run.** Before, a mistyped year or option could be ignored, run as code, or appended to an old output file. Settings, prices, offers and choice probabilities are checked too. `--overwrite` keeps an earlier projection until the new one finishes.
- **Solvers say when they fail.** The buy-in reports whether employer offers settled, and calibration prints its largest miss in each group.
- **The fast tests run on GitHub for every change.** New tests cover bad inputs, the frozen 2027 forecasts and state CHIP shares. Budget lines must now add up to the total within a dollar.
- **Rebuilding the population files takes longer the first time.** The PolicyEngine cache now checks everything PolicyEngine depends on, so results saved by earlier versions won't be reused. That run takes about 35 minutes. The health spending models are also refit.
- Comparison scripts no longer write into the frozen 0.3.15 results folder, and the old CBO brief says it is superseded.

## 0.4.1 (December 2026)

One setting changed. Budget totals moved, and no coverage, premium or credit number did.

- **Couples on an employer plan are now taxed as couples in the budget ledger.** Two people on one plan were counted at the family premium. They are now at 68.1% of it, the employee-plus-one share in the 2025 MEPS-IC (`ledger_ee1_tier`). When people leave employer plans the government recovers less tax, so most scores cost more. Permanent credits cost $41.7B in 2026, up from $41.3B, and $467B over 2027 to 2035, up from $462B ($444B, up from $442B, if employers respond gradually). **Known limitation:** couples still weigh the full family contribution when they choose coverage, and the wage gain when their firm drops coverage still uses the full family employer premium. About 8.6M two-person plans are affected. Among the drafts, the Medicare buy-in moves most, from $7.5B to $8.1B, and the mandate goes the other way, from $5.6B to $5.3B.
- **Why permanent credits cost more here than at CBO.** [Would CBO get our number?](docs/cbo_and_our_number.html) reprices CBO's September 2025 estimate at later premiums. Higher premiums in PROMPT than in CBO's 2025 baseline explain about 57% to 69% of the gap. `choice_model/comparisons/cbo_todays_premiums.R` redoes the arithmetic, and `results/cbo_todays_premiums/` has the tables.
- **New result tables are in `results/v041/`:** the ten-year credits scores, the public option and CHOICE runs, and Medicare for America's starting dollars (employer premiums $1,217B, not $1,294B). They also hold the credits score on six premium paths and the corrected work requirements cases. The older tables stay as the record.
- **Medicaid work requirements is under review.** The model's test is stricter than the law and the federal rule on school, household income and SNAP. Corrections are in the code as options, all off by default. With them on, 1.4M to 3.0M more people are uninsured, not 5.3M. That range also rests on corrections for caregivers, the child rule and Indian Health coverage, and on a flat paperwork loss rate.
- **Silver loading backcast corrected.** The old test added a silver load to prices that already had one. It now starts from broad loading, like the study. At 250-300% of poverty enrollment rises 23.4% (study 7.9%), and at 300-400% 26.6% (study 16.5%). It replaces 47.5% against 8% to 14%, and still fails.
- **Arkansas comparison corrected.** A bug let the work rule reach adults outside ages 30 to 49. The Medicaid loss is now 30.8% of everyone eligible aged 30 to 49, enrolled or not, instead of 72.2%. Of people enrolled in the model it's 38% to 49%, about three times the 14.5% of enrollees that age the state removed. (The 25% usually quoted is of people subject to the rule, which stopped at 100% of poverty.)

## 0.4.0 (December 2026)

The first public beta. The model and settings are the same as 0.3.19, and so are the results except for one draft table row.

- New slides, and a one-page graphic comparing the enhanced credits result with CBO, Urban and 2026 (`report/coverage_graphic.png`).
- The roadmap is rewritten for someone new to the project.
- Source documents (`references/`) are no longer in the repository.
- Medicare for America, stage 3: the "Employee-plus-one tier" row in `m4a_stage3_cases.csv` was saved before an engine fix (`6e11bab`) and is now up to date. In it, employer enrollment falls by 1.1M to 2.0M less, federal money is $3.2B to $4.5B higher, and the two stop-rule figures move by $0.8B and $1.3B. No conclusion changes.

## 0.3.19 (December 2026)

Made for someone who has just downloaded it, and their AI. No results changed.

- `check_setup.R` says what a computer still needs.
- `docs/sample_results.md` has the expected numbers, run times and memory. `docs/add_a_policy.md` shows how to add a policy.
- `get_data.R` checks the files you already have as well as the ones it downloads, starts a rebuild only when `data/processed/` is empty, and keeps a copy of the tables in `base_file/output/` before rewriting them.
- `AGENTS.md` starts with what to run first and what the model can't tell you.
- MIT license for the code. Data and documents from other sources keep their own terms.

## 0.3.18 (December 2026)

`get_data.R` gets the data. No results changed.

- `small` fetches the three finished population files, 76 MB. `rebuild` downloads the public sources, 186 MB, and builds those files again.
- `data/sources.csv` lists each file with its source, SHA-256 and terms. Downloads that don't match are refused, and data files already there are never replaced.
- The small government tables, some of them downloaded by hand, are in one bundle, so no step needs a person.

## 0.3.17 (December 2026)

Cleanup. No results were meant to change, and `choice_model/tests/test_expected_answers.R` checks them against 0.3.16.

- All settings are in `choice_model/settings.R`. The versioned settings files and presets are gone.
- The gradual employer response is one option, so its yearly rate and the temporary-policy multiplier can't be set separately by mistake.
- `run_policy.R` scores any policy by name.
- `run_projection.R` now defaults to what the published ten-year runs used: the federal budget lines on, employer premiums from the model's own path, and slightly looser solver limits. In 0.3.16 these were options you had to add, so a bare command gives different numbers now.
- Removed code that no current setting or policy uses: the transition layer, the 2019 utility form, displaced-income rules, the fast projection path, separate insurance for young adults on parents' plans, state budget effects, and others.
- Tests run on current settings and are named for what they check.
- Removed the reports, slides, scorecards and logs of versions 0.2 to 0.3.10. The tag `pre-cleanup` has them.

## 0.3.16 (December 2026)

Same settings as 0.3.15. New policy code: individual mandate, Medicare buy-in, MediKids, CHOICE Act and Medicare for America. New methods document and report.

## 0.3.15 (December 23, 2026)

Settings approved. Ten-year hand-offs fixed, two bugs fixed, and a plan is now ruled out only if it costs all of a household's income, not 30%. After a refit no parameter moved by more than 1.4%. Details: `docs/evidence/v0315_stage1.md` to `v0315_stage4.md`.
