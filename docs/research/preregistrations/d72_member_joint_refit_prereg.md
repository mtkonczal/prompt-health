# D72 Joint Refit Under Per-Member Family Tier Constants (PRE-REGISTRATION, D28; 2026-12-06)

Status: written and committed BEFORE any fitting run. Owner ruling D72 (`0c93235`). Results go in `docs/research/results/d72_member_joint_refit_results.md`. Later changes go in dated addenda below the line; this text is not rewritten.

## 1. What is fitted, to what

Base `v4`, preset `s14` with `fam_tau_scale = "member"`, 2019 utility form, current-law 2026 baseline, enhanced-PTC scenarios (permanent and temporary offer modes), as in D17/D19. The D17/D19 fitting rule is reused unchanged:

| Parameter | Current (`s14`, D19) | Target | Tolerance |
|---|---:|---|---|
| `un_debt_theta` | 0.030 | `R0 = 1.035` (insurers' 2024 loss ratio) | +/- 0.0002 |
| `beta` | 1.05e-3 | CBO 60437 permanent: insured `+3.40M` (= -dUN, ESI priority, permanent offers on, as in D19) | +/- 0.02M |
| `offer_kappa` | 2.45e-4 | CBO 60437 permanent: employer `-3.50M` | +/- 0.01M |
| `offer_kappa_temp` | 9.75e-5 | CBO S.3385 temporary: employer `-2.10M` | +/- 0.01M |

The 60437 targets are diluted 10-year averages on 2024 schedules (D40); the owner chose to keep them. **Held out (not fitted, reported as checks):** S.3385 insured `+4.0M`; 60437 marketplace `+6.9M`, Medicaid `+0.5M`, outside the market `-0.5M`; CBO 61734 steady state; benchmark premium change `-7.6%`. No other parameter is refit (`spend_scale`, `rho`, `tier_share_target`, `mu` fixed).

## 2. Procedure

Script `choice_model/analysis/fit_d72_member.R` (analysis only; no model code change), using `calibrate_baseline()` and `score_policy()`; one R process, thread-pinned.

1. **Reproduction (stop on mismatch at 1e-6):** current spec at D19 values reproduces Step 2c `S` (E1); `member` at D19 values reproduces Step 2c `member` (E1: `R0 1.0427`, insured `+3.47M`, employer `-4.70M`, offers lost `3.83M`).
2. **Nested secant search:** inner A, `theta` given `beta` to `R0` (budget 6 calibrations); inner B, log `offer_kappa` given `beta`, `theta` to employer (budget 8 scores); outer, log `beta` to insured (steps capped at 10%, budget 5 outer points); then log `offer_kappa_temp` to temporary employer (budget 8).
3. **Confirmation:** one fresh calibration at the final four values; all four targets must hold within tolerance in that run.
4. **Identification check:** finite-difference Jacobian of (`R0`, insured, employer) with respect to (`theta`, log `beta`, log `offer_kappa`) at the final point, and its condition number; confirm `R0` is still insensitive to `beta` under `member`. If insured moves less than about `0.3M` per 10% change in `beta`, `beta` is weakly identified: report the interval of `beta` that keeps insured within `0.05M` of target, not a point.

**Stop rules (report, never continue silently):** any non-convergence or NaN/bracket warning; a parameter leaves its box (`beta` 7e-4 to 1.4e-3; `theta` 0.005 to 0.06; `offer_kappa` 5e-5 to 5e-4; `offer_kappa_temp` 2e-5 to 3e-4); two successive secant steps of the wrong sign; budget exhausted (report best point and remaining gap). Wall-time cap 90 minutes.

## 3. Predictions (mechanism first)

Under `member` at D19 values, holder families value the marketplace more per member, so offers lost rise to `3.83M` and employer coverage falls `4.70M`; `R0` rises to `1.043`. A linear fit across the Step 2c specs (dESI about `0.56 + 1.08 x` offers lost) puts the `-3.5M` employer target at about `2.72M` offers lost, close to the old level, so `kappa` must fall roughly in proportion. `theta` falls to bring `R0` back (slope about 2). Insured barely moved under `member` at old values, so `beta` moves little.

| Parameter | Lead | Reviewer (independent) | Range |
|---|---:|---:|---|
| `un_debt_theta` | 0.026 | 0.026 | 0.022-0.028 |
| `offer_kappa` | 1.8e-4 | 1.75e-4 | 1.6e-4 to 1.9e-4 |
| `offer_kappa_temp` | 7.2e-5 | 6.9e-5 | 6.0e-5 to 8.0e-5 |
| `beta` | 1.03e-3 | 1.01e-3 | 0.95e-3 to 1.08e-3 |

Held-out checks: S.3385 insured `+3.95M` to `+4.15M`; 60437 marketplace `+6.5M` to `+6.9M`; Medicaid `+0.45M` to `+0.55M`; benchmark premium `-4.5%` to `-5.3%` (still well short of CBO's `-7.6%`); dPTC `$50.5B-$52B`.

**What would surprise us:** any parameter outside its range; insured flat or non-monotone in `beta`; the fit failing to converge within budget; held-out S.3385 insured outside `+3.8M` to `+4.3M`.

## 4. After the fit (separate commits, gated)

1. **Presets.** New default preset `d72` = `s14` with `fam_tau_scale = "member"` and the refit values. `s14` stays frozen (D19 values, `"hiu"`), like `p2`, so legacy identity gates remain valid. `p2` stays `"hiu"`. `p4` becomes `d72` plus the employer switches, with no separate fit; the old `p4` is frozen as `p4s14` so D69/D70 results stay reproducible. `p4`'s employer response on `d72` is reported as a check; a miss is a finding, not a refit trigger. Config A is flagged stale.
2. **Medicare Buy-In.** Before the default flips, extend `26_medicare_buyin.R` so moved members carry `tau` times the change in nongroup member count on tiered alternatives (currently `member` with `mbi_on` is refused), with its own test.
3. **Re-baseline** (as D66): new fixtures for `d72` (identity and projection), `test_params.R` anchors, `test_scenario_state.R` PTC snapshot, `test_tau_norm.R` default checks; full gates; recorded in a decision row.

---
Addenda (dated, below this line only).
