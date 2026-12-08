# Phase 5 Governance: External Reviewer Briefing Package (OUTLINE DRAFT, 2026-12-06)

**Purpose.** `docs/NewPath.md` section 7, item 5 requires one paid outside review (a microsimulation modeler with CBO, Urban, or JCT experience, or a marketplace actuary) of the public methods note and the first estimate. This file is the outline of the package sent to that reviewer. It states what the model is, what it has and has not been tested against, how estimates are bracketed, and what is still open. It is written so a reviewer can spend their few days on judgment, not on reconstruction.

**Status.** Outline. Sections marked "to fill" wait on Step 2 (D34 scorecard), the human statute audit (`p5_governance_statute_checklist.md`), and the human code review (`p5_governance_code_review_checklist.md`). Nothing here is a publishable estimate: D34 bars public release and publishable dollar tables until the above-400% FPL entrant mix and PTC cost overshoot are resolved or bounded.

---

## 1. What PROMPT is

- An experimental U.S. health insurance microsimulation for people under 65, built as a replica of CBO's HISIM2 from CBO's released 2019 SAS code segments, the 2019 and 2021 methodology decks, and CBO working papers (`hisim2_spec/README.md`, `hisim2_spec/01_household_choice.md`). CBO publishes no parameter values (spec s. 8), so every parameter is either sourced or labeled ASSUMPTION (`choice_model/R/00_params.R:5-10`).
- Base year: calendar 2026, static. Projection: 2026-2036 (`choice_model/R/13_projection.R`).
- Plan of record: `docs/NewPath.md`; rulings: `DECISIONS.md` (D1-D68 at drafting); current state: `PROJECT_STATE.md`.

## 2. Scope statement (NewPath section 7, item 4)

Every report must print this statement.

**In scope (with the conditions in NewPath section 7, module table):**

| Module | Policy class | Condition before publication |
|---|---|---|
| A | ACA marketplace subsidy schedules (restoring enhanced credits, 400% cliff redesigns, CSR changes, indexing) | Coverage after the statute audit; dollar costs only after D34 closure |
| B | Universal Medicaid/CHIP for children (S. 5037 Stage 1) | Crowd-out bracketed explicitly against outside literature, not reported as a point estimate |
| C | Medicare buy-in for ages 55-64 | Conditional grid; employer group repricing, Medicare-secondary-payer rules, and early retirement disclosed as unmodeled |
| D | Public options | Strictly a 4-axis conditional grid (premium discount, public-plan preference, risk pool, employer access), following CBO 57020 |
| E | Universal Medicaid for young adults to 25 | Later (Pass 2); Route S (`R/21_nondep_par.R`) exists as a diagnostic only |

**Out of scope (cite outside estimates):** work requirements and procedural disenrollment; immigrant sub-status rules; special enrollment period and verification paperwork rules (NewPath section 7, item 4; CBO also models these outside HISIM2). ICHRA and ESI tax-exclusion caps (D33). Note: the Phase 3 Switch B (P.L. 119-21 sec. 71119) was a validation device for the coverage logic given CBO's denial count, not a work-requirements scoring module.

## 3. Architecture summary (one page in the package)

1. **Base file** (`base_file/`): CPS ASEC 2026 persons; CBO-style HIUs (`base_file/R/03_hiu.R`, D2) and tax units; taxes, ACA MAGI, and Medicaid/CHIP/PTC eligibility from PolicyEngine-US 2.153.8 (`base_file/policyengine/requirements.txt:1`, D6) for coverage year 2026 on calendar-2025 incomes, not uprated (`base_file/R/06_taxes_eligibility.R:18-24`); 16-state health spending distributions (D1); Medicaid reporting adjustment (D5); reweighting to CBO's Social Security area under-65 population (D4); CMS marketplace calibration (base file `v4`, D9). Base file `v5` is being evaluated in Step 2.
2. **Household choice** (`choice_model/R/02`-`09`): singles, nested logit over 9 alternatives (`03_singles_data.R:24`); families, generalized nested logit over 26 alternatives, CBO's 20 plus 6 `SMk` alternatives added for the 2023 family-glitch rule (`08_family_utility.R:38-39`). Default utility: 2019 linear CARA form; 2021 expected log utility behind `utility_form = "2021"` (D10). Shifters calibrated so base-year coverage fits exactly by cell (spec s. 8; `05_calibrate.R`, `09_family_calibrate.R`).
3. **Premium loop** (`10_premium_loop.R`): nongroup risk-pool repricing with silver-only CSR loading (D11, D17).
4. **Employer offers** (`11_employer_offers.R`, `18_esi_contrib.R`): offer response with logit coefficient `kappa` on coworkers' willingness to pay; Phase 4 upgrades (T2a-T2d) merged OFF, bundled in the `p4` preset (Step 2).
5. **Scenario engine** (`16_scenario.R`): `calibrate_baseline()`, `build_scenario_state()`, `score_policy()`.
6. **Federal ledger** (`18_ledger.R`, D48): PTC outlays vs. revenue reductions, Medicaid/CHIP federal outlays by group (CBO 62539 Tables A-1/A-2), a separately labeled ESI tax-exclusion offset, and a calendar-to-fiscal converter.
7. **Policy modules** (`20`-`26`): MediKids, nondependent 19-25 (Route S), public option (two tiers), Medicare Buy-In at 55. All default OFF.
8. **Presets** (`choice_model/config/`): `s14` (default, D19), `configA` (analysis-only bracket end, D29), `p4` (Step 2 employer preset, uncommitted at drafting).

## 4. How the model is calibrated, and what that implies for validation

- Base-year coverage fits by construction (exact shifter calibration), so the base year is not a test (`05_calibrate.R:9-11`).
- `beta` (1.05e-3), `theta` (0.030), and the permanent and temporary offer `kappa` (2.45e-4, 9.75e-5) were fitted to CBO 60437 (permanent enhanced credits) and S.3385 (temporary extension) plus an insurer loss ratio target (`00_params.R:91-99`, `:128-134`, `:290-301`; D17, D19). **The aggregate enhanced-credit coverage response is therefore largely in-sample** (D34 rationale) and must not be presented as validation.
- D28: no refit to a held-out CBO score; pre-register mechanism and direction before any scenario run.

## 5. Validation record

| Test | Comparator | Result | Source |
|---|---|---|---|
| Phase 3 Switch A: stylized clean repeal of ACA adult expansion | CBO 61377 Table 1 and 61837 sec. 71115 derived ratios (0.44-0.50); PASS band 0.38-0.56, PARTIAL 0.32-0.38 or 0.56-0.62 | **FAIL**: `s_UN = 0.634` (share of lost Medicaid enrollees who become uninsured) | D45; `docs/research/results/p3_blind_A_20261129_002653.md:7`; protocol `docs/research/preregistrations/p3_preregistration.md:39-43` |
| Phase 3 Switch B: P.L. 119-21 sec. 71119 denial with PTC bar | Three tests: denied subsidized = 0 (code check only); net unsubsidized marketplace / L <= 0.03; `s_UN >= 0.80`. The 0.03 and 0.80 thresholds are the project's own (D31a), not CBO statements | **PASS**: 0; 0.0135; `s_UN = 0.880` | D45; `docs/research/results/p3_blind_B_20261129_002655.md:7`; protocol `p3_preregistration.md:45-51` |
| Insurer loss ratio | URR PUF 2024 experience 1.03 | Base pool R0 1.035 at `theta = 0.030` (a calibration target, not a test) | `00_params.R:128-134` |
| Switch A decomposition | n/a | Overshoot traced to the 50-100% FPL zero-credit gap (pre-registered structural difference, D31) and reporters-only adults, then the employer channel | `docs/research/designs/p4_design.md:6` |

Reviewer should be shown the Switch A FAIL prominently. No parameter was refit after it (D45).

## 6. Sensitivity bracket protocol (NewPath section 7, item 3)

Every published estimate must:

1. **Round** coverage to 0.1M and premiums to 1 percentage point.
2. **Report a range** spanning at least:
   - **Session 14 vs. Config A parameter vectors.** `s14`: `choice_model/config/s14.R` (preset defaults). `configA`: `choice_model/config/configA.R` (`prem_scale = 0.89`, `spend_scale = 0.790900`, `fam_segment = TRUE`, `un_debt_theta = 0.0528`, `beta = 1.085e-3`, `offer_kappa = 2.304e-4`, `offer_kappa_temp = 5.173e-5`).
   - **`beta` +/-20%.** On `s14`, `beta = 1.05e-3` (`00_params.R:99`), so the arms are 0.84e-3 and 1.26e-3, with shifters recalibrated at each value. (To fill: confirm whether `theta` and `kappa` are held or refit in these arms; D28 favors holding them and saying so.)
   - **Curvature check with `utility_form = "2021"`** when scoring 400% cliff bills: `beta_2021 = 27`, `un_debt_theta_2021 = 0.10`, `log_cons_floor = 1000` (`00_params.R:63`, `:74`, `:76`). Limits the reviewer must know: scenario states and the employer offer module run only under the 2019 form (`16_scenario.R:225`, `:490`), and the Medicare Buy-In module is 2019-only (`26_medicare_buyin.R:505`), so 2021 runs are offers-off diagnostics.
3. **Show the nearest CBO-scored analog** side by side in the same release (for example CBO 60437 and S.3385 for enhanced credits).
4. **Trace to a tagged commit and a config file**, no environment variables. `cm_params()` reads no environment variables (`00_params.R:24-25`), but the legacy shim `cm_params_from_env()` (`00_params.R:752-799`) is still called by older runners (for example `choice_model/run_combined.R:16`). Published runs must use `cm_params()` or `cm_params_from_config()` only.

## 7. Current diagnostic estimates (NOT publishable; D34)

To fill from `PROJECT_STATE.md` section 1 at send time, each with its results memo, pre-registration, and the D28 addendum where one exists (MediKids Phase A/B was ruled post-hoc, D64). At drafting the package would point to: MediKids Stage 1 and full bill (`reviews/2026-12-01_neon_review/03_open_decisions_medikids.md`), Public Option (being rebuilt as a plan people choose; `docs/research/designs/public_option_choice_design.md`), Medicare Buy-In at 55 and its credit-peg arm (`docs/research/results/mbi_55_results.md`, `mbi_55_peg_results.md`).

## 8. D34 closure status (Step 2, D69)

D34 is open; no dollar table is publishable. Against CBO 60437 (about `3.4M` entrants below 400% FPL, `3.5M` above, `$34B-$38B/yr`), the Step 2 candidate (`v5` base file + `p4` employer preset) gets above-400% entrants to `3.29M` but overshoots below-400% entrants (`4.34M`) and PTC cost (`$54.7B`). The count gain comes from employer offer drops that rise when the OEP trim reweights the base marketplace, a channel not yet decomposed. The `2021` log-utility form brings cost to `$34.3B` only by cutting entry at all incomes (`4.27M` total entrants); credit per above-400% entrant rises 28%. The untouched lever is the flat worker-contribution firewall above 400% FPL. Source: `docs/research/results/step2_v5_p4_d34_results.md`.

## 9. Known open issues (to show the reviewer)

1. **D34 entrant mix and cost.** Before Phase 4, Session 14 put about 4.6M of enhanced-credit marketplace entrants below 400% FPL vs. CBO 3.4M and 1.7M above vs. CBO 3.5M, with above-400% credits per head 1.7x-2.1x too high and aggregate federal cost 30-45% above CBO (`docs/NewPath.md` section 6). Step 2 status goes in section 8.
2. **Switch A FAIL** (section 5); 50-100% FPL zero-credit gap for displaced Medicaid enrollees (D31).
3. **D37a: ECD1 (child on family ESI with Medicaid secondary) uncalibrated**; D37b dual imputation in the base file; T3d shifter did not close it (D55). MediKids reports ECD1 as a low-to-high range (D60).
4. **Spending level stand-in.** `spend_scale = 1/1.1253` undoes the D1 level scalar as a labeled stand-in for HISIM2's plan-generosity adjustment (`00_params.R:252-267`, D1).
5. **Reporter override.** Lawfully present people reporting subsidized coverage (or with CMS-mapped projected income in 100-400%) are credit-eligible regardless of offer or Medicaid rules (`00_params.R:199-218`). A modeling device, not a rule.
6. **Incomes not uprated** from 2025 to 2026 in the PolicyEngine run (`base_file/R/06_taxes_eligibility.R:18-24`), deferred again in Step 2 to protect the PolicyEngine cache.
7. **Nondependents 19-25 on parents' ESI held constant** (Pass 2 not built; `03_singles_data.R:5-17`); Route S is diagnostic.
8. **MediKids Stage 1 adult (19+) uninsured rise of +0.27M** (parents 26-64) not yet decomposed (Step 3).
9. **Medicare Buy-In:** no employer offer response and no induced utilization yet (Step 4); results diagnostic only (D65, D68).
10. **Employer-side simplifications:** flat worker contributions by default (T2b merged OFF); affordability tested on the average contribution, not the lowest-cost self-only option; minimum value not tested.
11. **Medicaid federal costing** uses national average per-enrollee federal outlays and national FMAPs; no state-specific FMAPs (`18_ledger.R:21-26`); CHIP program type is a proxy (`18_ledger.R:63-72`).
12. **Statute audit and code review** not yet done; flagged items are in the two companion checklists (for example, the employee-plus-one firewall inconsistency, the embedded family MOOP, state age curves, and unit tests absent from the gate suite).
13. **Seed and draw noise:** family OOP uses 100 draws per HIU with a fixed seed (`00_params.R:239-240`); base-file dual draw noise was benchmarked for MediKids (D63).

## 10. Package contents (files to send)

- This briefing; the public methods note (to be written); the first estimate's results memo, its pre-registration (`docs/research/preregistrations/`), and its config file and commit tag.
- `hisim2_spec/01_household_choice.md`, `02_employer_offers.md`, `03_base_file_inputs.md`.
- `docs/NewPath.md`; `DECISIONS.md`; `PROJECT_STATE.md`.
- Completed `p5_governance_statute_checklist.md` and `p5_governance_code_review_checklist.md`.
- Phase 3: `p3_preregistration.md`, `p3_blind_A_20261129_002653.md`, `p3_blind_B_20261129_002655.md`.
- Prior internal review: `reviews/2026-12-01_neon_review/00_INDEX.md` and `01_code_audit.md`.
- Gate evidence: `choice_model/ops/run_gates.sh` output (`rc.txt`, identity lines) for the tagged commit.

## 11. Questions for the outside reviewer

1. Is the 2019 linear utility with calibrated shifters adequate for the policy classes in section 2, or should the 2021 form be the headline for any of them?
2. Given that the coverage response to enhanced credits is in-sample, what out-of-sample evidence would they require before trusting coverage estimates for 400% cliff redesigns?
3. Is the employer offer model (one `kappa` per permanent/temporary horizon, coworker WTP) defensible for Medicaid expansions to children and for a Medicare buy-in?
4. Is the federal ledger's PTC outlay/revenue split rule (credit offsets liability first, `18_ledger.R:34-41`) and the labeled ESI offset adequate for a think-tank release?
5. Are the sensitivity brackets in section 6 wide enough, and what other bracket would they add?
6. For MediKids: is bracketing crowd-out against outside literature, rather than reporting the model's extrapolated shifter, the right presentation?
7. What would they want disclosed on the first page of every report?
