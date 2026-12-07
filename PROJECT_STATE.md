# Project State (`PROMPT`)

**Last updated:** 2026-12-07 (governance slimmed, D74). Single source of truth for the goal, the finish line and the next tasks. Keep under 80 lines; overwrite in place. The previous long version is at `docs/archive/logs/PROJECT_STATE_2026-12-07_pre-slim.md`.

## Model version

Current: **PROMPT v0.1.10** = preset `d72` (D73, adopted 2026-12-06). Previous: v0.1.9 = preset `s14` (Session 14 freeze, `aa74f84`). All 0.1.x versions iterate on the first build (Thanksgiving 2026); the first release will be 0.2 or 0.3. Cite the version in every result and page. No git tags until release (D75).

## Goal

Get PROMPT to a state where it makes sense to bring in an outside human reviewer and funders: an experimental model that can score a family of real enhanced-credit options, with honest ranges and a CBO comparison, rather than a pile of diagnostics.

## Finish line: the "human-ready" enhanced-credit package

Done when all five exist, from one named commit with a version number:

1. **Scenario grid.** Current law (credits expired) vs. low, medium and high extensions plus the full ARPA/IRA schedule. Each arm reports insured, marketplace, Medicaid, employer coverage, uninsured, benchmark premium, gross PTC and net federal cost, by FPL band. Static 2026 and a 2026-34 path.
2. **CBO comparison.** The full-extension arm beside 60437 (June 2024), 61734 (September 2025) and S.3385 (temporary), on matched windows.
3. **Ranges.** `beta` target-vintage sensitivity (D40), 2021 log utility, `v5_notrim` base.
4. **Methods note and limitations**, including the D34 cost bound stated as a range.
5. **Reproducibility:** one commit and version number, config file, no environment variables.

The human statute audit and paid outside review (D34 gate, governance drafts in `docs/research/designs/p5_governance_*.md`) come after this package, using it.

## Owner decisions needed now

- **Define low, medium and high.** Candidate axes: applicable-percentage schedule between original ACA and ARPA/IRA; income cap (400%, 600%, none); a phase-down above 400%. `score_policy()` takes any schedule via `sched_scen`.
- **D34 stop rule.** Proposed: D34 is bounded. Net federal cost is 1.25x CBO 60437 and 1.44x 61734 at actual 2026 premiums; rerun at CBO's June 2024 premium forecast it is 1.03x 60437 (0.96 to 1.09; `docs/research/results/aca_credit_vintage_results.md`). Remaining gaps are who enters (below-400% count about 10% high; 400%+ too few with credits 1.6x CBO's). Report it as a range and stop the diagnostic queue.

## Next tasks, in order

1. Short D28 pre-registration for the grid (mechanism expectations per arm).
2. Static 2026 grid on v0.1.10, one script, all arms.
3. 2026-34 path for the grid, with the cross-vintage CBO comparison in `path.html`. Limit: one session.
4. Sensitivity runs (finish line item 3).
5. Draft the methods note and limitations.

## What the model already shows (v0.1.10, static 2026, full enhanced vs. expired)

| Outcome | PROMPT | CBO | Status |
|---|---:|---:|---|
| Insured | +3.39M | +3.4M (60437) | **Fitted** (sets `beta`) |
| Employer coverage | -3.50M | -3.5M | **Fitted** (sets `kappa`) |
| Marketplace | +6.66M | +6.9M | Held out, hit |
| Medicaid | +0.48M | +0.5M | Held out, hit |
| Insured, temporary (S.3385) | +3.89M | about +4.0M | Held out, narrow miss |
| Benchmark premium | -5.1% | -7.6% | Held out, short |
| Gross PTC | $48.6B | about $39.4B | Held out, high (D34) |
| Net federal | $40.8B/yr | PROMPT is 1.25x 60437, 1.44x 61734 (steady state) | Held out, high |

Sources: `docs/research/results/d72_member_joint_refit_results.md`, `docs/research/decisions/d34_reframe_decisions.md`.

## Parked until the package ships

MediKids (blocked on the `mk_family_alt` composite audit), Medicare Buy-In at 55, public option, the D34 diagnostic queue (`docs/research/results/d34_working_notes/hypothesis_tracker.md`), ICHRA and exclusion caps (out of scope, D30-D34).

## Gates

- Default `d72` must stay bit-identical to its fixtures: `GATE_SCOPE=current bash choice_model/ops/run_gates.sh <scratch>`.
- Full suite including frozen `s14`/`p2` presets before a release or re-baseline: `bash choice_model/ops/run_gates.sh <scratch>` (about 45 min).
- Last full run: D73 (30 steps exit 0, all IDENTICAL).
- Default-OFF switch inventory: `docs/archive/logs/PROJECT_STATE_2026-12-07_pre-slim.md` section 2.

## Where things are

Rules: `AGENTS.md`. Rulings in force: `DECISIONS.md`. Model code: `choice_model/README.md`. Results memos: `docs/research/results/`. Owner's view of the plan: `path.html`.
