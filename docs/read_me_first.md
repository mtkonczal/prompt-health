# PROMPT: read me first

PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed) is an open-source R microsimulation of health insurance for the U.S. population under 65. It takes a policy change, such as more generous Marketplace subsidies or Medicaid work requirements, and predicts:
- who changes coverage;
- how Marketplace premiums reprice;
- how employers change their health-benefit offers;
- what the federal government spends or saves.

It is built only from public data and published research. It is not CBO's model, and CBO has not reviewed it. Its structure started from CBO's published description of HISIM2, its health insurance simulation model. Since then its behavioral parameters have been set from the economics literature, and it is tested against real history.

**Current version: Core v0.3.5** (tag `v0.3.5` on `main`, December 2026; Core v0.3.0 and v0.2.5 remain tagged). Locked calibrations are `choice_model/config/v035_literature.R` (`r = 0` long-run limit, converged `1e-8`) and `choice_model/config/v035_persistence.R` (dynamic 10-year Abraham employee-weighted `r_w = 0.9340`; `v03_literature.R` and `v02_literature.R` are preserved for regression fixtures). Core v0.3.5 results live in `results/scorecard_v035/RESULTS.md` and `prompt_v035_report.html`; the next development cycle (`v0.3.10`, leading to final lock `v0.4`) is briefed in `docs/v0310_handoff.md`.

## How to read this bundle

| File | What it is | Read it for |
|---|---|---|
| 00 Read me first | This page: scope, the testing rules, glossary | Orientation |
| 01 Model fundamentals | `docs/methods.md`: how the model works, mechanism by mechanism, with equations and code locations | Understanding the model |
| 02 Data foundation | How the 2026 population file is built: CPS ASEC, eligibility rules, health spending, legal status, wealth, coverage targets | Where the people and numbers come from |
| 03 Calibration and evidence | Which published estimates set the behavioral parameters, in what units, and what is still an assumption | Why the model responds as it does |
| 04 Results and misses | Current results against reality and against CBO, Urban and RAND; the miss-to-code map | What the model gets right and wrong |
| 05 Slides | A 13-page slide deck summary | A quick overview |
| 06 CBO HISIM2 reference | CBO's model as documented, with notes on where PROMPT departs | The starting point and the comparison |
| 07 How we got here | Decision logs, audits and reviews, version by version | Process history (optional) |
| 08 Code | The choice-model R code; a second file has the base-file R code | Checking a mechanism |

Read 00, 01, 03 and 04 first. 07 is process history; skip it unless you are auditing how a decision was made.

## The testing rules (the "firewall")

1. **Behavioral parameters come from published studies.** Each study's estimate is reproduced in its own sample, with its own shock, in 2026 dollars. These are inputs and match by construction. They are not tests.
2. **Validation uses evidence the parameters never saw:** real-world episodes (the 2025 to 2026 expiration of enhanced subsidies, 2018 silver loading) and forecasts frozen before 2027 data exist. A backcast rerun after a model revision is labeled "post-revision", because it was seen before the revision.
3. **CBO, Urban and RAND are comparisons, never targets.** No behavioral parameter is tuned to make PROMPT agree with an outside score. Some base-year *levels* use CBO figures; those are disclosed.
4. **Misses are reported plainly.** If PROMPT disagrees with reality or with CBO, that is recorded and traced to code, not tuned away.

## Glossary

| Term | Meaning |
|---|---|
| HIU | Health insurance unit: the people who would be covered together on one family policy, built from the survey's spouse and parent links (not from tax units): an adult, a spouse if present, and children under 19. Unmarried adults aged 19 to 25 form their own units. PROMPT's decision maker. |
| Single / family HIU | One-person unit / multi-person unit. Singles and families use different choice models. |
| ESI | Employer-sponsored insurance. |
| MKT | Marketplace (ACA exchange) coverage, bought on the exchange, where premium tax credits are available. |
| OFF | Off-exchange individual coverage: same plans, no credits. "Individual market" = MKT + OFF. |
| MCD | Medicaid and CHIP. |
| UN | Uninsured. |
| FPL | Federal poverty level. Subsidy rules are set in percent of FPL. |
| PTC | Premium tax credit, the ACA subsidy. "Enhanced" PTCs (2021 to 2025) were more generous and had no 400% FPL cliff. |
| Benchmark | The second-lowest-cost silver plan. The PTC is set so the benchmark costs a fixed share of income. |
| CSR | Cost-sharing reductions: lower deductibles on silver plans for people under 250% FPL. |
| Silver loading | Insurers adding the cost of CSRs to silver premiums, which raises the benchmark and therefore the PTC. |
| Bronze / silver / gold | Marketplace metal tiers, by actuarial value (about 60%, 70%, 80% of costs covered). |
| Expected log utility | PROMPT's utility: the expected logarithm of consumption (income minus premium minus out-of-pocket costs) across possible health-spending states. A dollar matters more to a lower-income household. |
| β, β(age, fpl) and η | The logit scale: how strongly a utility difference translates into a choice. Core v0.3 multiplies the seven-knot age curve β(age) by `(clamp(fpl_proj_base, 138, 400) / 214.2)^η`, with `η = 0.8767` (SE `0.0585`) fit jointly to Tebaldi (2025) Table 3 row 3, CommCare, and Tebaldi Online Appendix Tables S2/S3. |
| θ | Weight on unpaid medical debt when uninsured. Set to 0, a preregistered fallback. |
| μ | Nest parameter: how readily people substitute among similar options, such as metal tiers. Core v0.3 sets 0.35 on MKT and OFF from Saltzman (2019) non-inertia CA/WA mean (retired from held-out checks); family ESI and PUB remain 0.5 by assumption. |
| Nested logit / GNL | Choice models that allow closer substitution within groups of options. GNL (generalized nested logit) lets a family alternative belong partly to several nests. |
| Shifters | Alternative-specific constants calibrated so the model reproduces observed base-year coverage by income and age cell. They set levels, not responses. |
| κ (offer slopes) | How strongly employers' offer decisions respond to workers' valuation of coverage, by firm size; set from Abraham, Feldman and Graven (2014) under policy-path holder mechanics (`holders_drop`). Public-sector offers are frozen (`offer_public_freeze = TRUE`, owner confirmed 2026-12-19). |
| WTP / CV | Willingness to pay / compensating variation: the dollar value a worker places on keeping employer coverage. |
| R0, φ | Base claims-to-premium ratio and the premium factor that holds it fixed when the risk pool changes. |
| Tier 1 / 2 / 3 | Literature inputs / real-world backcasts and forecasts / outside-model comparisons. |
| Post-revision | A real-world test rerun after a model change, having been seen before the change. Not a blind test. |
| Preregistration | Writing down targets, methods and expected directions before running. |
| HISIM2 | CBO's health insurance simulation model. CBO published documentation and part of its code (the 2019 household-choice SAS release), not the full model or its parameters. |
| L | The locked Core v0.3 literature calibration (`v03_literature.R`; `v02_literature.R` preserved as v0.2.5). |
