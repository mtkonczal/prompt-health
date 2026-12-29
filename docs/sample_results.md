# Sample results

What each command should print, to check your copy or to see a policy without running it. Changes from current law, 2026 population and dollars. People are in millions.

| Policy, employer response | Insured | Employer | Medicaid | Marketplace | Benchmark premium | Net federal cost | Minutes |
|---|---:|---:|---:|---:|---:|---:|---:|
| `credits_permanent`, full | +3.15 | -3.55 | +0.27 | +6.64 | -3.4% | +$42.0B | 2 |
| `credits_permanent`, year5 | +3.49 | -1.61 | +0.16 | +5.28 | -3.9% | +$39.2B | 2 |
| `credits_temporary`, temporary | +3.45 | -1.90 | +0.18 | +5.52 | -3.8% | +$39.8B | 1.5 |
| `work_requirements`, full (under review) | -5.30 | +0.19 | -5.85 | +0.05 | 0.0% | -$57.6B | 1.5 |
| `public_option`, year10 (draft) | +1.77 | -2.60 | +0.13 | +2.04 | -13.5% | -$17.1B | 4 |
| `choice_act`, year10 (draft) | +2.13 | -2.60 | +0.13 | +4.05 | -16.1% | -$19.8B | 2.5 |
| `mandate`, full (draft) | +4.58 | +2.74 | +0.22 | +1.46 | -0.1% | +$5.6B | 4 |
| `medicare_buyin`, full (draft) | +1.17 | -1.73 | +0.05 | -1.60 | +6.7% | +$8.3B | 3 |
| `medikids`, fixed (draft) | +3.64 | -3.25 | +7.28 | -0.32 | | +$31.5B | 3 |

For any row, put its policy and employer response in this command. The first row is:

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_permanent --employers=full
```

Add about a minute for the baseline. Times are from a 16 GB Mac laptop running two at once. Each run uses 5 to 7 GB of memory.

MediKids enrollment appears under Medicaid, because that is how the model carries it. Draft and under-review rows aren't for citing. [Results and known problems](results_and_known_problems.md) has what can be cited, and [what the model covers](policies.md) has the ranges.

The full set of saved answers is in `choice_model/tests/expected_answers.csv`. To compare your copy with all of them, run `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R`. That takes about 40 minutes; add `--cases=credits_permanent` for one.
