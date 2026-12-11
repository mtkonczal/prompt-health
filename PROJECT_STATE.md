# Project State (`PROMPT`)

**Last updated:** 2026-12-11 (comparisons). Active branch `v0.2-rebaseline`. Roadmap and phase gates live in [rebaselining/](rebaselining/README.md). The [original memo](rebaselining/prompt_rebaselining.md) governs the work. Owner rulings are in [DECISIONS.md](DECISIONS.md).

## Finish line

Release a reproducible v0.2 with empirically calibrated behavior, a locked configuration, historical backcasts, five-policy institutional comparisons, uncertainty ranges, and a methods and validation note. Follow the four phases in the memo and close each exit gate before advancing.

## Now

Phase 3 is waiting on an owner ruling. The configuration is locked and the D80 Tier 2 backcasts have run. The three graded Tier 2 magnitudes failed, so Phase 3 cannot be declared closed. See the Phase 3 item below. No model code, config, or parameters may change until the owner rules.

- **Lock.** [Config](choice_model/config/v02_literature.R) SHA-256 `9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079`, locked under D82a in `ccbdbc5`. Phase 2 passed all gates on `460f2d0`.
- **Preregistrations.** D80 backcasts and D81 prospective validation, `5e38760`. The D81 2027 forecast was frozen in `c3ff448` and corrected under Addendum 1 (`results/validation_v2/prospective_2027_forecasts_addendum1.csv`, graded record): US Marketplace 14.53M (2026 level 15.22M), individual market (MKT + OFF) 17.73M (2026 level 18.49M), and work-requirement losses of −40.2% (IA), −35.1% (MT), and −34.1% (NE) of the applicable-adult Medicaid baseline.
- **Backcast inputs.** `asec2025_persons_v6.rds` plus staged 2025 wealth, price, and design inputs, committed in `61e9391`. The file labels 21.624M under-65 people as Marketplace against a 21.710M CMS level target, with 63.7% in expansion states against 47.2% in CMS data. [Build and audit](docs/research/results/phase2_structural_verification.md#2025-backcast-base)
- **2025 Marketplace gap (exploratory, closed).** All 3.93M of the gap between the 16.87M baseline and 20.80M is CPS Marketplace reporters that observed-choice rules assign elsewhere: Medicaid 1.67M, employer 1.18M, uninsured 1.06M (families only), off-exchange 0.03M. Within-cell calibration nets to zero. The family pieces come from `fm_observed_alt` and are not yet traced. [Memo](docs/research/results/phase3_tier2_comparisons_2026-12-11.md#the-2025-marketplace-gap-exploratory-d74)
- **Base composition (exploratory, closed).** The 400%+ excess is mostly in the labeled CPS file (12.4% in 2025, 12.2% in 2026, projected FPL, against OEP 7.0% and 4.9%); model stages add 1.3 to 1.9 pp, and P1's 16.7% is the enhanced arm (current-law baseline 13.5%). Of the 2.81M family reassignment in 2025, 2.11M are public-eligible members no family alternative allows on the Marketplace, mostly children the 2025 build leaves labeled Marketplace. Possible bug, reviewer did not refute it, not fixed: 0.83M are assigned uninsured by a zero-score tie in `fm_observed_alt`, which moves Medicaid and uninsured targets but not Marketplace mass. [Memo](docs/research/results/base_composition_diagnostic_2026-12-11.md)
- **Governance.** `archive/v0.1.10-d72` preserves `6aee801`. Create the v0.2 fixture only after the owner locks the default. Replacements require an owner ruling. Seek technical review before a foundation pitch.

## Phase 3 and next phase

3. **Tier 1 locked, Tier 2 run, owner ruling pending.** Tier 1 cleared 6 of 6 under D82a. [Results](docs/research/results/phase3_d82a_results_2026-12-10.md) · [Memo](docs/research/results/phase3_tier2_backcasts_2026-12-10.md). D80 defers ARPA and §71302. Tier 2 results:
   - **Addendum 1 (Dec 11).** Two input bugs fixed after review (`8a08b0e`, prereg `50e0f88`): 2027 switch-arm benchmarks and the 2025 poverty guideline (2024 vintage). Reruns below are the graded record; no status flipped. [Side by side](docs/research/results/phase3_tier2_backcasts_2026-12-10.md#addendum-1-results-december-11-2026)
   - **Backcast 1, expiration.** Individual market −26.5% against band [−22%, −10%]: fail. Marketplace above 400% FPL −31.4% against [−55%, −35%]: fail. Marketplace only −28.1% against KFF matched −11.9% (diagnostic).
   - **Backcast 2, silver loading.** Gross silver +10.6% against 11.4% ± 3 pp: in range (mechanical). Metal signs 2 of 3, Bronze misses. Marketplace at 250–400% FPL +52.3% against transported band [8%, 14%]: fail (unchanged, 2026 base).
   - **Backcast 3, ARPA.** Deferred by D80.
   - **Backcast 4, unwinding.** Ungraded. Model destinations are 69.9% uninsured, 4.1% employer, 24.0% Marketplace, against KFF points of 43.4%, 30.2%, 15.1%. 62.5% of the modeled cohort is below 100% FPL.
   - **Comparisons (Dec 11, prereg `533117c`).** The Option A parameters change no status (largest graded move 1.7 pp), so D82a did not change real-world performance. Archived v0.1.10 d72 on the same 2025 base: individual market −26.7% (fail, same as v0.2), Marketplace above 400% −46.1% (**pass**), silver loading 250–400% +56.3% (fail). Same 102,180 modeled people in both models. Gates 39 of 39 pass with the new test. [Memo](docs/research/results/phase3_tier2_comparisons_2026-12-11.md) · [Change ledger](docs/research/results/phase3_change_ledger.md)
   - **Response by income (exploratory).** Against 2025 to 2026 OEP selections by FPL, both models overshoot most at 150–300% FPL (v0.2 −32% to −41% against −5% to −8% selected; the overshoot survives a worst-case non-payment bound). The observed response is concentrated at the 400% cliff; both models spread it evenly. [Memo](docs/research/results/phase3_tier2_comparisons_2026-12-11.md#expiration-response-by-income-exploratory-d74)
   - **Validation scorecard (Dec 11).** Every past test, v0.1.10 against v0.2, in [one page](docs/research/results/validation_scorecard.html) from `results/validation_scorecard.csv`. Wave 1 (prereg `30be5ef`) reran three D34 tests on v0.2: same pattern as v0.1.10 (stock fails on 400%+ composition, state ratio passes, total selections fail high), except Bronze at 400%+ improves to inconclusive and the 400%+ response weakens to inconclusive. [Results](docs/research/results/validation_scorecard_d34_wave1_2026-12-11.md) · [Design](docs/research/designs/validation_scorecard_design.md)
   - **Scorecard wave 2, ACS age (Dec 11, prereg `0b769d0`).** Same verdicts as v0.1.10. A1 passes: 50-64 share at 400%+ is 0.362 against ACS 0.353, +0.9 [-1.3, +3.0]. A2 is inconclusive: 0.578 against 0.413, +16.5 [+3.0, +30.0]. Both values miss the registered expectation; v0.2 is older than v0.1.10, not younger. The port check was byte-exact, and the reviewer found no artifact. [Results](docs/research/results/validation_scorecard_wave2_acs_age_2026-12-11.md)
   - **Owner ruling needed.** Close Phase 3 on the memo gate and carry the misses into Phase 4 uncertainty reporting, or treat them as blocking and require a separately preregistered structural revision that reopens the lock. The ruling also needs a reading of the memo's "within ±25%" cliff criterion.
4. Complete and compare five policy areas, including an employer-open Public Option. Run stress and uncertainty checks and verify the release manifest. Starts after the Phase 3 ruling.

## Records

- [Pre-rebaseline project state](docs/archive/logs/PROJECT_STATE_2026-12-09_pre-rebaseline.md) retains the v0.1.10 scorecard, findings, and deferred items.
- [Working rules](AGENTS.md) · [Model entry points](choice_model/README.md) · [Research results](docs/research/results/)
