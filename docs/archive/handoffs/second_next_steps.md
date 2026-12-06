# Next steps for the HISIM2 replica (handoff, 2026-11-26 evening)

This is a self-contained task list for the next AI working on this project. Work through it in order. Each task says what to read, what to do, and what "done" means.

## 0. Before you start

**Read, in this order:**
1. `PROGRESS_PLAN.md`: section 0 (latest handoff), section 6 (decisions D1-D18) and section 7 (next steps). It is the project's living plan.
2. `choice_model/README.md`. Its section list is long, so start with these sections: "Joint refit and new defaults", "Projection years 2027-2036", "Why Medicaid and outside-marketplace coverage miss CBO", "Premium-gap check at the session 11 defaults", "Employer offer response".
3. `references/score_matching_inventory.md` (which CBO scores to match next) and `references/other_model_estimates.md` (Urban, RAND and others).
4. `timeline.md`, the time and cost log, which you append to.
5. The current write-up: `checkpoint_2026-11-26.html`, published at https://claude.ai/artifact/AbiU7ph5nTQ2yCPJkPHqzB (private). Its "Have we replicated anything?" and "What we have, and what we don't" sections are the shortest summary of where things stand.

**Where things stand (commit fd59739):**
- **Base file v4** (`data/processed/base_file/asec2026_persons_v4.rds`, gitignored, exists only in this folder): CPS ASEC 2026 on CBO's population, with the Medicaid undercount adjustment and the marketplace calibrated to CBO's level and CMS's income mix. Enrollee credits match CMS 2026 within 1%.
- **Choice model defaults** (`choice_model/R/00_params.R`):
  - 2019 linear utility, real 2026 plan prices and designs, silver-only CSR loading;
  - β 1.05e-3, θ 0.027 (base loss ratio 1.035), `spend_scale` 1/1.1253;
  - employer offer response opt-in (`HISIM_OFFERS=1` permanent, κ 2.52e-4; `HISIM_OFFERS=temp`, κ 1.07e-4).
  - `HISIM_DEFAULTS=p2` restores the older configuration.
- **Projection years 2027-2036** (`choice_model/R/13_projection.R`, `choice_model/run_projection.R`).
- **Matches CBO** on insured effects for a permanent extension (60437 / 61734) and an extension through 2028 (S. 3385), in 2026 and year by year.
- **Misses:**
  - Medicaid: about half of CBO's response.
  - Off-exchange nongroup: roughly flat, vs CBO's -0.5M.
  - Benchmark premiums: 1-2 points short.
  - Transition years for temporary policies.
  - Cost: never compared with CBO.

**Working rules (all mandatory):**
- **Owner's conventions:** the global `~/.claude/CLAUDE.md` (R and data.table, explicit namespacing, comments on the economics, no em dashes in prose, never claim to have run something you did not run).
- **Delegated decisions:** the owner has delegated intermediate decisions. Make them, record each in `PROGRESS_PLAN.md` section 6 as "DECIDED (AI, delegated)" with the reason, and flag anything that changes empirical meaning.
- **Do not change `spend_scale`** (owner decision D1) until task 6 builds its replacement.
- **Do not edit `base_file/R/06_taxes_eligibility.R`.** Its md5 keys a 35-minute PolicyEngine cache.
- **Never run R inside `references/code_releases/github/*`.**
- **Running R:**
  - pin threads (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`);
  - profile one calibration before any long run;
  - run anything over about 2 minutes in the background with a progress file;
  - run at most 2-3 R processes at once, because the machine swapped at 8 workers on 2026-11-26.
- **Shared model code:** any change must leave the current defaults bit-identical when your new switch is off. Check with `choice_model/tests/check_defaults_identity.R` and `choice_model/tests/test_core.R`.
- **Logs, every session:**
  - `PROGRESS_PLAN.md`: section 0 handoff, section 6 decisions, section 7 status, section 10 log;
  - `timeline.md`: a session row, every run over a minute with start, end, cause and whether it was avoidable, and a cost estimate.
- **Commit only files you changed.** Do not touch the owner's MEPS side project (`scratch/meps_explainer/*`, `MEPS_explainer.html`), and keep it out of `PROGRESS_PLAN.md` and `timeline.md`.

## 1. Build the Medicaid and off-exchange fixes together, then refit

**Why:** two held-out components miss CBO, and session 13 found both causes (`choice_model/analysis/medicaid_outside_diagnosis.R`; README section "Why Medicaid and outside-marketplace coverage miss CBO").

**Do:**
- **Medicaid (session 13's fix "M4"):** in `build_singles()` and `eo_singles_no_offer()`, add `& !elig_mcd` to `ptc_base_elig`, as families already do. Single Medicaid reporters who fail PolicyEngine's rules should not also be credit-eligible. Flag it: 3.86M singles lose credit eligibility.
- **Off-exchange (session 13's dominance rule "O4"):** outside-marketplace alternatives become unavailable to units whose plan members can all buy on the exchange and who have a positive credit. Apply it in the base year and in scenarios, with shifters recalibrated. Test whether the base-year version overshoots, as the "O3" variant did.
- Put each fix behind a switch, verify the identity check with switches off, then turn both on together.
- **Refit once:**
  - θ to R0 1.035;
  - β and the permanent κ to CBO 60437 (insured +3.4M, employer -3.5M);
  - the temporary κ to S. 3385's employer -2.1M.

  Use `choice_model/analysis/fit_joint.R pairs` and `choice_model/analysis/fit_offers.R`.

**Done when:**
- with both fixes, Medicaid is about +0.5M (60437) and +0.4M (S. 3385), and off-exchange is about -0.5M in both;
- insured, employer and marketplace stay at CBO's;
- `validate.R` is rerun with offers permanent and temporary;
- the new values become defaults, decided and recorded, with the old configuration reachable by a switch.

## 2. Match the cost side (score-matching inventory rank 1)

**Why:** a pre-score needs dollars, and no dollar figure has been compared with CBO's.

**Do:**
- Compare the model's premium tax credit outlays with CBO 60437's decomposition: credits for new enrollees average $5,370 a year, account for 89% of the cost increase, and 69% of that cost is for people below 400% FPL.
- Compare with the deficit paths for 61734 and S. 3385 using the projection years (`run_projection.R`).
- Read `references/score_matching_inventory.md`, rank 1, for the exact targets and pages.
- Be explicit about what the model does not produce: CBO's totals include revenue effects from employer offer changes, administrative and off-model pieces.

**Done when:** a table of model versus CBO credit outlays (levels and changes, by income band where CBO publishes it), with each difference explained or flagged, is in `choice_model/README.md`.

## 3. Two more held-out CBO scores (inventory ranks 2 and 4)

**Do:**
- **Family glitch, mirror image** (58313, Table 4): base year, tests the within-family firewall.
- **Applicable-percentage indexing** (61734, "Modify the Premium Adjustment Methodology"): a small schedule change at a different point on the demand curve.
- Use the parameters from task 1 and do not refit to these. They are tests.

**Done when:** model versus CBO coverage (and cost, if task 2 is done) for both scores is reported, with misses diagnosed.

## 4. Transition layer for temporary policies

**Why:** the static model gives the full effect in the first scored year and none after expiry. CBO's S. 3385 path is +0.4M (2026), +3.0M (2027), +4.0M (2028), +1.1M (2029); the model gives about +4.1M in 2027 and 0 in 2029.

**Do:**
- Add a documented, switchable layer: enrollment inertia or partial adjustment, and premiums set a year ahead, as CBO describes in its S. 3385 and 61734 estimates.
- Keep the steady-state results unchanged with the layer off.

**Done when:** the S. 3385 and H.R. 1834 annual paths are compared with CBO, and the layer's parameters and their source or judgment are documented.

## 5. Baseline drift in the projection years

**Why:** the 2026-2036 baseline needs year-by-year constants on Medicaid and the marketplace. Even with them, uninsured rises more than CBO's by 2036 (+10.8M vs +6.8M) and employer coverage less (+2.0M vs +3.7M).

**Do:**
- Investigate workers' premium-share path (MEPS-IC trend), reweighting to CBO's employment projections, and the outside-marketplace path.
- Run the split of the composition effect between the Medicaid and marketplace constants, which session 12 could not run because the machine was swapping.

**Done when:** the drift is reduced or each remaining difference is explained, with the alignment constants documented.

## 6. Plan-generosity spending adjustment, then `spend_scale` back to 1

**Why:** the 11% spending scale-down is a stand-in, by owner decision D1, for CBO's adjustment of spending to plan generosity. The owner has said to return `spend_scale` to 1 once the adjustment exists.

**Do:**
- Build spending that varies with plan actuarial value (induced demand), documented against the literature and CBO's descriptions in `hisim2_spec/`.
- Then set `spend_scale` to 1, re-check the base loss ratio against insurers' 1.03, and refit.

**Done when:** the adjustment is built and documented, `spend_scale` is 1, and validations are rerun. Tell the owner before switching the default.

## 7. Housekeeping (when convenient)

- Refit the 2021 utility form (`HISIM_UTILITY_FORM=2021`) on the current defaults; it still carries session 7's parameters.
- Rerun `choice_model/run_singles.R` and `choice_model/run_families.R` under the current defaults.
- Family-model artifacts: the double-coverage option for children dominating the family plan, and dual-offer couples labeled as family plans when they take two single plans (README, "Families pass 2").
- Let nondependent young adults (19-25) on a parent's plan choose other coverage. They are held constant today.

## 8. After each milestone

- Refresh the write-up. Edit `checkpoint_2026-11-26.html` and republish it to the same artifact URL, reading the artifact first: a publish to an artifact your conversation has not read is refused.
- Keep the "Have we replicated anything?" section honest: separate exact replications, fitted matches, out-of-sample matches and misses.
- Before any public number, the write-up recommends an outside review by a health-policy modeler. That is the owner's call.
