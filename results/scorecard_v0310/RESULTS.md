# PROMPT Core v0.3.10 Cross-Model Scorecard: Results

Status as of 2026-12-22, PROMPT Core v0.3.10 (branch `v0.3.10`; owner Mike Konczal locked decisions D1-D6 on 2026-12-21, approved deviations `§6.2` and `§6.3`/`§6.4` on 2026-12-22 08:17 EST, and approved final deviations `§6.1`, `§6.7`, and `§6.8` on 2026-12-22 17:32 EST). Headline locked calibrations:
- **Long-run static limit (`r = 0`, converged `1e-8`):** `choice_model/config/v0310_literature.R` (SHA-256 `19ea138818f2a2698270186c0348be10e7b1ff07bfd13eaa776807f068f0534a`).
- **Dynamic 10-year persistence (`r_w = 0.9339877846`, `offer_temp_mult = 1`):** `choice_model/config/v0310_persistence.R` (SHA-256 `175fcee9b6d8bc2db60e4b1180e3b144e57335c9aea4d23c0296f0d07aa916d5`).

Planning and audit records: `docs/prereg_v0310.md`, `docs/v0310_decisions.md`, `docs/v0310_referee_log.md`, `docs/v0315_handoff.md`, and independent Round 5 audits (`docs/research/v0310/final_audit_opus.md`, `docs/research/v0310/final_audit_codex.md`). Prior `v0.3.5` (`results/scorecard_v035/`), `v0.3`, `v0.2.5`, and `v0.2.4` records remain untouched. Interactive report: `prompt_v0310_report.html`.

## What changed in Core v0.3.10

Core v0.3.10 is a **numerics, runtime, accounting, hygiene, and labeled-sensitivities release** with **zero headline behavioral changes**. Every Core v0.3.5 Tier 1 household parameter (`beta(age, fpl)`, `eta = 0.876736`, `mu = 0.35`, shifters, `mcd_oop_share = 0.0291`, KFF EHBS 2026, `budget_frac = 0.30`), private AFG `kappa = (3.1854, 3.1854, 6.2281, 3.5701)e-4`, and employer/ledger rule (`E1`-`E4`, `r_w = 0.9339877846`, `mbi_stable_sum = TRUE`) stays strictly locked. Zero parameters are fit to CBO, Urban, RAND, Tier 2 backcasts, or MEPS-IC DiD.

1. **N1: Neumaier compensated summation in `p2_coverage()` (`cov_stable_sum = TRUE`).** Eliminates uncompensated floating-point drift without any residual plug. On identical base and scenario evaluations across all 31/31 required N1 keys (`n1_conservation_closure_v0310.csv`: shared `primary_rw` Yr 3, `vistnes_strict_boundA` Years 1-10 under `v0.3.5`-tolerance pure summation isolation, and `vistnes_strict_boundB` Years 1-10 perm/temp), all 31 replayed rows pass under Neumaier (`max = 3.53e-13 M`), alongside all 6 static policies (`<= 3.26e-13 M`), all 20 ePTC Option C years (`<= 3.28e-13 M`), and all PO/MBI Option B years (`<= 4.29e-13 M`). Under legacy summation, only the `boundB` temporary arm reproduced a `> 1e-12 M` miss (`2` of `31` rows: Years 7 and 9, max `1.20e-12 M`), so the replay does not directly isolate the fix for the other four `v0.3.5` rows. (Under `v0.3.10` tolerances, counterfactual `vistnes_strict_boundA` passed Years 1-7 and hard-stopped at Year 8 with `prem_resid = 8.52e-6`, `inner_gap = 2.84e-14`, `estim.prec = 5.00e-11`, cause undiagnosed.)
2. **N2: `21_v03_heldout.R` damped-500 break-order fix.** Moved `if (done) break` ahead of the `(L, Lq)` damping update in the reference test harness so it stops at the converged state rather than stepping past `1e-8`.
3. **N3: Tightened premium tolerances and post-root jump guard (`prem_root_tol = 1e-10`, `prem_inner_tol = 1e-11`).** Tightens `uniroot` and inner CSR load convergence before enabling warm starts, enforces exact `inner_gap < prem_inner_tol` and zero cap hits, and adds a guarded discrete-jump detector (`estim.prec <= 1e-9`, opposite signs across `±1e-8`, jump `< 1e-2`, fail-closed `no_prem_jump`/`no_aca_jump` on returned equilibria). Four intermediate secant-probe jumps were logged on MBI (`2.74e-4` on static MBI; `7.72e-5` to `7.80e-5` on three MBI Option B probes). All 4 returned MBI equilibria (static + Option B Yr 1/5/10) returned `aca_discontinuous = FALSE` (`|prem_resid| <= 6.87e-13`); PO Option B saved nodes predated the `prem_discontinuous` field (`NULL`) and show no evidence of any jump (`max|prem_resid| = 4.03e-13`, `any_cap_hit = FALSE`, zero jump warnings); all 20 ePTC Option C years and 5 non-MBI statics had zero jump warnings (`|prem_resid| <= 9.45e-12`).
4. **N4: Public Option solve-local price-invariant cache and warm start (`po_fast_cache = TRUE`, `po_warm_start = TRUE`).** Caches price-invariant claims, shifters, tier ratios, and non-subsidized utilities per solve (`0.00e+00` fixed-`phi` diff at `3.58x` eval speedup), and warm-starts `(L, L_po)` and a narrowed `phi_std` bracket across outer offer passes. Cuts static PO from `106.4 min` to **`35.9 min`** (`2.96x` faster).
5. **N5: Explicit relative 2-cycle detection and quarantine (`offer_cycle_diag = FALSE` headline).** Detects 2-cycles when `gap2 < 1e-3 * outer_gap` on two consecutive passes while `outer_gap >= tol`. Headline runs hard-stop on any cycle; diagnostic mode (`offer_cycle_diag = TRUE`) quarantines the cycle and logs moving IDs and exact coverage/fiscal amplitudes (on `vistnes_strict_boundB` Year 2: `pid = 3198702`, `d = 0 <-> 0.01802`, amplitude `28.2` insured, `133.9` ESI, `$2.40M` net fed).
6. **N6: Option B ("single-target persistence") validated and promoted for PO and MBI.** Solves `Yr 1, 5, 10` directly with `offer_persistence_r = r^t`, `P_prev = NULL`, `offer_temp_mult = 1`, and interpolates all coverage and ledger lines with identical quadratic Lagrange weights in `s = 1 - r^t` (no balancing plug). `eptc_perm` and `eptc_temp` remain on full Option C in-loop (reusing identical converged Years 1-3 via `reuse_inforce`).
7. **D6 & Priority 3 hygiene.** All 4 CLI runners (`run_projection.R`, `run_scorecard.R`, `run_historical_tests.R`, `02_backcast_real_world.R`) now require explicit `--config=<path>` (and `--out`/`--rds-dir` on scorecard/historical runs to protect locked `v0.2` CSVs); `choice_model/README.md` is corrected; all 16 orphan tests are classified in `orphan_test_triage_v0310.csv`; locally archived PDFs (`Saltzman_2018_WP_ACA_Demand.pdf`, `KFF_EHBS_2026_Annual_Survey.pdf`) carry SHA-256 hashes in `references/MANIFEST.md`.

## Policy Scorecard (`results/scorecard_v0310/policy_scores.csv` & `policy_scores_persistence.csv`)

Coverage in millions (under-65), benchmark silver premium in %, annual net federal cost in billions of 2026 dollars. Locked comparator mapping unchanged from `v0.3.5`: CBO 10-year annual averages compare to 10-year `r_w` averages; CBO 2028 temporary ePTC compares to Year 3; Urban/RAND static scores compare to `r = 0` only. **MediKids** remains in the **Diagnostic Appendix** pending the `v0.3.15` Medicaid/MediKids wave.

| Policy | Horizon / Comparator | Insured | MKT | ESI | MCD (ESI-pri) | Bench. | Net Fed |
|---|---|---:|---:|---:|---:|---:|---:|
| **Enhanced PTC, permanent** | CBO 10-yr avg / Urban static | +3.4 / +4.9 | +6.9 / +7.3 | -3.5 / -3.2 | +0.5 / +0.4 | -7.6 / -5.7% | +$35.0B |
| | Core v0.3.5 (`r = 0` / `r_w` 10-yr avg) | +3.14 / +3.47 | +6.63 / +5.30 | -3.54 / -1.63 | +0.27 / +0.16 | -3.3 / -3.8% | +$41.2B / +$38.8B |
| | **Core v0.3.10 (`r = 0` limit, 1e-8)** | **+3.14** | **+6.63** | **-3.54** | **+0.27** | **-3.3%** | **+$41.2B** |
| | **Core v0.3.10 (`r_w` 10-yr avg, Option C)** | **+3.47** | **+5.30** | **-1.63** | **+0.16** | **-3.8%** | **+$38.8B** |
| | Core v0.3.10 (`r_w` Yr 1 / Yr 10) | +3.59 / +3.38 | +4.85 / +5.67 | -0.99 / -2.16 | +0.13 / +0.19 | -4.0 / -3.7% | +$38.0B / +$39.5B |
| **Enhanced PTC, through 2028** | CBO (2028 point year) | +4.0 | +6.2 | -2.1 | +0.4 | -9.0% | +$27.6B (3-yr) |
| | **Core v0.3.10 (`r = 0` legacy disc., 1e-8)** | **+3.44** | **+5.51** | **-1.89** | **+0.18** | **-3.8%** | **+$39.4B** |
| | **Core v0.3.10 (`r_w` Yr 3, Option C)** | **+3.53** | **+5.08** | **-1.32** | **+0.14** | **-3.9%** | **+$38.4B** |
| | Core v0.3.10 (`r_w` 10-yr avg; expires Yr 4) | +0.95 | +1.57 | -0.62 | +0.06 | -1.1% | +$11.0B |
| **P.L. 119-21 (secs. 71119 + 71107; not held out)** | CBO 61837 matched | -6.0 | | | | | |
| | **Core v0.3.10 (`r = 0`, 1e-8)** | **-5.27** | **+0.05** | **+0.18** | **-5.83** | **+0.0%** | **-$57.4B** |
| **Public Option (no employer access)** | Urban 2020 / RAND RR-3153 (static) | +0.16 to +1.2 | | | | -13 to -28% | -$7.3B to -$24B |
| | **Core v0.3.10 (`r = 0` limit, graded: MISS)** | **+1.50** | **+2.43** | **-3.58** | **+0.17** | **-12.9%** | **-$19.0B** |
| | **Core v0.3.10 (`r_w` 10-yr avg, Option B)** | **+1.83** | **+1.93** | **-2.16** | **+0.10** | **-13.5%** | **-$16.4B** |
| **Medicare Buy-In (55+, `ma_integrated`)** | Take-up 1.5M-5.0M; Urban +0.07M ins | | | | | | |
| | **Core v0.3.10 (`r = 0` limit, 1e-8)** | **+0.68 (2.63M MBI)** | **-1.07** | **-0.80** | **+0.03** | **+1.9%** | **+$5.6B** |
| | **Core v0.3.10 (`r_w` 10-yr avg, Option B)** | **+0.79 (2.51M MBI)** | **-1.15** | **-0.43** | **+0.01** | **+1.8%** | **+$6.2B** |
| **MediKids (0-18) [Diagnostic Appendix]** | Ungraded (ECD dual-stacking) | **+1.18** | **-0.81** | **+1.32** | **+0.84 (+21.23M any)** | **+0.6%** | **+$30.6B** |

## Option B Validation Gates & Runtime Speedups (`option_b_gate_summary_v0310.csv`)

Both `public_option` and `medicare_buyin` cleared every preregistered Option B gate against the 10 unique finite `primary_rw` years of saved `v0.3.5` Option C (fixed `v0.3.5` `r = 0` denominator), plus standalone Yr 1, Yr 5, and Yr 10 `v0.3.5` OFF-switch numerical parity (`16/16 PASS`):

| Policy | Method (`v0.3.10`) | 10-Yr Offer Gap (`<= 1.00 pp`) | 10-Yr Net Cost Gap (`<= 1.00%`) | Worst-Yr Cost Diff | OOS `s = 1` Cost Diff | `v0.3.5` Time | `v0.3.10` Time | Speedup | Promoted |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| **Public Option** | Option B (`Yr 1, 5, 10`) | `0.1951 pp` | `0.0426%` | `+$0.0163B` (Yr 10) | `-$0.030B` | `348.6 min` | **`59.1 min`** | **`5.90x`** | **TRUE** |
| **Medicare Buy-In** | Option B (`Yr 1, 5, 10`) | `0.1918 pp` | `0.0405%` | `+$0.0076B` (Yr 8) | `-$0.062B` | `376.1 min` | **`187.6 min`** (`184.3m` nodes) | **`2.00x`** (`2.04x` nodes) | **TRUE** |
| **ePTC Perm (benchmark)** | Option B (`Yr 1, 5, 10`) | `0.0487 pp` | `0.0035%` | `+$0.0045B` (Yr 10) | `+$0.013B` | `75.9 min` | `37.4 min` | `2.03x` | Benchmark only (headline uses Option C) |
| **ePTC Perm + Temp** | Option C (Yr 1-3 reused) | `0.0000 pp` | `0.0005%` | `-$0.0003B` | n/a | `145.6 min` | `175.7 min` | `0.83x` | Headline Option C |
| **All 4 10-yr paths total** | Headline `v0.3.10` (wall basis) | | | | | **`14.51 h`** | **`7.04 h`** (`6.98 h` nodes) | **`2.06x`** | Saves **7.5 process-hours** |

*Runtime note:* Medicare Buy-In Option B (`2.00x` wall, `2.04x` summed nodes) missed the preregistered `> 3x` speedup expectation because `prem_root_tol = 1e-10` and `prem_inner_tol = 1e-11` tightened MBI's inner ACA loop without an MBI price-invariant cache (scheduled for `v0.3.15`).

*Uniform-`r` read-off (`uniform_r_readoff_summary_v0310.csv`):* Evaluating the `primary_rw` `eptc_perm` Option B quadratic at `abraham_r_est = 0.9088435` (with Years 8-10 labeled extrapolated beyond `max s_primary = 0.4949`) predicts 10-yr ESI `-1.8655M` vs. `-1.8675M` actual and net cost `+$39.123B` vs. `+$39.120B` actual (`$0.0029B` diff with zero extra solves).

## Priority 2 Labeled Sensitivities (Never Promoted on Fit)

All sensitivities hold `beta` knots, `eta`, and `kappa` fixed while re-solving baseline shifters under each arm's own matched base (`r = 0` converged `1e-8`, all `|cov_cons_m| <= 2.63e-13 M`, `ledger_resid_B = 0`, `prem_discontinuous = FALSE`).

1. **S1: `budget_frac = Inf` (`s1_budget_frac_inf_v0310.csv`).** Removing the hard `30%` affordability cliff reduces discrete jump-ins; no discrete jumps were logged across the three static `r = 0` `S1` solves (dynamic `boundA`/`boundB` paths were not tested under `budget_frac = Inf`):
   - `eptc_perm`: insured `+3.14M -> +2.84M`, ESI `-3.54M -> -3.44M`, benchmark `-3.35% -> -4.80%`, net federal cost `+$41.24B -> +$36.22B` (`-$5.02B`).
   - `public_option`: insured `+1.50M -> +1.10M`, ESI `-3.58M -> -3.12M`, benchmark `-12.92% -> -12.93%`, net federal cost `-$18.99B -> -$17.68B`.
   - `medicare_buyin`: insured `+0.68M -> +0.66M`, ESI `-0.80M -> -0.72M`, net federal cost `+$5.58B -> +$5.16B` (`P_mbi = $10,483/yr`).
   - Headline remains locked at `0.30`; full Tier 1 + `kappa` refit of `budget_frac` moves to `v0.3.15`.
2. **S2: Public Option `R0` audit & 4 judgment sensitivity arms (`s2_po_r0_audit_v0310.csv`, `s2_po_constants_v0310.csv`).**
   - `R0` audit: model `R0 = 1.0155` includes CSR-enhanced claims (`10.95%` of total claims, `L0 = 0.2516`) over factor-1 unadjusted premiums (`Rstd0 = 0.9043`), versus CMS URR `0.842` (paid claims over risk-adjusted earned premium net of taxes/fees). Common multiplicative scaling cancels identically in `R/R0 = Rstd/Rstd0` at fixed choices. `po_rate_growth` is inert at `years_since = 0`.
   - Four one-at-a-time `r = 0` arms (vs. headline `+1.50M` ins / `-3.58M` ESI / `-12.92%` bench / `-$18.99B`):
     - `po_util_100` (`util 1.05 -> 1.00`): `+2.00M` ins, `-4.58M` ESI, `-14.22%` bench, `-$21.70B`.
     - `po_lpo_012` (`l_po 0.08 -> 0.12`): `+1.06M` ins, `-2.74M` ESI, `-11.37%` bench, `-$16.58B`.
     - `po_lambda_015` (`lambda 0.25 -> 0.15`): `+1.28M` ins, `-3.99M` ESI, `-16.67%` bench, `-$25.50B`.
     - `po_rho_000` (`rho 0.25 -> 0.00`): `+2.20M` ins, `-3.86M` ESI, `-7.45%` bench, `-$10.11B`.
   - Public Option headline remains a graded **MISS** (`+1.50M` vs. Urban/RAND `+0.16M to +1.2M`).
3. **S3: `>400%` FPL upper clamp (`beta_fpl_hi = 1000`, `s3_eta_hi1000_v0310.csv`).** On `eptc_perm`, insured moves `+3.14M -> +3.10M`, ESI `-3.54M -> -3.96M`, net cost `+$41.24B -> +$43.96B`. As a logged scope deviation (`prereg_v0310.md §6.7`), `S3` evaluated a 2026-base fixed-offer reverse expiration shock (`enhanced -> current_law`) rather than re-running the 2025 Tier 2 / W19 backcast: lifting the clamp from `400%` to `1000%` deepens the 2026-base `>400%` Marketplace drop by `5.98 pp` (`-53.58% -> -59.56%`; by inference only, a more negative response on the 2025 vintage is why it stays sensitivity-only, not a tested 2025 run), while pushing the age `50-64` share of `>=400%` direct-purchase deltas from `60.00%` to `62.63%`.
4. **S4: MediKids ECD bundled sensitivity (`s4_medikids_ecd_v0310.csv`).** Switching `fam_ecd_shifter = FALSE` with `ecd_cal_mode = "target"` (`1.51M` base duals, `g_dual = -0.5892`; alters base family calibration and tie handling across all policies) cuts MediKids dual-child stacking from `+20.40M` (base `3.93M`) to `+9.96M` (base `1.51M`) and net cost from `+$30.56B` to `+$18.12B` (`dIns` `+1.18M -> +1.03M`). Even calibrated to `1.51M` base duals, `+9.96M` children stack free dual coverage, confirming MediKids requires an explicit primary/secondary/ESI-bar program rule in `v0.3.15`.

## Verification, Accounting & Owner-Approved Deviations

- **Static `r = 0` parity (`parity_static_v0310_vs_v035.csv`):** **54/54 PASS** (max coverage diff `8.83e-6 M` <= `0.001M`; max net cost diff `$1.74e-4 B` <= `$0.01B`; all `|cov_cons_m| <= 3.26e-13 M`; all `|ledger_resid_B| <= 3.55e-15 B`).
- **Standalone Yr 5 & Yr 10 OFF-switch parity (`parity_optb_y5_y10_vs_v035off.csv`):** **16/16 PASS** (max PO cost diff `$1.44e-4 B`; max MBI cost diff `$1.62e-6 B`).
- **N1 conservation closure (`n1_conservation_closure_v0310.csv`):** **31/31 required distinct keys PASS `< 1e-12 M` on exclusive `esi_priority` conservation** (shared `primary_rw` Yr 3, `vistnes_strict_boundA` Years 1-10 under `v0.3.5`-tolerance pure summation isolation, and `vistnes_strict_boundB` perm/temp Years 1-10; `max legacy = 1.20e-12 M`, `max neumaier = 3.53e-13 M`). `any_source` minus dual (`<= 3.62e-13 M`) and independent `ledger_resid_B` (`0`) are verified on **11/31** keys (`primary_rw` Yr 3 + all 10 `boundA` years); the 20 diagnostic-only quarantined `boundB` rows recorded exclusive conservation only (`NA` for `any_source`/ledger, not counted as passes, `prereg_v0310.md §6.8`). Under `v0.3.10` tolerances, `vistnes_strict_boundA` passed Years 1-7 (`<= 2.30e-13 M`) and hard-stopped at Year 8 (`prem_resid = 8.52e-6`, `inner_gap = 2.84e-14`, `estim.prec = 5.00e-11`, cause undiagnosed).
- **Owner-approved & referee-concurred post-prereg deviations (`docs/prereg_v0310.md §6`):**
  1. **Owner-approved (2026-12-22 08:17 EST):** `N4` tight warm+cache vs. cold-uncached net cost (`p1_n4_warm_cold_enr_cost_v0310.csv`, `offers = "none"`): `max_enr_diff = 8.79e-11 M` (`< 1e-9` PASS), `warm_inner_gap = 2.68e-14` (`< 1e-11` PASS), `net_fed_diff_B = 1.76e-9 B` (`$1.76` vs. `$1.00` cap, reflecting `1.21e-11` `phi_std` tol times gross PTC sensitivity). Recorded as FAIL and granted a dated owner exception.
  2. **Owner-approved (2026-12-22 08:17 EST):** Guarded discrete-jump branch in `R/10`, `R/26`, `R/28` + fail-closed `no_prem_jump`/`no_aca_jump` check in Option B `checks_pass` (4 intermediate MBI secant probes logged jumps of `7.72e-5` to `2.74e-4`; all 4 final MBI equilibria returned `aca_discontinuous = FALSE`; PO Option B saved nodes predated the flag field with `max|prem_resid| = 4.03e-13`, `any_cap_hit = FALSE`, zero warnings).
  3. **Owner-approved (2026-12-22 17:32 EST) and referee-concurred engineering/scope deviations (`§6.1`, `§6.5`, `§6.7`, `§6.8`, `§6.9`):** `N5` relative 2-cycle rule (Opus Round 2 B2), Phase 2A `02:31` log audit, `S3` 2026-base reverse-expiration scope, and `boundA` `v0.3.5`-tolerance pure summation isolation plus explicit scoping of the 20 diagnostic-only quarantined `boundB` `NA` `any_source`/ledger fields.
- **Regression suites, held-out check & Tier 2 backcasts:**
  - `bash choice_model/ops/run_fast_tests.sh`: **18/18 PASS** (`failed = 0`, `test_v0310_plumbing.R` 58/58 assertions PASS).
  - `bash choice_model/ops/run_slow_tests.sh`: **10/10 PASS** (`failed = 0`, `check_v02_fixture` 7/7 `IDENTICAL`).
  - `21_v03_heldout.R` (`results/validation_v2/v0310/heldout/`): **ALL PASS** (`N2` damped-500 break-order fix verified: all 4 paired points `<= 9.14e-9 < 1e-8`, Anderson vs. `damped_500` diff `<= 1.13e-8`, `aa_inner_gap <= 1.72e-14`, `aa_any_cap_hit = FALSE`; worker ESI take-up `-0.0865` PASS, child CHIP crowd-out `0.5283` PASS, Tebaldi row 4 `-1.36%` to `-0.49%` unchanged).
  - `02_backcast_real_world.R --post-revision` (`results/validation_v2/tier2_real_world_scorecard_v0310.csv`): all 44 rows carry `post_revision_v03_backcast_outcomes_previously_seen` and match `v0.3.5` within `5.14e-5` (reflecting `prem_root_tol = 1e-10` vs. `1e-5`) with zero status mismatches (`pass_post_revision`, `fail_post_revision`, `fail_post_revision`).
