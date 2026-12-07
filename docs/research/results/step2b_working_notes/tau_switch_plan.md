# Tau switches: code done (uncommitted), plan and runtimes

## Code (default OFF; bit-identical default path by construction)
- 00_params.R: tau_norm = "S" ("S" | "B" | "sum0"), fam_tau_scale = "hiu" ("hiu" | "member"); validated. "member" with mbi_on = TRUE is refused, because 26_medicare_buyin.R builds its own family shifter change (dsh) with no tau term.
- 05_calibrate.R: new cm_tau_normalize(tau, prm). Default branch is the old expression tau - tau[["S"]]; "B" gives tau - tau[["B"]]; "sum0" gives tau - sum(s * tau) / sum(s), with s = tier_share_target. Used at the old line 99 and at 09:324.
- 09_family_calibrate.R:
  - fm_apply_shifters(..., tau_scale = "hiu"): "member" multiplies tau by tcN$MKT[, a] on m*/SM* and by tcN$OFF[, a] on o*.
  - The in-loop shift_fast is changed the same way.
  - The tier Newton step under "member" is divided by nbar_tau, the observed mean MKT member count among HIUs with any MKT member. It is one scalar, because tau is national.
  - cal$tau_scale = "member" is stored only when on.
  - New helper fm_tau_scale_of(cal).
- Every fm_apply_shifters caller now passes tau_scale = fm_tau_scale_of(cal):
  - 16_scenario.R:135 (base identity check)
  - 16_scenario.R:333 (scenario states)
  - 21_kids_family_alt.R:47 (MediKids mBk)
  - 11_employer_offers.R:384 (two-way gain universe)
- No change needed:
  - Offer evaluation (eo_f_eval) and V0 drop states use F$cal$shift, and offer drops change availability, not member counts.
  - The projection fast path (13_projection.R:220) adds c * N per type on top of the stored shift.
  - Singles everywhere use cm_shift_matrix with the stored tau.
  - 25_public_option_struct.R is singles only.
  - 06_gnl.R calibrate_shifters has its own silver normalization but no callers; left untouched.
- test_params.R: tau_norm and fam_tau_scale added to new_fields.
- choice_model/tests/test_tau_norm.R (new, added to run_gates.sh after test_oep_trim_realloc). 20 checks, ALL PASS, 108 s:
  - Defaults are identical to the old expressions.
  - Singles algebra: tau + c with MKT/OFF delta - c gives the same shifter matrix (max diff 9.1e-13).
  - Singles live (v4, s14): B and sum0 calibrations match S base probabilities (max dP 1.1e-7 and 1.9e-8). They agree to the calibration tolerance (log ratio 1e-7), not to 1e-8; only the algebra holds to 1e-8.
  - Family member calibration converges; fm_apply_shifters(member) reproduces cal$shift.
  - Family tau on v4/s14: hiu B 3,665, G 2,112; member B 1,664, G 883 per member.
- test_params: All params tests passed.
- Full gates NOT run yet (needed before commit; about 42 min with the new test).

## Runners and runtimes (estimates from logged timings; not run)
- MediKids Stage 1: choice_model/analysis/p5_medikids_stage1_batch.R (prereg 2505827), base v4 + cm_params() (s14).
  - Headline arm P: modifier p5_medikids(age_lt = 19, undocumented = "include", lpr_bar = "override", credit = "enrolled_only"); new_mcd_rule base_cell; mk_family_alt TRUE; lambda 0.1; ECD OFF (cm_params()) and ECD A (fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "esi"). Statistics include total_cost_change_B and the fmap-adjusted headline.
  - That batch hard-refuses any change under choice_model/R (EXPECT_HASH plus a clean-tree check), so it cannot be reused as is. Plan: a new runner, choice_model/analysis/step2c_tau_size.R, that takes arm P's modifier, spec and statistic code from the batch file by parse/eval (as the Step 2b runner did for fpl400_decomp), with a reproduction check that the S default spec reproduces the saved Stage 1 P stats (stats_long.rds in choice_model/output/p5_medikids_stage1_batch_742c6a4_2026-11-30_120758).
  - Logged: base calibration 1.4 min (OFF) / 1.5 min (A); arm P 0.5 min; batch setup (modifiers, count gate) about 0.5 min.
- ePTC perm: the Step 2b runner arms. A3 (v5_notrim + p4) measured 104 s (calibration about 60 s plus score about 45 s). v4 + s14 (Step 2 A1) has no saved log; estimate about 2.2 min (s14 v4 calibration 1.4 min from the MediKids log, plus score about 0.8 min). Reproduction check against step2_d34_scorecard.csv rows A1_v4_s14 and A3_v5notrim_p4 under S default.

| per spec | minutes |
|---|---:|
| ePTC perm, v4 + s14 | ~2.2 |
| ePTC perm, A3 (v5_notrim + p4) | ~1.8 |
| MediKids P, ECD OFF (v4 + s14) | ~2.4 |
| MediKids P, ECD A | ~2.0 more |
| total per spec | ~6.4 (OFF only) / ~8.4 (with ECD A) |

4 specs {S default, B, sum0, member}: about 26 min (OFF only) or about 34 min (with ECD A). Risk: "member" may need more calibration iterations (the test's v4/s14 family calibration converged, within the 108 s total).
Reported per spec, against the S default: offers lost, dESI, dUN, dMKT, dPTC, net federal; MediKids P total_cost_change_B, the fmap headline and newly eligible coverage by type.
Expectation from the algebra: B and sum0 move singles not at all (within 1e-7) and families through (N - 1) x the tau shift. member removes the asymmetry.
