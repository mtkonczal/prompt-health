# PROMPT 0.5 Stage 2A: Official Historical Scorecard

**Official Stage 2A record, December 30, 2026.** Frozen reference model: v0.4.4 (`15ba1d8f1cb3af2820b9e362a46ef29a3122ef1a`). Pre-registered protocol freeze: commit `72d9a78` ([v05_stage1_test_records.md](../plans/v05_stage1_test_records.md), [v05_stage1_feasibility.md](../plans/v05_stage1_feasibility.md)).

For a visual version, see the [scorecard page](historical_scorecard.html).

This command regenerates the historical results in sections 1 to 4 locally, after data preparation. The model comparisons use the saved tables linked below them.

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_official_scorecard.R results/v05
```

Runtime: `279.7` seconds (4.7 minutes) on a 16 GB machine with single-threaded execution. All 14 official scorecard rows live in [scorecard.csv](../../results/v05/scorecard.csv).

---

## Three questions

The [scorecard page](historical_scorecard.html) asks whether PROMPT matches CBO, the real world and other models. Sections 1 to 4 below are the registered record for the second question. The model comparisons here were added on December 31, 2026, after those tests, from estimates already seen. They have no pass or fail, because another model's estimate isn't an outcome. PROMPT 0.5.0 is the v0.4.4 engine unchanged.

| ID | Permanent enhanced credits | PROMPT, full employer response | PROMPT, alternative | Other model |
|---|---|---:|---:|---:|
| C1 | Insured, 2026-35 average | `+3.42M` | `+3.84M` gradual | CBO 2025: `+3.48M` |
| C2 | Insured, 2026 | `+3.07M` | `+3.56M` gradual | CBO 2025: `+2.0M` |
| C3 | Net federal cost, FY2027-35 | `$468.1B` | `$441.9B` gradual; `$353.8B` to `$373.6B` on reconstructed CBO premiums | CBO 2025: `$326.4B` |
| C4 | Benchmark premium, 2026-35 average | `-4.65%` | `-5.19%` gradual | CBO 2025: `-7.6%` |
| C5 | Employer coverage, yearly average | `-3.54M` | `-1.48M` gradual | CBO 2024, 2025-34: `-3.5M` |
| C6 | Marketplace, yearly average | `+6.88M` | `+5.57M` gradual | CBO 2024, 2025-34: `+6.9M` |
| C7 | Credit per new enrollee (rough; uses a v0.3.15 split) | `$7,973`, 2027-36 | NA | CBO 2024, 2025-34: `$5,370` |
| O1 | Insured, 2026 | `+3.07M` | `+3.59M` fixed offers | Urban 2025: `+4.77M` |
| O2 | Individual coverage, 2026 | `+6.52M` | `+4.33M` fixed offers | Urban 2025: `+7.70M` |
| O3 | Employer coverage, 2026 | `-3.73M` | `-0.85M` fixed offers | Urban 2025: `-3.22M` |
| O4 | Premiums, 2026 (benchmark in PROMPT, average in Urban) | `-3.31%` | `-4.20%` fixed offers | Urban 2025: about `-5.7%` |

Sources: [stage3_cross_model_comparison.csv](../../results/v05/stage3_cross_model_comparison.csv), [stage3_projections_9yr.csv](../../results/v05/stage3_projections_9yr.csv), and `results/v044/` for C2 and C7. CBO counts all ages. RAND's March 2022 study (`+2.95M`) followed only the individual market under earlier law, so it has no row.

---

## 1. Reproducibility and input-hash verification

1. **Archived v0.4.4 backcast reproduction:** Re-running `choice_model/comparisons/backcasts.R` on the pinned 2025 files (`asec2025_persons_v6.rds` SHA-256 `a6df60a5...`, `asec2025_hiu_wealth.rds` SHA-256 `48724019...`) reproduced every single cell of `results/v044/backcasts.csv` (49 rows, 6 numeric columns) with **max absolute difference `0`**.
2. **Isolated clean 2025 rebuild:** Rebuilding the 2025 population and wealth files from raw public inputs (`asecpub25csv.zip`, PolicyEngine-US 2.153.8 via `run_pe_2025.py`, MEPS/NHEA spending, CMS 2025 OEP relabeling, SCF wealth hot deck) in an isolated scratch directory (`594.2` seconds) matched the pinned 0.4.4 pair with **`0.000e+00` max numeric difference** across all 142,125 persons, every column, and all HIU wealth records, excluding only the two run timestamps (`pe_run_stamp` and `attr(p, "hs_meta")$models_created`) ([clean_2025_rebuild_check.csv](../../results/v05/clean_2025_rebuild_check.csv)).
3. **Frozen prospective 2027 forecasts (`T7`, D81):** All three frozen December 10-12, 2026 forecast files in `results/forecasts_2027/` matched their published SHA-256 hashes bit-for-bit ([v05_input_hashes.csv](../../results/v05/v05_input_hashes.csv)). Grading awaits 2027 CMS and KFF outcome releases.

---

## 2. Executive summary of official scorecard

| ID | Metric / Episode | PROMPT v0.4.4 | External Benchmark | Signed Diff (PROMPT - Bench) | Historical Grade | 0.5 Comparability & Assessment |
|---|---|---:|---:|---:|---|---|
| **T1A** | 2025-26 expiration: June `MKT+OFF` | `-21.47%` | `-18.0%` (range `-18.7%` to `-12.7%`) | `-3.47 pp` | Weak pass (`[-22%, -10%]`) | Partially comparable / diagnostic (`2.8` to `8.8 pp` beyond range) |
| **T1A** | 2025-26 expiration: Feb paid `MKT` | `-23.08%` | `-11.97%` | `-11.11 pp` | Diagnostic | **Material diagnostic discrepancy** (exceeds `10 pp` trigger) |
| **T1A** | 2025-26 expiration: `<=400%` FPL `MKT` | `-21.76%` | `-3.62%` OEP (`-10.7%` to `-11.5%` rough paid alloc.) | `-18.15 pp` | Diagnostic | **Material diagnostic discrepancy** (exceeds `-17%` post-result flag) |
| **T1A** | 2025-26 expiration: `>400%` FPL `MKT` | `-30.91%` | `-34.67%` known (`-15.73%` incl. `FPL_OTHR`) | `+3.77 pp` | Fail (`[-55%, -35%]`) | Partially comparable / diagnostic (bracketed by known vs total OEP) |
| **T1B** | Observed 2026 prices (`T1B-3`): `MKT+OFF` / `MKT` / `<=400%` / `>400%` | `-21.09%` / `-21.31%` / `-18.55%` / `-37.67%` | `-18.0%` / `-11.97%` / `-3.62%` / `-34.67%` | `-3.09 pp` (`MKT+OFF`) | New in 0.5 | Ungraded conditional price diagnostic |
| **T2** | 3-run bridge (`2025 rev` -> `2026 fixed` -> `2026 full`) | `+3.42M` -> `+3.59M` -> `+3.07M` insured | None (structural bridge) | NA | Bridge diagnostic | Ungraded structural bridge (`77.2%` of v0.4.4 ESI drop from firm offers) |
| **T3** | ARPA 2021-22 introduction | Simulation omitted | `+13.4%` (2021), `+14.8%` (2022) paid | NA | None | **Infeasible** simulation; 2019-2023 CMS paid evidence tables delivered |
| **T4** | Silver loading (broad -> 2026): `250-300%` FPL | `+23.75%` (`+23.66%` to `+24.27%` all 4 denoms) | `+7.9%` (SE `3.5`; all-county `+28.3%`) | `+15.85 pp` | Fail (joint test) | Partially comparable / diagnostic (**material miss** across every denominator; triggers `<=400%` review) |
| **T4** | Silver loading (broad -> 2026): `300-400%` FPL | `+26.78%` (`+26.78%` to `+28.16%` all 4 denoms) | `+16.5%` (SE `8.4`, 95% CI `[-0.3%, 33.3%]`) | `+10.28 pp` | Pass inside joint fail | **Inconclusive** (33.6 pp wide CI) |
| **T5** | Medicaid loss destinations (`UN` / `ESI` / `MKT`) | `68.9%` / `5.0%` / `24.2%` (any ESI offer: `46.2%` / `38.2%` / `12.6%`) | KFF `43.4%` / `30.2%` / `15.1%` | `+25.51 pp` (`UN`) | Ungraded pending CI | **Not comparable** (expansion repeal vs procedural/income unwinding) |
| **T6A** | Tebaldi (2025) Table 3 row 4 (+1% all-Silver) | `-1.36%` to `-0.49%` (Y/O ratio `2.27`) | `-2.48%` to `-1.49%` (Y/O ratio `1.47`) | `+0.76` to `+1.30 pp` (`z = 12.8-38.7`) | Honest miss | Partially comparable / diagnostic (structural magnitude shortfall) |
| **T6B** | Worker ESI take-up elasticity (+10% contrib) | `-0.1059` | `[-0.10, -0.03]` (Cutler 2002 et al.) | `-0.0059` past `-0.10` | Pass in v0.3 (`-0.0865`) | Partially comparable / diagnostic (drifted `0.0059` past `-0.10` in v0.4.4) |
| **T6C** | Child Medicaid/CHIP crowd-out (+100 pp FPL) | `0.5350` | `[0.25, 0.55]` (Dubay-Kenney; Gruber-Simon) | Inside band (near upper edge) | Pass (`0.528` in v0.3) | Partially comparable / diagnostic (uniform +100 pp shock vs SCHIP) |
| **T7** | Prospective 2027 forecasts (D81, 3 files) | 3/3 hashes exact | Awaits 2027 outcomes | `0` | Frozen Dec 10-12, 2026 | Prospective blind (verified untouched) |

---

## 3. What Stage 2A establishes

### 3.1 `T1A` and `T1B`: Prices explain the `>400%` shortfall, not the `<=400%` overshoot

In `T1A`, PROMPT's solved equilibrium benchmark rose only **`+6.00%`** (`phi_B = 1.0485`, `phi_S = 1.0600`, `phi_G = 1.0485`), far below the actual 2025-to-2026 real benchmark increase (`+22.16%`, `T1B-1` frozen national factor `1.221633` from 30 CMS PUF + 21 KFF states deflated by BLS CPI-U `1.03362831`). Substituting observed 2026 price proxies sequentially on the frozen `T1A` calibration ([t1b_observed_prices.csv](../../results/v05/t1b_observed_prices.csv)) separates two very different mechanisms:

| Step (all 51 states) | `MKT+OFF` | `MKT` | `<=400%` FPL | `>400%` FPL | `100-250%` | `250-300%` | `300-400%` | Bronze share (pp) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **`T1A` solved equilibrium (`+6.0%` bench)** | `-21.47%` | `-23.08%` | `-21.76%` | `-30.91%` | `-20.93%` | `-29.91%` | `-23.01%` | `+8.33` |
| **`T1B-1` national real benchmark (`+22.2%`)** | `-23.62%` | `-23.50%` | `-20.37%` | `-42.09%` | `-19.97%` | `-26.30%` | `-19.52%` | `+10.76` |
| **`T1B-2` state real benchmarks (30 CMS + 21 KFF)** | `-23.37%` | `-23.31%` | `-20.50%` | `-39.99%` | `-19.89%` | `-27.32%` | `-20.34%` | `+10.21` |
| **`T1B-3` observed 2026 state tier ratios** | `-21.09%` | `-21.31%` | `-18.55%` | `-37.67%` | `-18.88%` | `-23.79%` | `-13.02%` | `+9.61` |
| **`T1B-4` CPI-deflated PY2026 plan designs (conditioned)** | `-22.90%` | `-23.11%` | `-20.43%` | `-39.03%` | `-20.71%` | `-25.92%` | `-15.32%` | `+11.12` |
| *Sensitivity: 51-state KFF-only (`T1B-3`)* | `-21.15%` | `-21.36%` | `-18.60%` | `-37.76%` | `-18.82%` | `-23.71%` | `-14.03%` | `+9.34` |
| *Sensitivity: CPI-U H1 `1.0273` (`T1B-3`)* | `-21.18%` | `-21.31%` | `-18.47%` | `-38.15%` | `-18.84%` | `-23.63%` | `-12.60%` | `+9.69` |
| *Subset: 30 matched CMS states (`T1A` -> `T1B-3`, zero weights)* | `-18.57%` -> `-18.72%` | `-19.96%` -> `-18.55%` | `-19.20%` -> `-16.35%` | `-25.78%` -> `-35.50%` | `-17.72%` -> `-15.98%` | `-30.29%` -> `-24.40%` | `-24.94%` -> `-12.32%` | `+8.06` -> `+11.02` |
| *External benchmarks* | `-18.7%` to `-12.7%` | `-11.97%` | `-3.62%` OEP (`-10.7%` to `-11.5%` alloc.) | `-34.67%` known (`-15.73%` incl. `OTHR`) | `-3.09%` OEP | `-7.48%` OEP | `+7.42%` OEP | Confounded |

Two clean lessons emerge:
1. **Above `400%` FPL was largely a baseline-price difference, not an under-responsive demand curve.** Under `T1A`'s solved `+6.0%` benchmark, `>400%` fell `-30.91%`. Applying actual 2026 real premiums (`T1B-1` to `T1B-3`) deepens the `>400%` drop to **`-37.67%`** (`-39.03%` with PY2026 designs, `-35.50%` on the zero-weight 30-state CMS subset), sitting just past Families USA's known-income `-34.67%` and inside the archived `[-55%, -35%]` band.
2. **Below `400%` FPL is a persistent demand/inertia overshoot concentrated in `150-300%` FPL.** Higher real 2026 benchmarks and lower Bronze/Gold tier ratios cushion subsidized enrollees (`<=400%` improves by `+3.21 pp` from `-21.76%` in `T1A` to `-18.55%` in `T1B-3`, with `300-400%` improving `+9.99 pp` to `-13.02%`), but higher PY2026 deductibles reverse half of that (`-20.43%` in `T1B-4`). Even in `T1B-3`, `<=400%` (`-18.55%`) and overall paid `MKT` (`-21.31%` vs `-11.97%` February paid) remain roughly `7` to `9 pp` steeper than observed paid losses, driven heavily by `150-250%` (`-30.66%` in `T1A`, [t1a_expiration_audit.csv](../../results/v05/t1a_expiration_audit.csv)) and `250-300%` (`-29.91%`). Both pre-registered `<=400%` diagnostic triggers fire.

### 3.2 `T4`: Silver-loading overshoot at `250-300%` FPL is real, not a denominator artifact

Direct inspection of Drake et al. (NBER w35955, pp. 8-10) confirms that CMS OEP County-Level PUFs do **not** cross-tabulate APTC receipt by income: the study uses all county OEP plan selections in the `250-300%` and `300-400%` FPL columns (`177` contiguous border counties across `12` HC.gov states, 2015-2021). Auditing all four denominators ([t4_silver_loading_audit.csv](../../results/v05/t4_silver_loading_audit.csv)) shows that the denominator choice barely changes PROMPT's prediction:

- **`250-300%` FPL (broad -> 2026):** `credit_eligible` **`+23.66%`**, dynamic `credit_receiving_hh` **`+23.75%`**, `credit_receiving_strict` **`+23.75%`**, `fixed_start_mask` **`+23.75%`**, `all_marketplace` **`+24.27%`** vs border-county **`+7.9%` (SE `3.5`)** (all-county `+28.3%`, SE `10.5`). Every single definition overshoots the border-county estimate by `+15.8` to `+16.4 pp` (`material miss` under Stage 1 policy tolerances; fires the pre-registered `<=400%` diagnostic trigger).
- **`300-400%` FPL (broad -> 2026):** `+26.78%` to `+28.16%` across all four definitions vs border-county `+16.5%` (SE `8.4`, 95% CI `[-0.3%, 33.3%]`) -> **`inconclusive`**.
- **Metal shares (all MKT, broad -> 2026):** Bronze `+5.65 pp` (study `+5.0`, SE `3.5`), Silver `-10.79 pp` (study `-7.2`, SE `1.8`), Gold `+5.14 pp` (study `+4.2`, SE `3.4`). All three signs match; Silver falls `3.6 pp` more than the border-county point estimate.
- **Preserved history:** The original Dec 10, 2026 flawed run (adding silver loading onto already-loaded 2026 prices) yielded `+52.35%` combined `250-400%` (`+47.5%` in v0.3.15); the Dec 25, 2026 correction stripping broad loading first is preserved above.

### 3.3 `T2`: Three-run bridge from expiration to the citable 2026 score

All three bridge runs aligned to **`enhanced minus current-law`** pass exact zero-sum accounting under both `esi_priority` and `any_source` ([t2_three_run_bridge.csv](../../results/v05/t2_three_run_bridge.csv), [t2_three_run_ptc_by_fpl.csv](../../results/v05/t2_three_run_ptc_by_fpl.csv)):

| Run | Population & Offers | `UN` (M) | `MKT` (M) | `OFF` (M) | `ESI` (M) | `MCD` `esi_pri` / `any_src` (M) | `DUAL` (M) | Gross PTC change ($B) |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| **Run 1 (`2025_rev_fixed`)** | 2025 raw CPS, fixed offers | `-3.42` | `+3.90` | `-0.01` | `-0.58` | `+0.12` / `+0.11` | `-0.004` | `+$28.3B` (2025$) / `+$29.3B` (2026$) |
| **Run 2 (`2026_ext_fixed`)** | 2026 CBO-weighted v6, fixed offers | `-3.59` | `+4.71` | `-0.37` | `-0.85` | `+0.11` / `+0.03` | `-0.083` | `+$37.7B` (2026$) |
| **Run 3 (`2026_ext_full`)** | 2026 CBO-weighted v6, full offers (`citable`) | `-3.07` | `+6.71` | `-0.19` | `-3.73` | `+0.28` / `+0.11` | `-0.173` | `+$48.9B` (2026$; net `+$42.11B`) |

Key structural takeaways:
- Comparing Run 2 (`-0.849M` ESI) and Run 3 (`-3.726M` ESI) gives the exact v0.4.4 decomposition: **employer offer changes account for `77.2%` of total ESI enrollee losses** under permanent enhanced credits (`-2.877M` of `-3.726M`), shift `+$2.01M` more enrollees into Marketplace, add `+$11.19B` in gross PTC, and **reduce** the net insured gain by `-0.52M` (`+3.59M` fixed offers vs `+3.07M` full offers) because some workers who lose an employer offer become uninsured.
- Historical evidence in `T1A`/`T1B` speaks directly to **Run 1 only**. No empirical test in 0.5 validates the employer-offer block (`Run 3 - Run 2`).

### 3.4 `T3`, `T5`, and `T6A-C`

- **`T3` (ARPA 2021-22):** Simulation is infeasible in 0.5 (missing 2021 ASEC, 2020-21 OEP/Exchange PUFs, PE 2021 builder, pandemic FFCRA/UI confounders). Verified CMS paid enrollment tables ([t3_arpa_evidence_national.csv](../../results/v05/t3_arpa_evidence_national.csv), [t3_arpa_evidence_state_platform.csv](../../results/v05/t3_arpa_evidence_state_platform.csv)) show annual average paid enrollment rising from `9.81M` (2019) and `10.35M` (2020, `+5.5%`) to `11.73M` (2021, `+13.4%`), `13.48M` (2022, `+14.8%`), and `16.15M` (2023, `+19.9%`), with average net monthly premiums falling from `$151.07` (2020) to `$126.62` (2021) and `$126.17` (2022).
- **`T5` (Medicaid loss destinations):** Not comparable to KFF's 2024 unwinding survey (`68.9%` UN vs KFF `43.4%`) because expansion repeal strips coverage from `9.83M` adults where `62.5%` are `<100%` FPL and `87.0%` have no ESI offer ([t5_medicaid_destinations.csv](../../results/v05/t5_medicaid_destinations.csv)). Among the `1.28M` losers with **any ESI offer access** (`519` unweighted), uninsurance drops to **`46.2%`** and ESI take-up jumps to **`38.2%`** (`39.4%` own offer, `28.4%` family-only offer), directly illustrating why Medicaid policy scores depend heavily on assumed employer-offer access.
- **`T6A` (Tebaldi row 4):** PROMPT's all-Silver `+1%` net-premium response (`-1.36%` to `-0.49%` across 7 age bins; young/old ratio `2.27` vs Tebaldi `1.47`) remains an honest magnitude miss (`z = 12.8` to `38.7`, [t6_literature_audit.csv](../../results/v05/t6_literature_audit.csv)).
- **`T6B` (Worker ESI take-up):** v0.4.4 produces **`-0.1059`** (`0.0059` past the `-0.10` edge of Cutler 2002 et al.'s `[-0.10, -0.03]` band), drifting slightly more elastic than v0.3 (`-0.0865`). Flagged as a diagnostic check for Stage 3/4.
- **`T6C` (Child Medicaid/CHIP crowd-out):** v0.4.4 produces **`0.5350`** (inside `[0.25, 0.55]` near the upper edge; `+6.437M` Medicaid/CHIP, `-3.444M` private [`-2.513M` ESI, `-0.856M` MKT, `-0.074M` OFF], `+2.438M` dual ESI+MCD, `-0.555M` uninsured, [t6c_child_destinations.csv](../../results/v05/t6c_child_destinations.csv)).

---

## 4. Implications carried into Stage 3

Two independent historical checks (`T1A`/`T1B` below `400%` FPL and `T4` `250-300%` FPL) trigger explicit Stage 3 examination of below-400% demand responsiveness, while `T1B` shows that PROMPT's `>400%` FPL cliff response aligns closely with observed 2026 OEP losses once actual 2026 real premiums are fed in. Meanwhile, `T2` confirms that `77.2%` of PROMPT's ESI decline comes from an untested employer-offer response. Stage 3 evaluates all pre-registered sensitivities (`0.75x`/`0.50x` stylized demand attenuation, `beta_fpl_hi = 600%`, `beta_fpl_eta` `[0.762, 0.991]`, `base_align_mkt_u65 = 16.6`, and CBO baseline premium paths + gradual employers) against the frozen Section 7.1 trigger bounds.
