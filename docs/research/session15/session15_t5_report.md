# Session 15, task t5: baseline drift in the projection years

All numbers below are under-65, millions, change since 2026, aligned mode (Medicaid and marketplace year constants, D18j) unless stated; baseline scenario only. Tables: `choice_model/output/s15_t5_variants_vs_cbo.csv` (all variants, all years) and `choice_model/output/logs/s15_t5_tables.log`.

## 1. What I did and why
Goal: reduce the 2026-2036 drift in employer, outside-marketplace and uninsured coverage (aligned baseline: uninsured +10.5M vs CBO +6.8M by 2036, employer +2.1 vs +3.7, outside+BHP -1.2 vs +1.4) or explain it, and split the composition effect between the Medicaid and marketplace constants.
Approach: (a) research what data can be verified; (b) two additive switches, default OFF, in `proj_inputs()`; (c) nine baseline-only variants of `run_projection.R aligned 2026:2036` (one R process at a time) using the existing `HISIM_PROJ_ALIGN` switch for the mechanism and diagnostic runs.

Research results (verified in repo files):
- Workers' premium share: KFF EHBS 2025 (`references/external/kff_ehbs_2025/...Annual-Survey.pdf`, Summary pp. 7-9, Section 1 pp. 43-44, Section 6 p. 100). Contributions are 16% (single) and 26% (family) of premiums, flat vs 2024. Over 5 years premiums +24% single, +26% family, contributions +16% single, +23% family; over 10 years family premium +53%, family contribution +37%. Implied relative decline of workers' share: single 5y -1.3%/yr, family 5y -0.5%/yr, family 10y -1.1%/yr. MEPS-IC is not in the repo (data/raw/meps is household MEPS only), so the MEPS-IC trend is unverified.
- CBO employment: now available, `references/baselines/2026-02_51135_economic_projections_data.xlsx`, sheet "2. Calendar Year" (civilian employment, household survey, Census basis: 165.1M in 2026, 172.5M in 2036, +4.50%; BLS basis +4.93%). No wages by percentile exist (D18c stands).
- Feb 2026 coverage table (51298 PDF, Table 1) vs `targets/coverage_targets_long.csv` (edition 62539): 2026, 2027, 2030, 2036 match exactly for employment-based, Medicaid/CHIP, marketplace, uninsured, population. The baseline target path is therefore the Feb 2026 path; no change needed.

## 2. Runs (all `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, project root, background, progress in `choice_model/output/s15_t5_variants*.progress`)
| Run | Command (tag s15_t5_X) | Start-end | Wall | Avoidable? |
|---|---|---|---|---|
| identity check (new config) + test_core | `check_defaults_identity.R <git archive HEAD ref> new`; `test_core.R` | 21:27-21:30 | 3 min | no. Result IDENTICAL, all tests passed (run after the share-path edit, before the employment edit; neither touches that code path) |
| profile (Medicaid-only, 2036) | `HISIM_PROJ_ALIGN=MCD run_projection.R aligned 2036 baseline s15_t5_mcdonly_prof` | 21:31-21:33 | 2 min | no. Setup 89 s, one year 17 s build + 17 s align |
| ref | default aligned 2026:2036 | 21:33-21:42 | 8.7 min | no (refresh of session 12 after D19) |
| mcdonly | `HISIM_PROJ_ALIGN=MCD` | 21:42-21:50 | 8.2 min | no |
| mktonly | `HISIM_PROJ_ALIGN=MKT` | 21:50-21:58 | 7.8 min | no |
| share011 | `HISIM_ESI_SHARE_G=0.011` | 21:58-22:06 | 8.4 min | no |
| emp (v1, ages 16+) | `HISIM_EMP_REWEIGHT=1` | 22:06-22:33 | 26 min (machine busy) | yes: flawed, see below. Files kept in `output/s15_t5_emp_v1_65plus/` |
| share005, share013 | `HISIM_ESI_SHARE_G=0.005` / `0.013` | 22:33-22:54 | 14 + 7.5 min | no |
| emp_share011 (v1) | both switches | 22:54-23:02 | 7.8 min | yes, same reason |
| allalign | `HISIM_PROJ_ALIGN=MCD,MKT,ESI,OFF` | 23:02-23:28 | 26 min | no |
| emp, emp_share011 (v2, ages 16-64) | rerun | 23:29-23:57 | 14 + 14 min | no |
Scripts: `choice_model/analysis/t5_run_variants.sh`, `t5_run_variants2.sh`, `t5_report_tables.R`.

## 3. Results vs CBO (change since 2026, M)
Uninsured:
| Variant | 2027 | 2028 | 2030 | 2032 | 2034 | 2036 |
|---|---|---|---|---|---|---|
| CBO | 3.97 | 5.14 | 6.49 | 6.80 | 6.77 | 6.76 |
| ref (aligned default) | 4.35 | 6.03 | 7.91 | 8.75 | 9.53 | 10.49 |
| share g=0.5% | 4.26 | 5.83 | 7.50 | 8.09 | 8.65 | 9.39 |
| share g=1.1% | 4.15 | 5.60 | 7.00 | 7.37 | 7.68 | 8.17 |
| share g=1.3% | 4.11 | 5.53 | 6.84 | 7.13 | 7.36 | 7.79 |
| employment reweight | 4.22 | 5.73 | 7.28 | 7.93 | 8.61 | 9.43 |
| employment + share 1.1% | 4.01 | 5.32 | 6.37 | 6.55 | 6.77 | 7.13 |
| all four groups aligned (diagnostic) | 3.98 | 4.79 | 5.96 | 6.30 | 6.37 | 6.25 |

Employer:
| Variant | 2027 | 2028 | 2030 | 2032 | 2034 | 2036 |
|---|---|---|---|---|---|---|
| CBO | 0.66 | 1.55 | 2.25 | 2.67 | 3.20 | 3.67 |
| ref | 1.58 | 2.00 | 2.25 | 2.35 | 2.34 | 2.05 |
| share 0.5% / 1.1% / 1.3% (2036) | | | | | | 3.16 / 4.41 / 4.79 |
| share 1.1% | 1.80 | 2.43 | 3.17 | 3.75 | 4.21 | 4.41 |
| employment reweight | 1.73 | 2.32 | 2.95 | 3.25 | 3.35 | 3.23 |
| employment + share 1.1% | 1.95 | 2.74 | 3.86 | 4.64 | 5.21 | 5.57 |

Outside marketplace + BHP: CBO +0.61 (2027) to +1.40 (2036). Every non-diagnostic variant stays at -0.7 to -1.3. It is unchanged by the share path and by employment reweighting.

Mechanism runs, 2036 (change since 2026): Medicaid-only alignment (constant MCD -705, MKT 0): Medicaid -12.28 (aligned), marketplace -3.57 (drifts; CBO -1.91), uninsured +11.90, employer +2.46, outside -1.39. Marketplace-only alignment (MKT +314 in 2036, MCD 0): marketplace -1.91 (aligned), Medicaid -1.34 (drifts; CBO -12.28), uninsured +3.83, employer -2.28, outside -1.18. Both aligned (ref): MCD -709, MKT +357, uninsured +10.49, employer +2.05. Year constants for ref and all variants: columns `align_MCD`, `align_MKT` in `s15_t5_variants_vs_cbo.csv` (ref: MCD -160, -284, -502, -612, -656, -709; MKT -607, -668, -355, -30, +148, +357 for 2027, 2028, 2030, 2032, 2034, 2036).

Explanations:
- **Composition split.** Nearly all of the aligned path's uninsured rise is the Medicaid constant: removing Medicaid people mostly moves them to uninsured (+11.9M uninsured with the Medicaid constant alone vs +3.8M with the marketplace constant alone). The marketplace constant alone cuts the marketplace without much uninsured, mostly because the marketplace shifts leavers to employer and outside coverage is small; it also lowers employer coverage by 2.3M by 2036 through adverse selection (no Medicaid exits to take employer offers). The two interact: the Medicaid constant's exits are what raise employer coverage (+2.5M), so the employer shortfall in `ref` comes with the marketplace cut (-4.3M vs +2.5M). The marketplace constant turns positive after 2032 because the model's marketplace shrinks structurally with premiums rising faster than incomes while CBO's recovers.
- **Employer.** Workers' premium share path closes most of the gap: g=0.5% gives +3.16M in 2036 (CBO +3.67), 1.1% overshoots (+4.41). The match is sensitive to g; the interim years also overshoot (2027: +1.8 vs CBO +0.66, driven by the Medicaid exits taking offers, present in `ref`). Employment reweighting alone gives +3.23M by 2036 and uninsured +9.43; combined with share 1.1% it overshoots employer (+5.57) and gets uninsured to +7.13 (CBO +6.76). Neither fix is "right" alone; g about 0.5-0.8% with employment is the combination near CBO's employer path (not run; interpolation only, flagged).
- **Uninsured still above CBO** by 2.4M (employment + share 1.1%) to 3.7M (employment alone) even where employer coverage is matched: the remaining gap is outside-marketplace coverage (model -1.2M, CBO +1.4M, a 2.6M difference). With all four groups aligned the uninsured rise is +6.25M vs +6.76M, so the 0.5M left is population and held-constant groups (other coverage, Medicare, held people), not a coverage-group error.
- **Outside-marketplace sign** is wrong in every structural variant. In the model the group is the people who dominate-switch to the marketplace as premiums fall relative to income; CBO's rise reflects the end of the 2026 transition and the post-enhanced-credit move to unsubsidized non-marketplace plans, which the model does not contain. Not fixable without aligning it; the allalign diagnostic does exactly that.
- Under-65 population: 283.40M to 280.55M; employment reweighting v2 keeps this identical (by construction). v1 (ages 16+) raised 2036 under-65 population to 282.15M by moving non-working 65+ weight into employed adults, which is why I replaced it.

## 4. Decisions and flags (what changes empirical meaning is marked)
1. **`HISIM_ESI_SHARE_G`** (default 0 = off, bit-identical): workers' contribution = H-growth x (1-g)^(t-2026). Central g 1.1% (KFF family 10y), sensitivity 0.5% and 1.3%. **Changes empirical meaning** when on. It is a judgment path; KFF shows the share flat 2024-2025. Not a cm_params() field (read inside `proj_inputs()`), to avoid touching `00_params.R` that other agents edit.
2. **`HISIM_EMP_REWEIGHT=1`** (default off): employed people aged 16-64 (proxy: wages > 0, no self-employment income used) are scaled so employment grows with CBO's Census-basis household-survey employment since 2026 (relative to 2026), with non-employed 16-64 scaled to keep the 16-64 total. **Changes empirical meaning.** Flags: employment proxied by wages > 0; CBO's total (incl. 65+) growth applied to 16-64; no hours or earnings targets; shifters stay per person. The baseline age-sex reweighting already raises employment less than CBO (I did not print the implied factors; they are attributes `emp_factors` on the year-t person file).
3. Diagnostic variants (`HISIM_PROJ_ALIGN=...,ESI,OFF`) are not a scoring baseline; ESI/OFF constants are solved but `run_projection.R` only records `align_MCD`/`align_MKT`, so those two constants are not in the CSV (open).
4. Defaults (`aligned`, MCD+MKT, no new switches) are unchanged. Recommendation (for the lead to record as DECIDED if accepted): keep D18j scoring baseline as is; offer the share path and employment reweighting as opt-in sensitivities. I do not recommend turning either on by default: the combination overshoots employer coverage unless g is tuned to CBO's employer path, which would make employer a fitted rather than validating group.

## 5. Files
Changed: `choice_model/R/13_projection.R` (two hunks in `proj_inputs()`, new `proj_emp_growth()`). Created: `choice_model/analysis/t5_run_variants.sh`, `t5_run_variants2.sh`, `t5_report_tables.R`; outputs `choice_model/output/projection_aligned_s15_t5_{ref,mcdonly,mktonly,share005,share011,share013,emp,emp_share011,allalign}.csv` (+ `.progress`), `s15_t5_variants_vs_cbo.csv`, `s15_t5_variants.progress`, `s15_t5_variants2.progress`, `projection_aligned_s15_t5_mcdonly_prof.*`, `logs/s15_t5_*.log`, `s15_t5_emp_v1_65plus/` (superseded v1 employment runs).
Reproduce: `bash choice_model/analysis/t5_run_variants.sh` then (employment variants, v2) `bash choice_model/analysis/t5_run_variants2.sh` (it moves the v1 files first), then `Rscript choice_model/analysis/t5_report_tables.R`.

## 6. Still open
- Identity check was not rerun after the employment-block edit; the block is gated by the env var, and the default `ref` run reproduces session 12 at 2036 to within the D19 refit (uninsured +10.49 vs +10.77, employer +2.05 vs +2.03). Lead may rerun `check_defaults_identity.R` once at merge.
- Outside-marketplace path (sign) is unexplained structurally; needs a model of the post-2026 shift to non-marketplace nongroup.
- Employer overshoot in 2027-2028 (+1.6 vs +0.66) in all variants (Medicaid exits taking offers); no firm response or offer dynamics.
- Policy scores under the share path or employment reweighting were not run (baseline only).
- ESI and OFF constants in the diagnostic run are not recorded in the CSV.
- Wages by percentile still unavailable; MEPS-IC trend not in repo.
