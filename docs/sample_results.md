# Sample results

What each command should print, to check your copy or to see a policy without running it. Changes from current law, 2026 population and dollars. People are in millions.

| Policy, employer response | Insured | Employer | Medicaid | Marketplace | Benchmark premium | Net federal cost | Minutes |
|---|---:|---:|---:|---:|---:|---:|---:|
| `credits_permanent`, full | +3.07 | -3.73 | +0.28 | +6.71 | -3.3% | +$42.1B | 2 |
| `credits_permanent`, year5 | +3.44 | -1.69 | +0.16 | +5.29 | -3.9% | +$39.0B | 2 |
| `credits_temporary`, temporary | +3.40 | -1.99 | +0.18 | +5.53 | -3.8% | +$39.8B | 2 |
| `work_requirements`, full (under review) | -5.45 | +0.14 | -5.84 | +0.06 | +0.1% | -$57.3B | 3 |
| `public_option`, year10 (draft) | +1.71 | -2.51 | +0.10 | +2.10 | -13.2% | -$16.7B | 5.5 |
| `choice_act`, year10 (draft) | +2.05 | -2.67 | +0.11 | +4.12 | -16.0% | -$19.8B | 4 |
| `mandate`, full (draft) | +4.63 | +2.50 | +0.34 | +1.60 | -0.1% | +$5.7B | 4 |
| `medicare_buyin`, full (draft) | +1.16 | -1.81 | +0.06 | -1.56 | +6.4% | +$7.8B | 5.5 |
| `medikids`, fixed (draft) | +3.64 | -3.25 | +7.28 | -0.32 |  | +$31.5B | under 1 |

For any row, put its policy and employer response in this command. The first row is:

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_permanent --employers=full
```

Add about a minute for the baseline. Times are from a 16 GB Mac laptop running one at a time. Each run uses about 8 GB of memory.

MediKids enrollment appears under Medicaid, because that is how the model carries it. Draft and under-review rows aren't for citing. [Results and known problems](results_and_known_problems.md) has what can be cited, and [what the model covers](policies.md) has the ranges.

The full set of saved answers is in `choice_model/tests/expected_answers.csv`. To compare your copy with all of them, run `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R`. That takes about 40 minutes; add `--cases=credits_permanent` for one.
