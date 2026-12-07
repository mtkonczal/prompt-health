# Why enhanced marketplace subsidies cost more in PROMPT

The permanent extension raises modeled annual gross credits from **$102.11 billion to $150.66 billion** in calendar 2026. The change, **$48.55 billion**, reproduces the archived D72 result. Comparing the insurance units' payments with the federal ledger explains the increase to rounding. Comparing the model with CBO points to a different question. **Why do people drawn into the marketplace receive larger credits in PROMPT?**

## Where the $48.55 billion goes

| Projected household income | Additional marketplace people, millions | Credit change at baseline enrollment, $B | Changes in offer and plan probabilities at reform credits, $B | Gross credit change, $B |
|---|---:|---:|---:|---:|
| Below 400% of poverty | 4.15 | 2.10 | 32.58 | 34.68 |
| At or above 400% | 2.51 | 0.54 | 13.33 | 13.87 |
| **All** | **6.66** | **2.64** | **45.91** | **48.55** |

Both preregistered national terms are positive. Most of the increase comes from changes in the probability of coverage arrangements, including a worker retaining employer coverage while other family members buy a marketplace plan. Those split arrangements account for $6.26 billion of the total change. Insurance units with a baseline employer offer account for $16.53 billion and those without one for $32.02 billion. These are descriptive partitions of the same total. Isolating the causal effect of employer response would require a separate counterfactual. [Income breakdown](../../../results/aca_ptc_reconciliation/by_income.csv) · [Detailed cells](../../../results/aca_ptc_reconciliation/cells.csv)

The income definition matters more than the boundary convention. The archived diagnostic gives 2.96 million additional marketplace people strictly above 400% of annual poverty income. The projected-income measure gives 2.51 million at or above 400%. Units exactly at the threshold account for about 0.001 million of the enrollment change on either definition. The difference mainly reflects which households move between income bands when the model uses projected income. [Market counts](../../../results/aca_ptc_reconciliation/market_counts.csv) · [Boundary check](../../../results/aca_ptc_reconciliation/boundary.csv)

## Where PROMPT differs from CBO

Using the project's nine-policy-year conversion and premium-growth factor of 1.212, CBO's window total corresponds to $38.05 billion annually. The difference is **$10.51 billion**. The within-unit allocation described below assigns $42.15 billion of PROMPT's increase to additional marketplace enrollment, versus $33.78 billion under the converted CBO comparison. That accounts for **$8.37 billion** of the gap. The remaining **$2.14 billion** is the difference between the two residuals. Under the ten-year conversion the total gap is $14.31 billion, including $11.74 billion on the additional-enrollment comparison. CBO's publication supplies no directly comparable CY2026 estimate.

| Projected income | PROMPT proxy credit per additional person | CBO credit per additional person, normalized | Dollar gap from counts, $B | Dollar gap from credits per person, $B | Additional-enrollment dollar gap, $B |
|---|---:|---:|---:|---:|---:|
| Below 400% | $6,994 | $6,196 | +2.32 | +3.31 | +5.64 |
| At or above 400% | $5,215 | $2,692 | −3.61 | +6.34 | +2.73 |
| All incomes pooled | $6,324 | $4,431 | −4.25 | +12.62 | +8.37 |

The count term values excess or missing enrollees at the CBO mean credit for that row. The credit term values the mean-credit difference at the model count. The pooled row uses the national mean, so its count and credit terms include differences in income mix. Each row adds across before rounding. Below 400%, both more people and higher credits contribute to the gap. At higher incomes, the smaller enrollment response partly conceals a substantially higher credit per person. The higher modeled mean appears in each of CBO's four published bands above the threshold. [Five-band comparison and both annualizations](../../../results/aca_ptc_reconciliation/cbo_comparison.csv)

**Next empirical check.** Within each higher-income band, trace the credit back to the age-rated benchmark, income-based required contribution, eligible family members, and cap at the selected plan premium. Compare the implied benchmark distribution with external marketplace data for similar ages, locations and family structures. Below 400%, examine both the size of the enrollment response and the mean credit. The June 2024 CBO baseline, the 2026 model baseline and the two entrant definitions differ. The present exercise localizes the discrepancy, and D34 remains open.

## Reproduce the calculation

To explore the committed results in base R, start with this example. It recovers the gross credit change for households with and without a baseline employer offer and shows how much comes from each term. Select one income definition because the detailed table presents the same units twice.

```r
cells <- read.csv("results/aca_ptc_reconciliation/cells.csv")
projected <- subset(cells, fpl_def == "fpl_proj")
aggregate(cbind(dPTC_B, credit_B, probability_B) ~ base_offer, projected, sum)
```

Run from the repository root on the v4 person file with R and data.table installed. The runner selects the d72 calibration, solves for premiums and the permanent employer offer response, and checks the results against the archived confirmation score and federal ledger. Use a fresh output directory to compare your copy with the committed aggregates.

```sh
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_aca_ptc_reconciliation.R --out-dir=/tmp/prompt-aca-reconciliation
```

The [aggregate tables](../../../results/aca_ptc_reconciliation/) can be read without the microdata. The model input is `data/processed/base_file/asec2026_persons_v4.rds`, SHA-256 `ea0bc39f344e54d1671a3f2b6f5ab62bcc7aac202010240459125ab705de4e01`. Git excludes this file. For a rebuild, stage the public inputs at the paths recorded in the [data manifests](../../../data/raw/) and set up the [PolicyEngine environment](../../../base_file/policyengine/README.md). The default build chain is [base file](../../../base_file/run_base_file.R), [population reweighting](../../../base_file/run_reweight.R), then [marketplace adjustment](../../../base_file/run_marketplace_adjust.R). The analysis was run on the existing v4 input.

## How to read the decomposition

Both scenarios describe the same modeled under-65 population in calendar 2026. The base applies the 2026 current-law schedule. The reform restores the enhanced premium tax credit schedule permanently. Credit dollars include the refundable outlay and the reduction in revenue. The federal deficit also depends on Medicaid spending and tax receipts from compensation changes.

For each health insurance unit, employer offer outcome and marketplace plan, let $p$ be the joint probability of that outcome and $c$ the applicable credit capped at the eligible premium. With 0 denoting current law and 1 the extension, the weighted change in gross credits sums two terms.

* **Credit change at baseline enrollment.** Weight $c_1-c_0$ by $p_0$. This captures the new subsidy schedule and the change in premiums for the baseline distribution of alternatives.
* **Probability change at reform credits.** Weight $p_1-p_0$ by $c_1$. This includes changes in employer offers, marketplace enrollment, plan tier and family coverage arrangement. Valuing changes in probability at the reform credit assigns their interaction to this term.

Count marketplace people with person weights. Count credits once for the modeled insurance unit at each alternative, retaining worker-ESI plus family-marketplace plans. A tax-filing unit determines income for statutory purposes and can differ from the insurance unit that chooses a plan. Model-coded baseline coverage and employer offer categories describe groups of households. Following named people from one coverage source to another would require additional assumptions about joint choices across scenarios.

The CBO comparison uses a separate approximation. Within units with a net increase in expected marketplace enrollment, allocate reform credit dollars in proportion to that increase's share of reform enrollment. This values additional enrollees at the unit's reform average credit. Remaining dollars include other enrollment and plan changes. CBO does not publish the microdata or transition rule needed to duplicate its entrant attribution. See the [CBO comparator and unit conversions](aca_ptc_cbo_comparator.md), [preregistered decisions](../decisions/aca_ptc_reconciliation_decisions.md), and [expectations](../preregistrations/aca_ptc_reconciliation_expectations.md).
