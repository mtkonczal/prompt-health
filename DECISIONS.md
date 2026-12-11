# Decisions in force (`DECISIONS.md`)

Only rulings that still bind. Superseded and historical rulings (D3, D7-D8, D11, D17, D19-D27, D29, D35, D38-D39, D41-D47, D49-D55, D62, D65, D67-D69, D71) are in [the full log](docs/archive/logs/DECISIONS_D1-D73_full_2026-12-07.md). IDs are unchanged, so older docs still resolve.

## Process

| ID | Ruling | Source |
|---|---|---|
| D79 | **Data staging and external review (Owner, 2026-12-09).** Use the staged 2025 CPS ASEC for the Phase 3 expiration backcast and the reweighted 2026 ASEC bridge for sensitivity. Stage public 2025 MEPS-IC Series VII, I, and V for firm calibration. Seek a small think-tank or Hill technical review before a foundation pitch. | [Decision 7 implementation](rebaselining/source-checks.md#decision-7-implementation) |
| D80 | **Phase 3 validation scope (Owner, 2026-12-10).** Gate 2 covers the 2025–2026 enhanced-credit expiration, a vintage-flagged silver-loading exercise on staged statutory current law, and a conditional Medicaid unwinding diagnostic. Mark the ARPA backcast `DEFERRED_BY_D80` until there is a model-ready pre-ARPA vintage. Defer §71302 to Phase 4 Workstream D and omit below-100% FPL enrollment from the expiration grading. In the expiration exercise, treat metal shares as confounded diagnostics. | [Phase 3](rebaselining/prompt-rebaseline-03-calibration-and-backcasts.md) |
| D81 | **Prospective validation (Owner, 2026-12-10).** Replace 2027 open enrollment selections in Gate 6 because the selection period is already underway. Immediately after locking Tier 1, preregister mid-2027 Marketplace effectuation against the CMS Early 2027 snapshot and June individual-market enrollment against KFF's insurer-filing analysis. Also preregister early-2027 Medicaid work-requirement impacts for early implementers, using the existing `17_switches.R` and grading against CMS Medicaid and CHIP monthly enrollment releases. | [CMS PY2027 enrollment calendar](https://www.cms.gov/newsroom/fact-sheets/plan-year-2027-marketplace-plans-prices-fact-sheet-0) |
| D82 | **Phase 3 firm-size crosswalk (Owner, 2026-12-10).** Use 2022 Census SUSB employment shares to aggregate PROMPT predictions into the employer study’s size bins. Retain the three proposed offer slopes and verify their local identification before locking the fit. | [Tier 1 source audit](docs/research/designs/phase3_tier1_source_checks.md) |
| D82a | **Amended Phase 3 Tier 1 gate (Owner, 2026-12-10).** Retain D82's employer crosswalk and three offer targets. Fit one shared 2021 beta and three offer slopes. Fix unsecured-debt theta at 0.025 and both Marketplace nest parameters at 0.50. Supersede D83's pool pin and report modeled R_base beside the CMS incurred ratio 0.8420 as a diagnostic. Require CommCare [−27%, −24%], a Tebaldi response within 1.0 pp of −5.684050443551579%, and an absolute response for ages 26–37 greater than for ages 56–64. The target weights are frozen national baseline Marketplace enrollment in the five registered age bins from the d28c70a diagnostic. Retain the $120 nominal per-member shock and national scope because the diagnostic did not recommend adopting the isolated FPL or CPI sensitivities. Apply the registered stop rule, then lock and preregister Tier 2 and prospective validation on a pass. | [Tier 1 amendment](docs/research/preregistrations/tier1_fit_decisions.md#december-10-amendment-under-d82a) |
| D83 | **Original Tier 1 pool proxy (Owner, 2026-12-10, superseded by D82a).** The first fit pinned the full model pool ratio to 1.0267 as a calibration proxy. The URRT numerator is allowed claims and the premium data are 2024 experience in PY2026 filings. The fit used the full model ratio including mixed ESI–Marketplace families. | [Tier 1 source audit](docs/research/designs/phase3_tier1_source_checks.md#r0-formula-and-mixed-family-scope) |
| D78 | **Recommendations adopted (Owner, 2026-12-09).** Adopt memo decisions 1–6: archive frozen presets, promote 2021 log utility with SCF wealth caps and exact employer CV, use statutory drift with CBO alignment for comparisons, apply D77, build HealthCare.gov rating areas in v0.2 and defer full SBM rates, and include an employer-open public option. Cancel the archived v0.1.10 score batch. Maintain one fixture for the locked v0.2 default and replace it only by a recorded owner decision. | [Owner decisions](rebaselining/prompt_rebaselining.md) |
| D77 | **Voluntary ESI waivers (Owner, 2026-12-09).** Default employer-funded cash-out to 0% on voluntary waivers of a still-offered plan. Account for employee pretax payroll deductions separately. Retain the firm offer-change pass-through convention and use 50% and 100% as voluntary employer cash-out sensitivities. | [Phase 1](rebaselining/prompt-rebaseline-01-foundation.md) |
| D76 | **v0.2 rebaseline (Owner, 2026-12-09).** On `v0.2-rebaseline`, the rebaselining memo governs the four phases and supersedes conflicting legacy requirements. Archive `main` as `archive/v0.1.10-d72` and replace legacy bit-identity requirements on the new branch with the memo's verification and validation gates. | [Rebaselining memo](rebaselining/prompt_rebaselining.md) |
| D74 | **Governance (Owner, 2026-12-07).** Keep active tasks in `PROJECT_STATE.md`. Pre-register held-out outside comparisons and policy scores for reporting. Label unregistered diagnostics exploratory and do not use them to tune parameters. The owner makes rulings. Every open gate states what closes it. D76 and D78 replace the archived gate rules on the rebaseline branch. | This file |
| D75 | **Model versions (Owner, 2026-12-07).** PROMPT v0.1.9 = `s14`; archived v0.1.10 = `d72`. Every reported result names its version. D76 authorizes the archive tag and begins preparation for v0.2. | `PROJECT_STATE.md` |
| D28 | Never refit to a held-out score. Pre-register mechanism expectations before scored runs (scope narrowed by D74b). Report misses. | `AGENTS.md` |
| D66 | Identity references: `ident_legacy`/`ident_new`/`projid` at `a6a3986`; `test_params.R` anchored at `aa74f84`. | `choice_model/ops/run_gates.sh` |

## Inherited model specification and archived `d72` reference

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
