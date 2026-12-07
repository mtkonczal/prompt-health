# CMS effectuated and paid enrollment, PY2022-PY2024: provenance, inventory, schema checks (D34)

2026-12-07, Programmer. Schemas and table titles only. **No CMS values for PY2022-PY2024 are reported here**, pending pre-registration. Files: `references/cms_effectuated/` (URLs and md5 in `references/MANIFEST.md`).

## 1. Provenance: has PY2022-2024 OEP or effectuated data been used for v4/d72?

I grepped `base_file/`, `choice_model/`, `docs/`, `results/` and `targets/` for effectuated data, `cms_oep_2022-2024` and PY/OEP 2022-2024. **I found no use of PY2022, PY2023 or PY2024 OEP or effectuated data in fitting, targeting, selection or prior assessment of v4 or d72.** Related hits, all PY2025/PY2026 or non-default:
- `base_file/R/11_marketplace_adjust.R:167-170`. The non-default `level = "cms"` branch reads the annual effectuated CSV (`data/raw/cms_effectuated_enrollment_2026-11-25/`, which **contains PY2016-2025 rows, including 2022-2024**). It filters `Year == 2025` only. v4 uses `level = "cbo"` (`base_file/run_marketplace_adjust.R:20`, `build_v5.R:60`), so this branch does not run for v4.
- `base_file/R/11_marketplace_adjust.R:55-66`. Projected income is mapped onto the **2026** OEP distribution. A comment cites improper broker enrollment "reported in 2024-25" as a flagged assumption. That is a reference to reporting, not a data input.
- `base_file/README.md:173`. The 2025 effectuation ratio, used descriptively for the CMS level.
- `choice_model/validation/oep_2025_2026_change.R`, `credit_check.R`, `data_build/exchange_puf_2026.R`, `analysis/archive/session15/t7b_cms_csr_shares.R`. PY2025/PY2026 OEP only.
- `choice_model/validation/validate.R:65`. Insurers' "2024 experience" loss ratio, from the URR PUF, which is not an OEP or effectuated file.
- `docs/archive/logs/*`. These mention CMS effectuated levels (2025/2026) as rejected level targets.
- `docs/research/results/d34_working_notes/reviewer_ruling_3.md:14`. A proposal to use PY2024, not a use.

Caveat: grep finds files that name these sources. It cannot rule out a person having looked at published PY2022-2024 figures informally.

## 2. Effectuated and paid enrollment sources downloaded

| Source | Strata | APTC measure | Denominator | Platform | Under 65 separable? |
|---|---|---|---|---|---|
| Effectuated reports PDF: early 2023 / full year 2022; early 2024 / full year 2023; early 2025 / full year 2024 | Tables 1-8: national summary; **by state** (February snapshot, full-year average, monthly) | "Average APTC per month (for consumers receiving APTC)" and average premium / premium after APTC | APTC: recipients only. Premium and premium after APTC: all effectuated enrollees | HC.gov + SBM/SBE, by state | **No.** No age or FPL tables |
| Full-year tables (`effectuated-enrollment-full-year-2016-2022.xlsx`, `-2016-2023.xlsx`, `full-year-effectuated-enrollment-tables.xlsx` = 2022-2024), February, first-half, first-five-months, 2021-2022 Feb and first-six-months | State x platform: total enrollment, APTC and CSR enrollment and shares, avg premium, avg APTC (recipients), avg premium after APTC; monthly enrollment by state | as above | as above | All / HC.gov / SBM(SBE) | No |
| data.cms.gov annual (PY2016-2025) and monthly CSVs | Annual: State x Year x Platform with `Avg_APTC` etc.; monthly: State x Platform x Year x Month, enrollment only | `Avg_APTC` (as in the reports) | as above | All / HC.gov / SBE | No |
| **Issuer-level enrollment PUFs 2022, 2023, 2024** (HealthCare.gov states only) | "QHP Detailed Enrollment": state x issuer x county with **effectuated average monthly enrollment (member months / 12)**, months per consumer, sex, **Ages 0-17 / 18-34 / 35-54 / 55+**, **FPL < 138 / 138-250 / >250-400 / > 400 / unknown**, smoker. "QHP Enrollment Counts": by plan (HIOS plan ID, which encodes metal through plan lookup), with disenrollment | **None** | Effectuated member months | HC.gov only (SBE issuer PUF 2018-2024 gives plan-variant member months only, no characteristics) | **No.** 55+ includes 65+. Age and FPL are separate margins |
| CMS OEP final reports 2022, 2023, 2024 (PDF) | Table 5: age (<18, 18-34, 35-54, 55+) and household-income margins (HC.gov; SBM separately); Table 7: avg premium, premium after APTC, APTC for recipients, by platform; 2023-2024: "Estimated Consumer APTC Savings due to ARP/IRA **by Income Category**" (HC.gov APTC recipients, *savings* not APTC level) and savings by state | Savings from ARP/IRA by FPL category (HC.gov, recipients); APTC level by platform only | Plan selections, not effectuated | Mixed | No |

**Answers to the specific questions:**
- **Average APTC by FPL band:** no CMS table found for PY2022-2024 at any level. The closest is ARP/IRA *savings* by FPL category, for HealthCare.gov APTC recipients only (OEP reports 2023, 2024).
- **By age band:** no average APTC by age in any downloaded source.
- **FPL x age, or FPL x metal, cross-tab:** none for APTC. For enrollment counts, the OEP state x metal PUF gives FPL shares within metal rows (section 3). The issuer PUF gives FPL and age as separate margins by county and issuer.
- **Denominators:** the average-APTC fields are recipients only. Premium and premium-after-APTC are averaged over all enrollees. The issuer PUF gives counts only.
- **Paid member months:** the issuer-level PUFs (effectuated member months / 12) for HealthCare.gov states 2022-2024. For SBEs, plan-variant member months only.
- **Under 65:** cannot be isolated in any effectuated source downloaded. The OEP PUFs have `Age_GE65` (section 3); the issuer PUF top-codes at 55+.

## 3. OEP PUF state x metal file, 2022-2024: can bronze share within FPL_400_500 and FPL_GT500 be computed?

**Yes, with caveats.** In each year the state x metal x enrollment-status file has 324 rows: 54 geographies (states and DC, plus `Total` rows by platform) x {B, S, G (Enrlmt_Stus "All"), and All x 01-atv / 02-aut / 03-new}. In metal rows, `Cnsmr` is a count and `FPL_400_500`, `FPL_GT500`, `FPL_OTHR` and `Age_GE65` are **shares within that metal row**. Bronze share within a band is therefore `Cnsmr_B x share_B / sum over m in {B,S,G} of (Cnsmr_m x share_m)`, by state or summed.
- `Total` rows carry counts, not shares, in these columns.
- **`NR` (not reported)** appears in the FPL columns for some SBM state-metal rows: 9 in 2022 and 10 in 2023 for 400-500 and GT500; none in 2024 for these two (3 for FPL_OTHR). It also appears in the all-platform `Total` rows in 2022 and 2023. A national bronze share needs HC.gov + SBM sums that exclude NR states, or a stated imputation.
- **2023 SBM rows use percent strings** (e.g. `#%`), while HC.gov rows use decimals. Parsing must handle both.
- Only B, S and G have metal rows. Platinum and catastrophic have no metal rows (`Brnz`/`Pltnm`/`Ctstrphc` are `N/A` there), so the three-metal denominator excludes them.
- **FPL_OTHR:** a count in the state-level file and a share within metal rows. It includes consumers not requesting financial assistance, plus state-specific inclusions (CT, MN, NY; definitions PDF). It is not allocated to bands.
- **Age_GE65:** a count in the state-level file and a share within metal rows. The PUFs have no FPL x age split, so 65+ can be removed from a metal row's total but not from its FPL bands.
- 2026 note: my script failed to read the 2026 state-level CSV header (columns read as V1...), which affects only the 2026 checks I flagged earlier as unverified.

## 4. Model-side script (written, parsed, not run)

`choice_model/analysis/cms_stock_compare_model.R` reads `choice_model/output/trace_aca_ptc_terms_units.rds`. For the enhanced (CY2026) state by default, or `--side=base`, it writes the model's on-exchange under-65 person stock to `results/aca_ptc_reconciliation/cms_stock_compare/model_<side>_*.csv`:
- shares by PUF FPL bins (on projected income, with an overlapping 100-138 bin) and PUF own-age bins 0-17 ... 55-64;
- bronze share within 400-500, above 500 and above 400 combined;
- annual and monthly credit per enrollee and per positive-credit person, overall and by FPL and age bin;
- tier and coverage-type splits.

Family credits are split across members by their own age-rated benchmark, so per-age means depend on that allocation. The script asserts that member-level and unit-level totals agree, and it reads no CMS file.
