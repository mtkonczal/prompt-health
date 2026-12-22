# PROMPT Core v0.3.10 Restart Briefing & Handoff (`docs/v0310_handoff.md`)

**Purpose:** Self-contained institutional memory for starting a clean session on **PROMPT Core v0.3.10** (the final development wave before the **v0.4** final lock). Read this file plus `AGENTS.md` first when resuming work after clearing conversation history.

---

## 1. Locked Baseline State (Tag `v0.3.5`, Merged to `main`, 2026-12-21)

- **Locked Core v0.3.5 configs (never edit in place; create `v0310_*` configs for the next lock):**
  - Static `r = 0` long-run limit (`offer_outer_tol = 1e-8`): `choice_model/config/v035_literature.R`
    SHA-256: `1b40c790a64d4661df387c50830e6434e21816d7ee1c42415480d39cf9a76ba5`
  - Dynamic 10-year persistence (`r_w = 0.9339877845992543`, `offer_temp_mult = 1`): `choice_model/config/v035_persistence.R`
    SHA-256: `4bebe589b16da7bf300ccd5740b124ff48ae675bf8b22c5c0e5715375a592a74`
  - Prior regression configs preserved: `choice_model/config/v03_literature.R`, `choice_model/config/v02_literature.R`.
- **Untouched PolicyEngine cache:** `base_file/R/06_taxes_eligibility.R` is untouched (do NOT modify even a comment; its MD5 keys the ~35-minute PolicyEngine cache).
- **Regression test status:** **27/27 PASS** (`17/17` fast tests in `choice_model/ops/run_fast_tests.sh`, including 92/92 assertions in `test_v035_plumbing.R`; `10/10` slow tests in `choice_model/ops/run_slow_tests.sh`, including `check_v02_fixture` 7/7 `IDENTICAL`).
- **Key Core v0.3.5 deliverables already on disk:**
  - Interactive 7-tab HTML report: `prompt_v035_report.html` (rebuilt via `choice_model/scorecard/render_report_v035.R`).
  - Curated scorecard & markdown results: `results/scorecard_v035/{RESULTS.md, policy_scores.csv, policy_scores_persistence.csv}`.
  - Unified validation & sensitivity tables: `results/validation_v2/v035/{ladder_v035_all.csv, persistence_paths_v035_all.csv, persistence_sensitivities_v035_all.csv, closed_form_vs_inloop_v035.csv, employer_sensitivities_v035.csv, afg_kappa_refits_v035.csv, meps_did_reverse_shock_v035.csv, tol_audit_v035_*.csv, vistnes_boundB_2cycle_diag.csv, w19_*.csv, *_audit.csv}` and `results/validation_v2/tier2_real_world_scorecard_v035.csv`.
  - Full governance trail: `docs/prereg_v035.md`, `docs/v035_decisions.md` (D1-D12), `docs/v035_referee_log.md`, and independent Round 5 audits `docs/research/v035/{final_audit_opus.md, final_audit_codex.md}`.

---

## 2. What Core v0.3.5 Locked & Measured

Core v0.3.5 held Core v0.3 household Tier 1 (`beta(age, fpl)` with `eta = 0.87674`, Saltzman `mu = 0.35`, `mcd_oop_share = 0.0291`, KFF EHBS 2026 ESI design/growth, `offer_public_freeze = TRUE`, `po_solver = "anderson"`, `theta = 0`) and private AFG `kappa = (3.1854, 3.1854, 6.2281, 3.5701)e-4` strictly locked, while closing four employer-side and accounting defects:

1. **E1 (`offer_nonworker_freeze = TRUE`):** Froze `3.05M` unmatched retired/disabled/NILF offer holders (`PEIO1COW == 0 & PEMLR %in% 5:7`) plus `0.71M` gainers in both `11_employer_offers.R` and `26_medicare_buyin.R`. Self-employed (`COW 6/7`) stayed active by default with 3 freeze sensitivities archived.
2. **E2 (`offer_unmatched_priv_impute = "dw_and_p0"`):** Captured raw `NOEMP` before overwrite and imputed `(dWbar, P0)` for `1.08M` unmatched private `COW 4/5` holders (and `1.67M` gainers) from matched private donors (`100%` Level-1 hit rate in held-out `[$5k, $10k)` masking test; `dWbar` bias `+$2.80` / `-$6.81`).
3. **E3 (`ledger_esi_budget_split = TRUE`, `ledger_oasdi_cap_prorate = TRUE`, headline `ledger_holder2_mtr = FALSE`):** Replaced flat marginal payroll rates with room-based 2026 OASDI cap (`$184,500`) proration, correcting the PE 2025 (`$176,100`, `$100` forward diff) vs. 2026 (`$184,500`) embedded-OASDI overlap across `0.82M` gap-band workers and `2.08M` cap-crossers (`0.000e+00` coverage/premium invariance; `+$0.166B` on `eptc_perm`, `+$0.211B` on PO).
4. **E4 (`offer_outer_tol = 1e-8` + in-loop Markov persistence `r_w = 0.933988`):** Single shared `eo_offer_response()` helper (`0.000e+00` real-data parity between `11_employer_offers.R` and `26_medicare_buyin.R`). Fixed-cohort 10-year paths (`offer_temp_mult = 1`) run at strict `1e-8`.
5. **MBI conservation (`mbi_stable_sum = TRUE`):** Cut MBI conservation residual from `+1.875e-12 M` to `-4.84e-14 M` (`0.000e+00 B` ledger diff).

### Core v0.3.5 Headline Numbers (Under-65 Millions; 2026 $ Billions)

| Policy | Regime / Comparator | Insured | MKT | ESI | Bench. | Net Fed |
|---|---|---:|---:|---:|---:|---:|
| **Permanent ePTC** | `r = 0` limit (Urban `+4.9M`; CBO `-3.5M` ESI) | `+3.14M` | `+6.63M` | `-3.54M` | `-3.3%` | `+$41.2B` |
| | `r_w` 10-yr avg (CBO `+3.4M`, `+$35.0B`) | `+3.47M` | `+5.30M` | `-1.63M` | `-3.8%` | `+$38.8B` |
| **3-Year ePTC (2026-28)** | `r_w` Yr 3 (CBO 2028 `+4.0M`, `-2.1M` ESI) | `+3.53M` | `+5.08M` | `-1.32M` | `-3.9%` | `+$38.4B` |
| | `r_w` 10-yr avg (expires Yr 4; Yr 4-10 `-$4.44B`) | `+0.95M` | `+1.57M` | `-0.62M` | `-1.1%` | `+$11.0B` |
| **P.L. 119-21 WR + RD** | `r = 0` (CBO `-6.0M`, not held out) | `-5.27M` | `+0.05M` | `+0.18M` | `+0.0%` | `-$57.4B` |
| **Public Option** | `r = 0` limit (graded vs. Urban/RAND `+0.16-1.2M`: **MISS**) | `+1.50M` | `+2.43M` | `-3.58M` | `-12.9%` | `-$19.0B` |
| | `r_w` 10-yr avg (Yr 1 `+1.94M`; shown beside, not graded) | `+1.83M` | `+1.93M` | `-2.16M` | `-13.5%` | `-$16.4B` |
| **Medicare Buy-In (55+)** | `r = 0` (`2.63M` MBI) / `r_w` 10-yr avg | `+0.68M` / `+0.79M` | `-1.07M` / `-1.15M` | `-0.80M` / `-0.43M` | `+1.9%` / `+1.8%` | `+$5.6B` / `+$6.2B` |
| **MediKids (0-18)** | `r = 0` (**Diagnostic Appendix**; `+21.23M` any-src MCD) | `+1.18M` | `-0.81M` | `+1.32M` | `+0.6%` | `+$30.6B` |

### Owner Signed-Off v0.3.5 Exceptions (2026-12-21, Both To Fix Cleanly in `v0.3.10`)
1. **Rule 5 conservation (`< 1e-12 M`, not loosened):** 5 dynamic rows exceeded `1e-12 M` by up to `1.6x` (`primary_rw` Yr 3 perm/temp `1.522e-12 M`, `vistnes_strict_boundA` perm `1.075e-12 M`, `vistnes_strict_boundB` perm/temp `1.178e-12 / 1.234e-12 M`) due to uncompensated `data.table` summation in `p2_coverage()`. All 6 static rows passed (`<= 7.44e-13 M`).
2. **Rule 2 stop-rule deviation (`vistnes_strict_boundB` Yr 2):** Single CPS family (`pid = 3198702`, `f1` row `9241`, `wgt = 3,980`) toggling across the discrete `budget_frac = 0.30` availability cliff caused a 2-cycle (`outer_gap = 0.018`, amplitude `28.8` insured / `$2.49M`). Labeled diagnostic-only and excluded from converged ranges.

---

## 3. Core v0.3.10 Priority Backlog (Leading to Final Lock `v0.4`)

Execute **Priority 1 first** before running any large behavioral sweeps so every `v0.3.10` experiment runs 5x-15x faster.

### Priority 1: Runtime, Solver & Numerical Architecture (Prerequisite)

1. **Closed-form offer ramping + inner household/premium repricing (unanimous Owner + Opus + Codex plan):**
   - **Design:** Solve the long-run target `P*` **once**, apply `1 - r_w^t` (or `(1 - r_w^3) r_w^(t-3)` after temporary expiry) analytically to firm offers, and run ONLY the inner household/premium solve per year (with optional year interpolation on smooth permanent paths). **Never** use single-solve output scaling (breaks immediate household take-up, nonlinear repricing, and post-expiry sign flips).
   - **Benchmark evidence already measured (`results/validation_v2/v035/closed_form_vs_inloop_v035.csv`):**
     - `eptc_perm`: 10-yr avg realized offer share `29.98%` closed-form vs. `30.27%` in-loop (**`+0.29 pp`**).
     - `eptc_temp`: `13.75%` vs. `13.87%` (**`+0.12 pp`**, confirming symmetric post-expiry decay holds closely without the outer loop).
     - `medicare_buyin`: `29.98%` vs. `31.05%` (**`+1.07 pp`**; Yr 10 `+1.54 pp`).
     - `public_option`: `29.98%` vs. `31.22%` (**`+1.24 pp`**; Yr 10 `+1.81 pp`).
   - **Mandatory validation gate (Opus + Codex):** Keep one full in-loop validation run per version on the 4 headline policies (`eptc_perm`, `eptc_temp`, `public_option`, `medicare_buyin`). Switch a policy back to full in-loop if closed-form misses **10-yr avg offer share by `> 1 pp` OR 10-yr repriced fiscal cost by `> 1%`** (note: repriced fiscal-cost accuracy of the closed-form shortcut has NOT been measured yet and is an open `v0.3.10` gate!).
   - **OPEN QUESTION for whoever executes `v0.3.10` (added 2026-12-21). Investigate, then decide with the owner before the public option and buy-in path runs. The design above is still the plan until then.**
     - **The conflict:** by the numbers above, the `r = 0` target already fails the `1 pp` limit for `public_option` (`1.24`) and `medicare_buyin` (`1.07`). As written, the gate sends both back to the in-loop method, which took `5.8` and `6.3` of the `14.5` process-hours for the v0.3.5 primary paths. The full validation run on all 4 policies would repeat all `14.5`. The owner does not want another run of about 36 hours.
     - **What the miss means:** `pp` here is a share of offers lost at `r = 0`, not points of the offer rate. The implied 10-year net cost error is about `0.3%` (public option) and `0.2%` (buy-in), inferred from saved path slopes and not from new solves.
     - **Option A, keep the design and accept the miss:** relax the `1 pp` limit for these two policies and validate against saved `persistence_paths_v035_all.csv` instead of rerunning in-loop. The single-pass solve with preset offers does not exist yet: `eo_scenario(passes = 0)` sets all offer losses to zero, and `mbi_solve()` needs the same addition.
     - **Option B, solve selected years directly:** run year 1, year 10 and `r = 0` as ordinary solves with `offer_persistence_r = r_w^t`, `P_prev = NULL`, `offer_temp_mult = 1` and permanent kappa. Fill other years with a quadratic in `s = 1 - r_w^t`. No new solver code is expected, but check that the buy-in reads `offer_persistence_r` from both parameter objects. Interpolating saved v0.3.5 paths this way misses by at most `0.004M` people and `$0.010B` in any year. Estimated 10-year offer miss: `0.20 pp` or less.
       - It changes the definition slightly: each solved year uses its own long-run target, while v0.3.5 accumulates past years' targets. Worst expected year: about `$0.016B` (public option).
       - `eptc_temp` needs its own handling: solve year 3 as above, then a policy-off year 4 from that `P_state` with `offer_persistence_r = r_w`, and decay years 5-10 by `r_w` per year.
     - **Option C, keep the slow in-loop method** for these two policies.
     - **Suggested first test:** run Options A and B on `eptc_perm` only, compare offers lost, insured, ESI and net cost with the saved path year by year, and record runtimes. Bring the owner a short comparison and a recommendation.
     - **Sensitivities:** these took `25.0` process-hours in v0.3.5, more than the primary paths. Arms with one persistence rate for all firm sizes can be read off the primary curve at `s = 1 - r^t`; check this before rerunning any.
2. **Public Option inner-loop speedup (`choice_model/R/28_public_option.R`):**
   - Each PO year took ~25-40 minutes because inner CSR-load Anderson starts cold on every outer pass and recomputes static utilities on every inner iterate.
   - Warm-start `(L, L_po)` across years/outer passes and cache static utility terms inside `po_eval_mix()` to cut PO runtime ~3x-5x.
3. **Damped / Anderson outer offer loop (`choice_model/R/11_employer_offers.R`, `26_medicare_buyin.R`):**
   - Accelerates outer convergence when full in-loop is invoked and dampens discrete single-record 2-cycles (like `pid = 3198702`).
4. **Apply Neumaier compensated summation to `p2_coverage()` (`choice_model/R/16_scenario.R` / coverage aggregator):**
   - Reuses the exact `mbi_stable_sum` pattern to eliminate the 5-row Rule 5 `< 1e-12 M` floating-point exception permanently.
5. **Fix `21_v03_heldout.R` damped-500 reference harness break-order quirk:**
   - In `choice_model/validation_v2/21_v03_heldout.R:150-156`, move `if (done) break` BEFORE the extra damped update `L <- L + damp * (cp$L - L)` so the reference `damped_500` check does not step slightly past `1e-8` after converging.

### Priority 2: Diagnosed Household & Medicaid Behavioral Misses (Ordered by Impact)

All read-only diagnostic audits are already complete in `results/validation_v2/v035/`:

1. **Year-1 auto-renewal / `$0`-premium inertia (`choice_model/R/15_transition.R`):**
   - **Evidence:** W19 CMS OEP 2025->2026 by age (`w19_cms_oep_vs_model_by_age.csv`) proves a uniform `-16.8` to `-22.4 pp` overshoot across all six age bands (`0-17` through `55-64`), confirming missing Year-1 auto-renewal inertia (not age-slope miscalibration). Feb Marketplace backcast is `-22.6%` vs. `-11.9%` observed.
   - **Goal:** Sourced inertia parameter (literature-calibrated, never fit to 2025-26 OEP!) separating Year-1 transition from steady-state equilibrium.
2. **MediKids ECD dual-stacking (`choice_model/R/21_kids_family_alt.R`, `09_family_calibrate.R`):**
   - **Evidence:** Read-only audit (`medikids_ecd_base_audit.csv`) shows `obs ECD 7.23M` vs. `pred 6.84M`, fitted dual shifter `g = -0.111`, and `+20.40M` incremental dual-covered children (driving `+21.23M` any-source Medicaid vs. `+0.84M` ESI-priority). Currently quarantined as Diagnostic Appendix.
   - **Goal:** Fix/evaluate `ecd_cal_mode` and family dual-stacking mechanics so MediKids graduates out of Diagnostic Appendix.
3. **Medicaid work requirements & SIPP monthly hours volatility (`choice_model/R/17_switches.R`, `choice_model/scorecard/run_historical_tests.R`):**
   - **Evidence:** Arkansas 2018 baseline CPS hits `72.2%` loss vs. Sommers et al. `~25%`; read-only denominator audit (`arkansas_denominator_audit.csv`: `n = 44` reporting MCD, `63` adjusted, `85` applicable) and procedural order are already documented. Needs external SIPP monthly-hours volatility data (note: SIPP is NOT currently staged locally; fetch/stage first).
4. **The `budget_frac = 0.30` hard availability cliff (`choice_model/R/04_utility.R`, `08_family_utility.R`):**
   - **Evidence:** Largest behavioral sensitivity in Core v0.3 (`budget_frac = Inf` shifted `eptc_perm` `+3.12M -> +2.77M` and `$43.2B -> $37.7B`); read-only audit (`budget_frac_30pct_audit.csv`) shows it blocks at least one nongroup plan for `25.68M` family-HIU persons and `25.40M` singles, and directly caused the `pid = 3198702` 2-cycle.
   - **Goal:** Evaluate whether smoothing or replacing the hard 30% cutoff improves empirical fit without breaking Tier 1 log-utility curvature.
5. **Remaining structural misses (assess feasibility for `v0.3.10` vs. explicit scope boundary for `v0.4` final lock):**
   - **2018 silver loading (`+47.6%` vs. `+8-14%`) & held-out Tebaldi Table 3 row 4 (`-1.36% to -0.49%` vs. `-2.48% to -1.49%`):** Both stem from aggregate 3-tier metal nesting lacking multi-insurer / multi-plan Silver differentiation.
   - **`>400%` FPL expiration cliff (`-28.5%` vs. `-34.7%`) & W19 D34 ACS `50-64` delta share (`59.1%` vs. `41.3%`):** Driven by `eta = 0.8767` clamped at `[138, 400]`% FPL.
   - **Public Option insured overshoot (`+1.50M` `r = 0` vs. Urban/RAND `+0.16M to +1.2M`):** Check `28_public_option.R` hand-set constants (`util = 1.05`, `l_priv = 0.17`, `l_po = 0.08`, `lambda = 0.25`, `rho = 0.25`) and claims level (`R0 = 1.016` vs. CMS `0.842`).
   - **Benchmark silver premium feedback (`-3.3% / -3.8%` vs. CBO `-7.6% / -9.0%`)** and **unwinding ESI share (`4.8%` vs. KFF `30.2%`)**.
   - **Employer persistence refinements (optional):** Evaluate firm-age / entrant heterogeneity (since homogeneous Markov fails stationarity by `-11.7 pp`) or asymmetric drop vs. re-offer persistence if empirical literature supports it.

### Priority 3: Repo Hygiene & `v0.4` Final Lock Checklist
- Resolve `choice_model/run_projection.R:80` config default drift (currently defaults to `v02_literature.R`).
- Triage the 16 orphan tests documented in `results/validation_v2/v035/orphan_test_inventory.csv`.
- Archive local PDFs of Saltzman (2019) JHE and KFF EHBS 2026 in `references/`.
- Refresh `healthcare_model_slides.qmd` (HTML + PDF deck) once `v0.4` final lock is achieved.
- Leave untracked `esi_research.html` untouched unless owner asks to archive/remove it.

---

## 4. Operational & Governance Rules (Always Follow)

1. **Multi-agent workflow (Herdr desktop app):** Spawn fresh tabs for `v0.3.10` using `/herdr-app-panes` (`coder` Antigravity Gemini Neon High, `opus` Claude Opus 5.5, `codex` Codex Astra). Require preregistration (`docs/prereg_v0310.md`) + independent code audits BEFORE any policy score runs, and Round 5 independent final audits BEFORE lock.
2. **Scientific firewall (`AGENTS.md`):** Never fit any behavioral parameter to CBO, Urban, RAND, Tier 2 backcasts, or MEPS-IC DiD. Keep locked comparator mapping (`CBO 10-yr avg <-> fixed-2026-economy 10-yr r_w avg`; `CBO 2028 temp <-> Yr 3`; `Urban/RAND static <-> r = 0 limit`; no Year-1 grading).
3. **Compute discipline (`AGENTS.md`):** Always prefix R runs with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` and `data.table::setDTthreads(1L)`; max 1-2 R processes on 16 GB RAM; never edit a running R script; never commit `.rds`/`.log` in `choice_model/output/`.
4. **Prose & graphics:** Zero em dashes (`AGENTS.md` rule 4); use they/them for generic people; standalone HTML over Quarto; Federal Press Light Mode + System 2 palette (`#0f5c66` Deep Teal & `#d55e00` Burnt Amber) from `~/.gemini/config/rules/graphics.md`; run `anti-slop` + `anti-design-slop`; visually verify rendered HTML screenshots via Playwright before reporting done.
