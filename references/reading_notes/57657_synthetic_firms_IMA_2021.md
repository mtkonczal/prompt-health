# CBO 57657: Data and Methods for Constructing Synthetic Firms in CBO's Health Insurance Simulation Model, HISIM2 (presentation to the International Microsimulation Association, Ben Hopkins, December 2, 2021)

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/model_docs/57657_synthetic_firms_IMA_presentation_2021-12.pdf`. 23 PDF pages (cover plus 22 numbered slides; the extract shows an empty PDF p.24). Page convention: printed slide number = PDF page minus 1 (PDF p.2 is printed 1; PDF p.23 is printed 22). Read in full from the raw text extract; figures read from the PDF images on PDF pp.4, 10, 16, 21, 22, 23. Several numbers on PDF p.10 (the data-assembly flowchart) appear only in the image, not in the text extract; they are marked "image only" below and will not machine-check. Vintage: methods behind CBO's 2021 baseline (PDF p.4 note cites "the microsimulation model underlying CBO’s 2021 baseline"); tax data for 2017. This deck is a summary of Working Paper 2021-15 (57431, read in Wave 2); it adds little that 57431 lacks except the slide 22 comparison figure and a compact data flowchart.

## (a) Verbatim quotes (methodological)

- PDF p.3 (printed 2): "HISIM2 models household decisions between different sources of health insurance coverage and employer decisions to offer health insurance or not."
- PDF p.3 (printed 2): "The model of whether employers offer their employees health insurance has a large effect on CBO’s coverage and budgetary projections."
- PDF p.4 (printed 3): "People with access to employment-based insurance usually enroll in it; others are more likely to be uninsured."
- PDF p.4 (printed 3): "Based on the microsimulation model underlying CBO’s 2021 baseline."
- PDF p.5 (printed 4): "In theory, an individual worker’s access to employment-based insurance (ESI) depends on how much the person and his or her coworkers cost to insure and how much they demand insurance."
- PDF p.5 (printed 4): "Employers offer health insurance to attract workers who demand it. That demand depends on the net premium, attractiveness, and availability of employment-based insurance relative to alternate health insurance options that the workers might choose."
- PDF p.5 (printed 4): "In firms with more than 50 workers, gross premiums depend upon the collective health care spending for workers."
- PDF p.6 (printed 5): "CBO creates synthetic firms by randomly selecting coworkers for each CPS respondent. Those firms mimic the composition of actual firms in those other data sets."
- PDF p.6 (printed 5): "Those data sets lack sufficient information on all members within households, people who don't file tax returns, hours worked, lack national representation, and other factors that are essential to estimating insurance coverage."
- PDF p.7 (printed 6): "In HISIM2, coworkers are also selected on the basis of marital status, health spending, and state of residence."
- PDF p.9 (printed 8): "CBO and the staff of the Joint Committee on Taxation (JCT) collaborated to create a novel data set with information on employee age, income, marital status, residence, and eligibility for employment-based insurance within and across firms."
- PDF p.10 (printed 9): "To create the tax-filing data set, CBO and JCT matched employers’ tax returns (Form 941) with employees’ wage and salary information returns (W-2)."
- PDF p.11 (printed 10): "CBO used data from a proprietary data set on the health spending of a sample of enrollees in employment-based insurance (ESI) plans to measure the correlation in the health spending of ESI policy holders that are employed by the same firm."
- PDF p.13 (printed 12): "1. The traits used to select coworkers for synthetic firms should be strongly correlated with demand for employment-based health insurance."
- PDF p.13 (printed 12): "3. The method should produce realistic heterogeneity among firms with respect to those traits."
- PDF p.14 (printed 13): "CBO used the following traits to create synthetic firms: age, earnings, marital status, health spending, state of residence, and eligibility to receive an offer of employment-based insurance."
- PDF p.16 (printed 15): "The agency used the k-means clustering algorithm to identify different types of firms."
- PDF p.16 (printed 15): "Each synthetic firm mimics one of the many types of actual firms identified in the tax-filing data set"
- PDF p.17 (printed 16): "For example, the agency specified the age, earnings, and marital status of individuals’ coworkers on the basis of their own age, earnings, and marital status, as well as the size of their firm and whether or not they were offered health insurance according to the distribution of the same at actual firms of the same type in the tax-filing data set."
- PDF p.18 (printed 17): "To populate a synthetic firm around the individual worker, CBO randomly drew people from the CPS who had the desired age, earnings, marital status, residence, and health care spending categories and who worked for firms of the same size that similarly did or did not offer health insurance."
- PDF p.20 (printed 19): "3. It compared the simulated effects of policies on employees’ demand for an offer of health insurance from their employers on the basis of (i) the preferences of a single worker at a firm and (ii) the preferences of the entire synthetic firm’s workforce."
- PDF p.21 (printed 20): "The distribution of firms and workers are broadly similar in HISIM2 and the tax-filing data set by age, wage, marital status, and firm size."
- PDF p.22 (printed 21): "To maintain the confidentiality of workers and firms in the tax-filing data set, the medians are calculated from rounded-value probability distribution functions."
- PDF p.23 (printed 22): "Modeling firms’ behavior using only a single worker may result in firms that are too responsive to a narrowly targeted policy that substantially affects only a small number of workers."
- PDF p.23 (printed 22): "Using a synthetic firm approach without sufficient variation in firm types may result in firms that are too unresponsive to a policy that substantially affects only a small number of firms."
- PDF p.23 (printed 22): "The dollar values in parentheses indicate how much less or more a worker would be willing to pay for employment-based insurance than the person currently pays."
- PDF p.23 (printed 22): "In the case of workers who are not newly eligible, for example, the change in willingness to pay is between −$100 and $100 for 99% of employers under an approach focusing on an individual worker."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| December 2, 2021 | presentation date | 2021 | cover | 1 | stated |
| 2017 | year of coverage chart (people under 65 by ESI access) | 2021 baseline model | 3 | 4 | stated |
| more than 50 | workers; firms whose gross premiums depend on collective spending | 2021 | 4 | 5 | stated |
| Example worker: Age 25, Income $40,000, Firm Size 12 | illustrative | 2021 deck | 6 | 7 | stated |
| Example coworker grid: <30 $25,000; <30 $40,000; 30–54 $50,000; 30–54 $68,000; >54 $60,000; >54 $80,000 | illustrative | 2021 deck | 6 | 7 | stated |
| 10% Sample of Small Employers and Universe of Large Employers, Forms 941 (2017) | tax-filing data set frame | 2017 | 9 | 10 | stated (image only, not in text extract) |
| "drop 90% of large employers that did" (offer) | sampling step after imputing offer status | 2017 | 9 | 10 | stated (image only) |
| 0.4 Million Firms; 13.5 Million Workers | tax-filing data set size | 2017 | 9 | 10 | stated (image only) |
| Forms 1040 (2011–2017) | marital status imputation source | 2017 | 9 | 10 | stated (image only) |
| six traits (age, earnings, marital status, health spending, state, offer eligibility) | coworker selection traits | 2021 | 13 | 14 | stated (list) |
| three steps | construction procedure | 2021 | 14 | 15 | stated |
| Firm size classes: Small (<25 employees), Medium-Sized (25-100 employees), Large (100+ employees) | firm size classes in comparison chart | 2017 | 20 | 21 | stated (figure axis labels) |
| 99% | share of employers with WTP change between −$100 and $100, workers not newly eligible, single-worker approach | Medicaid expansion simulation | 22 | 23 | stated |
| −$100 to $100; −$100 to −$1,000; $100 to $1,000; <−$1,000; >$1,000 | WTP change bins | Medicaid expansion simulation | 22 | 23 | stated |

Figure readings (approximate, read from bar heights, not printed values; not machine-checkable): PDF p.4, among people under 65 in 2017 with access to ESI, ESI about 85% and uninsured about 4%; without access, Medicaid/CHIP/Medicare about 58%, nongroup about 17%, uninsured about 24%. PDF p.23, workers newly eligible for Medicaid: share of employers with a large WTP decrease (<−$1,000) about 32% under the single-worker approach vs about 3% under synthetic firms; small decrease (−$100 to −$1,000) about 30% vs about 41%. PDF p.21, large firms (100+) hold about 72% of workers.

## (c) Methodology relevant to us

1. **Why firms matter.** CBO states the offer model "has a large effect" on coverage and budget projections (PDF p.3).
2. **Data.** CBO-JCT tax-filing data set: Forms 941 linked to W-2s, plus Business Entity File, SSA Death Master File, 1040s, 1095-B/C, and MEPS-IC/HC for offer and eligibility imputation (PDF p.9-10). A proprietary claims data set gives within-firm correlation of ESI holders' health spending (PDF p.11). Image-only details: a 10% sample of small employers and the universe of large employers (2017), 90% of large offering employers dropped, yielding 0.4M firms and 13.5M workers (PDF p.10).
3. **Construction (three steps, PDF p.15-18).** k-means firm types on the joint age-earnings(-marital) distribution; desired coworker composition conditional on the worker's own age, earnings, marital status, firm size and offer status from same-type firms; coworkers drawn from CPS with matching categories, same size class and same offer status. Health spending and state assigned similarly (PDF p.17). Industry is not among the traits (PDF p.14; consistent with 57431).
4. **Validation.** Marginals by firm size, age, marital status and earnings match the tax data broadly (PDF p.21); coworker average age by own age matches including cross-firm dispersion by size class (PDF p.22).
5. **Why firm averaging (PDF p.23).** In a Medicaid expansion simulation, the single-worker approach produces many large WTP decreases among newly eligible workers; the synthetic-firm approach dilutes them across coworkers. CBO warns both ways: single-worker is too responsive to narrowly targeted policy; synthetic firms without enough firm-type variation are too unresponsive. My inference: CBO's chosen middle is heterogeneous coworker mixes, not targeting.
6. **Medicaid expansion lowers ESI WTP** for newly eligible workers (PDF p.23 figure title and panels). For Phase 3 my inference is the converse: removing eligibility raises WTP for an offer, which in CBO's deterministic firm model can produce offer gains (see 56303 note (c) derivation).

## (d) NOT STATED

- Number of firm types (57431 Table 1 gives 241), the size cap (57431: 300), and the k-means inputs in detail.
- Whether the slide 22 Medicaid expansion simulation used the 2021 baseline vintage, and what share of all workers were newly eligible.
- Any statement about the firm objective function, coefficients, switching costs or wage pass-through (this deck is about construction only).
- Whether ineligible coworkers' preferences enter the firm WTP average (57431 says they do not).
- Exact numbers behind the figures on PDF pp.4, 16, 21-23.

## (e) Conflicts or confirmations versus our plan and code

1. **Our cells are the "too unresponsive" failure mode for narrowly targeted policy, and the "too responsive" failure mode does not apply.** CBO: synthetic firms without enough firm-type variation are too unresponsive to policies that hit a small number of firms (PDF p.23). What we do: one average WTP change per cell of size x major industry x wage band x state group, pooled to coarser levels when small (`choice_model/R/11_employer_offers.R:24-30`, `:182-191`, `:200-202`). A cell mixes many real firms, so a policy concentrated in a few firm types (for example Medicaid loss among low-wage workers in expansion states, Phase 3; or targeted employer rules, Phase 4) is diluted across the whole cell. The wage-band split partly offsets this for income-targeted policy, but it does so by sorting coworkers by own wage, which CBO does not do (D41(b)). **MEDIUM** for Phase 3 (employer channel is a small part of the Medicaid-loss outcome) and **MEDIUM-HIGH** for Phase 4 (supports D41(b): richer, mixed coworker composition rather than individual targeting).
2. **Industry is not a coworker-selection trait.** Confirms D41(b) (PDF p.14). But see the 56303 note (e)1: in the 2020 vintage, industry enters CBO's offer intercepts. **LOW** (refinement only).
3. **Coworker composition depends on own offer status and firm size class.** CBO draws coworkers only from workers at firms of the same size that "similarly did or did not offer" (PDF p.18). Our cells use all holders in the cell; non-offering firms are not modeled as making a decision (we model drops only, `11_employer_offers.R:40-44`). Consistent with drop-only, but it means CBO has firm WTP for non-offerers and we do not; needed if offer gains are added. **MEDIUM** (Phase 4 design).
4. **Health spending of coworkers and within-firm correlation.** CBO assigns coworker health spending with a correlation measured from claims data (PDF p.11, p.17), which matters for firm premiums (PDF p.5: in firms over 50, gross premiums depend on collective spending). Our ESI premiums are flat ($1,530 single, $7,260 family, `p4_offer_diag_report.md`, Limitations). Already a NewPath Phase 4 task; this confirms it. **LOW-MEDIUM**.
5. **Phase 3 access check.** The PDF p.4 figure (approximate readings) shows people without ESI access are far more likely to be uninsured (about 24%) than people with access (about 4%). Not a comparator (2017, all under 65, not Medicaid losers); no change. **LOW**.
