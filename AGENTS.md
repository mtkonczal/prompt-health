# Working rules

PROMPT is a health-insurance microsimulation of the US population under 65. It scores policies: who gains or loses coverage, what happens to premiums and employer plans, and what it costs the federal government. The version is in `VERSION`. What comes next is in `docs/roadmap.md`.

Read first: `README.md` (what it is, how to run it), `docs/results_and_known_problems.md` (what can be cited), `docs/policies.md` (each policy), `docs/methods.md` (equations and code locations).

## Where things are

| Path | What's there |
|---|---|
| `choice_model/settings.R` | Every setting, in one list |
| `choice_model/R/` | The engine. `00_params.R` loads and checks settings, `16_scenario.R` scores a policy, `40_policies.R` defines the policies |
| `choice_model/run_policy.R`, `run_projection.R` | One-year scores, and paths to 2036 |
| `choice_model/calibration/` | The published estimates the model is fit to, and the fit |
| `choice_model/comparisons/`, `diagnosis/` | Checks against outside evidence, and studies of why results look the way they do |
| `choice_model/tests/`, `ops/` | Tests, and the scripts that run them |
| `docs/evidence/` | The record behind the settings and results. Don't edit it to match new results |

## Rules about results

1. **Nothing is fit to CBO, Urban, RAND or any outcome held out for testing.** Behavior comes from published estimates. Report misses next to hits.
2. **Match a published estimate on its own terms:** same people, same size of change, same outcome. Put its dollar amounts in 2026 dollars with the CPI-U. If the model's structure can't match it, change the structure, not the estimate.
3. **A change to a behavioral setting needs** published evidence or a bug fix, the project owner's approval, and an entry in `CHANGELOG.md`.
4. **Cleanup never changes results.** If a change is meant to move them, commit it by itself, together with the new `choice_model/tests/expected_answers.csv`, after someone compares before and after.
5. **The 2027 forecasts in `results/forecasts_2027/` never change.**
6. **Check the accounting.** Everyone is counted once, budget lines add up to the total, and premium solutions settle.
7. **Never say something ran if it didn't.** Flag any change to who is in a sample, weights, deflators, units, or what a number means.

## Running it

- Work from the top folder. Start every R command with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`.
- Run at most two model processes at once on a 16 GB machine.
- Never edit an R script while it runs.
- Don't edit `base_file/R/06_taxes_eligibility.R` unless you mean to. Even a changed comment restarts a 35-minute PolicyEngine run.
- Don't run R inside `references/code_releases/github/`. Its startup file installs packages there.
- Never commit `.rds` or `.log` files, or anything in `choice_model/output/`. Finished tables go in `results/`.

```bash
bash choice_model/ops/run_fast_tests.sh      # under 30 seconds; after every code change
bash choice_model/ops/run_slow_tests.sh      # rules checked on the real population
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R   # do the answers still match?
```

## Traps

- `data.table::set()` and `:=` change every copy that shares the table. Use `copy()` first.
- `score_policy()` changes the population table in place when `base_cal$p_file` is set. Read the file again if you need the original.
- A tax unit is identified by `PH_SEQ` and `taxunit_ID` together. Always join on both.
- The CPS weight is `MARSUPWT / 100`. The tax-unit weight `fmwt` is already in millions.
- By default employers respond fully in the first year. That's a long-run answer, not a first-year one. Pick `employers` on purpose when you score a policy.

## Writing

Short and direct. No em dashes. Use they/them for a generic person.
