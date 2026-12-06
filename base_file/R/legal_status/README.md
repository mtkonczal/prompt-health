# Legal status imputation

`base_file/R/07_legal_status.R` adds immigration legal status to the person file with an R translation of CBO's own model, [`legal-status-model`](../../../references/code_releases/github/legal-status-model/) (Stata, CBO 2026). Lawful presence decides who can get Medicaid, CHIP and marketplace subsidies in HISIM2.

```r
p <- add_legal_status(p, root)                 # seed = 731 by default
chk <- legal_status_checks(p, root)             # in legal_status/ls_checks.R
```

Standalone run with validation output (does not touch the saved person file):

```bash
Rscript base_file/R/legal_status/run_legal_status_checks.R
```

This takes a few seconds. It writes `base_file/output/legal_status_checks.csv` and `base_file/output/legal_status_ohss_margins.csv`.

## Columns added

| Column | Meaning |
|---|---|
| `legal_status` | CBO's coding: 1 native born (citizen by birth, incl. Puerto Rico and born abroad to US parents), 2 lawfully present (naturalized citizens, LPRs, refugees, asylees, INA nonimmigrants), 3 other foreign national (OFN, not lawfully present) |
| `lawful_present` | `legal_status %in% 1:2` |
| `legal_status_method` | `native`; `tagged` (survey answers imply status); `tagged_deflated` (tagged, but in a cell where more people were tagged than OHSS counts, so status is drawn); `assigned` (untagged, status drawn from the raked probability) |
| `p_lawful` | Probability of lawful presence. 1 for native and tagged people, CBO's raked probability for the untagged, below 1 for tagged people in over-tagged cells |
| `legal_reason` | CBO's reason code: first tagging criterion met (1 to 15), or 16 for probabilistic assignment with `p_lawful > 0` |
| `legal_n_reasons` | Number of tagging criteria met |
| `legal_cbo_case` | Which branch of CBO's step 7 the person falls in |
| `legal_u_draw` | The uniform draw used for `legal_status` |
| `yr_entry_imputed` | Single year of entry drawn inside the CPS two-year bin (CBO step 1a). Also useful for the five-year bar |
| `legal_cell_country`, `legal_cell_age` | CBO's region/country and age cells used for raking |

`attr(p, "legal_status_info")` holds the OHSS controls, raking margins and diagnostics.

## Method

The model follows CBO's seven steps (`programs/Stata/source_code/`):

1. **Harmonize** (`1_survey_data.do`, `1a_cps_entry_bins.do`; here `ls_tagging.R::ls_harmonize`). Builds CBO's variables from the 2026 ASEC. The CPS reports year of entry in two-year bins, so each foreign-born person gets a year drawn uniformly within the bin.
2. **Tag** (`2_tagging.do`; `ls_tag`). A foreign-born person is tagged as lawfully present if any of 15 criteria hold: naturalized more than 5 years ago; arrived before 1982; armed forces, veteran, government job or pension; Cuban arrivals; Social Security, SSI, Medicare, TANF or TRICARE (with parolee exceptions); householder in public or subsidized housing; licensed occupation (none in California); entered at 60+; likely H-1B; Medicaid (with exceptions for recent births, state child coverage and parolees); relative of a householder with status (except post-2000 arrivals from Mexico, El Salvador, Guatemala and Honduras); relative in assisted housing; arrived from a high-refugee country-year; recent arrival enrolled in college.
3. **Cells** (`3_cr_weights_for_types.do`; `ls_groups`). Six age groups, sex, and twelve region/country cells that match OHSS tables.
4. **Margins** (`4_raking_pop.do`; `ls_raking.R::ls_margins`). For each margin, OHSS lawfully present noncitizens (LPRs, refugees, asylees, nonimmigrants) minus tagged noncitizens.
5. **Control total** (`5_controltotals.do`). OHSS total minus everyone tagged for a reason other than citizenship: 16.82 − 13.96 = 2.86 million.
6. **Rake** (`6_raking_macro_lsm.do`; `ls_rake`). Iterative proportional fitting of the untagged weights to the control total and the three margins. Same order, 1-person tolerance and 50-iteration cap as CBO. It converges in 6 iterations.
7. **Resolve** (`7_reweight_inconsistencies.do`; `ls_resolve`). The probability is raked weight ÷ survey weight. If it is above 1, the person is lawful. If it is between 0 and 1, CBO splits the record. If a cell's raked total is negative (more people tagged than OHSS counts), CBO deflates the tagged weights and inflates the OFN weights.

**Output form.** CBO's output duplicates records and changes weights. A person-level base file keeps one row and the survey weight, so we carry CBO's outcome as `p_lawful` = (CBO's final status-2 weight for the record) ÷ (survey weight). `sum(wgt * p_lawful)` reproduces CBO's lawful count in every cell.

**Assignment is a draw.** `legal_status` comes from a Bernoulli draw on `p_lawful`; native and tagged people with `p_lawful = 1` get no draw. The draws are reproducible: seed 731, Mersenne-Twister with Inversion and Rejection sampling, one stream generated in `pid` order. The function restores the caller's RNG state on exit. Two runs give identical output (checked). For aggregates, `p_lawful` gives exact expected counts with no simulation noise. Expected and drawn OFN differ by 0.03 million in total.

## Inputs

All inputs are official files saved under `data/raw/legal_status/<name>_2026-11-24/`. Each folder has a `download_info.txt` with the URL and time.

| Folder | Source | Used for |
|---|---|---|
| `ohss_lpr_population_2025_*` | OHSS, LPR population estimates, January 1, 2025 (web tables 1a, 2a, 3a-3c); plus the January 2024 PDF | LPR total (13.05 M), age, sex, region/country; Japan |
| `ohss_nonimmigrant_population_fy2024_*` | OHSS, resident nonimmigrant population, FY2024 (web); FY2017-2019 PDF | INA total (3.60 M), age, sex, country; FY2019 region shares |
| `ohss_refugee_flow_fy2024_*` | OHSS refugee annual flow report, FY2024 | Refugee total (100,060), age, sex |
| `ohss_asylee_flow_fy2024_*` | OHSS asylee annual flow report, FY2024 | Asylee totals (68,060; affirmative 35,840; defensive 32,330) |
| `ohss_yearbook_fy2024_*` | OHSS Yearbook FY2024: refugees (Tables 14, 15), asylees (17-20), LPR new arrivals (Table 10) | Region/country for refugees and asylees; asylee age/sex; 2024 high-refugee countries |
| `ohss_unauthorized_population_2022_*` | OHSS, unauthorized population, January 2018 to January 2022 | Validation only |

From CBO's repo we use `data/yearbook_tables/data_sources/ACS_BPL_Crosswalk.csv` (country names to Census birthplace codes) and, for validation, `data/march_cnip_by_year_age_sex_and_status.csv`. CBO's repo ships none of the OHSS CSVs its code reads (`data/report_tables/` is empty), and no `high_refugee_country_years.csv`. `ls_ohss_controls.R` rebuilds both, following CBO's Python cleaning rules: unknowns dropped, twelve cells, "Other" = Africa + Oceania + unknown region, and nonimmigrant rest-of-region cells from FY2019 shares. The 1982-2023 refugee list is transcribed from CBO's variable documentation (`inputs/high_refugee_country_years_1982_2023.csv`).

Extra ASEC items come from `pppub26.csv`/`hhpub26.csv`, merged by `PH_SEQ` and `PPPOS`. They are P_STAT, PEAFEVER, PEN_SC1, A_LFSR, A_NLFLJ, A_WHENLJ, SS_YN, SSI_YN, MCARE, PAW_TYP, MIL, OCCUP, A_HSCOL, HPUBLIC and HLORENT. `OCCUP` (occupation of longest job last year) is CBO's `occup`.

## Departures from CBO

These change empirical meaning; each is flagged in the code.

1. **No reweighting to CBO's population by immigration status.** CBO first rescales ASEC weights to its own projections of the civilian noninstitutionalized population by age, sex and status. Those projections correct for the CPS undercount of immigrants, and CBO's repo has them only for 2023. We use the ASEC weight. This matters for the level: the OFN total is roughly the CPS noncitizen count minus the OHSS lawful count, so it rises one for one with any noncitizen undercount correction. CBO's naturalized-citizen adjustment (ACS count × 0.935) cancels out of the noncitizen control total, so dropping it changes nothing here.
2. **OHSS data years.** CBO matched survey year and OHSS year (2023 and 2023). We use the latest available for a 2026 survey: LPRs January 1, 2025; nonimmigrants FY2024; refugees and asylees FY2024. None of these reflect 2025-2026 policy (refugee suspension, parole terminations, removals).
3. **Entry bin 29** (2024-2026, new in the 2026 file) is drawn over 2024-2025. CBO's code stops at 2025, where it ended the open bin the year before the survey.
4. **H-1B priority dates.** CBO's table ends at survey year 2024, after which its code silently drops the longer China/India windows. We carry 2024 values forward (China 8 years, India 12).
5. **Japan LPRs.** The 2025 OHSS web table lists only the top 20 countries and omits Japan. CBO's code would set Japan to 0. We use 140,000 from the January 2024 estimate.
6. **Affirmative asylee ages.** The FY2024 flow report dropped the age table CBO used, so we use Yearbook Table 18. Its 15-19 bin is split 3/5 into 0-17 and 2/5 into 18-24. Defensive asylee age and sex come from Yearbook Table 20; CBO imputed them for 2023 because that table was missing then.
7. **South Korea code.** Census code 220 (South Korea in the current CPS; 180 noncitizen records) is put in the Korea cell. CBO's code sends it to Rest of Asia.
8. **2024 refugee country-years.** We add 2024 using CBO's rule (refugee arrivals at least twice non-refugee LPR new arrivals). Eight countries qualify: Congo, DR Congo, Eritrea, Myanmar, Somalia, South Sudan, Syria and Venezuela. Venezuela is new and tags 13,000 people. Countries with no Census code in CBO's crosswalk drop out, as in CBO's merge: Burundi, Central African Republic, Chad, Djibouti, Equatorial Guinea, Lesotho, Mauritania and North Korea.
9. **Output form**, described above: probability plus draw instead of split records and adjusted weights.

## CBO code kept as written that matters for HISIM2

- **Recently naturalized citizens can be assigned OFN.** Citizens who arrived within 5 years (by the drawn entry year) are not tagged automatically. 0.33 million self-reported naturalized citizens are drawn as not lawfully present.
- **Deflation reaches naturalized citizens.** CBO's default (`include_all = 1`) deflates all tagged people in over-tagged cells, naturalized citizens included.
- **Native-born spouses do not count in rule 12a.** CBO's `spouse` flag is defined only for immigrants, so a native-born spouse does not qualify an immigrant householder, contrary to the code comment. Native householders do qualify their relatives (rule 12b, through Stata's missing > 0 rule).
- **Inconsistent tagged counts between steps 4 and 5.** Step 5 counts recently naturalized citizens tagged on other criteria against the OHSS noncitizen total (0.78 million); step 4's margins do not.
- **South America is over-tagged.** Tagged South American noncitizens (1.31 M) exceed OHSS's lawful count (1.05 M; mostly Medicaid and relative-of-householder tags). All 12 South American cells go negative, so all untagged South Americans are OFN, and tagged South Americans in those cells (3.5 M, naturalized citizens included) get `p_lawful` between 0.80 and 0.98 (weighted mean 0.94).
- **Humanitarian parolees and TPS holders are OFN** in CBO's definitions; nothing in the CPS identifies them.

## Validation

`base_file/output/legal_status_checks.csv`, in millions:

| | Ours, CPS ASEC 2026 | CBO, 2023 CNIP | OHSS unauthorized, Jan 2022 |
|---|---|---|---|
| Not lawfully present, all ages | 9.97 (drawn 10.00) | 13.10 | 10.99 |
| Under 65 | 9.80 (drawn 9.84) | 12.47 | n.a. |
| 0-17 | 1.18 | 1.54 | 1.23 |
| 18-24 | 0.87 | 1.11 | 0.76 |
| 25-34 | 2.23 | 2.66 | 2.12 |
| 35-44 | 2.63 | 3.61 | 3.38 |
| 45-54 | 1.99 | 2.64 | 2.42 |
| 55+ | 1.07 | 1.54 | 1.08 |
| 65+ | 0.17 | 0.63 | n.a. |

Benchmark sources: CBO's OFN projection for 2023 is shipped in its repo. OHSS Table 4 is in the January 2018 to January 2022 report. CBO's 2019 HISIM2 data paper (55087) reports "about 11 million" noncitizens not lawfully present in 2015.

We run about 3 million below CBO. That fits departure 1: CBO corrects the CPS undercount and we do not. The year gap, 2023 against 2026, cuts both ways: inflows in 2023-2024, then outflows in 2025. Our age profile is close to OHSS's except at ages 35-54.

CBO's version notes report two intermediate counts for the 2023 CPS:

| | Ours | CBO |
|---|---|---|
| Tagged solely on housing criteria | 0.24 M (0.59% of tagged) | about 0.23 M (0.6%) |
| Tagged on the student criterion | 0.37 M first reason; 0.61 M meet it | about 0.30 M |

Other diagnostics in the CSV:
- tagged counts by reason;
- OHSS totals;
- raking convergence;
- the negative South America margin;
- 4.5 M uninsured under-65 OFNs. This is not comparable to CBO's 5.8 M uninsured "ineligible because of immigration status" in 2036, which includes lawfully present immigrants barred by the 2025 reconciliation act.

## Using it in HISIM2

`lawful_present` is CBO's legal-status concept. It is not program eligibility. Eligibility rules still need:
- the Medicaid five-year bar for LPRs (`yr_entry_imputed`);
- DACA exclusions;
- the 2025 reconciliation act's narrowing of marketplace and Medicaid eligibility to LPRs, Cuban/Haitian entrants and COFA migrants (CBO 61506).

`legal_status = 2` lumps naturalized citizens, LPRs, refugees, asylees and temporary visa holders together. Those rules need a sub-status split, which CBO's model can be extended to do (`runtype` options) but has not released.
