# End-of-Cycle Review: Step 2b and `kappa` (Gemini 4 Neon)

## 1. Is "no `kappa` refit" right? **Partly.**

**Agree** with D70's core call: do not refit `offer_kappa` (`2.45e-4`, `00_params.R:292`) on any trimmed base (`v5`, `v5_trim150250`), and do not chase `v5_notrim`'s `-3.65M` dESI (`step2_d34_scorecard.csv:4`). As item 4 shows, the trim inflates shifters via projected-income credits and national tier-offset (`tau`) spillovers; absorbing that artifact into `kappa` would depress offer responses on MediKids, Buy-In, and Medicaid cuts.

**Disagree** that `v4`/`v5_notrim` under `p4` leaves `kappa` validated. `v4 + p4` hits `dESI = -3.51M` only through accidental cancellation on ePTC: `T2a` pass-through cut drops 21% (`2.70M` to `2.14M`; `dESI -3.50M` to `-2.99M`, `p4_t2a_results.md:13-14`), while `T2c` (`firm_avg`) raised them 24% (`2.14M` to `2.66M`; `dESI -2.99M` to `-3.50M`) by pulling high-wage `P0` from `0.89` to `0.79` (`p4_t2c_results.md:11-12, 55-56`). Those shifts will not cancel identically on Buy-In or MediKids.

## 2. Calibration target vs. held-out check, and reading D34

`offer_kappa` is an indirect-inference target, not a held-out check. Under `s14` on `v4`, `beta`, `un_debt_theta`, `offer_kappa`, and `offer_kappa_temp` were jointly fitted to `R0 = 1.035`, CBO 60437 (`dESI -3.5M`, `dUN -3.4M`), and S. 3385 (`dESI -2.1M`, `dUN -4.0M`) (`00_params.R:91-99, 131-134, 274-301`, D17/D19).

Reading `step2_d34_scorecard.csv`:
- **Separate fitted moments from diagnostics.** Total `dESI`, `dUN`, and (mostly) `dMKT` on `v4`/`s14` are fit-preservation checks; only untargeted margins (`400%+` share, `dPTC`, `dphi`, 58313, Switch A/B) test the model.
- **Read `A4` (`-5.01M`) as a broken fit and `A2` (`-3.51M`) as coincidence**, not validation.
- **Flag target mismatch.** D40 and P2 (`SYNTHESIS.md:29, 48`) show 60437's `-3.5M` and `$34B-$38B` are 10-year averages (2025 at zero, 2026 ramping) on 2024 schedules (`8.65%` cap vs. 2026 `9.96%`).

## 3. Re-examining `kappa` on `v5_notrim` and `p4` under D28

- **`v5_notrim` alone: no.** `v4` to `v5_notrim` under `p4` shifts `dESI` by `-0.14M` (`-3.51M` to `-3.65M`), inside D40's ramp uncertainty. Do not refit or block Step 3.
- **`p4` before Step 4 promotes it: yes.** `p4` alters how `dWbar` and `P0` map to drops (`11_employer_offers.R:225-232, 408-414`).
- **D28-compliant path:** D28 bars refitting to a *held-out* score, not re-anchoring a calibration parameter after changing its equation. Pre-register one owner ruling fixing the anchor without touching held-out margins (`400%+` share, `dPTC`, Switch A/B, Buy-In, MediKids). Check implied size-specific elasticities under `s14` vs. `p4` against Gruber and Lettau (2004) (CBO WP 2021-15 p. 1 fn 5, `SYNTHESIS.md:69`), beside steady-state 60437 (`SYNTHESIS.md:48`), reporting old vs. new `kappa` side by side (AGENTS.md rule 3).

## 4. Top 3 issues in the Step 2b record (ranked)

1. **Missing `tau`/CSR channel and family `N_MKT` scaling flaw (explains the "60% unexplained" rise and breaks the "remove" prediction).** `run_step2b_oep_trim_decomp.R:193-198` never saved `cal$tau`. In `v5_trim150250` (`A4p`), `250-400%` and `400%+` shares and targets match `v5_notrim` (`base_variants_marketplace_summary.csv:2, 6`), yet every untouched `MKT` and `OFF` cell jumps (`+$234` to `+$299` singles; `+$648` to `+$1,145`/member family `MKT`; `+$387` to `+$1,222`/member family `OFF`) while `f_gt400` `ESI`/`MCD` move `-$34` to `+$32` (`step2b_shifters_by_cell.csv`). Moving ~2.3M enrollees out of `100-150%` strips `S94` CSRs (`04_utility.R:47-50, 120-137`; `08_family_utility.R:134-136, 190-212`), slashing Silver OOP/variance utility (`V0`, omitted in Read 1). With `tau[["S"]] = 0` (`05_calibrate.R:99`; `09_family_calibrate.R:324`), holding the `42.87%` Silver target (`00_params.R:251`) drives `tau[["B"]]` and `tau[["G"]]` sharply negative across all `MKT` and `OFF` cells (`05_calibrate.R:57`; `09_family_calibrate.R:140`). In families, `delta` multiplies `N_MKT` (`09_family_calibrate.R:134`) while `tau` does not (`:140`). Because base `f_gt400` buyers average `1.22-1.47` MKT members (`step2b_posthoc_price_units_by_cell.csv:12-13`), larger ESI-holder families inherit a net utility windfall: in `A4p`, untouched `single|proj_mkt_FALSE` `mean_dW` rises `+1.3%` (`-$504` to `-$510`), whereas `family|proj_mkt_FALSE` jumps `+31.8%` (`-$376` to `-$496`) and `d_gt400` `+20.5%` (`step2b_holders_by_band.csv:2, 15, 17, 146, 159, 161`). Dropping `100-150%` `S94` enrollees in a "remove" variant with `tier_share_target` held at `42.87%` Silver triggers the same spillover, contradicting the `0.1M / $1B` prediction (`step2b_oep_trim_decomp_results.md:72`).
2. **Factual error in Read 1.** `step2b_oep_trim_decomp_results.md:80` attributes `$148` and `$276` net-premium rises to "observed marketplace choosers." `step2b_posthoc_reads.R:147-155` never filters to `obs == "MKT"`: it weights `C` by calibrated base `P(MKT)` across all cell units, diluting over non-enrollees, mixing in endogenous choice shifts, and omitting CSR OOP/variance.
3. **Overclaim in Section 3.** `step2b_oep_trim_decomp_results.md:34` claims the shifter rise is legitimate if enrollees truly had higher incomes. False: they still got non-repayable `S94` CSRs, Step B shifts legitimate enrollees up the CDF (`base_file/R/11_marketplace_adjust.R:250-265`), and transferring taste from selected `>400%` buyers to `60.6M` ESI holders assumes zero selection on unobservables.

## 5. Strongest CBO/JCT objection to D70

Keeping the `41.4%-41.8%` `<150%` bulge (`v4`, `v5_notrim`) bakes CBO's estimated improper-enrollment distortion (`2.3M` in 2025, CBO 61506 p. 7, `SYNTHESIS.md:32`) into base CSR loads (`0.312-0.315`), `R0`, and stayer baselines for every bill. D70 abandons a real baseline fix because renormalization hit a self-inflicted `tau`/shifter shortcut (`09_family_calibrate.R:140, 324`), while freezing `s14`'s `kappa` as structural. A CBO/JCT modeler would fix the baseline (cut phantoms from `T`, adjust `tier_share_target` and family `tau` scaling) and re-anchor firm-offer elasticity to Gruber and Lettau (2004).
