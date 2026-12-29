# What the model covers: policies, results and process

December 29, 2026. One-year results use the 2026 population and 2026 dollars. The ten-year credits score uses each year's population and dollars. [Results and known problems](results_and_known_problems.md) covers the model itself.

**Only the two enhanced credits results can be cited.** Work requirements is under review, and the rest are drafts.

## Results

| Policy | Insured (M) | Employer coverage (M) | Net federal cost, one year ($B) | Employer response | Status |
|---|---:|---:|---:|---|---|
| Permanent enhanced credits | +3.15 | -3.5 | +42 | Full | Citable |
| Temporary enhanced credits | +3.45 | -1.9 | +40 | Reduced, because the policy is temporary | Citable |
| Medicaid work requirements and redeterminations | -5.3 | +0.2 | -58 | Full | Under review |
| [Generic public option](evidence/generic_to_choice.md) | +1.8 to +2.5 | -2.8 to -2.6 | -17 to -8 | Gradual, year 10 | Draft |
| [Affordable CHOICE Act](evidence/generic_to_choice.md) | +2.1 to +2.7 | -2.6 to -2.4 | -20 to -9 | Gradual, year 10 | Draft |
| [Medicare for America](specs/medicare_for_america_build.md), under 65 | +25.4 if everyone uninsured is enrolled automatically | -114 to -34 | +213 to +284, before state payments | None to every firm that saves | Draft |
| [Individual mandate](evidence/breadth_results.md), full penalty | +4.6 | +2.7 | +6 | Full | Draft |
| [Medicare buy-in](evidence/breadth_results.md), 50 to 64 | +1.2 | -1.7 | +8 | Full | Draft |
| [MediKids](evidence/breadth_results.md), under 26, middle case | +3.6 | -3.3 | +32 (11 to 43) | None | Draft |

**Tables behind the drafts:** [public option and CHOICE](../results/v043/generic_to_choice.csv), [mandate](../results/policies/mandate.csv), [MediKids](../results/policies/medikids.csv), and [Medicare for America](../results/policies/m4a_stage5_cases.csv). The buy-in is in the [saved answers](../choice_model/tests/expected_answers.csv). [Which files are older](../results/policies/README.md).

**Why work requirements is under review:** the model's test is stricter than the law and the federal rule. It ignores school enrollment, household income and the SNAP exclusion, so it probably overstates losses. **With those corrected, 1.4M to 3.0M more people are uninsured**, not 5.3M, and net federal spending falls by $15B to $33B. The range depends mostly on how many people who qualify lose coverage over paperwork (2% to 21%), and a little on whose income counts, which is a legal question we haven't settled. It also rests on corrections for caregivers, the child rule and Indian Health coverage, and on a flat paperwork loss rate. The corrections are options, off by default, so the table above still shows the old score. Don't cite either one. [All eleven corrected cases](../results/v041/work_requirements_corrected.csv).

Don't rank these. They use different employer responses, and the ranges mean different things. For the generic option and CHOICE, the range is whether private insurers match a quarter of the public plan's price advantage or none of it.

## Beside outside estimates

No behavioral setting was fit to these. The work requirements row isn't an independent test: the model takes its redetermination loss rate and the split between paperwork and other losses from CBO. Years, designs and populations differ throughout.

| Policy | Ours | Outside |
|---|---|---|
| Permanent credits, 2027 to 2035 | $468B; insured +3.4M in 2027 | CBO: $326B; +3.5M in 2027 |
| Work requirements and redeterminations (under review) | -5.3M insured, uncorrected | CBO: -6.0M, summed from its parts |
| Public option (CHOICE) | +2.1M to +2.7M insured; employer -2.6M to -2.4M | RAND 2020, Marketplace only: +0.1M to +1.2M; employer -0.4M to -0.1M. RAND ties credits to the public plan and CHOICE doesn't |
| Medicare buy-in, 50 to 64 | +1.2M insured; +$8B | RAND 2019: 0 to +1.0M insured; credit spending alone changes by -$6B to +$1B. Urban 2021: +0.07M; +$0.1B |
| Individual mandate | +4.6M insured | CBO, November 2017: 4M more uninsured in the first year without it, 13M by 2027. It later lowered that |
| Medicare for America | Employer coverage down 21% to 70% | Avalere 2019, for Medicare Extra in 2031: down 21% |
| MediKids | +3.6M insured | We found no score of this bill |

## How each was modeled

One model runs all of them: the same people, calibration and budget rules. Each policy changes who is eligible, what plans cost, or what firms do.

- **Enhanced credits.** The credit schedule changes, premiums settle again, and employers respond. The temporary version uses a weaker employer response.
- **Work requirements and redeterminations (under review).** Adults who fail an hours or earnings test lose Medicaid, along with an equal number who qualify but lose it over paperwork. Separately, six-month reviews remove 10% of Medicaid expansion enrollees subject to them, using CBO's rate. Anyone caught by both is counted once.
- **Generic public option and CHOICE.** A public plan is added at each metal tier, priced from what it pays providers. The generic version pays above Medicare rates and sells on and off the exchange. CHOICE pays Medicare rates and sells only on the exchange. Employers respond gradually: about 7% of the full response in year 1 and 50% by year 10. "Year 10" means ten years of adjustment on the 2026 population, not a budget projection.
- **Medicare for America.** Six stages: who moves, what the plan costs, what workers choose, simulated firms, what firms choose, and a comparison with Avalere. It uses the model's people and choices but not its employer response, which was measured on small price changes. Firms follow cost rules instead. No path over time.
- **Individual mandate.** The 2018 penalty in 2026 dollars, as a cost of being uninsured. Each tax return owes its own penalty, and receipts count toward net cost. Run at full and half strength. At half strength with employers responding the solver finds no settled answer, so that case is left out.
- **Medicare buy-in.** Traditional Medicare sold at ages 50 to 64 in its own risk pool.
- **MediKids.** Medicaid open to everyone under 26. Sign-up rates are assumed from published studies, with low and high cases, not predicted by the model.

Expectations were [written down](evidence/breadth_expectations.md) before the first runs. Two AI reviewers checked the public option and Medicare for America work.

## What's missing

- **Ten-year scores** exist only for enhanced credits.
- **The gradual employer response** hasn't been run for the mandate or buy-in.
- **Medicare for America** leaves out long-term care, spending on people under 65 now on Medicare, and any cost of switching plans.
- **The buy-in** lacks the bill's cost-sharing help for low incomes. Supplemental coverage flips its effect on premiums.
- **Large employer losses** under a public option rest on a response that [public data can't test](evidence/offer_test_plan.md).

## Rerunning them

`Rscript choice_model/run_policy.R --list` shows every policy and its default employer response.

| Policy | Command or script |
|---|---|
| Credits, work requirements, public option, CHOICE, mandate, buy-in, MediKids | `choice_model/run_policy.R --policy=...`, example below |
| Ten-year credits | `choice_model/run_projection.R`, commands in [results and known problems](results_and_known_problems.md#rerunning-the-ten-year-results) |
| Generic option to CHOICE, one change at a time | `generic_to_choice.R` in `choice_model/policies/`: add `--main --part=1/1`, then run it again with `--main --combine --table=results/v043/generic_to_choice.csv` |
| Medicare for America | `m4a_stage1.R` to `m4a_stage6.R` in `choice_model/policies/`; `choice_model/ops/run_m4a_stage5.sh` runs stages 5 and 6 |
| Mandate, CHOICE and MediKids variants | `mandate.R`, `choice_act.R` and `medikids.R` in `choice_model/policies/` |

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_permanent,credits_temporary,work_requirements
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=choice_act --options=rho=0

# One corrected work requirements case: 7% paperwork loss, tax-unit income, 1.77M more uninsured
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=work_requirements --options=school=full_time,household_income=tax_unit,snap=TRUE,indian_health=TRUE,caregivers=household,child_rule=caretakers,paperwork=rate,paperwork_rate=0.07
```

`snap` and `frailty` read the raw Census survey file, which `get_data.R small` doesn't fetch. `Rscript get_data.R census` does.
