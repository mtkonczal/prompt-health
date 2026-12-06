# CBO: How Code Segments Published in May 2020 Are Used in HISIM2 (May 2020)

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/code_releases/extracted/2020-05/docs/Overview_of_HISIM2_code.pdf`. 5 PDF pages (cover plus 4 pages of text). Page convention: printed page = PDF page (PDF p.2 carries printed 2; the cover, PDF p.1, is unnumbered). Read in full from the raw text extract. Vintage: the 2020 baseline (base year 2017, 2018 CPS, budget period through 2030), the same vintage as 56303. The SAS segments themselves were read only at the lines cited in (e) (`sim_employer_offers.sas:118-220`, `calc_employer_wtp_taxbenefit.sas:240-253` and `:400-500`); the full code is specified in `hisim2_spec/02_employer_offers.md`.

## (a) Verbatim quotes (methodological)

- PDF p.2: "The segments show how CBO models firms’ decisions about whether to offer employment-based insurance and which type of plans to offer among the alternatives in their choice set."
- PDF p.2: "Specifically, the segments of code show how firms make decisions by maximizing an objective function that depends on their employees’ average willingness to pay (WTP) for health insurance, the tax benefits of offering employment-based insurance, the switching costs incurred by altering decisions from the previous year, and unobserved firm preferences."
- PDF p.2: "However, the amount of code CBO prepared for publication was limited by the availability of resources and the need to address other priorities."
- PDF p.2: "HISIM2’s code performs four operations in modeling firms’ behaviors:"
- PDF p.3: "CBO assigns a set of coworkers to the synthetic firm with probabilities that depend on the worker’s age, earnings, and state of residency and on the firm’s size and whether it offers insurance."
- PDF p.3: "To estimate the probabilities, CBO uses 2017 tax data from forms 941, 1095-B, 1095-C, and W-2."
- PDF p.3: "Synthetic firms with 50 or more employees are allowed to offer any combination of those three types of plans, but they may offer only one plan per type; firms with fewer than 50 employees may offer only one plan."
- PDF p.3: "In the calibration routine, CBO uses base-year data, which is 2017 for the 2020 baseline projections, and estimates values for the intercepts of firms’ objective function so that firms’ offer rates in the base year align with the offer rates from the 2018 CPS and the Medical Expenditure Panel Survey—Insurance Component."
- PDF p.3: "The alternative-specific intercepts represent firms’ average unobserved preferences for different alternatives, capturing concepts like human resources costs and efforts to retain workers by offering insurance."
- PDF p.3: "In the simulation routine, CBO calculates the value of the firms’ objective function for each available alternative and simulates firms’ offer decisions by choosing the alternative that maximizes the firms’ objective function."
- PDF p.3: "Those calculations are done for each year through the end of the budget projection period, which is 2030 for the 2020 baseline projections."
- PDF p.3: "In the output routine, CBO calculates total enrollment of individuals by health insurance coverage type and by individual characteristics. CBO and the Joint Committee on Taxation use that information in other models to estimate net federal subsidies for health insurance."
- PDF p.4: "The second segment calculates the values of the inputs of the firms’ objective function, including employees’ weighted average willingness to pay for employment-based insurance and firms’ tax benefits of offering insurance."
- PDF p.4: "The program calc_employer_wtp_taxbenefit.sas is used to calculate employees’ wage-weighted average WTP for employment-based insurance, firms’ average tax benefits of offering insurance, and other firmlevel variables related to firms’ offer decisions."
- PDF p.4: "In the calibration routine, the above-mentioned variables are calculated to calibrate the firms’ unobserved preferences. In the simulation routine, the calculated variables and the calibrated unobserved preferences are used to simulate each firm’s offer decision."
- PDF p.4: "An employee’s WTP for an alternative is estimated as the difference between that employee’s expected maximum household utilities under choice sets with and without the firm’s insurance offer divided by the employee’s marginal utility of income."
- PDF p.4: "A subprogram of calc_employer_wtp_taxbenefit.sas called sim_er_pp.sas calculates the household utility and WTP for employment-based insurance of each coworker of each firm for each available alternative in order to calculate each firm’s average WTP for its coworkers."
- PDF p.4: "The calc_employer_wtp_taxbenefit.sas program also calculates each firm’s tax benefit—that is, the average tax benefit of all of its employees—of offering health insurance and the effective penalty payments from firms with 50 or more full-time-equivalent workers that do not offer health insurance that meets certain standards."
- PDF p.4: "The released code segments do not include the details of the sim_er_pp.sas subprogram because of its complexity and length."
- PDF p.5: "The program sim_employer_offers.sas is used to simulate firms’ decisions about whether to offer employment-based insurance and, if so, the type of plans to offer. This module is used only in the simulation routine."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| May 2020 | publication date | 2020 | cover | 1 | stated |
| four operations (preparation, calibration, simulation, output) | code routines | 2020 baseline | 2 | 2 | stated |
| 2018 Current Population Survey | firm construction data | 2020 baseline | 2 | 2 | stated |
| 2017 tax data, forms 941, 1095-B, 1095-C, W-2 | coworker sampling | 2020 baseline | 3 | 3 | stated |
| 50 or more / fewer than 50 | employees; plan combinations vs one plan | 2020 baseline | 3 | 3 | stated |
| 2017 base year; 2030 end of projection period | years | 2020 baseline | 3 | 3 | stated |
| six segments | published SAS programs | May 2020 | 3 | 3 | stated |
| 50 or more full-time-equivalent workers | employer mandate threshold | ACA | 4 | 4 | stated |

## (c) Methodology relevant to us

1. **Routine structure.** Preparation (build synthetic firms, impute plan characteristics), calibration (intercepts to base-year offer rates from the 2018 CPS and MEPS-IC), simulation (argmax each year to 2030), output (enrollment by coverage type, fed to other CBO/JCT models for subsidies) (PDF p.2-3).
2. **WTP.** Household log-sum difference with and without the firm's offer over the employee's marginal utility of income, computed for each coworker and each alternative in the unreleased `sim_er_pp.sas` (PDF p.4). Firm WTP is a "wage-weighted average" (PDF p.4). The code (`calc_employer_wtp_taxbenefit.sas:251`, read) sets `weight_wtp = ((1/3) + (1/3) * wage_pctile) * num_coworkers`.
3. **Tax benefit.** Average over all employees of the tax benefit of offering, plus the effective employer-mandate penalty for firms with 50+ FTEs (PDF p.4). In the code (`calc...:443-498`, read): full-time employees = firm size x synthetic full-time share; penalty only if that is at or above the threshold; only a random fraction `&pct_er_respond_mandate.` of firms "act as if they are liable" (comment at `calc...:469-471`), with the draw fixed across years (`calc...:404-411`); TB = tax savings + perceived no-offer penalty - perceived unaffordable-offer penalty (`calc...:490-498`).
4. **Decision.** Objective = beta_size x beta_wtp x WTP + beta_size x TB + intercepts (common, size, industry, plan) + fixed disturbance + switching cost (`sim_employer_offers.sas:187-201`, read); no offer normalized to 0; offer iff max over alternatives is at least 0 (`sim...:215-216`). Switching costs only when `&er_switch_costs. = yes` and after the base year, and only for firms with `lf_firmage > 1` (`sim...:122-126`).

## (d) NOT STATED

- The contents of `sim_er_pp.sas` (WTP, tax savings, unaffordable penalty, full-time status, wage percentile): explicitly omitted (PDF p.4 footnote 5).
- Any parameter value (coefficients, switching costs, mandate response share, retained tax-benefit share).
- The calibration and disturbance-generation routines (named in the code, not released).
- How firm decisions map back to individual workers' offers in the household model (my inference: the firm ID is the focal worker's person ID; see `hisim2_spec/02_employer_offers.md` section 6 item 14).
- Whether total compensation is held fixed (wages rise) when a firm drops coverage, and whether that changes household income in the next year.

## (e) Conflicts or confirmations versus our plan and code

1. **"Wage-weighted" vs the deck's "income-weighted".** The Overview says wage-weighted (PDF p.4); 56303 says income-weighted (56303 PDF p.12); the code weights by wage percentile (`calc...:251`). Our module follows the code: percentile of WSAL_VAL among workers 19-64 (`choice_model/R/11_employer_offers.R:163-167`, `:178`). Confirmation; the deck's word is loose. **LOW**.
2. **Employer mandate response is partial and fixed by firm.** CBO's code applies the mandate only to a fixed random subset of firms (`calc...:469-488`). We keep TB and mandate in the intercept (`11_employer_offers.R:38-39`) and ignore the change in the 4980H(b) term (`:54-55`). For Phase 4 policies that change the mandate (or the PTC eligibility of full-time workers at scale), this term would need to be modeled explicitly. **MEDIUM** for Phase 4 only.
3. **One WTP coefficient times a size-specific beta.** The code multiplies the WTP coefficient by the size beta (`sim...:187-193`), so the size gradient in responsiveness applies to WTP. Our single kappa has no size gradient (`11_employer_offers.R:37-38`). Same issue as 56303 note (e)2. **MEDIUM** (Phase 4).
4. **Switching-cost branch defect.** As written, `else if offer_sim_lastyear = 1` (`sim...:149`) covers only last year's alternative 1; already documented as a likely defect in `hisim2_spec/02_employer_offers.md` section 6 item 1. No impact on us (we have no switching costs). **LOW**.
5. **CBO computes enrollment output and passes it to other models for subsidies** (PDF p.3). Consistent with our Phase 4 federal ledger being a separate accounting step. **LOW** (confirmation).
