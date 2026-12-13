# Step 6 G5 (MediKids mBk on L): status, December 12, 2026

Uncommitted. Serves Step 6, Debate 5 (`step6_policy_modules_design.md`, G5), scoped by D90.

## Built

- `choice_model/R/21_kids_family_alt.R`
  - `p5_build_fam_k()`: counts the split `MCD_elig` / `MCD_rep` types under regularized shifters (mBk failed to build on L before); new `gain_pids` argument.
  - `p5_k_avail()`: the k variant's availability, shared by the composite and the CV state.
  - `p5_k_compose()` / `p5_k_finish()`: a `kfam` argument for the k variant's offer-drop variant. Default unchanged.
  - New: `p5_k_f_eval()` (one offer state, any drops; undropped and not CV it is the old inline path, bit-identical), `p5_k_log_state()` and `p5_k_log_value()` (log-utility CV with the composite), `p5_k_eval_mix()` (the four-state offer mixture with a mixed `fk`), `p5_k_gain_universe()` (F$k on the two-way universe).
  - Registered as `mbk` with `gain_universe = TRUE`.
- `choice_model/R/11_employer_offers.R`: one-line hook at the top of `eo_log_value()` (a state carrying `$value` uses its own value function). No other change.
- `choice_model/R/16_scenario.R`
  - `p5_donor_mcd()` and `build_scenario_state()`: `neutral` and `donor_cell` act on the split MCD types (before, they did nothing or failed on L); `anchored_decay` refused under the split; `F$cal$rule_adj` kept when a rule is on.
  - `score_policy()`: two-way accepts `neutral` and `donor_cell` and re-applies `rule_adj` on the universe; rebuilds F$k on the universe; for mBk sets `gain$base` to the base-world universe.
- `choice_model/tests/test_medikids_v02.R` (new; in `run_gates.sh` after `test_mbi_v02`). `test_eo_registry.R` updated for the `mbk` entry. No new parameter fields.
- Prereg addendum (disclosure, code facts, freeze rule) appended to `docs/research/preregistrations/medikids_v02_score_decisions.md`.

## Tests (logs in `choice_model/output/step6_g5/`)

- `test_medikids_v02.R` run 2: all passed, 187 s (`test_medikids_v02_run2.log`). Run 1 failed in the hand check's one-row evaluation (test code); fixed by evaluating the row twice.
  - Independent hand check: one k-eligible HIU's k variant rebuilt from the base calibration row, composite by formula, offer-1 CV by `uniroot`; agrees with the evaluator to 0 (log-sum) and 1.3e-10 dollars (CV).
- Regression runs (`rc.txt`): `test_params` 0, `test_eo_registry` 0, `test_p5_medikids` 0, `check_v02_fixture` 0 (IDENTICAL), `test_fam_pub_fix` 0 (D87 forcing-site scan covers the new site).
- `test_p5_mbk` and `test_p5_mbk_b` first failed (rc 1) on assertions that the old refusals hold (mBk with offers; offer-drop states). They now check those refusals with the `mbk` entry unregistered and, in stage B, that an offer-drop state returns the composite. Rerun: both 0.
- Part 3 (full `score_policy`, `GATE_SCOPE=full`) not run.

## Exploratory numbers seen

Counts only (unweighted): 9,020 k-eligible HIUs; 16,847 without a newly eligible child; 163 gated k-eligible HIUs; 2,402 k-eligible HIUs with a potential gainer. No take-up, crowd-out, offer value or cost was printed. Disclosed in the prereg addendum.

## Open

- Gainers' base offer value for other eligibility scenarios on L still comes from the scenario universe (it includes the eligibility change). Fixed here for mBk only.
- Part 3 unverified: no end-to-end premium solve with the mBk offer mixture has run.
- `13_projection.R` is not extended for mBk (no cost window).
- Route S with offers (Wave 3) deferred to v0.3 by D90; K25 cannot run with offers.
- Prereg graded item 1 (crowd-out, all newly eligible) still pending an owner ruling.
