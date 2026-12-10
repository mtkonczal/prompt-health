# Exploratory Phase 3 measurement under the original memo

The December 10 Option A directive supersedes this exploratory specification. The interrupted run evaluated 14 distinct household candidates, produced no locked configuration and did not score any held-out episode. See the [Option A source checks](phase3_tier1_source_checks.md).

Tier 1 uses the 2026 civilian ASEC v6 Phase 2 base and current-law 2026 coverage rules. The input includes the Phase 2 rating areas, SCF cash caps and synthetic firms. The household objective reads the bands in the Phase 3 memo and the simulated responses to those perturbations. Each evaluation recalibrates enrollment shifters before perturbing choices, then holds those shifters fixed across perturbations. The objective also includes the memo's pool target, `R0 = 1.035`, in the units of the existing premium loop.

- The Marketplace, silver and worker premium shocks change after-credit or employee-paid amounts while holding gross sticker prices, credits, plan designs and employer offers fixed. A 10% shock yields the fractional change in expected enrollment divided by 0.10. The $40 monthly shock adds $480 annually per policy. The corresponding moment uses Marketplace member enrollment among adults below 200% FPL.
- Market moments count survey-weighted members, including mixed ESI/Marketplace choices. Income groups use annual HIU-based credit FPL for modeled families. Age groups use each member's age. Worker ESI counts workers who take their own offer.
- The child shock raises the applicable state Medicaid or CHIP income ceiling by 100 FPL points for citizens aged 0–18 outside existing eligibility. The calculation uses the PolicyEngine Medicaid-household income ratio and published model thresholds. The diagnostic counts the decline in private coverage per additional Medicaid/CHIP enrollee in that exposed population, including children with dual coverage in the Medicaid numerator.
- Employer cost increases by 10% of the employer contribution for single coverage, with the employee contribution fixed. Changes enter the synthetic firm offer index as a reduction in net WTP. The fit weights workers with the CPS person weights. It fits the four size coefficients separately because those shocks leave the household moments unchanged.
- The household search uses bounded derivative-free SBPLX. The objective sums mean squared midpoint deviations within each block, scaled by the bands' half-widths. The two point targets have loss scales of 0.10 for the $40 response and 0.025 for the pool ratio. These scales specify the loss and leave the point-target gate tolerances open.

## Relationship to the published estimands

Saltzman's Table 5 bands refer to base premiums and Equation 11 uses a plan's base price. The memo asks for a percentage shock to household premiums after credits. A free bronze premium stays zero in the latter exercise. The Tier 1 output from that exercise can be compared with the memo's bands as a diagnostic. A source-matched gate requires an owner ruling on the perturbation and corresponding target.

The silver shock reprices the entire model Silver alternative. Abraham et al. estimate individual plan demand within tiers, where buyers can also substitute among Silver issuers. Massachusetts Commonwealth Care's low-income premium discontinuity is also a different exposure from a national $40-per-policy increase among adults below 200% FPL. These comparisons transport published magnitudes across estimands and populations. The employer bands include institutional calibration figures alongside peer-reviewed research.

The diagnostic stops after the stated optimizer budget or convergence, with all moments and misses reported. A failed band remains visible in the scorecard. Only the literature and specified perturbations enter Tier 1.

- [Phase 3 memo](../../../rebaselining/prompt-rebaseline-03-calibration-and-backcasts.md)
- [Saltzman, Table 5 and equations 3 and 11](https://faculty.wharton.upenn.edu/wp-content/uploads/2017/02/ACA-Demand-Paper.pdf)
- [Abraham et al., gross and net plan-price estimates](https://www.nber.org/papers/w23597)
- [Finkelstein, Hendren and Shepard, Massachusetts evidence](https://economics.mit.edu/sites/default/files/2023-07/aer.20171455.pdf)
