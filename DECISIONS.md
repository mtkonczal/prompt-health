# Decisions in force (`DECISIONS.md`)

Only rulings that still bind. Superseded and historical rulings (D3, D7-D8, D11, D17, D19-D27, D29, D35, D38-D39, D41-D47, D49-D55, D62, D65, D67-D69, D71) are in [the full log](docs/archive/logs/DECISIONS_D1-D73_full_2026-12-07.md). IDs are unchanged, so older docs still resolve.

## Process

| ID | Ruling | Source |
|---|---|---|
| D74 | **Governance slimmed (Owner, 2026-12-07).** (a) `PROJECT_STATE.md` is the single source of truth for the finish line and next tasks; `path.html` is the owner's view of the same plan; NewPath archived. (b) D28 pre-registration applies to held-out tests against outside scores and to policy scores meant for reporting. Diagnostics may run without pre-registration, labeled exploratory, and never feed a parameter change. (c) Routine gates cover the `d72` default (`GATE_SCOPE=current`); frozen presets (`s14`, `p2`) are checked with the full suite before a release or re-baseline. (d) AI reviewers advise; only the owner rules. (e) Every open gate states a stop rule: what result closes it. | This file |
| D75 | **Model versions (Owner, 2026-12-07).** PROMPT v0.1.9 = `s14`; **v0.1.10 = `d72`** (current). All 0.1.x versions iterate on the Thanksgiving 2026 build; a change to the default preset or fitted parameters bumps the last number. First release is 0.2 or 0.3. No git tags until then (overrides D74c tagging). Every reported result names its version. | `PROJECT_STATE.md` |
| D28 | Never refit to a held-out score. Pre-register mechanism expectations before scored runs (scope narrowed by D74b). Report misses. | `AGENTS.md` |
| D66 | Identity references: `ident_legacy`/`ident_new`/`projid` at `a6a3986`; `test_params.R` anchored at `aa74f84`. | `choice_model/ops/run_gates.sh` |

## Model specification (`d72` default)

| ID | Ruling | Source |
|---|---|---|
| D73 | Default preset `d72`: `s14` + per-member family tier constants; `beta 8.295e-4`, `un_debt_theta 0.02552`, `offer_kappa 1.695e-4`, `offer_kappa_temp 6.744e-5`. Fit targets: 60437 permanent ePTC insured `+3.4M` and employer `-3.5M`; S.3385 temporary employer response; `R0`. `s14`, `p2`, `p4s14` frozen. Pre-D73 results are old-spec. | `docs/research/results/d72_member_joint_refit_results.md` |
| D72 | Family tier constants per member (`fam_tau_scale = "member"`); joint refit of all four parameters. | `docs/research/results/step2c_family_tau_size_results.md` |
| D40 | The 60437 `+3.4M` target averages in a zero-effect year; steady state is about `+3.6M` to `+4.0M`. Disclose; target not changed (owner). | `references/reading_notes/SYNTHESIS.md` |
| D10 | 2019 linear utility is default; 2021 log utility (`HISIM_UTILITY_FORM=2021`) is a sensitivity. | `choice_model/R/04_utility.R` |
| D12 | Separate permanent and temporary employer-offer `kappa`. | `choice_model/R/11_employer_offers.R` |
| D13-D14 | CMS PY2026 plan prices and designs; silver loading on. | `choice_model/data_build/exchange_puf_2026.R` |
| D70 | No OEP trim in any headline run; `v4` base is headline, `v5_notrim` is a structure sensitivity. | `docs/research/results/step2b_oep_trim_decomp_results.md` |

## Base file and accounting

| ID | Ruling | Source |
|---|---|---|
| D1 | Health spending: NHEA PHC + MEPS by group, scaled to `$6,700`; choice model undoes the scalar (`spend_scale = 1/1.1253`). | `base_file/README.md` |
| D2 | HIU rules implemented explicitly (CBO's unpublished). | `base_file/R/03_hiu.R` |
| D4 | Reweight CPS to CBO Social Security area under-65 population (283.4M in 2026). | `base_file/R/10_reweight.R` |
| D5 | Medicaid reporters treated as eligible; `medicaid_weight = 100`. | `base_file/R/09_medicaid_adjust.R` |
| D6 | PolicyEngine replaces TAXSIM; cache keyed on MD5 of `06_taxes_eligibility.R`. | `base_file/policyengine/README.md` |
| D9 | `v4` CMS income/age/state marketplace calibration (improper-enrollment caveat). | `base_file/R/11_marketplace_adjust.R` |
| D36r | Baseline levels count any source; legislative changes compare on CBO's ESI-priority primary-source count. | `docs/research/results/p3_dual_convention.md` |
| D48 | Federal ledger in `score_policy()$ledger`: PTC outlay/revenue split, Medicaid/CHIP change-only, labeled ESI exclusion offset, CY-to-FY. | `docs/research/results/p4_t1_gates_2026-11-29.md` |
| D64 | MEPS-IC 2025 EE+1 ratios (`0.653` contribution, `0.681` premium) when `esi_ee1_tier = TRUE`. | `docs/research/preregistrations/p5_medikids_phase_ab_addendum_2026-12-02.md` |

## Release and scope

| ID | Ruling | Source |
|---|---|---|
| D30-D34 | Rule A headline; ICHRA and exclusion caps out of scope; no publishable dollar tables until the above-400% entrant mix and PTC cost overshoot (D34) are resolved or bounded. | `docs/research/designs/p2_design.md` |
| D34c | **D34 closed as bounded, not resolved (Owner, 2026-12-07).** At CBO's June 2024 inputs with `beta`/`kappa` refit, the model still has too many below-400% entrants and too few 400%+ entrants with too-large credits; gross cost lands near CBO's through partly offsetting gaps. These are stated limitations, reported as a documented disagreement with CBO's projection (the PY2024 CMS stock shows fewer 400%+ enrollees than the model, and CBO projects more), not refit. No further D34 diagnostics. Dollar tables may be published with these limitations stated. The baseline-alignment arm (reviewer's dissent) runs as the first step of the path work. | `docs/research/results/vintage60437_static_results.md` |
| D45 | Validation record: Phase 3 blind test, Switch A (expansion repeal) FAIL `s_UN 0.634` vs `0.38-0.56`; Switch B (work requirements) PASS `0.880`. | `docs/research/results/p3_blind_A_20261129_002653.md` |
| D56-D61 | MediKids targets S. 5037 as written; Stage 2 via Route S; `ECD1` reported as a range. Parked. | `docs/research/designs/p5_medikids_stage2_design.md` |
