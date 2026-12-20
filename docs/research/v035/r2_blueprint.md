# PROMPT v0.3.5 Round 2 Consensus Blueprint: Non-Frictionless Employer Adjustment

**Date:** 2026-12-19  
**Team:** Conductor (`t64`), Claude Opus 5.5 (`t66`), Codex Astra (`t67`).  
**Sources:** `r2_opus.md`, `r2_codex.md`, `consensus_memo.md`.

## 1. Blunt Answer to "Why Not Now?" (and Why We Revised Our Recommendation)

In Round 1, we conflated two different empirical claims:
1. **Long-run steady-state attenuation** (e.g., an outside-option wedge `gamma_out < 1` or permanent switching cost that shrinks the `t -> infinity` offer drop below AFG 2014): **not identified** by public data without hand-tuning.
2. **Adjustment speed over Years 1 to 10** (the core post-ACA empirical finding in Blavin 2015, Abraham et al. 2016, Vistnes et al. 2017): **identifiable up to one explicit structural restriction** (treating observed MEPS-IC longitudinal churn as state-dependent adjustment rather than pure unobserved heterogeneity or survey noise).

Core v0.3 takes AFG's cross-sectional (long-run sorting) elasticity and books **100% of the long-run employer drop in Year 1**. Both Opus and Codex now agree we **should address this directly right now** rather than deferring it to v0.4, while keeping household Tier 1 (`beta, eta, mu`, shifters) locked and deferring Medicaid/MediKids structural changes.

## 2. Exact Mathematical Mechanism (3-Way Consensus)

For each establishment size class `s` with verified MEPS-IC longitudinal annual gross transition rates `d0_s = Pr(1->0 | 1)` and `a0_s = Pr(0->1 | 0)`:
- **Persistence eigenvalue:** `r_s = 1 - a0_s - d0_s`, annual adjustment speed `lambda_s = 1 - r_s` (and a separate BDS-replacement sensitivity `lambda_s^BDS = 1 - (1 - delta_s) r_s` using Census BDS firm exit/entry rates `delta_s`).
- **In-loop offer-stock recursion (`11_employer_offers.R` and `26_medicare_buyin.R`):** At each policy year `t = 1, ..., 10` (fixed-cohort real 2026 dollars first), compute the frictionless permanent-response target `P*_{i,t}` from current `dWbar` and locked private `kappa`, then update:
  `P_{i,t} = P_{i,t-1} + lambda_s * (P*_{i,t} - P_{i,t-1})`, with `P_{i,0} = P0_i`
  (equivalently `x_t = r_s * x_{t-1} + (1 - r_s) * (P*_{i,t} - P0_i)` and `P_eff = P0 + x_t`). Feed `P_eff` vs. `P0` into the existing clipped drop/gain formulas (`d`, `g`), holding `P_{i,t-1}` fixed during each year's price iteration and **re-solving household enrollment, Marketplace premiums, and the federal ledger every year** (never post-hoc smoothing total coverage or dollars in `15_transition.R`).
- **Temporary policies (`eptc_temp`, 3 years):** Set `offer_temp_mult = 1` in the persistence-path arm so the recursion itself attenuates Years 1-3 and decays after expiry (`r^(t-3) * (1 - r^3)` at fixed prices); never stack `offer_temp_mult` on top of `r_s`. Retain the locked static frictionless arm (with `offer_temp_mult = 0.31-0.41`) as the comparison bound.
- **Worked illustrative speeds (pending verification against downloaded primary PDFs):**
  - **Abraham, Royalty & Drake (2016) Exhibit 1 (all private establishments, 2013->2014):** `d0 = 6.92%`, `a0 = 2.19%` -> `r = 0.90884` (`lambda = 9.12%`): **9.1% in Year 1, 24.9% in Year 3, 61.6% in Year 10**, 100% in the long-run limit.
  - **Vistnes et al. (2017) (`<=50` establishments, 2014->2015):** `d0 = 14.6%`, `a0 = 5.5%` -> `r = 0.799` (`lambda = 20.1%`, or `24.5%` with BDS `delta = 5.47%`): **20.1% (24.5%) in Year 1, 49.0% (57.0%) in Year 3, 89.4% (94.0%) in Year 10**.
- **Size-coverage discipline:** Inspect exact size-stratified tables in Abraham (2016), Vistnes (2017), and AHRQ MEPS-IC longitudinal briefs before locking `lambda_s` in `docs/prereg_v035.md`. Never extrapolate small-firm (`<=50`) churn into `1000+` firms; show pooled Abraham `r` separately from strictly size-supported `lambda_s` (where uncovered size strata default to `lambda_s = 1` unless published churn exists).
- **Mandatory built-in over-identification checks (reported plainly, never tuned):**
  1. Markov stationarity check (`a0 / (a0 + d0)` vs. cross-sectional `P0`).
  2. Firm-age offer-rate gradient check (MEPS-IC `I.A.2` by firm age `<5, 5-9, 10-19, 20+` already on disk in `offer_margins.csv`, where `<10` rises from `13.6%` to `33.5%`, testing homogeneous Markov dynamics against cohort persistence).
  3. **M3 Historical Outside-Option Falsification Test:** Pull public MEPS-IC Series II state x size tables (2012-2019) and run a preregistered Jan 2014 Medicaid-expansion vs. through-2016 nonexpansion DiD (separating 2014 from 2015-16 mandate phase-in), compared against `p3_switch_a()` reverse-shock stress outputs (falsification diagnostic, never used to tune `r`).

## 3. Exact Public Data Pulls Required (Outside Sandbox, Owner-Approved)

1. Primary papers archived locally (with SHA-256 provenance): Abraham, Royalty & Drake (2016, *Health Affairs*), Vistnes et al. (2017, *Health Affairs*), AFG (2014, Census CES-WP-14-01), and any AHRQ MEPS-IC longitudinal churn brief (e.g., Briefs 492 / 503).
2. AHRQ MEPS-IC Series I national (`I.A.2`, `I.B.1`, `I.B.2`, `I.B.2.a`, 2008-2019) and Series II state x size (`II.B.1`, `II.B.2`, 2012-2019).
3. Census BDS API (`BDSIFSIZE`, `BDSFAGEIFSIZE`, 2017-2022) to replace hard-coded firm death rates in `00_params.R:224-225` and pull firm-age `<2 yr` shares with full provenance.

## 4. Scientific Risk Owner Must Accept

Two-wave gross churn `(d0, a0)` cannot distinguish (a) state-dependent switching costs (slow adjustment), (b) persistent firm heterogeneity + transitory shocks (fast adjustment), and (c) MEPS-IC survey measurement error (even slower adjustment). The persistence path is therefore a **disciplined, empirically sourced scenario for employer adjustment speed**, always reported alongside the **long-run frictionless limit (`r = 0`)**, not a causal estimate of switching costs. Furthermore, reducing Year-1 employer offer drops will move Year-1 Public Option insured **higher** (farther above Urban/RAND) and Year-1 ePTC insured **higher** (past CBO's `+3.4M`, while 10-year average ePTC insured/ESI becomes the clean apples-to-apples CBO comparator).
