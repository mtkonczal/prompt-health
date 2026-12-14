# Preregistration draft: remove the two CBO-fitted values from L (v0.2.1)

Status: DRAFT, 2026-12-13. Nothing has been run under this plan. It becomes binding once committed, and it must be committed before any Tier 1 evaluation with θ free and before any `eptc_temp` run. Agreed by the Lead session and the Researcher agent. The owner approves it by committing.

## Why

Two parameters in the locked L config (`choice_model/config/v02_literature.R`) trace back to fits to CBO scores:

| Parameter | Current value | Where it came from |
|---|---|---|
| `offer_temp_mult` | 0.4 | Ratio of the pre-v0.2 kappas, fit to CBO S.3385 and CBO 60437 |
| θ (`un_debt_theta`, `un_debt_theta_2021`) | 0.025 | Fixed by D82a with no source recorded. It equals D72's 0.02552 rounded, and D72 was jointly fit to CBO 60437, S.3385 and R0 |

v0.2.1 replaces both with values that have no CBO input. Nothing else about the model changes.

## Rule 1: temporary-policy employer multiplier

Set $m_s = 1 - \exp(-(r + \delta_s)T)$, with:

- $r = 0.122$ (Poterba and Summers 1995)
- $\delta_s$ = Census BDS employment-weighted firm death rate by initial firm size, pooled 2017-2022
- $T = 3$, $p = 0$

That gives `offer_temp_mult = c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309)`.

The derivation is in `docs/offer_temp_mult_derivation.md`. These values are final and are not revisited after any result.

## Rule 2: θ

**Step A, joint branch.** Fit β and θ jointly on CommCare and pooled Tebaldi.
- Keep the D82a gates: CommCare in [−27%, −24%], pooled Tebaldi within 1.0 pp of −5.684050443551579%, and the age-gradient gate. The five Tebaldi age bands stay diagnostics.
- Use the D82a objective, which is the average squared standardized residual.

**Accept the joint fit only if all three hold:**
1. θ's profile 95% interval lies inside (0, 1) and excludes both bounds. The interval is the set of θ where the *sum* of squared standardized residuals over the two moments, minimized over β, rises by at most 3.84 (χ²₁, 0.95) above its minimum. On the D82a average, that is a rise of 1.92. Pooled Tebaldi is standardized by its 1.0 pp tolerance, not a true standard error, so this is a quasi-likelihood interval.
2. The condition number of the scaled 2×2 household Jacobian (β, θ) is at most **30**.
3. All gates pass at the optimum.

**Step B, fallback.** If any of the three fails, including a corner solution, set **θ = 0** and refit β alone under the D89 procedure.
- θ = 0 means the uninsured bear only the out-of-pocket payments MEPS observes, and unpaid bills cost them nothing further. It is a stated assumption, not a neutral one.
- Both the Lead and the Researcher expect this branch, because CommCare and pooled Tebaldi mainly move β.

**Sensitivity, either branch.** Refit β at θ = 1, the model's own upper bound where all unpaid debt lands on the uninsured. If no β passes the gates at θ = 1, report that as the result.

**Rejected: D83's pool pin (R = 1.0267).**
- 1.0267 is CMS allowed claims over premium, and allowed claims include member cost sharing. PROMPT's claims exclude member out-of-pocket and include no reinsurance (`10_premium_loop.R`).
- The CMS ratio on PROMPT's basis is (incurred + net reinsurance) / premium = (119.648 + 3.996) / 142.103 = 0.870.
- From the Option A Jacobian (dR/dθ = 1.169), R is about 1.017 at θ = 0. So 0.870 is unreachable at any θ ≥ 0.
- Pinning to 1.0267 would pick a ratio on the wrong basis because the model can reach it. That is D82a's objection.
- The gap is reported as a known claims-level misspecification. θ is not used to absorb it.

## Employer offer slopes

Hold `offer_kappa_size` at L's values and grade the three AFG bands in `tier1_target_spec.csv` at the held slopes, as D89 did. If any band fails at the new (β, θ), refit the three slopes under the D82a offer block. Rule 1's $m_s$ then scales whatever slopes result.

## Run order

1. **Bridge run, before any config change:** run `eptc_temp` on L with θ = 0.025 and m = $m_s$ (about 6 minutes). Together with the current row (θ 0.025, m 0.4) and the final row, this splits the `eptc_temp` change into the part from m and the part from θ.
2. **Rule 2 fit:** Step A, then Step B if needed, then the θ = 1 sensitivity.
3. **Write v0.2.1 L:** new β, the new θ in both fields, `offer_temp_mult` = $m_s$, and slopes only if Rule 2 required it. Update `v02_literature.sha256`, regenerate the v0.2 fixture, and run the fast and slow tests.
4. **Rerun on v0.2.1 L:** the full scorecard (about 2.8 hours), the historical tests, and the Tier 1 and Tier 2 backcast rows. Report the 2027 forecasts as ungraded.
5. **Reporting:**
   - The Dec 11 frozen 2027 bets stay graded as made.
   - Calibration A is marked retired, since it also uses θ = 0.025.
   - `eptc_temp` shows the headline at $m_s$ plus these sensitivities: T = 2, r alone, firm-weighted δ, m = 1, and offers frozen as a diagnostic. It carries the label "inherits the permanent offer slope (~2.1× CBO); not an independent test of temporariness".

## Not changed here (flagged for the owner separately)

These are CBO-derived inputs that are not fits to CBO scores:

- The base file's population reweighting, its Marketplace level (`level = "cbo"`) and its Medicaid target (74.4M).
- The P.L. 119-21 inputs from CBO 61837: 10% churn, 70% procedural share, and `procedural_ratio` = 1. KFF's unwinding tracker gives 69% procedural, an independent near-match for the 70%.

These are labeled differently:

- **Base-file totals** are baseline level targets, not fits to any policy response. They don't compromise held-out policy tests, so no row is labeled for them. They are disclosed in the methods section.
- **The P.L. 119-21 inputs** are CBO's own assumptions about that policy, and the row is then compared with that same CBO score. Until they are re-sourced, only the `pl119_wr_rd` row carries the label "not held out: uses CBO 61837 administrative-loss inputs".

## Code already in place

`00_params.R` accepts `offer_temp_mult` as a scalar or as a vector named exactly like `offer_kappa_size`, in the same order. `test_params.R` covers the scalar, vector, reordered, unnamed, wrong-length and negative cases. The fast suite passes (2026-12-13).
