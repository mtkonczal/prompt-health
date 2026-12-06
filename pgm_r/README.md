# CBO premium growth model, in R

An R translation of CBO's [premium growth model](https://github.com/US-CBO/premium-growth-model) (PGM), Winter 2026 baseline. HISIM2 uses the PGM's output to grow employer and nongroup premiums, deductibles, out-of-pocket limits, and HSA/HRA contributions over the projection years.

## Run

From the `cracking_HISIM2` folder:

```bash
Rscript pgm_r/run_pgm.R
```

Needs dplyr, readr, tidyr, purrr, ggplot2, RColorBrewer. Reads CBO's prepped data from `references/code_releases/github/premium-growth-model/`. Do not run R from inside that folder: its `.Rprofile` installs renv into the clone.

## Validation

Every stage is checked against the file CBO committed. The script stops if any value differs by more than 1e-5 relative.

| Stage | R file | CBO Stata program | Checked against | Worst relative gap |
|---|---|---|---|---|
| Premium history | `R/01_generate_premiums.R` | `generate_premiums.do` | `prepped_data/phi_premiums/{2023,2024}` | 4.9e-6 |
| Merge | `R/02_merge.R` | `merge.do` | `prepped_data/merge_baseline/baseline_2026` | 4.9e-6 |
| Nowcast 2024-25 | `R/03_current_year.R` | `pgm_current_yr.do` | `output/baseline_2026/pgm_current_yr_2026.csv` | 6.3e-6 |
| Forecast to 2036 | `R/04_forecast.R` | `pgm.do` | `output/baseline_2026/pgm_2026.csv` | 6.2e-6 |

Largest gap in a forecast growth rate is 0.00002 percentage points, and in a premium level about one cent. The gaps are rounding: Stata stores several intermediate series and all CSVs in single precision.

## Inputs

| Input | Source | Used for | In repo as |
|---|---|---|---|
| Private health insurance spending and enrollment; Medigap spending and enrollment; Medicare spending per enrollee | CMS National Health Expenditure Accounts, Table 21 (2023 vintage, data through 2023) | The premium series itself: spending per enrollee, excluding Medigap | `prepped_data/nhe/2023/nhe.csv` |
| ACA Health Insurance Tax, 2014-2020 | Hardcoded | Removed from spending | `prepped_data/hit_premiums/HIT_Premiums.csv` |
| Age and sex of the privately insured | CPS ASEC via IPUMS | Age/sex cost index (with Yamamoto factors) | `prepped_data/cps/cps_<year>/age_sex_index_<year>.csv`. **Rebuilt from raw IPUMS data; see below.** |
| Relative health costs by single year of age and sex | Yamamoto (2013), Society of Actuaries | Weights for the age/sex index | `prepped_data/yamamoto/yamamoto_index.csv` |
| Premium growth, single and family | KFF Employer Health Benefits Survey | Nowcast of 2024-2025 | `prepped_data/kff/<year>/kff.csv` |
| Health insurance cost growth | A monthly BLS series (ID not named in the repo) | Nowcast of 2024-2025 | `prepped_data/bls/<year>/bls.csv` |
| Disposable income, population, PCE price index, PCE medical price index (PCEMED), GDP | CBO's internal macro forecast (not public) | Regressor (6-year real income growth); deflator; nominal conversion | `prepped_data/mad/<vintage>/macro_forecast.csv` |
| Judgmental boosts: +2.0, +1.5, +1.5 pp in 2024-2026 | CBO analysts, from stakeholder interviews | Added to real growth | Hardcoded in `pgm.do` and `R/04_forecast.R` |

## Rebuilding the CPS age/sex index from raw IPUMS data

`R/01a_age_sex_index.R` translates CBO's `create_age_sex_index.do`. `run_cps_index.R` reads an IPUMS CPS ASEC extract (survey years 1988-2026, pulled by `data_pipeline/ipums_cps/01_request_pgm_extract.R`), builds the index, checks it against CBO's files, and reruns the model on it.

```bash
Rscript data_pipeline/ipums_cps/01_request_pgm_extract.R
Rscript pgm_r/run_cps_index.R
```

Result with IPUMS extract 92 (pulled 2026-11-24, 6.8 million person records):

| Check | Worst gap |
|---|---|
| Index, 2024 and 2025 vintages, every year | 1.3e-8 relative |
| Each of 130 age/sex cell shares, every survey year | 4.7e-10 absolute |
| Winter 2026 forecast rerun on our index | 0.000 percentage points |

The extract also includes the 2026 ASEC, so `data/processed/cps/age_sex_index_2026.csv` is the index the next baseline will need.

The other raw-file processing (NHEA spreadsheet, KFF and BLS spreadsheets, CBO macro files) is not yet translated; those files are not in the repo, and CBO commits the processed CSVs above instead.

## Outputs (`output/baseline_2026/`)

- `pgm_2026_r.csv`: same layout as CBO's `pgm_2026.csv`, one row per series and step, columns `cy1987` to `cy2036`
- `pgm_2026_r_long_format.csv`: one row per year and step
- `headline_premium_growth.csv`: Winter 2026 vs Spring 2025 growth, 2023-2036
- `regression_coefficients.csv`: all nine regressions (four nowcast, five forecast)
- `validation_vs_cbo.csv`: column-by-column comparison with CBO
- `premium_growth_2026.png`: chart
- `run_metadata.txt`: run time, R version, CBO repo commit

## Known quirk in CBO's file

CBO's `pgm_2026.csv` fills its `description` column using last year's series names (`b2024`, `b2025`), so most rows have blank or mislabeled descriptions. The numbers are unaffected. The R output omits the description column.
