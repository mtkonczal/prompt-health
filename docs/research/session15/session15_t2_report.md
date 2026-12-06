# Session 15, task 2: match the cost side (report)

Script: `choice_model/analysis/t2_cost_match.R` (new; no shared model code edited). Defaults as of commit 0f529ce (beta 1.05e-3, theta 0.030, spend_scale 0.8887, silver-only CSR loading, real 2026 plans, M4 and O4 on, permanent kappa 2.45e-4), `HISIM_OFFERS=1`.

## 1. What I did and why

Goal: compare the model's premium tax credit (PTC) outlays with CBO 60437 (new-enrollee decomposition), 61734 (annual path) and S.3385 (FY2026-28 outlays), the first dollar comparison for the replica.

Approach, base year (2026 dollars, annual, modeled pool, current law vs enhanced credits, permanent employer offer response):
- Each unit (single person, or family HIU) has marketplace persons N and credit dollars D = sum over tiers of P x min(credit, gross premium). The offer response is applied by mixing offer states (4 for families, 2 for singles) with the solved drop probabilities, each state with its own credit eligibility. This differs from `premium_coverage_check.R` / `proj_ptc()`, which use the undropped state's credits only.
- New enrollees: new_i = max(0, N_enh - N_base) per unit (net flow into the marketplace within a unit). Their credit = unit's enhanced D times new/N_enh (same tier mix as the unit's enrolled). Incumbent change = D_enh - new dollars - D_base. These sum exactly to the total change.
- FPL band: the projected FPL the model uses for credits (`fpl_proj`).
- Fully subsidized: person on a marketplace plan with net premium 0 (credit >= tier gross premium).
- Two premium paths: the model's solved path (benchmark -4.87%, silver-loaded tier factors) and CBO's (benchmark factor forced to 0.924, tier factors scaled, drops recomputed).
- Worker-ESI plus family-marketplace (SMk) alternatives ARE included in the final run (credit recomputed with `ptc_amount`, as `fm_premiums` does). Check: modeled marketplace persons 14.56M base and 21.17M enhanced equal `eval_both` MKT exactly.

Projection years: `run_projection.R aligned`, offers on, years 2026, 2027, 2028, 2030, 2035, scenarios baseline, perm_offers, s3385_offers. `proj_ptc()` leaves out the SMk alternatives and dropped-offer states, so these credit changes are understated (see 3c).

## 2. Runs (for the timeline)

| Run | Command | Start - end | Wall | Avoidable? |
|---|---|---|---|---|
| Base year v1 (no SMk credits; superseded) | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/analysis/t2_cost_match.R base` | 20:11:37 - 20:16:20 | 4.7 min | Yes, partly: v1 omitted SMk alternatives (3M of 14.6M marketplace persons), found from the persons reconciliation; the rerun fixed it |
| Projection, aligned, 5 years | `... HISIM_OFFERS=1 Rscript choice_model/run_projection.R aligned 2026,2027,2028,2030,2035 baseline,perm_offers,s3385_offers s15t2` | 20:17:23 - 20:45:20 | 28 min (4.4, 5.2, 6.3, 5.3, 4.3 min per year) | No (projection years were not rerun after the session 14 refit) |
| Base year v2 (final) | same as v1 | 20:45:25 - 20:48:40 | 3.2 min | No |
| Projection summary | `Rscript choice_model/analysis/t2_cost_match.R proj choice_model/output/projection_aligned_s15t2.csv` | seconds | - | - |

One R process at a time throughout; the v1 run overlapped nothing. The projection ran while I edited (not ran) the script.

## 3. Results

### 3a. Base year, model vs CBO 60437

Model values are annual, 2026 dollars. "Scaled" multiplies by the mean premium index H over 2026-2034 (1.212, from `proj_indices`); using the income index instead (1.163) lowers scaled averages about 4%. CBO's totals are 2025-2034 nominal; since the enhanced credits are already law in 2025, the cost accrues in 2026-2034, so I divide CBO's decade totals by 9 and deflate by 1.212 for an annual 2026-dollar equivalent (flagged, my choice).

| Item | CBO 60437 | Model, model premium path | Model, CBO premium path (-7.6%) |
|---|---|---|---|
| PTC cost increase, annual 2026$ | 415/9/1.212 = **$38.0B** (nominal avg $46.1B) | **$49.8B** (+31%) | **$44.5B** (+17%) |
| of which new enrollees | 369/9/1.212 = $33.8B | $43.3B | $41.3B |
| New enrollees (M) | 6.9 | 6.61 | 6.69 |
| Average credit, new enrollees | $5,370 nominal | $6,549 (2026$) = **$7,941 scaled** (+48%) | $6,163 = $7,472 scaled (+39%) |
| New-enrollee share of increase | 89% | 87% | 93% |
| Incumbent credit increase | about $46B/decade = $4.2B/yr 2026$ | $6.5B | $3.2B |
| Share of increase to under 400% FPL | 69% (of new-enrollee cost) | 74.6% of total increase; 71.9% of new-enrollee cost | 73.2%; 72.2% |
| Fully subsidized (net premium 0), all enhanced enrollees | about 30% (denominator not stated in my notes; about 7M) | 46.3% (new enrollees: 24.9%) | 44.5% (new: 23.3%) |
| Base (current-law) PTC outlay, whole modeled pool | n/a | $100.4B | $100.4B |
| Enhanced outlay | n/a | $150.2B | $144.9B |

Table 3 by FPL, model path (new enrollees; CBO nominal, model 2026$ and scaled by 1.212):

| FPL | CBO enrollees (M) | CBO avg | CBO cost ($B, decade) | Model enrollees (M) | Model avg 2026$ | Model avg scaled | Model cost, annual 2026$ ($B) |
|---|---|---|---|---|---|---|---|
| Below 400% | 3.4 | 7,510 | 255.4 | 4.49 | 6,932 | 8,401 | 31.1 |
| 400-499 | 1.4 | 4,190 | 58.1 | 0.99 | 6,479 | 7,852 | 6.4 |
| 500-599 | 1.0 | 2,980 | 29.0 | 0.40 | 5,624 | 6,816 | 2.2 |
| 600-749 | 0.7 | 2,560 | 17.1 | 0.34 | 4,724 | 5,725 | 1.6 |
| 750%+ | 0.4 | 2,030 | 8.9 | 0.38 | 4,855 | 5,884 | 1.9 |
| All | 6.9 | 5,370 | 369 | 6.61 | 6,549 | 7,941 | 43.3 |

Below 400 detail (model path): <100 0.03M; 100-149 0.71M at $8,287; 150-199 1.22M at $8,234; 200-249 0.86M at $6,571; 250-299 0.82M at $5,788; 300-399 0.86M at $5,687. Full bands for both paths: `choice_model/output/s15_t2_base_year_bands_20261126_204525.csv`; summary `s15_t2_base_year_summary_20261126_204525.csv`.

Explanations and flags:
1. **Income mix of entrants (known miss).** Model new enrollees: 68% below 400% FPL (4.49M of 6.61M) against CBO's 50%; above 400% the model has 2.1M, CBO 3.5M. Under 400% the model's count is 1.1M too high.
2. **Average credit gap is concentrated above 400% FPL.** Under 400% the scaled average is $8,401 against $7,510 (+12%). Above 400% the model's credit is about twice CBO's (about $5,740 per person in 2026$, $6,960 scaled, against CBO's $3,230 = 113.1/3.5). So the dollar miss is mostly per-person credit above 400%, not only the count. Candidate causes, none tested: (i) vintage: 60437 is a June 2024 baseline, built before the 2026 premium jump, while the model uses actual 2026 plan prices; scaling by H cannot repair that; (ii) age and premium mix of the model's high-income entrants (older people have larger benchmark premiums, and above 400% the credit is benchmark minus 8.5% of income); (iii) CBO's "average annual credit" may be per enrollee-year with partial-year enrollment, while the model counts a person fully enrolled. I did not test (ii) or (iii). My attempted "average new-enrollee benchmark premium" column in the CSV is unreliable (it weights only silver choices for families) and should be ignored.
3. **Premium path.** CBO's -7.6% (against the model's -4.9% in 2026) cuts the total increase by $5.3B a year (49.8 to 44.5) and the average new credit by 6%, consistent with the earlier "$4-9B" estimate. Enrollment barely moves (new 6.61M vs 6.69M).
4. **Incumbent increase** is higher in the model ($6.5B vs about $4.2B a year) on the model's path, and close on CBO's ($3.2B).
5. **Fully subsidized share:** the model's 46% is far above CBO's "about 30%". Driver: at 100-150% FPL the enhanced contribution is 0%, so every tier up to benchmark is free (92% of enrollees there are fully subsidized). The model has 6.5M enrollees in that band; the share of that band in the CMS 2026 income mix may explain part. The denominator of CBO's 30% was not checked in the source letter; flagged.
6. **Not produced by the model** (CBO totals include these): revenue effects of compensation shifting to wages (+$101B over the decade), employer penalties (about $3B), Medicaid/CHIP (+$21B), BHP and 1332 waivers (+$17B), other outlays (-$13B), administrative pieces. So the model's PTC comparison is to CBO's $415B PTC line (outlays plus lower revenues), not to the deficit ($335B). The model also splits no outlay/revenue distinction (refundable vs offset against tax liability); CBO's $250B outlays and $164B lower revenues are both inside the $415B.
7. **Base outlay check:** the old checker's $88.6B for current law omitted the SMk alternatives and was computed at the undropped state; the complete figure is $100.4B. Compare with the CMS 2026 enrollee credits that the base file matches within 1% (not rechecked here).

### 3b. Projection years, model vs CBO

Model: calendar-year change in PTC outlays (perm_offers or s3385_offers minus baseline, from `proj_ptc()`), nominal $B (2026-dollar value times the income index I). The "full" column scales by the base year's ratio of the full decomposition to `proj_ptc` (49.77 / 36.96 = 1.347) as a rough correction for the omitted SMk and dropped-offer credits; this scaling is my approximation, not a model output.

Permanent extension (CBO 61734; "PTC cost" is not in Table 1, which gives net outlays including Medicaid and other lines, and revenues):

| Year | Model baseline PTC | Model change (proj_ptc) | Model change, scaled to full | CBO 61734 outlays (FY) | CBO deficit effect (FY) |
|---|---|---|---|---|---|
| 2026 | 89.1 | 37.0 | 49.8 | 24.6 | 23.4 |
| 2027 | 79.9 | 36.2 | 48.8 | 26.3 | 31.9 |
| 2028 | 81.1 | 37.3 | 50.3 | 24.1 | 30.4 |
| 2030 | 90.1 | 42.7 | 57.5 | 28.3 | 32.8 |
| 2035 | 121.4 | 58.1 | 78.2 | 35.7 | 43.9 |

Model insured effects in the same runs: +3.41M (2026), +3.42M (2027), +3.40M (2028), +3.55M (2030), +3.81M (2035) vs CBO 2.0, 3.5, 3.7, 3.6, 3.8. Benchmark premium effect -4.9%, -7.5%, -8.2%, -7.5%, -7.3%.

S.3385 (extension through 2028, model `s3385_offers`; CBO outlays $17.1B, $27.5B, $23.2B):

| Year | Model change (proj_ptc) | Scaled to full | CBO outlays (FY) |
|---|---|---|---|
| 2026 | 35.3 | 47.6 | 17.1 |
| 2027 | 34.9 | 47.0 | 27.5 |
| 2028 | 35.9 | 48.4 | 23.2 |

Reading and flags:
- **Not comparable line for line.** CBO's outlays are only the refundable part of credits plus Medicaid/other lines; the nonrefundable part shows up as lower revenues (60437: $164B of $415B, 40%). The model's change is total credit dollars. CBO's total PTC cost for the extension, about $41-46B a year nominal over the decade, is the right comparator: model `proj_ptc` change is 36-43B in 2027-2030 (close, slightly under), the scaled full figure is 49-58B (18-40% over). Because the rough scaling in the table is uncertain, treat model/CBO as roughly 1.0-1.4 in 2027-2030, rising later: the model's change reaches $58B (unscaled) in 2035 against CBO's $36B outlays plus about $14B of added lower revenues.
- **Fiscal vs calendar year.** CBO is by fiscal year (Oct to Sep), and the credit for plan year t is paid through advance payments in year t and reconciled at filing in year t+1. The model is calendar-year, static steady state with no transition, so 2026 (FY2026 enactment on Sept 30, 2025; 2026 premiums only -2.4% in CBO) and the S.3385 FY2026 figure ($17.1B) are not comparable with the model's full-effect year. CBO's FY2026 and FY2027 reflect ramp-up of enrollment and insurers not pricing in the policy.
- **Rising path.** The model's baseline credit outlays dip in 2027 (aligned marketplace enrollment falls 15.1M to 11.4M) and rise to $121B by 2035 (premium growth H); the change grows 36 to 58 from 2027 to 2035 (+60%) against CBO outlays +36% over the same span.
- **Only five years run** (2026-2028, 2030, 2035); 2029 and 2031-2034 were not run, so no 10-year total. A trapezoid over the five run years is not a substitute.

## 4. Decisions made (for "DECIDED (AI, delegated)")

1. Compare at the default configuration with permanent offers; premium path reported both ways (item 2c).
2. New enrollee defined as net unit-level increase in marketplace probability (max(0, N_enh - N_base)); incumbents get the residual. Changes how the new/incumbent split is read, not the totals. Empirical meaning flag: gross entrants and leavers within a unit are netted.
3. FPL by `fpl_proj` (projected FPL used for credits), not annual FPL.
4. Unit scaling: CBO decade totals divided by 9 (2026-2034, since 2025 credits are already law), averages and totals deflated by mean premium index H over 2026-2034 (1.212); income-index alternative given (1.163).
5. Fully subsidized = net marketplace premium 0 at the chosen tier.
6. Included the SMk alternatives in the credit calculation in the script; did NOT change `proj_ptc()` (shared code), hence the approximate rescaling for projection years.
7. Ran only five projection years (time budget; one worker).

Nothing here changes a model specification or default.

## 5. Files

Created: `choice_model/analysis/t2_cost_match.R`; `choice_model/output/session15_t2_report.md`; CSVs `s15_t2_base_year_bands_20261126_204525.csv`, `s15_t2_base_year_summary_20261126_204525.csv` (final), `s15_t2_base_year_bands_20261126_201136.csv`, `s15_t2_base_year_summary_20261126_201136.csv` (v1, superseded: no SMk credits), `s15_t2_projection_ptc_20261126_204525.csv`; `projection_aligned_s15t2.csv` and `.progress`; logs `s15_t2_base_run.log`, `s15_t2_base_run2.log`, `s15_t2_proj_run.log`, `s15_t2_proj_start.txt`, `s15_t2_base2_time.txt`.

Reproduce:
```
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/analysis/t2_cost_match.R base
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/run_projection.R aligned 2026,2027,2028,2030,2035 baseline,perm_offers,s3385_offers s15t2
Rscript choice_model/analysis/t2_cost_match.R proj choice_model/output/projection_aligned_s15t2.csv
```

## 6. Still open

- Diagnose the above-400% credit gap (age/premium mix of entrants; whether CBO's average is per enrollee-year; the 2024 baseline vintage).
- CBO's denominator for "30% fully subsidized"; the model gives 46%.
- Make `proj_ptc()` include the SMk alternatives and the dropped-offer states (shared code, small additive change), then rerun the projection years including 2029 and 2031-2034 for a decade sum comparable with 61734's $349.8B / PTC $415B-type totals.
- Outlay vs revenue split (refundability) and the revenue offsets from compensation shifting, which need marginal tax rates.
- Transition-year timing for temporary policies (S.3385 FY2026).
- README table (second_next_steps task 2 "done when") not written: README edits are the lead's.
