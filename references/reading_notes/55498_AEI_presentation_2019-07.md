# CBO 55498, "HISIM2—CBO's New Health Insurance Simulation Model", presentation at AEI (Geena Kim, July 31, 2019)

File: `references/model_docs/55498_AEI_presentation_2019-07.pdf` (44 PDF pages = title + 43 slides). Text extract: `references/text_extracts/55498_AEI_presentation_2019-07.txt`. Read in full; slides 31-35 are images of SAS code (no extractable text; not read as code here). Reader: Claude Opus 5.5, 2026-11-28.

**Page convention:** slide number printed at bottom = PDF page - 1 (PDF p14 = slide 13). Cited "slide N (PDF n)".

## (a) Verbatim quotes (methodological)

- slide 7 (PDF 8): "An HIU collectively chooses the type of health insurance coverage in which to enroll each of its members. People within the same HIU may not be eligible for the same type of coverage and do not necessarily choose the same coverage option." "HIUs make decisions by maximizing utility in a random utility model."
- slide 8 (PDF 9): options: ESI single or family; marketplace bronze/silver/gold; outside-marketplace bronze/silver/gold; Medicaid; CHIP; Medicare; none. "Employment-based coverage is coverage offered by a current or former employer—either one's own or a family member's. Firms are restricted to offer only one type of plan: a high deductible health plan (HDHP), health maintenance organization (HMO), or preferred provider organization (PPO)."
- slide 10 (PDF 11): single-person nests: ESI; nongroup outside marketplaces (B, S, G); nongroup in marketplaces (B, S, G); public insurance (Medicaid, Medicare); uninsured. "CHIP is not an alternative for single-person HIUs".
- slide 11 (PDF 12): "Under each alternative, members of the HIU are sorted into different types of coverage on the basis of their eligibility. The generalized nested logit model used in HISIM2 allows an HIU's health insurance coverage choices to span multiple nests."
- slide 13 (PDF 14): U_in = β V_in + ε_in; V_in = y_i − C_in − E_s[H_in] − ρ_n Var_s[H_in] + Δ_in(y_i, a_1..a_J, e_1..e_J). "C_in is the cost to HIU i of alternative n, which includes premiums and applicable individual-mandate penalties." "Out-of-pocket health care spending for the uninsured alternative is capped at a value that increases with income to capture uncompensated care and bankruptcy." "ρ_n is the coefficient of absolute risk aversion." "**Δ_in is the alternative-specific constant for alternative n and is allowed to vary with age, eligibility, and income. If the HIU i's size is one, Δ_in = δ1n(y_i, a_j). If the HIU's size is greater than one, Δ_in = Σ_{j=1}^{J_i} δ2n(y_i, a_j, e_j).**" (a_j = age of member j; e_j = eligibility for coverage of member j.)
- slide 14 (PDF 15): GNL probability; nests: employment-based, public, nongroup marketplace, nongroup off-marketplace, uninsured.
- slide 15 (PDF 16): "CBO estimates most utility function parameters by fitting the model's equations to the data but sets the value of others on the basis of information from research and from experts". "**There are two utility coefficients: one for single-person HIUs and the other for multiperson HIUs.**" "CBO estimates the alternative specific constants (Δ_in) by finding values that minimize the difference between coverage predictions from the model and coverage targets by type of insurance, age, and income. (That approach is called minimum distance estimation.)" "Specifically, the utility coefficients are estimated via a maximum-likelihood estimation in which the choices are insured and uninsured."
- slide 19 (PDF 20): employer offer characteristics "are assigned on the basis of its characteristics, such as its size, the state in which it operates, and the fraction of low-wage workers in it."
- slide 20 (PDF 21): synthetic firm coworkers assigned on "the size of the worker's firm ...; whether or not the firm offers health insurance; and the worker's wages, age, and state of residence."
- slide 37 (PDF 38): baseline step: "Adjusts the model's coverage projections using CBO's Medicaid enrollment model and separate models that analyze aspects of current law that are simplified in the health insurance simulation model."

## (b) Numbers (calibration results and validation, 2015-2016)

| Value | Units | Year | Slide | Stated / derived |
|---|---|---|---|---|
| ESI take-up, HIU>1: PPO family 53.8, HMO family 48.8, HDHP family 47.2; nondependent child 22.6 | percent | 2015 | 24 (PDF 25) | stated |
| ESI take-up single plans, HIU=1 / HIU>1: PPO 77.7 / 24.6; HMO 85.2 / 24.4; HDHP 85.1 / 48.2 | percent | 2015 | 24 | stated |
| **"Employment-Based Coverage + Medicaid Children" take-up 22.4 (HIU>1), a calibration target** | percent | 2015 | 24 | stated |
| Marketplace silver subsidized take-up, 70-138% FPL by age <30 / 30-50 / >50: HIU=1 18.3 / 53.8 / 64.8; HIU>1 35.2 / 30.1 / 57.2 | percent | 2015 | 25 (PDF 26) | stated |
| Silver subsidized 139-250%: HIU=1 14.4 / 31.6 / 57.9; HIU>1 55.8 / 38.8 / 60.4 | percent | 2015 | 25 | stated |
| Silver subsidized 250-400: 7.6 (HIU=1), 12.5 (HIU>1); bronze subsidized 70-250: 7.2 / 7.6; 251-400: 7.0 / 10.2; gold subsidized 70-400: 2.1 / 4.2 | percent | 2015 | 25 | stated |
| Unsubsidized marketplace B/S/G: 1.3/1.7/0.7 (HIU=1), 0.2/0.3/0.1 (HIU>1); outside marketplace B/S/G: 3.4/12.0/1.1 and 0.6/2.5/0.3 | percent | 2015 | 25 | stated |
| Nongroup target bands: FPL 0-69, 70-138 (silver), 70-250 (bronze), 139-250, 250/251-400, 401+; age <30, 30-50, >50 | | 2015 | 25 | stated |
| **Medicaid take-up: children 90.2 (HIU>1); ACA expansion adults 58.5 (HIU=1), 70.6 (HIU>1); otherwise eligible adults 90.0, 90.6; CHIP 48.5; Medicare with ESI offer 59.5, 54.5** | percent | 2015 | 26 (PDF 27) | stated |
| Uninsured rate by FPL <70 / 70-138 / 138-250 / 250-400 / >=400: HIU=1 32.9 / 34.1 / 25.0 / 14.7 / 6.0; HIU>1 14.1 / 17.6 / 12.5 / 6.1 / 3.0 | percent | 2015 | 27 (PDF 28) | stated |
| Medicaid enrollment share by MAGI % FPL, HISIM2 vs Treasury 1095-B: <100 55 vs 53; 100-150 20/20; 150-200 12/11; 200-250 7/6; 250-300 4/3; 300-400 2/3; 400-600 1/2; >600 1/1 | percent of full-year-equivalent nonelderly full-benefit enrollment | 2016 | 28 (PDF 29) | stated |
| ESI enrollment share by MAGI % FPL, HISIM2 vs Treasury (covered life years): <100 7/6; 100-150 5/5; 150-200 7/7; 200-250 7/8; 250-300 9/8; 300-400 15/16; 400-600 21/22; >600 28/28 | percent | 2016 | 29 (PDF 30) | stated |
| All "Difference From Target" entries | | 2015 | 24-27 | stated as <.01 or ±0.01 (exact fit of constants) |

## (c) Methodology relevant to us

1. **Shifters (ASCs) are member-level for families**: Δ = Σ_j δ2n(y_i, a_j, e_j), a function of HIU income, **member age** and **member eligibility**; for singles δ1n(y, a). Estimated by minimum distance to targets by insurance type, age and income.
2. **Two β's**: one for single-person, one for multiperson HIUs; estimated by maximum likelihood on insured vs uninsured choices (2019 vintage; by 2021 β is "set exogenously", per `hisim2_spec/01_household_choice.md:236`).
3. **Calibration targets include an "ESI + Medicaid children" category** (take-up 22.4%), so dual children are a modeled, targeted alternative in HISIM2 (2019), not held constant.
4. **Medicaid take-up among eligibles is far below 100% for ACA-expansion adults** (58.5% single, 70.6% in families) and CHIP (48.5%); ~90% for children and otherwise-eligible adults (2015).
5. **Validation of income distributions** by annual MAGI % FPL against Treasury administrative data (1095-B for Medicaid; covered life years for ESI), 2016.
6. Firms offer only one plan type; uninsured OOP capped with income (2019 form); mandate penalties in C (2019 law).

## (d) NOT STATED

1. Values of β, ρ, μ, α or any δ.
2. How eligibility categories e_j are defined for δ2n (Medicaid prior/new, CHIP, etc.).
3. Whether nondependent children's 22.6% take-up is of parent's ESI.
4. Baseline coverage levels themselves (slide 39 is an image of 55085 Table 1-1).
5. How the "ESI + Medicaid children" target is defined (denominator).

## (e) Conflicts and confirmations vs our plan and code

1. **D30 (shifter rule for members whose eligibility changes): CBO's shifters depend on member eligibility e_j and member age a_j**, MEDIUM. Under CBO's specification a member who loses Medicaid takes δ2n(y_i, a_j, e_new): the constant of a person with the new eligibility status, at the same HIU income and own age. Our rule A (`base_cell`) carries the HIU cell's MKT/ESI shifters, which are calibrated on never-Medicaid-eligible enrollees in that income x head-age cell (`p2_design.md` §3, Option A). So rule A is close to CBO's form on the eligibility dimension (the new-eligibility constant at the same income) and **supports D30's headline choice**. Two differences remain: (i) CBO's age is the member's age; our family cells use the HIU head's age band (`p2_design.md` §3: "Cells are HIU-level (head age band x fpl_band ...), not member-level"); (ii) CBO's eligibility dimension is finer (D30 rejected Option D as unidentified; CBO does estimate eligibility-varying constants, but the identification problem is the same, so the rejection stands as a practical matter). No rerun; a note for the Phase 3 write-up.
2. **One β for singles and families; CBO (2019) estimates two**, MEDIUM. Our spec records `beta_hiu1` and `beta_hiu2p` (`hisim2_spec/01_household_choice.md:98`), but `cm_params()` has a single `beta` (`choice_model/R/00_params.R:99`) used for both (no family-specific β found in `00_params.R`). Fitting to aggregate CBO letters cannot separate them; a known simplification that should be stated in the methods note. It could matter for the entrant mix (families vs singles) in Phase 4. Not a Phase 3 scoring issue.
3. **CONFIRMS D37(a) (dual-coverage children need their own treatment)**, MEDIUM-HIGH. HISIM2 calibrates an "Employment-Based Coverage + Medicaid Children" category (take-up 22.4%) (slide 24). So in CBO's model dual children are a targeted alternative with their own constant, which is what D37(a) proposes for ECD1 (own shifter and observed-alternative match). It also partly answers the 55087 ambiguity: dual children are modeled, not held constant (55087's held-constant list names only adults with ESI + Medicaid).
4. **Medicaid take-up among eligibles (slide 26) is a cheap base-year check for D36/D37(b)**, MEDIUM. CBO 2015: children 90.2%, expansion adults 58.5-70.6%, other adults ~90%, CHIP 48.5%. D36 says our base file imputes Medicaid on top of ESI for every eligible ESI child (`base_file/R/09_medicaid_adjust.R:25-27`), implying near-100% take-up among ESI-covered eligible children, so there is no eligible-but-unenrolled pool to join Medicaid when offers drop. Comparing our take-up by eligibility group with these rates (and with the 2026 vintage if available) would size that problem. Diagnostic only (vintage 2015).
5. **D31 (annual MAGI FPL as the primary band variable) is CBO's own reporting concept**, MEDIUM (support). CBO validates Medicaid and ESI distributions by "Modified Adjusted Gross Income as a Percentage of the Federal Poverty Level" against Treasury data (slides 28-29). Supports the D31 choice for the model side. (It does not change the fact that the yml comparator uses household earnings; see `p3_comparators.md` (c).) Also a base-year check: our Medicaid enrollment by MAGI band vs 55/20/12/7/4/2/1/1.
6. **Uninsured calibration bands** (FPL <70, 70-138, 138-250, 250-400, >=400) and nongroup age bands (<30, 30-50, >50) are CBO's cells (slides 25, 27). Our cells are "CBO's age bands crossed with income bands" (`choice_model/README.md`, calibration bullet); not compared band by band here. LOW.
7. **β estimated by ML on insured vs uninsured (2019)** vs ours fitted to CBO policy scores (D17, D28). Known and intended (NewPath §0). LOW.
