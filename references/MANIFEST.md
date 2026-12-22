# HISIM2 reference library

What we have and what is still missing for rebuilding HISIM2. Drop new files in `../manual_downloads/` and Claude will identify, rename and file them.

Last updated: 2026-11-26 (CBO Medicaid repos reassessed; score-matching inventory added).

## Still missing

Priority order. cbo.gov blocks automated fetches, so these are manual downloads.

1. **Annual subsidies report, 2021, 2024 and 2025 editions.** Checked 2026-11-25: CBO did not publish these years, so there is nothing to get. (We hold 2016-2020, 2022, 2023, 2026.)
2. **61570 cost estimate PDF.** Checked 2026-11-25: no PDF exists, only the Excel table we already have.
3. **Anything on HISIM2 after 2021** on https://www.cbo.gov/topics/health-care/methods-analyzing-health-insurance-coverage. Not yet confirmed to be exhausted.
4. **More policy scores**: the American Rescue Plan Act (2021) score of H.R. 1319 was not found; search cbo.gov for "H.R. 1319". Other targets listed below are now filed.
5. **Newer Urban HIPSM methodology** than April 2022, if one exists.

Added 2026-11-25: 55094 (done), 57657 Hopkins IMA presentation, single-payer and public-option set, and nine cost estimates (below).

Data inputs (CPS ASEC, MEPS-HC, MEPS-IC tables, NHIS, NHE tables, KFF/HRET survey, CMS enrollment and MLR files) come later, in a separate `data/` folder.

## Data inputs downloaded 2026-11-25 (in `data/raw/`, each folder has `download_info.txt` with URLs, bytes, SHA256)

| Folder | What it is | First use |
|---|---|---|
| `data/raw/cms_oep_2026_2026-11-25/` | CMS 2026 Open Enrollment Period PUFs: state, state x metal x enrollment status (with income and age shares), county, snapshot, 2014-2026 plan design; definitions, FAQs, 2026 OEP report | 2026 metal shares (bronze 40%, silver 43%, gold 17%) replace the placeholder tier target; marketplace targets by income and age |
| `data/raw/cms_oep_2025_2026-11-25/` | Same for 2025 (bronze 30%, silver 57%, gold 13%) | 2025 to 2026 change = the enhanced-credit expiration, a natural experiment for validation |
| `data/raw/cms_exchange_puf_py2026_2026-11-25/` | Exchange PUFs PY2026 (HealthCare.gov states): Plan Attributes (deductibles, OOP max by plan variant incl. CSR), Rate (premiums by age and rating area), data dictionaries | Replace placeholder plan designs and tier premium ratios; state pools |
| `data/raw/cms_urr_puf_2026-11-25/` | Unified Rate Review PUFs PY2025 and PY2026 (single risk pool, claims and premiums per member month by issuer) | Check the pool loss ratio (our R0 = 0.973) and claims levels |
| `data/raw/cms_effectuated_enrollment_2026-11-25/` | Annual effectuated enrollment by state and platform, 2016-2025 (as of 2026-04-21) | Paid enrollment, the concept CBO calibrates to; 2026 not yet in this file |
| `external/kff_ehbs_2025/` | KFF Employer Health Benefits Survey 2025, full report and summary of findings | Confirms worker contributions ($1,440 single, $6,850 family) and deductible ($1,886) |
| `data/raw/cbo_demographic_projections_2026-01_2026-11-25/` | CBO demographic projections supplementing *The Demographic Outlook: 2026 to 2056* (file 57059-2026-01): **adjusted CPS weight factors** (by year, month, age, sex, race, Hispanic origin, 2020-2025; multiply `pwsswgt` by `adj_factor_pwsswgt`, NBER implied-decimal units), civilian noninstitutionalized population (Census+CBO), **Social Security area population** by age, sex and marital status, mortality, fertility, migration by immigration status. Example Python/Stata code from CBO kept as documentation, not run. | D4 reweighting: SS area under 65 in 2026 = 283.4M, matching CBO's coverage baseline (283.0M); civilian noninstitutionalized 276.5M vs our CPS 273.3M. Projection years 2027-2036. Migration by status may inform the legal-status gap. |
| `data/raw/nhe/nhe_age_sex_2020_2026-11-25/` | CMS NHEA health spending by age and sex, even years 2002-2020 (CSVs, aggregate and per capita; formatted tables) | D1 shape diagnostics (used by DeepSeek in `scratch/analyze_age_sex.R`) |

Still to get by hand (PMC and some journals block automated downloads): Finkelstein-Hendren-Luttmer accepted manuscript (PMC8081392; we hold the 2015 NBER and 2018 resubmission versions); MEPS-IC tables; Dobkin et al. (2018 AER), Mahoney (2015 AER), Saltzman (2019 JHE).

Filed 2026-12-14: Tebaldi (2025 RESTUD 92(1):586-620), published version from the author's site, in `external/tebaldi_2025_restud/` with `download_info.txt` (URL, bytes, SHA256). Table 3 (p. 603) gives seven age bins; PROMPT's target spec uses five. The online appendix (`2025_Tebaldi_RESTUD_online_appendix_rdae020.pdf`, supplied by the owner) has Tables S2/S3: the premium coefficient by age bin and year, linear in income (Appendix A of the paper).

Verified 2026-12-18 (Core v0.3 provenance, `docs/research/v03_sources.md`):
- **Saltzman (2019 JHE 63: 197-222):** June 2018 Wharton working paper archived locally at `references/external/saltzman_2019_jhe/Saltzman_2018_WP_ACA_Demand.pdf` (SHA-256 `2a87494d36065a63cf52b0b45b9271653b306f2f577090d351ef4c79de5b7b48`, with `download_info.txt`; Table 12 CA base/inertia/cheapest `0.308 / 0.363 / 0.328`, WA `0.356 / 0.564 / 0.405`; published Elsevier JHE PDF remains paywalled).
- **KFF Employer Health Benefits Survey 2026 (28th Annual Survey):** archived locally at `references/external/kff_ehbs_2026/KFF_EHBS_2026_Annual_Survey.pdf` (SHA-256 `3ae06a08200b6110c21275ed8690abb5193eff3042020313f7245deb14e32bb8`, plus `kff_ehbs_2026_landing.html` and `download_info.txt`; single total `$9,804`, family `$28,303`, `+5%` growth; Figure 7.9 all-covered-workers single deductible `$1,733`; Figure 7.41 all-firm single MOOP `$4,573`).
- **MEPS-HC 2023-2024 Medicaid OOP share:** extracted locally from `data/raw/meps/h251_2026-11-24/h251.dta` and `h256_2026-11-24/h256.dta` via `choice_model/data_build/meps_medicaid_oop_share.R` -> `choice_model/data/meps_2023_2024_medicaid_oop_share.csv` (`0.0290752` pooled full-year Medicaid-only <65).

## model_docs/

| File | What it is |
|---|---|
| `2007-10_19224_HISIM_original_technical_description.pdf` | Original HISIM (Oct 2007). The elasticity-based predecessor. |
| `2018-02_53571_how_cbo_jct_analyze_coverage_proposals.pdf` | How CBO and JCT Analyze Major Proposals That Would Affect Health Insurance Coverage (Feb 2018). |
| `2018-05_how_cbo_defines_coverage_under65.pdf` | How CBO Defines and Estimates Health Insurance Coverage for People Under Age 65 (May 2018). |
| `55087_HISIM2_data_sources_WP2019.pdf` | Banthin et al., Sources and Preparation of Data Used in HISIM2 (Apr 2019). The data recipe. |
| `55097_HISIM2_slide_deck_2019-04.pdf` | Core HISIM2 architecture deck, spring 2019 baseline. |
| `55116_four_products_announcement/` | Saved CBO page announcing the four 2019 HISIM2 products. |
| `55498_AEI_presentation_2019-07.pdf` | AEI presentation (Jul 2019). |
| `56303_firms_behavior_deck_2020-04.pdf` | How CBO Models Firms' Behavior in HISIM2 (Apr 2020). Companion to the 2020 code release. |
| `57205_HISIM2_deck_2021-07.pdf` | HISIM2 deck for the July 2021 baseline. Latest model deck we have. |
| `57431_synthetic_firms_WP2021-15.pdf` | Data and Methods for Constructing Synthetic Firms in HISIM2 (WP 2021-15). CBO's text PDF. |
| `2021-03_57022_legal_status_foreign_born_WP2021-02.pdf` + `2021-03_57022_publication_page_wayback-20210511081800.html` + `download_info_57022.txt`, `SHA256SUMS_57022.txt` | Added 2026-11-28. CBO Working Paper 2021-02, *Estimating the Legal Status of Foreign-Born People* (Heinzel, Heller, Tawil, March 2021, 53 pp.; CBO publication 57022): CBO's method for estimating the number of people without legal status and assigning legal status to the foreign-born in survey data; the method Hanson et al. (2023) cite. Fetched from the Internet Archive (cbo.gov returns 403): PDF snapshot 2021-12-10, page snapshot 2021-05-11. |

| `55094_coverage_under65_definitions_2015-2018_2019-04.pdf` | Health Insurance Coverage for People Under Age 65: Definitions and Estimates for 2015 to 2018 (Apr 2019). Fourth of the 2019 HISIM2 products. |
| `57657_synthetic_firms_IMA_presentation_2021-12.pdf` | Hopkins, synthetic firms in HISIM2, International Microsimulation Association presentation (Dec 2021). Companion to WP 2021-15. |

## single_payer_public_option/

Added for the later single-payer and public-option scenarios.

| File | What it is |
|---|---|
| `55150_single_payer_key_design_components_2019-05.pdf` | Key Design Components and Considerations for Establishing a Single-Payer Health Care System (May 2019). |
| `56811_WP2020-08_analyzing_single_payer_FFS_2020-12.pdf` | WP 2020-08, How CBO Analyzes the Costs of Single-Payer Proposals Based on Medicare FFS (Dec 2020). |
| `57637_WP2022-02_economic_effects_five_single_payer_2022-02.pdf` | WP 2022-02, Economic Effects of Five Illustrative Single-Payer Systems (Feb 2022). |
| `57020_public_option_nongroup_design_2021-04.pdf` | A Public Option for Health Insurance in the Nongroup Marketplaces (Apr 2021). |

(Near-universal coverage report 56620 is in `cost_estimates/`.)

## code_releases/

**CBO's HISIM2 code segments.** Both are SAS 9.4 and in the public domain. ZIPs kept as downloaded; unpacked copies in `extracted/`.

| File | What it is |
|---|---|
| `HISIM2_code_segments_2019-04.zip` → `extracted/2019-04/` | 6 SAS segments: household utility and choice probabilities. Variable dictionaries (CSV) and `how_code_segments_used.pdf`. |
| `HISIM2_code_segments_2020-05.zip` → `extracted/2020-05/` | 6 SAS segments: firms' offer and plan-type decisions. Variable descriptions and `Overview_of_HISIM2_code.pdf`. |

**CBO GitHub repos** in `github/`. Shallow clones; run `git pull` inside each to update.

| Repo | Role in HISIM2 | Language |
|---|---|---|
| `premium-growth-model/` | **A complete, runnable HISIM2 component.** Projects private premium growth from lagged premium growth and real disposable income growth (NHE history, 1999 to 2023). HISIM2 uses its output to inflate employer and nongroup premiums, deductibles, out-of-pocket limits, and HSA/HRA contributions. Includes prepped data, 2025 and 2026 baseline outputs, and a Quarto report. | Stata, R report |
| `CPS-tax-filing-units/` | CBO's method for building tax filing units in CPS ASEC so they match IRS SOI data. HISIM2's data prep uses tax units this way; this is likely a current version of that step, though not labeled as HISIM2 code. | Stata |
| `legal-status-model/` | CBO's current method for imputing immigration legal status in CPS ASEC or ACS. HISIM2 needs lawful presence for marketplace and Medicaid eligibility. Replaces the Borjas-style method in the 2019 data paper, per CBO's version notes (not yet read). | Python |

**Not cloned; read on GitHub 2026-11-26** (details in `references/score_matching_inventory.md`, rank 3 and section 4):

| Repo (commit read) | Role for us | Language |
|---|---|---|
| `medicaid-labor-supply-model` (b363943, 2026-07-27) | **Needed for Medicaid work.** Its main output (earnings response to Medicaid policy) is downstream of coverage, but its parameter files carry CBO's own coverage inputs for P.L. 119-21: `alternate_coverage_rates.yml` (shares of people losing Medicaid who gain marketplace or employer coverage, by FPL band, for eligibility ending and for failing a work requirement); people subject to the work requirement by year (childless adults 8.5M, parents 1.5M in 2034); HIUs losing Medicaid for other reasons by eligibility group; dollar value of Medicaid per enrollee. `inputs/microdata.csv` (CPS ASEC 2022-2024, IPUMS terms) has CBO's work-requirement exemption flag. Target for inventory rank 3 and the base for future Medicaid expansion and eligibility write-ups. **Fetched 2026-11-28 (not cloned): `parameters/alternate_coverage_rates.yml`, `README.md`, `docs/installation.md`, with `download_info.txt` and `SHA256SUMS.txt`, in `code_releases/medicaid_labor_supply_model_b363943/`; second fetch the same day: `specification_params.yml`, `scripts/tools/medicaid_eligibility.py`, `constants.py`, `income_calculator.py`.** The yml is the rates file itself (per-band shares; no uninsured field, no source). The code shows the bands are assigned on household weekly earnings x 4 against a 48-state FPL threshold, with only three bands used (0-50, 50-200 pooled, 200+). | Python |
| `T-MSIS-Person-Summary-File` (3885fdd, 2026-02-17) | Builds CBO's Medicaid person-year file; runs only with restricted T-MSIS access. Requirements spreadsheet defines eligibility groups; low priority. | SAS/SQL |
| `means_tested_transfer_imputations` (08764f6, 2026-09-17) | Medicaid/CHIP, SNAP, SSI, housing underreporting adjustments for CPS ASEC, 745 MB. CBO says not for state-level, causal or policy-simulation use; at most a cross-check of the base file's Medicaid reporting adjustment. | Stata |

Checked and not needed: `EmpElastR` (minimum wage).

## baselines/

CBO's annual reports on federal subsidies for health insurance, with data files. Editions before spring 2019 come from the original HISIM.

| File(s) | Edition |
|---|---|
| `2016_51385_federal_subsidies_2016-2026.pdf` | 2016 to 2026. PDF only. |
| `2017-09_53091_federal_subsidies_2017-2027.pdf` + `_data.xlsx` | 2017 to 2027 |
| `2018-05_53826_federal_subsidies_2018-2028.pdf` + `_data.xlsx` | 2018 to 2028 |
| `2019_55085_federal_subsidies_2019-2029.pdf` + `_data.xlsx` + `_visual_summary.pdf` | 2019 to 2029. First HISIM2 baseline. |
| `2020_56571_federal_subsidies_2020-2030.pdf` + `_data.xlsx` | 2020 to 2030 |
| `2022_57962_federal_subsidies_2022-2032.pdf` + `_data.xlsx` | 2022 to 2032 |
| `2023-09_59273_federal_subsidies_2023-2033.pdf` + `_data.xlsx` | 2023 to 2033 |
| `2026-02_62380_baseline_subsidies_presentation.pdf` + `_data.xlsx` | February 2026 baseline, presentation to congressional staff |
| `2026-07_62539_federal_subsidies_2026-2036.pdf` + `_data.xlsx` + `_publication_page.html` | 2026 to 2036. Most recent. |
| `2026-02_51135_economic_projections_data.xlsx` | Added 2026-11-26. February 2026 baseline economic projections (Tables 2-1 to D-2; supplemental tabs "1. Quarterly", "2. Calendar Year", "3. Fiscal Year"). Calendar-year tab has civilian employment (Census and BLS bases), nonfarm payroll, labor force, ECI, wages and salaries, PCE and CPI series, 2023-2036. No wages by percentile. |
| `2026-02_62052_economic_outlook_17_slides.pdf`, `2026-02_62105_budget_economic_outlook_publication_page.html` | Added 2026-11-26. Slides and publication page for *The Budget and Economic Outlook: 2026 to 2036* (62105). |
| `2026-02_51298_baseline_health_insurance_coverage_and_subsidies.pdf` | Added 2026-11-26. February 2026 baseline: Table 1 coverage (SS area population) and Table 2 subsidies. 5 pages. |
| `2026-02_51296_baseline_chip.xlsx`, `2026-02_54946_baseline_dod_medicare_eligible_retiree_health_care.xlsx`, `2026-02_61170_baseline_customs_fees.xlsx` | Added 2026-11-26. February 2026 baseline detail tables for CHIP, DoD Medicare-eligible retiree health care and customs fees. Not used by the model; filed for completeness. |

| `2024-06_cbo_60039/` | Added 2026-11-28 (NewPath Phase 3 task 4). CBO publication 60039 = *An Update to the Budget and Economic Outlook: 2024 to 2034* (Jun 2024; report, executive summary, data workbook, publication page), plus the actual June 2024 health insurance baseline (`51298-2024-06-healthinsurance.pdf`, Tables 1-2) and `60040-Health.pdf` (coverage 2024-2034), `cbo_2024-06_marketplace_coverage_and_ptc_outlays.csv` (extract, not premiums), `download_info.txt`, `SHA256SUMS.txt`. Fetched from the Internet Archive copies (cbo.gov returns 403). **None of them contains a benchmark premium table**, so the 0.89 premium-scale judgment is not replaced (see `download_info.txt`). PDFs and the xlsx are not committed. |

Duplicates in `manual_downloads/` on 2026-11-26 (byte-identical to files above, md5 checked): `62539-data (1).xlsx` and `(2)`, `62539-Health-Insurance.pdf`, plus the browser's `_files` folder for the 62105 page. Moved to the session scratchpad, not deleted from disk.
| `2026-01_61879_demographic_outlook_2026-2056.pdf` + `_figure_data.xlsx` | CBO, *The Demographic Outlook: 2026 to 2056* (Jan 2026), and the data behind its figures. The population projections behind the 2026 baselines; the detailed data (adjusted CPS weights, SS area population) are in `data/raw/cbo_demographic_projections_2026-01_2026-11-25/`. Filed 2026-11-25. |

## cost_estimates/

**Which of these to match next, and what each needs:** `references/score_matching_inventory.md` (2026-11-26).

Policy scores. Each one is a target the true model hits, used for fitting and for holdout tests.

| File(s) | What it is |
|---|---|
| `56620_near_universal_coverage_options_2020.pdf` | Policies to Achieve Near-Universal Health Insurance Coverage (Oct 2020). Many HISIM2-simulated options. |
| `2025-05_61377_medicaid_options_state_responses.pdf` | Estimates for Medicaid Policy Options and State Responses (letter to Wyden and Pallone, May 2025). Five Medicaid options. |
| `2025-08_61367_PL119-21_distributional_effects.pdf` + `_distributional_data.xlsx` + `_uninsured_data.xlsx` + `_SNAP_supplement.pdf` | Distributional Effects of P.L. 119-21 (Aug 2025). The uninsured data file is the key one for us. |
| `2025-08_61506_PL119-21_marketplace_clarifications.pdf` | Marketplace coverage and eligibility under P.L. 119-21 and the 2025 marketplace rule (Aug 2025). |
| `2025-09_61734_selected_health_coverage_policies.pdf` + `_data.xlsx` | Selected coverage policies (Sep 2025), including permanent enhanced premium tax credits: +3.8 million insured in 2035, $350 billion over 2026 to 2035. |
| `2025-10_61837_PL119-21_Medicaid_supplemental_estimate.pdf` | Supplemental cost estimate for the Medicaid chapter of P.L. 119-21 (Oct 2025). |
| `2025_61570_PL119-21_budgetary_effects_by_title.xlsx` | Budgetary effects of P.L. 119-21 by title. Table only; no PDF exists. |
| `2022-07_58313_health_insurance_policies_Crapo_letter.pdf` | Letter to Sen. Crapo, Health Insurance Policies (Jul 2022). Likely the IRA ePTC extension estimate; not yet read. |
| `2023-04_59109_medicaid_work_requirements_HR2811.pdf` | Medicaid work requirements under the Limit, Save, Grow Act (Apr 26, 2023). |
| `2023-04_59102_limit_save_grow_act_letter.pdf`, `2023-05_59102_limit_save_grow_sec201_savings_table.pdf` | Full-bill letter (Apr 25, 2023) and its Section 201 savings table. |
| `2023-06_hr3799_CHOICE_Arrangement_Act_RCP118-9.pdf`, `2023-06_WaysMeans_June7_markup_cost_estimate.pdf` | CHOICE Arrangement Act (ICHRA) scores, June 2023. |
| `2024-06_60437_permanent_ePTC_extension_letter.pdf` | Permanent ePTC extension: +3.4M insured, $335B over 2025-2034 (Jun 2024). Compare with 61734. |
| `2025-12_s3385_ePTC_extension_through_2028.pdf`, `2026-01_hr1834_ePTC_extension_through_2028.pdf` | ePTC extension through 2028 cost estimates. |

## external/

| File | What it is |
|---|---|
| `health_affairs_2023/2023-06_Hanson_et_al_HealthAffairs_coverage_2023-33.pdf` | Hanson et al., CBO coverage projections, *Health Affairs* 42(6), June 2023. |
| `health_affairs_2023/2023-06_Hanson_et_al_HealthAffairs_appendix_HISIM2_methodology.pdf` | Its appendix. The most recent published HISIM2 methodology, with comparisons to HIPSM and COMPARE. |
| `2000_Wen_Koppelman_GNL_working_paper.pdf` | Wen and Koppelman, "The Generalized Nested Logit Model." Pre-publication working paper version (28 pp.) of the 2001 *Transportation Research B* article. HISIM2 uses this model. |
| `2015_Bernard_Selden_Pylypchuk_AHRQ_WP15002_MEPS_alignment.pdf` | Method CBO uses to align MEPS-HC spending with NHE totals. |
| `2019_Finkelstein_Hendren_Shepard_AER_subsidizing_insurance_Massachusetts.pdf` | Finkelstein, Hendren and Shepard, "Subsidizing Health Insurance for Low-Income Adults: Evidence from Massachusetts," *AER* 109(4): 1530-67 (2019), doi 10.1257/aer.20171455. Published version, from the MIT economics site (economics.mit.edu/sites/default/files/2023-07/aer.20171455.pdf), downloaded 2026-11-25, 1,147,373 bytes, SHA256 e88b47a0...ada98. Abstract: take-up drops about 25% per $40/month increase in enrollee premiums. Anchor for the choice model's beta. |
| `2019_Finkelstein_Hendren_Luttmer_JPE_value_of_Medicaid_2018resubmission.pdf` | Finkelstein, Hendren and Luttmer, "The Value of Medicaid: Interpreting Results from the Oregon Health Insurance Experiment," *JPE* 127(6): 2836-74 (2019). **June 2018 resubmission draft**, not the typeset JPE version (paywalled); the authors' accepted manuscript is on PubMed Central (PMC8081392) but PMC blocked the automated download. Source: economics.mit.edu/sites/default/files/2023-07/value_of_medicaid_resubmission.pdf, downloaded 2026-11-25, 430,848 bytes, SHA256 d91a9149...2e08. Abstract: recipients' willingness to pay $0.5-1.2 per dollar of Medicaid's resource cost; resource cost is about 40% of total cost, the other 60% is a transfer to providers of uncompensated care. Cited by CBO's 2021 deck (slide 25) for the uninsured utility; supports the low out-of-pocket uninsured rule. |
| `Finkelstein_Hendren_Luttmer_NBER_w21308_value_of_Medicaid.pdf` | Same paper, NBER Working Paper 21308, **June 2015** (63 pp.): the original working paper, older than the 2018 resubmission. Filed 2026-11-25 from manual_downloads. |
| `2017_Bernard_Cowan_Selden_Lassman_Catlin_AHRQ_WP17003_MEPS_NHEA_reconciliation_2012.pdf` | Bernard, Cowan, Selden, Lassman, Catlin, *Reconciling Medical Expenditure Estimates from the MEPS and NHEA, 2012* (AHRQ WP 17003). Concept-adjusted MEPS-NHEA gap 21.4%. Used in the D1 gap audit (`deepseekthoughts.html`). |
| `nhea_gdp/` | Three BEA/CMS reconciliations of NHEA and GDP health spending: Kornfeld (BEA WP2010-12, Sept 2010); Hartman, Kornfeld, Catlin (*Survey of Current Business*, Sept 2010); Kornfeld, Hartman, Espinosa, Butler, Catlin (BEA WP2020-8). Definitions background; not MEPS gap material. |
| `nhea_age_sex/2020_CMS_NHEA_age_sex_methodology.pdf` | CMS, *Age and Sex Estimates in the NHEA: Definitions, Sources, and Methods, 2020*. Data in `data/raw/nhe/nhe_age_sex_2020_2026-11-25/`. |
| `train_2009_discrete_choice/` | Train, *Discrete Choice Methods with Simulation*, 2nd ed. Chapter 4 covers GEV/nested logit. Personal-use license; do not redistribute. |
| `urban_hipsm/2020-12_HIPSM_2020_baseline_and_methodology.pdf` | Urban Institute HIPSM baseline and methodology (Dec 2020). |
| `urban_hipsm/2022-04_HIPSM_methodology_update_2023.pdf` | Buettgens and Banthin, HIPSM methodology update (Apr 2022). |
| `rand_compare/2009_RAND_WR650_COMPARE_overview.pdf` | RAND WR-650, Overview of the COMPARE Microsimulation Model. |
| `rand_compare/2013_Cordova_IJM_COMPARE_and_ACA.pdf` | Cordova et al., COMPARE and the ACA, *International Journal of Microsimulation* (2013). |

## external/other_models/ (added 2026-11-26)

Other modelers' and analysts' published estimates of the enhanced premium tax credits (ePTC), gathered for the side-by-side table in `../other_model_estimates.md` (read that file first; it has the numbers, citations and gaps). 78 files, about 23 MB. Bytes and SHA256 for every file: `external/other_models/SHA256SUMS.txt` (tab-separated: hash, bytes, path). Downloaded 2026-11-26 with curl (browser User-Agent) or a page-fetch tool. Web pages are saved as HTML (no PDF exists). cbo.gov, rand.org and commonwealthfund.org returned HTTP 403 to automated downloads.

| Folder | What it is |
|---|---|
| `urban/` (31 files) | Urban Institute HIPSM work on the credits: Buettgens et al., 4.8 Million People Will Lose Coverage in 2026 (Sep 2025; the key one); Banthin et al., Who Benefits (Jun 2024); Banthin et al., permanent ARPA subsidies (Apr 2021, NLM copy); Holahan et al. on 2026 premiums (Dec 2025); Blavin and Simpson spending briefs; state, race, age and veterans briefs; Urban Wire and data tool snapshots; RWJF Marketplace Pulse pages (not Urban models); HIPSM methodology update (May 2022). |
| `rand/` | ASPE/RAND COMPARE, Branham et al., ARP Marketplace provisions sunset in 2023 (Mar 2022). RAND has no published estimate of the 2025-26 credits. |
| `cbo_not_in_cost_estimates/` | **Mirror copies** of two CBO letters not otherwise filed, taken from Senate office websites because cbo.gov blocks downloads: Dec 5, 2024 (uninsured and premiums if credits are not extended) and Jun 4, 2025 (uninsured in 2034). Replace with cbo.gov copies if downloaded by hand. |
| `kff/` (12), `wakely/` (7), `acap_wakely/` (3), `hma/`, `oliver_wyman/` (3), `milliman/` (3) | KFF premium and enrollment pieces (2025-26), Wakely enrollment and risk-pool papers (2026), Wakely for ACAP (2025), HMA blog, Oliver Wyman perspectives, Milliman white papers. |
| `cms/`, `cms_oact/`, `hhs_aspe/` | CMS 2026 Open Enrollment Report (Mar 2026) and press release; CMS Office of the Actuary NHE projections 2025-2034 (Jun 2026); HHS-ASPE, ACA Exchange Enrollment in 2026 (Jun 2026). |
| `cbpp/`, `brookings/`, `crfb/`, `crs/`, `aei/`, `paragon/` | Secondary and advocacy sources (no own models): CBPP, Brookings Fiedler testimony, CRFB trackers, CRS R48290, AEI, Paragon. Kept for citation checks. |

Not obtained: CBO Feb 2026 *Federal Subsidies for Health Insurance* (51298); cbo.gov copies of the two letters above; RAND's own pages; Commonwealth Fund and Manatt papers; any federal cost estimate by Urban after 2022 (not published).

Note on git: `.gitignore` excludes `references/**/*.pdf`, so the PDFs in `external/other_models/` exist only on this machine; the saved HTML pages and `SHA256SUMS.txt` are committed. Re-download from the URLs in `../other_model_estimates.md` if needed.

`medicaid_chip_takeup_sources.md` (added 2026-11-28): sourced Medicaid/CHIP take-up figures found in this folder, with file and page (search for the pub-child fix).

## CMS Marketplace OEP public use files, PY2022-PY2026 (downloaded 2026-12-07, D34)

In `cms_oep_puf/<year>/`. Landing pages: `https://www.cms.gov/data-research/statistics-trends-reports/marketplace-products/<year>-marketplace-open-enrollment-period-public-use-files`. Each zip is also extracted to a sibling folder (CSV and XLSX). Not downloaded: ZIP-code-level files and the cumulative plan-design file (listed on the same pages). The 2025 and 2026 files are byte-identical (md5) to the copies in `data/raw/cms_oep_{2025,2026}_2026-11-25/`. Inventory: `docs/research/results/d34_working_notes/cms_puf_inventory.md`.

| File | URL | md5 |
|---|---|---|
| `cms_oep_puf/2022/2022-public-use-files-definitions.pdf` | https://www.cms.gov/files/document/2022-public-use-files-definitions.pdf | 159128ce89ecc0d04482afb702603c62 |
| `cms_oep_puf/2022/2022-public-use-files-faqs.pdf` | https://www.cms.gov/files/document/2022-public-use-files-faqs.pdf | 5629506111764fbe31586d700fde4e99 |
| `cms_oep_puf/2022/2022-oep-county-level-public-use-file.zip` | https://www.cms.gov/files/zip/2022-oep-county-level-public-use-file.zip | 138675a33bc41000e790914b8173e141 |
| `cms_oep_puf/2022/2022-oep-snapshot-public-use-file.zip` | https://www.cms.gov/files/zip/2022-oep-snapshot-public-use-file.zip | bbc6830689ade1a0da2ba9c6f0762481 |
| `cms_oep_puf/2022/2022-oep-state-level-public-use-file.zip` | https://www.cms.gov/files/zip/2022-oep-state-level-public-use-file.zip | b87176a02f8066f145c2196e4a960609 |
| `cms_oep_puf/2022/2022-oep-state-metal-level-and-enrollment-status-public-use-file.zip` | https://www.cms.gov/files/zip/2022-oep-state-metal-level-and-enrollment-status-public-use-file.zip | a6441e809eb1552f71e2152253f2cc54 |
| `cms_oep_puf/2023/2023-public-use-files-definitions.pdf` | https://www.cms.gov/files/document/2023-public-use-files-definitions.pdf | 9c223400e4e97708a3b9d444c81363a3 |
| `cms_oep_puf/2023/2023-public-use-files-faqs.pdf` | https://www.cms.gov/files/document/2023-public-use-files-faqs.pdf | d547ab9d369ba849ddda88f6f53dedfa |
| `cms_oep_puf/2023/2023-oep-county-level-public-use-file.zip` | https://www.cms.gov/files/zip/2023-oep-county-level-public-use-file.zip | 8def798dbc1e6cb15509dbc3b496d65a |
| `cms_oep_puf/2023/2023-oep-snapshot-public-use-file.zip` | https://www.cms.gov/files/zip/2023-oep-snapshot-public-use-file.zip | fca23ac458490d18bf306226233d8c37 |
| `cms_oep_puf/2023/2023-oep-state-level-public-use-file.zip` | https://www.cms.gov/files/zip/2023-oep-state-level-public-use-file.zip | 6141f1630aeff3a03ba7bbf8605a3584 |
| `cms_oep_puf/2023/2023-oep-state-metal-level-and-enrollment-status-public-use-file.zip` | https://www.cms.gov/files/zip/2023-oep-state-metal-level-and-enrollment-status-public-use-file.zip | fabaf801b948963b21c649febef484d2 |
| `cms_oep_puf/2024/2024-public-use-files-definitions.pdf` | https://www.cms.gov/files/document/2024-public-use-files-definitions.pdf | de3ea260e218a341969fae925e801da7 |
| `cms_oep_puf/2024/2024-public-use-files-faqs.pdf` | https://www.cms.gov/files/document/2024-public-use-files-faqs.pdf | 25467594aa353f1b7257b9561b9ba415 |
| `cms_oep_puf/2024/2024-oep-county-level-public-use-file.zip` | https://www.cms.gov/files/zip/2024-oep-county-level-public-use-file.zip | ffad32505791eaad73d7a7c6596c3e7f |
| `cms_oep_puf/2024/2024-oep-snapshot-public-use-file.zip` | https://www.cms.gov/files/zip/2024-oep-snapshot-public-use-file.zip | 6149367d63df4801c59d0aadd2d72a3a |
| `cms_oep_puf/2024/2024-oep-state-level-public-use-file.zip` | https://www.cms.gov/files/zip/2024-oep-state-level-public-use-file.zip | e13de767d2627e5d8dd0805e8096c7ba |
| `cms_oep_puf/2024/2024-oep-state-metal-level-and-enrollment-status-public-use-file.zip` | https://www.cms.gov/files/zip/2024-oep-state-metal-level-and-enrollment-status-public-use-file.zip | 48ff8c04aad6c72c8faa9ce57e200d10 |
| `cms_oep_puf/2025/2025-public-use-files-definitions.pdf` | https://www.cms.gov/files/document/2025-public-use-files-definitions.pdf | c9b79e5ed2dc6ee26ba5e3538c3b7f55 |
| `cms_oep_puf/2025/2025-public-use-files-faqs.pdf` | https://www.cms.gov/files/document/2025-public-use-files-faqs.pdf | 2bef22c1269ff45934f498c0ab5a4e5a |
| `cms_oep_puf/2025/2025-oep-county-level-public-use-file.zip` | https://www.cms.gov/files/zip/2025-oep-county-level-public-use-file.zip | 8cdd23762954e8a17828bbf42b6725a5 |
| `cms_oep_puf/2025/2025-oep-snapshot-public-use-file.zip` | https://www.cms.gov/files/zip/2025-oep-snapshot-public-use-file.zip | 0fcf591340a7b1b72db86d3804454524 |
| `cms_oep_puf/2025/2025-oep-state-level-public-use-file.zip` | https://www.cms.gov/files/zip/2025-oep-state-level-public-use-file.zip | c62b1da3f6bfd281a2fd21a325d2f5de |
| `cms_oep_puf/2025/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip` | https://www.cms.gov/files/zip/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip | b6143800ec65647aa87c2765089629e3 |
| `cms_oep_puf/2026/2026-public-use-files-definitions.pdf` | https://www.cms.gov/files/document/2026-public-use-files-definitions.pdf | c4b9201e062affeaf040e3148c418f80 |
| `cms_oep_puf/2026/2026-public-use-files-faqs.pdf` | https://www.cms.gov/files/document/2026-public-use-files-faqs.pdf | e933a6dff9fa2da81dc960f9b0bf6100 |
| `cms_oep_puf/2026/2026-oep-county-level-public-use-file.zip` | https://www.cms.gov/files/zip/2026-oep-county-level-public-use-file.zip | 015dc66586e87b8a00a8f0c8bbbd047b |
| `cms_oep_puf/2026/2026-oep-snapshot-public-use-file.zip` | https://www.cms.gov/files/zip/2026-oep-snapshot-public-use-file.zip | 477786e694b3b90adc2e22683247c772 |
| `cms_oep_puf/2026/2026-oep-state-level-public-use-file.zip` | https://www.cms.gov/files/zip/2026-oep-state-level-public-use-file.zip | e76d1d1febd9eebacf6e9259dc9296b7 |
| `cms_oep_puf/2026/2026-oep-state-metal-level-enrollment-status-public-use-file.zip` | https://www.cms.gov/files/zip/2026-oep-state-metal-level-enrollment-status-public-use-file.zip | 7c9ef28fd4a7c661d1416bef099c2902 |

## CMS effectuated enrollment reports, tables and issuer-level PUFs, PY2022-PY2024 (downloaded 2026-12-07, D34)

In `cms_effectuated/`. Index pages: https://www.cms.gov/marketplace/resources/data/archive, https://www.cms.gov/marketplace/resources/forms-reports-other, https://www.cms.gov/marketplace/resources/data/issuer-level-enrollment-data, https://data.cms.gov/data.json. Also includes the CMS OEP final reports for 2022-2024. The annual data.cms.gov CSV is byte-identical to `data/raw/cms_effectuated_enrollment_2026-11-25/`. Inventory: `docs/research/results/d34_working_notes/cms_effectuated_inventory.md`.

| File | URL | md5 |
|---|---|---|
| `cms_effectuated/early-2023-and-full-year-2022-effectuated-enrollment-report.pdf` | https://www.cms.gov/files/document/early-2023-and-full-year-2022-effectuated-enrollment-report.pdf | dacc1fa1bf8e55237dc93c973c72b5a3 |
| `cms_effectuated/early-2024-and-full-year-2023-effectuated-enrollment-report.pdf` | https://www.cms.gov/files/document/early-2024-and-full-year-2023-effectuated-enrollment-report.pdf | 4062f37464b3afc9c199229b79816153 |
| `cms_effectuated/effectuated-enrollment-early-snapshot-2025-and-full-year-2024-average.pdf` | https://www.cms.gov/files/document/effectuated-enrollment-early-snapshot-2025-and-full-year-2024-average.pdf | 6b380a0a74ebd2445ae413e59afb151f |
| `cms_effectuated/effectuated-enrollment-full-year-2016-2022.xlsx` | https://www.cms.gov/files/document/effectuated-enrollment-full-year-2016-2022.xlsx | 4fd698d4f83ff00ccc15243e179eeab3 |
| `cms_effectuated/effectuated-enrollment-full-year-2016-2023.xlsx` | https://www.cms.gov/files/document/effectuated-enrollment-full-year-2016-2023.xlsx | 690fda0fd38199d220ddd0cffd6b19ac |
| `cms_effectuated/full-year-effectuated-enrollment-tables.xlsx` | https://www.cms.gov/files/document/full-year-effectuated-enrollment-tables.xlsx | 209c4ed8430fa798924898ca7eb10f12 |
| `cms_effectuated/february-effectuated-enrollment-tables.xlsx` | https://www.cms.gov/files/document/february-effectuated-enrollment-tables.xlsx | 79e271ce258c8c37478e05a5bc92ba9b |
| `cms_effectuated/first-half-effectuated-enrollment-tables-2017-2024.xlsx` | https://www.cms.gov/files/document/first-half-effectuated-enrollment-tables-2017-2024.xlsx | bc5576c7ef3d57ffda37c4cdbcd1e205 |
| `cms_effectuated/first-half-effectuated-enrollment-tables.xlsx` | https://www.cms.gov/files/document/first-half-effectuated-enrollment-tables.xlsx | 9551cdd3f3e628c1d1138c993980fb6d |
| `cms_effectuated/first-five-months-effectuated-enrollment-tables.xlsx` | https://www.cms.gov/files/document/first-five-months-effectuated-enrollment-tables.xlsx | f55113a48930d540a686f721c83562c6 |
| `cms_effectuated/2021-2022-feb-effectuated-enrollment-tables.xlsx` | https://www.cms.gov/files/document/2021-2022-feb-effectuated-enrollment-tables.xlsx | e6b6a3f14e7def2ebc4a8eaeb6fe32e2 |
| `cms_effectuated/2021-2022-effectuated-enrollment-tables-first-six-months.xlsx` | https://www.cms.gov/files/document/2021-2022-effectuated-enrollment-tables-first-six-months.xlsx | ec6da2bc13fe9481e75871888adb4ecb |
| `cms_effectuated/health-insurance-exchanges-2022-open-enrollment-report-final.pdf` | https://www.cms.gov/files/document/health-insurance-exchanges-2022-open-enrollment-report-final.pdf | 4a1b3a31795c46a931a54c4af8b4f528 |
| `cms_effectuated/health-insurance-exchanges-2023-open-enrollment-report-final.pdf` | https://www.cms.gov/files/document/health-insurance-exchanges-2023-open-enrollment-report-final.pdf | 79e07a9c0096a5cc177af037754d8347 |
| `cms_effectuated/health-insurance-exchanges-2024-open-enrollment-report-final.pdf` | https://www.cms.gov/files/document/health-insurance-exchanges-2024-open-enrollment-report-final.pdf | 78a52a19676fe055e24445fc48fa3a51 |
| `cms_effectuated/issuer_level/2022-issuer-level-enrollment-puf.xlsx` | https://www.cms.gov/files/document/2022-issuer-level-enrollment-puf.xlsx | c40e5b7b1ee071e7c230e1d39489a5b9 |
| `cms_effectuated/issuer_level/2022-issuer-level-enrollment-puf-methodology.pdf` | https://www.cms.gov/files/document/2022-issuer-level-enrollment-puf-methodology.pdf | e3eb16fc74b897fe18ae050e451c7463 |
| `cms_effectuated/issuer_level/2023-issuer-level-enrollment-puf.xlsx` | https://www.cms.gov/files/document/2023-issuer-level-enrollment-puf.xlsx | 80f18c41a3eae145722a889b5b4d297f |
| `cms_effectuated/issuer_level/2023-issuer-level-enrollment-puf-methodology.pdf` | https://www.cms.gov/files/document/2023-issuer-level-enrollment-puf-methodology.pdf | 2ceed03dc64009aa6cb0f39888e8547a |
| `cms_effectuated/issuer_level/2024-issuer-level-enrollment-puf.xlsx` | https://www.cms.gov/files/document/2024-issuer-level-enrollment-puf.xlsx | 169f7b8dda5ffd291e89236d48e3a80c |
| `cms_effectuated/issuer_level/2024-issuer-level-enrollment-puf-methodology.pdf` | https://www.cms.gov/files/document/2024-issuer-level-enrollment-puf-methodology.pdf | 0bb7005126fceeaf49ed1bd9d5ecd527 |
| `cms_effectuated/issuer_level/2018-2024-sbe-issuer-level-enrollment-puf.xlsx` | https://www.cms.gov/files/document/2018-2024-sbe-issuer-level-enrollment-puf.xlsx | 8aa59f51bce678c38707e95bf7b6817b |
| `cms_effectuated/issuer_level/2018-2024-sbe-issuer-level-enrollment-puf-methodology.pdf` | https://www.cms.gov/files/document/2018-2024-sbe-issuer-level-enrollment-puf-methodology.pdf | 59eaf8ce311f9cfb24118269e5194500 |
| `cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv` | https://data.cms.gov/sites/default/files/2026-06/f4dc299e-e04d-49af-8224-35b47f309735/Health%20Insurance%20Exchanges%20Monthly%20Effectuated%20Enrollment%20Data_asof_20260505.csv | 17982a6291f24edc768beb93484360b3 |
| `cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_20260421.csv` | https://data.cms.gov/sites/default/files/2026-05/2836bf59-0829-49b6-8439-f4132a79c2ce/Health%20Insurance%20Exchanges%20Annual%20Effectuated%20Enrollment%20Data_asof_20260421.csv | 4a78cb4d15cf3dc6435104f9e494b1a1 |

## State-contrast inputs (2026-12-07, D34)

- **data.cms.gov monthly effectuated enrollment, latest edition.** The data.cms.gov catalog entry "Health Insurance Exchanges Monthly Effectuated Enrollment : 2026-02-01" (modified 2026-06-26) lists one CSV, https://data.cms.gov/sites/default/files/2026-06/f4dc299e-e04d-49af-8224-35b47f309735/Health%20Insurance%20Exchanges%20Monthly%20Effectuated%20Enrollment%20Data_asof_20260505.csv, and two API datasets (1829fdb3-a6f9-4036-856a-3af1f7828c8c, 90d41853-9bbc-449c-87c7-5dcb39789de1). Re-downloaded 2026-12-07: byte-identical to the file already filed (`cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv`, md5 17982a6291f24edc768beb93484360b3). Both API datasets return 6,588 rows that match the CSV exactly (sorted-row hash). No separate restated edition exists, so the 2026-06-26 edition and the 2026-05-05 edition are the same file.

| File | URL | md5 |
|---|---|---|
| `kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2026-12-07.html` | https://www.kff.org/affordable-care-act/state-indicator/average-marketplace-premiums-by-metal-tier/ (page as served 2026-12-07) | 2706fb7c05966cfb866554e87523f9c7 |
| `kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv` | extracted from the page's embedded `gdocsObject` (timeframes 2018-2027; monthly premiums for a 40-year-old, county values weighted by plan selections) | 7a63ab3ab06e6205e4e0f13d8e777e3a |
| `kff_marketplace_premiums/kff_notes.txt` | notes/sources table from the same object | 57f5d5de588960cfe0aa13c68c414f66 |

## Step 5 preregistration sources: Urban, RAND, MedPAC (downloaded 2026-12-12)

Owner-approved download of the Urban, RAND and MedPAC documents that the Step 5 preregistrations (`docs/research/preregistrations/{public_option_v02,medicare_buyin_v02,pl119_reversal,medikids_v02}_score_*.md`) cite as UNVERIFIED or reported only (memo `rebaselining/prompt_rebaselining.md` citations 17, 21, 22, 55, 57, 60, 64, 68). One folder per document under `external/`; text extracts (`pdftotext -layout`) in `text_extracts/`. Urban and MedPAC fetched with plain `curl -fL`; rand.org returned HTTP 403 to curl, so the two RAND PDFs are the raw server bytes saved by the WebFetch tool from the same rand.org URLs. All files checked with `file` as PDFs. Page numbers below are PDF pages (printed page in brackets where different). Filing these does not change any grade: under the preregistrations a dated addendum is still needed before a debate's first run.

| File | Source URL | Bytes | SHA-256 | What it supports |
|---|---|---|---|---|
| `external/urban_po_2022-05_introducing/2020-03_Urban_Introducing_public_option_or_capped_provider_payment_rates_private_markets.pdf` | https://www.urban.org/sites/default/files/2022-05/introducing-a-public-option-or-capped-provider-payment-rates-into-private-insurance-markets.pdf | 271,754 | see below | Blumberg, Holahan, McMorrow, Simpson, *Introducing a Public Option or Capped Provider Payment Rates into Private Insurance Markets* (25 pp.). **Dated March 2020**; the URL's 2022-05 is an upload path, not the publication date. Memo citation 22. Table 2 (p. 17), HIPSM 2020 equilibrium: reform 3 (nongroup, Medicare+25%/+10%) uninsured −155k, median benchmark nongroup premium −13%, deficit −$7.3B; reform 1 (nongroup, Medicare rates) −230k, −28%, −$15.1B; reform 5 (employer + nongroup, +25%/+10%) −1,597k, nongroup −14%, employer −24%, deficit −$27.6B (of which $17.5B is income tax revenue, p. 11). All match the preregistration. |
| `external/urban_po_2022-05_estimating/2020-03_Urban_Estimating_impact_public_option_or_capping_provider_payment_rates.pdf` | https://www.urban.org/sites/default/files/2022-05/estimating-the-impact-of-a-public-option-or-capping-provider-payment-rates.pdf | 812,933 | see below | Same authors, full research report (84 pp.), **March 2020**. Memo citation 17. Same reform results (Table 1, p. 11; detail pp. 35, 47). |
| `external/rand_rr3153/2020_RAND_RR3153_Public_options_individual_health_insurance.pdf` | https://www.rand.org/content/dam/rand/pubs/research_reports/RR3100/RR3153/RAND_RR3153.pdf | 3,267,726 | see below | Liu, Wilks, Nowak, Rao, Eibner, *Public Options for Individual Health Insurance* (RAND RR-3153, 2020, 52 pp.). Memo citation 21. Results are for **2022**, not 2020. On-Marketplace scenarios 2 and 4: −1.1M to −1.2M uninsured; scenario 3 marginal decrease; off-Marketplace scenario 1: −2.8M (pp. 10-11 [x-xi], p. 25). APTC savings $7B to $24B (p. 11 [xi], Fig. S.4). |
| `external/urban_mbi_103577/Urban_Rationalizing_Medicare_buy-in_builds_on_ACA.pdf` | https://www.urban.org/sites/default/files/publication/103577/rationalizing-a-medicare-buy-in-policy-that-builds-on-the-aca_1.pdf | 906,520 | see below | Garrett, *Rationalizing a Medicare Buy-In Policy for Adults Ages 50 to 64 That Builds on the ACA* (Urban, Feb 2021, 9 pp.). Memo citation 57. FFS-based plan, 85% AV, own risk pool (p. 4); 2.1M enroll, 1.9M from Marketplace/nongroup, 176k of 5.6M uninsured 50-64 buy in, 110k under 50 lose coverage, 67k net gain (p. 5); federal spending +$95M (p. 7). All match. |
| `external/rand_rr4246/RAND_RR4246_Medicare_buy-in.pdf` | https://www.rand.org/content/dam/rand/pubs/research_reports/RR4200/RR4246/RAND_RR4246.pdf | 2,126,340 | see below | Eibner, Vardavas, Nowak, Liu, Rao, *Medicare for 50-to-64-Year-Olds* (RAND RR-4246, 2019, 68 pp.). Memo citation 55. 80% AV, separate risk pool (pp. 8, 20); base 6.0M, range 2.8M to 7.0M (p. 8 [viii], p. 29); about 1M from uninsured (p. 42); bronze premium +9% (range 2-10%), under-50 enrollment −100k to −800k (p. 10); merged Medicare pool, Appendix D: premium $15,924, take-up 1.4M (pp. 60-61, Table D.1; p. 11). All match. |
| `external/medpac_mar26_ch12/2026-03_MedPAC_March_report_Ch12_Medicare_Advantage_status.pdf` | https://www.medpac.gov/wp-content/uploads/2026/03/Mar26_Ch12_MedPAC_Report_To_Congress_SEC.pdf | 2,052,005 | see below | MedPAC, March 2026 Report, Ch. 12, *The Medicare Advantage program: Status report* (130 pp.). Memo citation 64. Table 12-6 (p. 33 [373]): 2026 MA payments 114% of FFS; 99% before coding (+4) and favorable selection (+11). Text p. 34. The 114% is mostly coding and selection, not a higher cost of care for the same person; the 1.08-1.20 sensitivity range in the memo is not from this source. |
| `external/urban_obbba_medicaid_2026-03/2026-03_Urban_Projected_reductions_Medicaid_expansion_work_requirements_redeterminations.pdf` | https://www.urban.org/sites/default/files/2026-03/Projected%20Reductions%20in%20Medicaid%20Expansion%20Enrollment%20Under%20OBBBA%E2%80%99s%20Work%20Requirements%20and%20Six-Month%20Redeterminations_325.pdf | 1,350,733 | see below | Buettgens, Karpman, Haley, Carter, Kenney, *Projected Reductions in Medicaid Expansion Enrollment Under OBBBA's Work Requirements and Six-Month Redeterminations* (Urban, Mar 2026, 77 pp.). Memo citation 60. 2028 average monthly expansion enrollment: total −4.9M to −10.1M; redeterminations −2.0M to −3.1M; work requirements (incremental) −3.0M to −7.0M (pp. 5-7, 39). Enrollment losses, not uninsured. All match. |
| `external/urban_young_adults_2026-09/2026-09_Urban_Haley_etal_Up_to_2.3M_young_adults_lose_Medicaid_OBBBA.pdf` | https://www.urban.org/sites/default/files/2026-09/Up_to_2.3_Million_Young_Adults_Ages_19_to_24_Could_Lose_Medicaid_Under_OBBBA%E2%80%99s_Work_Requirements_and_More-Frequent_Redeterminations_910_0.pdf | 333,453 | see below | Haley, Karpman, Kenney, Buettgens, Carter (Urban, Sep 2026, 10 pp.). Memo citation 68. 4.9M ages 19-24 with expansion coverage in 2028 without OBBBA; −22% to −48% (−1.1M to −2.3M) under it (p. 3). The preregistration cites only "young-adult coverage profiles", no number. |

SHA-256 (full):

```
bcbb1ffd07b5281a10470ab8428210532b02c98cc5b7fe0efb180e1cb0927f76  urban_po_2022-05_introducing (271,754 bytes)
2f6cda35038768e26dc6c33197d0174415b0781b99646eb091c2b5d79fce24f3  urban_po_2022-05_estimating (812,933 bytes)
fb6f5205b83d6c5956f09bf0f06621d89c02ce5d0a42572fe0d6745ab6f0c3f7  rand_rr3153
4f804f9245ebc2b6fbd4410b02e0be6683ec24cccfaffd31c675597e47b67b7c  urban_mbi_103577
37567328e57ce7c63b243df24cc8995ac7575142ef743c39931b3e96924412d9  rand_rr4246
5adb5f909effa039702edbfa67f2a54c1c7bd71caaba3ae7f756ddeb155b34f6  medpac_mar26_ch12
2088b505a81a4aad0911ae37dbaaecd636a9479fedbdbabe8012a081aaf37ad4  urban_obbba_medicaid_2026-03
9eb5536ab265d124ce0e57b680f035f19eb9e0fb023710331d5683f62965e6ae  urban_young_adults_2026-09
```

Text extracts: `text_extracts/2020-03_Urban_introducing_public_option_or_capped_provider_payment_rates.txt`, `2020-03_Urban_estimating_impact_public_option_or_capping_provider_payment_rates.txt`, `2020_RAND_RR3153_public_options_individual_health_insurance.txt`, `Urban_103577_rationalizing_medicare_buy-in_builds_on_ACA.txt`, `RAND_RR4246_medicare_buy-in.txt`, `2026-03_MedPAC_March_report_Ch12_MA_status.txt`, `2026-03_Urban_projected_reductions_Medicaid_expansion_OBBBA.txt`, `2026-09_Urban_Haley_etal_young_adults_lose_Medicaid_OBBBA.txt`.
