# Validation scorecard, wave 1: D34 tests on v0.2 (decisions)

Registered December 11, 2026, before any v0.2 value for these tests is computed. These are reruns of three held-out tests first registered for v0.1.10 under D34. Every endpoint, band, exclusion and verdict rule stays exactly as in the original decisions files:
- `docs/research/decisions/aca_cms_stock_test_decisions.md`;
- `aca_state_contrast_decisions.md` with its implementation addendum;
- `aca_expiration_contrast_decisions.md` with its addendum.

This file records only the choices a v0.2 port forces.

The model is the locked v0.2 config (`v02_literature.R`, SHA-256 `9ce8923c...d079`), unchanged. No result here can change a parameter, band, config, lock or status of record (D28). Phase 3 is still awaiting the owner's ruling, and this run does not bear on it.

**Not blinded.** The CMS and KFF data, the v0.1.10 results, and v0.2's 2025-base response by FPL band (`05_explore_fpl_gradient.R`, exploratory) were all seen before this registration.

## Model side, one shared run

- New script `choice_model/validation_v2/06_d34_person_level_2026.R`. On `data/processed/base_file/asec2026_persons_v6_areas.rds` it calibrates on `current_law_2026` (the observed 2026 state), solves premiums under `enhanced`, and writes one row per modeled person:
  - pid, PH_SEQ, GESTFIPS, own age, annual FPL, projected FPL;
  - Marketplace mass by tier (B, S, G) and off-exchange mass, under both arms.
- Totals must equal `market()` at 1e-9.
- **Offers held fixed** (D80 convention, `solve_premiums`). The v0.1.10 runs used the permanent employer-offer response. This changes the estimand: offer-driven moves into the Marketplace are absent from v0.2's figures. This is disclosed beside every verdict.
- **Universe:** modeled people only, as in v0.1.10. The held-constant Marketplace count is reported beside it.
- **No level alignment.**
- **Dropped** (no v0.2 source; none of them is graded):
  - the credit-per-positive-person and APTC secondaries in the stock test;
  - the positive-credit descriptive columns in the expiration test.

## Per-test choices

**CMS stock test (P1, P2, P3; ±5 pp).**
- Reuse the CMS-side script from the archive tag unchanged, with a new output folder. Only the model-side file is new.
- Keep the `fpl_proj > 400` boundary as coded in v0.1.10.
- The PY2024 comparison is still cross-vintage (2026 prices against PY2024 enrollment), as in v0.1.10.
- Rerun the PY2022, PY2023 and PY2025 replications as descriptives, applying the not-reported-cell rule exactly as the v0.1.10 results memo applied it. It is now written here in advance.

**State paid-enrollment contrast (S1 ratio band [1, 3]; S2 slope range [0.33, 1.0]).**
- Reuse sections 2 to 6 of the archived `state_contrast.R` unchanged. Only section 1 reads the v0.2 person table.
- **Jackknife and split halves:** all modeled households, sorted by PH_SEQ, seed 20261207, halves drawn first, then G = 20 groups, as the addendum orders them.
- State exclusion rules 1 to 5 are frozen, including Maine under rule 4. v0.2's CPS sample count for Maine is reported.
- **The IV direction is fixed in advance** as the direction v0.1.10 reported as primary (0.467). The reverse direction and the TX and FL leverage checks are descriptive.
- The high-income cutoff stays `>= 400` as coded here.

**Expiration contrast (E1 400%+ selections, E2 total selections; band [1, 3], k = 2 sensitivity).**
- Reuse the archived `expiration_contrast.R` CMS section unchanged, reading the verified state-level ZIPs. Section 1 reads the v0.2 person table. The hard-coded v0.1.10 total guards are replaced by a check against `market()`.
- **Primary:** the 2026 base, CY2026 enhanced to current law, as registered.
- **Sensitivity, no verdict:** the same ratios from the 2025-base Backcast 1 person file.

## Report

- One table per test: v0.1.10 (registered result) beside v0.2, with every endpoint, interval and verdict, and the offer-response difference stated in the table note.
- Results go to `results/validation_v2/d34_v02/`.
- `results/validation_scorecard.csv` and the HTML scorecard are updated from these files.
- One run per test. Plumbing fixes (paths, argument names) are listed in the results memo. No input column is recoded.
