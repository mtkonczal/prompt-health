# CBO 57022: Estimating the Legal Status of Foreign-Born People (Working Paper 2021-02)

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/model_docs/2021-03_57022_legal_status_foreign_born_WP2021-02.pdf` (main checkout). 53 PDF pages. Page convention: printed page = PDF page minus 3 (PDF p.4 is printed p.1; front matter PDF pp.1-3 unnumbered or roman). Read in full from the raw-order text extract; PDF pages 30 (Figure 8), 32 (Table 3) and 36 (Figure 9) viewed as images. Authors Heinzel, Heller, Tawil; March 2021. Vintage: CPS ASEC 1998-2018 imputation, residual method 1982-2018, data accessed December 2019 (IPUMS-CPS v7.0, IPUMS-USA v10.0). It is the detailed write-up of the method in CBO's June 2020 report The Employment of Foreign-Born People (56357). The Hanson et al. 2023 appendix cites it as HISIM2's legal-status method (SYNTHESIS.md line 63).

Compared against: (i) CBO's released code `references/code_releases/github/legal-status-model/` (main checkout; README.md, docs/method.md, docs/version_notes.md, Stata `1_survey_data.do` lines 505-640, `2_tagging.do` lines 60-85 and 260-320, `input_datasets.do` lines 60-128; read only, nothing run); (ii) our `base_file/R/07_legal_status.R` (all), `base_file/R/legal_status/README.md` (all), `ls_tagging.R` (all), `ls_raking.R` (all), and `base_file/output/legal_status_checks.csv` / `legal_status_ohss_margins.csv`. Note: the task brief named `base_file/legal_status/`; the folder is `base_file/R/legal_status/`.

**Headline.** Our implementation translates CBO's 2026 GitHub model, which CBO itself describes as a revision of 57022 (`docs/version_notes.md` line 3). It is not 57022. The two share the tagging-then-adjust architecture but differ in the control totals (57022: CBO's own demographic residual count of people without legal status, by birthplace; GitHub/ours: OHSS stocks of lawfully present noncitizens), the adjustment cells (57022: 9 birth regions by year; ours: age x sex x 12 region/country margins), the weight adjustment (57022: immigrant undercount factors plus Census population estimates; GitHub: CBO's own CNIP population by status; ours: none), and several tagging rules (one of which, the Mexico/Central America relatives exception, is the opposite of what 57022 says CBO did). Which vintage HISIM2 used in the 2023-2026 baselines is NOT STATED here.

## (a) Verbatim quotes (methodological)

Overview and purpose
- PDF p.4 (printed p.1): "Of the 46 million foreign-born people who lived in the United States in 2018, the Congressional Budget Office estimates that 11 million were here illegally."
- PDF p.4 (printed p.1): "CBO used a demographic residual method to estimate the number of foreign-born people without legal status by year and country of birth. That method relied on the Census Bureau’s annual estimates of the number of foreign-born residents and the count by the Department of Homeland Security (DHS) of the annual inflows of people with legal status who entered the country throughout the year."
- PDF p.4 (printed p.1): "(Imputation is subject to error, and the imputations were used for statistical purposes only.) CBO first assigned legal status to foreign-born people in the CPS on the basis of their responses to survey questions that were indicative of legal status."
- PDF p.4 (printed p.1): "CBO estimated the probability that residents from particular regions had legal status and made adjustments to ensure that the counts from the CPS were consistent with the totals from the demographic residual method."
- PDF p.5 (printed p.2): "The analysis found that two choices had the most impact on CBO’s results: correcting for errors in survey data and modeling the length of time before people became lawful permanent residents (LPRs)."
- PDF p.7 (printed p.4): "To obtain a total count of people without legal status, CBO adapted the residual method initially developed by Warren and Passel. 11 To identify that population in the CPS ASEC, CBO employed a set of criteria similar to those Borjas used. 12"
- PDF p.7 (printed p.4): "However, based on those criteria, approximately two million more individuals were identified as people without legal status than the aggregate count found with the residual method. Moreover, the birthplaces of those two million individuals were not distributed randomly among countries or regions."
- PDF p.7 (printed p.4): "In CBO’s assessment, the residual method produced a more accurate estimate of the number of people without legal status because it incorporated all legal arrivals counted in administrative data, and some of those arrivals would not have been identifiable based on information collected in a survey."
- PDF p.7 (printed p.4): "CBO probabilistically assigned legal status to additional foreign-born people in the CPS ASEC on the basis of their country or region of birth and the data year. Lastly, for people from places of birth where the assignment criteria identify too many people with legal status compared with the residual method, CBO reweighted the sample of those with and without legal status so that the number of people from various birthplaces matched the number found using the residual method."
- PDF p.8 (printed p.5): "Probabilistic Assignment and Reweighting. CBO used probabilistic assignment to account for people who may have legal status but could not be identified as such from the information available; the agency then reweighted the survey data to align with the population totals by region calculated in the first step."

Residual method (control totals)
- PDF p.8 (printed p.5): "The agency first estimated the number of people without legal status in four major survey years (1990, 2000, 2010, and 2018) by subtracting the number of people with legal status from the total foreign-born population."
- PDF p.8 (printed p.5): "Therefore, in the sample period, CBO expected that anyone who arrived before 1982 would eventually be eligible for lawful permanent residency and assumed they had legal status."
- PDF p.9 (printed p.6): "Because naturalization does not represent a change in whether someone has legal status, or a flow into or out of the foreign-born population, naturalization was not measured separately in this model."
- PDF p.10 (printed p.7): "CBO ultimately estimated the total foreign-born population that arrived legally each year from 72 countries or regions."
- PDF p.11 (printed p.8): "in this paper lawful foreign-born arrivals were classified into four groups: new LPRs (which DHS calls “new arrivals”), refugees, affirmative asylees, and temporary residents."
- PDF p.12 (printed p.9): "Nonetheless, CBO treated the year asylum was granted as the year of arrival because data on the year of arrival were not available."
- PDF p.13 (printed p.10): "CBO considered foreign-born residents with certain nonimmigrant visas to be temporary residents, including temporary workers, students, exchange visitors, and their spouses and dependents. Entries of people with visas to visit for business or pleasure and transit aliens (people in continuous transit through the United States) were excluded from the analysis."
- PDF p.13 (printed p.10): "In CBO’s model, that person would be treated in the same way as someone who entered without legal status."
- PDF p.15 (printed p.12): "CBO estimated a 50 percent inflow rate for seasonal workers using information from the U.S. Citizenship and Immigration Services (USCIS)."
- PDF p.16 (printed p.13): "CBO’s estimated inflow rate was 35 percent from 1982 to 1999, declining linearly to 15 percent in 2018."
- PDF p.16 (printed p.13): "CBO estimated a 30 percent inflow rate for students using data from the Institute of International Education"
- PDF p.17 (printed p.14): "LPRs, refugees, and asylees were all treated as permanent arrivals."
- PDF p.17 (printed p.14): "Accordingly, CBO used a death rate of 5.7 deaths per 1,000 people in that population’s year of arrival, compared with 8.6 deaths per 1,000 people for the general population in 2017, for example. 24 As the cohort aged, death rates increased by 1 percent per year."
- PDF p.17 (printed p.14): "CBO assumed that the emigration rate was 3 percent in the first year of arrival, and that the rate fell to 1.9 percent after people had been in the country for 10 years."
- PDF p.18 (printed p.15): "On the basis of data from the SIPP about adjustments to LPR status, CBO posited that almost all temporary residents who exited the legal population did so within five years of entering the country."
- PDF p.19 (printed p.16): "who became LPRs in year t arrived 5 years before, in year t−5."
- PDF p.19 (printed p.16): "CBO estimated that, by 2018, people from India and China were waiting 14 years to adjust to LPR status."
- PDF p.20 (printed p.17): "The final overstay rate was DHS’s estimated average overstay rates by visa type, weighted by categories of visa entries."
- PDF p.20 (printed p.17): "Additionally, CBO only included 53 percent of student overstays in its analysis because information from DHS showed that many students who stayed after their temporary legal status expired left the United States within the calendar year."
- PDF p.21 (printed p.18): "CBO used the decennial census long form for 1990 and 2000 and used ACS data for 2010 and 2018."
- PDF p.21 (printed p.18): "CBO reweighted the census and ACS data to match the Census Bureau’s official population estimates."
- PDF p.22 (printed p.19): "Using counts of the number of people by year of entry, CBO applied an undercount rate of 6.3 percent to census data and a rate of 8.3 percent to ACS data in the year after new residents’ arrival, and decreased both rates by 10 percent for each additional year of residency."
- PDF p.22 (printed p.19): "For the census, Warren and Warren (2013) estimated an undercount rate of 10 percent for the population without legal status and 3 percent for the population with legal status. For the ACS, they estimated an undercount rate of 12.1 percent for the population without legal status and 5.3 percent for the population with legal status."
- PDF p.23 (printed p.20): "The average was 1.75. Therefore, CBO multiplied the estimate of arrivals in the 2018 ACS by 1.75 to estimate the total number of 2018 arrivals."
- PDF p.23 (printed p.20): "In the model, CBO used a three-year central moving average (the average of the current year, t, one year earlier, t−1, and one year later, t + 1) to estimate arrival by country and year."
- PDF p.25 (printed p.22): "In accordance with prior literature, CBO estimated that the population of those without legal status was zero in 1982."
- PDF p.25 (printed p.22): "CBO used a lower death rate for that group (3.9 deaths per 1,000 people) than it had used for foreign-born people with legal status (5.7 deaths per 1,000 people)."
- PDF p.26 (printed p.23): "of 3.2 percent in the first year after arrival, falling steadily to 2 percent by those people’s 10th year of residence and remaining constant thereafter."
- PDF p.26 (printed p.23): "CBO’s model treated people removed or granted defensive asylum in year t as though they had arrived in year t−1."
- PDF p.26 (printed p.23): "CBO modeled that change in status for people from five countries (Colombia, El Salvador, Guatemala,"
- PDF p.27 (printed p.24): "For example, of the population that entered in 1988 and later became LPRs, CBO estimated that half entered the United States on a nonimmigrant visa and became LPRs five years later, in 1993 (see Section 3.2.2.1). CBO estimated that the other half entered the country without legal status in 1988 and became LPRs as detailed in Table 2"

Survey data (CPS ASEC) and weight adjustments
- PDF p.28 (printed p.25): "The survey contained no direct indicators that would have enabled CBO to estimate which respondents did not have legal status. CBO imputed the legal status of all foreign-born individuals from 1998 through 2018."
- PDF p.28 (printed p.25): "Because the time series for this project was 20 years, CBO used the production files for all results, not the bridge file or research files that the Census Bureau released for 2017 and 2016 data, respectively."
- PDF p.29 (printed p.26): "Further, the CPS ASEC is the base dataset CBO uses for several other models."
- PDF p.29 (printed p.26): "CBO made two adjustments to data in the CPS ASEC. First, the agency reweighted population totals to match intercensal population estimates (through 2010) and postcensal population estimates (2011 and later)."
- PDF p.29 (printed p.26): "To compensate for undercounting, CBO modified the population-adjusted CPS ASEC weights for foreign-born people with and without legal status. It treated people without legal status who came from Mexico differently than those who came from other countries."
- PDF p.29 (printed p.26): "It held the undercount rates constant after 2014 because no estimates for recent years were available from the literature."
- PDF p.29 (printed p.26): "The intercensal and postcensal estimates are for the total population of the Unites States, whereas the CPS ASEC covers the civilian, noninstitutionalized population as well as members of the armed forces living in civilian housing on a military base or in a household not on a military base."
- PDF p.30 (printed p.27): "Another shortcoming was the significant difference between the counts of the foreign-born population in 2018 in the CPS and the counts in the ACS."
- PDF p.31 (printed p.28): "CBO’s first adjustment to the CPS ASEC data, reweighting the population totals, mitigated that concern."

Logical edits (tagging criteria)
- PDF p.31 (printed p.28): "CBO’s imputation procedure applied criteria sequentially; thus, the number of people estimated to be likely to have legal status on the basis of any one criterion was influenced by the order of the sequence."
- PDF p.32 (printed p.29): "Includes Social Security, Supplemental Security Income, Temporary Assistance for Needy Families, Medicare, and military health insurance."
- PDF p.32 (printed p.29): "Estimates reflect only the distribution of people assigned likely legal status on the basis of the sequential criteria and do not include the people assigned probabilistic legal status."
- PDF p.32 (printed p.29): "To reflect government policies, CBO modified four of the criteria Borjas used and added other criteria."
- PDF p.33 (printed p.30): "CBO’s criterion only assigned likely legal status to heads of households if they lived in public housing or received subsidized rent, not to all household members."
- PDF p.33 (printed p.30): "Third, for certain states and certain occupations, CBO did not assign likely legal status on the basis of occupational licensing because those states allowed for such licensing regardless of legal status."
- PDF p.33 (printed p.30): "Fourth, CBO did not assign likely legal status on the basis of Medicaid enrollment to people who had given birth in the past year or to a child living in a state with state"
- PDF p.33 (printed p.30): "California, Illinois, Oregon, New York, Massachusetts, Washington, and the District of Columbia use state funds to cover children without legal status, so CBO did not use that criterion for children in those locations."
- PDF p.33 (printed p.30): "One assigned legal status to workers who were likely to have been admitted to the United States under the H-1B program. CBO identified those people on the basis of certain occupations, levels of education, and lengths of stay."
- PDF p.33 (printed p.30): "CBO also added a criterion for people who arrived in the United States at age 60 or older because evidence indicated that very few unauthorized residents arrived at those ages."
- PDF p.33 (printed p.30): "Finally, CBO added a criterion to identify people who probably would have had legal status as refugees if, in the year that they arrived, the number of refugees admitted from their country of origin was at least double the number of arrivals from that country who were not refugees."
- PDF p.33 (printed p.30): "Other researchers do not impute legal status to household members of people from Mexico and Central America."
- PDF p.34 (printed p.31): "For that reason, CBO imputed legal status to spouses, children, and grandchildren of household heads with legal status."

Probabilistic assignment and reweighting
- PDF p.34 (printed p.31): "With probabilistic assignment, CBO randomly assigned legal status to a fraction of people who were not identified from the assignment criteria as being likely to have legal status. With reweighting, CBO matched the counts for those with and without legal status to the output from the demographic residual method."
- PDF p.34 (printed p.31): "CBO used probabilistic assignment for people from India, China, and the Philippines in every year from 1998 to 2018. It used reweighting for Mexico and Central America in every year from 1998 to 2018."
- PDF p.35 (printed p.32): "Those regions were Central America; Mexico; India, China, and the Philippines; Asia (excluding India, China, and the Philippines); Europe; Africa; Oceania; North America; and South America. CBO then assigned a random number between zero and one to all survey respondents. (Household members that arrived in the United States as a group were given the same random number to ensure that they would be kept together during probabilistic assignment.)"
- PDF p.35 (printed p.32): "If a respondent who was not assigned legal status during the imputation procedure received a random number greater than the calculated ratio described above, CBO assigned legal status to that respondent."
- PDF p.35 (printed p.32): "For those cohorts, CBO reweighted the populations with and without legal status so that they matched the totals produced by the demographic residual method for each place of birth."
- PDF p.35 (printed p.32): "There are small changes in the final results reported here relative to those in CBO (2020) because replicating the estimation led to slight differences in the random numbers generated."

Results and sensitivity
- PDF p.35 (printed p.32): "CBO estimated that the number of foreign-born people without legal status rose from 8.1 million in 1998 to 11.0 million in 2018."
- PDF p.36 (printed p.33): "The second line shows the size of the population without legal status after CBO adjusted the CPS ASEC data to make up for undercounting of the foreign-born population."
- PDF p.36 (printed p.33): "In recent years, the population totals from the imputation procedure were similar to the population totals from the demographic residual method."
- PDF p.36 (printed p.33): "Probabilistic assignment and reweighting had more effect on the estimated number of people without legal status than on the estimates of population characteristics by legal status."
- PDF p.39 (printed p.36): "CBO’s aggregate estimates of the foreign-born population by legal status and birth region are reliable, but its estimates for particular countries might be less reliable."
- PDF p.39 (printed p.36): "a 25 percent increase in the emigration rates for the populations with and without legal status would result in slightly more people without legal status, a 1.8 percent increase, in 2018."
- PDF p.40 (printed p.37): "Relative to CBO’s weighted-average approach, the flat rate of inflow for temporary residents resulted in fewer people without legal status in 2018, a 1.8 percent decrease"
- PDF p.43 (printed p.40): "The estimated number of people without legal status increased from 11.0 million to 11.9 million in 2018."
- PDF p.43 (printed p.40): "Those changes substantially affected CBO’s estimate, increasing it by 20 percent to 13.2 million in 2018."
- PDF p.45 (printed p.42): "Extending the period from entry to LPR status to 10 years substantially affected the estimates."
- PDF p.49 (printed p.46): "That last set of suppositions was one of the most influential: It greatly changed the estimated size of the population without legal status."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| 46 million; 11 million | foreign born; of whom without legal status | 2018 | 1 | 4 | stated |
| approximately two million | more people identified as without legal status by the criteria than by the residual method | 1998-2018 analysis | 4 | 7 | stated |
| 1982 through 2018 | years of residual-method estimates | | 5 | 8 | stated |
| 1990, 2000, 2010, and 2018 | major survey years | | 5 | 8 | stated |
| 72 | countries or regions in residual method | | 7 | 10 | stated |
| 50 percent | inflow rate, seasonal (H-2) workers | | 12 | 15 | stated |
| 35 percent; 15 percent | H-1B inflow rate 1982-1999, falling linearly to 2018 | 1982-2018 | 13 | 16 | stated |
| 30 percent | inflow rate, students | | 13 | 16 | stated |
| 0.281 to 0.347 | range of average temporary-resident inflow rate by country | 1998-2018 | 13 | 16 | stated |
| 5.7; 8.6 | deaths per 1,000: new permanent arrivals; general population (2017) | | 14 | 17 | stated |
| 1 percent | annual increase in cohort death rate | | 14 | 17 | stated |
| 3 percent; 1.9 percent | emigration rate, permanent arrivals: first year; after 10 years | | 14 | 17 | stated |
| five years | window within which almost all temporary residents exit the legal temporary population | | 15 | 18 | stated |
| t−5 | assumed arrival year of temporary residents becoming LPRs in year t | | 16 | 19 | stated |
| 150 percent; 50 percent | caps on projected adjustment value relative to previous year | | 16 | 19 | stated |
| 14 years | wait for India/China adjustment to LPR by 2018 | 2018 | 16 | 19 | stated |
| t+5 to t + 14 | China/India adjustment timeline, Table 1 | entry 1982-2018 | 17 | 20 | stated |
| 53 percent | share of student overstays counted | | 17 | 20 | stated |
| 10 | countries with own student overstay rates | | 17 | 20 | stated |
| 30 percent; four years | students in bachelor's programs; assumed exit after four years | | 18 | 21 | stated |
| 6.3 percent; 8.3 percent; 10 percent | undercount rate, census; ACS; annual decline per year of residence | | 19 | 22 | stated |
| 10 percent; 3 percent; 12.1 percent; 5.3 percent | Warren and Warren undercount, census without/with status; ACS without/with status | | 19 | 22 | stated |
| 1.75 | multiplier on 2018 ACS arrivals (avg. ratio t+1 to t survey, t = 2014-2017) | 2018 | 20 | 23 | stated |
| Nearly 3 million | people granted LPR under IRCA | | 22 | 25 | stated |
| 3.9 | deaths per 1,000, without legal status | | 22 | 25 | stated |
| 3.2 percent; 2 percent | emigration rate without legal status: first year; by 10th year | | 23 | 26 | stated |
| t + 10 to t + 15 | adjustment timeline, people without legal status from Colombia, El Salvador, Guatemala, Honduras, Mexico (Table 2) | entry 1982-2008 | 24 | 27 | stated |
| 1998 through 2018 | years of CPS ASEC imputation | | 25 | 28 | stated |
| 59; 9; 2; 1; 4; <1; 2; <1; 1; 7; 12; Negligible | % of those tagged, by criterion in Table 3 order (naturalized; pre-1982; veterans/armed forces/government; Cubans pre-2017; benefits; public housing heads; licensed; arrived 60+; H-1B-type; Medicaid; relatives; refugee countries) | 1998-2018 | 29 | 32 | stated |
| 12 | number of assignment criteria | | 28 | 31 | stated |
| 9 | regions for probabilistic assignment ratios (Central America; Mexico; India-China-Philippines; rest of Asia; Europe; Africa; Oceania; North America; South America) | 1998-2018 | 32 | 35 | derived (count of listed regions) |
| 8.1 million; 11.0 million | without legal status | 1998; 2018 | 32 | 35 | stated |
| about 10.5 million; about 11.2 million; about 11.0-11.1 million | Figure 9, 2018: survey criteria only; after undercount adjustment; after reweighting | 2018 | 33 | 36 | derived (read off Figure 9 chart; approximate) |
| about 1%; about 7%; about 4% | Figure 8, 2018 undercount rates: with legal status; without, not from Mexico; without, from Mexico | 2018 | 27 | 30 | derived (read off Figure 8 chart; approximate) |
| 25 percent; 50 percent; 1.8 percent | death-rate sensitivity (+25%/-50%, negligible); emigration +25% raises 2018 count by 1.8% | 2018 | 36 | 39 | stated |
| about 31 percent; 25 percent; 1.8 percent | average temp inflow rate; flat-rate alternative; resulting 2018 decrease | 2018 | 37 | 40 | stated |
| 11.0 million to 11.9 million | 2018 count if undercount rates do not decline with residence | 2018 | 40 | 43 | stated |
| 20 percent; 10 percent; 20 percent; 13.2 million | high undercount alternative (ACS; census); resulting increase; level | 2018 | 40 | 43 | stated |
| four years; six years; 10 years | temp-to-LPR timeline sensitivities | | 42 | 45 | stated |
| 5 years, 10 years, or 16 years | alternative arrival lags for people without status becoming LPRs | | 42 | 45 | stated |

## (c) Methodology relevant to us

**Data.** CPS ASEC 1998-2018 (IPUMS-CPS production files, not the 2017 bridge or 2016 research files) for the imputation (PDF p.28). Decennial census long form 1990/2000 and ACS 2010/2018 plus DHS Yearbook flows for the residual totals (PDF pp.11, 21).

**Step 1, control totals (residual method).** Stock of foreign born by country (72 cells) and year of arrival from census/ACS, reweighted to Census population estimates, inflated for undercount (6.3% census, 8.3% ACS in the first year, declining 10% per year of residence), smoothed for heaping, minus legal arrivals since 1982 net of death, emigration, overstays and adjustments. The unauthorized stock is built forward from zero in 1982 (PDF pp.8, 21-28). Everyone who arrived before 1982 is legal (IRCA).

**Step 2, CPS weight adjustments.** CPS weights are first raked to intercensal (to 2010) or postcensal (2011+) population totals, then foreign-born weights are inflated by status-specific undercount rates that differ for Mexican-born people without status; rates from the literature (late 1990s to 2014), held constant after 2014 (PDF p.29, Figure 8 on p.30). From Figure 8 (my reading of the chart), the 2018 rates are small: roughly 1% with status, 7% without status not from Mexico, 4% Mexican without status.

**Step 3, logical edits.** 12 sequential criteria (Table 3, PDF p.32): naturalized citizens (all of them, 59% of tags); arrivals before 1982; veterans, armed forces, government workers; Cubans arriving before 2017; Social Security, SSI, TANF, Medicare or military health insurance; household heads in public housing or with subsidized rent (heads only, PDF p.33); licensed occupations except where states license regardless of status (California given as example); arrived at 60+; H-1B-type workers (occupation, education, length of stay); Medicaid, except recent births and children in the 7 state-funded jurisdictions; spouses, children, grandchildren of heads with legal status, explicitly including Mexico and Central America (PDF pp.33-34); refugee-dominant country-years (refugees at least double non-refugee arrivals).

**Step 4, imputation model.** Not a regression. For each of 9 regions and each year, CBO forms the ratio of the residual-method unauthorized count to the untagged ("potentially without legal status") count. Untagged respondents get a uniform draw (shared by household members who arrived together); those whose draw exceeds the ratio are assigned legal status (PDF pp.34-35). This is used where criteria under-tag (India, China, Philippines in every year).

**Step 5, reweighting.** Where the ratio exceeds one after step 4 (over-tagging; Mexico and Central America every year), the weights of the with- and without-status populations are rescaled to match the residual totals by place of birth (PDF p.35). After this, the CPS unauthorized count equals the residual aggregate (PDF p.36). Note that 57022 reweights; it does not move tagged people to "without status".

**Results.** 8.1M (1998) to 11.0M (2018) without legal status (PDF p.35). The level is most sensitive to the undercount correction (up to 13.2M under a 20%/10% undercount) and to assumptions on how long unauthorized immigrants wait before becoming LPRs (PDF pp.43-49). Population concept: residual totals refer to the total resident population; CBO notes the mismatch with the CPS civilian noninstitutionalized universe and accepts it (PDF p.29 fn 44).

**What CBO's GitHub model changes (from `docs/version_notes.md`, not from 57022).** OHSS stocks of LPRs and INA nonimmigrants plus annual refugee and asylee flows replace the residual method (lines 16-20); probabilities by age group, sex and country/region, computed only for noncitizens (lines 21-22); survey reweighted to CBO's population estimates by age, sex and immigration status instead of undercount factors (line 7); housing criterion unavailable in ACS; student criterion added; parolee exceptions added to Medicaid and benefits criteria; government workers must be currently employed or have held their last job in the U.S.; licensed-occupation list updated (lines 9-14); split records instead of a single draw (line 26). Two GitHub features are absent from version_notes and contradict 57022: (1) the relatives criterion excludes post-2000 arrivals from Mexico, El Salvador, Guatemala and Honduras (`2_tagging.do` lines 271-272, 299); (2) naturalized citizens who arrived within 5 years are not tagged (`2_tagging.do` lines 68-76), and naturalized-citizen weights are scaled to the ACS count times 0.935 (`input_datasets.do` lines 122-123; `1_survey_data.do` lines 538-562). version_notes line 10 also says the prior model tagged relatives of housing-assistance householders, which conflicts with 57022 PDF p.33 ("not to all household members").

## (d) NOT STATED

- Which vintage (57022 residual-method or the OHSS-based GitHub revision) HISIM2 used for any given baseline (2023-2026). 57022 says the CPS ASEC "is the base dataset CBO uses for several other models" (PDF p.29) but never names HISIM2.
- Any split of "with legal status" into naturalized, LPR, refugee/asylee, temporary, DACA, TPS or parolee. Program eligibility (five-year bar, the 2025 reconciliation act's narrowing) needs this; 57022 gives none.
- The H-1B occupation list, education threshold and length-of-stay rule, and the licensed-occupation list (deferred to CBO 2020, 56357, pp.22-24).
- The undercount factor values by year (only Figure 8's chart) and the exact CPS reweighting targets.
- How residual totals for the total resident population are converted to the CPS civilian noninstitutionalized universe (acknowledged mismatch, not resolved, PDF p.29).
- Age or sex structure of the unauthorized population; the control totals are by birthplace only.
- What "household members that arrived ... as a group" means operationally (same arrival year? same household?).
- Projection of the unauthorized population forward (for HISIM2's 10-year window).
- How children born in the U.S. to unauthorized parents (citizens) are handled for family eligibility; not discussed.

## (e) Conflicts or confirmations versus our plan and code

1. **Our 3.1M shortfall versus CBO 13.1M is not mostly an undercount correction of the 57022 type.** CBO (57022): undercount adjustment is applied to CPS weights by status (PDF p.29); in 2018 the survey-only count was about 10.5M, the undercount-adjusted count about 11.2M, and the final count 11.0M (my reading of Figure 9, PDF p.36), and the 2018 undercount rates are small (Figure 8, PDF p.30). We: no weight adjustment (`07_legal_status.R:60-64`); README attributes the gap mostly to CBO's reweighting to its immigrant projections (`legal_status/README.md:72`, `:109`; PROGRESS_PLAN.md line 345; base_file/README.md line 125); checks CSV note says "CBO's level includes its adjustment for CPS undercount of immigrants". The reweighting attribution is right (CBO's GitHub code rescales to its CNIP by status, `1_survey_data.do` lines 564-637), but 57022 suggests a survey undercount correction moves the count by well under 1M. My inference: most of the 2023 gap reflects CBO's demographic estimate of the OFN stock (which counts parolees and people awaiting immigration court as OFN, `docs/method.md` lines 21-24), plus 2022-2023 inflows, not survey coverage per se. Recommend rewording the README and checks note; no rerun. Bears on D4 (reweighting interacts with legal status). **MEDIUM.**

2. **Relatives criterion: we exclude post-2000 arrivals from Mexico and the Northern Triangle; 57022 says CBO did not.** CBO (57022, PDF pp.33-34): other researchers skip household members from Mexico and Central America, "For that reason, CBO imputed legal status to spouses, children, and grandchildren of household heads with legal status." We follow the GitHub code (`ls_tagging.R:255-267`, exception at `:264`). The GitHub version notes do not list this change. Effect: fewer Mexican/Central American relatives tagged, so more of them enter the raked pool. Rule 12 is the largest non-citizenship tagging reason in our run (3.72M first-reason, checks CSV). Keep (it is CBO's current code) but document it as a 57022 departure. **MEDIUM.**

3. **Household members draw independently in our code; 57022 kept arrival groups together.** CBO (PDF p.35): household members who arrived as a group share one random number. We draw `u_status` per person in pid order (`07_legal_status.R:52-54`, applied at `:88`). The GitHub model splits records instead of drawing, so it has no rule here. Independent draws create mixed-status households (for example, a foreign-born parent and foreign-born child in the same household with different statuses) at rates 57022 would not produce. This matters for HIU-level Medicaid/PTC eligibility and for families' alternatives. Aggregates are unaffected (`p_lawful` gives exact expected counts). Fix candidate: draw once per household x entry year (or per HIU) among untagged members. **MEDIUM** (Phase 3 Medicaid-loss population includes immigrant families; not a recorded decision).

4. **Naturalized citizens can be drawn not lawfully present in our file; in 57022 every naturalized citizen is legal.** CBO (57022, Table 3 PDF p.32; PDF p.9): naturalized citizens are tagged (59% of tags) and naturalization does not change legal status. We follow GitHub: naturalized within 5 years are not auto-tagged (`ls_tagging.R:181-185`), and tagged people in over-tagged cells, naturalized citizens included, get `p_lawful` below 1 (`ls_raking.R:102`; README lines 84-88). Result: 0.33M self-reported naturalized citizens drawn as OFN (checks CSV). For HISIM2 eligibility this treats a self-reported citizen as ineligible for Medicaid and PTCs. Also 57022 reweights in over-tagged cells rather than reclassifying tagged people. **MEDIUM.**

5. **Control totals and cells differ by design (GitHub, not 57022).** CBO (57022, PDF pp.34-35): ratios from the residual-method unauthorized count by 9 regions and year; reweighting by place of birth. We: OHSS lawfully present noncitizens (LPRs Jan 2025 13.05M, INA FY2024 3.60M, refugee and asylee FY2024 flows) as the control, raked on age x sex x 12 region/country margins (`ls_raking.R:19-51, 57-80`; README lines 43-45, 57-61). The South America over-tagging (tagged 1.31M vs OHSS 1.05M, margins CSV) is a GitHub-method artifact that 57022's birthplace reweighting would also face but would resolve by reweighting. Confirmation that we match CBO's current code; documented departures 2-9 in our README are departures from the GitHub code, not from 57022. **LOW.**

6. **Housing relatives (rule 13) contradicts 57022.** CBO (57022, PDF p.33): heads only, "not to all household members." We tag spouses/children/grandchildren of householders in assisted housing (`ls_tagging.R:269-273`), following GitHub; version_notes line 10 says the prior model did this too, which conflicts with 57022's text. Small: 0.04M first-reason (checks CSV). **LOW.**

7. **Cuban rule.** CBO (57022, Table 3 PDF p.32; PDF pp.32-33): Cubans arriving before 2017. We add "more than 2 years before the survey" (`ls_tagging.R:195-197`, from GitHub). 0.50M first-reason on the second Cuban rule (checks CSV). The Cuban Adjustment Act wait cited by 57022 is one year; ours is more than two. **LOW.**

8. **Medicaid and licensing exceptions confirmed and extended.** CBO (PDF p.33): Medicaid exceptions for recent births and children in CA, IL, OR, NY, MA, WA, DC; licensing exceptions where states license regardless of status. We have the same 7 jurisdictions with entry-year cutoffs (`ls_tagging.R:232-237`) plus parolee exceptions (`:238-245`) and licensing exclusions for CA and some occupations in SD, UT, WV, NV (`:105-110`). Confirmation. **LOW.**

9. **Years.** 57022 imputes 1998-2018 CPS. We impute the 2026 ASEC with OHSS 2024-2025 stocks (`07_legal_status.R:26, 33-36`; README line 73). 57022's undercount rates are frozen at 2014 and its control totals end in 2018, so 57022 itself cannot be applied to 2026 without CBO's later demographic estimates. Confirms the choice of the GitHub vintage. **LOW.**

10. **Cross-check from 57020 (same reading wave).** CBO 57020 (PDF p.35) puts the uninsured not lawfully present at 4.0M (13% of the uninsured) in 2019. Our drawn uninsured under-65 OFN count is 4.51M in 2026 (checks CSV). Same order of magnitude despite our lower total OFN count. **LOW.**
