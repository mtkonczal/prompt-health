# Medicare Buy-In at 55, Credit-Peg Arm: decisions and expectations (PRE-REGISTRATION, D28; 2026-12-06)

Status: written and committed BEFORE any credit-peg equilibrium cell is solved. Code: `choice_model/R/26_medicare_buyin.R` (`mbi_ptc_peg`); runner: `choice_model/analysis/run_medicare_buyin_peg.R`; outputs: `results/medicare_buyin_2026-12/peg_comparison/`. Later changes go in dated addenda below the line at the end; this text is not rewritten.

## 1. Policy scored (Option 2C, 8-cell grid)

A Medicare buy-in for lawfully present people aged 55 to 64 (`mbi_min_age = 55`), CY2026 static, `s14` baseline on `asec2026_persons_v4.rds`, with COBRA/retiree repricing ON (`mbi_cobra_retiree = TRUE`, `mbi_retiree_share = 0.50`), `mbi_lambda = 0.1`, and `mbi_ptc_elig = TRUE`. Every cell holds all non-`mbi_*` core parameters at `s14` defaults and uses the same service shares, Medicare price ratios, designs, and ledger accounting as [mbi_55_prereg.md](./mbi_55_prereg.md).

The new switch `mbi_ptc_peg = "mbi_premium"` pegs the buy-in premium tax credit to the community-rated buy-in premium `P_mbi` rather than the age-rated ACA silver benchmark (`"aca_silver"`, Wave 4 default). For singles, the credit is `ptc_amount(elig_ptc, fpl_proj, magi_proj, P_mbi, bench_share, sched)`. For families in mixed nongroup variants (`m*`, `SM*`), the combined benchmark is ACA silver for marketplace-staying eligible members plus `P_mbi * nBe` for buy-in-eligible members; in non-nongroup variants (`UN`, `PUB`, `S*`, `SPO*`, `o*`), the benchmark is `P_mbi * nBe`.

Grid (`P01` to `P08`):

| Cell | Design | Pool | PTC Schedule | `mbi_ptc_peg` | Role |
|---|---|---|---|---|---|
| `P01` | `ffs_medigap` | `standalone_55_64` | `current_law_2026` | `mbi_premium` | Headline current-law pegged arm |
| `P02` | `ffs_medigap` | `pooled_65p` | `current_law_2026` | `mbi_premium` | Pooled `ffs_medigap`, current law |
| `P03` | `ma_integrated` | `standalone_55_64` | `current_law_2026` | `mbi_premium` | Standalone MA, current law |
| `P04` | `ma_integrated` | `pooled_65p` | `current_law_2026` | `mbi_premium` | Pooled MA, current law |
| `P05` | `ffs_bare` | `standalone_55_64` | `current_law_2026` | `mbi_premium` | Standalone bare FFS, current law |
| `P06` | `ffs_bare` | `pooled_65p` | `current_law_2026` | `mbi_premium` | Pooled bare FFS, current law |
| `P07` | `ffs_medigap` | `standalone_55_64` | `enhanced` | `mbi_premium` | Incremental on restored ePTCs, pegged to `P_mbi` |
| `P08` | `ffs_medigap` | `standalone_55_64` | `enhanced` | `aca_silver` | Incremental on restored ePTCs, pegged to ACA silver |

## 2. Fixed decisions

1. **Calibration and reference states.** `calibrate_baseline()` is always calibrated on `current_law_2026` (`s14`, `asec2026_persons_v4.rds`). For `P01` to `P06`, `mbi_setup()` and `mbi_reference()` run on `current_law_2026` with COBRA/retiree repricing ON (`retiree_share = 0.50`). For `P07` and `P08`, `mbi_setup()` receives `applicable_pct_schedules()$enhanced` and `mbi_reference()` solves the ePTC-only ACA equilibrium (with COBRA/retiree repricing ON) so `mbi_ledger()` measures the incremental effect of adding the Medicare buy-in on top of restored enhanced PTCs.
2. **Solver and void/unraveling/discontinuity rules.** Follows [mbi_55_prereg.md](./mbi_55_prereg.md) addendum 3 (`mbi_outer_solve()` safeguarded secant-bisection, `min_enr = 1000`, `tol_P = $1.00`, `maxit = 40`). Unraveled cells (`h(P) > 0` across viable enrollment) are reported as `UNRAVELED`; budget-cliff jumps (`hi - lo <= $1.00`) are reported as converged with `discontinuous = TRUE`.
3. **Diagnostic disclosure before commitment.** Before this pre-registration was committed, `choice_model/tests/test_medicare_buyin.R` ran one non-equilibrium plumbing evaluation of `mbi_ptc_peg = "mbi_premium"` at `P_pop` (`$11,282`) and verified probability sums, population conservation, positive net premiums (`P_pop - ptc_mbi_s > 0`) for current-law singles with positive MAGI, and bit-identity when `mbi_ptc_elig = FALSE`. Zero equilibrium cells, outer-loop iterations, take-up numbers, or ledger figures have been solved or seen.

## 3. Expectations (mechanism first)

1. **Zero-premium elimination (`P01`).** Under `mbi_premium`, the share of single buy-in enrollees paying `$0` net premium drops from roughly 65% (Wave 4 v1 diagnostic under `aca_silver`) to under 5% under current law (only `magi_proj == 0` edge cases pay `$0`, since `applicable_pct >= 2.10%` everywhere above zero income).
2. **Headline take-up and uninsurance (`P01` vs. Wave 4 Cell 01).** Removing the `$0`-premium windfall for 60-64 credit-eligible adults cuts take-up from `2.53M` (Wave 4 Cell 01) to `0.9M - 1.9M`, and shrinks `dUN` from `-1.76M` to `-0.4M to -1.1M`.
3. **Headline PTC and net federal flip (`P01`).** Because 60-64 uninsured non-claimants no longer draw `$24.9B`-scale silver-pegged credits for a free buy-in and ACA-to-buy-in switchers receive smaller credits (`P_mbi` instead of the age-rated 60-64 silver benchmark, which can exceed `$15k-$20k`), `dPTC` flips from `+$5.38B` to `-$4.5B to +$1.0B`, and `net_federal_B` flips from `+$3.16B` to `-$5.0B to +$1.0B`.
4. **Standalone adverse selection (`P01`).** Dropping healthier low- and moderate-income uninsured who previously entered at `$0` leaves an older/sicker residual pool, pushing `P_mbi / P_pop` above Wave 4's `1.02` into `1.04 - 1.18` (with risk of unraveling if adverse selection snowballs without the silver-peg subsidy).
5. **ACA pool effect (`P01`).** 55-64 exits from the ACA pool still lower `phi_silver` (`dphi_pct` between `-1.5%` and `-5.0%`), keeping secondary PTC savings on units without an eligible member negative (`-$1.0B to -$3.0B`), though smaller in magnitude than Wave 4's `-$2.70B` if fewer 60-64 ACA enrollees exit.
6. **MA and bare FFS (`P03`, `P05`).** Favorable selection persists (`P_mbi / P_pop < 0.90`) because cheaper premiums still draw lower-risk enrollees, take-up falls below Wave 4 Cells 05 (`2.04M`) and 09 (`3.25M`), and `dPTC` turns negative in both cells.
7. **Pooled vs. standalone (`P02` vs. `P01`).** Fixing the premium at `P_pop` gives `P02` higher take-up than `P01`, a positive federal selection transfer (`mbi_net_federal_B` between `+$0.5B` and `+$4.0B`), and smaller or more negative `dPTC` than Wave 4 Cell 03 (`+$5.30B`).
8. **Enhanced PTC baseline (`P07` vs. `P08`).** On top of restored enhanced PTCs, `P07` (`mbi_premium`) generates strongly negative `dPTC` (`-$4B to -$15B`) and negative `net_federal_B` because 400%+ FPL 60-64 ACA enrollees who switch to the buy-in save the federal government `Silver_benchmark - P_mbi` per person; `P08` (`aca_silver`) costs at least `$4B/yr` more in net federal outlays than `P07` because the silver peg preserves the windfall for 60-64 switchers and zero-premium uninsured.

What would surprise me: `P01` unraveling completely, `P01` `dPTC` staying above `+$2B`, `P07` failing to generate at least `$4B` of savings relative to `P08`, or `singles_zero_prem_pct` exceeding `10%` under current law. Each would be reported beside its mechanism check, not tuned away.

---
Addenda (dated, below this line only).
