# CBO letter (pub. 61734), The Estimated Effects of Enacting Selected Health Coverage Policies on the Federal Budget and on the Number of People With Health Insurance (Swagel to Schumer, Sanders, Merkley, Wyden; September 18, 2025)

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/cost_estimates/2025-09_61734_selected_health_coverage_policies.pdf` (14 PDF pages; extract shows a blank 15th form feed). Data workbook alongside: `references/cost_estimates/2025-09_61734_selected_health_coverage_policies_data.xlsx` (sheets Contents, Table 1, Table 2; read with python3 -I and openpyxl). Text extracts: `references/text_extracts/2025-09_61734_selected_health_coverage_policies.txt` and the raw-order extract. Read in full; Tables 1 and 2 (PDF pp. 13-14) also read as page images. Draft by Wave 3 subagent, 2026-11-28.

**Page convention:** printed page = PDF page (PDF p1 is unnumbered letterhead; PDF p2 carries "Page 2", and so on through "Page 14").

**Vintage/baseline:** "CBO's baseline projections updated to reflect administrative actions and legislation enacted through August 22, 2025" (p2), i.e. a post-P.L. 119-21 baseline in which the enhanced credit expires after 2025. Assumed enactment September 30, 2025 (p1). Coverage in calendar years, budget in fiscal years (p2 fn 2). Immigration counts use the January 2025 Demographic Outlook and actions through April 10, 2025 (p9).

**Workbook check:** every Table 1 and Table 2 value in the workbook (Table 1!F10:Q30, Table 2!F9:O15) equals the printed PDF table after rounding floating-point noise (e.g. Table 1!I18 = 4109.999999999999 for printed 4,110). The workbook contains no data beyond the two printed tables: **no coverage-by-source breakdown, no premiums, no gross PTC.**

## (a) Verbatim quotes (methodological)

Scope, baseline, conventions
- PDF p.1 (printed p.1): "would occur if the following changes to current law were enacted on September 30, 2025:"
- PDF p.2 (printed p.2): "CBO and the staff of the Joint Committee on Taxation (JCT) estimate that each policy would increase federal deficits over the 2026–2035 period relative to CBO’s baseline projections updated to reflect administrative actions and legislation enacted through August 22, 2025 (see Table 1)."
- PDF p.2 (printed p.2): "All years referred to in describing estimates of federal deficits are federal fiscal years, which run from October 1 to September 30 and are designated by the calendar year in which they end. All years referred to in describing estimates of health insurance premiums and health insurance coverage are calendar years."
- PDF p.2 (printed p.2): "The maximum credit is calculated as the difference between the benchmark premium (the premium for the second-lowest-cost silver plan available in a region) and a maximum household contribution, which is set at a percentage of household income, adjusted over time."
- PDF p.2 (printed p.2): "That percentage is adjusted annually to reflect the growth in premiums relative to income."

Permanent enhanced PTC (HISIM2)
- PDF p.3 (printed p.3): "Using HISIM2, CBO’s health insurance simulation model, the agency estimates that the number of people with health insurance would increase by 3.6 million in 2030 and by 3.8 million in 2035."
- PDF p.3 (printed p.3): "CBO also estimates that gross premiums for benchmark plans in the marketplaces would be 7.6 percent lower, on average, in each year from 2026 to 2035, relative to baseline projections. (The premium estimates reflect the amount before the tax credit is applied.)"
- PDF p.3 (printed p.3): "The estimated decline in benchmark premiums is the result of the expectation that people enrolling in the marketplaces would be healthier on average if the expanded premium tax credit were extended."
- PDF p.3 (printed p.3): "If the permanent expansion were enacted on September 30, 2025, CBO estimates, premiums for the 2026 plan year would be 2.4 percent lower than baseline projections. That estimate is less than the average effect of 7.6 percent over the next decade, in part, because it accounts for a 50 percent probability that 2026 premiums would not be adjusted to account for expected"
- PDF p.4 (printed p.4): "changes in risk pools because the assumed enactment date is later than insurers typically set their premiums."
- PDF p.4 (printed p.4): "First, in CBO’s estimates, the likelihood that gross premiums for 2026 would be adjusted downward would fall to zero after the start of open enrollment."
- PDF p.4 (printed p.4): "Second, the estimates would reflect a smaller likelihood that enrollees will see net premiums that incorporate the expanded credit structure at the time they select their marketplace plan (the net premium is the amount of the premium after accounting for the tax credit)."
- PDF p.4 (printed p.4): "CBO estimates that an enactment date later than September 30 would result in lower costs to the federal government and smaller increases in 2026 enrollment than those presented here."

Nullify the June 2025 rule
- PDF p.4 (printed p.4): "In keeping with usual practice, CBO assumes a two-year delay in baseline projections that are under district court review."
- PDF p.5 (printed p.5): "In the discussion below, each estimate for a provision of the final rule accounts for any interactions with the provisions that precede it in that discussion. The isolated effects—on deficits or on coverage—of nullifying any single provision would differ from the amounts presented here."
- PDF p.5 (printed p.5): "Based on an analysis of the actuarial value of nongroup and small-group health insurance offerings when narrower standards are in place, CBO estimates that nullifying the provision would increase the benchmark premium in the marketplaces by 2.0 percent in 2035 because the share of medical expenses paid by the insurer also would rise."
- PDF p.5 (printed p.5): "Those increases would raise the costs of the premium tax credit and, to a lesser extent, shift employees’ compensation from taxable wages to tax-favored health insurance."
- PDF p.5 (printed p.5): "The June 2025 rule permanently revised the measure of premium growth used to calculate employer mandate penalties, the maximum annual limits on cost sharing, and the percentage of income that enrollees pay before they can claim the"
- PDF p.6 (printed p.6): "Starting in 2026, the Department of Health and Human Services will use projections of private health insurance premiums from the National Health Expenditure Accounts (NHEA) excluding Medicare Supplement Insurance (known as Medigap insurance). If the final rule were nullified, NHEA projections for employment-based coverage would be used to measure changes in premiums."
- PDF p.6 (printed p.6): "The NHEA projections for private health insurance premiums (excluding Medigap) rose by about 67 percent over the 2013–2025 period—the period used to determine the premium adjustment percentage for 2026. A 60 percent increase was estimated for premiums for employment-based coverage over the same period."
- PDF p.6 (printed p.6): "Because premiums rose more slowly for employment-based coverage than for private health insurance, nullifying the provision would reduce out-of-pocket contributions, notably for the amounts enrollees must pay before they can claim the premium tax credit."
- PDF p.6 (printed p.6): "CBO and JCT estimate two effects of those lower contributions: First, when the required contribution declines, enrollees would receive a slightly larger premium tax credit. Second, that larger credit would lead some people to newly enroll in marketplace coverage."
- PDF p.6 (printed p.6): "On the basis of historical enrollment data and administrative data about inconsistencies in information provided on applications, CBO and JCT estimate that nullifying those provisions would increase deficits by $5.5 billion over the 2026–2035 period."
- PDF p.7 (printed p.7): "CBO assumes that those provisions will never be implemented because they are applicable only through the 2026 plan year."
- PDF p.7 (printed p.7): "Under the new law, beginning in 2026, there would effectively be no enrollment in the special enrollment period for people whose income is at or below 150 percent of the FPL."

Repeal P.L. 119-21 marketplace sections
- PDF p.8 (printed p.8): "In the discussion below, each estimate for a provision accounts for any interactions with the provisions that precede it in that discussion."
- PDF p.8 (printed p.8): "To estimate the effects of repealing section 71301 on marketplace enrollment, CBO first considered how many people in the population meet those immigration criteria based on data from U.S. Citizenship and Immigration Services and the Department of State and adjusted those data to reflect CBO’s"
- PDF p.9 (printed p.9): "Estimated take-up rates for the premium tax credit reflect CBO’s expectation that recent immigrants participate in federal benefit programs to a lesser extent than similarly situated nonimmigrants."
- PDF p.9 (printed p.9): "Using administrative data on the income of marketplace enrollees at the time of enrollment, and after accounting for the effects of repealing section 71301,"
- PDF p.10 (printed p.10): "In CBO’s assessment, enacting section 71304 effectively eliminated enrollment through such a special enrollment period because people who enroll would otherwise claim a large premium tax credit and because the special enrollment period is specifically tied to eligibility for the advance premium tax credit."
- PDF p.10 (printed p.10): "Beginning in 2028, section 71303 effectively will require people to actively affirm certain eligibility information to claim the advance premium tax credit when they apply for insurance."
- PDF p.10 (printed p.10): "If the section was repealed, people could be automatically reenrolled in coverage and could reconcile previous advance payments every two years instead of annually."
- PDF p.10 (printed p.10): "On the basis of administrative data on enrollment and inconsistencies in information provided on applications, as well as the literature on automatic reenrollment, CBO and JCT estimate that repealing section 71303 would increase deficits by $54.9 billion over the 2026–2035 period."
- PDF p.11 (printed p.11): "Using historical data on those repayments, JCT estimates that repealing section 71305 would increase deficits by $19.3 billion over the 2026–2035 period"

Uncertainty
- PDF p.11 (printed p.11): "The way that people make decisions about enrollment in health insurance, along with the roles of insurance brokers and other intermediaries, may differ from the past."
- PDF p.11 (printed p.11): "CBO developed its baseline projections to reflect its assessment that people in those circumstances will not be required to pay gross premiums but that it is more likely that enrollments will be paused until the process is complete."
- PDF p.13 (printed p.13): "Off-budget effects would come from changes in Social Security revenues."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| $350 billion; 3.8 million | deficit 2026-2035; insured increase 2035 (permanent ePTC, rounded) | FY2026-2035; CY2035 | 1 | 1 | stated |
| $40 billion; 300,000 | deficit; insured 2035 (nullify June 2025 rule) | FY2026-2035; CY2035 | 2 | 2 | stated |
| $272 billion; 2.9 million | deficit; insured 2035 (repeal P.L. 119-21 marketplace sections) | FY2026-2035; CY2035 | 2 | 2 | stated |
| August 22, 2025 | baseline cutoff for legislation and administrative actions | 2025 | 2 | 2 | stated |
| 100 percent; 400 percent | FPL bounds of original PTC eligibility | pre-2021 | 3 | 3 | stated |
| $349.8 billion | deficit, permanent ePTC | FY2026-2035 | 3 | 3 | stated |
| 3.6 million (2030); 3.8 million (2035) | insured increase, permanent ePTC (HISIM2) | CY | 3 | 3 | stated |
| 7.6 percent | benchmark gross premium lower, average of each year 2026-2035 | CY2026-2035 | 3 | 3 | stated |
| 2.4 percent; 50 percent | 2026 benchmark premium lower; probability 2026 premiums not re-set | CY2026 | 3 | 3 | stated |
| November 1, 2025 | start of 2026 open enrollment in most marketplaces | 2025 | 4 | 4 | stated |
| $40.3 billion; 200,000 (2030); 300,000 (2035) | deficit; insured, nullify June 2025 rule | FY2026-2035; CY | 4 | 4 | stated |
| minus-2 to plus-2; minus-4 to plus-2 | AV de minimis range in percentage points, if nullified vs current law | permanent | 5 | 5 | stated |
| 2.0 percent; 0.7 percent | benchmark premium increase; small-group premium increase (AV nullification) | 2035 | 5 | 5 | stated |
| $20.1 billion | deficit, AV-range nullification (coverage unaffected; delay through 2027) | FY2026-2035 | 5 | 5 | stated |
| about 67 percent; 60 percent | NHEA private premium growth (ex Medigap); ESI premium growth, 2013-2025 | PAP for 2026 | 6 | 6 | stated |
| 0.958 | implied index ratio 1.60/1.67 (D21 uses CMS 1.6002/1.6727 = 0.95667) | 2026 | 6 | 6 | derived (1.60/1.67) |
| $14.4 billion; 200,000 | deficit; insured 2035, premium adjustment methodology | FY2026-2035; CY2035 | 6 | 6 | stated |
| $5.5 billion; 100,000 | deficit; insured 2035, eligibility and enrollment provisions | FY2026-2035; CY2035 | 6 | 6 | stated |
| November 1; December 31; nine weeks; January 15 | OE window under rule from 2027; end date if nullified | 2027+ | 6 | 6 | stated |
| 60-day; 90-day | income-inconsistency extension ended; resolution period | permanent | 7 | 7 | stated |
| 95 percent | share of net premium that must be paid (2026 only) | 2026 | 7 | 7 | stated |
| 150 percent | FPL threshold of the low-income SEP (codified in P.L. 119-21) | 2026+ | 7 | 7 | stated |
| $0.3 billion | deficit, remaining provisions; coverage unaffected 2035 | FY2026-2035 | 8 | 8 | stated |
| $271.9 billion; 2.8 million (2030); 2.9 million (2035) | deficit; insured, repeal sections 71301-71305 | FY2026-2035; CY | 8 | 8 | stated |
| $91.4 billion; 1.0 million | deficit; insured 2035, repeal sec. 71301 (first in sequence) | FY2026-2035; CY2035 | 9 | 9 | stated |
| $27.3 billion; 200,000 | deficit; insured 2035, repeal sec. 71302 (after 71301) | FY2026-2035; CY2035 | 10 | 10 | stated |
| $79.0 billion; 800,000 | deficit; insured 2035, repeal sec. 71304 (income SEP) | FY2026-2035; CY2035 | 10 | 10 | stated |
| $54.9 billion; 900,000 | deficit; insured 2035, repeal sec. 71303 (verification, auto-reenrollment) | FY2026-2035; CY2035 | 10 | 10 | stated |
| $19.3 billion; less than 100,000 | deficit; insured 2035, repeal sec. 71305 (repayment limits, JCT) | FY2026-2035; CY2035 | 11 | 11 | stated |
| 24,639; 26,266; 24,098; 26,598; 28,304; 29,869; 31,999; 33,470; 34,745; 35,714; 129,905; 295,702 | $ millions, outlays, permanent ePTC, FY2026...FY2035, 2026-2030, 2026-2035 | FY | 13 | 13 | stated |
| 1,222; -5,653; -6,284; -4,556; -4,510; -5,251; -6,755; -6,815; -7,299; -8,208; -19,781; -54,109 | $ millions, revenues, permanent ePTC, same columns | FY | 13 | 13 | stated |
| 23,417; 31,919; 30,382; 31,154; 32,814; 35,120; 38,754; 40,285; 42,044; 43,922; 149,686; 349,811 | $ millions, net deficit, permanent ePTC | FY | 13 | 13 | stated |
| 23,898; 33,813; 33,233; 34,788; 37,329; 40,106; 43,943; 45,813; 47,979; 50,152; 163,061; 391,054 | $ millions, on-budget deficit, permanent ePTC | FY | 13 | 13 | stated |
| -481; -1,894; -2,851; -3,634; -4,515; -4,986; -5,189; -5,528; -5,935; -6,230; -13,375; -41,243 | $ millions, off-budget (Social Security revenue) deficit effect, permanent ePTC | FY | 13 | 13 | stated |
| 1,555; 1,700; 3,221; 4,110; 4,242; 4,369; 4,516; 5,305; 5,589; 6,128; 14,828; 40,735 | $ millions, outlays, nullify rule | FY | 13 | 13 | stated |
| 1,395; 1,350; 3,084; 4,134; 4,231; 4,367; 4,454; 5,264; 5,714; 6,332; 14,194; 40,325 | $ millions, net deficit, nullify rule | FY | 13 | 13 | stated |
| 4,854; 15,446; 23,234; 26,669; 27,421; 28,787; 30,334; 32,080; 33,925; 35,583; 97,624; 258,333 | $ millions, outlays, repeal P.L. 119-21 marketplace sections | FY | 13 | 13 | stated |
| 4,915; 16,224; 24,408; 27,972; 28,842; 30,329; 31,988; 33,887; 35,786; 37,522; 102,361; 271,873 | $ millions, net deficit, repeal sections | FY | 13 | 13 | stated |
| 2.0; 3.5; 3.7; 3.6; 3.6; 3.5; 3.6; 3.7; 3.8; 3.8 | millions insured, permanent ePTC, CY2026...CY2035 (Table 2) | CY | 14 | 14 | stated |
| 0.3; 0.2; 0.2; 0.2; 0.2; 0.2; 0.2; 0.2; 0.3; 0.3 | millions insured, nullify rule, CY2026-2035 | CY | 14 | 14 | stated |
| 0.6; 1.8; 2.7; 2.8; 2.8; 2.8; 2.8; 2.9; 2.9; 2.9 | millions insured, repeal sections, CY2026-2035 | CY | 14 | 14 | stated |
| 3.48 | millions, 10-year average insured 2026-2035, permanent | CY | 14 | 14 | derived (34.8/10) |
| 3.64 | millions, average insured 2027-2035, permanent | CY | 14 | 14 | derived (32.8/9) |
| 3.66 | millions, average insured 2028-2035, permanent (plateau) | CY | 14 | 14 | derived (29.3/8) |
| 55%; 96% | 2026 and 2027 insured as share of the 2028-2035 plateau | CY | 14 | 14 | derived (2.0/3.66; 3.5/3.66) |
| about -8.2% | benchmark premium, implied average over 2027-2035 if -7.6% is the simple mean of ten annual effects including 2026's -2.4% | CY2027-2035 | 3 | 3 | derived ((10 x 7.6 - 2.4)/9 = 8.18; assumes simple mean) |
| $36.3 billion; $30.1 billion | average annual deficit; average annual outlays, permanent ePTC, FY2027-2035 | FY | 13 | 13 | derived ((349,811 - 23,417)/9; (295,702 - 24,639)/9) |
| 2.9 = 1.0 + 0.2 + 0.8 + 0.9 + <0.1 | insured 2035, sequential components of repeal sections | CY2035 | 9-11 | 11 | derived (sum of stated components on pp. 9-11; 2.9 rounded) |

## (c) Methodology relevant to us

- **Which numbers are HISIM2.** Only the permanent-ePTC coverage estimate is attributed to HISIM2 ("Using HISIM2...", p3). The rule and P.L. 119-21 components are attributed to historical enrollment data, administrative data on application inconsistencies, historical SEP data, the auto-reenrollment literature, USCIS/State counts and historical repayment data (pp6, 8-11). Confirms `score_matching_inventory.md` point 1.
- **No source breakdown.** Neither the PDF nor the workbook gives marketplace, Medicaid, outside-marketplace or employer changes for any policy. 61734 can test total insured, the benchmark premium and the deficit only.
- **Timing and the 2026 ramp.** Enactment Sept 30, 2025 is before open enrollment (Nov 1, p4) but after rate filing. CBO's 2026 effect is damped by two named mechanisms: a 50 percent probability that 2026 premiums are not re-set (p3-4), and a likelihood that enrollees do not see the new net premiums when choosing a plan (p4). Neither is described as enrollment inertia. Coverage plateaus from 2028: 3.5-3.8M in 2027-2035 with no trend beyond rounding (3.5 in 2031, 3.8 in 2034-2035).
- **Steady state vs average (my inference).** For coverage the ten-year average (3.48M) is diluted by 2026 (2.0M); the 2027-2035 (3.64M) and 2028-2035 (3.66M) averages are the steady-state comparators. For premiums the printed -7.6% is an average over 2026-2035 that includes 2026's -2.4%; if it is a simple mean, the 2027-2035 average is about -8.2% (derived; CBO does not publish the annual premium path in this letter or the workbook). The steady-state premium target is therefore larger than -7.6%.
- **Premium mechanism.** Benchmark decline comes from a healthier enrollee pool (p3), i.e. risk-pool selection, as in our premium loop.
- **Cost.** Deficit +$349.8B FY2026-2035; outlays $295.7B, revenues -$54.1B (revenue loss is a deficit increase). FY2026 outlays ($24.6B) already near FY2027 ($26.3B) despite the smaller 2026 coverage effect (my inference: the larger credit to existing enrollees starts immediately; FY2026 also includes Oct-Dec 2025). FY2028 outlays dip to $24.1B, then rise with nominal growth. No gross PTC, no new-vs-existing split, no FPL table (unlike 60437).
- **Off-budget line.** Off-budget effects are Social Security revenues (p13 note). The permanent policy lowers the off-budget deficit by $41.2B over 2026-2035, i.e. raises payroll-tax revenue, which I read as compensation shifting from ESI to taxable wages when employer coverage falls (my inference; CBO states this channel explicitly only for the AV provision on p5, in the opposite direction). This is a ledger quantity for Phase 4's wage pass-through.
- **Premium adjustment methodology.** Nullification switches the premium index from NHEA private premiums excluding Medigap (+67%) to NHEA ESI premiums (+60%), 2013-2025 (p6). The index enters employer mandate penalties, the cost-sharing maximums and the required contribution percentage (pp5-6). CBO names two effects only: a slightly larger credit and some new enrollment (p6). Estimated in sequence after the AV-range nullification (p5 sequential-interaction sentence), so the +0.2M (2035) and +$14.4B are conditional on AV nullification (benchmark +2.0% in 2035).
- **Behavioral statements on inertia and auto-renewal.** Repeal of 71303 would restore automatic reenrollment, worth +0.9M insured in 2035 on the basis of administrative data and "the literature on automatic reenrollment" (p10). From 2028 CBO's baseline therefore has active affirmation at enrollment and paused enrollment pending verification (p11), which lowers baseline marketplace enrollment in projection years. Low-income SEP (<=150% FPL) enrollment is effectively zero in the baseline from 2026 (p7, p10).
- **Lawful presence.** Sec. 71301 (from 2027) and 71302 (from 2026, <100% FPL lawfully present) shrink the PTC-eligible population; take-up for recent immigrants is set lower than for similarly situated nonimmigrants (p9).

## (d) NOT STATED

- Coverage changes by source (marketplace, Medicaid/CHIP, outside marketplace, employer) for any policy, in any year (PDF and workbook).
- The annual benchmark premium path for the permanent policy (only the 2026 value and the 2026-2035 average); whether the 7.6% average is a simple or weighted mean.
- Gross PTC outlays, the split of revenue effects (PTC offsets vs exclusion), and the cost by FPL band.
- Why the 2027 coverage effect (3.5M) is below 2028 (3.7M): residual ramp, enrollment inertia, or premium adjustment.
- Whether the employer response is treated as permanent from 2026 or ramps; no statement on employer behavior at all for the ePTC policy.
- For the premium adjustment methodology, how much of the $14.4B comes from employer mandate penalties or the cost-sharing maximums (CBO lists both as indexed quantities but describes only the credit and enrollment effects).
- Coverage counting convention (any-source or primary-source) and the population universe of the insured counts (presumably under-65 for HISIM2, not stated).
- Annual coverage effects by component of the rule or of the repeal package (only 2035 per component).

## (e) Conflicts or confirmations versus our plan and code

1. **Benchmark premium comparator is diluted the same way as 60437's coverage (D40 logic applied to premiums).** CBO: -7.6% is an average "in each year from 2026 to 2035" that includes 2026 at -2.4% (PDF p3). Derived 2027-2035 average about -8.2% (assumes simple mean). We: PROGRESS_PLAN section 0 lists as a known miss "benchmark response -8 to -9% from 2027 vs CBO -7.6%", and section 0 session 15d reports projection-year overshoot "-9% to -11% vs CBO -7.6%"; D19 and D17 compare the static base-year response (-4.9%) with -7.6%. Against about -8.2%, the Phase 1 projection-year response (-8 to -9%) is roughly on target, and the static base-year gap is larger than recorded (about 3.3 points, not 2.7). Changes how a recorded miss is described; no rerun. **MEDIUM** (HIGH if the premium gap drives a spend_scale or theta decision, D1/D27).
2. **D40's 61734 facts verified.** CBO Table 2 (PDF p14): 2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8M. D40's "permanent path is 3.5-3.8M (2027-2035)" is exact. The model's held-out +3.64M equals the derived 2027-2035 average (3.64M) and is close to the 2028-2035 plateau (3.66M); it is above the 10-year average (3.48M), which is the right comparison to avoid. Ramp: 2026 = 55% of plateau, 2027 = 96% (derived), matching D40's Dec 2024 letter year-1 figure (about 55%) and above its year-2 figure (about 92%). Confirmation. **LOW**.
3. **61734 has no source composition (PDF p14; workbook Table 2).** D40 rejects refitting to 61734 (option C) because it would consume a held-out check. Additional fact: 61734 has no employer, marketplace or Medicaid number, so it could not fit the permanent kappa anyway, and it cannot serve as a vintage-matched employer target after Phase 4 (D40's "revisit fit targets ... against vintage-matched steady-state targets"). A vintage-matched employer target would have to come from another document. **MEDIUM** (bears on the D40 revisit plan).
4. **D21 premium-index test: sequencing and scope.** CBO's +0.2M (2035) and +$14.4B are estimated after AV-range nullification (PDF p5, sequential-interaction sentence; AV benchmark +2.0% in 2035), in a 2035 baseline that includes P.L. 119-21's verification and SEP limits (pp7, 10-11). D21 (session15_t3_report.md, lines 10 and 68) runs the index factor alone on the 2026 base year. The index ratio printed by CBO (67%/60%, PDF p6) implies 0.958, consistent with D21's CMS-based 0.95667. CBO's description of effects (credit size plus new enrollment, p6) supports variant A (no OOP scaling) as headline, but CBO also lists "the maximum annual limits on cost sharing" and "employer mandate penalties" as indexed quantities (p5), so the session15_t3 claim that CBO counts the employer-mandate penalty change in the $14.4B is a reasonable reading but not stated. Confirmation with caveats. **LOW**.
5. **D22 transition layer: mechanisms CBO names for 2026.** CBO attributes the 2026 shortfall to premium re-setting probability and whether enrollees see new net premiums at plan selection (PDF pp3-4), not to inertia. With 61734's 2026 at 55% and 2027 at 96% of plateau (derived), a single symmetric coverage filter fitted on S.3385 (lambda_c 0.72, D22) would predict a slower 2027 than 61734 shows (my arithmetic: starting at 0.55, one step of 0.72 gives about 0.87). Supports D40's instruction to separate enactment-date rate locks from enrollment inertia before turning D22 on. **MEDIUM** (only if D22 is revisited).
6. **Projection-year baseline (D18 j).** CBO's baseline from 2028 includes active eligibility affirmation and paused enrollment (sec. 71303; PDF pp10-11) and from 2026 no low-income SEP (p7, p10); repeal of 71303 alone is +0.9M insured in 2035, attributed to auto-reenrollment. Our projection years carry these only through the D18(j) Medicaid and marketplace year constants; the composition of who leaves (by FPL, health) under those provisions is not modeled. For permanent-ePTC projection years, a smaller and differently composed baseline marketplace affects the premium and cost response. **LOW** for Phase 3, **MEDIUM** for 2028+ pre-scores.
7. **Phase 4 ledger: off-budget revenue.** Permanent ePTC raises Social Security revenue by $41.2B over 2026-2035 (PDF p13, off-budget line; p13 note says off-budget effects are Social Security revenues). This is CBO's payroll-tax footprint of the ESI-to-wages shift (my inference) and a target for the Phase 4 federal ledger and wage pass-through, independent of any coverage fit. **MEDIUM** (Phase 4).
8. **Inventory transcription check** (`score_matching_inventory.md` lines 51, 107, 117, 132-142): all 61734 values match the PDF (deficits $349.8B, $40.3B, $20.1B, $14.4B, $5.5B, $271.9B, $91.4B, $27.3B, $79.0B, $54.9B, $19.3B; outlays $295.7B, revenues -$54.1B; 2.0...3.8M path; -7.6%, -2.4%, 50%; AV +2.0%, +0.7%; 67%/60%). The inventory's "+$0.3B remaining provisions" is not listed but not wrong. Line 117's "-2.4% in 2026 (50% chance that 2026 premiums are not re-set)" is accurate; CBO says the 50% probability explains the lower 2026 value "in part". **LOW**.
