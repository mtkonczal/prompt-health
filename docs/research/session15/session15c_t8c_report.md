# Session 15c, task t8c: segment-specific family calibration (switch HISIM_FAM_SEGMENT) and the pub-kid Medicaid treatment (HISIM_FAM_MCDKEEP)

Agent t8c. No git operations; PROGRESS_PLAN.md, timeline.md, README.md untouched. Defaults unchanged (identity check IDENTICAL, test_core all passed). Everything below is at session 14 defaults (base v4, beta 1.05e-3, theta 0.030, kappa 2.45e-4), glitch mode 1 (reporters keep the credit).

## 1. What I built and why

**Switch 1: `HISIM_FAM_SEGMENT=1`** (`cm_params()` fields `fam_segment`, `fam_segment_damp` (0.5), `fam_segment_types` ("ESI,MCD"); default OFF).
* `fm_glitch_exposed()` (R/09_family_calibrate.R): HIU is "exposed" if at least one member is credit-eligible under the 2023 rule but not under the pre-2023 glitch rule. It is computed from the HIU data under both rules on copies, so the flag is the same whichever rule the base is calibrated under (glitch world: the people the fix will newly admit; fix world: the people the glitch rule would have barred).
* In `calibrate_member_shifters()` one extra ESI and one extra MCD intercept applies only to exposed HIUs, on top of the existing cells: `shift += N_t(alt) * d_t * exposed`. Targets: observed ESI and MCD person counts among exposed HIUs under each HIU's observed alternative (so always reachable). Each iteration the existing cell/tier updates run, then a damped Newton step on the two intercepts (damping 0.5, step `r / (beta * nbar * (1 - share))`, share floored at 0.05). Convergence guard: the same hard stop as the existing calibration (error if max |log ratio| >= 1e-6 at maxit), plus a stop if a segment target is zero. This is the "intercepts on top of cells" design: it is the t7c cf2 intercepts, but estimated jointly with the cells so that cells and segment both hit their targets (t7c's cf2 added them after the fact). The shifter is part of `cal$shift`, so every consumer (eval_both, offers module, scenario variants) picks it up with no other change. Returns `cal$segment` (intercepts, flag, targets).
* **Convergence: 557 iterations, 1.2 min** (setup 17 s on a loaded machine; trace in `s15_t8c_profile.log`). The segment loop with damping 0.5 contracts at about the same rate as the cells. Fitted intercepts: d_ESI = +3,310 and d_MCD = +4,792 (dollars of utility per member of the type; with beta 1.05e-3 these are +3.5 and +5.0 log-odds). That is large; it is what it takes to move 1.1M exposed people from predicted uninsured to employer.
* Exposed segment: 1,122 sample HIUs, 7.44M persons (same as t7c).

**Switch 2: `HISIM_FAM_MCDKEEP=1`** (`fam_mcd_keep`; default OFF). One-line change in `R/07_family_data.R` (member `obs_type`): children under 19 flagged Medicaid/CHIP-eligible (pub) who are observed on employer coverage are counted as observed MCD instead of ESI, so the calibration treats them as Medicaid in the base and a family leaving the employer plan no longer moves them from ESI to MCD in the accounting. **Changes empirical meaning**: base observed coverage totals no longer equal adjusted CPS (about 1M pub kids move ESI to MCD in the targets). See section 5: it did not converge in the existing calibrator, so no scores for it.

## 2. (a)/(b) Family glitch comparison with the segment calibration ON (mode 1)

Script `choice_model/analysis/t8c_family_glitch.R` (copy of t3 with `T8C_MODES`, no reverse run, plus a segment-fit table). Millions of people, outlays in $B per year (ptc_total logic, 2026 dollars). "Before" rows are t3 (`s15_t3_family_glitch_20261126_202654.csv`) and t7c cf2 (static).

| Path | Uninsured | Nongroup | Employer | Medicaid/CHIP | Outlay $B/yr |
|---|---|---|---|---|---|
| CBO 58313 | -0.4 | +0.9 | -0.6 | +0.1 | 5.08 (FY26-32 avg; 4.6 in FY26) |
| t3, segment OFF, static | -0.865 | +1.14 | -0.748 | +0.471 | 9.28 |
| t3, segment OFF, household-only | -0.855 | +1.10 | -0.717 | +0.475 | 10.34 |
| t3, segment OFF, permanent offers | -0.837 | +1.12 | -0.768 | +0.482 | 10.31 |
| t7c cf2 (post-hoc intercepts), static | -0.325 | +0.911 | -0.997 | +0.410 | 7.28 |
| **t8c, segment ON, static** | **-0.296** | **+0.895** | -0.977 | +0.379 | **7.23** |
| **t8c, segment ON, household-only** | -0.335 | +0.978 | -1.021 | +0.379 | 6.46 |
| **t8c, segment ON, permanent offers** | -0.302 | +1.011 | -1.097 | +0.387 | **6.47** (offers lost 0.10M) |

The jointly calibrated version reproduces t7c's post-hoc counterfactual (static outlay 7.23 vs 7.28; uninsured -0.30 vs -0.33), as it should. Household-only and offers rows were not run in t7c.

Segment fit among the 3.08M newly eligible (static, M persons; `s15_t8c_seg_fit_mode1_*.csv`):

| Type | Observed | Base pred, OFF (t7c) | Base pred, ON | Scenario pred, ON |
|---|---|---|---|---|
| Employer | 2.56 | 1.12 | 2.25 | 1.64 |
| Marketplace + outside | 0.01 | 0.37 | 0.18 | 1.08 |
| Uninsured | 0.51 | 1.60 | 0.65 | 0.36 |

Differences against CBO, explained:
* **Uninsured -0.30 to -0.34 vs -0.4**: now within the CBO neighborhood (was -0.84, 2.1x). Nongroup +0.90 to +1.01 vs +0.9: matches (was +1.12). Established by the run.
* **Employer -1.0 to -1.1 vs -0.6**: now 1.7-1.8x too large (was -0.75, 1.25x). The segment shifter raises the base employer share of the exposed to 2.25M, so more people have employer coverage to lose when the family plan becomes unaffordable relative to the marketplace. The recalibration moves the uninsured miss into an employer miss (conjecture, consistent with t7c's finding for cf2: the offer-holders' alternatives SM1/SM2 and the family-plan exits are still too attractive).
* **Medicaid/CHIP +0.38-0.39 vs +0.1**: still 4x. The mechanism (pub kids move ESI to MCD with probability 1 when the family leaves the employer plan) is untouched; the segment MCD intercept helps only slightly (0.47 to 0.38).
* **Outlay 6.47 vs 5.08 (FY26-32 steady-state), 1.27x; vs FY2026 4.6, 1.4x**: was 10.3, 2.0x. Per net nongroup enrollee about $6.4k (6.47 / 1.01) against CBO's about $5.6k: 1.14x. (Before, $9.2k, 1.64x.) The remaining gap is within the unverified price-vintage factor t7c flagged (1.2-1.38 for 2022 vs 2026 premiums). Not a revenue offset (not modeled): employer -1.1M at CBO's about $1.7k per person would add about $1.9B, so the deficit effect is about $8.4B vs CBO's about $3.4B.
* The mode 1 caveat of t7c section 2c still stands (reporters keep the credit in the "glitch" baseline, so this is a response-of-non-takers test, not a full replication).

## 3. (c) Effect on held-out scores and on base R0

`validation/validate.R` (S.3385 / H.R.1834 extension, 2028; the 60437 numbers in validate.R are the S.3385 targets). All four runs at the same parameters, OFF vs ON. Logs `s15_t8c_validate_seg{0,1}_{1,temp}.log`.

| | CBO | Perm offers, OFF | Perm offers, ON | Temp offers, OFF | Temp offers, ON |
|---|---|---|---|---|---|
| Insured (M) | +4.0 | 3.41 | **3.08** | 4.04 | **3.71** |
| Marketplace | +6.2 | 6.60 | 6.68 | 5.96 | 5.97 |
| Medicaid/CHIP | +0.4 | 0.50 | 0.50 | 0.41 | 0.41 |
| Outside marketplace | -0.5 | -0.19 | -0.12 | -0.23 | -0.16 |
| Employer | -2.1 | -3.50 | **-3.99** | -2.10 | **-2.51** |
| Benchmark premium % | -9.0 | -4.87 | -5.19 | -5.57 | -5.99 |
| Offers lost (M of 107.8) | | 2.70 | 2.86 | 1.07 | 1.13 |
| Base R0 (target 1.03) | | 1.035 | **1.026** | 1.035 | 1.026 |
| Corr. with CMS OEP 2025-26 changes | | 0.35 | 0.36 | 0.41 | 0.44 |

* **The segment calibration worsens the enhanced-credit scores**: the temporary-offers score, which the current defaults fit well (insured +4.04 vs 4.0, employer -2.10 vs -2.1), moves to insured +3.71 and employer -2.51; the permanent run's employer miss grows from -1.4 to -1.9 beyond CBO. Mechanism (conjecture): with large ESI intercepts on 7.4M exposed persons the base predicts more employer people, and cheap marketplace credits then pull more of them out (more employer loss, not more uninsured reduction).
* **Base R0 1.035 to 1.026**: both within 0.005 of the insurers' 2024 target of 1.03 but on opposite sides. Whether it needs a refit of beta/theta/kappa: yes, probably (the held-out temp score had been tuned jointly with R0 and moves by 0.3-0.4M); I did not refit and did not change any default. A refit would have to be done with the switch on and re-scored on all held-out targets; not run here.
* Marketplace base-year share by income and the OEP correlation barely move (0.41 to 0.44).

## 4. (d) Medicaid issue

* Tested: `HISIM_FAM_MCDKEEP=1`, **failed to run to completion**. The existing calibrator does not converge within about 30 minutes on it (fix-world `setup_families` alone, run 07:29 to 08:00, killed; the first attempt, 06:46 to 06:58, was also killed). Profile (`s15_t8c_profile_mcdkeep.log`, fix rule, maxit 600): max |log ratio| 1.1e-1 at iteration 50, 1.5e-2 at 150, 6.4e-3 at 250, 2.4e-3 at 500, and the MCD cells carry all of it (MCD 2.4e-3, ESI 4.9e-5): the MCD cell contraction becomes sublinear because the pub-kid MCD share in some cells approaches 1 (the `pmax(1 - share, 0.05)` floor cuts the step), the same pathology as t7c's failed full-cell-dimension attempt. So it is not a "one-line change" in practice; it needs a calibrator change (e.g. an accelerated or Newton step for saturated cells) which I did not make. The switch is left in the code, default off, documented as non-converging.
* No Medicaid number from this treatment. The other cheap channel, the segment MCD intercept, moved Medicaid only from +0.47 to +0.38 to +0.39 (CBO +0.1). Recommendation (conjecture, not tested): the fix has to act on the alternatives (t7c fix (a): forbid EF/ECD for pub-kid HIUs unless observed) rather than on the targets.

## 5. Decisions and changes in empirical meaning (flagged)

1. Segment definition = HIU has a member credit-eligible under the 2023 rule but not under the glitch rule, and targets are observed ESI and MCD counts in that segment. **Changes empirical meaning when ON**: it adds two parameters conditioned on the very policy margin being scored and fits them to observed coverage in a segment defined by the policy rule; the enhanced-credit scores then change (section 3), so ON is an analysis variant, not a candidate default without a refit and re-validation. DECIDED (AI, delegated): damping 0.5 (undamped 0.25 in t7c oscillated; 0.5 converged in 557 iterations), ESI and MCD types only (as in t7c cf2), intercepts rather than a segment cell dimension (the cell dimension did not converge in t7c).
2. The flag is the same under any calibration rule (computed under both rules), so the same shifter definition applies to the base file's fix-calibrated world; the scenario runs reuse the base shifters (policy changes eligibility, not the shifters).
3. Run mode 1 only, no mode 2 (rejected in t3) and no reverse-direction sensitivity (t7c already has rev).
4. MCDKEEP: left in, default off, flagged non-converging (section 4); changes empirical meaning if it ever runs (alters observed targets).
5. Cost comparator: FY2026-32 steady-state $5.08B (t7c).

## 6. Runs (all `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, project root; machine shared with other agents)

| # | Command | Time | Wall | Avoidable? |
|---|---|---|---|---|
| 1 | `check_defaults_identity.R <git archive HEAD copy> new` | 06:23-06:27 | 3.6 min | No (result IDENTICAL, `s15_t8c_identity.log`) |
| 2 | `t8c_seg_profile.R` HISIM_FAM_SEGMENT=1, rule 1 | about 06:29-06:31 | about 1.5 min | No |
| 3 | `t8c_family_glitch.R` segment ON, mode 1 | 06:28:56-06:34:36 | 5.7 min | No |
| 4 | `validate.R` x4 (seg ON/OFF x offers 1/temp), one script | 06:34:50-06:46:05 | 11 min | No |
| 5 | `t8c_family_glitch.R` MCDKEEP=1 (seg ON), first launch | 06:46-killed about 07:08 | about 22 min | **Yes**: no convergence guard on wall time; also leaked an orphan R process (two R processes of mine ran together about 07:00-07:09 because of two launches, a rule violation; both killed) |
| 6 | `t8c_seg_profile.R` MCDKEEP=1, rule 0, maxit 600 | about 07:11-07:17 | about 6 min | Partly (diagnostic) |
| 7 | `t8c_family_glitch.R` MCDKEEP=1 (seg ON), second launch | 07:29:41-killed 08:00 | 30 min | **Yes**: should have stopped on the profile result of run 6 |
| 8 | `test_core.R` | 08:00 | seconds, all passed | No |

Two launches earlier in the 06:58-07:17 window used `setsid`, which does not exist on this macOS, so they never started (no cost, no output).

## 7. Files

Changed (all additive, default OFF, identity verified): `choice_model/R/00_params.R` (fields fam_segment, fam_segment_damp, fam_segment_types, fam_mcd_keep), `choice_model/R/09_family_calibrate.R` (`fm_glitch_exposed`, segment intercepts in `calibrate_member_shifters`, `cal$segment`), `choice_model/R/07_family_data.R` (one `fcase` clause, `obs_type`).
New: `choice_model/analysis/t8c_family_glitch.R`, `t8c_seg_profile.R`. Outputs `choice_model/output/`: `s15_t8c_family_glitch_20261127_062856.csv`, `s15_t8c_seg_fit_mode1_*.csv`, `s15_t8c_validate_seg{0,1}_{1,temp}.log` (plus the stamped validation CSVs validate.R writes), `s15_t8c_identity.log`, `s15_t8c_test_core.log`, `s15_t8c_profile.log`, `s15_t8c_profile_mcdkeep.log`, `s15_t8c_glitch_progress.txt` (overwritten by the aborted MCDKEEP run; the completed run's log is `s15_t8c_glitch_seg_run.log`).

Reproduce:
```
HISIM_FAM_SEGMENT=1 T8C_MODES=1 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t8c_family_glitch.R   # about 6 min
HISIM_FAM_SEGMENT=1 HISIM_OFFERS=1 OMP_NUM_THREADS=1 Rscript choice_model/validation/validate.R                             # and HISIM_OFFERS=temp; about 3 min each
HISIM_FAM_SEGMENT=1 OMP_NUM_THREADS=1 Rscript choice_model/analysis/t8c_seg_profile.R                                      # convergence trace
```

## 8. Still open

* A refit of beta/theta/kappa with the segment switch on (R0 moves 1.035 to 1.026; held-out temp score worsens) and a decision whether the segment switch is worth carrying as a default; it fixes the glitch-fix test (uninsured, nongroup, cost) and hurts the enhanced-credit test (employer, insured).
* Employer response -1.0 to -1.1M vs CBO -0.6M and Medicaid +0.38M vs +0.1M are still unexplained after the segment recalibration; t7c fix (a) (EF/ECD unavailable for pub-kid HIUs) is the next test. MCDKEEP needs a faster calibrator for saturated MCD cells first.
* Price-vintage factor (2022 vs 2026 benchmark premiums) still unverified.
