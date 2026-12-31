# Four U.S. Health Insurance Microsimulation Models: Architecture, the CBO Cost Gap, and Where PROMPT Goes Next

**A literature-review synthesis for PROMPT 0.5.** Companion to the [24-slide literature & architecture deck](comparative_methods_reader_deck.html), the [technical Comparative Methods Brief](comparative_methods_brief.md), the [Historical Scorecard](historical_scorecard.md), the [Enhanced Credits Case Study](enhanced_credits_case_study.md), and the [53-claim source matrix (CSV)](../../results/v05/model_source_matrix.csv).

*Scope and status note:* PROMPT v0.4.4 (`15ba1d8f`) covers U.S. civilians under age 65; permanent enhanced-credit scores are currently `citable` (independent of CBO's score, subject to Stage 4 owner citation-status review). CBO's September 2025 coverage figures cover all ages. Nine-year fiscal totals run FY2027-35 in nominal dollars (CBO's `$349.8B` FY2026-35 total includes `$23.4B` in FY2026). Audited across 57 primary sources organized into 53 verified claims through December 30, 2026.

---

## 1. How the U.S. health microsimulation literature splits

When policy analysts score a major health reform, four national microsimulation models anchor the debate: **CBO's HISIM2**, the **Urban Institute's HIPSM**, **RAND's COMPARE**, and our open-source model **PROMPT (v0.4.4)**. Reading them side by side like a literature review clarifies why they diverge and where PROMPT should invest next.

The four models split along two main axes:

1. **Structural expected utility vs. hybrid state calibration.** PROMPT, CBO HISIM2, and RAND COMPARE derive household coverage choices from an explicit expected-utility function over consumption, medical-bill risk, and plan features. Urban HIPSM takes a hybrid route: an expected-utility index over remaining cash and medical care consumed feeds into sequential binary choice equations tuned directly to 51 state enrollment targets and published elasticities.
2. **Proprietary administrative assets vs. open-source empirical discipline.** CBO links surveys to confidential IRS W-2 and Medicaid records; Urban works off a pooled 6-million-record American Community Survey sample. Neither publishes its current demand parameters, pricing code, or a post-2020 out-of-sample backcast scorecard. PROMPT runs strictly on public surveys and published quasi-experimental studies, enforces a hard firewall against fitting to CBO, Urban, or RAND scores, and publishes every equation and historical miss.

### Strengths and weaknesses of each model

| Model | Institutional niche | Genuine strengths | Key weaknesses and blind spots |
|---|---|---|---|
| **CBO HISIM2** | Official 10-year congressional deficit and coverage scores (with JCT) | Confidential IRS W-2 coworker sorting in synthetic firms; log-consumption utility with a wealth-scaled unpaid-bill penalty; 7-plan firm choice with switching costs; dynamic 10-year phase-in and full unified deficit ledger. | Unpublished price-balancing code (`-7.6%` 10-yr benchmark cut), unpublished starting benchmarks and demand slopes since 2019-20; Sep 2025 ePTC score predates 2026-27 premium jumps and embeds non-mechanical enactment odds; no post-2019 public scorecard found. |
| **Urban HIPSM** | 50-state, local-area, and demographic coverage impacts plus health spending | Over 6 million ACS records; 51 separate state risk pools (separating Medicaid expansion vs nonexpansion states); endogenous care utilization (moral hazard); firm-wide wage pass-through. | Ages forward a 2012-13 pre-ACA ACS base; folded 2022 ARPA sign-ups into calibration (retiring ARPA as an out-of-sample test); volatile ePTC employer losses (`-0.48M` in 2021 to `-4.03M` in 2024 and `-3.22M` in 2025); standard briefs omit wage-tax offsets and subtract proportional hospital uncompensated care. |
| **RAND COMPARE** | State reforms, public options, Medicare buy-in, older ACA evaluations | Explicit insurer-level ACA risk-adjustment transfers; separate `<=50` vs `>50` firm rules; endogenous utilization; deep record of structural reform technical appendices. | Documented 2013-20 national appendices use flat-dollar mean-variance risk aversion (abandoned by CBO by 2021) and ad hoc post-2014 wedges (25% PTC unawareness, `+$200` Medicaid welcome-mat shift); shifting base surveys across studies; no comparable national 2025-26 ePTC score found. |
| **PROMPT v0.4.4** | Open-source, reproducible national counterweight | Strict empirical firewall; open code, settings, and input hashes; reports both `esi_priority` and `any_source` coverage; full JCT-style deficit ledger; 14-row historical scorecard + frozen blind 2027 forecasts. | Overshoots below-400% FPL demand in two independent checks; zero year-to-year renewal inertia; one national pool and one aggregate Silver plan per tier (causing Tebaldi cross-tier switching miss); `un_debt_theta = 0` removes net-worth effects (liquid assets enter only via payment cap); untested employer offer drops. |

---

## 2. The CBO vs. PROMPT ePTC cost disagreement: what we actually found

Under permanent extension of enhanced Marketplace credits (aligned to **extension minus expiration**), PROMPT v0.4.4 and CBO Pub. 61734 (September 18, 2025) look remarkably close on ten-year average coverage: **`+3.42M/yr`** in PROMPT (full employers; `+3.84M/yr` gradual) versus **`+3.48M/yr`** in CBO (all ages). Yet over the nine matched federal fiscal years FY2027-35, PROMPT's net deficit increase is **`$468.1B`** (full; `$441.9B` gradual; `$429.7B` fixed offers) versus CBO's **`$326.4B`** (`+$141.7B`, or `+43%` higher).

Forensic decomposition breaks that `$141.7B` gap into three distinct pieces:

1. **Baseline premiums and post-2026 growth explain the majority (67% to 81% in native v0.4.4; 57% to 69% in archived v0.4.1), not all of it.** CBO wrote Pub. 61734 before realized 2026 benchmarks jumped roughly 26% (`$625/mo` age 40) and 2027 rose another 12.5% (`$703/mo`). Inside native PROMPT v0.4.4:
   - Replacing PROMPT's post-2026 premium growth with CBO's February 2026 benchmark growth path (Path B, keeping the same `$625` 2026 start) shifts nine-year cost by **`-$41.1B`** (`$468.1B` to `$427.0B`, `29.0%` of the gap).
   - Removing the 2026 premium jump (Path B back to reconstructed pre-2026 CBO benchmarks) shifts cost by another **`-$73.2B`** on `A_best` (to `$353.8B`, `80.7%` combined) or **`-$53.4B`** on `A_fast` (to `$373.6B`, `66.7%` combined). Using realized 2027 KFF rates (Path C, `$703`) lifts PROMPT to **`$504.6B`** (`+$36.5B` above central).
   - Repricing CBO's own fixed enrollment and `-7.6%` benchmark cut onto realized 2026-27 premiums lifts CBO's arithmetic score from `$326B` to `$380B-$399B` (Path B), `$419B-$439B` (PROMPT path), or `$472B` (Path C).
2. **One major suspect was cleared: employer wage-tax recovery is NOT supported as a leading driver of the residual.** Earlier v0.4.4 notes (`docs/cbo_and_our_number.html` and `docs/results_and_known_problems.md` item 1) called employer wage-tax recovery `"the best lead"` for the residual as an inference from CBO's net total (without printing per-enrollee ratios). On matched multi-year windows, PROMPT v0.4.4 averages **`$2,846`** over FY2027-35 (`$2,725` over CY2026-34, `$2,885` over CY2027-35), within `$40` to `$160` of CBO's June 2024 implied ten-year average (`~$2,886`, worth only `$1B` to `$5B`). We still cannot infer CBO's unpublished September 2025 tax offset from this comparison, and at equal premiums CBO's offset could differ slightly.
3. **Two open structural candidates remain in the `$27.4B` to `$47.2B` native v0.4.4 residual (`$43B` to `$61B` in v0.4.1):**
   - **Equilibrium benchmark price feedback:** CBO projects a **`-7.6%`** average 2026-2035 benchmark drop versus PROMPT's **`-4.65%`** (`61%` as large; CBO's cut is `63%` deeper). Because Silver contributions are capped at a share of income, every extra point of benchmark decline saves federal credit outlays dollar for dollar for subsidized Silver enrollees.
   - **Employer adjustment speed, non-linear interaction, and phase-in:** Moving PROMPT from full to gradual employers cuts nine-year cost by **`-$26.2B`** on PROMPT's premiums (`$441.9B` vs `$468.1B`), and holding offers fixed cuts **`-$38.4B`** (`$429.7B`). Crucially, on lower `A_best` premiums (where the `$27.4B` residual is measured), gradual employers cut only **`-$1.15B`** (`$353.8B` to `$352.6B`), revealing a **`+$25.1B`** interaction between premiums and employer timing: full minus gradual adds `+$41.4B` in spending (`+$37.4B` PTC plus `+$4.05B` Medicaid and BHP/1332), almost offset by `-$40.3B` in recovered wage-tax revenue. CBO also phases in household take-up and scores `~$3B` in employer penalties omitted by PROMPT.

---

## 3. Comparing the four core modeling templates

Rather than treating differences as isolated parameter tweaks, it is clearer to compare the four architectural templates that define each model:

### Template 1: Utility measures, choice sets, and what is estimated vs. calibrated vs. hardcoded

- **Exact utility equations and units:**
  - **PROMPT v0.4.4** (`docs/methods.md` Section 4, `choice_model/settings.R`) uses expected log consumption (CRRA `gamma = 1`, dimensionless): `V_ij = beta(age) * (clamp(fpl_base, 138, 400) / 214.2)^(+0.8740) * E[ln(max(Y - C - OOP, $1,000))] + delta + tau`. Pure log utility decays as `1/Y`; multiplying by `fpl^(+0.8740)` flattens dollar price sensitivity to roughly `Y^(-0.13)` across `138-400%` FPL (matching Tebaldi's California support), while clamping at `400%` restores full `1/Y` decay above `400%`. CBO's wealth-debt penalty is wired into the uninsured cost equation, but **`un_debt_theta = 0`** (set as v0.2.1's preregistered fallback to avoid copying CBO's fitted parameter), so net worth has no effect on choices while liquid assets still enter through the uninsured payment cap `min(kappa*s, 1.042*Y + liquid)` in `04_utility.R`. Medical utilization is held fixed across plans, and `1.61M` singles hit the hand-set `$1,000` floor (last counted in v0.3.15) where premiums stop mattering.
  - **CBO HISIM2** switched from linear-dollar utility (2019) to expected log consumption (`E[ln(Y - C - OOP)]`) by 2021, holds care fixed, and adds a **wealth-scaled unpaid-bill penalty** above the payment cap (creating real asset-protection demand without relying solely on shifters).
  - **Urban HIPSM** computes expected utility over **both cash and medical care consumed** (`U(C, M)` with diminishing returns to both, so better plans add moral-hazard utility), then passes utility differences into **sequential reduced-form binary choice equations** tuned to 51 state targets and 2022 ARPA sign-ups.
  - **RAND COMPARE** (documented 2013-20 national appendices) uses **linear-dollar mean-variance utility** (`U = -E[OOP] - P - r * Var(OOP) + care + wedges`, constant absolute risk aversion in dollar units, abandoned by CBO by 2021) with endogenous care use plus dollar-equivalent post-2014 wedges (`25%` PTC unawareness, `+$200` Medicaid welcome-mat shift).
- **What is estimated vs. level-calibrated vs. hardcoded (parameter provenance):**
  - **Estimated from published quasi-experimental elasticities (PROMPT):** 7 age knots `beta_age` (`32.3` to `44.8`) and `beta_fpl_eta = 0.8740` (Tebaldi 2025, Finkelstein et al. 2019); `mu_MKT = 0.35` (Saltzman 2019); 4 firm-size `offer_kappa_size` slopes (Abraham, Feldman, and Graven 2014); uninsured OOP `un_w_kappa/cap` and `mcd_oop_share = 0.0291` (MEPS 2023-24). Outside institutions keep current behavioral slopes unpublished (and Urban folded 2022 ARPA sign-ups into tuning).
  - **Level-calibrated free constants (base year only in PROMPT):** Cell shifters `delta` (age × FPL × coverage, shrunk when `n_eff < 100`) and tier offsets `tau` (matched to CMS 2026 OEP shares `39.9%` B / `42.9%` S / `17.3%` G), fit strictly to 2026 base levels and **never** to policy responses. Base risk ratio is anchored at `phi = 1` (hiding `R0 = 1.013` in v0.4.4 vs CMS `0.842`).
  - **Hardcoded / assumed structural rules (PROMPT `settings.R`):** `log_cons_floor = $1,000`, `un_debt_theta = 0`, `beta_fpl` clamp `[138%, 400%]`, `mu_family = 0.50` for ESI/PUB, **zero household renewal inertia**, `esi_decline_passthrough = 0%` (100% on drops), `gradual_employer_rate = 0.934` (sourced from Abraham, Royalty, and Drake 2016 routine offer turnover, applied to policy speed by assumption), CBO coworker weight `(1 + pay_pct)/3`, `off_dominance = TRUE` (any `$1+` credit drops off-exchange choices), 1 national risk pool, and 1 plan per tier. Outside equivalents include CBO's 50% 2026 rate odds and firm switching-cost rules, Urban's firm-wide wage pooling and proportional DSH offsets, and RAND's 25% PTC unawareness and `+$200` Medicaid welcome-mat shift.

### Template 2: Insurer pricing, metal tiers, and risk pools
- **PROMPT** runs **one national risk pool** with **three aggregate tiers** (one Bronze, one Silver, one Gold plan per market) and endogenous silver loading. Two consequences show up directly in our 0.5 tests: single-plan Silver tiers understate cross-tier switching when all Silver prices rise (`T6A` misses Tebaldi row 4 across all seven age bins, `-1.36%` to `-0.49%` vs `-2.48%` to `-1.49%`), and a single national pool couples Medicaid-nonexpansion states with expansion states.
- **CBO** keeps its pooling and price-balancing code unpublished (`-7.6%` 10-yr cut).
- **Urban** runs **51 separate state risk pools** (`~-5.7%` gross Marketplace change in 2026, "data not shown").
- **RAND** uses one national pool scaled by state price indices plus explicit insurer-level ACA risk-adjustment transfers and a Platinum tier.

### Template 3: Employer synthesis, offer decisions, and wage pass-through
- **PROMPT** groups public CPS workers into synthetic firms and applies a logit offer-shift rule fit to Abraham, Feldman, and Graven (2014) tax-price elasticities, passing 100% of dropped-offer savings to affected workers' wages and 0% on voluntary declines. Offer drops account for **77.2%** of PROMPT's 2026 ESI decline (`-2.88M` of `-3.73M`) and swing 2026 coverage by `-0.52M` (`+3.59M` fixed vs `+3.07M` full) and cost by `+$4.30B` (`$37.8B` vs `$42.1B`), with **zero direct empirical validation in 0.5**.
- **CBO** builds synthetic firms from **confidential IRS W-2 records** and uses a deterministic discrete choice over No Offer plus seven plan bundles with firm switching costs (zero for firms under two years old).
- **Urban** requires collective worker gains to exceed firm cost (and enough workers to gain), pooling wage adjustments across **all workers** in the firm.
- **RAND** applies separate firm decision rules for `<=50` vs `>50` workers with partial wage pass-through.

### Template 4: Dynamic timing, fiscal accounting, and calibration discipline
- **Timing:** PROMPT has zero year-to-year household renewal inertia and an explicit firm-speed dial (`fixed`, `gradual` closing `6.6%` of the offer-probability gap/yr, `full`). CBO runs a dynamic 10-year ramp; Urban and RAND generally report target-year steady states.
- **Fiscal scope:** PROMPT and CBO+JCT score the unified federal deficit including wage-tax offsets; Urban's standard briefs report federal health spending (omitting wage taxes and subtracting proportional federal hospital uncompensated care).
- **Calibration firewall:** PROMPT publishes a 14-row historical scorecard and frozen December 2026 forecasts for 2027 without tuning to outside scores or held-out shocks. None of CBO, Urban, or RAND published a comparable post-2020 out-of-sample scorecard in the material we reviewed.

---

## 4. What PROMPT's 0.5 evidence and sensitivities show

1. **Where PROMPT holds up:** Above `400%` FPL cliff response aligns closely with observed 2026 OEP losses once actual 2026 real premiums are fed in (`T1B-3`: `-37.7%` all 51, `-35.5%` 30 matched CMS states vs `-34.7%` known-income OEP); `T6C` child crowd-out (`0.535`) sits inside `[0.25, 0.55]`; clean 2025 rebuild matches pinned files identically.
2. **Where PROMPT overshoots (two independent episodes):** Below `400%` FPL demand and year-1 inertia. Even with observed 2026 prices, `T1B-3` predicts `-18.6%` vs `-3.6%` OEP plan selections (`-23.1%` vs `-12.0%` all-income February paid in `T1A`), and `T4` silver loading predicts `+23.7%` at `250-300%` FPL vs `+7.9%` (SE `3.5`) in Drake et al. border counties (`+28.3%` all counties). Both pre-registered `<=400%` diagnostic triggers fired.
3. **Sensitivity hierarchy:** Over nine years, baseline premium paths (`-$94.5B` to `-$114.3B` in native v0.4.4, `-$80B` to `-$97B` in archived v0.4.1; `-$41.1B` post-2026 growth alone in v0.4.4) and employer offers (`-$38.4B` fixed, `-$26.2B` gradual) dominate. Over one year, stylized all-income demand attenuation (`-1.03M / -$7.02B` at `0.50x`; `-0.40M / -$2.38B` at `0.75x`) and employer offers (`+0.52M / -$4.30B`) dominate, while all standalone `can_trigger` 1-year sensitivities (`16.6M` base MKT `+$1.40B`, `beta_fpl_hi = 600%` `+$0.85B`, `beta_fpl_eta` `+/-$0.13B`) stay comfortably inside the `+/-0.75M` and `+/-$6.0B` bounds.

---

## 5. Where to take PROMPT next: 0.5.x, 0.6, and 1.0

PROMPT should not chase proprietary IRS data or tune slopes to match CBO. Its comparative advantage is open, empirically tested structural transparency.

- **Build first in 0.6 (Tier 1):**
  1. **Household renewal inertia and below-400% demand audit** (targets `T1A`/`T1B` and `T4` overshoots; separates year-1 transitions from long-run equilibrium).
  2. **Within-tier Silver plan differentiation and CMS URR risk-pool audit** (targets `T6A` cross-tier switching miss and tests claim-to-premium slopes against real PY2025-26 insurer filings).
  3. **Self-employed health-premium deduction (`IRC 162(l)`) and tiny-credit off-exchange discontinuity fix** (fixes 400% FPL cliff classification and solver convergence).
  4. **2026 starting Marketplace base audit (`15.46M` vs CBO `16.6M`)** (resolves offsetting 9-year baseline count vs per-enrollee spending errors).
- **Test separately as explicit modules in 0.6 (Tier 2):**
  5. **Employer offer validation, `T6B` worker take-up drift (`-0.1059`), Urban-style firm-wide wage pooling, and optional 50+ FTE employer penalties.**
  6. **CBO-style wealth-based unpaid-bill penalty** (using our already-built SCF wealth hot deck).
  7. **Medicaid-expansion vs. nonexpansion (2-pool or regional) risk pools** (CPS-feasible version of Urban's 51 state pools).
  8. **Optional moral-hazard care-utilization toggle** (Urban/RAND contrast, mainly for Medicaid and M4A).
- **What PROMPT must NOT borrow:** Never tune behavioral slopes or benchmark cuts (`-7.6%`) to match CBO/Urban/RAND; never fold held-out historical shocks (like 2022 ARPA sign-ups) into baseline calibration; skip ad hoc credit-unawareness wedges without fresh post-2021 evidence; and never mix hospital uncompensated-care health-spending tables into unified federal deficit scoring.
- **Sequencing:** Execute `0.5.x` first on frozen v0.4.4 (CMS URR rate-review check, zero-dollar Bronze / silver-loading papers, deferred episodes `O1-O5`, CBO structural cross-checks kept strictly outside calibration, and the 30-50 page technical companion), then build and test `0.6` against the expanded scorecard before grading frozen 2027 blind forecasts for `1.0`. Every proposal and its falsifying test live in [v06_proposals.csv](../../results/v05/v06_proposals.csv) and [v06_decision_memo.md](v06_decision_memo.md).
