# Round 0 Independent Scoping Memo: Conductor (`t64`)

**Date:** 2026-12-19  
**Author:** Conductor / Researcher / Executor (`t64`) — written independently before reading `r0_opus.md`, `r0_codex.md`, or `code_inventory.md`.  

---

## 1. Critical Audit of `esi_research.html`

`esi_research.html` is a strong, well-organized synthesis of the empirical ESI, discrete-choice, and ACA-validation literature, and it correctly identifies several genuine architectural limits in PROMPT Core v0.3. However, a strict audit against PROMPT's actual R source code and anti-overfitting firewall turns up **five major issues** we must catch before adopting any proposal:

1. **The IRC §4980H Constant-Law Cancellation Trap (Critical Algebraic Catch).**
   `esi_research.html` (Section 2, Option A & P2) proposes adding statutory 2026 nondeductible IRC §4980H(a)/(b) penalties directly into firm surplus in `11_employer_offers.R` so that large-firm offer dropping attenuates endogenously on ePTC and Public Option. **Check the algebra:** in `11_employer_offers.R:450`, the offer update is an incremental log-odds change from baseline $P_0$:
   $$P_1 = \Lambda\big(\text{logit}(P_0) + \kappa_s \cdot \Delta \overline{U}_k\big).$$
   Under constant-law reforms like permanent ePTC, Public Option, or Medicare Buy-In, the statutory §4980H(a) no-offer penalty $P^0_k$ is **identical in baseline and scenario**, so $\Delta P^0_k = 0$! Adding $+P^0_k$ on top of 2025 MEPS-IC $P_0$ in policy scoring would **double-count** §4980H (because 2025 MEPS-IC offer rates already reflect the mandate).
   There are only **three algebraically valid ways** §4980H enters PROMPT:
   - *(a) Pre-ACA vs. Post-ACA `kappa` calibration wedge:* Calibrate $\kappa_s$ on the pre-ACA (2008–2010) AFG shock at **pre-ACA** baseline offer rates $P_0^{\text{pre}} = \Lambda(\text{logit}(P_0^{2025}) - \kappa_s \tilde{P}^0_k)$ (or directly 2008–2010 MEPS-IC rates) where §4980H was zero, then score 2026 policies at post-ACA $P_0^{2025}$ (removing the artificial `0.98` hard cap in `build_synthetic_firms.R:107,117,125`!). Because $1 - P_0^{2025} < 1 - P_0^{\text{pre}}$, post-ACA dropping attenuates endogenously *without* double-counting. **Watch the empirical check:** in 2008–2010 MEPS-IC, 1,000+ establishment offer rates were *already* ~98–99%, so the real pre-to-post shift in $P_0$ is concentrated in **50–249 / 100–999 firms** (+4.5 to +5.2 pp per Lennon 2021), NOT 1,000+ unless `P0` is allowed above `0.98` (e.g., 98.8% pre-ACA $\to$ 99.6% post-ACA cuts $1 - P_0$ by 3x!).
   - *(b) Statutory §4980H(b) affordability-penalty changes* when >400% FPL workers become PTC-eligible (small, and actually pushes the opposite direction for unaffordable offers).
   - *(c) Policies that change §4980H itself* (e.g., employer-mandate repeal).

2. **Double-Counting / Unanchored Parameters in Switching Costs and `gamma_out`.**
   - **Approach 3 ($\gamma_{\text{out}} \in [0.25, 0.50]$):** `esi_research.html` rightly flags its high firewall risk. Discounting outside subsidies by an ad-hoc scalar has no causal empirical estimate; adopting it would be pure hand-tuning. **Reject.**
   - **Approach 1 (Asymmetric switching costs $C_{\text{drop}} > C_{\text{add}}$ in static 1-year runs):** `esi_research.html` itself notes the trap: Craig (2021)'s $3,020/person (2018$) is an insurer-switching cost *within* ESI (a lower bound on terminating ESI), and CBO never published its HISIM2 switching-cost numbers (`hisim2_spec/02_employer_offers.md` §3.5). Bolting $C_{\text{drop}}$ onto a static cross-sectional logit calibrated to long-run AFG $\kappa$ without conditional $\varepsilon_k$ dispersion and longitudinal MEPS-IC churn calibration will either shut down drops arbitrarily or introduce an unidentified free ratio $C_{\text{drop}} / \text{SD}(\varepsilon)$.
   - **Approach 4 (Dynamic Bellman with $p_{\text{rev}}$):** Unestimated policy-reversal hazard $p_{\text{rev}}$ is a free tuning knob for permanent policies. Keep the BDS/Poterba-Summers real-options formula for **temporary** policies (`offer_temp_mult`), where $T$ is statutory and $r, \delta_s$ are sourced; do not invent an arbitrary $p_{\text{rev}}$ for permanent law.

3. **Real Code Defect Confirmed & Sharpened: `build_synthetic_firms.R` Hard `P0` Clip at `0.98` and Missing Mean Re-anchoring.**
   Reading `build_synthetic_firms.R:107,117,125` reveals *why* Core v0.3 has the `P0` miscalibration disclosed in V3 (`sum(w * P0) = 98.15M` vs. observed `84.53M` private offer workers, and mean `P0 = 0.9657` at `1000+` vs. `~98.5%–99%` in MEPS-IC/KFF):
   - `build_synthetic_firms.R:98` uses MEPS-IC Table `I.A.2` (**establishment** offer rate, not `I.B.2` employee-weighted offer rate — verify against staged `offer_margins.csv`!).
   - Lines 107, 117, and 125 clip `P0` to `[0.02, 0.98]` three times, artificially preventing `1000+` firms from sitting at `0.99+` (doubling or tripling $1 - P_0$ at `1000+`!).
   - Lines 121–123 add a log-odds shift for `low_share >= 0.5` without re-centering the size-bin mean `P0` back to the target employee-weighted offer rate.

4. **Code Fact-Checks on Non-ESI Claims in `esi_research.html`:**
   - **Employer OASDI cap in `18_ledger.R`:** Partially outdated in `esi_research.html`. `18_ledger.R:320-330` ALREADY implements `ledger_tax_rate_split(mtr, wages)` capping both employee and employer OASDI at `LEDGER_OASDI_CAP_2026 = 184500`, gated behind `ledger_esi_budget_split = TRUE`. Default `v03_literature.R` leaves `budget_split = FALSE` (`ledger_tax_rate()` uncapped on ER side). Turning on or checking the cap is a one-line audit, not a major rewrite.
   - **Unmatched `COW 0/6-8` retired/NILF holders (`11_employer_offers.R:436-443`):** Fully verified. Unmatched holders default to `firm_size = "lt25"` and CPS cell `P0` (`WSAL_VAL = 0` $\implies$ `w_lt30k`), causing ~2.7M retired/NILF (`PEMLR 5/7`) to lose `0.21M` offers at `mean d = 0.090` (4x matched private). Clear structural defect.
   - **`21_v03_heldout.R:60` `SM1S/SM2S` joint-cost shock:** Confirmed directly at `21_v03_heldout.R:59-60` (`f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]`), which shocks total HIU premium including worker ESI on mixed `SM1S/SM2S` alternatives. Pure bug in the held-out diagnostic script.
   - **MediKids dual stacking (`20_kids_switch.R`, `21_kids_family_alt.R`, `08_family_utility.R`):** Confirmed. `fam_ecd_shifter` is calibrated to base imputed duals (mostly Medicaid undercount imputation), and `21_kids_family_alt.R` only builds `mBk` composites on the six nongroup columns (`mB..oG`), leaving `ECD1/ECD2` untouched so newly eligible ESI children pile into free dual Medicaid+ESI (`+20.4M`).
   - **Unverified / Secondary Citations in `esi_research.html`:** Several figures (e.g., "NBER w35955" for Drake et al. 2018 silver loading — verify actual NBER WP number; "2026 Paragon Health Institute report citing 2024 RAND hospital prices"; "DOL EBSA 2026"; "Wakely April 2026"; "IRS Rev. Proc. 2025-26 / 2026-22" exact §4980H dollar numbers) must be verified against `references/` or primary federal sources before any number enters code!

5. **Search-Asymmetry Warning on P3 (`$0` bonus + plan counts) and P6 (`R0` / `k(fpl)`):**
   Every miss listed in `esi_research.html` was diagnosed *after* inspecting Core v0.3's Tier 2 and Tier 3 scorecards. In particular, adding an ad-hoc `$0`-premium utility jump or synthetic plan-count log-sum term $\mu \ln(N_{\text{plans}})$ to fix 2018 Silver loading (`+47.6%` / `-13.1 pp` bronze) risks overfitting a post-revision backcast unless anchored strictly to an external published estimand (and notice: if you add a `$0` bonus or `ln(N_plans)` inside household utility, you **MUST refit Tier 1** $\beta(\text{age}, \text{fpl})$ and $\eta$ because CommCare $0 \to \$39$/mo IS a zero-premium discontinuity!). **HOLD ON — THAT'S HUGE:**
   - Finkelstein, Hendren & Shepard (2019) CommCare Fig. 7A is literally a `$0` to `$39/mo` transition! If you add a separate `$0`-premium bonus on top of smooth log utility AND keep CommCare in Tier 1, the `$0` bonus directly competes with $\beta$ at low income! You cannot bolt on a `$0` bonus without carefully rethinking CommCare identification. That belongs in **v0.4** (or a separate preregistered household-utility redesign), NOT crammed into v0.3.5!

---

## 2. Employer Friction & Large-Firm ESI Architecture: Concrete Options

Separating **steady-state long-run offer mechanics** from **short-run / multi-year transition dynamics** clarifies the entire problem:

### Option 1 — Conservative Statutory & Hygiene Package ("Clean Post-ACA Logit")
- **Fix unmatched `COW 0/6-8` retired/NILF (`PEMLR 5/7`)**: freeze offer drops for non-workers/retirees (`PEMLR %in% c(5, 7)` or `WSAL_VAL == 0` retiree ESI) just like public-sector employees (`offer_nonworker_freeze = TRUE`), keeping active self-employed (`COW 6/7`) or testing them cleanly.
- **Fix `build_synthetic_firms.R` `P0` alignment & cap**: verify `I.B.2` (employee-weighted) vs. `I.A.2` (establishment) offer rates, raise upper clip from `0.98` to `0.995` (or `0.998`) so `1000+` isn't artificially crushed down to `0.98`, and raking/re-centering `P0` by size bin so `sum(w * P0)` matches MEPS-IC employee-weighted offer rates.
- **Add statutory IRC §4980H(a)/(b) + Pre-ACA/Post-ACA Calibration Separation**:
  - Implement explicit 2026 §4980H(a)/(b) penalty terms (using verified IRS statutory dollar figures, grossed up to pre-tax corporate equivalent at statutory federal + avg state corporate rate, with 30-FTE disregard and firm-level FT share from CPS `HRSWK >= 30`).
  - Calibrate $\kappa_s$ on pre-ACA AFG (2008–2010) at **pre-ACA** $P_0^{\text{pre}}$ (mandate off), with compliance parameter $\rho_{\text{mand}}$ anchored to Lennon (2021) (`+4.5` to `+5.2 pp` at `50-249` firms) — OR test full statutory $\rho_{\text{mand}} = 1$ vs. Lennon-anchored $\rho_{\text{mand}}$ as a preregistered bracket.
  - Score 2026 policies with §4980H active (and post-ACA $P_0^{2025}$); never double-count.
- **Large-firm (1,000+) elasticity discipline**: Replace the inverted unconstrained 3-bin `kappa = (3.19, 6.23, 3.57)e-4` with **Option B/C**: SUSB offering-worker decomposition splitting AFG's 500+ stratum into 500–999 vs. 1,000+ under structural monotonicity ($\kappa_{1000+} \le \kappa_{100\text{--}999}$, or common structural $\kappa_{100+}$), plus a preregistered **Gruber-Lettau enterprise arm** ($\kappa_{1000+} = 0$ sensitivity) reported alongside the primary AFG arm.
- **Pros:** Zero unanchored hand-tuned parameters; 100% firewall-clean; directly fixes three real bugs (`PEMLR 5/7`, `P0` `0.98` cap & miscalibration, inverted $\kappa$ / 500+ pooling) plus real statutory law (§4980H); leaves household Tier 1 ($\beta, \eta, \mu$) **completely untouched** (block-triangular, fast to verify!).
- **Cons:** Still frictionless in the long-run steady state for small firms (<50 FTEs) once `dW` is nonzero (no explicit $C_{\text{drop}}$ inaction band).

### Option 2 — Option 1 + Sourced Transition Inertia (Calvo / MEPS-IC Churn in `15_transition.R`)
- Everything in **Option 1** for steady-state `11_employer_offers.R`, **PLUS**:
- Add a **transition-only** employer partial-adjustment hazard $\lambda_s^{\text{firm}}$ in `15_transition.R` (and Year-1 household auto-renewal inertia $\lambda^{\text{hh}}$ for `15_transition.R`), keeping steady-state scores strictly governed by Option 1.
- Anchor $\lambda_s^{\text{firm}}$ bounds to Census BDS firm birth/exit rates + Vistnes et al. (2017) MEPS-IC longitudinal gross churn (`14.6%` drop / `5.5%` add for $\le 50$ firms; `<3.5%` overall in Abraham et al. 2016) and union contract shares (CPS `UNION`), while clearly disclosing where $\lambda_s^{\text{firm}}$ is a sourced proxy rather than a causal DiD hazard.
- **Pros:** Cleanly solves the biggest architectural confusion in `esi_research.html`: **steady state** gets statutory §4980H + enterprise-aligned `P0`/`kappa`, while **Year-1 / 10-year projections** get non-frictionless employer + household inertia! Re-activates `15_transition.R` (currently `NA` since v0.2.5 stripped the CBO-fitted $\lambda$!).
- **Cons:** Does not introduce an explicit steady-state inaction band ($C_{\text{drop}}$); $\lambda_s^{\text{firm}}$ for large firms relies on proxy bounds rather than a direct causal estimate.

### Option 3 — Full Structural Asymmetric Switching Costs ($C_{\text{drop}} > C_{\text{add}}$) in `11_employer_offers.R` (HISIM2-style)
- Replace the incremental logit `P1 = plogis(qlogis(P0) + kappa * dW)` with conditional firm disturbance draws $\varepsilon_k | O_{k,0}$ + explicit asymmetric switching costs $C_{\text{drop}} > C_{\text{add}}$ (waived for firms $<2$ years old using BDS firm-age shares), anchored to Craig (2021) ($3,020/person lower bound) and calibrated jointly to AFG (2014) elasticities + MEPS-IC longitudinal churn (`14.6%` drop / `5.5%` add at $\le 50$; `<3.5%` overall).
- **Pros:** Most faithful to CBO HISIM2 (`sim_employer_offers.sas`) and real-world non-convex adjustment; unifies static and 10-year phase-in via firm entry/exit.
- **Cons (Serious for v0.3.5):**
  1. **Identification gap:** Matching 1-year baseline gross churn (`14.6%` drop, `5.5%` add) requires modeling **idiosyncratic year-to-year firm shocks** $\nu_{kt}$ (otherwise a static model with fixed $\varepsilon_k$ and $C_{\text{drop}} > 0$ has **0% baseline churn**!). Without a stochastic shock variance $\sigma_\nu$, Craig's $C_{\text{drop}} = \$3,020$ is NOT separately identified from $\sigma_\varepsilon$ — it simply creates an arbitrary deadband that kills all small/medium policy shocks.
  2. **Heavy refactor** of `11_employer_offers.R` and `13_projection.R` (introducing Monte Carlo simulation noise into employer offers unless integrated analytically over truncated logistic/normal conditional distributions).
  3. Belongs in **v0.4**, once we have time to derive the exact analytical conditional-integral switching-cost model and verify MEPS-IC longitudinal churn moments properly.

### Recommendation
**Strongly recommend Option 2** (Option 1 steady-state statutory/hygiene + Option 2 sourced transition inertia in `15_transition.R`), while **deferring Option 3 (structural $C_{\text{drop}}$ with idiosyncratic churn shocks) to v0.4**.
- **Strength of recommendation:** **High (8/10)**. Option 2 fixes every indisputable employer-side defect in Core v0.3 (`PEMLR 5/7`, `P0` cap/miscalibration, §4980H omission, inverted $\kappa$ / 500+ pooling), puts real-world non-frictionless timing into `15_transition.R` with zero CBO fitting, avoids the unidentified static-$C_{\text{drop}}$ trap, and stays 100% orthogonal to household Tier 1 ($\beta, \eta, \mu$).

---

## 3. v0.3.5 Scope Triage (Keeping v0.3.5 Cohesive & Attributable)

Core v0.3 succeeded because it had a tight, preregistered scope with a clean 6-rung attribution ladder. **Do NOT turn v0.3.5 into a 10-item kitchen sink that refits both household utility and employer offers at once.** If v0.3.5 stays **household-Tier-1-preserving** (zero change to locked `beta(age, fpl)` and `mu`, except clean diagnostic/module upgrades), attribution is crystal clear and compute stays fast (~2–3 hours instead of 10+ hours).

| Item | Source | Verdict | Rationale |
|---|---|---|---|
| **1. Unmatched `COW 0/6-8` / retired-NILF (`PEMLR 5/7`) freeze + `P0` alignment & `0.98` cap audit** | v0.3 V10 + `esi_research` P1 | **IN (v0.3.5 Core)** | Indisputable coding/universe defect (`0.21M` spurious retiree lost offers at 4x rate; hard `0.98` clip distorts `1000+` `1 - P0`). |
| **2. Statutory IRC §4980H + pre/post-ACA $\kappa$ discipline (SUSB 500+ split / monotonic $\kappa$ + Gruber-Lettau sensitivity)** | `esi_research` P2 | **IN (v0.3.5 Core)** | Core statutory omission + resolves inverted $\kappa = (3.19, 6.23, 3.57)$ without violating firewall. Orthogonal to household Tier 1. |
| **3. Sourced Transition Layer (`15_transition.R`): Year-1 household auto-renewal inertia + firm Calvo/churn bounds** | v0.3.5 backlog #1 + `esi_research` P4 | **IN (v0.3.5 Core)** | Restores `15_transition.R` (currently `NA` since v0.2.5) with sourced literature bounds (McIntyre et al. 2021 / Handel 2013 / BDS + Vistnes 2017); cleanly tests Feb 2026 Marketplace effectuation (`-11.9%` vs. `-22.6%`) without altering steady-state $\beta$. |
| **4. SIPP monthly hours/income volatility for work rules (`17_switches.R`)** | v0.3.5 backlog #2 + `esi_research` P4 | **CONDITIONAL IN (only if SIPP data is staged or cleanly fetchable; else v0.3.5b / v0.4)** | High payoff on Arkansas (`72.2%` vs. `~25%`) and completely orthogonal to `beta`/`kappa` and `06_taxes_eligibility.R`. Depends strictly on whether public SIPP data is available locally or owner approves fetching it. |
| **5. MediKids dual-coverage stacking fix (`20_kids_switch.R`, `21_kids_family_alt.R`)** | v0.3.5 backlog #4 + `esi_research` P5 | **IN (v0.3.5 Core — scoped cleanly)** | Fixes an embarrassing `+20.4M` artifact driven by imputed Medicaid undercount duals, isolated to MediKids (zero effect on ePTC, PO, MBI, or Tier 1). Defer broader family `sqrt(nh)` shifter-scaling overhaul to v0.4 (that would force a full household refit). |
| **6. Diagnostic & Hygiene Cleanups (`21_v03_heldout.R:60` `SM1S/SM2S` bug, deferred W19 held-out checks, `mbi_lambda` `{0.1, 0.5}`, `18_ledger.R` OASDI-cap check, orphan tests)** | v0.3.5 backlog #3, #5 + `esi_research` P3/P8 | **IN (v0.3.5 Hygiene)** | Cheap, zero behavioral risk, high credibility. Includes checking CMS OEP 2025-26 age bands and ACS `>400%` age share if data exists on disk. |
| **7. `$0`-premium discontinuity & plan-count metal differentiation** | `esi_research` P3 | **DEFER TO v0.4** | Directly collides with CommCare `$0 -> $39/mo` identification in Tier 1 and forces full household refit; high post-revision overfitting risk for 2018 Silver loading. |
| **8. `budget_frac = 0.30` replacement & family `sqrt(nh)` shifter scaling** | `esi_research` P5 | **DEFER TO v0.4 (keep as sensitivity in v0.3.5)** | Forces full household refit (`beta` knots shift 5–11%); belongs in v0.4's household-utility redesign alongside `k(fpl)` and `R0`. |
| **9. Dynamic firm switching costs ($C_{\text{drop}} > C_{\text{add}}$ with idiosyncratic shocks)** | `esi_research` P7 | **DEFER TO v0.4** | Needs longitudinal churn shock variance identification and Monte Carlo/analytical integration refactor. |
| **10. Piecewise high-income `k(fpl)`, narrow-network/moral-hazard `R0`, multi-insurer nesting, min-wage pass-through** | `esi_research` P6, P8 | **DEFER TO v0.4** | Major household/pricing architecture changes; rightly already tagged P6–P8 for v0.4 in `esi_research.html`. |

---

## 4. Firewall, Identification & Refit Traps — Plus 3 Strongest Objections

### Calibration Structure & Ladder
If we adopt the cohesive v0.3.5 scope above (**Items 1–6**), **household Tier 1 (`beta(age, fpl)`, `eta`, `mu`) stays bit-identical to locked Core v0.3!** Only the **employer block** (`P0` + §4980H + `kappa`) is refit to Tier 1 (AFG 2014 + Lennon 2021 compliance anchor), keeping an exact, clean rung-by-rung attribution ladder:
- **R0:** Locked Core v0.3 (`v0.3.0`)
- **R1:** + Unmatched nonworker/retiree (`PEMLR 5/7`) offer freeze (fixed `kappa`)
- **R2:** + `P0` alignment & `0.98` cap lift (refit `kappa` under same AFG rule — isolates `P0` scaling!)
- **R3:** + Statutory IRC §4980H + pre/post-ACA `kappa` calibration + 500+ enterprise monotonicity (primary v0.3.5 steady-state employer block; R3-GL = Gruber-Lettau `kappa_1000p = 0` dual arm)
- **R4:** + MediKids dual-stacking fix (isolated to MediKids) + SIPP work-rule hours (isolated to work rules) + `15_transition.R` sourced inertia (isolated to Year-1/multi-year paths)

### Three Strongest Objections an External Health Economist Would Raise
1. **"You are still calibrating $\kappa$ to pre-ACA 2008–2010 AFG establishment elasticities, and your §4980H attenuation is mostly an artifact of extrapolating a logistic curve near $P_0 \approx 0.99$."**
   *Why it stings:* Near $P_0 = 0.99$, small differences in `P0` (0.985 vs. 0.995) change $1 - P_0$ by a factor of 3! And imposing $\kappa_{1000+} \le \kappa_{100\text{--}999}$ is a structural restriction, not a free estimate from 1,000+ data.
   *Defense:* Report exact MEPS-IC 2025 `I.B.2` `P0` with SEs, verify pre-ACA 2008–2010 MEPS-IC `P0` directly (not just back-solved via logit!), test single-$\kappa$ / 2-tier $\kappa$ over-identification against AFG, and always report the Gruber-Lettau dual arm alongside the primary AFG+§4980H arm.
2. **"Adding `offer_nonworker_freeze` right after `offer_public_freeze`, PLUS §4980H, PLUS 1,000+ monotonicity looks like one-way search asymmetry aimed at cutting ESI losses on Public Option (`+1.47M` $\to$ Urban/RAND band) and ePTC."**
   *Why it stings:* Every single employer change reduces employer dropping! Even if each is individually defensible, the cumulative direction is one-sided and was motivated after viewing Core v0.3's Public Option overshoot.
   *Defense:* Disclose search asymmetry explicitly upfront in `prereg_v035.md`; enforce strict defect/statutory criteria BEFORE running any policy score (note that fixing `P0` cap *without* changing AFG target actually *increases* $\kappa_{1000+}$ — proving we inspect bidirectional mechanics!); lock preregistered directional predictions for Public Option, ePTC, MBI, and Tier 2 before touching policy runners.
3. **"Leaving `11_employer_offers.R` frictionless in the steady state while putting inertia only in `15_transition.R` ignores real steady-state non-convex switching costs ($C_{\text{drop}}$) and leaves 2018 Silver loading (`+47.6%`) and `>400%` cliff (`-28.5%`) completely unaddressed in v0.3.5."**
   *Why it stings:* Mike specifically gave us `esi_research.html` to tackle "how ESI is not frictionless," and a reviewer might ask whether v0.3.5 actually makes *steady-state* ESI non-frictionless or only adds statutory §4980H + transition timing.
   *Defense:* Be completely candid with Mike! Present the genuine trade-off directly: steady-state $C_{\text{drop}}$ without longitudinal idiosyncratic shock variance $\sigma_\nu$ is not identified (just a hidden tuning knob), whereas statutory §4980H + sourced transition inertia IS firewall-clean now, and a proper stochastic-churn $C_{\text{drop}}$ model can be engineered cleanly in v0.4 (or scoped as an explicit v0.3.5 experimental arm if Mike wants to test it).

---

## 5. Sharp "Grilling" Questions for Mike Konczal

1. **Steady-state friction vs. transition-only inertia:** For v0.3.5, do you want non-frictionless ESI to mean *(A)* **Statutory §4980H + enterprise `P0`/`kappa` discipline in steady state + sourced partial-adjustment inertia in `15_transition.R`** (firewall-clean, zero free parameters, keeps household Tier 1 locked), OR *(B)* an explicit **HISIM2-style steady-state drop hurdle $C_{\text{drop}}$** in `11_employer_offers.R` even though $C_{\text{drop}} / \text{SD}(\varepsilon)$ is not uniquely identified without modeling year-to-year firm churn shocks?
2. **Scope boundary — stay household-Tier-1-locked in v0.3.5 or open household utility now?** Keeping `beta(age, fpl)` and `mu` locked makes v0.3.5 a clean, attributable **Employer + Transition + Work-Rules + MediKids** release (and saves `$0`-premium / `budget_frac` / `k(fpl)` / `R0` for a coherent **v0.4 Household & Pricing** release). Do you want that clean two-release split, or do you want `$0`-premium / 2018 Silver loading pulled into v0.3.5 at the cost of a full Tier 1 household refit?
3. **SIPP monthly hours data:** Does this repo already have public SIPP microdata staged, or do you want us to pull public Census SIPP files (requires network outside sandbox) for `17_switches.R` in v0.3.5 — or defer SIPP if we want v0.3.5 to run purely on existing staged data?
4. **IRC §4980H compliance parameter ($\rho_{\text{mand}}$):** CBO HISIM2 sets perceived compliance $\rho < 1$ ("compliance is low"), whereas Lennon (2021) finds +4.5 to +5.2 pp offer gains at 50–249 firms. Should we anchor $\rho_{\text{mand}}$ to Lennon (2021) as primary with full statutory $\rho_{\text{mand}} = 1$ as sensitivity, or use statutory $\rho_{\text{mand}} = 1$ as primary?
5. **Unmatched self-employed (`COW 6/7`, 1.9M) vs. retired/NILF (`PEMLR 5/7`, 2.7M):** Freezing retired/NILF offers is clearly right (they don't have an active private firm reacting to coworker WTP). For the 1.9M unmatched self-employed (`COW 6/7`), should they stay responsive at small-firm `lt25` $\kappa$ or also be handled separately (since self-employed sole proprietors buy on the individual/SHOP market rather than via a multi-worker firm)?
