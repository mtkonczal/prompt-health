# PROMPT Core v0.3.5 Preregistration (`docs/prereg_v035.md`)

**Date:** 2026-12-19 (amended post-draft per independent referee audits by Claude Opus 5.5 `t66` and Codex Astra `t67`, before any code edit or policy run)  
**Branch:** `v0.3.5` (branched from `main` at `1de6e1d`, Core v0.3.0 tag `v0.3.0`)  
**Owner ruling (2026-12-19):** Approved Option A (employer persistence path + employer-offer hygiene + ledger OASDI reconciliation + W19/historical checks + read-only diagnostic audits), deferring Medicaid/MediKids model changes and household-utility rebuilds to v0.3.10 (with v0.4 reserved as final lock).  
**Team:** Conductor (`t64`), Coder (`t65`), Independent Referees Claude Opus 5.5 (`t66`) and Codex Astra (`t67`).

---

## 1. Locked Core v0.3 Baseline (Untouched in v0.3.5)

Core v0.3's household calibration (`choice_model/config/v03_literature.R`, SHA-256 `8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8`) remains **100% locked**:
- `beta(age, fpl)` knots `(42.85, 43.13, 42.51, 37.56, 38.04, 31.74, 32.23)` and `eta = 0.87674` (`[138, 400]` clamp, `beta_fpl_ref = 214.2`).
- `mu = 0.35` on MKT/OFF, `0.50` on family ESI/PUB; `theta = 0`; `mcd_oop_share = 0.0291`; KFF EHBS 2026 plan design & growth; W12 shifter cuts; `offer_public_freeze = TRUE`; `po_solver = "anderson"`.
- Locked private-sector AFG `kappa = (3.1854, 3.1854, 6.2281, 3.5701)e-4` stays untouched on the headline static (`r = 0`) and headline persistence paths (re-solved ONLY on the separate `I.B.2` sensitivity arm and AFG 95% CI sensitivity arms).
- **Never modified:** `base_file/R/06_taxes_eligibility.R` (PolicyEngine cache guard).
- **Firewall rule:** Zero behavioral parameters are selected or tuned against CBO, Urban, RAND, Tier 2 backcasts, or the MEPS-IC historical DiD. Every miss (including widened Public Option insured overshoots) is reported plainly.

---

## 2. Verified Primary Empirical Anchors (Archived on Disk with SHA-256)

All public sources below were fetched, staged, and hashed on 2026-12-19 before any v0.3.5 code edit or policy run:

1. **Abraham, Royalty & Drake (2016), *Health Affairs* 35(11): 2133-2137** (`references/external/abraham_2016_ha/CoveredCA_2016-11-17_packet.pdf`, pp. 105-109, `download_info.txt`):
   - **Primary sourced persistence assumption (employee-weighted, Opus B1 post-draft amendment before any run):** PROMPT's `P_i` is employee-weighted, whereas Exhibit 1 is establishment-weighted (81% small firms). Abraham et al. (p. 107) report worker-weighted 2013->2014 gross flows: **`1.50%`** of workers in establishments that dropped coverage and **`0.73%`** in establishments that added coverage. Paired with archived MEPS-IC 2013 Table `I.B.2` (`S13 = 84.9%`, SE `0.29%`, `data/raw/meps_ic_hist_2026-12-19/meps_ic_series1_2008_2019.csv`):
     - `d0_w = 1.50 / 84.9 = 0.0176678445` (`1.77%`), `a0_w = 0.73 / (100 - 84.9) = 0.0483443709` (`4.83%`).
     - **`r_w = 1 - d0_w - a0_w = 0.9339877846`** (`lambda_w = 0.0660122154`).
     - Fixed-price permanent shock realized shares `1 - r_w^t`: **6.60% (Yr 1), 18.53% (Yr 3; exact `18.525%`), 28.93% (Yr 5), 49.49% (Yr 10), and 29.98% (10-year average; exact `29.984%`, corrected from earlier typo `29.88%`)**.
     - *Mandatory disclosures:* (a) Cross-sample denominator (`2014` panel gross worker flows divided by `2013` MEPS-IC cross-section stock `S13`); (b) `2014` is an ACA treatment year (mandate anticipation + ACA drops bias `a0 + d0` up and `r` down toward frictionless); (c) stationarity `a0_w / (a0_w + d0_w) = 73.24%` vs. `84.9%` fails, confirming net downward adjustment in 2013->14; (d) `r_w` is a **sourced persistence assumption** for adjustment speed, not a causal switching-cost estimate (two-wave churn cannot separate state dependence from persistent firm heterogeneity or survey error).
   - **Exhibit 1 (establishment-pooled, mandatory sensitivity):** `both = 46.38%`, `neither = 49.08%`, `dropped = 3.45%`, `added = 1.10%` (sum `100.01%` from rounding; `n ~ 26,400`). Exact full-precision: `d0_est = 0.0692354004`, `a0_est = 0.0219210841`, **`r_est = 0.9088435155`** (`lambda_est = 0.0911564845`). Realized shares: **9.12% (Yr 1), 24.93% (Yr 3), 37.99% (Yr 5), 61.55% (Yr 10), 38.63% (10-yr average)**. Stationarity check: `24.05%` vs. `49.83%` (fails). Published Exhibit 1 95% CI bounds (`dropped 3.16-3.74%`, `added 0.94-1.25%`) imply `r_est in [0.901, 0.917]` (reported as sensitivity bracket).
   - **Exhibit 2 size stratification (explicitly synthetic sensitivity only):** Exhibit 1 (`~26,400`) vs. Exhibit 2 complete-case sample (`~21,900`, only `~19` large-firm adders) cannot be treated as observed size transitions (`80.19%` implied small share vs. `81.03%` printed). Recomputed synthetic `(d, a, r)`: `<50 = (0.106944, 0.020137, 0.872919)` (stationarity `15.8%` vs. `38.5%`, fails), `50+ = (0.007842, 0.125130, 0.867028)` (stationarity `94.1%` vs. `94.8%`). Bound the `25-99` bin straddle both ways (confining `<50` to `lt25` vs. `lt25 + s25_99`).
2. **Vistnes, Rohde, Miller & Cooper (2017), *Health Affairs* 36(9): 1632-1636** (`references/external/vistnes_2017_ha/pubmed_28874491.json`, sensitivity anchor):
   - Small employers (`<=50`, 2014->2015): `d0 = 0.146`, `a0 = 0.055`, **`r_vistnes = 0.799`** (`lambda = 0.201`; Yr 1/3/10 = `20.10/48.99/89.40%`). Never extrapolated to `100+` firms; bound `25-99` straddle both ways.
3. **Census BDS API (2017-2022)** (`data/raw/bds_2022_2026-12-19/`, staged `choice_model/data/bds_firm_deaths_2017_2022.csv`):
   - Pooled employment-weighted death rates (`FIRMDEATH_EMP / EMP`): `lt25 (1-19) = 0.054718`, `s25_99 (20-99) = 0.032468`, `s100_999 (100-999) = 0.015339`, `s1000p (1000+) = 0.001310`. Reproduces locked `offer_temp_mult = (0.411, 0.371, 0.338, 0.309)` to 3 decimals (disclosing `20` vs. `25` cut mismatch).
4. **Abraham, Feldman & Graven (2014, CES-WP-14-01)** (`references/external/afg_2014_ces/CES-WP-14-01.pdf`):
   - Verified Table 3 tax-price elasticities from employee-weighted establishment binary logits (2008-2010 MEPS-IC, `n = 93,692`): `0-49 = -0.8133 (0.0666)`, `50-499 = -0.2619 (0.0516)`, `500+ = -0.1227 (0.0472)`.
5. **AHRQ MEPS-IC Historical Series I (2008-2019) & Series II State x Size (2012-2019)** (`data/raw/meps_ic_hist_2026-12-19/`, staged CSVs with estimates + SEs) + **MEPS-IC 2025 `offer_margins_ib2.csv`** (`I.B.2` and `I.B.2.a` extracted from `ic25_ia_g.pdf`) + **AHRQ Statistical Briefs #492 & #503** + **Lennon (2021, SEJ)**.

---

## 3. Attribution Ladder & Exact Implementation Contracts

Every new mechanism is gated behind an **inert-by-default** switch in `cm_params()`. With all switches OFF, v0.2.5 and v0.3 fixtures must reproduce bit-identically.

**Single factored offer-response helper (Opus B4):** Factor one shared `eo_offer_response(h, nh, dW, dWn, firms, prm, kappa, P_prev = NULL, ...)` helper called by BOTH `11_employer_offers.R` and `26_medicare_buyin.R:682-728`. Add a cross-implementation unit test proving `mbi_offer_dv()` with the buy-in inert equals one `eo_scenario()` pass to `< 1e-12` under E1, E2, and E4.

| Rung | Switch / Change | Headline? | Refit | Exact Specification |
|---|---|---|---|---|
| **E0** | Core v0.3 (`R3c`) + `R3b` reference (legacy 2-pass) | Ref | None | Exact reproduction of locked `v0.3.0`. Legacy MBI `+1.255e-12 M` noted separately from stable-sum certification. |
| **E1** | `offer_nonworker_freeze = TRUE` | **Headline** | None | Attach `PEMLR` to both `h` (holders) and `nh` (gainers) in `eo_holders()` and `eo_gain_universe()`. For unmatched rows (`!pid %in% firms$workers$pid`) with `PEIO1COW == 0L & PEMLR %in% c(5L, 6L, 7L)` (retired, disabled, other NILF), set `P1 = P0, P_eff = P0, d = 0, g = 0`. Leave other `COW 0` and `COW 8` unchanged and tabulate separately. Verify matched AFG moments untouched. |
| **E2** | `offer_unmatched_priv_impute = TRUE` | **Headline** | None | For unmatched private rows (`!pid %in% firms$workers$pid & PEIO1COW %in% c(4L, 5L)`): use **common raw `NOEMP` bins** (`1:2 -> lt25`, `3 -> s25_99`, `4:5 -> s100_999`, `6 -> s1000p`; exclude `NA`/other unknowns BEFORE any `lt25` fallback!) computed prior to matched `firm_size` overwrite. At each pass, assign worker-weighted means of matched private donors' pooled `dWbar` and (in E2b) firm `P0` separately for holders and gainers by `(raw_size, expansion, wage)` with fallback dropping `wage`, then `expansion` (`min_n = offer_min_cell_n = 30`). Keep imputed `P0` fixed across years; retain legacy values for unknown/unsupported cells and report weighted mass; never insert recipients into `M`. Report E2a (`dWbar` only) then E2b (`+ P0`) at fixed `kappa`. Masking check: hold out matched private workers with `earnings in [5000, 10000)` (excluding own signal from donor pool) and report weighted MAE and mean bias on `dWbar` and `P0`. |
| **E3** | `ledger_esi_budget_split = TRUE` + `ledger_oasdi_cap_prorate = TRUE` (`ledger_holder2_mtr = FALSE` headline; `TRUE` sensitivity on non-PO policies) | **Headline (gated on audit)** | None (fiscal only) | Reconcile `ledger_tax_rate_split()` (`18_ledger.R:320-331`) with `cm_esi_pt_wage()` (`18_esi_contrib.R:177-186`): (a) prorate employer + employee OASDI across the `$184,500` cap room (`room = pmax(0, cap - wages)`) when `wages + er_prem` crosses `$184,500`, subtracting only PolicyEngine's embedded 2025 employee OASDI (`$176,100`, `$100` forward diff) before adding 2026 OASDI; (b) preserve `split$total == ledger_tax_rate(mtr)` **identically** for every below-cap worker at ANY `mtr` (including `0 <= mtr < 0.0765`, removing the upward low-MTR floor distortion!). Gate the new arithmetic behind `ledger_oasdi_cap_prorate = TRUE` and separate holder-2 attribution behind `ledger_holder2_mtr = FALSE` (Opus NOTE 1 pre-Phase-3 lock: headline E3 = E3b on all 6 policies because PO `S12/SPO12` `f_pub` guard refuses `ledger_holder2_mtr = TRUE`; E3a reported as sensitivity on non-PO policies). Wire into all three calls of `ledger_path_lines()` (`18_ledger.R:738-740`) and `mbi_ledger()`. Require unit tests by hand for below, crossing, above cap, missing wages, dual holders, and `mtr = 0.05`. Must leave coverage and premiums bit-identical. If audit fails, keep legacy fiscal default and report split as sensitivity. |
| **E4** | **In-loop MEPS-IC Markov-persistence offer path** (`offer_persistence_r`, fixed-cohort real 2026$ `t = 1..10`) | **Headline Dynamic Path (shown beside `r = 0` Long-Run Limit)** | None | Inside `eo_offer_response()` (called by both `11_employer_offers.R` and `26_medicare_buyin.R`): at each policy year `t = 1..10`, iterate offers and premiums to **joint convergence** (`max(|d_new - d_old|, |g_new - g_old|) < 1e-8`, cap 100, stop on failure; also isolate legacy 2-pass vs. converged difference at `r = 0`!). Within year `t`, hold `P_{t-1}` fixed (keyed by stable `pid` and role `s/f1/f2` for holders and gainers; `P_0 = P0`), compute frictionless target `P*_{i,t} = plogis(qlogis(P0_i) + kappa_s * dWbar_{i,t})`, set `P_eff_{i,t} = P_{i,t-1} + (1 - r_s) * (P*_{i,t} - P_{i,t-1})`, and feed `P_eff` vs. `P0` into clipped cumulative `d` and `g` (`d` and `g` are cumulative stock changes relative to baseline, NOT annual gross churn). Commit `P_{i,t} = P_eff_{i,t}` once year `t` converges; re-solve enrollment, premiums, and ledger each year. Preserve public and nonworker freezes (`P_eff = P0`). For 3-year `eptc_temp`, set `offer_temp_mult = 1` for `t = 1..3`, then revert schedule to current law for `t = 4..10` keeping the offer loop active (tracking post-expiry price/offer decay). Primary persistence: **employee-weighted Abraham (2016) `r_w = 0.9339877846`**. Always show **Yr 1, Yr 3, Yr 5, Yr 10, 10-Yr Fixed-2026-Economy Average, and `r = 0` Long-Run Limit** (plus legacy discounted `eptc_temp` for `r = 0`). |

### Locked Comparator Mapping (Opus B3 — Locked Before Any Score)
- **CBO 10-year annual averages** compare ONLY with the **E4 10-year fixed-2026-economy path average** (explicitly labeled fixed-2026-economy, distinct from nominal `13_projection.R`).
- **Urban HIPSM and RAND COMPARE static equilibria** (including Public Option) compare with the **`r = 0` long-run limit**, with the persistence path shown beside it.
- **No Year-1 path value** is graded against any outside model.

### Mandatory Preregistered Sensitivities & Diagnostic Arms (Reported, Never Selected)

> **Dated Protocol Deviation (2026-12-20, owner-approved, concurred by Claude Opus 5.5 `t66` and Codex Astra `t67`):** All 6 final static `r = 0` scores (`E4_r0_conv`, `pl119_wr_rd`, `medikids`) and all 40 primary 10-year `r_w` persistence years (`eptc_perm`, `eptc_temp`, `medicare_buyin`, `public_option`), plus `COW 6/7`, `I.B.2`, AFG `500+` CI, `kappa_1000p = 0`, and `p3_switch_a` DiD, ran at strict `offer_outer_tol = 1e-8` (max `outer_gap <= 6.7e-9`). Attribution ladder rungs `E0` through `E3` intentionally retain legacy 2-pass comparisons (`outer_gap` `0.22-0.78`; PO and MBI `E0_R3c` imported from locked Core v0.3) so outer convergence is cleanly isolated at `E4_r0_conv`. Secondary 10-year persistence sensitivity arms (item 1 below) follow two dated adjustments:
> - *(a) Secondary tolerance:* After `tol_audit_v035_eptc.csv` passed on `eptc_perm` (`max 0.036%` of distance from `primary_rw`) but tripped `1.011%` (`$0.55M` on `$54.5M`) on `eptc_temp` Year-10 net federal cost, `abraham_r_est`, `abraham_r_est_ci_lo/hi`, and `abraham_ex2_boundA/B` ran at strict `1e-8`; the remaining 5 secondary ePTC arms (`vistnes` × 4, `bds_replacement`) run at `1e-4` on `eptc_perm` and `1e-5` on `eptc_temp` (gated on a paired `1e-5` vs `1e-8` audit on `abraham_r_est` checking all 23 reported metrics including all four Year-10 outputs `< 1%` of distance from `primary_rw`, falling back to `1e-8` if exceeded). Every row carries an explicit `outer_tol` column.
> - *(b) Omitted secondary Public Option arms (scope deviation):* On Public Option, after `primary_rw` completes all 10 years at strict `1e-8`, secondary 10-year PO persistence sensitivities are trimmed to `abraham_r_est` (strict `1e-8` + paired `1e-4` audit) and `bds_replacement` (using `1e-4` only if the PO `abraham_r_est` audit passes `< 1%`, else `1e-8`). The omitted PO secondary arms (`abraham_ex2_boundA/B`, `vistnes_strict/paired`, `r_est` CI) are disclosed as a protocol deviation and are never reported as computed PO numbers (any reference to ePTC ranges is labeled as an inference). No stop rule, comparator mapping, or headline number uses a relaxed tolerance.

1. **Persistence sensitivities (ePTC perm/temp + Public Option):**
   - **Establishment-pooled Abraham (2016) Exhibit 1:** `r_est = 0.9088435155` + 95% CI bracket (`r = 0.901`, `r = 0.917`).
   - **Synthetic Abraham Exhibit 2 size-stratified:** `<50 = 0.872919`, `50+ = 0.867028`, bounding `s25_99` both ways (`lt25` only vs. `lt25 + s25_99`).
   - **Vistnes (2017) `<=50`:** `r = 0.799` on `lt25` (and `s25_99` straddle bound), with `100+` at `r = 0` (strict) and at `r_w = 0.933988` (paired).
   - **BDS constant-mass replacement:** `(1 - delta_s) * r_w` using staged `bds_firm_deaths_2017_2022.csv` `delta_s = (0.054718, 0.032468, 0.015339, 0.001310)` (assuming replacement at `P*`; closure not counted as incumbent drop).
2. **Unmatched self-employed `COW 6/7` sensitivity:** Explicitly restricted to **unmatched** rows (`!pid %in% firms$workers$pid`); headline retains V10 rule; report joint `COW 6/7` freeze plus separate `COW 6` and `COW 7` freeze arms.
3. **MEPS-IC `I.B.2` & `I.B.2.a` denominator bridge + `I.B.2` `P0` scored sensitivity arm:**
   - Bridge `all private -> I.B.2 offering workplace -> I.B.2 x I.B.2.a eligible -> CPS own/could 84.53M -> modeled holders 77.47M` by size x hours x wage + clip/donor-sorting audit.
   - Build separate `synthetic_firms_M_v6_ib2.rds` swapping ONLY `I.A.2 -> I.B.2` (same seed, `M`, rank mapping, shrinkage, clipping; no raking), run old-`kappa` decomposition, re-solve AFG `kappa` (`< 1e-4`), and score both drop (`eptc_perm`) and offer-gain (`pl119_wr_rd` / expiration) shocks. Keep `I.A.2` in headline.
4. **Large-firm `1,000+` bracket:** Jointly re-solve AFG at `500+` 95% CI endpoints `-0.215212` and `-0.030188` (logging any infeasible endpoint without retargeting), plus `kappa_1000p = 0` stress arm showing broken AFG `500+` residual.
5. **Statutory IRC §4980H(a)/(b) exposure appendix (diagnostic only):** Exact 2026 IRS Rev. Proc. 2025-26 (`$3,340 / $5,010`, 30-FT reduction, `(a)` vs. capped `(b)`, zero-trigger bounds, pre-tax equivalent at 21% federal / 25.8% combined illustrative rates) + logit-unit consistency check vs. Lennon (2021) (stating size/year/vintage mismatches explicitly; no `rho` inversion).

---

## 4. Non-Employer Fixes, Held-Outs, Falsification & Hygiene

1. **Fix `21_v03_heldout.R:60` `SM1S/SM2S` Silver shock:** Shock `0.01 * (C[SMkS] - C[Sk])` (`k = 1, 2`); unit-test zero net Silver and unchanged ESI; publish old and new 7-bin series.
2. **Deferred W19 checks (both on disk):**
   - **CMS OEP 2025 -> 2026 by age band** (`0-17, 18-25, 26-34, 35-44, 45-54, 55-64`), common geography, reconciling suppressed/65+ counts, separating selections from effectuations.
   - **D34 ACS `>=400%` age share** (ages 50-64 among under-65 direct purchasers, ACS 2023+24 vs. MKT+OFF; labeled **post-revision**; add strict `>400%` separately). Retire Saltzman-by-age as a test.
3. **Three built-in over-identification & falsification tests (reported plainly, never tuned):**
   - **Markov stationarity check:** `a0 / (a0 + d0)` vs. MEPS-IC cross-sectional `P0` (preregistered failures: `73.2%` vs `84.9%` worker-weighted; `24.0%` vs `49.8%` pooled est; `15.8%` vs `38.5%` `<50`; `94.1%` vs `94.8%` `50+`).
   - **Firm-age offer-rate gradient check (descriptive):** Tabulate MEPS-IC 2025 `I.A.2` and `I.B.2` firm-age gradients (`<5, 5-9, 10-19, 20+` years) alongside BDS age `0-1` shares (`choice_model/data/bds_firm_deaths_2017_2022.csv`), noting why selection/cohort effects prevent pure Markov rejection without entrant offers.
   - **Historical MEPS-IC 2012-2016 Medicaid-expansion DiD:** Freeze Jan 2014 expansion states vs. through-2016 nonexpansion states (excluding 2010-13 early expanders CA/CT/DC/MN/NJ/WA and 2015-16 mid-period expanders AK/IN/LA/MT/NH/PA; `2013` `II.B.1` employment weights; state & year FE; state-clustered SEs; separate `2014` vs. `2015-16` mandate-onset contrasts across `all, lt50, s50p, s100_999, s1000p`). Pair with `p3_switch_a()` reverse-shock stress test as a directional falsification check (not a historical replay).
4. **Read-only diagnostic audits (deferred to v0.3.10 for any behavioral change):**
   - **Arkansas work-rule denominator audit (`run_historical_tests.R:49-82, 106-145`):** Reconcile `72.2%` vs. national `28.7%`, procedural draw/restoration order, and Sommers et al.'s denominator before any SIPP work.
   - **MediKids ECD dual-stacking audit:** Tabulate fitted dual shifter `g`, v6 child duals (`1.485M` reported + `4.819M` imputed), forced choices, EF/EPO/ECD flows by child count, separating `+21.23M` any-source Medicaid from `~+20.4M` incremental duals. Keep MediKids in scorecard as an explicitly flagged **diagnostic appendix**.
   - **30% `budget_frac` tabulation:** Count positive-cost exclusions and observed-alternative overrides by FPL and age.
5. **Hygiene & numerical precision:**
   - Run `mbi_lambda {0.1, 0.5}` bracket.
   - Trace and resolve `medicare_buyin_L.rds` `+1.255e-12 M` conservation exception via stable summation (without loosening `< 1e-12 M`), separating legacy `E0` from stable-sum certification.
   - Inventory orphan tests in `choice_model/tests/`, document `run_projection.R` drift, and recover/label `fit_uninsured_wealth.R` and PO constant provenance.

---

## 5. Hard Stop Rules & Preregistered Expected Directions

### Stop Rules (Must ALL Pass Before Lock)
1. **Zero off-switch regression:** `run_fast_tests.sh` PASS; `check_v02_fixture` `MATCH` on all 6 sections; Core v0.3 (`E0`) bit-identical reproduction.
2. **Persistence & cross-implementation unit tests:** `mbi_offer_dv()` (inert buy-in) == `eo_scenario()` pass to `< 1e-12` under E1, E2, E4; `r = 0` matches converged static permanent to `< 1e-12`; zero-shock gives `x_t = 0` (`0.00`); fixed-price permanent matches `1 - r^t` and post-expiry decay matches `r^(t-3)(1 - r^3)` to `< 1e-12`; `P_eff` strictly in `(0, 1)`; freezes hold at every year `t = 1..10`; outer offer-price residual `< 1e-8` (zero cap hits).
3. **E3 OASDI-cap unit tests:** Below-cap `split$total == ledger_tax_rate(mtr)` identically at `mtr = 0.05` and `0.25`; hand-calculated cap-crossing proration exact; coverage and premiums bit-identical vs. E2.
4. **Calibration & solver gates:** Household Tier 1 unchanged; AFG max relative error `< 1e-4` on `I.B.2` and AFG-CI re-solves (infeasible CI endpoints logged without retargeting); zero PO inner CSR cap hits (`gap < 1e-8`).
5. **Accounting & conservation:** Coverage conservation `< 1e-12 M` on **all 6 policies** (including stable-sum MBI!) and every year `t = 1..10` of every persistence path; federal ledger residual `< 1e-9 B` (`0.00` displayed) on every run.
6. **Fixed-offer & Tier 2 invariance:** Fixed-offer behavioral checks bit-identical; household-driven Tier 2 backcasts (2025-26 individual market, `>400%`, 2018 silver loading) move `<= 0.5 pp` (investigation trigger otherwise).

### Preregistered Expected Directions (Locked Before Running Any Score)
- **E1 (`COW 0 & PEMLR 5/6/7` freeze):** Cuts permanent ePTC lost offers by `~0.23M` (at old prices), raising insured slightly and moving PO insured slightly higher (farther above Urban/RAND).
- **E2 (`COW 4/5` donor imputation):** Small shift (`<= 0.07M` offers).
- **E3 (`ledger_esi_budget_split = TRUE` + `ledger_oasdi_cap_prorate = TRUE`):** Unambiguously lowers high-earner ESI payroll-tax offset (since below-cap rates are identical to legacy `ledger_tax_rate()`), slightly raising net federal cost on ESI-losing reforms (ePTC, PO, MBI) with zero change to coverage or premiums.
- **E4 (Employee-weighted Markov persistence `r_w = 0.933988`, post-draft B1 amendment):** At fixed prices on permanent shocks, cuts Year-1 offer drops by `93.40%` (`6.60%` realized), Year-5 by `71.07%` (`28.93%` realized), and 10-year average by `70.02%` (`29.98%` realized; exact `29.9837%`). Moves Year-1 and 10-year average ESI drops sharply less negative (10-year average permanent ePTC ESI around `-1.6M to -1.9M`, below CBO `-3.5M`; PO 10-year average ESI around `-2.1M to -2.3M`). Moves Year-1 and 10-year average net insured **higher** (pushing PO insured toward `+1.8M to +1.95M` and Year-1 ePTC insured toward `+3.5M to +3.6M`).
- **`21_v03_heldout.R:60` fix:** Tebaldi Table 3 row 4 Silver substitution becomes slightly weaker or unchanged across all 7 age bins.

---

## 6. Post-Execution Stop-Rule Exceptions Addendum (Dated 2026-12-21, Owner Signed Off)

Recorded following independent Round 5 final audits by Claude Opus 5.5 (`t66`, `docs/research/v035/final_audit_opus.md`) and Codex Astra (`t67`, `docs/research/v035/final_audit_codex.md`), and **signed off by owner Mike Konczal on 2026-12-21 per group consensus**; neither exception is covered by the 2026-12-20 speed addendum.

1. **Rule 5 numerical conservation exception (not loosened):** Stop Rule 5 requires coverage conservation `< 1e-12 M` on every year of every path without loosening. All 6 static `r = 0` scorecard rows pass (`<= 7.44e-13 M`; MBI `-4.84e-14 M`). Five dynamic rows miss `< 1e-12 M` by at most `1.6x` (`~1.5e-6` persons on `260M` modeled people, caused by uncompensated `data.table` summation in `p2_coverage()`; drivers warned at `1e-12` and enforced `1e-11`):
   - `primary_rw` `eptc_perm` Year 3: `+1.522e-12 M`
   - `primary_rw` `eptc_temp` Year 3: `+1.522e-12 M`
   - `vistnes_strict_boundA` `eptc_perm`: `1.075e-12 M`
   - `vistnes_strict_boundB` `eptc_perm`: `1.178e-12 M`
   - `vistnes_strict_boundB` `eptc_temp`: `1.234e-12 M`
   The `< 1e-12 M` criterion is preserved (not loosened) and scheduled for remediation in v0.3.10 by applying MBI's Neumaier compensated sum to `p2_coverage()`.
2. **Rule 2 stop-rule deviation (`vistnes_strict_boundB` Year 2 2-cycle, diagnostic only):** Stop Rule 2 requires outer convergence `< tol` (cap 100, stop on failure). On `vistnes_strict_boundB` Year 2 (`eptc_perm` and `eptc_temp`), the outer loop stalled at `outer_gap = 0.0180167` (`d_phi = 1.56e-5`). After observing the failure, `allow_2cycle` was enabled for this single sensitivity arm only (`choice_model/validation_v2/v035_phase3_eptc_last3.R:121,246`), carrying half A's `P_state` into Year 3. `vistnes_boundB_2cycle_diag.csv` logs `1` holder and `10` gainers moving `> 1e-4` with Year-2 amplitude `28.8` insured, `132.1` ESI, and `$2.485M` net federal cost (`~0.2%` of this arm's `$1.33B` 10-year gap from `primary_rw`); the standalone diagnostic run log (`task-1078.log`) identified `pid = 3198702` (`f1` row `9241`) toggling across the discrete `budget_frac = 0.30` cliff (not carried as an ID column in the aggregate CSV). Both `vistnes_strict_boundB` paths are labeled **diagnostic only** and **excluded from converged sensitivity ranges**.
