# Phase 3 comparator sheet: Medicaid-loss targets read from the primary PDFs (references only, nothing run)

Prepared for the Phase 3 pre-registration. Branch `p3-comparators` (from main c6a1515); section (c) and the verification log updated on branch `p3-yml` after fetching the yml (2026-11-28). Every figure below was re-read from the PDF text of the file named
(`pdftotext -layout` on `references/cost_estimates/`, main checkout), with the PDF page; for these letters the printed page number equals the PDF page. I did not copy any number from
`PROGRESS_PLAN.md` or `score_matching_inventory.md` without checking the page; the inventory's rows for 61377, 61837 (71115, 71119, 71107) and 59109 all agree with the PDFs (checked, section 5).
Machine-readable version: `choice_model/output/p3_comparators.csv` (22 rows; a `verified_on_pdf` column says yes, partly, or NO; the yml rows now say yes, against the fetched file). **Derived** means arithmetic on printed numbers, marked as such.

## (a) CBO 61377, "Estimates for Medicaid Policy Options and State Responses" (May 7, 2025; letter to Wyden and Pallone; enactment assumed Oct 1, 2025 for all five options, p2)

Change in coverage in **2034** (Table 1, PDF p7: "Change in Coverage in 2034 (Millions of people)"):

| | Policy (what the letter says) | Medicaid coverage lost | Increase in uninsured | Not uninsured (derived) | Uninsured share (derived) |
|---|---|---|---|---|---|
| **Option 1** | Expansion FMAP set equal to the regular FMAP; effective Oct 2026 (p2) | 5.5M | 2.4M | 3.1M | 0.44 |
| **Option 2** | Limit state provider taxes: eliminate the 6 percent hold-harmless threshold (p2) | 8.6M | 3.9M | 4.7M | 0.45 |
| **Option 3** | Per-enrollee caps, entire Medicaid population; caps take effect Oct 2028 (p3) | 5.8M | 2.9M | 2.9M | 0.50 |
| **Option 4** | Per-enrollee caps, expansion population only (p3; date not separately stated) | 3.3M | 1.5M | 1.8M | 0.45 |
| Option 5 (context, not asked) | Repeal the Eligibility and Enrollment final rule | 2.3M | 0.6M | 1.7M | 0.26 |

- **Text confirmation (p6):** "CBO estimates that, in 2034, 2.4 million of the 5.5 million people who would no longer be enrolled in Medicaid under this option would be without health insurance" (option 1). For Options 2-4 the
  letter says only that "Medicaid enrollment would decrease and the number of people without health insurance would increase" (p6); the figures are in Table 1.
- **Split to marketplace and employer:** none in persons. The only related number is dollars: option 1's deficit reduction of $710B is the net of a $860B gross cut and "an increase in costs of $150 billion from enrollment in
  federally subsidized health insurance obtained through employment or in the marketplaces" (p6); Table 1 note d says the same. The share not uninsured is therefore derived, and includes any other source (Medicare for duals in option 5: "Roughly 60 percent ... dual-benefit enrollees who would retain their Medicare coverage", pp6-7).
- Period: effects are for 2034; budget effects 2025-2034. State responses are modeled in aggregate (about half the lost funds replaced; no state-by-state response; p4). Options 1-4 reduce enrollment partly by fewer states expanding ("share of potentially eligible adults living in states with expanded coverage rising from 72 percent in 2024 to 80 percent in 2035" in the baseline, p4).

## (b) CBO 61837, Supplemental Cost Estimate, P.L. 119-21 title VII, subtitle B, chapter 1 (Oct 28, 2025)

| | Policy | Medicaid coverage lost | Uninsured | Other coverage | Period | Page |
|---|---|---|---|---|---|---|
| **Sec. 71115** (provider taxes) | Bars new or increased provider taxes; in expansion states cuts the hold-harmless threshold 6.0% to 5.5% in 2028 and to 3.5% in 2032 and later | **2.4M** in 2034, "mostly adults covered under the ACA" | **+1.1M** (2034) | **1.3M** "will obtain coverage from other sources" (no marketplace/employer split); 2.4 - 1.3 = 1.1 | 2034; deficit -$182.7B 2025-2034 | 4-5 |
| **Sec. 71119** (community engagement) | At least 80 hours a month of work, job training, education or community service for able-bodied adults 19-64 with no dependents under 14; exceptions listed; states may start Jan 1, 2027 and must by Jan 1, 2029 | "about 2.9 million in 2034" fail the requirement or an exception, plus "about 2.8 million additional" lose coverage from added application steps (sum 5.7M, **derived**; CBO states no total) | **+5.3M** (2034) | "A few will have access to and enroll in employment-based coverage" (no number); none to the premium tax credit | 2034; deficit -$317.0B 2025-2034 | 5-6 |

Further quotes from p6: about 5 percent "of the enrollees who could lose coverage because they do not work or qualify for an exemption will keep their Medicaid coverage because of verification errors or less rigorous enforcement in some states"
(this is why the uninsured +5.3M is below the 5.7M derived losers). Derived uninsured share for 71119: 5.3/5.7 = 0.93 (a sum of two printed numbers; CBO does not give a share). Context: whole chapter 1 +7.5M uninsured in 2034 (p1); sec. 71107 six-month redeterminations +0.7M (p4); sec. 71102 +0.4M (p3).

**PTC eligibility of the barred (the sentence, p6):** "CBO expects that most people who lose Medicaid coverage under the section will become uninsured. A few will have access to and enroll in employment-based coverage, and, as specified in section 71119, none will be eligible to claim the premium tax credit."
That is the only primary statement I found. It says nothing about unsubsidized marketplace or off-exchange purchase: **the Phase 2 consensus note's support for "unsubsidized purchase remains available" (61837 p6 and 61506 p4) is not in these pages.** `61506` (Aug 25, 2025, "Clarifications of Marketplace Coverage and Eligibility") contains no occurrence of "community engagement", "work requirement" or "71119" (searched the full text); its p4 is about verification and the special enrollment period.
Its only related text is general: p5 "By statute, eligibility for the advance credit is limited to people who are ineligible for affordable employment-based insurance or for minimum essential coverage like Medicaid" (in the context of other provisions), and the people who lose the advance credit "can still enroll in a marketplace plan without the advance premium tax credit; some who lose eligibility will become uninsured" (p4, about the provisions it lists, which do not include 71119). Treat unsubsidized purchase for 71119 losers as an **assumption, not a CBO statement**.

Additional comparator (context, pre-law): **CBO 59109** (Apr 26, 2023, H.R. 2811 work requirements for adults 19-55 without dependents): about 15M subject per year, about 1.5M adults "would lose federal funding" on average once all states act, of whom "an estimated 60 percent (or about 900,000 people) would remain in their state's Medicaid program under state-only funding and 40 percent (or about 600,000 people) would become uninsured" (p2; 2023-2033).

## (c) `US-CBO/medicaid-labor-supply-model`, `parameters/alternate_coverage_rates.yml` (fetched and verified, 2026-11-28)

**Now local, read from the file.** Fetched (not cloned, nothing run) from `raw.githubusercontent.com` pinned to commit b363943 into
`references/code_releases/medicaid_labor_supply_model_b363943/` (`alternate_coverage_rates.yml`, `README.md`, `docs/installation.md`, `download_info.txt`, `SHA256SUMS.txt`;
full-precision values in `alternate_coverage_rates_values.csv`). The commit date 2026-07-27 is as recorded in `references/MANIFEST.md` (the raw URL does not return it).

**Transcription check.** All 36 cells of `score_matching_inventory.md:83-93` (6 bands x 6 columns) match the file: the rates agree when the file's nine-decimal values are rounded to four decimals,
and the "implied uninsured" cells agree with 1 minus the two shares rounded to three decimals. No mismatches. File values (full precision in the CSV):

| FPL band label | Eligibility ends: marketplace (`marketplace_ee`) | employer (`esi_ee`) | uninsured, implied | Work requirement: marketplace (`marketplace_wr`) | employer (`esi_wr`) | uninsured, implied |
|---|---|---|---|---|---|---|
| 0-50% FPL | 0 | 0.065853585 | 0.934146 | 0 | 0.017347948 | 0.982652 |
| 50-100% FPL | 0.367943602 | 0.185467243 | 0.446589 | 0 | 0.080523239 | 0.919477 |
| 100-138% FPL | 0.367724588 | 0.237073786 | 0.395202 | 0 | 0.144360387 | 0.855640 |
| 138-200% FPL | 0.352482202 | 0.243304071 | 0.404214 | 0 | 0.045427973 | 0.954572 |
| 50-200% FPL (pooled) | 0.362716797 | 0.221948367 | 0.415335 | 0 | 0.090103866 | 0.909896 |
| 200+% FPL | 0.233197205 | 0.273535458 | 0.493267 | 0 | 0.044378355 | 0.955622 |

**What the repo says (and does not).**
- The yml has a `fields` schema ("Share gaining Marketplace [employer-sponsored insurance] coverage after losing Medicaid due to eligibility ending [failing a work requirement]"; units "percent (decimal)"; permitted values [0, 1]) and `params` keyed by the band labels above. **There is no uninsured field**: the uninsured share is 1 minus the two shares, which assumes no other source (Medicare, other public, remaining Medicaid), an inference of the inventory and of this sheet, not of CBO.
- **Where the rates come from: not stated.** The file carries no source, vintage, year, population or method. The README describes it only as "Probability of gaining alternate health insurance coverage after Medicaid loss" and says the model estimates the labor-supply (earnings) response to Medicaid policy, with a counterfactual of Medicaid policy in the first half of 2025 and microdata that are an IPUMS CPS subsample (version 13.0). Whether the rates are HISIM2 output, as the inventory conjectures, is unconfirmed by anything fetched.
- **Income concept of the FPL bands:** not defined in the yml, README or docs/installation.md; defined in the code, see the next subsection (second fetch, 2026-11-28).
- Work-requirement marketplace share 0 for every band is consistent with 61837 p6 ("none will be eligible to claim the premium tax credit"); the employer shares (0.017-0.144, pooled 0.090) cannot be checked against a CBO number (61837 says only "a few").
- The inventory's remark that the eligibility-ending rates "match the 0.44-0.50 ratios" of 61377 holds only loosely: implied uninsured shares are 0.395-0.447 at 50-200% FPL, 0.493 at 200%+ and 0.934 at 0-50% (61377's derived shares: 0.44-0.50 for options 1-4). The 0.37 marketplace take-up at 50-100% FPL, and the inventory's reading that it "fits people whose annual income is low but whose projected income is above 100%", is the inventory's conjecture; nothing in the fetched files says so.

### Income concept behind the bands, from the code (b363943; files in `references/code_releases/medicaid_labor_supply_model_b363943/`)

Followed `specification_params.yml` -> `medicaid_eligibility.py` -> `constants.py` and `income_calculator.py` (two further imports, the stated limit). Not read: the modules that build `hhinc` from the microdata and `inputs/microdata.csv`.

| Question | What the code says | file:line |
|---|---|---|
| Which function assigns a band? | `get_alt_coverage_rate(monthly_earnings, monthly_fpl_threshold, alt_cov_rates_dict)`: earnings below 0.5 x threshold gets `"0-50% FPL"`; below 2 x threshold gets the pooled `"50-200% FPL"` row ("Average of middle brackets (was calculated outside of program)"); otherwise `"200+% FPL"` | `income_calculator.py:99-131` (comments at 121-131) |
| **Bands actually used** | **Three: 0-50, 50-200 (pooled), 200+.** The finer rows 50-100, 100-138 and 138-200 in the yml are never looked up by this function (the only reader of `alt_cov_rates_dict` in the files fetched) | same |
| Earnings or total income | `monthly_earnings = hhinc * WEEKS_PER_MONTH`; the module header calls the income "wage earnings + value of health insurance"; the argument is documented as "Household monthly earnings". `hhinc` is "Combined weekly income of all adults" / "Combined weekly household income of all adults". So the band variable is **household earnings of all adults (wages by name), not total or adjusted gross income**; how `hhinc` is built from the CPS columns is upstream (not fetched) | `income_calculator.py:3-4, 111-112, 479-480, 512`; `medicaid_eligibility.py:19-20` |
| Weekly, monthly or annual | Weekly income times `WEEKS_PER_MONTH = 4`, compared with the annual threshold divided by 12. That is 48 weeks a year, whereas `mdcd_calc` annualizes the same `hhinc` with `WEEKS_IN_YEAR = 52`. On a 52-week annualization the band edges sit at 54.2% and 216.7% of the guideline, not 50% and 200% (arithmetic: 52/48) | `income_calculator.py:512, 545`; `constants.py:4-6`; `medicaid_eligibility.py:37` |
| Unit | Household as defined by the model's microdata: `family_size = adults + kids`, income of all adults combined; not a tax unit and not stated to be an HIU | `income_calculator.py:511`; `medicaid_eligibility.py:33` |
| Which guidelines | `fpl_firstperson` 15650 and `fpl_additionalperson` 5500 ("HHS poverty guidelines"); annual; one national schedule (no Alaska or Hawaii); **the year is not stated in the file**. The numbers equal this repo's `poverty_line_2025()` default (`15650 + 5500 x (size - 1)`, `R/00_params.R:497-501`, "2025 guidelines" in its header comment) | `specification_params.yml:59-70, 192-193`; `income_calculator.py:25-30, 545` |
| Provenance of the rates | still not stated: the spec file only says the alternate-coverage file has "Probabilities [that] vary by FPL group and policy type (work requirement vs. ending eligibility)" and gives no source | `specification_params.yml:126-130` |

**Does it match our primary band variable?** Our Phase 3 variable is `pe_aca_magi_fpl_pct`, annual MAGI over the tax unit as a percent of the guideline (as stated by the reviewer; I did not re-derive its construction in this task). **No, on four counts:** (1) CBO's variable is household earnings of all adults, ours is MAGI (all taxable income components, after adjustments); (2) CBO's unit is the model's household (adults plus kids), ours the tax unit; (3) CBO annualizes weekly earnings with 48 weeks for the band test (but 52 for eligibility), ours is annual; (4) CBO uses three bands, with the yml's 50-100, 100-138 and 138-200 rows unused, so a four-band comparison (0-50, 50-100, 100-138, 138-200, 200+) has no CBO counterpart for the middle bands. The poverty guideline itself matches (15,650 + 5,500 per additional person for the 48 states; our Alaska and Hawaii schedules are extra).
What can be compared: shares by 0-50, 50-200 and 200+ on **our** annual MAGI percent, with the concept difference stated; people with earnings below MAGI (unearned income) land higher on ours, a 48-week annualization pushes CBO's households lower, and tax-unit versus household changes family size in the threshold. A closer replica of CBO's variable from our person file would be household earnings of all adults times 48/52 over the household guideline; that is a possible secondary band variable, not a change proposed here.

## (d) Income concept and counting convention of each comparator (where stated)

| Comparator | Income bands in the source | Annual or projected income | Any-source or primary-source coverage |
|---|---|---|---|
| 61377 options 1-5 | none (state-level policy; no FPL bands anywhere in the letter) | not applicable | Not stated. The measures are "no longer enrolled in Medicaid" and "without health insurance" (p6); I read the second as no coverage from any source, but the letter does not define it (my reading, not a CBO statement). |
| 61837 sec. 71115, 71119 | none | not applicable | Not stated; "number of people without health insurance" (pp5-6). Same reading. |
| 59109 | none (adults 19-55 without dependents) | not applicable | Not stated. |
| alternate_coverage_rates.yml (fetched) | FPL bands 0-50, 50-100, 100-138, 138-200, 200+ and a pooled 50-200 (labels `"0-50% FPL"` etc.) | **Neither annual MAGI nor projected income**: household weekly earnings of all adults x 4 (48 weeks), over an annual 48-state guideline /12 (`income_calculator.py:512, 545`); only three bands used (see subsection above). The inventory's reading that 50-100% marketplace take-up fits projected income above 100% is not supported: the 50-100% row is not used by the code at all | Not stated. Shares gaining Marketplace or employer coverage among those losing Medicaid, the remainder implied uninsured by me (no uninsured field), so a primary-destination reading is an assumption; the file does not say whether other sources are possible. |
| CBO coverage-level tables (for base-year context, not a Medicaid-loss comparator): 62539 Figure 7 and the June 2024 baseline tables | age groups, not FPL | not applicable | **Any-source counting with double counting**: the extracted target rows carry the note "components double-count people with multiple sources and no adjustment is ..." (`targets/coverage_targets_long.csv`, `multiple_coverage_treatment`), and 51298-2024-06 Table 1 has a memo row "People with multiple sources of coverage" (20.8M in 2024). |

Consequence for the pre-registration (a note, not a decision): the FPL-band comparison can only be made on the three bands CBO's code uses (0-50, 50-200 pooled, 200+), whose income concept is household earnings (section (c)), so the pre-registered comparison should state the concept used for the model bands (annual MAGI FPL, as in the Phase 2 consensus decision 3) and say that CBO's bands are household earnings with a 48-week annualization and only three bands (section (c)); and, per D35, the model coverage change should use the any-source count, but CBO's letters do not say which count their Medicaid and uninsured numbers use.

## 5. Verification log and what could not be verified

Verified on the PDF page (value matches the file used in the sheet and in `score_matching_inventory.md`): 61377 Table 1 (all ten Medicaid/uninsured values, p7) and the option 1 text (p6); 61837 71115 (2.4M, 1.3M, 1.1M, thresholds; pp4-5) and 71119 (2.9M, 2.8M, 5.3M, 5%, the PTC sentence, dates, exceptions; pp5-6), chapter total +7.5M (p1), 71107 +0.7M (p4), 71102 +0.4M (p3); 59109 (p2). The inventory rows `score_matching_inventory.md:75-79, 150-156` agree with these pages.
**Not verified on a page or not stated by CBO (flagged):**
1. ~~The yml values~~ now verified (36/36 cells match the fetched file). Income concept of the bands now read from the code (second fetch): household weekly earnings x 4 against the annual guideline / 12, three bands used. Still not stated anywhere I could read: the rates' provenance (source, vintage, method), how `hhinc` is built from the CPS columns (upstream modules and `inputs/microdata.csv` not fetched), and the year of the guidelines.
2. The share of Medicaid losers who go to marketplace versus employer for 61377 options 1-4 and 61837 71115: not in the letters (only the not-uninsured total, derived by subtraction; for 71115 stated as 1.3M "other sources").
3. The total losing Medicaid under 71119 (5.7M) and the uninsured shares (0.93 for 71119, and all of the 61377 shares): sums or ratios of printed numbers.
4. Effective dates for 61377 option 2 (none beyond the Oct 1, 2025 enactment assumption) and option 4 (not separate from option 3's Oct 2028 caps).
5. Whether CBO's "without health insurance" is any-source: not defined in the letters.
6. That unsubsidized marketplace purchase remains open to 71119-barred people: not stated in 61837 or 61506; the Phase 2 consensus citation to 61506 p4 is not supported by the text.
7. Not re-read here: 61734 (Sept 2025) and the CBO 60437 +0.5M Medicaid figure (read in an earlier task on 60437 p5; unrelated to the Medicaid-loss comparators).
