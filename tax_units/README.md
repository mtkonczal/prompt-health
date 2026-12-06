# CBO tax filing units in the CPS ASEC, translated to R

This folder translates CBO's Stata model `CPS-tax-filing-units`
(`references/code_releases/github/CPS-tax-filing-units/`) into R. The model groups CPS ASEC persons into tax filing units. The R version reproduces every cell of CBO's published outputs for tax years 2022, 2023 and 2024 (survey years 2023-2025). It also runs on the 2026 survey (tax year 2025), for which CBO has published no outputs.

## Run

From the `cracking_HISIM2` folder:

```bash
Rscript tax_units/run_tax_units.R          # survey years 2023, 2024, 2025, 2026
Rscript tax_units/run_tax_units.R 2025     # one survey year (tax year 2024)
```

Each year takes about 5-6 seconds, and the four years take about 30 seconds. The script needs only `data.table`. It reads the Census CSVs from `data/raw/census_asec/asec<SY>_*/csv/` and reads CBO's published CSVs from `references/.../outputs/`. It never runs R inside `references/`.

The run stops with an error if any compared cell differs from CBO.

### From another pipeline (e.g. `base_file/`)

```r
tu <- new.env()
for (f in sort(list.files("tax_units/R", pattern = "\\.R$", full.names = TRUE))) sys.source(f, envir = tu)
res <- tu$build_tax_units("data/raw/census_asec/asec2026_2026-11-24", 2026)
res$roster   # one row per ASEC person, final pass
res$units    # one row per return (main + dependent returns)
```

Sourcing into a separate environment keeps generic function names like `read_raw` out of your global namespace. `build_tax_units()` also returns `kin_tab`, `crosswalk`, `roster_all` (CBO's roster layout, all four passes), `timings` and `cfg`.

## Outputs (`tax_units/output/`, TY = tax year = survey year - 1)

| File | Contents |
|---|---|
| `Tax_Units_Roster_CPS_CY_TY.rds` | One row per person, final pass. Contains `h_seq`, `p_seq`, `pppos` and `a_lineno`. `taxunit_ID` is the p_seq of the unit head (CBO's roster ID) and `tax_unit_ID_pppos` is the same ID in the units file's pppos form. `status_on_tax_return` is 1 head, 2 spouse, 3 qualifying child, 4 qualifying relative. Also `kinship_to_head` (CBO codes 10-75), `dependents_type`, `married`, `filing_status` and `assignments` (for example "1100" means moved by Routine 1 only). Base-pass `tu_id_base`/`tu_rel_base`, the `QC`/`QR` flags, `is_disabled`, `gi`, `wage` and `selfemp`. Weights: own `pwt_mln`/`fwt_mln`/`hwt_mln`, plus the unit head's family weight `hd_fwt_mln` and the householder's household weight `hd_hwt_mln`. `files_dependent_return` marks dependents who also file; `rel_unresolved` marks dependents whose kinship CBO forces to "child". |
| `Tax_Units_Roster_AllPasses_CPS_CY_TY.rds` | CBO's `Tax_Units_Roster` layout: pass, h_seq, p_seq, age, sex, taxunit_ID, status, kinship, hhdfmx, perrp, assignments, pwt_mln. Covers all four passes. |
| `Tax_Units_CPS_CY_TY.rds` | CBO's `Tax_Units` file: one row per return, with CBO's variable names (`tax_unit_ID`, `dpndnt_return`, `filing_status`, `fmwt`, `hhwt`, `n_depx`/`n_ctc`/`n_eitc`/`n_cdcc`, ages, incomes, `pppos_sp`, `pppos_1..15`). |
| `Kinships_in_Tax_Units_CPS_CY_TY.csv` | CBO's kinship table, same columns and row order. |
| `CPS_CBO_Incomes_Crosswalk_CY_TY.csv` | CBO's income crosswalk, same layout. |
| `validation_vs_cbo.csv` | Every compared cell: CBO value, our value, and whether they match. |
| `run_info_<timestamp>.csv` | Persons, returns and seconds per year, with a build timestamp. |

## Validation against CBO's published outputs

The kinship table is compared row by row in CBO's order. The key (pass, married, status, kinship) and `survey_obs_count` must match exactly. `population_in_mln`, rounded the way CBO rounds it (Stata `round(x, 0.001)`), must equal CBO's exported value; the only tolerance is 1e-9 for float representation. Every crosswalk cell ($ millions, rounded) must match, and so must the pattern of blank cells.

| Tax year | Kinship rows matched | Persons compared (4 passes) | Max pop. diff after rounding | Crosswalk cells matched |
|---|---|---|---|---|
| 2022 | 171 / 171 | 584,532 (146,133 x 4) | 7e-15 | 36 / 36 |
| 2023 | 171 / 171 | 577,060 (144,265 x 4) | 4e-15 | 36 / 36 |
| 2024 | 171 / 171 | 568,500 (142,125 x 4) | 7e-15 | 34 / 34 |

The match is exact for all four passes: base assignment, after Routine 1, after Routine 2, and final. The 2026 survey (tax year 2025) has no CBO output to compare.

Checks that the validation is informative:
- Changing the partner-support factor from 2 to 3 breaks 12 rows in every pass.
- Breaking youngest-child age ties by the highest p_seq instead of the lowest breaks 6 population cells in passes 2 and 3. That confirms CBO's tie rule.

## Files (one per CBO script, same order)

| R file | CBO script | What it does |
|---|---|---|
| `R/0_stata_helpers.R` | none | Helpers that reproduce Stata rules: egen max/min/total, comparisons with missing values, `round()` and `assert` |
| `R/1a_build_tax_units.R` | `1a_run_all.do` (loop body) | `build_tax_units()`: runs 2a-4e and assembles the roster |
| `R/1b_config.R` | `1b_config.do` | Options, dependent income cutoff and MFS standard deduction by year, partner factor 2, pppos offset 40 |
| `R/2a_read_raw.R` | `2a_read_raw.do` | Reads the pp/ff/hh CSVs with names lower-cased; person-family merge (all must match) and household merge |
| `R/2b_identify_kins.R` | `2b_identify_kins.do` | Mother and father ids, grandparent line numbers, child and sibling lists |
| `R/2c_keep_vars.R` | `2c_keep_vars.do` | Keeps the working variable set; stops if any variable is missing |
| `R/2d_rename_label.R` | `2d_rename_label.do` | FIPS to SOI state codes; weights in millions; HHDFMX/PERRP labels |
| `R/3a_compute_incomes.R` | `3a_compute_incomes.do` | Income components in CBO categories, gross income `gi` with taxable SS/RR, and a check against PTOTVAL |
| `R/3b_crosswalk_CBO_CPS_incomes.R` | `3b_crosswalk_CBO_CPS_incomes.do` | CBO-by-CPS income crosswalk, with a check that the total equals adjusted PTOTVAL |
| `R/4a_flag_dependents.R` | `4a_flag_dependents.do` | Qualifying-child (age/student/disability) and qualifying-relative (income) flags, plus householder proxies |
| `R/4b_identify_tax_unit_relationships.R` | `4b_identify_tax_unit_relationships.do` | Base assignment of every person to a unit and a status |
| `R/4c_reassign_relationships.R` | `4c_reassign_relationships.do` | Routines 1-3: collapse subfamilies; rebalance youngest children between householder and subfamily, and between householder and partner |
| `R/4d_tabulate_relationships.R` | `4d_tabulate_relationships.do` | Kinship codes, unit types, the kinship table and the roster |
| `R/4e_collapse_to_tax_units.R` | `4e_collapse_to_tax_units.do` | Dependent returns, filing status, incomes, and the collapse to one row per return |
| `R/5_validate_vs_cbo.R` | none | Comparison with CBO's CSVs |

## How CBO forms units (what a HISIM2 base-file builder should know)

- **IDs.** A unit is identified by `h_seq` plus the head's `p_seq`. The householder's unit is always `tu_id = 1`. In the return file, IDs become pppos (`p_seq + 40`); a dependent return uses the dependent's own pppos.
- **Dependent tests.** A qualifying child (QC) is under 19, under 24 and a student, or disabled. "Disabled" means a disability item, disability income, or ill/disabled as the reason for not working, AND earnings no more than the dependent income cutoff. A qualifying relative (QR) has `gi` below the cutoff ($4,400 / $4,700 / $5,050 / $5,200 for TY 2022-2025). For a married person, both tests fail if max(own gi, spouse gi) exceeds the MFS standard deduction. Support is never measured directly; income ratios stand in for it.
- **Adult children.** A child or grandchild of the householder who is not in a subfamily joins unit 1 as a QC (for example a 19-23-year-old student), else as a QR if `gi` is under the cutoff, else files alone. In TY 2024, 2.3k of 4.4k sample children aged 19-23 are QCs (6.3 million weighted), 0.3k are QRs, and 1.8k file alone.
- **Subfamilies.** In the base pass, a related subfamily (for example a daughter with her own child) is its own unit headed by the subfamily reference person. Children marked as the subfamily's own (HHDFMX 24/36) are her dependents. **Routine 1** then folds the whole subfamily into unit 1 when its head could be the householder's dependent: she becomes a QC or QR, and her children follow if they qualify. **Routine 2** moves up to two of the youngest QCs between unit 1 and a filing subfamily head to spread children (EITC/head-of-household incentives). Unrelated subfamilies are always separate units.
- **Unmarried partners.**
  - A partner **with** relatives in the household (PERRP 43/46) always files alone.
  - A partner **without** relatives (44/47) becomes the householder's QR only if all three hold: the partner passes the QR income test, the householder fails it, and the householder's `gi` exceeds twice the partner's. Otherwise the partner files alone. That is 0.9 million weighted partners as QRs in TY 2024, against 8.4 million filing alone.
  - **Routine 3** can move up to two youngest QCs between the householder and a partner who heads a unit. Only children whose parent pointer names the receiving adult count. The receiver must have positive wages for partner-to-householder moves, and the partner must have positive wages for moves the other way.
- **Other secondary individuals.** Roommates and boarders always file alone. A nonrelative with relatives (PERRP 58) who qualifies as a dependent goes, in order of preference, to the partner with relatives, the highest-gi unrelated-subfamily head, the highest-gi roomer with relatives, the highest-gi non-dependent PERRP-58 person, and otherwise the householder. A nonrelative without relatives under 19 with low income becomes the householder's QC.
- **Group quarters.** Each family in group quarters forms its own unit.
- **Dependent returns.** Every dependent with nonzero `gi`, wages or self-employment income is duplicated as a single dependent return (about 11 million weighted). Filing status 5 means the filer is under 14.
- **Weights.** The return weight is the family weight of the unit head (`fmwt`); `hhwt` is the householder's household weight. CBO sums person weights (`pwt_mln`) in the kinship table.
- **Unresolved kinships.** About 70 sample dependents a year are forced to "child" when no rule applies. The roster flags them with `rel_unresolved = 1`.

## Departures from CBO's Stata, and Stata behavior reproduced on purpose

The R code has no departures in logic. The following are deliberate reproductions of Stata behavior or of CBO code quirks, plus a few mechanical differences.

**Stata semantics reproduced**
1. **Missing values compare as +infinity.** Missing pointers occur when a household has no partner, no family-j head, or no candidate head for a PERRP-58 dependent; they are `NA` in R. All comparisons involving them go through `st_eq`/`st_gt`/`st_ne`, which reproduce Stata. For example, `prtnr_tu_rel != 1` is TRUE when there is no partner, which zeroes the partner reallocation exactly as in Stata.
2. **egen max/min ignore missing values and return missing only when the whole group is missing; egen total treats missing as 0.** See `egen_max`, `egen_min` and `egen_total`.
3. **Order-dependent `replace ... if`.** Each Stata `replace` is translated in CBO's order as `d[cond, v := x]`, so later replaces overwrite earlier ones exactly as in Stata.
4. **Sort ties.** The youngest-child picks in Routines 2 and 3 break age ties by the lowest p_seq. CBO's code does the same (`sort h_seq p_seq`, keep `_n == 1`), so the result is deterministic; the reverse rule fails validation. Only in 2b (child and sibling lists, which 2c drops) does Stata's unstable `sort` leave twins' order arbitrary; we break those ties by p_seq.
5. **`merge` without `update` keeps the master's values.** In 2b, CBO's second merge of the swapped parent pointers therefore changes nothing: a mother is found only through PEPAR1 and a father only through PEPAR2. We reproduce that. Neither variable is used downstream.
6. **Stata `round(x, y)` = `y * floor(x / y + 0.5)`.**

**CBO code quirks reproduced as written**
7. **Taxable SS/RR (3a).** For a married person with an absent spouse (`a_maritl == 2`), the do-file sets `t1 = 0` twice and never sets `t2 = 0`, so `t2` stays at 44,000.
8. **Sibling "remove holes" loop (2b).** It duplicates the last sibling slot when the sibling group fills the widest array. This is harmless: 2c drops these variables.
9. **Two "heads" in one unit (4b).** A PERRP-58 dependent who is the new head's parent and fails the income test gets `tu_rel = 1` and `tu_id = 999`, then falls back to unit 1. Unit 1 then has two heads. This happens to 1 sample person in TY 2023 and 1 in TY 2024, and it is part of CBO's counts.
10. **Partner line number (4c).** It is a *sum* over all persons with a partner PERRP code. That matters only if a household has two partners; 4b asserts at most one partner *with* relatives.
11. **Main-return incomes (4e).** `farm_selfemp`, `other` and `early_dstrbns` are not zeroed for dependents, so they also flow into the main return. `ss_rr_m` (minors' SS/RR) is negated on the dependent's own return.

**CBO lines that cannot run as written, implemented by intent**
12. Two lines use a malformed `egen` call: in 4c, `egen hd_wage = max(cond(a_lineno == hd_lineno), wage, .)` and the same for `hd_tu_id`; in 4e, `egen n_dep_members = sum(cond(...),1,0)`. We implement the evident intent: the householder's wage and unit, and the count of dependents on the main return. For 4c the published tables cannot tell the readings apart. Dropping the householder-wage rule entirely changes no one's unit in TY 2022-2024 and one person in TY 2025. The 4e line affects only head-of-household status, which CBO did not publish.

**Mechanical differences (same results)**
13. 2a reads only the columns that 2c keeps; CBO reads all columns and drops the rest. Names are lower-cased as Stata's `import delimited` does. Missing variables, name collisions or non-numeric columns stop the run.
14. **2026 survey only.** 3b's check that `pothval` equals its components has two hard-coded exceptions in CBO's code (TY 2022 h_seq 66541, TY 2024 h_seq 5042). The 2026 survey has one more $1 case (TY 2025 h_seq 41295: `pothval = 1` with no components). We added it to the exception list in the same way. CBO has not run that year.
15. CBO's tabulation `display` and `tab` output is replaced by short diagnostic lines (`2a:`, `4b:` and so on) printed during the run.
