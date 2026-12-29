# Adding a policy

A one-year policy is one entry in `policy_list()` in `choice_model/R/40_policies.R`. Most need no other code.

## An example

Bring back the enhanced premium credits, but only up to 400% of poverty. In the enhanced schedule `max_fpl` is `Inf`, so change that one number:

```r
  credits_capped = list(label = "Enhanced credits up to 400% of poverty", status = "draft", employers = "full",
    spec = function(sch) list(sched_scen = modifyList(sch$enhanced, list(max_fpl = 400)))),
```

Then score it beside the full policy:

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_capped,credits_permanent
```

This prints, in millions of people and billions of dollars:

```
             policy  status employers insured employer medicaid marketplace other benchmark_pct net_federal
     credits_capped   draft      full    2.54    -1.76     0.19        3.86  0.24          -4.0        29.1
  credits_permanent citable      full    3.07    -3.73     0.28        6.71 -0.19          -3.3        42.1
```

Dropping help above 400% of poverty cuts the cost by about $13 billion and the coverage gain by about half a million people. The two took about 6 minutes together.

## The fields

| Field | Meaning |
|---|---|
| `label` | Name shown in tables |
| `status` | `"draft"` until its result has been reviewed |
| `employers` | Default employer response: `"fixed"`, `"full"`, `"temporary"`, or `"year1"` to `"year10"` |
| `spec` | A function that returns what differs from current law. Arguments after `sch` become `--options` |
| `base` | Only if the policy needs extra inputs added to the baseline. See `mandate` |
| `run` | Only if the policy can't go through `score_policy()`. See `medicare_buyin` |

What `spec` can return:

| To change | Return | See |
|---|---|---|
| Premium credits | `sched_scen`: percent of income owed at each percent of poverty (`fpl`, `pct`), the income cutoff `max_fpl`, and `below_fpl` with `below_pct` for a flat rate at the bottom | `applicable_pct_schedules()` in `00_params.R` |
| Who is eligible | `elig_modifier`: a function that takes the population table and returns it changed, with `force_full = TRUE` | `17_switches.R` |
| A public plan | `po = po_config(...)` | `28_public_option.R` |

`score_policy()` in `16_scenario.R` lists every field.

## Before you trust the number

1. **Choose the employer response on purpose.** `"full"` is a long-run answer. Show a gradual one beside it, such as `--employers=year5`.
2. **Check that it settled.** `run_policy.R` warns if the solution didn't converge or if coverage changes don't add up to zero.
3. **Test a case where you know the answer.** The policy set to zero should change nothing. A bigger version should do more. For a credit policy, zero is today's schedule:

   ```r
   source("choice_model/policies/common.R"); bc <- policy_base(); sch <- applicable_pct_schedules()
   policy_row(score_policy(bc, list(label = "zero", sched_scen = sch$current_law_2026, offers = list(mode = "perm")), include = c("state", "eval")))
   ```

   `mode = "perm"` is the full employer response.
4. **Compare it with published estimates**, on the same years and the same baseline. Don't change a setting to get closer to one.
5. **Look at who moved**, as well as the total. In R, `source("choice_model/policies/common.R"); bc <- policy_base()`, then `run_policy(bc, "credits_capped")$res$coverage` has the changes by income. Its top group is everyone above 200% of poverty, so it can't show who a cutoff at 400% or 600% affects.
6. Say what the policy leaves out, in `docs/policies.md`, under "What's missing".

To keep the answer from changing by accident, add the policy to `cases` in `choice_model/tests/test_expected_answers.R` and run it with `--cases=credits_capped --write`. Saving a new policy this way is fine. Saving over an existing one is only for a change that's meant to move results.
