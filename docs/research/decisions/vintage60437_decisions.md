# CBO 60437 at CBO's own vintage, static 2026: design decisions

December 7, 2026. PROMPT v0.1.10 (`d72`). Owner direction in `PROJECT_STATE.md` ("Direction", "Now"). Design agreed between the lead and an adversarial reviewer (two rounds, read-only); round 3 approved with changes, all five must-fixes applied. Script: `choice_model/analysis/vintage60437_static.R`, committed with this file before running. Expectations: `docs/research/preregistrations/vintage60437_expectations.md`.

**Question.** Given approximations to the inputs CBO had in June 2024, and with `beta` and `kappa` refit to 60437's own coverage totals at those inputs, does PROMPT reproduce 60437's held-out entrant composition (Table 3)?

**What this test can and cannot show.**
- Coverage is not tested. Insured +3.4M and employer -3.5M are fit targets. Marketplace follows from the coverage identity once those two are fitted.
- Below 400% FPL, credit per entrant is mostly benchmark arithmetic (behavioral residual under 0.01, `aca_credit_vintage_results.md`). It tests the premium input, not behavior.
- The informative quantities are who enters: entrants below and above 400% and the credit per entrant above 400%.
- Seen before registration: at 2026 schedule and `prem_scale` 0.89 (claims unscaled), below-400% entrants 4.19M, 400%+ entrants 1.98M, 400%+ credit per entrant $4,399 against CBO's $2,692 (`credit_vintage/cbo_by_scale.csv`). This test changes the schedule, scales claims and refits; none of those runs exist.

**Inputs swapped ("2024 inputs").**
1. **Current-law schedule and ESI affordability threshold.** Statutory 2014 values times CBO's 2026 index. 60437 Table 1 prints the index for 2025 (0.9102) and the schedule for 2034 (9.11% cap, index 0.95895). Linear interpolation gives 0.915616 for 2026: below 133% 1.831%; 133/150/200/250/300/400% at 2.747, 3.662, 5.768, 7.371, 8.698, 8.698; affordability 8.698%. Actual 2026 (in `d72`): 2.10; 3.14, 4.19, 6.60, 8.44, 9.96, 9.96; 9.96. CBO did not print 2026, so the interpolation is ours.
2. **Premium level.** `prem_scale` 0.89 (central), 0.85 and 0.92 (band), inherited from the credit-vintage design (proxy vintages, not a CBO table). Claims scale with premiums: `spend_scale = prem_scale / 1.1253`. This also scales spending in utility (out-of-pocket cost, theta debt), which the refit absorbs.

**Not swapped (disclosed limitations).** 2026 CPS ASEC microdata and the v4 marketplace calibration (16.6M under 65 = CBO's February 2026 level; CBO's June 2024 baseline has about 15.4M under 65 in 2027-34), including the v4 income mapping onto the post-expiration CMS pool. The enhanced schedule (statutory, same in both vintages). Plan designs and relative prices by state and age. PolicyEngine 2026 tax rules. The 10-year path, macro vintage and baseline alignment are a separate run (below).

**Arms.**
- **G0 guard:** `d72` at 2026 inputs must reproduce the reconciliation (below-400% entrants 4.15351220231563M, credit $29.0507924588348B, gross change $48.5505051706B; tolerance 1e-6) or the script stops.
- **S0:** schedule swap only, `d72` parameters.
- **A0:** `d72` parameters at 2024 inputs (no refit).
- **A1, primary:** refit at 2024 inputs. Nested secant as the D72 fit: theta to base R0 1.035 (tolerance 2e-4), log kappa to employer -3.50M (0.01M), log beta to insured +3.40M (0.02M; D40 in force). Boxes: beta 5e-4 to 3e-3, theta 0.005 to 0.06, kappa 5e-5 to 8e-4. Outer step capped at 25%, budgets 6 / 8 / 7. Confirmation by a fresh calibration at the final values.
- **A1b:** A1 parameters at `prem_scale` 0.85 and 0.92, no refit (knob band).
- **A2, secondary:** refit with insured +3.78M (the nine-year reading of 3.4M).
- Coverage convention: ESI-priority primary source, total, all units (as the D72 fit). Permanent offers. Entrants: positive modeled HIU marketplace gains by projected-income FPL band, credit allocated proportionally (`aca_ptc_accounting.R`, unchanged).

**CBO comparators (Table 3).** Below-400% entrants 3.40M (ten-year average) or 3.78M (nine effective years). 400%+ share of entrants 51% (3.5 of 6.9). 400%+ credit per entrant: $113.1B over 34.66M entrant-years = $3,263 nominal, **$2,692** at the premium index 1.212, as `aca_ptc_comparison.R` computes it (bracket, no verdict: $2,791 at 1.169). Model entrant counts use the reconciliation's proxy definition (positive HIU marketplace gains); D72's "400%+ entrants 2.96M" is a different count and is not comparable.

**Stop rule.** The verdict is A1 only, at `prem_scale` 0.89 and index 1.212. A1b, A2 and the 1.169 index are reported but can neither rescue a fail nor overturn a pass. Pass only if all three hold at A1:
1. Below-400% entrants within 3.40M ± 0.20M (A1 is fitted to the diluted 3.40M). A2 is reported against 3.78M ± 0.20M, no verdict.
2. 400%+ share of entrants within 41% to 61% (10 points of 51%).
3. 400%+ credit per entrant within 25% of $2,692 ($2,019 to $3,365).

**Failure to fit.** If the A1 refit stops (box, budget, wrong-sign steps or confirmation outside tolerance), the verdict is "no fit at CBO inputs", reported as a finding. Boxes, budgets, tolerances and start points are not changed without a dated addendum.

Pass: the D34 composition misses were mostly input vintage; the model reproduces CBO's composition at CBO's inputs. Fail on any: the failing items are written up as limitations, D34 closes as "bounded, not resolved", and no further D34 diagnostics run. Each item is reported separately either way.

**Cost (registered, no verdict here).** Gross PTC change and net federal cost at A1, A1b and A2 against CBO converted as before ($38.05B gross, nine years, index 1.212; net federal against $31.2B and $30.7B from `PROJECT_STATE` history). These conversions are the fragile part; the verdict on cost waits for the path run.

**What any outcome does.** No default, preset or fixture changes. A1 and A2 parameters are a vintage-fit record for the ranges (finish line item 4), not a new default. The beta shift is weakly identified (about 0.2M insured per 10% beta). The kappa shift is confounded: `spend_scale` scales all claims (including ESI out-of-pocket and uninsured spending) while workers' ESI contributions stay in 2026 dollars, so marketplace coverage becomes about 11% cheaper relative to ESI. The kappa shift mixes the schedule effect with that artifact. Nothing is refit to the held-out composition (D28).

**Next run, registered later by addendum.** The 2026-34 path at 2024 inputs against 60437 Table 2 (FY2028-34 mean scored, FY2026-27 reported as ramp). It needs default-OFF code: a schedule path override, the macro vintage argument plumbed into `run_projection.R`, and alignment to the June 2024 baseline (`references/baselines/2024-06_cbo_60039/`, which has no Medicaid row).

**Outputs.** `results/vintage60437/` (`fit_log.csv`, `entrants_by_band.csv`, `cbo_comparison.csv`, `params.csv`, `schedules.csv`, `run_log.txt`). Results memo `docs/research/results/vintage60437_static_results.md`.
