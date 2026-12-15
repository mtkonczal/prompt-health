# Opus 5.5 audit: v0.1/CBO-era holdovers in the live v0.2 path (2026-12-14)

Read-only audit; no R run. Verbatim report.

## Inventory of v0.1/CBO-era holdovers in the live v0.2 path (read-only audit; no R run)

Git history only goes back to the squash commit dd833d7 (2026-12-06), so `git log -S` dates every old default to that commit. Origins below therefore come from code comments, `references/`, the rebaseline memo and the prereg docs. 55 cited provenance files are missing from the repo, including `analysis/*.R`, `docs/research/decisions/*`, `docs/research/designs/*` and `choice_model/output/p*_design.md`.

"Out?" means: does acting on the item change model outputs under L?

### A. Behavioral values from CBO fits or CBO assumptions

| # | file:line | Value | Origin / evidence | Out? | Action |
|---|---|---|---|---|---|
| A1 | `00_params.R:323-324`; `R/15_transition.R:53-55, 64-67` | `trans_lambda_cov = trans_lambda_prem = 0.70`; `v2026` "calibrate to CBO's 2026 insured effect" | The R/15 header says both λ were "fitted to S.3385's path (2027-2029) in analysis/t4_transition.R". That script is missing. `00_params.R` does not say this. `docs/notebook_export_fact_check.md:44` audited every default and missed it. | N. `transition = FALSE`, and no scorecard or validation caller exists. | Remove, or set to NA and stop if `transition = TRUE`. Relabel R/15 as CBO-fitted and correct the fact-check doc. |
| A2 | `R/11_employer_offers.R:356, 625`; `data_build/build_synthetic_firms.R:58` | Worker WTP weight `1/3 + pct/3` | Comment: "CBO's weight (calc:251)", i.e. copied from HISIM2 SAS. Not literature or data. It sets how WTP aggregates to the firm, both in `M` and in `dWbar`. | Y. Kappa is refit to AFG, so the level is absorbed, but the wage profile of drops is not. | Keep but disclose as a HISIM2 assumption. Add an equal-weight sensitivity. I know no published estimate to cite. |
| A3 | `00_params.R:92` | `budget_frac = 0.30` | HISIM2 structure (`calc_U_nongroup_hiu1.sas:285-299`). CBO never published its value, so 0.30 is PROMPT's own. It is labeled "ASSUMPTION". | Y. It removes alternatives for low-income and older people. | Keep but disclose. Report the share of alternatives knocked out, and run 0.2, 0.5 and ∞ as sensitivities. |
| A4 | `00_params.R:57, 173`; config lines 10-11 | `mu` MKT/OFF = 0.5, `mu_family` = 0.5 | HISIM2 sets mu exogenously and does not publish it (`references/reading_notes/57205...md:98`). Ours is "set by assumption". The rebaseline memo planned to calibrate it; it never was. The Tier 1 scripts force 0.50. | Y. It drives tier substitution, the silver-loading backcast and the public-option composite. | Treat it like the scalar β: keep but disclose, and add 0.3 and 0.8 sensitivities. Do not fit it to Backcast 2, since that would consume a held-out test. Saltzman (2019) and Tebaldi (2025) may report a nesting parameter; I did not check. |
| A5 | `R/08_family_utility.R:247`; `R/03_singles_data.R:172-180` | `sqrt(size)` equivalence scale; CBO income bands for shifter cells | HISIM2 2021 structure. Same class as the scalar β that v0.2.5 revisited. | Y if changed | Keep but disclose as HISIM2 structure. |
| A6 | `fam_segment = TRUE` (config) | Segment ESI/MCD intercepts | The calibration targets are observed counts, which is fine. But the memo shows it was adopted after it cut the family-glitch overshoot from −0.84M to −0.30M, a CBO 58313 margin. | N | Keep. Label the 2023 family-glitch historical test "not fully held out". |

### E. Gates that encode a CBO score as pass/fail

No live gate fits a behavioral parameter to a CBO score. The live gates are AFG, CommCare and Tebaldi (`tier1_target_spec.csv`) and the qualitative sign gates in `00_validate_synthetic_firms.R`. The memo's "±15% of CBO" envelope gate is not encoded anywhere. Stale relatives:

| file:line | Issue | Out? | Action |
|---|---|---|---|
| `tests/test_scenario_state.R:186, 199` (default slow suite) | Asserts a PTC change of 49.028B / 35.711B, which is d72 output (D87, 2026-12-12). It runs `cm_params()` defaults, which have `offer_kappa = NA`, on the v4 base file. It cannot be a valid v0.2 check, and it probably fails or passes vacuously. Unverified, since I did not run it. | N | Rewrite against L or delete. |
| `validation_v2/14_calibration_a.R`; `02_backcast_real_world.R:37-44, 95-101` (`--beta`, `option_a`) | Machinery that fits β to the held-out Backcast 1 (−18%). This breaches the firewall, even though Calibration A is retired. | N | Remove. |

### C. Dead or obsolete v0.1 infrastructure (all N)

| file:line | Issue |
|---|---|
| `run_singles.R:22`, `run_families.R:16`, `run_combined.R:16` | Call the removed `cm_params_from_env()`, so they are broken. Their headers say "against CBO 61734". Delete. |
| `ops/run_po_score.sh:17` | `--preset=d72` in aligned mode, which will fail. Delete. |
| `scorecard/run_scorecard.R:11, 50` vs `:79-81` | Accepts `--cal=A`, but `CAL_CONFIGS` has only L, so the path is NULL. The dry-run (`:255`) prints `beta_single_2021`, which is inert under the v0.2.5 knots. |
| `run_projection.R:25` | Example still uses "config A" (`beta = 1.085e-3`, `theta = 0.0528`, `spend_scale = 0.7909`). |
| `validation_v2/01_fit_literature_elasticities.R:19`, `01b`, `10`, `13_d89`, `check_tier1_r0.R`, `tier1_diagnostics.R` | Read the missing `config/rebaseline_phase2.R`. `predict_2027.R:9` reads the missing `v02_anchored_2026.R`. `15_v021_theta_fit.R` and `03_v0110_comparison.R` are superseded. Archive all of them. |
| `00_params.R:33, 54-55, 203-204` | `utility_form "2019"`, `rho`, `rho_un`, and the scalar `offer_kappa*` (NA) are dead under L. |
| `00_params.R:69-86, 230-275` | Comments cite `HISIM_*` environment variables that no longer exist. |
| `00_params.R:645, 754-758, 88` | `cm_base_file()` defaults to the v4 file and `wealth_file` to v4, while L uses v6/v5. `cm_base_file_from_env` is legacy. |
| `00_params.R:302-314, 404-405, 410-423` | `sg_par_oop` (flagged INVENTED), `new_mcd_decay_*` (refused under split MCD shifters), `ecd_cal_mode`: all off under L. Archive them or mark them as sensitivity-only. |
| `tests/` | 16 tests are in neither suite (e.g. `test_fam_pub_scenario`, `test_p5_kids`, `test_p5_medikids`, `test_public_option_choice`, `test_switches`). Several describe d72 as the default. `test_eo_registry.R:37` message says "d72". |
| `README.md:14-20`, `CLAUDE.md:6`, `choice_model/README.md:7` | Still state β = 58.50 (scalar). They need updating when v0.2.5 lands. |
| `tier1_target_spec.csv` (tebaldi_overall) | Still says "120 USD nominal 2026", while v0.2.5 uses $165.56 real. |
| `results/validation_scorecard.csv` | Still the v0.2.0 build (already known). |

### B. CBO-derived level inputs and disclosure

| Item | Where | In README's list? | Action |
|---|---|---|---|
| Whole base-year coverage mix fit to CBO 2026: children at CBO levels; adults at CBO rates for uninsured, nongroup, other and ESI; ~4.7M CBO-implied dual children | `base_file/R/09_medicaid_adjust.R:16-34` | Partly. Only "Medicaid 74.4M" is listed. | Disclose the full composition. Note that `fam_ecd_shifter` (`00_params.R:282-283`) calibrates to this CBO-fitted dual imputation. |
| Medicaid per-enrollee federal cost and FMAP shares from CBO 62539 Tables A-1/A-2 | `R/18_ledger.R:16-50` | No | Disclose. |
| Buy-in price ratios and admin loads from CBO WP 2020-08 | `00_params.R:438-441, 455-457` | No | Disclose. |
| Synthetic-firm sorting constants tuned to CBO WP 2021-15 Figs 6-8 | `build_synthetic_firms.R:59, 72, 79-82` | No | Disclose. These are also class D. |
| Projection: default mode is "profile", which aligns MCD/MKT to CBO's Feb 2026 baseline; CBO macro and demographics; `emp_reweight`; vintage tools (`prem_scale`, `base_align_mkt_u65`, `cbo2024_index`, `--align_source=60039`) | `run_projection.R:64, 143`; `00_params.R:337-359, 725-733` | No | Not used by the scorecard. Make drift the default, as the memo recommended, and keep the CBO-aligned tools as labeled diagnostics. |
| ESI wage pass-through (fixed total compensation, a CBO/JCT convention) | `00_params.R:370-377` | n/a | Keep. Gruber (1994, AER) supports near-full shifting. |

### D. Hand-set constants with no recorded source (live unless noted)

| file:line | Value | Out? | Action |
|---|---|---|---|
| `00_params.R:60` | `mcd_oop_share = 0.02` | Y | Replace with MEPS-HC OOP/spending for Medicaid enrollees. |
| `00_params.R:36` | `log_cons_floor = 1000` | Y (low-income tail) | Disclose and run a sensitivity. |
| `R/05_calibrate.R:27, 217` | Shrinkage strength `0.1·(100/n − 1)`; `MCD_rep` floor 0.005 | Y | Disclose; run a sensitivity on 0.1 and 100. |
| `00_params.R:194, 206` | `min_cell_n = 25`, `offer_min_cell_n = 30` | Y | Disclose. |
| `00_params.R:102` | ESI design D 1,900 / 20% / MOOP 5,000. `real_plans` does not replace it. | Y | Replace with the KFF EHBS deductible and MOOP. |
| `00_params.R:367` | `esi_prem_growth_2026 = 1.06` | Y | Replace with KFF EHBS 2026 actuals if they are published. |
| `R/11_employer_offers.R:371, 386` | P0 clamp 0.02/0.98; coworker counts `c(8, 24, 48, 72)` | Y | Disclose. |
| `00_params.R:214`; `R/11_employer_offers.R:335-338, 612-617` | `offer_mix = "own_cell"` is still the d72 default the memo called over-sorted. With `offer_two_way = TRUE` it still defines the gain cells. | Y | Rule on `size_state`, or derive gains from M. |
| `00_params.R:463` | `mbi_lambda = 0.1`, documented as "not identified" | Y (graded buy-in row) | Disclose as a driver of take-up; run the {0.1, 0.5} bracket. |
| `R/28_public_option.R:47, 62` | PO `lambda = 0.25`, `rho = 0.25`, `util = 1.05`, loads 0.17 / 0.08, other 1.30, rx 0.95; rate growth from a "coordinator brief" | Y (PO row) | The rulings doc is missing. Restore the provenance or relabel these as assumptions. |
| `00_params.R:76, 83-84` | `un_w_kappa` and `un_w_cap` fit to MEPS, but `analysis/fit_uninsured_wealth.R` is missing | Y if refit | Restore the script (reproducibility). |
| `00_params.R:397` | `ledger_dual_cost_share = 0.25` | Ledger only | Disclose. |

### Bottom line
- **Live outputs:** no CBO-fitted behavioral value survives there. The surviving CBO influence is HISIM2 structural assumptions that no one revisited: the WTP weight (A2), the budget constraint (A3), unsourced μ (A4) and the equivalence and cell structure (A5). The base-year coverage composition is also wider than README discloses (B row 1).
- **CBO-fitted default still in the tree:** the transition λ (A1). It is inert, but it is a CBO fit in `cm_params()` that is undisclosed and that the prior audit missed.
- **Cleanup:** the C items are all output-neutral. The two most urgent are the slow-suite d72 gate and the Calibration A fit hooks.