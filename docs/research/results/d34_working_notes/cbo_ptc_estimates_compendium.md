# CBO and JCT estimates bearing on the ACA premium tax credit (PTC): compendium

Programmer note, 2026-12-07. Read-only: every file was read from the repo (`pdftotext -layout`, `openpyxl`); no R run, nothing downloaded, nothing committed. Marking: **P** = printed in the document (page or table given); **D** = derived by me (arithmetic shown); **NP** = not printed. "Eff." = effective years of the policy. Budget figures are fiscal years (FY), coverage and premiums calendar years (CY), nominal dollars unless stated. Rounding: coverage is printed to 0.1M, so a 0.2M figure carries +/-25%.

## 1. Enhanced-PTC (ePTC) estimates side by side

| Item | 58313 (Jul 21, 2022) | 60437 (Jun 24, 2024) | 61734 (Sep 18, 2025), policy 1 | S.3385 (Dec 10, 2025) | H.R. 1834 (Jan 8, 2026) |
|---|---|---|---|---|---|
| Policy | Permanent ARPA s.9661 | Permanent ARPA structure (law through CY2025) | Same, permanent | Same, through CY2028; persistence after expiry stated | Same as S.3385 |
| Baseline | May 2022 (p1). ARPA only 2021-22, so 2023+ is original ACA schedule (T1 p6) | Jun 2024 (p3 fn4). ePTC through CY2025, then expires | "Baseline projections updated to reflect administrative actions and legislation enacted through Aug 22, 2025" (p2): includes P.L. 119-21, expiry after 2025 | **NP** (says "relative to current law"; before the Feb 2026 baseline) | **NP**, same |
| Enactment assumed | n/a | n/a | Sep 30, 2025 (p2) | Dec 15, 2025 | Jan 2026 |
| Window | FY2023-32; eff. CY2023-32 (10 yrs) | FY2025-34; eff. CY2026-34 (9 yrs) [D, CY2025 already law]; FY2025 net +$0.17B | FY2026-35; eff. CY2026-35 (10 yrs) | FY2026-35 (cost ends FY2029-32) | same |
| Deficit | +$247.9B (p2, T2) | +$335.0B (p3, T2; $325B excluding TCJA interactions, p3 fn4) | +$349.8B (T1 p13) | +$82.9B (p1) | +$80.6B (p1) |
| Outlays / revenues | +$181.4B / -$66.5B (T2) | +$274.8B / -$60.2B (T2) | +$295.7B / -$54.1B (T1) | +$64.8B / -$18.1B | +$63.1B / -$17.5B |
| PTC cost increase | +$305.5B (p3) | +$415B = $250B outlays + $164B lost revenue (p3) | **NP** | **NP** | **NP** |
| New marketplace enrollees (avg/yr) | 4.8M (p3, T3) | 6.9M (p6, T3) | **NP** | **NP** | **NP** |
| Credit per new enrollee | $4,980 (p3) | $5,370 (p6, T3) | **NP** | **NP** | **NP** |
| New-enrollee PTC | $242.2B = 79% of PTC increase [D: 242.2/305.5] (p3) | $368.5B (T3) = 89% (p6) | **NP** | **NP** | **NP** |
| Insured, avg | +2.2M (p3, "fewer uninsured") | +3.4M, avg 2025-34 (p4) | 2026-35: 2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8 (T2 p14); 3.6 in 2030, 3.8 in 2035 (p3) | 2026-29: 0.4, 3.0, 4.0, 1.1 (p1) | 0.1, 3.0, 4.0, 1.1 (p1) |
| Marketplace net | +4.8M: subsidized +5.2, unsubsidized -0.4 (p3) | +6.9M: subsidized +7.4, unsubsidized -0.6 (p5) | **NP** | 2028: +6.2M (subsidized split **NP**) | same |
| Medicaid/CHIP | +0.2M | +0.5M | **NP** | 2028: +0.4M | same |
| Nongroup outside marketplace | -0.5M | -0.5M | **NP** | 2028: -0.5M | same |
| Employer-based | -2.3M (p4) | -3.5M (p5) | **NP** | 2028: -2.1M | same |
| Tax benefit of lost ESI, per person | $3,830 (p4) | $4,350 (p5) | **NP** | **NP** | **NP** |
| Benchmark premium | **NP** | **NP** | -7.6% avg each year 2026-35; -2.4% in 2026 (50% chance 2026 not repriced) (p3-4) | 0, -5.7, -9.0, -3.3% (2026-29) (p2) | same |
| Fully subsidized plans | NP | ~30% of enrollees, ~7M (p6) | NP | NP | NP |
| Level of 2026 premium or subsidy | NP | NP | NP | NP | NP |

Check: 58313 marketplace +4.8, Medicaid +0.2, outside -0.5, employer -2.3 sum to 2.2 [D]. 60437: 6.9+0.5-0.5-3.5 = 3.4 [D]. S.3385 2028: 6.2+0.4-0.5-2.1 = 4.0 [D]. Population (under 65 vs Social Security area) is not stated in any letter.

Mirror estimate, CBO letter Dec 5, 2024 (in `references/external/other_models/cbo_not_in_cost_estimates/`; baseline **NP**, I infer Jun 2024): not extending ePTC permanently raises the uninsured by 2.2M (2026), 3.7M (2027), 3.8M avg 2026-34 (p3); gross benchmark +4.3%, +7.7%, +7.9% avg (p3-4). Implied 2028-34 average [D: (3.8x9-2.2-3.7)/7] = 4.04M uninsured, 8.4% premium. Converted to the 61734 sign convention [D: 1-1/1.079] the +7.9% is -7.3%. Cost, composition and income detail **NP**.

## 2. Table 3 by FPL (new marketplace enrollees)

| FPL band | 58313 M (share) | 58313 $B (share) | 58313 $/enrollee [D] | 60437 M (share) | 60437 $/enrollee (P) | 60437 $B (share) |
|---|---|---|---|---|---|---|
| Below 400 | 2.5 (52%) | 172.8 (71%) | 6,910 | 3.4 (50%) | 7,510 | 255.4 (69%) |
| 400-499 | 0.9 (19%) | 33.3 (14%) | 3,700 | 1.4 (20%) | 4,190 | 58.1 (16%) |
| 500-599 | 0.6 (13%) | 16.8 (7%) | 2,800 | 1.0 (14%) | 2,980 | 29.0 (8%) |
| 600-749 | 0.4 (8%) | 12.3 (5%) | 3,080 | 0.7 (10%) | 2,560 | 17.1 (5%) |
| 750+ | 0.4 (8%) | 7.0 (3%) | 1,750 | 0.4 (6%) | 2,030 | 8.9 (2%) |
| Total | 4.8 | 242.2 | 4,980 (P) | 6.9 | 5,370 | 368.5 |
| 400+ [D] | 2.3M (48%); $69.4B (29%) | | 3,020 | 3.5M (51%); $113.1B (31%) | 3,230 | |

58313 per-enrollee values [D] = band $B / (band M x 10 years), e.g. 172.8/(2.5x10) = $6,912. They are sensitive to 0.1M rounding (+/-12% on the 0.4M bands); the same arithmetic on the total gives $5,046 vs the printed $4,980. 400+ rows: 58313 69.4/(2.3x10) = $3,017 [D]; 60437 113.1/(3.5x10) = $3,231 [D] (printed per-band means are in the table). 61734 has no Table 3 analog (**NP**).

## 3. Paths (61734, S.3385, H.R. 1834)

| FY, $B deficit (P) | 2026 | 2027 | 2028 | 2029 | 2030 | 2031 | 2032 | 2033 | 2034 | 2035 |
|---|---|---|---|---|---|---|---|---|---|---|
| 61734 permanent | 23.4 | 31.9 | 30.4 | 31.2 | 32.8 | 35.1 | 38.8 | 40.3 | 42.0 | 43.9 |
| 60437 permanent | 23.3 | 32.0 | 34.2 | 36.0 | 37.8 | 40.5 | 41.5 | 43.4 | 46.0 | n/a |
| 61734 / 60437 [D] | 1.00 | 1.00 | 0.89 | 0.87 | 0.87 | 0.87 | 0.93 | 0.93 | 0.91 | n/a |
| S.3385 | 16.8 | 30.4 | 29.6 | 6.3 | 0.3 | -0.7 | 0.2 | 0.0 | 0.0 | 0.0 |
| H.R. 1834 | 13.1 | 31.8 | 29.5 | 6.3 | 0.3 | -0.7 | 0.2 | 0.0 | 0.0 | 0.0 |

60437 FY2025 is +$0.17B (not shown). 61734 FY outlays: 24.6, 26.3, 24.1, 26.6, 28.3, 29.9, 32.0, 33.5, 34.7, 35.7 (T1); outlays fall FY2027 to FY2028 while insured rises 3.5 to 3.7M, cause not stated. FY2026-34 sums [D]: 61734 = 349.811-43.922 = $305.9B; 60437 = 335.045-0.171 = $334.9B, so 61734 is 8.7% lower. Insured: 61734 averages 3.48M over 2026-35 and 3.64M over 2027-35 [D: 34.8/10; 32.8/9]; 2026-34 avg 3.44M [D: 31.0/9].

## 4. Baseline current-law PTC, by vintage (what the extensions are measured against)

| Vintage (file) | FY2026 PTC outlays / revenue reductions, $B (P) | CY2026 subsidized marketplace M (P) | Printed avg subsidy, nongroup + BHP | Benchmark premium (P) |
|---|---|---|---|---|
| Jun 2022 (57962 T A-1/A-2; under 65) | 59 incl. 1332 waivers / 10 | 11 (+1 unsub) | $5,820 (2022) to $9,120 (2032) (Fig 2) | growth 2026 +4.8%, 2027 +5.5% (Fig 5) |
| Sep 2023 (59273 T A-1/A-2) | 71 incl. 1332 / 19 | 12.6 (+1.5 unsub) | $5,990 (2023) to $9,520 (2033) (Fig 6) | growth 2026 +9.2%, 2027 +9.3% (Fig 8) |
| Jun 2024 (60039 csv extract of 51298-2024-06) | 84 / 24 | 15.7 (+3.2 unsub) | NP (no avg-subsidy or benchmark table in the folder, `download_info.txt`) | NP |
| Feb 2026 (51298 T2 p4; same values in 62539 T A-1 printed p20) | 88.5 / 16.9 | 13.4 (+3.5 unsub; BHP 1.0) | 2036 only: $11,500 (62539 Fig 6, printed p6) | growth 2026 **+25.2%**, 2027 +1.3%, 2028 +3.8% (62539 Fig 18, printed p15) |
| 2016-2020 vintages (51385, 53091, 53826, 55085, 56571), pre-ARPA | 70/13 (2016), 60/8 (2017), 67/10 (2018), 54/12 (2019), 45/10 (Sep 2020) | 14, 10, 6, 6, 8 (rounded) | $6,490 (2019, 55085) to $11,670 (2029); $6,630 (2021) to $8,710 (2030) (56571) | see Figs |

Level checks [D]: Feb 2026, FY2026 PTC = 88.5+16.9 = $105.4B over 13.4M subsidized = $7,870 per subsidized enrollee (FY vs CY mismatch; first-year reconciliation timing); for 2036, (115.5+12.3+16)/(11.7+1.0) = $11,300 vs printed $11,500, so the method is within 2%. Jun 2024 to Feb 2026, FY2026: outlays rose from 84 to 88.5 while subsidized enrollment fell 15.7M to 13.4M, so PTC per subsidized enrollee rose 14% [D: 108/15.7 = 6,880; 105.4/13.4 = 7,870]. Marketplace plus BHP average 2026-35 fell from 17.5M (Jan 2025) to 15.1M (Feb 2026), and the 2026-35 net PTC-and-related deficit effect from $1,330B to $1,083B ($-138B legislative, $-44B marketplace rule, $-65B other) (62380 Fig 10-11, data xlsx; no page numbers on the data sheets).

Other PTC-relevant documents with **no ePTC estimate**: 61506 (Aug 2025; baseline Jan 2025 adjusted to Apr 10, 2025, p1) says baseline "account[s] for the expiration of the expanded premium tax credit at the end of calendar year 2025" (p8) and gives P.L. 119-21 benchmark -0.6% in 2034 (p5); 56620 (2020) is pre-ARPA design text (2.06% to 9.78% contribution, 30M uninsured in 2019) with no PTC estimate; 61837, 61377, 61367, 59102, 59109 and the CHOICE and W&M items contain no ePTC estimate.

## 5. Cross-vintage comparison, permanent ePTC

| Metric | 58313 (2022) | 60437 (2024) | 61734 (2025) |
|---|---|---|---|
| Deficit, nominal $B per effective year [D] | 247.9/10 = 24.8 | 335.0/9 = 37.2 (33.5 on 10 yrs) | 349.8/10 = 35.0 |
| Same, at 2026 benchmark-premium level [D, CBO path, see below] | 24.5 | 31.9 | 29.2 |
| PTC cost per effective year, nominal [D] | 30.6 | 46.1 (41.5 on 10 yrs) | NP; proxy 43.2 [D: 349.8/0.81/10, assumes ratio below] |
| Deficit / PTC cost [D] | 247.9/305.5 = 0.811 | 335.0/415 = 0.807 | NP |
| New enrollees, M per effective year | 4.8 | 6.9 (7.7 on 9 eff. yrs [D: 6.9x10/9]) | NP |
| New enrollees / baseline marketplace [D] | 4.8/12 = 40% | 6.9/16.7 = 41% (baseline avg CY2025-34, T1 csv) | S.3385 2028: 6.2/12.5 = 50% (Feb 2026 baseline as proxy; its own baseline NP) |
| Credit per new enrollee, nominal | $4,980 | $5,370 | NP |
| Same, at 2026 premium level [D] | 4,980/1.010 = $4,930 | 5,370/1.169 = $4,595 | NP |
| Share of entrants at 400%+ | 48% [D] | 51% [D] | NP |
| Insured gain, M | 2.2 | 3.4 (3.8 over 9 eff. yrs [D]; Dec 2024 mirror: 3.8) | 3.5 avg 2026-35; 3.6 steady state |
| Employer change, M | -2.3 | -3.5 (-3.9 over 9 eff. yrs [D]) | NP |
| Employer loss / insured gain [D] | 1.05 | 1.03 | NP (S.3385 temporary: 2.1/4.0 = 0.53) |
| Benchmark premium | NP | NP (mirror: -7.3% avg [D]) | -7.6% |

Conversions and where they need assumptions:
- **Year count.** 60437's averages are over 2025-34, but CY2025 is already law in its baseline. The 10/9 uplift assumes a zero CY2025 effect [D]. Support: the Dec 2024 mirror letter's 3.8M avg over 2026-34 equals 3.4x10/9 = 3.78 [D]. 60437 FY2025 outlays are $0.66B of $274.8B (T2), consistent with ~0. 58313 and 61734 need no uplift. The per-enrollee mean is invariant to the year count.
- **Transition years.** 60437's 10-year averages mix a zero year, a damped 2026 (mirror letter: 2.2 vs 3.7 and 3.8) and steady state. CBO's own 61734 path is 2.0, 3.5, then 3.6 to 3.8. So 3.4M is not a steady-state figure, and steady-state insured is about 3.8 to 4.0M in 2024 vintage and 3.6 in 2025 vintage [D from mirror letter and 61734].
- **Premium level.** Divisor is the window mean of a benchmark-premium index with 2026 = 1, built from 62539 Fig 18 (actual 2023-25, +25.2% in 2026, projections after) [D]. Means: 1.010 (2023-32), 1.132 (2025-34), 1.169 (2026-34), 1.197 (2026-35). PROMPT's own factor is 1.212 (`aca_ptc_cbo_comparator.md`), which gives $38.0B per year for the 60437 PTC (415/9/1.212). This index is a scale heuristic: credits depend on contribution caps indexed to income as well as on benchmarks, and the 2026 jump is partly the expiry itself, so the 2022-vintage conversion is the least reliable.
- **Fiscal vs calendar.** FY2026 outlays mostly reflect CY2026 credits only if enacted before the plan year (61734 yes; S.3385 and H.R. 1834 no). I did not shift FY to CY.
- **Population, baseline law.** 58313 predates the 2023-25 marketplace expansion; 60437 predates P.L. 119-21 and the June 2025 rule; 61734 includes both. CBO's explanation for 60437's larger employer response is "recent experience" and permanence (60437 p5); 58313 p4 says few employers had changed offers under a temporary subsidy.

Constant-2026-premium steady-state deficit, FY2028-30 [D, FY index = CY index of the same label]: 61734: 30.382/1.0518, 31.154/1.0993, 32.814/1.1676 = 28.9, 28.3, 28.1 (mean 28.4). 60437: 34.248/1.0518, 36.023/1.0993, 37.799/1.1676 = 32.6, 32.8, 32.4 (mean 32.6). Ratio 0.87.

## 6. Use in PROMPT: fitted, held out, never examined

| Estimate | Status | Where |
|---|---|---|
| 60437 insured +3.4M, employer -3.5M | **Fitted** (beta, permanent kappa), diluted 10-yr average (D40) | DECISIONS D17, D19, D72; `refit_plan.md` l.18-23; `d72_member_joint_refit_prereg.md` |
| S.3385 employer -2.1M (2028) | **Fitted** (temporary kappa) | same |
| S.3385 insured +4.0M (2028) | Held out; d72 result +3.89M, narrow miss | `d72_member_joint_refit_results.md` s.3 |
| 60437 marketplace +6.9, Medicaid +0.5, outside -0.5 | Held out; d72 +6.66, +0.48 | same; outside not in the d72 table |
| 61734 benchmark -7.6%; steady state 3.5-3.7M | Held out; d72 benchmark -5.07% | `refit_plan.md` l.21; results s.3 |
| 61734 steady-state uninsured -3.6M | Target only in a report-only 2021-utility refit, not a default | `session15_t3_report.md` l.84 |
| S.3385 and H.R. 1834 insured path 2026-29, benchmark path | Fitted: transition-layer parameters lambda_c, lambda_p (2027-29); 2026 timing inputs v, phi calibrated to them. H.R. 1834 is not independent (2027+ equals S.3385) | `session15_t4_report.md` l.16, 122 |
| 61734 insured path, deficit path | Held out (layer MAE 0.16M vs static 0.22M; gross-credit proxy about 33% above CBO) | `session15_t4_report.md` l.57-65 |
| 60437 cost: $415B, 6.9M entrants, $5,370, Table 3 by FPL | Looked at, never fitted: model +31% on PTC cost; entrants 400%+ 2.96M vs 3.5M (d72) | `session15_t2_report.md`; `p4_t2b_expectations.md`; `d72_..._results.md` |
| 60437 fully subsidized ~30% | Looked at (model 46%) | `confounders_verified.md` item 5 |
| 61734 premium adjustment methodology (+$14.4B, +0.2M) | Held out | `session15_t3_report.md` 3b |
| 58313 family glitch (Table 4) | Held out, heavily used | session15 t3, t7c, t8c, t9; p4 T2 series |
| Dec 2024 mirror letter (2.2/3.7/3.8M; +4.3/+7.7/+7.9%) | Used as a D34 contrast (not a fit) | `aca_expiration_contrast_decisions.md`, `confounders_verified.md` item 8 |
| Baselines 51298, 62539, 62380 | Alignment targets for projection years (D18j); levels not compared as ePTC yardsticks | `p4_t1_expectations.md`, `p3_comparators.md` |
| **58313 permanent ePTC part** (4.8M, $4,980, $242.2B, Table 3, -2.2M uninsured, employer -2.3M) | **Never examined** (reading note only; inventory rates it low-medium) | `references/reading_notes/2022-07_58313...md`, `score_matching_inventory.md` |
| **61734 policy 1 composition, cost split** | **NP in the document** | n/a |
| 60437 DACA ($9.0B, 140k), compensation-shift revenue ($101B), $4,350 tax benefit; 57962 and 59273 levels | Never examined as ePTC comparators (57962 and 59273 appear only in glitch notes) | grep of docs/research, DECISIONS.md |

## 7. Candidate D34 yardsticks (no parameter recommendations)

| # | Yardstick | Run needed | Main comparability problems |
|---|---|---|---|
| 1 | 60437 Table 3 (entrants, $/entrant by FPL; 400%+ 3.5M, $113.1B) | Current d72 base year at 2026 prices, already the D34 design; compare per effective year (x10/9) and at 1.212 or CBO's 1.17 | Diluted 10-yr average with zero and damped years; June 2024 baseline (no P.L. 119-21, larger marketplace 16.7M vs 13.4-14.6M); 2024 schedule (9.11% 2034 cap vs 9.96% in 2026); Table 3 income concept NP; net entrants |
| 2 | 61734 steady-state insured (3.5-3.8M) and FY2028-30 deficit (28-29B at 2026 premium level [D]) | Projection run (aligned, permanent offers) for 2028-2030, or base-year run converted by the index above | Own baseline not in repo (nearest: Feb 2026, 15.1M vs Jan 2025 17.5M marketplace); no composition, per-enrollee or FPL detail; CY-FY mapping; deficit not gross PTC (gross proxy about deficit/0.81 = 1.24x [D]); outlays dip FY2028 unexplained |
| 3 | S.3385 2028 composition (+6.2 marketplace, +0.4 Medicaid, -0.5 outside, -2.1 employer) and FY2027-28 deficit 30.4, 29.6B | Temporary-kappa run, base year or 2028 projection | Baseline vintage NP; already fitted on employer; temporary policy with persistence; 2028 insured (4.0M) exceeds 61734 permanent 2028 (3.7M) |
| 4 | 58313 permanent ePTC, as scale-free ratios (entrants about 40% of baseline marketplace; 48% above 400%; employer/insured 1.05; $/entrant by band) | Same current-law-vs-ePTC scenario at 2026 prices (2023 law is the original ACA schedule, same regime as 2026) | 2022 prices and 2022 marketplace; 2023 cap 9.70% vs 9.96%; no benchmark effect printed; Table 3 per-enrollee values derived only |
| 5 | Dec 2024 mirror (2.2, 3.7, 3.8M; premium +4.3, +7.7, +7.9%) | Contrast of 2026 vs 2027+ steady state (already the D34 expiration test frame) | Baseline NP; no composition; sign and base of premium % differ from 61734 |
| 6 | Feb 2026 current law: FY2026 PTC $88.5B outlays + $16.9B revenue; 13.4M subsidized; 2026 benchmark +25.2% | Current d72 base year, no re-pricing (2026 current law) | FY vs CY; modeled pool vs Social Security area; BHP and 1332 excluded; no 2026 benchmark level printed |

## 8. Notes and anomalies

- **61734 prints no composition, no new-enrollee count, no credit per enrollee, no gross PTC cost, no FPL split, no 2026 premium or subsidy level.** Only deficit, outlays, revenues, insured by year, benchmark effect. It cannot replace 60437 Table 3 as a per-entrant yardstick.
- **No 2026 level is printed anywhere** for the benchmark premium or the average PTC; 62539 prints growth (+25.2% in 2026) and one 2036 subsidy level ($11,500). My $7,870 is a derived ratio.
- **Cost and coverage both fall about 9% from 60437 to 61734** (FY2026-34 deficit -8.7%; avg insured 3.44M vs 3.78M over 2026-34 [D]), with FY2026-27 identical. CBO does not attribute it; P.L. 119-21, the June 2025 rule and the smaller baseline marketplace are my inference.
- **S.3385's 2028 insured (+4.0M) and marketplace (+6.2M) exceed 61734's permanent policy in the same year** (+3.7M insured), and its FY2027-28 cost is within 3-5% of 61734's. Different baseline vintage is the likely reason but is NP.
- **Employer loss per insured gain is about 1.03 to 1.05 in both permanent vintages** even though the level moved from -2.3M to -3.5M.
- 61734's outlay dip in FY2028 and the FY2026 revenue sign flip (+1.2B then -5.7B) are timing effects CBO does not explain.
- Label traps: 60437's "$415B" is PTC cost, the deficit is $335B; 58313's $247.9B is the deficit and $305.5B the PTC increase.
