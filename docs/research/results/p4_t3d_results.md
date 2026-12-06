# T3d results: dual-coverage alternative ECD1/ECD2 (2026-11-29)

Judged against `p4_t3d_design.md`: v3 pre-registration, addendum 1, addendum 2, addendum 2b. Branch `p4-t3d`, nothing merged. Default OFF path bit-identity: to be confirmed by the gate chain now running (not yet confirmed). Logs: `p4_t3d_arms_2026-11-29.log`, `p4_t3d_soft_2026-11-29.log`, `test_ecd_shifter_2026-11-29.log`, `p4_t3d_test_2026-11-29.log`. Per-arm rds files are on disk and not committed.

## Verdict (plain)

**D37a is NOT closed.** It stays OPEN.

- The graded arm is arm 4 (option B, D child enters the shifter as MCD). B as specified and B' (consistent Newton step, addendum 2) both failed to converge, so B.1 and B.2 are NOT EVALUABLE. The pre-registration says D37a is judged from arm 4 (or B' after a declared solver fix) only.
- Option A (arm 3, covariate EPO constant) passes its own two allocation tests (A.1, A.2). It is not the graded arm, and A.2 is partly fitted (see below), so this is not evidence that D37a is closed.
- The soft checks do not rescue it: arm 3 S1 is 83.1% (no effect), S2 is PARTIAL.
- No further solver fix is authorized (lead decision: STOP on B, no new addendum now).

## Arms

| Arm | Spec | Converged | g_dual | g_epo | Obs. on ECD (HIUs) | Iter. | Time |
|---|---|---|---|---|---|---|---|
| 0 OFF | none | yes | n/a | n/a | 0 | 688 | 1.2 min |
| 1 g_dual | pooled dual term | yes | -289.337 | n/a | 854 | 690 | 1.3 min |
| 2 segment (FIT CHECK, circular) | S_M EPO constant | yes | -189.616 | 3696.310 | 854 | 615 | 1.2 min |
| 3 covariate (A) | S_C EPO constant | yes | -137.409 | 3156.003 | 854 | 602 | 1.2 min |
| 4 B (dtype mcd, as specified) | none fitted on a segment | NO, 20000 it, max abs log ratio 4.25e-02 | n/a | n/a | n/a | 20000 | 30.3 min |
| 5 B' (mcd + consistent Newton step) | as arm 4 | NO, same 4.25e-02 | n/a | n/a | n/a | 20000 | 33.0 min |

g units: dollar-equivalent units, not utils (the Newton step divides by beta, `09_family_calibrate.R:226,239`). At beta 1.05e-3, g_dual -289 is about -0.3 utils per D person, which is not large. The sizes in the soft script (arm 1 -304.3, arm 3 -172.2, g_epo 2942) differ from the arms script because the soft script calibrates under glitch mode 1, a different base; the signs agree.

### Sign of g_dual: NEGATIVE (contrary to the v1/v2 expectation of positive)

Aggregate D persons (M), arms log:

| Arm | D target (fitted) | D predicted | D under observed alternatives |
|---|---|---|---|
| 0 OFF | n/a | 4.738 | 0.000 |
| 1, 2, 3 | 3.839 | 3.839 | 3.839 |

OFF predicts 4.738M D persons. The 3.839M target is the D count under the observed allocation WITH the tie-break (observed alternatives assigned to ECD1 by observed dual child); it is not an OFF quantity (OFF D under its own observed alternatives is 0.000, no tie-break). So the comparison is OFF prediction against the tie-break observed allocation, about 0.9M too many. The pooled g_dual therefore has to pull D mass down, so it is negative. The v1/v2 text expected a positive sign; v3 had already withdrawn that expectation (sign unknown, printed). Read: the OFF model over-supplies dual coverage in aggregate, not too little. This is a finding about the OFF model, independent of the B failure.

## Criteria

**A.1** (addendum 1: ratio P(ECD1 | mcd_only) / P(ECD1 | dual_obs) lower in arm 3 than arm 0): arm 3 0.642 < arm 0 0.775 -> **PASS**. (Components: mcd_only 0.287 -> 0.197; dual_obs 0.370 -> 0.307.) In dual_obs, P(ECD1) moved AWAY from the observed value (observed 0.718; predicted 0.370 at OFF, 0.307 in arm 3). A.1 passes by shrinking ECD1 everywhere, not by placing it on the observed duals.

**A.2** (|pred - obs| EPO gap smaller than OFF in each subgroup): mcd_only 0.0882 vs 0.449, dual_obs 0.1136 vs 0.150 -> **PASS**. Largely mechanical given the pooled fit: arm 3 fits one EPO constant on all of S_C, and both subgroups under-predict EPO at OFF, so raising EPO pooled shrinks both gaps. dual_obs overshoots (predicted 0.367 vs observed 0.253); its margin is 0.150 -> 0.114.

**B.1 / B.2:** arm 4: NOT EVALUABLE (did not converge, 4.25e-02 after 20000 iterations). Arm 5 (B', "after a declared solver fix"): NOT EVALUABLE, same residual. Nothing was tuned (damping stays 0.5).

### Non-convergence diagnostic (pre-declared in addendum 2b)

MCD log residual by cell, iterations 19999 -> 20000, identical for arm 4 and arm 5:

| Cell | Residual (both iterations) |
|---|---|
| f_250_400, a_31_50 | +4.25e-02 |
| f_250_400, a_51p | +2.27e-02 |
| f_gt400, a_31_50 | +2.25e-02 |
| f_gt400, a_51p | +3.75e-02 |
| all 11 other cells | 0.00 |

No sign flip, so it is not a 2-cycle. The residual does not move between iterations. The residual is positive (log target above log prediction): the model under-predicts MCD persons in these four cells and cannot be pushed up. Per-type step damping addresses oscillation, so it would not help; the lead stopped on B.

**Reading (reviewer): the target IS reachable; the B specification does not identify it.**

- The MCD target is reachable: arms 1 to 3 hit the same reporting-type targets (`09_family_calibrate.R:152-154`).
- Under B the shifter features are (ESI minus D) by cell, (MCD plus D) by cell and one pooled g times D. They do not span the moments being matched: ESI by cell including D, MCD by cell excluding D, and total D. So pred = target is not a score (first-order) condition of anything the B shifter can reach, and the system need not have a solution. Non-convergence is then an identification failure, not a solver problem, and not a damping problem.
- The only non-tuning fix, g per fpl x age cell, makes B an exact reparameterization of arm 1 with cell-level g. B would then have no identified content beyond arm 1 and could not close D37a in any form. A cell-level-g arm 1 would be a NEW design that needs its own pre-registration (arm 1 S1 has already been seen).
- UNVERIFIED (prediction only): in the four stuck cells, `delta_MCD` and g diverge roughly linearly in opposite directions across iterations. To check at the next R run: print `cal$delta$MCD` for those cells and g at iterations 10000 and 20000.

## Soft checks (S1 to S3), thresholds from design v3 section 5

S1 = ECD share of the family-glitch Medicaid gain (improves at <=60%, no effect at >=80%). S2 = model-count glitch Medicaid change (improves at <=0.30M, no effect at >=0.42M; CBO about +0.1M). Judged from arm 4 only; arm 4/5 did not calibrate (3.07e-02 in the soft base), so S1/S2 are not gradable for them. S3 not run (`--s3` not passed). OFF reproduces +0.4712M and 89.4%.

| Arm | S1 | S1 reading | S2 (M) | S2 reading |
|---|---|---|---|---|
| 0 OFF | 89.4% | no effect | +0.471 | no effect |
| 1 g_dual | 79.4% | PARTIAL | +0.485 | no effect |
| 3 covariate (A) | 83.1% | no effect | +0.316 | PARTIAL |
| 4 B, 5 B' | FAILED | not gradable | FAILED | not gradable |

Reported, not graded as closing: A moves the Medicaid change from +0.471M to +0.316M, toward CBO's +0.1M, but the ECD share of the gain (S1) barely moves (89% to 83%), so the type-count artifact is still where the Medicaid gain is coming from. S2 is supportive at best, never decisive (design rule).

## What this means for the kids module

- ECD1 remains an uncalibrated by-product of the type-count shifter. Option A reduces it and aligns EPO shares by subgroup, but it is not validated against the graded criteria and the family-glitch gain still sits 83% in ECD outflows.
- Any kids score that depends on ECD1 / ECD2 behaviour (family-glitch Medicaid gain, ePTC family gain) must bracket ECD1 ON (option A, `fam_ecd_shifter = TRUE`, `fam_ecd_epo = "covariate"`) and OFF, or wait until D37a is closed. Do not report a single ON or OFF number as the kids answer.
- The remaining open questions are the base-file dual imputation (D37b v5, a fixed-seed random draw within strata, kept separate) and the identification problem in option B.

## Test-scope change (not a criterion change)

`test_ecd_shifter.R` Part 2 now runs OFF identity and arm A only. The B and B' calibrations were removed from the gate test (they cost about 30 min each and do not converge); their results are in the arms log. The criteria, thresholds and the A.1/A.2 definitions are unchanged. Commit 97a300a; test sha256 f5971631c4d9f1444762a4380fcdf705dcd8feb678586b9ce3e9ccee70ac163c.

## Provenance

Base main 3e43559; code 19fb918; addenda a6357ed; test change 97a300a. The `test_ecd_shifter_2026-11-29.log` and `p4_t3d_test_2026-11-29.log` come from the earlier test version that halted at B'; they are kept as the record, and the new test is not yet run.
