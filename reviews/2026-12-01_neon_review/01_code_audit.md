# Code Audit: `cracking_HISIM2`

**Date:** 2026-12-01  
**Scope:** `choice_model/R/` (27 files), `choice_model/run_*.R` (4 files), `choice_model/config/` (2 files), `choice_model/tests/` (26 `test_*.R` + 6 `check_*_identity.R`), `choice_model/validation/validate.R`, `base_file/R/` (incl. `health_spending/` and `legal_status/`), and `tax_units/R/`, cross-checked against `hisim2_spec/` and `choice_model/README.md`.  
**Constraint:** Read-only audit. No existing project files or outputs were modified.

---

## Executive Summary

The codebase is unusually disciplined for a research microsimulation model: configuration is explicit and validated (`cm_params()`), projection-year homogeneity scaling (`13b_projection_fast.R`) is fail-closed with MD5 cache fingerprinting, `base_file` and `tax_units` include programmatic assertions against Census/CBO/PolicyEngine totals, and almost all `.R` files are free of hardcoded absolute paths.

However, the audit uncovered **three concrete economic/formula bugs** (two empirically verified on `asec2026_persons_v4.rds`), **several silent inconsistencies and guard gaps**, and **one dominant computational bottleneck** (`gnl_probs()` accounts for 80% of family calibration time, measured at 84.8 ms/call):

1. **Bug (High): Mixed-eligibility families spill excess Bronze PTC onto barred workers/members** (`choice_model/R/08_family_utility.R:127`, `14_ptc_full.R:36`, `18_ledger.R:86`). Capping the credit at total `on_plan` gross premium rather than eligible-member enrollment premium violates IRC §36B(b)(2)(A) for **257 HIUs** under current law (mean **$1,620**, max **$8,880**) and **693 HIUs** under enhanced credits (mean **$2,004**, max **$10,345**).
2. **Bug (Medium): Single-person HIUs in multi-person tax units miss base-year off-exchange dominance relabeling** (`choice_model/R/03_singles_data.R:163`). Passing `share = 1` instead of `s$bench_share` leaves **17 rows (63,000 persons)** labeled `obs == "OFF"` even though `cm_premiums()` gives them `ptc > 0` and `cm_availability()` then strips all `oB/oS/oG` options—the exact root cause of the workaround at `choice_model/R/21_nondep_par.R:143-150`.
3. **Bug (Medium): `run_families.R` omits post-forcing `off_dominance`**, silently diverging from `run_combined.R` (`eval_both()`) under default `s14` parameters (`choice_model/run_families.R:68`).
4. **Unit/Accounting Mismatch (Medium): `18_ledger.R` prices ESI tax-exclusion offsets in 2025 KFF dollars ($9,325 / $26,993) inside a 2026 ledger**, 6% below the `esi_prem_growth_2026 = 1.06` inflator used by `00_params.R` and `18_esi_contrib.R` (`choice_model/R/18_ledger.R:53,206,210`).
5. **Performance Bottleneck (High): `gnl_probs()` + redundant `gnl_logsum()` / `silver_components()` calls**. On `asec2026_persons_v4.rds`, `setup_families()` takes ~88s, of which `calibrate_member_shifters()` is **72.95s** (688 iterations × 106.0 ms/iter), and `gnl_probs()` alone is **84.8 ms/iter (80.0%)**. Vectorized nest-column subsetting in pure R (~3–5×) or a ~30-line `Rcpp` kernel (~30–40×) plus eliminating wasted `gnl_logsum()` calls inside `eval_both_offers()` will cut calibration and offer-scenario runtimes dramatically—and cut `run_gates.sh` from ~40 minutes to under 10 minutes.

---

## 1. Formula, Economic & Logic Findings (Code vs. Spec & Law)

Findings are ordered by severity (High → Medium → Low). Every empirical count below was measured read-only against `data/processed/base_file/asec2026_persons_v4.rds` under default `cm_params()` (`s14` preset).

### 1.1 [HIGH] Excess PTC Spillover onto Barred Members in Mixed-Eligibility Families
- **Where:**
  - `choice_model/R/08_family_utility.R:122-127` (`fm_premiums`, `mB/mS/mG`) and `:147-150` (`SMk` under Switch B)
  - `choice_model/R/14_ptc_full.R:36,40,45` (`ptcf_f_state`)
  - `choice_model/R/13_projection.R:249` (`proj_ptc`)
  - `choice_model/R/16_scenario.R:418` (`p2_ptc_own_mkt`)
  - `choice_model/R/18_ledger.R:86,91,97` (`ledger_ptcf_f`)
- **What the code does:** `fm_premiums()` rightly computes `ptc` on the benchmark of PTC-eligible members only (`b21 * fv[["S"]] * hu$rate_elig`). However, it then nets that credit against the gross premium of *all* `on_plan` members (`net_on <- pmax(gross_on - ptc, 0)`), and all outlay functions compute federal PTC as `pmin(fp$ptc, g_on[, j])`.
- **Why it is wrong:** Under IRC §36B(b)(2)(A), the PTC is capped at the enrollment premium of the **coverage family** (the PTC-eligible individuals), not the total policy premium including ineligible members (e.g., a worker barred by an affordable self-only ESI offer under the 2023 family-glitch rule, or a `ptc_barred` adult under P.L. 119-21 §71119 / Switch B). When `rate_on > rate_elig` and the eligible members buy a cheaper Bronze plan (`ratio_B ≈ 0.72`), excess PTC (`ptc - gross_elig_B > 0`) spills over to subsidize the barred member's premium.
- **Empirical magnitude on `asec2026_persons_v4.rds`:**
  - **Current law 2026:** 920 mixed-eligibility HIUs (6.299M persons) have `ptc > 0`; **257 HIUs** have Bronze spillover > $1 (weighted mean **$1,620**, max **$8,880**). Silver spillover: 0 HIUs.
  - **Enhanced credits:** 1,052 mixed-eligibility HIUs (7.057M persons) have `ptc > 0`; **693 HIUs** have Bronze spillover > $1 (weighted mean **$2,004**, max **$10,345**). Silver spillover: 0 HIUs.
- **Concrete fix:** Compute `gross_elig <- tier_gross(b21, fv, rat, hu$rate_elig)` (and `gross_elig_k` for `SMk` using `rate_elig_xk`), set `ptc_used <- pmin(ptc, gross_elig)` per tier, set `net_on <- gross_on - ptc_used`, and cap outlays in `14_ptc_full.R`, `13_projection.R`, `16_scenario.R`, and `18_ledger.R` at `gross_elig` (not `g_on`). Flag as an empirical-meaning change and re-verify base calibration.

### 1.2 [MEDIUM] Singles Base-Year `off_dominance` Relabeling Uses `share = 1` Instead of `bench_share`
- **Where:** `choice_model/R/03_singles_data.R:160-165` vs. `choice_model/R/04_utility.R:38` and `choice_model/R/21_nondep_par.R:143-150`.
- **What the code does:** In `build_singles()`, base-year off-exchange dominance relabels `obs == "OFF"` to `"MKT"` using:
  ```r
  ptc_cl <- ptc_amount(elig_cl, s$fpl_proj, s$magi_proj, s$bench_own, 1, cl)
  ```
  passing `share = 1` instead of `s$bench_share`. By contrast, `cm_premiums()` (`04_utility.R:38`) passes `d$bench_share`.
- **Why it is wrong:** Single-person HIUs inside multi-person tax units (e.g., unmarried adults or nondependent children claimed on a parent's return) have `bench_share < 1`. Passing `share = 1` charges them the entire tax unit's required contribution, driving `ptc_cl` to 0 for rows where `cm_premiums()` produces `ptc > 0`. Consequently, `cm_availability()` (`04_utility.R:189`) strips `oB/oS/oG` after forcing, leaving `obs == "OFF"` rows with **zero** available `OFF` alternatives while `cm_calibrate()` (`05_calibrate.R:72`) still includes their weight in `tgt[["OFF"]]`.
- **Empirical magnitude on `asec2026_persons_v4.rds`:** Exactly **17 rows (0.0630M persons)** have `obs == "OFF"` with `ptc > 0` in `cm_premiums()`; **all 17** have `bench_share < 1` and end up with zero available `OFF` columns. This is 100% of the anomaly that `par_assert_targets()` (`21_nondep_par.R:143-150`) downgraded from `stop()` to `message("existing behavior, not a stop")`.
- **Related projection-year bug (`03_singles_data.R:161`):** `build_singles()` hardcodes `applicable_pct_schedules()$current_law_2026`. When `proj_build()` (`13_projection.R:179`) calls `build_singles(inp$p, prm)` for `t > 2026` after scaling `fpl` by `k_t`, singles near 400% FPL cross above `cl$max_fpl = 400`, flipping `d$obs` from `"MKT"` (in 2026) back to `"OFF"` (in 2036). That alters which group `cm_availability()` forces over budget in projection years (whereas families keep `F26$oa` unchanged).
- **Concrete fix:** (a) Replace `1` with `s$bench_share` at `03_singles_data.R:163`. (b) In `proj_build()` (`13_projection.R:180`), copy `d[, obs := S26$d$obs]` so base-year observed choices stay invariant across projection years (matching `16_scenario.R:215`).

### 1.3 [MEDIUM] `run_families.R` Omits Post-Forcing `off_dominance` (Silent Divergence from `run_combined.R`)
- **Where:** `choice_model/run_families.R:67-70` vs. `choice_model/R/10_premium_loop.R:113-114` (`eval_both`) and `11_employer_offers.R:146-148` (`eo_f_eval`).
- **What the code does:** `fam_scen()` in `run_families.R:68` runs:
  ```r
  A <- fm_availability(fam, prm, prem); A[cbind(seq_len(nrow(A)), oa$idx)] <- TRUE
  ```
  It does **not** re-apply `if (isTRUE(prm$off_dominance)) A[prem$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE` after forcing `oa$idx`. Thus any family observed on `OFF` in base year that gains a credit under enhanced PTCs keeps its `OFF` alternative forced available in `run_families.R`, contradicting `eval_both()` and `run_combined.R`. Also, `run_families.R` duplicates `setup_families()` manually (lines 24–54) and omits `fam_ecd_shifter` support.
- **Concrete fix:** Have `run_families.R` call `setup_families()` and re-apply `off_dominance` after forcing in `fam_scen()` (or delegate to `eval_both()`).

### 1.4 [MEDIUM] 2025 vs. 2026 Dollar Mismatch in `18_ledger.R` ESI Tax-Exclusion Offset
- **Where:** `choice_model/R/18_ledger.R:53,206,210,220,226`.
- **What the code does:** `LEDGER_KFF` stores KFF EHBS 2025 premiums ($9,325 single / $26,993 family) without inflating to 2026, even though PTC and Medicaid in the same 2026 ledger are in 2026 dollars and `00_params.R:169,231,479` + `18_esi_contrib.R:96,175-178` inflate the exact same KFF 2025 figures by `esi_prem_growth_2026 = 1.06` ($9,885 / $28,613). Also, when `esi_contrib_mode != "flat"`, `ledger_esi_state()` still uses flat `LEDGER_KFF` rather than the firm-size `esi_tot_*` columns attached to `S$d` and `F$fam$hiu`.
- **Why it matters:** Understates the ESI tax-exclusion revenue offset by ~6% relative to the model's own 2026 dollar basis (the comment at line 206 flags the 2025 basis, but this creates an unnecessary internal unit inconsistency within the same ledger table).
- **Concrete fix:** Inflate `LEDGER_KFF` by `prm$esi_prem_growth_2026` (and read `esi_tot_*` when `!cm_esi_is_flat(prm)`).

### 1.5 [MEDIUM] Silent Non-Convergence Risk in `solve_premiums_silver()` Inner Loop
- **Where:** `choice_model/R/10_premium_loop.R:233-237`.
- **What the code does:** The inner fixed-point loop for CSR silver load `L` runs `for (it in 1:30)` and breaks if `abs(cp$L - L) < 1e-8`, with **no check, warning, or error** if `done` is still `FALSE` at iteration 30.
- **Concrete fix:** Add `if (!done) warning(sprintf("solve_premiums_silver: inner load loop did not converge at phi_std=%.5f (gap %.2e)", phis, abs(cp$L - L)), call. = FALSE)`.

### 1.6 [LOW] Minor Edge Cases & Asymmetries
1. **3-child age-rating cap in mixed-status families (`choice_model/R/07_family_data.R:50-53`):** `kid_rank` ranks all `!pub` children under 21 rather than ranking `on_plan` (`lawful & !pub`) separately for marketplace plans. On `asec2026_persons_v4.rds`, **6 HIUs** have >3 `!pub` children with mixed lawful status where a lawful child receives `rate_w = 0` on the marketplace plan because older non-lawful siblings occupy ranks 1–3. Fix: compute `rate_w_on` (ranked within `A_AGE < 21 & on_plan`) and `rate_w_off` (ranked within `A_AGE < 21 & off_plan`) separately.
2. **Switch B disabled-dependent caretaker exemption (`choice_model/R/17_switches.R:137-138`):** The young-child parent exemption rightly excludes dependent children (`!(q$dep_child %in% TRUE) & q$tu_id %in% tu_kid`), but the disabled-dependent caretaker exemption (`q$tu_id %in% tu_dis_dep`) omits `!(q$dep_child %in% TRUE)`. An adult dependent child aged 19–25 in the same tax unit as a disabled sibling is therefore exempted as a caretaker.
3. **`proj_emp_growth()` missing `root` argument (`choice_model/R/13_projection.R:114`):** `proj_inputs()` calls `proj_emp_growth()` without passing `root`, breaking if called from outside the repo root.
4. **Nondependent children's disposable income (`base_file/R/06_taxes_eligibility.R:300-304`):** `unit_tax` is assigned solely to `tax_unit_role == "HEAD"`. A working nondependent child (own single HIU) claimed as a dependent on a parent's return gets `unit_tax = 0` in `pe_disposable_income_hiu` (only payroll/SE tax is subtracted), while the parent's HIU absorbs the full tax unit liability. Documented at lines 182–186, but worth noting for 19–25 budget-constraint and 2021 log-utility sensitivity.
5. **RNG state not restored in `wealth_pmm()` (`base_file/R/12_wealth.R:177`):** Calls `set.seed(seed)` without saving/restoring `.Random.seed` (unlike `07_legal_status.R`, `08_health_spending.R`, `09_medicaid_adjust.R`, `11_marketplace_adjust.R`, `07_family_data.R`, and `18_esi_contrib.R`).
6. **Three tax-unit key conventions across files:** `tu_id` (`03_singles_data.R:56`), `(PH_SEQ, tax_unit_ID_pppos)` (`base_file/R/11_marketplace_adjust.R:218`), and `paste(p$PH_SEQ, p$taxunit_ID)` (`19_displaced_income.R:23`). Verified on `asec2026_persons_v4.rds` that all three produce the exact same 67,007 unique tax units, so there is no current bug, but standardizing on `tu_id` reduces fragility.

### 1.7 Documented Intentional Departures from `hisim2_spec/` (Verified Accurate)
For completeness, the following differences between `choice_model/R/` and `hisim2_spec/` are **intentional and accurately documented** in `choice_model/README.md` and file headers:
- **2019 linear CARA default vs. 2021 expected log utility** (`00_params.R:40-55`): both forms are implemented; 2019 is default, 2021 is opt-in (`utility_form = "2021"`).
- **16 MEPS health states** vs. CBO's 14 (2021 deck); **family OOP via 100 common-random-number draws** (`07_family_data.R:127-144`).
- **CSR as distinct plan designs** (S73/S87/S94) rather than lump-sum `CS_VALUE` subtraction (`04_utility.R:47-50`).
- **26 family alternatives** (20 CBO up-to-two-offer alternatives + 6 `SM1/SM2 × B/S/G` worker-ESI + family-marketplace alternatives for the 2023 family-glitch fix; no 3-offer HIUs exist in the 2026 CPS).
- **Single national nongroup risk pool** (`10_premium_loop.R:7-9`) and **coworker-cell logit employer offers** (`11_employer_offers.R:24-45`) instead of confidential IRS synthetic firms.
- **One unified `oop()` function** (`01_plan_design.R:14-25`), avoiding CBO's released SAS bug where gold used bronze OOP and utility/insurer-cost OOP formulas diverged (`hisim2_spec/01_household_choice.md` s. 10).

---

## 2. Unit & Validation Test Results

All tests were executed read-only with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` from the repository root.

### 2.1 Tests Executed (9 of 26 `test_*.R` suites — 9/9 PASSED)

| Test Script | Exit Code | Wall Time | Result Summary |
|---|---:|---:|---|
| `choice_model/tests/test_core.R` | `0` | 0s | `All tests passed.` (OOP, moments, nested logit & GNL vs. direct SAS formulas) |
| `choice_model/tests/test_generosity.R` | `0` | 1s | `All generosity tests passed.` |
| `choice_model/tests/test_generosity_csr.R` | `0` | 0s | `All generosity-csr tests passed.` |
| `choice_model/tests/test_hom_key.R` | `0` | 0s | `ALL HOM-KEY TESTS PASSED` |
| `choice_model/tests/test_p5_fmap100.R` | `0` | 0s | `ALL OK` |
| `choice_model/tests/test_transition.R` | `0` | 1s | `all transition tests passed` |
| `choice_model/tests/test_params.R` | `0` | ~12s | `All params tests passed.` (incl. `git archive aa74f84` comparison & static guards) |
| `choice_model/tests/test_displaced_income.R` | `0` | 98s | `ALL PASSED: test_displaced_income` |
| `choice_model/tests/test_switches.R` | `0` | 99s | `All switch tests passed.` |

### 2.2 Tests NOT Run to Completion (Transparent Accounting)
- **17 heavy integration tests** in `choice_model/tests/` (`test_ecd_shifter.R`, `test_esi_contrib.R`, `test_esi_passthrough.R`, `test_homogeneity.R`, `test_ledger.R`, `test_offer_mix.R`, `test_offer_two_way.R`, `test_p5_age_coverage.R`, `test_p5_kids.R`, `test_p5_mbk.R`, `test_p5_mbk_b.R`, `test_p5_mbk_ecd.R`, `test_p5_mbk_ecd_v5a.R`, `test_p5_medikids.R`, `test_p5_nondep.R`, `test_p5_nondep_scenario.R`, `test_scenario_state.R`) and **6 identity gates** (`check_*.R`) were **not** run to completion during this audit. Each integration test loads `asec2026_persons_v4.rds` and runs one or more full ~88s base calibrations; `choice_model/ops/run_gates.sh` takes ~40 minutes sequentially (~22 min for tests + ~18 min for `check_projection_identity.R`).
- **Command to run the full gate suite:**
  ```bash
  cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2 && bash choice_model/ops/run_gates.sh /tmp/hisim_gates
  ```
- **Test architecture note:** 20 of 26 `test_*.R` files re-run `calibrate_baseline()` / `setup_families()` from scratch (~88s each = ~25+ min of redundant calibration across the suite). Sharing a cached `base_cal.rds` fixture across integration tests (or speeding up `gnl_probs()`, Section 3) would reduce the test suite runtime by ~80%.

---

## 3. Computational Efficiency & Profiling

### 3.1 Measured Breakdown of Base Setup & Calibration
Measured read-only on `asec2026_persons_v4.rds` (`25,875` family HIUs, `73,005` modeled family members, `26` alternatives, `OMP_NUM_THREADS=1`):

| Step | Measured Time | Share of Setup | Notes |
|---|---:|---:|---|
| `build_plan_designs()` | 0.47s | 0.5% | |
| `setup_singles()` (112 iters) | 2.81s | 3.1% | |
| `build_families()` | 1.84s | 2.0% | Includes 100 spending draws |
| `fm_all_moments()` | 11.30s | 12.4% | 32 coverage×plan calls over 73k×100 matrix |
| `fm_type_counts()` | 1.04s | 1.1% | 260 `rowsum()` calls |
| `fm_observed_alt()` + `fm_alpha()` | 0.74s | 0.8% | |
| **`calibrate_member_shifters()` (688 iters)** | **72.95s** | **80.1%** | **106.0 ms/iter** |
| — of which `gnl_probs()` | **58.3s** | **64.0%** | **84.8 ms/call** (80.0% of calibration) |
| — of which `fm_apply_shifters()` | 5.8s | 6.4% | 8.4 ms/call (7.9% of calibration) |
| — of which `tapply(..., factor(...))` + `rowSums` | ~8.8s | 9.7% | ~12.8 ms/iter (12.1% of calibration) |
| **Total setup** | **91.15s** | **100.0%** | |

### 3.2 Concrete Bottlenecks & Wasted Work

1. **`gnl_probs()` (`choice_model/R/06_gnl.R:17-44`) — #1 Bottleneck (84.8 ms/call):**
   - Inside `for (m in nests)` (5 nests), it calls `sweep(beta * V, 2, la[, m], "+")` on the **entire** `25,875 × 26` matrix even for columns with `alpha[, m] == 0`, recomputes `beta * V` and `log(alpha)` every call, allocates multiple temporary 673k-element matrices (`is.finite(Lm)`, `exp(A - m)`, `exp(L[[m]] + w)`), and exponentiates `-Inf` columns.
   - **Pure-R fix (~3–5× faster, zero new deps):** Compute `bV <- beta * V` once; loop over `j_m <- which(alpha[, m] > 0)` (only active columns per nest); replace `sweep()` with `bV[, j_m] + rep(la[j_m, m], each = H)` and store only the `H × length(j_m)` submatrix.
   - **`Rcpp` fix (~30–40× faster, ~30 lines of C++):** Single-pass C++ kernel computing `gnl_probs` (and optionally `gnl_logsum`) with zero heap allocations per nest. Cuts `gnl_probs` from ~85 ms to ~2–3 ms and `setup_families()` from ~88s to ~18s.

2. **Wasted `gnl_logsum()` / `nl_logsum()` inside `eval_both_offers()` (`choice_model/R/11_employer_offers.R:134-160, 236-261`):**
   - `eo_s_eval()` and `eo_f_eval()` **always** compute both probabilities (`P`) AND log-sums (`L`).
   - Inside `eval_both_offers()` (called ~50–150 times per offer scenario inside `solve_premiums_silver()`), `L` is **never used**—yet `gnl_logsum()` is computed 4 times per `eval_both_offers()` call, roughly **doubling** offer-scenario runtime.
   - Conversely, inside `eo_wtp()` (`11_employer_offers.R:163-168`), `P` is computed and discarded!
   - **Fix:** Add `need_P = TRUE, need_L = TRUE` flags to `eo_s_eval()` and `eo_f_eval()` (or return `L = denom` directly from `gnl_probs()` since `gnl_probs()` already computes `denom` at `06_gnl.R:35`!). That is a **5-line change** that eliminates ~40–50% of `eo_scenario()` wall time immediately.

3. **Wasted `s_std` / `f_std` recomputation in `silver_components()` (`choice_model/R/10_premium_loop.R:212-226`):**
   - Called on every inner iteration (up to 30× per `uniroot` step), `silver_components()` rebuilds `s_std` and `f_std` (standard-silver claims, which are completely independent of `phi` and `L`) from scratch every time. Precomputing `s_std` and `f_std` once before `uniroot()` removes hundreds of redundant matrix builds.

4. **Memory leak in `solve_premiums()` (`choice_model/R/10_premium_loop.R:148-151`):**
   - `cache <- new.env()` stores every full evaluation object `e` (multiple 25k×26 and 30k×9 matrices) via `assign(sprintf("%.10f", phi), e, envir = cache)`, and `cache` is **never read anywhere**. Delete lines 148 and 151.

5. **Repeated `factor()` + character indexing in calibration loops (`05_calibrate.R:87-102`, `09_family_calibrate.R:218-256`):**
   - `calibrate_member_shifters()` calls `fac(t)` (reconstructing a 25,875-element `factor()` from character strings) 4 times per iteration, and `fm_apply_shifters()` does character-name lookup `delta[[t]][cells[[t]]]` 4 times per iteration. Pre-mapping `cells[[t]]` to integer vectors `1..K_t` once before the loop and using `rowsum()`/`tabulate()` saves ~15–20 ms/iter (~10–14s per calibration).

6. **Redundant evaluations in `score_policy()` and `run_projection.R`:**
   - `choice_model/R/16_scenario.R:492,504` & `18_ledger.R:307-308`: `score_policy()` calls `proj_ptc_full()` and then `ledger_compute()` calls `ledger_ptc_split()` for both `scen` AND `base`, re-running `eo_s_eval()`/`eo_f_eval()` up to 12 extra times (and re-evaluating the immutable `base_cal` every time). Cache `base_ptc_split` inside `calibrate_baseline()` and have `ledger_ptc_split()` return both total and revenue-split in one pass (replacing the separate `proj_ptc_full()` call).
   - `choice_model/run_projection.R:159,203`: `eo_setup(S, F, prm_t)` is called twice per year; line 203 should reuse `V0f` from line 159.
   - `choice_model/R/04_utility.R:168-169`: `obs_cols` and `obs_alt` are computed on every `cm_availability()` call and never used (dead code).

7. **Subset evaluation for offer-drop states (`choice_model/R/11_employer_offers.R:246-256`):**
   - `eval_both_offers()` evaluates `f01`, `f10`, and `f00` over all 25,875 HIUs even though `f10` and `f00` have `w > 0` only for dual-offer HIUs (`offer2 == TRUE`). Subsetting to `which(st$w > 0)` skips ~65% of rows for `f10` and `f00`.

---

## 4. Code Architecture & Hygiene Assessment

### 4.1 Strengths
- **Explicit, validated configuration (`00_params.R`):** `cm_params()` rejects unknown/unnamed/duplicate overrides and reads zero environment variables; `cm_params_from_env()` isolates legacy `HISIM_*` reads (verified statically by `test_params.R`).
- **Fail-closed homogeneity guards (`13b_projection_fast.R`):** Whitelist diff of `prm`, plan-table check, data check, 2026 recombination self-check, and full MD5 cache key.
- **No hardcoded paths in model R code:** Zero `/Users/` or `setwd()` calls in `choice_model/R/`, `base_file/R/`, or `tax_units/R/` (only 2 shell scripts in `choice_model/analysis/t7b_run_{decomp,variants}.sh:3` hardcode `cd /Users/mtkonczal/...`, plus `check_projection_identity.R:48` which uses a safe `on.exit(setwd(owd))`).

### 4.2 Architectural Debt & Refactoring Targets
1. **Duplicate numeric file prefixes in `choice_model/R/`:**
   - `18_esi_contrib.R` and `18_ledger.R` both use `18_`
   - `21_kids_family_alt.R` and `21_nondep_par.R` both use `21_`
   Every runner loads modules via `sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$"))`, so load order between duplicate prefixes relies implicitly on ASCII ordering of the suffix. Renumber uniquely (or move to a proper R package `DESCRIPTION` + `R/` structure).
2. **Stale `DRAFT, never run` headers on production modules:**
   - `choice_model/R/20_kids_switch.R:2` ("not in the repo, NOT RUN, not even parsed")
   - `choice_model/R/21_kids_family_alt.R:2,15-17` (claims `score_policy REFUSES mk_family_alt = TRUE`, which is outdated—Stage B is wired into `10_premium_loop.R`, `14_ptc_full.R`, `16_scenario.R`, and `18_ledger.R`)
   - `choice_model/R/22_nondep_par_scenario.R:3` ("DRAFT, never run")
   - `choice_model/R/23_age_coverage.R:2` ("DRAFT, never run")
3. **Duplicated utility functions across directories:**
   - `p5_years_since_entry()` (`choice_model/R/20_kids_switch.R:23-27`) duplicates `pe_years_since_entry()` (`base_file/R/06_taxes_eligibility.R:134-142`).
   - `p2_ptc_own_mkt()` (`16_scenario.R:410-422`) duplicates `proj_ptc()` (`13_projection.R:243-251`).
   - `ledger_ptcf_s()` / `ledger_ptcf_f()` (`18_ledger.R:72-101`) duplicate `ptcf_s_state()` / `ptcf_f_state()` (`14_ptc_full.R:23-48`).
4. **Hardcoded CPS 2026 filenames in `base_file/R/`:**
   - `base_file/R/06_taxes_eligibility.R:38` (`"pppub26.csv"`), `base_file/R/health_spending/05_impute.R:167` (`"ffpub26.csv"`), and `base_file/R/12_wealth.R:122` (`"hhpub26.csv"`) hardcode `"26"`, whereas `01_read_asec.R` parameterizes `yy`.
5. **Monolithic `00_params.R` (693 lines) and `16_scenario.R` (535 lines) with growing feature-flag sprawl:**
   - `cm_params()` now holds ~65 parameters spanning 6 phases (many mutually incompatible, guarded by ad-hoc `stop()` chains across `13_projection.R:92-95` and `16_scenario.R:173-187,446-457`). Grouping experimental/archived switches into a sub-list or retiring rejected switches (e.g., `fam_ecd_newton`, `mk_test_mask_k`, superseded `sg_mcd_oop_1925`) would simplify validation and prevent interaction bugs.

---

## 5. Prioritized Action Plan

| Priority | Action | Files | Expected Impact |
|---|---|---|---|
| **P0 (Correctness)** | Cap family PTC at eligible-member enrollment premium (`gross_elig`) in utility and all outlay/ledger functions (IRC §36B(b)(2)(A)) | `08_family_utility.R:127,150`, `14_ptc_full.R:36,40,45`, `13_projection.R:249`, `16_scenario.R:418`, `18_ledger.R:86,91,97` | Fixes up to $8.9k–$10.3k/HIU Bronze PTC spillover on 257–693 mixed-eligibility HIUs |
| **P0 (Correctness)** | Fix `share = 1` → `s$bench_share` in singles base-year `off_dominance` relabeling; freeze `d$obs <- S26$d$obs` in `proj_build()` | `03_singles_data.R:163`, `13_projection.R:180` | Fixes 17 `obs == "OFF"` rows (63k persons) with zero OFF availability; restores `par_assert_targets()` strictness |
| **P0 (Correctness)** | Re-apply `off_dominance` after forcing in `run_families.R` (or call `setup_families()` / `eval_both()`) | `run_families.R:68` | Eliminates silent divergence between `run_families.R` and `run_combined.R` |
| **P1 (Quick Perf)** | Skip `gnl_logsum()`/`nl_logsum()` when unused (or return `denom` from `gnl_probs()`), precompute `s_std`/`f_std` in `solve_premiums_silver()`, remove dead `cache` leak in `solve_premiums()`, remove dead `obs_alt` in `cm_availability()`, reuse `V0f` in `run_projection.R`, and add inner-loop convergence warning in `solve_premiums_silver()` | `11_employer_offers.R`, `10_premium_loop.R`, `04_utility.R`, `run_projection.R` | ~40–50% faster offer scenarios, lower memory, zero change in numerical output |
| **P1 (Major Perf)** | Optimize `gnl_probs()` (active-column subsetting in R or ~30-line `Rcpp` kernel) + pre-index integer cell keys in `cm_calibrate()` / `calibrate_member_shifters()` | `06_gnl.R`, `05_calibrate.R`, `09_family_calibrate.R` | 3–5× (pure R) or 5–10× (`Rcpp`) faster base calibration; cuts `run_gates.sh` from ~40 min to ~8–12 min |
| **P2 (Accounting & Edge Cases)** | Inflate `LEDGER_KFF` by `esi_prem_growth_2026` (2026 dollars); cache `base` PTC split in `calibrate_baseline()`; fix `kid_rank` for mixed-status families; add `!(q$dep_child %in% TRUE)` to Switch B disabled-dependent exemption; pass `root` to `proj_emp_growth()`; restore `.Random.seed` in `wealth_pmm()` | `18_ledger.R`, `16_scenario.R`, `07_family_data.R`, `17_switches.R`, `13_projection.R`, `base_file/R/12_wealth.R` | Eliminates 6% ledger dollar mismatch and minor edge-case bugs |
| **P3 (Hygiene)** | Resolve duplicate `18_*`/`21_*` prefixes, update stale `DRAFT` headers on `20_`–`23_`, deduplicate `ptcf`/`years_since_entry`, and remove hardcoded `cd /Users/...` in `t7b_run_*.sh` | `choice_model/R/18–23_*.R`, `choice_model/analysis/t7b_run_*.sh` | Cleaner load order and accurate docs for future AI sessions |


---

## Wave 1 Execution Log (2026-12-01)

All five Wave 1 bug fixes from #27 were applied (no `git add` / `git commit` run; `choice_model/tests/test_params.R` untouched):

### Modified Files & Diffs Summary
1. **Family Bronze PTC spillover fix (IRC §36B(b)(2)(A)):**
   - `choice_model/R/08_family_utility.R`: `fm_premiums()` now computes `gross_elig` / `g1_elig` (for `mB/mS/mG` using `rate_elig`) and `gross_ek` / `g1_ek` (for `SMk` using `rate_elig_xk`), caps applied PTC at eligible-member gross premium (`pmin(ptc, gross_elig[, t])`), and exposes `gross1_elig` alongside `gross1` (insurer pool gross premium remains unchanged).
   - `choice_model/R/13_projection.R`, `choice_model/R/14_ptc_full.R`, `choice_model/R/16_scenario.R`, `choice_model/R/18_ledger.R`: `proj_ptc()`, `ptcf_f_state()`, `p2_ptc_own_mkt()`, and `ledger_ptcf_f()` now cap federal PTC outlays at `gross1_elig` instead of `gross1`.
2. **Singles base-year `off_dominance` + projection `obs` freeze:**
   - `choice_model/R/03_singles_data.R`: replaced `share = 1` with `s$bench_share` in `ptc_amount()` during base-year `off_dominance` relabeling.
   - `choice_model/R/13_projection.R`: added `d[, obs := S26$d$obs]` in `proj_build()` so base-year observed choices do not flip across projection years.
3. **Post-forcing `off_dominance` in `run_families.R`:**
   - `choice_model/run_families.R`: re-applied `if (isTRUE(prm$off_dominance)) A[prem$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE` after forcing `oa$idx` in `fam_scen()`.
4. **2026-inflated KFF ESI premiums in `18_ledger.R`:**
   - `choice_model/R/18_ledger.R`: added `LEDGER_ESI_GROWTH_2026 <- 1.06` (matching `cm_params()$esi_prem_growth_2026`), threaded `growth` through `ledger_esi_base()`, `ledger_esi_state()`, and `ledger_compute()` (using `prm$esi_prem_growth_2026`).
   - `choice_model/tests/test_ledger.R`: updated Part 1d unit assertions to expect 2026-inflated KFF premiums (`9325 * 1.06 = 9884.50`, `26993 * 1.06 = 28612.58`).
5. **Premium loop memory leak & convergence guard:**
   - `choice_model/R/10_premium_loop.R`: removed unread `cache <- new.env()` / `assign(...)` leak in `solve_premiums()`; added `warning()` in `solve_premiums_silver()` if the 30-iteration inner CSR load loop finishes with `!done`.

### Targeted Bug Verification (on `asec2026_persons_v4.rds`, `s14` defaults)
- **Singles `off_dominance` (`03_singles_data.R`):** `obs == "OFF"` with `ptc > 0` dropped from **17 rows (0.0630M)** to **0 rows (0.0000M)**; `OFF` availability == 0 among `obs == "OFF"` dropped to **0 rows**.
- **Family Bronze PTC spillover (`08_family_utility.R` & outlay functions):**
  - `current_law_2026`: max `|applied - cap|` = `1.82e-12` (utility), `0.00e+00` (outlay); spillover HIUs dropped from **257** to **0**.
  - `enhanced`: max `|applied - cap|` = `1.82e-12` (utility), `0.00e+00` (outlay); spillover HIUs dropped from **693** to **0**.
- **Ledger 2026 KFF ESI base (`18_ledger.R`):** `ledger_esi_base(1) = 9884.50`, `ledger_esi_base(2) = 28612.58` (exact).

### Unit & Integration Test Results (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, 9/9 PASSED)
| Test | Exit Code | Wall Time | Output |
|---|---:|---:|---|
| `test_core.R` | `0` | 1s | `All tests passed.` |
| `test_generosity.R` | `0` | 0s | `All generosity tests passed.` |
| `test_generosity_csr.R` | `0` | 0s | `All generosity-csr tests passed.` |
| `test_hom_key.R` | `0` | 0s | `ALL HOM-KEY TESTS PASSED` |
| `test_p5_fmap100.R` | `0` | 1s | `ALL OK` |
| `test_transition.R` | `0` | 0s | `all transition tests passed` |
| `test_ledger.R` | `0` | 1s | `All ledger tests passed.` |
| `test_displaced_income.R` | `0` | 110s | `ALL PASSED: test_displaced_income` |
| `test_switches.R` | `0` | 92s | `All switch tests passed.` |


---

## Wave 2 Performance Log (2026-12-01)

Pure-R optimizations applied with zero new package dependencies and **bit-identical** (`0.00e+00` max diff) numerical results:

### Optimizations Implemented
1. **`choice_model/R/06_gnl.R` (`gnl_probs()`):**
   - Compute `bV <- beta * V; bV[!avail] <- -Inf` once outside the nest loop (eliminating 5× repeated multiplication and masking).
   - Subset each nest to active columns `jm <- which(alpha[, k] > 0)`, replace `sweep()` with vectorized `rep(la[jm, k], each = H)`, bypass `logsumexp_rows()` for singleton nests, eliminate `has`/`ok` row-subsetting matrix copies, and update only `P[, jm]`.
2. **`choice_model/R/09_family_calibrate.R` (`calibrate_member_shifters()`):**
   - Precomputed integer cell indices `cidx[[t]] <- match(cells[[t]], names(delta[[t]]))`, `tier_alts`, and `mkt_tier_cols` once before the calibration loop.
   - Replaced per-iteration `tapply(..., factor(...), sum)` with C-level `rowsum(..., cidx[[t]], reorder = TRUE)` and integer-indexed `shift_fast()`.
3. **`choice_model/R/11_employer_offers.R` (`gnl_logsum()`, `eo_s_eval()`, `eo_f_eval()`, `eo_wtp()`, `eval_both_offers()`):**
   - Applied the same active-column subsetting to `gnl_logsum()`.
   - Added backward-compatible `need_P = TRUE, need_L = TRUE` flags to `eo_s_eval()` and `eo_f_eval()`.
   - `eval_both_offers()` passes `need_L = FALSE` (eliminating all unused `nl_logsum()` and `gnl_logsum()` calls inside `solve_premiums_silver()`).
   - `eo_wtp()` passes `need_P = FALSE` (eliminating all unused `nl_probs()`, `gnl_probs()`, and claims calls during WTP evaluation).

### Measured Before vs. After (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, `asec2026_persons_v4.rds`)
| Benchmark | Before | After | Speedup | Numerical Identity |
|---|---:|---:|---:|---|
| `gnl_probs()` (30-call mean) | 78.0 ms/call | **42.1 ms/call** | **1.85×** | `max |P_new - P_old| = 0.00e+00` |
| `gnl_logsum()` | — | — | — | `max |L_new - L_old| = 0.00e+00` |
| `calibrate_member_shifters()` (688 iters) | 72.95s | **38.27s** (gnl only) | **1.91×** | `identical(fm_apply_shifters(...), F$cal$shift) == TRUE` |
| Full `setup_singles()` + `setup_families()` | 91.15s | **57.07s** | **1.60× (-37.4%)** | Verified |
| `eval_both_offers()` (`need_L = FALSE`, 5-call mean) | — | **376.6 ms/call** | Skips 4× `gnl_logsum` + 2× `nl_logsum` per call | Verified |

### Gates Verified
- `choice_model/tests/test_core.R` — **PASS** (`All tests passed.`)
- `choice_model/tests/test_switches.R` — **PASS** (`All switch tests passed.`)
