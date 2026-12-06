# Medicare Buy-In at 55, Credit-Peg Arm: results (Step 1, 2026-12-06)

Pre-registration: [mbi_55_peg_prereg.md](../preregistrations/mbi_55_peg_prereg.md) (commit `6bdfc0e`). Code: [26_medicare_buyin.R](../../../choice_model/R/26_medicare_buyin.R) (`mbi_ptc_peg`). Runner: [run_medicare_buyin_peg.R](../../../choice_model/analysis/run_medicare_buyin_peg.R) (251 s, exit 0, all 8 cells converged `ok`). Curated outputs: `results/medicare_buyin_2026-12/peg_comparison/`. CY2026 static, households only (no employer-offer response), `s14` baseline on `asec2026_persons_v4.rds`, COBRA/retiree repricing ON (`0.50`), `mbi_lambda = 0.1`. Millions of persons; $B per year; deficit-increasing positive. Diagnostic numbers only, not a publishable score (`D34`).

## 1. Headline comparison: ACA-silver peg vs. buy-in-premium peg (current law, `ffs_medigap` standalone)

| Item | Wave 4 Cell 01 (`aca_silver`) | Step 1 `P01` (`mbi_premium`) | Difference (`P01` - Cell 01) |
|---|---:|---:|---:|
| Status | `ok` (4 steps) | `ok` (7 steps, budget cliff) | |
| Loaded eligible average (`P_pop`) | $11,282 | $11,282 | $0 |
| Equilibrium buy-in premium (`P_mbi`) | $11,513 (`1.020 * P_pop`) | $13,240 (`1.174 * P_pop`) | +$1,727 (+15.0%) |
| Buy-in enrollees (total, 55-64) | 2.53M | 0.74M | -1.80M |
| Singles buy-in enrollees paying $0 | (not recorded in v2) | 0.00M of 0.23M (0.0%) | eliminated |
| ACA silver factor change (`dphi_pct`) | -4.08% | -2.18% | +1.90 pp |
| `dUN` / `dESI` / `dMKT` / `dOFF` (M) | -1.76 / -0.54 / -0.74 / +0.52 | -0.61 / -0.20 / -0.16 / +0.24 | +1.16 / +0.34 / +0.58 / -0.28 |
| `dPTC` total ($B) | +$5.38B | -$0.01B | -$5.38B |
| PTC applied to buy-in premiums ($B) | $24.88B | $6.80B | -$18.07B |
| PTC change, units with eligible member ($B) | +$8.08B | +$1.56B | -$6.52B |
| PTC change, units without eligible member ($B) | -$2.70B | -$1.57B | +$1.13B |
| Federal Medicaid change ($B) | -$0.28B | -$0.15B | +$0.13B |
| ESI exclusion revenue gain ($B) | +$1.94B | +$0.73B | -$1.21B |
| Buy-in net federal ($B) | $0.00B | $0.00B | $0.00B |
| **Net federal ($B)** | **+$3.16B** | **-$0.89B** | **-$4.05B** |
| On-budget net federal ($B) | +$3.83B | -$0.64B | -$4.47B |

## 2. Full 8-cell grid alongside Wave 4 counterparts

Current-law cells (`P01` to `P06`) compare directly against Wave 4 Cells `01`, `03`, `05`, `07`, `09`, `11` (`aca_silver`). Enhanced-PTC cells (`P07`, `P08`) score the buy-in incrementally on top of an ePTC-only reference (`phi_silver = 0.942`, `MKT = 20.23M`, `UN = 23.60M`, total PTC `$141.63B`).

| Cell | Design | Pool | Sched | Peg | P ($) | P / P_pop | Enr (M) | dUN (M) | dphi % | dPTC ($B) | Buy-in net ($B) | Net fed ($B) |
|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `01` (W4) | `ffs_medigap` | standalone | `curr_law` | `aca_silver` | 11,513 | 1.020 | 2.53 | -1.76 | -4.08 | +5.38 | 0.00 | +3.16 |
| `P01` | `ffs_medigap` | standalone | `curr_law` | `mbi_premium` | 13,240 | 1.174 | 0.74 | -0.61 | -2.18 | -0.01 | 0.00 | -0.89 |
| `03` (W4) | `ffs_medigap` | pooled | `curr_law` | `aca_silver` | 11,282 | 1.000 | 2.63 | -1.84 | -4.19 | +5.30 | +0.52 | +3.53 |
| `P02` | `ffs_medigap` | pooled | `curr_law` | `mbi_premium` | 11,282 | 1.000 | 0.94 | -0.77 | -2.51 | -1.60 | +1.72 | -0.97 |
| `05` (W4) | `ma_integrated` | standalone | `curr_law` | `aca_silver` | 8,159 | 0.782 | 2.04 | -1.32 | +0.14 | +4.44 | 0.00 | +3.73 |
| `P03` | `ma_integrated` | standalone | `curr_law` | `mbi_premium` | 8,599 | 0.824 | 0.74 | -0.54 | -0.47 | -0.47 | 0.00 | -0.96 |
| `07` (W4) | `ma_integrated` | pooled | `curr_law` | `aca_silver` | 10,437 | 1.000 | 1.46 | -0.92 | +0.44 | +6.30 | -3.30 | +2.84 |
| `P04` | `ma_integrated` | pooled | `curr_law` | `mbi_premium` | 10,437 | 1.000 | 0.45 | -0.33 | -0.34 | +0.09 | -0.74 | -0.86 |
| `09` (W4) | `ffs_bare` | standalone | `curr_law` | `aca_silver` | 5,520 | 0.582 | 3.25 | -1.78 | +2.72 | +5.01 | 0.00 | +1.88 |
| `P05` | `ffs_bare` | standalone | `curr_law` | `mbi_premium` | 5,670 | 0.598 | 2.16 | -1.20 | +0.24 | +0.06 | 0.00 | -3.13 |
| `11` (W4) | `ffs_bare` | pooled | `curr_law` | `aca_silver` | 9,477 | 1.000 | 1.23 | -0.68 | +3.39 | +8.91 | -5.32 | +4.35 |
| `P06` | `ffs_bare` | pooled | `curr_law` | `mbi_premium` | 9,477 | 1.000 | 0.42 | -0.28 | +0.76 | +1.36 | -0.19 | -0.19 |
| `P07` | `ffs_medigap` | standalone | `enhanced` | `mbi_premium` | 11,354 | 1.006 | 1.55 | -0.80 | -2.09 | -1.00 | 0.00 | -2.17 |
| `P08` | `ffs_medigap` | standalone | `enhanced` | `aca_silver` | 10,939 | 0.970 | 2.82 | -1.30 | -3.39 | +0.91 | 0.00 | -0.99 |

Note on `P01` convergence: `mbi_outer_solve()` hit a budget-cliff discontinuity between `$13,239.32` (`h = +$5.05`) and `$13,239.78` (`h = -$2.45`), terminating cleanly with `discontinuous = TRUE` and receipts `$9.690B` vs. outlays `$9.688B`.

## 3. Graded against the pre-registration

| # | Expectation | Result | Grade |
|---|---|---|---|
| 1 | `P01` singles `$0`-premium share `< 5%` | `0.00%` (`0.00M` of `0.23M`; vs. `61.5%` in `P08` and `7.4%` in `P07`) | **Pass** |
| 2 | `P01` take-up `0.9M - 1.9M`; `dUN` `-0.4M to -1.1M` | `0.74M` (`< 0.9M`); `dUN = -0.61M` | **Miss** (take-up) / **Pass** (`dUN`) |
| 3 | `P01` `dPTC` `-$4.5B to +$1.0B`; `net_federal_B` `-$5.0B to +$1.0B` | `dPTC = -$0.01B`; `net_federal_B = -$0.89B` | **Pass** |
| 4 | `P01` `P_mbi / P_pop` in `1.04 - 1.18`, no unraveling | `1.174` (`$13,240`), converged cleanly | **Pass** |
| 5 | `P01` `dphi_pct` `-1.5% to -5.0%`; secondary PTC `-$1.0B to -$3.0B` | `dphi_pct = -2.18%`; secondary PTC `-$1.57B` | **Pass** |
| 6 | `P03`, `P05`: `P / P_pop < 0.90`, take-up below W4, `dPTC < 0` | `P/P_pop` `0.824` and `0.598`; enr `0.74M` and `2.16M`; `dPTC` `-$0.47B` (`P03`), `+$0.06B` (`P05`) | **Partial** (`P05` `dPTC` slightly positive) |
| 7 | `P02` vs `P01`: higher take-up, buy-in net `+$0.5B to +$4.0B`, lower `dPTC` than W4 Cell 03 | `0.94M > 0.74M`; buy-in net `+$1.72B`; `dPTC = -$1.60B < +$5.30B` | **Pass** |
| 8 | Enhanced PTC (`P07` vs `P08`): `P07` `dPTC` `-$4B to -$15B` and net `< 0`; `P08` at least `+$4B` costlier | `P07` `dPTC = -$1.00B`, net `-$2.17B`; `P08` net `-$0.99B` (`+$1.18B` gap, `< $4B`) | **Miss** on magnitude / **Pass** on sign |

## 4. Mechanisms behind the findings and misses

1. **The credit peg is the single largest statutory lever in the current-law buy-in.** Switching from `aca_silver` to `mbi_premium` eliminates the `$0`-premium windfall for 60-64 adults (`0.0%` vs. Wave 4's high `$0`-premium share), slashes take-up by 71% (`2.53M` to `0.74M`), cuts credits applied to the buy-in from `$24.88B` to `$6.80B`, and swings net federal cost by **-$4.05B/yr** (`+$3.16B` to `-$0.89B`). Across all six current-law cells (`P01` to `P06`), `mbi_premium` flips every single cell from net federal cost (`+$1.88B` to `+$4.35B` in Wave 4) to small net federal savings (`-$0.19B` to `-$3.13B`).
2. **Why `P01` take-up undershot `0.9M` without unraveling.** Removing subsidized `$0`-premium low/moderate-income entrants raises standalone adverse selection sharply (`P_mbi / P_pop` jumps from `1.020` to `1.174`, right near the top of the expected `1.04 - 1.18` band), pushing the premium to `$13,240` and shrinking enrollment to `0.74M`.
3. **Why `P07` vs. `P08` differed by `+$1.18B` instead of `>= $4B` under enhanced PTCs.** Under `enhanced`, a 400%+ FPL 60-64 enrollee pays a capped share (`8.5%`) of MAGI for the benchmark plan. Under `mbi_premium` (`P07`), pegging the credit to `P_mbi` (`$11,354`) rather than the higher Silver benchmark preserves the exact same `8.5% * MAGI` out-of-pocket premium, so ACA enrollees only switch for the buy-in's higher actuarial value (cutting `dMKT` 55-64 from `-1.73M` in `P08` to `-0.92M` in `P07`). Under `aca_silver` (`P08`), the silver-pegged credit creates a large premium discount below `8.5% * MAGI`, drawing `2.82M` enrollees, which pushes `phi_silver` down `-3.39%` (vs. `-2.09%`), saves `-$3.06B` (vs. `-$1.84B`) on non-eligible ACA units, and raises ESI tax offsets to `+$1.67B` (vs. `+$1.02B`). Those indirect ACA pool and tax offsets absorb most of the direct silver-peg subsidy cost.
4. **Same Wave 4 caveats apply.** Households only (no employer offer response), static CY2026, no induced utilization from richer wraparound coverage, and `mbi_delta = 0` assumed.
