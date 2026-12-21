# PROMPT v0.3.5 Codebase and Local-Data Inventory

**Prepared by:** `v035-coder` (strictly read-only audit; zero model code, configs, or results edited)  
**Date:** 2026-12-19  
**Locked baseline:** `choice_model/config/v03_literature.R` (Core v0.3, tag `v0.3.0`)

---

## 1. Local Files and Datasets on Disk (`data/`, `manual_downloads/`, `references/`, `targets/`)

### 1.1 Priority v0.3.5 Data Availability Check

| Dataset / Input | Status on Disk | Exact Path(s) and Key Contents | Practical Constraints / Gaps |
|---|---|---|---|
| **SIPP** (monthly hours/income) | **MISSING** | None in `data/`, `manual_downloads/` (empty directory), or `references/` | Must be downloaded externally before implementing monthly work-rule volatility in `17_switches.R`. |
| **MEPS-IC 2025** | **PRESENT** | Raw PDFs + extracted CSV: `data/raw/meps_ic_2025_2026-12-09/{ic25_ia_g.pdf, ic25_va_e.pdf, ic25_viia_e.pdf, offer_margins.csv, download_info.txt}`; staged EE+1 ratios: `choice_model/data/meps_ic_ee1_ratios.csv`; extractor: `choice_model/data_build/stage_meps_ic_2025.py` | `offer_margins.csv` currently extracts `I.A.1`, `I.A.2` (establishment offer %, US: `all 49.2, lt10 23.8, 10-24 53.4, 25-99 75.9, 100-999 94.2, 1000+ 96.6`), `I.B.1`, `V.A.2`, `VII.A.2`. **Verified inside `ic25_ia_g.pdf` (not yet extracted):** Table `I.B.2` (employees in offering establishments: US `84.2%`, `<10 30.9%`, `10-24 55.0%`, `25-99 79.3%`, `100-999 96.4%`, `1000+ 96.3%`) and Table `I.B.2.a` (eligible share at offering establishments: US `79.6%`, `1000+ 80.9%`). |
| **Census BDS** (firm deaths / firm age) | **MISSING (raw)** | Hardcoded values only in `choice_model/R/00_params.R:224-225` and documented in `docs/offer_temp_mult_derivation.md` | No raw BDS CSV, JSON, or API pull script exists on disk (`docs/first_audit.md:122`). Needed if archiving firm death rates or pulling `<2 yr` firm-age shares. |
| **Census SUSB 2022** | **PRESENT** | `data/raw/susb_2022_2026-12-09/{enterprise_sizes.txt, download_info.txt}` | Full US national + state x NAICS x `ENTRSIZE` (`<5` through `5,000+`, including `500-749`, `750-999`, `1,000-1,499`, ..., `5,000+`). Total US employment `135,748,407`. |
| **CMS OEP 2025-26 age bands** | **PRESENT** | `data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv` (plus County, Snapshot, State-Metal); `data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP State-Level Public Use File.csv` (plus 2014-2026 Plan Design, County, Snapshot, State-Metal, 2026 OEP Report PDF). Historical 2022-2024 OEP PUFs in `references/cms_oep_puf/` and effectuated tables in `references/cms_effectuated/`. | Both 2025 and 2026 State-Level CSVs include exact age columns `Age_0_17`, `Age_18_25`, `Age_26_34`, `Age_35_44`, `Age_45_54`, `Age_55_64`, `Age_GE65`, `FPL_*`, `Auto_Renrl`, `Actv_Renrl`, `Actv_Renrl_Sw`, `Actv_Renrl_Nsw`. `Total,All` selections: `24,319,713` (2025) vs. `23,130,860` (2026). |
| **PY2026 plan counts** | **PRESENT (HC.gov only)** | Raw PUFs: `data/raw/cms_exchange_puf_py2026_2026-11-25/unzipped/{plan-attributes-puf.csv, rate-puf.csv}` (plus PY2017/2020/2023/2025 zips). Staged: `choice_model/data/exchange_py2026_rating_areas.csv` (349 rating areas), `exchange_py2026_state_tiers.csv` (51 rows), `exchange_py2026_designs.csv` (`n_plans`: B `1,300`, S `1,453`, G `1,172`). | `exchange_py2026_rating_areas.csv` already carries `n_B`, `n_S`, `n_G` for 349 rating areas across **30 HC.gov states**. **21 SBE states** are absent from Exchange PUF and currently use HC.gov averages in `exchange_py2026_state_tiers.csv`. |
| **ACS >400% age share** | **PRESENT** | Raw PUMS: `data/raw/acs_pums_{2019,2022,2023,2024}_2026-12-07/{csv_pus.zip, PUMS_Data_Dictionary_*.csv}`. Prior v0.2 outputs: `choice_model/output/acs_age_test_v02/portcheck/{acs_endpoints.csv, acs_cells.csv, acs_a2_decomp.csv, acs_sensitivity.csv}`. | Ready for v0.3.5 evaluation without new downloads (`acs_endpoints.csv` already has A1 2023+2024 `400` cutoff `0.3531` SE `0.0019` and A2 2023+2019 `0.4127` SE `0.0788`). |
| **Other `data/raw/` & `targets/`** | **PRESENT** | `data/raw/census_asec/asec{2017,2020,2023,2024,2025,2026}_*/`; `data/raw/meps/h{181,243,251,256}_2026-11-24/`; `data/raw/scf_2022_2026-11-26/rscfp2022.dta`; `data/raw/bls_cpiu_2026-11-26/cuur0000sa0_2021_2026.csv`; `data/raw/cms_urr_puf_2026-11-25/`; `data/raw/cms_medicaid_renewals_2026-12-10/`; `data/raw/cms_rating_areas_2026-12-09/`; `data/raw/cms_section1332_reinsurance_2026-12-09/`; `data/raw/nhe/`; `targets/{build_coverage_targets.R, coverage_targets_long.csv, cbo_spending_figures_8_9_extracted.csv, checks.csv, README.md}`; `manual_downloads/` is **empty**. | `choice_model/data/` also holds `bhp_enrollment_2026.csv`, `kff_ehbs_2025_esi_contrib.csv`, `meps_2023_2024_medicaid_oop_share.csv`, `meps_55_64_service_shares.csv`, `pl119_71301_cell_shares.csv`, `provider_price_ratios.csv`, `section1332_reinsurance_2026.csv`, `state_fmap_2026.csv`. |

### 1.2 Audit of Papers and Sources Cited in `esi_research.html` Against `references/`

- **ON DISK in `references/` (verified):**
  - Tebaldi (2025 RESTUD) + Online Appendix (`references/external/tebaldi_2025_restud/`)
  - Saltzman (2018 Wharton WP; JHE 2019 published PDF still pending) (`references/external/saltzman_2019_jhe/Saltzman_2018_WP_ACA_Demand.pdf`)
  - Finkelstein, Hendren & Shepard (2019 AER) (`references/external/2019_Finkelstein_Hendren_Shepard_AER_subsidizing_insurance_Massachusetts.pdf`)
  - Finkelstein, Hendren & Luttmer (2015 NBER w21308; 2018 JPE resubmission) (`references/external/`)
  - Hanson et al. (2023 Health Affairs + HISIM2 methodology appendix) (`references/external/health_affairs_2023/`)
  - KFF EHBS 2025 and 2026 (`references/external/kff_ehbs_2025/`, `kff_ehbs_2026/KFF_EHBS_2026_Annual_Survey.pdf`); KFF Marketplace briefs (`references/external/other_models/kff/`, `references/kff_marketplace_premiums/`)
  - CBO HISIM 19224 (`references/text_extracts/2007-10_19224_HISIM_original_technical_description.txt`), HISIM2 SAS segments (`references/code_releases/extracted/2020-05/code_segments/{sim_employer_offers.sas, calc_employer_wtp_taxbenefit.sas}`), synthetic firms WP 57431 & deck 56303 (`references/model_docs/`), CBO 60437 / 61837 / 62539 / S.3385 / H.R. 1834 (`references/cost_estimates/`, `references/baselines/`)
  - Urban HIPSM 2020 & 2022 methodology (`references/external/urban_hipsm/`), Urban public option & MBI & 31 ePTC/OBBBA files (`references/external/other_models/urban/`, `urban_po_2022-05_*`)
  - RAND COMPARE (`references/external/rand_compare/`), RR-3153 (`rand_rr3153/`), RR-4246 (`rand_rr4246/`)
  - Wakely 2025-26 briefs (`references/external/other_models/wakely/`), ASPE 2026 (`hhs_aspe/`), Paragon (`paragon/`), Wen & Koppelman (2000), Train (2009)
- **MISSING from `references/` (cited in `esi_research.html`, NOT filed locally; numbers cannot be verified locally):**
  - **Employer-offer & switching-cost literature:** Abraham, Feldman & Graven (2014, CES-WP-14-01); Gruber & Lettau (2004); Hadley & Reschovsky (2002); Blumberg, Nichols & Banthin (2001); Craig (2021 JMP); Handel (2013 AER); Cebul et al. (2011 AER); Polyakova (2016); McCue & Zawacki (2006); Zawacki, Vistnes & Buchmueller (2018); Blavin et al. (2015); Abraham, Royalty & Drake (2016); Vistnes et al. (2017); Sommers, Shepard & Hempstead (2018); Gangopadhyaya & Garrett (2020); McMorrow, Blumberg & Holahan (2020); Lennon (2021); Semprini (2023); Kolstad & Kowalski (2016); Arnold & Whaley (2020/2023); Yale Tobin WP (2024); Meiselbach & Abraham (2023); Census CES-WP-26-64 (2026); Poterba & Summers (1995).
  - **Exchange frictions / silver loading / work rules / statutory docs:** Drake et al. (NBER w35955); Drake & Anderson (2020); Drake, Cai, Anderson & Sacks (2022); McIntyre, Shepard & Wagner (2021); Shampanier, Mazar & Ariely (2007); Brot-Goldberg et al. (2021); Sommers et al. (2019 NEJM); Hanson et al. (2024); IRS Rev. Proc. 2025-26 and 2026-22; DOL EBSA (2026).

---

## 2. Verified Columns and Summary Counts in Base `.rds` Files

All counts below were computed via thread-pinned R (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, `data.table::setDTthreads(1)`).

### 2.1 Dimensions and Weights

- **`data/processed/base_file/asec2026_persons_v6_areas.rds`**: `134,729` rows x `265` columns (`108,527` rows under 65).
  - Weight columns: `wgt` (identical to `wgt_cbo_civ` for matched workers; max abs diff `0`), `wgt_cbo_civ` (`340.71M` total, `275.53M` under 65), `wgt_census` = `MARSUPWT / 100` (`338.55M` total, `273.35M` under 65).
- **`data/processed/base_file/synthetic_firms_M_v6.rds`**: list with `$workers` (`52,974` rows x `23` cols; ages `19-64`, `0%` aged 65+; total weight `140.0414M`), `$M` (`52,974 x 52,974` `dgCMatrix`, `2,407,857` nonzeros), `$version = 1L`, `$size_target = c(lt25 = 0.1839, s25_99 = 0.1371, s100_999 = 0.2000, s1000p = 0.4790)`.
  - `$workers` columns: `pid, age, earnings, wgt, NOEMP, industry, GESTFIPS, private, fpl, hourly, offer, marital, expansion, size_id, size, percentile, wtp_weight, type, group, backup, low_share, meps_size, P0`.

### 2.2 `firm_size` (`size`, `meps_size`), `P0`, `offer`, and `private` in `synthetic_firms_M_v6.rds`

| `private` | `size` | Unweighted `n` | Workers (M) | Obs. `offer` (M) | `sum(w*P0)` (M) | Obs. Offer Rate | Mean `P0` (All) | Mean `P0` (Holders*) | `P0` Min / Max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `TRUE` | `lt25` | 8,304 | 21.745 | 9.528 | 7.720 | 43.82% | 0.3550 | 0.4381 (0.4409†) | 0.0828 / 0.7997 |
| `TRUE` | `s25_99` | 6,136 | 16.216 | 9.808 | 13.166 | 60.49% | 0.8119 | 0.8411 (0.8451†) | 0.3945 / 0.9174 |
| `TRUE` | `s100_999` | 8,979 | 23.655 | 18.580 | 22.594 | 78.54% | 0.9551 | 0.9568 (0.9569†) | 0.8828 / 0.9800 |
| `TRUE` | `s1000p` | 20,627 | 56.656 | 46.611 | 54.667 | 82.27% | 0.9649 | 0.9656 (0.9657†) | 0.9316 / 0.9800 |
| **`TRUE` Total** | **All private** | **44,046** | **118.271** | **84.527** | **98.147** | **71.47%** | **0.8298** | **n/a** | **0.0828 / 0.9800** |
| `FALSE` | `lt25` | 399 | 0.930 | 0.689 | 0.689 | 74.12% | 0.7412 | 0.7412 | 0.7412 / 0.7412 |
| `FALSE` | `s25_99` | 329 | 0.823 | 0.647 | 0.647 | 78.67% | 0.7867 | 0.7867 | 0.7867 / 0.7867 |
| `FALSE` | `s100_999` | 1,327 | 3.171 | 2.761 | 2.761 | 87.04% | 0.8704 | 0.8704 | 0.8704 / 0.8704 |
| `FALSE` | `s1000p` | 6,873 | 16.846 | 14.270 | 14.270 | 84.71% | 0.8471 | 0.8471 | 0.8471 / 0.8471 |
| **`FALSE` Total** | **All public** | **8,928** | **21.770** | **18.368** | **18.368** | **84.37%** | **0.8437** | **n/a** | **0.7412 / 0.8704** |
| **Grand Total** | **All** | **52,974** | **140.041** | **102.895** | **116.514** | **73.47%** | **0.8320** | **n/a** | **0.0828 / 0.9800** |

*Notes:* Sub-bins of `lt25` private via `meps_size`: `lt10` has `14.370M` workers, `5.311M` obs offers (`36.96%`), `3.365M` `sum(w*P0)` (mean `P0 = 0.2342`); `s10_24` has `7.375M` workers, `4.217M` obs offers (`57.18%`), `4.355M` `sum(w*P0)` (mean `P0 = 0.5906`).  
`*` Holders = under-65 `cov_esi_own == 1 | ESICOULD == 1 | PECOULD == 1` matched to `sf$workers`. `†` Exact `eo_holders()` modeled-universe mean `P0` from `results/validation_v2/v03_fit/afg_holders_diag.csv` (matched private holders = `77.471M`: `lt25 8.631M`, `s25_99 8.914M`, `s100_999 17.008M`, `s1000p 42.917M`).  
**Why `sum(w*P0) = 98.15M` exceeds `sum(w*offer) = 84.53M`:** `build_synthetic_firms.R` assigns `P0` from MEPS-IC `I.A.2` (establishment offer rate; `I.B.2` employees in offering establishments = `84.2%`), whereas CPS `offer` (`NOW_OWNGRP == 1 | ESICOULD == 1`) measures *personally eligible* workers (`I.B.2 x I.B.2.a` = `84.2% x 79.6% = 67.0%` across all earners, `71.5%` for `earnings >= $5,000`). Furthermore, `P0` is hard-clamped to `[0.02, 0.98]` at `build_synthetic_firms.R:124`.

### 2.3 `PEIO1COW`, `LJCW`, `PEMLR`, and Unmatched Offer Holders (Under-65 Universe)

- **Column presence in `asec2026_persons_v6_areas.rds`:**
  - `PEIO1COW`, `A_CLSWKR`, `PEMLR`: **PRESENT**.
  - `LJCW`: **ABSENT** from `asec2026_persons_v6_areas.rds` (present in raw `data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv` and merged on the fly by `build_synthetic_firms.R:14-16`). Raw `LJCW` under-65 weighted totals: `0` NIU `112.95M`, `1` Private `126.24M`, `2` Fed `4.83M`, `3` State `7.88M`, `4` Local `9.83M`, `5` Self-emp inc `5.63M`, `6` Self-emp uninc `8.03M`, `7` Without pay `0.15M`.
- **Under-65 `PEIO1COW` vs. `sf$workers` and offer-holder proxy (`cov_esi_own == 1 | ESICOULD == 1 | PECOULD == 1`, total `112.60M`, of which `9.20M` unmatched; in modeled `eo_holders()` `101.98M` total, `7.70M` unmatched):**
  - `PEIO1COW == 0` (NIU): `114.71M` total, `5.17M` in `sf`, `3.41M` unmatched offer-proxy (`PEMLR == 5` retired `1.45M`; `PEMLR == 7` NILF-other `1.34M`; `PEMLR == 6` disabled `0.60M`).
  - `PEIO1COW %in% 1:3` (Fed/State/Local gov): `21.23M` total, `20.08M` in `sf`, `0.43M` unmatched (`0.29M` in `eo_holders()`, frozen by `offer_public_freeze = TRUE`).
  - `PEIO1COW %in% 4:5` (Private for-profit/nonprofit): `124.99M` total, `113.11M` in `sf`, `3.27M` unmatched (`1.87M` in `eo_holders()`).
  - `PEIO1COW %in% 6:8` (Self-emp inc `5.96M`, uninc `8.55M`, unpaid `0.09M`): `1.68M` in `sf`, `2.09M` unmatched (`0.97M` `COW=6, MLR=1` mean `WSAL=$180k`; `0.95M` `COW=7, MLR=1` mean `WSAL=$4.7k`).
- **Modeled `eo_holders()` 4-way split on permanent ePTC (`results/validation_v2/v03_fit/offers_lost_4way_split.csv`, `unmatched_other_holders_profile.csv`):**
  - Matched private: `77.47M` holders, `1.698M` lost (`74.9%`, `mean d = 0.0219`, `mean P0 = 0.8914`).
  - Matched public (frozen): `16.80M` holders, `0` lost.
  - Unmatched private (`COW 4/5`): `1.87M` holders, `0.066M` lost (`2.9%`, `mean d = 0.0356`, `mean P0 = 0.5809`).
  - Unmatched public (`COW 1:3`, frozen): `0.29M` holders, `0` lost.
  - Unmatched other (`COW 0/6-8`): `5.55M` holders, `0.502M` lost (`22.2%`, `mean d = 0.0905`, `mean P0 = 0.6081`), including `COW=0, PEMLR=5` (`1.36M` holders, `0.144M` lost) + `COW=0, PEMLR=7` (`1.36M` holders, `0.069M` lost) = **`2.72M` retired/NILF holders losing `0.212M` offers**.

### 2.4 Union, Hours, and FTE Variables

- **Union variables (`A_UNMEM`, `A_UNCOV`):** **ABSENT** from `asec2026_persons_v6_areas.rds`. Present in raw `pppub26.csv`, **BUT only populated for the CPS Outgoing Rotation Group (~1/4 earner-study subsample)**: among `108,527` under-65 rows (`275.53M`), `A_UNMEM` has `99,762` NIU (`0`), `878` Yes (`1`, `2.35M`), `7,887` No (`2`, `21.29M`); `A_UNCOV` has `100,640` NIU (`0`), `99` Yes (`1`, `0.23M`), `7,788` No (`2`, `21.05M`). Union membership is missing for ~83% of synthetic-firm workers.
- **Hours / weeks / FTE variables in `asec2026_persons_v6_areas.rds`:** `WKSWORK`, `HRSWK`, `A_HRS1`, `A_USLHRS`, `A_FTPT` (**caution:** `A_FTPT` is school-enrollment FT/PT, `0` NIU `246.72M`, `1` FT `25.07M`, `2` PT `3.74M`, NOT job FT/PT; `PRWKSTAT` and `A_WKSTAT` are only in raw `pppub26.csv`).
- **Private `sf$workers` ACA 30-hr FTE proxy shares (`HRSWK >= 30` / `A_USLHRS >= 30` with `-4` fallback to `HRSWK >= 30` / `WKSWORK >= 50 & HRSWK >= 30`):**
  - `lt25`: `86.4%` / `79.2%` / `74.0%`
  - `s25_99`: `90.1%` / `82.9%` / `78.1%`
  - `s100_999`: `93.9%` / `88.0%` / `83.4%`
  - `s1000p`: `91.8%` / `86.6%` / `81.9%`
  - Overall `sf$workers`: `WKSWORK == 0` is `0%`, `WKSWORK >= 50` is `86.2%`, `HRSWK >= 30` is `91.8%`, `A_USLHRS == -4` (hours vary) is `3.6%`.

### 2.5 Dual Coverage Counts in `asec2026_persons_v6_areas.rds` (Under-65, `wgt_cbo_civ`)

| Subgroup | Total Pop (M) | Raw Reported ESI+MCD (M) | Adjusted ESI+MCD (M) | Reported Part of Adj. Dual (M) | Imputed Part (`medicaid_imputed == 1`) (M) | Total `medicaid_imputed` (M) | `esi_replaced` (M) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Children (`A_AGE <= 18`)** | 76.722 | 1.485 | **6.304** | 1.485 | **4.819** | 12.410 | 3.726 |
| **Adults (`19-64`)** | 198.805 | 1.999 | **7.385** | 1.999 | **5.386** | 8.811 | 0.650 |
| **All Under-65** | 275.528 | 3.484 | **13.689** | 3.484 | **10.205** | 21.221 | 4.376 |

Other under-65 adjusted dual overlaps: ESI+Medicare `0.617M`, Medicaid+Medicare `2.349M`, MKT+Medicaid `0.733M`, ESI+MKT `0.832M`, any 2+ adjusted sources `20.288M`.

---

## 3. Exact Code Hooks and Line Numbers (13 Core Files)

1. **`choice_model/R/11_employer_offers.R` (689 lines):**
   - `eo_singles_no_offer()` (`L51-59`) and `eo_family_variant()` (`L61-78`): build no-offer states, apply wage pass-through (`cm_esi_pt_apply_*`), recompute PTC eligibility, restamp `beta_hiu`.
   - `eo_composite_registry` / `eo_register_composite()` / `eo_composite_for()` (`L108-132`): dispatch registry for `po` and `mbk` composites.
   - `eo_s_eval()` (`L135-149`), `eo_f_eval()` (`L151-171`), `eo_log_value()` (`L187-230`), `eo_log_cv()` (`L232-279`), `eo_wtp()` (`L282-301`): exact 2021 log-utility compensating variation solver.
   - `eo_holders()` (`L314-345`): builds `h` from `S$d[elig_esi]` and `F$fam$hiu[offer1/offer2]`; attaches `PEIO1COW` (`L329`), computes CPS wage-cell `P0` clamped to `[0.02, 0.98]` (`L343`). Note `PEMLR` is NOT currently attached to `h` or `nh`.
   - `eo_firm_matrix()` (`L349-356`): `hisim2` vs. `equal` coworker weights.
   - `eo_public_mask()` (`L360-369`): masks matched `private == FALSE` and unmatched `PEIO1COW %in% 1:3`. Hook for freezing retired/NILF (`PEMLR %in% c(5L, 7L)` or `COW == 0`) or excluding non-private holders.
   - `eo_firm_changes()` (`L373-387`): multiplies `M %*% signal`, adds self weight `1` vs. `n = c(8, 24, 48, 72)` coworkers; **unmatched workers (`is.na(idx)`) keep their own unaveraged `dW` (`L384-385`)**.
   - `eo_kappa()` (`L389-394`), `eo_worker_kappa()` (`L396-399`), `eo_firm_rates()` (`L401-408`): assigns `firm_size` (defaulting missing/unmatched `NOEMP` to `"lt25"` at `L404`) and overwrites `P0` for matched workers (`L406`).
   - `eo_drop_probs()` (`L411-435`): static logit drop `P1 = plogis(qlogis(P0) + kappa * dWbar)` (`L415`), `d = pmax(0, 1 - P1/P0)` (`L416`), public freeze (`L417-421`). **Primary hook for IRC §4980H mandate term, switching hurdle, or Calvo hazard.**
   - `eo_scenario()` (`L494-573`): multi-pass offer + premium loop; two-way gain probability `g = pmin(1, offer_gain_scale * pmax(0, (P1 - P0)/(1 - P0)))` (`L542`) and gain public freeze (`L543-547`).
   - `eo_gain_targets()` (`L580-584`) and `eo_gain_universe()` (`L591-647`): non-holder gainer universe (attaches `PEIO1COW` at `L640`, not `PEMLR`).

2. **`choice_model/R/15_transition.R` (145 lines):**
   - `trans_policies()` (`L57-64`), `trans_path()` (`L68-86`), `trans_fy()` (`L88`): reduced-form partial-adjustment filter for `b(t)` and `X(t)`.
   - `transition_apply()` (`L91-96`): returns static path when `prm$transition = FALSE`; stops if `trans_lambda_cov` or `trans_lambda_prem` is `NA` (set `NA` in v0.2.5 because former `0.70` was CBO-fitted). **Hook for sourced Year-1 auto-renewal inertia.**
   - `po_ramp_weight()` (`L115`), `po_ramp_years()` (`L118-122`), `po_ramp_apply()` (`L126-144`): Public Option 3-year linear ramp (`po_inertia_y1 = 1` default OFF).

3. **`choice_model/R/17_switches.R` (191 lines):**
   - `p3_expansion_adult()` (`L22`), `p3_applicable_adult()` (`L26`), `p3_held_dual()` (`L52`): adult eligibility/dual helpers.
   - `p3_switch_a()` (`L59-97`): ACA expansion repeal modifier.
   - `p3_switch_b()` (`L113-172`): P.L. 119-21 sec. 71119 work-requirement modifier. Annual-CPS activity screen at `L118-134` (`A_USLHRS * 52/12`, `-4` fallback to `A_HRS1 * 52/12` or `HRSWK * WKSWORK / 12`, `PEARNVAL / 12 >= 80 * 7.25`), observable exemptions (`L136-137`), procedural loser draw (`L142-148`), flag mutation (`L151-155`: sets `medicaid_chip_elig_rules/hisim = FALSE`, `ptc_barred = TRUE`). **Hook for SIPP monthly hours/income transition imputation.**

4. **`choice_model/R/18_esi_contrib.R` (242 lines):**
   - `cm_esi_kff_class()` (`L59-62`): maps CPS `NOEMP` (`lt100` -> Small, `100_999`/`1000p` -> Large).
   - `cm_esi_bin_quantile()` (`L75-87`) & `cm_esi_contrib()` (`L91-118`): KFF EHBS 2025 Fig. 6.7/6.13/6.14 draws scaled by `esi_prem_growth_2026` and optional split `esi_contrib_growth_2026` (`L111-116`).
   - `cm_esi_attach_singles()` (`L122-128`), `cm_esi_attach_hiu()` (`L131-145`), `cm_esi_ee_fam()` (`L149-153`).
   - `cm_esi_pt_wage()` (`L173-183`): fixed-total-comp wage pass-through `er / (1 + fica)`, **with OASDI wage-cap branch (`prm$esi_passthrough_oasdi_cap = TRUE` in Core v0.3)** dropping employer rate to `1.45%` above `LEDGER_OASDI_CAP_2026 = 184500`.
   - `cm_esi_pt_singles_w()` (`L194-199`), `cm_esi_pt_apply_singles()` (`L202-208`), `cm_esi_pt_hiu_w()` (`L218-231`), `cm_esi_pt_apply_hiu()` (`L234-242`).

5. **`choice_model/R/18_ledger.R` (746 lines):**
   - Constants (`L39-65`): `LEDGER_A1`, `LEDGER_KFF` (2025 KFF EHBS `$9,325/$26,993`, `$1,440/$6,850`), `LEDGER_FICA_RATE = 0.0765`, `LEDGER_OASDI_RATE = 0.062`, `LEDGER_HI_RATE = 0.0145`, `LEDGER_OASDI_CAP_2026 = 184500`.
   - `ledger_ptc_split()` (`L126-142`), `ledger_medicaid()` (`L226-256`).
   - `ledger_tax_rate()` (`L280`): uncapped `(mtr + 0.0765) / 1.0765` (used when `prm$ledger_esi_budget_split = FALSE`, which is **Core v0.3's setting**).
   - `ledger_tax_rate_split()` (`L285-296`): **already implements the OASDI wage-base cap (`LEDGER_OASDI_CAP_2026`) on both employee and employer OASDI** when `prm$ledger_esi_budget_split = TRUE`.
   - `ledger_esi_state()` (`L310-377`), `ledger_esi_change()` (`L379-385`), `ledger_fmap100()` (`L444-514`), `ledger_bhp_1332()` (`L519-559`), `ledger_compute()` (`L561-656`), `ledger_path_lines()` (`L729-746`).

6. **`choice_model/R/20_kids_switch.R` (217 lines):**
   - `p5_kids_all()` (`L45-124`): child Medicaid/CHIP eligibility expansion modifier.
   - `p5_medikids()` (`L142-217`): S. 5037 MediKids wrapper; sets `mk_new`, `mk_fmap100_{hisim,rules,p3,chip}`, `ptc_mk_keep = new & credit == "enrolled_only"` (`L168`), `mk_oop_1925`. Note `L138-139`: `ptc_mk_keep` is read by singles only; on family HIUs it only validates `mk_family_alt`.

7. **`choice_model/R/21_kids_family_alt.R` (304 lines):**
   - `FM_ALTS_K <- c("mB", "mS", "mG", "oB", "oS", "oG")` (`L21`): composites cover **nongroup alternatives only, NOT `ECD1/ECD2`**.
   - `p5_build_fam_k()` (`L26-54`): explicitly refuses `credit = "bar"` (`L33-34`); builds `fam_k` reverting newly eligible children to base flags.
   - `p5_k_avail()` (`L60-66`), `p5_k_compose()` (`L73-102`), `p5_k_finish()` (`L105-112`), `p5_k_f_eval()` (`L167-186`), `p5_k_log_state()` (`L188-199`), `p5_k_log_value()` (`L203-242`), `p5_k_eval_mix()` (`L244-276`), `p5_k_gain_universe()` (`L281-289`), `eo_register_composite("mbk", ...)` (`L297-304`).

8. **`choice_model/R/02_nested_logit.R` (55 lines):**
   - `logsumexp_rows()` (`L16-22`), `nl_probs()` (`L24-52`), `cm_bsub()` (`L55`). **Hook for plan-count log-count term (`+ mu_MKT * log(n_tier)`) or alternative-specific nesting inside `nl_probs` (and mirror in `06_gnl.R:17-49` and `11_employer_offers.R:21-48`).**

9. **`choice_model/R/04_utility.R` (301 lines):**
   - `log_eu()` (`L25-27`), `cm_choice_beta()` (`L30`).
   - `cm_beta_fpl_on()` / `cm_beta_fpl_mult()` (`L40-46`), `cm_beta_age()` (`L47-55`), `cm_beta_single()` (`L56-61`), `fm_beta_hiu()` (`L80-112`): heterogeneous `beta(age, fpl)` clamped to `[beta_fpl_lo, beta_fpl_hi]`.
   - `log_choice_utility()` (`L114-124`), `cm_premiums()` (`L130-154`), `cm_oop_moments()` (`L157-180`).
   - `uninsured_cost()` (`L210-226`): computes `kap = pmin(1, (k0 + k1 * fpl/100)/spend_scale)` (`L218`), `cap` (`L219-220`), `debt` (`L223`), `cost = paid + theta * debt` (`L225`). **Hook for piecewise high-income `k(fpl)`.**
   - `cm_base_utility()` (`L228-247`), `cm_log_costs()` (`L252-261`), `cm_log_utility()` (`L263-266`): **Hook for `$0`-premium bonus (`C == 0`) or plan-count adjustment.**
   - `cm_availability()` (`L271-301`): `budget_frac` hard cliff at `L277-280` (`prem$C >= prm$budget_frac * d$income & prem$C > 0`), observed forcing (`L286-294`), `off_dominance` (`L298`).

10. **`choice_model/R/08_family_utility.R` (392 lines):**
    - `fm_alts` (26 alts, `L39-40`), `fm_member_cover()` (`L45-59`: `ECD1/ECD2` sets `kid_pub = pub & A_AGE < 19` to `"D"`), `fm_member_type()` (`L62-66`: `"D"` counts as `"ESI"`).
    - `fm_oop_moments()` (`L71-99`): `"M"` and `"D"` both pay `mcd_oop_share * Sp` (`L82`); HIU uninsured OOP pooled at HIU level when `2021` + `un_wealth` (`L85-89`).
    - `fm_premiums()` (`L123-201`): `ECD1/ECD2` cost equals `EF1/EF2` (`cf(hu$n_mod, k) * (1 - mtr_k)`, `$0` incremental premium over `EF` at `L164-166`); `SMk{B,S,G}` cost is `sk + net_k[, t]` (`L185`).
    - `fm_log_scale()` (`L257`: `sqrt(hiu_size)`), `fm_log_utility()` (`L259-263`): **monotone log utility does not scale with `n_h`, while `sqrt(hiu_size)` cancels outside the `$1,000` floor**.
    - `fm_availability()` (`L265-289`): `budget_frac` hard screen at `L275`.
    - `fm_pub_dominance()` (`L306-318`), `fm_type_counts()` (`L324-341`), `fm_dual_weights()` (`L350-354`), `fm_alpha()` (`L364-386`).

11. **`choice_model/R/09_family_calibrate.R` (427 lines):**
    - `fm_observed_alt()` (`L41-77`): tie-breaks `EF` vs. `ECD` using `obs_dual` (`L62-68`).
    - `fm_obs_dual()` (`L81`): `(cov_esi_adj == 1 & cov_medicaid_adj == 1 & A_AGE < 19)` (includes both reported and imputed duals).
    - `fm_apply_shifters()` (`L165-184`): adds `tcN[[t]] * delta[[t]]` (linear in `N_t`), `dual$ND * dual$g` (linear in `N_D`, `L175`), and `tau * N_MKT` under `tau_scale = "member"` (`L181`). **Hook for family-size shifter normalization.**
    - `calibrate_member_shifters()` (`L213-427`): `fam_ecd_shifter` (`L252-281`) vs. **already-implemented `ecd_cal_mode = "target"` (`ecd_target_dual_m = 1.51`) and `"penalty"` (`L282-298`)**; mutually exclusive guard at `L249`.

12. **`choice_model/data_build/build_synthetic_firms.R` (135 lines):**
    - Worker universe (`L14-26`): merges raw `pppub26.csv` (`LJCW`, `ERN_VAL`, `WEMIND`), filters `A_AGE %between% c(19, 64) & LJCW %in% 1:4 & earnings >= 5000 & wgt > 0`, sets `private = LJCW == 1L`, `offer = NOW_OWNGRP == 1 | ESICOULD == 1`.
    - Size rank-mapping (`L33-52`): blends 2022 SUSB `EMPL` and 2025 MEPS-IC `I.B.1` employment shares into `size_target`, rank-maps `private == TRUE` by `NOEMP`.
    - Coworker sampling & matrix `M` (`L56-89`): `wtp_weight = (1 + percentile)/3`, `potential_n = c(8, 24, 48, 72)`, row-normalized sparse `M`.
    - `P0` construction (`L101-125`): uses MEPS-IC **`I.A.2`** (establishment offer %, NOT `I.B.2`), shrinks industry x `meps_size` and low-wage contrast (`hourly < 18`) in log-odds, sets public `P0` to CPS weighted mean (`L123`), **hard-clamps all `P0` to `[0.02, 0.98]` (`L124`)**.

13. **`choice_model/validation_v2/21_v03_heldout.R` (205 lines):**
    - Tebaldi Table 3 row 4 (`L39-75`): `silver_f = c("mS", "SM1S", "SM2S")` (`L47`); **`L60` sets `f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]`**, shocking 1% of total `SMkS` cost (`sk + net_k[, "S"]`, including worker ESI) instead of only the Silver net premium `net_k[, "S"]`.
    - Worker ESI take-up & child CHIP crowd-out (`L78-88`).
    - PO Anderson vs. damped-500 paired-point verification (`L90-204`).

---

## 4. Fact-Check of Every Specific Code Claim in `esi_research.html`

| # | Claim in `esi_research.html` | Verdict | Verified Source Evidence |
|---|---|---|---|
| 1 | `11_employer_offers.R`: frictionless static logit `P1 = Lambda(Lambda^-1(P0) + kappa_size * dWbar)` and drop `d = max(0, 1 - P1/P0)`. | **Verified (incomplete)** | Exact match at `11_employer_offers.R:415-416`. Omitted detail: Core v0.3 runs `offer_two_way = TRUE` (`v03_literature.R:25`), so non-holders also gain offers via `g = pmin(1, offer_gain_scale * pmax(0, (P1 - P0)/(1 - P0)))` (`L542`), and unmatched holders use own unaveraged `dW` (`L384-385`) and default to `lt25` (`L404`). |
| 2 | PROMPT Core v0.3 omits IRC §4980H entirely from `11_employer_offers.R`. | **Verified** | Confirmed: zero mandate penalty logic exists in `11_employer_offers.R` or `build_synthetic_firms.R`. |
| 3 | CBO HISIM2 `sim_employer_offers.sas:191-201` separates `beta_er * beta_er_wtp * wtp` from `beta_er * taxbenefit`, waives switching costs for `lf_firmage <= 1`, and `calc_employer_wtp_taxbenefit.sas` enters `perceived_er_mandate_no - perceived_er_mandate(i)`. | **Verified** | Exact lines confirmed: `sim_employer_offers.sas:122` (`if lf_firmage > 1`), `L191-201` (`obj_function_value`), `calc_employer_wtp_taxbenefit.sas:441-494` (statutory penalty, `rand_apply_ermand <= pct_er_respond_mandate`, `taxbenefit` sum). |
| 4 | Calvo hazard is "Trivially coded in `11_employer_offers.R` and `13_projection.R` using BDS turnover and CPS union-membership variables." | **Inaccurate (data gap)** | **Two errors:** (a) no raw BDS file exists on disk; (b) CPS union variables (`A_UNMEM`, `A_UNCOV`) are NOT in `asec2026_persons_v6_areas.rds` and in raw `pppub26.csv` are populated only for the ~1/4 ORG earner-study subsample (`8,765` of `108,527` u65 rows; missing for ~83% of synthetic-firm workers). |
| 5 | `1,000+` tier has `42.92M` matched private offer holders (`55.4%`), `afg_holders_diag.csv` has `P0 = (0.4409, 0.8451, 0.9569, 0.9657)`, non-monotone `kappa = (3.19, 6.23, 3.57)e-4`. | **Verified** | Exact match to `results/validation_v2/v03_fit/afg_holders_diag.csv` (`42.917M / 77.471M = 55.4%`, `mean_P0 = 0.4409, 0.8451, 0.9569, 0.9657`) and `v03_literature.R:32-37` (`3.185, 6.228, 3.570` x `1e-4`). |
| 6 | "`P0` miscalibration (`mean P0 = 0.9657` at `1,000+` vs. 98%-99%+ in large-firm benchmarks)". | **Partially accurate (nuance)** | `0.9649` (all `s1000p` private) / `0.9657` (holders) actually matches MEPS-IC 2025 **establishment** rates (`I.A.2 = 96.6%`, `I.B.2 = 96.3%`). The discrepancy vs. `98-99%+` is MEPS-IC establishment vs. KFF enterprise definition plus `build_synthetic_firms.R:124` clamping `P0 <= 0.98`. Meanwhile `sum(w*P0) = 98.15M` vs. `sum(w*offer) = 84.53M` reflects establishment offer (`I.A.2`) vs. worker eligibility (`I.B.2 x I.B.2.a`). |
| 7 | `21_v03_heldout.R:60` shocks full `SM1S/SM2S` joint family cost (including worker ESI) rather than solely Silver premium. | **Verified** | Exact match at `21_v03_heldout.R:60` (`f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]`) and `08_family_utility.R:185` (`C[, SMkS] = sk + net_k[, "S"]`). |
| 8 | `04_utility.R` uses `un_w_kappa = (k0 = 0.05423, k1 = 0.003105)`, yielding `k = 5.73%` (100% FPL), `6.67%` (400% FPL; `$2,000` on `$30k`, `$6,665` on `$100k`), `8.53%` (1000% FPL), all below Bronze `$10,000` MOOP; Gold ded `$1,600`, Bronze ded `$6,500`, CSR94 `$0 / $1,750`. | **Verified** | Values defined in `00_params.R:93` (`k0 = 0.05423309`, `k1 = 0.003104624`), applied in `04_utility.R:217-225` (with `un_debt_theta = 0` in `v03_literature.R:29-30`); arithmetic exact. Plan designs exact match to `choice_model/data/exchange_py2026_designs.csv`. |
| 9 | `cm_generosity_m()` is switched off in Core v0.3; ESI AV is `81.4%`, deductible `$1,733`. | **Verified** | `00_params.R:259` sets `generosity = FALSE` (not overridden in `v03_literature.R`), gating `03_singles_data.R:205` (`cm_generosity_m()` in `01_plan_design.R:63`). `v03_literature.R:54` sets `esi_plan = list(D = 1733, c1 = 0.20, M = 4573)`; `RESULTS.md:100` confirms `0.814` combined AV. |
| 10 | `budget_frac = 0.30` hard screen: removing it (`Inf`) moves permanent ePTC `+3.12M -> +2.77M` insured, `-3.32% -> -4.76%` silver, `$43.2B -> $37.7B` net fed, age knots 5-11%. | **Verified** | Exact match to `04_utility.R:277-280`, `08_family_utility.R:275`, and `results/validation_v2/v03_fit/sensitivities.csv` row `budget_inf` (`2.771M`, `-4.762%`, `$37.69B`). |
| 11 | `08_family_utility.R`: `(Y - C - O)/sqrt(n_h)` cancels `sqrt(n_h)` outside `$1,000` floor so monetary utility does not scale with `n_h`, while member shifters scale linearly with `n_h`. | **Verified** | Exact match at `08_family_utility.R:257-263`, `04_utility.R:26`, and `09_family_calibrate.R:172-182` (`N_t * delta`, `N_D * g`, and `tau * N_MKT` under `fam_tau_scale = "member"`). |
| 12 | MediKids (`20_kids_switch.R`, `21_kids_family_alt.R`, `09_family_calibrate.R`): `fam_ecd_shifter` targets `4.54M` imputed vs. `1.51M` reported (`v5_dual_decisions.md`); suggests anchoring ECD shifter to reported duals or evaluating `credit = "bar"`. | **Partially accurate (2 nuances)** | (a) `v5_dual_decisions.md:8,24` has `4.54M / 1.51M` and `"no behavioral content"`, while on v6 (`asec2026_persons_v6_areas.rds`) child duals are **`4.82M` imputed + `1.49M` reported = `6.30M`** (`fm_obs_dual` targets both combined). (b) **`09_family_calibrate.R:282-298` and `00_params.R:418-420` ALREADY implement `ecd_cal_mode = "target"` (`ecd_target_dual_m = 1.51`) and `"penalty"`**! (c) Evaluating `credit = "bar"` is **misleading**: `21_kids_family_alt.R:33-34` refuses `credit = "bar"` when `mk_family_alt = TRUE`, and `credit` does not control `ECD1/ECD2` stacking (`ECD` is not in `FM_ALTS_K`). |
| 13 | "PROMPT assumes immediate 100% policyholder wage pass-through (`w = er / 1.0765`) on dropped offers and 0% on voluntary exits (`esi_decline_passthrough = 0`)... and `18_ledger.R` omits the employer OASDI taxable-wage cap." | **Partially accurate (outdated on pass-through; switch already exists in ledger)** | (a) `esi_decline_passthrough = 0` is verified (`00_params.R:406`). (b) On dropped offers, Core v0.3 sets **`esi_passthrough_oasdi_cap = TRUE`** (`v03_literature.R:23`), so `cm_esi_pt_wage()` (`18_esi_contrib.R:173-183`) uses `1.0765` only up to `$184,500` and `1.0145` above it, NOT flat `er / 1.0765`. (c) In `18_ledger.R`, Core v0.3 leaves `ledger_esi_budget_split = FALSE` (`00_params.R:407`), so the uncapped `ledger_tax_rate()` (`18_ledger.R:280`) runs; however, **`ledger_tax_rate_split()` (`18_ledger.R:285-296`) ALREADY implements the `$184,500` employer+employee OASDI cap** behind `ledger_esi_budget_split = TRUE` (it does not need to be built from scratch). |
| 14 | `base_file/policyengine/README.md`: `47%` (`12.7M`) of adult Medicaid reporters fail annual-income rules; `offers_lost_4way_split` shows `22.2%` unmatched (`~0.21M` retired/NILF); `sensitivities.csv` `fpl_hi_600` moves ePTC `+3.12M -> +3.16M`, ESI `-4.04M -> -4.22M`. | **Verified** | Exact matches in `base_file/policyengine/README.md:94`, `offers_lost_4way_split.csv`, `unmatched_other_holders_profile.csv`, and `sensitivities.csv`. |
