# CBO 19224 (October 2007): CBO's Health Insurance Simulation Model: A Technical Description (original HISIM)

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/model_docs/2007-10_19224_HISIM_original_technical_description.pdf` (main checkout), 50 PDF pages. Background Paper, Pub. No. 2719; authors David Auerbach and Stuart Hagen; Carol Frost programmed the model (PDF p.5). **Page convention:** printed page = PDF page minus 8 (printed p.1 is PDF p.9; Appendix A printed p.29 is PDF p.37). Blank PDF pages 6, 38, 42, 46 carry no text. **What I read:** every page, from the raw-order text extract (`scratchpad/raw/2007-10_19224_...txt`), the layout extract for Tables 1-3 (PDF pp.21, 23, 26), and the PDF images of pp.29, 30, 31, 33 (Expressions (1)-(4), Figures 2 and 3). **Vintage:** pre-ACA, pre-HISIM2. Base data SIPP 2001 panel, reference month May 2002; calibrated to 2008-2017; Table 2 and Table B-1 are 2008, Table C-1 is 2010. Every number below is a 2007 HISIM (pre-ACA, underwritten nongroup market) figure; none is a HISIM2 parameter.

## (a) Verbatim quotes (methodological)

Data, units, population
- PDF p.9 (printed p.1): "about 44 million people under the age of 65—or just under 17 percent of the nonelderly population— will be uninsured at any given point in time in 2008."
- PDF p.12 (printed p.4): "The core data set in CBO’s model is taken from the SIPP, a longitudinal survey of roughly 70,000 individuals interviewed at 4-month intervals over a 40-month period."
- PDF p.12 (printed p.4): "The core data on demographics, family structure, income, employment, and insurance coverage are drawn from SIPP responses covering the month of May 2002"
- PDF p.12 (printed p.4): "Income data are included for a full year to give an accurate measure of income and earnings."
- PDF p.12 (printed p.4): "Three-generation families, families with children over age 22, and unmarried adults are usually grouped into separate HIUs. Only the income earned within the HIU is considered available to the unit’s members, and family coverage identified within the HIU is considered as covering all HIU members and no others."
- PDF p.20 (printed p.12): "Institutionalized individuals (nursing home residents and prisoners, for example) are excluded because they are not included in the SIPP and unlikely in any case to be included in efforts to expand health insurance coverage."

Coverage counting
- PDF p.13 (printed p.5): "In CBO’s model, SIPP survey responses indicating multiple sources of coverage are generally assumed to be accurate, and the model is designed to handle that complexity. About 3 percent of the respondents reported simultaneous enrollment in ESI and Medicaid, 1 percent reported ESI single and dependent coverage, and 1 percent reported ESI and TRICARE coverage."
- PDF p.13 (printed p.5): "In some cases—for example, if it appeared that a transition from one form of coverage to another had occurred during the four-month survey period—multiple coverage was reduced to a single form of coverage."
- PDF p.21 (printed p.13): "CBO’s estimate of the number of uninsured people originates with a point-in-time, SIPP-based estimate in 2002."
- PDF p.22 (printed p.14): "Using the results of that research, CBO adjusted upward the number of people in its model who are on Medicaid and adjusted downward the number who are uninsured and the number who report other types of coverage."
- PDF p.22 (printed p.14): "the CBO enrollment baseline reports the number of people who are enrolled for one or more months during a given fiscal year; the model reports average monthly enrollment."
- PDF p.23 (printed p.15): "Figures are for coverage status of the nonelderly population in a typical month in 2008."
- PDF p.23 (printed p.15): "The sum of the percentages of the nonelderly population exceeds 100 because of multiple coverage."

Calibration
- PDF p.22 (printed p.14): "the model’s weights were further modified to reflect the influence of premium growth, from 2008 to 2017, on the number of uninsured people."
- PDF p.22 (printed p.14): "The number of people with private health insurance coverage is the total population less the sum of the projected number of people without health insurance and the projected number of people with public health coverage."
- PDF p.23 (printed p.15): "Income variables were adjusted to match CBO’s baseline for national income."
- PDF p.23 (printed p.15): "To account for the MEPS undercounts of people with extremely high medical costs, the imputed expenditures were adjusted to match the distribution observed in the Society of Actuaries’ Large Claims Data Set."

ESI offers and synthetic firms
- PDF p.13 (printed p.5): "The available answers are “not eligible,” “denied coverage,” “chose not to be covered,” and “other.” Only people who give one of the final two responses are categorized as having been offered insurance."
- PDF p.13 (printed p.5): "Where the responses to questions are missing or incomplete, offer status is imputed according to probability tables of offer, which are based on data from the 2004 Medical Expenditure Panel Survey Insurance Component (MEPS-IC)."
- PDF p.14 (printed p.6): "Of the 71 percent with access to ESI, 7 percent remain uninsured; of the 29 percent of people who do not have access to ESI, 41 percent are uninsured and 48 percent have public coverage."
- PDF p.14 (printed p.6): "The CBO model creates a synthetic firm for each SIPP sample worker by randomly assigning as coworkers other employed SIPP respondents who work for the same size firm, live in the same region, and match the sample worker’s ESI offer status."
- PDF p.15 (printed p.7): "the variation in coworker characteristics is greater in small firms, consistent with what is seen in data at the firm level."

Premiums and tax treatment
- PDF p.15 (printed p.7): "All individuals in the model are assigned nongroup insurance premiums, and everyone who is employed is assigned an ESI premium."
- PDF p.15 (printed p.7): "Expected health spending = age–sex factor × health factor × experience factor"
- PDF p.18 (printed p.10): "The model does not use an experience factor because experience rating is relatively rare in the nongroup market."
- PDF p.19 (printed p.11): "a typical nongroup policy has roughly 60 percent of the relative plan value of an average ESI policy."
- PDF p.19 (printed p.11): "Family nongroup premiums are constructed by adding the individual premiums of all potential family members and computing a 5 percent discount for each additional member beyond the policyholder"
- PDF p.20 (printed p.12): "CBO’s model assumes that firms and individuals behave as if they consider that tax advantage in making their insurance decisions."
- PDF p.20 (printed p.12): "The net premium is calculated using marginal tax rates imputed to each SIPP respondent through TAXSIM"
- PDF p.20 (printed p.12): "On average, for ESI, net premiums are roughly 27 percent lower than are nominal premiums for single ESI policyholders. For nongroup policyholders, net premiums are 10 percent below nominal premiums, on average."

Scope of behavior
- PDF p.24 (printed p.16): "The model considers the effect that changes to Medicaid or SCHIP eligibility rules would have on employer offers and private insurance take-up rates, but it does not simulate the effects of proposals that would primarily expand Medicaid or SCHIP eligibility."
- PDF p.24 (printed p.16): "That elasticity is assumed to be –0.35, on average (similar to the estimate by Jonathan Gruber and Michael Lettau)."
- PDF p.24 (printed p.16): "Small firms and low-income purchasers of health insurance are assumed to be more responsive to unit price changes in health insurance and are assigned relatively larger elasticities"

Employer behavior
- PDF p.25 (printed p.17): "Employers offer health insurance (and other benefits) if they believe their employees want such coverage enough, in effect, to trade cash wages for it."
- PDF p.25 (printed p.17): "The effects of premium changes are modeled by multiplying the average change for a firm’s employees by an elasticity of offer with respect to the premium to arrive at the likelihood that the firm will start or stop offering the coverage."
- PDF p.25 (printed p.17): "The effect of a policy proposal to subsidize the purchase of ESI by 25 percent would be a price change, –0.25, multiplied by –1.14 (the take-up elasticity of offer for very small firms). The likelihood that the employer in this case would begin to offer ESI is 28.5 percent."
- PDF p.25 (printed p.17): "CBO generally assumes that a firm is less likely to offer coverage if its employees’ outside insurance options become more attractive relative to ESI. The magnitude of those effects is assumed to be roughly one-quarter to one-half as large as the direct effect of ESI premiums."
- PDF p.25 (printed p.17): "Thus, a 10 percent reduction in nongroup premiums available to a firm’s employees would increase the likelihood of that firm’s dropping"
- PDF p.26 (printed p.18): "coverage to the same extent that a 2.5 percent to 5 percent increase in the firm’s ESI premiums would cause it to drop coverage."
- PDF p.26 (printed p.18): "Firms of this size are not identified in the Bureau of the Census’s Survey of Income and Program Participation."
- PDF p.26 (printed p.18): "Firms whose employees have high marginal tax rates are assumed to be less sensitive to changes in nongroup premiums or to eligibility for Medicaid or SCHIP"
- PDF p.27 (printed p.19): "Employers whose employees would receive a 50 percent subsidy for nongroup premiums are modeled as being more than five times as responsive as employers whose employees have a 10 percent reduction in nongroup premiums."
- PDF p.27 (printed p.19): "First, employers generally act to maximize the subsidies they and their workers receive from the government"
- PDF p.27 (printed p.19): "Second, although employers keep the cost of employee compensation fixed, they may change the proportion of compensation allocated for health care benefits and the portion paid in cash wages and other fringe benefits."
- PDF p.27 (printed p.19): "report that employers tend to raise employee contributions in response to increased Medicaid eligibility among their employees."
- PDF p.28 (printed p.20): "CBO’s model assumes the former effect is dominant, but offset somewhat by the latter, and thus a relatively small effect is used."
- PDF p.28 (printed p.20): "If the subsidy goes directly to the worker (for example, if a check is mailed to the employee each month), the assumption is that the employer would raise the employee’s contribution. In most cases, the increase would equal about half the amount of the subsidy."

Individual responses
- PDF p.28 (printed p.20): "Specifically, the probabilities of take-up of single and family coverage are computed independently, and the single-coverage take-up is set equal to the probability of single take-up minus the probability of family take-up."
- PDF p.29 (printed p.21): "The estimates suggest that, in exchange for a 25 percent reduction in the nongroup premium, 2 percent to 6 percent of the uninsured population would take up coverage; for a 50 percent price reduction, the range increases to 4 percent to 20 percent."
- PDF p.29 (printed p.21): "CBO chose to estimate the enrollment response to a 100 percent subsidy based on observed participation rates in free public programs"
- PDF p.29 (printed p.21): "0.3 × %ΔP × IE"
- PDF p.29 (printed p.21): "where Pnet is the postsubsidy premium payment and I is income."
- PDF p.30 (printed p.22): "The effect of that function is to reduce take-up rates, for example, by 15 percent if new premium payments equal 10 percent of annual income, by 35 percent if premiums equal 25 percent of income, and by 65 percent if premiums equal half of income."
- PDF p.30 (printed p.22): "Roughly 32 million nonelderly U.S. residents lack access to an offer of employer-sponsored insurance and are ineligible for Medicaid or the State Children’s Health Insurance Program."
- PDF p.30 (printed p.22): "about 20 percent of that population has nongroup coverage."
- PDF p.31 (printed p.23): "the model assumes that uninsured individuals who have other options they have not taken up (such as Medicaid or ESI) also have a lower take-up probability for nongroup subsidies."
- PDF p.31 (printed p.23): "uninsured parents whose children have public coverage are assumed to be slightly less likely to take up family nongroup or ESI coverage, and the likelihood is reduced in proportion to the percentage of children on public coverage."
- PDF p.31 (printed p.23): "where P refers only to the employee’s contribution to the ESI premium."
- PDF p.31 (printed p.23): "In general, 80 percent of employees who are offered ESI take up coverage."
- PDF p.32 (printed p.24): "Expression (4) assumes that at least 40 percent of those who decline ESI and are uninsured in the base case would remain uninsured (implying a maximum take-up of 60 percent) even if their contributions to the premiums were eliminated completely."
- PDF p.32 (printed p.24): "the offer of ESI by itself is assumed to induce a 50 percent likelihood of take-up."
- PDF p.33 (printed p.25): "Roughly 155 million nonelderly U.S. residents have access to an offer of employer-sponsored insurance and are ineligible for Medicaid or the State Children’s Health Insurance Program."
- PDF p.33 (printed p.25): "In the long run, workers who lost an ESI offer would see an increase in their cash wages that would equal, on average, their employers’ cost of providing health insurance."
- PDF p.33 (printed p.25): "because demand for health insurance is relatively unresponsive to small changes in income, CBO did not incorporate that potential wage increase into its modeling of take-up. All changes in income are reflected in calculations of the consequences for federal tax revenues."
- PDF p.33 (printed p.25): "there is a high probability that a spouse would reconsider and accept a preexisting family ESI offer that had previously been declined."
- PDF p.33 (printed p.25): "The worker also could choose to enroll in Medicaid if eligible."
- PDF p.34 (printed p.26): "The probability of choosing that option declines if the worker is in good health. If none of the options is taken, the worker becomes uninsured."
- PDF p.34 (printed p.26): "results in roughly 1 percent of those enrolled dropping ESI coverage. That approximates the finding in the literature of roughly a –0.05 elasticity."
- PDF p.34 (printed p.26): "The employee portion of the premium is used (rather than the total premium) because it is assumed that if he dropped ESI coverage, he would retain only that portion as cash."
- PDF p.34 (printed p.26): "only about 1 percent of nonelderly people who are offered ESI are instead covered by nongroup insurance."

Medicaid / SCHIP
- PDF p.35 (printed p.27): "CBO estimates that about 23 percent of nonelderly people who are eligible for Medicaid or SCHIP have ESI coverage and that 2 percent have nongroup coverage."
- PDF p.35 (printed p.27): "Take-up of private coverage mirrors take-up as described above for the formerly uninsured, although it is reduced by one-quarter in the case of ESI and reduced somewhat more in the case of nongroup coverage"
- PDF p.35 (printed p.27): "The model treats take-up of private coverage by people who lose Medicaid or SCHIP coverage (for example, because of tightening eligibility) as similar to take-up for people who chose nongroup coverage after their employers withdraw coverage. Again, take-up is a function of health status and of the cost of the private premium, which is either the employee’s ESI premium (if that coverage is available) or the nongroup premium, whichever is less expensive."
- PDF p.35 (printed p.27): "That is, they would use Medicaid or SCHIP as backup insurance but would be induced to purchase private coverage if that possibility was removed."
- PDF p.35 (printed p.27): "Changes are modeled as though they occur instantaneously, but the model also allows the effects of policy changes to be phased in over the 10-year budget period."

Appendix A (elasticity conversion)
- PDF p.37 (printed p.29): "That parameter cannot be used directly in the type of model developed by the Congressional Budget Office (CBO) because a percentage increase in quantity cannot be applied to a firm that initially does not offer insurance in the base case"
- PDF p.37 (printed p.29): "Take-up rates are capped at 100 percent."

Appendix B (application)
- PDF p.39 (printed p.31): "About 60 percent of that amount would be used to subsidize insurance coverage for people who would have had coverage even without the subsidy."
- PDF p.41 (printed p.33): "Less than 10 percent of the subsidy outlay in the ESI scenario would be provided to otherwise uninsured individuals, compared with about 40 percent in the case of the nongroup subsidy."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| $130 billion | federal Medicaid+SCHIP spending on nonelderly low-income | 2007 | 1 | 9 | stated |
| about 44 million; just under 17 percent | uninsured under 65, point in time | 2008 | 1 | 9 | stated |
| just under 50 million; more than 18 percent | uninsured under 65 projected | 2017 | 1 | 9 | stated |
| 39 percent | share of uninsured in working families at 100-250% FPL | "Today" (2007) | 1 | 9 | stated |
| $109.5 billion; $102.9 billion | JCT income-tax expenditure, ESI exclusion; FICA exclusion | 2007 | 1 | 9 | stated |
| roughly 70,000; 4-month; 40-month | SIPP individuals; interview interval; panel length | SIPP 2001 panel | 4 | 12 | stated |
| over age 22 | families with children over this age split into separate HIUs | 2007 | 4 | 12 | stated |
| 3 percent; 1 percent; 1 percent | respondents reporting ESI+Medicaid; ESI single+dependent; ESI+TRICARE | May 2002 SIPP | 5 | 13 | stated |
| Nearly 80 percent; 51 percent; 88 percent | full-time workers offered and eligible: all; firms <25; firms >100 | base case | 5 | 13 | stated |
| 71 percent | nonelderly with access to ESI offer (own or as dependent) | base case | 5 | 13 | stated |
| 7 percent; 29 percent; 41 percent; 48 percent | uninsured among ESI-access; share without access; uninsured among no-access; public among no-access | base case | 6 | 14 | stated |
| 0.46; 2.8 | age-sex factor: children 2-17; 64-year-old males | 2007 | 8 | 16 | stated |
| 1.1; 1.7; 1.9; 5.9 | health factor vs excellent: very good, good, fair, poor (2004 MEPS) | 2004 MEPS | 8 | 16 | stated |
| 0.6; 1.9 | experience factor range | MEPS 2000-2001 | 8 | 16 | stated |
| about 0.8 to 1.2 | state cost factor range | NHEA 2000 | 8 | 16 | stated |
| 9 percent; 27 percent | ESI load: firms 100+; two-employee business | ARC 2003 | 9 | 17 | stated |
| roughly 10 percent | difference in relative plan value, 10th vs 90th percentile policy | base case | 9 | 17 | stated |
| about 29 percent | nongroup load share of premium | 2007 | 10 | 18 | stated |
| $2,900 | mean single nongroup premium | 2004 | 10 | 18 | stated |
| roughly $3,700; roughly 60 percent | mean ESI premium; nongroup relative plan value vs ESI | 2004 | 11 | 19 | stated |
| 2:1 | example health rating band | 2007 | 11 | 19 | stated |
| 5 percent | family nongroup discount per additional member | 2007 | 11 | 19 | stated |
| roughly $3,700 versus $5,200 | mean nongroup vs ESI single premium | 2008 | 11 | 19 | stated |
| 25 percent; $4,000; $1,000; $3,000; $750; $250 | tax example: marginal rate, total premium, employee share, employer share, savings | example | 12 | 20 | stated |
| about 85 percent | employees paying their share pre-tax | 2007 | 12 | 20 | stated |
| roughly 27 percent; 10 percent | net vs nominal premium: single ESI; nongroup | base case | 12 | 20 | stated |
| 283.4; 299.2; 322.7 | total noninstitutionalized population, millions | 2002; 2008; 2017 | 13 | 21 | stated |
| 39.4; 44.2; 49.7 (16; 17; 18 percent) | uninsured under 65, millions (percent of nonelderly) | 2002; 2008; 2017 | 13 | 21 | stated |
| 34.1; 37.1; 47.7 | population 65 and older, millions | 2002; 2008; 2017 | 13 | 21 | stated |
| 262.1 million | nonelderly population (299.2 - 37.1) | 2008 | 13 | 21 | derived (299.2 - 37.1) |
| 15.8 percent; 16.7 percent; 18.1 percent | uninsured share: 2002; 2017 without real premium growth; 2017 with | 2002-2017 | 14 | 22 | stated |
| about 89 million; 90 million; 93 million | ESI policyholders | 2003 (MEPS-IC); 2008; 2017 | 14 | 22 | stated |
| 37.6 (14.4%); 124.8 (47.6%) | ESI single; ESI family incl. dependents, millions | typical month 2008 | 15 | 23 | stated |
| 4.2 (1.6%); 6.0 (2.3%) | nongroup single; nongroup family, millions | 2008 | 15 | 23 | stated |
| 5.8 (2.2%); 42.1 (16.1%); 11.5 (4.4%) | Medicare; Medicaid and SCHIP; TRICARE, millions (nonelderly) | 2008 | 15 | 23 | stated |
| 44.2 (16.9%) | uninsured, millions | 2008 | 15 | 23 | stated |
| 105.5 percent | sum of Table 2 percentages (multiple coverage) | 2008 | 15 | 23 | derived (14.4+47.6+1.6+2.3+2.2+16.1+4.4+16.9) |
| 162.4 million; 62.0 percent | total ESI (37.6+124.8) and share of nonelderly | 2008 | 15 | 23 | derived (162.4/261.5, where 261.5 = 44.2/0.169) |
| Roughly 62 percent; about 17 percent | ESI share; uninsured share | 2008 | 15 | 23 | stated |
| –0.35 | elasticity of relative plan value w.r.t. unit price (avg) | 2007 | 16 | 24 | stated |
| 10 percent; 3.5 percent | premium increase; reduction in relative plan value | example | 16 | 24 | stated |
| –0.25; –1.14; 28.5 percent | ESI subsidy price change; "take-up elasticity of offer" for firms <25; new-offer probability | example | 17 | 25 | stated |
| one-quarter to one-half | outside-option effect on offers relative to direct ESI premium effect | 2007 | 17 | 25 | stated |
| 2.5 percent to 5 percent | ESI premium increase equivalent to a 10% nongroup premium cut | 2007 | 18 | 26 | stated |
| 27.7; 16.1; 25.3; 59.2; 128.2 | employees (millions): <25, 25-99, 100-999, 1,000+, All | 2008 | 18 | 26 | stated |
| 12.1 (43.9%); 11.4 (70.9%); 19.5 (77.2%); 50.6 (85.4%); 93.6 (73.0%) | offered and eligible, millions (percent), same size classes | 2008 | 18 | 26 | stated |
| -1.14; -0.38; -0.15; 0; -0.22 | elasticity of offer, by firm size (<25, 25-99, 100-999, 1,000+, All) | 2008 | 18 | 26 | stated |
| 10.8 (38.9%); 11.0 (68.2%); 19.2 (76.1%); 50.6 (85.4%); 91.6 (71.5%) | offered after a 10% employee premium increase, millions (percent) | 2008 | 18 | 26 | stated |
| -1.14; -0.38; -0.14; -0.21 | conventional elasticities implied by Table 3 percent columns (<25, 25-99, 100-999, All) | 2008 | 18 | 26 | derived ((38.9/43.9-1)/0.10; (68.2/70.9-1)/0.10; (76.1/77.2-1)/0.10; (71.5/73.0-1)/0.10) |
| -0.89 | Appendix A take-up elasticity for nonoffering firms <25 | 2008 | 18 | 26 | derived (-1.14 x 0.439/0.561, eq. A-2) |
| 50 percent; 10 percent; more than five times | nonlinear employer response example | 2007 | 19 | 27 | stated |
| about half | employer raises employee contribution by this share of a worker-paid ESI subsidy | 2007 | 20 | 28 | stated |
| 30 percent; 40 percent; 10 percent; 60 percent; 70 percent | single/family take-up example | example | 20 | 28 | stated |
| 25 percent: 2 to 6 percent; 50 percent: 4 to 20 percent | uninsured taking nongroup for a premium cut (literature) | literature | 21 | 29 | stated |
| 0.3; 0.15; 0.5; 2.6; 1.5 | coefficients in Expressions (1)-(3) | 2007 | 21 | 29 | stated (exponents read from PDF image) |
| 7.5% x IE; 15% x IE; 80% x IE | nongroup take-up prob. at 25%, 50%, 100% premium cut | 2007 | 21 | 29 | derived (0.3x0.25; 0.3x0.5 = 0.15+0; 0.15+0.5^2x2.6 = 0.80) |
| 15 percent; 35 percent; 65 percent | take-up reduction at premiums = 10%, 25%, 50% of income | 2007 | 22 | 30 | stated |
| 0.854; 0.650; 0.354 | (1 - Pnet/I)^1.5 at 0.10, 0.25, 0.50 (checks the stated 15/35/65) | 2007 | 22 | 30 | derived |
| Roughly 32 million; about 20 percent | no ESI access and not Medicaid/SCHIP eligible; share with nongroup at zero subsidy | 2008 | 22 | 30 | stated |
| about 20 to about 82 percent | Figure 2 curve from 0 to 100% subsidy (read from graph) | 2008 | 22 | 30 | derived (read off Figure 2 image; approximate) |
| 0.4; 0.2 | coefficients in Expression (4) (ESI take-up) | 2007 | 23 | 31 | stated (exponent read from PDF image) |
| just over 1; 8; 15; nearly 20 percent | literature take-up for a 25% employee premium cut | literature | 23 | 31 | stated |
| 80 percent | take-up among employees offered ESI | 2007 | 23 | 31 | stated |
| 11.25% x IE | ESI take-up at a 25% employee-premium cut, Expression (4) | 2007 | 23 | 31 | derived (0.4x0.25 + 0.2x0.0625) |
| at least 40 percent; 60 percent | remain uninsured at 100% employee subsidy; max take-up | 2007 | 24 | 32 | stated |
| 50 percent | take-up probability induced by a new ESI offer alone | 2007 | 24 | 32 | stated |
| Roughly 155 million | ESI access and not Medicaid/SCHIP eligible | 2008 | 25 | 33 | stated |
| about 92 to about 97 percent | Figure 3 curve, 0 to 100% subsidy of employee share (read from graph) | 2008 | 25 | 33 | derived (read off Figure 3 image; approximate) |
| 20 percent; $1,000; $1,200; $4,000; roughly 1 percent; –0.05 | ESI drop example and elasticity w.r.t. employee contribution | 2007 | 26 | 34 | stated |
| $2,000; $2,500; $1,500; 25 percent | switching example (employee contribution vs subsidized nongroup) | example | 26 | 34 | stated |
| about 1 percent | offered-ESI nonelderly covered instead by nongroup | base case | 26 | 34 | stated |
| about 23 percent; 2 percent | Medicaid/SCHIP eligibles with ESI; with nongroup | base case | 27 | 35 | stated |
| one-quarter | reduction in ESI take-up for Medicaid/SCHIP enrollees vs uninsured | 2007 | 27 | 35 | stated |
| 80 percent; 88 percent; 8-percentage-point; 20 percent; 40 percent [Reader: corrected from "0.88", printed as "88 percent"] | Appendix A worked example of take-up elasticity | example | 29 | 37 | stated |
| $1,000; $2,750; 90 percent; 200 percent; 250 percent | Budget Option 550-11 voucher: individual, family, max share, FPL limit, phase-out end | 2008 | 31 | 39 | stated |
| approximately 2 million; 2.2 million; 900,000; 200,000; more than 4 million; a little less than 2 million; 400,000 | nongroup voucher: net uninsured decline; uninsured to nongroup; lose ESI access; ESI to uninsured; nongroup rise; ESI fall; Medicaid/SCHIP to nongroup | 2008 | 31 | 39 | stated |
| $5.4 billion; 60 percent; $2.5 billion | voucher outlays; share to already-covered; revenue gain | 2008 | 31 | 39 | stated |
| 185.8; -0.9; 2.4 | people with ESI offer access (base; nongroup subsidy; ESI subsidy), millions | 2008 | 32 | 40 | stated |
| 161.4; 10.2; 42.1 | base ESI; nongroup; Medicaid and SCHIP, millions | 2008 | 32 | 40 | stated |
| -1.8; 4.3; -0.4 | nongroup-subsidy change: ESI; nongroup; Medicaid/SCHIP | 2008 | 32 | 40 | stated |
| 3.0; -0.1; -0.9 | ESI-subsidy change: ESI; nongroup; Medicaid/SCHIP | 2008 | 32 | 40 | stated |
| 5.4; 2.0; 2.5; 0.8; 2.1 | nongroup subsidy budget: subsidy, cost for previously uninsured, revenue gain, Medicaid savings, net cost ($B) | 2008 | 32 | 40 | stated |
| 23.6; 1.6; 4.0; 1.8; 17.8 | ESI subsidy budget, same rows ($B) | 2008 | 32 | 40 | stated |
| 2.4 million; 2 million; 3 million; 100,000; 900,000 | ESI voucher: gain ESI access; uninsured decline; ESI rise; nongroup fall; Medicaid/SCHIP to ESI | 2008 | 33 | 41 | stated |
| $15,000; $7,500 | proposed standard deduction, family; single (2008 dollars) | 2008 | 35 | 43 | stated |
| about 6.7 million; 7 million; about 1.3 million; about 1.5 million; about 6.3 million | Admin. 2008 proposal: uninsured decline; uninsured to nongroup; uninsured to ESI; ESI to uninsured; ESI to nongroup | 2010 | 35 | 43 | stated |
| 187.1; -8.7; 45.7; 162.5; 10.3; 43.2; -6.6; 13.6; -0.5 | Table C-1: ESI access base and change; uninsured base; ESI, nongroup, Medicaid/SCHIP base; changes | 2010 | 36 | 44 | stated |
| 323.2; 6.5; 312.8; 16.9 | subsidy cost; misc costs; revenue gain; net cost ($B, from JCT) | 2010 | 36 | 44 | stated |
| about 70 percent | deduction as subsidy share of premium for newly insured nongroup | 2010 | 36 | 44 | stated |
| roughly 15 percent | reduction in benefit generosity | 2010 | 37 | 45 | stated |

## (c) Methodology relevant to us

**Data and units.** SIPP 2001 panel, May 2002 reference month, Topical Module 5 for coverage, offer and eligibility, and health status (PDF p.12). Full-year income. MEPS spending hot-decked onto SIPP by age, sex, prior utilization and insurance status (PDF p.16 fn 3). TAXSIM marginal rates (PDF p.20). HIU = family members coverable by one family policy; children over 22 and three-generation families split out (PDF p.12). Our HIU rule is under 19 dependent, 19-25 separate HIUs that could join parents (`base_file/R/03_hiu.R:12-18`); HISIM2 rules are unpublished (D2). The 2007 rule is not a HISIM2 rule.

**Coverage counting.** Point in time (typical month); multiple coverage accepted as reported and not assigned a primary source, so Table 2 sums to 105.5% (derived). TRICARE is its own row (11.5M, 4.4%) in 2007, not folded into ESI as in CBO 62539. HISIM reports average monthly enrollment, while CBO's March baseline counts anyone enrolled one or more months in a fiscal year and includes the institutionalized (PDF p.22 fn 12). Medicaid underreporting is corrected upward (Davern, Klerman and Ziegenfuss), with offsetting reductions in uninsured and other coverage (PDF pp.21-22).

**Calibration.** Weights match Census population projections by age, sex, race; then uninsured and coverage-type estimates; real premium growth raises uninsured from 16.7% to 18.1% of nonelderly by 2017 (Chernew, Cutler and Keenan; PDF p.22). ESI policyholders anchored to MEPS-IC (89M in 2003). Incomes matched to CBO's national income baseline; spending to NHEA and the SOA Large Claims Data Set (PDF p.23).

**Employer offers (the 2007 offer model).** Not a utility model. For each firm, change in average employee premium x a firm-size-specific "elasticity of offer" gives a start/stop probability (PDF p.25). Table 3 elasticities: -1.14 (<25), -0.38 (25-99), -0.15 (100-999), 0 (1,000+), -0.22 overall (PDF p.26). The Table 3 percent columns imply these are conventional elasticities on the offering stock for a 10% premium increase (derived row). Appendix A converts literature elasticities into take-up elasticities for nonofferers via eps_t = eps x Q1/(1-Q1) (PDF p.37). But the p.25 text applies -1.14 directly to a nonoffering firm and calls it "the take-up elasticity". Under eq. A-2 that would be -0.89 (derived), giving 22.3% rather than 28.5%. CBO does not reconcile the two. Cross-price: changes in outside options (nongroup premiums, Medicaid/SCHIP eligibility) shift offers by one-quarter to one-half of the direct effect, nonlinearly (a 50% nongroup subsidy is more than 5x as potent as a 10% premium cut), and less for high-tax-rate firms and firms whose ESI is much cheaper than nongroup (PDF pp.25-27). Offer gains and drops are both modeled ("start or stop"). Synthetic firms: coworkers drawn from SIPP workers in the same firm size, region and offer status, stratified to NCS wage distributions and Economic Census firm-size detail. Firm sizes 100-999 and 1,000+ are random splits of SIPP's 100+ (PDF pp.14-15, p.26 note c).

**Employer contributions and wages.** Fixed total compensation; employers maximize combined subsidies. They shift employee contributions up when Medicaid eligibility rises (Gruber and McKnight 2003; Buchmueller et al. 2005), partly offset by a pool-retention motive; net effect "relatively small" (PDF pp.27-28). If a worker gets a direct ESI subsidy, the employee contribution rises by about half the subsidy (PDF p.28). When offers are dropped, wages rise by the employer cost in the long run, but that wage increase is NOT fed into take-up, only into federal tax revenue (PDF p.33).

**Individual take-up.** Reduced-form response functions, not a choice model:
- Uninsured to nongroup, premium cut ≤50%: 0.3 x %ΔP x IE (1). Above 50%: [0.15 + (%ΔP - 0.5)^2 x 2.6] x IE (2). IE = (1 - Pnet/I)^1.5 (3) (PDF p.29). The 100% point is anchored to "participation rates in free public programs" (PDF p.29), so the 2007 model's free-coverage take-up ceiling (0.80 x IE, derived) is a Medicaid-style participation rate.
- Uninsured with an existing ESI offer: (0.4 x %ΔP + 0.2 x %ΔP^2) x IE (4), on the employee share, with a maximum of 60% at a full subsidy (PDF pp.31-32). A new offer alone induces 50% take-up (PDF p.32).
- Subgroup adjustments: uninsured people who already pass up Medicaid or ESI respond less, as do parents whose children have public coverage (PDF p.31; Gruber and Poterba 1994 cited).
- ESI drops on contribution increases: elasticity about -0.05 (PDF p.34).
- ESI-to-nongroup switching uses the employee share as the price, because only that share comes back as cash (PDF p.34).
- Single vs family take-up are computed independently, and single = P(single) - P(family) (PDF p.28).

**Medicaid.** In 2007 HISIM, Medicaid expansions themselves are out of scope (PDF p.24). Medicaid/SCHIP enrollees switch to subsidized private coverage at three-quarters of the uninsured ESI response and less for nongroup (PDF p.35). People who lose Medicaid eligibility take up private coverage like workers whose employer drops coverage: a function of health status and the cheaper of the employee ESI share or nongroup premium; healthy people are less likely to buy (PDF pp.33-35). Uninsured eligibles who lose eligibility buy a little private coverage ("backup insurance" motive) (PDF p.35). CBO gives no Medicaid take-up rate among eligibles.

**Premiums and risk pooling.** ESI premium = firm-average expected spending (age-sex x health x experience x state x base) + firm-size load (9-27%) + state small-group rating compression + relative plan value (PDF pp.15-17). Nongroup = individual expected spending (no experience factor) + 29% load, compressed by state rating bands; community-rating states charge one premium (PDF pp.18-19). Relative plan value elasticity -0.35 (Gruber and Lettau) with larger values for small firms and low-income buyers (PDF p.24). All pre-ACA.

**Timing.** Static, instantaneous responses with an optional phase-in over the 10-year window (PDF p.35).

## (d) NOT STATED

- Whether the Table 3 elasticities are applied to drops by offering firms (conventional) and converted by eq. A-2 for nonofferers. The p.25 example applies -1.14 directly as a take-up elasticity, which conflicts with Appendix A (see (c)).
- The size-specific elasticities' sources by size class (only the three papers in fn 15 are cited, no mapping).
- The exact cross-price parameter within "one-quarter to one-half", and the functional form of the nonlinearity (only the 5x example).
- Medicaid take-up rates among eligibles; how Medicaid enrollment responds to eligibility changes (out of scope in 2007).
- The precise size of the Medicaid-related employer contribution response ("relatively small").
- Whether "about 23 percent of ... eligible for Medicaid or SCHIP have ESI coverage" counts duals (ESI plus Medicaid) or ESI-only eligibles.
- The magnitude of the Medicaid underreporting correction (no counts given).
- How the take-up probabilities are applied (random draw vs probability weights).
- Any definition of "other" coverage (CHAMPVA, VA, IHS do not appear; only TRICARE is named).
- The relationship between the 2007 functions and HISIM2 (the document predates HISIM2; it does not say which pieces carry over).

## (e) Conflicts or confirmations versus our plan and code

1. **Offer elasticities by firm size give a published external check for kappa (MEDIUM, Phase 4).** CBO 2007: offer elasticity w.r.t. premium -1.14 / -0.38 / -0.15 / 0 by size, -0.22 overall (PDF p.26). Outside options act at one-quarter to one-half of the direct effect (PDF pp.25-26), so a 10% cut in employees' nongroup premiums should lower offers by about 0.55-1.1% overall (derived: 0.22 x 2.5% to 5%), and much more in small firms. Larger subsidies act nonlinearly: more than 5x for a 50% subsidy vs a 10% cut (PDF p.27). We use one kappa for all sizes on a logistic in WTP (`choice_model/R/11_employer_offers.R:33-38`; kappa 2.45e-4 permanent, `00_params.R:14-15`; D12, D17, D19). Implied elasticity in our form: d ln P = (1 - P0) x kappa x dW. If a 10% premium rise cut per-worker net value by $1,000 (hypothetical $10,000 per-worker premium), that is about -0.27 x 2.45e-4 x 1,000 = -0.066, an elasticity near -0.66 (derived, illustrative only: our dW is a WTP change, not a premium change, and the premium is assumed). That is 3x CBO 2007's all-firm -0.22, but between its small-firm -1.14 and large-firm 0. Recommendation: run a diagnostic premium or tax-price shock (as the spec suggests CBO did with `shock = taxprice`, `hisim2_spec/02_employer_offers.md:369`) and report implied offer elasticities by our size class against Table 3. 57431 (Wave 2) already cites Gruber and Lettau (SYNTHESIS row 4n). The size gradient (large firms near 0) is a strong argument for size-specific kappa in Phase 4. No rerun now.

2. **Wages from dropped offers do not feed take-up (MEDIUM, Phase 4 ledger).** CBO 2007: long-run wage increase equals employer cost, "not incorporate[d] ... into its modeling of take-up"; it enters only federal tax revenue (PDF p.33). SYNTHESIS row 5 lists "whether wage feeds back into HISIM eligibility income" as NOT STATED for HISIM2. This is the first explicit CBO statement found, though from the 2007 model. It supports a Phase 4 design where pass-through wages enter the revenue ledger (NewPath Phase 4) but not PTC/Medicaid eligibility income. Still needs a HISIM2-era confirmation.

3. **Medicaid losers modeled like employer-drop losers, cheapest private option, health-dependent (MEDIUM, Phase 3 confirmation of structure).** CBO 2007: Medicaid losers take private coverage as a function of health and of the cheaper of the employee ESI share or nongroup premium (PDF p.35). Fallbacks after losing ESI include a spouse's previously declined offer (PDF p.33). Our Switch A puts losers back through the full choice model (D42, NewPath Phase 3), which already includes ESI (own and spouse) and the marketplace, so the structure agrees. Two details differ. (a) CBO 2007 adds a small "backup insurance" take-up even by uninsured eligibles who lose eligibility (PDF p.35). In our logit, removing the Medicaid alternative from an uninsured eligible redistributes its Medicaid probability to every alternative, so there is an analogous but uncalibrated effect (my inference). (b) CBO 2007 reduces private take-up when uninsured people have already passed up Medicaid or ESI (PDF p.31). No comparator changes. No rerun.

4. **Employer contribution response to Medicaid eligibility (MEDIUM, Phase 4).** CBO 2007 assumes employers raise employee contributions when employees' Medicaid eligibility rises, net "relatively small" (PDF pp.27-28). By symmetry, a Medicaid cut would lower contributions (my inference). Our ESI contributions are flat ($1,530/$7,260 per NewPath Phase 4 task 2, SYNTHESIS row 4e) and do not respond to policy. NewPath Phase 4 already plans symmetric offer gains for Medicaid cuts (NewPath line 150). A contribution response is not planned. Flag for the Phase 4 design (HISIM2's own treatment not checked here).

5. **Any-source, point-in-time counting confirmed back to 2007 (LOW-MEDIUM, confirmation of D35).** Table 2 sums to more than 100% "because of multiple coverage" (PDF p.23), and ESI+Medicaid dual reporters (3% of respondents) are kept (PDF p.13). This is consistent with D35's any-source headline and our NOW_ point-in-time coding (`base_file/R/02_coverage.R:1-8`). Note fn 12 (PDF p.22): HISIM counts average monthly enrollment, while CBO's Medicaid baseline counts anyone enrolled for one or more months in a fiscal year. Phase 3 comparators (61377, 61837) do not say which concept their "Medicaid coverage lost" uses (see p3_comparators.md). If they used the ever-enrolled concept, the loss counts would be larger than an average-month HISIM count (my inference). Unchanged scoring (D31a scores shares).

6. **Medicaid eligibles who hold ESI: 23% (LOW-MEDIUM, diagnostic for D36/D37b).** CBO 2007: about 23% of nonelderly Medicaid/SCHIP eligibles have ESI, 2% nongroup (PDF p.35); 3% of respondents report ESI+Medicaid (PDF p.13). Our base file imputes Medicaid onto every eligible ESI child (`base_file/R/09_medicaid_adjust.R:25-27`, per D36). The 2008, pre-ACA eligible population (mostly children and parents) is not comparable in level. But the statement that eligibles with ESI exist and can respond is the channel D36 says we lack. Diagnostic only.

7. **Nongroup take-up function as a coarse beta check (LOW).** CBO 2007's literature range: a 25% premium cut moves 2-6% of the uninsured to nongroup, a 50% cut 4-20% (PDF p.29). Model: 0.3 x %ΔP x IE (7.5% x IE at 25%, derived). The free-coverage ceiling (80% x IE, derived) is anchored to participation in free public programs. A diagnostic: apply a uniform 25% and 50% net-premium cut to our no-ESI-access, non-Medicaid-eligible uninsured and compare the take-up share with 2-6% and 4-20%. Pre-ACA underwritten market, 2004-2005 studies, so only an order-of-magnitude check on beta (D17). ESI take-up among uninsured offered workers has a 60% ceiling at a zero employee premium (PDF p.32), and 80% of offered employees take up (PDF p.31). Both are possible sanity checks on ESI shifters. No rerun.

8. **TRICARE is its own coverage line in 2007 (LOW).** 11.5M (4.4%) nonelderly with TRICARE in 2008 (PDF p.23). By 62539 (per D39b) CBO folds TRICARE into ESI. Our base file puts military in "other" (`base_file/R/02_coverage.R:21,37-43`). No new action beyond D39b; it shows CBO's categories changed over vintages.

9. **Offer concept matches (LOW, confirmation).** CBO 2007 counts as "offered" only workers whose employer offers and who are eligible ("chose not to be covered" or "other"), not "not eligible" or "denied" (PDF p.13). Our offer concept is holders plus eligible workers (`11_employer_offers.R:33-35`). Consistent.

10. **Institutionalized excluded (LOW, confirmation of D39a).** CBO 2007 excludes the institutionalized (PDF p.20) and notes they are in CBO's baseline but not in the model (PDF p.22 fn 12). Same structure as 62539's out-of-HISIM2 block (D39a).
