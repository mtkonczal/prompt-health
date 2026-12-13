# Project State (`PROMPT`)

**Last updated:** 2026-12-12 (Step 6 handoff). Active branch `v0.2-rebaseline`. Phase 4 follows the [v0.2 release roadmap](rebaselining/prompt-rebaseline-05-v02-release-roadmap.md) (D84 to D86), which governs where it conflicts with the memo's Phase 4 text. The [original memo](rebaselining/prompt_rebaselining.md) governs the rest. Owner rulings are in [DECISIONS.md](DECISIONS.md).

## Finish line

Release a reproducible v0.2 (tag `v0.2.0`): a steady-state model with two locked calibrations (L, literature; A, 2026-anchored), historical backcasts as graded, five-policy institutional comparisons under both calibrations, uncertainty ranges, a verified manifest, and a methods and validation note that states the 2026 miss and the other limitations.

## Now

**Steps 2 to 5 closed (December 12).** D87/D88 fix `1e56584`; D89 β-only refit `d42e96e` (L's model version; [Addendum 3](docs/research/designs/d86_family_medicaid_fix_design.md#addendum-3-december-12-2026-β-only-refit-under-d89-tier-1-passes-new-l)); L fixture `a209054`. **Calibration A** locked in `16c4529` (β 25.0108; CommCare −15.8, outside band by design) and its 2027 forecasts frozen in `06c28ba` ([results](docs/research/results/calibration_a_2026-12-12.md)). Five policy preregistrations committed in `352a918`, sources filed and addenda in `e7a36b1`; three items await owner rulings. **Now: Step 6** ([plan](docs/research/designs/step6_policy_modules_design.md)), scoped by **D90** to a version 1 scorecard (every debate under L and A, hits and misses, then reassess; open conventions become sensitivity rows; Wave 3 deferred to v0.3). All five modules and Wave 2 are committed and reviewed (G3+G4 `d441f80`; G5 and Wave 2 after it; gates 49/49, fixture IDENTICAL). Next: owner rulings (§71303/§71304 sizes; reversal projection mode), the PO speed fix, end-to-end checks, then the scores. **Resume from the [Step 6 handoff](docs/research/designs/step6_handoff_2026-12-12.md).**

## Next tasks (roadmap order; each closes on its stated gate)

1. Housekeeping commit (done, `352f5a8`).
2. Family Medicaid/CHIP fix (done: `1e56584`, D89 refit `d42e96e`).
3. Lock L on the fixed code; create the v0.2 fixture (done).
4. Calibration A (done: `16c4529`, forecasts `06c28ba`).
5. Preregister the five policy scores (done: `352a918`; owner items pending).
6. Policy modules and scores under L and A; envelope comparison without refitting.
7. Stress tests and uncertainty fan (around L, with A as its own row). May pause after the version 1 review (owner, 2026-12-12).
8. Manifest, methods and validation note, tag. The owner wants fuller documentation of everything here than first planned.

Parallel, not blocking: three literature questions to scope a v0.3 carry-over revision.

## Fixed facts

- **L lock.** [Config](choice_model/config/v02_literature.R) SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935` on the D87 code (D89); β = 58.0942, θ = 0.025. Old lock (β 58.6222, `9ce8923c…d079`, `ccbdbc5`) carries the graded Phase 3 record and the D81 forecasts.
- **A lock.** [Config](choice_model/config/v02_anchored_2026.R) SHA-256 `33be5f26b6d0c9e5a3c0b198bbcb55748a909c9a1ff6df4cbdd40b3cc2c34235`; β = 25.0108, all else L. A's graded tests: its frozen 2027 forecasts (`results/validation_v2/prospective_2027_forecasts_A.csv`) and ARPA.
- **Prospective tests.** D81 2027 forecasts frozen in `c3ff448`, corrected under Addendum 1 (`results/validation_v2/prospective_2027_forecasts_addendum1.csv`): US Marketplace 14.53M (2026 level 15.22M), individual market 17.73M (18.49M), work-requirement losses −40.2% (IA), −35.1% (MT), −34.1% (NE). After D85 these and ARPA are the only held-out tests, for both calibrations.
- **Backcast inputs.** `asec2025_persons_v6.rds` plus staged 2025 wealth, price, and design inputs (`61e9391`). [Build and audit](docs/research/results/phase2_structural_verification.md#2025-backcast-base)
- **Governance.** `archive/v0.1.10-d72` preserves `6aee801`. One v0.2 fixture, for L, created in Step 3; replacements need an owner ruling. Seek technical review before a foundation pitch.

## Phase 3 record (closed under D84)

- **Tier 1:** 6 of 6 under D82a. [Results](docs/research/results/phase3_d82a_results_2026-12-10.md)
- **Tier 2 (graded, Addendum 1):** Backcast 1 individual market −26.5% against [−22%, −10%], fail; Marketplace above 400% FPL −31.4% against [−55%, −35%], fail. Backcast 2 gross silver +10.6% (in range, mechanical); metal signs 2 of 3; 250–400% FPL +52.3% against [8%, 14%], fail. Backcast 3 (ARPA) deferred by D80. Backcast 4 ungraded (69.9% uninsured, 4.1% employer, 24.0% Marketplace against KFF 43.4%, 30.2%, 15.1%). [Memo](docs/research/results/phase3_tier2_backcasts_2026-12-10.md)
- **Comparisons:** Option A changes no status; archived v0.1.10 fails Backcast 1 the same way (−26.7%). [Memo](docs/research/results/phase3_tier2_comparisons_2026-12-11.md)
- **Response by income (exploratory).** Against 2025 to 2026 OEP selections by FPL, both models overshoot most at 150–300% FPL (v0.2 −32% to −41% against −5% to −8% selected; the overshoot survives a worst-case non-payment bound). The observed response is concentrated at the 400% cliff; both models spread it evenly. [Memo](docs/research/results/phase3_tier2_comparisons_2026-12-11.md#expiration-response-by-income-exploratory-d74)
- **Why it over-responds (exploratory).** The model reproduces its studies (2.7 to 4.7% per $10/month for singles against 5.7 to 6.9); 2026 enrollees showed 0.7 to 1.5 (A1). Premium feedback and 2026 prices ruled out. The θ map (one run): θ = 0.25 refits (β 82.1) but worsens the response to −28.1%; at θ = 1 the response is −17.2% but no β in 10 to 300 passes CommCare (peak −17.5). Higher θ also pushes the fit's loss ratio from 1.05 to 1.25–1.33. [Memo and addendum](docs/research/results/expiration_mechanisms_2026-12-11.md)
- **Validation scorecard.** Every past test, v0.1.10 against v0.2, in [one page](validation_scorecard.html) from `results/validation_scorecard.csv`. Wave 1 (prereg `30be5ef`): same pattern as v0.1.10, except Bronze at 400%+ improves to inconclusive and the 400%+ response weakens to inconclusive. Wave 2, ACS age (prereg `0b769d0`): A1 passes (0.362 against 0.353), A2 inconclusive (0.578 against 0.413). [Wave 1](docs/research/results/validation_scorecard_d34_wave1_2026-12-11.md) · [Wave 2](docs/research/results/validation_scorecard_wave2_acs_age_2026-12-11.md)
- **Exploratory, closed:** 2025 Marketplace gap (all 3.93M is CPS reporters assigned elsewhere) and base composition (400%+ excess mostly in the labeled CPS file). [Gap](docs/research/results/phase3_tier2_comparisons_2026-12-11.md#the-2025-marketplace-gap-exploratory-d74) · [Composition](docs/research/results/base_composition_diagnostic_2026-12-11.md)

## Stated limitations carried to the release note

The 2026 year-one over-response (A1); the 400%+ base excess (D34c); results by income near the 400% cliff; metal switching (gold falls in the model, rose in 2026); steady-state scope.

## Records

- [Pre-rebaseline project state](docs/archive/logs/PROJECT_STATE_2026-12-09_pre-rebaseline.md) retains the v0.1.10 scorecard, findings, and deferred items.
- [Working rules](AGENTS.md) · [Model entry points](choice_model/README.md) · [Research results](docs/research/results/)
