# MediKids Stage 2, Route S: base calibration results (2026-11-30)

Against `p5_medikids_stage2_design.md`: the Route S pre-registration and addendum 1. Branch `p5-stage2`, not merged, gates not run by me. Base calibrations only: no scenario, no ledger. Code: `c2c6fb4` (patch) and `a104788` (assertion scope fix); arms script `choice_model/analysis/p5_stage2_arms.R`. Logs: `test_p5_nondep_2026-11-30.log`, `p5_stage2_arms_2026-11-30.log`, `p5_stage2_offid_write_2026-11-30.log`, `p5_stage2_offid_compare_2026-11-30.log`.

## Verdict (updated after addendum 2; sections 1 to 5 are the first runs and stay on record)

- The base build is sound: OFF is bit-identical, every code-level assertion passes, the model hits every target, and the person weight is conserved.
- **First runs (sections 2 and 3):** pooled cells, E2 PASS (expected FAIL), E3 FAIL by 0.007, so cell_type became the headline; the three cell_type arms then STOPPED at the existence check (cell `all|OTHER`). That stop and its cause stay on record below.
- **Addendum 2 (option d, lead decision):** the 0.176M on-plan nondependents whose parent is observed on a non-family alternative stay HELD CONSTANT in every arm. Under (d) all four arms converge (section 6).
- **Headline (cell_type, oop 1):** converges in 111 iterations; E2 PASS (0.049); E3 PASS (0.307 against 0.15) but E3 is now PARTLY FITTED (in-sample), so it is not evidence about the model's behavior. Pooled A0d: E2 PASS (0.051), E3 FAIL (0.145).
- **PAR cost-sharing arms:** `delta_NDC` moves by about -824 (oop 0.5) and +930 (oop 1.5) on a mean of 3073; everything else in the base is unchanged; E2 FAILS at oop 0.5 (0.037). The claim that the cost-sharing assumption is "second order" is supported for the base fit and NOT tested for scenarios (section 6).

## 1. OFF identity and assertions

- **OFF bit-identity:** hashes written BEFORE the patch and compared AFTER: 8 of 8 equal (singles `d`, `cal`, `A0`, `V0`, `eval_both` singles and family probabilities, `R`, family shifter). `check_off_identity_s2.R`, `p5_stage2_offid_*_2026-11-30.log`.
- **Patch:** every edit matched exactly once on main `bce645f`; all patched files parse.
- **Assertions, before any iteration:** target == feature under the observed alternatives through `cm_group_pred` for EVERY group; per-cell existence (target > 0 and strictly inside the reachable weight); NDC target == on-plan weight; sub-row conservation. All pass in the pooled-cell run. Test: Part 1 28 ok, Part 2 38 ok, exit 0 (`test_p5_nondep_2026-11-30.log`).
- **One assertion bug fixed (not a criterion):** observed-alternative availability was checked on the silver column for every group and stopped the first Part 2 run. It is now checked at the group level and is a stop only for the new group NDC.
- **17 existing OFF rows, 0.0630M persons, have no available OFF alternative.** Existing behavior, not a new problem: off-exchange dominance removes the outside options AFTER the observed-choice forcing (`04_utility.R`, `cm_availability`), and the existing calibration works at the cell level. It is reported by the assertion code, not stopped.
- **Conservation (E4):** person weight modeled + held, OFF vs ON: 89.297M vs 89.297M; base rows are one per person (no split in the base).

## 2. Pooled-cell calibration (A0, the E1/E2/E3 run)

- **E1 fit:** NDC target 6.228M, predicted PAR mass 6.228M; five NDC cells (all in the age band `a_le30`); converged in 111 iterations; max |log ratio| 1.3e-09 (NDC), 3.1e-09 (MCD), 4.5e-09 (ESI), 8.7e-08 (MKT), 3.4e-08 (OFF). The 6.228M released on-plan nondependents (singles, no other hold, parent in the choice set) compare with the count gate's 8.054M on a parent's plan (1.412M parent outside the set, the rest in multiperson HIUs or held for other reasons).
- **Shifters** (dollar-equivalent units): `delta_NDC` by income cell: lt100 1756, 100-138 2054, 138-250 3547, 250-400 3944, gt400 5283; mean 3317, against mean `delta_ESI` 4149 and `delta_MCD` 2338. The NDC taste rises with income, as the ESI taste does.
- **Base enrollment (millions, predicted = observed):** UN 13.494, MCD 15.831, ESI 33.270, MKT 6.321, OFF 1.065, **PAR 6.228 (own line beside ESI)**.
- **Non-fitted checks** on 8.150M nondependents whose parent is observed on EF*/EPO*/ECD*:

| Check (addendum 1) | Predicted | Observed | Pass rule | Result |
|---|---|---|---|---|
| E2 age gap, 19-21 minus 22-25 | 0.770 - 0.720 = 0.050 | 0.774 - 0.686 = 0.088 | >= 0.044 | **PASS** |
| E3 parent-type gap, EF minus EPO | 0.757 - 0.614 = 0.143 | 0.753 - 0.449 = 0.304 | >= 0.15 | **FAIL (0.007 short)** |

- **E2 passed although the pre-registration expected a fail** (expected 0 to 3 points, got 5.0; the 19-21 level 0.770 is near observed, the 22-25 level 0.720 is 3.4 points above). Cells pool ages 19-30, so `delta_NDC` cannot differ by age within a cell; the gap must come from spending and income differences within the cell. That mechanism is NOT shown here (unverified).
- **E3 failed on the EPO side, not the EF side:** EF 0.757 matches the observed 0.753, but EPO is over-predicted by 0.165 (0.614 against 0.449). Consequence declared in addendum 1: the cell x parent type arm becomes the Stage 2 headline.

## 3. cell_type headline arm and the `sg_par_oop` arms: NOT EVALUABLE

All three arms (cell_type with PAR cost sharing 1, 0.5 and 1.5) stopped at the per-cell existence assertion, before any iteration, with the same message: `par: target not strictly inside the reachable range for group NDC, cell(s) all|OTHER`. Nothing was tuned.

**Why (code reading plus the earlier counts; the exact cell weight was not printed):** the `cell_type` key adds the parent's observed alternative type to the cell. I defined three types: EF, EPO_ECD, and OTHER (a parent observed on neither, such as UN, PUB, mB; `par_split`). In the base a nondependent not on the plan has the PAR option only if the parent is observed on a family alternative, so every row with type OTHER is an on-plan row (about 0.19M by the earlier count of on-plan nondependents with a parent observed elsewhere). That cell has too few observations and pools to `all|OTHER`, where every available person is observed on PAR: the target equals the reachable weight and the shifter would diverge. The assertion did what it is for.

The type OTHER is an implementation detail that the addendum did not specify (it names "EF vs EPO/ECD"). The movement of `delta_NDC`, E2 and E3 under `sg_par_oop` 0.5 and 1.5 ("second-order claim") is therefore NOT EVALUABLE; I did not run them with pooled cells because the instruction was to run them with the headline cells.

## 4. What this means for D58 and the kids module

- The Route S base build is usable as is for pooled cells. The headline (cell_type) is not yet calibrated, so there is no Stage 2 headline base calibration yet, and no E3 under cell_type (which would be partly fitted in any case: the target would be by cell x parent type, so the EF/EPO gap is in-sample).
- Nothing about the scenario step has changed: `score_policy` stops while `sg_par` is on; E5 is not run.
- Unidentified items (design section 5) unchanged. New: EPO parents' nondependents are over-predicted on the plan by 0.165 under pooled cells; the model cannot see why EPO parents' adult children are less often on the plan.

## 5. Decision needed (reported, not made)

The cell_type arm needs a rule for the type of the OTHER rows. Options, each a change to a pre-registered detail and therefore not made by me: (a) assign OTHER rows to the EF type (the "not EPO/ECD" side); (b) assign them to EPO_ECD; (c) give them the pooled key without a type (their own cells then pool to a cell with other rows only if one exists, so likely the same failure); (d) release the 0.19M OTHER rows' hold only in a pooled variant and keep them held in the headline. Recommendation: (a), because EF is the dominant type and EF's observed on-plan share is the one the model already fits; the effect on the 6.228M target is about 3 percent.

## 6. After addendum 2 (option d): release only on-plan nondependents whose parent is OBSERVED on EF*/EPO*/ECD*

Addendum 2 (design doc, written before these runs) answers the lead's question: in the first A0 the OTHER on-plan rows WERE modeled with PAR available and forced, a departure from addendum 1. Under (d): released on-plan nondependents 6.052M (old rule 6.228M); **the OTHER rows kept HELD CONSTANT: 0.176M (55 rows)**. Code: `par_release_flag` requires the parent's `obs_fam`; arms in `p5_stage2_arms_d_2026-11-30.log`. All four arms: assertions pass; the NDC target equals the predicted PAR mass (6.052M); the other groups' base enrollment is unchanged (UN 13.494, MCD 15.831, ESI 33.270, MKT 6.321, OFF 1.065 million). The 17 OFF rows (0.0630M) are reported as before.

**A0 side by side (pooled cells):**

| | Old A0 (parent in set) | A0d (option d) |
|---|---|---|
| NDC target = predicted PAR mass | 6.228M | 6.052M |
| iterations | 111 | 111 |
| delta_NDC lt100 / 100-138 / 138-250 / 250-400 / gt400 | 1756 / 2054 / 3547 / 3944 / 5283 | 1689 / 1901 / 3507 / 3922 / 5263 |
| by age 19-21 / 22-25 | 0.770 / 0.720 | 0.765 / 0.714 |
| E2 gap (rule >= 0.044) | 0.050 PASS | 0.051 PASS |
| by parent type EF / EPO | 0.757 / 0.614 | 0.751 / 0.606 |
| E3 gap (rule >= 0.15) | 0.143 FAIL | 0.145 FAIL |

Only small numbers move (shifters by 20 to 150 units, the gaps by 0.001 to 0.002); no verdict changes. The E3 FAIL stands under (d), so the cell_type arm is the headline.

**cell_type arms under (d)** (types EF and EPO_ECD only; seven NDC cells; E3 is PARTLY FITTED under cell_type because the target is by cell x parent type):

| Arm | iterations | mean delta_NDC | by age 19-21 / 22-25 | E2 gap | by parent type EF / EPO | E3 gap (partly fitted) |
|---|---|---|---|---|---|---|
| A1d headline, oop 1 | 111 | 3073 | 0.764 / 0.715 | 0.049 PASS | 0.761 / 0.453 | 0.307 PASS |
| A2d oop 0.5 | 112 | 2250 | 0.759 / 0.722 | 0.037 **FAIL** | 0.761 / 0.453 | 0.307 PASS |
| A3d oop 1.5 | 111 | 4003 | 0.768 / 0.710 | 0.059 PASS | 0.761 / 0.453 | 0.307 PASS |

- **The EPO side is now fitted** (0.453 against 0.449 observed), as it should be when the target is by parent type. Under pooled cells the same quantity was 0.606. This is an in-sample fit, not a test.
- **E2 is not robust to the PAR cost-sharing assumption:** the predicted age gap is 0.037 at oop 0.5, 0.049 at 1 and 0.059 at 1.5, and the pre-registered threshold 0.044 sits between the first two. Reported with its mechanism (ages 19-30 share one cell, so the gap comes only from within-cell spending and income, and a lower PAR cost sharing multiplier shrinks it); E2 changes no headline (addendum 1).
- **How much the shifters and checks move (the "second-order" claim):** against the headline, `delta_NDC` changes by a mean of -824 (max abs 893) at oop 0.5 and +930 (max abs 1074) at oop 1.5, about 27 to 30 percent of its mean level; `delta_ESI` changes by 0.9 and 1.3 and `delta_MCD` by 6.6 and -0.5 (negligible); the PAR mass, the E3 gap and every enrollment line are unchanged (the NDC target fixes them). So in the base the NDC shifter absorbs the cost-sharing assumption almost one for one and nothing else moves, which makes the multiplier invisible to the base fit. That is NOT evidence that it is second order for a scenario: the scenario changes availability and the Medicaid option, and the PAR versus Medicaid comparison depends on exactly the term the shifter absorbed. Not tested (no scenario was run).

Unchanged: no scenario, no ledger, no E5; `score_policy` stops while `sg_par` is on. Unidentified items (design section 5) unchanged. The decision list in section 5 above is closed by addendum 2 (option d).

## 7. Reconciliation and omission line (reviewer; tally from `p5_stage2_arms_d2_2026-11-30.log`)

On-plan nondependents (the counts-script label), by where they sit (millions of persons, rows): **8.054M = 6.052M released and modeled (1912 rows) + 0.176M held, parent observed on a non-family alternative (55) + 1.398M held, parent HIU outside the family choice set (387) + 0.388M held for other reasons, ESI + Medicaid or disability Medicaid (126) + 0.040M in a multiperson HIU, not in the singles pass (15)**. The earlier "rest 0.414M" is 0.388 + 0.040 = 0.428M here; the 1.412M of the earlier count against 1.398M here differ by 0.014M, presumably multiperson-HIU rows whose parent is also outside the set and that this tally classifies as multiperson (not verified). In every scenario table the 0.176M is a bounded omission line: at most 0.176M, tallied on held ESI, never on PAR (design addendum 3, item 3).

## 7b. Notes added with the scenario step (before any scenario result)

- With `sg_par` ON, `calibrate_baseline` now builds the singles pass from `pp_base` computed through the scenario path (schedule and factor 1), asserted equal to the `F$prem0` / `F$A0` version within 1e-12; the base is therefore equal to the merged Stage 2 base run within that tolerance, not bit-identical to it.
- Medicaid cost sharing (`scenario_spec$mcd_oop_1925`, headline 0, sensitivity 0.02) applies to SINGLES aged 19-25 only; 19-25 members of married HIUs in the family pass keep `mcd_oop_share` (limitation, not modeled). The score output repeats this next to the `mcd_oop_1925` rows (`out$stage2$mcd_oop_note`).

## 8. Observed E2/E3 from the same universe and function (reviewer item 1; run 2026-11-30, `p5_stage2_arms_d2_2026-11-30.log`)

`par_nonfitted` on a one-hot matrix (PAR = obs is NDC), same rows as the predictions: the model universe is the 8.150M nondependents whose parent is observed on EF*/EPO*/ECD*. The 0.774/0.686 and 0.753/0.449 quoted in sections 2 and 6 are from the 8.767M design population and are superseded for comparisons by these:

| | In-universe observed | A0d predicted (pooled) | A1d headline (cell_type) |
|---|---|---|---|
| P(PAR), age 19-21 / 22-25 | 0.777 / 0.699 (gap **0.078**) | 0.765 / 0.714 (gap 0.051) | 0.764 / 0.715 (gap 0.049) |
| P(PAR), parent EF / EPO | 0.761 / 0.453 (gap **0.307**) | 0.751 / 0.606 (gap 0.145) | 0.761 / 0.453 (gap 0.307, pinned) |

**Verdicts, pre-registered thresholds (0.044, 0.15) govern; half of the in-universe gaps beside them (0.039 and 0.154):**

| Arm | E2 gap, margin vs 0.044 | E2 vs half in-universe | E3 gap, margin vs 0.15 | E3 vs half in-universe |
|---|---|---|---|---|
| A0d pooled | 0.051, +0.007 PASS | PASS | 0.145, -0.005 FAIL | FAIL |
| A1d headline | 0.049, +0.005 PASS | PASS | 0.307, IN-SAMPLE (not a check) | not applicable |
| A2d oop 0.5 | 0.037, -0.007 FAIL | FAIL | IN-SAMPLE | not applicable |
| A3d oop 1.5 | 0.059, +0.015 PASS | PASS | IN-SAMPLE | not applicable |

**No verdict differs against half of the in-universe gap. The A0d E3 verdict does NOT flip** (0.145 is below both 0.15 and 0.154), so no pre-registration defect is triggered; the A2d E2 miss (-0.007) is also unchanged (0.037 is below 0.039 as well).

**Section 2 restated against in-universe values:**
- Under pooled cells the model predicts an age gap of 0.051 against 0.078 observed (about two thirds of it), and its 19-21 level (0.765) is below the observed 0.777 while its 22-25 level (0.714) is above 0.699. E2 still passes the pre-registered rule, but the shortfall against the in-universe gap is larger than the section 2 text (0.088) suggested was needed; the mechanism is still not shown (unverified).
- The EF share is fitted well under pooled cells (0.751 predicted, 0.761 observed in universe; the earlier "0.753" was the design-population value). The EPO share is over-predicted by 0.153 (0.606 against 0.453), not 0.165. Under cell_type the EF and EPO shares are pinned by the target, so 0.761 and 0.453 are in-universe fits, not checks.
- Per-group max |log ratio| in the (d) arms (A0d / A1d / A2d / A3d): MCD 3.2e-09 / 3.2e-09 / 2.8e-09 / 3.1e-09; ESI 4.5e-09 / 4.5e-09 / 4.2e-09 / 4.4e-09; MKT 8.7e-08 / 8.7e-08 / 8.1e-08 / 8.4e-08; OFF 3.4e-08 in all but 3.0e-08 in A2d; NDC 1.1e-09 / 6.7e-10 / 7.7e-10 / 5.1e-10.
- The "mean delta" comparisons in section 6 are UNWEIGHTED means over the seven cells (the cell sets are the same across the three cell_type arms); the movement of -824 and +930 is a cell-level change, not a person-weighted one.
- `test_params.R` now lists `sg_par_oop`, `sg_par_cells` and `sg_mcd_oop_1925` in `new_fields` and passes standalone (`test_params_s2_2026-11-30.log`); the gate-chain failure on those names is fixed.
