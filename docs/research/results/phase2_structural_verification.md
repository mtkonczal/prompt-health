# PROMPT v0.2 Phase 2 structural verification

December 10, 2026. Starting point `d74bd92`. The [Phase 2 candidate](../../../choice_model/config/rebaseline_phase2.R) leaves Phase 3 responsiveness calibration open. The 2021 forecast keeps disposable income in 2026 income-equivalent dollars. The Phase 2 scope is technical verification. The historical backcasts and policy comparisons remain in their later phases.

## Employer willingness to pay

The nested-logit check for 500 simulated singles had a maximum absolute difference of $9.81 × 10⁻⁹ from scalar `uniroot()`. The generalized nested-logit check for 500 simulated families had a maximum difference of $9.94 × 10⁻⁹. Both passed the $0.000001 gate. A separate production check sampled 250 singles, 200 first family offers and 50 second family offers with a unique finite root. The largest error was $1.16 × 10⁻⁸. Two of the 1,000 sampled candidates had targets below the attainable logsum floor. The unit test also covers a negative CV starting below the consumption floor and the cash-exhaustion convention for a target below the attainable value range.

## Synthetic firms

The build covers 52,974 CPS workers and 2,407,857 nonzero coworker links. The weighted private employment shares match the averaged MEPS-IC and SUSB margins to within 0.003 percentage points. The new firms pass the registered age, earnings, marital status, and spouse-offer direction checks. About 47.8% of coworker draws fall outside the anchor's wage tercile. The stylized WTP shock's standard deviation falls to 32.1% of the worker-level standard deviation. About 1.0% of exposed small-firm anchors retain a firm-average shock of at least $500. The first tail check omitted the anchor and failed. Applying the production firm average corrected the diagnostic without changing any coworker draws.

The Series I offer-rate margins cross enterprise size with industry and low-wage composition separately. Joint rates combine log-odds contrasts. Published standard errors shrink the contrasts and suppressed or unreliable estimates pool to the national size margin. The 2025 Form MEPS-15 cutoff is less than $18 per hour. These published qualitative comparisons cannot reproduce the confidential IRS microdata distributions. [Registration](../preregistrations/phase2_firms_expectations.md) · [CBO Working Paper 2021-15](https://www.cbo.gov/publication/57431) · [MEPS-15](https://www2.census.gov/programs-surveys/meps/technical-documentation/questionnaires/meps15_042325.pdf#page=5)

## Rating areas

The seeded draw assigned 40,476 HIUs to one of 349 areas in 30 HealthCare.gov states. PY2026 county plan selections weight the draw. Alaska uses Census ZCTA land overlap to allocate county selections to its ZIP3 areas. The model carries the local second-lowest silver benchmark, lowest silver premium, bronze and gold ratios, and issuer count. D78 defers full SBM rates.

## Medicaid shifter bound

The first check of unbounded extrapolation to FPL of 400% or more failed. The maximum zero-spending cash equivalents were $22,351 for singles and $118,698 for families. Those maxima extrapolated a pooled cell to high-income HIUs. The revised support rule keeps high-income statutory Medicaid cells separate and uses the memo's effective sample threshold of 100. Below available high-income support the statutory taste is neutral. The revised gate passed. No high-income cell met the support threshold in the 2026 civilian base. The maximum positive clean shifter at 400% FPL or higher was $0 for both singles and families under the neutral-prior convention. The same script verified that the rules-eligible and reporter Medicaid counts sum to total Medicaid for each alternative.

## Projection and contribution checks

The full 2027–2036 statutory-drift projection and CSV audit both exited zero. Both the statutory baseline and two-way employer-response scenario ran every year. All coverage and premium tax credit totals were finite, both offer transition directions occurred, and the maximum difference in total modeled and held population was 2.33 × 10⁻⁶ people. The complete under-65 population comparison treats dual ESI and Medicaid enrollment as ESI. The active wealth cap and size-bin contributions required full annual moment rebuilds.

The first ten-year run finished computing, then failed the CSV audit because the employer-response mode overwrote the projection mode. That would also bypass alignment in later years of an aligned run. A separate offer-response variable fixed the driver. All 540 numeric values match between the two drift runs. The passing output is `choice_model/output/projection_drift_phase2-final-20261209-225513.csv`, SHA-256 `d1f089d9ef44db99ec8956a0b8fad1940aa2bd4b0f046a20521a4f1d8c904f3b`.

All 38 routine checks exited zero under `en_US.UTF-8`. The contribution check verified premium-index scaling, the alignment check confirmed that unsupported statutory Medicaid cells stay neutral, and the scaling check verified that the fast-path guard allows exact moment reuse under log utility when its other conditions hold. The 2025 trim test verified that the switch subtracts 2.3M from the 100–138% FPL proxy band and lowers the modeled effectuated enrollment target by 2.3M. The full runner exit and its per-step ledger are in `choice_model/output/phase2-gates-20261209/routine_20261209-225513.rc` and `choice_model/output/phase2-gates-20261209/routine-20261209-225513/gate_logs/rc.txt`.

## 2025 backcast base

The final [2025 build](../../../base_file/build_2025_v6.R) passed with 142,125 records representing 276,201,420 people under 65. It uses 2024 annual income and tax rules with 2025 coverage at interview, eligibility rules, and CMS OEP and effectuation controls. It preserves reported Medicaid coverage because the 2025 controls lack the cross-category age breakdown used by the Medicaid adjustment. Spending is imputed in 2026 dollars. All under-65 records have 16 health states, with probability sums accurate to 4.44 × 10⁻¹⁶. Person IDs are unique and every record has an HIU. The fallback for three linked minors in a single household assigns them to the oldest adult's HIU.

In the first finished build the inherited legal-status rake classified 158 self-reported naturalized citizens as undocumented. The corrected build preserves their reported citizenship and reruns 2024 taxes and 2025 eligibility for the 119 affected households. The final audit confirmed every self-reported citizen was coded as lawful and as a citizen in PolicyEngine. The final file SHA-256 is `5e5933ff78b8c6a04eae52031d1a0e69d5bff9194a53a8894b2887d85cd557e7`.

The default trim is zero. The seed-based lawful-nongroup adjustment maps 21.624M under-65 people to Marketplace coverage against the 21.710M CMS level target. Total nongroup coverage is preserved at 23.209M. The mapped expansion-state share is 63.7% against the CMS share of 47.2%. The relabeling changes the classification of lawful off-Marketplace reporters while preserving other coverage and survey weights. These controls measure the base mapping. They are inputs to the later expiration backcast, which remains open. [D79 staging](../../../rebaselining/source-checks.md#decision-7-implementation)

The build and audit each exited zero. Logs are under `choice_model/output/phase2-gates-20261209/`.
