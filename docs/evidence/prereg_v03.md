# PROMPT Core v0.3 Preregistration (`docs/prereg_v03.md`)

Date: 2026-12-18 (branch `v0.3`, final amended version incorporating Phase 1 referee reviews from Claude Opus 5.5 `t5w` and Codex Astra `t5y`).
Parent execution plan: `docs/execute_v3.md`.
Source & pre-policy audit record: `docs/research/v03_sources.md`.
Referee log: `docs/v03_referee_log.md`.
Owner authorization: Mike Konczal authorized proceeding past Phase 1 autonomously after independent referee sign-off, logging all accepted fixes and any unresolved disagreements for morning review.

---

## 1. Non-Negotiable Firewall & Backward-Compatibility Rules

1. **Literature-only calibration.** No behavioral parameter ($\beta(\text{age})$, $\eta$, $\mu$, $\kappa_{\text{size}}$) may be tuned or selected against CBO, Urban, RAND, Tier 2 backcasts (2025-26 expiration, 2018 silver loading, Medicaid unwinding), or held-out literature checks (Tebaldi Table 3 row 4, Cutler worker ESI take-up, child crowd-out).
2. **Inert defaults.** Every new v0.3 parameter in `choice_model/R/00_params.R` defaults to an inert value reproducing v0.2.5 (`choice_model/config/v02_literature.R`, SHA-256 `23ddb0d5...`) bit-identically.
3. **Identity & convergence checks.**
   - `beta_fpl_eta = 0` on top of v0.2.5 knots reproduces v0.2.5 moments, baseline, and employer CV signals to `< 1e-12`.
   - `po_solver = "damped"` (default) reproduces v0.2.5 Public Option iterates bit-identically; `po_solver = "anderson"` is gated behind an explicit switch and verified against a **fully converged extended-damped run (`inner_maxit = 500`)** on both `(L, L_po)` coordinates (raw residual `< 1e-8`), never against v0.2.5's capped 60-iter run.
4. **Post-revision tagging.** All v0.3 Tier 2 reruns carry `pass_post_revision` / `fail_post_revision` tags and `information_set` disclosures (W2).

---

## 2. Pre-Locked Employer-Offer Decision Rule (Locked Before Running `offers = "none"` on Policies)

### 2.1 Bug-vs-Tension Criterion
An employer-offer change enters Core v0.3 **if and only if** it fixes a demonstrable deviation from the documented AFG (2014) / HISIM2 / synthetic-firm mathematical specification, is verified by a standalone unit test on Tier 1 or offer-module mechanics, and is **adopted regardless of which way it moves CBO, Urban, or RAND policy scores**. Movement toward CBO across policies is explicitly **not** a criterion for adopting a fix.

### 2.2 Pre-Committed Offer-Module & Tier 1 Fixes
As documented in `docs/research/v03_sources.md` Section 2 (found strictly from code audit before any `offers = "none"` policy run):
1. **Tier 1 AFG estimand alignment (`tier1_offer_mode = "holders_drop"`):**
   - Fixes Defect 1 (13.33M unmatched private workers left with `signal = 0` in the AFG denominator) and Defect 2 (27.47M non-offering `gain$nh` workers entering the AFG denominator with `expect_wage = 0`, contributing ~0 to the numerator and inflating actual offering establishments' AFG elasticities to `-1.97 / -0.41 / -0.16` vs. `-0.813 / -0.262 / -0.123`).
   - Exact formula on **private-sector matched offer holders** (`holders` matched in `firms$workers[private == TRUE]`, using `eo_firm_rates()` and actual clipped drop `d = pmax(0, 1 - P1/P0)`, and checking for positive signals/gains):
     $$\varepsilon_{\text{AFG}, b} = \frac{1}{0.10} \cdot \frac{\sum_{i \in \text{priv matched holders}} w_i \, c_{i,b} \, (-d_i)}{\sum_{i \in \text{priv matched holders}} w_i \, c_{i,b}}$$
   - Justified as **direct estimand alignment with the policy drop mechanism** `eo_drop_probs()` (with the qualifications in `v03_sources.md`: external MEPS-IC `P0`, offer-stratified `M`, and 7.70M holders outside `firms$workers` disclosed).
   - **Unit test & cross-check sensitivities (reported, not selected):**
     - Unit test verifying `tier1_offer_holders_elasticities()` on synthetic known probabilities (`P0, P1`).
     - Cross-check sensitivity (i): including private-sector unmatched holders (`LJCW == 1` outside `firms$workers`, who also drop in policies using their own `dW`).
     - Cross-check sensitivity (ii): corrected all-private-workers AFG formula (unmatched workers given `firms$M` coworker signal; counterfactual employer-premium tax-price shock imputed consistently for non-offering workers without over-paying decliners).
2. **Public-sector employer freeze (`offer_public_freeze = TRUE`, inert default `FALSE`):**
   - Fixes Defect 3 (caught by Claude Opus 5.5): 18.37M government offer holders (`firms$workers$private == FALSE`, `LJCW %in% 2:4`) currently drop offers using private-sector AFG elasticities and CPS-based `P0 = 0.847` (`1 - P0` 4.3x larger than private `1000+` firms).
   - When `offer_public_freeze = TRUE`, workers with `private == FALSE` in `firms$workers` (or public `LJCW %in% 2:4`) have `d = 0` and `g = 0` in `eo_drop_probs()` / `eo_scenario()` / `mbi_offer_dv()`.
   - Placed on its own rung (**Rung 3c**) in the attribution ladder, with `offer_public_freeze = FALSE` reported alongside.
3. **Remaining divergence:** Any remaining ESI gap vs. CBO after Rung 3b and Rung 3c is reported plainly as a structural divergence between AFG (2014) and CBO's firm model, never tuned away.
4. **Non-additive Phase 0.2 decomposition:** When reporting `offers = "none"` vs. `"perm"` on `eptc_perm`, `medicare_buyin`, and `public_option`, label it explicitly as a non-additive split (offer drops interact with nongroup premium feedback and pool reallocation).

---

## 3. Income-Heterogeneity Specification ($\beta(\text{age}, \text{fpl})$)

### 3.1 Functional Form & Support Clamp
For person $i$ (singles) and HIU $h$ (families):
$$\beta_{\text{single}}(a_i, f_i) = \beta_{\text{age}}(a_i) \cdot \left(\frac{\text{clamp}(f_i^{\text{proj,base}},\, f_{\text{lo}},\, f_{\text{hi}})}{f_{\text{ref}}}\right)^\eta$$
$$\beta_{\text{HIU}}(h) = \beta_{\text{age,HIU}}(h) \cdot \left(\frac{\text{clamp}(f_h^{\text{proj,base}},\, f_{\text{lo}},\, f_{\text{hi}})}{f_{\text{ref}}}\right)^\eta$$
- **`beta_fpl_ref = 214.2`:** Tebaldi (2025) Table 2 Enrolled sample mean FPL (%).
- **Support clamp (Primary, both referees concurred):** **`beta_fpl_lo = 138`**, **`beta_fpl_hi = 400`** (exact Tebaldi support `[138, 400]`, zero out-of-support extrapolation into the `>400% FPL` Tier 2 backcast, mirroring `beta(age)` flat outside `[28.5, 63]`).
- **Fixed baseline `fpl_proj_base` (fixes Claude Blocking #2):** Stamped once at setup time (`S$d$fpl_proj_base <- S$d$fpl_proj`, `F$fam$hiu$fpl_proj_base <- F$fam$hiu$fpl_proj`) **before** `eo_singles_no_offer()` / `eo_family_variant()` wage pass-through. This guarantees:
  1. `0.0%` of Tebaldi's `138-400%` `fpl_proj` estimation sample is clamped (avoiding the 18.0% top-tail clamping bias that occurred with annual `fpl`).
  2. For all non-enrollees (uninsured, ESI, Medicaid, `>400% FPL`), `fpl_proj_base == annual fpl` identically.
  3. $\beta_i$ is strictly invariant across with-offer and without-offer states (no W5 scale-mismatch in `eo_log_cv()`).
  4. `beta_fpl_eta`, `beta_fpl_ref`, `beta_fpl_lo`, `beta_fpl_hi` enter `cm_beta_sig(prm)` (unchanged when `eta == 0`).
- **Preregistered sensitivity (reported, not selected):** `beta_fpl_hi = 600` (with clamp-mass disclosure on annual vs. projected FPL).

### 3.2 Exact Matched Tier 1 Income-Slope Estimand (Fixes Claude + Codex Item #2)
- **Target (`-0.05803`, between-year SE `0.05834`):** Computed by projecting Tebaldi's published $\ln(\alpha_t^{0,k} + \alpha_t^{1,k} \cdot \text{fpl\_proj}_i)$ onto $\ln(\text{fpl\_proj}_i)$ + 7 age-bin dummies by WLS on PROMPT's frozen v0.2.5 baseline Tebaldi universe (`singles` + `childless family adults` aged 26-64, `fpl_proj` in `138-400%`, `ptc > 0`, no dependents, weighted by baseline Marketplace enrollment mass), averaged equally across 2014-2017 (`+0.01374`, `-0.08503`, `-0.21072`, `+0.04991`; SE = `SD / sqrt(4)`).
- **Model analogue:** On the exact same frozen baseline universe, weights, masks, and CSR/subsidy structure, compute each unit's finite-difference marginal utility per `$1,000` (2014-17$) of uniform Marketplace premium shock (`+$165.56/yr` per covered Marketplace member):
  - Singles: $\tilde{\alpha}_i = -\Delta V_i^{\text{mS}} / 0.120$
  - Families: $\tilde{\alpha}_h = -\Delta V_h^{\text{mS}} / (0.120 \cdot n_{h,\text{mkt}})$
  and run the **identical** age-FE WLS regression `lm(log(alpha_tilde) ~ log(fpl_proj) + age_bin, weights = mkt_w)`. Disclose any zero or consumption-floored $\tilde{\alpha}$ mass.
- **Inherited Tier 1 moments:** All 7 Tebaldi Table 3 row 3 age-bin targets/SEs (`V025_TB`, shock `$165.56`) and CommCare (`-25.53%`, SE `7.4468 pp`, shock `$688.09`) remain frozen from `tier1_v025.R`.
- **Bounds:** $\eta \in [-0.5, 1.5]$; 7 knots $\beta_k \in [5, 150]$.

---

## 4. Pre-Committed Sourced Constants & Structural Replacements

| Parameter | v0.2.5 | Core v0.3 | Source & Exact Definition |
|---|---|---|---|
| `mu["MKT"]`, `mu["OFF"]`, `mu_family["MKT"]`, `mu_family["OFF"]` | `0.50` | **`0.35`** | Saltzman (2019 JHE 63: 197-222; June 2018 Wharton WP Table 12), mean of 4 non-inertia CA/WA specs (`0.308, 0.328, 0.356, 0.405` -> `0.34925`). Structural transfer from insurer x metal nest to 3-tier metal nest + OFF/family disclosed. Saltzman retired from held-out checks. `mu_family["ESI"]` and `mu_family["PUB"]` stay `0.50`. Sensitivity bracket: **`{0.31, 0.35, 0.405, 0.50}`**. |
| `mcd_oop_share` | `0.02` | **`0.0291`** | MEPS-HC 2023-2024 pooled (`choice_model/data_build/meps_medicaid_oop_share.R`), $\sum w \text{TOTSLF} / \sum w \text{TOTEXP}$ for full-year Medicaid-only (`MCD..X == 1` all 12 mo, `PRVEV != 1`, `MCREV != 1`, `PERWT > 0`, age 0-64). |
| `esi_plan` (`D`, `c1`, `M`) | `1900 / 0.20 / 5000` | **`1733 / 0.20 / 4573`** | KFF EHBS 2026: Figure 7.9 all-covered-workers single deductible `$1,733`; hospital/outpatient coinsurance `20%`; Figure 7.41 all-firm single MOOP `$4,573`. |
| `esi_prem_growth_2026` | `1.06` | **`1.050`** | KFF EHBS 2026 realized total premium growth (`+5.14%` single, `+4.85%` family, headline `5%`), scaling local verified 2025 total premiums (`kff_ehbs_2025_esi_contrib.csv` and `18_ledger.R`). |
| `esi_contrib_growth_2026` | `NULL` (falls back to `1.06`) | **`c(single = 1672/1440, family = 7471/6850)` (`1.1611 / 1.0907`)** | KFF EHBS 2026 realized all-firm average worker contributions (`$1,672` single, `+16.1%`; `$7,471` family, `+9.1%`) over KFF 2025 (`$1,440` / `$6,850`), applied in both `18_esi_contrib.R` (`cm_esi_contrib`) and `18_ledger.R` (`ledger_esi_tax_state`). Resolves Claude Opus 5.5 blocking F(1). |
| `shifter_age_cuts_groups` | `NULL` (all groups) | **`c("MKT", "ESI")`** | Apply Tebaldi's 8 age cuts to `MKT` and `ESI` only; keep CBO's 3 coarser age bands (`<=30, 31-50, 51+`) on `OFF`, `MCD_elig`, `MCD_rep` (fixes W12 39/40 thin single OFF cells and 26/40 thin family OFF cells). |

---

## 5. Module Fixes (Medicare Buy-In & Public Option)

1. **`mbi_ledger()` (`choice_model/R/26_medicare_buyin.R`):**
   - Add fixed-offer counterfactual evaluation (`mbi_eval(..., dv = B$offers$dv0)`) at solved scenario `(factors, P_mbi)` so `ledger_esi_change(x0, x_fixed, x1, pc$esi_decline_passthrough)` splits ESI changes into voluntary exits vs. employer offer drops (matching `ledger_compute()` in `18_ledger.R:585-587`).
   - Wire `ledger_bhp_1332()` when `isTRUE(pc$ledger_bhp_1332)` (scenario `e$factors` vs. reference `ref$factors` under `B$sched`).
   - Test both zero-offer (`offers = "none"`) and active-offer (`offers = "perm"`, including gains) cases, reconciling an independent ledger sum including MBI net cost to zero residual.
2. **`mbi_av()` and `mbi_av_5564()` (`choice_model/R/26_medicare_buyin.R`):**
   - Add `basis = c("covered", "mixed")` (defaulting to `"covered"` when `mbi_av_basis = "covered"`, or keeping `"mixed"` if legacy flag set; Core v0.3 sets `mbi_av_basis = "covered"`): $\text{AV}_{\text{cov}} = 1 - E[\text{oAB} + \text{oD}] / E[A + B + D]$ (ratified in `docs/v024_consensus.md`).
3. **Public Option inner CSR solver (`choice_model/R/28_public_option.R`):**
   - Add `po_solver = "damped"` (default, bit-identical to v0.2.5) and `po_solver = "anderson"` (2-D Anderson acceleration with safeguarded damping fallback on `(L, L_po)` and `inner_maxit = 120L`).
   - Verify raw residual `< 1e-8` on BOTH `L` and `L_po` coordinates, and verify agreement (`< 1e-6`) against a **fully converged extended-damped run (`inner_maxit = 500`)** at previously capped bracket points.

---

## 6. Phase 3 Attribution Ladder, Stop Rules & Preregistered Sensitivities

### 6.1 Attribution Ladder (Sequential Tier 1 Refits)
- **Rung 0:** Locked v0.2.5 (`23ddb0d5`).
- **Rung 0b (AFG `holders_drop` only on v0.2.5):** Isolates the Tier 1 AFG `holders_drop` fix on v0.2.5 before changing any other constant or parameter.
- **Rung 1 (Bundled data constants + W12 cell cuts):** `mcd_oop_share = 0.0291`, `esi_plan = (1733, 0.20, 4573)`, `esi_prem_growth_2026 = 1.050`, `esi_contrib_growth_2026 = c(single = 1672/1440, family = 7471/6850)`, `shifter_age_cuts_groups = c("MKT", "ESI")`; refit 7 $\beta(\text{age})$ knots + legacy AFG $\kappa$.
- **Rung 2 (+ Saltzman $\mu = 0.35$ on MKT/OFF):** Refit 7 $\beta(\text{age})$ knots + old AFG $\kappa$.
- **Rung 3a (+ Income heterogeneity $\eta$, `fpl_proj_base`, `[138, 400]`):** Jointly fit 7 $\beta(\text{age})$ knots + $\eta$ to the 9 Tier 1 household moments + old AFG $\kappa$.
- **Rung 3b (+ AFG `holders_drop` Tier 1 offer fix):** Refit `offer_kappa_size` using `holders_drop` (holding Rung 3a household parameters).
- **Rung 3c (+ `offer_public_freeze = TRUE` = Core v0.3 candidate):** Freeze government employers (`private == FALSE`) from private-sector AFG offer drops/gains (holding Rung 3b parameters).
- Score `eptc_perm` at every rung so each structural change's effect on coverage, premiums, and cost is cleanly attributed.

### 6.2 Hard Stop Rules (All Must Pass Before Locking v0.3)
1. Solver convergence: max `|Tebaldi age gap| < 0.02 pp`, income-slope residual `|z| < 0.5`, CommCare `|z| < 2.0`, all 3 AFG offer elasticities exact within `1e-4`.
2. Every shifter calibration, premium loop, and PO CSR loop converges cleanly (zero cap hits).
3. No parameter on a bound (`beta_k` strictly inside `(5, 150)`, `eta` strictly inside `(-0.5, 1.5)`, `kappa > 0`).
4. Weighted `9 x 8` Jacobian in `(\ln \beta_1, \dots, \ln \beta_7, \eta)` has condition number `< 1e4`; report the full `8 x 8` parameter correlation matrix from $(J^T J)^{-1}$ as a diagnostic.
5. Pooled thin-cell Marketplace weight in `138-400% FPL` `< 10%` for both singles and families.
6. Coverage conservation `< 1e-12` and federal ledger residual `= 0` (`< 1e-9` before rounding) on all 6 scored policies (including `medicare_buyin`).

### 6.3 Preregistered Sensitivities (Reported Only, Never Selected Post-Hoc)
1. `beta_fpl_hi = 600` (vs. Primary `400`).
2. `mu` bracket on MKT/OFF: `{0.31, 0.35, 0.405, 0.50}`.
3. `budget_frac`: `{0.20, 0.30, 0.50, Inf}`.
4. Worker WTP weight in synthetic firms: `equal` vs. HISIM2 `(1 + pct)/3`.
5. `log_cons_floor`: `{500, 1000, 2000}`.
6. Employer offer checks: `offer_public_freeze = FALSE` (Rung 3b), AFG `all_workers_fixed` sensitivity, and AFG including unmatched private `LJCW == 1` holders.

---

## 7. Pre-Committed Expected Directions & Grading Tags (Before Any v0.3 Run)

Note: Under `(clamp(fpl_proj_base, 138, 400) / 214.2)^eta` with $\eta \approx 0.75\text{--}0.85$, $\beta$ falls ~28%-32% at `<=138% FPL` and rises ~1.6x-1.7x at `>=400% FPL`.

> **Pre-Held-Out / Pre-Tier-2 Magnitude Addendum (2026-12-19, post-Phase 3 Tier 1 fit, prior to any held-out or Tier 2 run, per Claude Opus 5.5 audit):** The note above assumed the 7 age knots remained fixed at v0.2.5 levels when $\eta$ turned on. In the converged Tier 1 joint fit (`eta = 0.8767`, SE `0.0585`), the 7 age knots rose `+26%` to `+31%` at `fpl_ref = 214.2` (from `33.52..25.59` at Rung 2 to `42.85..32.23` at Rung 3a) because the enrollment-weighted harmonic mean of `(fpl / 214.2)^0.8767` in Tebaldi's sample is below 1. Net realized $\beta$ relative to Rung 2 (`v0.2.5` age scale):
> - At `<=138% FPL`: multiplier `0.680 x 1.28 ≈ 0.87x` (`-11%` to `-14%`, NOT `-28%` to `-32%`).
> - Crossover vs. v0.2.5: **`~162% FPL`** (households above `162% FPL`, including most ESI workers, are *more* price-sensitive than in v0.2.5).
> - At `>=400% FPL`: multiplier `1.729 x 1.28 ≈ 2.21x` (`+118%` to `+126%`, NOT `1.6x-1.7x`).
>
> All pre-committed expected directions in the table below remain unchanged and are graded as committed; note that the child crowd-out lowering mechanism at `<=138% FPL` is substantially weaker than initially anticipated, while `>400% FPL` and ESI worker sensitivity above `162% FPL` are stronger.

| Metric | Category / Tag | v0.2.5 | Expected Direction in Core v0.3 | Mechanism |
|---|---|---:|---|---|
| Tebaldi Table 3 row 4 (Silver own-prem elasticity, 7 ages) | Held-out literature | `-1.58%` to `-0.61%` (vs. `-2.48%` to `-1.49%`) | **Stronger (more negative), closer to Tebaldi** | Lower `mu["MKT"] = 0.35` raises within-Marketplace tier substitution |
| Worker ESI take-up elasticity (offers fixed) | Held-out literature | `-0.065` (band `-0.10` to `-0.03`) | **Slightly stronger (more negative)** | Higher $\beta$ above 214% FPL (clamped at 400%) |
| Child Medicaid/CHIP crowd-out | Held-out literature | `0.55` (band `0.25` to `0.55`) | **Slightly lower (inside band)** | Lower $\beta$ at `<=138%` to `200% FPL` reduces utility sensitivity; `mcd_oop_share` `0.02 -> 0.0291` slightly lowers MCD value |
| 2025-26 expiration: `individual_market` | Tier 2 (`post_revision`) | `-20.3%` (band `-22` to `-10`) | **Slightly more negative** | Higher $\beta$ at `250-400%+` partially offset by lower $\beta$ below 214% |
| 2025-26 expiration: `marketplace_gt400` | Tier 2 (`post_revision`) | `-23.9%` (band `-55` to `-35`) | **Substantially more negative, toward `-35%` to `-55%`** | `beta_fpl_hi = 400` raises $\beta$ ~1.6x-1.7x at `>=400% FPL` |
| 2018 silver loading: `marketplace_250_400` | Tier 2 (`post_revision`) | `+37.8%` (band `+8` to `+14`) | **Uncertain / likely still overshoots** | Lower `mu` shifts metal mix; `$0`-premium salience unchanged |
| Medicaid unwinding / Arkansas / P.L. 119-21 | Tier 2 / Historical / Tier 3 | Arkansas `76.2%` vs. `~25%`; P.L. 119-21 `-5.39M` | **Small shift in low-income destination mix; Arkansas still far above `~25%`** | Lower $\beta$ at `<=138% FPL` (~-28%) + W12 3-band OFF/MCD cells; monthly hours volatility waits for v0.3.5 |
| `eptc_perm`: ESI loss & net insured | Tier 3 (CBO `-3.5M` / `+3.4M`) | `-6.29M` / `+2.07M` | **Smaller ESI drop, larger net insured gain** | AFG `holders_drop` cuts `kappa_lt100` (~0.4x) and `kappa_1000p` (~0.74x) + `offer_public_freeze = TRUE` removes 18.4M government offer holders |
| `public_option`: net insured & ESI | Tier 3 (Urban/RAND `+0.16M` to `+1.2M`) | `+0.03M` / `-5.00M` | **Smaller ESI drop, higher net insured** | Same AFG `holders_drop` + `offer_public_freeze` fixes |
| `medicare_buyin`: ESI drop & net cost | Tier 3 (Urban mostly MKT; `+$95M`) | `-1.41M` / `NA` | **Smaller ESI drop; net cost now closed with zero residual (still > Urban)** | Offer fixes reduce ESI draw; `mbi_ledger()` split + BHP/1332 closes net cost |
