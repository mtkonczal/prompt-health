# PROMPT Core v0.3.15 Handoff (Leading to v0.4 Final Launch Lock)

Created 2026-12-22 at the close of PROMPT Core v0.3.10. Per owner Mike Konczal's direction (2026-12-21), **Core `v0.4` is reserved for the final public launch lock**, and **`v0.3.15`** is the dedicated structural-modeling wave that resolves the known behavioral and market-equilibrium misses documented in `v0.3.5` and `v0.3.10` before `v0.4` locks.

All `v0.3.10` numerical infrastructure (Neumaier conservation, tightened tolerances, PO cache/warm start, relative 2-cycle quarantine, Option B `Yr 1/5/10` single-target persistence, strict CLI `--config`/`--out` guards) is now locked and verified, providing a clean, reproducible base for `v0.3.15`.

---

## Priority 1: Benchmark Silver Feedback & Multi-Plan Silver Differentiation

Owner explicitly highlighted benchmark silver behavior as a centerpiece of `v0.3.15`.

1. **Why current benchmark feedback under-responds:** On permanent ePTC (`r = 0`), PROMPT produces `-3.35%` benchmark silver change vs. CBO `-7.6%` / Urban `-5.7%` (and `-3.8%` on 10-yr `r_w` vs. CBO `-7.6%`). Two distinct channels emerged from `v0.3.5` and `v0.3.10`:
   - **Single-plan Silver structure (blocks silver loading & Tebaldi row 4):** Currently `mS` is a single representative Silver plan, so the model cannot represent within-Silver plan dispersion, SLCSP-vs-lowest-Silver spread, or insurer silver-loading pass-through across plan tiers. Held-out Tebaldi (2025) Table 3 row 4 pure Silver shock gives `-1.36%` to `-0.49%` (honest miss). Adding multi-plan Silver differentiation (at minimum lowest Silver vs. SLCSP benchmark vs. higher-price Silver) is the structural prerequisite for realistic benchmark feedback and silver-loading backcasts.
   - **Risk-pool / `budget_frac` interaction:** Our `v0.3.10` `S1` sensitivity revealed that simply removing the hard `budget_frac = 0.30` cliff deepens `eptc_perm` benchmark feedback from **`-3.35%` to `-4.80%`** (a `1.45 pp` shift without touching `beta`). One hypothesis to test in `v0.3.15` is whether the hard `30%` cutoff artificially truncates healthier higher-income marginal entrants under current law (not yet decomposed by age/morbidity in `v0.3.10`).
2. **Deliverables for `v0.3.15`:**
   - Multi-plan Silver representation (SLCSP benchmark distinct from lowest-price Silver) with sourced rating-area spread data from CMS PUFs.
   - Full risk-adjustment / morbidity-gradient audit on marginal ePTC entrants (check why marginal enrollees under-shift pool average risk `Rstd/Rstd0` relative to CBO/Urban).
   - Re-evaluate silver-loading and 2025-2026 Tier 2 backcasts out-of-sample (strictly no fitting to Tier 2).

## Priority 2: Medicaid & MediKids Fresh Re-Approach

Owner explicitly flagged Medicaid and MediKids for a fresh, first-principles redesign in `v0.3.15`.

1. **MediKids (S. 5037) program rule and ECD dual-stacking:** `v0.3.10` `S4` proved that even calibrating `ecd_cal_mode = "target"` (`1.51M` base dual children, `g_dual = -0.589`) still leaves `+9.96M` dual-stacked children (`+$18.12B` vs. `+$30.56B` headline) because `ECD` costs the same as `EF` once every child becomes eligible. Before any refit, lock the statutory MediKids coordination rule (primary vs. secondary payer vs. ESI-bar/wraparound pricing, plus explicit administrative take-up/enrollment friction for children already covered by ESI).
2. **Medicaid work requirements (P.L. 119-21) and SIPP staging:** Stage SIPP panel data with explicit provenance to model monthly hours volatility, reporting/paperwork churn, and statutory exemptions directly, replacing the small-sample Arkansas denominator (`n = 44`) and closing the partial-scope gap relative to CBO 61837 (`-5.27M` vs. `-6.0M` matched).
3. **Medicaid unwinding ESI transition share:** Investigate why Tier 2 unwinding ESI transitions under-match observed administrative/survey flows, separating passive auto-renewal/redetermination churn from active ESI offer take-up.

## Priority 3: `budget_frac = 0.30` Affordability Cliff & Full Tier 1 Refit

Our `v0.3.10` work elevated `budget_frac = 0.30` from a minor assumption to a first-order structural finding across BOTH economics and numerics:
- **Numerics:** The traced `vistnes_strict_boundB` Year 2 outer 2-cycle (`pid = 3198702`) stems directly from the hard `1[prem <= 0.30 * income]` cliff, and intermediate `mbi_solve_aca` secant-probe jumps likely reflect the same mechanism (`vistnes_strict_boundA` Year 8's `8.52e-6` hard-stop remains undiagnosed). Under `S1 budget_frac = Inf`, **no** discrete jumps were logged across the three static `r = 0` policies (`eptc_perm`, `public_option`, `medicare_buyin`; dynamic `boundA`/`boundB` paths were not tested).
- **Economics (`S1`):** Removing the hard `30%` cliff shifts `eptc_perm` net cost from `+$41.24B` to `+$36.22B` (`-$5.02B`), deepens `eptc_perm` benchmark from `-3.35%` to `-4.80%`, and moves `public_option` insured from `+1.50M` to `+1.10M`.
- **Action for `v0.3.15`:** Evaluate replacing the hard `0.30` cutoff with either `Inf` (relying on the continuous log-income `log(max(inc - prem, floor))` budget constraint already in the 2021 utility form) or a smooth, sourced liquidity/affordability penalty, paired with a **full Tier 1 `beta(age, fpl)` + `eta` + `kappa` refit** strictly against literature elasticities (never selected on CBO/Urban/RAND or Tier 2 fit). Also diagnose the counterfactual `vistnes_strict_boundA` Year 8 hard-stop observed at `v0.3.10` tolerances (`prem_resid = 8.52e-6`, `inner_gap = 2.84e-14`, `estim.prec = 5.00e-11`, cause undiagnosed).

## Priority 4: Household Auto-Renewal Inertia & Additional Structural Boundaries

1. **Year-1 auto-renewal / `$0`-premium inertia (`15_transition.R`):** W19 CMS OEP 2025-2026 showed a uniform `-16.8` to `-22.4 pp` overshoot across all six age bands, and `v0.3.10` `S3` (`beta_fpl_hi = 1000`) confirmed lifting the 400% FPL clamp raises `>400%` price sensitivity (`-53.58% -> -59.56%` on 2026-base reverse expiration) while pushing the age `50-64` share of `>=400%` deltas even higher (`60.0% -> 62.6%` vs. `41.3%`). Source an independent incumbent coverage-retention parameter (distinct from Handel-style plan-switching inertia) for Year-1 OEP comparisons without distorting long-run equilibrium.
2. **Firm-age & asymmetric employer persistence:** Address the `-11.7 pp` Markov stationarity gap (`v0.3.5` D8) only if sourced entry/exit or asymmetric drop/add transition rates become available.
3. **Public Option sourced parameters:** Replace judgment constants (`util = 1.05`, `l_po = 0.08`, `lambda = 0.25`, `rho = 0.25`) where external evidence exists; `v0.3.10` `S2` showed PO insured spans `+1.06M` (`l_po = 0.12`) to `+2.20M` (`rho = 0.00`).

## Priority 5: Next-Stage Runtime Speedups (Cutting 7h Suite to 15-90 Min)

`v0.3.10` cut the 4-policy 10-year suite from `14.51 h` to `7.04 h` wall time (`6.98 h` summed nodes; `PO` `5.90x` faster, `MBI` `2.00x` wall / `2.04x` summed nodes). Three low-risk speedups remain for `v0.3.15` (pure engineering, zero economic change):
1. **Port PO's solve-local price-invariant cache to `mbi_eval()` and `eval_both()`:** Expected ~3x speedup on MBI (`184m -> ~55m`) and ePTC (`111m -> ~35m`).
2. **Adaptive inner ACA tolerance during early `mbi_outer_solve()` secant probes:** Use `1e-5` while `|AC - P| > $5` and tighten to `1e-8`/`1e-10` near the root (~2x further speedup on MBI).
3. **Optional `Rcpp` core kernel for `cm_eval_core` / `fm_eval_core` / `mbi_eval` before `v0.4`:** Eliminates repeated R matrix allocations across `130k`-row evaluations, taking a full 4-policy 10-year sweep down to **~15-25 minutes** on a laptop.

## Deferred Until `v0.4` Final Launch Lock

- Refresh `healthcare_model_slides.qmd` once `v0.4` locks.
- Keep `base_file/R/06_taxes_eligibility.R` untouched unless PolicyEngine inputs intentionally change.
