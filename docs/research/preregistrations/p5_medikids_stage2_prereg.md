# MediKids Stage 2 (young adults 19-25) scenario pre-registration (lead, 2026-11-30; v2 after reviewer APPROVE WITH CHANGES)

Author: the lead (Claude Opus 5.5), with the Opus reviewer. Not drafted by programmer-a, who saw one Stage 2 outcome line (addendum 4, item 4). The lead has not seen any Stage 2 scenario outcome. Nothing in this document is tuned toward any outcome. Governs together with `p5_medikids_stage2_design.md` (Route S pre-registration, addenda 1-4, scenario-step design section 10) and D57-D61.

## 0. Exposure and what was frozen before it (not blind for one arm)
One MediKids Stage 2 outcome was printed in a diagnostic log and seen by programmer-a before this document: a FULL R26 LEVEL (not the increment) with cell_type, `mcd_oop_1925 = 0`, premium loop solve and credit = "bar" (the `p5_medikids` default; `test_p5_nondep_scenario.R:96-102`). It is near the headline H (which uses credit = "enrolled_only"), not identical. The Stage 2 results are SOFT for H.
- Frozen BEFORE the exposure (committed earlier): Route S structure and release rule (pre-registration, addenda 1-2), the PAR cost-sharing bracket m in {0.5, 1, 1.5} with own recalibrated bases and `mcd_oop_1925` 0 headline / 0.02 sensitivity (addendum 3), E2 not used to choose m, the P_scen rule (scenario-recomputed at factor 1, headline; fixed-at-base sensitivity) and the 2% iterate-once rule, the FMAP ledger line definition and P2 headline, the omission lines (0.176M; 1.398M parent outside the choice set), the cell_type headline after the E3 failure.
- New in THIS document: the Stage 2 increment definition (section 2), the arm grid beyond the frozen brackets, the statistic definitions, the comparators, the aborts. None of these selects among the frozen arms.

## 1. Policy and population
S. 5037 as written for ages 19-25 (D57): mandatory Medicaid group, no income test, immigration status irrelevant, five-year bar waived, cost sharing exempt to 26 (1916, so `mcd_oop_1925 = 0`), eligibility without enrollment keeps the PTC (`credit = "enrolled_only"`, named explicitly in every run), 100% FMAP for the newly eligible (P2 headline). Static 2026, fully in effect, current-law schedule, Session 14 parameters, offers none.
Expected counts (abort on mismatch, section 7): age < 26 under the as-written immigration arm: newly eligible 58.92M (23,287 rows), held constant 12.61M; ages 19-25 alone (from the Stage 2 counts, not the gate): 20.73M not yet eligible.

## 2. What is scored (decomposition)
`mk_family_alt` (mBk) and `sg_par` cannot be on together (stop in `build_scenario_state`). Runs (each arm uses its own base calibrations):
- R26_ON: `p5_medikids(age_lt = 26, stage2 = TRUE, credit = "enrolled_only")`, `sg_par = TRUE`, mBk OFF.
- R19_ON: `p5_medikids(age_lt = 19, credit = "enrolled_only")`, `sg_par = TRUE`, mBk OFF (same base as R26_ON).
- R19_OFF and R19_OFF_mBk: the Stage 1 base (`sg_par = FALSE`), mBk OFF and ON, otherwise identical.
Reported quantities:
- **19-25 increment** = R26_ON - R19_ON. Note: under R19_ON children move to Medicaid, P_parent falls and on-plan adult children lose PAR (keep < 1), so the "parents drop family tiers" channel sits mostly in R19_ON and largely CANCELS in the increment.
- **Spillover of the children provision on adult children's PAR** = R19_ON - R19_OFF on the 19-25 rows, its own line.
- **Full bill** = R26_ON + mBk correction, where the mBk correction = R19_OFF_mBk - R19_OFF (Stage 1 base, same arm). sg_par acts on singles and mBk on family nongroup columns, so the only omitted interaction is mBk acting through P_parent (the EF/EPO/ECD share): stated, small, not modeled.
- The Stage 1 headline itself (`p5_medikids_stage1_prereg.md`) is unchanged and reported separately.

## 3. Arms (all run in one batch, one reviewed runner, nothing read until the batch ends)
Headline H: m = 1, `mcd_oop_1925 = 0`, `sg_par_cells = "cell_type"`, `sg_par_p = "scenario"`, `new_mcd_rule = "base_cell"`, ECD OFF (T3d off), FMAP P2.
One-at-a-time deviations from H (each = its own R26 and R19 pair):
- M05, M15: m = 0.5, 1.5 (own recalibrated bases) [frozen, addendum 3].
- C02: `mcd_oop_1925 = 0.02` at m = 1 [frozen].
- PB: `sg_par_p = "base"` [frozen].
- MN, MD: `new_mcd_rule` neutral, donor_cell (brackets the unidentified Medicaid taste of 19-25s at never-eligible incomes, design item (i)).
- POOL: `sg_par_cells = "cell"` (the pooled arm E3 rejected; shown as context, not a bracket).
- EA (ECD covariate arm A) is NOT run in Stage 2: with sg_par ON it needs its own Route S base under arm A (par_parent_prob reads the arm-A family probabilities), which is untested. The D60 ECD range is carried by Stage 1 and the mBk correction. Adding EA later requires a gate (base builds, zero-policy tiers A/B pass) and an addendum.
- PART: `sg_par = FALSE` (the partial score the count gate rejected), labeled "excludes the 8.05M on a parent's plan": diagnostic only, never a headline.
Ledger sensitivities on H only: FMAP P1, P3; aca_adult vs adult_other per-enrollee cost.

## 4. Statistics (function; unit set; convention), increments unless stated
1. Ages 19-25 coverage: a new reporting function `p5_age_coverage(S, F, e, ages = 19:25)` = singles rows weight x sP plus family members via `ledger_member_prob` (married or multiperson 19-25 family members included), unit-tested as additive across split rows; dMCD, dUN, dESI (own ESI, PAR EXCLUDED), PAR on its own line, dMKT, dOFF; ESI + PAR as a memo; esi_priority, any_source beside.
2. PAR line and the PAR to MCD flow (and other destinations) from the scenario-step flow table; flows sum to the on-plan weight (abort otherwise).
3. Take-up increment = (MCD_R26 - MCD_R19) over newly eligible 19-25 modeled persons (flag `mk_fmap100_hisim` with age 19-25); held newly eligible (`held_newly_eligible`) beside, outside the denominator.
4. Crowd-out among newly eligible 19-25 only: CO_priv = -(dESI + dPAR + dMKT + dOFF) / dMCD, ESI part split into PAR and own ESI (Urban-comparable, D59). Already-eligible 19-25 who move in R26 (cost-sharing exemption) are reported on their own line, outside crowd-out.
5. Federal cost: shared `ledger_fmap100`, `adj_19_25_B` from the increment (about 0 in R19), new enrollment vs reclassification; `adj_0_18_B` printed for both runs (premium-loop movement, not a Stage 2 effect); regular-FMAP Medicaid change; PTC change; total (federal + state).
6. Omission lines: 0.176M, 1.398M, married 19-25 in family HIUs (2% cost sharing), each with its count.
7. Premium factors phi per run (the children's nongroup exit cancels in the increment only if phi is near equal across the pair).

## 5. Mechanisms and directions (not forecasts; ceilings from counts)
- Uninsured newly eligible 19-25 (3.59M not-yet-eligible uninsured, of whom 1.62M not linked to a parent) move to MCD: dUN < 0, bounded by 3.59M.
- Marketplace 19-25 move to MCD only where MCD beats their credit-subsidized plan (credit kept under 36B): smaller than the uninsured flow per person.
- On-plan nondependents (6.05M modeled): PAR to MCD driven by the unidentified Medicaid taste vs `delta_NDC`, both with zero premium; m sets cost-sharing heterogeneity, so the flow and its composition move with m (addendum 3). Direction: PAR falls; size not predicted.
- Employer cost saved when an adult child leaves PAR: zero by construction (flat family premium): ESI-side savings understated.
- Parents dropping family tiers when minor children move to MCD (P_parent falls) removes PAR for the adult child: this appears in the spillover line (R19_ON - R19_OFF), not in the increment.

## 6. Admitted biases
(1) employer saving zero; (2) P_parent not re-iterated with the premium loop (headline); (3) married 19-25 family members keep 2% cost sharing; (4) 1.398M + 0.176M held; (5) per-enrollee cost at group average likely overstates for 19-25 (not verified); (6) no young-adult take-up comparator from CBO; (7) the soft exposure of section 0.

## 7. Aborts (void the batch)
Conservation (persons, sub-row weights) beyond 1e-6M; flows not summing to the on-plan weight; newly eligible counts different from: R26 58.92M (23,287 rows), R19 38.19M (16,827 rows); held-constant counts: person-file 12.61M (R26) is NOT the modeled figure under sg_par ON (the 6.05M released are modeled): the runner prints the expected held count per base (sg_par ON and OFF) from the base objects before any scenario and aborts on any mismatch between runs sharing a base; any zero-policy tier failing in the same batch; fast path triggered in any run; non-convergence of any base (reported, never tuned); any run with `ptc_mk_keep` all FALSE (credit not set to enrolled_only).
**Iterate-once rule per pair:** if either run of a pair adopts the second P_parent pass (2% rule), both runs of the pair use pass 2; both reports printed.

## 8. Comparators (soft)
No CBO score. Urban HIPSM 2020 (`references/external/urban_hipsm/2020-12_HIPSM_2020_baseline_and_methodology.pdf`, PDF p. 53, verified by the lead): about 73% take-up for the uninsured newly eligible under the ACA (all ages, not 19-25 specific); 60-70% baseline for the uninsured eligible; crowd-out calibration on the same page. Crowd-out per D59 (Urban 22%, RAND 50%, each its own definition).

## 9. Not claimed
Not a 10-year number; not a budget score; not the full bill in one run (section 2); not behavioral evidence on young adults' Medicaid taste.

## Reviewer log
v1 draft reviewed 2026-11-30 (Opus reviewer): APPROVE WITH CHANGES, all ten applied: decomposition (the PAR spillover channel sits in R19_ON, so the full bill = R26_ON + mBk correction on the Stage 1 base; spillover its own line); POOL = "cell"; held-count abort restated; age-coverage function named and PAR outside ESI; take-up and crowd-out restricted to newly eligible 19-25; iterate rule per pair; EA dropped from Stage 2; adj_0_18_B printed; enrolled_only abort; phi per run; Urban p. 53 verified by the lead.

## Addendum 1 (lead, 2026-11-30; written BEFORE any Stage 2 batch run; after the reviewer's review of the batch runner; earlier text unchanged)
The runner `choice_model/analysis/p5_medikids_stage2_batch.R` (programmer-a; reviewed, APPROVE WITH CHANGES, all applied) implements sections 2-7 with these departures and specifications, which govern:
1. Held-constant counts are checked from each run's scenario state (`ss$S$sg$held_constant`, `ss$F$fam$held_constant`) against the per-base expectation written to a file before any scenario; written, not printed.
2. Extra aborts: computed mBk lambda must equal 0.1 (= lambda_rel 0.2 x min mu 0.5, the Stage 1 headline); `MBK_LAMBDA_REL` must equal 0.2; a pre-batch smoke step runs R19_OFF_mBk under `new_mcd_rule` neutral and donor_cell (premium loop fixed), aborts on any error, and discards its objects unread.
3. Every error aborts (no "not available" branch). mBk accepts `new_mcd_rule` (it acts through the M variant only; the k variant uses base shifters with the children reverted), so MN and MD have a full bill; the combination was untested before the smoke step.
4. Zero-policy tiers: A and B (premium loop fixed; B = the committed relative 1e-12 rule) on all four sg_par ON bases; tier C (restated, Route S addendum 4) on B_H only; the OFF comparator takes the fast path by design; the fast-path abort applies to scenario runs.
5. R19_OFF and R19_OFF_mBk are computed once per `new_mcd_rule` and shared across arms that use the same rule.
6. Take-up and crowd-out set: modeled persons aged 19-25 flagged `mk_fmap100_hisim` in the R26 state; changes = R26 minus R19 per-person masses (`p5_mass_by_pid`); CO_priv not guarded for small dMCD (reported as computed); already-eligible 19-25 on their own line.
7. Full bill, mBk correction and spillover are computed over ALL modeled ages (`p5_age_coverage`, ages 0:120), with 19-25 beside; each against its own base; the spillover compares different modeled universes (R19_OFF holds the 6.05M as ESI): labeled, with person counts of both, and ESI + PAR as the comparable line.
8. The family omission line = weight of modeled family members aged 19-25 with `mk_oop_1925` TRUE (they keep the 2% cost sharing).
9. `held_newly_eligible` stored per R26 and R19 run.
10. PART uses `mcd_oop_1925` unset (2% stays) and is compared with R19_OFF; diagnostic only.
11. PB is implemented through `base_cal$prm$sg_par_p` (a scenario-only field).
12. Iterate-once per pair: a forced rerun with `par_iter_tol = -1` for the non-adopting run; original reports stored.
13. Total (federal + state) Medicaid = change x `per_enrollee_total_memo` by ledger group.
14. Count aborts: rows exact; persons within 0.005M.
15. FMAP sensitivities (P1, P3, per-enrollee group) for H only.
16. Console shows progress and abort lines only; model printing goes to the log; runtime not measured in advance.
17. Not run: EA, the Stage 1 headline (separate pre-registration), any 10-year number.
Preconditions for the batch: the stage B / follow-up merge is gated and on main; `R/23_age_coverage.R` and `tests/test_p5_age_coverage.R` are merged and gated; the runner's committed hash is recorded in the batch output.

## Addendum 2 (lead, 2026-11-30; after the first Stage 2 batch ABORTED, before the rerun; earlier text unchanged)
1. The first batch (runner on branch `p5-stage1-runner`) aborted at arm MN, R26_ON: `par: negative or missing row weight` (`R/21_nondep_par.R`, `par_assert_conservation` called from `par_scenario_rows`). Arms H, M05, M15, C02 and PB had completed in memory; the runner writes no result file before the batch ends, so no Stage 2 outcome was written or seen by anyone (abort file and log committed as 5793dea; they contain no outcomes).
2. Cause (programmer-a, a scratchpad reproduction tracing only intermediate quantities): one gainer sub-row (class `none` -> `unavail`, weight 2,514.87, base P_parent 0.993451) whose scenario P_parent is 1 plus floating-point roundoff (a row sum of probabilities). The gain probability g = (Ps - Pb)/(1 - Pb) became 1 + about 5e-13, so the unavailable sub-row weight was -1.4e-9. It appears only under `new_mcd_rule = "neutral"`, which moves that parent HIU to P_parent of about 1.
3. Fix (no change in empirical meaning): in `par_scenario_rows`, Ps is clamped to at most 1 after the missing-value check and g is clamped to [0, 1]. Values already inside [0, 1] are unchanged bit for bit, so the zero policy (Ps = Pb, g = 0) and every run that never exceeds 1 are unaffected. A unit test of the failing case is added to `tests/test_p5_nondep_scenario.R`; that test and `test_p5_nondep.R` must pass at the rerun commit. The full gate chain is not rerun: the function is reached only when `sg_par` is ON (default OFF), which the identity gates do not exercise.
4. The whole batch is rerun from scratch with the fixed code, all arms, unchanged otherwise. The runner's commit hash is recorded in the output as before. Nothing in sections 1-9 or addendum 1 changes.
