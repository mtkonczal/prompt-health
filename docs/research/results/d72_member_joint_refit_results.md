# D72 Joint Refit Under Per-Member Family Tier Constants: Results (2026-12-06)

Pre-registration: [d72_member_joint_refit_prereg.md](../preregistrations/d72_member_joint_refit_prereg.md) (`27adb67`). Script `choice_model/analysis/fit_d72_member.R` (17.8 min, exit 0, no stop rule hit). Outputs `results/d72_refit_2026-12/`.

**Bottom line.** The D17/D19 fit converges under `fam_tau_scale = "member"`. All four targets hold in a fresh confirmation run. `kappa` and `theta` land where predicted. `beta` falls 21%, to `8.30e-4`, below the pre-registered range: lowering `kappa` cuts offer drops, and fewer drops push insured coverage up (to `+3.87M` at the old `beta`), so the price coefficient has to fall to bring insured back to `+3.40M`. `beta` is only weakly identified by the insured target. The larger uncertainty is the target itself (D40), and Phase C adds one target-vintage sensitivity for it.

## 1. Fit

Reproduction before fitting: the current spec and `member` at D19 values reproduce Step 2c (`4.3e-14`, `2.1e-14`).

| Parameter | D19 (`s14`) | D72 (`member`) | Pre-registered range | Verdict |
|---|---:|---:|---|---|
| `beta` | 1.05e-3 | 8.295e-4 | 0.95e-3 to 1.08e-3 | **Miss** |
| `un_debt_theta` | 0.030 | 0.02552 | 0.022-0.028 | Hit |
| `offer_kappa` | 2.45e-4 | 1.695e-4 | 1.6e-4 to 1.9e-4 | Hit |
| `offer_kappa_temp` | 9.75e-5 | 6.744e-5 | 6.0e-5 to 8.0e-5 | Hit |

Confirmation run at the final values: `R0 1.0350`, insured `+3.394M`, employer `-3.499M` (permanent), employer `-2.106M` (temporary). All within tolerance.

## 2. Identification

Finite-difference Jacobian at the final point (rows: response; columns: `theta`, log `beta`, log `kappa`):

| | `theta` | log `beta` | log `kappa` |
|---|---:|---:|---:|
| `R0` | 1.69 | 1.3e-4 | 0 |
| Insured (M) | 4.96 | 2.01 | -0.85 |
| Employer (M) | -6.48 | -0.46 | -2.43 |

Condition number `20.9` raw, `80.1` scaled by target tolerances. `R0` stays insensitive to `beta`. Insured moves only `0.19M-0.21M` per 10% change in `beta`, so `beta` is weakly identified: the interval keeping insured within `0.05M` of target is about `8.1e-4` to `8.5e-4`. That interval only restates the fit tolerance. The material uncertainty is the target: D40 reads CBO's steady-state insured gain near `4.0M` rather than the diluted `3.4M`, which would put `beta` near `1.1e-3`.

## 3. Held-out checks (not fitted)

| Check | Result | Pre-registered | Verdict |
|---|---:|---|---|
| S.3385 insured (temporary) | +3.89M | +3.95M to +4.15M | Narrow miss (inside the +3.8M to +4.3M surprise band) |
| 60437 marketplace | +6.66M | +6.5M to +6.9M | Hit (CBO +6.9M) |
| 60437 Medicaid | +0.48M | +0.45M to +0.55M | Hit (CBO +0.5M) |
| Benchmark premium (permanent) | -5.07% | -4.5% to -5.3% | Hit; still well short of CBO's -7.6% |
| dPTC (permanent) | $48.6B | $50.5B-$52B | Miss (lower) |

Other permanent-arm outputs: offers lost `2.62M` (D19 `2.73M`), 400%+ entrants `2.96M` (was `2.65M`; CBO about `3.5M`), net federal `$40.8B`. The 400%+ count and dPTC both move toward CBO, but the D34 gap remains.

## 4. Interpretation (lead and Reviewer agree)

The path is internally consistent: `kappa` falls 31%, which raises insured by about `0.47M`; at about `2.0M` per unit of log `beta`, `beta` must fall by a factor of about `0.79`. A price coefficient of `8.3e-4` sits inside this project's history (`5e-4` to `1.05e-3`) and well below the roughly `2.3e-3` implied by Finkelstein, Hendren and Shepard (2019). Lower `beta` means demand is less price-responsive, and dollar-denominated shifters and willingness to pay scale up by about `1 / 0.79`. Expected effects elsewhere: less price-driven crowd-out in MediKids (offers off), so likely lower federal Medicaid cost; Medicare Buy-In take-up less sensitive to the premium peg; smaller ESI exit under the Public Option. These are expectations, to be tested when those analyses are rerun under `d72`.

Both the lead and the Reviewer missed `beta`: neither prior accounted for insured falling as `kappa` rises (offer drops push some families into uninsurance, `-0.85M` per unit of log `kappa`).

## 5. Next (D72 implementation, then Phase C)

Adopt the point estimates. Implement, on a branch with full gates: default preset `d72` (`s14` plus `member` and these four values); `s14` and `p2` frozen; `p4` becomes `d72` plus the employer switches, with the old `p4` frozen as `p4s14`; Medicare Buy-In extended for `member` with its own test before the default flips; fixtures and identity gates re-baselined and recorded (as D66); Config A flagged stale; earlier results labeled old-spec. Phase C adds one target-vintage sensitivity (`beta = 1.05e-3`, `theta` re-solved to `R0`).
