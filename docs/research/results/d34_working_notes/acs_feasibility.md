# ACS PUMS age-by-income test: provenance, access and model side (D34)

2026-12-07, Programmer. Feasibility only. **No ACS direct-purchase share or count has been computed or read.** Only file headers and API metadata were inspected.

## 1. Provenance: has ACS been used for v4/d72?

I searched `base_file/`, `choice_model/`, `tax_units/`, `data_pipeline/` and `targets/` for ACS, PUMS, HICOV, PRIVCOV, HINS1-7, POVPIP, PWGTP, AGEP, "American Community Survey" and IPUMS ACS. **No use of ACS data in building, fitting, targeting or assessing v4 or d72.** The only hits:
- `base_file/R/legal_status/ls_raking.R:22`: a comment that the ACS naturalized count "drops out" of the OHSS legal-status controls. These are immigration totals, not coverage or income.
- `base_file/R/legal_status/ls_ohss_controls.R:396`: reads CBO's `ACS_BPL_Crosswalk.csv`, a crosswalk from country names to Census birthplace codes. No ACS microdata.
- `base_file/R/health_spending/02_meps_read.R:102` and `base_file/R/health_spending/README.md:171`: "ACS-style" disability items, the question wording shared by the CPS and MEPS.
- `data_pipeline/` uses IPUMS **CPS** only (`ipums_cps/01_request_pgm_extract.R`). No IPUMS ACS extract exists, and `data/raw/` had no ACS folder before today.

Caveat: grep can only find files that name these sources. It cannot rule out anyone having looked at published ACS tables informally.

## 2. Access and files

**Recommended route: Census direct PUMS CSV downloads, fixed by SHA-256.** These are complete national person files, so there are no query limits and no extract-versioning issues. They come with Census's own data dictionaries, and the bytes are recorded. The downloads are already done:

| Year | Folder | File | Bytes | SHA-256 (MD5 in `download_info.txt`) |
|---|---|---|---|---|
| 2019 | `data/raw/acs_pums_2019_2026-12-07/` | `csv_pus.zip` (psam_pusa.csv + psam_pusb.csv, README PDF) + `PUMS_Data_Dictionary_2019.csv` | 567,851,237 | `18e4ece4...6e67b92` |
| 2023 | `data/raw/acs_pums_2023_2026-12-07/` | same layout | 597,292,173 | `98b6ecb1...2515b` |
| 2024 | `data/raw/acs_pums_2024_2026-12-07/` | same layout | 602,847,146 | `afdc6d90...469894` |

The URLs are `https://www2.census.gov/programs-surveys/acs/data/pums/<year>/1-Year/csv_pus.zip` and `.../tech_docs/pums/data_dict/PUMS_Data_Dictionary_<year>.csv`. `data/raw/` is gitignored, so the downloads are documented by `download_info.txt` in each folder. The 2024 zip's server last-modified date is 2025-12-04, so Census may re-post it. The SHA-256 fixes the vintage used here. The files are not extracted and not tabulated.

Alternatives:
- **Census API** (`api.census.gov/data/<year>/acs/acs1/pums`, `CENSUS_API_KEY` via `Sys.getenv`). It has the same variables (checked in `variables.json` for all three years). It is query-based, so the request must be logged, and national person-level pulls with 80 replicate weights are large.
- **IPUMS USA** (`IPUMS_API_KEY`) has harmonized names, but extracts are versioned by IPUMS revisions. It adds nothing needed here.

**2020:** the 1-year PUMS was released with experimental weights only. It is not needed and was not downloaded.

**Variables** (confirmed in each CSV's header row and in the API metadata):

| Need | 2019 | 2023 | 2024 |
|---|---|---|---|
| `AGEP`, `HINS1` (ESI), `HINS2` (direct purchase), `HINS3`-`HINS7`, `HICOV`, `PRIVCOV`, `POVPIP` (0-500, 501 = 501% or more), `PWGTP`, `PWGTP1`-`PWGTP80`, `PUMA`, `SERIALNO` (household), `SPORDER` (person), `RELSHIPP` (relationship; `RELP` retired) | yes | yes | yes |
| State | `ST` | `STATE` | `STATE` |

There is no family identifier. `POVPIP` is computed for the person's Census family (related people in the household; unrelated individuals alone), using the official poverty thresholds and family income over the past 12 months.

**Comparability caveats for the design:**
- `HINS2` = coverage "purchased directly from an insurance company". It includes off-exchange and non-ACA-compliant plans and is known to be misreported. Some marketplace enrollees report it as employer coverage or Medicaid, and some report both. Coverage is measured at the interview date, which is spread across the year.
- Income concept: `POVPIP` is Census family income over the official poverty thresholds. The model's "annual FPL" is tax-unit ACA MAGI over the 2025 HHS guideline (`pe_aca_magi_fpl_pct`), and its projected FPL is CMS-mapped for baseline enrollees. Units, thresholds and income definitions differ.
- Years: 2023 and 2024 are enhanced-credit years. 2019 is pre-ARPA with no credit above 400%, which is closest in schedule to 2026 current law. The model is CY2026 at 2026 prices on both sides.
- Universe: the model is under 65, on-exchange only. The ACS can restrict to `AGEP` < 65.

## 3. Model side (`results/aca_ptc_reconciliation/acs_test/model_side.csv`)

Script: `choice_model/analysis/acs_model_side.R`, reading the trace unit file (md5 `10c79011...`). Its universe is on-exchange under-65 people (covered members), using own age and FPL >= 400.

| Quantity | Annual FPL | Projected FPL (reference) |
|---|---|---|
| Enhanced stock (scen), people >= 400% | 5.853M | 4.030M |
| Enhanced stock, share aged 50-64 among all ages >= 400% | **0.386** | 0.392 |
| Enhanced stock, share 50-64 among adults 19-64 >= 400% | 0.523 | 0.543 |
| Entrants (registered proportional allocation), people >= 400% | 2.967M | 2.511M |
| Entrants, share 50-64 among all ages >= 400% | **0.485** | 0.512 (matches the trace's 51.2%) |
| Entrants, share 50-64 among adults | 0.599 | 0.629 |
| Current law (base), people >= 400% | 2.890M | 1.522M |
| Current law, share 50-64 among all ages >= 400% | **0.281** | 0.188 |
| Current law, share 50-64 among adults | 0.426 | 0.334 |
| Decline from enhanced to current law at >= 400%, by age: 0-18 / 19-34 / 35-49 / 50-64 | 0.361 / 0.441 / 0.488 / **0.640** | 0.409 / 0.516 / 0.612 / 0.818 |

On annual income, the 400%+ group is larger than on projected income under both schedules. Under current law it includes baseline enrollees whose CMS-mapped projected income is below 400%. Annual FPL is the closer analog to `POVPIP` in timing, but not in income concept.
