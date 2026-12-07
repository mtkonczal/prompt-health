# CMS Marketplace OEP public use files, PY2022-PY2026: inventory for D34

2026-12-07, Programmer. Data acquisition only. Nothing here has been compared with model output.

**Source and storage.** All files downloaded directly from cms.gov (HTTP 200, not blocked) into `references/cms_oep_puf/<year>/`. URLs and md5 are in `references/MANIFEST.md`. Each zip is extracted to a sibling folder holding the CSV and XLSX. The 2025 and 2026 files are byte-identical to the copies in `data/raw/cms_oep_{2025,2026}_2026-11-25/`. ZIP-code-level files and the cumulative plan-design file were not downloaded. Both are listed on the same landing pages.

**Files per year:** state-level; state x metal level x enrollment status; county-level; national snapshot (XLSX); definitions PDF; FAQ PDF.

| Need | Available? | Where | Notes |
|---|---|---|---|
| Plan selections by FPL band | Yes, marginal | State-level (`FPL_LT100`, `FPL_100_138`, `FPL_100_150`, `FPL_150_200`, `FPL_200_250`, `FPL_250_300`, `FPL_300_400`, `FPL_400_500`, `FPL_GT500`, `FPL_OTHR`); also as shares within each metal and enrollment-status row of the state x metal file | `FPL_100_138` overlaps `FPL_100_150`, so use one or the other. County file has `FPL_GT400` only. `FPL_OTHR` includes consumers who did not report income because they did not request financial assistance. CT, MN and NY have state-specific inclusions (definitions PDF). |
| Plan selections by age band | Yes, marginal | State-level and county-level `Age_0_17`, `18_25`, `26_34`, `35_44`, `45_54`, `55_64`, `GE65` | Bands do not match the trace's covered-member bands (<19, 19-34, 35-49, 50-59, 60-64). |
| FPL x age cross-tab | **No** | Not in any OEP PUF for these years | The state x metal x status file gives FPL and age margins *within* each metal and new/active/auto-reenrolled cell. That is a cross-classification by metal and status, not FPL x age. |
| Average APTC by FPL band | **No** | Not in the OEP PUFs | `APTC_Cnsmr_Avg_APTC` (monthly, among APTC recipients) and `APTC_Cnsmr_Avg_Prm_Aftr_APTC` are by state, state x metal, state x enrollment status and county. They are not by FPL or age. |
| Average premium / premium after APTC | Yes, not by FPL | `Avg_Prm` and `Avg_Prm_Aftr_APTC` (monthly per person, all selections including non-recipients); same strata as above | SBE state premium subsidies are not reflected. |
| CSR variants, metal | Yes | `CSR_Cnsmr_73/87/94/AIAN`, `Brnz/Slvr/Gld/Pltnm`, `Ctstrphc` | |
| New vs. returning | Yes | `New_Cnsmr`, `Tot_Renrl`, `Actv_Renrl`, `Auto_Renrl`; state x metal file rows `01-atv`, `02-aut`, `03-new` | 2026 adds `AB_*` (automatic re-enrollment variants). |

**Platform coverage.** The state-level and state x metal files cover both platforms. They have a `Pltfrm` column: HC.gov 34 / SBM 19 rows (2022, 2023), 33 / 20 (2024), 32 / SBE 21 (2025). For 2026, a raw count of the column gives 31 HC.gov / 22 SBE rows, but my scripted per-year check failed to read that file, so I have not verified those counts. The snapshot states 30 HealthCare.gov states plus 20 SBEs and DC. County-level files are HealthCare.gov only (34 states in 2022, 31 in 2026). For 2022-2025, no FPL, age or premium cells in the state-level file are marked N/A or suppressed; 2026 was not checked. The state x metal file shows `N/A` for some metal-share cells by design. County files suppress small cells with `*`. Counts are plan selections as of the OEP end (January 15 for HealthCare.gov; each SBE's own end date), not effectuated enrollment.

**Consequences for the D34 comparisons (for the Conductor and Reviewer to decide):**
- An age-40 or FPL-specific **credit** comparison cannot come from the OEP PUFs. Average APTC exists only by state, metal, status and county. Candidate sources are the CMS *effectuated enrollment* early-snapshot/full-year tables, which have historically reported average APTC by FPL and age, and the CMS OEP final report PDF (2026 copy already in `data/raw/cms_oep_2026_2026-11-25/`). I have not verified their PY2022-2026 coverage.
- Benchmark **price** comparisons need the CMS landscape / Exchange PUF rate files (HealthCare.gov states, `data/raw/cms_exchange_puf_py2026_2026-11-25/` already holds PY2026) or KFF's state benchmark indicator. They do not come from these files.
- PY2022-PY2025 are enhanced-credit years. PY2026 is the first post-expiration year. The `FPL_400_500` and `FPL_GT500` counts give a 400%+ enrollment series across the change. The cross-year comparison may also pick up other rule and operational changes. Those have not been reviewed here; check the FAQ PDFs per year.
