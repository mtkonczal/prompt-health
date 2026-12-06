# CBO 55094, Health Insurance Coverage for People Under Age 65: Definitions and Estimates for 2015 to 2018 (April 2019)

File: `references/model_docs/55094_coverage_under65_definitions_2015-2018_2019-04.pdf` (11 pp; printed = PDF page). Extract in `references/text_extracts/`.

> **Provenance (Reader, 2026-11-28; review tier C):** targeted search of the full text by the Reader (definitions, multiple coverage, military/VA/IHS, data sources) under the owner's low-token shortcut. Largely the same text as 53822 (May 2018; see `53822_how_cbo_defines_coverage_under65.md`), plus historical estimates.

## (a) Verbatim quotes
- PDF p.2: "CBO considers people who use the Veterans Health Administration (VHA) and TRICARE policyholders and their dependents to be publicly insured (although activeduty military personnel are not included in the population for which CBO estimates insurance coverage)."
- PDF p.2: "Additionally, CBO defines as publicly insured people who use the Indian Health Service (IHS)."
- PDF p.5: "To estimate the number of people with coverage through TRICARE or VHA, and not through another source of employment-based health insurance, CBO uses data from the CPS."
- PDF p.7: "CBO and the Joint Committee on Taxation estimate that in most years, 11 million to 12 million people (or about 5 percent of insured people) have multiple sources of coverage, such as employment-based coverage and Medicaid."
- PDF p.10: "In all cases, CBO adjusted downward the number reported in the NHIS to exclude people with coverage through the Indian Health Service, which the agency considers to be health insurance."

## (b) Numbers
| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| 11 million to 12 million | people with multiple sources (about 5 percent of insured) | 2015-2018 | 7 | 7 | stated |

## (c) Methodology
Administrative counts for Medicaid, CHIP, marketplaces, BHP, Medicare (PDF p.4); military/VA and "other" from the CPS (PDF pp.8-9); uninsured from NHIS, adjusted to remove IHS-only people (PDF p.10); average monthly enrollment.

## (d) NOT STATED
How duals are assigned in policy-change counts (see SYNTHESIS row P1 for the primary-source statement in the 2016-2020 baseline reports).

## (e) Conflicts / confirmations
1. Confirms D39(b): IHS users are insured; TRICARE/VHA counted as coverage (labeled "publicly insured" in this vintage; in ESI in 62539). New detail: CBO subtracts IHS-only people from the NHIS uninsured count, so our IHS-only-as-uninsured convention (`base_file/R/02_coverage.R:37-38`) overstates the uninsured relative to CBO by that group. MEDIUM (v5 base file).
2. Confirms the civilian noninstitutional universe excluding active duty (D39(a)). LOW (confirmation).
