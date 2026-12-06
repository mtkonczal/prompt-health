# Session 15b, task t7a: why are the new enrollees 68% under 400% FPL, and credits above 400% twice CBO's? (report)

ANALYSIS ONLY. No shared model code, default or switch changed. New files: `choice_model/analysis/t7a_units.R` (per-unit tables), `choice_model/analysis/t7a_tables.R` (all tables below). Setup is the same as `t2_cost_match.R` (defaults of commit fdf94ff, `HISIM_OFFERS=1`, model's solved premium path, benchmark factor 0.9513, offers lost 2.70M). Reproduced t2 exactly: 6.609M new, 4.492M under 400, new cost $43.28B, base $100.4B, enhanced $150.2B, marketplace 14.56M -> 21.17M.

## 0. Runs (for the timeline)
| Run | Command | Time | Avoidable |
|---|---|---|---|
| Units build | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/analysis/t7a_units.R` | about 00:12-00:20 on 2026-11-27, 8.4 min (setup 5.6 min, slowed by other agents' processes) | no |
| Tables | `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7a_tables.R` (run 4 times: two typo fixes, two additions) | seconds each | the reruns were my bugs |

## 1. The two base-year outlays ($89.1B vs $100.4B): established
- Cause is a script edit, not code, data, defaults or offers. v1 (20:11) logged "base marketplace persons (modeled, credit alts only): 11.51M vs eval_both MKT 14.56M; $89.13B"; v2 (20:45) logged "14.56M vs 14.56M; $100.42B". The only difference: between the runs `t2_cost_match.R` was edited (20:18) to add the worker-ESI + family-marketplace (SM1*/SM2*) alternatives, 3.05M marketplace persons and $11.3B of credits. Every other logged quantity is identical in the two runs: R0 1.0347, benchmark factor 0.9513, offers lost 2.70M, same defaults line. Other agents' edits to `choice_model/R` in that window (00_params 20:56, 01_plan_design 20:28, 14_ptc_full 20:53, 15_transition 20:57) are gated off by default and the identical numbers confirm no effect.
- **$100.4B is right** (persons tie to `eval_both` exactly, and it is the full marketplace set). The $89.1B equals `proj_ptc()`'s undropped-state number (t2 table 3b, 2026 row). PROGRESS_PLAN's phrase "second is final (later defaults/data)" should read "second adds the SMk alternatives". The header comment of `t2_cost_match.R` still says SMk are left out (stale).

## 2. A comparator problem in t2 that matters for the headline (flag, not resolved)
CBO Table 3 is self-consistent only with 10 years of annual cost: 3.4M x $7,510 x 10 = $255B; 6.9M x $5,370 x 10 = $370B (= the 369 in the table). t2 divided the decade totals by 9. If the 6.9M and $5,370 are annual averages, CBO's new-enrollee cost is 6.9 x 5.37 = $37.0B nominal = $30.6B in 2026$ (deflator 1.212), not $33.8B, and the model's $43.3B is +42% rather than +28%. If instead 6.9M is a 10-year average including a zero 2025, the 9-year average count is 7.7M. I cannot tell which from the table; the 60437 text should settle it. All counterfactuals below use count x average credit (no year divisor), CBO credits deflated by H = 1.212 (2026-2034 mean).

## 3. Test 1: who the entrants are (model path, annual, M persons)
Band by projected FPL (the income used for credits):
| FPL | CBO | Model | % of model | via switching / via employer offer loss | model avg credit 2026$ |
|---|---|---|---|---|---|
| <400 | 3.4 | 4.49 | 68.0 | 3.86 / 0.63 | 6,931 |
| 400-499 | 1.4 | 0.99 | 15.0 | 0.80 / 0.20 | 6,479 |
| 500-599 | 1.0 | 0.40 | 6.1 | 0.30 / 0.10 | 5,624 |
| 600-749 | 0.7 | 0.34 | 5.2 | 0.25 / 0.09 | 4,724 |
| 750+ | 0.4 | 0.38 | 5.8 | 0.29 / 0.10 | 4,855 |

Where the extra below-400 entrants come from (all established, from the model's own probabilities):
- **Origin below 400: 72.5% previously uninsured (3.26M), 26.0% employer (0.58M switching, 0.59M offer loss), 1.0% outside, 0.5% Medicaid.** The model's uninsured entrants under 400% (3.26M) alone nearly equal CBO's entire under-400 count (3.4M). Take-up: 13.9% of the 23.4M modeled uninsured under 400% (about 35% of the 9.4M uninsured or outside who have a positive current-law-state credit offer).
- Singles vs families: singles 72% under 400 (1.74 of 2.41M), families 66% (2.75 of 4.19M). Families supply 1.9x more entrants; neither type explains the gap alone.
- Age: only 24% of under-400 entrants are 50-64 (base marketplace enrollees under 400: 32%); 46% are under 35. Above 400, 52-69% are 50-64.
- Channel: employer offer loss is 14% of entrants under 400 and 20-27% above 400 (1.11M of 6.61M overall, matching 2.70M offers lost times about 0.4 entry).
- Income concept: 30% of entrants sit in a different band under annual income than under projected income; 40.6% of under-400 entrants are subsidy reporters whose projected FPL was set by the CMS-calibrated income, and 11.7% of under-400 entrants have annual FPL of 400+. So the projected-income device pushes about 0.5M entrants down, but moving them would not close the 1.1M gap (and CBO's measure is also CMS-like).

Why the above-400 response is short (established unless marked):
1. **Non-marketplace pool above 400% is tiny and mostly credit-ineligible.** Persons above 400% not on the marketplace in base: uninsured or outside 5.9M (1.78/0.97/0.83/2.29 by band); with a positive enhanced credit only 2.6M (44%), because credit = benchmark minus 8.5% of income, which is zero for young, high-income, low-premium units. Entrants from uninsured or outside above 400 are 1.54M, about 59% of that credit-positive pool, so the pool, not take-up, caps it. CBO's 3.5M cannot be reached from this pool without large employer inflow.
2. **Firewall bars all employer workers above 400% unless the offer is dropped**: 100% of 92M employer-plan persons above 400% are "affordable" (contribution $1,530 single, $7,260 family flat, against 9.96% of income); zero have a credit with the offer kept. So above-400 employer entrants come only through offer loss: 0.49M of 2.12M above-400 entrants (23%). Mean drop probability is 2.7-3.1% per holder in every band above 400 (3.5% below), ESI persons lost above 400: 1.33M. Of the ESI persons lost above 400, only 29-62% enter the marketplace; the rest become uninsured (0.10-0.21M per band; 750+: 0.21M uninsured, 0.15M outside, only 0.14M marketplace). Below 400, 75% of those who lose employer coverage take the marketplace.
3. The flat contribution is a model simplification; a distribution of contributions (some above-400 firms charge much more) would let more workers pass the firewall in the model but CBO's actual rule is not known to me. Conjecture.
4. Employer across all bands: ESI persons lost 3.50M (matches CBO -3.5M), but only 1.75M of them (50%) are counted as marketplace entrants; net UN -3.41M, Medicaid +0.50M, marketplace +6.60M, outside -0.19M. CBO's 6.9M new enrollees with +3.4M insured implies about 3.5M of entrants from other coverage (mostly employer); the model has 2.35M (1.75 employer, 0.59 outside, 0.02 Medicaid) and 4.25M from uninsured (64% against CBO's about 49% implied, conjecture on CBO's origin split). This is the same story as the income mix: the model's entrants are too uninsured-heavy, and the uninsured are low income.

## 4. Test 2: credit sizes (entrants above 400%)
2026$ per person-year, model path (credit = benchmark minus contribution; contribution = applicable percentage x income per person; benchmark = SLCSP of the eligible members, mixed across offer states):
| FPL | model avg credit | benchmark per person | contribution per person | model scaled (H) | model scaled (benchmark x H minus contribution x I) | CBO | ratio (H) | ratio (H,I) |
|---|---|---|---|---|---|---|---|---|
| 400-499 | 6,479 | 10,934 | 4,400 | 7,856 | 8,073 | 4,190 | 1.9 | 1.9 |
| 500-599 | 5,624 | 11,062 | 5,417 | 6,819 | 7,088 | 2,980 | 2.3 | 2.4 |
| 600-749 | 4,724 | 10,667 | 5,937 | 5,728 | 6,023 | 2,560 | 2.2 | 2.4 |
| 750+ | 4,855 | 11,231 | 6,374 | 5,887 | 6,204 | 2,030 | 2.9 | 3.1 |
| all >=400 | 5,740 (6,960 scaled) | 10,969 | 5,198 | | | 3,271 (count-weighted) | 2.1 | |
Scaling used: H = 1.2125 and I = 1.1627 (means 2026-2034 of `proj_indices()`), assuming CBO's averages are nominal; the second scaled column grows the benchmark with premiums and the contribution with income (the credit above 400 is a small difference of two large numbers, so scaling the credit by H overstates it slightly). I could not build a 2025 index (only 2026+ is in `proj_indices`), so CBO's 2025 start year is not reflected.

Drivers (established):
- **Selection by credit size.** Entrants above 400% have benchmark $10.9-11.2k per person versus $8.1k (400-499) falling to $4.6k (750+) for all enhanced enrollees in those bands; they are 52-69% aged 50-64 (all enrollees: 25-35%), and only people with a large benchmark-over-contribution gap enter. Singles above 400: age 60-64 $9,698 credit, 50-59 $6,031, under 40 about $1,900-3,000; 51% of single entrants above 400 are 50 or over. Families of 1-2 get $7.0-7.6k, families of 4-5 $2.7-3.6k.
- Per-person credit above 400 at CBO's -7.6% path (t2): 6,060 / 5,100 / 4,186 / 4,047 (2026$), only 6-17% lower; premium path is not the main driver.
- **Premium level and vintage (conjecture, arithmetic only).** Holding contributions fixed, a benchmark 15% lower gives 5,094 / 3,986 / 3,130 / 3,172 (2026$), still 1.5-1.9x CBO's 2026$ equivalents (3,456 / 2,458 / 2,111 / 1,674); about 30% lower gives 3,261 / 2,329 / 2,044 / 2,016, close to CBO. The model uses actual 2026 plans (real_plans) while 60437 (June 2024) predates the 2026 premium jump. A 15-30% benchmark gap is a plausible size (I recall 2026 benchmarks about 26% above 2025 and CBO's 2024 baseline growing a few percent a year; not verified here). Age and state mix of CBO's entrants I cannot observe.
- Part of the gap can also come from who enters: the model needs a big credit to move people (above-400 entrants with credit near zero are few), while CBO's average is only $2-4k, implying many small-credit entrants. Conjecture; testable by lowering the premium sensitivity of the above-400 shifters or comparing the share of entrants with credits below $1,000.

## 5. Test 3: what the mix and credit size imply
Cost counterfactuals (annual, 2026$; new-enrollee cost; CBO = count x average / 1.212):
| | <400 | >=400 | total |
|---|---|---|---|
| Model | 31.1 | 12.1 | 43.3 |
| CBO | 21.1 | 9.4 | 30.5 |
| Model counts x CBO credits per person | 27.8 | 5.8 | 33.6 |
| CBO counts x model credits per person | 23.6 | 19.9 | 43.5 |
- Total miss $12.8B (+42% on this comparator): $10.1B under 400, $2.7B above. **CBO's counts at the model's credit sizes give $43.5B, the model's own cost: the cost miss is entirely credit per person, not the income mix.** The mix shifts cost between bands (too many entrants under 400 costs +$6.8B against CBO's per-person credit, too few above 400 saves about $4B) and the two nearly cancel. Under 400 the per-person credit is only 12% above CBO's ($6,931 vs $6,194 deflated); above 400 it is 2.1x.
- Entrant risk (session 8 idea, unit-level): claims/premium at factor 1 of entrants' units is 0.91 under 400 (healthier than R0 1.035), 0.97 / 1.00 at 400-599, 1.18 / 1.27 at 600+. First-order entry contribution to the benchmark change: -2.34pp (<400), -0.30, -0.07, +0.24, +0.57; total -1.90pp of the solved -4.87%. **Fixing the band mix to CBO's counts (model risk per entrant in each band) makes the first-order entry effect smaller (-1.29pp), not larger**, because 1.4M more older, sicker high-income entrants replace 1.1M cheap low-income ones. So the income mix by itself is not a route to CBO's -7.6%; the premium gap more likely needs the age/risk of entrants (CBO's entrants under 400 sicker or older than the model's 46% under 35) or the CSR channel. Approximation: entrants' risk is the unit's enhanced-enrollee risk times the entrant share.

## 6. Ranked causes and cheapest tests
1. **Credit per person above 400% (2.1x), from a large benchmark-minus-contribution gap among older high-premium entrants and 2026 plan prices** (explains all of the dollar miss, established by the counterfactual; the price vintage part is conjecture). Cheapest tests: (a) rerun t7a with the benchmark scaled by 0.80-0.85 inside the credit only (`ptc_amount` benchmark argument) and see how credits and entrants above 400 move; (b) tabulate entrants above 400 by credit decile to see whether CBO-like small-credit entry is missing.
2. **Too many previously uninsured entrants under 400%, 3.26M = 13.9% take-up** (established). Tests: raise the uninsured-to-marketplace disutility for under-400 via a shifter cut or check calibration to CMS under-400 enrollment by cell (the base marketplace under 400 is 13.0M, all calibrated); compare with CBO's uninsured fall by income if available.
3. **Employer channel too weak above 400% and too leaky overall**: firewall absolute for offers above 400; 3% drop rates; half of employer losers go uninsured or outside instead of the marketplace. Tests: apply drop probabilities by WTP cell with income weighting (the cell-level dW is averaged over wage bands); make dropped-offer workers' alternatives more marketplace-favoring (the UN share of dropped workers above 400 is 28-42%); vary offer_kappa by wage band only as a diagnostic.
4. **Uninsured/outside pool above 400% credit-ineligible** (2.6M of 5.9M have positive credit). Not a bug (schedule math); only the base counts of uninsured high-income people could be questioned (CMS-style projected income does not apply to them).
5. **Comparator issues**: CBO 9 vs 10 years (section 2), nominal vs 2026$ scaling, 2024 vintage baseline. Resolve by reading 60437's Table 3 notes.
6. Projected-income reporters (40.6% of under-400 entrants): worth a sensitivity (entrants by annual income) but cannot close the gap.

## 7. Decisions, flags, files
- Decisions: used the t2 definition of entrants (net unit-level increase), origin pro rata over the types whose person counts fall, channel split by keeping vs dropping the offer, CBO per-person cost = Table 3 average / H. No empirical specification changed; the comparator change (no /9) is a reading choice, flagged in section 2.
- Limitations: entrant origin is a probabilistic allocation, not individual tracking; family ages are shares of on-plan members; the risk table uses unit-level enrollee risk.
- Files: scripts above; log `choice_model/output/s15_t7a_units_run.log`, `s15_t7a_tables.log`; data `s15_t7a_units_20261127_002018.rds`, `s15_t7a_entrant_units_*.rds`, CSVs `s15_t7a_{entrants_by_band,by_unit,by_channel,by_origin,by_age,pool_base,eligible_pool,credit_by_band,cost_counterfactual,entrant_risk}_*.csv`.
- Still open: read 60437's notes on years and units; test items in section 6.
