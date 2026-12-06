# CBO score-matching inventory (prep for step 5, "broader score matching")

Written 2026-11-26 (side session of session 12). Scoping only: no model code was run or changed.

**Sources read:** every PDF and spreadsheet in `references/cost_estimates/`, plus the public-option report (`references/single_payer_public_option/57020_*`) because the manifest cites it. Text was extracted with `pdftotext`; spreadsheets were read with `openpyxl`. Every figure below is copied from those files. Implied figures (simple arithmetic on CBO's numbers) are marked "implied".

**Conventions in CBO's documents:** budget figures are by fiscal year, coverage and premiums by calendar year. Coverage is rounded to 0.1M, so a +0.2M target carries ±0.05M of rounding (±25%). The premium tax credit (PTC) cost is split between outlays (refundable part) and revenues (the part that offsets tax liability). 60437 publishes the total PTC cost; most other letters publish only outlays, revenues and the net deficit.

**What the replica has (as of d4dbb19 plus session 12 work in progress):** 2026 base year calibrated to CBO's coverage baseline; singles and families nested logit; real 2026 plans and silver loading; premium loop; opt-in employer offer response (permanent and temporary κ); PTC eligibility with the 2023 family-glitch fix (`choice_model/R/07_family_data.R:86`); Medicaid/CHIP eligibility from PolicyEngine 2026 rules with state expansion status; legal status in three classes (native, lawfully present, not lawfully present; `base_file/R/legal_status/README.md` notes no sub-status split). Projection years 2027-2036 are being built (`choice_model/R/13_projection.R`, D18), with Medicaid and marketplace baselines aligned to CBO's February 2026 baseline, which already contains P.L. 119-21.

---

## 1. Main findings

1. **Many of CBO's published coverage effects are not HISIM2 output.** Medicaid enrollment losses come from CBO's Medicaid enrollment model and state-response assumptions (61377, 61837, 59109). Special enrollment period, verification and repayment effects come from administrative data and the literature (61734, 61506). Immigrant take-up under section 71301 is an off-model calculation from USCIS and State Department counts (61734, p. 8-9). Matching those numbers would test our inputs, not the replica. The informative targets are the ones where HISIM2 does the work: changes to the subsidy schedule, eligibility rules that open or close an alternative, and where people go when an option disappears.
2. **Cost has never been matched.** β, θ and κ are fitted to coverage in 60437 and S.3385. Neither the credit cost nor its split between new and existing enrollees has been compared with CBO, and 60437 publishes both. That is the cheapest and most informative next test, and a pre-score needs dollars.
3. **Three documents carry no usable target.** The CHOICE Arrangement Act scores zero (it codifies a 2019 rule already in the baseline). 56620 and 57020 are design reports with no policy estimates; 56620 has one HISIM2 table on who was uninsured in 2019.
4. **The Medicaid letters agree on one ratio.** Across five Medicaid financing scenarios, CBO puts 44% to 50% of people who lose Medicaid into uninsurance and the rest into employer or marketplace coverage. That allocation is HISIM2-type work and is a good target for the model's weakest margin (Medicaid response +0.14 to +0.22M against CBO's +0.4 to +0.5M).
5. **CBO has published that allocation by income band** (added 2026-11-26). CBO's Medicaid labor supply model on GitHub carries `parameters/alternate_coverage_rates.yml`: the shares of people losing Medicaid who gain marketplace or employer coverage, by FPL band, separately for eligibility ending and for failing a work requirement. It also has the number of people subject to P.L. 119-21's work requirement by year and the number of HIUs losing Medicaid for other reasons, by eligibility group. See rank 3 and section 4.

---

## 2. Ranked next scores to match

| Rank | Target | When | Effort | Why |
|---|---|---|---|---|
| 1 | **Cost side of the scores already matched for coverage** (60437 decomposition; 61734 and S.3385 deficit paths) | Part now (base year), rest after projection years | Small | Tests the credit formula, benchmark levels and the income mix of entrants, none of which entered the fit. Pre-scoring needs dollars. |
| 2 | **Family glitch, mirror image** (58313, Table 4) | Now (base year) | Small | Held-out margin: within-family firewall and employer-to-marketplace switching by families with offers. Same subsidy regime as our base year. |
| 3 | **Where Medicaid losers go** (61377 options 1-4; 61837 section 71115; CBO's coverage rates by FPL band from the Medicaid labor supply model) | New feature: state expansion switch | Medium | Five CBO scenarios give an uninsured share of 0.44-0.50, and CBO's parameter file gives the marketplace and employer shares by FPL band; tests the Medicaid, marketplace and uninsured margins together. Also the foundation for Medicaid expansion and eligibility write-ups (section 4). |
| 4 | **Applicable-percentage indexing** (61734, "Modify the Premium Adjustment Methodology") | Now; 2035 level after projection years | Small | A small parametric change on the current-law schedule: a different point on the demand curve from the enhanced-credit scores. Template for schedule bills. |
| 5 | **Annual paths of the temporary and permanent extensions** (S.3385 / H.R. 1834; 61734 Table 2) | After projection years, plus transition rules | Medium | Tests projection years. Lower rank because CBO's timing assumptions (premiums already set, partial-year enrollment, persistence after 2028) are judgmental, so a miss is hard to read. |

### Rank 1. Cost of the enhanced credits

**Targets (60437, June 2024 baseline, averages or totals over 2025-2034):**
- PTC cost +$415B ($250B outlays, $164B lower revenues).
- 6.9M new marketplace enrollees with an average annual credit of $5,370: $369B, 89% of the PTC increase. Implied: $46B over the decade for people enrolled under current law.
- Table 3, new enrollees by FPL (millions; average credit; total cost):

  | FPL | Enrollees | Share | Avg credit | Cost |
  |---|---|---|---|---|
  | Below 400% | 3.4 | 50% | $7,510 | $255.4B |
  | 400-499% | 1.4 | 20% | $4,190 | $58.1B |
  | 500-599% | 1.0 | 14% | $2,980 | $29.0B |
  | 600-749% | 0.7 | 10% | $2,560 | $17.1B |
  | 750%+ | 0.4 | 6% | $2,030 | $8.9B |

- About 30% of enrollees (about 7M) in fully subsidized plans.
- Other lines: Medicaid/CHIP +$21B, BHP and 1332 waivers +$17B, other outlays -$13B, revenue +$101B from compensation shifting to wages, about $3B in employer penalties; deficit +$335B. People leaving employer coverage lose an average tax benefit of $4,350.

**Also:** 61734 permanent extension, deficit +$349.8B over FY2026-2035 (outlays $295.7B, revenues -$54.1B), annual lines in Table 1. S.3385 deficit +$82.9B over FY2026-2035 (outlays $17.1B, $27.5B, $23.2B in FY2026-2028).

**What the replica needs:** base year: the new-enrollee credit by FPL band, the incumbent credit increase and the fully subsidized share, all computable from current runs (credit outlays are already computed: $88.6B for the modeled pool under current law). Projection years: annual PTC cost for the decade. Revenue offsets (the $101B wage shift) need marginal tax rates and wait.

**Caveats:** compare in comparable dollars (CBO's averages are nominal over 2025-2034, roughly 2029-2030 price levels; the base year is 2026). Report at both the model's premium path and CBO's, per item 2c (the premium gap moves credit outlays by $4-9B a year).

**Validation value: high.** None of these numbers was used in fitting. The income mix of entrants is already a known miss (model 23% above 400% FPL against CBO's 50%, `choice_model/README.md` session 8), so the cost test will show how much that miss costs in dollars.

### Rank 2. Family glitch

**Target (58313, July 2022, May 2022 baseline, averages over 2023-2032):** finalizing the proposed rule raises nongroup enrollment by 0.9M: employer -0.6M, uninsured -0.4M, Medicaid/CHIP +0.1M. Deficit +$33.6B (outlays +$43.7B, revenues +$10.1B).

**What the replica needs:** the fix is current law in the replica. A switch that applies the self-only affordability test to the whole family (the pre-2023 rule) and the comparison "fix vs glitch" gives the mirror image. Run household-only and with the permanent κ, since CBO does not say whether offers respond.

**Caveats:** different vintage and population (2022 baseline). The subsidy regime matches: the May 2022 baseline predates the 2022 reconciliation act, so 2023-2032 current law was the original ACA schedule (58313 Table 1: 2.04% to 9.70% in 2023), as in our 2026 base year. The estimate is for the proposed rule; the final rule (October 2022) may differ in detail (not checked here).

**Validation value: high.** Untouched by the enhanced-credit fit, and it isolates the families GNL and the firewall logic.

### Rank 3. Where people who lose Medicaid go

**Targets (2034):**

| Source | Medicaid change | Uninsured change | Uninsured share (implied) |
|---|---|---|---|
| 61377 option 1, expansion FMAP to regular FMAP | -5.5M | +2.4M | 0.44 |
| 61377 option 2, no provider-tax hold-harmless | -8.6M | +3.9M | 0.45 |
| 61377 option 3, per-enrollee caps, all groups | -5.8M | +2.9M | 0.50 |
| 61377 option 4, per-enrollee caps, expansion only | -3.3M | +1.5M | 0.45 |
| 61837 section 71115, provider taxes (P.L. 119-21) | -2.4M (1.3M to other coverage) | +1.1M | 0.46 |

**CBO's coverage rates after losing Medicaid, by FPL band** (`US-CBO/medicaid-labor-supply-model`, commit b363943, 2026-07-27, `parameters/alternate_coverage_rates.yml`; the uninsured column is implied as 1 minus the other two):

| FPL band | Eligibility ends: marketplace | Eligibility ends: employer | Eligibility ends: uninsured (implied) | Work requirement: marketplace | Work requirement: employer | Work requirement: uninsured (implied) |
|---|---|---|---|---|---|---|
| 0-50% | 0 | 0.0659 | 0.934 | 0 | 0.0173 | 0.983 |
| 50-100% | 0.3679 | 0.1855 | 0.447 | 0 | 0.0805 | 0.919 |
| 100-138% | 0.3677 | 0.2371 | 0.395 | 0 | 0.1444 | 0.856 |
| 138-200% | 0.3525 | 0.2433 | 0.404 | 0 | 0.0454 | 0.955 |
| 50-200% (pooled) | 0.3627 | 0.2219 | 0.415 | 0 | 0.0901 | 0.910 |
| 200%+ | 0.2332 | 0.2735 | 0.493 | 0 | 0.0444 | 0.956 |

- The eligibility-ending rates match the 0.44-0.50 ratios above, so the letters and the parameter file tell one story.
- Work-requirement marketplace take-up is 0 by statute (§71119 bars the credit).
- 37% marketplace take-up at 50-100% FPL, where credits normally start at 100%, fits people whose annual income is low but whose projected income is above 100% (the replica already uses projected income). This is our reading; the file does not say.
- The repo does not say where the rates come from. They look like HISIM2 output (they are the allocation HISIM2 performs), but that is unconfirmed.

Cost hook: option 1's offsetting cost from more employer and marketplace enrollment is $150B over 2025-2034. Option 5 (repeal the eligibility and enrollment rule, 2.3M fewer on Medicaid, 0.6M more uninsured) is not comparable: about 60% of those losing Medicaid are dual enrollees who keep Medicare.

**What the replica needs:** a switch that removes ACA-expansion eligibility in a chosen set of states (adults below 100% FPL fall into the coverage gap; 100-138% become credit-eligible), sized so Medicaid falls by the CBO amount, then the allocation. Projection years help (CBO's numbers are 2034) but the ratio can be tested in the base year.

**Caveats:** CBO's state responses also cut optional categories and add procedural barriers, so some losers are still eligible on paper; a pure expansion repeal is a stylized version of that mix. Which states drop expansion is not published.

**Validation value: high** for the Medicaid and low-income marketplace margins, where the model is weakest.

### Rank 4. Applicable-percentage indexing

**Target (61734):** nullifying the June 2025 rule's premium adjustment methodology raises deficits by $14.4B over FY2026-2035 and coverage by 0.2M in 2035. The rule measures premium growth with NHEA private premiums excluding Medigap (+67% over 2013-2025) instead of employer premiums (+60%).

**What the replica needs:** lower the applicable percentages, the affordability threshold and the out-of-pocket limits by about 1.60/1.67 = 0.958 (implied; check the exact statutory formula and CMS's 2026 parameters before running). Base year for the response; projection years for the 2035 level and the 10-year cost.

**Caveats:** +0.2M is within rounding of 0.15-0.25M, so the cost ($14.4B) is the sharper target.

**Validation value: medium.** Marginal response at the current-law schedule, cheap to run.

### Rank 5. Annual paths

**Targets:** S.3385: insured +0.4M (2026), +3.0M, +4.0M, +1.1M (2029); benchmark premiums 0%, -5.7%, -9.0%, -3.3%; 2028 composition (marketplace +6.2M, Medicaid/CHIP +0.4M, outside -0.5M, employer -2.1M) already fitted. H.R. 1834 is the same except +0.1M in 2026 (later enactment) and a deficit of $80.6B. 61734 permanent: insured 2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8M (2026-2035); benchmark premiums -7.6% on average, -2.4% in 2026 (50% chance that 2026 premiums are not re-set).

**What the replica needs:** projection years plus a transition layer (partial-year 2026, premiums set a year ahead, persistence after expiry).

**Validation value: medium.** The steady-state years (2027-2028 for S.3385, 2030-2035 for 61734) are a real test of projection years; the transition years mostly test assumptions.

---

## 3. Full inventory

Status codes: **A** = base year now; **B** = after projection years; **C** = needs a new feature (named); **X** = not a useful target.

| Document | Policy | CBO coverage effect | CBO cost effect | Years | Status | Effort | Validation value |
|---|---|---|---|---|---|---|---|
| 60437 (Jun 2024) | Permanent enhanced PTC | +3.4M insured; marketplace +6.9 (subsidized +7.4, unsubsidized -0.6); Medicaid/CHIP +0.5; outside -0.5; employer -3.5 | Deficit +$335B; PTC +$415B; new enrollees $369B; Table 3 by FPL | Avg 2025-2034 | Coverage: fitted (D17). Cost: A / B | Small | High (cost) |
| 61734 (Sep 2025), policy 1 | Permanent enhanced PTC | +3.6M (2030), +3.8M (2035); path from 2.0M (2026) | Deficit +$349.8B (outlays $295.7B, revenues -$54.1B); benchmark -7.6% | 2026-2035 | B | Small | High (cost, path) |
| 61734, policy 2 | Nullify June 2025 marketplace rule | +0.2M (2030), +0.3M (2035) | +$40.3B | 2026-2035 | Split, below | | |
| | AV de minimis range back to -2/+2 | 0 | +$20.1B; benchmark +2.0% (2035), small group +0.7% | | C: plan AV re-pricing (step 6 plan-generosity adjustment) | Medium | Low-medium |
| | Premium adjustment methodology | +0.2M (2035) | +$14.4B | | A / B | Small | Medium (rank 4) |
| | Enrollment periods, income-inconsistency extension, past-due premiums | +0.1M (2035) | +$5.5B | | X (administrative frictions) | | Low |
| 61734, policy 3 | Repeal P.L. 119-21 marketplace sections (sequential) | +2.8M (2030), +2.9M (2035) | +$271.9B | 2026-2035 | Split, below | | |
| | 71301 immigrant PTC restriction | +1.0M (2035) | +$91.4B | from 2027 | C: lawful-presence sub-status (LPR vs refugees, asylees, TPS, nonimmigrants); CBO's take-up is off-model | Large | Low-medium |
| | 71302 immigrants below 100% FPL | +0.2M (2035) | +$27.3B | from 2026 | C: five-year-bar flag; replica already requires 100% FPL except CPS reporters | Medium | Low |
| | 71304 income-based SEP | +0.8M (2035) | +$79.0B | from 2026 | X (historical SEP data) | | Low |
| | 71303 pre-enrollment verification | +0.9M (2035) | +$54.9B | from 2028 | X (reenrollment literature) | | Low |
| | 71305 repayment limits | <0.1M | +$19.3B | from 2026 | X (JCT, historical repayments) | | Low |
| S.3385 (Dec 2025) | Enhanced PTC through 2028 | +0.4, 3.0, 4.0, 1.1M (2026-2029); 2028: marketplace +6.2, Medicaid +0.4, outside -0.5, employer -2.1 | Deficit +$82.9B; benchmark 0, -5.7, -9.0, -3.3% | 2026-2029 | 2028 fitted (temporary κ); path B + transition | Medium | Medium (rank 5) |
| H.R. 1834 (Jan 2026) | Same, enacted January 2026 | +0.1M in 2026, else as S.3385 | +$80.6B | 2026-2029 | As S.3385 | | Duplicate |
| 58313 (Jul 2022), part 1 | Permanent enhanced PTC, 2022 vintage | -2.2M uninsured; marketplace +4.8 (subsidized +5.2, unsubsidized -0.4); Medicaid +0.2; outside -0.5; employer -2.3 | Deficit +$247.9B (outlays $181.4B, revenues -$66.5B); PTC +$305.5B; new enrollees 4.8M at $4,980, $242.2B | Avg 2023-2032 | A (vintage mismatch) | Small | Low-medium: shows CBO's employer response grew from -2.3M to -3.5M between vintages |
| 58313, part 2 | Family glitch fix (proposed rule) | Nongroup +0.9M; employer -0.6; uninsured -0.4; Medicaid +0.1 | +$33.6B (outlays $43.7B, revenues +$10.1B) | Avg 2023-2032 | A (mirror image) | Small | High (rank 2) |
| 61367 (Aug 2025) + uninsured data | P.L. 119-21, all of Title VII | Uninsured +10.0M (2034): Medicaid policies +7.5, marketplace +2.1, interactions +0.3; path 1.3M (2026) to 10.0M | Distributional only | 2025-2034 | X as a whole; already reflected in the projection baseline alignment (D18j) | Large | Low (mostly off-model) |
| 61506 (Aug 2025) | P.L. 119-21 marketplace provisions | +2.1M uninsured (2034) after -0.3M interactions; 1.8M lose advance PTC, 0.4M (22%) of them have unaffordable employer offers | Benchmark -0.6% (2034) | 2034 | C / X | | Low; the 22% share is a check once 71301 exists |
| 61837 (Oct 2025) | P.L. 119-21 Medicaid chapter | +7.5M uninsured (2034) | -$886.8B | 2025-2034 | Split, below | | |
| | 71119 community engagement (work requirements) | +5.3M uninsured; 2.9M fail, 2.8M procedural; few to employer, none to PTC | -$317.0B | from 2027 | C: work-requirement eligibility flag plus exogenous procedural loss | Medium-large | Low as validation (allocation fixed by statute); high as a pre-scoring feature |
| | 71115 provider taxes | Medicaid -2.4M, 1.3M to other coverage, +1.1M uninsured | -$182.7B | rising to 2034 | C: state expansion switch | Medium | High (rank 3) |
| | 71107 six-month redeterminations | +0.7M | -$58.0B | from 2027 | X (Medicaid enrollment model) | | Low |
| | 71102 eligibility and enrollment rule moratorium | +0.4M | -$53.6B | | X | | Low |
| | 71101 Medicare Savings Programs rule moratorium | 0 (duals -0.8M) | -$66.0B | | X (65+ and duals) | | None |
| | 71116 state-directed payments | 0 | -$149.4B | | X (provider payments) | | None |
| 61377 (May 2025) | Five Medicaid options | Medicaid -5.5 / -8.6 / -5.8 / -3.3 / -2.3M; uninsured +2.4 / +3.9 / +2.9 / +1.5 / +0.6M (2034) | Deficit -$710B / -$668B / -$682B / -$225B / -$162B; option 1 offset +$150B | 2025-2034 | Options 1-4: C (state expansion switch); option 5: X (duals) | Medium | High for the allocation ratio (rank 3) |
| 59109 / 59102 (Apr 2023) | H.R. 2811 Medicaid work requirements, adults 19-55 without dependents | 15M subject; 1.5M lose federal funding; 0.9M kept on state funds, 0.6M uninsured | -$108.7B (2023-2033); state cost $65B | 2023-2033 | C (work requirements) | Medium-large | Low (the 60/40 state split is an assumption) |
| 59102 Section 201 table (May 2023) | COVID-era rescissions | n/a | -$29.5B outlays | | X (not health coverage) | | None |
| H.R. 3799 RCP 118-9 (Jun 2023) | CHOICE Arrangement Act (ICHRA codification), AHPs, stop-loss | Title I AHPs: +200k AHP enrollees a year after 2028, 40k previously uninsured; Title II (ICHRA): no effect | Total +$348M (2023-2033); AHP title +$579M; ICHRA title $0 | 2023-2033 | X (zero score; AHPs would need a new market segment) | | None |
| Ways and Means June 7, 2023 markup | Nine bills incl. H.R. 3799 and the HSA telehealth safe harbor | No coverage figures | H.R. 1843 revenue -$5.1B; H.R. 3799 $0 | 2023-2033 | X | | None |
| 56620 (Oct 2020) | Near-universal coverage approaches | No policy estimates. Figure 1 (HISIM2): 30M uninsured in 2019; 20.0M eligible for subsidized coverage (2.2 ACA Medicaid, 2.9 other Medicaid/CHIP, 5.5 marketplace subsidies, 9.4 employer), 9.8M not (4.0 not lawfully present, 3.2 below FPL in non-expansion states, 2.6 income too high) | None | 2019 | A as a descriptive check (compare shares, not levels) | Small | Low-medium (eligibility assignment) |
| 57020 (Apr 2021) | Public option design | No estimates (repeats 56620's shares) | None | | X until a public-option feature exists | | None |

---

## 4. Features that would be needed for the likely next bills (not for validation)

Ordered by how often they appear in the estimates above:
1. **State Medicaid behavior** (expansion repeal or take-up, state-funded coverage): 61377, 61837 §71115, 59109.
2. **Work requirements and procedural loss** (eligibility flag from CPS work hours, age, dependents, disability; procedural loss exogenous): 61837 §71119, 59109. CBO's own counts come from its Medicaid model, so the replica would take the enrollment loss as an input and do the allocation. CBO's labor supply repo supplies both the counts and a CPS exemption flag (below).
3. **Lawful-presence sub-status** (LPR vs other lawfully present; five-year bar): 61734 §71301-71302, 61506.
4. **Plan actuarial value re-pricing** (needs the step 6 plan-generosity adjustment): 61734 AV range.
5. **Administrative frictions** (SEP, verification, reenrollment): best treated as exogenous take-up shifters, as CBO does.
6. **ICHRA, AHPs, public option:** no current CBO number to match.

### Medicaid expansion and eligibility: what we have (added 2026-11-26)

Owner plans future write-ups on Medicaid expansion and broader Medicaid eligibility. Not the immediate task; this records what is on hand.

**In the replica now:**
- Medicaid/CHIP eligibility from PolicyEngine 2026 rules, with each state's expansion status (base file `06_taxes_eligibility.R`; held at 2026 in projection years, D18 (i)).
- Medicaid is an alternative in the singles and families choice sets, with calibrated shifters (weighted mean about $3,790 for singles in `choice_model/README.md`'s known-issues table, from an earlier calibration).
- Projected income for credit eligibility, so people who lose Medicaid at 100-138% FPL in a state that drops expansion become credit-eligible.
- Missing: a switch to change expansion status or income limits by state, and any treatment of procedural loss or state-funded coverage.

**From CBO, for gains and losses of eligibility:**
- Losses: the coverage rates by FPL band above; 61377 options 1-4 and 61837 §71115 (Medicaid change and uninsured change, 2034).
- Work requirements (`medicaid-labor-supply-model`, January 2025 baseline):
  - people subject to and not exempt from P.L. 119-21's requirement: childless adults 0 in 2026, 2.6M in 2027, 4.0M in 2028, 7.3M in 2029, 8.2M in 2030, rising to 8.5M in 2034; parents with children 14 or older 0.5M (2027), 0.7M, 1.3M, 1.5M from 2030;
  - a CPS ASEC 2022-2024 microdata file (adults 19-64, `inputs/microdata.csv`) with CBO's exemption flag (`exempt_wr`), potential hours and wages, and HIU identifiers. Redistribution is restricted under IPUMS terms; use it to copy the method, not as data to ship.
- Other P.L. 119-21 Medicaid losses (`number_hius_affected_end_eligibility.yml`, HIUs, millions, 2034): expansion adults ("Adults NE") -2.9, other adults -0.4, children -0.2, disabled -0.4; annual paths from 2026.
- CBO's dollar value of Medicaid per enrollee (`dollar_value_medicaid.yml`, used for the labor supply response): expansion adults $3,895, other adults $2,208, children $1,581, disabled $12,517. A different concept from our shifters; a sanity check only.
- Baseline context: CBO's pre-P.L. 119-21 baseline had the share of potentially eligible adults living in expansion states rising from 72% (2024) to 80% (2035) (61377); after P.L. 119-21, CBO assumes no further expansions (61837).

**Gaps for expansion write-ups:** our library has no CBO score of an eligibility *gain* (remaining states expanding, a federal fallback for the coverage gap, or higher income limits). Candidates to look for: the Medicaid coverage-gap provision in CBO's 2021 Build Back Better estimates, and any option in CBO's *Options for Reducing the Deficit* or *Budget Options* volumes on expansion. Not checked; figures not in hand.

**Other CBO repos checked 2026-11-26:**
- `T-MSIS-Person-Summary-File` (commit 3885fdd): SAS/SQL that builds CBO's Medicaid person-year file. Runs only in CBO's restricted T-MSIS environment. Its requirements spreadsheet defines eligibility groups and enrollment spans: useful only if we split Medicaid by eligibility group.
- `means_tested_transfer_imputations` (commit 08764f6, 745 MB): Medicaid/CHIP underreporting adjustments for CPS ASEC 1980-2025, built for distributional analysis. CBO's README says not to use it for state-level analyses, causal analyses or policy simulations. At most a cross-check of the base file's Medicaid reporting adjustment by income quintile.

## 5. Not checked here

- Whether the final family-glitch rule (October 2022) differs from the proposed rule CBO scored.
- The exact indexing formula behind rank 4's 0.958 factor.
- CBO's American Rescue Plan score (H.R. 1319) is still missing from `references/` (MANIFEST item 4); it would add a temporary-extension point with 2021 data.
