# PROMPT 0.5 Stage 1: Proposed official test records

**Approved and registered prior to Stage 2A, December 30, 2026.** Status: **REGISTERED / FROZEN**. No official test was run prior to freezing this document in version control.

## Shared manifest, conventions, and result schema

- **Frozen reference model:** Commit `15ba1d8f1cb3af2820b9e362a46ef29a3122ef1a` (v0.4.4, `data-v2`, `choice_model/settings.R` SHA-256 `56bac5a094764d07f74904804d39ec1558955d21b74f785ad7bc82cdbaae9983`). Full input hashes and software versions live in [v05_stage1_feasibility.md](v05_stage1_feasibility.md) Section 2.
- **Post-exposure disclosure:** Outcomes for `T1A`, `T4`, `T5`, `T6A`, `T6B`, and `T6C` were seen prior to 0.5. Any newly proposed 0.5 threshold or diagnostic flag is explicitly labeled **`post-result`** and never recast as a blind test.
- **Comparability gate:** Preserve original historical grades (`tier2_backcasts_decisions.md` and v0.4.4 `backcasts.csv`) in their own column. First judge **comparability** (`matched`, `partially comparable`, `not comparable`, `inconclusive`, `unavailable`). Only **`matched`, informative** tests receive new `strong` / `reasonable` / `material miss` grades. Wide intervals cannot earn `strong` or `reasonable`.
- **Boundary and denominator rules:** All interval endpoints are inclusive (`[a, b]`). Signed difference is always **`PROMPT minus benchmark`**. Zero or near-zero denominators (`< 0.05M` weighted or `< 30` unweighted records) withhold relative percent errors and report counts/pp only.
- **Common `Result` schema (populated in Stage 2A for every row):** `test_id`, `metric`, `prediction`, `comparison_value`, `signed_diff`, `uncertainty_or_sensitivity`, `prior_exposure`, `historical_grade`, `comparability`, `assessment_05`, `exclusions_and_support`, `limitations`, `affected_claims`, `input_hashes_verified`, `reproducible_command`, and `amendments`.

---

## T1A: Expiration of enhanced credits in 2026 (endogenous premiums)

- **Question:** ID `T1A`. Episode: Jan 1, 2026 expiration of ARPA/IRA enhanced PTCs (reversion from 0%-8.5% no-cliff schedule to 2026 current law 2.10%-9.96% with 400% cliff). Baseline = 2025 base calibrated under `schedules$enhanced` (`affordability_pct = 9.02%`, PY2025 plans/prices); counterfactual = `schedules$current_law_2026`, fixed offers, endogenous silver-loaded premiums. Estimand: `100 * (scenario / baseline - 1)` (negative = loss). Observed 2026 changes are **not** identified causal effects of ePTC expiration alone (they bundle program-integrity removals, OBBBA §71302, HSA/catastrophic changes, and state backfills).
- **Population:** Modeled under-65 US civilian noninstitutionalized population (50 states + DC), raw 2025 CPS weights (`MARSUPWT / 100`), no CBO reweighting, no Medicaid undercount adjustment. Income: CMS-mapped `fpl_proj_mkt` for Marketplace enrollees (assigned at HIU level), 2024 annual MAGI FPL otherwise, on **2024 HHS poverty guideline** (`pov_guideline_year = 2024L`). Denominator: `16.90M` modeled MKT (`18.10M` MKT+OFF) vs `21.78M` CMS Feb 2025 all-age paid (full mutually exclusive bridge in `v05_stage1_feasibility.md` §3). `<100%` FPL (`N = 104` observed) remains in aggregate totals; only its standalone subgroup grade is withheld.
- **Measurement:**
  1. June `MKT + OFF`: KFF / Mark Farrah `25.2M` to `20.5M` (`-18.65%` rounded counts; KFF headline `-18%`; full 1.5M removal add-back `22.0 / 25.2 - 1 = -12.70%`).
  2. Feb paid `MKT`: CMS Monthly Effectuated (2026-05-05) `21,776,626` to `19,169,147` (`-11.97%`; archived rounded `-11.93%`).
  3. CMS OEP selections by income (national `Total`/`All` rows, not paid): `<=400%` `-3.62%` (`<100%` `-44.47%`, `100-250%` `-3.09%`, `250-300%` `-7.48%`, `300-400%` `+7.42%`), `>400%` known `-34.67%` (Families USA `-34.7%`), `>400%` incl. `FPL_OTHR` `-15.73%`.
  - Timing mismatch: static annual equilibrium vs point-in-time Feb/June/OEP snapshots; 2025 coverage-year price basis (`esi_prem_growth_2026 = 1`).
- **Design:** Pinned 2025 RDS pair (`a6df60a5...`, `48724019...`), PY2025 staged tiers/designs, `backcasts.R`, fixed offers, endogenous premiums. **Prior exposure:** Previously seen (v0.4.4 `backcasts.csv` and protocol income splits). Cross-reference December 11, 2026 `pov_guideline_year` Addendum 1 (`tier2_backcasts_decisions.md`) and report pre-fix vs corrected figures side by side in the historical record.
- **Decision:**
  - **Historical grades preserved:** June `MKT+OFF` `pass` (flagged **weak pass**, `-21.5%` vs `[-22%, -10%]`, archived `-18.0%`); Feb paid `MKT` `diagnostic`; `>400%` `MKT` `fail` (`-30.9%` vs `[-55%, -35%]`, archived `-34.7%`).
  - **0.5 comparability & assessment (`post-result`):** Mark June `MKT+OFF`, Feb paid `MKT`, and all OEP income rows **`partially comparable` (no new binary grade)** because ages differ, measurement months differ, up to 1.5M unmodeled integrity removals confound June (`-18.7%` to `-12.7%` reference range), and CMS income splits are selections with `+18.2%` `FPL_OTHR` growth.
  - **Mandatory diagnostic flags (`post-result`):**
    1. Report June `MKT+OFF` against the **range `-18.7%` to `-12.7%`** (not `-18.0%` alone) and flag February paid `MKT` (`-23.1%` vs `-11.97%`, an `11.1 pp` gap) as a **material diagnostic discrepancy** right beside June so the June weak pass cannot stand alone.
    2. For `<=400%` FPL (`-21.8%` vs `-3.62%` OEP), show the rough allocation sensitivity explicitly: applying the 2025 paid-to-selected ratio (`21.777M / 24.320M = 0.8954`) to 2026 selections (`23.131M`) implies `20.712M` expected paid vs `19.169M` observed, a `1.543M` excess-drop residual (aggregate data cannot isolate nonpayment alone). Assigning all `1.543M` to `<=400%` adds `7.09 pp` on the `21.770M` OEP denominator (giving `-10.7%`) or `7.91 pp` on a `~19.5M` paid denominator (giving `-11.5%`). Flag any model drop worse than `-17%` (>5 pp beyond `-12%`; `post-result` diagnostic cutoff) as a **material diagnostic discrepancy** triggering Stage 3 sensitivity analysis.
    3. Secondary diagnostics: sub-bins (`<100%`, `100-250%`, `250-300%`, `300-400%`), `>400%` known vs incl. `FPL_OTHR`, `>400%` `MKT+OFF`, HC.gov vs SBM platform splits, metal/CSR shares (confounded), and solved benchmark premium change.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T1B: Expiration of enhanced credits in 2026 conditional on observed 2026 price proxies

- **Question:** ID `T1B`. `T1A`-relative conditional price-proxy experiment: holds the `T1A` 2025 population, shifters, eligibility, fixed offers, and `schedules$current_law_2026` identical, and replaces `T1A`'s solved equilibrium premiums with observed 2026 gross price proxies in four sequential steps. Cannot identify a pure demand error (realized 2026 quotes also embed medical inflation, risk margins, and non-ePTC shocks).
- **Population:** Identical to `T1A` (`asec2025_persons_v6.rds`, 2024 incomes/taxes/guidelines, 2025 health spending/ESI contributions).
- **Measurement:** Same enrollment outcomes as `T1A`, plus step-by-step signed shifts (`T1B-k minus T1B-(k-1)`, pp) and remaining gap to external benchmarks. Observed 2026 prices deflated to 2025 coverage-year dollars via BLS CPI-U `CUUR0000SA0` **2026 Jan-Oct mean (`332.7694`) / 2025 annual M13 (`321.943`) = `1.03362831`** (sensitivity at `LIT_CPI_2026H1 / 321.943 = 1.02727553`; preserves `T1A`'s one-year income lag and statutory FPL ratios).
- **Design:**
  - **Observed price sources:**
    - 30 matched HealthCare.gov states (**zero enrollment weights**): CMS Rate PUF `bench21_monthly` ratio (2026/2025) and CMS PUF 2026 `ratio_B`, `ratio_G`.
    - 21 remaining states including Illinois (**KFF county plan-selection weight year unconfirmed**): KFF local CSV (`04ac7e20...`) 2026/2025 `Average Benchmark Premium` ratio and 2026 `Lowest-Cost Bronze / Benchmark`, `Lowest-Cost Gold / Benchmark` ratios. Document county-weighted age-40 KFF vs unweighted rating-area age-21 PUF aggregation difference, and report a separate 30-state matched-CMS subset where verified zero outcome weights are required. Fail loudly if KFF CSV is absent; never silently substitute CMS averages.
    - Sensitivities: 51-state KFF-only, and PolicyEngine `pe_slcsp_tu` state ratios (flagged for 2026 rating-area geography break).
  - **Mechanics:** Keep the PY2025 benchmark as the scaling base; scale `bench_own` (singles) and `base21` (families) on all tiers on and off exchange by each state's factor; recompute PTCs, tier caps, and CSR eligibility endogenously under `schedules$current_law_2026`.
  - **Four sequential arms:**
    1. `T1B-1` (National real benchmark level): single 2025-OEP-selection-weighted mean of the 51 state benchmark relatives divided by `1.03362831` (**`1.221633`**; never pools age-21 and age-40 dollar levels); retains each state's `2025 tier_ratio * (phi_t / phi_S)` from `T1A` and PY2025 designs.
    2. `T1B-2` (State real benchmarks): 51 state `g_s_real` factors; retains `2025 tier_ratio * (phi_t / phi_S)` from `T1A` and PY2025 designs.
    3. `T1B-3` (Observed 2026 relative tier ratios): replaces the whole `2025 tier_ratio * (phi_t / phi_S)` product with observed 2026 state Bronze/Silver and Gold/Silver ratios (30 CMS + 21 KFF; note source change in the 21 KFF states); PY2025 designs held fixed.
    4. `T1B-4` (Realized PY2026 plan designs, secondary conditioned arm): swaps in CPI-deflated PY2026 designs (`D / 1.03362831`, `M / 1.03362831`, `c1` unchanged) and recomputes OOP moments separately, disclosing 2026 enrollment-weighted deductible conditioning.
  - **Prior exposure:** New simulation (2026 outcomes already known). Offers fixed; premiums exogenous/conditional.
- **Decision:** **Ungraded conditional diagnostic** (`conditional_price_diagnostic`). Report signed shifts for all four steps (`T1B-1` through `T1B-4`), remaining gaps to June `MKT+OFF`, Feb `MKT`, `<=400%`, and `>400%`, and a state-level CMS vs KFF vs PolicyEngine price-growth audit table.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T2: Three-run bridge from historical expiration to the 2026 permanent-extension score

- **Question:** ID `T2`. Bridges `T1A` to the citable 2026 permanent-extension score across three arms aligned to `enhanced minus current-law`:
  1. **Run 1 (`2025_rev_fixed`):** `T1A` reversed (`enhanced - expired`, denominator = expired-credits enrollment), 2025 base, fixed offers.
  2. **Run 2 (`2026_ext_fixed`):** 2026 permanent enhanced credits on 2026 base, **fixed offers**, endogenous premiums.
  3. **Run 3 (`2026_ext_full`):** 2026 permanent enhanced credits on 2026 base, **full employer response**, endogenous premiums (citable v0.4.4 score).
- **Population:** Run 1 uses `asec2025_persons_v6.rds` (raw CPS weights, no Medicaid adjustment, 2024 guideline). Runs 2-3 use `asec2026_persons_v6_areas.rds` (CBO civilian weights, Medicaid undercount adjustment, CBO 62539 Marketplace target `16.891M * under65_share ~ 16.59M` yielding `16.635M` flagged in base file, `14.883M` modeled in `expected_answers.csv`, `15.465M` total under-65 in `baseline_2026_2036.csv`, v5 `30%` 100-150% FPL trim, 2025 guideline, rating areas).
- **Measurement:** Modeled under-65 `MKT`, `OFF`, `ESI`, `MCD`, `UN` changes (millions and %) under both `esi_priority` and `any_source` (showing `DUAL_ESI_MCD`), plus gross PTC ($B) by explicit nonoverlapping FPL bands (`<100%`, `[100, 250]`, `(250, 300]`, `(300, 400]`, `>400%`, using annual MAGI FPL primary and `fpl_proj` memo). Express Run 1 gross PTC in both 2025$ and 2026 CPI-U$ (`* 1.03362831`).
- **Design:** Runs 1 and 3 previously seen; Run 2 previously explored. **Transportability rule:** Historical expiration evidence bears on **Run 1 only**. Transferring magnitudes from Run 1 to Run 2 requires that year, weights, Medicaid adjustment, 2026 base Marketplace level, rating-area pricing, and shifter recalibration do not materially alter income-specific response elasticities. **No test in 0.5 evaluates the employer response (`Run 3 - Run 2`).**
- **Decision:** **Ungraded structural bridge** (`bridge_diagnostic`). Enforce exact accounting checks (zero-sum under `esi_priority`, `UN + MCD + ESI + MKT + OFF - DUAL = modeled pop` under `any_source`, premium convergence).
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T3: Introduction of enhanced credits in 2021-22 (ARPA)

- **Question:** ID `T3`. Episode: ARPA enhanced PTC rollout (enacted Mar 11, 2021; HC.gov Apr 1, 2021 rollout; 2022 first full year). Designated **infeasible for like-for-like simulation** in 0.5; delivers verified CMS paid-enrollment evidence table (2019-2023, separating 2021 from 2022, national and state/platform with switcher flags), separate published ACS 1-year direct-purchase context, and complete missing-input record.
- **Population:** All-age Marketplace effectuated enrollees across 50 states + DC (CMS administrative universe). No PROMPT simulation population built.
- **Measurement:** Annual average paid enrollment, APTC count/share, CSR count/share, nominal monthly avg gross/net premiums (per enrollee) and avg APTC (per APTC recipient) from CMS Annual Effectuated CSV (`cbeee9ac...`); monthly Feb/Mar/Oct/Dec paid enrollment from CMS Monthly Effectuated CSV (`4611c6aa...`). Keep ACS direct-purchase separate (includes off-exchange). No paid enrollment by income exists locally; do not manufacture it.
- **Design:** Missing inputs and midyear/SEP/UI-rule/Medicaid-freeze confounders documented in `v05_stage1_feasibility.md` §5. Prior exposure: national totals inspected in Stage 1.
- **Decision:** **`infeasible` (simulation) / `unavailable` (causal grading).** Satisfies `v05_plan.md` ARPA requirement upon delivering the reproducible evidence table and gap record in Stage 2A.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T4: Silver loading (Drake et al., NBER w35955)

- **Question:** ID `T4`. Episode: insurer silver loading after Oct 2017 CSR reimbursement termination (study window 2015-2021). Transported mechanism on the 2026 calibrated base (`asec2026_persons_v6_areas.rds`, fixed offers, exogenous gross prices):
  - **Primary (`2_silver_from_broad`):** Start at broad-loaded prices (`B = 1.161`, `S = 1.014`, `G = 1.099`), end at actual 2026 silver-loaded prices (`factor = 1`).
  - **Diagnostic (`2_silver_from_none`):** Start at `B = 1`, `S = 1/1.114`, `G = 1`; end at `factor = 1`.
  - Estimand: `100 * (silver_loaded / start - 1)` (%) in `250-300%` and `300-400%` projected FPL, plus metal-share shifts (pp) and cheapest net premium at age 40 (2026$/yr).
- **Population & denominator audit:** Modeled under-65 population in `(250, 300]` and `(300, 400]` `fpl_proj`. Stage 2A must report **four counts** in both start and end arms before interpreting any miss as excess demand:
  1. **Archived `credit_eligible`** (carries historical grade; HIU `ptc_base_elig | elig_x1 | elig_x2` applied to MKT mass per `backcasts.R:170-174`).
  2. **Dynamic `credit_receiving` by alternative** (sum of `wgt * P(alt) * MKT_member * I(used_ptc_alt > 0)` computed **separately in each arm**, using tier-capped credit for singles, eligible gross premiums for `mB/mS/mG`, and recomputed `SM1/SM2` credits with `elig_xk` / `rate_elig_xk` per `08_family_utility.R:126-176` and `14_ptc_full.R:24-47`). Show both household-receiving and strictly member-eligible versions if a barred member shares a subsidized policy.
  3. **Fixed qualification mask** (diagnostic holding the start-arm alternative-level `I(used_ptc_alt > 0)` mask fixed across both arms, weighted by each arm's own choice probabilities; does not assume an individual panel transition).
  4. **All Marketplace enrollees** in each income band.
  - Stage 2A must also verify Drake et al.'s exact county-file variable and cross-tabulation (OEP subsidized selections vs individual APTC receipt, log-outcome spec, 24-state all-county design) before calling `credit_receiving` matched; keep it diagnostic if unresolved.
- **Measurement:** Percent enrollment change (`%`) and metal-share changes (`pp`) vs Drake et al. border-county preferred design (`250-300%`: `+7.9%` SE `3.5`; `300-400%`: `+16.5%` SE `8.4`; Bronze `+5.0 pp` SE `3.5`, Silver `-7.2 pp` SE `1.8`, Gold `+4.2 pp` SE `3.4`) and 24-state all-county design (`28.3%` SE `10.5`, `38.9%` SE `12.3`).
- **Design:** 2026 `data-v2`, `settings.R`, `backcasts.R`, fixed offers, exogenous prices. **History preserved separately:**
  - Original Dec 10, 2026 run (`26ee552:results/validation_v2/tier2_backcast_2.csv`) mistakenly added a silver load on already-loaded 2026 prices, yielding **`+52.35%`** (`+52.3452%`) for combined `250-400%` against `8-14%` (in `v0.3.15` the same flawed setup gave `+47.5%`). Preserve that original record, metal signs, and direct-CSR reverse exercise separately.
  - Dec 25, 2026 correction stripped broad loading first and switched to the two-bin border-county `+/- 2 SE` joint band **after seeing the result**.
- **Decision:**
  - **Historical grade preserved (on `credit_eligible`):** Joint test `fail` (`250-300%` `23.7%` outside `[0.9%, 14.9%]`; `300-400%` `27.0%` inside `[-0.3%, 33.3%]`; post-result band disclosed).
  - **0.5 comparability & exhaustive assessment (`post-result`, on `credit_receiving` if study denominator verified matched, else `partially comparable / diagnostic`):**
    - **`300-400%` FPL:** Marked **`inconclusive`** (SE `8.4 pp` gives a 33.6 pp wide 95% CI `[-0.3%, 33.3%]`, insufficient precision to establish accuracy). Excluded from earning `strong` or `reasonable`; report signed difference and all-county sensitivity alongside.
    - **`250-300%` FPL (informative precision, SE `3.5 pp`):** Policy-relevant tolerances anchored to enrollment-elasticity accuracy (at `~1.3M-1.6M` baseline enrollees, `4 pp` is ~`50-60k` people, `7 pp` is ~`100k` people and equals `2 SE`):
      - `strong`: `PROMPT` in `[3.9%, 11.9%]` (`|PROMPT - 7.9%| <= 4.0 pp`).
      - `reasonable`: `PROMPT` in `[0.9%, 3.9%)` or `(11.9%, 14.9%]` (`4.0 < |PROMPT - 7.9%| <= 7.0 pp`).
      - `material miss`: `PROMPT < 0.9%` or `PROMPT > 14.9%` (`|PROMPT - 7.9%| > 7.0 pp`).
    - **Secondary diagnostics (not auto-fail):** Metal-share signs and magnitudes (Bronze SE `3.5`, Gold SE `3.4` are too noisy for automatic sign-reversal failure), combined `250-400%` vs `8-14%` abstract range, all-county design (`28.3%`, `38.9%`), and `2_silver_from_none`.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T5: Medicaid unwinding / coverage destinations after Medicaid loss

- **Question:** ID `T5`. Conditional destination shares (`UN`, `ESI`, `MKT`, `OFF`, summing to 100%) among modeled adults 19-64 losing Medicaid under `p3_end_expansion` (2026 base, fixed offers, endogenous premiums) vs KFF 2024 unwinding survey (`UN 43.4%`, `ESI 30.2%`, `MKT 15.1%`).
- **Population:** Adults 19-64 in `asec2026_persons_v6_areas.rds` with `cov_medicaid_adj == 1`, `medicaid_chip_elig_hisim == TRUE`, and `!counterfactual$medicaid_chip_elig_hisim`, excluding held-constant adults. Stratify by FPL (`<100%`, `100-138%`, `138-200%`, `200%+`) AND by **ESI offer access** (distinguishing own offer vs any family-accessible offer; suppress cells with unweighted `N < 30`).
- **Measurement:** Conditional destination share = `100 * sum(wgt * P_scen(group)) / sum(wgt * (1 - P_scen(MCD)))`. KFF reports overlapping coverage without public conditional 95% CIs.
- **Design:** 2026 `data-v2`, `backcasts.R`. Previously seen (`backcasts.csv` and `core_checks.md`).
- **Decision:** **`not comparable` (ungraded diagnostic; historical status `ungraded_pending_KFF_conditional_CI` preserved).** Expansion repeal puts 62% of losers below 100% FPL with no job/income change, unlike 2023-24 procedural/income reviews. Use ESI-offer split to document the employer-access warning for future Medicaid policy scores.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T6A: Literature check: Tebaldi (2025) Table 3 row 4 (all-Silver own-price response)

- **Question:** ID `T6A`. Percent change in Marketplace Silver enrollment across 7 age bins (`26-31` through `62-64`) after a `+1%` increase in **all** Silver net premiums (holding Bronze, Gold, and ESI net premiums fixed), plus baseline-Silver-weighted young (`26-37`) / old (`56-64`) ratio.
- **Population:** Exact Tebaldi universe in `asec2026_persons_v6_areas.rds`: `26-64`, `fpl_proj` in `[138, 400]`, baseline `ptc > 0`, `ptc_elig_m == TRUE` for family members, and no dependent (`hiu_member_type == 3`) among modeled or held-constant HIU members.
- **Measurement:** Percent change in Silver (`mS`, `SM1S`, `SM2S`; on `SMkS` only Marketplace net premium `C[SMkS] - C[Sk]` rises 1%) vs Tebaldi (2025) Table 3 row 4 (`-2.356`, `-2.478`, `-2.113`, `-2.272`, `-1.887`, `-1.732`, `-1.492`; SE `0.026`-`0.081`; note the published profile itself is non-monotone). Dimensionless elasticity. Note: because row 4 raises **all** Silver premiums simultaneously, within-Silver insurer switching cancels in aggregate Silver enrollment (this does not create a mechanical upper bound from single-plan representation).
- **Design:** 2026 `data-v2` + `literature_checks.R`; partial-equilibrium choice response (offers and gross premiums fixed). **Prior exposure:** Previously seen (`-1.46%` to `-0.49%` in v0.3; `-1.36%` to `-0.49%` in v0.3.5). **Adjacent held-out evidence:** never fitted, but shares the same Covered California demand model as fitted Table 3 row 3 and S2/S3.
- **Decision:** **`partially comparable / ungraded diagnostic`** (post-exposure; adjacent to calibration). Report all 7 age bins (`tebaldi`, `se`, `prompt`, `gap_pp`, `z`) and the weighted young/old ratio. Flag the magnitude shortfall explicitly as a structural limitation (single aggregate Silver plan / `eta` interaction documented in `calibration_and_evidence.md`) for 0.6.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T6B: Literature check: Worker ESI take-up elasticity

- **Question:** ID `T6B`. Base-relative finite elasticity `(enrolled_shock / enrolled_base - 1) / 0.10` of offer-holder ESI enrollment to a `+10%` rise in after-tax worker ESI contributions, holding employer offers and gross premiums fixed.
- **Population:** Modeled under-65 offer holders in `asec2026_persons_v6_areas.rds` (singles with offer + family offer holders `offer1`/`offer2`). Stage 2A will verify own-offer enrollment vs any-ESI enrollment in the source literature.
- **Measurement:** Dimensionless elasticity vs inherited consensus band `[-0.10, -0.03]` (Cutler 2002 et al.).
- **Design:** 2026 `data-v2` + `literature_checks.R`; partial equilibrium. **Prior exposure:** Previously seen (`-0.0865` in v0.3). **Independent** of calibration.
- **Decision:** **`partially comparable / diagnostic` pending study-level source matching in Stage 2A** (do not invent post-result inner bands; verify Cutler 2002 table/sample/shock definitions before issuing any matched-test grade, and report exact value against `[-0.10, -0.03]`).
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T6C: Literature check: Child Medicaid/CHIP private-coverage crowd-out

- **Question:** ID `T6C`. Private-coverage crowd-out ratio `-Delta(ESI + MKT + OFF) / Delta(MCD)` when state Medicaid/CHIP income limits for citizen children `<19` rise by `+100 pp` of FPL (`child_income_limits_2026.csv`), holding offers and premiums fixed.
- **Population:** Citizen children (`A_AGE < 19`, `PRCITSHP %in% 1:4`) in `asec2026_persons_v6_areas.rds` not baseline Medicaid/CHIP-eligible with `pe_medicaid_income_level` in `(threshold, threshold + 1.0]`.
- **Measurement:** Dimensionless ratio using `child_destinations()` (counts dual `ESI+MCD` children in both categories and subtracts `DUAL` once for unique totals) vs inherited band `[0.25, 0.55]` (**Dubay & Kenney 2009** and **Gruber & Simon 2008**, per `docs/evidence/calibration_and_evidence.md`).
- **Design:** 2026 `data-v2` + `literature_checks.R`; partial equilibrium. **Prior exposure:** Previously seen (`0.528` in v0.3). **Independent** of behavioral fit (`fam_ecd_shifter` sets base dual level only).
- **Decision:** **`partially comparable / diagnostic` (ungraded)** because a uniform `+100 pp` shock above 2026 limits differs from 1990s-2000s SCHIP expansions and dual-coverage accounting across studies must be audited in Stage 2A. Report full child destination breakdown (`MCD`, `ESI`, `MKT`, `OFF`, `UN`, `DUAL`) beside `[0.25, 0.55]`.
- **Result:** Populated in Stage 2A using the shared `Result` schema.

---

## T7 (Separate frozen track): Prospective 2027 forecasts (D81)

- **Status:** Frozen December 11, 2026 under [prospective_2027_decisions.md](../evidence/preregistrations/prospective_2027_decisions.md) in [results/forecasts_2027/](../../results/forecasts_2027/README.md).
  - **Graded record:** `prospective_2027_forecasts_addendum1.csv` (`forecast-2027`, commit `f410b32`, SHA-256 `f7c50d04a65d1f8dcd2eb70ae75f2e4c56f6b21a2771dcfda4f11524c271ba2f`).
  - **Superseded original (reported beside graded):** `prospective_2027_forecasts.csv` (`forecast-2027-original`, commit `c3ff448`, SHA-256 `82fec94b5ceb1c20eb9ac318b13b94a944831dd0321dd02c5ff0629cefff326d`).
  - **Retired calibration:** `prospective_2027_forecasts_A.csv` (commit `06c28ba`, SHA-256 `b05f16142e7e8b4e0f8a36dabe10adbd872737a68978ecc21e728ad1b4c3f38f`).
- **0.5 handling:** Do not alter, re-run, or change D81 grading rules. Release checks verify all three SHA-256 hashes remain unchanged. Grading waits for 2027 CMS and KFF outcome releases.
