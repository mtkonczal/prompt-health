# Project State (`PROMPT`)

**Last updated:** 2026-12-07 (direction reset: test against CBO's own vintage before the grid). Single source of truth for the goal, the finish line and the next tasks. Keep under 80 lines; overwrite in place. The previous long version is at `docs/archive/logs/PROJECT_STATE_2026-12-07_pre-slim.md`.

## Direction (owner, 2026-12-07)

Stop extrapolating from the 2026 vantage point. First ask whether PROMPT, given the inputs CBO had at the time, reproduces what CBO found. Converge on a scorecard of strengths and weaknesses across the CBO estimates we hold, then build the grid. No more open-ended D34 diagnostics.

What we can and cannot claim from 60437 (June 2024, permanent extension), agreed with an adversarial reviewer:
- **Coverage is not a test.** Insured +3.4M and employer -3.5M are fitted (`beta`, `kappa`). Marketplace +6.9M is mostly forced by the coverage identity; only the split among marketplace, Medicaid and outside-marketplace nongroup is informative.
- **Cost and entrant composition are held out:** PTC cost, the FY deficit path (Table 2), new enrollees and credits by FPL band (Table 3).
- **Our 2026 inputs contaminate the comparison:** the 2026 current-law schedule (9.96% cap vs CBO's 8.65-9.11%), 2026 premiums, the Feb 2026 baseline (P.L. 119-21), and 2026 microdata mapped to the post-expiration CMS pool.
- **Allowed claim after a pass:** "Given approximations to CBO's June 2024 schedule, premium level and baseline (2026 microdata), and with its coverage totals fitted, PROMPT's FY2028-34 net federal cost is within X% of 60437 and its entrant composition within Y." Never "replicated CBO's methodology."

## Now: the 60437 vintage test (session 1, then stop and report)

1. Pre-register (D28): three input swaps (CBO Table 1 schedule; premium scale 0.85/0.89/0.92 with claims scaled; alignment to the June 2024 baseline), refit `beta`/`kappa` to 60437 insured and employer at those inputs (default-OFF config, `d72` untouched), score FY2028-34 mean net federal cost and Table 3 composition. Primary insured target 3.4M (D40 in force); 3.78M (nine-year) as sensitivity.
2. Clear the pre-registration with the adversarial reviewer; commit it and the script before running.
3. Run; bracket the microdata by re-mapping marketplace incomes to the PY2024 CMS distribution if feasible.
4. **Stop rule:** do below-400% entrants land at 3.4-3.8M and does the 400%+ mix move to within the registered band? Yes or no, report it, then go to session 2 or the grid. FY2026-27 is reported as ramp, not scored.

Session 2 (only if session 1 runs clean): the `d72` 2026-input path against 61734 Table 1 (same vintage), then a scorecard row per CBO estimate. Non-ePTC rows with no fitting: 58313 family glitch, 61377 Medicaid-loser allocation. 58313 ePTC is deferred (needs 2022 inputs).

## Model version

Current: **PROMPT v0.1.10** = preset `d72` (D73, adopted 2026-12-06). Previous: v0.1.9 = `s14` (`aa74f84`). First release will be 0.2 or 0.3. Cite the version in every result. No git tags until release (D75).

## Goal

Get PROMPT to a state where it makes sense to bring in an outside human reviewer and funders: an experimental model that scores a family of enhanced-credit options, with honest ranges and a CBO comparison tested at CBO's own vintage.

## Finish line: the "human-ready" enhanced-credit package

Done when all six exist, from one named commit with a version number:

1. **Vintage test and scorecard.** 60437 at June 2024 inputs (above), 61734 at 2026 inputs, one row per CBO estimate: what was fitted, what was held out, hit or miss.
2. **Scenario grid.** Current law vs low, medium and high extensions plus full ARPA/IRA. Insured, marketplace, Medicaid, employer, uninsured, benchmark premium, gross PTC and net federal cost by FPL band. Static 2026 and a 2026-34 path.
3. **CBO comparison** of the full-extension arm against 61734 and S.3385 on matched windows.
4. **Ranges.** `beta` target vintage (D40), 2021 log utility, `v5_notrim` base, vintage-fit parameter shift from item 1.
5. **Methods note and limitations**, including the D34 misses stated as limitations.
6. **Reproducibility:** one commit and version number, config file, no environment variables.

## Owner decisions still open

- **Define low, medium and high** (candidate: original ACA, halfway, ARPA; income cap 400%/600%/none). `score_policy()` takes any schedule via `sched_scen`.
- **D34:** closes when the vintage test reports; remaining misses become limitations.

## What the model already shows (v0.1.10, static 2026, 2026 inputs, full enhanced vs expired)

| Outcome | PROMPT | CBO | Status |
|---|---:|---:|---|
| Insured | +3.39M | +3.4M (60437) | Fitted (`beta`) |
| Employer coverage | -3.50M | -3.5M | Fitted (`kappa`) |
| Marketplace | +6.66M | +6.9M | Mostly forced by the identity |
| Medicaid | +0.48M | +0.5M | Held out, hit (partly via `kappa`) |
| Outside-marketplace nongroup | about -0.25M (derived) | -0.5M | Held out, miss |
| Insured, temporary (S.3385) | +3.89M | about +4.0M | Held out, narrow miss |
| Benchmark premium | -5.1% | -7.6% | Held out, short |
| Gross PTC | $48.6B | about $39.4B | Held out, high, 2026 inputs |
| 400%+ entrants (premium scale 0.89) | 1.98M | 3.85M | Held out, miss; credits 1.6x CBO's |

## Parked

Grid until the vintage test reports. MediKids, Medicare Buy-In at 55, public option, D34 hypothesis queue (`docs/research/results/d34_working_notes/`), ICHRA and exclusion caps.

## Gates

- Default `d72` must stay bit-identical: `GATE_SCOPE=current bash choice_model/ops/run_gates.sh <scratch>`.
- Full suite before a release or re-baseline (about 45 min). Last full run: D73, all IDENTICAL.

## Where things are

Rules: `AGENTS.md`. Rulings: `DECISIONS.md`. Model code: `choice_model/README.md`. Results: `docs/research/results/`. Owner's view: `path.html`.
