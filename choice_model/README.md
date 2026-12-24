# The model

It starts from the 2026 population, sets each household's tastes so the baseline matches observed coverage, changes the rules, and solves again for choices, premiums and employer offers. [Methods](../docs/methods.md) has the equations.

## Running it

From the top folder. Start R commands with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`.

```bash
Rscript choice_model/run_policy.R --policy=choice_act --employers=year10       # one year; --list shows the policies
Rscript choice_model/run_projection.R aligned 2026:2030 baseline,perm_offers mytag     # permanent credits, by year
Rscript choice_model/calibration/fit.R check                                    # how well the settings fit the published estimates
bash choice_model/ops/run_fast_tests.sh
bash choice_model/ops/run_slow_tests.sh
```

From R:

```r
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bc <- policy_base()                                 # about a minute
run_policy(bc, "public_option", "year5", rho = 0)$row
```

`policy_base(name = value)` changes a setting for that run. Settings are in `settings.R`. To add a policy, add an entry to `policy_list()` in `R/40_policies.R`.

## Engine files (`R/`)

| File | What it does |
|---|---|
| `00_params.R` | Reads `settings.R`, checks values |
| `01_plan_design.R` | Marketplace plan designs, out-of-pocket costs |
| `02_nested_logit.R`, `06_gnl.R` | Choice probabilities: one-person households, and families |
| `03_singles_data.R`, `04_utility.R`, `05_calibrate.R` | One-person households: data, utility, calibration |
| `07_family_data.R`, `08_family_utility.R`, `09_family_calibrate.R` | The same for families |
| `10_premium_loop.R` | Marketplace premiums, including silver loading |
| `11_employer_offers.R`, `18_esi_contrib.R` | Whether employers offer coverage, and what workers pay |
| `12_uninsured_wealth.R` | What uninsured people pay for care |
| `13_projection.R`, `14_ptc_full.R` | Years to 2036, and the full cost of premium credits |
| `16_scenario.R` | Baseline, changed rules, and `score_policy()` |
| `17_switches.R`, `27_pl119_ptc_bar.R`, `29_pl119_switches.R` | Work requirements, eligibility reviews and immigrant credit rules in the 2025 law |
| `18_ledger.R` | Federal budget lines |
| `20_kids_switch.R`, `21_kids_family_alt.R`, `23_age_coverage.R` | Children's eligibility, families' choice between MediKids and their own plan, coverage by age |
| `26_medicare_buyin.R` | Medicare buy-in |
| `28_public_option.R` | Public option and CHOICE Act |
| `31_mandate.R` | Individual mandate |
| `32_m4a.R` | Medicare for America |
| `40_policies.R` | The list of policies, and `run_policy()` |

## Other folders

| Folder | What's there |
|---|---|
| `calibration/` | Published estimates (`moments.R`), the fit (`fit.R`) and its inputs |
| `comparisons/` | The model beside history, published studies and CBO |
| `policies/` | Longer studies of single policies, with their variants. Medicare for America runs from `m4a_stage1.R` to `m4a_stage6.R` |
| `diagnosis/` | Studies of why a result came out as it did |
| `data/`, `data_build/` | Small input tables, and the scripts that made them |
| `tests/`, `ops/` | Tests, and the scripts that run them. `expected_answers.csv` holds the answers a cleanup must not change |
| `output/` | Scratch results, not in git |
