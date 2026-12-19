# PROMPT Core v0.3 Cross-Model Scorecard: Results

Status as of 2026-12-19, branch `v0.3` (holding merge to `main` and tag `v0.3.0` for owner confirmation on `offer_public_freeze = TRUE`). The headline calibration is locked in `choice_model/config/v03_literature.R` (SHA-256 `8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8`). Planning and audit records: `docs/prereg_v03.md` (preregistration and pre-held-out addendum), `docs/research/v03_sources.md` (literature sources), `docs/v03_decisions.md` (V1 to V16), and `docs/v03_referee_log.md` (independent Claude Opus 5.5 and Codex Astra referee record). v0.2.5 and v0.2.4 records remain intact in `results/scorecard_v025/` and `results/scorecard_v02/`.

## What changed in Core v0.3

Core v0.3 addresses five structural issues diagnosed in v0.2.5 without fitting any behavioral parameter to CBO, Urban, RAND, or held-out backcasts:

1. **Employer-offer calibration defect fixed (`holders_drop`).** v0.2 calibrated Abraham-Feldman-Graven (2014) +10% ESI price shocks across *all* workers, including nonholders whose pass-through wage change is structurally zero (`18_esi_contrib.R:164-165`), diluting measured drops by >2x and inflating small-firm offer slopes (`kappa`) ~2.5x. Aligning the Tier 1 estimand to the policy-path holder mechanics (`holders_drop`, clipped `d`, `g = 0`) lowers `kappa` from `(7.94, 6.24, 4.83)e-4` to `(3.185, 6.228, 3.570)e-4` (exact AFG match to `2.2e-7` relative error). Cross-checks: `holders_plus_unmatched` is within 2%; `all_workers_fixed` shifts small-firm `kappa` +33% (material sensitivity, disclosed).
2. **Public-sector offer freeze (`offer_public_freeze = TRUE`, pending owner confirmation).** Prevents public-sector offer holders (16.80M matched + 0.29M unmatched `PEIO1COW 1:3`) from dropping coverage under private-sector AFG slopes. Rung 3b (`offer_public_freeze = FALSE`) is shown alongside Core v0.3 on the four major offer-responsive policies so the owner can rule on structural grounds rather than CBO proximity. Disclosed: (a) 5.55M unmatched holders with `PEIO1COW 0/6-8` still drop at private `kappa` and account for 22.2% (`0.502M`) of lost offers on permanent ePTC, including ~2.7M retired/NILF (`PEMLR 5/7`) losing `0.21M` offers at `mean d = 0.090` (4x matched private; recommend holding fixed in v0.3.5), while `1.9M` self-employed (`COW 6/7`) are defensible; (b) in the raw CPS ages 19-64 low-earnings offer screen outside the `firms` universe, `PEIO1COW` vs. `LJCW` diverges in both directions (`13` records / `0.038M` `LJCW` public / `PEIO1COW` nonpublic, and `97` records / `0.268M` reverse).
3. **Income heterogeneity `eta = 0.8767` (conditional diagonal-weight asymptotic SE `0.0585`) from Tebaldi Online Appendix S2/S3.** `beta(age, fpl) = beta(age) * (clamp(fpl_proj_base, 138, 400) / 214.2)^eta`, indexed to fixed baseline `fpl_proj_base` and clamped to Tebaldi's California expansion support `[138, 400]`% FPL. Identified jointly with the 7 age knots from 9 Tier 1 moments (7 Tebaldi age bins, CommCare, and the frozen age-demeaned WLS Tebaldi S2/S3 income slope `-0.05803`, SE `0.05834`). Conditional diagonal-weight log-knot SEs range from `0.055` to `0.099`; 9x8 Jacobian condition number `3.48`; max `|corr(eta, knot)| = 0.450`. Note: the 9-moment / 8-parameter fit has 1 df (`J = 0.0091`) and almost no over-identification power; it is not a validation test.
4. **Sourced constants and W12 thin-cell fix.** Saltzman (2019) `mu = 0.35` on MKT/OFF (non-inertia mean 0.349 across CA/WA Table 12; retired from held-out checks; parameter import across nest trees disclosed); MEPS-HC 2023-24 pooled full-year Medicaid-only `<65` `mcd_oop_share = 0.0291`; KFF EHBS 2026 ESI plan design `(D = 1733, c1 = 0.20, M = 4573)` with split 2026 growth (`1.050` total; `+16.1%` single / `+9.1%` family worker contributions); W12 cell cuts applied to `MKT` and `ESI` only (`shifter_age_cuts_groups = c("MKT", "ESI")`).
5. **Closed Medicare Buy-In ledger and PO Anderson acceleration.** `mbi_ledger()` now splits offer drops from voluntary exits at solved prices, wires BHP/1332 (`+$0.205B` on v0.2.5 fixed-offer MBI; `+$0.210B` on Core v0.3 with offers on), and fixes a state-FMAP omission caught by the referee cross-implementation test (`0.00e+00` diff vs. `ledger_compute()` across all 5 lines). Safeguarded Type-II Anderson acceleration eliminates all public-option inner CSR cap hits (`gap <= 1.32e-10`), agreeing with extended damped (`inner_maxit = 500`) to `<= 3.32e-9` across the four tested points (`phi_std = 0.80` and solved roots `0.91034 / 0.92232`; default bracket endpoints are `0.60 / 1.15`). Direct solver-only attribution (`po_solver_vs_cal_attrib.csv`) shows `v0.2.5 L + po_solver = "anderson"` moves PO insured by `-1.6e-6 M` (`+0.026103M -> +0.026101M`), so 100% of the `+0.03M -> +1.47M` PO shift comes from v0.3 calibration changes (`+1.27M` to R3b, `+0.17M` from freeze).

**Search-asymmetry disclosure.** Every v0.3 defect fix moved enhanced-credit scores closer to CBO, and the defects were diagnosed after v0.2.5's CBO miss was known. Preregistered defect criteria and expected directions mitigate but do not eliminate search asymmetry.

## Phase 3 attribution ladder (permanent ePTC, `results/validation_v2/v03_fit/ladder.csv`)

| Rung | Description | eta | Loss (9) | Insured | MKT | ESI | Offers lost | Net Fed |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| R0 | Locked v0.2.5 baseline | 0.000 | 225.31 | +2.07M | +7.93M | -6.29M | 4.31M | +$42.6B |
| R0b | v0.2.5 + `holders_drop` kappa only | 0.000 | 225.31 | +2.68M | +6.42M | -3.86M | 2.39M | +$39.9B |
| R1 | MEPS 0.0291 + KFF26 + W12 cells (legacy k) | 0.000 | 224.75 | +2.01M | +8.19M | -6.54M | 4.48M | +$43.9B |
| R2 | + Saltzman `mu = 0.35` (legacy k) | 0.000 | 224.75 | +2.02M | +8.34M | -6.69M | 4.58M | +$44.6B |
| R3a | + `eta = 0.8767` (`[138, 400]`, legacy k) | 0.877 | 0.0091 | +2.35M | +9.62M | -7.73M | 5.20M | +$48.7B |
| R3b | + `holders_drop` kappa (public unfrozen) | 0.877 | 0.0091 | +2.91M | +7.63M | -4.85M | 2.97M | +$44.1B |
| **R3c** | **+ `offer_public_freeze = TRUE` (Core v0.3)** | **0.877** | **0.0091** | **+3.12M** | **+7.10M** | **-4.04M** | **2.27M** | **+$43.2B** |

## Tier 2: real-world backcasts (`results/validation_v2/tier2_real_world_scorecard_v03.csv`)

These backcasts were seen under v0.2.0 to v0.2.5 and are labeled **post-revision**. Below, preregistration §7 (`docs/prereg_v03.md`) is quoted verbatim, grading direction and magnitude separately.

| Test | v0.2.5 | Core v0.3 | Reference / band | Preregistered §7 expectation (verbatim) & grade |
|---|---:|---:|---|---|
| 2025-26 individual market (KFF June to June) | -20.3% (pass) | **-21.2% (pass, post-revision)** | -18.0%; band -22% to -10% | `"Slightly more negative"`: direction & magnitude match; stays in band |
| 2025-26 Marketplace >400% FPL | -23.9% (fail) | **-28.5% (fail, post-revision)** | -34.7%; band -55% to -35% | `"Substantially more negative, toward -35% to -55%"`: direction matches, magnitude (`+4.6 pp`, SBM `-32.7%`) falls short; still fails band |
| 2018 silver loading, gross silver premium | +11.0% | **+11.2% (mechanical_in_range)** | +11.4% (+/-3 pp) | Mechanical reference (not a behavioral grade) |
| 2018 silver loading, Marketplace 250-400% FPL | +37.8% (fail) | **+47.6% (fail, post-revision)** | band +8% to +14% | `"Uncertain / likely still overshoots"`: still overshoots (and widened +9.8 pp); bronze share `-13.12 pp` (`direction_misses`) |
| 2023-24 unwinding: UN / MKT / ESI / OFF | 70.1 / 24.1 / 5.1 / 0.69% | **68.7 / 24.1 / 4.8 / 2.43%** | KFF 43.4 / 15.1 / 30.2% | `"Small shift in low-income destination mix"`; W12 restores OFF from 0.69% collapse |

## Policy scores (`results/scorecard_v03/policy_scores.csv`)

Coverage in millions (under-65), benchmark silver premium in %, one-year net federal cost in billions of 2026 dollars. Ledger residual is identically `0.00` on all six policies (independent CSV max `5.7e-14 B`). Coverage conservation is `<= 2.92e-13 M` on five policies and `+1.255e-12 M` on `medicare_buyin_L.rds` (logged as a minor floating-point exception to the `< 1e-12` cutoff; `1.25e-6` persons). Rung 3b (`offer_public_freeze = FALSE`, `results/scorecard_v03/policy_scores_r3b_unfrozen.csv`) is shown beside Core v0.3 (R3c) on the four major offer-responsive policies; `pl119_wr_rd` (`0.006M` offers lost) and `medikids` (`0.018M` offers lost) also run `offers = "perm"` with negligible offer shifts and were not rerun under R3b. **Note on Public Option:** Core v0.3 (`+1.47M`, R3b `+1.30M`) lands **above** the filed Urban/RAND insured range (`+0.16M` to `+1.2M`); solver-only attribution (`po_solver_vs_cal_attrib.csv`) confirms 100% of the `+0.03M -> +1.47M` move comes from v0.3 calibration changes, not Anderson acceleration (`-1.6e-6 M`).

| Policy | Source | Insured | MKT | ESI | MCD (ESI-pri) | MCD (Any-src) | Bench. | Net Fed |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Enhanced PTC, permanent | CBO / Urban | +3.4 / +4.9 | +6.9 / +7.3 | -3.5 / -3.2 | +0.5 / +0.4 | | -7.6 / -5.7% | +$35.0B (10-yr avg annual) |
| | v0.2.5 | +2.07 | +7.93 | -6.29 | +0.49 | +0.19 | -3.6% | +$42.6B |
| | v0.3 R3b (freeze off) | +2.91 | +7.63 | -4.85 | +0.33 | n/a | -3.0% | +$44.1B |
| | **Core v0.3 (R3c)** | **+3.12** | **+7.10** | **-4.04** | **+0.29** | **+0.10** | **-3.3%** | **+$43.2B** |
| | Core v0.3 (`offers = none`) | +3.62 | +4.73 | -0.81 | +0.12 | n/a | -4.1% | +$37.8B |
| Enhanced PTC, through 2028 | CBO (2028) | +4.0 | +6.2 | -2.1 | +0.4 | | -9.0% | +$27.6B (3-yr) |
| | v0.2.5 | +2.89 | +6.04 | -3.18 | +0.28 | +0.10 | -3.9% | +$39.9B |
| | v0.3 R3b (freeze off) | +3.38 | +5.90 | -2.38 | +0.20 | n/a | -3.7% | +$40.5B |
| | **Core v0.3 (R3c)** | **+3.44** | **+5.74** | **-2.14** | **+0.18** | **+0.06** | **-3.8%** | **+$40.3B** |
| P.L. 119-21 (secs. 71119 + 71107; not held out) | CBO 61837 matched | -6.0 | | | | | | |
| | v0.2.5 | -5.39 | +0.03 | +0.40 | -5.95 | -5.74 | -0.0% | -$57.7B |
| | **Core v0.3 (R3c)** | **-5.26** | **+0.05** | **+0.19** | **-5.83** | **-5.68** | **-0.0%** | **-$57.4B** |
| Public option (no employer access) | Urban 2020 / RAND RR-3153 | +0.16 to +1.2 | | | | | -13 to -28% | -$7.3B to -$24B |
| | v0.2.5 | +0.03 | +2.19 | -5.00 | +0.25 | +0.08 | -14.4% | -$27.0B |
| | v0.3 R3b (freeze off) | +1.30 | +2.72 | -4.37 | +0.20 | n/a | -12.6% | -$20.6B |
| | **Core v0.3 (R3c)** | **+1.47** | **+2.56** | **-3.91** | **+0.17** | **+0.00** | **-12.8%** | **-$19.8B** |
| | Core v0.3 (`offers = none`) | +1.98 | +1.71 | -1.53 | +0.08 | n/a | -13.8% | -$15.3B |
| Medicare buy-in, 55+ (`ma_integrated`, offers on) | Graded take-up 1.5M-5.0M; Urban +0.07M ins (50-64) | | | | | | | |
| | v0.2.5 | +0.43 (2.45M MBI) | -0.74 | -1.41 | +0.07 | | +2.0% | n/a |
| | v0.3 R3b (freeze off) | +0.62 (2.74M MBI) | -1.03 | -1.06 | +0.04 | | +2.0% | +$5.3B |
| | **Core v0.3 (R3c)** | **+0.67 (2.73M MBI)** | **-1.05** | **-0.95** | **+0.04** | | **+1.9%** | **+$5.4B** |
| | Core v0.3 (`offers = none`) | +0.94 (2.66M MBI) | -1.27 | -0.27 | +0.01 | | +1.9% | +$7.2B |
| MediKids, 0 to 18 (ungraded) | v0.2.5 | +1.10 | -0.94 | +1.18 | +1.16 | +16.93 | +1.0% | +$26.2B |
| | **Core v0.3 (R3c)** | **+1.18** | **-0.81** | **+1.32** | **+0.84** | **+21.23** | **+0.6%** | **+$30.6B** |

## Preregistered held-out checks (`results/validation_v2/v03_fit/heldout/`)

Saltzman (2019) is retired from held-out checks because `mu = 0.35` is sourced from it.

| Age bin | 26-31 | 32-37 | 38-43 | 44-49 | 50-55 | 56-61 | 62-64 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Tebaldi Table 3 row 4 (+1% Silver premium) | -2.36 | -2.48 | -2.11 | -2.27 | -1.89 | -1.73 | -1.49 |
| PROMPT v0.2.5 (`mu = 0.50`) | -1.38 | -1.53 | -1.58 | -1.12 | -1.06 | -0.79 | -0.61 |
| **PROMPT Core v0.3 (`mu = 0.35`)** | **-1.23** | **-1.38** | **-1.46** | **-0.98** | **-0.91** | **-0.65** | **-0.49** |

- **Honest miss on Tebaldi row 4 (measured decomposition in `tebaldi_row4_decomp_r0_r2_r3.csv`):** All seven bins weakened (`-1.46%` to `-0.49%` vs. v0.2.5 `-1.58%` to `-0.61%`, against Tebaldi `-2.48%` to `-1.49%`; young/old ratio `2.20` vs. Tebaldi `1.47`). Decomposing across rungs shows that changing `mu` from `0.50` to `0.35` (`R0 -> R2`, `eta = 0`) moved row 4 by only **`-0.02` to `+0.02 pp`** (virtually zero effect in a 3-tier aggregate metal nest), whereas adding `eta = 0.8767` (`R2 -> Core v0.3`) drove ~88-90% of the weakening (`+0.09` to `+0.14 pp` across all 7 bins). Note inherited v0.2.5 estimand detail: `21_v03_heldout.R:60` shocks the full `SM1S/SM2S` joint family cost (including worker ESI in mixed ESI/Silver columns).
- **Worker ESI take-up (offers fixed):** `-0.0865` (band `[-0.10, -0.03]`, **PASS**; was `-0.065` in v0.2.5).
- **Child Medicaid/CHIP crowd-out:** `0.528` (band `[0.25, 0.55]`, **PASS**; was `0.55` in v0.2.5).

## Historical tests (`results/scorecard_v03/historical_tests.csv`) and 2027 forecast

| Test | v0.2.5 | Core v0.3 | Comparator |
|---|---:|---:|---|
| Arkansas 2018 (30-49, baseline CPS) | 76.2% | **72.2%** | Sommers et al. ~25% (needs SIPP hours, v0.3.5) |
| Arkansas 2018 (CPS annual-work sensitivity) | 50.8% | **48.6%** | Diagnostic only (not SIPP) |
| National work requirements, insured (baseline) | -5.19M | **-5.04M** | CBO -5.3M; Urban -3.0M to -7.0M |
| 2023 Family Glitch fix: insured / MKT / ESI | +0.31 / +0.44 / -0.22 | **+0.23 / +0.38 / -0.17** | CBO 58313 +0.4 / +0.9 nongroup / -0.6 ESI (not fully held out) |

**2027 ungraded forecast (`results/validation_v2/prospective_2027_v03_ungraded.csv`):** Marketplace `14.71M`, Marketplace + OFF `17.74M`; adult Medicaid work-requirement losses: IA `-41.2%`, MT `-34.4%`, NE `-33.7%`. The Dec 11 frozen bets (`prospective_2027_forecasts_addendum1.csv`: `14.53M`, `17.73M`, `-40.2%`, `-35.1%`, `-34.1%`) remain locked and graded as made.

## Preregistered sensitivities (`results/validation_v2/v03_fit/sensitivities.csv`)

11 rows (9 converged household refits + 2 `fixed_hh`: `wtp_equal`, `public_unfrozen`; reported, never selected). Across `fpl_hi = 600`, `mu in {0.31, 0.405, 0.50}`, `budget_frac in {0.20, 0.50}`, `wtp_equal`, `log_cons_floor in {$500, $2,000}`, and the `eta` conditional diagonal-weight 95% CI `[0.762, 0.991]`, permanent ePTC insured gains stay between `+3.09M` and `+3.16M` (net cost `$42.9B` to `$44.4B`). Two headline sensitivities stand out:
- **`budget_frac = Inf`** (removing the 30% HISIM2 budget screen; largest behavioral sensitivity): permanent ePTC moves to `+2.77M` insured, `-3.93M` ESI, `-4.76%` silver, `$37.7B`, and age knots shift 5-11%.
- **`offer_public_freeze = FALSE` (Rung 3b):** permanent ePTC moves to `+2.91M` insured, `-4.85M` ESI, `2.97M` offers lost, `$44.1B` (`public_option` `+1.30M` insured, `medicare_buyin` `+0.62M` insured / `-1.03M` MKT / `-1.06M` ESI).
- **KFF ESI plan design unfitted AV check (`esi_plan_design_check.csv`):** primary unconditional `D = $1,733` (`c1 = 0.20`, `M = $4,573`) implies `0.814` combined ESI AV (`0.827` singles / `0.809` families); conditional `D = $1,955` implies `0.807` AV and moves `eptc_perm` by only `+0.001M` insured / `+$0.08B`.

## Internal verification (not empirical validation)

- **Fast test suite (`run_fast_tests.sh`):** 16/16 PASS (`6s`).
- **Slow test suite (`test_mbi_v02.R` + 10-test `run_slow_tests.sh`):** 11/11 PASS (`failed = 0`), including `check_v02_fixture` exact `MATCH` on all 6 v0.2.5 L sections (`config`, `prm`, `base`, `cases`, `proj_2027`, `tier1`).
- **Accounting conservation:** ledger residuals equal `0.00` on all 6 Core v0.3 policies (independent CSV max `5.7e-14 B`). Coverage conservation is `<= 2.92e-13 M` on five policies and `+1.255e-12 M` on `medicare_buyin_L.rds` (minor floating-point exception to the `< 1e-12` prereg threshold; `1.25e-6` persons).

## Remaining misses & v0.3.5 backlog

1. **Within-Marketplace Silver substitution (Tebaldi row 4)** and **2018 silver-loading metal switching (`+47.6%` vs. `+8-14%`)**: require multi-insurer / multi-plan metal differentiation rather than aggregate `mu`.
2. **>400% FPL expiration cliff (`-28.5%` vs. `-34.7%`):** improved +4.6 pp under `eta` clamped at 400% FPL; still 6.5 pp shy of band edge.
3. **Year-one auto-renewal inertia (`15_transition.R`)** and **SIPP monthly hours volatility (`17_switches.R`)**: explain Feb Marketplace overshooting (`-22.6%` vs. `-11.9%`) and Arkansas work-rule losses (`72.2%` vs. `~25%`).
4. **Benchmark silver premium feedback (`-3.3% / -3.8%` vs. `-7.6% / -9.0%`)**, **claims level (`R0 = 1.016` vs. CMS `0.842`)**, **unwinding ESI share (`4.8%` vs. `30.2%`)**, **MediKids dual-coverage stacking (`+20.4M`)**, and **5.55M unmatched `COW 0/6-8` offer holders (22.2% of lost offers)**.
