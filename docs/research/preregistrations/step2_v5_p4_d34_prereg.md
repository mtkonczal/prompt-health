# Step 2: Base File `v5`, `p4` Preset, D34 ePTC Scorecard, and Option 4A `2021` Diagnostic (PRE-REGISTRATION, D28; 2026-12-06)

Status: written and committed BEFORE arms `A3`-`A5`, `U1`-`U5`, and the 10-year projection smoke test are solved. Runner: `choice_model/analysis/run_step2_d34_diagnostic.R`; outputs: `results/step2_v5_p4_2026-12/`. Later changes go in dated addenda below the line at the end; this text is not rewritten.

## 1. What is run

All arms calibrate on `current_law_2026` and score restored enhanced PTCs (`applicable_pct_schedules()$enhanced`), CY2026 static unless noted.

| Arm | Base file | Preset / utility | Offers | Role |
|---|---|---|---|---|
| `A1_v4_s14` | `v4` | `s14` | perm + temp | Reference (already seen, see section 3) |
| `A2_v4_p4` | `v4` | `p4` | perm + temp | Employer preset alone (already seen) |
| `A3_v5notrim_p4` | `v5_notrim` | `p4` | perm + temp | `v5` structure without OEP trim |
| `A4_v5_p4` | `v5` | `p4` | perm + temp | Full Step 2 candidate |
| `A5_v5_s14` | `v5` | `s14` | perm + temp | Base file alone |
| `U1`/`U3` | `v4` / `v5` | `s14`, `2019` | none | Linear-utility controls |
| `U2`/`U4` | `v4` / `v5` | `s14`, `utility_form = "2021"` | none | Option 4A log utility |
| `U5` | `v5` | `2021` + `un_wealth` (`asec2026_hiu_wealth_v5.rds`) | none | Log utility with wealth-scaled uninsured penalty |
| Projection | `v5` | `p4`, drift path | perm | 2026-2036 fast-path smoke test |

Comparators (D34, `docs/NewPath.md` section 6): CBO 60437 permanent ePTC extension, about `3.4M` marketplace entrants below 400% FPL and `3.5M` above, PTC cost about `$34B-$38B/yr`; S.3385 for the temporary arm. These are diagnostic comparators: no parameter is refit to them (D28, D40).

## 2. Fixed decisions

1. **Base file `v5` as built.** `base_file/build_v5.R` (seed `20260506L`): `D39a` (`stage2_ss_area = FALSE`, modeled population on CBO civilian weights, `7.88M` SS-area residual recorded outside the model), `D39b` (`cbo_ihs_insured = TRUE`), household-coherent dual draw (`hiu`), `P5` OEP trim (`oep_100_150_target = 0.30`; `v5_notrim` omits it). **Deviation from D68:** 2025-to-2026 CPS income uprating is NOT in `v5`; it lives in the protected `base_file/R/06_taxes_eligibility.R` and would force the 35-minute PolicyEngine rerun. Results are read with that omission stated.
2. **`p4` preset** as in `choice_model/R/00_params.R`: `esi_passthrough`, `esi_passthrough_oasdi_cap`, `offer_mix = "firm_avg"`, `offer_two_way`, `ledger_esi_budget_split`; `s14` `beta`/`theta`/`kappa` unchanged (no refit).
3. **Calibration fix (D69).** `v5_notrim + p4` stopped with `Cells with zero target: OFF f_250_400`: `fm_member_cells()` sizes cells on raw member types, while targets use the mapped observed alternative. `fm_pool_zero_cells()` now merges a zero-target cell with its FPL-band siblings into the band-level cell (or into `"all"` if the band total is zero). It is a no-op when no cell is empty, so `v4` / `s14` stay bit-identical (checked by the identity gates). On `v5_notrim + p4` it collapses the OFF `f_250_400` band into one cell (`0.1438M` target persons).
4. **`2021` arms** reuse `s14` `beta`/`theta` as passed by `cm_params("s14", utility_form = "2021")` with no refit; offers are OFF because the employer module needs `V0`, which is only built under `2019`.

## 3. Disclosure of results already seen

Before this file was written, the runner completed `A1` and `A2` and then stopped at `A3`:

- `A1_v4_s14`: `dUN -3.44M`, `dESI -3.51M`, `dMKT +6.65M` (`39.8%` at 400%+, so about `2.65M`), `dPTC $50.25B`, net federal `$42.67B`.
- `A2_v4_p4`: `dUN -3.20M`, `dESI -3.51M`, `dMKT +6.39M` (`40.9%` at 400%+), `dPTC $48.60B`, net `$40.98B`.

The live run of `choice_model/tests/test_fam_cell_pool.R` also calibrated the `v5_notrim + p4` baseline (`R0 = 1.0437`, versus `1.0348` on `v4`). No scenario on `v5` has been solved.

## 4. Expectations (mechanism first)

1. **`v5` structure (`A3` vs. `A2`).** Dropping the `7.88M` SS-area residual shrinks the modeled population by about `2.8%`, and the IHS recode removes about `1.3M` from the baseline uninsured. Both scale the pool of potential entrants down roughly in proportion, so `dMKT` and `dPTC` fall by `2%-6%` (`dPTC` down `$1B-$3B`), and the 400%+ entrant share moves by less than 2 points. `dUN` shrinks slightly because the IHS-only people were previously counted as uninsured candidates.
2. **OEP trim (`A4` vs. `A3`).** The trim moves base marketplace weight out of 100-150% FPL (`base_mkt_lt150_pct` falls by roughly 10-15 points). ePTCs cut the 100-150% applicable percentage from `2.10%` to `0%`, so fewer infra-marginal low-income enrollees means less windfall `dPTC`: `dPTC` falls `$0.5B-$3B`. Entrant counts at 400%+ barely move (under `0.1M`), since the trim does not touch the above-400% pool, so the 400%+ share of `dMKT` rises by 0-2 points.
3. **Base file alone (`A5` vs. `A1`).** Same direction as items 1 and 2 combined: `dPTC` `$45B-$49B`, 400%+ share `38%-43%`.
4. **D34 is NOT closed by `v5 + p4` (`A4`).** Neither change touches the structural cause named in NewPath section 6: the affordability firewall bars most ESI-covered people above 400% FPL unless their employer drops coverage. `p4` on `v4` already showed the employer preset shaves only about `$1.7B`. Expect `A4` 400%+ entrants of `2.2M-2.8M` (short of CBO's `3.5M` by at least `0.7M`), below-400% entrants of `3.4M-4.0M` (still above CBO's `3.4M`), and `dPTC` of `$43B-$48B` (still above `$34B-$38B`). Credits per 400%+ entrant stay at least `1.5x` CBO's implied level.
5. **Option 4A log utility (`U2` vs. `U1`, `U4` vs. `U3`).** With utility in log consumption, a dollar of premium relief is worth `1/Y` utils, so households above 400% FPL respond less per credit dollar than under the linear form. Expect the 400%+ entrant count to fall (by `0.2M-0.8M`) and its share of `dMKT` to fall by 3-10 points, with below-400% entry less affected. I do NOT expect a material fall in credit per 400%+ entrant (less than 10% change either way): under both forms the above-400% people who enter are the ones with the largest credits relative to their income (older, high-premium rating areas), so selection on credit size is common to both. If so, Option 4A moves the entrant mix the wrong way for D34 (fewer 400%+ entrants, when the model already has too few) and does not fix the per-head overshoot.
6. **Wealth (`U5` vs. `U4`).** Scaling the uninsured penalty by wealth changes `dUN` and `dMKT` by less than `0.3M`; the 400%+ share moves by less than 2 points.
7. **Projection smoke test.** Every year 2027-2036 takes the exact fast path (`fast_ok`, empty `fast_note`) and `eo_scenario()` converges. `dUN` stays within 20% of its 2026 value across years; nominal `dPTC` grows with premium growth, ending at `1.5x-2.0x` its 2026 level by 2036.

What would surprise me: `A4` reaching `3.0M+` 400%+ entrants or `dPTC` at or below `$40B`; any `2021` arm failing to converge or showing a larger 400%+ share than its `2019` control; a fast-path failure in any projection year. Each would be reported beside its mechanism check, not tuned away.

---
Addenda (dated, below this line only).

**Addendum 1 (2026-12-06, after the run).** Expectation 2 rested on a wrong mechanism. The text says the OEP trim "does not touch the above-400% pool". In fact `cms_marketplace_targets()` scales the 100-150% bands down and renormalizes, so every other income band's marketplace target, 400%+ included, rises by about 1.30x. The windfall sign in expectation 2 was also wrong: ePTC dollar gains per enrollee rise with FPL up to about 300%, so moving enrollees up the income scale raises infra-marginal `dPTC`. Expectations are not rewritten; outcomes and the corrected mechanism are in `docs/research/results/step2_v5_p4_d34_results.md`, sections 3 and 6.
