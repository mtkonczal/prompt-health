# Session 15c, task t8a: CBO 60437 Table 3 denominator, and OFF/ESI alignment constants

## 1. What I did and why

Job 1 (read-only): read `references/cost_estimates/2024-06_60437_permanent_ePTC_extension_letter.pdf` with pdftotext (pp. 5-6 text, p. 9 Table 2, p. 10 Table 3) to establish what Table 3 averages and totals, then restated the t2 model-vs-CBO cost comparison.
Job 2 (small code): record `align_ESI` and `align_OFF` in the projection CSV when those groups are aligned.

## 2. Job 1: what the document says

Evidence (quotes are short; page numbers are the letter's):
- p. 6 text: CBO and JCT "estimate that, in each year over the 2025-2034 period, the policy extension would attract 6.9 million additional enrollees to the marketplaces, on average, relative to current law (see Table 3). Those enrollees would receive an average annual credit of $5,370, which would account for $369 billion, or 89 percent, of the estimated $415 billion increase in the cost of the credit over that period."
- p. 10, Table 3 title: "...Increased Premium Tax Credit Under a Permanent Extension..., 2025-2034". Column headers: "Average Annual Increase in Marketplace Enrollees (millions)", "Average Annual Premium Tax Credit (dollars)", "Total Cost of the Premium Tax Credit for Additional Marketplace Enrollees (billions of dollars)". Total row: 6.9M, $5,370, $368.5B.
- Arithmetic check: 6.9M x $5,370 x 10 = $370.5B (vs 368.5 shown; rounding of 6.9 and 5,370). By band: 3.4M x $7,510 x 10 = $255.3B (table: 255.4); 1.4 x 4,190 x 10 = 58.7 (58.1); 1.0 x 2,980 x 10 = 29.8 (29.0); 0.7 x 2,560 x 10 = 17.9 (17.1); 0.4 x 2,030 x 10 = 8.1 (8.9). The factor is 10 in every row (rounding of the one-decimal enrollee counts explains the scatter).
- p. 3 (and Table 2): the $415B PTC increase and the $335B deficit effect are "over the 2025-2034 period" by fiscal year; Table 2 columns are FY2025 through FY2034, ten columns. Table 2 shows FY2025 effects of almost zero (outlays $0.66B; deficit +$0.17B) against about $26-27B in FY2026 and FY2027. The enhanced credits are already law through calendar 2025 (p. 1, p. 3), so FY2025 carries essentially none of the increment.

Answers:
1. Enrollee counts: annual averages over the ten-year window 2025-2034, not a specific year. The text says "in each year ... on average" and the column header says "Average Annual".
2. $5,370 is an annual credit per additional enrollee, averaged over the window.
3. "Total cost" is the ten-year total over FY2025-2034: enrollees x average annual credit x 10 years. 6.9M x $5,370 x 10 = $370B = the $369B (368.5) that is 89% of $415B. The $415B is also a ten-year total. So the per-year CBO comparator is the decade total divided by 10 if you take the document literally (the letter's 6.9M is a 10-year average, so it includes FY2025).
4. Tie to $415B: new enrollees $368.5B / $415B = 89%; the rest ($46B) is the lower maximum contribution for people who would be enrolled under current law (incumbents).
5. The ambiguity: the window has 10 fiscal years but the policy increment is only nonzero from 2026 (9 years in effect). The letter never says FY2025 is zero in the enrollee average, but Table 2 (FY2025 about 0.2-0.7B) and the law (credits already in force in 2025) make it near certain. If so, 6.9M is a 10-year average that includes a zero year, and the average in a year in which the policy operates is 6.9 x 10/9 = 7.67M, while the average credit per enrollee-year is unchanged (368.5B / (7.67M x 9) = $5,340; the $5,370 is per enrollee-year either way).

So: a "per year" CBO comparator is either (a) decade total / 10 = the letter's own annual average, including the zero-effect 2025, or (b) decade total / 9 = average over years in which the policy operates. Both are correct as labelled. For judging a steady-state model year (the model has no transition and no 2025), (b) is the appropriate one; t2's /9 used (b). t7a's /10 is the literal reading (a). The ratio between them is exactly 10/9 = 1.11, and the choice moves the model/CBO cost ratio from about 1.3 to about 1.45. The document does not settle which the lead should adopt; I recommend (b) for cost and the enrollee count, with (a) reported alongside.

## 3. Restated comparison (2026 dollars; model from `s15_t2_base_year_summary_20261126_204525.csv`, model path)

Deflator: mean premium index H over 2026-2034 = 1.2125 (the t2 value, from `scale_H` in the CSV). For (a) a window including 2025 would use a slightly lower mean H (2025 index not in the t2 file); I keep 1.2125 for comparability, so (a) in 2026 dollars is a touch understated.

| Item | CBO nominal /yr, (a) divisor 10 | CBO 2026$ (a) | CBO nominal /yr, (b) divisor 9 | CBO 2026$ (b) | Model | Model / CBO (a) | Model / CBO (b) |
|---|---|---|---|---|---|---|---|
| PTC increase, total ($B/yr) | 41.5 | 34.2 | 46.1 | 38.0 | 49.77 | 1.45 | 1.31 |
| New enrollees' cost ($B/yr) | 36.85 | 30.4 | 40.94 | 33.8 | 43.28 | 1.42 | 1.28 |
| Incumbent increase ($B/yr), 46B decade | 4.6 | 3.8 | 5.1 | 4.2 | 6.49 | 1.71 | 1.54 |
| New enrollees (M) | 6.9 | | 7.67 | | 6.61 | 0.96 | 0.86 |
| Average credit per new enrollee ($) | 5,370 | 4,429 | 5,340 | 4,403 | 6,549 | 1.48 | 1.49 |
| New-enrollee cost, <400% FPL ($B/yr) | 25.5 | 21.1 | 28.4 | 23.4 | 31.14 | 1.48 | 1.33 |
| New-enrollee cost, 400%+ FPL ($B/yr) | 11.3 | 9.3 | 12.6 | 10.4 | 12.15 | 1.30 | 1.17 |

Band detail: the model's new-enrollee cost below 400% FPL is 31.14B (CSV `new_cost_b_lt400`), above 400% is 12.15B. CBO below 400%: 255.4B decade = 21.1B/yr 2026$ (a) or 23.4B (b); model ratio 1.48 (a), 1.33 (b). CBO above 400%: (58.1+29.0+17.1+8.9) = 113.1B decade = 9.3B/yr (a) or 10.4B/yr (b) in 2026$; model 12.15B, ratio 1.30 (a), 1.17 (b).

Reading:
- The right ratio: model / CBO cost = 1.31 (t2's /9 figure stands, 49.8 / 38.0) if the comparator is an average over the nine policy years; 1.45 (t7a's figure, 49.8 / 34.2) if it is the letter's literal ten-year average. Neither t2 nor t7a is wrong; they answer different questions. t2's /9 is correct for a steady-state policy year; I flag t7a's /10 as the literal-document value.
- Decomposition (b): model enrollees 14% below CBO (6.61 vs 7.67M), average credit 49% above (6,549 vs 4,403), net cost 28% above on new enrollees. Under (a) the enrollee gap looks like only -4% and the cost gap 42%. So the substantive finding does not change: the cost overshoot is a per-enrollee credit overshoot (+48 to 49%, robust to the divisor), and the divisor only changes how big the enrollee shortfall appears. The average credit is the cleanest comparator because per enrollee-year it does not depend on 9 vs 10.
- Deflator sensitivity: using the income index (1.1627) instead of H raises the CBO 2026$ amounts about 4% and so lowers every model/CBO ratio by about 4%.

## 4. Job 2: recording `align_ESI` and `align_OFF`

Edit: one hunk in `choice_model/run_projection.R`, inserted just before the `if (ptcf_on) out <- rbind(...)` line. For each of ESI and OFF that is in `HISIM_PROJ_ALIGN`, it appends one row `align_<g>` (measure, with `cst[[g]]`) for the year's baseline. No existing column or row is altered; with the default `MCD,MKT` nothing is added. (I edited the runner rather than `R/13_projection.R`; the constants are only held in the runner. No file in `choice_model/R/` was changed, so `check_defaults_identity.R` is trivially satisfied; the reference copy was taken with `git archive HEAD choice_model/R` before the edit at `/private/tmp/claude-501/-Users-mtkonczal--claude-spares-spare-cfVjFR/db37608a-5d20-4cf1-a19f-05e2661642be/scratchpad/ref`, and `git status` showed a clean tree at the start.)

Runs (one R process at a time, threads pinned to 1):
| Run | Command | Time | Wall | Avoidable? |
|---|---|---|---|---|
| Aligned 2027 with all four groups | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_PROJ_ALIGN=MCD,MKT,ESI,OFF Rscript choice_model/run_projection.R aligned 2027 baseline s15_t8a_constants` | 06:22:55 - 06:25:56 | 3.0 min | No |
| `Rscript choice_model/tests/test_core.R` | same, threads pinned | 06:25:56 - 06:25:57 | about 1 s | No |

Output `choice_model/output/projection_aligned_s15_t8a_constants.csv` now contains, for 2027 baseline: align_MCD -178.37, align_MKT -601.02, align_ESI -34.15, align_OFF +591.65 (2026 income-equivalent $/yr), alongside all existing measures. The run log shows alignment converged (6 outer passes, gaps within 0.002M). `test_core.R`: "All tests passed." Defaults identity: no file under `choice_model/R/` was touched, so `check_defaults_identity.R` was not run (nothing for it to compare; the default MCD,MKT run writes no new rows because the loop only fires for ESI/OFF in `HISIM_PROJ_ALIGN`). I did not run a default-aligned run to diff the CSV; that is the one unverified claim, resting on the code reading.

## 5. Decisions

1. Reported both the /10 (literal) and /9 (policy-years) per-year comparators; recommend /9 for a steady-state model year. Changes the reading of the model/CBO ratio, not any model setting.
2. Put the new columns in `run_projection.R` (additive, conditional on aligned groups) rather than in `R/13_projection.R`.
3. Kept the t2 deflator H = 1.2125 for both divisors (flagged).

## 6. Files

Changed: `choice_model/run_projection.R` (one hunk). Created: this report, `choice_model/output/projection_aligned_s15_t8a_constants.csv` and `.progress`, logs `s15_t8a_run.log`, `s15_t8a_testcore.log`, timing files `s15_t8a_*.txt`.

## 7. Open

- Is the letter's 6.9M average literally zero-diluted by 2025? Only the second CBO source (a table by calendar year of marketplace enrollment under both policies, if it exists in the 60437 supporting data or in the 61734 report) could settle it.
- Mean H over 2025-2034 (for the /10 reading) was not computed.
