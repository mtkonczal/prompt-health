# Other modelers' estimates of the enhanced ACA premium tax credits (ePTC)

An illustrated version with charts is in `othermodelestimates.html` (project root).

Compiled 2026-11-26 for option A of the project write-up ("Urban and RAND" tab of `checkpoint_2026-11-26.html`): put CBO, our replica and outside estimates in one table.

Rules for this file. Every number is copied from a downloaded page or PDF, and the file path is given. "np" means the source does not publish it. Anything I computed is marked "(my arithmetic)". Where a number comes only from a secondary report, it is marked "secondary". All downloads are in `references/external/other_models/` (hashes in `SHA256SUMS.txt` there; inventory in `references/MANIFEST.md`).

**Bottom line.**
- Urban's HIPSM and CBO's HISIM2 agree that the enhanced credits raise insurance by roughly 3.4 to 4.9 million people, shift about 7 million into subsidized marketplace coverage, and pull 3 to 4 million out of employer coverage.
- Urban's gross premium effect (about 6%, "data not shown") sits between our replica's 4% to 5% and CBO's 7.6% to 9.0%. Of the three, CBO is the high end.
- RAND has published no national ePTC estimate (details in section 3). Nobody outside CBO and JCT publishes a federal cost for the 2025 to 2035 policy except CRFB's reuse of CBO's number.

---

## 1. Comparison table: extending the credits (the sign convention of our replica)

Change from current law (no enhanced credits) to enhanced credits, millions of people unless stated. "Exp. base" rows are Urban's expiration estimates with the sign flipped so they read as extension effects; the flipped figures are the same numbers.

| Source | Policy variant | Year; steady state? | Baseline vintage | Insured | Marketplace | Employer | Medicaid/CHIP | Benchmark/gross premiums | Federal cost |
|---|---|---|---|---|---|---|---|---|---|
| **CBO/JCT 60437** (letter, Jun 24, 2024) | Permanent | Average of 2025-2034 | June 2024 baseline | +3.4 | +6.9 net (subsidized +7.4, unsubsidized -0.6) | -3.5 | +0.5 | np (see 61734) | +$335B deficit, FY2025-34 (+$325B excl. 2017-act interactions) |
| **CBO/JCT 61734** (letter, Sep 18, 2025) | Permanent, enacted Sep 30, 2025 | Calendar years 2026-2035; 2026 +2.0, 2027 +3.5, 2028 +3.7, 2030 +3.6, 2035 +3.8 | Baseline through Aug 22, 2025 (post-OBBBA) | +3.6 (2030), +3.8 (2035) | np | np | np | -7.6% average, each year 2026-2035; -2.4% in 2026 (50% probability premiums not adjusted) | +$349.8B deficit, FY2026-35 (outlays +$295.7B, revenues -$54.1B) |
| **CBO/JCT S. 3385** (cost estimate, Dec 10, 2025) | Through 2028 (3 years) | 2026 +0.4, 2027 +3.0, **2028 +4.0**, 2029 +1.1 | Not stated in document | +4.0 (2028) | +6.2 | -2.1 | +0.4 | 2026 0%, 2027 -5.7%, **2028 -9.0%**, 2029 -3.3% | +$82.9B deficit FY2026-35 (+$83.4B FY2026-30) |
| **CBO/JCT H.R. 1834** (cost estimate, Jan 8, 2026) | Through 2028, enacted Jan 2026 | Same path; 2026 +0.1 | Not stated | +4.0 (2028) | +6.2 | -2.1 | +0.4 | Same as S. 3385 | +$80.6B FY2026-35 (+$81.1B FY2026-30) |
| **Our replica** (checkpoint, 2026-11-26) | Permanent (long-run employer response) | Steady state | Base file v4, 2026 CMS plans | +3.40 (fitted) | +6.65 | -3.51 (fitted) | +0.22 | -3.9% (permanent offers), -5.1% household only | Not reported as a total; household-only response adds $38.3B a year to credit outlays on the modeled population, against $88.6B under current law |
| **Our replica** | Through 2028 (temporary employer response) | Steady state, compared with CBO's 2028 | Same | +4.03 | +6.06 | -2.09 (fitted) | +0.14 | -4.6% | np |
| **Urban HIPSM, Buettgens et al.** (Sep 2025), Table 2 p. 6 | Extend vs expire; "extended and remained in effect" | **2026**, average monthly enrollment, nonelderly | HIPSM "2025": calibrated to 2025 OEP and 2025 premiums; includes OBBBA 2026 Marketplace provisions and the 2026 Integrity rule (minus provisions stayed Aug 22, 2025) | +4.9 (insured MEC 255,953k vs 251,069k); uninsured -4.77 (23,150k vs 27,915k) | +7.3 subsidized (19.0M vs 11.7M); all private nongroup +7.7 | -3.2 (147,077k vs 150,298k) | +0.4 | Expiration raises gross Marketplace premiums "6 percent higher on average", "data not shown" (about 5.7% lower under extension, my arithmetic) | np |
| **Urban HIPSM, Banthin et al.** (Jun 2024), Table A2 p. 13 | Enhanced vs original PTCs | **2025**, nonelderly | HIPSM "2024" (pre-OBBBA) | +4.07 (MEC); uninsured -3.97 (-14%) | +7.2 subsidized (sum of income bands, my arithmetic: 7,237k); all nongroup +7.9 | -4.03 | +0.22 | -5% ("data not shown") | np |
| **Urban HIPSM, Banthin et al.** (Apr 2021), Tables 2 and 4 | **Permanent** ARPA subsidies, "fully adjusted" | 2022 | Not checked | +4.2 (uninsured -4.2) | +5.1 subsidized | -0.475 | +0.366 | Nongroup premiums -15% | +$17.6B net federal spending in 2022 (CBO's score of the temporary ARPA: +$21.9B deficit in 2022, per the Urban brief) |
| **RAND COMPARE** | | **No published estimate of the 2025-26 credits.** Closest item in section 3 | | | | | | | |

Reading the Urban rows against ours.
- Urban's 2026 insured gain (+4.9M) is 1.5M above CBO's permanent average (+3.4M) and 0.9M above CBO's through-2028 peak (+4.0M). The sources do not say why; plausible reasons are in section 4.
- Urban's employer effect (-3.2M) is close to CBO's permanent -3.5M. Urban's marketplace gain (+7.3M subsidized) is close to CBO's +6.9M net.
- Urban's Medicaid/CHIP effect (+0.4M) is close to CBO's (+0.4 to +0.5M) and above ours (+0.14 to +0.22M).
- Urban reports "Full-pay nongroup" +0.4M under extension and does not split marketplace from off-marketplace, so CBO's "nongroup outside marketplace -0.5M" has no Urban counterpart.

## 2. Expiration estimates, same policy in reverse (insured and uninsured)

| Source | Comparison | Year | Uninsured change | Premiums | Notes |
|---|---|---|---|---|---|
| CBO letter, Dec 5, 2024 (mirror copy, p. 3) | Not extending vs permanent extension | 2026 / 2027 / average 2026-2034 | +2.2M / +3.7M / +3.8M | Gross benchmark +4.3% / +7.7% / +7.9% | Pre-OBBBA baseline. CBO says initial effects are smaller because some people stay enrolled temporarily (automatic renewal). |
| CBO letter, Jun 4, 2025 (mirror copy, Table 1 p. 3) | Expiration vs permanent extension | 2034 | +4.2M | np | Part of a table that totals 16.0M more uninsured with H.R. 1 (10.9M) and the proposed marketplace rule (0.9M). |
| Urban Sep 2025 | Expire vs extend | 2026 | +4.77M (+20.6%) | Gross +6% | See section 1. |
| Urban Jun 2024 / Nov 2024 Urban Wire | Expire vs extend | 2025 | +4.0M (Wire: "4 million", data tool +16%) | Gross about +5% | Wire and data tool file under `urban/`. |
| CMS Office of the Actuary, NHE projections (Jun 24, 2026), presentation slide 6 | All current law, not the credits alone | 2026 | Uninsured 28.6M (2025) to 31.6M (2026), +3.0M (my arithmetic) | np | Direct purchase 38.3M to 34.5M (-3.7M "largely due to the expiration of enhanced marketplace subsidies", forecast summary p. 1). Medicare supplemental is in "direct purchase". |
| Brookings (Fiedler testimony, Dec 17, 2025) | Expire | 2026 | "around 4 million" | "$1,000 more per year" | No own model; cites prior estimates. |
| CBPP (Sep 22, 2025) | Expire | | "about 4 million" | Insurers raise premiums "almost 20 percent" | Secondary to CBO. |

CBO's +3.8M average is for expiration of a permanent extension; its permanent-extension insured gain is +3.4M (2025-34 average, 60437) to +3.8M (2035, 61734). These are the same policy contrast measured at different dates and baselines, so they are consistent.

## 3. RAND, and other modelers

**RAND has not published a national estimate of the 2025-26 enhanced credits.** I searched RAND's COMPARE page, its ACA topic page, research reports, commentary and its work on the 2025 reconciliation law. COMPARE is still active (featured items: the 2019 CSR-loading report, the Jan 2024 Minnesota report, the Jul 2024 single-payer paper). RAND's reconciliation work (Rao, Baker, Girosi, Li, Kerber, Eibner, RRA4098-1-v2, Jun 18, 2026) covers Medicaid only. Closest items:

| Item | What it estimates | Number | Use |
|---|---|---|---|
| ASPE/RAND COMPARE, Branham, Eibner, Girosi, Liu, Finegold, Peters, Sommers, "Projected Coverage and Subsidy Impacts If the American Rescue Plan's Marketplace Provisions Sunset in 2023", ASPE Data Point HP-2022-10, Mar 23, 2022 (local: `rand/aspe_RAND_COMPARE_2022_arp_ptc_sunset_impacts.pdf`, p. 1) | ARPA credits expire after 2022 (the first sunset, before the IRA extension) | Of 19.6M individual-market insured, 3.0M (15%) become uninsured; 8.9M keep coverage with subsidy cuts averaging $406 a year; about 1.5M lose all subsidy (average $3,277 a year) but stay insured | The only COMPARE estimate of this credit structure. 2022 base, so levels are not comparable with 2026. Federal cost and premium change np. |
| RAND Minnesota (Rao, Girosi, Eibner, RR-A3074-1, Jan 24, 2024), Figs S.1 and S.2 | State uninsured 277k (2025) to 364k (2026) | Not usable | Expiration of the credits and of state reinsurance move together; not separated. |
| RAND Eibner commentary, Jul 9, 2026 | "More than 2.5 million fewer people enrolled in marketplace plans for 2026" | Names no source | Not a model estimate. |
| RAND RR-708 (Eibner and Saltzman, Oct 2014) | Eliminating all ACA credits in 2015 | Premiums up about 43-45%, individual-market enrollment down 68-70% | Different counterfactual; not ePTC. |

I downloaded only the ASPE-hosted PDF. rand.org returns 403 to automated downloads, so RAND's own pages were read through a fetch tool and are not archived. The RAND documents already in `references/external/rand_compare/` describe the model (WR-650, 2009; Cordova et al., 2013), not credit estimates.

**KFF.** No coverage or cost model of its own for expiration; it cites CBO and Urban.
- Premium payments (Lo, Levitt, Ortaliza, Cox, Sep 30, 2025; `kff/2025-09-30_kff_premium_payments_more_than_double.html`): average annual payment by subsidized enrollees $888 to $1,904 in 2026 (+$1,016, +114%) if the credits expire. Assumes the same plan, no behavioral response, and 18% gross premium growth for people who lose eligibility.
- Insurers' own add-on (KFF Sep 19 and Oct 28, 2025): rates up "about 4 percentage points more" because insurers expected healthier people to leave if the credits expired. Average 2026 gross premium +26%; HealthCare.gov benchmark +30%, state-run benchmark +17%.
- After the fact (KFF, May 19, 2026): average monthly effectuated enrollment "could fall to about 17.5 million" (low 16.5M) in 2026, down from 22.3M in 2025, by applying the midpoint of Wakely's range. Average monthly net premium for all plan selectors $113 to $178 (+58%, CMS Table 5).

**Wakely** (an HMA company). April 2026, p. 4 and Table 5 p. 14: average individual-market enrollment 2026 vs 2025 of -17.0% to -26.0%, on 85.9% of January premiums paid; morbidity +2.9% to +6.5% (summary and Table 1) but +2.5% to +6.0% in Table 12, unreconciled in the paper. July 2026 follow-up, p. 2: January to April 2026 enrollment -12.0%, normalized relative risk +6.3%. Wakely's range bundles the credits' lapse with the 2025-26 integrity rule, immigrant eligibility changes and rate increases; it is not an ePTC-only estimate. Its earlier ePTC work for ACAP (Sep 2025) is case studies for five markets only.

**Oliver Wyman.** No model of its own. The Jan 2026 playbook cites premiums "up an estimated 17% to 30%" with no source (these match KFF's state-run and HealthCare.gov benchmark increases). The Oct 2025 piece has an actuarial estimate that post-subsidy premium increases are under $80 a month below 400% of poverty and over $450 a month above. It attributes a 7.3M "could leave the ACA" figure to the Commonwealth Fund; the 7.3M appears in Urban's Sep 2025 brief (a decline in subsidized marketplace enrollment, not a coverage loss). Treat Oliver Wyman's attribution as unverified.

**Milliman.** Sep 2025 white paper (Mraz, Laskowski, p. 1): the enhanced subsidies are worth $76 per member per month, 15.2% of the benchmark silver premium, for a 40-year-old across the 31 HealthCare.gov states (plan year 2025 premiums). Oct 29, 2026 (Robb, Robinson, Collier, for Consumers for Quality Care): average gross premium +18% ($79 per member per month in public filings), of which $47 is morbidity change "largely explained by" the expiration. No coverage or cost model.

**CMS and HHS.** CMS 2026 open enrollment report (Mar 27, 2026), Table 5: plan selections 23.1M (-5%); average premium before credits $619 to $741; after credits for credit recipients $74 to $96; for all consumers $113 to $178; share with a credit 92% to 87%. (The report text on p. 13 says $619 for 2026; Table 5 shows $741, and $619 is the 2025 value. Use Table 5. Our replica's gross premium of $737 is checked against the $741.) HHS-ASPE (Jun 26, 2026): 19.2M effectuated in February 2026, and "improper, phantom and fraudulent enrollment peaked at 5.6 million people in 2025"; the brief frames the drop as program-integrity driven and does not attribute it to the credits. KFF (Jul 28, 2026) reads the same data as 21.8M to 19.2M, a 12% decline (its Jun 29 piece says 22.1M and 13%; the baseline definition differs).

**Cost-only sources.** CRFB (Jan 30, 2026): about $30B for a one-year extension and $350B over ten years for a permanent one, without offsets; it repeats CBO. Penn Wharton Budget Model: no study of the 2025-26 credits found; secondary report of $226B over 2025-34 for making the IRA expansion permanent (FY2025 budget analysis, May 22, 2024), not verified in a primary source. Brookings, CBPP, AEI, Paragon, Tax Policy Center, Georgetown CHIR: no model of their own; they cite CBO, Urban or KFF. Paragon and AEI argue against extending the credits.

**JCT.** JCT's estimates appear inside the CBO cost estimates ("Sources: Congressional Budget Office; staff of the Joint Committee on Taxation"). No standalone JCT document on the 2026 extension was found.

## 4. Realized 2026 data (a reality check, not an ePTC estimate)

The credits lapsed on Jan 1, 2026 and have not been restored. The table lists what is observed or projected from observation. None of it isolates the credits: 2026 also includes the OBBBA immigrant and special-enrollment provisions, the Integrity rule, fraud removals (CMS: about 1.5M in 2025; ASPE: 2.9M removed or blocked) and state backfills.

| Measure | Value | Source |
|---|---|---|
| Plan selections | 24.3M (2025) to 23.1M (2026), -5% | CMS OEP report, Mar 27, 2026 |
| February effectuated enrollment | 21.8M to 19.2M, -12% | HHS-ASPE Jun 26, 2026; KFF Jul 28, 2026 |
| Individual market (Mark Farrah, via KFF Oct 14, 2026) | 25.2M (Jun 2025) to 20.5M (Jun 2026), -18% | KFF |
| Wakely full-year estimate | -17.0% to -26.0% | Wakely Apr 2026 |
| KFF average monthly marketplace enrollment | 17.5M vs 22.3M in 2025 | KFF May 19, 2026 |
| CBO's 2026 marketplace projection (secondary) | 16.9M average monthly; individual market 25.4M to 20.0M | KFF May 19, 2026 and Wakely Apr 2026, citing CBO Feb 2026 (CBO's PDF was blocked; not verified) |
| CMS OACT | Direct purchase -3.7M in 2026 | NHE projections, Jun 24, 2026 |
| Gross premium level change, benchmark | +21.7% (Urban, Holahan et al., Dec 2025); +26% average (KFF) | Urban; KFF |
| Share of the 2026 increase attributed to the credits' expiration | Urban: "at least another 4 to 6 percent"; KFF (insurer-reported): about 4 points; Milliman: $47 of $79 per member per month is morbidity change | Urban Dec 2025 pp. 1-2; KFF; Milliman |

Relevance to our premium gap: Urban's HIPSM output (about 6%, repeated as "at least 4 to 6 percent") and KFF's insurer-reported add-on (about 4 points) are closer to our replica's 4% to 5% than to CBO's 7.6% to 9.0%. This is suggestive only, and the two are not independent of the 2026 rate-setting environment. CBO's number is an average over ten years from a permanent extension, and its 2026 value (-2.4%) is explicitly discounted for rates already set.

## 5. Why the estimates differ, where the sources say

1. **Permanent vs temporary, and the employer response.** CBO 60437 (p. 5): "more employers would change their offers of health insurance if the policy became permanent than are expected to do so under current law", so the employment-based decline is larger and the extra marketplace enrollees have higher income under a permanent policy. This is why CBO's permanent insured gain (+3.4M) is below its through-2028 gain (+4.0M); our replica reproduces both with one household parameter set and two employer responses. Urban's 2021 brief makes the opposite call on firms: it says employers "would be unlikely to change coverage decisions whether the ARPA's enhanced marketplace subsidies were temporary or permanent" ("Comparing Our Estimates with CBO's Estimates" section of the NLM copy), with employees switching instead.
2. **Full adjustment vs "as written".** Urban 2021 says its estimate "of the reduction in the number of people uninsured is more than three times as large as the CBO's" because it assumes everyone has fully adjusted, while CBO, scoring a temporary law, lowers effects for confusion, inertia and insurer caution (+4.2M vs CBO's 1.3M in 2022; marketplace +5.1M vs +1.7M; cost $17.6B vs $21.9B). Urban's 2026 brief reports a one-year effect on a baseline calibrated to 2025 enrollment, which in my reading is closer to a steady state than to CBO's phased path; the brief does not say so.
3. **Timing.** CBO's Dec 2024 letter says initial effects are smaller because some people remain enrolled temporarily; its path for expiration is +2.2M (2026), +3.7M (2027). Urban's +4.8M is for 2026 alone. S. 3385's CBO path (+0.4M, +3.0M, +4.0M, +1.1M) and 2026 premiums "unchanged" because rates were already set show the same logic.
4. **Baseline.** CBO's Sep 2025 letter uses a baseline through Aug 22, 2025 (after OBBBA); the Dec 2024 letter predates OBBBA and the Integrity rule. Urban's Sep 2025 baseline includes the 2026 OBBBA and Integrity provisions and states that Medicaid effects of OBBBA are not in the 2026 baseline. CMS OACT, Wakely and all observed series bundle these changes with the credits.
5. **Premium effects.** Both CBO and Urban attribute the gross premium decline to a healthier pool. CBO: "the estimated decline for benchmark premiums arises from the expectation that, on average, people who enroll in the marketplaces would be healthier" (S. 3385, p. 2). Urban 2024: enhanced credits reduce premiums "by attracting substantially more and healthier people", plus more insurer competition. The sources give no further reason for CBO's larger effect.
6. **Cost.** Only CBO and JCT publish a federal cost for the 2025-35 policy. Urban's 2021 brief explains its lower cost partly by its lower nongroup premiums (-15%). Urban's 2025 work reports health spending and uncompensated care (-$32.1B and +$7.7B in 2026, Blavin and Simpson, Sep 2025), not federal credit outlays.

## 5b. What this means for the replica (interpretation, not sourced fact)

- **Coverage:** the replica reproduces CBO by construction. Urban's employer (-3.2M), subsidized marketplace (+7.3M) and Medicaid (+0.4M) effects bracket it closely. Urban's insured gain is larger (+4.9M against +3.4M), so an "Urban-like" setting would be more price-sensitive than CBO's; a starting point for option C, with Urban's 2025 and 2026 runs as two targets.
- **Medicaid:** our +0.22M is below both CBO (+0.5M) and Urban (+0.4M), consistent with the open Medicaid miss.
- **Premium gap:** Urban is not at CBO's level either, so the gap is not evidence the replica is broken. Cost comparisons should still be shown at both premium paths, and Urban's 6% is a third reference point for the forced-premium runs (the replica gets -5.1%).
- **Reporting:** a CBO, replica, Urban table for the 2026 extension is feasible now. A RAND column is not, and the write-up should say so.

## 6. Gaps

- **RAND:** no 2025-26 ePTC estimate exists in what I could reach. rand.org blocks automated downloads; I could not archive RAND's own pages. A direct inquiry to RAND (Eibner) would settle whether an unpublished COMPARE run exists.
- **Urban federal cost:** not published for any year after 2022. Ask Urban for the HIPSM cost output or compute credits from their enrollment (not done here).
- **Urban gross premium effect (6%, 5%):** both are "data not shown" in the briefs; Urban's Holahan et al. (Dec 2025, p. 2) repeats it as "at least 4 to 6 percent". The model run itself is not public.
- **Urban by income and state:** marketplace changes by income are in Table 2 of the Sep 2025 brief (<250% of poverty -4.2M, 250-400% -2.1M, >400% -0.9M); state tables are in the same brief (Table 3). Uninsured by income and the congressional-district spreadsheet were not parsed.
- **Urban 2027 and later:** no multi-year path and no Urban score of H.R. 1834 or the CARE Act (the Feb 2026 Urban piece cites CBO). A Sep 2026 Urban brief (ages 19-24, "HIPSM 2026", year 2028) gives subsidized enrollment of 1.809M under extension and -908k (-50%) with expiration, young adults only.
- **CBO documents not archived from cbo.gov** (HTTP 403): the Dec 5, 2024 and Jun 4, 2025 letters are mirror copies from Senate office websites; CBO's Feb 2026 *Federal Subsidies for Health Insurance* (51298), May 2026 (62380) and Jul 2026 (62539) products. The CBO 25.4M to 20.0M and 16.9M marketplace figures in section 4 are therefore secondary. Our `references/baselines/` already holds 62380 and 62539 (see MANIFEST); check them for the 2026 marketplace baseline before citing the secondary figures.
- **Baseline vintage of S. 3385 and H.R. 1834:** not stated in either estimate.
- **No post-Jan 2026 CBO scoring** of a new extension was found, and I did not verify through a primary source that no extension has passed as of Nov 2026 (KFF's Oct 2026 pieces describe the credits as expired).
- **Commonwealth Fund and Manatt** pieces were not read in primary form (Commonwealth Fund returned 403). **Penn Wharton** and **Tax Policy Center**: no ePTC estimate found.
- **Unreconciled source inconsistencies:** Wakely's morbidity range (Table 1 vs Table 12); the 2025 effectuated baseline across KFF pieces (21.8M vs 22.1M); the CMS report's $619 vs $741; the Oliver Wyman attribution of 7.3M; Urban web summary vs PDF for one net premium figure ($160 vs $180, Dec 2024).
- **Author correction:** the Sep 2025 Urban brief "4.8 Million People Will Lose Coverage in 2026 If Enhanced Premium Tax Credits Expire" is by Buettgens, Simpson, Levitis, Hernandez-Lepe and Banthin (verified on the PDF), not by Blavin and Simpson, who wrote the companion spending and uncompensated-care brief the same month.

## 7. Source list (primary, with local file)

CBO (already in `references/cost_estimates/`):
- *Permanent ePTC extension*, letter to Arrington and Smith, Jun 24, 2024, pp. 3-6: `2024-06_60437_permanent_ePTC_extension_letter.pdf`.
- *The Estimated Effects of Enacting Selected Health Coverage Policies*, Sep 18, 2025, pp. 3-4, Tables 1-2 pp. 13-14: `2025-09_61734_selected_health_coverage_policies.pdf`.
- *S. 3385*, Dec 10, 2025, pp. 1-2: `2025-12_s3385_ePTC_extension_through_2028.pdf`. *H.R. 1834*, Jan 8, 2026: `2026-01_hr1834_ePTC_extension_through_2028.pdf`.

CBO (mirror copies, `other_models/cbo_not_in_cost_estimates/`):
- *The Effects of Not Extending the Expanded Premium Tax Credits for the Number of Uninsured People and the Growth in Premiums*, Dec 5, 2024, p. 3 (Shaheen Senate mirror).
- Wyden-Pallone-Neal letter, *Estimated Effects on the Number of Uninsured People in 2034 Resulting From Policies Incorporated Within CBO's Baseline Projections and H.R. 1*, Jun 4, 2025, Table 1 p. 3 (Hickenlooper Senate mirror; canonical URL https://www.cbo.gov/system/files/2025-06/Wyden-Pallone-Neal_Letter_6-4-25.pdf).

Urban Institute (`other_models/urban/`):
- Buettgens, Simpson, Levitis, Hernandez-Lepe, Banthin, *4.8 Million People Will Lose Coverage in 2026 If Enhanced Premium Tax Credits Expire*, Sep 2025, Table 2 p. 6, premium text p. 7: https://www.urban.org/research/publication/48-million-people-will-lose-coverage-2026-if-enhanced-premium-tax-credits (`2025-09_Urban_Buettgens_etal_4.8M_lose_coverage_ePTC.pdf`).
- Banthin et al., *Who Benefits From Enhanced Premium Tax Credits in the Marketplace?*, Jun 2024, Table A2 p. 13 (`2024-06_Urban_Banthin_etal_Who_benefits_enhanced_PTC.pdf`).
- Banthin, Buettgens, Simpson, Wang, *What if the American Rescue Plan's Enhanced Marketplace Subsidies Were Made Permanent? Estimates for 2022*, Apr 2021 (NLM copy; Urban's own page returned "Access denied"): `2021-04_Urban_Banthin_etal_Permanent_ARPA_subsidies_2022_NLM_copy.pdf`.
- Holahan, O'Brien, Kennedy, *Understanding the Extraordinary Increase in ACA Premiums in 2026*, Dec 2025, p. 2.
- Blavin and Simpson, spending and uncompensated care (Sep 2025); Levitis, O'Brien, Simpson, Feb 2026 (CARE Act, cites CBO only).

RAND: Branham et al., ASPE Data Point HP-2022-10, Mar 23, 2022 (`rand/`).

KFF, Wakely, Oliver Wyman, Milliman, HMA, CMS OEP, CMS OACT, HHS-ASPE, CBPP, Brookings, CRFB, CRS, AEI, Paragon, ACAP: files under the matching folder names in `other_models/`, with publisher, authors and dates as in section 3; full per-estimate records (URL, page, variant, baseline) are in the session notes `kff_actuarial_others_findings.md`, `urban_findings.md` and `rand_and_others_findings.md` in the shared notes folder.
