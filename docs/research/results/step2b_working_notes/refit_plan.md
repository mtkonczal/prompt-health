# D72 joint refit under fam_tau_scale = "member": procedure record, plan, re-baseline list
Programmer, 2026-12-06. No fitting run made. Sources are cited inline.

## 1. The D17/D19 procedure as recorded

**Records**
- docs/archive/logs/choice_model_lab_notebook_s1_p3.md:
  - "Joint refit and new defaults (session 11)", line 989.
  - "Medicaid and off-exchange fixes (session 14)", line 1354.
- DECISIONS.md D17, D19.
- PROGRESS_PLAN_v1 D19 (line 463).
- D40 (diluted-average caveat).
- choice_model/README now points to the archive (the section moved there).

**Fitting rule (D17, reused verbatim for D19, lab notebook line 1364)**
- `un_debt_theta` to R0 = 1.035 (insurers' 2024 loss ratio 1.03; band 1.03-1.04). R0 hardly depends on beta.
- `beta` and the permanent `offer_kappa` jointly to CBO 60437 (permanent extension): insured +3.4M and employer -3.5M.
- `offer_kappa_temp` to S.3385's employer change -2.1M.
- Not fitted:
  - **S.3385 insured +4.0M is a HELD-OUT check, not a target** (D17: "S.3385's insured (+4.0M) is then a held-out check, and it is hit (+4.03M)"). The Conductor's list names it as a target; I propose keeping it held out, as in D17. Owner or Conductor to confirm.
  - CBO 61734 steady state (3.5-3.7M) was "not targeted separately". 60437 marketplace +6.9, Medicaid +0.5 and outside -0.5 are held out.
  - Benchmark premiums (-7.6%) are held out.
- So: 4 parameters, 4 targets (R0 1.035; perm insured +3.4; perm employer -3.5; temp employer -2.1).

**Scripts** (both use the legacy shim `cm_params_from_env()` and setup_singles / setup_families / eo_scenario directly, not calibrate_baseline / score_policy):
- choice_model/analysis/fit_joint.R ("pairs" mode in D19): household-only (no offers). For each (beta, theta) it recalibrates singles and families, solves R0, and solves the ePTC premium loop. Grid or explicit pairs, run with 3 parallel workers (`mclapply`).
- choice_model/analysis/fit_offers.R "fit": at fixed beta and theta (`HISIM_FIT_BETA` / `HISIM_FIT_THETA`), solves kappa by `uniroot` on log kappa. Target employer -3.5 (an argument), bracket default [5e-5, 2e-3], `tol = 0.02` in log kappa (about 2% in kappa, about 0.02-0.05M in employer), `extendInt = "downX"`. eo_scenario uses 2 passes. Temporary kappa: the same script with the temp target -2.1 (logs `output/fit_offers_progress_s12_{perm,temp}.txt`).

**Search as done**
- Session 11: a small (beta, theta) grid, then a kappa fit at the chosen pair, with kappa log-linearly interpolated between swept points ("fit precision about 1%"), then validated by `validate.R` runs.
- Session 14: theta moved 0.027 to 0.030 to restore R0 1.035; beta was kept at 1.05e-3 because insured stayed on target (+3.41); kappa refit perm 2.45e-4, temp 9.75e-5.
- Achieved: R0 1.035, insured +3.41, employer -3.50 (perm); employer -2.10, insured +4.04 (temp).

**Tolerances (implicit in the record)**
- R0 reported to 3 decimals (1.035).
- Employer within 0.01M (-3.50 / -3.51; -2.09 / -2.10).
- Insured within 0.01-0.03M.
- kappa about 1-2%.

**Runtime as recorded**
- Session 11 about 65 min of script waits (overlapped).
- Session 12 kappa refits 9.5 min each.
- Session 14 about 58 min of waits.
- Today's single-process timings on this machine (Step 2c log): v4 + s14 calibration about 50 s; permanent ePTC score with offers about 35-40 s.

## 2. Base and presets
- **Base file v4 + preset s14** (the D19 default: 2019 form, real plans, silver loading, M4 + O4, spend_scale 1/1.1253, offers "perm" / "temp" on the enhanced schedule, current-law 2026 base). Temp uses the same enhanced schedule with `offers = list(mode = "temp")`, as in validate.R and the Step 2 runner.
- **p2:** legacy preset, its own parameters (beta 6.5e-4, theta 0.08, kappa 1.879e-4 / 7e-5). Not refit and not involved. Proposal: p2 keeps fam_tau_scale "hiu" so ident_legacy stays IDENTICAL.
- **p4:** inherits s14's beta, theta, kappa (test_params.R:73 asserts equality). It was never fit separately; under D72 it inherits the refit values. Not part of the fit.
- **Config A** (`config/configA.R`, session 15d): its own beta, theta, kappa fitted under "hiu"; it becomes stale under member. Flag only.
- Current-code reference point (Step 2c, S = hiu, v4 + s14 E1): R0 1.0348, insured +3.44 (dUN -3.443), employer -3.51. This differs slightly from D19's +3.41 because of later code fixes (D66 statutory fixes).
- Member start point (Step 2c "member", E1): R0 1.0427, insured +3.47, employer -4.70, offers lost 3.83M.

## 3. Proposed fit plan (to pre-register; not run)
New script `choice_model/analysis/fit_d72_member.R`. It uses calibrate_baseline + score_policy (the engine the headlines use, not the legacy setup path), one R process, thread-pinned. prm = cm_params("s14", fam_tau_scale = "member", beta, un_debt_theta, offer_kappa, offer_kappa_temp).

**Step 0, reproduction (about 3 min)**
- Under "hiu" at the D19 values, reproduce Step 2c S E1 (R0 1.0348, employer -3.513, dUN -3.443) and the temp row (Step 2 A1 temp: employer and insured as stored). Stop on mismatch (1e-6).
- Under "member" at D19 values, reproduce Step 2c member E1.

**Nested search, sequential (as D17 / D19)**
- **Inner A, theta given beta: R0 = 1.035.** Calibration only (about 50 s per point).
  - Secant in theta from theta0 = 0.030, using R0(theta) about linear with slope about 2.0 per unit (D19: +0.003 theta gives +0.006 R0). First step to about 0.026.
  - Tolerance |R0 - 1.035| <= 2e-4. Budget 6 calibrations.
- **Inner B, kappa_perm given beta and theta: employer = -3.50.** Reuses the calibrated base (about 40 s per point).
  - Secant in log kappa from kappa0 = 2.45e-4 x (3.5 / 4.70) = 1.82e-4.
  - Tolerance |employer + 3.50| <= 0.01M. Budget 8 scores.
- **Outer, beta: insured (perm, with offers) = +3.40.**
  - Secant in log beta from 1.05e-3. Second point 1.05e-3 x (3.40 / insured(first)), capped at a 10% step. Each outer point reruns A and B (about 6-8 min).
  - Tolerance |insured - 3.40| <= 0.02M. Budget 5 outer points.
- **Final, kappa_temp at the final (beta, theta): employer temp = -2.10.**
  - Secant in log kappa from 9.75e-5 x (kappa_perm_new / 2.45e-4).
  - Tolerance 0.01M. Budget 8 scores.
- **Confirmation (about 3 min):** one fresh calibration at the final four values, scoring perm and temp. All four targets must hold within tolerance in that run. Report the full scorecard: insured, marketplace, Medicaid (both counts), outside, employer, offers lost, benchmark %, dPTC, net federal, plus held-out S.3385 insured, 61734, 60437 composition. Show it beside the current default (hiu, D19 values), old vs new.
- **Expected wall time:** about 30-45 min (3-4 outer points). Hard cap 90 min.

**Stop rules (stop and report, no silent continuation)**
- Any calibration or premium loop fails to converge, or a convergence / NaN / bracket warning appears (as the MediKids batch guard).
- A parameter leaves its plausible box: beta [7e-4, 1.4e-3], theta [0.005, 0.06], kappa_perm [5e-5, 5e-4], kappa_temp [2e-5, 3e-4].
- A target response is non-monotone across successive points (secant step of the wrong sign twice in a row).
- Budget exhausted without convergence. Report the best point and the remaining gap.
- Step 0 reproduction fails.

**Notes for the pre-registration**
- The D40 caveat (the 60437 targets are diluted 10-year averages) is disclosed and unchanged.
- No other parameter is refit (spend_scale, rho, tier_share_target, etc. fixed).
- Expected direction, from the member start point:
  - theta falls (R0 1.043 to 1.035; about 0.026).
  - kappa_perm falls about 25% (employer -4.70 to -3.50; about 1.8e-4).
  - kappa_temp falls by a similar share (about 7.3e-5).
  - beta moves little. Insured +3.47 at the start, but lower kappa and theta shift it; direction uncertain, magnitude likely within 5%.

## 4. Re-baselining when defaults flip (after the refit results)

**Design choice to make first (recommended):**
- Add a NEW preset (e.g. "d72") as the default and KEEP "s14" as a frozen legacy preset (s14 = D19 values + "hiu"), like p2.
- Then cm_params("s14") stays bit-identical, ident_new can keep checking s14, and a new fixture covers d72. This also keeps tests/reference/aa74f84 comparisons meaningful.
- If s14 itself is redefined instead, every item below breaks.

**Must re-baseline or update**
1. `choice_model/tests/fixtures/defaults_new.rds` (ident_new, check_defaults_identity.R "new" = preset s14). With a new preset: keep it, and add `defaults_d72.rds` plus a third identity step in run_gates.sh. If s14 is redefined: regenerate it.
2. `choice_model/tests/fixtures/proj_2027_2028_baseline.csv` and `proj_2027_switches.csv` (projid, check_projection_identity.R, s14 defaults): regenerate under the new default, or keep them for s14 and add d72 fixtures.
3. `choice_model/tests/reference/a6a3986/R` (GATES_MODE=live reference code for ident_* and projid): live mode compares this code against the reference code under the same config. For the new default it needs a new reference snapshot at the refit commit, or live mode stays on s14 / p2 only.
4. `choice_model/tests/test_params.R`:
   - Line 61: same_fields(cm_params(), ref aa74f84) fails on beta, un_debt_theta, offer_kappa, offer_kappa_temp if the default changes. Compare cm_params("s14") instead, or add an explicit changed-fields list.
   - Line 67: s14 anchors.
   - Line 69: identical(cm_params("s14"), cm_params()).
   - Lines 73-74: p4 inherits the defaults' beta, theta, kappa (decide whether p4 follows d72).
   - Add d72 anchors.
   - aa74f84 stays the frozen snapshot (D66), unchanged.
5. `choice_model/tests/test_scenario_state.R:195`: perm-offer PTC snapshot 50.246B / 37.307B (D66 values) under the default. New values under the new default.
6. `choice_model/tests/test_tau_norm.R`:
   - The "defaults: fam_tau_scale hiu" check.
   - The "default family calibration has no tau_scale element" check.
   - Both become checks on s14 (or are flipped).
7. **BLOCKER, `mbi_on` with "member" is refused** (00_params.R validation; 26_medicare_buyin.R builds its own family shifter change dsh with no tau term). With member as the default, every MBI scenario errors: tests/test_medicare_buyin.R (in gates) and the MBI analysis runners. Before the flip, either:
   - (a) extend 26_medicare_buyin.R so moved members also carry tau x (change in nongroup member count) on tiered columns (a model change, needs its own test); or
   - (b) MBI runs pin fam_tau_scale = "hiu" explicitly (an inconsistent spec, flagged).
   - Recommend (a), scoped before the flip.

**Audit after the flip** (run gates on a branch with the flipped default and list failures; I expect these to pass because they compare ON vs OFF within a run or test pure functions):
- test_p4_preset, test_offer_two_way, test_ecd_shifter (its target-hit checks are tolerance-based and re-solve), test_p5_mbk, test_p5_mbk_b, test_p5_kids, test_p5_medikids, test_hom_key, test_homogeneity (eval identity), test_switches, test_displaced_income, test_esi_passthrough, test_fam_cell_pool.
- test_p5_nondep_scenario.R:65-66 asserts a parent tally 8.054 / 6.052 / ... to 5e-4. Likely data-driven, but verify.
- Not in gates but may carry s14 numbers: test_core.R, test_ledger.R, test_p5_fmap100.R, test_transition.R, test_generosity*.R, check_mbk_stageb_identity*.R, check_off_identity_s2/s3.R.

**Docs and config, not tests:** choice_model/config/s14.R (header comment says s14 = default), choice_model/README defaults, PROJECT_STATE.md, DECISIONS D72 follow-up row.

**Out of scope (historical, left as is):** analysis runners with EXPECT_HASH guards (p5_medikids_stage1_batch.R) will refuse to run. They are records of past runs.
