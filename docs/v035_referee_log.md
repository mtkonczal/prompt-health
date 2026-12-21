# PROMPT Core v0.3.5 Independent Referee Log (`docs/v035_referee_log.md`)

Tracks all review rounds, accepted amendments, and resolutions with independent referees:
- **Referee 1 (Claude Opus 5.5, Herdr tab `t66`)**
- **Referee 2 (Codex Astra GPT-6.3, Herdr tab `t67`)**
- **Dedicated Coder (Antigravity / Gemini Neon High, Herdr tab `t65`)**

---

## Round 0 & Round 1: Scoping & Audit of `esi_research.html`

- Independent Round 0 memos (`r0_conductor.md`, `r0_opus.md`, `r0_codex.md`) + read-only codebase/data inventory (`code_inventory.md`) + Round 1 cross-reviews (`r1_opus.md`, `r1_codex.md`) converged on five major catches against `esi_research.html`:
  1. Public Option sign error (`offers = none` raises PO insured `+1.47M -> +1.98M`, farther above Urban/RAND).
  2. IRC §4980H constant-law cancellation in `P1 = plogis(qlogis(P0) + kappa * dWbar)` and `~2.5` logit-unit inconsistency with AFG `kappa_100_999`.
  3. `kappa * P0 * (1 - P0)` is already monotonically decreasing in firm size; first-order drops are invariant to `P0` after AFG `kappa` re-solve.
  4. MEPS-IC 2025 `I.B.2` (`1000+ = 96.3%`, SE `0.58`) matches Core v0.3 `0.9657`; `98.15M` vs. `84.53M` is workplace offers vs. personal eligibility (`I.B.2 x I.B.2.a`).
  5. Local data gaps (SIPP, raw BDS, union variables missing ~83%) and existing code switches (`ledger_tax_rate_split()`, `ecd_cal_mode`).

## Round 2: Owner Pushback on Non-Frictionless ESI -> Option A Consensus

- Owner Mike Konczal ruled to defer Medicaid/MediKids model changes but address post-ACA employer persistence in v0.3.5.
- Opus (`r2_opus.md`) and Codex (`r2_codex.md`) independently converged on the in-loop MEPS-IC Markov-persistence offer recursion (`P_{i,t} = P_{i,t-1} + (1 - r_s)(P*_{i,t} - P_{i,t-1})`), paired with hygiene fixes (`COW 0 & PEMLR 5/6/7`, `COW 4/5`, `I.B.2` bridge/arm, `18_ledger.R` OASDI cap, `21_v03_heldout.R:60`, W19 checks, MEPS-IC DiD, and read-only audits). Owner approved Option A on 2026-12-19.

## Round 3: Preregistration Review (`docs/prereg_v035.md`)

- **Claude Opus 5.5 (`t66`):** `APPROVE WITH CHANGES` (4 blocking: B1 employee-weighted `r_w`, B2 E3 cap-crossing + low-MTR floor fix, B3 locked comparator mapping, B4 single factored `eo_offer_response()` helper + cross-impl test; 5 non-blocking N1-N5).
- **Codex Astra (`t67`):** `APPROVE WITH CHANGES` (Exhibit 1 Year-5 `37.99%`, Exhibit 2 synthetic sample gap `~26.4k` vs `~21.9k` + `25-99` straddle bounds, E2 raw `NOEMP` binning before overwrite & fixed `P0`, E4 outer convergence `< 1e-8` cap 100 vs legacy 2-pass `E0`, E3 cap-crossing + low-MTR audit, `2012-2016` DiD window, descriptive firm-age check).
- **Disposition:** **ALL blocking and non-blocking items accepted and incorporated into `docs/prereg_v035.md` before any code edit or policy run.**

## Round 4: Phase 2 Code Audit & Real-Data C3 Pre-Phase-3 Gate

- **Implementation (`v035-coder`, `t65`):** Implemented inert-by-default plumbing for E1 (`offer_nonworker_freeze`), E2 (`offer_unmatched_priv_impute`), E3 (`ledger_oasdi_cap_prorate`, `ledger_holder2_mtr`), E4 (`offer_persistence_r`, `offer_outer_tol`, `offer_outer_maxit`, `eo_persistence_path`, `mbi_persistence_path`), `offer_selfemp_freeze`, `mbi_stable_sum`, and `21_v03_heldout.R:60` pure Silver shock across 9 modified files + `choice_model/tests/test_v035_plumbing.R`. `base_file/R/06_taxes_eligibility.R` untouched.
- **Initial Independent Audits (`code_audit_opus.md`, `code_audit_codex.md`):**
  - Caught 5 blocking issues before any policy score ran:
    1. **PE 2025 vs 2026 OASDI cap mismatch (`$176,100` `$100` forward diff vs `$184,500`):** 360 workers in `[$176,100, $184,500)` already lacked employee OASDI in `pe_fed_payroll_mtr_wages` -> fixed with `ee_oasdi_embedded = 0.062 * pmin(pmax((176100 - wages) / 100, 0), 1)`, hand-tested at `$176,050 / $180,000 / $184,500`. Disclosed employee-first cap allocation and the `[$176,100, $184,500)` vintage-band exception to legacy below-cap identity.
    2. **Bundled holder-2 MTR attribution (`ledger_holder2_mtr`):** Split out behind separate inert switch (`FALSE` default). Locked Opus NOTE 1 in `docs/prereg_v035.md` before Phase 3: headline E3 = E3b (`ledger_oasdi_cap_prorate = TRUE`, `ledger_holder2_mtr = FALSE`) on all 6 policies (avoids PO `S12/SPO12` `f_pub` guard), with E3a (`ledger_holder2_mtr = TRUE`) reported as sensitivity on non-PO policies.
    3. **Outer convergence state consistency:** Fixed `eo_scenario()` and `mbi_solve()` to check `max(|d|, |g|, |P_eff|)` against `offer_outer_tol` and commit the last price-solved state so `lp/e`, `dv`, `passes[.N]`, `holders`, `gainers`, and `P_state` belong to one exact converged state.
    4. **E4 edge guards:** Added exact `dWbar == 0 -> P* = P0` zero-shock guard (eliminating `1.11e-16` logit round-trip drift), strict `P_eff in (0, 1)` check, refusal of persistence without synthetic firms, and refusal of `eo_persistence_path` on `offers$mode = "none"`.
    5. **MBI E0 bit-identity:** Gated `fPM = fP - fPB` and Neumaier summation behind inert `mbi_stable_sum = FALSE` (turned `TRUE` in `v0.3.5`).
- **Re-Audits:**
  - **Claude Opus 5.5 (`t66`):** `APPROVE FOR PHASE 3` conditional on C3 real-data gate.
  - **Codex Astra (`t67`):** `APPROVE FOR PHASE 3` conditional on C3 real-data gate (independently re-ran `test_v035_plumbing.R`, verified shuffled `f1/f2` parity exact and nonzero outer gap `3.52e-13`).
- **C3 Real-Data Gate Verification (Conductor `t64`):**
  - `bash choice_model/ops/run_fast_tests.sh`: **17/17 PASS** (`92/92` assertions in `test_v035_plumbing.R`, `failed=0`).
  - `choice_model/tests/check_v02_fixture.R`: **7/7 MATCH (`IDENTICAL`)**.
  - `choice_model/validation_v2/v035_c3_gate.R` (`results/validation_v2/v035/c3_gate_summary.csv`):
    - E0 `eptc_perm` vs locked `results/scorecard_v03/policy_scores.csv`: `max abs diff = 3.553e-14` (double-precision exact).
    - `mbi_stable_sum` hygiene check on real data at locked v0.3 MBI solution: legacy `FALSE` conservation residual `+1.875e-12 M` -> `TRUE` `-9.681e-14 M` (`< 1e-12 M`); `max coverage diff = 1.762e-12 M`, `max ledger diff = 0.000e+00 B`.
    - Opus B4 real-data parity (`mbi_offer_dv()` inert buy-in vs `eo_offer_response()` on full CPS `base_cal`): **`0.000e+00`** across all 4 regimes (`E0`, `E1`, `E2`, `E4`).

## Round 4b (2026-12-20): Secondary Persistence-Sensitivity Outer Tolerance Governance Check

- **Proposal (Conductor + Owner):** Keep all headline runs (`E0..E4_r0_conv`, primary 10-yr `r_w` paths on all 4 offer-responsive policies, `COW 6/7`, `I.B.2`, AFG `500+` CI, `kappa_1000p = 0`, `p3_switch_a` DiD) at strict `offer_outer_tol = 1e-8`, while running secondary 10-yr persistence sensitivity arms at `offer_outer_tol = 1e-4` so no preregistered arm is dropped.
- **Claude Opus 5.5 (`t66`):** `CONCUR`, conditional on: (1) paired `1e-8` vs `1e-4` error check on `abraham_r_est` for **both** ePTC and PO, rerunning at `1e-8` if max error exceeds `1%` of the arm's distance from `primary_rw`; (2) explicit `outer_tol` column and no mixed-tolerance differences; (3) no headline number, stop rule, or comparator mapping uses `1e-4`.
- **Codex Astra (`t67`):** `CONCUR`, conditional on a dated protocol deviation, paired accuracy checks for each affected policy, and strict reruns if numerical differences could alter conclusions.
- **Disposition:** Accepted all conditions; dated protocol deviation recorded in `docs/prereg_v035.md` before changing any secondary arm tolerance.
- **Follow-up Addendum (2026-12-20, owner-approved, Opus `t66` & Codex `t67` concurred):** `tol_audit_v035_eptc.csv` passed `eptc_perm` (`0.036%` max) but tripped `1.0114%` on `eptc_temp` Year-10 net federal cost (`$0.55M` on `$54.5M`), automatically keeping `abraham_r_est_ci_lo/hi` and `abraham_ex2_boundA/B` at strict `1e-8`. Under owner + referee concurrence, remaining 5 secondary ePTC arms use `1e-4` (`eptc_perm`) and `1e-5` (`eptc_temp`, gated on paired `1e-5` audit across all four Year-10 metrics and 23 total metrics `< 1%`), and secondary 10-year PO sensitivities are trimmed to `abraham_r_est` (strict `1e-8` + paired `1e-4` audit) and `bds_replacement` (disclosed as a protocol deviation; no inferred Vistnes/Ex2 numbers presented as PO runs).


---

## Round 5 (2026-12-21): Independent Final Audit Before Release

- **Claude Opus 5.5 (`t66`, `docs/research/v035/final_audit_opus.md`):** **`APPROVE WITH EDITS`** (zero numeric/model blockers; independently verified both locked SHA-256 hashes, zero changes under `choice_model/R`, `choice_model/config`, or `base_file` since lock commit `15dc992`, Tier 2 `0.000000` diff across 44/44 rows, all three tolerance audits, all four closed-form vs. in-loop gaps, MBI `-4.84e-14 M`, and ledger `0.00`). Required 3 labeling edits (`E1`–`E3`) plus 3 minor fixes (`M1`–`M3`).
- **Codex Astra (`t67`, `docs/research/v035/final_audit_codex.md`):** **`APPROVE WITH EDITS`** (independently verified both SHA-256 hashes, Tier 2 byte-identity, ladder-to-scorecard reconciliation, 40 annual persistence rows, federal component reconciliation `< 1e-9 B`, all 20 DiD contrasts, AFG refits, paired tolerance ratios, and all four closed-form gaps). Required dating/signing off the Rule 5 and Rule 2 exceptions, correcting D10 and prereg line 64/29/117, labeling temporary `r = 0` as legacy discounted, and noting repriced fiscal accuracy remains open in D12.
- **Disposition (all edits applied on 2026-12-21):**
  1. **Rule 5 conservation exceptions (Opus E1 + Codex #1):** Dated `2026-12-21` addendum added to `docs/prereg_v035.md` and `docs/v035_decisions.md` (D7) + `prompt_v035_report.html` listing all 5 rows exceeding `< 1e-12 M` (`primary_rw` Yr 3 perm & temp `1.522e-12 M`, `vistnes_strict_boundA` perm `1.075e-12 M`, `vistnes_strict_boundB` perm `1.178e-12 M` and temp `1.234e-12 M`); threshold explicitly not loosened, scheduled for Neumaier fix in `p2_coverage()` in v0.3.10.
  2. **Public Option comparator lock (Opus E2):** Reworded KPI card, callout, D6, and `RESULTS.md` so only `r = 0` (`+1.50M`) is graded against Urban/RAND (`+0.16M to +1.2M`, miss), while persistence path Yr 1 (`+1.94M`) and 10-yr avg (`+1.83M`) are displayed alongside without grading.
  3. **Rule 2 stop-rule deviation on `vistnes_strict_boundB` (Opus E3 + Codex #2):** Dated `2026-12-21` deviation logged; both perm & temp paths labeled **diagnostic only** and **excluded from converged sensitivity ranges**; stated explicitly that `allow_2cycle` was enabled post-failure for this arm only, carrying half A into Year 3, and distinguishing CSV counts (`1` holder + `10` gainers moving `> 1e-4`, Yr-2 diff `28.8` ins / `132.1` ESI / `$2.485M`) from the standalone diagnostic log (`task-1078.log`, `pid = 3198702`).
  4. **Exact labels & minor fixes (Opus M1–M3 + Codex #3 + rounding edits):** Updated `docs/prereg_v035.md` lines 29 (`18.53%`), 64 (`E0-E3` legacy 2-pass vs. 6 static finals + 40 primary years at `1e-8`), and 117 (`29.98%` / `70.02%`); blanked `cum7_post_net_fed_b` (`NA`) for permanent policies in `v035_assemble_scorecard.R`; matched CBO 2028 temporary ePTC (`+4.0M`, `-2.1M` ESI) to Yr 3 (`+3.53M`, `-1.32M` ESI) and labeled static `eptc_temp r = 0` as legacy discounted; explicitly defined `tol_audit_v035_po.csv` as pooled max/max ratio; and noted repriced fiscal-cost accuracy remains an open v0.3.10 gate in D12.
- **Owner Release Sign-Off (2026-12-21):** Owner Mike Konczal signed off on both dated stop-rule exceptions (Rule 5 conservation 5-row numerical exception and Rule 2 `vistnes_strict_boundB` diagnostic-only deviation) per group consensus, approved release/tag `v0.3.5` and merge to `main`, and designated the next development cycle `v0.3.10` (`v0.4` reserved as final lock; handoff briefing in `docs/v0310_handoff.md`).
