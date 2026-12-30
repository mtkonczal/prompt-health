# Historical validation protocol for 0.5

**Draft for feasibility review.** Registration is pending. No new tolerances, samples, weights or identification assumptions have been approved. See the [implementation plan](v05_plan.md) for the frozen model.

## Before any official run

1. Inventory existing evidence, including the [original protocol](../evidence/preregistrations/tier2_backcasts_decisions.md), [known problems](../results_and_known_problems.md) and [0.4.4 results](../../results/v044/backcasts.csv). Record which outcomes have already been seen, used in calibration or consulted during development. Repeating an old test cannot make it independent.
2. For each proposed test, check source availability, terms, coverage universe, geographic detail, sampling precision, dates and access to pre-policy inputs. Trace enrollment controls through the population builder, weights and calibration. Exclude outcome-period enrollment from the prediction base. Label any use of realized prices as conditional.
3. Prepare one dated record per test using the fields below. Obtain owner approval and freeze the record in version control before the official run. Disclose prior exposure even when the numerical prediction is new. Preserve amendments with dates, reasons and the original results. Private experiments remain private and require no registry.
4. Decide feasibility from data access, measurement and design before inspecting new scenario results. If the comparison was explored earlier, label it as such even if it was private. Keep a row for every official test. Never recast an exploratory result as a blind prediction. Grade the [2027 forecasts](../evidence/preregistrations/prospective_2027_decisions.md) separately, using their own original rules and files.

## What to record

| Field | Required detail |
|---|---|
| Question | ID, episode, policy mechanism, baseline and counterfactual, estimand and sign convention. Distinguish an observed change from an identified causal effect. |
| Population | Age, geography, income definition and poverty guideline year, eligibility, coverage hierarchy, denominator, exclusions, weights and sample support. |
| Measurement | Paid coverage, selections or survey coverage, on/off exchange, dates, point-in-time versus annual average, units, price year and deflator. |
| Design | Data sources and hashes, code revision, exposure to outcomes, input years, other policy changes, employer response, premium treatment and any identifying assumptions. |
| Decision | Primary outcome, secondary diagnostics, joint tests, comparison rule, tolerance in people, percentage points or dollars and its policy rationale. Record precision or power where relevant and when to withhold a grade. |
| Result | Prediction, comparison value, signed difference (PROMPT minus benchmark), uncertainty, historical grade, comparability, assessment, limitations, affected claims and reproducible command. |

Use CPI-U to restate published dollar shocks in 2026 dollars for behavioral comparisons. Preserve statutory thresholds and price relationships within the historical year. Distinguish changes in enrollment (%) from changes in coverage rates (percentage points). Report relative errors only when the denominator makes them interpretable.

## Core work

### Expiration of enhanced credits in 2026

Reproduce [backcasts.R](../../choice_model/comparisons/backcasts.R) with the [2025 base](../../base_file/build_2025_v6.R), fixed employer offers and endogenous premiums. Show these previously seen rows together. All entries are percent changes in enrollment.

| Outcome | PROMPT 0.4.4 | Reference in saved run | Original grade |
|---|---:|---:|---|
| June individual market, including off-exchange | −21.5% | −18.0% | Pass |
| February paid Marketplace enrollment | −23.1% | −11.9% | Diagnostic |
| Marketplace above 400% of poverty | −30.9% | −34.7% | Fail |

The [original protocol and source links](../evidence/preregistrations/tier2_backcasts_decisions.md) record June counts of 25.2M and 20.5M and February counts of 21.8M and 19.2M. Retain the archived June reference and band (−22% to −10%), which allowed for roughly 1.5M subsidy removals outside the simulation. February had no band. The above-400% band (−55% to −35%) excludes even the −34.7% selection figure. Verify the original sources and rounding before a fresh comparison.

The 2025 builder uses Census weights and reported Medicaid coverage without the 2026 population reweighting or Medicaid undercount adjustment. Compare the resulting baseline composition and denominators before attributing a gap to behavior. Keep the original weights for replication.

The month names describe the evidence. PROMPT solves an equilibrium without monthly adjustment. The last reference measures plan selections while the original band anticipated paid enrollment. Keep the old grade and show the mismatch. Check age coverage and contemporaneous eligibility and administrative changes. The first two rows cannot by themselves separate timing from off-exchange substitution.

Propose a second run holding the population, offers, credit rules and demand parameters identical to the expiration scenario while replacing solved premiums with observed 2026 gross prices. First verify matching geography, age curves, metal tiers, benchmark definitions and support. Do not apply nominal 2026 quotes directly to 2025 incomes. Before registration, propose a common dollar year for prices, incomes, guidelines and dollar thresholds, document the conversion and seek approval. Keep the statutory income ratios consistent. Report the effect of changing the overall price level separately from changes in relative tier and benchmark prices where feasible. Recompute subsidies consistently. Report how much the prediction changes and the remaining discrepancy. This exercise cannot identify a pure demand error. If prices cannot be matched, document the missing link.

### Introduction of enhanced credits in 2021–22

Build an evidence table of annual paid enrollment, subsidized enrollment, cost-sharing reduction enrollment and average credits from CMS. Check state and national series, platform changes and reporting periods. Keep ACS direct-purchase coverage separate. It includes off-exchange policies. The local CMS annual file lacks income bands.

Inventory pre-policy CPS, eligibility and tax rules, prices, plans and enrollment controls. Address the midyear start, outreach, special enrollment and continuous Medicaid coverage. Separate 2021 from 2022. Decide whether a like-for-like simulation is feasible and whether any causal comparison has a credible counterfactual. If feasible, register the design and run it. Otherwise publish the evidence table, missing inputs and decision. Do not manufacture paid enrollment by income.

### Silver loading and Medicaid unwinding

- **Silver loading.** Repeat the broad-to-silver shift on the 2026 population with offers fixed. Document the original 8–14% comparison for the combined income group above 250% through 400% of poverty. On December 25 the team corrected a test that added loading to prices that already included it and changed the comparison to the study’s preferred design. Preserve the earlier record separately. Retain the corrected joint 250–300% and 300–400% test, its post-result band choice and the alternative study design. This tests a mechanism transported from the 2018 episode. It does not reconstruct the 2018 market.
- **Unwinding.** Show destinations after simulated Medicaid loss, including a split by access to employer coverage where supported. Ending expansion differs from the 2023–24 reviews. Keep this comparison ungraded until the affected population, reasons for loss, timing and follow-up coverage match. See [the earlier audit](../evidence/core_checks.md).

### Literature checks

Rerun [literature_checks.R](../../choice_model/comparisons/literature_checks.R) for Tebaldi's plan-switching response, worker take-up and child crowd-out. Verify each sample, shock, outcome and independence from the [calibration inputs](../methods.md). Separate fitted moments and outside model scores from empirical tests.

## How to read the scorecard

Preserve original grades in their own column. First judge comparability, then the size and precision of each error. Use **not comparable** for mismatched estimands, **inconclusive** for insufficient precision and **unavailable** for missing evidence. For matched, informative tests, preregister what constitutes **strong**, **reasonable** or a **material miss** for that outcome. A wide interval containing the prediction does not establish accuracy. No pooled pass rate, universal percentage cutoff or retrospective changes to bands.

For each material miss, trace the affected mechanism to a policy score, show a sensitivity if supported and state what remains uncertain. An enrollment test alone cannot establish the accuracy of tax offsets or premium growth. Submit any change in citation status to the owner.
