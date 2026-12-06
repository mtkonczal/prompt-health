# CBO Working Paper 2019-04 (pub. 55087), Sources and Preparation of Data Used in HISIM2 (Banthin, Kim, Hendel, Minicozzi, Hopkins, Molloy, Percy; April 2019)

File: `references/model_docs/55087_HISIM2_data_sources_WP2019.pdf` (48 PDF pages). Text extract: `references/text_extracts/55087_HISIM2_data_sources_WP2019.txt`. Read in full. Reader: Claude Opus 5.5, 2026-11-28.

**Page convention:** PDF pp. 1-4 front matter; **printed page = PDF page - 4** (PDF p5 = printed 1). Cited "p. printed (PDF n)".

Vintage: spring 2019 baseline; base year 2015 (2016 CPS ASEC, prior-year coverage questions); projection 2019-2029. "CBO makes updates to its model at least annually" (PDF p3).

## (a) Verbatim quotes (methodological)

Universe and units
- p. 2 fn 4 (PDF 6): "The population represented by HISIM2 is the same as that covered by the CPS sample. It excludes members of the armed services, prisoners, and residents of long-term care hospitals and nursing homes."
- p. 5 (PDF 9): "An HIU is the set of individuals who could generally be covered by a family plan if an employer offered that plan. ... Multiperson HIUs generally comprise a head of household; a spouse, if applicable; and any related children under the age of 26. For simplicity, children under age 26 who are married or have a child and are not claimed by their parents for tax purposes (based on CBO's imputed tax-filing status) are assigned to their own HIU. Similarly, individuals under age 26 who are not living in the same household as their parents are treated as their own household."
- p. 6 (PDF 10): "MPUs mainly differ from HIUs because they can include dependent relatives. ... HIUs are the decisionmaking units in HISIM2, whereas MPUs are used to determine MAGI and the MPU's resulting eligibility for premium tax credits."

Income
- p. 17 (PDF 21): "Once those imputations are complete, CBO computes factors to adjust individual-level income such that income totals for cells based on age, filing status, and wages match totals for similar cells estimated using tax data." ... "CBO uses TAXSIM's AGI outputs to calculate MAGI by aggregating AGIs and taxable Social Security income for members of marketplace units." (Self-employment income imputed from tax data, CPS has "8 million fewer tax filers under age 65 with self-employment income", p. 15; capital gains imputed from SOI, p. 16-17.)

Coverage options and Medicaid eligibility
- p. 17 (PDF 21): "In preparing the CPS data for use in HISIM2, CBO's goal is to define the set of health insurance options available to each HIU rather than assign the unit's coverage in a deterministic approach. Coverage probabilities are estimated at a later stage in the model."
- p. 18 (PDF 22): "Therefore, instead of using CPS health coverage variables, CBO uses the information on family relationships, age, income, disability status, state of residence, and offers of employment-based coverage to define the coverage options that are potentially available to each individual within an HIU."
- p. 18 (PDF 22): "First, members of HIUs can choose to enroll in Medicaid only if they are eligible for it. Second, if the members of the HIU are eligible for Medicaid, they are not eligible for marketplace subsidies."
- p. 19 (PDF 23): "Eligibility is determined by state-specific requirements using monthly income. However, CPS respondents report annual income." ... "Medicaid unit income is defined using MAGI-based concepts and specific rules regarding countable income." ... "CBO allows **some** of those seemingly ineligible people who reported being on Medicaid in the CPS to remain eligible in order to account for within-year variations in income." (emphasis mine)
- p. 20 (PDF 24): "about 30 percent of the entire sample of people under age 65 is flagged as eligible for full Medicaid benefits, and about 75 percent of that group are people who were not made eligible by the ACA. Furthermore, about 5 percent of HISIM2's sample of people under age 65 is flagged as eligible for CHIP."
- p. 20-21 (PDF 24-25), held-constant groups: "Medicare enrollees without an employment-based insurance offer, dual enrollees in Medicaid and Medicare, Medicare enrollees under age 65, foster children with Medicaid, people who are eligible for Medicaid because of a disability, people covered by military or veterans' health care programs, people with alternative sources of coverage (including student health plans, the Indian Health Service, and foreign sources), policyholders or dependents with employment-based coverage under the Consolidated Omnibus Budget Reconciliation Act, adults with both Medicaid and employment-based coverage, and dependents of policyholders with employment-based coverage who live outside the policyholder's home."
- Table A-2 notes (PDF 47): (a) ESI exceptions: "people with coverage under the Consolidated Omnibus Budget Reconciliation Act, nonelderly retirees, people with employment-based coverage under a policyholder that lives outside their home, and people who report both employment-based coverage and public insurance coverage." (b) Medicaid exceptions: "foster children with Medicaid and adults with both employment-based coverage and Medicaid." (c) "if a child with nongroup coverage is in a household in which no adults can choose their coverage throughout the projection period, then that child is assigned nongroup coverage throughout the period."

Targets
- p. 21 (PDF 25): "For employment-based health insurance exclusive of military and veterans' health care programs, CBO creates targets for the total number of people covered." (Military/VA are a separate, untargeted category in 2019; Table A-2.)
- p. 23 (PDF 27): "CBO uses the NHIS to develop targets for the average annual number of uninsured people because its point-in-time measurement is well-suited to estimating the annual average ... CBO uses the MEPS-HC to develop targets for the distribution of uninsured people by poverty level and HIU size because that survey has higher-quality data on income."
- p. 22 (PDF 26): nongroup targets "by HIU size, metal tier, subsidized versus unsubsidized enrollment (for marketplace enrollment), and age and income (for subsidized marketplace enrollment)"; off-marketplace = total nongroup minus marketplace (p. 23).

Health spending
- p. 23 (PDF 27): imputed spending is "the amount a person would expect to spend on health care services, including both spending out-of-pocket and spending by an insurer, if he or she was enrolled in a typical private health insurance plan for the entire year. ... The agency takes additional steps in its behavioral model to account for how health spending changes in response to insurance coverage provisions, often referred to as moral hazard."
- p. 24 (PDF 28): "That probability distribution is modeled as 16 health spending groups with annual expenditures on health care ranging from zero to more than $25,000."
- p. 26 (PDF 30): "CBO adjusts the MEPS-HC data used to impute health care spending by increasing the sample weights of underrepresented populations and by scaling reported spending amounts by payer and service categories to match NHEA aggregates." (fn 43 cites Bernard, Selden and Pylypchuk, AHRQ WP 15002.)
- p. 27 (PDF 31): regressors "age, sex, race, self-reported health, disability, educational attainment, family size, income as a percentage of the federal poverty level, and health spending in the prior year"; sample "MEPS-HC respondents who report 12 months of private health insurance coverage"; state factors so that "state-level variation in CBO's average imputed health spending measures matches the variation in state-level private health spending averages calculated using NHEA historical data"; "The mean expected health spending for the HISIM2 population under age 65 is about $6,700 in the base year (2015)."

Firms and ESI premiums
- p. 28 (PDF 32): synthetic firms from a CBO-JCT analysis of administrative tax data: firms classified by size and offer status, clustered by employee age and wage distributions; each CPS worker randomly assigned to a cluster "based on the probability that someone with their age and earnings works at firms like those in each cluster"; p. 30 (PDF 34): "about two-thirds of synthetic firms include coworkers sampled from a single state".
- p. 31 (PDF 35): ESI plan design = deductible, pre- and post-deductible coinsurance, OOP maximum; deductible and OOP max = MEPS-IC averages by plan type, firm size and state; experience rating approximated by blending expected and prior-year insurer cost, blend varying by firm size; firm cost weighted by predicted take-up.
- p. 32 (PDF 36): premium load by firm size and industry with random variation; ACA small-group rating rules applied; "The employees' share of the premium for single plans is randomly imputed using MEPS-IC data on the distribution of employees' premium shares by firm size, the percentage of the firm's workers earning low wages, and the percentile of the firm's premium for single plans."
- p. 33 (PDF 37): "the average premium for employment-based coverage in 2015 is about $6,300 for single plans and about $15,400 for family plans in HISIM2, compared with $6,200 and $15,600, respectively, in the MEPS-IC. In the same year, the average share of premiums covered by employers in HISIM2 is about 78 percent for single plans and 72 percent for family plans."

Nongroup premiums
- p. 34 (PDF 38): "The data are drawn from the Robert Wood Johnson Foundation's HIX Compare database for 2015 through 2019. **CBO determines the average premium for each metal tier in each state.** ... CBO also assigns plan characteristics (such as deductibles, copayments, and coinsurance amounts) using the HIX Compare database. Those are likewise specified by state and by metal tier."
- p. 36 (PDF 40): "nongroup premiums are determined during the simulation stage of HISIM2. ... actual average state-level premiums by metal tier for marketplace and nonmarketplace plans are used through 2019. In subsequent years, the premium is determined by the expected health spending of individuals who enroll in the nongroup market and the health care premium growth factor".

Projection
- p. 35 (PDF 39): "CBO uses an optimization routine to adjust the sample weights for people in the CPS sample over the projection period to simultaneously match projections of population characteristics, including population growth and changes in patterns of employment."
- p. 35 (PDF 39): income growth factors for "eight categories based on age (under and over age 65) and wages (1st–90th percentiles, 91st–95th percentiles, 96th–99th percentiles, and the top 1 percent)" among filers, two nonfiler groups, three income types; "the factors are normalized so that their average growth by broad category equals the average in the macroeconomic forecast."
- p. 36 (PDF 40): premium growth factor "estimated as a function of growth in personal disposable income and of lagged premium growth using historical health spending data from the NHEA", applied to expected spending, ESI premiums, ESI and nongroup OOP maximums, nongroup deductibles, HRA/HSA; "CBO inflates deductibles for employment-based insurance plans at a slightly faster rate than premiums".
- p. 36 (PDF 40): "CBO projects changes in employers' contributions to premiums using historical MEPS-IC data starting in 2004, which show that employers' contributions are declining at a roughly constant rate. The agency uses that information to project the share of premiums contributed by employers for each year in the projection period."
- p. 37 (PDF 41): weights adjusted for "age, race, sex, employment status, earnings, and immigration status."
- p. 37 (PDF 41): projected Medicaid/CHIP thresholds by year reflect expansions since 2015 and expected future expansions (2019 view).
- p. 38 (PDF 42): "HISIM2's coverage projections are adjusted slightly using CBO's Medicaid enrollment model and other models that analyze aspects of current law that are simplified in HISIM2."

## (b) Numbers

| Value | Units | Year | Page | Stated / derived |
|---|---|---|---|---|
| CPS ASEC ~95,000 households | households | 2016 survey | p. 2 | stated |
| Filing TFUs under 65: 57.3 single no dep; 24.4 single w/ dep / HoH; 15.8 joint no dep; 27.3 joint w/ dep | million TFUs | 2015 | p. 7 Table 1 | stated |
| Not lawfully present ~11M; citizens ~93% | | 2015 | p. 9 | stated |
| Part-time <10%, full-time ~half of under-65 | percent | 2015 | p. 10 | stated |
| ~87% of employed work at offering firms; ~2/3 at offering firm and eligible | percent | 2015 | p. 14 | stated |
| CPS has 8M fewer under-65 filers with SE income than tax data | million | 2015 | p. 15 | stated |
| Capital gains assigned range ~-$2,800 to ~$49M, mean ~$38,000; <6% of filers assigned a loss | | 2015 | p. 17 | stated |
| ~30% of under-65 flagged full-Medicaid eligible (75% non-ACA); ~5% CHIP eligible | percent | 2015 | p. 20 | stated |
| 16 health spending groups, 0 to >$25,000 | | | p. 24 | stated |
| Mean expected spending ~$6,700 | 2015 dollars | 2015 | p. 27 | stated |
| ESI premium single ~$6,300 (MEPS-IC $6,200); family ~$15,400 ($15,600) | dollars | 2015 | p. 33 | stated |
| Employer share 78% single, 72% family | percent | 2015 | p. 33 | stated |
| ~16.5M HISIM2 workers in offering firms (figure label) | million | 2015 | p. 29 Figure 10 | stated in figure; context ambiguous (label of the worker pool in the illustration) |
| Low-wage (MEPS-IC): < $11.50/hour | | 2015 | p. 32 fn 53 | stated |
| TAXSIM tax law through 2023; MTRs adjusted from 2026 for TCJA expiry | | | p. 37 | stated (2019 vintage; superseded by later law) |

## (c) Methodology relevant to us

1. **Options, not observed coverage, define the choice set**; observed coverage is used for targets/calibration. Medicaid eligibility is computed with MAGI-based Medicaid units against state thresholds; Medicaid eligibility bars marketplace subsidies; some annual-income-ineligible Medicaid reporters are kept eligible.
2. **Held-constant groups** (list above) include adults with ESI + Medicaid and "people who report both employment-based coverage and public insurance coverage" (ESI side). Children with ESI + Medicaid are not listed as held constant on the Medicaid side (note b restricts to adults), but the ESI-side note does not restrict to adults. Ambiguous for dual children.
3. **Targets:** ESI from MEPS-IC/OPM policies x MEPS-HC dependents; Medicaid from CMS-64 etc.; nongroup from MLR, NAIC, effectuated enrollment, with subsidized marketplace by age and income; uninsured level from NHIS and **distribution by poverty level and HIU size from MEPS-HC**.
4. **Health spending:** typical-private-plan expected spending, 16 discrete states, MEPS aligned to NHEA (BSP-style weights and payer/service scaling), state factors to NHEA state private spending, mean $6,700 (2015). Moral hazard is handled in the behavioral model, not in the imputation.
5. **ESI side:** synthetic firms from tax data clusters; six plans per firm; MEPS-IC deductibles/OOP max by size and state; load by size/industry; small-group rating; **employee premium share drawn from MEPS-IC distributions by firm size, low-wage share and premium percentile**.
6. **Nongroup:** **state average premium by metal tier** (HIX Compare) and tier plan characteristics by state; endogenous after the data years.
7. **Projection:** income growth by filer status x age x wage percentile x income type normalized to the macro forecast; reweighting to age, race, sex, employment, earnings, immigration; premium growth model; ESI deductibles slightly faster than premiums; **employer premium share declining at a constant historical rate**; HISIM2 output adjusted with the Medicaid enrollment model.

## (d) NOT STATED

1. What share of annual-income-ineligible Medicaid reporters is kept eligible, and how chosen.
2. Whether children with ESI + Medicaid (duals) can choose; how dual children enter the choice set.
3. The blending factors for experience rating, load values, or the employer-share decline rate.
4. How HIX Compare "average" premiums are weighted (plan count vs enrollment) and whether the silver benchmark is the SLCSP or the tier average.
5. The size of the "slight" Medicaid-model adjustment.
6. How MEPS-HC's uninsured distribution by poverty level is imposed (targets on shifter cells, or reweighting).

## (e) Conflicts and confirmations vs our plan and code

1. **Nongroup tier prices: CBO used state AVERAGE premiums by metal tier; D14(a) chose state LOWEST bronze and gold**, MEDIUM. 55087 p. 34: "CBO determines the average premium for each metal tier in each state." D14(a) (PROGRESS_PLAN): "Lowest bronze and lowest gold, not median plans, as the tier prices"; median-plan ratios (0.86, 1.19) kept for sensitivity. CBO 2019 documentation supports an average (closer to D14's median sensitivity than to the lowest-cost default). This changes bronze/gold price ratios and hence tier shares, the silver-load interplay and the credit check (D13/D17). Later HISIM2 vintages (2021 deck, Hanson 2023 appendix) may say otherwise; to be checked in those notes. **Decision to revisit (D14a); a rerun would follow if changed. Not a Phase 3 issue.**
2. **CONFIRMS NewPath Phase 4 task 2 (ESI contribution dispersion)**, MEDIUM-HIGH confirmation. CBO draws employee premium shares from MEPS-IC distributions by firm size, low-wage share and premium percentile (p. 32), against our flat $1,530 / $7,260 (`00_params.R:158,220` per NewPath §6). Employer shares 78% / 72% (2015) are a calibration check.
3. **Employer premium share in projections: CBO projects a constant-rate decline; our default holds the worker share at 2026 (D18e) and the decline is an opt-in switch (`HISIM_ESI_SHARE_G`, D23)**, MEDIUM. CBO's 2019 baseline method includes the decline by default (p. 36). D23 kept it opt-in because employer coverage overshoots when combined with reweighting; the documentation says the decline is part of CBO's baseline, so the default should at least be revisited. Also: ESI deductibles grow slightly faster than premiums (not in our projection, D18e).
4. **Projection income growth and reweighting (D18b, D18c)**, MEDIUM. CBO: income growth by 8 filer groups x 3 income types plus nonfilers, normalized to the macro forecast; weights optimized to age, race, sex, employment status, earnings and immigration status (pp. 35, 37). Ours: one income growth rate and age x sex reweighting. Already flagged in D18(b)(c); this gives the exact CBO method. Affects FPL mixes in projection years (Phase 4 entrant mix in later years), not the 2026 base.
5. **Medicaid eligibility of annual-income-ineligible reporters: CBO keeps "some"; we keep all** (`base_file/R/09_medicaid_adjust.R:79`: `medicaid_chip_elig_hisim := medicaid_chip_elig_rules | cov_medicaid == 1`), LOW-MEDIUM. Relevant to D19's M4 (`mcd_credit_bar` uses the hisim flag) and to Phase 3 Switch A (which population is "eligible" to lose eligibility). Documented rationale matches (within-year income variation; p. 19). No change proposed without a CBO share.
6. **Uninsured distribution by poverty level comes from MEPS-HC, not CPS** (p. 23), LOW-MEDIUM. Our base-year uninsured income mix is CPS-based after the Medicaid adjustment (`base_file/R/09_medicaid_adjust.R`); shifter cells are calibrated to it. A MEPS-based check of the uninsured FPL mix is a cheap diagnostic for the entrant-mix miss (D34; NewPath Phase 4).
7. **Universe excludes armed services, prisoners, nursing-home residents** (p. 2 fn 4): confirms finding 2 of the 62539 note (D4 stage 2). MEDIUM (confirmation).
8. **Health spending method CONFIRMS D1's design** (NHEA-aligned MEPS, state factors, 16 states, $6,700 2015 mean) (pp. 23-27). Our state factor exists (`base_file/R/08_health_spending.R:16, 68-89`). The $6,700 level is the D1 target. No new information on the residual gap. LOW (confirmation).
9. **Held-constant groups CONFIRM our implementation** (`choice_model/R/03_singles_data.R:5-14`; `choice_model/README.md:69`), which follows `simulate_HIUs_cvrg_held_const.sas`. Two items in CBO's list that our header does not name: COBRA and nonelderly retirees on ESI, and foster children on Medicaid (the base file probably cannot identify them). LOW.
10. **Dual ESI+Medicaid children (D35-D37)**, MEDIUM. CBO holds constant "adults with both Medicaid and employment-based coverage" and, on the ESI side, "people who report both employment-based coverage and public insurance coverage" (Table A-2 note a). If the ESI-side note applies to children, CBO holds dual children constant in 2019, which would mean dual children do not move between ESI and Medicaid in CBO's scores at all; our model lets them move (ECD alternatives). This bears on D36 (most of the old Medicaid gain was dual children relabeled) and D37(a) (ECD1 shifter). Note: in 2019 HISIM2 coverage options are built from eligibility, not reported coverage, so "report" refers to the CPS flag. Unresolved by this document; check the Hanson appendix and the 2019 deck.
11. **MAGI via TAXSIM at the marketplace-unit level** vs our PolicyEngine at the tax unit (D6): same concept, different engine; MPU includes dependent relatives. LOW.
12. **Offer status and eligibility imputed with MEPS-HC/MEPS-IC; firm size edited to MEPS-IC** (pp. 10-14). Our synthetic-firm/offer inputs: see `hisim2_spec/02_employer_offers.md` (not re-read here); relevant to Phase 4. LOW-MEDIUM.
