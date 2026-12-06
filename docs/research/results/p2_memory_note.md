# Phase 2 memory note (measured 2026-11-28; no implementation)

Branch `p2-scenario` at the merge of main 5d15f16. Machine: the 16 GB laptop, one R process, `OMP_NUM_THREADS=1`. Numbers are R `gc()` figures (Ncells + Vcells, MB) and `object.size`; `object.size` does not de-duplicate objects that several list elements share, so shared parts are counted more than once there (flagged below). Source: `choice_model/analysis/p2_memory_profile.R` (new; computes no policy outcome) and the MEASURED lines of `tests/test_scenario_state.R`.

## Measured peaks

| Stage (profile script, one process, run alone) | Resident after | Peak during |
|---|---|---|
| person file read | 226 MB | 226 MB |
| `setup_singles` | 284 MB | 540 MB |
| `setup_families` (142 s alone: 136 s) | 591 MB | **1,465 MB** |
| `calibrate_baseline` (repeats both setups, then eval, holders, `eo_setup`) | 1,357 MB | **2,082 MB** |
| `build_scenario_state`, all Medicaid eligibility switched off (8,915 of 25,956 HIUs rebuilt) | 1,654 MB (+647 MB) | **2,500 MB** |
| `eval_both` on that state | 1,675 MB | 2,224 MB |

The 9.6 GB peak in `test_scenario_state.R` (9,593 MB, the `gc()` peak since the reset before the all-eligibility build, in two runs: 9,557 and 9,593) is therefore **not what the model needs**: one base plus one scenario state peaks at about 2.5 GB. The test process holds roughly ten scenario states, their evaluations, two direct-versus-`score_policy` offer runs and a second `V0` at once. For the 16 GB machine the model-side number to plan with is about 2.5 GB for base plus one scenario state, plus about 0.7 GB per extra live state (each with its own `V0`).

## Where the memory is (`object.size`, MB)

`base_cal` 1,474 in total (shared parts double counted): `V0` 690, `F` 454, `p_base` 202, `S` 100, `base_eval` 24, `holders` 4.

- `F`: `fam` 217 (`mem` 117, `Sp` 58, `held_constant` 32, `hiu` 9.5), `mom` 120, `tc` 54, `ca` 39, `prem0` 12, `cal` 6.
- `V0` (the employer-offer state variants built by `eo_setup()`): `d0` 38, and three family variants `f01`, `f10`, `f00` at 217 each. Each variant is a shallow list that shares `Sp` and `held_constant` with the state it came from, so its real extra cost is the deep copies of `mem` and `hiu`: **127 MB per variant, about 420 MB of unique memory per `V0`** (690 MB as reported by `object.size`). A scenario state carries its own `V0`, so every live state pays this again.

## One concrete way to cut it (not implemented)

**Make the offer-state variants slim: do not keep a copy of `mem` in them.** `eo_family_variant()` (`R/11_employer_offers.R:106-112`) copies `fam$mem` only because `fm_ptc_eligibility()` writes `mem$ptc_elig_m` by reference. After that call nothing reads the variant's `mem`: `eo_f_eval()`, `fm_premiums()`, `fm_availability()`, `fm_base_utility()`, `fm_claims()` and `proj_ptc_full()` use the variant's `hiu` only (checked by grep over `08`, `10`, `11`, `14`; member-level objects come from the state's own `F`). So the variant needs a copy of `hiu` (9.5 MB) and nothing else: build it with a slim `mem` holding only the five columns `fm_ptc_eligibility()` reads (`h`, `on_plan`, `is_o1`, `is_o2`, `rate_w`, plus the `ptc_barred` it multiplies in) and drop it after the call.

- Saving: about 3 x 117 MB = **350 MB per `V0`, so about 700 MB for a base state plus one scenario state** (28% of the 2.5 GB peak), and about 350 MB for every further live scenario state. The transient peak during `eo_setup()` also falls by about 117 MB.
- Risk: low. Bit-identity is checkable with the existing gates (`check_defaults_identity`, `check_projection_identity`, `test_scenario_state.R` test 5). One test must change (test 10 reads `V0$f10$mem$pub`; it would read the variant's `hiu$n_pub` and `n_ptc_elig` instead). It touches `R/11_employer_offers.R`, which the projection fast path also calls, so the other programmer should see it.

## Smaller cuts, for the reviewer's list

1. **`p_base` (202 MB) inside `base_cal`.** It is kept only so that `elig_modifier(p)` can be applied to a copy. Keep the file path and re-read it when a modifier is applied (about 1 s), or keep only the columns the model reads. Saving 200 MB, but it costs 1 s per scenario and the modifier may touch any column.
2. **Test hygiene.** `test_scenario_state.R` can `rm()` each scenario state and `gc()` between sections; that should bring its own peak from 9.6 GB to roughly the 3-4 GB of base plus two or three live states. This changes only the test, not the model.
3. **Never keep two full scenario states.** `score_policy()` already drops the state unless `include = "state"`. A sensitivity grid (Session 14 versus Config A, beta +/- 20%, the three shifter rules) should run its scenarios one after another in one process, each with its own `base_cal`, and `rm(base_cal); gc()` between parameter vectors (a base calibration is 1.4 GB resident and 2.1 GB at its peak).
4. **Row-wise `build_families()`.** The all-eligibility build peaks at 2.5 GB because `build_families(p_scen)` rebuilds the whole `mem` (117 MB) and `hiu` before the changed rows are selected. Building `mem` only for changed HIUs would save about 100-250 MB at the peak but needs a larger change to `build_families()`; not recommended now.

## Timing, for completeness (same runs)

`calibrate_baseline` 142-146 s alone (families 136-140 s); a 60-HIU scenario state 3.2-3.3 s; the all-eligibility-off state 10.7-12.5 s; a full family rebuild plus moments, claims and type counts 24.5 s; `score_policy` (household loop) on a 60-HIU scenario 17.6 s.
