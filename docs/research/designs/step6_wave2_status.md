# Step 6 Wave 2 (serial edits): status, December 12, 2026

Uncommitted. Serves Step 6 (policy modules before scores), scoped by D90. Logs in `choice_model/output/step6_w2/`.

## Done

- **A. G5 review should-fixes.** `p5_k_log_value()` asserts `is.null(st$public)` (`21_kids_family_alt.R`). `test_medikids_v02.R` 3b: one-HIU check of `p5_k_eval_mix()` with drops (Pk, fP to 1e-12; claims = M part + K part, diff 5e-9 dollars). Comment on the `rule_adj` pid check (`16_scenario.R`, two-way block).
- **B. Gain base fix (code error).** `p2_gain_reads_base()` / `p2_gain_base()` (`16_scenario.R`). `score_policy()` now builds the base-world universe whenever `eo_scenario()` reads `gain$base` (offer_gain_dw not "holders", or synthetic firms on, as on L and A), subsuming the G4 public-option and G5 mBk rules. Test: `test_step6_wave2.R` part 3 runs the real `eo_scenario()` to the premium solve. Before/after in the pl119 prereg addendum of December 12 (Wave 2).
- **C1.** `score_policy()` stops a modifier with `needs_force_full` unless `force_full = TRUE`.
- **C2. chg_h.** `build_scenario_state()` counts HIUs whose credit rule changed with no member flag change. This was more than reporting: with the sec. 71302 repeal alone the old code kept the base families, so family targets (11 HIUs on L) were silently dropped. Under existing modifiers the changed-HIU set is unchanged (checked for RD).
- **C3. sec. 71302 in the projection.** New field `pl119_71302_repeal_from` (default NA); `proj_inputs()` applies `p3_pl119_71302()` from that year, after the FPL indexing. Flag 7 does not bind: L and A use `family_glitch = "0"`, and the modifier refuses "2".
- **C5. Projection public option offers.** `proj_po_offer_inputs()` (`13_projection.R`): `eo_kappa(prm, "perm")` and, under two-way offers, the plan's gain universe with the no-plan base; `run_projection.R` po_offers uses it and reports on the evaluated universe. Checked against `score_policy()` inputs in `test_po_v02.R` 7. No projection run with po_offers has been made (unverified end to end).
- **D. test_po_v02.** Test 7 now runs the real `eo_scenario()` (premium solve mocked); test 8 recomputes the singles exclusion saving exactly and bounds the families'. Comment on the no-plan base.

## Not done

- **C4. sec. 71303 / 71304 frictions.** Stopped: the prereg and its addendum fix the units only, not the sizes, and the sec. 71303 affected population ("passive reenrollment") is not defined for a steady-state model. Both need an owner ruling before any build; fields stay 0 and are read nowhere.

## Notes for the owner

- Aligned projection mode re-solves the alignment constants in each run, so a reversal run in aligned mode would partly absorb the repeal. Use drift mode, or the reference's constants, for reversal projections.
- No frozen result combined an eligibility modifier with two-way offers: the D81 forecasts (`validation_v2/predict_2027.R`) use no offer response.

## Debate 1 (eptc)

No Wave 2 change moves the baseline or the extension path. Schedule-only scores take the same-world branch (gain$base NULL, as before), the chg_h and needs_force_full changes act only off the fast path or with flagged modifiers, the 71302 field defaults to NA, and the projection edit touches only the po_offers branch. `proj_inputs()` for 2027 and 2030 is identical to HEAD (`E_identity.log`).

## Gates

`run_gates.sh` (scratch `gates_w2`): runner exit 0; all 49 lines of `gate_logs/rc.txt` are 0; `check_v02_fixture` prints IDENTICAL. Includes the new `test_step6_wave2` and the rewritten `test_po_v02`.

## Review (December 12, single round per D90)

No blocking findings; every claim confirmed (A to E, gates 49/49, fixture IDENTICAL). Should-fix, not yet done: (1) the C1 force-full guard depends only on the attr, which a wrapper such as `p3_compose` (`17_switches.R:174`) drops, so a §71302 score could silently come out zero; add `mkt_sub_adj` and `fpl_proj_mkt` to the fast-path comparison in `build_scenario_state` (`16_scenario.R:272`). (2) The C2 changed-HIU identity is tested for RD only; add WR and one MediKids modifier. Nits: `16_scenario.R:234` still says `force_full` is test only; Wave 2 TODOs at `29_pl119_switches.R:166-170` are done. Owner: §71303/§71304 sizes and population; drift or aligned mode for reversal projections (aligned mode partly absorbs the repeal).

