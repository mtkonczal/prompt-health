# Calibration and evidence (PROMPT Core v0.3 / Core v0.3.5)

This document covers how PROMPT's behavioral parameters are set, the published evidence behind each, the units each estimate is stated in, and what is still an assumption. Core v0.3.5 keeps every Core v0.3 household Tier 1 parameter and private-sector AFG `kappa` locked untouched, while adding sourced Abraham, Royalty & Drake (2016) employer offer persistence (`r_w = 0.933988`, `choice_model/config/v035_persistence.R`), E1 nonworker offer freeze, E2 unmatched private donor imputation, E3 room-based 2026 OASDI cap proration, and `mbi_stable_sum = TRUE` (`choice_model/config/v035_literature.R`). Core v0.3.5 results and audit records live in `results/evidence/scorecard_v035/RESULTS.md`, `docs/evidence/prereg_v035.md`, `docs/v035_decisions.md`, `docs/v035_referee_log.md`, and `prompt_v035_report.html`. Prior Core v0.3 records remain in `results/evidence/scorecard_v03/RESULTS.md`, `docs/evidence/prereg_v03.md`, `docs/v03_decisions.md`, and `docs/v03_referee_log.md`.

## The principle

A behavioral parameter is set from a published estimate. That estimate is reproduced in the study's own terms:
- **the same population:** the study's sample, income range and household type;
- **the same shock:** the study's price change, converted from the study's dollars to 2026 dollars with CPI-U;
- **the same outcome:** the study's definition, such as percent change in enrollment.

The model then matches the estimate. Because it is matched, the estimate is an input, not a test. Tests come from evidence the parameters never saw (Tier 2) and from comparisons with other models that are never fit (Tier 3).

Two v0.2.5 corrections came from applying this principle strictly:
- **Real dollars.** Earlier versions applied Tebaldi's 2014–2017 shock and CommCare's 2011 shock in nominal 2026 dollars. That understated both shocks by about a third and roughly doubled the fitted logit scale.
- **Matching structure.** Tebaldi estimates a separate price coefficient for each of seven age bins. A model with one scalar β cannot reproduce that, so β now varies with age. The literature target is no longer weakened to fit an inherited structure.

## Tier 1 inputs (matched by construction)

| Study | Estimand | PROMPT's version of it | Target | PROMPT Core v0.3 | Sets |
|---|---|---|---|---|---|
| **Tebaldi (2025)**, *Review of Economic Studies* 92: 586-620, Table 3 row 3 | % change in Marketplace enrollment when all premiums rise $120/yr, holding insurers fixed; subsidized adults 26-64 without dependents, Covered California 2014-2017 | Same shock on Marketplace members aged 26-64 who get a credit at the benchmark, with income 138-400% FPL, in units with no dependent; $165.56/yr (2026 CPI-U) per covered member | By age bin 26-31 ... 62-64: -7.43, -6.82, -6.55, -5.69, -4.86, -3.83, -3.14 (SEs 0.08-0.22) | All seven within 0.0033 pp | β(age): seven knots at the bin midpoints |
| **Tebaldi (2025)**, Online Appendix Tables S2/S3 | Log-log income slope of the premium coefficient across 28 age-by-year cells, 2014-2017 (support 138-400% FPL, mean 214.2%) | Exact age-demeaned WLS projection of Tebaldi's published coefficients onto `ln(fpl_proj_base)` on PROMPT's frozen baseline Tebaldi universe | -0.05803 (between-year SE 0.05834) | -0.05814 (z = -0.002) | η = 0.8767 (SE 0.0585, 95% CI [0.762, 0.991]) |
| **Finkelstein, Hendren and Shepard (2019)**, *AER*, Fig. 7A (Massachusetts CommCare) | Enrollment falls from 94% to 70% when the cheapest plan goes from $0 to $39/month at the 150% FPL cutoff (2011); relative -25.53%, SE about 7.45 pp | Same charge on eligible adults below 200% FPL, $688/yr (2026 CPI-U from 2011) | -25.53% | -24.93% (z = +0.08) | Joint fit with Tebaldi, weighted by its SE |
| **Abraham, Feldman and Graven (2014)**, Census CES-WP-14-01, Table 3 | Elasticity of an establishment's probability of offering coverage with respect to a 10% tax-price increase, by firm size | Same shock evaluated on offer holders (`holders_drop`, clipped `d`, `g = 0`, matching policy-path mechanics); firm sizes crosswalked with 2022 SUSB employment shares | -0.813 (<50), -0.262 (50-499), -0.123 (500+) | Exact (max rel error 2.2e-7) | Employer offer slopes κ by firm size |

**How the fit works.** The seven β knots and η are fit jointly to nine moments (seven Tebaldi age bins, CommCare, and the Tebaldi S2/S3 income slope) by diagonal-weight minimum distance (`choice_model/validation_v2/20_v03_fit.R`, `tier1_v03.R`). The 9x8 Jacobian condition number is `3.48`, and max `|corr(eta, knot)| = 0.450`. With 9 moments and 8 parameters (1 df, `J = 0.0091`), the fit has almost no over-identification power and is not a validation test. The AFG offer slopes κ are then solved under `holders_drop`. Cross-checks: `holders_plus_unmatched` stays within 2% of `holders_drop`, while `all_workers_fixed` shifts small-firm κ by +33% (material sensitivity, disclosed).

**Search-asymmetry disclosure.** Every v0.3 defect fix moved enhanced-credit scores closer to CBO, and those defects were diagnosed after v0.2.5's CBO miss was already known. Preregistered defect criteria (`docs/evidence/prereg_v03.md`) and expected directions reduce but do not eliminate search asymmetry.

**Locked values** (`choice_model/config/v03_literature.R`, SHA-256 `8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8`):
- **β(age, fpl):** knots 42.85, 43.13, 42.51, 37.56, 38.04, 31.74 and 32.23 at ages 28.5, 34.5, 40.5, 46.5, 52.5, 58.5 and 63 (piecewise-linear between knots, flat outside; conditional diagonal-weight log-knot SEs 0.055 to 0.099). Multiplied by `(clamp(fpl_proj_base, 138, 400) / 214.2)^0.8767`, indexed to fixed baseline `fpl_proj_base`. A family uses the mean β(age) over modeled members aged 19 and over, times its HIU income multiplier.
- **Nest parameter μ:** 0.35 on MKT and OFF (Saltzman 2019 non-inertia mean 0.349 across CA/WA Table 12; transferred to a 3-tier aggregate metal nest, OFF, and families; Saltzman is retired from held-out checks). Family ESI and PUB remain 0.5 by assumption.
- **Offer slopes κ:** 3.19, 6.23 and 3.57 ×10⁻⁴ for firms under 100, 100-999 and 1,000+ (`holders_drop`). Public-sector offers are frozen (`offer_public_freeze = TRUE`, owner confirmed 2026-12-19); Rung 3b (`FALSE`) is shown alongside Core v0.3 on the four major offer-responsive policies.
- **Temporary-offer multiplier:** 0.411, 0.371, 0.338 and 0.309 by firm size. It is 1 − exp(−(r + δ)T), with r = 0.122, δ the Census BDS firm death rate and T = 3.
- **Uninsured unpaid-debt weight θ = 0.** This is a preregistered fallback: the literature moments cannot pin θ.
- **Sourced non-behavioral constants and solver settings:** MEPS-HC 2023-24 pooled full-year Medicaid-only `<65` `mcd_oop_share = 0.0291`; KFF EHBS 2026 `esi_plan = (D = $1,733, c1 = 0.20, M = $4,573)`; `esi_prem_growth_2026 = 1.050`; `esi_contrib_growth_2026 = (single 1.1611, family 1.0907)`; W12 cell cuts `shifter_age_cuts_groups = c("MKT", "ESI")`; `mbi_av_basis = "covered"`; `po_solver = "anderson"`.

## Held-out literature checks (never fit)

| Check | Source | Target | PROMPT Core v0.3 | Read |
|---|---|---|---|---|
| Silver enrollment response to a 1% Silver premium increase, by age | Tebaldi (2025) Table 3 row 4 | -2.48 to -1.49% | -1.46 to -0.49% | Honest miss: weakened vs. v0.2.5 (-1.58 to -0.61%). Rung decomposition (`tebaldi_row4_decomp_r0_r2_r3.csv`) shows `mu = 0.50 -> 0.35` moved row 4 by only -0.02 to +0.02 pp; `eta = 0.8767` drove ~88-90% of the weakening. Needs multi-insurer or multi-plan Silver differentiation. |
| Worker ESI take-up elasticity, offers fixed | Cutler (2002) and related studies | -0.10 to -0.03 | -0.0865 | Pass (was -0.065 in v0.2.5) |
| Child Medicaid/CHIP crowd-out | Gruber and Simon (2008); Dubay and Kenney (2009) | 0.25 to 0.55 | 0.528 | Pass (was 0.55 in v0.2.5) |

Saltzman (2019) is retired from held-out checks because `mu = 0.35` is sourced from it. In Core v0.3.5, the fixed `21_v03_heldout.R:60` pure Silver shock shifts Tebaldi Table 3 row 4 slightly to `-1.36% to -0.49%` (`results/evidence/validation_v2/v035/heldout/tebaldi_row4_silver.csv`), and both deferred W19 checks ran: CMS 2025->2026 OEP by age shows a uniform `-16.8` to `-22.4 pp` overshoot across all six age bands (confirming first-year auto-renewal inertia), and D34 ACS `50-64` share `>=400%` passes stock (`36.1%` vs. `35.3%`) while missing delta (`59.1%` vs. `41.3%`).

## Sensitivities (reported, never selected)

`results/evidence/validation_v2/v03_fit/sensitivities.csv` reports 11 preregistered rows (9 converged household refits plus 2 `fixed_hh` checks: `wtp_equal`, `public_unfrozen`). Across `fpl_hi = 600`, `mu` in `{0.31, 0.405, 0.50}`, `budget_frac` in `{0.20, 0.50}`, `wtp_equal`, `log_cons_floor` in `{$500, $2,000}`, and the `eta` conditional 95% CI `[0.762, 0.991]`, permanent ePTC insured gains stay in `+3.09M` to `+3.16M` (net cost `$42.9B` to `$44.4B`). Two headline sensitivities move results meaningfully:
- `budget_frac = Inf` (removing the 30% HISIM2 budget screen; largest behavioral sensitivity): permanent ePTC shifts to `+2.77M` insured, `-3.93M` ESI, `-4.76%` silver, `$37.7B`, and age knots shift 5-11%.
- `offer_public_freeze = FALSE` (Rung 3b): permanent ePTC shifts to `+2.91M` insured, `-4.85M` ESI, `2.97M` lost offers, `$44.1B`.
- KFF ESI plan design AV check (`esi_plan_design_check.csv`): primary unconditional `D = $1,733` implies `0.814` combined AV; conditional `D = $1,955` implies `0.807` and moves `eptc_perm` by `+0.001M` insured and `+$0.08B`.

Prior v0.2.5 shape sensitivities (step-function bins, monotone β(age), quadratic, oldest-adult rule, CommCare CPI basis) remain in `results/validation_v2/v025_fit/sensitivities/`.

## What is not set from the literature (disclosed)

**HISIM2 structure kept as an assumption.**
- Expected log consumption utility (partially offset within 138-400% FPL by `eta = 0.8767`, still clamped at 400%).
- The worker WTP weight (1/3 + wage percentile/3).
- The 30% budget constraint (largest behavioral sensitivity in Core v0.3).
- Family nest parameter `mu = 0.5` on ESI and PUB (and the structural transfer of Saltzman's `0.35` to MKT/OFF's 3-tier aggregate metal nest).
- The sqrt family equivalence scale and CBO's income bands for shifter cells.

**Employer-offer disclosures.**
- 5.55M unmatched offer holders with `PEIO1COW 0/6-8` still drop at private `kappa` and account for 22.2% (`0.502M`) of lost offers on permanent ePTC, including ~2.7M retired/NILF (`PEMLR 5/7`) losing `0.21M` offers at `mean d = 0.090` (4x matched private; flagged for v0.3.5).
- Cell-level `P0` miscalibration: expected `sum(w * P0)` is 98.15M vs. observed 84.53M private offer workers (77.47M matched). Out-of-sample drops scale with `1 - P0` and gains with `1/(1 - P0)`.

**CBO-derived level inputs.** These set levels, not responses.
- The base-year coverage mix, and person weights adjusted to CBO's civilian non-institutional population (stage 1 only; Social Security area ratios enter only as projection growth).
- The Marketplace level and the Medicaid target.
- Medicaid cost and FMAP shares (CBO 62539).
- Buy-in administrative loads (CBO WP 2020-08).
- Synthetic-firm sorting constants (CBO WP 2021-15).
- P.L. 119-21 churn and procedural inputs (CBO 61837).
- CBO macro and demographic projections.

**Hand-set constants.** The $1,000 consumption floor, shifter shrinkage and cell minimums, the family deductible multiplier (2), the buy-in λ, public-option loads, and `θ = 0` as a fallback. (Medicaid OOP share, ESI plan design, 2026 ESI growth, and MKT/OFF `μ` were replaced by sourced values in Core v0.3.)

**Removed in v0.2.1–v0.2.5 because they were CBO fits:**
- the temporary-offer multiplier 0.4;
- θ = 0.025;
- the transition-layer λ, fit to CBO's S. 3385 path;
- the Calibration A search that fit β to a held-out backcast.

## Sources on file

- Tebaldi (2025) and its online appendix: `references/external/tebaldi_2025_restud/`. PDFs are gitignored; provenance is in `download_info.txt`.
- Finkelstein, Hendren and Shepard (2019): `references/external/2019_Finkelstein_Hendren_Shepard_AER_subsidizing_insurance_Massachusetts.pdf`.
- Saltzman (2019) working paper (June 2018): `references/external/saltzman_2019_jhe/` (`Saltzman_2018_WP_ACA_Demand.pdf` and `download_info.txt`).
- KFF EHBS 2026 Annual Survey: `references/external/kff_ehbs_2026/` (`KFF_EHBS_2026_Annual_Survey.pdf`, 88 MB, and `download_info.txt`).
- MEPS-HC 2023-24 Medicaid OOP share script: `choice_model/data_build/meps_medicaid_oop_share.R`.
- Abraham, Feldman and Graven (2014): Census working paper CES-WP-14-01 (cited; see `references/MANIFEST.md`).
- Target specification for Core v0.3: `choice_model/validation_v2/tier1_v03.R` (`tier1_v025.R` preserved).
