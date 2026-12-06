# Manual: investigate the health spending gap

**Audience:** a model (or person) brought in to find out why our replica of CBO's health spending imputation falls short of CBO's published level, and to find any error or omission in our process. Written 2026-11-25. Paths are relative to the project root (`cracking_HISIM2/`).

**Your job, in order:**
1. Audit our pipeline for **errors** (bugs, mislabeled units, wrong mappings, wrong comparison concept). A bug is a better explanation than an unpublished CBO choice, so rule bugs out first.
2. Look for **things we missed** in CBO's text or in the data (a step, a payer, a definition).
3. Only then test **alternative CBO methods** (hypotheses H1 to H8).
4. Report what you found, what you could not determine, and what you would try next. Say plainly when something cannot be known from public documents.

---

## 1. The problem

HISIM2 gives every person in the CPS an expected-spending distribution: 16 probabilities and 16 dollar amounts. CBO's published mean for people under 65 in 2015 is **about $6,700**. Ours is **$4,593** (published BSP method) and **$5,954** (best variant we built). CBO's Figure 9 also shows an age/sex pattern we miss, especially men 40-64.

Why it matters: spending levels set the value of insurance in the choice model. A 30% level error distorts out-of-pocket costs and would force calibrated parameters (shifters) to compensate in wrong directions.

## 2. Ground rules

- **Never claim to have run something you did not run.** Show commands and outputs.
- **Do not change the project defaults** (`alignment = "bsp"`, `calibrate = "none"` in `add_health_spending()`; `run_base_file.R`) without the owner's sign-off. Add options and report.
- **Do not edit `base_file/R/06_taxes_eligibility.R`** (even comments). Its hash keys a 35-minute PolicyEngine cache.
- **Never run R inside `references/code_releases/github/*`** (the repo's `.Rprofile` bootstraps renv).
- Put scratch files in a scratch directory, not the project folders. Write results to `base_file/output/` with a descriptive name, not over existing files.
- Conventions: R, tidyverse or data.table, explicit namespacing, comments explaining the economics, no em dashes in prose.
- Editing any file in `base_file/R/health_spending/` invalidates the model cache and triggers a refit (minutes). Delete `data/processed/health_spending/hs_test2015.rds` to recompute the 2015 test after editing the alignment code.
- No silent changes to empirical meaning: flag every change to sample, weights, or transformations.

## 3. What CBO says it did (only public source)

CBO Working Paper 2019-04, *Sources and Preparation of Data Used in HISIM2* (Banthin and others, April 2019, pub. 55087). File: `references/model_docs/55087_HISIM2_data_sources_WP2019.pdf`, PDF pages 28 to 33. Extract with `pdftotext -layout`. Read the section yourself; do not rely on this summary.

1. Impute each CPS person a distribution over **16 spending groups** ($0 to over $25,000) plus dollar amounts per group.
2. MEPS-HC undercounts spending relative to NHEA (undercounted Medicaid enrollees, undercounted high-cost cases, underreporting by all, excluded institutionalized people).
3. Correction: **"increasing the sample weights of underrepresented populations and ... scaling reported spending amounts by payer and service categories to match NHEA aggregates"**, using Bernard, Selden and Pylypchuk (2015), AHRQ WP 15002 (`references/external/2015_Bernard_Selden_Pylypchuk_AHRQ_WP15002_MEPS_alignment.pdf`).
4. Regressions by age/sex group on people with **12 months of private coverage**. Covariates: age, sex, race, health, disability, education, family size, income relative to poverty, prior-year spending. A separate model above $25,000. Prior-year spending is assigned by cold deck (footnote 44).
5. Dollar amounts imputed at random within group, then multiplied by **state factors** so state variation matches NHEA private spending.
6. "The mean expected health spending for the HISIM2 population under age 65 is about $6,700 in the base year (2015)." It is the amount a person would spend in a **typical private plan**, including both out-of-pocket and insurer spending.

Nothing else in our library gives more on this step (checked all 71 PDFs: HISIM2 decks 2019 and 2021, 2023 Hanson appendix, 55094, HIPSM, COMPARE, subsidy reports). No CBO code for it is public.

## 4. Exact targets

CBO's Figures 8 and 9 have no data labels. The charts are vector graphics, so bar heights were measured from the PDF geometry (`pdftocairo -svg`, pages 29 and 30), calibrated to gridlines. **Check:** the Figure 9 total bar measures $6,695, matching the text's "about $6,700". Saved to `targets/cbo_spending_figures_8_9_extracted.csv`. You can re-derive them; if your numbers differ, say so.

**Figure 9, privately insured under 65, 2015 dollars:**

| Group | HISIM2 estimated | MEPS-HC aligned actual |
|---|---|---|
| Total | 6,695 | 6,962 |
| Children 0-18 | 3,320 | 3,257 |
| Male 19-39 | 2,857 | 2,896 |
| Female 19-39 | 5,683 | 5,471 |
| Male 40-64 | 10,321 | 9,905 |
| Female 40-64 | 9,309 | 10,110 |

**Figure 8:** shares of privately insured people in 14 spending categories (0; 1-500; 501-1,000; ...; over 25,000), HISIM2 versus MEPS, same CSV. Example: 13.30% at $0 and 4.59% above $25,000 in HISIM2. Figure 8 is a second, independent target on the distribution shape.

Our earlier by-eye readings were within about $30 of these, so chart-reading error is not the explanation.

## 5. What we built and where it lives

| Piece | Where |
|---|---|
| Entry point | `base_file/R/08_health_spending.R`: `add_health_spending(p, root, n_groups = 16, alignment, calibrate, checks_file)` |
| Helpers (numeric order) | `base_file/R/health_spending/01_nhea.R` to `06_validate.R`; method notes in `base_file/R/health_spending/README.md` |
| NHEA reader, benchmarks | `01_nhea.R`: `read_nhe_service_source()`, `meps_consistent_benchmarks()` (BSP), `nhea_full_benchmarks()`, `nhea_phc_benchmarks()`, payer and service maps `nhe_payer_map`, `nhe_service_map`, `nhe_full_service_map` |
| MEPS reader (cell definitions, coverage groups) | `02_meps_read.R`: `read_meps_fyc()`, `cell_names()`, `bsp_payer_groups` |
| BSP three-step alignment | `03_align.R`: `align_meps_year()`, `rake_weights()`, `top_share_flag()` |
| Spending-group models | `04_models.R` |
| CPS imputation, calibration, state factors | `05_impute.R` |
| Checks versus CBO | `06_validate.R` |
| BSP published 2010 benchmarks | `base_file/R/health_spending/bsp2010_table1.csv` |
| 2015 direct test | `hs_test_2015()` in `05_impute.R` |
| Fitted-model cache | `data/processed/health_spending/hs_models_g16_<alignment>.rds` |
| Results | `base_file/output/health_spending_checks*.csv`, `health_spending_d1_comparison.csv`, `health_spending_d1_comparison_phc.csv` |

**Inputs** (`data/raw/`, one dated folder each with `download_info.txt`):
- MEPS FYC: `meps/h256_*` (2024), `h251_*` (2023), `h243_*` (2022, prior-year spending only), `h181_*` (2015, used for the direct test).
- NHE: `nhe/nhe_type_service_source_funds_*/NHE2024.csv`; state PHI per enrollee in `nhe/nhe_state_residence_*`.
- CPS: `census_asec/asec2026_*`; built person file `data/processed/base_file/asec2026_persons_v1.rds`.
- Premium growth model: `pgm_r/output/baseline_2026/pgm_2026_r.csv` (series `prem_demo_b2026`), used to age spending and to convert 2026 dollars to 2015-equivalent dollars (factor about 1.81).

**Pipeline in plain terms:** (1) read MEPS year, build cell dollars (service x payer) and coverage groups; (2) BSP step 1 raise Medicaid weights 11%, rake to age x sex, poverty, Medicare, uninsured; (3) step 2 upweight the top 3% of spenders within four coverage groups to close 40% of payer gaps (cap 2x), rake again; (4) step 3 scale dollars within each cell to the benchmark; (5) fit multinomial models for the 16 groups on full-year private people; (6) predict for CPS people, draw dollar amounts from MEPS donors in the same group, age to 2026, apply state factors.

**Options added 2026-11-25:** alignment `bsp` (default), `nhea_full` (full NHEA cells), `nhea_phc` (full cells plus nursing care and other residential/personal care, spread by payer); calibration `none` (default), `meps_total`, `meps_by_group` (scale CPS predictions to the aligned MEPS private mean).

## 6. Results so far

**Whole under-65 mean on the CPS file, 2015-equivalent dollars (CBO 6,695 to 6,700):**

| Alignment | calibrate none | calibrate by group |
|---|---|---|
| bsp | 4,593 | 5,125 |
| nhea_full | 4,998 | 5,612 |
| nhea_phc | 5,237 | **5,954** |

**Direct 2015 test** (align MEPS 2015, take mean of full-year privately insured under 65; no CPS step, no aging; CBO aligned MEPS actual 6,962):

| Raw MEPS | bsp | nhea_full | nhea_phc |
|---|---|---|---|
| 4,245 | 5,210 | 5,858 | 6,188 |

CBO's implied scaling of raw MEPS is 6,962 / 4,245 = **1.64x**. Benchmark totals relative to MEPS in 2015: BSP 1.18x, matched NHEA cells 1.47x, total PHC 1.68x. Aligned means rise less than those ratios because upweighting is applied before dollar scaling.

**By group, `nhea_phc`, 2015 direct, versus CBO's aligned MEPS actual:**

| Group | Ours | CBO | Ratio |
|---|---|---|---|
| Kids 0-18 | 3,076 | 3,257 | 0.94 |
| Male 19-39 | 3,638 | 2,896 | 1.26 |
| Female 19-39 | 6,168 | 5,471 | 1.13 |
| Male 40-64 | 7,439 | 9,905 | 0.75 |
| Female 40-64 | 10,098 | 10,110 | 1.00 |

## 7. The gap, stated precisely

1. **Level:** about 11% short even with total-PHC scaling in the direct 2015 test; 11% short on the CPS file at best.
2. **Shape:** men 40-64 are 25% short while men and women 19-39 are 13 to 26% too high. A uniform scale cannot fix this. The pattern suggests CBO's weights or cell scaling load onto older people, or that some of our age-sex concepts differ (see audit items A3, A8).
3. Chart-reading error is ruled out (section 4).

## 8. Part A: audit our process for errors

Work through these before testing new methods. For each, state what you checked, how, and the result (ok, bug, or unresolved). Where you find a bug, estimate its effect on the six Figure 9 numbers.

**A1. Does the sum of our MEPS cells equal TOTEXP?** `cell_names()` in `02_meps_read.R` defines service x payer cells. If the cells omit expenditure categories (vision, other medical equipment, home health, insurance-paid versus not), `tot_al` (the sum of cells) understates total spending. Compare weighted `sum(cells)` to `sum(TOTEXP)` for MEPS 2015. A mismatch would directly depress every mean.

**A2. Payer mapping both ways.** MEPS payer variables (private, Medicare, Medicaid, VA, TRICARE, workers' comp, other federal/state/local, other private, out of pocket) must map to the same NHEA payers in `nhe_payer_map` and `bsp_payer_groups`. Check, for each cell, that MEPS raw dollars and the NHEA benchmark describe the same payer. Look especially at "other private", "other public", Indian Health Service, and "other source" (worksite care). Check `nhe_payer_map` rows for exact string matches, including footnote asterisks. A row that silently matches nothing sums to zero (`01_nhea.R` only errors when all rows for a cell are missing).

**A3. Age and sex groups.** Figure 9 uses children 0-18 (both sexes), men and women 19-39, men and women 40-64. Confirm `model_group()` boundaries match (is 19 in the young group, 40 in the older group, 18 in children?). Confirm "age" in `read_meps_fyc()` is the right MEPS age variable for the year (AGE as of the interview round versus AGELAST). A one-year slip shifts people across the 39/40 boundary and the 18/19 boundary.

**A4. Which coverage concept is Figure 9?** CBO says the models use people with 12 months of private coverage, and Figure 9 is "people under age 65 with private health insurance coverage." That could be 12 months, any private coverage, or private at interview. Our `fig9_private_2026` rows report both full-year and any-private MEPS means; they differ by 3%. Test which one is closer to CBO's 6,962 after alignment and whether it explains part of the gap or the shape.

**A5. Weights.** We use PERWT of the year. For the direct test, confirm the weighted mean uses the aligned weights `w_al` consistently in both numerator and denominator, and that the raking converged (the function warns if not; check for warnings). Confirm the Medicaid upweight raking target logic in `03_align.R` (`tgt_mcd`).

**A6. The BSP benchmark carry-forward.** `bsp2010_table1.csv` is transcribed from BSP Table 1. Re-check every number against the PDF (`references/external/2015_Bernard_Selden_Pylypchuk_AHRQ_WP15002_MEPS_alignment.pdf`). Then check the ratio logic in `meps_consistent_benchmarks()`: cell ratios where 2010 NHEA cells are at least $0.5 billion, payer-wide ratio otherwise. Compare our 2010 re-created benchmark (BSP table applied to 2010 data) to the table to confirm the code reproduces BSP's own numbers when run on 2010.

**A7. NHEA vintage and definitions.** We use `NHE2024.csv` (current CMS release). NHEA is revised; CBO's 2015 target used a 2017-2019 vintage. Check how different 2015 hospital, physician, drug and other cells are between the current release and what BSP's 2010 table implies. Check that service sections (`nhe_service_map`, `nhe_full_service_map`) are the right section names in the current file and are not double counting (for example "Total Hospital Expenditures" versus its sub-rows).

**A8. Is "total spending" the same concept?** CBO's imputed spending is "both spending out-of-pocket and spending by an insurer." MEPS TOTEXP is total payments from all sources, including some "other" payers. Check whether anything we exclude (charity care, free care, nonprescription medicines, premiums) or include differs from CBO's concept. Check that Figure 9's aligned MEPS actual is not "expenditures covered by private plan" (insurer plus out of pocket for privately insured), which would exclude spending by other payers for privately insured people (for example Medicare for some under-65 disabled people, VA, and workers' compensation). If CBO restricts spending to private-plan-relevant payers, the age pattern would change a lot.

**A9. Calibration direction.** `calibrate = "meps_by_group"` makes CPS private means equal MEPS private means by group. Confirm it uses the same MEPS definition (full-year private, aligned weights, aged) as the target and that applying it before the state factor and then renormalizing leaves the private mean unchanged (the state step renormalizes to keep the mean).

**A10. 2015 equivalence for the CPS file.** Our 2015-equivalent figures divide 2026 dollars by the PGM ratio of 2026 to 2015 (about 1.81). Check that the PGM series (`prem_demo_b2026`) is the right deflator (private spending per enrollee, age/sex adjusted) and check the sensitivity: using NHEA PHC per capita growth or the Medical CPI instead changes the 2015-equivalent figures by what? The direct 2015 test is immune to this.

**A11. Check the validation code itself.** `06_validate.R` builds the "meps aligned" comparison from `obj$pool`. Confirm that the model groups, weights and the aging factor are applied the same way as in imputation.

## 9. Part B: things we may have missed

**B1. Re-read the CBO text for steps we never implemented.** Candidate items: the separate model above $25,000, whether CBO imputes expected spending using the aligned MEPS only for the private population or for all, any adjustment for "moral hazard" or plan generosity (the text says "typical private plan"), and any reference to scaling for plan actuarial value. Quote the lines that support each.

**B2. Other CBO documents that mention the number.** We searched the PDFs in `references/` for "6,700", "spending", "NHEA", "aligned". If you have web access, look for CBO or AHRQ material not in our library: CBO presentations on HISIM2 spending, the AHRQ Data Council report cited in footnote 42, any CBO working paper on premiums or the premium growth model that restates the aligned MEPS level, and CBO's March 2021 or later technical papers.

**B3. The MEPS alignment literature.** Check AHRQ and NHEA-MEPS reconciliation work after 2015 (Bernard et al. update, Selden et al. on MEPS-NHEA differences, Zuvekas) for guidance on what share of the gap is explained by missing high-cost cases versus underreporting. If the high-cost share is larger than BSP's 40%, hypothesis H1 gains support.

**B4. CBO's own descriptions of how it defines per-person spending** in the premium growth model repository (`references/code_releases/github/premium-growth-model/`) and documentation. The PGM uses per-enrollee private spending by age and sex; its levels may be informative as a cross-check on private spending per person in recent years. (Read files only; do not run R there.)

**B5. Sanity benchmarks outside CBO.** Compare our 2015-equivalent mean to KFF/Peterson health system tracker and CMS private health insurance spending per enrollee for 2015. If CBO's $6,700 is close to NHEA PHI spending per enrollee (adjusted for age mix) and ours is not, the issue is level scaling; if both CBO and NHEA PHI per enrollee are far above MEPS-aligned values, CBO scaled to NHEA totals directly.

## 10. Part C: alternative CBO methods to test

Test only after Part A is clean.

- **H1. High-cost treatment.** BSP upweights the top 3% of spenders within four coverage groups to close 40% of the remaining gap, capped at a 2x weight. CBO may close more of the gap with weights (literature attributes a third to a half of the MEPS-NHEA gap to missing high-cost cases), use a different top share, or apply it separately by age. This would raise older-group means more, which matches our shortfall for men 40-64. Parameters: `top_share`, `gap_close`, `max_top_upweight` in `align_meps_year()`.
- **H2. Medicaid upweight.** We keep BSP's +11% for 2010. A different value changes weights and payer totals; likely second order for private spending.
- **H3. Services included.** BSP exclude nonprescription nondurables from their MEPS-consistent benchmarks. We include "other non-durable medical products" in `nhea_full` and `nhea_phc`. Test sensitivity to including or excluding.
- **H4. Payer scaling.** "By payer and service" may mean cells are scaled separately by payer so private-payer dollars are scaled to NHEA private health insurance dollars and out-of-pocket to NHEA out-of-pocket, as we do, or it may mean per-person total spending is scaled using one blended factor for each service. Test blended-factor variants.
- **H5. Concept of spending** (see A8). Compare totals under alternative definitions.
- **H6. Unmatched PHC.** `nhea_phc` spreads nursing care and other residential/personal care by payer pro rata. CBO may have spread it by age (nursing care is concentrated in old age, but our population is under 65, so allocating it uniformly to people under 65 might overstate the share they get) or may have left it out. Test an allocation that excludes nursing care for under 65.
- **H7. Age-specific scaling.** Fit age-group factors to Figure 9 directly (six numbers). Report how well it matches Figure 8's distribution shape after the fit. This is a calibration, not a method discovery; report it as a fallback.
- **H8. NHEA vintage** (A7).

## 11. Suggested workflow

1. Start with A1 to A4 and A6. They are cheap and can reveal bugs.
2. Reproduce the 2015 direct test (command below). Record the six Figure 9 group means and the payer table (`meps_raw_b`, `step1_b`, `step2_b`, `aligned_b`, `benchmark_b`) from `align_meps_year()`.
3. For each fix or hypothesis, rerun the 2015 test and report the six group means versus CBO's six aligned MEPS values and the 14-category distribution versus Figure 8's MEPS shares. Success is matching the shape and the level together.
4. Use the CPS file only after the direct 2015 test matches. Then check that the CPS-based imputation reproduces Figure 9's HISIM2 bars (6,695; 3,320; 2,857; 5,683; 10,321; 9,309).
5. Warn about overfitting. Six Figure 9 targets plus 14 Figure 8 shares are all the exact public information there is. A method with three or four free parameters that fits them is a calibration, not a replication.

## 12. Commands

```bash
# Direct 2015 test: MEPS 2015 aligned three ways (bsp, nhea_full, nhea_phc)
Rscript -e 'suppressPackageStartupMessages(library(data.table)); root <- normalizePath("."); env <- new.env(parent = globalenv()); for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = env); r <- env$hs_test_2015(root); print(r$by_group); print(r$ratios); print(r$payer)'

# Full imputation on the base file with options (writes a test checks file)
Rscript -e 'suppressPackageStartupMessages(library(data.table)); source("base_file/R/08_health_spending.R"); root <- normalizePath("."); p <- readRDS("data/processed/base_file/asec2026_persons_v1.rds"); p <- add_health_spending(p, root, alignment = "nhea_phc", calibrate = "meps_by_group", checks_file = "health_spending_checks_test.csv")'

# Re-extract CBO's Figure 8 and 9 bars from the PDF
pdftocairo -svg -f 30 -l 30 references/model_docs/55087_HISIM2_data_sources_WP2019.pdf fig9.svg
```

Calibration of the Figure 9 SVG: zero baseline at y = 414.716 in the page's coordinates, and 15.288 points per $1,000 (gridlines at $5,000 and $10,000 are 76.44 points apart). Check: total HISIM2 bar = $6,695. Figure 8 (page 29): zero at y = 348.437, 7.044 points per percentage point.

## 13. Deliverable format

Write your findings to `base_file/output/gap_investigation_<your-name>_<date>.md`. Include:
1. **Errors found:** file and line, what is wrong, evidence, estimated effect on Figure 9 group means.
2. **Items checked and clean:** one line each (A1 to A11, B1 to B5).
3. **Hypotheses tested:** what changed, the six group means and the total versus CBO, and the Figure 8 fit.
4. **Best method found,** with the parameters and whether it is a replication or a calibration.
5. **Residual gap and what is not knowable** from public information.
6. **Files you created or changed** (and confirm that you did not change defaults).

## 14. Related files

| Topic | File |
|---|---|
| Project state, decisions D1 to D6, next steps | `PROGRESS_PLAN.md` |
| Source list and what is missing | `references/MANIFEST.md` |
| How spending enters household utility and out-of-pocket calculation | `hisim2_spec/01_household_choice.md`, `hisim2_spec/03_base_file_inputs.md` |
| CBO's released SAS code (household 2019, employer 2020) | `references/code_releases/` (extracted copies in `extracted/`) |
| Exact CBO Figure 8 and 9 values | `targets/cbo_spending_figures_8_9_extracted.csv` |
