# Comparing four health insurance models

**Research plan for 0.5.** What does each model assume, what evidence supports that assumption, and how much does it matter for PROMPT's estimates? Use the [historical scorecard](v05_validation_protocol.md) to assess the evidence. Agreement between models does not establish accuracy.

## B. Methods by economic decision

Build one machine-readable source matrix. Each row covers a specific claim about a model and vintage. Record the decision, model, version or policy application, assumption or equation, source title, publication date, stable URL, page/table or code location, evidence category, uncertainty and implications for scores. Record conflicts between vintages. Cross-reference the historical test or experiment that bears on each claim.

Classify each claim as verified in released code, documented by the institution, inferred by us, or unknown. For inferences show the reasoning and competing interpretations. For unknowns record what was searched. Never extend an old code fragment or one policy application to a current production model without evidence.

| Decision | Questions to answer for PROMPT, CBO HISIM2, Urban HIPSM and RAND COMPARE |
|---|---|
| Population and baseline | Which surveys, tax units, insurance units, weights, coverage controls and projections? What is imposed by construction? |
| Eligibility and household demand | How do taxes, employer affordability, subsidies, income, health risk and family decisions affect take-up? |
| Plans and insurers | What products and networks exist? How do cost sharing, adverse selection, geography, benchmark pricing and competition affect premiums? |
| Employers | Can firms change offers, contributions, wages or benefits? Can dependents and workers respond separately? |
| Federal budget | How are credits, Medicaid, payroll and income tax effects, outlays, revenue and fiscal timing counted? |
| Adjustment over time | What changes immediately? How are renewals, temporary policy, employer adjustment and long-run trends represented? |
| Evidence | Which responses are estimated, calibrated, borrowed or assumed? Which out-of-sample or historical checks are published? |

### Source inventory to verify and update

- **PROMPT.** Trace the [methods](../methods.md) to the 0.4.4 code, settings and [published outputs](../../results/v044/).
- **CBO.** Start with the [HISIM2 reconstruction](../../hisim2_spec/README.md), 2019 and 2020 SAS releases, 2019 and 2021 decks, 2023 methods appendix and cost estimates. Separate published specifications from our reconstruction.
- **Urban.** Start with HIPSM's 2020 baseline, 2022 update for 2023 and subsequent enhanced-credit, public option and buy-in studies.
- **RAND.** The 2009 and 2013 COMPARE descriptions are historical. Check newer technical appendices, the ASPE sunset study and public option analyses for changes.

Use the local `references/` inventory, including `other_model_estimates.md` and `score_matching_inventory.md`, as leads. It is outside version control. Search for newer primary sources before closing gaps. Published claims need citations readers can follow without that folder. Record the search date. Do not redistribute restricted documents.

### Teaching materials

Produce a 6–8 page brief and a short slide deck organized by decision. Follow one illustrative self-employed 58-year-old at 450% of poverty through eligibility, a benchmark quote, net price, enrollment, risk-pool feedback and federal cost. Specify location, income year, household and offer assumptions. Add a sidebar showing how an employer offer would change the affordability test, eligibility for credits and the tax treatment of compensation. Label illustrative calculations and stop where published methods run out. Show one consequential difference per decision where evidence permits. Use the same claim IDs and definitions in the matrix and both outputs.

In 0.5.x expand this into a 30–50 page technical companion with equations, worked calculations, source comparisons and replication notes.

## C. Enhanced credits

Lead with PROMPT's preferred estimate for permanent extension versus expiration and its current citation status. Use the [0.4.4 reference](../results_and_known_problems.md), full employer response for the long-run comparison and a separate gradual path. Include a fixed-offer sensitivity to isolate employer adjustment and vary premium growth separately on the projection path. Show what changes when both assumptions move. Distinguish the one-year equilibrium from first-year implementation. Report uncertainty as labeled assumption scenarios. State that PROMPT's estimate is independent of CBO's score and disclose any CBO-derived baseline inputs. Show the [three-run comparison](v05_validation_protocol.md#from-the-historical-test-to-the-score) next to the estimate, and say that the employer response has no historical test in this release.

1. **Match the experiments.** Record baseline law and vintage, policy duration, year, age and coverage universe, employer response, prices, funding and other reforms. Align signs to extension minus expiration. Separate subsidized Marketplace, all Marketplace and all individual coverage. Distinguish net changes from individual transitions.
2. **Compare like outcomes.** Start with CBO for coverage and federal cost, Urban for coverage and any documented premium response, RAND for methods and relevant historical experiments. Update the search before declaring a cell unavailable. Keep incompatible estimates alongside a description of the mismatch. Never fill gaps with zero.
3. **Explain coverage.** Show both [coverage conventions](../../choice_model/R/16_scenario.R). With `esi_priority`, children with employer coverage and Medicaid count once under employer coverage. With `any_source`, subtract `DUAL_ESI_MCD` once from the sum of sources and uninsured to recover unique people in the modeled groups. Verify totals and changes, including people held fixed. Match each published estimate to its own counting rule before comparing. Examine below 250%, 250–400% and above 400% of poverty where supported. Document income definitions, boundaries, unknowns and denominators. Compare shares only for matching populations. Use the conditional premium run from A to probe the role of prices.
4. **Explain federal cost.** Start from the [earlier reconciliation](../cbo_and_our_number.html). Separate existing recipients, new eligibility, enrollment response, premium feedback, Medicaid and employer tax offsets where identifiable. Reconcile outlays and revenue to net federal cost. Show 2026 dollars separately from nominal FY2027–35 totals over nine fiscal years. Do not infer an unpublished CBO budget line from a residual.
5. **Account for the gap.** Show the original published difference, signed contributions from supported changes and an explicit unexplained residual in identical units. State the order, check sensitivity to reversing it where changes interact, and avoid double counting. Label reconstructed inputs and PROMPT simulations. These exercises show what changes inside PROMPT. They cannot establish how another institution would rescore a bill.

Close with the assumptions most consequential for PROMPT's own number, evidence for and against them, and the research decisions they motivate for 0.6.
