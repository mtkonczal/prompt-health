# Open Methodological Decisions & MediKids (S. 5037) Scoring Audit

**Prepared for:** Mike Konczal and future `cracking_HISIM2` sessions  
**Date:** 2026-12-01  
**Repo state reviewed:** `main` at commit `c8683cb` (through `PROGRESS_PLAN.md` D63, including the 2026-12-01 `v5a` base-file sensitivity and imputation-seed noise benchmark)  
**Scope:** (1) Exhaustive audit of every open methodological and modeling decision across the project, with explicit economic tradeoffs and opinionated recommendations; (2) Deep-dive diagnosis of the MediKids Act (S. 5037, under-19 and under-26) estimates and a concrete, prioritized action plan to make them defensible.

---

## Executive Summary & Decision Dashboard

The project has reached an impressive technical milestone: a clean, bit-identical scenario engine (`calibrate_baseline()`, `build_scenario_state()`, `score_policy()`), a federal budget ledger (`18_ledger.R`), a rebuilt employer module (`T2a`-`T2d`), a blind Medicaid-loss test (D45), and first static CY2026 scores for Senator Andy Kim's MediKids Act (S. 5037) covering both children 0-18 (Stage 1) and young adults 19-25 (Stage 2).

However, **neither the core enhanced-PTC dollar tables nor the MediKids cost estimates are publishable yet.** On MediKids, the current static federal cost spans a fivefold range ($43.7B to $215.3B/yr; net federal $46.9B to $165.9B/yr), and the headline $215.3B/yr estimate is driven by two large, correctable upward biases:
1. **A selection-on-reporting explosion in high-income Medicaid taste shifters (`delta_MCD`):** Because base eligibility is defined as `rules OR reports`, the only units with Medicaid available above 400% FPL in calibration are self-selected Medicaid *reporters*. To rationalize ~90-100% Medicaid choice among those reporters against `delta_ESI` ($6,452-$8,597), the calibrator assigns `delta_MCD` of **+$5,561 to +$7,928 per person** (`choice_model/output/p2_deltas.csv`), versus $561-$706 below 138% FPL. Applying this selection artifact (`new_mcd_rule = "base_cell"`) to 35.5M newly eligible children and 16.9M newly eligible young adults produces implausible high-income crowd-out (62% Medicaid-only take-up above 400% FPL; 67% of 19-25s dropping a $0-marginal-cost parent plan for Medicaid).
2. **Pricing 19-25 year-olds at the 19-64 adult average ($8,550/yr):** `18_ledger.R` prices newly eligible young adults using `adult_other` ($73B / 14.2M / 0.60 = $8,550/yr), even though 19-25 year-olds spend roughly 45-55% of the 19-64 adult average (~$4,000-$5,000/yr). That alone overstates Stage 2 Medicaid outlays by roughly 40-50% ($40B-$50B/yr in H; ~$20B/yr in M-D).
3. **Zero-costing dual wraparound coverage (`ECD1/2`):** Conversely, the low end ($9.2B Stage 1 / $43.7B full bill under `neutral`) is an artificial floor because 11.4M to 27.6M dual ESI+Medicaid children are costed at **$0**. Pricing secondary-payer Medicaid wraparound at an empirical 20-35% of full child cost (~$1,000-$1,700/yr) lifts the Stage 1 low end by $14B-$34B/yr and compresses the apparent range dramatically.

### Summary of Open Decisions & Recommendations

| ID | Decision & Source | Current Default | Stakes / Sensitivity | Recommendation |
|---|---|---|---|---|
| **OD-1** | Phase 4 employer switches as defaults & `kappa` refit (`waiting-on-you.html` Tab 7, D40, D50-D53) | All OFF (`s14` preset) | 60437 cost $49.8B -> $46.5B (T2a); offers lost 2.70M -> 2.14M (T2a) -> 2.66M (T2c `firm_avg`). Above-400% entrant mix stays broken (2.0-2.1M vs CBO 3.5M). | **Adopt a `p4` preset (`T2a` + `T2c firm_avg` + `T2d`) ONLY after fixing T1/T2a dollar vintage, SS wage cap, and projection-year scaling.** Keep `T2b = "flat"` until firm-size shifters exist. Do **not** refit `kappa` to diluted 60437 (D40). |
| **OD-2** | Base file `v5` (`v5a` household-coherent dual draw + D39 population/label alignment) (D37b, D39, D63) | `v4` (`dual_draw = "person"`) | Removes 66.5% sibling-mixing artifact; moves 60437 anchors <0.08M; MediKids P OFF +$1.27B (within +/-$2.66B seed noise). D39 removes ~2.5% non-HISIM2 responders. | **Adopt `v5` (`dual_draw = "hiu"` + D39a/b) as the next default base file**, and report a 3-5 seed Monte Carlo SD on any score sensitive to dual imputation. |
| **OD-3** | Displaced 50-100% FPL income rule (`T3a`) & Switch A closure (`T3b`) (D31, D45, D54) | `displaced_income = "none"` | Switch A `s_UN`: 0.634 (`none`) -> 0.586 (`cps_runrate`) -> 0.479 (`donor_map`, hard 100% floor); PTC +$6.1B to +$17.9B. `T3b` (reporters-only) moves A to 0.569. | **Keep `none` as core default; use `cps_runrate` (with 2-HIU band guard) + `donor_cell` as standard sensitivity for Medicaid cuts.** Never use `donor_map` as headline. Finish `T3b` before scoring Medicaid contractions publicly. |
| **OD-4** | Core model choices: Config A (D29), `spend_scale` vs generosity (D1/D24), `2021` log utility (D10), transition layer (D22), wealth `theta(w)` (D16) | `s14`, `spend_scale = 1/1.1253`, `2019` linear, transition OFF, wealth OFF | Config A hits 60437 cost 1.03x but breaks outside-market sign. `2019` linear utility ignores diminishing marginal utility of money at high incomes (matters for MediKids). | **Reject Config A, generosity V2, and `theta(w)` as defaults.** Keep `spend_scale`. Commit fitted transition lambdas (0.72/0.61) as parameter defaults (still OFF). **Test `2021` log utility as a MediKids sensitivity** once WTP is wired. |
| **OD-5** | Scope & release gate (D33, D34, D62) | No ICHRA/exclusion caps; no public release before Phases 3-4 | Reputational risk of publishing broken entrant mix or an uncalibrated $44B-$215B MediKids range. | **Reaffirm D33 and D34 strictly.** Do not publish MediKids dollar scores until Phase A of the Action Plan below is complete (19-25 age cost, anchored taste rule, dual wraparound pricing, ledger on-/off-budget split). |
| **OD-6** | MediKids next-step priority (`PROGRESS_PLAN.md` D62 a-d) | Unchosen among (a) taste/v5, (b) dual pricing, (c) EE+1 tier, (d) 10-year projections | Order determines how fast the 5x cost range collapses into a credible score. | **Execute in strict ROI order:** (1) 19-25 age-specific Medicaid cost + ledger hygiene; (2) Empirically anchored high-income taste rule; (3) Dual wraparound pricing; (4) MEPS-IC `EE+1` tier; (5) 10-year dynamic phase-in & auto-enrollment cohort buildup. |

---

## Part 1: Audit of Open Methodological & Modeling Decisions

### OD-1. Phase 4 Employer Rebuild: Defaults and `kappa` Refit
**Sources:** `waiting-on-you.html` Tab 7; `PROGRESS_PLAN.md` D40, D47, D50-D53; `pick_back_up_sunday.md` §3, §8; `choice_model/R/11_employer_offers.R`, `18_esi_contrib.R`.

**What is open:** Four employer switches are merged and default OFF:
- **T2b (`esi_contrib_mode`):** `flat` (default: $1,530 single / $7,260 family) vs. `size_mean` or `size_bins` (KFF EHBS 2025).
- **T2a (`esi_passthrough`):** `FALSE` (default) vs. `TRUE` (dropped employer premium becomes taxable wages, `W = P / 1.0765`, entering MAGI, FPL, disposable income, and WTP).
- **T2c (`offer_mix`):** `own_cell` (default: wage x size x industry x state group) vs. `firm_avg` (drops wage band, CBO-style coworker pooling) or `size_state`.
- **T2d (`offer_two_way`):** `FALSE` (default) vs. `TRUE` (firms can add offers when ESI WTP rises).

**Economic tradeoffs and empirical findings:**
- **T2a (`esi_passthrough = TRUE`)** is unequivocally right on economic theory and CBO/JCT convention (fixed total compensation). On CBO 60437 (flat T2b), it cuts offers lost from 2.70M to 2.14M and subsidy cost from $49.8B to $46.5B (-6.6%), acting almost entirely through the MAGI/PTC phase-out channel because the 2019 utility function is nearly quasilinear in income ($3 cash effect out of $5,435 WTP). Its remaining technical blemishes are small and fixable: no Social Security wage-base cap on employer FICA, no state income tax, and a 1-year dollar mismatch with `18_ledger.R` (which uses 2025 KFF dollars while T2a inflates by `1.06` to 2026).
- **T2c (`offer_mix = "firm_avg"`)** matches CBO 57431 pp. 39-40 (coworker pooling across wage bands; worker-level targeting is too responsive). Surprisingly, pooling *raises* offer drops (2.14M -> 2.66M) because high-wage holders have the largest negative `dW` under enhanced PTCs and pooling lowers their baseline offer probability `P0`. At the existing `kappa`, `T2a + firm_avg` lands right on CBO's employer anchors (60437: -3.50M vs -3.50M; S.3385: -2.12M vs -2.10M), though insured slips slightly (+3.17M vs +3.41M).
- **T2b (`size_mean` / `size_bins`)** has an unintended calibration distortion: because family shifters are pooled across firm sizes, introducing worker-contribution dispersion causes base-year family shifters to recalibrate and spill onto *no-offer* families (+5% in `size_mean`, +20% in `size_bins`, pushing `R0` to 1.0506). It also moves 60437 cost *up* ($50.2B / $52.3B).
- **T2d (`offer_two_way = TRUE`)** is a strict theoretical improvement with zero downside: exact zero effect when `dW <= 0` (enhanced PTCs) and modest, correctly signed gainers (+0.091M offers) under Medicaid repeal.
- **The persistent miss (D34) and D40 dilution:** None of T2a-T2d fixes the above-400% FPL entrant mix (2.0-2.1M vs CBO 3.5M; 4.2-4.5M below 400% vs CBO 3.4M). Meanwhile, D40 established that CBO 60437's +3.4M insured and -3.5M employer are **diluted 10-year averages** (FY2025-2034, with CY2025 ~ 0; true steady state is ~4.0M insured and ~-4.0M to -4.5M employer in the June 2024 pre-P.L. 119-21 vintage).

**Recommendation (clear call):**
1. **Do not flip any T2 switch to default today**, because `13_projection.R` / `13b_projection_fast.R` fail closed on T2a/T2b and `18_ledger.R` uses 2025 KFF dollars while T2a uses 2026 dollars.
2. **Prepare one clean `p4` preset as the next model baseline:** `esi_passthrough = TRUE` + `offer_mix = "firm_avg"` + `offer_two_way = TRUE`, **keeping `esi_contrib_mode = "flat"`** until firm-size shifters or CBO-style synthetic firms exist. Before flipping it on, fix the three minor T2a/T1 bugs (harmonize KFF 2026 dollars in `18_ledger.R`, apply the OASDI wage cap to employer FICA, and wire projection-year scaling).
3. **Do NOT refit `kappa` to CBO 60437.** Refitting to a known diluted 10-year average from a pre-P.L. 119-21 vintage violates both economic sense and D28. Keep `kappa` fixed under `p4` (where `firm_avg + T2a` already hits -3.50M / -2.12M) or, if a formal refit is ever authorized, refit once against vintage-matched steady-state targets (CBO 61734 post-P.L. 119-21) while preserving S.3385 as held-out.
4. **Accept that the above-400% entrant mix is a firm-heterogeneity / contribution-tail problem**, not a `kappa` problem. Closing it requires either synthetic firms with MEPS-IC contribution tails (allowing the 9.96% affordability firewall to open for high-contribution firms above 400% FPL) or accepting that enhanced-PTC dollar tables carry a documented +20-25% upward bias.

---

### OD-2. Base File `v5`: Household-Coherent Dual Imputation (`v5a`) and D39 Population/Label Alignment
**Sources:** `PROGRESS_PLAN.md` D37b, D39, D63; `base_file/v5_dual_decisions.md`; `choice_model/output/p5_medikids_stage1_v5a_results.md`; `choice_model/output/p5_medikids_v5a_noise_results.md`.

**What is open:**
1. Whether to adopt `dual_draw = "hiu"` (`v5a`) as the default base file instead of `v4` (`dual_draw = "person"`).
2. Whether to fold in the D39 base-file fixes from the CBO reading: (a) separating the 6-7M institutionalized/non-civilian population outside HISIM2 (currently reweighted into CPS behavioral responders, ~2.5% extra movers), and (b) aligning coverage category labels with CBO (TRICARE/VA/FEHB in employment-based; IHS-only as insured rather than uninsured).

**Economic tradeoffs and empirical findings:**
- In `v4`, `base_file/R/09_medicaid_adjust.R` draws dual vs. ESI-replaced independently per child. Because the ESI stratum binds at rate 1.0, **66.5% of children (4.31M) in multi-child imputed ESI HIUs sit in mixed HIUs with one dual sibling and one Medicaid-only sibling** (`base_file/v5_dual_decisions.md`), versus 76% all-dual among actual CPS reported duals.
- The 2026-12-01 `v5a` build cuts sibling mixing to 0% while preserving aggregates (60437 insured 3.41M -> 3.34M; employer -3.50M -> -3.45M; `R0` 1.0347 -> 1.0316).
- Crucially, the 2026-12-01 **4-seed noise benchmark** (`p5_medikids_v5a_noise_results.md`) uncovered a major methodological fact: **a single random seed of the dual imputation carries +/-$2.66B (1 SD) of pure Monte Carlo noise** on MediKids Stage 1 P OFF federal cost (range $108.5B to $114.9B across 4 seeds; committed `v4` seed 506 happened to sit at the bottom of the range!). Against that noise floor, `v5a`'s household-coherent draw has no detectable effect on P OFF (+$1.27B, SE $0.98B, mixed signs) and a small suggestive effect on arm A (+$1.21B, SE $0.42B, +1.8%).

**Recommendation (clear call):**
1. **Build one consolidated Base File `v5` and make it the default**, combining `dual_draw = "hiu"` (D37b) with D39(a) (hold the ~6-7M outside-HISIM2 population fixed rather than scaling behavioral CPS weights up to SS-area totals) and D39(b) (CBO-aligned TRICARE/VA/FEHB and IHS labels). Do not leave `v4` as the permanent default: a base file where 66.5% of imputed sibling pairs are split by an independent coin flip cannot survive an external audit.
2. **Do not treat `v5a` as solving the dual-coverage identification problem.** As `v5_dual_decisions.md` honestly notes, `dual_draw = "hiu"` is still a random coin flip (`q ~ 0.48`) with no behavioral content. To actually calibrate `ECD1`, `q` must eventually be conditioned on observables (income band, state Medicaid/CHIP generosity, and reported-dual correlates) rather than drawn uniformly.
3. **Institutionalize seed-noise reporting:** For any publishable policy where children's dual coverage is material (MediKids, CHIP, family glitch), report a 3-5 seed average (or at minimum disclose the +/-$2.7B single-seed imputation SD).

---

### OD-3. Displaced 50-100% FPL Projected Income (`T3a`) and Switch A Closure (`T3b`)
**Sources:** `PROGRESS_PLAN.md` D31, D31a, D45, D54; `choice_model/output/p4_t3a_results.md`; `choice_model/R/19_displaced_income.R`.

**What is open:** Whether to adopt `displaced_income = "cps_runrate"` or `"donor_map"` as default for Medicaid-loss scenarios, and whether to build `T3b` (identifying reporters-only expansion adults).

**Economic tradeoffs and empirical findings:**
- In the blind Phase 3 test (D45), Switch A (ACA expansion repeal) failed (`s_UN = 0.634` vs. pass band `0.38-0.56`), largely because displaced adults at 50-100% annual FPL had `fpl_proj = fpl < 100` and thus got zero PTC (80% uninsured; excluding 50-100% yields `s_UN = 0.565`).
- In `T3a` (`p4_t3a_results.md`), `cps_runrate` moves Switch A `s_UN` from 0.6344 to **0.5858** (+$6.07B PTC) and `donor_map` moves it to **0.4788** (+$17.91B PTC), while leaving Switch B exactly unchanged (0.8797).
- However, `T3a` exposed two serious issues: (a) `donor_map` has 100% of donors at >=100% FPL (making it a hard 100% floor for employed displaced adults, an extreme upper bound), and (b) under `base_cell`, lifted 50-100% singles keep their `f_lt100` marketplace shifter (**+$8,928** in `p2_deltas.csv`!), which is inflated by selection among rare unsubsidized low-income buyers.

**Recommendation (clear call):**
1. **Keep `displaced_income = "none"` as the core model default**, because imputing projected income above annual income is specific to the ACA 100% FPL cliff for displaced Medicaid enrollees and introduces a non-trivial modeling assumption.
2. **Adopt `cps_runrate` (patched with the 2-HIU head/member FPL-band agreement guard) paired with `shifter_rule = "donor_cell"` as the standard sensitivity arm for any Medicaid-contraction policy.** Never use `donor_map` as a headline, and never pair `cps_runrate` with `base_cell` without flagging the +$8,928 `f_lt100` shifter artifact.
3. **Build `T3b` (reporters-only expansion adult identification) only when Medicaid-contraction scoring returns to the priority list.** It is irrelevant to MediKids (which expands eligibility), though necessary if Mike wants Switch A to serve as a clean validation benchmark.

---

### OD-4. Core Parameter & Functional-Form Decisions (`Config A`, `spend_scale`, `2021` Utility, Transition Layer, Wealth)
**Sources:** `PROGRESS_PLAN.md` D1, D10, D16, D22, D24, D29; `choice_model/R/00_params.R`.

1. **Config A (D29: 0.89 price-vintage scaling, `theta = 0.0528`, `fam_segment = TRUE`):**
   - *Tradeoff:* Brings 60437 cost to 1.03x CBO (/9) and benchmark premium response to -7.05%/-7.84%, **but** does so by scaling 2026 premiums down to CBO's June 2024 vintage, flips the outside-marketplace sign wrong (+0.07M vs CBO -0.5M), and achieves its cost match through offsetting entrant-mix errors.
   - *Recommendation:* **Reject as default.** Keep 2026 actual premiums (`s14`). Vintage scaling belongs exclusively in retrospective comparator bridges against 2024-vintage CBO letters, never in forward-looking 2026+ policy scoring.
2. **`spend_scale = 1/1.1253` vs. Plan-Generosity Multiplier (D1, D24):**
   - *Tradeoff:* Turning on the generosity multiplier at `spend_scale = 1` pushes `R0` to 1.17-1.24 because 73% of silver enrollees are in 94% CSR plans; restoring `R0 = 1.035` requires tuning `AV_ref = 0.90` and `eps = 0.30` (another tuned stand-in).
   - *Recommendation:* **Keep `spend_scale = 1/1.1253` as default.** Do not replace one transparent calibration scalar with an opaque two-parameter tuned generosity function.
3. **Utility Form (`2019` CARA/linear vs. `2021` Expected Log Utility, D10):**
   - *Tradeoff:* On enhanced PTCs, `2021` log utility did not improve fit and lacked dollar-WTP plumbing for employer offers. **However, for MediKids (and any universal high-income expansion), `2019` linear utility has a severe theoretical weakness:** it treats a $1,000 premium saving as having the exact same utility impact at 150% FPL ($30k income) and 800% FPL ($250k income). Under `2021` expected log utility (`ln(Y - C - OOP)`), the marginal utility of a dollar falls as `1/Y`, which naturally dampens high-income ESI-to-Medicaid crowd-out!
   - *Recommendation:* **Keep `2019` as the working default** (required for `V0` and current employer offer plumbing), **but elevate wiring `2021` log utility for MediKids (without offers first) to a targeted structural sensitivity** to test how much high-income crowd-out is an artifact of linear-in-dollars utility.
4. **Transition Layer (`HISIM_TRANSITION`, D22):**
   - *Recommendation:* **Keep OFF by default** for static runs, **commit the fitted `lambda_c = 0.72, lambda_p = 0.61` as parameter defaults** (replacing the 0.70/0.70 placeholders, zero effect while OFF), and do **not** use S.3385's one-pole filter for MediKids. Medicaid expansions follow CBO's multi-year take-up ramp (~55% / 85% / 100% over 3 years), not exchange rate-lock inertia.
5. **Wealth-Based Uninsured Cost (`HISIM_UN_WEALTH`, D16):**
   - *Recommendation:* **Keep OFF by default.** Adds only 0.1-0.25 pp to premium responses on real plans and requires an extra SCF imputation dependency.

---

### OD-5. Scope and Public Release Discipline (D33, D34, D62)
**Sources:** `waiting-on-you.html` Tab 1 (Decision 3); `PROGRESS_PLAN.md` D33, D34, D62.

- **Employer-side reforms (D33):** Reaffirm keeping ICHRA and ESI tax-exclusion caps **out of scope**. Without firm-level IRS/MEPS-IC microdata and plan-generosity choice (an exclusion cap works primarily through plan buy-down, not offer-drop), the model would only echo its own assumptions.
- **Public release gate (D34):** Reaffirm **no public dollar scores** until (a) for enhanced PTCs, the above-400% entrant mix is addressed or explicitly bounded, and (b) for MediKids, the four first-order biases diagnosed in Part 2 below are fixed. Publishing MediKids today as "$44B to $215B/yr" invites the fair criticism that the model cannot bound the cost of the bill within a factor of five, while publishing the $215B headline alone would get dismantled on the `delta_MCD` selection artifact and the $8,550 young-adult cost assumption.

---

## Part 2: Deep-Dive Diagnosis of MediKids (S. 5037) Scoring

### Current Baseline Numbers (Static CY2026, S. 5037 as Written, `v4` Base, ECD OFF)
From `choice_model/output/p5_medikids_stage1_results.md` and `p5_medikids_stage2_results.md`:
- **Newly eligible population:** 58.92M total under 26 (38.19M children 0-18, 35.46M modeled; 20.73M young adults 19-25, 16.90M modeled). Among newly eligible children, **98% are above 200% FPL, 68% are above 400% FPL, 85% (30.12M modeled) already have ESI, and only 7.3% (2.58M) are uninsured.**
- **Coverage gains (robust):** Uninsured under-26 falls by **-3.52M (Low/M-N) to -4.71M (Main/H)** (-1.67M to -2.50M newly eligible children; -1.84M to -3.18M young adults 19-25 vs. current law).
- **Federal Medicaid cost (not robust, 5x range):**
  - Stage 1 (0-18): **$108.5B** (`base_cell` OFF) / **$66.9B** (`base_cell` arm A) / **$70.9B** (`donor_cell` OFF) / **$9.2B** (`neutral` OFF).
  - Stage 2 increment (19-25): **$106.9B** (`base_cell`) / **$46.1B** (`donor_cell`) / **$34.8B** (`neutral`).
  - Full bill (ECD OFF): **$215.3B** (`base_cell`) / **$116.7B** (`donor_cell`) / **$43.7B** (`neutral`).
  - Net federal (after -$6.9B PTC and -$42.5B ESI tax offset in H): **$165.9B** / **$85.8B** / **$46.9B**.

Below are the **seven structural weaknesses** in these scores, ranked by dollar magnitude and vulnerability to economist scrutiny.

---

### Weakness 1 (Largest Distortion, ~$100B+ Swing): Selection-on-Reporting Explosion in `delta_MCD` Above 200% FPL

**The smoking gun in `choice_model/output/p2_deltas.csv`:**
Look at the calibrated Medicaid taste shifters (`delta_MCD`, in 2026 utility dollars per person) that `new_mcd_rule = "base_cell"` assigns to newly eligible children and young adults:

| FPL Band | Families `delta_MCD` (`a_31_50`) | Families `delta_MCD` (`a_51p`) | Singles `delta_MCD` (`a_le30`) | Families `delta_ESI` (`a_31_50`) |
|---|---:|---:|---:|---:|
| `<100%` | +$561 (n=3,722) | +$854 (n=778) | +$1,621 (n=1,340) | +$2,411 |
| `100-138%` | +$706 (n=2,033) | +$423 (n=546) | +$1,232 (n=603) | +$2,304 |
| `138-250%` | +$1,969 (n=3,518) | +$3,215 (n=821) | +$1,735 (n=539) | +$3,364 |
| `250-400%` | **+$4,345** (n=1,268) | **+$5,723** (n=362) | **+$3,138** (n=263) | +$5,397 |
| **`>400%`** | **+$5,561** (n=492) | **+$7,928** (n=193) | **+$4,061** (n=100) | +$6,452 |

**Why this happens (pure calibration artifact, not economics):**
In the base file, `medicaid_chip_elig_hisim = rules OR reports`. Below 138% FPL, `rules` is TRUE for nearly everyone, so the calibrator sees both Medicaid takers and non-takers and identifies a realistic `delta_MCD` ($561-$1,621). Above 250-400% FPL, almost *nobody* is eligible by rules. Virtually 100% of the people for whom Medicaid is available in the `f_gt400` cell are **reporters-only** (households who *already reported* Medicaid in the CPS due to mid-year income shocks, pregnancy/postpartum, medically needy spend-down, foster/adoption, or reporting error). Because nearly every available unit in `f_gt400` is *observed* on Medicaid, the logit calibrator has to crank `delta_MCD` up to **+$5,561 to +$7,928** just to overcome `delta_ESI` ($6,452-$8,597) and force ~90-100% predicted Medicaid take-up in that tiny self-selected cell!

**What this breaks in MediKids:**
When `base_cell` applies that selection-induced +$5,561 to +$7,928 shifter to 25.5M newly eligible >400% FPL children and 11.8M >200% FPL young adults, the model predicts:
- Virtually flat Medicaid-only take-up above 400% FPL (~62% vs. 61.5% in S-F <=400% FPL).
- **67% of 19-25 year-olds on a parent's ESI plan (`PAR`, marginal cost $0) dropping it for Medicaid** (4.06M of 6.05M), and **68% dropping own ESI** (5.27M -> 1.69M).
- In `p5_medikids_stage2_posthoc.md`, take-up among uninsured 19-25s actually *rises* with income, from 80.0% at 138-200% FPL to **95.0% at 400%+ FPL**!

**What health economics says:**
Empirical evidence runs in the **exact opposite direction**. Take-up of public coverage *declines* sharply with income because higher-income families face higher perceived stigma, stronger attachment to commercial provider networks, higher time costs of enrollment/redetermination, and lower marginal utility of premium savings. CBO's own AEI calibration targets show 90.2% take-up for Medicaid children vs. **48.5% for higher-income CHIP children** (`55498_AEI_presentation_2019-07.pdf` p. 27). In the CHIP expansion literature (Gruber & Simon 2008, *JHE*; Sommers et al. 2012; Kenney et al. 2012; Bansak & Raphael 2007), take-up among newly eligible children at 200-350% FPL is typically 25-45% among uninsured and far lower among ESI-covered children; pure ESI-to-Medicaid drop rates (`CO_elig`) are generally 10-30% in moderate expansions and plausibly 20-40% in a zero-premium, no-waiting-period universal expansion, *not* 56-68% at 600% FPL.

**Verdict:** `base_cell` is **not** a defensible headline for Medicaid expansions above 200% FPL. `donor_cell` (M-D: $70.9B Stage 1 / $46.1B Stage 2) is far better because `p5_donor_mcd()` (`16_scenario.R:71-80`) restricts donor support to rule-eligible children (pulling `delta_MCD` from ~138-250% FPL, ~$1,900), though even `donor_cell` still holds taste flat from 200% to 800% FPL without income decay.

---

### Weakness 2 (~$40B-$50B/yr Level Bias in Stage 2): 19-25 Year-Olds Priced at the 19-64 Adult Average ($8,550/yr)

**The bug in `choice_model/R/18_ledger.R:45-51, 150-154`:**
`ledger_member_group()` classifies newly eligible 19-25 year-olds into `adult_other` (non-ACA adults 19-64), which carries a total (federal + state) per-enrollee cost of **$8,550/yr** ($73B / 14.2M / 0.60). The Stage 2 write-up notes that the only sensitivity in hand (`aca_adult`, $11.1k) goes *higher*, calling the direction "ambiguous."

**Why this is unambiguously a massive upward bias:**
Both `adult_other` and `aca_adult` average across ages **19 to 64** (and `adult_other` includes pregnant women and medically needy adults, while `aca_adult` skews older and sicker). Healthcare spending rises steeply with age: across MEPS, NHEA age-sex tables (already in `references/`), and ACA age-rating curves (3:1 ratio from age 21 to 64), **19-25 year-olds spend roughly 45-55% of the 19-64 adult average** (~$4,000-$5,000/yr in Medicaid, slightly above or near the $4,893 child average, with female 19-25 higher than male 19-25 due to maternity).
- Pricing 12.35M newly eligible 19-25s at ~$4,800/yr instead of $8,550/yr cuts Stage 2 Medicaid cost from **$106.9B to ~$59B** in H, and from **$46.1B to ~$25B** in M-D (a **~44% reduction**!).
- Furthermore, newly eligible children (98% >200% FPL) and young adults (70% >200% FPL) are substantially healthier on average than the low-income Medicaid base, adding a secondary ~10-15% downward adjustment relative to low-income age-matched averages (partially offset by higher utilization of preventive/specialty care among higher-SES families).

---

### Weakness 3 ($42B Uncalibrated Margin + Artificial $9B Floor): Dual Coverage (`ECD1/2`) Uncalibrated and Costed at $0

**The problem in Stage 1 (`p5_medikids_stage1_results.md` §2, `18_ledger.R:173`):**
Among 30.12M newly eligible ESI children, the model splits enrollees into **Medicaid-only** (costed at $4,893) vs. **Dual ESI+Medicaid (`ECD1/2`)** (costed at **$0**):
- Under P OFF: 17.0M drop ESI -> Medicaid-only ($108.5B), 11.4M go dual ($0).
- Under P arm A (T3d): 8.6M drop ESI -> Medicaid-only ($66.9B), 17.4M go dual ($0).
- Under M-N (`neutral`): 1.9M go Medicaid-only ($9.2B), **27.6M go dual ($0)**.

**Why this breaks both ends of the range:**
1. **Zero dual cost is indefensible.** Under S. 5037 (extending EPSDT to age 26), Medicaid as payer of last resort wraps around ESI: it pays ESI deductibles, coinsurance, copays, and non-covered benefits (pediatric dental, vision, behavioral health, therapies). In a typical employer plan ($1,500-$3,000 deductible, 20% coinsurance), secondary wraparound claims plus managed-care/administrative overhead are **not $0**. Empirical T-MSIS / MACPAC / MEPS analyses of dual ESI+Medicaid children place secondary-payer Medicaid spending at roughly **20% to 35% of full Medicaid-only child spending** (about **$1,000 to $1,700/yr** on a $4,893 base).
2. **Impact on the score:** At a 25% wraparound factor ($1,223/yr):
   - P OFF adds `11.38M × $1,223 = +$13.9B` (total $122.4B).
   - P arm A adds `17.38M × $1,223 = +$21.3B` (total $88.2B; the OFF-vs-A gap shrinks from $41.6B to $34.2B).
   - M-N (`neutral`) adds `27.61M × $1,223 = +$33.8B` (jumping from **$9.2B to $43.0B**!).
   Pricing duals realistically immediately eliminates the illusory $9B floor and shrinks the Stage 1 spread from **12x** ($9B-$109B) to **~2.8x** ($43B-$122B).
3. **Uncalibrated `ECD1` (D37a):** Even on `v5a`, `ECD1` has no true behavioral calibration because `q` in `09_medicaid_adjust.R` is a uniform coin flip. Furthermore, **19-25 singles have no dual alternative at all** (`dual = 0` in Stage 2), forcing a 19-25 worker with own ESI into an artificial all-or-nothing choice.

---

### Weakness 4 (Spouse Uninsurance & Young-Adult Spillover Artifacts): Missing Employee-Plus-One (`EE+1`) Employer Tier

**The problem in `choice_model/R/08_family_utility.R:131-138`:**
Employer plans have only two tiers: `single` ($1,530 worker / $9,325 total) and `family` ($7,260 worker / $26,993 total). When minor children move to Medicaid (`EPO1/2`), a two-parent household still has `n_off = 2 >= 2`, so the model charges them the **full family contribution ($7,260)** for just two adults!

**Three direct distortions in MediKids:**
1. **+0.85M parents/adults become uninsured in Stage 1 (P OFF):** Facing $7,260 for `EPO1` vs. $1,530 for self-only `SPO1`, the policyholder drops to self-only coverage, leaving the spouse uninsured.
2. **+0.75M young-adult spillover in Stage 2 (`R19_ON`):** Because parents drop family ESI to self-only (`P_parent` falls from 0.597 to 0.405 in H; `p5_medikids_stage2_posthoc.md`), 1.13M young adults lose `PAR` and 0.75M become uninsured under the children-only provision (though this nets out under the full bill since 19-25s get Medicaid).
3. **Understated ESI wage pass-through / tax offset:** Real families moving from Family ($26,993) to Employee-Plus-Spouse (~$18,500-$19,500) save ~$7,500-$8,500 in total employer+worker premium, generating taxable wage pass-through that the two-tier model misses completely whenever parents stay on `EPO1/2`.

**Data solution:** `pick_back_up_sunday.md` (§6.3) noted KFF EHBS only publishes single and family tiers. **AHRQ's public MEPS-IC tables (Tables II.C.1/2/3 and II.D.1/2/3)** publish exact national and firm-size **Single, Employee-Plus-One, and Family** total premiums and employee contributions every year (2023-2024 available publicly). That directly solves the data blocker.

---

### Weakness 5: Frozen Employer Side & Tax-Offset Accounting Gaps

1. **Employer offers and dependent tiers are frozen (`offers$mode = "none"`):** Both `mk_family_alt` (Stage 1) and Route S (Stage 2) currently prohibit employer offer responses. Under a universal under-26 Medicaid entitlement covering 32M ESI children and 11M ESI/PAR young adults, employers will respond on two margins:
   - **Offer / dependent-contribution response:** Firms with young or family-heavy workforces have strong incentives to drop dependent coverage or raise dependent contribution shares, pushing crowd-out *up* (CBO/JCT & Cutler-Gruber channel).
   - **Employer savings on 19-25 `PAR` exits:** Currently $0 in `18_ledger.R` because family premiums are flat regardless of family size. That is roughly right when a family still has younger children or a spouse on a flat-rated family plan, but **wrong** when the 19-25 young adult was the *only* dependent on an `EE+1` plan (where the parent drops to self-only and saves ~$9,000-$10,000/yr).
2. **ESI tax-exclusion offset accounting (`18_ledger.R:210-230`):**
   - **On-budget vs. off-budget split missing:** The -$42.5B offset (H) bundles federal income tax + Medicare (on-budget) with OASDI Social Security payroll tax (off-budget, ~35-40% of the offset). CBO/JCT tables always report on-budget and off-budget revenue effects separately, and OASDI stops at the taxable wage base ($176,100 in 2025 / ~$184k in 2026), which `18_ledger.R` ignores.
   - **2025 KFF dollars in a 2026 ledger:** Understates the ESI offset by ~5-6% (`1.06` premium growth).
   - **No behavioral feedback of pass-through:** Because `esi_passthrough = FALSE` in MediKids runs, families' choices do not respond to the extra after-tax wages they receive when dropping ESI (which would slightly *increase* ESI-to-Medicaid switching, partially offset by higher MAGI).

---

### Weakness 6: Auto-Enrollment vs. Voluntary Take-Up & 10-Year Dynamic Phase-In

A static CY2026 "bill fully in effect" score is useful for mechanics, but **cannot be multiplied by 10 to approximate a CBO 10-year score**:
1. **2-year effective date delay:** S. 5037 takes effect 2 years after enactment -> **$0 in Years 1-2** of a 10-year budget window (8 years of outlays, not 10).
2. **Voluntary take-up phase-in:** CBO phases in major Medicaid expansions over ~3 years (~50-60% in Year 1 of implementation, ~80-85% in Year 2, 100% by Year 3) due to awareness, administrative ramp-up, and ESI renewal-cycle inertia.
3. **Newborn-only auto-enrollment cohort buildup (new SSA 1902(e)(4)):** Because auto-enrollment applies only at birth, by Year 10 of the window (Year 8 of implementation) only ages 0-7 (~31% of the 0-25 population) are auto-enrolled; ages 8-25 remain on voluntary enrollment. Thus the B1 steady-state sweep (+1.33M-1.56M uninsured children, +$6.5B-$7.6B/yr) is a ~19-year cohort limit, of which only ~40% materializes by Year 10.
4. **EHB opt-out legal ambiguity:** S. 5037 allows opt-out from newborn auto-enrollment only if the child has EHB-level coverage. Large-group and self-insured ERISA plans are not legally bound by ACA EHB rules; if interpreted strictly, virtually all newborn ESI children would default into dual Medicaid wraparound (making Weakness 3 even more consequential).

---

### Weakness 7: FMAP Financing, Provider Rates, and Residual Code Biases

1. **Separate-CHIP FMAP Reading (a) vs. (b) ($9.2B-$9.3B/yr swing):** Currently bracketed as an upper bound because state CHIP program types (M-CHIP vs. separate vs. combination) are not in `references/`. Exact state-level CHIP enrollment by program type is published by MACPAC/CMS and takes <1 hour to pull, narrowing that $9.3B federal-vs-state transfer sharply.
2. **State-funded coverage takeover (P2 vs. P3 vs. P1):** P2 assumes all 4.31M reporters-only children stay at regular FMAP; P3 moves only 0.089M undocumented reporters-only to 100% FMAP. In practice, ~12 states (including CA, NY, IL, WA, OR) fund state-only coverage for undocumented children using state general funds; verifying CPS coverage of those state programs against state administrative totals is needed before publishing state fiscal relief numbers.
3. **Provider payment rates & access:** CBO scores Medicaid outlays at statutory Medicaid payment rates (~60-75% of commercial). Under a universal under-26 expansion that shifts 15-35M privately insured kids and young adults into Medicaid, pediatricians and children's hospitals would face an acute revenue shock unless Congress or states raise Medicaid rates toward Medicare/commercial parity. Even if the headline score follows CBO's statutory-rate convention, a credible policy memo must include a sensitivity showing the fiscal cost of raising pediatric Medicaid rates (e.g., +15-25% = +$20B-$30B/yr on existing + new child outlays).
4. **Minor downward biases to clean up:** 2% Medicaid cost sharing left on children 0-18 and 2.84M married 19-25s (legally exempt under SSA 1916); 2.74M children + 1.57M young adults held constant (`cov_esi_out` / parent outside choice set).

---

## Part 3: Concrete Action Plan to Get Defensible MediKids Scores

Execute in three phases, ordered strictly by **reduction in error/uncertainty per unit of engineering effort**. Every empirical change stays behind a default-OFF switch with pre-registered expectations (D28).

### Phase A: High-ROI Fixes (1-2 Weeks) — Collapses the 5x Range & Removes the Largest Biases

1. **Fix 19-25 Per-Enrollee Medicaid Spending (`choice_model/R/18_ledger.R`)**
   - *Action:* Pull age-specific Medicaid/total health spending ratios (19-25 vs. 19-64) from the MEPS/NHEA age-sex tables already in `references/` and `base_file/R/08_health_spending.R` (cross-checked against MACPAC MACStats Exhibit 14 / CMS Medicaid actuarial reports). Replace the uniform `adult_other` ($8,550) rate for 19-25s with an age-adjusted 19-25 rate (~$4,500-$5,000/yr, split or blended by sex for maternity), plus a 10-15% healthy-marginal-enrollee sensitivity for >200% FPL.
   - *Expected impact:* Cuts Stage 2 Medicaid cost by **~$40B-$50B/yr (H) / ~$20B/yr (M-D)**. Immediately removes the single most glaring level error in Stage 2.

2. **Pre-Register an Empirically Anchored High-Income Medicaid Taste Rule (`choice_model/R/16_scenario.R`, `20_kids_switch.R`)**
   - *Action:* Retire `base_cell` as the MediKids headline (keep it only as an explicit "unadjusted extrapolation" appendix line, explaining the `p2_deltas.csv` reporters-only selection mechanism). Implement and pre-register a new `new_mcd_rule = "anchored_decay"` (with `donor_cell` as the upper bound and a literature-grounded lower bound):
     - Anchor `delta_MCD` at 138-250% FPL using `donor_cell` (rule-eligible children/CHIP support, ~$1,900 for families / ~$1,700 for singles).
     - Apply a transparent, pre-registered income-decay schedule above 250% FPL anchored to empirical CHIP/Medicaid take-up gradients (CBO AEI 48.5% CHIP take-up; Gruber & Simon 2008 / Kenney et al. 2012; targeting ~35-50% uninsured take-up and ~20-35% `CO_elig` at 200-400% FPL, declining further above 400% FPL, and eliminating the absurd 67% `PAR` -> `MCD` drop at $0 marginal cost).
   - *Expected impact:* Eliminates the +$5,561-$7,928 selection artifact; narrows the plausible full-bill static Medicaid cost from **$44B-$215B** to roughly **$75B-$135B/yr**.

3. **Price Dual Wraparound Coverage (`ECD1/2`) from Secondary-Payer Data (`choice_model/R/18_ledger.R`)**
   - *Action:* Pull empirical Medicaid secondary-payer (TPL) spending per dual ESI+Medicaid child from MACPAC / T-MSIS / MEPS (expect ~20-35% of full Medicaid-only child cost, ~$1,000-$1,700/yr). Add a `dual_cost_share` parameter (default `0` for legacy identity; headline `0.25` with `[0.15, 0.35]` bracket) to `ledger_medicaid()` and `ledger_fmap100()`.
   - *Expected impact:* Turns the Stage 1 low end from an artificial $9.2B floor into a real ~$35B-$45B estimate, and reduces the model's sensitivity to the uncalibrated `ECD1` switch-vs-dual margin.

4. **Ledger Accounting Hygiene (`choice_model/R/18_ledger.R`)**
   - *Action:* (a) Split the ESI tax-exclusion offset into **on-budget** (income tax + HI Medicare) and **off-budget** (OASDI payroll tax, capped at the SS taxable wage base); (b) inflate `LEDGER_KFF` 2025 premiums to 2026 (`×1.06`) to match T2a; (c) pull CMS/MACPAC state CHIP program types (M-CHIP vs. separate vs. combo) to replace the coarse $9.3B Reading (a)/(b) upper bound with an actual state-weighted separate-CHIP estimate; (d) zero out the 2% Medicaid cost sharing for children 0-18 and married 19-25s in MediKids runs.

### Phase B: Structural Fixes Before Public Release (2-4 Weeks)

5. **Add Employee-Plus-One (`EE+1`) Employer Pricing Tier (`08_family_utility.R`, `18_esi_contrib.R`, `18_ledger.R`)**
   - *Action:* Download public **AHRQ MEPS-IC** Tables II.C/II.D (Single, Employee-Plus-One, Family total premiums and worker contributions by firm size). Update `fm_premiums()` and `ledger_esi_base()` so `n_esi == 2` uses `EE+1` and `n_esi >= 3` uses `Family`. Recalibrate base family shifters and run the full gate chain.
   - *Expected impact:* Eliminates the +0.85M spouse uninsurance artifact in Stage 1, eliminates the +0.75M young-adult spillover artifact in Stage 2, and captures real Family -> `EE+1` premium savings and tax offsets.

6. **Consolidate Base File `v5` (`v5a` + D39) & Add Dual Option for 19-25 Singles**
   - *Action:* Ship consolidated `asec2026_persons_v5.rds` (`dual_draw = "hiu"`, D39a non-HISIM2 population held fixed, D39b CBO category labels). Condition `q` in `09_medicaid_adjust.R` on income/eligibility correlates if data support it, and run a 3-5 seed check on the final MediKids headline. Add a `DUAL` (own ESI + Medicaid) alternative for 19-25 singles in `21_nondep_par.R` so Stage 1 and Stage 2 treat ESI wraparound symmetrically.

7. **Wire Employer Offer Response & `2021` Log-Utility Sensitivity**
   - *Action:* Allow `score_policy()` to run the `p4` employer preset (`T2a + T2c firm_avg + T2d`) alongside `mk_family_alt` and `sg_par` so employer offer drops and dependent-tier pressure are captured. Run a targeted `utility_form = "2021"` (expected log utility) sensitivity on MediKids (offers off) to verify how much high-income crowd-out depends on linear-in-dollars utility.

### Phase C: 10-Year CBO-Style Budget Window & External Review (2-3 Weeks)

8. **Build the 10-Year MediKids Budget Score (FY2027-2036)**
   - *Action:* Extend `13_projection.R` / `13b_projection_fast.R` to lift the fail-closed guards for `p4` switches and `p5_medikids`. Model the exact statutory timeline:
     - Years 1-2: $0 (2-year effective date delay).
     - Years 3-5: Voluntary take-up ramp (~55% / 85% / 100%, matching CBO's Medicaid expansion ramp).
     - Years 3-10: Cohort-by-cohort newborn auto-enrollment buildup (ages 0 through `t - 2`), tracking both newly insured and ESI-dual wraparound cohorts.
     - Output a full CBO/JCT-style 10-year fiscal-year table: Federal Medicaid outlays, PTC outlays/revenues, on-budget vs. off-budget ESI tax offsets, state fiscal impact, and a provider-rate-parity sensitivity memo.

9. **Human Statutory Audit & External Review (Phase 5 Gate)**
   - *Action:* Before any public release (D34), have a health-policy lawyer or senior analyst verify four statutory points in S. 5037 (IRC 36B(c)(2)(D) non-enrollment PTC rule, 1905(ll) separate-CHIP FMAP reading, 1902(e)(4) EHB opt-out for self-insured ERISA plans, and effective-date interactions), and commission one external health economist review of the finished Phase A-C MediKids score.

---

## Wave 2 MediKids Phase A Results

**Executed:** 2026-12-01 (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medikids_phase_a.R`, elapsed 460.0 s on `asec2026_persons_v4.rds`, leveraging the Wave 2A `06_gnl.R` speedup).  
**Curated outputs:** `results/medikids_2026-11/phase_a/p5_medikids_phase_a_summary.csv` and `results/medikids_2026-11/phase_a/p5_medikids_phase_a_results.md`.  
**Code changes (all behind default-OFF switches, OFF path verified bit-identical by `test_params.R`, `test_ledger.R`, and `test_p5_fmap100.R`):**
- `choice_model/R/00_params.R`: added `ledger_age_19_25_ratio` (default `NA_real_`), `ledger_dual_cost_share` (default `0`), `ledger_esi_budget_split` (default `FALSE`), `ledger_chip_reading` (default `"a"`), `new_mcd_decay_fpl0` (default `200`), and `new_mcd_decay_rate` (default `0.50`).
- `choice_model/R/18_ledger.R`: implemented 19-25 age-adjusted Medicaid pricing (`LEDGER_AGE_19_25_RATIO_MEPS = 0.5437`, empirical MEPS `hs_mean` ratio $7,863 / $14,464 in `asec2026_persons_v4.rds`), dual `ECD1/2` wraparound pricing (`ledger_member_dual_prob()` in both `ledger_medicaid()` and 100%-FMAP `ledger_fmap100()`), JCT-style on-budget vs. off-budget ESI tax-exclusion split with $184,500 OASDI wage cap (`ledger_tax_rate_split()`), and 51-jurisdiction state separate-CHIP share (`LEDGER_CHIP_SEP_SHARE`, `chip_reading = "state"`).
- `choice_model/R/16_scenario.R`: added `new_mcd_rule = "anchored_decay"` via `p5_anchored_decay_delta()` (clean <=200% FPL cells; above 200% FPL anchors to clean rule-eligible `f_138_250` cell and decays by `exp(-rate * (fpl - 200) / 100)`).

### Side-by-Side Comparison: Old vs. Phase A (Static CY2026, S. 5037 as Written, Offers OFF)

Units: millions of persons (M), billions of 2026 dollars per year ($B, deficit-increasing positive). Note: `Old_*` ESI offsets reflect the Wave 1 `18_ledger.R` fix inflating KFF 2025 premiums to 2026 dollars (`x1.06`, raising the Stage 1 `Old_base_cell` offset from -$33.3B to -$35.3B).

| Stage | Arm | dUN (M) | dMCD-only (M) | dDual (M) | dESI (M) | Fed MCD ($B) | PTC ($B) | ESI Offset ($B) | On-Bdg ESI ($B) | Off-Bdg ESI ($B) | Net Fed ($B) | On-Bdg Net ($B) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Stage 1 (0-18)** | `Old_base_cell` | -1.54 | +22.21 | +11.33 | -17.97 | **108.5** | -3.0 | -35.3 | -- | -- | **70.2** | -- |
| Stage 1 (0-18) | `Old_donor_cell` | -1.69 | +14.50 | +18.10 | -10.00 | 70.9 | -2.6 | -22.1 | -- | -- | 46.2 | -- |
| Stage 1 (0-18) | `Old_neutral` | -1.60 | +1.83 | +27.70 | +1.81 | 9.2 | +0.6 | +8.5 | -- | -- | 18.3 | -- |
| Stage 1 (0-18) | `Old_neutral_dual25` | -1.60 | +1.83 | +27.70 | +1.81 | 47.5 | +0.6 | +8.4 | +5.6 | +2.8 | 56.6 | 53.7 |
| **Stage 1 (0-18)** | **`PhaseA_main_dual25`** | **-1.88** | **+3.75** | **+26.73** | **+0.64** | **55.7** | **-0.7** | **+5.2** | **+3.7** | **+1.5** | **60.1** | **58.7** |
| Stage 1 (0-18) | `PhaseA_dual15` | -1.88 | +3.75 | +26.73 | +0.64 | 42.5 | -0.7 | +5.2 | +3.7 | +1.5 | 46.9 | 45.5 |
| Stage 1 (0-18) | `PhaseA_dual35` | -1.88 | +3.75 | +26.73 | +0.64 | 68.9 | -0.7 | +5.2 | +3.7 | +1.5 | 73.3 | 71.9 |
| Stage 1 (0-18) | `PhaseA_decay025` | -1.92 | +4.33 | +26.41 | +0.26 | 58.2 | -1.2 | +4.0 | +3.0 | +1.0 | 60.9 | 59.9 |
| Stage 1 (0-18) | `PhaseA_decay075` | -1.85 | +3.41 | +26.91 | +0.87 | 54.3 | -0.4 | +5.8 | +4.1 | +1.8 | 59.7 | 57.9 |
| **Full Bill (0-25)** | `Old_base_cell` | -4.68 | +34.89 | +11.14 | -21.57 | **215.7** | -7.3 | -45.0 | -- | -- | **163.4** | -- |
| Full Bill (0-25) | `Old_base_age1925_only` | -4.68 | +34.89 | +11.14 | -21.57 | 171.7 | -7.3 | -44.4 | -29.9 | -14.6 | 119.9 | 134.5 |
| Full Bill (0-25) | `Old_donor_cell` | -3.56 | +20.18 | +17.88 | -11.66 | 117.7 | -6.4 | -26.6 | -- | -- | 84.7 | -- |
| Full Bill (0-25) | `Old_donor_phaseA_ledger` | -3.56 | +20.18 | +17.88 | -11.66 | 123.6 | -6.4 | -26.4 | -17.2 | -9.2 | 90.9 | 100.1 |
| Full Bill (0-25) | `Old_neutral` | -2.96 | +6.68 | +27.53 | +1.01 | 47.5 | -6.6 | +6.4 | -- | -- | 47.3 | -- |
| **Full Bill (0-25)** | **`PhaseA_main_dual25`** | **-4.44** | **+11.52** | **+26.54** | **-1.16** | **91.6** | **-7.2** | **+0.5** | **+1.1** | **-0.6** | **85.0** | **85.5** |
| Full Bill (0-25) | `PhaseA_dual15` | -4.44 | +11.52 | +26.54 | -1.16 | 78.5 | -7.2 | +0.5 | +1.1 | -0.6 | 71.8 | 72.4 |
| Full Bill (0-25) | `PhaseA_dual35` | -4.44 | +11.52 | +26.54 | -1.16 | 104.7 | -7.2 | +0.5 | +1.1 | -0.6 | 98.1 | 98.6 |

### Key Takeaways & Honest Surprises

1. **The 5x-12x cost spread collapses into a tight, defensible band:**
   - **Full Bill (0-25):** Federal Medicaid outlays move from the old **$47.5B-$215.7B/yr** (4.5x spread) to **$91.6B/yr** under `PhaseA_main_dual25` (bracket **$78.5B-$104.7B** across 15-35% dual wraparound; **$123.6B** under `Old_donor_phaseA_ledger`). Net federal cost converges tightly to **$85.0B/yr** (`$71.8B-$98.1B` dual bracket; `$90.9B` under `Old_donor_phaseA_ledger`, **$85.5B-$100.1B on-budget**).
   - **Stage 1 (0-18):** Federal Medicaid outlays move from **$9.2B-$108.5B/yr** (12x spread) to **$55.7B/yr** (`$42.5B-$68.9B` across 15-35% dual wraparound), and are remarkably insensitive to the decay rate (`$54.3B-$58.2B` across `rate = 0.25..0.75`).
   - **Coverage gains hold up:** Full-bill uninsured falls **-4.44M** under `PhaseA_main` (nearly matching `Old_base_cell` -4.68M and exceeding `Old_donor_cell` -3.56M) because `anchored_decay` preserves clean Medicaid tastes below 200% FPL while stripping out the reporters-only selection explosion above 200% FPL.
2. **Each Phase A channel matches its predicted magnitude:**
   - **19-25 age adjustment (`0.5437`) + state CHIP + OASDI cap (`Old_base_age1925_only`):** Cuts `Old_base_cell` Federal Medicaid by **-$44.1B/yr** ($215.7B -> $171.7B, netting ~-$48.3B from 19-25 age pricing and ~+$4.2B from state separate-CHIP federalization). Splitting the -$44.4B ESI offset reveals **-$14.6B (33%) is off-budget OASDI**, raising on-budget net cost from $119.9B to $134.5B.
   - **Dual wraparound pricing (`0.25`):** Lifts `Old_neutral` Stage 1 Medicaid from $9.2B to **$47.5B (+$38.4B/yr)**, eliminating the artificial $9B floor.
3. **Honest surprise flagged — `ECD1` dual dominance under `anchored_decay` (`dESI = +0.64M` in Stage 1):**
   - Under Stage 1 `PhaseA_main_dual25`, `dMCD_only` is only `+3.75M` while `dDual` is `+26.73M`, and `dESI` flips slightly **positive (+0.64M)** (causing a +$5.2B ESI tax *revenue loss* rather than a gain).
   - **Mechanism:** In `08_family_utility.R`, `ECD1` assigns cover `"D"` children type `ESI` in the shifter (carrying the high-income `delta_ESI` of +$6,452 to +$8,597) while giving them free Medicaid secondary coverage. Once `anchored_decay` lowers high-income `delta_MCD` to realistic levels ($266-$724 above 400% FPL), `ECD1` dominates `EPO1` (Medicaid-only children) by $5.5k-$8.0k per child, pulling marginal uninsured/nongroup families *into* `ECD1` and keeping almost all ESI kids dual rather than Medicaid-only.
   - **Implication for Phase B:** Although net federal cost is now remarkably stable across `PhaseA_main` ($85.0B) and `Old_donor_phaseA_ledger` ($90.9B) because dual wraparound pricing offsets lower Medicaid-only switching, **resolving `ECD1` calibration (D37a/D37b) and adding the MEPS-IC `EE+1` tier remain essential before publishing a MediKids ESI crowd-out decomposition.**

---

## Wave 3 MediKids Phase B Results

**Executed:** `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medikids_phase_b.R`, 387.5 s, exit 0, `asec2026_persons_v4.rds`. Curated copies: `results/medikids_2026-11/phase_b/`. Same units as Phase A (M persons, 2026 $B/yr, deficit-increasing positive; static CY2026, offers OFF unless noted).

**Phase B switches (all default OFF; `test_params.R`, `test_core.R`, `test_ledger.R` pass):**
- `esi_ee1_tier = TRUE`: employee-plus-one ESI tier. n=2 pays 0.70 x family (worker contribution and total premium). The 0.70 ratio is my assumption from MEPS-IC patterns, not a figure read from a file in `references/`; verify against AHRQ MEPS-IC Tables II.C/II.D before publishing.
- `ecd_cal_mode = "target"`: one scalar dual shifter `g_dual` on ECD1/ECD2, solved so base predicted dual-child mass equals 1.51M. Solved `g_dual = -$828.5` per dual child.

### Side by side (selected arms)

| Stage | Arm | dUN | dMCD-only | dDual | dESI | Fed MCD | PTC | ESI offset | Net fed |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Stage 1 | Old `base_cell` | -1.54 | +22.21 | +11.33 | -17.97 | 108.5 | -3.0 | -35.3 | 70.2 |
| Stage 1 | Phase A main (dual 25%) | -1.88 | +3.75 | +26.73 | +0.64 | 55.7 | -0.7 | +5.2 | 60.1 |
| Stage 1 | Phase B, EE+1 only | -2.00 | +3.77 | +26.71 | +0.72 | 55.8 | -0.9 | +2.9 | 57.7 |
| Stage 1 | **Phase B main (anchored_decay, dual 25%)** | -1.75 | +4.27 | **+12.31** | **-0.19** | **40.4** | -0.7 | +0.6 | **40.3** |
| Stage 1 | Phase B dual 15% / 35% | -1.75 | +4.27 | +12.31 | -0.19 | 34.4 / 46.5 | -0.7 | +0.6 | 34.3 / 46.4 |
| Stage 1 | Phase B `donor_cell` (dual 25%) | -1.65 | +14.93 | +6.59 | -10.77 | 85.4 | -3.0 | -22.8 | 59.6 |
| Stage 1 | Phase B + permanent offers (mBk OFF) | -1.41 | +4.86 | +12.31 | -0.18 | 43.3 | -3.4 | +0.6 | 40.4 |
| Full bill | Old `base_cell` | -4.68 | +34.89 | +11.14 | -21.57 | 215.7 | -7.3 | -45.0 | 163.4 |
| Full bill | Phase A main | -4.44 | +11.52 | +26.54 | -1.16 | 91.6 | -7.2 | +0.5 | 85.0 |
| Full bill | **Phase B main (dual 25%)** | -4.24 | +12.11 | **+12.20** | -1.89 | **76.8** | -7.9 | -3.7 | **65.2** |
| Full bill | Phase B dual 15% / 35% | -4.24 | +12.11 | +12.20 | -1.89 | 70.8 / 82.8 | -7.9 | -3.7 | 59.2 / 71.2 |
| Full bill | Phase B `donor_cell` (dual 25%) | -3.50 | +20.46 | +6.48 | -12.26 | 111.0 | -7.5 | -26.8 | 76.7 |

### Did Phase B fix the Phase A surprises?

1. **ECD1 dual dominance: mostly yes.** Stage 1 dual children fall from +26.7M to +12.3M once the dual shifter is anchored to the 1.51M base target. Cost falls with it (Fed Medicaid $55.7B to $40.4B) because fewer children sit in the costed dual state. The two drivers separate cleanly: EE+1 alone leaves dual at +26.7M (dual dominance is not a pricing-tier artifact); the dual shifter does the work.
2. **Stage 1 ESI flip (+0.64M): resolved.** dESI is -0.19M, the expected sign, though small. The ESI offset collapses to +$0.6B (nearly no tax-exclusion change), which is itself a warning: under `anchored_decay`, ESI-to-Medicaid-only switching is now near zero (+4.3M Medicaid-only against a 30M ESI base), so the model implies very little crowd-out of employer coverage, mostly dual enrollment.
3. **Adult uninsurance spillover: not verified.** The runner tried to compute 19+ uninsured via `p5_age_coverage()` but the value is not reported in the output table, and I did not rerun. Stage 1 dUN improves from -1.88M (Phase A) to -2.00M with EE+1 alone, which is consistent with fewer spouses falling out of coverage, but that is an inference. Run a family-member decomposition before claiming the +0.85M artifact is gone.

### Caveats and surprises (flagged, not smoothed)

- **The dual count depends on one assumption.** 12.3M dual children against a 1.51M CPS-reported base means the scenario still makes dual coverage the dominant response for ESI-covered kids. That follows from the free secondary coverage in S. 5037 and the negative `g_dual`, but `g_dual = -$828.5` is calibrated to an imputed base dual count (v4 coin-flip imputation, +/-$2.7B seed noise), not observed behavior. Treat the dual share as an assumption bracketed by dual cost share 15-35%, not an estimate.
- **Taste rule still dominates.** `donor_cell` under Phase B gives $85.4B Stage 1 and $111.0B full bill, versus $40.4B and $76.8B under `anchored_decay`. `anchored_decay` is a pre-committed decay shape (anchor `f_138_250`, rate 0.50 per 100% FPL), not an empirically estimated take-up gradient. Rate sensitivity (0.25 to 0.75) in Phase A moved Stage 1 by only about $4B, but the choice of anchor cell was not varied.
- **Defensible range now:** full-bill federal Medicaid $77B to $111B per year (anchored_decay to donor_cell, dual 25%), net federal $65B to $77B; adding the dual bracket widens the anchored arm to $71B to $83B federal. This is a static CY2026 number, not a 10-year score, and not pre-registered (Phase A and B are post-hoc under D28; they need a dated pre-registration addendum before anyone cites them).
- **Employer-offer arm** is not comparable to the mBk arms (score_policy refuses mBk with offers). It shows PTC -$3.4B versus -$0.7B and Fed MCD $43.3B versus $40.4B: offer drops move some families to marketplace credits.
- **Not run:** seed-noise rerun on Phase B, the `penalty` ECD mode, and any held-out comparison. `base_file` v5 (household-coherent dual draw) was not used.

## Wave 4 MediKids Phase B Closure

Run: `run_medikids_phase_b.R`, 578.6 s, exit 0 (now with a Phase A rerun arm and age-band deltas from `p5_age_coverage()`). Outputs: `results/medikids_2026-11/phase_b_wave4/`; Wave 3 outputs left unchanged in `phase_b/` for comparison.

**1. EE+1 ratio verified.** AHRQ MEPS-IC 2025, private sector, United States (Series I tables I.C/I.E/I.D): employee-plus-one / family is **0.653** for the employee contribution (4,776 / 7,314) and **0.681** for the total premium (17,901 / 26,281); 2024 and 2023 give 0.652 / 0.690 and 0.649 / 0.674. Wave 3's 0.70 overstated the contribution ratio by about 7%. `esi_ee1_contrib_ratio` and `esi_ee1_prem_ratio` now default to 0.653 and 0.681 (they apply only when `esi_ee1_tier = TRUE`; the OFF path is unchanged). Source table: `choice_model/data/meps_ic_ee1_ratios.csv`. KFF EHBS publishes no employee-plus-one tier.

| Arm | Wave 3 (0.70) | Wave 4 (MEPS-IC) |
|---|---:|---:|
| Stage 1 Phase B main: Fed MCD / net / dESI | $40.4B / $40.3B / -0.19M | $40.6B / $40.2B / -0.25M |
| Full bill Phase B main: Fed MCD / net / dUN | $76.8B / $65.2B / -4.24M | $77.1B / $65.0B / -4.23M |
| `g_dual` | -$828.5 | -$829.8 |

The verified ratios move headline numbers by less than $0.5B.

**2. Adult (19+) uninsured spillover: not eliminated.** Modeled persons, esi_priority, each arm against its own baseline (19+ means 19-64; 65+ are not modeled):

| Stage 1 arm | dUN 0-18 | dUN 19-25 | dUN 26-64 | dUN 19+ | dESI 19+ |
|---|---:|---:|---:|---:|---:|
| Phase A main (rerun; reproduces the Phase A row exactly) | -2.12 | 0.00 | +0.24 | +0.24 | +0.07 |
| Phase B, EE+1 only | -2.24 | 0.00 | +0.21 | +0.21 | +0.11 |
| Phase B main (EE+1 + ECD target) | -2.03 | +0.01 | +0.26 | +0.27 | -0.01 |
| Phase B `donor_cell` | -2.52 | +0.01 | +0.82 | +0.83 | -0.77 |
| Phase B permanent offers | -1.94 | 0.00 | +0.52 | +0.53 | -0.04 |

EE+1 trims the Stage 1 adult rise by 0.03M (0.24M to 0.21M). With the ECD target it is +0.27M, almost all parents aged 26-64. The spillover is real in the model under every arm: once the children move to Medicaid, some parents drop the family plan and do not replace it. It roughly triples under `donor_cell` and doubles with employer-offer drops. Full bill: 19+ uninsured -2.29M (19-25 -2.81M, 26-64 +0.53M).

**3. D28 addendum filed:** `docs/research/preregistrations/p5_medikids_phase_ab_addendum_2026-12-02.md` (Phase A and B are post-hoc; mechanisms, parameter sources, what remains unverified).
