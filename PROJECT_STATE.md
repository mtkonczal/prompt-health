# Project State (`PROMPT`)

**Last updated:** 2026-12-09. Active branch `v0.2-rebaseline`. Roadmap and phase gates live in [rebaselining/](rebaselining/README.md). The [original memo](rebaselining/prompt_rebaselining.md) governs the work. Owner rulings are in [DECISIONS.md](DECISIONS.md).

## Finish line

Release a reproducible v0.2 with empirically calibrated behavior, a locked configuration, historical backcasts, five-policy institutional comparisons, uncertainty ranges, and a methods and validation note. Follow the four phases in the memo and close each exit gate before advancing.

## Now

[Phase 1 foundation](rebaselining/prompt-rebaseline-01-foundation.md) passed its exit gate on December 9, 2026. [Phase 2 structural core overhaul](rebaselining/prompt-rebaseline-02-structural-core.md) is next.

- **Verified:** all 37 active checks passed in both C and UTF-8, including family shifter alignment, public-option reporting and per-member preference, and zero employer-funded voluntary ESI cash-out under D77. The local final record is `choice_model/output/phase1-gates-20261209-063322/status.json`.
- **Phase 2 starting configuration:** the [v6 foundation config](choice_model/config/rebaseline_phase1.R) uses the 275.53M under-65 civilian base, a spending scalar of 1, state FMAPs, a 25% dual-covered-child cost share, and first-order BHP and §1332 accounting. See the [source checks](rebaselining/source-checks.md) and [candidate input manifest](rebaselining/manifest_v0.2.json).
- **Governance:** `archive/v0.1.10-d72` preserves `6aee801`. The eight-hour v0.1.10 public-option score batch is canceled. Create one regression fixture when the v0.2 default is approved and locked. Replacements require an owner ruling.
- **Data and review:** D79 selects the staged 2025 CPS ASEC for the backcast, the reweighted 2026 ASEC as a sensitivity, public MEPS-IC tables for firm calibration, and technical review before a foundation pitch. [Implementation notes](rebaselining/source-checks.md#decision-7-implementation)

## Next phases

2. Rebuild the structural core with expected log utility, SCF wealth caps, exact employer willingness to pay, synthetic firms, regularized shifters, and HealthCare.gov rating areas.
3. Fit independently to literature moments, lock the candidate, and run the four historical backcasts without refitting. Use statutory drift as the primary scoring baseline with CBO alignment for matched comparisons.
4. Complete and compare five policy areas, including an employer-open Public Option. Run stress and uncertainty checks and verify the release manifest.

## Records

- [Pre-rebaseline project state](docs/archive/logs/PROJECT_STATE_2026-12-09_pre-rebaseline.md) retains the v0.1.10 scorecard, findings, and deferred items.
- [Working rules](AGENTS.md) · [Model entry points](choice_model/README.md) · [Research results](docs/research/results/)
