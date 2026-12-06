# Sourced figures on Medicaid/CHIP take-up in `references/` (search of 2026-11-28; read only)

Method: `pdftotext -layout` over the 124 PDFs in the main checkout's `references/` (excluding `code_releases/github`), keyword
search (take-up, participation rate, crowd-out, eligible children) near Medicaid/CHIP, then read the page. Page numbers are PDF
pages (the HIPSM 2020 printed page is the PDF page minus 6). No number below is from memory; each is read from the page cited.
Nothing found gives take-up by whether a family is leaving employer coverage.

| File | Page | What it says |
|---|---|---|
| `model_docs/55498_AEI_presentation_2019-07.pdf` | 27 (printed 26) | CBO HISIM2 calibration, 2015, "Take-Up Rate" column: Medicaid children 90.2; adults made eligible by the ACA 58.5 (single-person HIU) and 70.6 (multi-person HIU); adults otherwise eligible 90.0 / 90.6; CHIP 48.5; Medicare with offer of ESI 59.5 / 54.5. Single column for children and CHIP. Best direct HISIM2 anchor; calibrated take-up among the eligible, not conditional on losing ESI. |
| `external/urban_hipsm/2020-12_HIPSM_2020_baseline_and_methodology.pdf` | 53 (printed 47) | Urban HIPSM: baseline take-up rates for the uninsured eligible 60-70% by age, eligibility category and income; about 73% for the uninsured newly eligible under the ACA; recent expansions give a similar overall rate. |
| same | 51 (printed 45) | Describes the family choice structure: "Do the eligible children enroll in CHIP or go uninsured? Do the parents enroll in subsidized Marketplace coverage or go uninsured?" (children's and parents' decisions modeled separately). |
| `external/other_models/urban/2025-09_Urban_Buettgens_etal_4.8M_lose_coverage_ePTC.pdf` | 7 | Qualitative, closest to the t7c mechanism: Medicaid-eligible children enrolled in Medicaid when their parents take up Marketplace coverage become uninsured if parents leave the Marketplace; the reverse of the "woodwork effect" (child take-up rises with household Marketplace enrollment). No number. |
| `external/other_models/urban/2022-05_Urban_Buettgens_Banthin_HIPSM_Estimating_Health_Coverage_2023.pdf`, `external/urban_hipsm/2022-04_HIPSM_methodology_update_2023.pdf` | 7 | Marketplace take-up for people losing Medicaid is computed by state and income from the 2020 model, and people with employer offers are excluded. About adults and children by income; no child take-up number on the page. |
| `external/rand_compare/2009_RAND_WR650_COMPARE_overview.pdf` | 23, 30 | RAND COMPARE: Medicaid-eligible but uninsured people are explained by an assigned disutility of Medicaid; a 5-percent increase in the participation rate is assumed when eligibility is expanded (stigma). |
| `model_docs/2007-10_19224_HISIM_original_technical_description.pdf` | 34-35 | Original HISIM: private-coverage take-up among those eligible for or enrolled in Medicaid/SCHIP; a very small take-up of ESI or nongroup by uninsured Medicaid-eligible people who lose eligibility. No rates given on these pages. |
| `code_releases/extracted/2020-05/docs/HISIM2_variable_descriptions.pdf` | 10, 11, 30 | Structure only: CBO's family alternatives `fdbl` ("1st head takes up family plan and Medicaid-eligible members take up Medicaid" / "enroll in Medicaid if eligible"), i.e. the double-coverage (ECD-like) alternative; no take-up numbers. |
| `external/health_affairs_2023/2023-06_Hanson_et_al_HealthAffairs_coverage_2023-33.pdf` | 6 | Medicaid redetermination: 4.6M simultaneously enrolled in Medicaid and employment-based coverage remain in employment-based coverage; not a take-up rate. |

Not found: take-up of Medicaid/CHIP among eligible children when a parent leaves or loses ESI; any KFF, MACPAC, ASPE or CMS child
take-up report (the `kff/`, `cms/`, `hhs_aspe/` folders hold enrollment and premium pieces, not take-up). A verified child take-up
figure for a `pi` bracket would have to be fetched; none can be taken from this folder except the AEI/CBO calibrated rates (children 90.2%, CHIP 48.5%).
