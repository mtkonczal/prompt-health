# Tier 2 v0.1.10 comparison: decisions

Registered December 11, 2026, before any v0.1.10 run on these inputs. This is a held-out comparison under D28 and D74. It asks whether the v0.2 rebaseline did better or worse than the archived model against the real-world D80 Tier 2 targets.

v0.1.10 is graded against the unchanged D80 bands. The v0.2 record is not regraded, and no result here can change a v0.2 parameter, band or status. A v0.1.10 pass does not reinstate v0.1.10.

## Model

- Archived v0.1.10 at tag `archive/v0.1.10-d72` (`6aee801`), preset `d72`, with model code and parameters unmodified.
- Extract it with `git archive` into a scratch folder outside the checkout, with `data/` symlinked. No worktree, no checkout of the tag.
- A new driver, `choice_model/validation_v2/03_v0110_comparison.R`, sources the extracted code and supplies inputs. It does not source `tier1_gnl.R` or any other v0.2 file except the copied metric functions described below.

**The models differ in more than parameters.** Archived d72 uses `utility_form = "2019"` (CARA, linear in dollars), `un_wealth = FALSE` (so the 2025 wealth input has no effect), and `esi_contrib_mode = "flat"`, and it has no `regularize_shifters`. Any difference in results mixes utility form, parameters, calibration machinery and, in Backcast 2, benchmark method. No difference is attributed to a single component.

## Inputs (Backcast 1, 2025 base)

Give v0.1.10 the same inputs v0.2's corrected 2025 backcast received, wherever the archived interface accepts them:
- the person file `data/processed/base_file/asec2025_persons_v6.rds`;
- the staged 2025 wealth file, inert under `un_wealth = FALSE`;
- the PY2025 tier-ratio and design files, assigned to the same parameter fields as `settings_2025()`;
- 2025 OEP metal-share targets;
- an affordability threshold of 9.02%;
- no ESI premium growth;
- no Marketplace level alignment.

Do not use `cm_apply_real_plans()`, which reads 2026 files. The driver makes one function override: `poverty_line_2025()` returns the 2024 HHS guideline for this base, with the same size-1 load check as v0.2 (Addendum 1b). Anything the archive cannot accept is recorded as a gap. Benchmarks are state medians in both models for Backcast 1. Offers are fixed.

## Feasibility rule (no judgment)

Any error in baseline calibration or the premium solve on the 2025 file marks the 2025 comparison `INFEASIBLE_UNMODIFIED`, whatever the message. The archive is not patched.

Driver plumbing may change only argument names and file paths. No input column is renamed, built or recoded.

The pre-declared fallback is a diagnostic with no D80 grade. Both models run on `data/processed/base_file/asec2026_persons_v6_areas.rds`, enhanced against statutory schedule, offers fixed, with the same metrics. v0.2 uses its rating-area benchmarks and v0.1.10 its state medians.

## Contrasts and metrics

- **Backcast 1.** Enhanced against the 2026 statutory schedule. Solve with `solve_premiums(..., base = bc$base_eval, b0 = bc$b0)` as v0.2 does. Copy the definitions of v0.2's `market()`, `group_count()` and `market_metric()` from `02_backcast_real_world.R` at the registration commit into the driver without edits. Grade individual market (MKT + OFF) on [−22%, −10%] and Marketplace above 400% projected FPL on [−55%, −35%]. Metal shares, Marketplace only, and platform splits are diagnostics, as in D80.
- **Backcast 2.** Silver loading on `asec2026_persons_v6_areas.rds`, the person file v0.2 used, with the v0.2 design (`Rstd = R_base`, `L = 0`, fixed offers, statutory schedule). v0.1.10 cannot read rating-area benchmarks and uses state medians. This difference is disclosed and is part of the model difference. Any error on this file marks Backcast 2 `INFEASIBLE_UNMODIFIED`; there is no substitute file. Grade Marketplace at 250–400% FPL on [8%, 14%] and the three metal signs. Gross silver ±3 pp around +11.4% is mechanical.
- **Backcast 4.** `NOT_RUN`: the archive has no Medicaid eligibility-loss switch.

## Reported alongside

- **Universes.** Each model's baseline in millions and its held-constant count. Report the v0.1.10 2025 Marketplace baseline against the 20.80M comparable target.
- **Common-person diagnostic.** Backcast 1 metrics recomputed on the people both models simulate (the intersection of modeled person IDs).
- **First stage, Backcast 1.** The weighted mean annual change in the benchmark net premium (benchmark premium less credit, floored at zero) for baseline modeled Marketplace enrollees in each graded cohort, for each model.

## Shared-input caveats, disclosed for both models

- ESI contribution constants are in 2026 dollars.
- The health-spending dollar year in the 2025 file is unresolved: the build code says 2025, the audit text says 2026.
- `mkt_sub_adj` is uncapped at 400% FPL in the 2025 file.
- No sampling uncertainty is computed. Differences of a few points are reported, not interpreted.

## Stop rule

One run per contrast. Results go to `results/validation_v2/v0110_comparison/`. A memo reports v0.1.10 and v0.2 side by side, with each status, the feasibility outcome, and every plumbing fix.
