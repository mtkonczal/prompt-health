# Health spending distributions (HISIM2 base file, step 08)

HISIM2 computes each person's expected out-of-pocket costs, and their variance, under every plan from a discrete distribution of health spending (`PROB<p>[1..16]`, `SPEND<p>[1..16]` in CBO's 2019 code release). This folder builds that distribution for every CPS person under 65. It follows CBO's data paper (Banthin and others, *Sources and Preparation of Data Used in HISIM2*, WP 2019-04, pp. 24-27).

## Run

```r
source("base_file/R/08_health_spending.R")
p <- add_health_spending(p, root, n_groups = 16)   # seed = 20260415 by default
```

Or standalone, from `cracking_HISIM2/`:

```bash
Rscript base_file/R/health_spending/run_health_spending.R          # 16 groups
Rscript base_file/R/health_spending/run_health_spending.R 14 --refit
```

- **Run time.** About 40 seconds when the MEPS models have to be fit, most of it reading the Stata files. About 3 seconds when they load from the cache. Both roughly triple when another R job is competing for the CPU.
- **Cache.** `data/processed/health_spending/hs_models_g<n>.rds`. It is keyed on the MD5 of every input file and of the code in this folder. Changing either forces a refit.
- **Standalone output.** `data/processed/health_spending/asec2026_persons_hs_g<n>_<date>.rds`.
- **Checks.** `base_file/output/health_spending_checks.csv`, which is also printed to the console.
- **Packages.** data.table, dplyr, haven, MASS, nnet. All are on CRAN.

### Columns added

The function adds these columns for people with `A_AGE <= 64`. They are NA for people 65 and older.

| Column | Meaning |
|---|---|
| `hs_prob_1` ... `hs_prob_<n>` | Probability of landing in spending group g. Each person's probabilities sum to 1. |
| `hs_spend_1` ... `hs_spend_<n>` | Total spending if the person lands in group g, in 2026 dollars. This is all payers in a typical private plan, after the state factor. `hs_spend_1` is always 0. |
| `hs_mean` | Expected spending: the sum over g of `hs_prob_g * hs_spend_g`. |
| `hs_prior_bin` | Imputed prior-year spending bin, which is a model input (see below). |
| `hs_state_factor` | The state factor already applied to `hs_spend_*`. |

The run's metadata is stored in `attr(p, "hs_meta")`: number of groups, seed, group edges, aging factor and cache key.

## Data

Every file was downloaded on 2026-11-24 into its own folder, each with a `download_info.txt` that records the URL, the date and a SHA-256 hash.

| File | Source URL | Use |
|---|---|---|
| MEPS-HC 2024 full-year consolidated, HC-256 (Stata) | https://meps.ahrq.gov/data_files/pufs/h256/h256dta.zip | Alignment, models, donors. Release of Aug. 2026, updated 11/23/2026. |
| MEPS-HC 2023 FYC, HC-251 | https://meps.ahrq.gov/data_files/pufs/h251/h251dta.zip | Alignment, models, donors. Also the prior year for panel 28. |
| MEPS-HC 2022 FYC, HC-243 | https://meps.ahrq.gov/data_files/pufs/h243/h243dta.zip | Prior year for panel 27 only. |
| MEPS-HC 2015 FYC, HC-181 (SAS transport) | https://meps.ahrq.gov/data_files/pufs/h181ssp.zip | Diagnostic only: raw 2015 spending, to measure the size of CBO's alignment. |
| NHEA by type of service and source of funds, 1960-2024 | https://www.cms.gov/files/zip/national-health-expenditures-type-service-source-funds-cy-1960-2024.zip | Alignment benchmarks. |
| NHEA tables (Tables 1-25) | https://www.cms.gov/files/zip/nhe-tables.zip | Reference only. Not read by the code. |
| NHEA health expenditures by state of residence, 1991-2020 | https://www.cms.gov/research-statistics-data-and-systems/statistics-trends-and-reports/nationalhealthexpenddata/downloads/resident-state-estimates.zip | State factors, from `PHI_PER_ENROLLEE20.CSV`. |
| Bernard, Selden and Pylypchuk (2015), Table 1 | `references/external/2015_Bernard_Selden_Pylypchuk_AHRQ_WP15002_MEPS_alignment.pdf` | Transcribed to `bsp2010_table1.csv`. |
| Premium growth model, our replication | `pgm_r/output/baseline_2026/pgm_2026_r.csv` | Aging and the 2015 deflator. |
| CPS ASEC 2026 family file | `data/raw/census_asec/asec2026_*/csv/ffpub26.csv` | Family poverty ratio and family size. |

The MEPS and NHEA files are saved under `data/raw/meps/h256_2026-11-24/` (and likewise for h251, h243 and h181) and under `data/raw/nhe/<name>_2026-11-24/`.

## Code

| File | Contents |
|---|---|
| `01_nhea.R` | Parses NHE2024.csv. Builds the MEPS-consistent benchmarks and reads the state PHI-per-enrollee file. |
| `02_meps_read.R` | Reads one FYC file. Builds the 7 service x 5 payer spending cells and the harmonized covariates. |
| `03_align.R` | Three-step alignment (raking, high-cost upweight, cell scaling). |
| `04_models.R` | Group edges, estimation sample, models, prediction and donor pools. |
| `05_impute.R` | Fits the models or loads them from cache. Builds CPS covariates, draws, aging and state factors. |
| `06_validate.R` | Validation table. |
| `../08_health_spending.R` | `add_health_spending()`. |

## Step 1: Alignment to NHEA

CBO aligns MEPS to NHEA aggregates using the method of Bernard, Selden and Pylypchuk (BSP 2015). That method raises the weights of underrepresented groups, then scales dollars by payer and service. We align the 2023 and 2024 FYC files separately, each to its own year's NHEA.

**Benchmarks.** BSP built "MEPS-consistent" NHEA benchmarks by applying a 2007 cell-by-cell reconciliation, as ratios, to the 2010 NHEA. We do the same one step further:

`benchmark[y] = (BSP Table 1, 2010) / (NHEA 2010, current vintage) x NHEA[y]`

This is done for 7 services (hospital facility, physician and clinical, other professionals, dental, home health, prescription drugs, durable medical equipment) and 10 payers. If a 2010 NHEA cell is under $0.5 billion, the payer-wide ratio is used instead.

The 2024 benchmarks for the civilian noninstitutionalized population are:

| Payer | 2024 benchmark |
|---|---|
| Private insurance (PHI) | $1,385 billion |
| Out of pocket | $349 billion |
| Medicare | $846 billion |
| Medicaid/CHIP | $445 billion |
| Other | $195 billion |

**Mapping MEPS to the benchmark services.**

| Benchmark service | MEPS event types |
|---|---|
| Hospital | IPF + OPF + ERF |
| Physician | OBD + IPD + OPD + ERD |
| Other professionals | OBV - OBD |
| Dental | DVT |
| Home health | HHA + HHN |
| Drugs | RX |
| Equipment | VIS + OTH |

MEPS payers map as follows: SLF to out of pocket, PRV to PHI, MCR to Medicare, MCD to Medicaid. VA, TRI, OFD, STL, WCP and OSR are pooled as "other." The cells add to TOTEXP within rounding.

**The three steps.** These follow BSP pp. 5-7.

1. **Medicaid/CHIP upweight.** Weights of people ever on Medicaid/CHIP go up 11 percent, which is BSP's 2010 figure. Raking holds fixed the totals by age x sex, poverty category, Medicare and full-year uninsured. The Medicaid share rises from 23.0 to 25.5 percent in 2024.
2. **High-cost upweight.** Within four hierarchical coverage groups (Medicare, Medicaid, private, uninsured), the top 3 percent of spenders are upweighted. The amount is chosen to close 40 percent of the remaining gap in the matching payer (Medicare, Medicaid, PHI and out of pocket, respectively). Raking holds age x sex, race/ethnicity, poverty and coverage group fixed. The upweights are solved jointly by box-constrained optimization.
   - 2024 multipliers: Medicare 1.20, Medicaid 1.08, private 1.12. The uninsured group gets none, because MEPS out-of-pocket spending already exceeds its benchmark.
   - After the upweight, the top group holds 3.0-3.5 percent of weight. BSP reported 3.2-4.3 percent.
3. **Cell scaling.** Dollars in each of the 35 service x payer cells are scaled to their benchmark. The full factors are in the checks CSV. Notable PHI factors in 2024:
   - drugs 0.60, because NHEA is net of rebates and MEPS is gross, as in BSP;
   - physician 1.89;
   - hospital 1.18.

**Simplifications relative to BSP:**
- The 11 percent Medicaid upweight is BSP's 2010 value, not re-estimated against current administrative counts.
- No separate allocation of laboratory spending by physician use. Lab spending is handled by plain cell scaling.
- No "PHC additions" (BSP Table 3). These include over-the-counter products, non-patient hospital revenue, administration and research. Most are not spending a private plan would pay, and CBO's target is expected spending in a typical private plan.
- The small payers are pooled into one "other" group for scaling.
- The ratio carries BSP's 2010 reconciliation to 2023-24, as BSP carried 2007 to 2010. CMS's later benchmark revisions to NHEA are absorbed only through the current-vintage 2010 denominator.

**How much the alignment raises spending.** For full-year-private people under 65, alignment raises spending by 7.8 percent (2023-24 pooled). CBO's alignment was much larger. Its Figure 9 aligned 2015 mean ($6,950) is 1.64 times the raw HC-181 2015 mean we compute ($4,245). By group, CBO's multiple ranges from 1.36 to 1.87, against ours of 1.05 to 1.13.

Raw MEPS private spending has closed much of its gap with NHEA since 2015:
- MEPS 2024 PHI is 88 percent of the MEPS-consistent benchmark. BSP's 2010 figure was 78 percent ($534 billion against $681 billion).
- Raw MEPS spending per full-year-private person grew 1.76 times from 2015 to 2024, while NHEA PHI per enrollee grew 1.58 times.

CBO's exact procedure is unpublished, so we cannot say how much of the remaining difference is method rather than data.

## Step 2: Spending groups

The base groups are CBO's Figure 8 categories, which define 14 groups:

$0 | 1-500 | 501-1,000 | 1,001-1,500 | 1,501-2,000 | 2,001-3,000 | 3,001-4,000 | 4,001-5,000 | 5,001-7,500 | 7,501-10,000 | 10,001-15,000 | 15,001-20,000 | 20,001-25,000 | >25,000

The 2019 code uses 16 groups (arrays `[1..16]`) but publishes no boundaries. We split ">25,000" at $50,000 and $100,000.

How `n_groups` changes the groups:
- `n_groups = 14` reproduces Figure 8 exactly. The 2021 deck's 14 health states may be these same groups.
- `n_groups = 16` gives the 16-group version above.
- Any other `n_groups >= 15` splits the top group at weighted quantiles of aligned spending above $25,000.

Boundaries apply to aligned spending in base-year (2024) dollars. The 2023 cohort is put in 2024 dollars with PGM growth (1.0741). The edges are not re-indexed when amounts are aged to 2026.

Weighted shares of MEPS full-year-private spending in the three top groups are 4.1, 2.3 and 1.0 percent.

## Step 3: Models

**Estimation sample.** CBO uses MEPS respondents under 65 with 12 months of private coverage, and so do we. We also require that the person appears in the prior year's FYC, so prior-year spending is observed. That means panel 28 in 2024 (linked to 2023) and panel 27 in 2023 (linked to 2022).

Infants have no prior year, and few are privately covered for all 12 months. For age 0 we take both panels and require private coverage with no Medicaid/CHIP.

The resulting sample is 7,017 people, weighted by the aligned weights. By age/sex group:

| Group | Sample |
|---|---|
| Children 0-18 (122 infants) | 1,621 |
| Men 19-39 | 1,071 |
| Women 19-39 | 1,009 |
| Men 40-64 | 1,531 |
| Women 40-64 | 1,785 |

**Regressors.** These are CBO's list. Coding matches between MEPS and CPS.

| Regressor | Categories | MEPS | CPS |
|---|---|---|---|
| Age | Bins within each model group | AGELAST | A_AGE |
| Sex | Children's model only (adult models are separate by sex) | SEX | A_SEX |
| Race/ethnicity | 5 categories | RACETHX | PEHSPNON, PRDTRACE |
| Self-reported health | Excellent / very good / good / fair-poor | RTHLTH, start of year | HEA |
| Disability | Any of the six ACS items, ages 15 and older (the CPS universe) | DF*42 | PEDIS* |
| Education | 4 levels, adults only | HIDEG | A_HGA |
| Family size | 1 / 2 / 3-4 / 5+ | FAMSZE | FPERSONS |
| Family income as % of poverty | <100 / 100-199 / 200-399 / 400+ | POVLEV | FTOTVAL / FPOVCUT |
| Prior-year total spending | 0 / 1-1,000 / 1,001-3,000 / 3,001-8,000 / 8,001-20,000 / 20,000+ | Raw MEPS, prior year | Imputed, see below |

Infants are coded "0" for prior-year spending. Their difference is carried by the age-0 dummy.

Categories with fewer than 25 sample members are merged into a neighboring category, and the same map is used for the CPS. The merges are:
- children in one-person families into two-person families;
- men 19-39 under 100% of poverty into 100-199%;
- "other" race into Asian among women 19-39.

**Model structure.** These are separate models for CBO's five Figure 9 age/sex groups, as CBO estimates "several models by age and sex groups":
1. A weighted logit for any spending (group 1 is exactly $0).
2. A weighted ordered logit for groups 2-14 among people with spending.
3. CBO's extra model for spending above $25,000: one weighted ordered logit, pooled across the age/sex groups (471 cases), for which top group a person falls in. Its regressors are age/sex group, fair/poor health, disability and coarse prior-year spending. With 15 groups it is a binary logit.

So P(group g) = P(any) x P(g | any) for g = 2..13, and P(any) x P(>25k | any) x P(sub-group | >25k) above $25,000. CBO says only "regressions," so the logit / ordered-logit form is our choice.

**Prior-year spending.** CBO footnote 44 says the CPS lacks prior-year spending, so CBO assigns it by "a cold-deck imputation from the MEPS-HC" on all the other regressors. We fit a weighted multinomial logit of the prior-year bin on the other regressors, by age/sex group. Each CPS person then gets one seeded random draw from their predicted bin probabilities.

The draw is deliberate. Averaging over bins would collapse everyone with the same demographics to one distribution, and that would erase the person-specific risk that prior spending captures.

**Dollar amounts.** CBO "randomly imputes dollar spending amounts conditional on being in each health spending group." For each person and each group we draw one aligned MEPS amount. Donors are all full-year-private people under 65 in either year and panel, in the same age/sex group and spending group, drawn with probability proportional to weight. If a cell has fewer than 20 donors, the age/sex groups are pooled.

**Reproducibility.** The seed is 20260415 (recorded in the CSV and in `hs_meta`), with RNG kind Mersenne-Twister / Inversion / Rejection. Persons are sorted by `pid` before drawing. The caller's RNG state is restored afterwards. Two runs produce identical output, whether the models are refit or loaded from cache.

## Step 4: Aging and state factors

**Aging.** Amounts are aged from 2024 dollars to 2026 dollars with our replication of CBO's premium growth model:

`prem_demo_b2026[2026] / prem_demo_b2026[2024] = 8,987.08 / 7,819.34 = 1.1493`

That is growth of 7.27 percent in 2025 and 7.15 percent in 2026. We use the age/sex-adjusted series because the 2026 CPS already carries the 2026 age mix.

The NHEA through 2024 is actual. PGM's 2024 level is a nowcast from the 2023 NHEA vintage, but only its 2025-26 growth enters. The same series gives the 2026-to-2015 deflator, 1.8140, used for the comparison with CBO.

**State factors.** NHEA state-of-residence PHI personal health care per enrollee is averaged over 2017-2019 and expressed relative to the U.S. We stop at 2019, before the uneven COVID drop in 2020, the last year CMS publishes.

The factor for each state is:

`factor_s = (NHEA_s / NHEA_US) / (mean imputed spending_s / mean imputed spending_US)`

The means are over privately insured CPS people under 65 (`NOW_PRIV == 1`). The factors are then renormalized so the national private mean is unchanged. The range is 0.73 (Utah) to 1.87 (District of Columbia). DC is an outlier (NHEA per enrollee 1.92 times the U.S.) and is worth reviewing before integration.

## Validation

All numbers are from `base_file/output/health_spending_checks.csv`.

**Probabilities.** For every person, the probabilities sum to 1 (maximum deviation 4e-16). None is negative or missing. Spending amounts rise with the group for every person.

**In-sample fit.** On the MEPS estimation sample, mean predicted group shares match actual shares within 0.1 percentage point for every group.

**Figure 9 comparison, privately insured under 65.** The CPS is people with private coverage at interview. MEPS is aligned actual spending for people with 12 months of private coverage, aged to 2026. The first three columns are 2026 dollars; the last two are 2015-equivalent dollars.

| Group | CPS expected, 2026$ | MEPS actual, 2026$ | CPS / MEPS | CPS expected, 2015-eq | CBO HISIM2, 2015 |
|---|---|---|---|---|---|
| Total | 8,390 | 9,594 | 0.87 | 4,625 | ~6,700 |
| Children 0-18 | 4,862 | 5,096 | 0.95 | 2,680 | ~3,300 |
| Men 19-39 | 3,676 | 4,837 | 0.76 | 2,027 | ~2,850 |
| Women 19-39 | 9,659 | 10,870 | 0.89 | 5,325 | ~5,700 |
| Men 40-64 | 12,115 | 12,643 | 0.96 | 6,679 | ~10,300 |
| Women 40-64 | 12,149 | 14,101 | 0.86 | 6,697 | ~9,300 |

CBO's Figure 9 values are read from the chart, so they are approximate.

Against MEPS people with any private coverage, which is closer to the CPS point-in-time concept, the total ratio is 0.91 ($9,267).

**Why the CPS comes out below MEPS.** The models fit MEPS well, so the gap comes from the CPS covariates. Privately insured CPS respondents report better health than their MEPS counterparts:

| Measure | CPS | MEPS |
|---|---|---|
| Excellent health | 37.6% | 31.2% |
| Fair or poor health | 5.1% | 6.9% |
| Any disability | 4.3% | 5.9% |
| One-person families | 15.6% | 9.9% |

CPS health is often reported by a proxy for the whole household. The panel-linked estimation sample also spends 2.6 percent less than the full MEPS pool. CBO's own Figure 9 gap was only about -4 percent.

**Headline.** Mean expected spending for all CPS people under 65 (any coverage, in a typical private plan) is $8,331 in 2026, or $4,593 in 2015-equivalent dollars, against CBO's "about $6,700" for 2015. By coverage at interview:

| Coverage | Mean expected spending, 2026 |
|---|---|
| Private | $8,390 |
| Medicaid | $8,121 |
| Uninsured | $6,709 |

Most of the gap with CBO is the much smaller alignment described in Step 1 ($5,289 vs. ~$6,950 for MEPS actual). The rest is the CPS covariate gap above. The comparison also depends on the 2015-2026 deflator, which is PGM private spending per enrollee.

**Figure 8 distribution.** Shares by group are in the CSV. They are not directly comparable with CBO's because the boundaries are in 2024 dollars rather than 2015 dollars, so our shares sit higher in the distribution.

**Other checks in the CSV:**
- payer totals after each alignment step against the benchmarks (the 35 cell factors themselves are in the cached model object, `$factors`);
- the top-3-percent multipliers;
- mean amount by group against donor means (within 1 percent);
- state-factor fit.

## Things that change empirical meaning (flagged)

1. **Size of the alignment.** It follows BSP's published method and is far smaller than CBO's implied 2015 alignment, about 1.08 against 1.64. Expected spending levels are therefore well below a CBO-equivalent.
2. **Medicaid upweight.** It is fixed at BSP's 2010 value of 11 percent.
3. **Omitted adjustments.** No lab-test reallocation and no PHC additions.
4. **Top boundaries.** The 16-group boundaries above $25,000 ($50,000 and $100,000) are our assumption.
5. **Model form.** Logit plus ordered logit is our assumption, as is pooling the >$25,000 model across age/sex groups.
6. **Prior-year spending.** It is imputed by a model-based stochastic draw rather than a donor cold deck. Prior-year bins use raw (unaligned) nominal MEPS dollars of the prior year.
7. **Estimation sample.** It is restricted to people observed in two consecutive years, plus private-only infants.
8. **Rare categories.** Categories with fewer than 25 sample members are merged.
9. **No recalibration.** CPS expected spending is not recalibrated to MEPS means. The roughly 13 percent shortfall among the privately insured is left in place for the lead to decide on.
10. **State factors.** They use 2017-2019 NHEA state data, the latest pre-COVID years. Data end in 2020.
