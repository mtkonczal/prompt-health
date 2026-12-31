# PROMPT 0.5 Stage 3: Permanent Enhanced Premium Tax Credits Case Study

**Official Stage 3 standalone case study, December 30, 2026.** Frozen reference model: **PROMPT v0.4.4** (`15ba1d8f1cb3af2820b9e362a46ef29a3122ef1a`). Pre-registered protocol freeze: commit `72d9a78`. Companion documents: [Historical Scorecard](historical_scorecard.md), [Comparative Methods Brief](comparative_methods_brief.md), [Plain-English Guide](comparative_methods_reader_guide.md), and [0.6 Decision Memo](v06_decision_memo.md).

> **Citation status and independence disclosure:** PROMPT v0.4.4's permanent enhanced premium tax credit scores are currently **`citable`** (subject to Stage 4 owner citation-status review under the pre-registered Stage 1 triggers). PROMPT is an independent open-source model; its behavioral settings are never fit to CBO, Urban, or RAND scores. Its multi-year baseline uses CBO's February 2026 coverage and demographic trends and CBO's premium growth model (`docs/methods.md`). Its 1-year central score (`full` employer response) is a **long-run steady-state equilibrium on the 2026 population**, not a first-year implementation forecast. **No empirical test in PROMPT 0.5 validates the employer-offer response.**

---

## 1. Headline estimates: PROMPT v0.4.4 central score and timing variants

If Congress permanently extends the enhanced Marketplace premium tax credits instead of letting them expire in 2026, PROMPT v0.4.4 estimates the following impacts for the U.S. noninstitutionalized population under age 65 (all signs aligned to **extension minus expiration**):

- **Central 1-year steady state (2026 population, 2026 dollars, `full` employer response, `citable`):** **`+3.07M`** more people insured (`+6.71M` Marketplace, `-0.19M` off-exchange, `-3.73M` employer coverage, `+0.28M` Medicaid under `esi_priority` / `+0.11M` under `any_source`), benchmark premiums **`-3.31%`**, and net federal deficit increase **`$42.11B`** (`+$48.91B` gross PTC, `+$0.78B` Medicaid, `+$0.52B` BHP/1332, minus `$8.10B` employer wage-tax recovery).
- **Year-1 gradual employer implementation (2026, `gradual` path yr 1, ~7% of full firm adjustment):** **`+3.56M`** more insured (`+0.48M` higher than full) and **`$38.09B`** net federal cost (`-$4.02B` lower than full). *(Distinct from the standalone `expected_answers.csv` year-5 gradual fixture: `+3.44M`, `$39.0B`.)*
- **Fixed-offer structural diagnostic (2026, zero employer offer changes, `T2` Run 2 / `S0_fixed_offers`):** **`+3.59M`** more insured (`+0.52M` higher than full), `-0.85M` voluntary ESI decline, benchmark **`-4.20%`**, and **`$37.80B`** net federal cost (`-$4.30B` lower than full).
- **Nine-year federal budget window (FY2027-35 nominal dollars; CY2026-35 coverage average):**
  - **`full` employer response (`citable`):** **`$468.11B`** net deficit (`+3.42M/yr` average insured; CY2027 `+3.31M`, CY2035 `+3.62M`; avg benchmark `-4.65%`).
  - **`gradual` employer response (`citable` implementation alternative):** **`$441.89B`** net deficit (`-$26.23B` vs full; `+3.84M/yr` average insured; CY2027 `+3.73M`, CY2035 `+4.04M`; avg benchmark `-5.19%`).
  - **Comparison anchor (CBO Pub. 61734, Sep 18, 2025, all ages):** **`$326.39B`** net deficit over FY2027-35 (`$349.81B` over FY2026-35 including `$23.42B` in FY2026), **`+3.48M/yr`** average insured over CY2026-35 (CY2026 `+2.0M`, CY2027 `+3.5M`, CY2035 `+3.8M`), average benchmark `-7.6%`.

### From the historical test to the citable score (`T2` three-run bridge)

Historical evidence in Stage 2A (`T1A` and `T1B`) speaks directly to **Run 1 only** (2025 raw CPS base, fixed offers). Moving from Run 1 to Run 2 reflects the 2026 base population, 2026 prices, and CBO-weighted baseline calibration together. Moving from Run 2 to Run 3 isolates PROMPT's employer-offer block (`77.2%` of total ESI losses, `-2.88M` of `-3.73M`), which has **no empirical validation test in 0.5**. Both `esi_priority` and `any_source` coverage conventions reconcile with zero residual (`sum(sources) - DUAL_ESI_MCD = 0`):

| Bridge run (extension minus expiration) | Insured (M) | MKT (M) | OFF (M) | ESI (M) | MCD esi_pri / any_src (M) | DUAL (M) | Gross PTC / Net Fed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Run 1: 2025 base reversed (fixed offers) | +3.42 | +3.90 | -0.01 | -0.58 | +0.12 / +0.11 | -0.004 | +$28.30B (2025$) / +$29.26B (2026$) |
| Run 2: 2026 base, fixed offers (S0_fixed_offers) | +3.59 | +4.71 | -0.37 | -0.85 | +0.11 / +0.03 | -0.083 | +$37.72B (net +$37.80B) |
| Run 3: 2026 base, full offers (citable central) | +3.07 | +6.71 | -0.19 | -3.73 | +0.28 / +0.11 | -0.173 | +$48.91B (net +$42.11B) |

---

## 2. Matching experiments and comparing like outcomes across models

Directly comparing published numbers without aligning baseline law, policy duration, timing, age universe, and counting conventions produces false agreements and false fights. Table 2 aligns every published estimate to **extension minus expiration**, keeps incompatible studies labeled alongside their mismatches, and leaves unavailable cells as `NA` (never filled with zero). Full metadata live in [stage3_cross_model_comparison.csv](../../results/v05/stage3_cross_model_comparison.csv).

| Model & vintage | Window | Counting | Employer mode | Insured (M) | Sub MKT (M) | All MKT (M) | ESI (M) | Bench % | Net Fed Cost |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| PROMPT (v0.4.4 (Dec 2026)) | CY2026 (1-yr steady state) | esi_priority | Full long-run in yr 1 | +3.07 | NA | +6.71 | -3.73 | -3.31% | +$42.1B (2026 USD B) |
| PROMPT (v0.4.4 (Dec 2026)) | CY2026 (yr 1 of gradual path) | esi_priority | Gradual yr 1 (~7% of full, r=0.934) | +3.56 | NA | +4.84 | -1.04 | -4.14% | +$38.1B (2026 USD B) |
| PROMPT (v0.4.4 (Dec 2026)) | CY2026 (structural sensitivity) | esi_priority | Fixed offers (none) | +3.59 | NA | +4.71 | -0.85 | -4.20% | +$37.8B (2026 USD B) |
| PROMPT (v0.4.4 (Dec 2026)) | CY2026-35 avg / FY2027-35 (9-yr nominal) | esi_priority | Full long-run every year | +3.42 | NA | +6.88 | -3.54 | -4.65% | +$468.1B (Nominal USD B) |
| PROMPT (v0.4.4 (Dec 2026)) | CY2026-35 avg / FY2027-35 (9-yr nominal) | esi_priority | Gradual (r=0.934: ~7% yr1 to 50% yr10) | +3.84 | NA | +5.57 | -1.48 | -5.19% | +$441.9B (Nominal USD B) |
| CBO HISIM2 (Pub. 61734 (Sep 18, 2025)) | CY2026-35 avg / FY2027-35 (9-yr nominal) | any_source | Dynamic firm switching costs | +3.48 | +7.90 | NA | NA | -7.60% | +$326.4B (Nominal USD B) |
| CBO HISIM2 (Pub. 60437 (Jun 24, 2024)) | CY2025-34 avg / FY2025-34 (10-yr nominal) | any_source | Dynamic firm switching costs | +3.40 | +7.40 | +6.90 | -3.50 | NA | +$335.0B (Nominal USD B) |
| CBO HISIM2 (Pub. 61938 (Dec 10, 2025)) | CY2028 peak / FY2026-35 (10-yr nominal) | any_source | Reduced dynamic (temporary) | +4.00 | NA | NA | -2.10 | -9.00% | +$82.9B (Nominal USD B) |
| Urban HIPSM (Sep 2025 brief (2025 base -> 2026)) | CY2026 (inferred steady state) | primary_exclusive | Full adjustment (inferred; drop vs switch split unpublished) | +4.77 | +7.29 | NA | -3.22 | -5.66% | NA |
| Urban HIPSM (Apr 2021 brief (2022 steady state)) | CY2022 (documented full steady state) | primary_exclusive | Full steady state (small ESI drops) | +4.20 | NA | NA | -0.48 | -15.00% | +$17.6B (2022 USD B federal health spending) |
| RAND COMPARE (ASPE HP-2022-10 (Mar 2022)) | CY2022-23 (steady state) | primary_exclusive | Steady state (only partial ESI transitions reported) | +2.95 | NA | NA | -0.88 | NA | NA |

Three matching lessons stand out:
1. **Coverage averages look close between PROMPT (`+3.42M/yr` full, `+3.84M/yr` gradual) and CBO (`+3.48M/yr`), but the paths differ sharply in year 1.** CBO assumed September 30, 2025 enactment and phased in CY2026 (`+2.0M`, `-2.4%` benchmark with 50% odds rates held fixed), reaching `+3.5M` in 2027 and `+3.8M` in 2035. Urban (`+4.77M` fewer uninsured, `+4.89M` MEC in 2026) reflects an inferred steady state on a larger nonelderly denominator (`281.4M` vs PROMPT `275.5M`) after folding 2022 ARPA sign-ups into calibration.
2. **Do not compare CBO's temporary 3-year S. 3385 score (`+$82.9B`, CY2028 `+4.0M`, `-9.0%` benchmark) or Urban's 2021 health-spending table (`$17.6B`, excluding wage-tax offsets and subtracting `-$2.8B` hospital unpaid care) directly to permanent federal deficit scores.**
3. **RAND COMPARE has no published comparable national 2025-26 permanent-credit score in the sources we reviewed.** Its March 2022 ASPE sunset study (`R-06`, `+2.95M` fewer uninsured on a `19.65M` individual-market base) reports only partial individual-market transitions (`-0.88M` ESI) and no federal budget total.

---

## 3. Explaining coverage: counting conventions, FPL bands, and observed 2026 prices

### Counting conventions (`esi_priority` vs `any_source`)

In PROMPT v0.4.4's central 2026 score (`S0_central_full`), `esi_priority` reports **`+0.281M`** more Medicaid enrollees because `0.173M` dual-covered children lose ESI while keeping Medicaid (`DUAL_ESI_MCD` changes by `-0.173M`). Under CBO's `any_source` convention, total Medicaid rises by only **`+0.108M`** (`+0.281M - 0.173M`). Subtracting `DUAL_ESI_MCD` once recovers unique modeled people exactly (`UN + MKT + OFF + ESI + MCD_any - DUAL = 0`, verified across all 275.53M civilians under 65 including `21.42M` held-fixed ESI and `13.93M` held-fixed Medicaid).

### Income-band behavior and the conditional 2026 price check (`T1B`)

| Source | FPL band | Universe & definition | Base (M) | Change ext vs exp (M) | Exp vs ext (%) |
| --- | --- | --- | ---: | ---: | ---: |
| PROMPT T1A (2025->26 solved) | <250% (100-250% MKT) | Modeled <65 MKT (fpl_proj), fixed offers | 11.01 | +2.30 | -20.9% |
| PROMPT T1A (2025->26 solved) | 250-400% MKT | Modeled <65 MKT (fpl_proj), fixed offers | 3.14 | +0.84 | -26.7% |
| PROMPT T1A (2025->26 solved) | >400% MKT | Modeled <65 MKT (fpl_proj), fixed offers | 2.44 | +0.75 | -30.9% |
| PROMPT T1B-3 (observed 2026 prices) | <250% (100-250% MKT) | Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices | 11.01 | +2.08 | -18.9% |
| PROMPT T1B-3 (observed 2026 prices) | 250-400% MKT | Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices | 3.14 | +0.59 | -18.7% |
| PROMPT T1B-3 (observed 2026 prices) | >400% MKT | Modeled <65 MKT (fpl_proj), fixed offers, obs 2026 prices | 2.44 | +0.92 | -37.7% |
| Urban HIPSM U-06 (Sep 2025, Table 2) | <250% subsidized MKT | Nonelderly subsidized MKT only (incl. <100% provisional) | 11.98 | +4.24 | -35.4% |
| Urban HIPSM U-06 (Sep 2025, Table 2) | 250-400% subsidized MKT | Nonelderly subsidized MKT only | 6.08 | +2.10 | -34.6% |
| Urban HIPSM U-06 (Sep 2025, Table 2) | >400% subsidized MKT | Nonelderly subsidized MKT only (0 under standard PTC) | 0.95 | +0.95 | -100.0% |
| CBO Pub. 60437 (Jun 2024, Table 3) | <=400% new MKT enrollees | CY2025-34 avg new MKT enrollees (3.4M of 6.9M total) | NA | +3.40 | NA |
| CBO Pub. 60437 (Jun 2024, Table 3) | >400% new MKT enrollees | CY2025-34 avg new MKT enrollees (3.5M of 6.9M total) | NA | +3.50 | NA |

Stage 2A's conditional price run (`T1B-3`) splits PROMPT's coverage credibility cleanly at `400%` FPL:
- **Above `400%` FPL:** Feeding actual 2026 real benchmarks and tier ratios (`T1B-3`) deepens PROMPT's expiration loss from `-30.91%` to **`-37.67%`** (`-35.50%` on the 30-state matched-CMS subset), tracking known-income CMS OEP selections (`-34.67%`) closely (bracketed by `-15.73%` if `FPL_OTHR` is assigned above 400%).
- **At or below `400%` FPL:** Observed 2026 prices cushion PROMPT's drop by only `+3.21 pp` (`-21.76%` in `T1A` to `-18.55%` in `T1B-3`), still far steeper than `-3.62%` OEP selections (and `-23.08%` vs `-11.97%` all-income February paid enrollment). Together with `T4`'s `+23.75%` vs `+7.9%` border-county silver-loading overshoot at `250-300%` FPL, below-400% responsiveness and zero household renewal inertia are PROMPT's most credible empirical vulnerability.

---

## 4. Standalone 1-year sensitivities and pre-registered trigger evaluation

All nine standalone 1-year runs ([stage3_sensitivities_1yr.csv](../../results/v05/stage3_sensitivities_1yr.csv)) compare strictly against the standalone full-response center (`3.074640M` insured, `$42.108521B` net federal cost) using Stage 1's pre-registered `+/-0.75M` and `+/-$6.0B` materiality bounds:

| ID | Scenario | Trigger class | Insured (M) | Diff Ins (M) | MKT (M) | ESI (M) | Bench % | Net Fed ($B) | Diff Net ($B) | Triggers? |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| S0_central_full | Central v0.4.4 (full employer response) | reference | +3.07 | 0.000 | +6.71 | -3.73 | -3.31% | $42.11B | $0.00B | No |
| S0_fixed_offers | Central v0.4.4 (fixed employer offers) | structural | +3.59 | +0.518 | +4.71 | -0.85 | -4.20% | $37.80B | -$4.30B | No |
| S1_beta_075 | All-income demand attenuation 0.75x beta_age | report_only | +2.67 | -0.405 | +6.13 | -3.47 | -2.97% | $39.73B | -$2.38B | No |
| S1_beta_050 | All-income demand attenuation 0.50x beta_age | report_only | +2.04 | -1.034 | +5.15 | -3.01 | -2.74% | $35.09B | -$7.02B | No |
| S2_fpl_hi_600 | Income clamp raised: beta_fpl_hi = 600% | can_trigger | +3.08 | +0.008 | +6.83 | -3.84 | -3.09% | $42.96B | +$0.85B | No |
| S3_eta_low_0762 | Income slope low: beta_fpl_eta = 0.762 | can_trigger | +3.10 | +0.027 | +6.72 | -3.70 | -3.40% | $42.23B | +$0.12B | No |
| S3_eta_high_0991 | Income slope high: beta_fpl_eta = 0.991 | can_trigger | +3.05 | -0.029 | +6.70 | -3.75 | -3.22% | $41.98B | -$0.13B | No |
| S4_align_mkt_166 | Baseline 2026 MKT aligned to CBO 16.6M (full) | can_trigger | +3.01 | -0.064 | +6.93 | -4.04 | -2.89% | $43.51B | +$1.40B | No |
| S4_align_mkt_166f | Baseline 2026 MKT aligned to CBO 16.6M (fixed) | diagnostic | +3.54 | +0.463 | +4.64 | -0.90 | -3.90% | $38.48B | -$3.62B | No |

Key findings from the 1-year suite:
1. **Zero `can_trigger` 1-year arms tripped a review.** Unclamping `beta_fpl_hi` from `400%` to `600%` moves 2026 coverage by `+0.008M` and cost by `+$0.85B`. Moving `beta_fpl_eta` across its `[0.762, 0.991]` interval moves coverage by `+/-0.03M` and cost by `+/-$0.13B`. Aligning starting 2026 Marketplace enrollment up from `15.46M` to CBO's `16.60M` (`S4_align_mkt_166`) moves coverage by `-0.064M` and net cost by `+$1.40B`.
2. **Employer offer drops and stylized all-income demand attenuation dominate 1-year sensitivity.** Holding employer offers fixed (`S0_fixed_offers`) raises insured gains by `+0.518M` (`+3.59M`) and lowers net federal cost by `-$4.30B` (`$37.80B`). Cutting all seven `beta_age_values` by `25%` (`S1_beta_075`, `report_only`) moves insured by `-0.405M` and net cost by `-$2.38B`; cutting by `50%` (`S1_beta_050`, `report_only`) moves insured by `-1.034M` and net cost by `-$7.02B` (exceeding both bounds, though stylized rather than anchored to a causal estimate).

---

## 5. Explaining 9-year federal costs and reconciling the $141.72B gap with CBO

### Full 9-year projection sensitivity suite (FY2027-35 nominal USD billions)

All projection sensitivities ([stage3_projections_9yr.csv](../../results/v05/stage3_projections_9yr.csv)) compare strictly against the projection solver's full-response center (`$468.114950B` FY2027-35 net cost, `3.074642M` CY2026 insured, `$42.108561B` CY2026 net cost) using Stage 1's `+/-$60.0B` nine-year materiality bound:

| Run ID | Scenario | Trigger class | CY26 Ins (M) | 26-35 ESI (M) | 26-35 Bench | FY27-35 Net | Diff vs Center | Diff vs CBO | Triggers? |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| P0_central_full | Central v0.4.4 (PROMPT premiums, full employers) | reference | +3.07 | -3.54 | -4.65% | $468.11B | $0.00B | +$141.72B | No |
| P0_central_gradual | Central v0.4.4 (PROMPT premiums, gradual employers) | implementation | +3.56 | -1.48 | -5.19% | $441.89B | -$26.23B | +$115.50B | No |
| P1_fixed_offers | Fixed employer offers (perm_hh, PROMPT premiums) | structural | +3.59 | -0.69 | -5.44% | $429.73B | -$38.39B | +$103.33B | No |
| P2_align_mkt_166 | Baseline 2026 MKT aligned to CBO 16.6M (full) | can_trigger | +3.01 | -3.96 | -4.09% | $489.53B | +$21.41B | +$163.13B | No |
| P3_fpl_hi_600 | Income clamp raised: beta_fpl_hi = 600% (full) | can_trigger | +3.08 | -3.73 | -4.42% | $479.36B | +$11.25B | +$152.97B | No |
| P4_noprice_full | Zero excess real health-price growth (--parts=pop,income, full) [non-convergent: 2033 2-cycle] | can_trigger | NA | NA | NA | NA | NA | NA | Non-conv. |
| P5_noprice_gradual | Zero excess real health-price growth + gradual employers | can_trigger | +3.56 | -1.36 | -4.81% | $392.17B | -$75.94B | +$65.78B | YES |
| P6_pathB_full | CBO Feb 2026 benchmark path B (full employers) | can_trigger | +3.07 | -3.31 | -4.86% | $426.97B | -$41.14B | +$100.58B | No |
| P7_pathB_gradual | CBO Feb 2026 benchmark path B + gradual employers | can_trigger | +3.56 | -1.44 | -5.32% | $410.69B | -$57.43B | +$84.29B | No |
| P8_pathAbest_full | CBO Sep 2025 reconstructed path A_best (full employers) | can_trigger | +3.11 | -2.78 | -5.05% | $353.78B | -$114.34B | +$27.38B | YES |
| P9_pathAbest_gradual | CBO Sep 2025 reconstructed path A_best + gradual employers | can_trigger | +3.49 | -1.36 | -5.33% | $352.63B | -$115.49B | +$26.24B | YES |
| P10_pathAfast_full | CBO Sep 2025 reconstructed path A_fast (full employers) | can_trigger | +3.10 | -2.91 | -5.00% | $373.61B | -$94.50B | +$47.22B | YES |
| P11_pathC_full | Actual 2026+2027 KFF path C (full employers) | can_trigger | +3.07 | -3.75 | -4.49% | $504.60B | +$36.48B | +$178.21B | No |

### Signed gap reconciliation, 2x2 order-reversal checks, and explicit unexplained residual

Native v0.4.4 simulations reproduce the earlier v0.4.1 pattern on the exact **$141.72B** FY2027-35 gap (`$468.11B` PROMPT full vs `$326.39B` CBO Pub. 61734):
- **Order A (premiums first, then employer timing):** Moving from PROMPT's baseline premium path to CBO's Feb 2026 Path B (same `$625` 2026 start, slower post-2026 growth) shifts 9-year cost by **`-$41.14B`** (to `$426.97B`). Removing the 2026 premium jump (Path B to reconstructed CBO Sep 2025 `A_best`) shifts cost by **`-$73.20B`** (to `$353.78B`). Together, starting premiums and post-2026 growth account for **`$114.34B`** (`80.7%` of the `$141.72B` gap), leaving an unexplained residual of **`+$27.38B`** (`19.3%`). Switching from full to gradual employers on `A_best` shifts cost by another **`-$1.15B`** (to `$352.63B`, residual **`+$26.24B`**).
- **Order B (employer timing first, then premiums):** Switching PROMPT from full to gradual employers first shifts cost by **`-$26.23B`** (to `$441.89B`). Moving from PROMPT premiums to `A_best` under gradual employers shifts cost by **`-$89.26B`** (to `$352.63B`). The exact interaction term is **`+$25.08B`** with zero double counting: at PROMPT's high 2026 premiums, faster employer drops add `$26.23B` net, whereas at lower `A_best` premiums, full minus gradual adds `+$37.36B` in gross PTC plus `+$4.05B` in Medicaid (`+$3.59B`) and BHP/1332 (`+$0.45B`) = `+$41.41B` in spending, almost offset by `-$40.26B` in recovered employer wage-tax revenue (net difference `+$1.15B`, or `-$1.15B` moving full to gradual).
- **Note on native v0.4.4 vs. archived v0.4.1 premium paths:** Native v0.4.4 accounts for `66.7%` (`A_fast`, `$373.61B`) to `80.7%` (`A_best`, `$353.78B`) of the `$141.72B` gap (vs. `56.7%` to `69.3%` in archived v0.4.1, a `~$16.8B` difference on `A_best`). Two candidate modeling differences may contribute (not separately isolated): (1) `v05_stage3_cbo_paths.R` scales nongroup benchmarks while holding ESI premiums fixed on CBO's PGM path, and (2) scaling benchmarks before endogenous alignment causes realized baseline benchmarks on Path A to settle `0.9%` to `2.1%` below the nominal monthly target (`$540.2` vs `$545.2` in 2026, `$778.0` vs `$794.2` in 2035; linear interpolation for the target undershoot puts on-target Path A near `61%` to `74%` of the gap, close to v0.4.1's `57%` to `69%`).
- **Faster-2025 CBO reading (`A_fast`, full employers):** Lands at **`$373.61B`** (`-$94.50B`, `66.7%` of the gap), leaving **`+$47.22B`** unexplained.
- **Realized 2026+2027 KFF Path C (`$703` 2027 benchmark, full employers):** Lands at **`$504.60B`** (`+$36.48B` vs PROMPT central), showing that PROMPT's central 2027 benchmark (`$680.85`) actually sits below realized 2027 KFF rates.
- **Zero excess real health-price growth (`--parts=pop,income`, gradual employers):** Lands at **`$392.17B`** (`-$49.72B` vs. PROMPT gradual `$441.89B`; `-$75.94B` vs. PROMPT full `$468.11B`). The `full`-employer zero-excess-growth run (`P4_noprice_full`) converged cleanly through 2032 (`+3.13M` insured) before entering an outer offer-price 2-cycle in 2033 (`gap 2.71e-01`, `582` holders oscillating, reflecting Known Problem #14's discrete eligibility/off-exchange jump) and is reported as non-convergent rather than extrapolated.

Full signed ledger ([stage3_cbo_gap_reconciliation.csv](../../results/v05/stage3_cbo_gap_reconciliation.csv)):

| Block | Reconciliation step | Order / frame | FY27-35 level | Signed contrib. | Share of gap | Source type |
| --- | --- | --- | ---: | ---: | ---: | --- |
| Headline | PROMPT v0.4.4 permanent credits (full employers) | Baseline | $468.11B | NA | NA | PROMPT v0.4.4 simulation |
| Headline | CBO Pub. 61734 permanent credits (Sep 2025) | Baseline | $326.39B | NA | NA | Published CBO/JCT score |
| Headline | Original published gap (PROMPT v0.4.4 full minus CBO 61734) | Baseline | $141.72B | +$141.72B | 100.0% | Exact difference |
| CBO_reprice_arithmetic | CBO repriced: A_best -> B (Feb 2026 baseline, no ESI offset) | CBO arithmetic | $399.39B | +$72.99B | 51.5% | Reconstructed input + arithmetic (not CBO) |
| CBO_reprice_arithmetic | CBO repriced: A_fast -> B (Feb 2026 baseline, no ESI offset) | CBO arithmetic | $379.50B | +$53.10B | 37.5% | Reconstructed input + arithmetic (not CBO) |
| CBO_reprice_arithmetic | CBO repriced: A_best -> PROMPT path (no ESI offset) | CBO arithmetic | $439.33B | +$112.94B | 79.7% | Reconstructed input + arithmetic (not CBO) |
| CBO_reprice_arithmetic | CBO repriced: A_fast -> PROMPT path (no ESI offset) | CBO arithmetic | $419.44B | +$93.05B | 65.7% | Reconstructed input + arithmetic (not CBO) |
| CBO_reprice_arithmetic | CBO repriced: A_best -> C (actual 2026+2027 KFF, no ESI offset) | CBO arithmetic | $471.84B | +$145.44B | 102.6% | Reconstructed input + arithmetic (not CBO) |
| ESI_ratio_check | PROMPT v0.4.4 projected ESI tax rev / net ESI enrollee-yr (FY27-35) | Matched-horizon audit | $89.68B | $2,846/ey | NA | PROMPT v0.4.4 simulation |
| v041_reference_paths | Earlier v0.4.1 reference: ours ($467.08B) -> B ($433.18B) -> A_best ($369.59B) | v0.4.1 archived | $369.59B | -$97.49B | 69.3% | Archived v0.4.1 simulation (cbo_and_our_number.html) |
| PROMPT_v044_order1_prem_only | Step 1: Post-2026 growth (PROMPT -> CBO Feb 2026 Path B, full emp) | Order 1 (premiums only, A_best) | $426.97B | -$41.14B | 29.0% | PROMPT v0.4.4 simulation |
| PROMPT_v044_order1_prem_only | Step 2: 2026 baseline premium jump (Path B -> CBO Sep 2025 A_best, full emp) | Order 1 (premiums only, A_best) | $353.78B | -$73.20B | 51.6% | PROMPT v0.4.4 simulation (reconstructed path) |
| PROMPT_v044_order1_prem_only | Unexplained residual after premiums (A_best full minus CBO 61734) | Order 1 (premiums only, A_best) | $27.38B | +$27.38B | 19.3% | Explicit residual (NOT attributed to unpublished CBO lines) |
| PROMPT_v044_order1_Afast | Step 2 (alt): 2026 jump (Path B -> A_fast, full emp) | Order 1 (premiums only, A_fast) | $373.61B | -$53.36B | 37.7% | PROMPT v0.4.4 simulation (reconstructed path) |
| PROMPT_v044_order1_Afast | Unexplained residual after premiums (A_fast full minus CBO 61734) | Order 1 (premiums only, A_fast) | $47.22B | +$47.22B | 33.3% | Explicit residual |
| Order_reversal_2x2_Abest | Order A Step 1: Premiums first (PROMPT -> A_best at full emp) | Order A: Premiums -> Employers | $353.78B | -$114.34B | 80.7% | PROMPT v0.4.4 simulation |
| Order_reversal_2x2_Abest | Order A Step 2: Employers second (full -> gradual at A_best) | Order A: Premiums -> Employers | $352.63B | -$1.15B | 0.8% | PROMPT v0.4.4 simulation |
| Order_reversal_2x2_Abest | Order B Step 1: Employers first (full -> gradual at PROMPT) | Order B: Employers -> Premiums | $441.89B | -$26.23B | 18.5% | PROMPT v0.4.4 simulation |
| Order_reversal_2x2_Abest | Order B Step 2: Premiums second (PROMPT -> A_best at gradual) | Order B: Employers -> Premiums | $352.63B | -$89.26B | 63.0% | PROMPT v0.4.4 simulation |
| Order_reversal_2x2_Abest | Unexplained residual after A_best + gradual (minus CBO 61734) | Both orders (exact sum) | $26.24B | +$26.24B | 18.5% | Explicit residual |

Two critical accounting disciplines apply to this reconciliation:
- **Do not infer an unpublished CBO budget line from the residual.** CBO Pub. 61734 published only the `$326.39B` net total. As verified in Stage 2B, PROMPT v0.4.4's matched-horizon FY2027-35 employer wage-tax recovery averages **`$2,846` per net ESI enrollee-year lost** (`$89.68B / 31.51M` enrollee-years; `$2,725` over CY2026-34; `$2,885` over CY2027-35), sitting within `$40` to `$160` of CBO's June 2024 implied ten-year average (`~$2,886` across FY2025-34). Older v0.4.4 notes (`docs/cbo_and_our_number.html`, `docs/results_and_known_problems.md` item 1) called ESI tax recovery `"the best lead"` for the residual as an inference from CBO's net total (without printing per-enrollee ratios); matched-horizon ratios give no support for that inference, and the erratum is logged for Stage 4 / `0.5.x`.
- **What remains in the unexplained residual?** Two documented structural differences remain open candidates: (1) CBO's stronger ten-year equilibrium benchmark reduction (`-7.6%` vs PROMPT `-4.65%`, `D3-CBO-01`), which saves federal PTC dollars every year without altering headline insured gains much; and (2) CBO's dynamic phase-in, employer switching costs, and omitted small lines (e.g., employer penalties `~$3B` over 10 years in CBO June 2024). These simulations show what changes **inside PROMPT**; they cannot establish how CBO would rescore the bill on realized 2026-27 premiums.

---

## 6. Pre-registered trigger summary and implications for PROMPT 0.6

Across **standalone 1-year sensitivities**, **zero** `can_trigger` runs tripped the `+/-0.75M` insured or `+/-$6.0B` net cost materiality bounds (`S2_fpl_hi_600`, `S3_eta_low_0762`, `S3_eta_high_0991`, `S4_align_mkt_166` all stayed well inside). The stylized `report_only` `0.50x` all-income demand attenuation (`-1.03M`, `-$7.02B`) exceeded both bounds, and both pre-registered `<=400%` historical diagnostic triggers fired in Stage 2A (`T4` `250-300%` `+23.75%` vs `+7.9%`; `T1A` Feb paid `-23.08%` vs `-11.97%`). Across **9-year FY2027-35 projection sensitivities**, `4` `can_trigger` runs crossed the `+/-$60.0B` nine-year bound (`P5_noprice_gradual, P8_pathAbest_full, P9_pathAbest_gradual, P10_pathAfast_full`), and `P8_pathAbest_full` (`-$8.18B`), `P9_pathAbest_gradual` (`-$9.31B`), and `P10_pathAfast_full` (`-$7.94B`) also crossed the `+/-$6.0B` CY2026 projection bound. Exploratory `P5_noprice_gradual` (`-$75.94B` vs the full center, `-$49.72B` vs gradual) was not pre-listed by name in Stage 1 Section 7.2, and `P4_noprice_full` is recorded as an explicit non-convergent row.

**Most consequential assumptions for PROMPT's own number (carried into Stage 4 [v06_decision_memo.md](v06_decision_memo.md)):**
1. **Baseline benchmark prices and post-2026 growth (Decision 3):** Single largest driver of the nine-year dollar total and the `$141.72B` gap with CBO. The 2026 benchmark (`$625`) is a model input, and realized 2027 KFF benchmark filings (`$703`, Path C = `$504.60B`) came in above PROMPT's 2027 path (`$681`).
2. **Below-400% household demand and renewal inertia (Decisions 2 & 6):** The only behavioral margin where two independent historical tests (`T1A`/`T1B` and `T4`) flag a clear overshoot. Top behavioral priority for PROMPT 0.6.
3. **Employer offer drops and phase-in speed (Decisions 4 & 6):** Accounts for `77.2%` of PROMPT's 2026 ESI decline, `0.52M` / `$4.30B` in 2026 (fixed vs full), and `$26.23B` over nine years (gradual vs full), with zero direct historical validation in 0.5. Must continue to be reported alongside fixed-offer and gradual sensitivities.
