# Project State (`PROMPT`)

**Last updated:** 2026-12-10. Active branch `v0.2-rebaseline`. Roadmap and phase gates live in [rebaselining/](rebaselining/README.md). The [original memo](rebaselining/prompt_rebaselining.md) governs the work. Owner rulings are in [DECISIONS.md](DECISIONS.md).

## Finish line

Release a reproducible v0.2 with empirically calibrated behavior, a locked configuration, historical backcasts, five-policy institutional comparisons, uncertainty ranges, and a methods and validation note. Follow the four phases in the memo and close each exit gate before advancing.

## Now

Phase 3 has started on `v0.2-rebaseline` from Phase 2 commit `460f2d0`. The Phase 2 exit gates passed. Phase 1 passed 37 active checks in C and UTF-8. Its local record is `choice_model/output/phase1-gates-20261209-063322/status.json`.

- **Candidate.** [Phase 2 config](choice_model/config/rebaseline_phase2.R) uses 2021 expected log utility, a household SCF cash cap, exact-CV employer WTP for bracketed roots, two-way offers and size-bin ESI contributions, regularized statutory and reporter Medicaid shifters, family-glitch and dual-child shifters, and HealthCare.gov rating areas. Phase 3 will fit the responsiveness parameters and lock the default.
- **Firm inputs.** D79's 2025 MEPS-IC Series I, V, and VII and the 2022 SUSB enterprise-size tables are staged. The public margins support separate size-by-industry and size-by-low-wage rates. The build estimates their joint rate. The synthetic-firm diagnostic protocol was committed as `6beb8ca` before execution.
- **Rating areas.** 40,476 HIUs have a deterministic PY2026 area in 30 states. Weights use county selections. Alaska uses Census ZCTA overlap to allocate county totals to ZIP3-based areas. D78 defers full SBM rates.
- **Phase 2 gates.** The simulated 500-worker comparisons in each utility model matched `uniroot()` to under $0.000001. The production sample of 500 bracketed roots had a maximum error of $1.16 × 10⁻⁸. The synthetic firms passed the registered directional checks against CBO Figures 6–8 and the stylized compression and tail checks. The high-FPL statutory Medicaid shifter was neutral where observations lacked support and passed the +$1,000 bound. All 38 UTF-8 routine gates passed. The 2027–2036 statutory-drift run passed with baseline and two-way employer offers in every year. Its maximum population difference was 2.33 × 10⁻⁶ people. [Verification record](docs/research/results/phase2_structural_verification.md)
- **Backcast inputs.** `asec2025_persons_v6.rds` passed audit with 142,125 records, 2024 income and tax law, and 2025 coverage eligibility and CMS controls. The build preserves reported citizenship for 158 naturalized citizens and recalculates the 119 affected households. The existing lawful-nongroup relabeling maps 21.624M to Marketplace coverage against a 21.710M CMS level target. The expansion-state share is 63.7% against 47.2% in CMS data. D79 keeps the reweighted 2026 ASEC as a sensitivity. [Build and audit details](docs/research/results/phase2_structural_verification.md#2025-backcast-base)
- **Governance.** `archive/v0.1.10-d72` preserves `6aee801`. The archived public-option score batch is canceled. Create one fixture after the owner locks the v0.2 default. Replacements require an owner ruling. Seek technical review before a foundation pitch.

## Phase 3 and next phase

3. D80 and D81 supersede the original Phase 3 scope and prospective target. The earlier after-credit search was exploratory and stopped before any lock or held-out run. D82 approves the Census employer-size crosswalk. D83 approves the 1.0267 allowed-claims proxy with its numerator and premium-vintage gaps disclosed. Use the full model pool, including mixed ESI–Marketplace families, in the registered fit. If all fit bands clear, commit the frozen config and the prospective and Tier 2 preregistrations. Tier 2 will run the expiration case with §71302 omitted, vintage-flagged silver loading, and the conditional unwinding diagnostic. ARPA is deferred. [Source checks](docs/research/designs/phase3_tier1_source_checks.md)
4. Complete and compare five policy areas, including an employer-open Public Option. Run stress and uncertainty checks and verify the release manifest.

## Records

- [Pre-rebaseline project state](docs/archive/logs/PROJECT_STATE_2026-12-09_pre-rebaseline.md) retains the v0.1.10 scorecard, findings, and deferred items.
- [Working rules](AGENTS.md) · [Model entry points](choice_model/README.md) · [Research results](docs/research/results/)
