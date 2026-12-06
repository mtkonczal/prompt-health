# NewPath: Execution Plan for the HISIM2-Grounded Policy Microsimulation

Handoff specification for the next programmer AI working on `cracking_HISIM2`, written 2026-11-27 (post-session 15d, commit `aa74f84`). This document supersedes `second_next_steps.md`.

## 0. Strategic Pivot and Unanimous Panel Decision

Earlier sessions tried to reverse-engineer exact CBO HISIM2 outputs by tuning four free behavioral parameters (`beta`, `theta`, permanent `kappa`, temporary `kappa`) against CBO's enhanced-PTC letters (`60437`, `S.3385`). On 2026-11-27, a five-AI review panel (Claude Opus 5.5 in Herdr pane `reviewer`, plus Gemini 4 Neon, Hydrogen, Carbon, and Argon in `/swarm`) audited the codebase and reached a unanimous verdict (`panel_of_AI_signoff.html`, `hisim2_assessment_memo.html`):

1. **New goal:** Build a credible, transparent, HISIM2-grounded national microsimulation that Mike Konczal's think tank can run in-house across upcoming 2027-2028 healthcare proposals (restoring enhanced PTCs, ACA cliff/CSR redesigns, universal child Medicaid to 18, a 55-64 Medicare buy-in, and conditional public-option scenario grids). Exact CBO replication is no longer the sole objective; CBO's published scores are now **held-out analog checks**, not targets to keep refitting against.
2. **Stop the ePTC refit loop now.** Four free parameters off one subsidy margin cannot identify CBO's private internals and are producing waterbed distortions.
3. **Keep Session 14 as the default; reject Config A as default.** Code inspection (`choice_model/R/03_singles_data.R:151,162` and `07_family_data.R:117`) showed Config A's `0.89` vintage scale cuts *all* U.S. medical spending by 11% (including employer plans and the uninsured) to fix a marketplace-only 2026 rate jump, while leaving deductibles, out-of-pocket maximums, and ESI contributions in 2026 dollars. Treat Config A's parameter vector (`theta = 0.0528`, `offer_kappa_temp = 5.17e-5`) strictly as one end of a sensitivity bracket, not a default.
4. **Execute in strict order:** Cleanup and `v0.9` freeze -> decouple family scenario state -> blind Medicaid-loss reverse test -> fix above-400% entrant mix and federal fiscal ledger -> human statute/code audit and paid outside review -> 2027-2028 policy modules.

---

## 1. Required Reading Order (Before Touching Any Code)

Read these files in order so you do not repeat solved diagnostics or re-introduce bugs:

| Priority | File | Why you need it |
|---|---|---|
| 1 | `hisim2_assessment_memo.html` (all three tabs, especially `#technical` and `#roadmap`) | Current technical audit, verified scorecard, firm-model mechanics, and 2027-2028 policy readiness map. |
| 2 | `panel_of_AI_signoff.html` (`#overview` and `#verdicts`) | Exact code catches from all five AIs (including `mem$pub` hard-baking, 1-homogeneous projection speedup, one-way offer drops, missing employer ESI premiums/FICA, and Opus 5.5's 10-point publication bar). |
| 3 | `PROGRESS_PLAN.md` (§0 latest handoff, §6 decisions D1-D29) | Authoritative state, parameter history, and empirical-meaning flags. |
| 4 | `PROJECT_STORY.md` | Concise narrative of what is exact, fitted, held out, and soft. |
| 5 | `choice_model/output/session15b_t7a_report.md` and `session15b_t7c_report.md` | Exact root causes of the above-400% entrant mix (`t7a`: 2.6M uninsured/outside pool cap, 92M ESI firewall) and the mechanical `pub`-child ESI-to-Medicaid jump (`t7c`). |
| 6 | `references/score_matching_inventory.md` and `references/other_model_estimates.md` | CBO 61377 and `US-CBO/medicaid-labor-supply-model` Medicaid-loss allocation rates (lines 69-103), plus Urban HIPSM / KFF / CMS comparators. |
| 7 | `hisim2_spec/02_employer_offers.md` and `references/single_payer_public_option/57020_public_option_nongroup_design_2021-04.pdf` | Reference specs for Phase 4 (employer channel) and Phase 5 (public option benchmark-SLCSP mechanics). |
| 8 | Core R modules: `choice_model/R/00_params.R`, `03_singles_data.R`, `07_family_data.R`, `08_family_utility.R`, `09_family_calibrate.R`, `10_premium_loop.R`, `11_employer_offers.R`, `13_projection.R`, `14_ptc_full.R`, `15_transition.R`, `choice_model/run_projection.R`, `choice_model/analysis/t9_prelude.R` | The exact code you will clean up, decouple, and extend. |

---

## 2. Mandatory Ground Rules and Machine Constraints

All rules below are non-negotiable:

- **Thread pinning and RAM limit:** Always prefix R runs with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`. Run at most **2 to 3 R processes concurrently**; this 16 GB machine swaps heavily above 3 workers. Profile a single calibration/run before launching any grid or multi-year sweep, and run jobs over 2 minutes in the background with a log/progress file.
- **Bit-identity guard:** Any plumbing or API refactor must leave Session 14 PTC outputs bit-identical. Verify before and after with:
  ```bash
  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_core.R
  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_generosity.R
  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_generosity_csr.R
  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_transition.R
  ```
  And check `choice_model/tests/check_defaults_identity.R` against a `git archive` reference commit before changing any shared model file.
- **Do not edit `base_file/R/06_taxes_eligibility.R` (even comments)** without explicit owner sign-off. Its md5 hash keys a 35-minute PolicyEngine-US cache (`base_file/R/06b_pe_cache.R`).
- **Never run R inside `references/code_releases/github/*`.** Those clones have `.Rprofile` files that bootstrap `renv`. Read files there only.
- **Do not touch the MEPS side project** (`scratch/meps_explainer/*`, `MEPS_explainer.html`), and keep it out of `PROGRESS_PLAN.md` and `timeline.md`.
- **Pre-registration (D28):** Before running any held-out validation or policy test, write down the configuration, comparator, and success thresholds in advance. Never move a held-out score into a fit mid-run, and disclose any post-hoc change alongside the number it replaced.
- **Primary-source constants only:** Never quote statutory IRS/HHS/CMS constants (applicable percentages, poverty guidelines, affordability thresholds, OOP max, CSR AVs, FMAPs) from memory. Verify against primary sources or files in `references/` and `data/raw/`.
- **Empirical integrity and logs:** Use idiomatic `data.table` / `tidyverse` R with explicit namespacing, comment *why* an economic choice is made, never claim to have run something you did not run, avoid em dashes in prose, flag every change to empirical meaning, and update `PROGRESS_PLAN.md` (§0, §6, §10) and `timeline.md` at the end of every session.

---

## 3. Phase 1: Freeze `v0.9` on Session 14 and Surgical Plumbing Cleanup (DO FIRST)

**Goal:** Eliminate known reporting bugs, remove fragile monkey-patching and env-var sprawl, speed up 10-year projections, and refresh stale projection outputs under Session 14 defaults before running any new policy experiments.

### Exact tasks

1. **Anchor `v0.9` at Session 14 defaults** (confirm `git status` clean and record baseline commit hash before editing):
   - `beta = 1.05e-3`, `un_debt_theta = 0.030`, `offer_kappa = 2.45e-4`, `offer_kappa_temp = 9.75e-5`, `spend_scale = 1/1.1253`, `real_plans = TRUE`, `silver_load = TRUE`, `mcd_credit_bar = TRUE`, `off_dominance = TRUE`, `utility_form = "2019"`, base file `asec2026_persons_v4.rds`.
2. **Promote `proj_ptc_full()` as the default PTC calculator:**
   - Currently `choice_model/R/13_projection.R:198` (`proj_ptc()`) omits worker-ESI-plus-marketplace (`SM1*`, `SM2*`) alternatives and offer-dropped states, understating the base-year enhanced-credit change by ~26% ($37.0B vs. $49.8B).
   - Make `proj_ptc_full()` (`choice_model/R/14_ptc_full.R:45`) the default reported PTC figure in `choice_model/run_projection.R` (lines 107-130) and any summary scripts. Flag the empirical-meaning change prominently in `PROGRESS_PLAN.md` and output headers.
3. **Replace `t9_prelude.R` global masking and consolidate config parameters:**
   - `choice_model/analysis/t9_prelude.R:14-46` masks base R's `readRDS()` and `source()` in the global environment. Retire that pattern immediately.
   - Replace the ~28 `Sys.getenv()` reads in `choice_model/R/00_params.R` (32 across `choice_model/R/`) and the hidden global `options(hisim.pov_scale = ...)` side effect (`choice_model/R/13_projection.R:149` -> `R/00_params.R:464`) with an explicit configuration constructor `cm_params(preset = "s14", ...)` that takes explicit named overrides (including optional `prem_scale = 1` for historical vintage checks, and `pov_scale = 1` passed through `prm` rather than `options()`).
   - Prune dead/non-converging experimental switches (`fam_mcd_keep` / `HISIM_FAM_MCDKEEP`, which failed to converge in two 22-30 min runs in `t8c`). Keep `preset = "p2"` or env fallback only if required by `check_defaults_identity.R`.
4. **Implement 1-homogeneous projection scaling in `choice_model/R/13_projection.R`:**
   - Currently `proj_build()` (`R/13_projection.R:147-163`) redraws the `64,539 x 100` family spending matrix `Sp` (`R/07_family_data.R:123`) and recomputes `fm_all_moments()` and `fm_claims_all()` across 32 plan/option combinations in every projection year `2027:2036`, driving the 16 GB swap ceiling.
   - Under the default 2019 linear-CARA form, `oop(r * S, r * D, c1, r * M) = r * oop(S, D, c1, M)` is homogeneous of degree 1 in `r_t = H_t / I_t`: mean OOP `e` and claims scale by `r_t`, and variance `v` scales by `r_t^2`.
   - Verify machine-precision agreement (`max abs diff < 1e-10`) against the existing `proj_build()` on a 2027-2028 test year before replacing the Monte Carlo rebuilds (keep a guard so if `utility_form == "2021"` or `r_t` breaks homogeneity for any fixed-dollar parameter, it falls back cleanly).
5. **Refresh stale 2027-2036 projections under Session 14 defaults:**
   - Projections have not been re-run since Session 12 (before Session 14's M4/O4 fixes and D19 refit). Re-run `choice_model/run_projection.R` (`aligned` and `drift`) under Session 14 defaults with `proj_ptc_full()` active, save dated outputs, and update `choice_model/README.md`.
   - Keep `transition = FALSE` (`R/15_transition.R`) until transition lambdas are refit on the refreshed projections.

### Done when (Phase 1)
- All 4 unit-test suites pass, plus a new unit test verifying `cm_params()` explicit overrides and 1-homogeneous projection scaling.
- `check_defaults_identity.R` confirms bit-identical Session 14 coverage and premiums against pre-Phase-1 `git archive`.
- `t9_prelude.R` is quarantined/archived (no production script masks `readRDS()` or `source()`).
- Refreshed 2026-2036 Session 14 projection CSVs with full PTC outlays are committed and logged in `PROGRESS_PLAN.md` and `timeline.md`.

---

## 4. Phase 2: Decouple Family Scenario Construction from Baseline Calibration

**Why this must precede Phase 3:** As verified by both Gemini 4 Argon and Claude Opus 5.5, `eval_both()` (`choice_model/R/10_premium_loop.R:98`) cannot validly score any Medicaid or eligibility shock for multiperson families. `mem$pub` is set once in `R/07_family_data.R:34`, baked into `on_plan` and `rate_on`, used to assign member coverage labels in `fm_member_cover()` (`R/08_family_utility.R:45-60`), and frozen into `F$mom`, `F$ca`, `F$tc`, and pre-multiplied `H x 26` shifter matrix `F$cal$shift` (`R/09_family_calibrate.R:89-95`). Toggling Medicaid eligibility after `setup_families()` silently leaves displaced family members scored as receiving Medicaid (`"M"`) inside family marketplace and split alternatives.

### Exact tasks

1. **Split baseline calibration from scenario-state construction:**
   - `calibrate_baseline(p_base, prm, sched_base, plans)` calibrates once on base-year data and returns an immutable baseline object containing `delta` (cell shifters by coverage type), `tau` (metal tier shifters), `R0`, `b0` (silver load components), `holders`, and base evaluations.
   - `build_scenario_state(p_scen, prm_scen, base_cal, plans)` rebuilds singles (`S`) and families (`F`) from scenario-modified person eligibility (`medicaid_chip_elig_hisim`, `medicaid_chip_elig_rules`, `elig_mkt`, plan rules, etc.): recomputes `mem$pub`, `on_plan`, `rate_on`, `fm_member_cover()`, `fm_type_counts()`, `fm_all_moments()`, `fm_claims_all()`, and dynamically applies baseline shifters via `sum_t N_t_scen(alt) * base_cal$delta_t[cell] + base_cal$tau[tier]`.
   - **Flag empirical meaning:** When a child or adult loses Medicaid eligibility, carrying `base_cal$delta` across means an alternative's column (`mS`, `SMk`, etc.) now carries the marketplace/uninsured shifter instead of the Medicaid shifter for that member. Document this explicitly.
   - Preserve a fast path when eligibility is unchanged (pure PTC schedule shocks skip rebuilding `F$mom` and `F$ca` and remain bit-identical to Phase 1).
2. **Expose one tested `score_policy(base_cal, scenario_spec)` entry point:**
   - Accepts a clean `scenario_spec` list (PTC schedule, eligibility modifier function, offer kappa mode, premium loop mode, year) and returns standardized coverage counts (singles, families, total, by FPL band), benchmark/tier premiums, offer drops, and full PTC outlays (`proj_ptc_full()`).
   - Every new analysis script in Phases 3-5 calls `score_policy()` instead of copy-pasting the 7-step setup loop.

### Done when (Phase 2)
- `score_policy()` reproduces Session 14 permanent and temporary enhanced-PTC results bit-identically against Phase 1 (`check_defaults_identity.R` passes).
- A new unit test (`choice_model/tests/test_scenario_state.R`) verifies that removing `medicaid_chip_elig_hisim` for a test family updates `mem$pub`, `on_plan`, `rate_on`, `tc$N`, `F$cal$shift`, and predicted Medicaid/marketplace/uninsured enrollment (zero silent `"M"` retention).

---

## 5. Phase 3: Blind, Pre-Registered Medicaid-Loss Reverse Test and `pub`-Child Fix

**Why:** Every strong validation to date is a subsidy expansion (enhanced PTCs). Testing coverage contraction in reverse is the single highest-value independent test of the choice structure.

### Exact tasks

1. **Fix the mechanical `pub`-child ESI-to-Medicaid coupling (diagnosed in `session15b_t7c_report.md`):**
   - Today, `pub`-flagged children count as `"E"` under employer family alternatives and `"M"` under marketplace/`SMk` alternatives (`R/08_family_utility.R:45-60`), forcing every family leaving ESI to move all `pub` children onto Medicaid (driving a 3.5x-4.8x Medicaid overshoot in the family-glitch test).
   - Introduce a clean, switchable structural treatment (a genuine "parent on ESI, kids on Medicaid" vs. "whole family on marketplace/ESI" mapping without non-converging target relabeling) and gate it so Session 14 PTC bit-identity remains verifiable.
2. **Build two distinct Medicaid policy switches (do not conflate them):**
   - **Switch A (Eligibility ending / state expansion repeal):** Removes ACA adult expansion eligibility (100-138% FPL and below-100% expansion adults) in a specified set of states so displaced adults at 100-138% FPL become PTC-eligible while those under 100% fall into the coverage gap.
   - **Switch B (P.L. 119-21 §71119 work-requirement bar):** Removes Medicaid eligibility *and* bars PTC eligibility by statute (`ptc_base_elig = FALSE`, matching CBO's 0% marketplace take-up in `references/score_matching_inventory.md:83-93`).
3. **Pre-register and run the blind Medicaid-loss test:**
   - **Before running**, record the exact configuration, FPL bands (`0-50%`, `50-100%`, `100-138%`, `138-200%`, `200%+`), and comparators in a dated protocol note:
     - CBO 61377 options 1-4 and 61837 §71115: **44-50%** of Medicaid losers become uninsured.
     - `US-CBO/medicaid-labor-supply-model` (`parameters/alternate_coverage_rates.yml`, transcribed in `references/score_matching_inventory.md:83-90`, provenance unconfirmed): eligibility ending ~35-37% marketplace, ~19-24% employer, ~40-49% uninsured for 50-200%+ FPL; work requirements 0% marketplace, ~4-14% employer, ~86-98% uninsured.
   - Run under Session 14 defaults AND under the sensitivity bracket (`beta ±20%`, Config A parameter vector). Do **not** refit `beta`, `theta`, or `kappa` to match the test. Report misses honestly.
4. **Optional low-cost historical check (CBO pub 60039):**
   - If accessible, archive CBO's June 2024 baseline benchmark-premium table (pub. 60039) in `references/baselines/` to replace the 0.89 judgment call for historical 2024 comparisons only. Do not adopt 0.89 as a 2026+ default.

### Done when (Phase 3)
- Pre-registered protocol written before the run; blind FPL-band comparison table (model vs. CBO 61377 and `alternate_coverage_rates.yml`) saved to `choice_model/output/` and documented in `choice_model/README.md` and `PROGRESS_PLAN.md`.
- Family-glitch Medicaid overshoot re-checked under the `pub`-child fix.

---

## 6. Phase 4: Fix the Above-400% FPL Entrant Mix and Build the Full Federal Budget Ledger

**Why:** Aggregate federal cost is currently 30-45% above CBO under Session 14, and even Config A's $39.2B match relies on compensating errors across 400% FPL (4.6M vs. CBO 3.4M below 400%; 1.7M vs. CBO 3.5M above 400%, with above-400% credits 1.7x-2.1x too high). Federal dollar tables and distributional breakdowns above 400% FPL are **not publishable** until this phase lands.

**Panel-corrected diagnosis (`session15b_t7a_report.md`, Opus 5.5, Carbon, Hydrogen):** Do **not** patch the FPL mix with utility intercepts. The root causes are structural on the employer side:
- The credit-positive uninsured + outside pool above 400% FPL is only 2.6M.
- Flat worker ESI contributions (`$1,530` single / `$7,260` family in `00_params.R:158,220`) firewall-bar 100% of the 92M employer-covered people above 400% FPL unless their employer drops coverage.
- Offer drops currently supply only 0.49M of the 2.12M above-400% entrants (`t7a`), and dropped offers do not pass employer ESI savings into `magi_proj` (`11_employer_offers.R:54`), violating CBO/JCT's fixed-total-compensation rule.

### Exact tasks

1. **Diagnose employer offer drops by family income (`choice_model/R/11_employer_offers.R`):**
   - Decompose the 2.12M above-400% entrants and the 2.70M permanent offer-losers by income band, firm-size cell, and age. Write down expected findings before running.
2. **Add empirical ESI contribution dispersion and employer ESI premium shares:**
   - Replace flat `$1,530 / $7,260` worker contributions with an empirical distribution by firm size and single/family tier from MEPS-IC / KFF EHBS (already partially in `data/raw/`), and attach **employer-paid ESI premiums** (~74-84% of total ESI premiums).
3. **Implement fixed-total-compensation wage pass-through and two-way offers in `11_employer_offers.R`:**
   - When an employer drops an offer (`eo_singles_no_offer`, `eo_family_variant`), add `Delta_W = E_er / (1 + tau_er_fica)` to taxable wages and `magi_proj` (and update household disposable income). Check how much this raises required contributions above 400% FPL and shrinks the 2.1x credit-per-head overshoot.
   - Replace the one-way clamp `d = pmax(0, 1 - P1 / P0)` (`11_employer_offers.R:198`) with symmetric offer gains when `dWbar > 0` (so Medicaid cuts can induce employer offer gains, not just drops).
   - *(Owner decision required before editing `06_taxes_eligibility.R`:)* Check whether 2025-to-2026 CPS income uprating (`base_file/R/06_taxes_eligibility.R:18-24`) and trimming `11_marketplace_adjust.R`'s 100-150% improper-enrollment bulge (46.3% $0-premium share vs. CBO ~30%) should be built as a `v5` base file.
4. **Build the complete federal budget ledger inside `score_policy()`:**
   - Gross PTC split into refundable outlays vs. tax-revenue reductions.
   - **JCT-style ESI tax-exclusion revenue offset:** compute federal income tax + employee FICA + employer 7.65% FICA (note `base_file/policyengine/run_pe.py:307` currently omits employer FICA and sets dependent workers to `NA`; handle explicitly) on compensation shifting between excluded ESI and taxable wages across the offer-drop mixture. Report as a **separately labeled accounting line** explicitly flagging the full-wage-pass-through assumption.
   - **Federal Medicaid/CHIP outlays:** attach per-enrollee spending by eligibility group and FMAP (90% ACA expansion vs. state regular FMAP) so Medicaid scenarios output federal budget effects, not just headcounts.
   - Calendar-to-fiscal-year converter (`0.75 CY_t + 0.25 CY_{t-1}`).
5. **Re-check the four Session 14 anchors** once ESI dispersion and `magi_proj` pass-through are active; re-verify `60437` cost by FPL band and `58313` family glitch.

### Done when (Phase 4)
- `score_policy()` outputs a complete federal budget table (PTC outlays/revenues, labeled ESI tax-exclusion offset, Medicaid/CHIP federal outlays, net deficit) in both calendar and fiscal years.
- Above-400% entrant count and credit-per-head ratios vs. CBO 60437 Table 3 are re-measured and documented without intercept hacks.

---

## 7. Phase 5: Pre-Publication Governance Bar and 2027-2028 Policy Scenario Library

### Non-negotiable gate before publishing any public think-tank number
1. **Human statute and parameter audit:** A human verifies applicable percentages, FPL guidelines, affordability threshold, OOP maximums, CSR AVs, and FMAPs against primary IRS, HHS, and CMS documents.
2. **Human code review:** A human inspects the credit formula (`R/01_plan_design.R`, `04_utility.R`), affordability firewall (`03_singles_data.R`, `07_family_data.R`), CSR assignment, and family alternative mapping (`08_family_utility.R`).
3. **Transparent sensitivity brackets and CBO analog checks:** Every published estimate rounds coverage to 0.1M and premiums to 1 percentage point, reports a range spanning at least Session 14 vs. Config A parameter vectors and `beta ±20%` (plus a curvature check with `utility_form == "2021"` if scoring 400% cliff bills), includes a side-by-side nearest CBO-scored analog in the same release, and traces to a tagged commit + config file (no env vars).
4. **Explicit scope statement:** Name in-scope vs. out-of-scope policy classes on every report. Work requirements/procedural disenrollment, immigrant sub-status rules, and SEP/verification paperwork come from cited outside estimates (CBO models them outside HISIM2 too).
5. **One paid outside review:** Engage a microsimulation modeler (CBO, Urban, or JCT alumnus) or marketplace actuary for a few days of paid review of the public methods note and first estimate.

### Ordered 2027-2028 policy modules (build only after Phases 1-2; cost tables wait on Phase 4)

| Module | Policy class | Build notes and honesty guardrails |
|---|---|---|
| **A (First)** | **ACA marketplace subsidy schedules** (restoring ePTCs, 400% cliff redesigns, CSR enhancements, indexing) | Ready right after Phase 1 + statute audit for coverage (±0.3-0.5M); dollar costs after Phase 4. |
| **B (Next, 4-8 wks post-Phase 2)** | **Universal Medicaid / CHIP for children to age 18** | Requires Phase 2 decoupling + Phase 3 real "parent on ESI, kids on Medicaid" option. Because low-income child shifters cannot extrapolate to 200-600% FPL ESI families, **bracket crowd-out explicitly** against the CHIP literature (~25-60%, verify citations before publishing) rather than reporting the extrapolated shifter as a point estimate. |
| **C (2-3 mos, conditional grid)** | **Medicare buy-in for ages 55-64** | Uses existing 3:1 age curve and claims loop + Part A/B cost-sharing in `01_plan_design.R`. Build new family alternatives for 55-64 couples, optional second risk-pool loop if separate from ACA pool, and **exogenous Medicare-vs.-commercial provider price ratios** (bracketed; MEPS/NHEA has no price-quantity split). Disclose that employer group repricing, Medicare-secondary-payer rules, and early retirement are unmodeled. |
| **D (2-3 mos, 4-axis grid)** | **Public options (Medicare-rate buy-ins at varying subsidies)** | Follow CBO 57020: publish strictly as a **4-axis conditional grid** over **premium discount** (0/10/20/30%), **public-plan preference** (low/high), **risk pool** (single/separate), and **employer access** (firewall on/off, high/low crowd-out bracket). Highlight the model's exact mechanical strength: the **benchmark-SLCSP effect on federal PTCs**. |
| **E (Later, Pass 2)** | **Universal Medicaid for young adults to age 25** | **Do not promise for early 2027.** Nondependent young adults 19-25 on parents' ESI are held constant (`03_singles_data.R:6-16`, `11_employer_offers.R:53`). Requires building Pass 2 (allowing nondependents to choose between parent ESI, Medicaid, and marketplace). |

---

## 8. Two Open Owner Decisions to Confirm With Mike

Before starting Phase 4 or Module scope, confirm two calls with the owner:

1. **Employer-side reforms (ICHRA, ESI tax-exclusion caps):** Keep them permanently out of scope and cite outside estimates (Claude Opus 5.5's view, since the offer module has no firm microdata), or invest in wiring explicit tax-benefit terms and MEPS-IC firm premiums into `11_employer_offers.R` (Gemini Carbon & Hydrogen's view)?
2. **First public milestone:** Target a fast marketplace-coverage-only release after Phases 1-2 + human statute audit + outside review, or wait until Phase 4 lands so the first public release carries full federal dollar cost tables too?
