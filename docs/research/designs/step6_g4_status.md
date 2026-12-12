# Step 6 G4 (public option on L): status, December 12, 2026

Uncommitted. Serves Step 6, Debate 3 (`step6_policy_modules_design.md`, G4).

## Built

- `choice_model/R/28_public_option.R`
  - Employer arm, read only when `po_employer_access != "none"`:
    - `po_config()` gains `esi_market`, `q_esi_override`, `pi_rate_esi`, `q_esi` and `esi_blend`, priced off the `small_group_esi` row.
    - Each employer column (singles ESI; family EF/EPO/ECD/S/SPO, excluding SMk) becomes a composite of the private and public variants through `po_compose`. This works in both the utility path and the log-CV path.
    - Outputs go to `e$po$esi`. New functions `po_esi_persons()` and `po_esi_firms()` report keep, buy and drop.
  - `po_pi_rate()` gains a `market` argument. Its default is unchanged.
  - The registry entry now sets `gain_universe = TRUE`.
- `choice_model/R/15_transition.R`: adds `po_ramp_weight()`, `po_ramp_years()` and `po_ramp_apply()`.
  - The ramp is off at `po_inertia_y1 = 1`.
  - It warns when the public share is above 50%.
- `choice_model/tests/test_po_v02.R`: a new test, added to `choice_model/ops/run_gates.sh` after `test_po_report`.
- Addendum (dated December 12) appended to `docs/research/preregistrations/public_option_v02_score_decisions.md`.

## Tests (logs in `choice_model/output/step6_g4/`)

- Run 1 (`test_po_v02_run1_fail.log`) failed one wrong assertion: an available but very expensive employer variant does not reproduce the base, because the s0 normalization lowers the private side. The test was changed to an equal-price neutrality check (`dbg_unaffordable.log`).
- Run 2 used the cached L calibration (`test_po_v02_run2_dev.log`).
  - Part 1 passed.
  - Part 2 (L, fixed factors, synthetic drops) passed.
  - Part 3 (three `score_policy` runs on L with two-way offers) was still running when the session ended, after more than 35 minutes. **Unverified.**
- Not run after the edits:
  - `check_v02_fixture.R` (PO-off identity; expected IDENTICAL because every new path is gated, but unverified);
  - `test_public_option_choice.R`;
  - `test_po_report.R`.

## Exploratory numbers

Calibration L, 2026 base, current-law schedule, base factors, synthetic drop vectors. These are mechanism checks, not scores.

| Arm | ESI persons | Public employer plan |
|---|---|---|
| Employer access `none` | 123.2M | none |
| `small_group` | 124.2M | 16.4M |
| `all_firms` | 126.7M | 72.6M |

- Small-firm offer value: mean +$131.
- `q_esi` = 0.687 against a nongroup `q` of 0.806.
- The employer public shares look large. That follows from λ = 0.25 with a public variant 31% cheaper; review it before EO125.

## Open

- Gainers' base offer value includes the plan: a one-line fix in `score_policy()`, owned by the hub.
- Fix the projection's offer κ in `run_projection.R:321` (Wave 2).
- The exclusion line prices public employer coverage at private premiums.
- Part 3 may be too slow for the gates; consider cutting it to one `score_policy` run.
