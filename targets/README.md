# CBO coverage targets (people under 65), all editions

Calibration and test targets for a HISIM2 replica: CBO's published projections of
health insurance coverage, taken from every edition of *Federal Subsidies for Health
Insurance* in `references/baselines/`.

```
Rscript targets/build_coverage_targets.R      # run from the project root
```

The script is deterministic. It reads the workbooks with `readxl`, shells out to
`pdftotext -layout` (poppler) for the PDF tables, and writes:

| File | Contents |
|---|---|
| `coverage_targets_long.csv` | 2,573 rows: one per edition x projection vintage x source table x age group x period x CBO line |
| `checks.csv` | 967 adding-up, subtotal, rate, and cross-source checks with gap, tolerance, status |

Last run: 2026-11-24. All rows extracted, 0 failed checks.

## Columns (`coverage_targets_long.csv`)

| Column | Meaning |
|---|---|
| `edition_pub` | CBO publication number (51385, 53091, ...) |
| `edition_date` | Publication month (YYYY-MM) |
| `model` | `HISIM` before the 2019 edition, `HISIM2` from 2019 (pub 55085) on |
| `projection_vintage` | Baseline the numbers belong to. Usually the edition's own; the 2020 and 2022 reports also reprint the previous baseline (March 2020, July 2021) |
| `year`, `period` | Calendar year. `period` also covers multi-year averages (`2017-2019 average`, `2026-2036 average`), where `year` is blank |
| `year_status` | `historical_estimate` (year before the vintage year, or a column CBO labels "Actual"), `projected`, `projected_average` |
| `age_group` | `under_65`, `all_ages`, `age_0_18`, `age_19_64`, `age_65_plus` |
| `category_cbo` | CBO's row label as printed. Superscript footnote letters that pdftotext glues on ("Medicared", "Uninsuredf") are removed |
| `category_cbo_parent` | Nearest enclosing CBO header line (e.g. "Medicaid and CHIP" for "Subtotal"). For information only |
| `category` | Harmonized category (below), blank when the line does not map cleanly |
| `value`, `unit` | `millions of people` or `percent`. Values are as published, except where `notes` says otherwise |
| `precision_decimals` | Decimal places of the source table (0 = whole millions) |
| `preferred` | TRUE for one row per edition x vintage x age group x period x category: the most precise source, ties going to the main annual table. Filter on this for a one-row-per-key panel |
| `derived` | TRUE only for the July 2026 under-65 rows built here (see below) |
| `source_role` | `main_table`, `supplementary` (figure data), `derived` |
| `source_file`, `source_sheet`, `source_table` | File in `references/baselines/`, sheet (blank for PDFs), CBO table/figure number and title |
| `population_universe`, `multiple_coverage_treatment`, `stated_multiple_coverage` | Edition-level definitions, repeated on each row so a filtered extract still carries them |
| `notes` | Table-level and row-level caveats |

## Harmonized categories

| Category | Definition |
|---|---|
| `population_total` | Total population in the universe |
| `insured_total` | Insured people ("Number of Insured People" memo line before 2023; "Insured (people)" from 2023) |
| `uninsured` | Uninsured people |
| `uninsured_rate` | Percent uninsured (published only for 2019 Fig 1-4, 2022 Fig 7, 2023+, Feb 2026 Table 2) |
| `insured_rate`, `insured_rate_excl_not_lawfully_present` | Memo lines "Insured as a percentage of the population: including all U.S. residents / excluding unauthorized immigrants (2016-18) or noncitizens not lawfully present (2019-22)" |
| `employment_based` | Employment-based coverage |
| `medicaid_chip` | Medicaid and CHIP (full benefits) subtotal |
| `medicaid_blind_disabled`, `medicaid_children`, `medicaid_aca_expansion_adults`, `medicaid_other_adults`, `chip`, `medicaid_age65plus` | Medicaid/CHIP subcategories. `medicaid_age65plus` exists only in the all-ages tables (2023+) |
| `medicaid_otherwise_eligible_all` | 2016-2018 only: every non-expansion Medicaid enrollee lumped together (children, blind/disabled, other adults). Not comparable to the 2019+ split |
| `marketplace_subsidized`, `marketplace_unsubsidized`, `marketplace_total` | Nongroup coverage bought through the ACA marketplaces |
| `nongroup_outside_marketplace` | Nongroup coverage bought outside the marketplaces |
| `nongroup_total` | All nongroup coverage, excluding BHP |
| `basic_health_program` | Basic Health Program |
| `nongroup_and_bhp` | "Nongroup coverage and (the) Basic Health Program" as a single number (snapshot figures 2019+). Equals `nongroup_total + basic_health_program` where both exist; we do not compute it |
| `marketplace_subsidized_and_bhp` | Subsidized marketplace + BHP (2020 Fig 12; July 2026 Fig 16) |
| `medicare_under65` / `medicare` | Medicare. `medicare_under65` on under-65 rows, `medicare` on all-ages and age-band rows |
| `other` | Other coverage |
| `multiple_coverage_adjustment` | "People with multiple sources of coverage" (2022+) |
| `uninsured_medicare_ab_only` | Uninsured people with Medicare Part A or Part B only (2023+ memo line) |

## Where each edition's numbers come from

The workbooks hold the full annual coverage table only for 2022 and July 2026. For
2017, 2018, 2019, 2020 and 2023 the workbook carries snapshot figures only, so the
annual table was parsed from the PDF report, the same route used for 2016. The
workbook figures are kept as supplementary rows and cross-checked against the PDF
tables (all 131 cross-source comparisons agree within rounding).

| Edition | Model | Main annual table (years) | Universe | Supplementary rows |
|---|---|---|---|---|
| 51385, 2016-03 | HISIM | PDF Table 1 (2016-2026), whole millions | CNI under 65 | none (no workbook) |
| 53091, 2017-09 | HISIM | PDF Table 1 (2017-2027), whole millions | CNI under 65 | xlsx Figure 1 (2017) |
| 53826, 2018-05 | HISIM | PDF Table 1 (2018-2028), whole millions | CNI under 65 | xlsx Figure 1 (2018) |
| 55085, 2019-05 | HISIM2 | PDF Table 1-1 (2019-2029), whole millions | CNI under 65 | xlsx Fig 1-1 All Incomes (2019, 2029); Fig 1-4 uninsured rate (2013-2029, tenths) |
| 56571, 2020-09 | HISIM2 | PDF Table A-1, Sept 2020 (2020-2030); PDF Table A-3, March 2020 (2020-2030); whole millions | CNI under 65 | xlsx Fig 4 All Incomes (2021, 2030); Figs 10-13 annual series to tenths for employment, Medicaid/CHIP, subsidized nongroup + BHP, uninsured, both vintages |
| 57962, 2022-06 | HISIM2 | xlsx Table A-1, May 2022 (2021 actual + 2022-2032); xlsx Table A-3, July 2021 (2021-2031); tenths | CNI under 65 | xlsx Fig 7 uninsured count and rate (2020-2024 plus averages) |
| 59273, 2023-09 | HISIM2 | PDF Table A-1 (2022 actual + 2023-2033), tenths, **all ages** | SSA area population | xlsx Fig 3 by age group, incl. under 65 (2023, 2033); Fig 12 uninsured rate, all ages |
| 62380, 2026-05 | HISIM2 | xlsx Figure 1 (2026, 2036), **all ages** | SSA area population | xlsx Table 2 (2026-2036 average) |
| 62539, 2026-07 | HISIM2 | xlsx Table A-2, Feb 2026 baseline (2025 preliminary + 2026-2036), thousandths, **all ages** | SSA area population | xlsx Fig 7 by age (2026, 2036); Fig 16 subsidized marketplace + BHP; derived under-65 rows |

CNI = civilian noninstitutionalized population of the 50 states and DC.

**Under-65 coverage only exists as two snapshot years in the last three HISIM2
editions.** For 2023 it is CBO's own under-65 block in Figure 3. For July 2026 CBO
publishes no under-65 total, so the script sums Figure 7's "Age 18 or younger" and
"Ages 19 to 64" cells (`derived = TRUE`, `source_role = derived`). The February 2026
presentation (62380) is all ages only and reproduces the July 2026 Table A-2 numbers
exactly (12 cross-checks at 0.001 million).

### Categories available in every HISIM2 edition

- Under 65, every HISIM2 edition except the February 2026 presentation:
  `population_total`, `employment_based`, `medicaid_chip`, `medicare_under65`,
  `other`, `uninsured`, and nongroup + BHP (as `nongroup_total` + `basic_health_program`
  in 2019-2022, as `nongroup_and_bhp` in the 2019/2020 snapshots, 2023 and July 2026).
  Full annual paths only for 2019, 2020 (two vintages), 2022 (two vintages); 2023
  and July 2026 give 2 years each.
- Marketplace subsidized/unsubsidized, outside-marketplace, BHP, Medicaid
  subcategories, insured total: under 65 for 2019-2022; all ages only for 2023 and
  July 2026.

## Definitional changes across editions

1. **Model.** HISIM through the May 2018 edition; HISIM2 from May 2019 (the 2019 report
   describes "a new and improved version" of the simulation model).
2. **Population universe (2023 break).** 2016-2022 tables cover the civilian
   noninstitutionalized population under 65. From 2023 CBO uses the Social Security
   area population, all ages, which adds institutionalized people (e.g. people in
   correctional facilities), territories and others. Under-65 population for 2023 is
   277.2 million in the 2023 edition versus 270.1 million in the May 2022 projection
   for the same year. Treat 2023+ under-65 levels as a different series.
3. **People with more than one source of coverage.** In every edition the source
   counts double-count people with multiple sources (no primary-source assignment).
   What changes is disclosure:
   - 2016-2020: no adjustment row. The table note gives a range (2016: 12-14 million;
     2017: 10-11 million in most years; 2018: about 10 million in most years; 2019:
     11-12 million; Sept 2020: 12-14 million; March 2020: about 12 million). Implied
     overcount (sources minus insured) is 11-16, 10-13, 9-11, 11-12, 12-14 and 11-13
     million respectively, consistent with the stated ranges given whole-million
     rounding of seven terms.
   - 2022: "People With Multiple Sources of Coverage" row (12.1-19.0 million); sources
     minus that row equals insured within 0.2.
   - 2023 and July 2026: memo/addendum row with explicit language that CBO "did not
     assign them to a primary source"; July 2026 footnote i defines it as sources plus
     uninsured minus total population. Our checks confirm that identity to 0.001.
   - The level jumps: 14.1 million in 2021 under the July 2021 vintage versus 18.1
     million "actual" 2021 in the May 2022 vintage (Medicaid continuous enrollment).
4. **Medicaid detail.** 2016-2018 split Medicaid/CHIP into "Made eligible for Medicaid
   by the ACA", "Otherwise eligible for Medicaid", CHIP. 2019+ split into blind and
   disabled, children, ACA expansion adults, other adults, CHIP. 2023+ (all ages) add
   people 65 or older in Medicaid. The 2016-2018 "otherwise eligible" line is kept as
   its own category.
5. **Basic Health Program.** 2016-2022: a separate line inside the "Nongroup Coverage
   and the Basic Health Program" block, not included in "Total/Subtotal, nongroup
   coverage". 2023+: a standalone top-level line. Snapshot figures (2019+) report
   nongroup and BHP combined.
6. **Marketplace vs nongroup.** Same concept throughout; labels move from "Purchased
   through marketplaces" (2016) to "Nongroup coverage purchased through marketplaces"
   (2017-2022) to "Purchased through ACA marketplaces" (2026). Caution for anyone
   extending this: 2022 Table 1 (not extracted) uses "Unsubsidized" for all
   unsubsidized nongroup (marketplace + outside), unlike Table A-1.
7. **Uninsured and Medicare definitions.** From 2019 the uninsured include buyers of
   nongroup policies that are not comprehensive major medical coverage (CBO pub
   55094). From 2023 the uninsured explicitly include people with only Medicare Part A
   or Part B, only partial Medicaid benefits, or some short-term plans, and Medicare
   counts only people enrolled in both Part A and Part B. Under-65 Medicare drops from
   7.2 (May 2022, 2023) to 6.7 million (2023 edition, 2023).
8. **Other coverage.** 2016-2022 footnotes list student plans, IHS and foreign coverage
   (about 3-5 million under 65). 2023 adds correctional facilities (2 million); 2026
   adds state-sponsored plans (2 million). Under-65 "other" is 3.1 (May 2022, 2023)
   versus 5.3 million (2023 edition, 2023).
9. **Employment-based.** 2023+ excludes Medicare wraparound retiree coverage; the July
   2026 footnote says it includes TRICARE and VA care. Earlier footnotes are silent on
   both, so we cannot tell whether that is a change or a clarification.
10. **Insured-rate memo lines.** "Excluding unauthorized immigrants" (2016-2018) is
    relabeled "Excluding noncitizens not lawfully present" (2019-2022), same harmonized
    category. Dropped from 2023 in favor of the all-ages uninsured share.
11. **Precision.** Whole millions in the PDF tables through 2020; tenths from 2022 (and
    the 2020 comparison figures); thousandths in the July 2026 workbook.

## Not harmonized, not extracted, or derived

- **Unharmonized lines (category blank):** "Nongroup Coverage" in the 2017 and 2018
  workbook Figure 1. CBO does not say whether it includes BHP. 2017: 18 = Table 1
  nongroup 17 + BHP 1; 2018: 15 = Table 1 nongroup 15. Use Table 1 instead.
- **Partly comparable:** `medicaid_otherwise_eligible_all` (2016-2018);
  `medicaid_aca_expansion_adults` for 2016-2018 comes from the label "Made eligible
  for Medicaid by the ACA".
- **Computed values:** 2022 Figure 7 stores the uninsured rate as a fraction; we
  multiply by 100 (noted on the row). The July 2026 under-65 rows are sums of two
  published age-band cells. Nothing is interpolated.
- **Not available in our files:** annual under-65 series for 2023 and July 2026. The
  2023 workbook points to CBO's separate "Details About Baseline Projections: Federal
  Subsidies for Health Insurance" file (pub 51298), which is not in `references/`.
- **Skipped on purpose:** income-band (FPL) columns and figures; uninsured-composition
  figures; race/ethnicity (2023 Fig 5); Medicaid eligibility shares and spending;
  2016 Table 4 (ACA effects on coverage); comparison tables of previous vs current projections (2016 Table 5, 2017 Table 3,
  2018 Table 3, 2019 Table 3-1, 2020 Table A-5, 2022 Table 1 and A-5); 2022 Figures
  10-14 and July 2026 Figures 2 and 12, which duplicate main-table numbers; the share
  column of the February 2026 Table 2 other than the uninsured share; all subsidy
  dollar amounts. The 2016 PDF extracted cleanly and is included.

## Checks (`checks.csv`)

Status is `pass` when |gap| <= tolerance, where tolerance is half a unit in the last
published digit times the number of rounded terms (rates: half a unit in the rate plus
the first-order effect of rounding in its two counts). `info` rows report a quantity
with nothing to compare it to (the implied multiple-coverage overcount where CBO
publishes no row).

| Check | Editions | Result |
|---|---|---|
| insured + uninsured = population | all with an insured line | pass |
| sources - multiple-coverage row = insured | 2022 (both vintages), 2023, July 2026 | pass (max gap 0.2 million) |
| sources + uninsured - population vs multiple-coverage row | same | pass; `info` (implied overcount) for 2016-2020 and the snapshot figures |
| implied overcount within CBO's stated range | 2016-2020 | pass within rounding; 2016 reaches 16 vs a stated 12-14 (allowed by +-3.5 rounding of seven whole-million terms) |
| Medicaid subcategories, marketplace sub+unsub, marketplace + outside = nongroup | all main tables | pass |
| uninsured rate / insured rate vs counts | all editions publishing a rate | pass |
| same number in two tables or two editions of one vintage | 2017-2026 | pass |
| July 2026 age bands sum to all ages | July 2026 | pass |

With whole-million tables the checks can only rule out gross parsing errors, not
discrepancies under about 1-3 million.

## Verification done

- Script run end to end on 2026-11-24; zero NA values; zero failed checks.
- Spot-checked against the PDF text: 2016 Table 1 (2016, 2026 columns), 2019 Table 1-1
  (2019, 2024, 2029), 2023 Table A-1 (2022, 2028, 2033). Every line matched.
- Workbook figures agree with the PDF tables wherever they overlap (2017/2018 Fig 1,
  2019 Fig 1-1, 2020 Figs 4 and 10-13, 2023 Figs 3 and 12, Feb 2026 Fig 1 vs July 2026
  Table A-2).
