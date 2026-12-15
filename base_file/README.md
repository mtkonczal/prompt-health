# HISIM2 base file, version 1

> **Reading note (v0.2.5).** This README documents the base-file pipeline as first built (v1 to v4). The locked calibration uses `asec2026_persons_v6_areas.rds` (`build_v6.R`); later steps such as reweighting, synthetic firms, rating areas and plan prices were added after this README was written. For the current data used by the model, see `docs/methods.md` (section 2, Population and data).

A person-level file in the shape HISIM2 needs, built from the Census Bureau's 2026 CPS ASEC public-use files, with base-year coverage compared to CBO's projections.

## Run

From the `cracking_HISIM2` folder:

```bash
Rscript base_file/run_base_file.R
```

About 3 minutes with cached PolicyEngine results; about 40 minutes if PolicyEngine must rerun (see `policyengine/README.md`). Needs R packages data.table, dplyr, readr, tidyr, purrr, tibble, haven, readxl, MASS, nnet, xml2, rvest, pdftools (all CRAN), plus the Python venv in `base_file/policyengine/.venv` for PolicyEngine.

- **Input:** `data/raw/census_asec/asec2026_<download date>/`, which holds the Census CSVs, the data dictionary, and `download_info.txt`.
- **Outputs:**
  - `data/processed/base_file/asec2026_persons_v2.rds`: 134,729 people. v2 (2026-11-25) changes only health spending, to the D1 default (`nhea_phc`, `meps_by_group`, level scalar to $6,700 in 2015). The `_v1` files are kept for comparison.
  - `data/processed/base_file/asec2026_hius_v2.rds`: one row per health insurance unit.
  - `data/processed/base_file/asec2026_tax_units_v2.rds`: CBO tax-unit file.
  - (The `_v0` files are the earlier build without steps 06-09; kept for reference.)
  - `base_file/output/`: comparison tables and `build_info.txt`.

| File | Step |
|---|---|
| `R/01_read_asec.R` | Read the person and household files and keep HISIM2's inputs (`hisim2_spec/03_base_file_inputs.csv`). The weight is `MARSUPWT / 100`. |
| `R/02_coverage.R` | Code coverage at interview into CBO's categories |
| `R/03_hiu.R` | Build health insurance units |
| `R/04_compare_targets.R` | Compare weighted counts to CBO's July 2026 report |
| `R/05_tax_units.R` | Attach CBO's tax filing units (from `tax_units/`) |
| `R/06_taxes_eligibility.R`, `R/06b_pe_cache.R`, `policyengine/` | Taxes, ACA MAGI, Medicaid/CHIP/PTC eligibility with PolicyEngine-US, cached (see `policyengine/README.md`) |
| `R/07_legal_status.R`, `R/legal_status/` | Legal status: R translation of CBO's legal-status-model (see `R/legal_status/README.md`) |
| `R/08_health_spending.R`, `R/health_spending/` | Health spending distributions, 16 groups, from MEPS (see `R/health_spending/README.md`) |
| `R/09_medicaid_adjust.R` | Medicaid undercount adjustment |

Build order in `run_base_file.R`: 01 → 02 → 03 → 05 → 07 → 06 → 08 → 09 → 04 (comparison) → save.

## Coverage

CBO counts people under every source they have. We do the same: one flag per CBO category, plus a count of sources. We use coverage at interview (the `NOW_` items), the point-in-time concept CBO uses.

| CBO category | Census variables |
|---|---|
| Employment-based | `NOW_GRP` (own, dependent, or through someone outside the household) |
| Nongroup and Basic Health Program | `NOW_DIR` = marketplace (`NOW_MRK`) + off-marketplace (`NOW_NONM`); subsidized marketplace `NOW_MRKS` |
| Medicaid and CHIP | `NOW_MCAID` (Medicaid, CHIP, other means-tested) |
| Medicare | `NOW_MCARE` |
| Other | TRICARE, CHAMPVA, VA care. Indian Health Service alone is not coverage (Census convention). |
| Uninsured | `NOW_COV = 2` |

## Health insurance units

CBO defines an HIU as the people one family plan could cover, but does not publish its rules. Ours (`R/03_hiu.R`):
- **Married couples** share an HIU.
- **Children under 19** join a parent's HIU.
- **Minors with no parent present** join their family's reference person, or the householder.
- **Adults 19-25 living with a parent** are their own HIU, flagged as CBO's "nondependent children," with the parent's HIU recorded.
- **Unmarried partners** are separate HIUs.

Results:
- 74,019 HIUs, mean size 1.82;
- every person assigned, and no HIU without an adult;
- 18.7 million nondependent children;
- 3.0 million minors with no parent present, 0.2 million of them foster children.

## Tax filing units

`R/05_tax_units.R` runs our R translation of CBO's `CPS-tax-filing-units` model (`tax_units/`) on the same survey year. Each person gets:
- their tax unit;
- their role on it (head, spouse, qualifying child, qualifying relative);
- whether they also file their own dependent return;
- the unit's filing status, size, dependent counts, and gross income.

The translation reproduces every row of CBO's published tables for tax years 2022-2024 exactly (`tax_units/README.md`). For the 2026 survey (tax year 2025):
- **Returns:** 67,007 main returns representing 172.3 million, plus 5,165 dependent returns. By filing status: 85.2 million single, 66.7 million joint, 20.4 million head of household.
- **Roles:** 175.1 million people are heads of a return, 66.7 million spouses, 87.4 million qualifying children, and 9.2 million qualifying relatives.
- **Fit with HIUs:** 98.6% of HIUs (weighted) fall inside one tax unit, and 90% of tax units fall inside one HIU. The gap is mostly adult children and other relatives who are dependents on a parent's return but form their own HIU.

Tax units matter because premium tax credits and Medicaid eligibility run on tax-unit income (MAGI), while coverage choices run on HIUs.

## Employer offers

The 2026 ASEC asks workers directly whether their employer offers coverage and whether they are eligible (`ESIOFFER`, `ESICOULD`), so offers are observed rather than imputed. CBO imputes offers from MEPS-HC. A worker counts as offered or eligible if they hold employer coverage as policyholder or report an offer or eligibility.

Employed wage and salary workers 19-64:

| Firm size | Workers (M) | Offered | Eligible | Take-up if eligible |
|---|---|---|---|---|
| Under 10 | 14.4 | 45% | 40% | 70% |
| 10-24 | 18.3 | 66% | 60% | 70% |
| 25-99 | 9.6 | 79% | 74% | 69% |
| 100-499 | 17.3 | 89% | 84% | 75% |
| 500-999 | 7.5 | 91% | 87% | 76% |
| 1,000+ | 64.4 | 92% | 86% | 77% |

## Base-year comparison with CBO (reported coverage, before adjustment)

CPS ASEC 2026, coverage at interview (February to April 2026), against CBO's July 2026 report for calendar 2026. Millions of people, under 65:

| Category | CPS | CBO | CPS ÷ CBO |
|---|---|---|---|
| Employment-based | 165.1 | 162.2 | 1.02 |
| Medicaid and CHIP | 51.5 | 74.4 | 0.69 |
| Nongroup and BHP | 22.7 | 20.7 | 1.09 |
| Medicare | 6.7 | 6.3 | 1.06 |
| Other | 9.4 (military only: 7.7) | 6.9 | 1.36 |
| Uninsured | 28.5 | 28.6 | 0.99 |
| Population | 273.3 | 283.0 | 0.97 |

By age (`output/coverage_vs_cbo_2026.csv`):
- **Ages 19-64:** the CPS matches CBO within 2% on employer coverage, nongroup, Medicare and the uninsured.
- **Children 0-18:** the population matches (76.5 vs. 76.8 million). But Medicaid/CHIP is 34% low, nongroup is twice CBO's (4.5 vs. 2.3 million), and employer coverage is 9% high.

What the gaps mean:
1. **Medicaid undercount, 22.9 million.** The CPS undercounts Medicaid relative to administrative records, a long-documented problem. CBO calibrates to administrative Medicaid totals (CMS-64, MSIS/T-MSIS), so the replica will need an adjustment step that reassigns some reported coverage or uninsurance to Medicaid. Children account for 12.6 million of the gap.
2. **Children's nongroup coverage.** The excess (4.5 vs. 2.3 million) suggests some parents report Medicaid/CHIP as marketplace or direct-purchase coverage. This should be handled together with the Medicaid adjustment.
3. **Population, 9.6 million short, all among adults 19-64.** The CPS covers the civilian noninstitutional population. CBO's tables since 2023 use the Social Security area population, which adds people in institutions, the armed forces overseas, and the territories.
4. **"Other."** TRICARE and CHAMPVA alone (7.7 million) are close to CBO's 6.9 million, which suggests CBO does not count VA care here. CBO does not publish the definition, so we report both lines.

The match on the uninsured is closer than it should be, given the Medicaid gap. Some CPS Medicaid enrollees likely report another source rather than none.

## Legal status, taxes and eligibility, health spending

Each has its own README; the headlines:

- **Legal status (07):** 10.0M people not lawfully present (9.8M under 65), against CBO's 13.1M (2023) and OHSS's 11.0M (Jan 2022). We use survey weights; CBO reweights to its own immigrant projections. Deterministic, seed 731.
- **Taxes and eligibility (06):**
  - Under 65: 54.0M Medicaid-eligible and 8.7M CHIP-eligible on the rules; 81.3M premium-tax-credit-eligible before the employer-offer test.
  - 17M Medicaid reporters fail the rules on annual income. Annual income misses the monthly eligibility that Medicaid uses.
  - So `medicaid_chip_elig_hisim` treats reporters as eligible: 79.6M under 65, against 62.7M on the rules alone.
- **Health spending (08):** mean expected spending in a typical private plan is $8,331 for people under 65 (2026 dollars). That is about 30% below CBO's level in 2015-equivalent terms, an open decision (D1 in `PROGRESS_PLAN.md`).

## Medicaid undercount adjustment (09)

**Method.** Within each age group, take people eligible for Medicaid or CHIP under the rules who do not report it. Split them by what they report. Then choose an imputation rate per group, plus the share of imputed employer-coverage people whose employer coverage is a misreport. The rates are chosen so Medicaid hits CBO's target (weight 100) and the other categories land as close to their targets as possible (weight 1).

**How imputed Medicaid treats existing coverage:**
- **Replaces** reported uninsurance, direct purchase, and other coverage (treated as misreports).
- **Added alongside** employer coverage, or replaces it for that estimated share.

**Mechanics.** Seeded draws (20260506). Reported coverage stays in `cov_*`; adjusted coverage is in `cov_*_adj`, with `medicaid_imputed` and `esi_replaced` flags.

**Targets:**
- **Children:** CBO's levels.
- **Adults:** CBO's levels for everything except Medicaid. Reported adult employer, nongroup, and uninsured counts already match CBO's levels despite 9.4M fewer adults in the CPS, so the missing population is mostly Medicaid and other coverage. Adult Medicaid uses CBO's rate times the CPS adult population, which attributes about 1.7M of CBO's adult Medicaid to the missing population. That split is our assumption.

**Imputation rates** (`output/medicaid_adjustment_rates.csv`):

| | Uninsured | Nongroup | Other | Employer | Employer replaced |
|---|---|---|---|---|---|
| Children | 0.51 | 1.00 | 1.00 | 1.00 | 0.41 |
| Adults | 0.21 | 0.47 | 1.00 | 1.00 | 0.00 |

**Result, under 65 (millions):**

| | Reported | Adjusted | CBO |
|---|---|---|---|
| Employer | 165.1 | 161.6 | 162.2 |
| Medicaid/CHIP | 51.5 | 72.8 | 74.4 |
| Nongroup | 22.7 | 19.8 | 20.7 |
| Other | 9.4 | 8.0 | 6.9 |
| Uninsured | 28.5 | 26.0 | 28.6 |

21.3M people are imputed Medicaid; 3.5M of them (all children) have their reported employer coverage replaced.

**The trade-off.** Among eligible people who don't report Medicaid, there are too few with other coverage to close the gap. Reaching CBO's Medicaid totals therefore requires drawing some eligible uninsured into Medicaid, which leaves the uninsured 2.6M below CBO: 1.2M children and 1.4M adults. Lowering `medicaid_weight` in `adjust_medicaid()` trades Medicaid accuracy for uninsured accuracy. Revisit when calibrating the choice model.

## Marketplace calibration to CMS (11, base file v4, 2026-11-25)

`Rscript base_file/run_marketplace_adjust.R` (41 seconds) reads v3 and writes `data/processed/base_file/asec2026_persons_v4.rds` plus `output/marketplace_adjustment_*.csv`. Functions in [R/11_marketplace_adjust.R](R/11_marketplace_adjust.R); the header has the full rationale.

**Problem.** v3 matches CBO's under-65 nongroup total (20.5M vs 20.7M) but splits it 12.5M marketplace / 8.0M outside, against CBO's February 2026 baseline of 16.9M marketplace, 3.1M outside and 1.0M BHP (all ages). Its marketplace enrollees are also much richer than CMS's: 46% of 2026 plan selections are at 100-150% FPL, 54% are in the ten non-expansion states.

**Level target: CBO's baseline, 16.59M under 65** (16.891M × CMS's under-65 share, 0.982). CMS's own count, about 21M effectuated (23.1M 2026 plan selections × the 2025 effectuation ratio 0.91), cannot fit inside CBO's 20.7M nongroup total next to CBO's outside-marketplace and BHP enrollment. Reaching it would break the nongroup or uninsured totals by about 4M. `run_marketplace_adjust.R cms` builds that variant as a sensitivity.

**Step A, relabel.** Lawful under-65 off-marketplace reporters become marketplace enrollees at rates by income band × age band × state group (logistic-additive, fitted to the level and to CMS's counts by each dimension; one draw per HIU, fixed seed). 4.98M are relabeled: all of the pool in non-expansion states and at 100-250% FPL, about a third above 500%. 0.85M marketplace reporters imputed as not lawfully present are recoded off-marketplace (the choice model already treated them that way). Every other coverage total is unchanged.

| Under 65, millions | v3 | v4 | CBO 2026 (all ages) |
|---|---|---|---|
| Marketplace | 12.47 | 16.60 | 16.89 |
| Outside marketplace | 8.05 | 3.92 | 3.12 + 0.97 BHP |
| Nongroup total | 20.52 | 20.52 | 20.72 (under 65) |

State-group mix after Step A: 48% non-expansion vs CMS 54% (the pool runs out). Age mix within 3 points of CMS in every band (18-25 is high: 13.8% vs 10.8%).

**Step B, projected income.** CMS reports income attested for 2026; the CPS has 2025 annual income. Each enrollee tax unit gets `fpl_proj_mkt` from a monotone quantile map of its annual FPL onto CMS's 2026 distribution for its state group (band edges 100, 138, 150, 200, 250, 300, 400, 500; CMS's "other/unknown income" allocated above 400%). The income mix then matches CMS by construction. **The shift is large and flagged:** the median enrollee goes from 260% to 135% FPL in non-expansion states and from 281% to 209% in expansion states; 73-80% of enrollees get a projected income below their annual income. `mkt_sub_adj` marks projected income in 100-400% (14.7M). Part of CMS's 100-150% concentration may reflect improper broker enrollment reported in 2024-25 rather than real choosers' attested income; the map takes CMS at face value.

## Wealth imputation (12, session 10, 2026-11-26)

`Rscript base_file/run_wealth_impute.R` (43 seconds) writes `data/processed/base_file/asec2026_hiu_wealth_v4.rds`: one row per HIU of v4 with net worth, liquid assets (transaction accounts), non-retirement financial assets and home equity, in 2025 dollars, hot-decked from the SCF 2022 summary extract. It is a side file; v4 itself is unchanged, and the choice model reads it only with `HISIM_UN_WEALTH=1`. Method in [R/12_wealth.R](R/12_wealth.R) (two-outcome predictive mean matching, CPS income and interest rank-aligned to the SCF); validation in `output/wealth_validation.csv`, `wealth_covariates_scf_vs_cps.csv`, `wealth_under65_by_coverage.csv` and `wealth_impute.log`; results in `choice_model/README.md`, "Wealth-based uninsured cost". Imputed HIUs that contain the household reference person match the SCF: median net worth $233k vs $232k, 7.4% vs 7.9% at or below zero, median liquid assets $8.5k vs $9.5k.

## Not yet built

| Piece | Plan |
|---|---|
| Health spending level (D1) | Finish the `nhea_full` alignment and calibrate-to-MEPS options; pick a default that reproduces CBO's Figure 9 |
| ESI premiums and plan parameters by firm | MEPS-IC, KFF/HRET |
| Marketplace premiums and cost sharing by state and tier | CMS public use files, HIX Compare |
| Synthetic firms | Approximation from public data (see `hisim2_spec/02_employer_offers.md`) |
| Reweighting to CBO population | Undecided (D4); interacts with legal status |
| Income uprating to 2026 and projection years | Part of the projection step |
