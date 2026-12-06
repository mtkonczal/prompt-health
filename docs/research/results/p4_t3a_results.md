# Phase 4 T3a: results (SOFT re-test; not blind, no re-grade, no refit)

Run 2026-11-29 18:23-18:26 by the lead (Claude Opus 5.5) on `main` at 3e43559 (T3a code merged in b4beab3; the full gate chain `choice_model/ops/run_gates.sh` passed on this tree at 18:23: identity new/legacy IDENTICAL, projection IDENTICAL, all 10 tests exit 0). Command: `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t3a_switches.R`. Log `p4_t3a_switches_2026-11-29.log`; tables `p4_t3a_switches_2026-11-29.csv` (all statistics) and `p4_t3a_switches_summary_2026-11-29.csv`. One base calibration (1.3 min); nine scenario arms (about 0.2 min each; the hand-off's "about 20 minutes" was an overestimate). Expectations: `p4_t3a_expectations.md` including its addendum (both committed before this run). Statistic as D45: s_UN = dUN / L, esi_priority, all units.

## 1. Reproduction of D45
The `none` arms reproduce D45 exactly: Switch A s_UN **0.6344** (L 14.933M, dUN 9.474M, dMKT 3.922M, dESI 1.626M, dOFF -0.089M) and Switch B **0.8797** (L 8.052M). Conservation residuals at or below 1.2e-12 in every arm; no warnings.

## 2. Imputation diagnostics (printed before any outcome)
| | Switch A cps_runrate | Switch A donor_map | Switch B cps_runrate | Switch B donor_map |
|---|---|---|---|---|
| displaced in 50-100 band | 1,963 rows, 5.25M | same | 853 rows, 2.36M | same |
| imputed | 751 rows, 2.13M (41%) | 1,505 rows, 4.02M (76%) | 273 rows, 0.82M (35%) | 504 rows, 1.45M (61%) |
| imputed at or above 100% FPL | 1.47M | 4.02M | 0.63M | 1.45M |
| mean imputed FPL | 177.9 | 107.7 | 188.6 | 107.8 |

Donor pool: 123 rows, Kish effective n 96.9, weighted share of donor values at or above 100% FPL **1.000** (expected 85-100% in the addendum). So donor_map is exactly a 100% floor for every employed displaced person in the band (an UPPER BOUND, as labeled). 39 band persons were skipped by the precedence guard (a real projected income in their unit or HIU).

## 3. Results
| Arm (Switch A unless noted) | s_UN | change vs none | s_UN 50-100 | s_MKT | dUN (M) | dMKT (M) | PTC change (B, 2026$) | change vs none (B) | benchmark |
|---|---|---|---|---|---|---|---|---|---|
| none (base_cell) | 0.6344 | | 0.800 | 0.263 | 9.474 | 3.922 | +39.22 | | +3.68% |
| cps_runrate (base_cell) | 0.5858 | **-0.049** | 0.643 | 0.315 | 8.735 | 4.691 | +45.29 | **+6.07** | +3.92% |
| donor_map (base_cell) | 0.4788 | **-0.156** | 0.301 | 0.424 | 7.118 | 6.302 | +57.13 | **+17.91** | +3.08% |
| none (donor_cell) | 0.6162 | | 0.759 | 0.290 | 9.209 | 4.327 | +39.26 | | +3.72% |
| cps_runrate (donor_cell) | 0.5646 | -0.052 | 0.591 | 0.343 | 8.421 | 5.110 | +45.85 | +6.59 | +3.87% |
| donor_map (donor_cell) | 0.4575 | -0.159 | 0.249 | 0.450 | 6.797 | 6.687 | +58.29 | +19.03 | +2.88% |
| Switch B, all three arms | 0.8797 | **0.0000** | 0.840 | 0.010 | 7.083 | 0.083 | -0.30 | 0.00 | -0.15% |

By band (Switch A, base_cell; none / cps_runrate / donor_map): 0-50 0.932 / 0.931 / 0.928; 100-138 0.153 / 0.152 / 0.149; 138-200 0.288 / 0.287 / 0.278; **200+ 0.810 / 0.784 / 0.705** (L 0.80M in every arm, so the band composition does not change; dUN 0.650 / 0.629 / 0.564M). Of the donor_map fall in dUN (2.36M), 2.23M is in the 50-100 band and 0.13M elsewhere (0.09M in 200+). Credit cost per added marketplace enrollee: about $7,900 (cps_runrate, $6.07B / 0.77M) and $7,500 (donor_map, $17.9B / 2.38M).

## 4. Against the pre-registered expectations
| Expectation (addendum governs) | Result | Verdict |
|---|---|---|
| none arm reproduces D45 | 0.6344 / 0.8797 | met |
| Switch A s_UN falls under both rules | -0.049 / -0.156 | direction met |
| Size under base_cell: cps_runrate -0.003 to -0.015, donor_map -0.012 to -0.04 (addendum); original -0.01 to -0.035 and -0.035 to -0.085 | -0.049 and -0.156 | **missed: larger than even the original (pre-addendum) ranges, by about 1.4x and 1.8x of their top ends** |
| Surprise rule: s_UN falls by more than 0.10 | donor_map -0.156 | **SURPRISE (flagged)** |
| 50-100 band s_UN 0.76-0.80 (cps) / 0.70-0.78 (donor) | 0.643 / 0.301 | **missed** |
| Other bands within 0.015 of none | 0-50, 100-138, 138-200 met; **200+ moved -0.026 (cps) and -0.105 (donor)** | **missed for 200+ (flagged)** |
| Credit outlay +$0.3-1.5B (cps) / +$1-4B (donor) (addendum) | +$6.07B / +$17.91B | **missed by more than a factor of 2: SURPRISE (flagged)**; total change divided by dMKT ($7,500-7,900) is consistent with the stated $6,000-7,500 per enrollee, but it is not a price (it also contains larger credits for other members, including the 200+ HIUs in section 5.2) |
| Switch B: |s_UN change| < 0.005, exactly zero if no mixed HIU changes credit eligibility | exactly 0.0000 in every statistic | met (no mixed HIU changed credit eligibility) |
| Benchmark within 0.3 pp | cps +0.24 pp, **donor -0.60 pp** | met for cps, **missed for donor_map** |
| Premise (addendum item 1): lifted persons keep the below-100 cell's MKT shifter, "probably strongly negative or pooled", so take-up well below the 100-138 band | the base deltas are POSITIVE and LARGE: singles MKT f_lt100 +8,928 and f_lt100|a_le30 +5,610 dollars of utility, versus f_100_138 cells +2,527 to +5,478; families OFF f_lt100 +3,379 | **premise wrong** |
| donor share at or above 100%: 85-100% | 1.000 | met (top of range) |
| affordability channel can only shrink the gain, never push below none | no arm below none in aggregate | aggregate met, but the stated mechanism is probably broken: see section 5.2 (T3a can LOWER an HIU's projected income) |
| Decisions log section 2: the rule "can only RAISE income" | probably false at the HIU level (section 5.2) | **SURPRISE against the decisions log (flagged); check pending** |

## 5. Why the expectations missed (mechanism; readings revised after the reviewer pass)
1. **The shifter premise was wrong.** The expectations (written by the T3a programmer) and the review-driven addendum assumed the below-100% cell had a weak or negative marketplace taste because credits are unavailable there. The calibration does the opposite: to rationalize the below-100% persons observed on the marketplace without a credit, it assigns a LARGE positive MKT delta (+8,928 for singles, larger than any 100-138 cell). A lifted person keeps that delta and now also gets a near-free silver plan. A delta in utility dollars is not a take-up rate; the take-up of lifted persons is open check 7.1 (the 50-100 band s_UN under donor_map is still 0.301, against 0.153 in the 100-138 band). The donor_cell arm is NOT an independent test of the shifter channel for singles: singles' donor_cell keys on the BASE band (`R/16_scenario.R:167`, `S0$d$fpl_band`), so a lifted single gets the f_lt100 donor, not a 100-138 one; only families switch band. No inference about how much of the size is a shifter artifact is drawn.
2. **The 200+ band movement: a premium-loop equilibrium effect, not the HIU-lowering artifact (checked).** The band statistic does not move persons between bands (families banded on the head's annual FPL, `R/07_family_data.R:63`; singles on `S$d$fpl`, `R/16_scenario.R:275`; L(200+) moves only 0.8030 to 0.8011). The reviewer's candidate artifact was that T3a selects persons on their own tax unit's FPL (`R/19_displaced_income.R:21,26`) while `build_families()` gives the whole HIU the first non-NA `fpl_proj_mkt` (`R/07_family_data.R:93`), so an imputed value could LOWER the projected income of an HIU headed by someone above 200%. **Person-file count (lead, 2026-11-29, no model run; script in the session scratchpad `t3a_hiu_count.R`; approximation: all members of hiu_size >= 2 HIUs, head = first in build_families order):** Switch A, both rules: 170 (cps) / 365 (donor) HIUs have an imputed member; only **2 HIUs (0.01M persons)** have a head at or above 100% FPL, and the same 2 (one with a head at 200%+) get an HIU projected FPL below the head's annual FPL. Switch B: zero. So the channel exists (the "only raises income" claim is false for 2 HIUs) but it is far too small to move 200+ dUN by 0.02-0.09M. **Fixed-premium rerun (lead, same day; code = main via `git archive`, same base calibration, premium_loop = "fixed" = base premium factors):** 200+ s_UN none / cps / donor = **0.767 / 0.760 / 0.760** (dESI 0.022 in all three; overall s_UN 0.6266 / 0.5809 / 0.4817), against 0.810 / 0.784 / 0.705 with the premium loop solved. With premiums held at base, the 200+ band barely moves (0.007, identical under both rules); the movement in the headline arms comes through the premium solve. The benchmark alone does not summarize it (under cps the benchmark rose 0.24 pp yet 200+ s_UN fell): the solved premium factors for other tiers and the outside market also change (200+ dOFF -0.221 / -0.231 / -0.161 with the loop solved). Reading for donor_map only: the 200+ displaced pay closer to full price and are the most exposed to the re-solved premiums, and adding lower-cost lifted enrollees lowers the pool's cost (benchmark -0.60 pp). For cps_runrate (benchmark +0.24 pp, yet 200+ s_UN fell) the mechanism inside the solve is not decomposed. The 200+ band is very loop-sensitive even in the none arm (s_UN 0.810 solved vs 0.767 fixed; dESI 0.178 vs 0.022), so the 200+ statistic in D45 itself depends heavily on the premium solve. The pre-registered "other bands within 0.015" missed because the premium-loop spillover on the 200+ band was underestimated, not because of a coding artifact. The overall s_UN is only a little affected by the loop choice (cps 0.5858 solved vs 0.5809 fixed; donor 0.4788 vs 0.4817).
3. **Enrollment drives the outlay miss** is consistent with the numbers but not established: the PTC change divided by dMKT is not a price, and it includes larger credits for other members (including those in 5.2).

## 6. What this means (soft, no re-grade)
- The 50-100% FPL zero-credit gap identified in D45 is real and large. Under cps_runrate Switch A s_UN moves from 0.634 to 0.586, numerically inside the PARTIAL range (not a grade; cps_runrate is an upper-direction rule for structural part-year workers) With premiums held at base factors the overall statistic is 0.5809 (cps) and 0.4817 (donor), so the headline is robust to the premium loop. Under donor_map it moves to 0.479, numerically inside the PASS range (not a grade; donor_map is an upper bound, a 100% floor for every employed displaced person in the band). D45 stays a FAIL; this is a soft re-test only.
- The credit cost of displaced 50-100% enrollees looks large, +$6B to +$18B a year in 2026 dollars against the none arm's +$39B: upper side (cps_runrate is an upper direction; donor_map an upper bound); the HIU-lowering channel is negligible (section 5.2). A Switch A ledger that ignores the gap probably understates the credit offset.
- Switch B is unaffected, exactly (0.0000 in every statistic): barred adults' imputed values changed no non-barred member's outcome.
- Which rule (if any) becomes the default is an owner decision. The HIU check (5.2) found a negligible defect (2 HIUs); a guard (impute only where the person's and the HIU head's FPL bands agree) is a cheap cleanup item, not a blocker.

## 7. Open checks before this is used elsewhere
1. Take-up of lifted persons by base cell (singles and families), base_cell vs donor_cell (offline from stored scenario objects if possible; otherwise one run).
2. HIU-lowering count and fixed-premium rerun: DONE (section 5.2): 2 HIUs, 0.01M persons; the 200+ movement goes through the premium solve.
3. Reviewer results pass: done (below).
4. The 200+ band statistic in D45 and here depends heavily on the premium solve (none arm 0.810 solved vs 0.767 fixed): decompose the solved premium factors' effect on the 200+ displaced before using that band anywhere.

## 8. Reviewer log
### Results pass (2026-11-29, Opus 5.5 reviewer, read-only): ACCEPT WITH CHANGES, all applied
1. The 200+ movement is the whole-HIU channel LOWERING projected income for HIUs whose head is above the displaced member's band; it breaks the "only raises income" and one-sided affordability claims; decisive count requested; hold rule adoption. (Applied: section 5.2, section 6, table rows.) Reviewer correction the same day: the ESI-drop signature holds under donor_map only (a sign misread for cps); applied.
2. Withdrawn: donor_cell as an independent shifter test (singles key on the base band); "higher rate than the 100-138 band"; per-enrollee as a price; dollar lines qualified as upper side. (Applied.)
3. Log the 200+ movement as a surprise against the decisions log. (Applied.)
4. "PARTIAL/PASS zone" acceptable as numeric statements with the upper-direction and upper-bound labels. (Applied.)

### Second pass (2026-11-29, after the HIU count and fixed-premium rerun): ACCEPT with three edits, applied (artifact clause replaced by the fixed-premium numbers; pool reading limited to donor_map, cps mechanism not decomposed; 200+ loop sensitivity added to open checks).
