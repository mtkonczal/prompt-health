# Phase 3 Tier 1 gate on December 10, 2026

**Gate failed.** Six of ten registered moments cleared their bands at the best evaluated point satisfying the pool pin. Four Tebaldi age bands missed. The search reached its configured 36-evaluation limit for the constrained optimizer after the 12-point seed grid. The result establishes a miss in this numerical search. The model configuration remains unlocked, and the preregistered stop rule halted progression to Tier 2 and Phase 4. [Fit decisions](../preregistrations/tier1_fit_decisions.md) · [Expectations](../preregistrations/tier1_fit_expectations.md) · [Full score table](../../../results/validation_v2/option_a_d28c70a/tier1_elasticities.csv)

## Household and pool fit

| Moment | Phase 2 | Best Tier 1 | Registered band | Result |
|---|---:|---:|---:|---|
| CommCare eligible adults, % | −16.314 | −26.707 | [−27.000, −24.000] | Pass |
| Tebaldi ages 26–31, % | −4.024 | −5.774 | [−7.832, −7.036] | Miss |
| Tebaldi ages 32–37, % | −3.690 | −5.318 | [−7.261, −6.383] | Miss |
| Tebaldi ages 38–43, % | −3.777 | −5.533 | [−6.973, −6.131] | Miss |
| Tebaldi ages 56–61, % | −2.615 | −3.987 | [−4.022, −3.642] | Pass |
| Tebaldi ages 62–64, % | −2.267 | −3.788 | [−3.290, −2.984] | Miss |
| Pool ratio | 1.111043232 | 1.026749753 | [1.026650000, 1.026750000] | Pass |

The selected common beta is 57.58087 and the unsecured-debt coefficient is 0.00805933. Both Marketplace nest parameters were fixed at 0.50. The fitted employer slopes are 0.000797752, 0.000614255, and 0.000475851 per dollar for under 100, 100–999, and 1,000+ workers. The employment-weighted tax-price elasticities match −0.8133, −0.2619, and −0.1227 in the three study bins to within 10⁻⁸. [Parameters](../../../results/validation_v2/option_a_d28c70a/tier1_parameters.csv)

## Identification and source alignment

The scaled Jacobian has rank five and condition number 25.26. The offer slopes have distinct local effects after the SUSB crosswalk. Along the pool pin, a one-unit increase in beta locally makes the age 26–31 response about 0.038 percentage points more negative and the age 62–64 response about 0.029 percentage points more negative. This helps the younger moment and worsens the older miss. The CommCare response also becomes more negative by about 0.224 percentage points per beta unit, so a change in beta of roughly 1.3 units would exhaust its lower-band margin at the selected point. The pool derivative in theta uses a bounded secant from zero to 0.01805933. The remaining perturbations use beta ±1% and kappa ±10⁻⁶. [Jacobian](../../../results/validation_v2/option_a_d28c70a/tier1_jacobian.csv) · [Scaled sensitivity](../../../results/validation_v2/option_a_d28c70a/tier1_scaled_sensitivity.csv)

The model pool includes the Marketplace members of mixed ESI–Marketplace families. Removing those dollars at fixed Phase 2 choice probabilities raises the ratio by 0.53262 percentage points. The external proxy comes from `EXP_CLM / EXP_PRM` across the 320 filings, with allowed claims and 2024 earned premiums. The incurred-claims ratio on those filings is 0.84197817. D83 uses 1.0267 as a proxy for the model's different numerator and 2026 premium vintage. [Source audit](../designs/phase3_tier1_source_checks.md#r0-formula-and-mixed-family-scope)

## Diagnostics outside the objective

The fixed-offer worker take-up elasticity was −0.083, inside the [−0.10, −0.03] diagnostic band. The +100 percentage point child eligibility experiment yielded 53.87% crowd-out, inside the [25%, 55%] band. It covers modeled citizen children newly below their state's policy threshold, using the locally staged PolicyEngine US 2.153.8 thresholds as of January 1, 2026. The numerator is the decline in any private coverage, and Medicaid gains include children with Medicaid as secondary to ESI. Multiply-covered children enter both coverage totals. The 2.334 million increase in dual coverage accounts for the entire difference between the sum of recorded coverage changes and the population change. [Diagnostic values](../../../results/validation_v2/option_a_d28c70a/tier1_diagnostics.csv) · [Child coverage accounting](../../../results/validation_v2/option_a_d28c70a/tier1_child_coverage.csv)

The 10% employer-cost shock generated elasticities of −2.269, −0.582, and −0.180 in the three Census study bins. In the model size bins the small-firm responses are larger than the descriptive Urban HIPSM ranges. Urban varies premiums and this diagnostic varies the employer share of a single premium. The after-tax-price results are −0.713 for under 100 workers and −0.174 for 100–999, compared with −0.617 and −0.047 in the Gruber and Lettau working paper. CBO’s offer-decision documentation cites that study and does not publish a numerical response to this perturbation. [Offer comparisons](../../../results/validation_v2/option_a_d28c70a/tier1_offer_comparisons.csv) · [Source definitions](../designs/phase3_tier1_source_checks.md#employer-comparisons-outside-the-fit)

## Reproduction

From the repository root, use a fresh output directory. The saved cache contains only Tier 1 evaluations on the same base and targets. Omitting the optional cache recomputes the seed grid and may move the selected point within numerical tolerance.

```sh
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 TIER1_FAST_GNL=1 \
  Rscript choice_model/validation_v2/01_fit_literature_elasticities.R \
  choice_model/output/phase3-option-a-reproduction 36 \
  choice_model/output/phase3-option-a-fit-20261210/tier1_trace.csv
```

The child diagnostic used threshold file SHA-256 `df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8`. Run the diagnostics with the same thread limits via `Rscript choice_model/validation_v2/tier1_diagnostics.R <FIT_DIR>`.

The fit returned status 2 with `All target bands clear: FALSE`. The exact-CV test passed, including the unit test showing the expected $20 change from the two after-tax channels.
