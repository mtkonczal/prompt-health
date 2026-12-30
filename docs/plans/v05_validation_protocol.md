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

Reproduce [backcasts.R](../../choice_model/comparisons/backcasts.R) with the [2025 base](../../base_file/build_2025_v6.R), fixed employer offers and endogenous premiums. Show these previously seen rows together. All entries are percent changes in enrollment. Before a new run, check the 2025 file hashes in the [implementation plan](v05_plan.md#historical-inputs-need-a-separate-setup-step).

| Outcome | PROMPT 0.4.4 | Reference in saved run | Original grade |
|---|---:|---:|---|
| June individual market, including off-exchange | −21.5% | −18.0% | Pass |
| February paid Marketplace enrollment | −23.1% | −11.9% | Diagnostic |
| Marketplace above 400% of poverty | −30.9% | −34.7% | Fail |

The [original protocol and source links](../evidence/preregistrations/tier2_backcasts_decisions.md) record June counts of 25.2M and 20.5M and February counts of 21.8M and 19.2M. The June counts give −18.7%, not the −18.0% in the saved run. Retain the archived June reference and band (−22% to −10%) and show the recomputed figure beside them. The band allowed for up to roughly 1.5M subsidy removals outside the simulation. Adding all 1.5M back gives −12.7%, which assumes every removal ended someone's June coverage. Treat that as a sensitivity. PROMPT's pass clears the edge of the band by about half a point, so report it as a weak pass. February had no band. The above-400% band (−55% to −35%) excludes even the −34.7% selection figure. Verify the original sources and rounding before a fresh comparison.

**Split the result at 400% of poverty.** People at or below 400% account for 81% of PROMPT's Marketplace losses, and the original protocol has no test for them. These figures use the saved 0.4.4 run and the national totals in the CMS 2025 and 2026 open enrollment state files. They have been seen, so any test built on them is previously explored.

| Change, 2025 to 2026 | PROMPT | CMS selections, unknown income left out | CMS selections, unknown income counted above 400% |
|---|---:|---:|---:|
| At or below 400% of poverty | −21.8% | −3.6% | −3.6% |
| Above 400% | −30.9% | −34.7% | −15.7% |

The population builder counts CMS's "other or unknown" income group above 400% ([code](../../base_file/R/11_marketplace_adjust.R)). That choice decides whether PROMPT's drop above 400% looks too small or too large, so show both. Report below 100%, 100–250%, 250–300% and 300–400% separately where the sample supports it. Selections at 300–400% rose 7.4%, which may reflect changes in reported income. Use the national total rows, because state rows suppress small cells.

Plan selections are not paid enrollment, and CMS doesn't publish paid enrollment by income in the files we have. If all the extra nonpayment through February fell on the lower group, its drop would be roughly 10% to 12%, depending on the denominator. Treat that as a rough sensitivity.

The 2025 builder uses Census weights and reported Medicaid coverage without the 2026 population reweighting or Medicaid undercount adjustment. The 2025 baseline has 16.9M Marketplace enrollees under 65. CMS counted 21.8M of all ages in February 2025. Trace where the shortfall arises, compare composition by income and check denominators before attributing a gap to behavior. Keep the original weights for replication.

The month names describe the evidence. PROMPT solves an equilibrium without monthly adjustment. The last reference measures plan selections while the original band anticipated paid enrollment. Keep the old grade and show the mismatch. Check age coverage and contemporaneous eligibility and administrative changes. The first two rows cannot by themselves separate timing from off-exchange substitution.

Propose a second run holding the population, offers, credit rules and demand parameters identical to the expiration scenario while replacing solved premiums with observed 2026 gross prices. First verify matching geography, age curves, metal tiers, benchmark definitions and support. Do not apply nominal 2026 quotes directly to 2025 incomes. Before registration, propose a common dollar year for prices, incomes, guidelines and dollar thresholds, document the conversion and seek approval. Keep the statutory income ratios consistent. Report the effect of changing the overall price level separately from changes in relative tier and benchmark prices where feasible. Recompute subsidies consistently. Report how much the prediction changes and the remaining discrepancy. This exercise cannot identify a pure demand error. If prices cannot be matched, document the missing link.

### From the historical test to the score

The expiration test and the score we cite differ in population, starting point and employer response. Reversing the sign of one doesn't validate the other. Show three runs already in the plan side by side by income group:

1. The 2025 expiration with offers fixed, expressed as the change from expired to enhanced credits. Use enrollment under expired credits as the denominator.
2. The 2026 permanent extension with offers fixed.
3. The 2026 permanent extension with full employer response.

For each, report changes in Marketplace, off-exchange, employer, Medicaid and uninsured counts, and in gross credits. The gap between 1 and 2 reflects the year, population, prices and calibration together. The gap between 2 and 3 is the employer response. Historical evidence here bears on 1 only. State what has to hold for it to inform 2, and say that no test in this release checks 3.

### Introduction of enhanced credits in 2021–22

Build an evidence table of annual paid enrollment, subsidized enrollment, cost-sharing reduction enrollment and average credits from CMS. Check state and national series, platform changes and reporting periods. Keep ACS direct-purchase coverage separate. It includes off-exchange policies. The local CMS annual file lacks income bands.

Inventory pre-policy CPS, eligibility and tax rules, prices, plans and enrollment controls. Address the midyear start, outreach, special enrollment and continuous Medicaid coverage. Separate 2021 from 2022. Decide whether a like-for-like simulation is feasible and whether any causal comparison has a credible counterfactual. If feasible, register the design and run it. Otherwise publish the evidence table, missing inputs and decision. Do not manufacture paid enrollment by income.

### Silver loading and Medicaid unwinding

- **Silver loading.** Repeat the broad-to-silver shift on the 2026 population with offers fixed. Document the original 8–14% comparison for the combined income group above 250% through 400% of poverty. On December 25 the team corrected a test that added loading to prices that already included it and changed the comparison to the study’s preferred design. Preserve the earlier record separately. Retain the corrected joint 250–300% and 300–400% test, its post-result band choice and the alternative study design. The saved result fails the joint test: 23.7% at 250–300% of poverty against 7.9% (standard error 3.5), and 27.0% at 300–400% against 16.5% (8.4). The study's all-county design gives 28.3% (10.5) and 38.9% (12.3). Before reading this as excess demand, check the count. PROMPT counts Marketplace enrollees eligible for a credit, while the study counts enrollees who receive one. This tests a mechanism transported from the 2018 episode. It does not reconstruct the 2018 market.
- **Unwinding.** Show destinations after simulated Medicaid loss, including a split by access to employer coverage where supported. Ending expansion differs from the 2023–24 reviews. Keep this comparison ungraded until the affected population, reasons for loss, timing and follow-up coverage match. See [the earlier audit](../evidence/core_checks.md).

### Literature checks

Rerun [literature_checks.R](../../choice_model/comparisons/literature_checks.R) for Tebaldi's plan-switching response, worker take-up and child crowd-out. Verify each sample, shock, outcome and independence from the [calibration inputs](../methods.md). Separate fitted moments and outside model scores from empirical tests.

## How to read the scorecard

Preserve original grades in their own column. First judge comparability, then the size and precision of each error. Use **not comparable** for mismatched estimands, **inconclusive** for insufficient precision and **unavailable** for missing evidence. For matched, informative tests, preregister what constitutes **strong**, **reasonable** or a **material miss** for that outcome. A wide interval containing the prediction does not establish accuracy. No pooled pass rate, universal percentage cutoff or retrospective changes to bands.

For each material miss, trace the affected mechanism to a policy score, show a sensitivity if supported and state what remains uncertain. An enrollment test alone cannot establish the accuracy of tax offsets or premium growth.

### When a miss changes a claim

Before the official runs, record the exact scenarios and endpoints that define the range for each headline: people gaining coverage, one-year net federal cost and nine-year net federal cost. If a credible sensitivity, matched to the evidence, moves a headline outside its range, the owner reviews that claim. The choices are to widen the range or suspend the claim until the miss is explained. No single enrollment miss removes citation status automatically, because the income data are plan selections with unknown incomes. The owner decides any change in citation status.
