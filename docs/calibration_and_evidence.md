# Calibration and evidence (PROMPT v0.2.5)

This document covers how PROMPT's behavioral parameters are set, the published evidence behind each, the units each estimate is stated in, and what is still an assumption. The model mechanics are in `docs/methods.md`. Results are in `results/scorecard_v025/RESULTS.md`. The decision record is `docs/prereg_v025_age_beta.md` and `docs/v025_decisions.md`.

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

| Study | Estimand | PROMPT's version of it | Target | PROMPT v0.2.5 | Sets |
|---|---|---|---|---|---|
| **Tebaldi (2025)**, *Review of Economic Studies* 92: 586–620, Table 3 row 3 | % change in Marketplace enrollment when all premiums rise $120/yr, holding insurers fixed; subsidized adults 26–64 without dependents, Covered California 2014–2017 | Same shock on Marketplace members aged 26–64 who get a credit at the benchmark, with income 138–400% FPL, in units with no dependent; $165.56/yr (2026 CPI-U) per covered member | By age bin 26–31 … 62–64: −7.43, −6.82, −6.55, −5.69, −4.86, −3.83, −3.14 (SEs 0.08–0.22) | All seven within 0.004 pp | β(age): seven knots at the bin midpoints |
| **Finkelstein, Hendren and Shepard (2019)**, *AER*, Fig. 7A (Massachusetts CommCare) | Enrollment falls from 94% to 70% when the cheapest plan goes from $0 to $39/month at the 150% FPL cutoff (2011); relative −25.5%, SE about 7.45 pp | Same charge on eligible adults below 200% FPL, $688/yr (2026 CPI-U from 2011) | −25.5% | −27.8% (z −0.31) | Joint fit with Tebaldi, weighted by its SE |
| **Abraham, Feldman and Graven (2014)**, Census CES-WP-14-01, Table 3 | Elasticity of an establishment's probability of offering coverage with respect to a 10% tax-price increase, by firm size | Same shock through synthetic firms; firm sizes crosswalked to the study's bins with 2022 SUSB employment shares | −0.813 (<50), −0.262 (50–499), −0.123 (500+) | Exact | Employer offer slopes κ by firm size |

**How the fit works.** The seven β knots and the CommCare moment are fit jointly by minimum distance, with each moment weighted by its standard error (`choice_model/validation_v2/17_v025_fit.R`). With seven knots for seven Tebaldi bins (plus CommCare), Tebaldi is matched to within 0.004 pp. CommCare, with a wide SE, records any tension between the two studies; there is little once both are in real dollars. The offer slopes are then solved to hit the AFG targets.

**Locked values** (`choice_model/config/v02_literature.R`):
- **β(age):** 35.49, 35.09, 36.31, 28.96, 31.69, 25.69 and 25.87 at ages 28.5, 34.5, 40.5, 46.5, 52.5, 58.5 and 63. It is piecewise-linear between knots and flat outside them. A family uses the mean over its members aged 19 and over.
- **Offer slopes κ:** 7.94, 6.24 and 4.83 ×10⁻⁴ for firms under 100, 100–999 and 1,000+.
- **Temporary-offer multiplier:** 0.411, 0.371, 0.338 and 0.309 by firm size. It is 1 − exp(−(r + δ)T), with r = 0.122, δ the Census BDS firm death rate and T = 3. It is used for temporary policies, where firms weigh a benefit that will expire.
- **Uninsured unpaid-debt weight θ = 0.** This is a preregistered fallback: the literature moments cannot pin θ.

## Held-out literature checks (never fit)

| Check | Source | Target | PROMPT v0.2.5 | Read |
|---|---|---|---|---|
| Silver enrollment response to a 1% Silver premium increase, by age | Tebaldi (2025) Table 3 row 4 | −2.48 to −1.49% | −1.58 to −0.61% | Miss: 0.4 to 0.75 of Tebaldi across age bins. Within-Marketplace substitution is too weak, which points at μ. |
| Worker ESI take-up elasticity, offers fixed | Cutler (2002) and related studies | −0.10 to −0.03 | −0.065 | In band |
| Child Medicaid/CHIP crowd-out | Gruber and Simon (2008); Dubay and Kenney (2009) | 0.25 to 0.55 | 0.55 | At the upper edge |

Not yet run: Saltzman (2019) elasticities by age (his published table and subsidy design need verifying first), the CMS 2025→2026 change by age band, and the ACS age share above 400% FPL.

## Sensitivities (reported, never selected)

Tebaldi's literal step-function bins, a monotone β(age), a three-parameter quadratic, the oldest-adult family rule, and an alternative CPI basis for CommCare. All forms show the same profile: β is roughly flat to about age 40, falls through the 40s and 50s, and is about 26 at 56–64. Details: `results/scorecard_v025/RESULTS.md`, Sensitivities.

## What is not set from the literature (disclosed)

**HISIM2 structure kept as an assumption.** These are v0.3 targets.
- Expected log consumption utility. Its 1/consumption term makes price sensitivity fall steeply with income. Tebaldi's online appendix (Tables S2/S3) reports a price coefficient whose income slope is small and changes sign, which suggests log utility is too steep.
- The worker WTP weight (1/3 + wage percentile/3).
- The 30% budget constraint.
- The nest parameter μ = 0.5.
- The sqrt family equivalence scale and CBO's income bands for shifter cells.

**CBO-derived level inputs.** These set levels, not responses.
- The base-year coverage mix, and person weights adjusted to CBO's civilian non-institutional population (stage 1 only; Social Security area ratios enter only as projection growth).
- The Marketplace level and the Medicaid target.
- Medicaid cost and FMAP shares (CBO 62539).
- Buy-in administrative loads (CBO WP 2020-08).
- Synthetic-firm sorting constants (CBO WP 2021-15).
- P.L. 119-21 churn and procedural inputs (CBO 61837).
- CBO macro and demographic projections.

**Hand-set constants.** The Medicaid out-of-pocket share (2%), the $1,000 consumption floor, shifter shrinkage and cell minimums, the ESI plan design, the family deductible multiplier, the buy-in λ, and public-option loads.

**Removed in v0.2.1–v0.2.5 because they were CBO fits:**
- the temporary-offer multiplier 0.4;
- θ = 0.025;
- the transition-layer λ, fit to CBO's S. 3385 path;
- the Calibration A search that fit β to a held-out backcast.

## Sources on file

- Tebaldi (2025) and its online appendix: `references/external/tebaldi_2025_restud/`. PDFs are gitignored; provenance is in `download_info.txt`.
- Finkelstein, Hendren and Shepard (2019): `references/external/2019_Finkelstein_Hendren_Shepard_AER_subsidizing_insurance_Massachusetts.pdf`.
- Abraham, Feldman and Graven (2014): Census working paper CES-WP-14-01 (cited; see `references/MANIFEST.md`).
- Target specification for v0.2.5: `choice_model/validation_v2/tier1_v025.R`.
