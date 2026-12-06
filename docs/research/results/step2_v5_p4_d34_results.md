# Step 2 Results: Base File `v5`, `p4` Preset, D34 ePTC Scorecard, and Option 4A `2021` Diagnostic (2026-12-06)

Pre-registration: [step2_v5_p4_d34_prereg.md](../preregistrations/step2_v5_p4_d34_prereg.md) (commit `bc5189f`, before arms `A3`-`A5`, `U1`-`U5` and the projection were solved). Runner: `choice_model/analysis/run_step2_d34_diagnostic.R` (1,579 s, exit 0). Curated outputs: `results/step2_v5_p4_2026-12/` (`v5_build_summary.csv`, `step2_d34_scorecard.csv`, `step2_u2021_diagnostic.csv`, `step2_p4_proj_2026_2036.csv`).

**Bottom line.** `v5 + p4` does not close D34. It gets the above-400% entrant count close to CBO (`3.29M` vs. `3.5M`), but it does so by adding employer offer drops, and the same drops push below-400% entrants (`4.34M` vs. `3.4M`) and PTC cost (`$54.7B` vs. `$34B-$38B`) further from CBO than `v4`. The `2021` log-utility form lands total PTC cost inside CBO's range on `v5` (`$34.3B`, offers off), but only by cutting entry at every income level; credits per above-400% entrant go up, not down. Dollar tables stay unpublishable.

## 1. Calibration fix (D69)

`A3_v5notrim_p4` stopped with `Cells with zero target: OFF f_250_400`. `fm_member_cells()` sizes cells on raw member types, while calibration targets use each HIU's mapped observed alternative (`off_dominance` and related mapping). On `v5`, the `f_250_400` under-30 residual passed the raw-count test but every one of its HIUs was mapped away from OFF.

The handoff's proposed fix (send zero cells to `"all"`) does not work: the OFF `"all"` cell is itself empty on `v5`, so the zero moved rather than disappeared. The adopted rule, `fm_pool_zero_cells()` in `choice_model/R/09_family_calibrate.R`, merges a zero-target cell with its FPL-band siblings into the band-level cell, and sends a band to `"all"` only if the whole band has zero target. It returns `NULL` (no change) when no cell is empty, which is the `v4` / `s14` case, so the OFF path is untouched (identity gates in section 6). On `v5` it collapses the OFF `f_250_400` band (4,756 HIUs on `v5_notrim`, 4,819 on `v5`) into one cell with a `0.144M` person target. Test: `choice_model/tests/test_fam_cell_pool.R` (synthetic cases plus a live `v5_notrim + p4` calibration), registered in `run_gates.sh`.

## 2. `v5` validation (under-65, millions)

| Item | `v4` | `v5_notrim` | `v5` | CBO ref |
|---|---:|---:|---:|---:|
| Population | 283.40 | 275.53 | 275.53 | 282.99 |
| Employment-based | 162.27 | 161.91 | 161.91 | 162.22 |
| Medicaid/CHIP | 74.43 | 73.17 | 73.17 | 74.37 |
| Nongroup + BHP | 20.52 | 19.83 | 19.83 | 20.72 |
| Marketplace (subsidized) | 9.47 | 9.20 | 9.20 | |
| Uninsured | 27.62 | 26.30 | 26.30 | 28.63 |
| Modeled persons (choice model) | 249.0 | 238.1 | 238.1 | |
| Base MKT share below 150% FPL | 41.4% | 41.8% | 28.8% | |
| Base silver CSR load | 0.312 | 0.315 | 0.284 | |
| `R0` | 1.035 | 1.044 | 1.027 | |

The `7.88M` population drop is the `D39a` change: the model keeps CBO civilian weights and records the non-HISIM2 Social Security area residual outside the model. The uninsured fall (`-1.32M`) moves further from CBO's `28.63M`, partly from the IHS recode. The OEP trim does what it was built to do (below-150% base share `41.8% -> 28.8%`) and lowers the silver CSR load. **Not in `v5`:** 2025-to-2026 CPS income uprating, which D68 asked for. It lives in the protected `base_file/R/06_taxes_eligibility.R` and needs the 35-minute PolicyEngine rerun.

## 3. D34 ePTC scorecard (permanent arm, CBO 60437)

| Arm | dUN | dESI | dMKT | <400% | 400%+ | Offers lost | dPTC | dPTC 400%+ | PTC per 400%+ entrant | Net federal |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `A1_v4_s14` | -3.44 | -3.51 | 6.65 | 4.00 | 2.65 | 2.73 | $50.25B | $17.15B | $6,476 | $42.67B |
| `A2_v4_p4` | -3.20 | -3.51 | 6.39 | 3.78 | 2.62 | 2.68 | $48.60B | $16.92B | $6,467 | $40.98B |
| `A3_v5notrim_p4` | -2.90 | -3.65 | 6.20 | 3.63 | 2.57 | 2.73 | $46.50B | $16.30B | $6,347 | $38.53B |
| `A4_v5_p4` | -3.08 | -5.01 | 7.64 | 4.34 | 3.29 | 4.00 | $54.69B | $18.99B | $5,766 | $43.64B |
| `A5_v5_s14` | -3.54 | -4.79 | 7.91 | 4.60 | 3.30 | 3.77 | $56.51B | $19.13B | $5,789 | $45.99B |
| CBO 60437 | | | | ~3.4 | ~3.5 | | $34B-$38B | | | |

Coverage in millions, ESI-priority convention. Temporary (S.3385) arm: `A4` `dUN -4.09M`, `dMKT +6.66M`, offers lost `1.59M` (full rows in the CSV).

**Above-400% entrant mix: mostly closed on count, for the wrong reason.** `A4` has `3.29M` above-400% entrants against CBO's `3.5M`, up from `2.62M` on `v4 + p4`. Almost all of the gain comes from the OEP trim (`A3 -> A4`: `+0.73M`), not from `p4` (`A1 -> A2`: `-0.03M`) or the `v5` structure (`A2 -> A3`: `-0.05M`).

**PTC cost overshoot: worse.** `dPTC` rises from `$48.6B` (`v4 + p4`) to `$54.7B`, now `$17B-$21B` above CBO. Below-400% entrants rise to `4.34M` (CBO `3.4M`). Credit per above-400% entrant falls 11% (`$6,467 -> $5,766`). That is the right direction, but NewPath section 6 puts the overshoot at 1.7x-2.1x, so an 11% cut does not close it. The runner does not compute CBO's implied per-head figure, so I do not state a ratio here.

**Why the trim moves so much (mechanism partly verified, size of each channel not yet decomposed).** Between `A3` and `A4` the only input change is the OEP trim. Offers lost rise from `2.73M` to `4.00M` and `dESI` from `-3.65M` to `-5.01M`. A second Opus agent reviewed this independently (section 7). Verified in code:

- The trim changes no person weights and no ESI coverage (ESI is `161.91M` in both files). It changes the CMS income targets in `cms_marketplace_targets()` (`base_file/R/11_marketplace_adjust.R:117-127`): it scales the 100-150% bands down by `alpha = 0.4965` and then renormalizes shares. So every other band, including 400-500% and 500%+, rises by about `(1 - 0.30) / (1 - 0.463) = 1.30x`. The trim mechanically raises the above-400% marketplace target. My pre-registration said the trim "does not touch the above-400% pool"; that was a mechanism error.
- Those targets drive the quantile map that assigns each marketplace enrollee's projected income (`fpl_proj_mkt`). With `cells_on_proj_income = TRUE` (`00_params.R:226`), projected income sets the calibration cell (`03_singles_data.R:172`, `07_family_data.R:122`). Enrollees therefore move out of the 100-150% cells into the 150-400% and 400%+ cells. ESI holders sit in those cells by annual income.
- Calibration raises the marketplace shifters in those cells to rationalize marketplace choice at lower (or, at 400%+ under current law, zero) credits. The shifters enter the worker's no-offer utility in the employer module, so under ePTCs the coworker-pool welfare gain from dropping is larger and more offers drop.

Two more channels push the same way. (1) Stayer windfall: under the coded schedules the dollar gain from ePTCs per enrollee rises with FPL up to roughly 300%, so moving enrollees up the income scale raises infra-marginal `dPTC`. My pre-registered sign ("less windfall") was wrong on its own logic. (2) Mixed households: an HIU's projected income comes from any marketplace member, so ESI holders who live with a marketplace enrollee get a different no-offer credit. The lower CSR load (`0.315 -> 0.284`) points the other way (lower benchmark, less 400%+ eligibility) and is probably second order. None of these channels has been sized yet.

**The move toward CBO's 3.5M is not validation.** It comes from a reallocation choice: the trimmed 100-150% mass is spread proportionally over all other bands, 400%+ included. The improper-broker-enrollment rationale for the trim argues for removing those enrollees or moving them to roughly 150-250% FPL, not to 400%+. Since the 400%+ entrant count is the D34 metric itself, `A4`'s count gain should be read as an artifact of the trim's reallocation rule until the decomposition below says otherwise.

**Decomposition still to run (cheapest first):** compare calibrated marketplace shifters and holder welfare gains by cell between `A3` and `A4` from existing objects; rerun both arms with `offer_kappa = 0`; rerun with `cells_on_proj_income = FALSE`; build a hybrid `v5` with `v5_notrim`'s `fpl_proj_mkt` swapped in by `pid`; and test a trim variant that reallocates the trimmed mass to 150-250% only (a new default-OFF option, pre-registered first).

## 4. Option 4A `2021` log-utility diagnostic (offers off)

| Arm | `R0` | dUN | dMKT | <400% | 400%+ | 400%+ share | dPTC | PTC per 400%+ entrant |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `U1_v4_2019` | 1.035 | -4.47 | 5.58 | 3.40 | 2.18 | 39.1% | $40.72B | $6,294 |
| `U2_v4_2021` | 1.077 | -3.09 | 3.99 | 2.65 | 1.35 | 33.7% | $31.92B | $7,295 |
| `U3_v5_2019` | 1.027 | -4.75 | 6.03 | 3.62 | 2.41 | 40.0% | $42.04B | $5,691 |
| `U4_v5_2021` | 1.058 | -3.30 | 4.27 | 2.84 | 1.43 | 33.5% | $34.31B | $7,292 |
| `U5_v5_2021w` | 1.070 | -3.29 | 4.26 | 2.82 | 1.44 | 33.7% | $33.53B | $7,179 |

All five arms converged. The `2021` arms run at the `2021` preset values `beta = 27`, `theta = 0.10` (no refit), with a different `R0`, so they are a different calibration, not a one-switch comparison.

Diminishing marginal utility of income does **not** shrink the above-400% credit-per-head overshoot. It raises it: `+16%` on `v4`, `+28%` on `v5`. Log utility cuts above-400% entry by `0.84M-0.98M`, and the people who still enter are those with the largest credits relative to income. The `$34.3B` on `v5` sits inside CBO's `$34B-$38B` range, but with `4.27M` total entrants against CBO's roughly `6.9M`, so the dollar match is a compensating error. The wealth-scaled uninsured penalty (`U5`) changes almost nothing.

## 5. 10-year `p4` projection smoke test on `v5` (2026-2036, drift path)

Every year from 2027 to 2036 took the exact fast path and `eo_scenario()` converged. `dUN` runs `-3.08M` (2026) to `-3.38M` (2031) and `-3.31M` (2036). `dMKT` stays at `7.6M-7.8M`; offers lost drift up from `4.00M` to `4.22M`. `dPTC` in 2026 income terms goes from `$54.7B` to `$52.7B` as the benchmark-premium response deepens (`dphi -4.6% -> -7.9%`). Nominal `dPTC` rises from `$54.7B` to `$75.9B` (`1.39x`), tracking the premium index (`I = 1.44` in 2036).

## 6. Pre-registered expectations: hits and misses

| # | Expectation | Result | Verdict |
|---|---|---|---|
| 1 | `A3` vs. `A2`: dMKT and dPTC down 2%-6% (`$1B-$3B`); 400%+ share moves < 2 pts; dUN shrinks | dMKT `-3.0%`, dPTC `-$2.10B`, share `+0.5` pts, dUN `-3.20 -> -2.90M` | Hit |
| 2 | `A4` vs. `A3`: below-150% base share down 10-15 pts; dPTC down `$0.5B-$3B`; 400%+ entrants move < `0.1M` | Base share `-13.0` pts; dPTC **`+$8.19B`**; 400%+ entrants **`+0.73M`** | Hit on the input, miss on both outcomes. The stated mechanism was wrong: the trim raises the 400%+ target ~1.30x, and the windfall sign was wrong (section 3) |
| 3 | `A5`: dPTC `$45B-$49B`, 400%+ share 38%-43% | `$56.51B`, `41.8%` | Miss on dPTC |
| 4 | D34 not closed by `A4`: 400%+ entrants `2.2M-2.8M`, <400% `3.4M-4.0M`, dPTC `$43B-$48B` | Not closed; `3.29M`, `4.34M`, `$54.69B` | Conclusion held; all three ranges missed. The pre-stated surprise (400%+ at `3.0M+`) occurred |
| 5 | `2021`: 400%+ entrants down `0.2M-0.8M`, share down 3-10 pts, credit per head moves < 10% | `-0.84M` / `-0.98M`; `-5.4` / `-6.5` pts; per head **`+16%` / `+28%`** | Share hit; count just outside; per head missed, in the direction that makes the overshoot worse |
| 6 | Wealth (`U5` vs. `U4`): < `0.3M`, < 2 pts | `+0.01M`, `+0.2` pts | Hit |
| 7 | Projection: fast path every year; dUN within 20%; nominal dPTC `1.5x-2.0x` by 2036 | Fast path all years; dUN within 10%; nominal **`1.39x`** | Miss on growth: real dPTC drifts down, so nominal tracks the premium index |

Nothing was refit. The trim result (row 2) is the main surprise. I expected the trim to touch only low-income infra-marginal credits. Instead it raises the above-400% marketplace target and changes employer behavior through calibration.

## 7. Independent review (second Opus agent)

At the owner's request a second Opus 5.5 agent reviewed the two surprises read-only (no R runs, no edits). Where we agree and disagree:

- **OEP-trim surprise.** It agreed with the direction and the shifter-to-welfare-gain-to-offer-drop chain, and verified it in `eo_s_eval` and the drop formula. It disagreed with my first draft in three places, and I adopted all three: weights do not move, projected income and so the calibration cell does; the trim directly inflates the 400%+ targets; and the stayer windfall pushes `dPTC` up. It also flagged that `A4`'s 400%+ count trips the pre-registered surprise threshold and is an artifact of the reallocation rule. Channel sizes remain unverified by both of us.
- **Identity gate hashes.** It diagnosed a locale artifact, not a numeric change, and predicted the UTF-8 rerun would match; it did (section 8). We agree.

## 8. Gates and status

Full `run_gates.sh` (fixture mode, with `test_fam_cell_pool` added): all 24 test steps exit 0 and `projid` reports `PROJECTION IDENTICAL`. `ident_legacy` and `ident_new` first reported `DIFFERENT`, with `|dR| = 0` exactly in all eight cases but every probability-matrix hash different. The second agent traced this to the locale. The fixtures were written under a UTF-8 locale, and `serialize()` format 3 records the native encoding in its header; the gate shell ran in the C locale. Rerun with `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`, both report `IDENTICAL` (all hashes match). The OFF path is bit-identical to the D66 reference. The gate script is not locale-proof. Exporting a UTF-8 locale in `run_gates.sh`, or hashing values rather than serialized objects, is an owner call (fixtures are protected) and is not done here.

`v5`, `v5_notrim` and the `p4` preset stay non-default; `cm_base_file()` still defaults to `asec2026_persons_v4.rds`.

## 9. What this means for Steps 3 and 4

- Do not move MediKids Phase C (Step 3) or the Buy-In 10-year path (Step 4) onto `v5` as the headline base until the trim-to-offer-drop channel in section 3 is decomposed by FPL band and firm-size cell. Running them on both `v4` and `v5` and reporting both is safer.
- Option 4A changes the coverage response a lot (`dUN -4.75M -> -3.30M` on `v5`). For MediKids, where crowd-out at high incomes drives cost, the `2021` sensitivity in Step 3 matters. It still needs the scenario-state guard in `16_scenario.R` lifted (row-wise `2021` moments).
- D34 stays open. The next lever is the one NewPath section 6 named and this step did not touch: the flat worker contribution firewall above 400% FPL.
