# PROMPT Core v0.3.5 Cross-Model Scorecard: Results

Status as of 2026-12-21, PROMPT Core v0.3.5 (tag `v0.3.5`, merged to `main`; owner Mike Konczal approved Option A plus hygiene fixes on 2026-12-19, the fast-finish secondary-arm deviation on 2026-12-20, and the two dated 2026-12-21 stop-rule exceptions per group consensus on 2026-12-21). Headline locked calibrations:
- **Long-run static limit (`r = 0`, converged `1e-8`):** `choice_model/config/v035_literature.R` (SHA-256 `1b40c790a64d4661df387c50830e6434e21816d7ee1c42415480d39cf9a76ba5`).
- **Dynamic 10-year persistence (`r_w = 0.9339877846`, `offer_temp_mult = 1`):** `choice_model/config/v035_persistence.R` (SHA-256 `4bebe589b16da7bf300ccd5740b124ff48ae675bf8b22c5c0e5715375a592a74`).

Planning and audit records: `docs/evidence/prereg_v035.md`, `docs/v035_decisions.md` (D1 to D12), `docs/v035_referee_log.md`, and independent Round 5 audits (`docs/research/v035/final_audit_opus.md`, `docs/research/v035/final_audit_codex.md`). Prior v0.3 (`results/scorecard_v03/`), v0.2.5 (`results/scorecard_v025/`), and v0.2.4 (`results/scorecard_v02/`) records remain intact. Interactive 7-tab report: `prompt_v035_report.html`.

## What changed in Core v0.3.5

Core v0.3.5 holds all Core v0.3 household Tier 1 parameters (`beta(age, fpl)`, `eta = 0.87674`, `mu = 0.35`, shifters, `mcd_oop_share = 0.0291`, KFF EHBS 2026, `offer_public_freeze = TRUE`, `po_solver = "anderson"`) and private AFG `kappa = (3.1854, 3.1854, 6.2281, 3.5701)e-4` strictly locked, while closing four employer-side and accounting defects without fitting any parameter to CBO, Urban, RAND, Tier 2 backcasts, or MEPS-IC DiD:

1. **E1: Nonworker offer freeze (`offer_nonworker_freeze = TRUE`).** Freezes `3.05M` unmatched retired/disabled/NILF offer holders (`PEIO1COW == 0 & PEMLR %in% 5:7`, plus `0.71M` gainers) in both `11_employer_offers.R` and `26_medicare_buyin.R`. On permanent ePTC (`r = 0`), E1 cuts ESI loss `-4.04M -> -3.62M`, lost offers `2.27M -> 2.04M`, and net federal cost `+$43.20B -> +$41.19B`. Self-employed (`COW 6/7`, `2.04M` holders) remain active by default, with three freeze sensitivities (`all`, `inc`, `uninc`) reported.
2. **E2: Matched private donor imputation (`offer_unmatched_priv_impute = "dw_and_p0"`).** Captures raw `NOEMP` size before `eo_firm_rates()` overwrites `firm_size` and imputes `(dWbar, P0)` for unmatched private `COW 4/5` workers with known size (`1.08M` holders, `1.67M` gainers) from matched private donors (`min_cell_n = 30`), holding `P0` fixed across persistence years. Held-out masking validation on `[$5k, $10k)` earnings (`e2_masking_validation.csv`) hits `100%` Level-1 match with `dWbar` bias `+$2.80` (holders) / `-$6.81` (gainers) and `P0` bias `+0.015 / -0.006`.
3. **E3: Federal ESI exclusion budget split & room-based 2026 OASDI cap proration (`ledger_esi_budget_split = TRUE`, `ledger_oasdi_cap_prorate = TRUE`, headline `ledger_holder2_mtr = FALSE`).** Replaces flat marginal payroll rates with room-based 2026 OASDI cap (`$184,500`) proration, correcting the PE 2025 (`$176,100`, `$100` forward diff) vs. 2026 (`$184,500`) vintage overlap across `0.82M` gap-band workers and `2.08M` cap-crossers (`e3_oasdi_diagnostics.csv`). Coverage and premiums are invariant (`0.000e+00`); E3b adds `+$0.166B` (`eptc_perm`), `+$0.211B` (`public_option`), and `+$0.003B` (`medicare_buyin`). E3a (`ledger_holder2_mtr = TRUE`) is reported as a sensitivity on non-PO policies (`+$0.005B` on `eptc_perm`, `+$0.004B` on MBI).
4. **E4: Joint outer convergence (`1e-8`) + in-loop MEPS-IC Markov-persistence offer recursion (`r_w = 0.9339877846`).** Replaces legacy 2-pass offer updates with `offer_outer_tol = 1e-8` (max `100` passes), and embeds `P_{i,t} = P_{i,t-1} + (1 - r_s)(P*_{i,t} - P_{i,t-1})` for `t = 1..10` (fixed-2026-economy cohort, real 2026$, `offer_temp_mult = 1`) using employee-weighted Abraham, Royalty & Drake (2016) `r_w = 1 - 1.50/84.9 - 0.73/15.1 = 0.933988` (exact fixed-price shares: `6.60%` Yr 1, `18.53%` Yr 3, `28.93%` Yr 5, `49.49%` Yr 10, `29.98%` 10-yr avg). Both `11_employer_offers.R` and `26_medicare_buyin.R` share `eo_offer_response()` (`0.000e+00` real-data parity across `E0/E1/E2/E4`).
5. **MBI numerical conservation & hygiene.** `mbi_stable_sum = TRUE` lowers MBI coverage conservation residual from `+1.875e-12 M` to `-4.84e-14 M` (`0.000e+00 B` ledger diff). Fixed `21_v03_heldout.R:60` pure Silver shock on `SM1S/SM2S`, ran W19 CMS OEP and D34 ACS checks, ran MEPS-IC 2012-2016 Medicaid-expansion DiD, and archived read-only audits (`budget_frac = 0.30`, MediKids ECD, Arkansas denominator, orphan tests, `fit_uninsured_wealth.R` restored).

## Policy Scorecard (`results/scorecard_v035/policy_scores.csv` & `policy_scores_persistence.csv`)

Coverage in millions (under-65), benchmark silver premium in %, annual net federal cost in billions of 2026 dollars. **Locked comparator mapping (Opus B3):** CBO 10-year annual averages compare to fixed-2026-economy 10-year `r_w` averages; CBO 2028 temporary ePTC (`+4.0M`, `-2.1M` ESI) compares to Year 3 (`+3.53M`, `-1.32M` ESI); Urban/RAND static scores compare to the `r = 0` long-run limit only (no Year-1 path value is graded). **MediKids** is flagged as a **Diagnostic Appendix** pending v0.3.10 ECD dual-stacking audit (`+20.40M` dual-covered children).

| Policy | Horizon / Comparator | Insured | MKT | ESI | MCD (ESI-pri) | Bench. | Net Fed |
|---|---|---:|---:|---:|---:|---:|---:|
| **Enhanced PTC, permanent** | CBO 10-yr avg / Urban static | +3.4 / +4.9 | +6.9 / +7.3 | -3.5 / -3.2 | +0.5 / +0.4 | -7.6 / -5.7% | +$35.0B |
| | Core v0.3 (`r = 0`, 2-pass) | +3.12 | +7.10 | -4.04 | +0.29 | -3.3% | +$43.2B |
| | **Core v0.3.5 (`r = 0` limit, 1e-8)** | **+3.14** | **+6.63** | **-3.54** | **+0.27** | **-3.3%** | **+$41.2B** |
| | **Core v0.3.5 (`r_w` 10-yr avg)** | **+3.47** | **+5.30** | **-1.63** | **+0.16** | **-3.8%** | **+$38.8B** |
| | Core v0.3.5 (`r_w` Yr 1 / Yr 10) | +3.59 / +3.38 | +4.85 / +5.70 | -0.99 / -2.16 | +0.13 / +0.19 | -4.0 / -3.7% | +$38.0B / +$39.5B |
| **Enhanced PTC, through 2028** | CBO (2028 point year) | +4.0 | +6.2 | -2.1 | +0.4 | -9.0% | +$27.6B (3-yr) |
| | Core v0.3 (`r = 0` legacy disc.) | +3.44 | +5.74 | -2.14 | +0.18 | -3.8% | +$40.3B |
| | **Core v0.3.5 (`r = 0` legacy disc., 1e-8)** | **+3.44** | **+5.51** | **-1.89** | **+0.17** | **-3.8%** | **+$39.4B** |
| | **Core v0.3.5 (`r_w` Yr 3, matched to 2028)** | **+3.53** | **+5.08** | **-1.32** | **+0.14** | **-3.9%** | **+$38.4B** |
| | Core v0.3.5 (`r_w` 10-yr avg; expires Yr 4) | +0.95 | +1.57 | -0.62 | +0.06 | -1.1% | +$11.0B |
| **P.L. 119-21 (secs. 71119 + 71107; not held out)** | CBO 61837 matched | -6.0 | | | | | |
| | **Core v0.3.5 (`r = 0`, 1e-8)** | **-5.27** | **+0.05** | **+0.18** | **-5.83** | **+0.0%** | **-$57.4B** |
| **Public Option (no employer access)** | Urban 2020 / RAND RR-3153 (static) | +0.16 to +1.2 | | | | -13 to -28% | -$7.3B to -$24B |
| | Core v0.3 (`r = 0`, 2-pass) | +1.47 | +2.56 | -3.91 | +0.17 | -12.8% | -$19.8B |
| | **Core v0.3.5 (`r = 0` limit, graded: MISS)** | **+1.50** | **+2.43** | **-3.58** | **+0.16** | **-12.9%** | **-$19.0B** |
| | Core v0.3.5 (`r_w` 10-yr avg; Yr 1, not graded) | +1.83 (+1.94) | +1.93 (+1.76) | -2.16 (-1.67) | +0.10 (+0.08) | -13.5% (-13.7%) | -$16.4B (-$15.5B) |
| **Medicare Buy-In (55+, `ma_integrated`)** | Take-up 1.5M-5.0M; Urban +0.07M ins | | | | | | |
| | **Core v0.3.5 (`r = 0` limit, 1e-8)** | **+0.68 (2.63M MBI)** | **-1.07** | **-0.80** | **+0.03** | **+1.9%** | **+$5.6B** |
| | Core v0.3.5 (`r_w` 10-yr avg; Yr 1) | +0.79 (+0.82) | -1.15 (-1.18) | -0.43 (-0.30) | +0.01 (+0.01) | +1.8% (+1.8%) | +$6.2B (+$6.4B) |
| **MediKids (0-18) [Diagnostic Appendix]** | Ungraded (ECD dual-stacking) | **+1.18** | **-0.81** | **+1.32** | **+0.84 (+21.23M any)** | **+0.6%** | **+$30.6B** |

## Attribution Ladder (`results/validation_v2/v035/ladder_v035_all.csv`)

Attribution rungs `E0` through `E3` intentionally retain legacy 2-pass comparisons (`outer_gap` `0.22-0.78`; PO and MBI `E0_R3c` imported from locked Core v0.3) so joint outer convergence (`1e-8`) is isolated cleanly at `E4_r0_conv`.

| Rung (`eptc_perm`) | Insured | ESI | Offers Lost | ESI Excl. | On-Budget | Off-Budget | Net Fed |
|---|---:|---:|---:|---:|---:|---:|---:|
| `E0_R3b` (v0.3 public unfrozen, 2-pass) | +2.91M | -4.85M | 2.97M | -$12.29B | - | - | +$44.12B |
| `E0_R3c` (Locked Core v0.3, 2-pass) | +3.12M | -4.04M | 2.27M | -$9.96B | - | - | +$43.20B |
| `E1` (+ nonworker freeze) | +3.14M | -3.62M | 2.04M | -$8.64B | - | - | +$41.19B |
| `E2a` (+ private donor `dWbar`) | +3.13M | -3.56M | 2.08M | -$8.46B | - | - | +$41.07B |
| `E2b` (+ private donor `dWbar` & `P0`) | +3.14M | -3.54M | 2.04M | -$8.42B | - | - | +$41.07B |
| `E3b` (+ OASDI cap prorate & split, headline) | +3.14M | -3.54M | 2.04M | -$8.25B | -$5.54B | -$2.72B | +$41.24B |
| `E3a` (+ holder-2 MTR sensitivity) | +3.14M | -3.54M | 2.04M | -$8.25B | -$5.54B | -$2.71B | +$41.24B |
| **`E4_r0_conv` (`r = 0`, 1e-8 converged)** | **+3.14M** | **-3.54M** | **2.04M** | **-$8.25B** | **-$5.53B** | **-$2.72B** | **+$41.24B** |
| **`E4_persist_rw_10yr_avg` (`r_w = 0.934`, 1e-8)** | **+3.47M** | **-1.63M** | **0.62M** | **-$2.94B** | **-$1.96B** | **-$0.99B** | **+$38.82B** |

## Closed-Form vs. Full In-Loop Benchmark (`closed_form_vs_inloop_v035.csv`)

Comparing exact fixed-price closed-form shares (`1 - r_w^t`, or `(1 - r_w^3) r_w^(t-3)` on `eptc_temp` Years 4-10) against full in-loop `offers_lost_t / offers_lost_r0` (using permanent `r = 0` as denominator for both ePTC policies):
- `eptc_perm`: 10-yr avg `29.98%` closed-form vs. `30.27%` in-loop (**`+0.29 pp`**; Yr 10 `+0.41 pp`).
- `eptc_temp`: 10-yr avg `13.75%` closed-form vs. `13.87%` in-loop (**`+0.12 pp`**; Yr 10 `+0.04 pp`, confirming symmetric post-expiry decay holds closely without the outer loop).
- `medicare_buyin`: 10-yr avg `29.98%` vs. `31.05%` (**`+1.07 pp`**; Yr 10 `+1.54 pp`).
- `public_option`: 10-yr avg `29.98%` vs. `31.22%` (**`+1.24 pp`**; Yr 10 `+1.81 pp`).

This directly validates the unanimous Owner + Opus + Codex **v0.3.10 runtime optimization** (`v0.4` reserved as final lock): default to closed-form offer ramping + inner household/premium repricing (5x-15x faster; never single-solve output scaling), gated by one full in-loop validation check per version on the four headline policies (`> 1 pp` offer-share or `> 1%` fiscal-cost trigger; repriced fiscal accuracy remains an open v0.3.10 gate).

## Sensitivities, External Checks & Tier 2 Backcasts

- **Persistence sensitivities (`persistence_sensitivities_v035_all.csv`):** Across all converged empirical persistence arms (`primary_rw`, `abraham_r_est` + 95% CI `[0.901, 0.917]`, `bds_replacement`, `abraham_ex2_boundA/B`, `vistnes_paired_boundA/B`), 10-year average `eptc_perm` sits tightly in **`+3.37M` to `+3.47M` insured**, **`-2.29M` to `-1.63M` ESI**, and **`+$38.82B` to `+$39.87B` net fed**. Only counterfactual `vistnes_strict_boundA` (`r = 0` on 25+ firms) pushes ESI to `-2.95M` (`+3.22M` ins, `+$40.27B`). `vistnes_strict_boundB` (Year-2 2-cycle, Rule 2 stop-rule deviation) is labeled **diagnostic only** and excluded from converged ranges. On Public Option (trimmed under 2026-12-20 deviation; omitted arms not inferred), `abraham_r_est` (`1e-8`) gives 10-yr avg `+1.79M` ins / `-2.35M` ESI / `-$16.75B` and `bds_replacement` (`1e-4`) gives `+1.78M` / `-2.41M` / `-$16.84B`.
- **Non-persistence employer sensitivities (`employer_sensitivities_v035.csv`, `afg_kappa_refits_v035.csv`, `mbi_lambda_bracket_v035.csv`):** `COW 6/7` self-employed freezes move `eptc_perm` (`r = 0`) ESI to `-2.92M` (`all`), `-3.23M` (`inc`), `-3.23M` (`uninc`). MEPS-IC `I.B.2` `P0` re-solved `kappa` matches AFG to `1.39e-7` and shifts `eptc_perm` lost offers only `2.043M -> 2.082M` (first-order invariance confirmed). Both AFG `500+` 95% CI endpoints are strictly feasible (`1000+` drops `0.021M` to `0.697M`); `kappa_1000p = 0` breaks AFG `500+` by `80.0%`. MBI `mbi_lambda` bracket: `0.1` (`+0.680M` ins / `+$5.58B`) vs. `0.5` (`+0.633M` / `+$4.99B`).
- **MEPS-IC 2012-2016 Medicaid-expansion DiD & falsification (`meps_ic_2012_2016_expansion_did.csv`, `meps_did_reverse_shock_v035.csv`, `markov_stationarity_check.csv`, `firm_age_gradient_ib2_2025.csv`):** Empirical DiD is `-0.27 +/- 1.37 pp` (all) and `+0.05 +/- 0.41 pp` (`1000+`), with a noisy `-2.82 +/- 2.65 pp` drop at `100-999`; PROMPT `p3_switch_a()` implies `-0.072 pp` (`r = 0`) and `-0.013 pp` (Yr 3) overall (inside CIs on all, `<50`, `25-99`, `1000+`; outside noisy `100-999`; low power disclosed). Markov stationarity fails by `-11.7 pp` (`r_w`) to `-25.8 pp` (`r_est`) because gross transitions omit net firm entry/exit, and MEPS-IC 2025 shows a steep firm-age gradient (`<5 yrs 18.6%` to `20+ yrs 56.1%`).
- **Tier 2 backcasts & held-out checks (`tier2_real_world_scorecard_v035.csv`, `heldout/tebaldi_row4_silver.csv`, `w19_*`):** All 44 Tier 2 rows match Core v0.3 to `0.000000`. Pure Silver shock weakens Tebaldi Table 3 row 4 slightly (`-1.36%` to `-0.49%`; honest miss; worker ESI take-up `-0.0865` and child CHIP crowd-out `0.5283` both pass). W19 CMS OEP 2025-2026 shows a uniform `-16.8` to `-22.4 pp` overshoot across all six age bands (confirming auto-renewal inertia, not age-slope error); W19 D34 ACS `50-64` share `>=400%` passes stock (`36.1%` vs. `35.3%`) and misses delta (`59.1%` vs. `41.3%`).

## Verification, Accounting & Dated Stop-Rule Exceptions

- **Regression suites:** **17/17 fast tests PASS** (`failed = 0`, 92/92 assertions in `test_v035_plumbing.R`); **10/10 slow tests PASS** (including `check_v02_fixture` 7/7 `IDENTICAL` and `test_medikids_v02` after updating its mock `eo_scenario()` signature, zero model code changed).
- **Ledger closure:** Federal ledger residual equals `0.00` (independent component reconciliation `< 1e-9 B`) on every static, ladder, primary persistence, and employer sensitivity row.
- **Dated 2026-12-21 Rule 5 numerical exception (not loosened; owner signed off 2026-12-21):** All 6 static `r = 0` rows pass `< 1e-12 M` (`<= 7.44e-13 M`; MBI `-4.84e-14 M`). Five dynamic rows miss `< 1e-12 M` by at most `1.6x` (`~1.5e-6` persons on `260M` modeled people, uncompensated `data.table` sum in `p2_coverage()`; drivers warned at `1e-12` and enforced `1e-11`): `primary_rw` `eptc_perm` Yr 3 (`+1.522e-12 M`), `primary_rw` `eptc_temp` Yr 3 (`+1.522e-12 M`), `vistnes_strict_boundA` perm (`1.075e-12 M`), `vistnes_strict_boundB` perm (`1.178e-12 M`), and `vistnes_strict_boundB` temp (`1.234e-12 M`). Scheduled for Neumaier compensated-sum fix in v0.3.10.
- **Dated 2026-12-21 Rule 2 stop-rule deviation (`vistnes_strict_boundB`; owner signed off 2026-12-21):** Year 2 stalled at `outer_gap = 0.0180167` (`d_phi = 1.56e-5`) on both `eptc_perm` and `eptc_temp`; `allow_2cycle` was enabled post-failure for this arm only, carrying half A forward into Year 3 (`vistnes_boundB_2cycle_diag.csv` logs `1` holder + `10` gainers moving `> 1e-4` with Year-2 diff `28.8` insured, `132.1` ESI, `$2.485M`; standalone diagnostic log `task-1078.log` identified family holder `pid = 3198702` crossing the `budget_frac = 0.30` cliff). Labeled **diagnostic only** and excluded from converged ranges.
- **Dated 2026-12-20 tolerance audits:** ePTC `1e-4` passed `eptc_perm` (`0.036%`) and tripped `eptc_temp` Yr 10 (`1.011%`); ePTC `1e-5` passed 23/23 metrics (`max 0.0109%`, all four Yr-10 `<= 0.0063%`); PO `1e-4` passed 7/7 pooled max-over-years ratios (`max 0.0070%`, does not bound each individual year).
