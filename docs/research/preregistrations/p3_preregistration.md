# Phase 3 pre-registration: blind Medicaid-loss test (Switch A and Switch B)

Status: **SIGNED OFF 2026-11-29 under the owner's standing condition ("if you and Neon agree on it, go ahead"): the lead and Gemini 4 Neon (independent review, then APPROVE on v2 after verifying R1-R6) agree.** Written before any Medicaid-loss outcome exists. v2 folds in Neon's required changes R1-R6 (its CBO page checks all agreed; the lead re-checked its code claims). The owner can still overrule; any change after this point is a disclosed amendment (section 7).
Governing decisions: D28 (pre-register, never refit to a held-out score), D30 (shifter rule A headline), D31 and D31a (scoring), D32 (Switch B bars the PTC only), D35 and D36r (counting), D42 and D43 (switch design and fixes). Comparator values: `choice_model/output/p3_comparators.md` (read from the PDFs). Switch code: `choice_model/R/17_switches.R` (merged at 9784329; gates in section 9).

**What this test is.** A held-out check of whether the model, with no refit, sends Medicaid losers where CBO's letters say they go. Nothing in the model was fitted to these numbers. The 61377 and 61837 letters were read for comparators only; no model output of a Medicaid-loss scenario has been computed (verified at hand-off: PROGRESS_PLAN section 0). The test is stylized: Switch A is a clean repeal of the adult expansion in 41 jurisdictions, which is not what CBO modeled in 61377 (a mix of state responses). We therefore grade SHARES of Medicaid losers, never headcounts.

## 1. Configuration (fixed before any run)

| Item | Value |
|---|---|
| Parameters | `cm_params(preset = "s14")`: beta 1.05e-3, un_debt_theta 0.030, spend_scale 1/1.1253, M4 and O4 ON, 2019 utility form, real 2026 plans, silver loading, base file v4. No other override. |
| Base calibration | `calibrate_baseline()` once per parameter set; same `base_cal` for Switch A and Switch B. |
| Schedules | `sched_base = sched_scen = applicable_pct_schedules()$current_law_2026` (D43c). The policy changes eligibility only. |
| Offers | `offers = list(mode = "none")` (D43c). Two-way offer gains wait for Phase 4; omitting them biases the uninsured share slightly UP. |
| Premium loop | `"solve"` (headline); `"fixed"` is a sensitivity. |
| Shifter rule, alpha | `"base_cell"` (rule A, D30), `alpha_rule = "base"`. |
| Year | 2026 (the only year `score_policy` supports). |
| Seeds | 20261128 for every random draw (Switch A share subset, Switch B procedural draw). |
| Switch A (headline) | `p3_switch_a()`: all ACA-expansion jurisdictions in the file, Wisconsin excluded (41), reporters-only adults untouched. |
| Switch B (headline) | `p3_switch_b(procedural_ratio = 1)`: PRIMARY composition, observable non-compliers plus an equal weighted procedural draw; screen defaults (80 hours or $580 a month; exemptions as coded). |
| Scoring call | `score_policy(base_cal, spec, include = c("state", "eval"))` so marketplace can be split by subsidy status. |
| Environment | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`; one R process at a time; run in the background with a log. |

**Count gate (run is void if any fails; tolerance 0.01M or exact rows).** `p3_switch_describe()` must return: Switch A, 41 jurisdictions, 7,353 rows, 19.24M expansion adults, 1.33M held-constant dual adults (536 rows); Switch A at `target_adult_share = 0.35`, 16 states, 2,465 rows, 6.31M; Switch B, 42 jurisdictions (the all-adult-group set, Wisconsin INCLUDED, unlike Switch A's 41), 7,429 applicable adults (19.55M), 1,770 non-complier rows (5.02M), 1,938 procedural rows (5.02M), 0.61M held-constant dual adults (236 rows). The runner also records the SHA-256 of `data/processed/base_file/asec2026_persons_v4.rds`, which must equal ea0bc39f344e54d1671a3f2b6f5ab62bcc7aac202010240459125ab705de4e01 (lead and Neon both computed it) (git-ignored; row order governs the procedural draw), `R.version` and `RNGkind()`, and logs the base Medicaid rates of non-compliers versus the procedural draw (equal eligible mass need not give equal modeled L). `tu_dis_dep` in the exemption code omits `!(dep_child %in% TRUE)`: documented as coded, not edited. If the person file or the switch code has changed since 9784329, stop and return to the owner.

## 2. Counts and statistics (definitions, so no one chooses after seeing numbers)

All from `score_policy()$coverage`, scope "total" (singles plus families, modeled population), income band `"ALL"`, `fpl_def = "fpl"` (annual MAGI FPL, primary), `unit_set = "all"`, `convention = "esi_priority"` (the primary-source count that matches how CBO reports changes, D36r). Changes are scenario minus base, millions of persons.

- L = minus the change in Medicaid/CHIP (MCD). The Medicaid loss.
- Group changes dUN, dMKT, dESI, dOFF. Conservation check: dUN + dMKT + dESI + dOFF + dMCD = 0 within 1e-6 million; a run that fails it is invalid, not graded.
- s_UN = dUN / L, s_MKT = dMKT / L, s_ESI = dESI / L, s_OFF = dOFF / L. Net totals include premium spillover to units whose eligibility did not change (D31a); directly affected units (`unit_set = "changed_only"`) are printed beside them and never substituted.
- **Marketplace split by subsidy status (person level; an HIU-level test is wrong in mixed families).** Singles: `sp$ptc > 0` on mB/mS/mG. Family members: `mem$ptc_elig_m` and the HIU's `fp$ptc > 0` on mB/mS/mG, and `mem$ptc_elig_m` and `ptc_k > 0` on SM1/SM2 (`ptc_k` recomputed as in `14_ptc_full.R:33-37`, because `fm_premiums()` does not return it). DENIED persons are identified by `S$d$ptc_barred` and `F$fam$mem$ptc_barred`, not by HIU `changed_only`. The scenario subsidy status of a denied person must be zero; the baseline split uses `base_cal$base_eval` with the same function. Gate: dMKT_sub + dMKT_unsub = dMKT within 1e-6 million. The function is written into the runner before the run and reviewed.
- Excluded from L by construction: held-constant Medicaid+ESI dual adults (A 1.33M, B 0.61M). CBO's any-source Medicaid loss would include them. Stated bound, ungraded: s_UN_any = dUN(any_source) / (L(any_source) + held-constant duals), both from the `any_source` rows.
- Derived rows: pooled 50-200 = ratio of summed band changes (50-100, 100-138, 138-200); "excluding 50-100" = ALL minus the 50-100 band, for numerator and denominator.
- Non-convergence of the premium loop is a FAILED run (void, reported as such), never a silent fall back to `"fixed"`.

## 3. Graded comparisons (D31a; only these are pass/fail)

**Switch A: s_UN against CBO's published ratios.** 61377 Table 1 (p. 7), derived: option 1 0.44 (2.4 of 5.5M), option 2 0.45, option 3 0.50, option 4 0.45; 61837 sec. 71115 (pp. 4-5) 0.46 (1.1 of 2.4M).
- PASS: 0.38 <= s_UN <= 0.56. PARTIAL: 0.32 <= s_UN < 0.38 or 0.56 < s_UN <= 0.62. FAIL: otherwise.
- Not graded: levels. The 19.24M is the weighted count of ELIGIBLE expansion adults whose eligibility is removed, not L; L (modeled enrollees, held-constant duals excluded) will be smaller, and is printed. CBO's 2.4M to 8.6M is a different, partial policy.

**Switch B: three tests, PRIMARY run only; binary pass/fail (D31a), all three needed for PASS.** Only the PTC bar (test 1) is a statement in 61837 sec. 71119 (p. 6: "none will be eligible to claim the premium tax credit"; "most people ... will become uninsured"). The 3% and 0.80 thresholds are OURS (D31a), consistent with CBO's "a few" and the derived 0.93.
1. Subsidized marketplace among DENIED persons is exactly zero (tolerance 1e-9 million). This holds by construction of `ptc_barred`; it is a code-correctness check and counts as evidence of nothing else (D43c).
2. Net unsubsidized marketplace dMKT_unsub / L <= 0.03.
3. s_UN >= 0.80 on net totals. CBO's derived share is 0.93 (5.3 of 5.7M), which is a sum of printed numbers, not a CBO statement.
Reported margins for all three, plus dMKT_unsub_denied / L beside the net figure so negative spillover cannot mask denied take-up above 3%. Net subsidized marketplace for non-denied persons (premium spillover) is reported and is NOT required to be zero.

## 4. Ungraded diagnostics (reported, never used to grade or refit)

Switch A:
- Sensitivity bracket S1-S4 below; the share-stability subset `target_adult_share = 0.35` (16 states, 6.31M adults, a 61377-like scale); reporters-only included (`include_reporters_only = TRUE`). All at the headline settings otherwise.
- s_UN with and without the 50-100% FPL band (D31; the zero-PTC gap there is a known structural difference, pre-registered, not fixed before this test).
- s_UN, s_MKT, s_ESI by band 0-50, 50-100, 100-138, 138-200, 200%+ against `alternate_coverage_rates.yml` (b363943), with the pooled 50-200 row. Gradient check (does the uninsured share move with income as in the yml?) and levels within 12 to 15 points on 100-138, 138-200, 200%+ are described, not graded (CBO's code uses only three bands, the source is undocumented, and its income concept is household earnings on a 48-week year; p3_comparators.md section (c)).
- Both counting conventions, `unit_set` "changed_only" and "unchanged_spillover", and the any-source s_UN.
- Secondary comparator, not like-for-like: Hanson et al. 2023 (Health Affairs 42(6), pp. 746-748, Exhibit 4) unwinding transitions (15.5M leave Medicaid: 6.2M uninsured, 3.2M new ESI, 1.6M nongroup, 4.6M stay on ESI as prior duals; D41a).

Switch B:
- DIAGNOSTIC run `procedural_ratio = 0` (screen only); same statistics.
- Secondary comparators: H.R. 1 sec. 44141 (CBO letter 2025-06-04 pp. 6-7: Medicaid -5.2M, uninsured +4.8M, derived share 0.92; superseded bill); CBO 59109 (p. 2: 60% of those losing federal funding stay in state-funded Medicaid, 40% uninsured); yml work-requirement rows (marketplace 0, employer 0.017 to 0.144).

## 5. Sensitivity bracket (Session 14 defaults, plus)

Run for Switch A (headline spec) and Switch B (primary); each is a separate `score_policy()` call.

| Run | Change from headline | Why |
|---|---|---|
| S1 | `shifter_rule = "donor_cell"` (MKT and OFF shifters only) | D30 bound B |
| S2 | `shifter_rule = "neutral"` | D30 bound C; its direction is NOT presumed until the deltas are printed |
| S3 | `premium_loop = "fixed"` | tests whether premium repricing drives the shares |
| S4 | Config A parameter vector via `cm_params_from_config("choice_model/config/configA.R")` (the runner prints the resolved values; they must equal prem_scale 0.89, spend_scale 0.7909, fam_segment TRUE, un_debt_theta 0.0528, beta 1.085e-3); own `calibrate_baseline()` | NewPath section 0 item 3: one end of the bracket, never a default. Offer kappas are not used (offers none). |

**Reading rule fixed now.** The HEADLINE grade comes from the primary run only. S1-S4 never change it. A headline PASS is labeled ROBUST if S1-S4 all land in PASS for the graded statistics, FRAGILE if any lands in FAIL, and otherwise "robust to partial". A headline PARTIAL (Switch A) stays PARTIAL, and is labeled FRAGILE if any of S1-S4 lands in FAIL. Switch B is binary: PASS is ROBUST if S1-S4 all pass, FRAGILE if any fails. A headline FAIL is reported as a FAIL whatever the bracket shows.

## 6. Known structural differences (pre-registered, so a miss is read correctly)

1. Two-way employer offer gains are absent (Phase 4): bias s_UN up slightly (D43c).
2. Reporters-only Medicaid adults (13.25M) are not identifiable as expansion enrollees and are untouched in the headline: bias s_UN up (D42).
3. Switch A is a clean repeal; 61377's options are a mix of state responses and partial cuts (state responses modeled in the aggregate, p. 4).
4. The 50-100% FPL zero-PTC gap: displaced enrollees keep their base-year projected income, so their credit is understated there (D31).
5. Held-constant dual adults are not moved (bound in section 2).
6. Switch B: HIU-level CSR and the `pmax(gross - ptc, 0)` step can leak slightly to a denied adult in a mixed HIU with an eligible spouse (the person-level subsidy split in section 2 handles the count, not this leak); headcount not scaled to CBO (D42 (7)); unsubsidized purchase open to the barred is an ASSUMPTION (D32 amended; 61837 p. 6 supports only the PTC bar); the statute and Wisconsin status need human verification before publication; unmodeled exemptions (students, IHS/AI-AN, medically frail, pregnancy, hardship, treatment programs) bias non-compliers up; no monthly dynamics.
7. CBO's "without health insurance" is not defined in the letters; we read it as no source (p3_comparators.md, section 5 item 5).
Direction of expected misses: items 1, 2 and 6 push s_UN (A) and the uninsured share (B) up. A high s_UN is therefore less informative than a low one.

## 7. Procedure and integrity rules

1. After sign-off, record the git hash of this file and of `17_switches.R`; the runner is `choice_model/analysis/p3_blind_run.R`, written by a programmer, reviewed by the lead and the second reviewer BEFORE it runs. No other model code may change between sign-off and the run.
2. The runner computes the section 2 statistics and writes dated CSV and markdown files under `choice_model/output/`; it prints the count gate and conservation check FIRST and aborts on failure.
3. No re-run after seeing numbers, except for a crash or a code error. A re-run is disclosed with the reason and BOTH results are reported (D28). A bug found in a switch after results are seen is reported alongside the number it replaced; the graded outcome of the original stands as the pre-registered outcome.
4. No refit, no change to any parameter, shifter, schedule or switch to move a score. A miss is a finding (D28), described with the diagnostics, not repaired.
5. Never claim a run that was not made; report timings and R process count.
6. Final write-up: pass/fail table, the section 2 statistics with the bracket, the pre-registered caveats, and what each miss would imply for Phase 4.

## 8. Questions for the second reviewer

1. Is s_UN on net totals, primary-source count, `unit_set = "all"`, the right headline statistic, given L is about 19M against CBO's 2.4M to 8.6M? Is the PASS band (0.38 to 0.56) too wide, too narrow or defensible from the four 61377 ratios and 0.46?
2. Switch B (answered by Neon: yes to both): should marketplace be required "exactly zero" for DENIED persons only, with net unsubsidized <= 3%, as written? Should the primary statistic's denominator include the procedural draw (non-complier 5.0M plus procedural 5.0M, which exceeds CBO's 5.7M)?
3. Is the reading rule in section 5 (headline from primary only; ROBUST / FRAGILE labels) acceptable, or should the bracket be graded too?
4. Any comparator or definition in sections 2 to 4 that you could verify against the PDFs and that is wrong? Verify citations yourself; do not trust this draft's page numbers.
5. Anything in the switch code (`17_switches.R`) that the protocol should pin down before the run?

## 9. Gate status at drafting

Gates passed on main at 9c02985 (test_switches, test_scenario_state, check_defaults_identity new and legacy IDENTICAL, check_projection_identity IDENTICAL): `choice_model/output/p3_gates_2026-11-28.log`.
