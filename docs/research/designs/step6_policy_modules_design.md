# Step 6 policy modules: build plan (design, December 12, 2026; revised after review the same day)

Serves roadmap Step 6 (`rebaselining/prompt-rebaseline-05-v02-release-roadmap.md` lines 54 to 58): build the module behavior each Step 5 preregistration assumes, default off, each with its own test, before any score is run. Planning only: no code was changed and no R was run to write this note. Effort labels (S, M, L) are the drafter's judgment, not measurements.

**Precondition.** No edit under `choice_model/` starts while a model run is sourcing `choice_model/R` (CLAUDE.md: never edit a running script).

## Rules every module follows

- **Default off, L fixture identical.** `check_v02_fixture.R` sources every `choice_model/R/[0-9]*.R` (line 30) and compares the resolved parameters, the 2026 calibration, four `eval_both` cases, the 2027 projection and the Tier 1 moments exactly (lines 121 to 124). New `cm_params()` fields are listed, not pinned (lines 112 to 113), so a new default-off field passes if outputs are unchanged. The code digest is printed, not compared (line 111). New files define functions only, with no top-level side effects.
- Each new field goes into `new_fields` in `choice_model/tests/test_params.R` (line 40). Each new test goes into the loop at `choice_model/ops/run_gates.sh` line 49.
- Every module test runs on the L config (`cm_params_from_config("choice_model/config/v02_literature.R")`). Today every module test uses `d72` or `s14` (for example `test_public_option_choice.R:44`, `test_mbi_member.R:48`, `test_p5_mbk.R:14`).
- One R process at a time. Building can run in parallel; tests and scores run serially.

## Shared blockers (found in code)

1. **`offer_two_way` refusals.** L sets `offer_two_way = TRUE` (`v02_literature.R` line 6). `score_policy()` refuses that setting:
   - with the public option (`16_scenario.R:568`);
   - with mBk (`:565`);
   - for mBk with any offer response (`:564`);
   - for Route S with offers (`:554`), and the gain universe refuses Route S (`11_employer_offers.R:525`);
   - for any `new_mcd_rule` other than `base_cell` (`:588`).
2. **Offer evaluators.** The public option enters the offer evaluators by ad hoc dispatch on `S$po` / `F$po` (`11_employer_offers.R:100, 115, 387`). Three modules would otherwise edit that file.
3. **Projection PO offers use the wrong κ on L.** `run_projection.R:321` passes the scalar `prm$offer_kappa` and no gain universe. The main path uses `eo_kappa()` (size-specific, `11_employer_offers.R:338 to 342`) and two-way gains (`run_projection.R:278`).
4. **PTC split on L.** `18_ledger.R:547` omits the PTC lines when the split lacks the 2019-form `V0`. **Check task (Wave 0):** confirm that the static PO, buy-in and MediKids PTC lines exist on L before any score.

## Debate 1. Enhanced credit extension (headline A)

**Exists on L:**
- Schedules and the permanent offer response (`run_projection.R` `perm_hh`, `perm_offers`).
- The D87 gate in every projected year (`13_projection.R:224`).
- `--ledger` (`run_projection.R:204`).
- Frozen offers: `offers$mode = "none"` (static) and `perm_hh` (projection, `run_projection.R:270 to 272`).
- `offers$mode = "temp"` with `offer_temp_mult = 0.4` (`00_params.R:331`, `eo_kappa`). Arm T stays frozen as preregistered; temp is an exploratory bracket point only.

**Build:**
- A test that the frozen arm reproduces the reference offers exactly.
- **D88 sensitivity** `d88_hold_ungated` (scenario-spec field, default FALSE). It applies to ungated HIUs (`fm_pub_dominance()`, `08_family_utility.R:296`). Eligible members keep their base coverage distribution. The hold covers coverage and person-priced Medicaid/CHIP lines only; PTC and ESI lines are carried from arm P with a label (to be recorded by dated addendum).

**Files and test:**
- Files: new `30_d88_hold.R`. The `score_policy()` hook line goes in Wave 0.
- Test `test_d88_hold.R`: held members sum to base; gated HIUs are untouched; with the flag off, the result is identical.

**Size:** S.

## Debate 2. P.L. 119-21 reversal (headline L)

**Exists on L:**
- `p3_switch_a` and `p3_switch_b` (`17_switches.R:68, 117`).
- The §71301 bar (`27_pl119_ptc_bar.R:13 to 35`), static (`16_scenario.R:162 to 167`) and in the projection (`13_projection.R:110 to 113`).

**Build in new `29_pl119_switches.R` (Wave 1):**
- `p3_switch_redeterm()`: procedural losers set `ptc_barred` as switch B does (`17_switches.R:152 to 156`).
- `p3_switch_state_fiscal()`: `fed_cut_share` is defined in people, from CBO's 2.4M Medicaid loss at 0% backfill, scaled linearly for 50% and 75% backfill. It is reported only, with CBO's 1.3M other coverage beside it.
- **§71302 as a person-file modifier.** It sets `ptc_reporter = TRUE` for lawfully present people below 100% FPL who are Medicaid-ineligible only because of status. If this works, `03_` and `07_` are not edited. To check: `family_glitch == "2"` zeroes `rep_ok` (`07_family_data.R:182`), which would block the family route.
- A **first-cause-precedence composer** for the ALL arm. `p3_compose` (`17_switches.R:174 to 179`) stays untouched for D81.

**Wave 2 (serial):**
- §71303 and §71304 frictions (`pl119_71303_cost`, `pl119_71304_friction`, default 0), which may need `04_utility.R` and `08_family_utility.R`.
- Provisions in `proj_inputs()` (`13_projection.R` near 110).
- `run_projection.R` columns.

**Test and dependencies:**
- Test `test_pl119_switches.R`: counts match the arguments; rules imply hisim (`16_scenario.R:272 to 276`); off is identical; ALL records its order.
- Size: M (L with frictions).
- Depends on: the owner fixing the §71303 size before any MKT run.

## Debate 3. Public option (headline L)

**Exists:** `28_public_option.R` (nongroup). It is utility-agnostic through `cm_choice_beta()` (lines 189, 228, 234) and has been tested on `d72` only.

**Build:**
- A PO evaluator for the gain universe, registered through the Wave 0 hook, which lifts `16_scenario.R:568`.
- `po_employer_access = c("none", "small_group", "all_firms")`. Firms keep, drop or buy the public plan, priced from `provider_price_ratios.csv`, with the blend recorded.
- A ramp, `po_inertia_y1 = 0.40` to 1.00 by year 3, as a default-off filter in `15_transition.R` (pattern at lines 95 to 98), with a warning above a 50% public share.
- **Wave 2:** in `run_projection.R:321`, replace `prm$offer_kappa` with `eo_kappa(prm_t, "perm")` plus the gain universe, as at `:278`.

**Files and test:**
- Files: `28_public_option.R`, `15_transition.R`; hook registration.
- Test `test_po_v02.R` on L: an unavailable plan gives the base; `"none"` is identical; ramp year 3 equals the static result; buying firms are conserved.

**Size:** L.

## Debate 4. Medicare buy-in (headline L)

**Exists:** `26_medicare_buyin.R` (two pools, three designs, ledger, D87 gate at lines 362 and 383). It stops unless `utility_form == "2019"` (line 534), uses the 2019 mean-variance utility (lines 270, 307, 353) and has no offer response (line 22). `oop_medicare` already returns per-state OOP for the 2021 form (lines 8, 153).

**Build:**
- Port to the 2021 log utility.
- Employer offers through the hook.
- `mbi_pool = "merged_65p"` with an input `mbi_cost_65p`. It defaults to NA and stops if unset.
- The AV computation for the comparator rule (`mbi_av`, line 99).
- Because S50 is graded, the 50 to 54 service-share assumption (for example, applying the 55 to 64 shares) is fixed by dated addendum before the run.

**Files and test:**
- Files: `26_medicare_buyin.R`; hook registration.
- Test `test_mbi_v02.R` on L: an unavailable buy-in gives the base; D87 scan; pool conservation; off is identical; M65 stops when the input is unset.

**Size:** L.

## Debate 5. MediKids (headline L)

**Exists:**
- `p5_medikids(credit = "enrolled_only")` (`20_kids_switch.R:142 to 146`).
- mBk (`21_kids_family_alt.R`).
- The D87 gate in mBk composition (`10_premium_loop.R:122`) and Route S (`21_nondep_par.R:35`).
- Wraparound: `ledger_dual_cost_share = 0.25` is already a `cm_params` default (`00_params.R:563`), read at `18_ledger.R:551` and `:709`. Confirm L's resolved value. Run the 0.15 and 0.35 bracket as overrides (`analysis/run_medikids_phase_b.R:99 to 104`); no new field.

**Build, Wave 1:** an mBk evaluator through the hook, lifting `16_scenario.R:564 to 565`; `donor_cell` and `neutral` under two-way offers (`:588`); a D87 scan test.

**Fallback if the evaluator fails:**
- Lift `:565` only when `mode == "none"`, with a test that `offer_two_way` has no effect without an offer response.
- Running K18 or K25 with offers off contradicts the prereg. It goes to the owner only if the fallback is triggered.
- The trigger is preregistered by dated addendum.

**Build, serial wave (after Wave 2):** Route S with offers (`11_employer_offers.R:525`, `16_scenario.R:554`, probably `21_nondep_par.R`). `22_nondep_par_scenario.R` is marked "DRAFT, never run" (line 3): L-risk.

**Test and size:**
- Test `test_medikids_v02.R`: L with offers on; mBk off is identical; gate scan.
- Size: L. Route S is the riskiest piece.

**EE+1 (graded item 3).** The check holds by construction on L and is not applicable: `esi_ee1_tier` is FALSE (`00_params.R:584`), so the ratios are not read (`08_family_utility.R:152`). This is recorded by addendum. A tier-on variant is exploratory.

## Order of work and parallel groups

**Wave 0 (serial, one owner, hub files):**
- All new fields in `00_params.R` and `test_params.R`.
- `score_policy()` fields, refusal edits and the D88 hook line (`16_scenario.R`).
- A composite-evaluator registry in `11_employer_offers.R` that replaces the `S$po` dispatch, with PO behavior identical.
- The PTC-split check on L.
- Gate lines in `run_gates.sh`.
- One fixture gate run.

**Wave 1 (parallel, disjoint files):**

| Group | Debate | Files | Size |
|---|---|---|---|
| G1 | 1 | `30_d88_hold.R` | S |
| G2 | 2 | `29_pl119_switches.R`: redetermination, provider tax, §71302 modifier, composer | M |
| G3 | 4 | `26_medicare_buyin.R` | L |
| G4 | 3 | `28_public_option.R`, `15_transition.R` | L |
| G5 | 5 | `21_kids_family_alt.R` (mBk evaluator) | L |

**Wave 2 (serial):**
- §71303 and §71304 in `04_utility.R` / `08_family_utility.R`.
- `13_projection.R` provisions.
- All `run_projection.R` edits, including G4's κ fix.

**Wave 3 (serial):** Route S with offers (`11_employer_offers.R`, `16_scenario.R`, `21_nondep_par.R`, `22_nondep_par_scenario.R`).

**Then:** gates, then scores, one R process at a time.

## Remaining flags and addenda before runs

1. MediKids fallback trigger (dated addendum); owner ruling only if triggered.
2. EE+1 not applicable on L (addendum).
3. D88 hold scope: coverage and Medicaid/CHIP lines only (addendum).
4. §71115 people-based definition; reported only, with CBO's 1.3M beside it.
5. S50 50 to 54 service-share assumption (addendum); M65 is blocked until a 65+ cost source is filed.
6. §71303 cost size fixed before any MKT run (prereg).
7. If `family_glitch == "2"` blocks the §71302 reporter route, §71302 moves to `03_`/`07_` edits in Wave 2.
