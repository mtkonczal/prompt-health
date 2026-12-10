# Phase 3 historical inputs

This input audit predates the scope ruling in D80. The active scope is an expiration backcast with §71302 omitted, a vintage-flagged silver-loading test on staged statutory law, and a conditional unwinding diagnostic. ARPA is deferred. The older vintage downloads below are retained for future work.

| Episode | Inputs available | Remaining inputs |
| --- | --- | --- |
| 2025–2026 enhanced-credit expiration | 2025 ASEC v6, 2025 CMS OEP counts, model-specific wealth for 77,664 HIUs, and PY2025 CMS state tier prices and plan designs. The staged 2025 tax simulation produces 652 person records belonging to a tax family that satisfied the former below-poverty immigration exception and passed the tax-family and filing tests. | Register the event specification and denominators after freezing Tier 1. The exploratory implementation of §71302 was withdrawn from Phase 3 under D80. |
| 2017–2018 silver loading | Census's 2017 ASEC Research File is staged and includes point-in-time Marketplace coverage. It has the older `PEOFFER` and `PECOULD` measures for employed non-policyholders. The current solver separates standard claims from the CSR load. Drake et al. provide the external estimates. | Build the 2017 person and policy inputs using the documented offer universe, 2017 benchmark and tier prices, and the treated markets used in the comparison. Represent direct CSR funding as government reimbursement for claims above standard Silver. The uniform premium loop includes CSR claims in the premium base. |
| 2020–2022 ARPA | The 2020 ASEC Census extract is staged and contains all person columns required by the current reader. CMS publishes 2020, 2021 and 2022 OEP controls. | Stage a pre-ARPA model base and price menus. Fix the pre-ARPA observation year, the plan-year premium units and the pre-2023 family-affordability rules in advance. |
| 2023–2024 unwinding | The 2023 and 2024 ASEC raw extracts are present. KFF publishes adult survey destinations. | Stage a base with continuous coverage and define a disenrollment population, including procedural exits and subsequent returns. Restrict the external comparison to adults off Medicaid at the survey date. A statutory expansion repeal would select a different population. |

The 2025 wealth staging uses matched ASEC household keys. The prior §71302 feasibility check used the corrected PolicyEngine input. Expected household income at application is unobserved. KFF individual-market enrollment includes both Marketplace and off-exchange enrollment. CMS OEP totals count plan selections.

The raw Census releases retain their published weights. The 2020 download includes a separate replicate file. The 2017 research extract uses the revised coverage questionnaire and the research weights. Use the source vintages below.

The 2017, 2020 and 2023 CMS Plan Attributes and Rate archives are staged. The model's tax-unit builder currently begins with tax year 2018. The 2017 ASEC requires a pre-TCJA tax-unit build for 2016 incomes. The older bases also need vintage immigration controls and CPS entry-code harmonization before eligibility can be compared across years.

| File | SHA-256 |
| --- | --- |
| 2017 Research File `hhpub17.csv` | `9fb226b132a3690e75b66f43da5ff5a7670bbc1a8db297386b6bc0b6f185ceb3` |
| 2017 Research File `pppub17.csv` | `c02e7669b673fbb088416052e767a36cb5e5df7f38c393c486521b6bde0b26d7` |
| 2020 ASEC `asecpub20csv.zip` | `f79430c5664745a2ae1c0f7fef615d93fa6b1933d0fe1dabb932ec52c73be591` |

- [CMS 2025 open enrollment files](https://www.cms.gov/data-research/statistics-trends-reports/marketplace-products/2025-marketplace-open-enrollment-period-public-use-files)
- [CMS guidance on Section 71302](https://www.cms.gov/files/document/wftca-section-71302-faq-final.pdf)
- [KFF mid-2026 individual market enrollment](https://www.kff.org/affordable-care-act/individual-market-enrollment-continues-to-fall-through-mid-2026/)
- [Drake et al. on silver loading](https://www.nber.org/papers/w35955)
- [CMS 2021 open enrollment report](https://edit.cms.gov/files/document/health-insurance-exchanges-2021-open-enrollment-report-final.pdf)
- [CMS 2022 open enrollment files](https://www.cms.gov/data-research/statistics-trends-reports/marketplace-products/2022-marketplace-open-enrollment-period-public-use-files)
- [KFF Medicaid unwinding survey](https://www.kff.org/medicaid/kff-survey-of-medicaid-unwinding/)
- [Census 2017 ASEC Research File](https://www2.census.gov/programs-surveys/demo/datasets/income-poverty/time-series/data-extracts/2017/cps-asec-research-file/)
- [Census 2020 ASEC release](https://www.census.gov/data/datasets/2020/demo/cps/cps-asec-2020.html)
