# Session 15c, task t8b: price vintage test (report)

ANALYSIS ONLY. No shared model code changed; defaults untouched. Verdict in one line: the vintage conjecture is **partly established, but it does not close the miss**. A lower premium level cuts the above-400 credit and the total cost, but it does it by removing above-400 entrants, not by shrinking their credit per person. After the vintage correction the remaining miss is under 400% FPL (count and total), and per-person credits above 400 stay 1.4-2.2x CBO.

## 1. Goal, assumptions, approach
- Goal: test whether CBO's June 2024 (60437) baseline premium level was below the 2026 plan prices the model uses, and whether that explains the new-enrollee credit miss above 400% (t7a: model $5,740 vs CBO $3,271, 2.1x).
- Hook: `choice_model/analysis/t8b_prem_scale.R` is a copy of `t2_cost_match.R` base mode that multiplies `pe_slcsp_tu` in the person file by `HISIM_PREM_SCALE` (default 1) before anything is built. `person_benchmark()` then scales state `base21`, singles' `bench_own` and families' `base21` together. No shared code touched, so the identity check and `test_core.R` were not needed. Contributions (applicable % x income) are NOT scaled.
- Each scale recalibrates the base (shifters via `setup_singles/families`), re-solves R0, the premium loop and the offer response. Not recalibrated: beta, theta, spend_scale (0.8887), offer_kappa. Claims are unchanged, so R0 (claims over premium) moves with the scale.
- Scale 1.0 reproduces t7a exactly (6.609M new, $43.28B new cost, base $100.42B, enhanced $150.19B, R0 1.0347, phi 0.9513, offers lost 2.70M).

## 2. Runs (timeline)
| Run | Command | Start-end (2026-11-27) | Wall | Avoidable |
|---|---|---|---|---|
| scale 1.0 | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 HISIM_PREM_SCALE=1.0 Rscript choice_model/analysis/t8b_prem_scale.R` | 06:24:47-06:28:17 | 3.5 min | no |
| scale 0.9 | same, 0.9 | 06:28:17-06:32:02 | 3.75 min | no |
| scale 0.85 | same, 0.85 | 06:32:02-06:35:42 | 3.7 min | no |
| scale 0.8 | same, 0.8 | 06:35:42-06:39:25 | 3.7 min | no |
| tables | `Rscript choice_model/analysis/t8b_tables.R` (2 runs, first had a column-name bug of mine) | seconds | | rerun was my bug |
Chain log `s15_t8b_chain.log`. Earlier scratch runs: a 2-second `proj_indices` print and a base-file benchmark tabulation (seconds).

## 3. What the premium vintage evidence says (part 1)
Established (from files in the repo):
- 60437 itself gives **no benchmark premium level or growth**; it only says it uses CBO's June 2024 baseline (publication 60039, not in the repo). It does give contribution caps: 2025 current-law adjustment factor 0.9102, 300-400% cap 8.65% (2025) to 9.11% (2034), i.e. premiums grow only about 0.6% a year faster than income in CBO's 2024 view.
- **Table 3 is 10-year sums with 10-year-average counts**: 3.4M x $7,510 x 10 = $255B, 6.9M x $5,370 x 10 = $370B (table: 368.5). Annual cost = count x average = $37.1B nominal = **$30.6B in 2026$** (H = 1.2125). The "/9" reading gives $41.0B nominal = $33.8B in 2026$. t8a is deciding which applies; both are shown below.
- Proxy for the June 2024 baseline: CBO Sept 2023 report 59273 Figure 8, annual change in the average benchmark: 2024 +5.9, 2025 +4.9, 2026 +9.2, 2027 +9.3, then 4.4-5.0 (the 2026-27 jump is the healthier-enrollee exit after the enhanced credits expire; it would not occur under an extension). Private spending per enrollee: 5.9 (2026), 5.5 (2027).
- CBO July 2026 report 62539 Figure 18: benchmark 2024 +4.66, 2025 +5.51, **2026 +25.16**, 2027 +1.33, then 3.5-6.2.
- Cumulative 2023-2025 growth is 1.1109 (2023 vintage) vs 1.1043 (2026 vintage): the 2025 levels agree within 0.6%. The whole gap is the 2026 step.
- Model: 2026 benchmark for an age-40 single, population weighted: about $672/month (ages 0-17 $412, 18-34 $560, 35-49 $721, 50-64 $1,265). Model growth path H (premium growth model) has 2027-2034 rates within a few tenths of CBO's 2024 vintage, so the level gap is roughly constant over 2026-2034.

My arithmetic (derived, not read off any table): CBO's 2024-vintage 2026 benchmark is 1.006 x 1.055-1.059 / 1.2516 = **0.85** of the actual 2026 level under an extension (0.88 with current-law growth 9.2%). The model's enhanced-case benchmark also carries its own solved response (phi 0.945-0.951), so the matching base scale is about 0.85/0.95 = **0.89** (0.92 if the response is CBO's 0.924). **Plausible equivalent scale: 0.85-0.92, central 0.88-0.89, i.e. a 11-15% gap, smaller than t7a's 15-30% conjecture.** A scale of 0.8 is below the supported range and is shown only as a bound.

Cannot verify: the June 2024 report itself (Sept 2023 is the proxy); CBO's own 2025 level and age mix; KFF's 2026 average benchmark (about $625 for a 40-year-old, from memory; if right, the model's $672 is 7% above it, though weighting differs, which would be a further, separate reason to scale down).

## 4. Results (model path, annual, 2026$, offers permanent)
| scale | R0 | phi | offers lost M | base outlay $B | enhanced $B | total change $B | incumbent change $B | new enrollees M | new cost $B | avg credit per entrant |
|---|---|---|---|---|---|---|---|---|---|---|
| 1.00 | 1.035 | 0.9513 | 2.70 | 100.4 | 150.2 | 49.8 | 6.49 | 6.61 | 43.3 | 6,549 |
| 0.90 | 1.149 | 0.9458 | 2.11 | 87.9 | 129.9 | 42.0 | 6.14 | 6.17 | 35.9 | 5,811 |
| 0.85 | 1.216 | 0.9442 | 1.88 | 81.6 | 120.4 | 38.8 | 6.14 | 5.98 | 32.6 | 5,455 |
| 0.80 | 1.290 | 0.9439 | 1.68 | 75.4 | 111.2 | 35.7 | 6.25 | 5.79 | 29.5 | 5,095 |
CBO new-enrollee cost (annual, 2026$): 30.6 (10-year reading, no divisor) or 33.8 (9-year reading). Model vs CBO at 10-year reading: +42% (1.0), +17% (0.9), +7% (0.85), -4% (0.8). At the 9-year reading: +28%, +6%, -3%, -13%.

Coverage and marketplace (millions of persons; the `extras` CSV columns are in millions already, I multiplied by 1e6 below by hand from the CSVs, whose "/1e6" column header is a units slip of mine in the script):
| scale | uninsured base -> enhanced | insured change | marketplace base -> enhanced |
|---|---|---|---|
| 1.00 | 27.46 -> 24.05 | +3.41 | 14.56 -> 21.17 |
| 0.90 | 27.46 -> 23.94 | +3.52 | 14.56 -> 20.73 |
| 0.85 | 27.46 -> 23.92 | +3.54 | 14.56 -> 20.54 |
| 0.80 | 27.46 -> 23.92 | +3.54 | 14.56 -> 20.34 |
Base enrollment is held fixed by the shifters (the base marketplace stays 14.56M), so the insured gain barely moves (CBO +3.4M). Total entrants fall 6.6M to 5.8M, and offers lost fall 2.70M to 1.68M, because a smaller credit in dollars moves fewer people.

Credit per entrant by band vs CBO (model avg 2026$; ratio = model / (CBO nominal / H); ratio_HI grows the benchmark by H and the contribution by I = 1.1627; CBO counts 3.4 / 1.4 / 1.0 / 0.7 / 0.4):
| scale | band | model new M | model avg | CBO avg | ratio H | ratio H,I |
|---|---|---|---|---|---|---|
| 1.00 | <400 | 4.49 | 6,931 | 7,510 | 1.12 | 1.10 |
| | 400-499 | 0.99 | 6,479 | 4,190 | 1.87 | 1.85 |
| | 500-599 | 0.40 | 5,624 | 2,980 | 2.29 | 2.25 |
| | 600-749 | 0.34 | 4,724 | 2,560 | 2.24 | 2.21 |
| | 750+ | 0.38 | 4,855 | 2,030 | 2.90 | 2.85 |
| 0.90 | <400 | 4.53 | 6,100 | | 0.98 | 0.97 |
| | 400-499 | 0.79 | 5,959 | | 1.72 | 1.70 |
| | 500-599 | 0.31 | 4,779 | | 1.94 | 1.92 |
| | 600-749 | 0.26 | 3,903 | | 1.85 | 1.82 |
| | 750+ | 0.29 | 3,674 | | 2.19 | 2.16 |
| 0.85 | <400 | 4.54 | 5,726 | | 0.92 | 0.91 |
| | 400-499 | 0.69 | 5,649 | | 1.63 | 1.62 |
| | 500-599 | 0.28 | 4,300 | | 1.75 | 1.73 |
| | 600-749 | 0.23 | 3,497 | | 1.66 | 1.63 |
| | 750+ | 0.25 | 3,003 | | 1.79 | 1.77 |
| 0.80 | <400 | 4.53 | 5,358 | | 0.87 | 0.85 |
| | 400-499 | 0.62 | 5,236 | | 1.52 | 1.50 |
| | 500-599 | 0.24 | 3,772 | | 1.53 | 1.52 |
| | 600-749 | 0.20 | 3,060 | | 1.45 | 1.43 |
| | 750+ | 0.20 | 2,319 | | 1.39 | 1.38 |
The 9-year reading does not change the per-person ratios (the divisor cancels in count x average only in the total); it only shifts the CBO total from 30.6 to 33.8.

Band cost split (new-enrollee cost, $B 2026$; CBO from Table 3 / 10 / H: <400 21.1, >=400 9.3):
| scale | <400 | >=400 |
|---|---|---|
| 1.00 | 31.1 | 12.1 |
| 0.90 | 27.6 | 8.2 |
| 0.85 | 26.0 | 6.6 |
| 0.80 | 24.3 | 5.2 |

## 5. Interpretation
Established (model runs):
1. Scaling the premium level down 10-15% lowers per-person credit above 400% by 8-21% (a smaller base is a small difference of two large numbers: credits fall faster than the benchmark, the contribution being fixed) and under 400% by 12-17%. At the supported scale (0.89 central) the above-400 credits are still **1.7-2.2x CBO**; they reach 1.4-1.5x only at the unsupported 0.8.
2. Most of the cost reduction above 400% comes from **fewer entrants** (1.7M at 1.0 to 1.28M at 0.8, against CBO 3.5M), not lower credit per person. This is the selection mechanism from t7a: only people with a large benchmark-over-contribution gap enter, so the average credit stays high and the count gets worse. The vintage correction therefore moves the total toward CBO through the wrong channel.
3. **Under 400% is the remaining miss**: 4.5M entrants (CBO 3.4M, 33% more) at every scale; at 0.85-0.9 the per-person credit is about equal to CBO's (ratio 0.92-0.98), so total under-400 cost is +24% to +31% against CBO at 0.9-0.85 (27.6 and 26.0 vs 21.1).
4. At about the central scale (0.9) the model cost is $35.9B vs CBO $30.6B (+17%, 10-year reading) or $33.8B (+6%, 9-year). So the vintage explains roughly 60% of the +42% miss in the 10-year reading (more than half of the $12.8B), conditional on the premium-scale equivalence of 0.85-0.92, which is derived arithmetic from proxy vintages.
5. Insured gain stays 3.4-3.5M, so coverage at the CBO target does not depend on the premium level; marketplace entrants fall by about 0.4M per 10% of premium, offers lost fall 0.6M.
6. The base-year credit outlay falls from $100.4B to $87.9B at 0.9 and $81.6B at 0.85. Not checked against any CBO baseline total (not requested).

Conjecture / caveats:
- **R0 and the claims scale.** R0 rises from 1.035 to 1.149 (0.9) and 1.29 (0.8) because only premiums were scaled; a CBO-vintage world with lower premiums would have lower claims too. R0 of 1.15-1.29 is an artefact of leaving claims fixed; it affects only the premium-loop response (phi 0.9513 -> 0.944, nearly unchanged, so the effect is small). A consistent test would scale `spend_scale` with the premium level to hold R0 at 1.0347. Not run (spend_scale default is owner-fixed, D1); worth one run at 0.9.
- **Theta/beta refit:** not needed to read the cost or coverage here (insured gain unchanged within 0.1M, base re-solved through the shifters). If a lower premium level were adopted as the model's base, beta would deserve a refit because the dollar response is estimated on actual prices and the credit-to-entry elasticity depends on the level. Defaults were not refit.
- The scale applies uniformly to ages and states. CBO's actual age and state mix is unobserved.

## 6. Decisions and empirical-meaning flags
- Chosen scales 1.0 / 0.9 / 0.85 / 0.8: 0.9 and 0.85 span the supported range 0.85-0.92 and 0.8 is a bound (DECIDED, AI, delegated).
- CHANGES EMPIRICAL MEANING (analysis only, never default): lowering every nongroup premium and the benchmark, with contributions and claims unchanged.
- Comparator: reported CBO totals both ways (10-year, no divisor; 9-year). Deflator H = 1.2125, I = 1.1627 as in t7a.
- The 0.85-0.92 range rests on the Sept 2023 vintage proxy and on my reading that CBO's extension-world benchmark has no expiry jump.

## 7. Files and reproduction
- Created: `choice_model/analysis/t8b_prem_scale.R`, `choice_model/analysis/t8b_tables.R`.
- Outputs: `choice_model/output/s15_t8b_{bands,summary,coverage,extras}_<stamp>_x<scale>.csv`, `s15_t8b_band_ratios.csv`, logs `s15_t8b_run_x<scale>.log`, `s15_t8b_chain.log`, `s15_t8b_tables.log`.
- Reproduce: for each s in 1.0 0.9 0.85 0.8 run `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 HISIM_PREM_SCALE=$s Rscript choice_model/analysis/t8b_prem_scale.R`, then `Rscript choice_model/analysis/t8b_tables.R`.
- Script note: in `extras`, the columns named `*_m` are already in millions (I divided by 1e6 again); multiply by 1e6 for persons-in-millions as in section 4.

## 8. Still open
- Re-run at 0.9 with `spend_scale` scaled by the same factor (R0 held at 1.0347) to remove the R0 artefact.
- Read the 60039 June 2024 subsidies report to replace the Sept 2023 proxy.
- Under 400%: 4.5M entrants vs 3.4M (take-up of the uninsured, t7a item 2) is now the main cost miss, unaffected by vintage.
- Above 400%: entrants are too few and too high-credit; premium level does not fix this.
