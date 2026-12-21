# PROMPT v0.3.5 Scoping Consensus Memo (`docs/research/v035/consensus_memo.md`)

**Date:** 2026-12-19  
**Team:** Conductor (`t64`, Gemini Neon High), Researcher-Reviewer 1 (`t66`, Claude Opus 5.5), Researcher-Reviewer 2 (`t67`, Codex Astra GPT-6.3), Coder (`t65`, read-only codebase/data inventory).  
**Sources:** `BRIEF.md`, `code_inventory.md`, `r0_conductor.md`, `r0_opus.md`, `r0_codex.md`, `r1_opus.md`, `r1_codex.md`.

---

## 1. Executive Consensus

All three researcher-reviewers (Conductor, Claude Opus 5.5, Codex Astra) independently audited `esi_research.html` against the actual R source code, local data files, and PROMPT's firewall, then cross-reviewed in Round 1. We reached **full 3-way consensus**:

1. **Scope v0.3.5 as a disciplined, household-Tier-1-locked release focused on employer-offer estimand hygiene, verified bugs, fiscal/accounting reconciliation, and ready-to-run held-out/diagnostic audits.** Keep `beta(age, fpl)`, `eta`, `mu`, household utility, shifters, and `offer_temp_mult` locked at Core v0.3 (`v0.3.0`).
2. **Do NOT inject unanchored steady-state firm frictions or behavioral IRC §4980H scoring into v0.3.5.** Every friction mechanism in `esi_research.html` either cancels algebraically in constant-law policy runs (§4980H), double-counts CV (`gamma_out`), imports the wrong estimand (Craig carrier-switching / Handel employee inertia as firm termination cost `C_drop`), or lacks local data and empirical identification (Calvo review hazard, Bellman reversal hazard, raw BDS, CPS union coverage missing for ~83% of workers).
3. **Expect and publish widened misses where they occur.** Cutting spurious employer offer drops moves Public Option net insured **higher** (toward `+1.98M` at `offers = none`, farther above Urban/RAND `+0.16M to +1.2M`) and pushes permanent ePTC insured higher (toward `+3.62M` at `offers = none`, past CBO `+3.4M`). We preregister these signs upfront and report them plainly.

---

## 2. Five Major Findings from Auditing `esi_research.html` Against Code and Data

1. **Public Option sign error in `esi_research.html`:** `esi_research.html` claims frictionless employer dropping drives Public Option insured (`+1.47M`) above Urban/RAND (`+0.16M to +1.2M`). In fact (`results/scorecard_v03/RESULTS.md`), turning offers off raises Public Option insured to **`+1.98M`** (ESI `-3.91M -> -1.53M`) because dropped workers partially fall into uninsurance. Making ESI stickier widens the Public Option insured overshoot rather than closing it.
2. **IRC §4980H constant-law cancellation and logit inconsistency:** In `11_employer_offers.R:448-449`, `P1 = plogis(qlogis(P0) + kappa * dWbar)`. Under constant-law reforms (ePTC, Public Option, MBI), statutory §4980H(a) penalties are identical in baseline and scenario and cancel out of `dWbar`. Adding §4980H on top of post-ACA 2025 MEPS-IC `P0` double-counts the mandate. Further, applying full statutory pre-tax §4980H (~`$4,050/worker` at 300 employees) at Core v0.3's `kappa_100_999 = 6.23e-4` equals ~`2.5 logit units`, implying an implausible pre-ACA `P0 ~ 0.64` unless perceived compliance `rho << 1` or penalty dollars do not equal WTP dollars. Finally, `synthetic_firms_M_v6.rds` samples 8/24/48/72 peers with replacement and cannot represent legal controlled groups, monthly FT rosters, or joint PTC triggers.
3. **`kappa` is not inverted, and `P0` barely moves first-order drops once `kappa` is re-solved:**
   - Per-dollar probability sensitivity is `kappa * P0 * (1 - P0)`, which is already **strictly decreasing** in firm size (`7.9, 4.2, 2.6, 1.2` x `10^-5` across `lt25, 25-99, 100-999, 1000+`). Option B's restriction `kappa_1000p <= kappa_100_999` already holds (`3.57 < 6.23`).
   - At first order, `d ~ kappa * (1 - P0) * |dWbar|`, and `kappa` is solved to hit AFG's target, so raising `P0` cancels out of first-order drops while scaling **gains** (`g ~ kappa * P0 * dWbar`) up roughly proportionally to `kappa`.
4. **MEPS-IC 2025 `I.B.2` (already inside `ic25_ia_g.pdf` on disk) refutes the "99% at 1000+" claim and explains `98.15M` vs. `84.53M`:**
   - `build_synthetic_firms.R:104` reads `I.A.2` (establishment offer %: `1000+ = 96.6%`). Verified inside `data/raw/meps_ic_2025_2026-12-09/ic25_ia_g.pdf`, employee-weighted `I.B.2` at `1000+` is **`96.3%`** (SE `0.58 pp`), matching Core v0.3's `0.9657` holder mean; `I.B.2` differs mainly at `<10` (`30.9%` vs. `23.8%`), `25-99` (`79.3%` vs. `75.9%`), and `100-999` (`96.4%` vs. `94.2%`).
   - `sum(w * P0) = 98.15M` counts workers at offering establishments (`I.B.2`), while `84.53M` CPS `NOW_OWNGRP == 1 | ESICOULD == 1` counts *personally eligible* workers (`I.B.2 x I.B.2.a`, e.g., `96.3% x 80.9% = 77.9%` at `1000+`). Forcing `P0` to equal CPS eligibles is a category error. Worse, at `<10`, `I.B.2` (`30.9%`) sits below selected CPS eligibility (`37.0%`), showing sample-selection mismatch that makes blind raking unsafe.
5. **Verified local data gaps and existing code switches (`code_inventory.md`):**
   - **Missing on disk:** SIPP monthly microdata, raw Census BDS files, pre-ACA 2008-10 MEPS-IC tables, and almost all secondary papers cited in `esi_research.html` (Craig, Handel, Vistnes, Lennon, Gruber-Lettau, Drake, Rev. Proc. 2025-26/2026-22, etc.). CPS union variables (`A_UNMEM`, `A_UNCOV`) exist only in raw `pppub26.csv` for the ~1/4 ORG subsample (~83% missing for synthetic-firm workers).
   - **Present on disk:** CMS OEP 2025 and 2026 State-Level PUFs (exact age bands `0-17` through `65+`), ACS PUMS 2019/2022-2024 (D34 `>=400%` age share), MEPS-IC 2025 `ic25_ia_g.pdf` (`I.B.2` and `I.B.2.a`), SUSB 2022 (`500-749`, `750-999`, `1000+`).
   - **Already plumbed in code:** `18_ledger.R:285-296` already has `ledger_tax_rate_split()` capping employer+employee OASDI at `$184,500`, and `26_medicare_buyin.R:1038` already turns it on while the main Core v0.3 ledger leaves it off (inconsistent with `esi_passthrough_oasdi_cap = TRUE` on the wage side in `18_esi_contrib.R:177-186`). `09_family_calibrate.R:282-298` already has `ecd_cal_mode = "target"` (`1.51M`).

---

## 3. Proposed v0.3.5 Scope and Attribution Ladder

### 3.1 Employer Package (Household Tier 1 Locked)

Apply identical unmatched-holder rules across **both** `11_employer_offers.R` and the separate MBI offer loop in `26_medicare_buyin.R:689-710`, attaching `PEMLR` explicitly to both holder and gainer tables and guarding both drops (`d = 0`) and gains (`g = 0`).

| Rung | Change | Headline Status | Refit | Notes |
|---|---|---|---|---|
| **E0** | Bit-identical reproduction of Core v0.3 (`R3c`) + `R3b` reference | Reference | None | Fixture gate |
| **E1** | Freeze unmatched `PEIO1COW == 0 & PEMLR %in% c(5, 6, 7)` (retired, disabled, other NILF; `3.046M` holders, `0.228M` v0.3 ePTC lost offers) | **Headline** | None | `P1 = P0, d = g = 0`; report matched-private sensitivity; tabulate remaining `COW 0` / `COW 8` separately |
| **E2** | Unmatched private `PEIO1COW %in% c(4, 5)` (`1.87M` holders): impute worker-weighted donor mean `dWbar` and firm `P0` from matched private donors by `(NOEMP size, expansion, wage)` with min cell `n >= 30` fallback | **Headline** | None | Show signal-only then donor `P0` at fixed `kappa`; validate via held-out masking of matched private workers near `$5k` cutoff |
| **E3** | Unmatched self-employed `PEIO1COW %in% c(6, 7)` (`~2.0M` holders, `~0.27M` v0.3 lost offers) | **Owner Decision (Q2)** | None | Recommend keeping v0.3 rule as headline (outside AFG sample, no clean anchor either way) and publishing joint + separate `COW 6` / `COW 7` freeze arms |
| **E4** | Workplace-to-holder denominator bridge (`all private -> I.B.2 offering workplace -> I.B.2 x I.B.2.a eligible -> CPS own/could 84.53M -> modeled holders 77.47M`) + clip/donor-sorting audit | **Mandatory Diagnostic** | None | Extracts `I.B.2` and `I.B.2.a` (estimates, SEs, flags) from local `ic25_ia_g.pdf` |
| **E5** | Employee-weighted `I.B.2` `P0` arm (first at old `kappa` for decomposition, then re-solved to AFG; check both drop and offer-gain shocks) | **Separate Sensitivity Arm (Owner Decision Q3)** | `kappa` only | Recommend keeping `I.A.2` in headline until workplace vs. eligibility transitions are separated (given `<10` `30.9%` vs. `37.0%` reversal) |
| **E6** | IRC §4980H statutory exposure appendix (monthly FTE, 30-FT reduction, `(a)` vs. capped `(b)`, zero-trigger bounds) + logit-unit consistency check vs. Lennon (2021) | **Diagnostic Appendix Only** | None | Zero behavioral term, zero fitted `rho`, zero ledger change in v0.3.5 |
| **E7** | Large-firm `1000+` sensitivity bracket: pooled 500+ AFG 95% CI endpoints (`-0.2152`, `-0.0302`, jointly re-solved) + `kappa_1000p = 0` stress arm (displaying broken AFG residual) | **Reported Sensitivity** | `kappa` per arm | Never selected |

### 3.2 Non-Employer v0.3.5 Scope (Bugs, Accounting, Held-Outs, Diagnostics)

1. **`21_v03_heldout.R:60` `SM1S/SM2S` fix:** Shock `0.01 * (C[SMkS] - C[Sk])` (pure net Silver component, leaving worker ESI untouched); test zero net Silver; publish old and new 7-bin series (preregister weaker/unchanged).
2. **Deferred W19 held-out checks (both on disk):**
   - **CMS OEP 2025 -> 2026 by age band** (`0-17, 18-25, 26-34, 35-44, 45-54, 55-64`) on common geography, reconciling suppressed/65+ counts and separating plan selections from effectuations.
   - **D34 ACS `>=400%` age share** (ages 50-64 among under-65 direct purchasers, ACS 2023+24 vs. MKT+OFF, labeled **post-revision** because seen under v0.2; add strict `>400%` separately).
   - Drop Saltzman-by-age as a held-out check (retired under V5; descriptive only if ever noted).
3. **`18_ledger.R` OASDI-cap reconciliation (separate fiscal-only rung):** Audit `ledger_esi_budget_split = TRUE` across below/crossing/above `$184,500` wages, missing wages, dual holders, low MTRs, `mbi_ledger()` (already `TRUE`), and `ledger_path_lines()` (`18_ledger.R:738-740` omits the switch). Reconcile the inconsistency with `esi_passthrough_oasdi_cap = TRUE` before flipping the default; disclose as output-changing if adopted.
4. **Read-only diagnostic audits (no behavioral change in v0.3.5):**
   - **Arkansas work-rule denominator audit (`run_historical_tests.R:49-82, 106-145`):** Reconcile why AR `pct_target_lost` is `72.2%` vs. national `28.7%`, audit procedural draw order and restoration, and verify Sommers et al.'s denominator ("required to report") before investing in SIPP.
   - **MediKids ECD dual-stacking audit:** Tabulate fitted dual shifter `g`, v6 child duals (`1.485M` reported + `4.819M` imputed), forced choices, EF/EPO/ECD flows by child count, and separate `+21.23M` any-source Medicaid from `~+20.4M` incremental duals. Keep locked base family calibration untouched.
   - **30% `budget_frac` tabulation:** Count positive-cost exclusions and observed-alternative overrides by FPL and age (retain V13 `budget_frac = Inf` sensitivity).
5. **Hygiene & numerical precision:** Run `mbi_lambda` `{0.1, 0.5}` bracket; inventory orphan tests; document `run_projection.R` drift; restore `analysis/fit_uninsured_wealth.R` and PO constant provenance (or explicitly label as assumptions); trace and fix the `medicare_buyin_L.rds` `+1.255e-12 M` conservation exception via row/summation stability (not by loosening `< 1e-12`).

### 3.3 Deferred to v0.4 (and Rejected Outright)

- **Deferred to v0.4:** `$0`-premium discontinuity / billing friction (collides with CommCare `$0 -> $39/mo` in Tier 1); plan-count / multi-insurer Marketplace nesting; Year-1 auto-renewal inertia (`15_transition.R`) and firm Calvo/switching-cost/Bellman dynamics; §4980H behavioral scoring & AFG-vintage 2008-10 `P0`; SIPP monthly hours volatility (`17_switches.R`) and unwinding job transitions; MediKids/family-scaling (`sqrt(n_h)`) and `ecd_cal_mode` recalibration; `budget_frac = 0.30` replacement; high-income `beta` above 400% FPL; piecewise high-income uninsured `k(fpl)`, narrow-network/moral-hazard `R0`, and minimum-wage pass-through.
- **Rejected outright:** Ad-hoc CBO 19224 `gamma_out in [0.25, 0.50]` scalar; importing Craig (2021) carrier-switching or Handel (2013) employee inertia as firm termination cost `C_drop`; setting `kappa_1000p = 0` as headline calibration; single-`kappa` calibration that breaks AFG fit; raking `P0` to CPS worker eligibility (`84.53M` or `77.47M`); duplicate plan cloning (`mu * log N`) or duration-days-to-utility conversion.
- **v0.4 Employer Friction Gate:** Before adopting any firm-friction parameter in v0.4, require an independent, preregistered outside-option employer test design (starting with a Medicaid-expansion offer DiD reusing `p3_switch_a()` against downloaded state MEPS-IC tables, and/or an unused 2013-2015 size-specific contrast that separates 2013->14 subsidies from 2014->15 mandate onset, rather than grading on bundled national stability).

---

## 4. Five Grilling Questions for Mike Konczal

1. **Release Boundary & Frictionless Steady State:** Are you comfortable shipping **v0.3.5** with permanent employer adjustment still frictionless (fixing unmatched-holder defects, bridging MEPS-IC `I.B.2`/`I.B.2.a`, publishing the §4980H statutory exposure appendix, reconciling the OASDI ledger cap, fixing `21_v03_heldout.R:60`, and running W19/Arkansas/MediKids audits), with **zero household Tier 1 refit** and knowing Public Option insured will likely move farther above Urban/RAND (`+1.47M` toward `+1.98M`) and ePTC insured past CBO (`+3.12M` toward `+3.62M`)?  
   *3-way recommendation (strong):* **Yes.** Keeps v0.3.5 firewall-clean and attributable, and saves household/dynamic rebuilds for v0.4.
2. **Unmatched Self-Employed (`PEIO1COW %in% c(6, 7)`, ~2.0M holders, ~0.27M lost offers on v0.3 ePTC):** Should we **keep V10's rule** (responsive at small-firm `kappa`) as headline and report joint + separate `COW 6` (incorporated) and `COW 7` (unincorporated) freeze sensitivities alongside it, OR freeze `COW 6/7` in headline alongside `COW 0 & PEMLR {5,6,7}`?  
   *3-way recommendation (moderate-strong):* **Keep V10 as headline and report the freeze arms** (`COW 6/7` includes incorporated employers with paid staff; no clean empirical anchor favors freezing all of them over keeping them).
3. **MEPS-IC Employee-Weighted `I.B.2` `P0`:** Should `I.B.2` `P0` (with `kappa` re-solved to AFG) run as a **separate scored sensitivity arm** alongside the full `I.B.2 x I.B.2.a` denominator bridge (keeping `I.A.2` as headline in v0.3.5 because `<10` `I.B.2 = 30.9%` sits below CPS eligibility `37.0%`), OR promote `I.B.2` to headline conditional on passing a preregistered comparability tolerance?  
   *3-way recommendation (moderate):* **Separate scored sensitivity arm + bridge** (Codex prefers unconditionally separate; Opus accepts conditional gate; both agree we must NOT blindly rake `P0` to CPS eligibles and must check both drop and gain shocks).
4. **Employer OASDI Cap in `18_ledger.R` (`ledger_esi_budget_split = TRUE`):** Core v0.3 caps employer OASDI on the *wage* side (`esi_passthrough_oasdi_cap = TRUE`) and in `mbi_ledger()`, but leaves the main ledger uncapped (`ledger_esi_budget_split = FALSE`) and omits the switch in `ledger_path_lines()`. Should we **audit and reconcile** it on a separate fiscal-only rung first and flip it to `TRUE` in v0.3.5 once reconciliation passes (disclosed as output-changing, lowering high-earner payroll-tax offsets), OR leave it as a diagnostic-only rung in v0.3.5?  
   *3-way recommendation (strong):* **Audit, reconcile across all paths (including cap-crossing wages and `ledger_path_lines()`), and flip to `TRUE` in v0.3.5 if clean** to eliminate the internal inconsistency between `18_esi_contrib.R`, `mbi_ledger()`, and `ledger_compute()`.
5. **MediKids & v0.4 Friction Gate:** (a) Should MediKids remain in the v0.3.5 scorecard as an explicitly flagged **diagnostic/ungraded appendix** (with the new ECD flow audit visible) rather than a headline policy estimate until v0.4? (b) For v0.4, do you want us to gate *any* new firm-friction or mandate-response parameter on an independent outside-option empirical test (e.g., Medicaid-expansion offer DiD using `p3_switch_a()` + downloaded state/pre-ACA MEPS-IC tables)?  
   *3-way recommendation (strong):* **Yes to both.**
