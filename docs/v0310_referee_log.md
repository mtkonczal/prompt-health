# PROMPT Core v0.3.10 Independent Referee Log (`docs/v0310_referee_log.md`)

Tracks all review rounds, blocking catches, protocol deviations, and sign-offs with independent read-only peer reviewers:
- **Conductor & Programmer:** Antigravity Gemini Neon High (Herdr tab `t6m`)
- **Referee 1:** Claude Code Opus 5.6 (Herdr tab `t6n`)
- **Referee 2:** OpenAI Codex GPT-6.3-Astra (Herdr tab `t6p`)

---

## Round 0: Scoping Review of `docs/v0310_handoff.md` (2026-12-21)

- Both `t6n` (Opus 5.6) and `t6p` (Codex Astra) independently converged on making `v0.3.10` a **numerics, hygiene, and labeled-sensitivities release** with zero headline behavioral changes (`Tier 1`, `kappa`, `r_w`, `budget_frac = 0.30` strictly locked).
- **Runtime architecture consensus:** Option A already misses the `1 pp` gate (`1.24 pp` PO, `1.07 pp` MBI). Both recommended **Option B** ("single-target persistence", direct solves at `Yr 1, 5, 10` with quadratic interpolation in scalar `s = 1 - r^t`, `r = 0` as out-of-sample check) for PO and MBI, keeping ePTC on full Option C in-loop (reusing identical Yr 1-3).
- **Critical technical traps caught before coding:**
  - Opus caught the `uniroot` `1e-5` vs. outer `1e-8` mismatch (must tighten `prem_root_tol` before warm-starting), subsidized nongroup PTC dependence on `phi_S` (never cache subsidized NG or `SM1*/SM2*`), `mbi_setup()` dual-`prm` synchronization, and wide CLI config drift (`run_projection.R`, `run_scorecard.R`, `run_historical_tests.R`, `02_backcast_real_world.R`, plus `README.md:46` 5th positional arg).
  - Codex caught MBI `B$base_cal$prm` vs. `B$prm` sync, PO cache keying by offer state including split rows, `21_v03_heldout.R:153` break order, and strict `checks_pass` separation of pool convergence from offer convergence.
- **Owner rulings (2026-12-21):** Mike approved D1-D6, explicitly prohibiting any automatic 12-hour Option C fallback if Option B failed a gate, moving structural Medicaid/MediKids and benchmark-silver work into `v0.3.15`, and reserving `v0.4` for final launch lock.

## Round 1: Preregistration Audit (`docs/prereg_v0310.md`)

- **Claude Opus 5.6 (`t6n`):** `APPROVE WITH EDITS` (4 blocking: E1 hold method fixed in Stop Rule 2 parity, comparing Option B Yr 5/10 vs. standalone OFF nodes rather than Option C; E2 add `prem_inner_tol = 1e-11` so warm/cold parity is achievable; E3 drop MBI from start-independence claim due to `$0.50` band and start every MBI node from `P_pop`; E4 run `vistnes_strict_boundB` with `offer_cycle_diag = TRUE`, exempt from convergence/parity).
- **Codex Astra (`t6p`):** `APPROVE WITH EDITS` (5 edits: method-fixed parity + separate Yr 5/10 OFF checks; scalar-`r`-only interpolation + label `abraham_r_est` Yr 8-10 extrapolation; re-evaluate signed post-root residual & expose `any_cap_hit`; full-path Vistnes replay + exclusive conservation; `S1` `prem$C` check & `S4` bundled calibration framing).
- **Disposition:** All blocking and non-blocking edits adopted into `docs/prereg_v0310.md` before any code edit.

## Round 2 & Round 2B: Pre-Scoring Code & P1 Parity Audit

- **Round 2 catches (blocking before scoring):**
  1. **B1 (Both Opus & Codex):** `eo_persistence_path()`, `eo_persistence_option_b()`, and `mbi_persistence_path()` read nonexistent `ledger$residual_B` (always 0), and EO Option B used `other_fed_B` as a balancing plug -> replaced with exact `eo_ledger_components()` summing every ledger line independently with zero plug.
  2. **B2 (Opus):** Absolute `gap2 < 1e-8` cycle detector false-fired on damped converging oscillations (`69/200` at `rho = 0.55`, `200/200` at `rho >= 0.70`) -> replaced with relative `gap2 < 1e-3 * outer_gap` on two consecutive passes in both `R/11` and `R/26` + synthetic unit test.
  3. **B3 (Opus):** `run_scorecard.R` and `run_historical_tests.R` defaulted `--out` to locked `results/scorecard_v02/*.csv` -> made `--out` (and `--rds-dir`) mandatory for non-dry runs.
  4. **B4 (Opus):** `stopifnot()` in Option B helpers ran before saving nodes -> added immediate per-node RDS/CSV writes and returned `checks_pass` flags.
  5. **Codex R2 #2-#4:** Restored exact legacy cold bracket expansion when `po_warm_start = FALSE`; gated `is.finite(budget_frac)` at `R/28:222` and `R/26:416,441,584` before `S1`; strengthened `reuse_inforce` metadata check; disabled `active` masking when `po_esi_on(prm)`.
- **Round 2B re-audit & P1 real-data parity (`p1_parity_v0310.csv`: 33/33 PASS):**
  - Both Opus and Codex caught `lp$s_enr[type == ...]` vs. `group == ...` in `R/11:825-828` (blocking for `vistnes_strict_boundB`), fixed before launch.
  - Both independently verified `33/33` P1 parity checks PASS and approved launching Phase 2 scoring.

## Live Phase 2 Audit Interventions (2026-12-22)

1. **Stale Phase 2B process caught by Opus (`t6n`):** After static `medicare_buyin` triggered a `1.15e-4` step residual on an intermediate secant probe in `mbi_solve_aca()`, we added the guarded bracketed-jump branch in `R/10`, `R/26`, `R/28`. Opus caught that the running Phase 2B PID (`92991`) had sourced pre-fix `R/` code -> immediately cancelled `task-295`, preserved its saved PO Option B nodes (`optb_po/po_optb_y{1,5,10}.rds`), and restarted Phase 2B (`task-402`) on updated code.
2. **Jump flag propagation & width cap caught by both Codex (`t6p`) and Opus (`t6n`):** Exposed `prem_discontinuous`/`prem_jump_width` in `R/16` and `R/11`, `aca_discontinuous`/`prem_resid`/`prem_jump_width` in `R/26`, enforced exact `inner_gap < inner_tol`, jump width `< 1e-2`, post-`phi_pick` bound recheck, and fail-closed `no_prem_jump`/`no_aca_jump` in Option B `checks_pass`. Verified via synthetic `2e-4` (flagged) and `2e-2` (hard-stopped) unit tests (`test_v0310_plumbing.R`: 58/58 PASS).
3. **N4 `$1.76` vs. `$1.00` warm-vs-cold net cost (`p1_n4_warm_cold_enr_cost_v0310.csv`):** Both referees insisted on recording `1.76e-9 B > 1e-9 B` as `FAIL` rather than waiving unilaterally -> logged in `docs/prereg_v0310.md §6` before MBI Option B finished, and explicitly approved by owner Mike Konczal on 2026-12-22 08:17 EST along with the discrete-jump guard.
4. **Phase 2A log audit:** Verified `task-341` had zero discrete-jump warnings across all 20 ePTC Option C years and 3 Option B nodes; only static MBI logged a single `2.74e-4` (`<< 1e-2`) warning on an intermediate probe (`aca_disc = FALSE` at final equilibrium). Added `prem_*` columns to `eo_persistence_path()` after `task-341` exited.

## Round 5 & Round 5B: Independent Final Audits (2026-12-22)

- **Round 5 initial verdicts:** Both Claude Opus 5.6 (`t6n`, `HOLD (narrow)`) and Codex Astra (`t6p`, `HOLD final lock, headline scores supported`) independently verified all locked config SHA-256 hashes, untouched `v0.3.5` configs and `06_taxes_eligibility.R`, `54/54` static parity, `16/16` Yr 5/10 OFF parity, all 20 ePTC Option C years (max net diff `3.13e-4 B`), PO and MBI Option B gates (`0.1951 pp / 0.0426%` and `0.1918 pp / 0.0405%`), `damped_500` held-out check (`<= 9.14e-9`), and firewall compliance, while flagging 3 narrow lock-closure items: (1) `vistnes_strict_boundA` Years 8-10 absent from N1 (`28/31`), (2) `tier2_real_world_scorecard_v0310.csv` missing `--post-revision` metadata, and (3) wording/scope precision on `boundA` Year 8 cause, `S1`/`S3` scope, MBI wall vs. node runtime (`187.6 min` / `2.00x` vs. `184.3 min` / `2.04x`, noting `> 3x` miss), MBI Option B intermediate jumps, PO saved-node `prem_discontinuous = NULL`, PO static label, and N4/N5 deviation labels.
- **Closure & Round 5B verdicts:** Re-ran `02_backcast_real_world.R --post-revision` (`44/44` identical status and `information_set` vs. `v0.3.5`, max diff `5.136e-5`), completed `vistnes_strict_boundA` Years 1-10 under `v0.3.5`-tolerance pure summation isolation (`31/31` exclusive conservation `< 1e-12 M`, max Neumaier `3.53e-13 M`; `11/31` non-NA `any_source`/ledger verified, 20 diagnostic-only `boundB` rows left `NA` and scoped in `§6.8`), and applied all text/archive fixes.
  - **Claude Opus 5.6 (`t6n`):** **`APPROVE WITH EDITS`** (verbatim audit archived in `docs/research/v0310/final_audit_opus.md`; HOLD lifts upon Mike's explicit approval of `§6.8`, plus `§6.1`/`§6.7`, and the final lock commit bundling all `R/`, tests, scripts, docs, results, and HTML).
  - **Codex Astra (`t6p`):** **`APPROVE WITH EDITS`** (verbatim audit archived in `docs/research/v0310/final_audit_codex.md`; headline scores approved, `§6.8` explicitly scoped for the 20 diagnostic-only `boundB` `NA` `any_source`/ledger fields pending owner sign-off).
- **Final lock clearance (`2026-12-22 17:32 EST`):** Owner Mike Konczal explicitly approved deviations `§6.1`, `§6.7`, and `§6.8` (`docs/prereg_v0310.md §6.9`), lifting both referees' Round 5B holds for the single complete lock commit on branch `v0.3.10`.
