# MediKids Stage 2: post-hoc reporting (2026-11-30)

**POST HOC. Not pre-registered.** No model code changed; the batch was not rerun. Source batch: `p5_medikids_stage2_batch_2026-11-30.rds` (rerun at HEAD with clamp fix bab763d). Script: `choice_model/analysis/p5_medikids_stage2_posthoc.R`. Data: `p5_medikids_stage2_posthoc_2026-11-30_{takeup,vs_base,spill,spill_n}.csv` and `.rds`. Units: millions of persons (M) unless a share.

## Method and code path

- The rds keeps scenario per-person masses (`mass`, `ne_pids`) but not the base per-person masses, base FPL or the family probability matrices. So the script **re-executed only** base B_H (sg_par ON, cell_type, oop 1) and the R26_ON and R19_ON runs of arms H, MN (neutral) and MD (donor_cell), with the batch's own spec (credit enrolled_only, premium_loop solve, mcd_oop_1925 = 0, par_iter_tol 0.02; it stops if a second pass would be adopted: none was). One R process.
- **Determinism check:** recomputed R26 and R19 per-person masses (MCD, UN) equal the batch rds in all three arms (max abs deviation 0 M).
- Population: `ne_pids` of the batch (newly eligible 19-25 under R26, modeled singles plus family members; 16.903M modeled persons; held-constant persons are not in it). Base masses from `p5_mass_by_pid(bc$S, bc$F, bc$base_eval)`.
- FPL: `pe_aca_magi_fpl_pct` ("fpl", the Stage 1 table 5e primary measure) in the base: singles row value, family members their HIU's value. Bands 0-138, 138-200, 200-400, 400+ (edge convention as `p2_band`: 138 inclusive in the low band). No NA-FPL persons among the newly eligible.

## (1) Take-up among the base uninsured (newly eligible 19-25)

Increment = R26 minus R19 (the 19-25 part of the bill, over and above the under-19 reform). The model has only marginal probabilities per person, so "persons whose base state is UN" is not identified as a joint; four versions are reported:

- **A** (the definition as asked, headline): sum_i (MCD_R26,i - MCD_R19,i) x (UN_base,i / w_i), over sum_i UN_base,i.
- **B** upper bound on the UN-to-MCD flow: sum_i min(dMCD_i, UN_base,i) / UN_base. **C** lower bound: sum_i max(0, dMCD_i - (w_i - UN_base,i)) / UN_base.
- **D** aggregate ratio dMCD / base UN (not a take-up rate: most of dMCD comes from ESI and PAR, not UN).

Arm H, by FPL band (see also (2)):

| Band | persons | base UN | dMCD | take-up A | B (upper) | C (lower) | D |
|---|---|---|---|---|---|---|---|
| 0-138 | 2.324 | 1.150 | 1.606 | 0.844 | 0.939 | 0.747 | 1.40 |
| 138-200 | 2.757 | 0.633 | 1.781 | 0.800 | 0.989 | 0.516 | 2.81 |
| 200-400 | 6.408 | 1.420 | 5.011 | 0.905 | 0.996 | 0.714 | 3.53 |
| 400+ | 5.413 | 0.405 | 3.848 | 0.950 | 0.998 | 0.843 | 9.51 |
| **ALL** | 16.903 | 3.607 | 12.246 | **0.872** | 0.977 | 0.704 | 3.39 |

Newly eligible have base MCD of exactly 0 (they were not eligible at base). Take-up A is 87% in H (bounds 70% to 98%). Arms with a different new-MCD shifter rule (ALL band): **MN (neutral)** A 0.523 (bounds 0.390 to 0.803), dMCD 3.911; **MD (donor_cell)** A 0.548 (0.416 to 0.815), dMCD 5.131. UN fall (R26 minus R19) among them: H -3.872, MN -1.853, MD -2.323 (versus base: H -3.119, MN -1.855, MD -1.779). In H the R26-minus-R19 UN fall (3.87M) exceeds the base UN mass (3.61M) because R19 itself raises UN among these persons (spillover, see (3)); the take-up shares for H are not "share of the base uninsured who enroll" in a sense that nets the R19 spillover.

## (2) Newly eligible 19-25 persons and increment by FPL band

Arm H, ALL: 16.903M modeled persons. dMCD, dUN (R26 minus R19) by band: 0-138: +1.606 / -0.980; 138-200: +1.781 / -0.522; 200-400: +5.011 / -1.466; 400+: +3.848 / -0.904; ALL: +12.246 / -3.872. dMCD/dUN ratio: 1.64, 3.41, 3.42, 4.26 (ALL 3.16): in every band, more persons gain Medicaid than leave UN, so the gain is mostly from other coverage, and this share rises with income. Versus the base (R26 minus base): dMCD 12.246, dUN -3.119 (H). All bands and arms are in `_takeup.csv` (arms MN, MD by band too).

## (3) Spillover: parent HIUs of the base on-plan 19-25 rows (R19_ON scenario vs base)

Parent HIUs: 1,608 (1,912 on-plan rows, 6.052M weight). Probabilities are the HIU choice probabilities (`e$fP`, scenario at the solved premium factor; base `base_eval$fP`). "Parent alternative" = EF*/EPO*/ECD*. Changes are scenario minus base, averaged with the family-unit weight (head_wgt; 4.204M units); the child-weighted version (weight of attached on-plan rows) is in `_spill.csv` and is similar. The destination changes sum to zero with the fall (check: 1e-16).

| Arm | base P_parent | scenario P_parent | fall | to self-only ESI (S*/SPO*) | to UN | to PUB / Medicaid-only | to nongroup |
|---|---|---|---|---|---|---|---|
| H | 0.597 | 0.405 | **0.193** | +0.212 | -0.0015 | +0.0017 | -0.0193 |
| MD | 0.597 | 0.466 | 0.131 | +0.154 | -0.0015 | +0.0023 | -0.0239 |
| MN | 0.597 | 0.633 | -0.035 (rises) | -0.007 | -0.0010 | +0.0007 | -0.0279 |

(Destination columns are signed changes in probability mass; positive = gains. P_parent from the state's own scenario table at premium factor 1 gives a fall of 0.194 in H, 0.133 in MD, -0.033 in MN.) Reading: in H the parent's lost family-employer mass (19.3 points) goes almost entirely to self-only ESI (+21.2 points; the parent keeps own employer coverage and drops the family plan), with UN and Medicaid-only moves of a fraction of a point and nongroup falling 1.9 points (it too is released to self-only ESI). Under the neutral rule the parents' P_parent does not fall (it rises 3.5 points): the spillover in H and MD is driven by the new-eligible MCD shifter (base-cell and donor rules give newly eligible members a positive Medicaid taste that changes the family's relative utility), not by the premium channel alone.

## Caveats

- Marginal probabilities only: take-up A rests on an independence assumption within person (UN share x dMCD); B and C bracket it.
- The destination mass in (3) is at the HIU level and does not say which family members are moved; it describes the parent-side family choice only.
- The reading of the neutral-versus-base-cell difference in (3) is my interpretation, not a decomposition (no run isolates the premium channel); treat as a hypothesis.
