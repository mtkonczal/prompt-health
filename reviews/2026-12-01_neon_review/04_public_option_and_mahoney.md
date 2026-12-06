# Public Option, Medicare Buy-In at 55, and Neale Mahoney (Nov 2026) Replication Roadmap

**Prepared for:** Mike Konczal & future `cracking_HISIM2` sessions  
**Date:** 2026-12-01  
**Scope:** Modeling architecture for (A) a general Public Option (ACA Marketplace and universal/ESI-open variants), (B) a Medicare Buy-In at age 55 (ages 55–64), and (C) replication and stress-testing of Neale Mahoney's November 10, 2026 Substack post (*"The Case for a Public Option on the ACA Marketplace"*).  
**Status:** Design & assessment only; no existing project files modified.

---

## 1. Executive Summary & Readiness Matrix

Our `cracking_HISIM2` codebase is well-positioned for a **fast reduced-form replication** of Neale Mahoney's core fiscal mechanism (benchmark premium compression offsetting permanent enhanced PTCs starting in 2029), because the base file (`asec2026_persons_v4.rds`), calibrated singles/families choice models, silver-only CSR loading loop (`10_premium_loop.R`), employer-offer module (`11_employer_offers.R`), 2026–2036 projection engine (`13_projection.R`), and federal budget ledger (`18_ledger.R`) are already operational.

However, **neither a structural Public Option nor a Medicare Buy-In at 55 can be run credibly out of the box** without targeted architectural extensions. Both policies hinge on margins that standard ACA subsidy scoring holds fixed: provider payment rates relative to Medicare, administrative load differentials, multi-plan competition inside the Marketplace (specifically how a single public plan affects the *second-lowest-cost* silver benchmark), and—for Medicare Buy-In at 55—Medicare's multi-part benefit structure and two-pool risk selection.

| Policy Target | Runnable Today? | Closest Existing Capability | Primary Structural Gaps | Estimated Lift |
|---|---|---|---|---|
| **Mahoney (Nov 2026) Reduced-Form Replication** | **Partially** (EPTC 10-yr projection ready, but gross-PTC baseline overshoots CBO; PO needs ~100-line wrapper) | `13_projection.R` + `16_scenario.R` already run 10-yr permanent EPTC (currently **$598B calendar / $579B fiscal** gross PTC—27–33% above CBO 61734's ~$434B gross-credit proxy, vs. CBO's $335B–$349.8B net deficit target; D34) and scale benchmark premiums via `prem_scale` / `phi`. | `18_ledger.R` is single-year only (not yet wired into 10-yr `13_projection.R` with ESI tax offsets); existing D34 gross-PTC overshoot must be resolved or reported as % offset; no provider-rate-to-premium bridge, 2029 PO phase-in switch, or SLCSP vs. LCSP pass-through toggle. | **Low** (1 session for Tier-1 reduced-form sweep + 10-yr ledger hook) |
| **General Public Option (Structural Marketplace & ESI-Open)** | **No** | `04_utility.R` / `08_family_utility.R` handle B/S/G tiers; `10_premium_loop.R` handles silver loading; `11_employer_offers.R` handles firm offer drops. | No `PO` plan alternative or nest; no service-level price/admin/utilization decomposition; no private-insurer pricing response or risk-adjustment transfer toggle; no ESI firewall bypass (`affordable_esi` override). | **Medium** (2–3 sessions for Tier-2 structural module) |
| **Medicare Buy-In at Age 55 (Ages 55–64)** | **No** | Base file has 42.15M persons aged 55–64 with `hs_mean` ($25,376) and `23_age_coverage.R` can tabulate any age band. | Medicare is excluded from the choice set (under-65 Medicare is held constant; 65+ has `hs_mean = NA`); `oop()` is single-deductible/coinsurance/MOOP (cannot represent Part A/B/D + Medigap); no two-pool (ACA vs. Medicare Buy-In) equilibrium solver; no COBRA/retiree-ESI identifier. | **High** (3–4 sessions including MEPS service-mix split & two-pool solver) |

---

## 2. Current Codebase Inventory: What Exists Today

### 2.1 Population Scope, Medicare Handling, and the Age 55–64 Profile

Inspection of `base_file/R/02_coverage.R`, `base_file/R/08_health_spending.R`, `choice_model/R/03_singles_data.R`, and `choice_model/R/07_family_data.R` confirms the exact scope of the current model:

1. **Age 65+ is excluded from health spending and choice modeling.** `add_health_spending()` (`base_file/R/08_health_spending.R:10,67`) imputes the 16-state MEPS health spending distribution only for `A_AGE <= 64` (`hs_mean = NA` for 65+). Both `build_singles()` (`03_singles_data.R:105`) and `fm_member_held_constant()` (`07_family_data.R:19`) exclude `A_AGE > 64`.
2. **Under-65 Medicare is held constant.** In `03_singles_data.R:110` and `07_family_data.R:19`, anyone with `cov_medicare_adj == 1` (SSDI or ESRD beneficiaries under 65) is flagged `held_constant == TRUE` and removed from the choice model. Medicare is **not** an alternative in `cm_alts` (`c("UN", "MCD", "ESI", "mB", "mS", "mG", "oB", "oS", "oG")`, `03_singles_data.R:24`) or `fm_alts`.
3. **Empirical profile of ages 55–64 in `data/processed/base_file/asec2026_persons_v4.rds`** (verified directly against the base file):
   - **Total population (2026 base file):** 348.96M total; 283.40M under 65; 65.55M aged 65+.
   - **Ages 55–64 headcount:** **42.15M** persons.
   - **Coverage breakdown (any-source adjusted, millions):**
     - ESI (`cov_esi_adj`): **25.16M** (of whom **18.56M** are ESI policyholders, `NOW_OWNGRP == 1`)
     - Medicaid (`cov_medicaid_adj`): **6.77M**
     - Marketplace (`cov_marketplace_adj`): **3.96M**
     - Off-marketplace nongroup (`cov_offmarket_adj`): **0.91M**
     - Medicare under 65 (`cov_medicare_adj`, held constant): **3.26M**
     - Other / military / VA (`cov_other_adj`, held constant): **1.52M**
     - Uninsured (`uninsured_adj`): **3.38M**
   - **Spending concentration (critical for risk-pool analysis):**
     - Weighted mean expected private-plan spending (`hs_mean`, 2026 dollars): **$25,376** for ages 55–64 vs. **$12,190** for all under-65 (**2.08×** the under-65 mean).
     - Ages 55–64 represent **23.8%** of all under-65 Marketplace enrollees, but **42.5%** of all under-65 Marketplace expected health spending.
   - **Retiree ESI and COBRA proxy limitation:** ASEC carries `PEMLR` (labor force status) but no explicit COBRA or retiree-health indicator. Among the 18.56M ESI policyholders aged 55–64, **2.09M** are not in the labor force (`PEMLR %in% 5:7`, including **1.49M** retired, `PEMLR == 5`) and **0.26M** are unemployed (`PEMLR %in% 3:4`, rough COBRA proxy). Today, `build_singles()` and `build_families()` price all `NOW_OWNGRP == 1` holders at standard active-worker contributions (`esi_ee_contrib_single` or firm-size-assigned contributions in `18_esi_contrib.R`), dramatically understating out-of-pocket premiums for COBRA enrollees (who pay up to 102% of full premium) and many unsubsidized early retirees.

### 2.2 Marketplace Pricing, Silver Loading, and Actuarial Structure

- **Plan designs & OOP (`choice_model/R/01_plan_design.R`):** Single piecewise-linear `oop(s, D, c0 = 1, c1, M)` function evaluated over 16 MEPS spending states (`hs_prob_1..16`, `hs_spend_1..16`). Includes an optional induced-demand / plan-generosity multiplier `cm_generosity_m()` (`01_plan_design.R:63-84`) tied to actuarial value or CMS induced demand factors (IDFs).
- **Age rating & benchmark (`01_plan_design.R:88-100`, `03_singles_data.R:42-60`):** Uses the federal ACA 3:1 age curve (`aca_age_curve()`, rising from 1.000 at age 21 to 2.230 at age 55 and 3.000 at age 64). State age-21 base premiums (`base21`) are backed out from PolicyEngine's `pe_slcsp_tu`, and tier ratios (`B`, `S`, `G`) come from CMS real-plan tables (`tier_ratio()` in `10_premium_loop.R:199-206`).
- **Endogenous premium loop & silver loading (`choice_model/R/10_premium_loop.R`):**
  - Default `s14` preset uses `solve_premiums_silver()` (`10_premium_loop.R:228-250`): one national single risk pool, splitting standard claims (`phi_std = Rstd / Rstd0`) from unfunded CSR costs loaded strictly onto silver (`L = CSR_cost / silver_prem`, `S_factor = phi_std * (1 + L) / (1 + L0)`).
  - **Crucial anchor property:** Because `phi` solves `R(phi) / R0`, the base-year administrative load `(1 - load) = R0` **cancels out**. That is ideal when provider rates and admin loads are unchanged (e.g., ePTC extension), but it means **provider payment rates and administrative loads are currently invisible to the model**.
- **Utility & shifters (`04_utility.R`, `08_family_utility.R`):** Supports both the 2019 linear CARA mean-variance form (`V = -C - E[OOP] - (rho/2) Var[OOP] + shifter`, default `s14` with `beta = 1.05e-3`, `rho = 2e-4`) and the 2021 expected log-utility form. Shifters are calibrated by `fpl_band × age_band` (`a_le30`, `a_31_50`, `a_51p`).
- **Employer offers, projections, and ledger (`11_employer_offers.R`, `13_projection.R`, `16_scenario.R`, `18_ledger.R`):**
  - `11_employer_offers.R` models firm offer drops via coworker-cell WTP changes (`P1 = logistic(logit(P0) + kappa * dW)`), removing the ESI firewall when an offer drops.
  - `13_projection.R` projects 2026–2036 in 2026 income-equivalent dollars using CBO's macro forecast (`b251028i`), Premium Growth Model (`pgm_r`), and SS-area demographic projections.
  - `18_ledger.R` computes calendar- and fiscal-year (`0.75 CY_t + 0.25 CY_{t-1}`) federal outlays and revenues: PTC split into refundable outlays vs. income-tax revenue reductions, federal Medicaid/CHIP outlays (CBO 62539 Tables A-1/A-2), and JCT-style ESI tax-exclusion offsets (KFF EHBS 2025 premiums + 7.65% employer FICA).

### 2.3 Local CBO Reference Library

Three local CBO reports already in the repository provide the exact methodological backbone for both policies:
- `references/single_payer_public_option/57020_public_option_nongroup_design_2021-04.pdf` (*A Public Option for Health Insurance in the Nongroup Marketplaces*, Apr 2021): Design taxonomy, provider payment rates, admin costs, risk adjustment, benchmark mechanics (Figure 3-1), and Box 3-1 on opening a subsidized public option to workers with employer offers.
- `references/single_payer_public_option/56811_WP2020-08_analyzing_single_payer_FFS_2020-12.pdf` (*How CBO Analyzes the Costs of Single-Payer Proposals Based on Medicare FFS*, Dec 2020): Empirical commercial-to-Medicare payment rate ratios (hospitals **203%** in 2020 → **245%** in 2030 including outpatient; physicians **125%** → **161%**; Rx net prices), utilization management effects, and payer administrative cost shares (Medicare FFS **~2%**, all Medicare **~8%**, private insurance **~12%**; pp. 48–49, 144).
- `references/cost_estimates/56620_near_universal_coverage_options_2020.pdf` (*Key Design Components and Considerations for Establishing a Single-Payer / Near-Universal Coverage*, 2020): Compares Marketplace public options, Medicare Buy-In proposals (e.g., S. 470 *Medicare at 50 Act*, H.R. 1346), and firewall removal.

---

## 3. Part A: General Public Option Modeling Roadmap

### 3.1 Economic Mechanics to Capture

A federally administered public option on the ACA Marketplace affects premiums, coverage, and the federal budget through five distinct channels (CBO 57020, Ch. 2–3):

1. **Provider Payment Rate Compression ($\pi_{\text{PO}}$):** Commercial plans pay well above Medicare FFS, though ACA Marketplace plans (with narrower networks) pay less than large-group ESI—typically ~140%–165% of Medicare on a blended basis, vs. ~200%+ for ESI hospitals. If the public option pays providers $r_{\text{PO}} \in [1.00, 1.60]$ times Medicare (via statutory rate-setting or Medicare participation tie-in), its unit medical cost relative to baseline Marketplace plans is:
   $$\pi_{\text{PO}} = \sum_{s \in \{\text{hosp\_ip}, \text{hosp\_op}, \text{phys}, \text{rx}, \text{other}\}} w_s \cdot \frac{r_{\text{PO}, s}}{r_{\text{mkt}, s}}$$
   where $w_s$ are service-category spending shares for the under-65 Marketplace population and $r_{\text{mkt}, s}$ are baseline Marketplace-to-Medicare payment ratios.
2. **Utilization & Care Management Offset ($u_{\text{PO}}$):** A Medicare-FFS-style public option with a broad network and less aggressive prior authorization / utilization management induces higher care utilization than narrow-network Marketplace HMOs/EPOs (CBO 57020 p. 26; CBO WP 2020-08 Sec. 5–6). Typical assumption: $u_{\text{PO}} \in [1.00, 1.08]$ (0% to +8% higher volume).
3. **Administrative Load Differential ($\lambda_{\text{PO}}$ vs. $\lambda_{\text{priv}}$):** Private nongroup plans operate near the ACA 80% MLR floor (realized admin + profit + taxes + broker load $\lambda_{\text{priv}} \approx 12\%\text{–}15\%$; CBO WP 2020-08 p. 144 cites 12% private average). A public option using Medicare Administrative Contractors (MACs) without broker commissions, state premium taxes, or profit margins has $\lambda_{\text{PO}} \approx 4\%\text{–}7\%$ (higher than Medicare FFS's 2% because of Marketplace enrollment/marketing and younger-population claims mix, per CBO 57020 p. 19).
   Combined, the public option's **cost ratio** relative to a private Marketplace plan serving the same risk pool is:
   $$c_{\text{PO}} = \pi_{\text{PO}} \cdot u_{\text{PO}} \cdot \frac{1 - \lambda_{\text{priv}}}{1 - \lambda_{\text{PO}}}$$
4. **The Benchmark (SLCSP) Mechanism & Silver Loading:**
   - Federal PTCs are pegged to the **second-lowest-cost silver plan (SLCSP)**.
   - **Critical institutional subtlety:** If the public option enters as a *single* silver plan with $c_{\text{PO}} < 1$, it becomes the *lowest-cost* silver plan (LCSP), while the SLCSP remains the cheapest *private* silver plan—unless (i) private insurers compress their own margins/rates in response (pass-through $\psi \in [0, 1]$), (ii) the statute sets the benchmark to the public option / LCSP, or (iii) the public option offers multiple silver tiers.
   - When the benchmark *does* fall, subsidized enrollees' net benchmark premium is unchanged (still capped at applicable % of income), **federal PTC outlays fall dollar-for-dollar**, and net premiums for *higher-priced private plans* rise (widening the spread between private plans and the public option). Unsubsidized enrollees (>400% FPL under current law, or high-income under EPTC) get a direct gross premium cut, driving the largest uninsured reduction (CBO 57020 p. 31).
   - **Silver loading interaction:** Unfunded CSRs are loaded onto silver premiums (`10_premium_loop.R`). If the public option enters silver and participates in the single risk pool, CSR costs per silver enrollee scale down with $\pi_{\text{PO}}$ on the public option, reducing the dollar CSR load.
5. **Risk Adjustment & Employer Offer / Firewall Opening:**
   - **Risk-adjustment toggle:** If the public option participates in ACA risk adjustment (45 CFR 153), adverse selection into its broader network is compensated via transfers from private plans. If excluded, sicker enrollees moving to the public option lower private premiums while raising public option premiums (CBO 57020 p. 28).
   - **Universal / ESI-open variant (CBO 57020 Box 3-1):** Removing the employer-offer firewall (`affordable_esi`) or allowing employers to buy into the public option lowers firm WTP for private ESI in `11_employer_offers.R`, triggering employer offer drops, higher Marketplace/PO enrollment, higher PTC outlays, and higher federal income/payroll tax revenues (as foregone ESI premiums shift into taxable wages, already accounted for in `18_ledger.R`).

### 3.2 Two-Tier Implementation Blueprint (Exact Files & Modules)

#### Tier 1: Reduced-Form Benchmark-Compression Module (Fastest Path; 1 Session)
Purpose: Immediately score Mahoney-style and CBO-style public option scenarios without expanding the logit choice set (`cm_alts` / `fm_alts`).
- **New file:** `choice_model/R/24_public_option_rf.R`
- **Parameters added to `00_params.R`:**
  - `po_active = FALSE`, `po_start_year = 2029L`
  - `po_rate_ratio = 1.00` (PO provider rate as multiple of Medicare), `mkt_rate_ratio = 1.50` (baseline Marketplace rate as multiple of Medicare), `po_service_weights = c(hosp_ip = 0.22, hosp_op = 0.23, phys = 0.30, rx = 0.18, other = 0.07)` (or blended scalar override)
  - `po_util_mult = 1.00` (utilization offset, sensitivity 1.00–1.08)
  - `po_admin_load = 0.05`, `priv_admin_load = 0.13`
  - `po_bench_passthrough = 1.00` ($\psi \in [0, 1]$: fraction of $1 - c_{\text{PO}}$ transmitted to the SLCSP benchmark; $\psi = 1.0$ represents full pass-through / statutory benchmark match, $\psi = 0.5$ represents partial private-insurer response)
  - `po_drop_firewall = FALSE` (if `TRUE`, sets `affordable_esi = FALSE` for PTC eligibility)
- **Hook into `10_premium_loop.R` & `13_projection.R`:**
  - Compute effective cost multiplier $m_{\text{PO}} = 1 - \psi (1 - c_{\text{PO}})$.
  - In `solve_premiums_silver()`, scale base nongroup claims and `Rstd0` by $m_{\text{PO}}$ for years $\ge \text{po\_start\_year}$, so endogenous risk-pool selection (`phi_std`) and silver-only CSR loading (`L`) still re-equilibrate on top of the provider-rate reduction.
  - Pass through `11_employer_offers.R` (lower Marketplace premiums raise non-ESI utility, reducing firm WTP for ESI and inducing offer drops even *with* the firewall intact; if `po_drop_firewall = TRUE`, run `eo_singles_no_offer`-style firewall removal).
  - Score 10-year outlays, revenues, and ESI tax-exclusion offsets via `18_ledger.R`, plus an explicit memo line for **public option start-up / ongoing administrative appropriations** (CBO 57020 p. 33).

#### Tier 2: Full Structural Public Option Choice Module (2–3 Sessions)
Purpose: Model head-to-head competition between private Marketplace plans and the Public Option, network/stigma preferences, market-share splits, and private-insurer exit/risk adjustment.
- **Data inputs needed:**
  1. **Service-category spending shares** from MEPS-HC 2023–24 (already downloaded in `base_file/R/health_spending/`) to split `hs_spend_1..16` into hospital inpatient, hospital outpatient, physician, Rx, and other—or attach person-level category weights by age band.
  2. **State/rating-area commercial-to-Medicare price ratios:** RAND Hospital Price Transparency Study (Round 5) + CBO WP 2020-08 national ratios (hospitals 203%→245%, physicians 125%→161%) scaled to Marketplace networks (~75–85% of ESI rates per KFF/Urban).
  3. **CMS HIX Compare / QHP landscape files** (already used for `real_plans` in `00_params.R`) to observe the spread between LCSP and SLCSP by state and the number of participating insurers (CBO 57020 Fig. 1-1/1-2: markets with 1–2 insurers see much larger benchmark drops).
- **Code modules to extend:**
  1. **Choice set (`03_singles_data.R`, `07_family_data.R`):** Add `poB`, `poS`, `poG` alternatives to `cm_alts` (inside the `MKT` nest or a new `PO` sub-nest with dissimilarity $\mu_{\text{PO}} \in [0.3, 0.5]$ to govern private-vs-public substitution). For families, add `poB/poS/poG` and split-family `SPO*` variants where appropriate (or keep a nested PO-vs-private choice conditional on Marketplace enrollment, analogous to the `mBk` composite pattern already used in `10_premium_loop.R:116-120`—much cleaner and avoids blowing up `fm_alts`!).
  2. **Utility & non-price attributes (`04_utility.R`, `08_family_utility.R`):** Add a calibrated/sensitivity utility shifter $\Delta_{\text{PO}}$ (in dollars for 2019 form; log-points for 2021 form) capturing broader Medicare-tied provider networks (positive, e.g., +$300 to +$800/yr) net of any public-program stigma or administrative friction (negative).
  3. **Two-tier / competing-insurer equilibrium (`10_premium_loop.R`):**
     - Compute `P_PO` from PO-rate claims ($\pi_{\text{PO}} u_{\text{PO}} \cdot \text{claims}$) and $\lambda_{\text{PO}}$; compute `P_priv` from private-rate claims and $\lambda_{\text{priv}}$.
     - **Risk-adjustment switch (`po_risk_adj = TRUE/FALSE`):** When `TRUE`, pool risk scores across `PO` and private `MKT` so both face the combined pool's average morbidity; when `FALSE`, each balances on its own enrollees' claims.
     - **Benchmark rule (`po_bench_rule`):** `"slcsp_actual"` (benchmark = second lowest of `{PO_S, Priv_LCSP, Priv_SLCSP}`, where private insurers adjust by $\psi$), or `"po_is_bench"` (statutory rule).
  4. **Federal budget ledger (`18_ledger.R`):** Verify PO premium neutrality (premiums cover claims + ongoing admin, so net federal risk-bearing outlay is $0 in expectation) while tracking PTC savings, Medicaid woodwork, ESI tax-exclusion offsets, and appropriated start-up costs.

---

## 4. Part B: Medicare Buy-In at Age 55 (Ages 55–64) Modeling Roadmap

### 4.1 Why Medicare Buy-In at 55 Is Structurally Different from a Public Option

A Medicare Buy-In for ages 55–64 (e.g., S. 470 *Medicare at 50 Act*, H.R. 1346, or a 55–64 variant) is **not** simply a lower-priced ACA silver plan restricted to ages 55–64. It introduces four structural economic mechanics that do not exist in a standard ACA public option:

1. **Medicare's Multi-Part Benefit Design vs. ACA Single-Deductible Plans:**
   - **Traditional Medicare FFS (Parts A + B + D)** has no annual out-of-pocket maximum (unlike the ACA's statutory MOOP, ~$9,200 single in 2026):
     - **Part A:** Inpatient hospital deductible (~$1,676 per benefit period in 2025/2026) + daily coinsurance after day 60.
     - **Part B:** Small annual deductible (~$257) + **20% uncapped coinsurance** on physician and hospital outpatient services.
     - **Part D:** Standard deductible (~$590) + IRA-reformed **$2,000–$2,100 annual Rx OOP cap**.
   - Without supplemental **Medigap** (costing ~$1,800–$3,000/yr at ages 55–64) or a statutory FFS OOP cap, a risk-averse 55–64 household facing catastrophic tail risk in `hs_spend_1..16` will assign a massive variance penalty (`-(rho/2) Var[OOP]`) to bare FFS! Conversely, **Medicare Advantage (MA)** bundles Parts A+B+D with an integrated OOP max (~$5,000–$8,850), lower supplemental premiums, and narrower networks. Any buy-in model must specify *which* Medicare package is being offered: (a) FFS + Part D (bare), (b) FFS + Part D + Medigap / statutory OOP cap (~80–85% AV), or (c) MA-style integrated plan (~80–85% AV).
2. **Medicare-to-Commercial Price Compression on a High-Spending Cohort:**
   - In our base file, ages 55–64 average **$25,376** in expected private-plan spending (`hs_mean`).
   - Applying CBO WP 2020-08's commercial-to-Medicare ratios (hospitals ~215–245%, physicians ~135–161%, Rx ~105–115%), Medicare FFS spending for the same 55–64 cohort is roughly **55%–65% of commercial spending** (~$14,000–$16,500 gross total spending, or ~$11,500–$13,500 in plan claims at 80–83% AV).
   - With Medicare FFS admin (~2–4%), an actuarially fair unsubsidized 55–64 buy-in premium would sit near **$12,000–$14,500/yr**—comparable to or *below* the current ACA age-60–64 unsubsidized silver benchmark (~$14,000–$18,000/yr depending on state), even with higher actuarial value (~80–83% vs. 70% silver)!
3. **Two-Pool Risk Selection & Cross-Subsidy Unwinding (Crucial Spillover):**
   - Under the ACA 3:1 age curve, ages 55–64 are **23.8% of Marketplace enrollees but 42.5% of Marketplace expected spending**. Because the 3:1 rating cap compresses their relative premiums below their true cost ratio relative to young adults, **55–64 enrollees are currently cross-subsidized by ages 0–54 inside the ACA single risk pool**.
   - **Result:** If a Medicare Buy-In pulls 55–64 enrollees *out* of the ACA single risk pool into a **separate Medicare Buy-In pool** (self-financing on 55–64 enrollees alone), two opposite-signed effects occur simultaneously:
     1. **ACA Marketplace premiums for ages 0–54 FALL** (potentially 5%–12% depending on 55–64 exit share), generating **secondary federal PTC savings on under-55 Marketplace enrollees**!
     2. **Within the 55–64 Buy-In pool, adverse selection is acute** if the buy-in is community-rated across 55–64: healthy 55–64 workers remain in subsidized ESI, while sicker 55–64 Marketplace, uninsured, COBRA, and early-retiree enrollees select into the buy-in, pushing up the self-sustaining buy-in premium unless risk-pooled with 65+ Medicare (which would create a large federal subsidy from the Medicare Trust Funds to ages 55–64).
4. **Interactions with Existing 55–64 Coverage Margins:**
   - **ACA PTCs & CSRs:** Most buy-in bills allow PTCs (and sometimes CSRs) to be applied to the buy-in. If PTCs remain pegged to the ACA silver benchmark (which just *fell* due to 55–64 leaving the ACA pool!), net buy-in premiums change nonlinearly.
   - **Early retirees & COBRA:** Our base file shows **1.49M retired** and **0.26M unemployed** 55–64 ESI policyholders. Without distinguishing COBRA (paying 102% of full premium) and unsubsidized retiree ESI from active-worker ESI, the model will severely underestimate take-up of a 55–64 buy-in among non-working ESI holders.
   - **Employer offer & early-retirement response:** Employers with older workforces face disproportionate ESI claims from 55–64 workers. A Medicare Buy-In creates strong incentives to drop retiree health benefits (crowd-out) and may induce modest firm offer drops in older industries (though age-discrimination rules prevent employers from dropping *only* 55–64 active workers unless using ICHRAs).
   - **Under-65 Medicare (3.26M in 55–64):** Currently held constant (`cov_medicare_adj == 1`); should remain held constant as statutory SSDI/ESRD Medicare is already heavily subsidized (zero Part A premium, 75% subsidized Part B).

### 4.2 Required Data Inputs & Code Modules for Medicare Buy-In at 55

| Component | Exact Data Inputs Needed | Code Modules to Build / Modify |
|---|---|---|
| **1. Service-Category Spending Split** | MEPS-HC 2023–24 (already local) disaggregated into 4 categories: Inpatient Hospital (Part A), Outpatient + Physician (Part B), Prescription Drugs (Part D), Other/Dental/Vision. | Extend `base_file/R/08_health_spending.R` (or add a companion lookup table by age × spending state `g`) to attach category shares $w_{g, \text{A}}, w_{g, \text{B}}, w_{g, \text{D}}$ for `A_AGE %in% 55:64`. |
| **2. Medicare Benefit & OOP Engine** | CMS 2026 Part A deductible ($1,676+), Part B deductible ($257+) & 20% coinsurance, Part D deductible & $2,100 OOP cap, Medigap Plan G premium/AV, and MA average MOOP (~$5,000–$6,000). | New `choice_model/R/25_medicare_buyin.R`: add `oop_medicare(S_cat, design)` supporting (i) FFS bare, (ii) FFS + Medigap / statutory MOOP, and (iii) MA-like integrated plan; compute exact `E[OOP]`, `Var[OOP]`, and state costs `O` for both 2019 and 2021 utility forms. |
| **3. Medicare Price Ratio & Admin** | CBO WP 2020-08 ratios (2026–2036 path: hospitals ~225–245%, physicians ~145–161%, Rx ~105–115%), FFS admin (2–4%), MA admin/rebate load (~8–10%). | Parameter block in `00_params.R` (`mbi_min_age = 55L`, `mbi_design`, `mbi_rate_mult`, `mbi_admin`, `mbi_pool = c("standalone_55_64", "pooled_65p")`, `mbi_ptc_elig = TRUE`). |
| **4. Choice Set & Family Split** | Existing `asec2026_persons_v4.rds` (42.15M ages 55–64). Note: mixed-age married couples (e.g., 58-year-old spouse + 52-year-old spouse) are common! | Add `MBI` alternative to `cm_alts` (available only when `A_AGE >= mbi_min_age & lawful_present`). For families (`07_family_data.R` / `08_family_utility.R`), add split-couple coverage patterns (`MBI_1 + MKT_2`, `MBI_1 + ESI_2`, `MBI_both`) using the same modular composite hook used for `mBk` (`10_premium_loop.R:116-120`) so `fm_alts` remains tractable. |
| **5. COBRA & Retiree ESI Imputation** | KFF EHBS 2025 full premiums ($9,325 single / $26,993 family, already in `18_ledger.R`) + MEPS-IC / HRS retiree contribution shares. | In `03_singles_data.R` / `07_family_data.R`, flag `is_cobra_proxy = (NOW_OWNGRP == 1 & PEMLR %in% 3:4)` (price at 102% of full premium) and `is_retiree_esi = (NOW_OWNGRP == 1 & PEMLR == 5)` (price at retiree contribution share, sensitivity 30%–70% of full premium). |
| **6. Two-Pool Equilibrium Solver** | Endogenous ACA risk pool + endogenous 55–64 Buy-In pool (if `mbi_pool == "standalone_55_64"`). | Extend `10_premium_loop.R` with a 2-D fixed-point solver `(phi_aca, phi_mbi)`: solve `phi_aca` (with silver loading) and `phi_mbi` (actuarially fair 55–64 buy-in premium) jointly via nested `uniroot` or Broyden/damped iteration. |
| **7. Federal Budget Ledger** | Medicare Trust Fund accounting vs. ACA PTCs. | Extend `18_ledger.R` with: (i) Buy-In premium receipts vs. Buy-In medical outlays (zero net if self-financing; explicit federal deficit cost if pooled with 65+ or subsidized), (ii) PTCs applied to Buy-In vs. ACA PTC savings from younger pool risk improvement, (iii) ESI tax-exclusion offset, (iv) retiree-ESI crowd-out memo. |

---

## 5. Part C: Assessment & Replication Plan for Neale Mahoney (Nov 10, 2026)

### 5.1 Full Extraction from Local Archive (`references/The Case for a Public Option on the ACA Marketplace.html`)

We extracted the complete text and all four embedded exhibit/table images from `references/The Case for a Public Option on the ACA Marketplace.html` and `references/The Case for a Public Option on the ACA Marketplace_files/` (published November 10, 2026 on *Neale's Substack*):

- **Policy Setup & 10-Year Budget Window:** Restoring the ACA Enhanced Premium Tax Credits (EPTCs) starting in the **2028 plan year** over the **FY2027–2036** ten-year budget window (cost: **$340 billion**, vs. ~$370B if restored for 2027; anchored to CBO's September 2025 letter 61734 score of $350B over FY2026–35 extended one year).
- **Provider Reimbursement Tiers:** Against a private Marketplace baseline of *"roughly 150 percent of Medicare rates"*, Mahoney evaluates two public option payment structures:
  1. **125/110 Public Option:** **125% of Medicare for hospitals** and **110% of Medicare for physicians**.
  2. **100/100 ("Medicare rates") Public Option:** **100% of Medicare for both hospitals and physicians** (modeled on the Bennet-Kaine Medicare-X bill).
- **Institutional Design Assumptions:**
  - **Self-financing:** Public option premiums fully cover claims and administrative costs (zero ongoing federal appropriation/subsidy).
  - **Risk adjustment:** Participates in ACA Marketplace risk-adjustment transfers.
  - **Statutory benchmark override (critical!):** *"Importantly, I allow the public plan to play a stronger role in setting the benchmark than a private plan, becoming the benchmark whenever it is cheaper than the second-lowest-cost private silver plan."* (This explicitly resolves the SLCSP vs. LCSP discontinuity by statute, confirming our stress-test #1 below.)
- **Exact Modeling & Scoring Methodology (Technical Note):**
  - Mahoney built a reconstruction of CBO's HISIM2 from public CBO documentation, calibrated to 2025 coverage in CBO's February 2026 baseline and back-tested against published CBO scores.
  - **Crucial two-step scoring shortcut:** Rather than taking raw 10-year dollar totals directly from his HISIM2 reconstruction, he takes **CBO's September 2025 credit cost baseline** (extended one year to FY2027–36), applies CRFB's scalar reductions (**-7%** for the 600% FPL cap; **-20%** for the progressive alternative above 300% FPL), and applies his HISIM2-simulated **percentage saving on total credit spending** (both current-law and enhanced credits):
    - **20% saving on total PTC spending** for the **125/110** public option.
    - **30% saving on total PTC spending** for the **100/100** (Medicare rates) public option.
  - **3-year phase-in:** Savings phase in over three years starting either **January 2029** or **January 2030**.
- **Exact 15-Scenario Appendix Table (FY2027–2036 Net Federal Cost, $ Billions):**

| EPTC Design & Public Option Variant | FY28 | FY29 | FY30 | FY31 | FY32–36 (/yr) | **FY27–36 Total** |
|---|---:|---:|---:|---:|---:|---:|
| **Full Enhanced Credits — No public option** | 30 | 31 | 33 | 35 | 42 | **340** |
| Full EPTC + 125/110 PO, Jan 2029 | 30 | 20 | 13 | 7 | 9 | **114** |
| Full EPTC + 125/110 PO, Jan 2030 | 30 | 31 | 20 | 13 | 9 | **139** |
| Full EPTC + 100/100 PO, Jan 2029 | 30 | 14 | 2 | -7 | -8 | **1** |
| Full EPTC + 100/100 PO, Jan 2030 | 30 | 31 | 14 | 2 | -8 | **38** |
| **Capped at 600% FPL (-7%) — No public option** | 28 | 29 | 31 | 33 | 39 | **317** |
| 600% Cap + 125/110 PO, Jan 2029 | 28 | 18 | 11 | 5 | 7 | **95** |
| 600% Cap + 125/110 PO, Jan 2030 | 28 | 29 | 18 | 11 | 7 | **120** |
| 600% Cap + 100/100 PO, Jan 2029 | 28 | 12 | 1 | -8 | -10 | **-15** |
| 600% Cap + 100/100 PO, Jan 2030 | 28 | 29 | 12 | 0 | -10 | **21** |
| **Steeper Phase-Up >300% FPL (-20%) — No PO** | 24 | 25 | 26 | 28 | 34 | **272** |
| Progressive + 125/110 PO, Jan 2029 | 24 | 14 | 7 | 2 | 3 | **60** |
| Progressive + 125/110 PO, Jan 2030 | 24 | 25 | 14 | 7 | 3 | **84** |
| Progressive + 100/100 PO, Jan 2029 | 24 | 9 | -2 | -11 | -13 | **-45** |
| Progressive + 100/100 PO, Jan 2030 | 24 | 25 | 8 | -3 | -13 | **-11** |

*Implied steady-state total PTC base check:* In FY2032–36, a 20% saving reduces full EPTC net cost by $33B/yr ($42B → $9B) and a 30% saving reduces it by $50B/yr ($42B → -$8B), implying a CBO-anchored total PTC spending base (current law + EPTC) of **~$165B/yr** in FY2032–36.

**Remaining technical details not disclosed in the Substack post:** Mahoney does not publish (a) his exact hospital/physician/Rx/admin weights or administrative load percentage, (b) his utilization offset (if any), (c) separate coverage/uninsured/ESI-drop headcounts, or (d) his HISIM2 source code.

### 5.2 Methodological Comparison: Mahoney vs. `cracking_HISIM2`

| Dimension | Mahoney (Nov 10, 2026) — Verified | `cracking_HISIM2` — Today (`s14` Preset) | Gap & Replication Path |
|---|---|---|---|
| **Base model & data** | Reconstructed HISIM2 calibrated to 2025 coverage (CBO Feb 2026 baseline) | Full singles + families HISIM2 replica calibrated to 2026 CMS/CBO baseline (`asec2026_persons_v4.rds`) | **Aligned** (our model includes real CMS plans, silver-only CSR loading, and endogenous employer offers). |
| **Headline scoring method** | Applies simulated **% PTC savings** (20% for 125/110; 30% for 100/100, 3-yr phase-in) to CBO's FY2027–36 credit baseline ($340B EPTC) | `13_projection.R` reproduces CBO's permanent EPTC enrollment (+3.4M insured, -3.5M ESI), while raw 10-yr gross PTC is **$598B CY / $579B FY** (D34 overshoot vs. CBO ~$434B gross proxy); `18_ledger.R` is single-year only. | **Direct apples-to-apples test ready!** Because Mahoney scores via **% saving on total PTC spending**, `choice_model/R/24_public_option_rf.R` tests whether our model reproduces **20% (125/110)** and **30% (100/100)** PTC savings, and maps them onto Mahoney's CBO-anchored FY2027–36 table (bypassing D34 level bias while also reporting raw model dollars). |
| **Benchmark rule** | Statutory override: PO becomes benchmark whenever cheaper than SLCSP ($\psi = 1.0$) | Default `10_premium_loop.R` scales single representative benchmark by `phi` | `24_public_option_rf.R` implements `po_bench_passthrough` ($\psi \in [0, 1]$) so we replicate Mahoney at $\psi = 1.0$ and stress-test $\psi = 0.50$. |
| **Silver loading** | Not explicitly stated | **Built in** (`solve_premiums_silver()` in `10_premium_loop.R:228`) | **Advantage ours:** we toggle `silver_load = TRUE/FALSE` to quantify CSR-load feedback. |
| **Employer offers & ESI tax offset** | Not disclosed | **Built in** (`11_employer_offers.R` + `18_ledger.R` JCT-style ESI exclusion offset) | **Advantage ours:** we compare household-only vs. permanent employer-offer response. |

### 5.3 Econometric Stress-Tests: Where Mahoney's $340B → $114B–$1B Claim Is Most Vulnerable

Economic theory, CBO 57020, and Mahoney's Technical Note identify **four high-leverage stress tests** that our model should report alongside any replication:

1. **The SLCSP vs. LCSP Benchmark Discontinuity (Biggest Risk to the ~$0 Lower Bound):**
   - Under ACA statute, PTCs track the *second*-lowest-cost silver plan. A single Medicare-priced public option is the *lowest*-cost silver plan. If private insurers cannot match 100%–110% of Medicare rates (because they lack statutory rate-setting authority or Medicare participation tie-ins), the SLCSP remains a private plan!
   - **Stress test:** Sweep benchmark pass-through $\psi \in \{0.25, 0.50, 0.75, 1.00\}$. If $\psi = 0.50$ instead of $1.00$, the federal PTC offset is roughly cut in half—meaning even a 100%-of-Medicare public option would leave a ~$150B–$180B net 10-year cost rather than ~$0.
2. **Baseline Marketplace Payment Ratio (150% vs. 135%–175% of Medicare):**
   - Marketplace plans already use narrow networks and pay substantially less than ESI (~200%+ for hospitals). If baseline Marketplace payment rates average 135% of Medicare rather than 150%, a 125%-of-Medicare public option delivers only a ~7% claims reduction instead of ~17%, slashing savings.
3. **Utilization & Administrative-Load Offsets:**
   - Moving from tight Marketplace HMO/EPO utilization management to Medicare-FFS-style open networks raises utilization ($u_{\text{PO}} \approx 1.05\text{–}1.08$, per CBO WP 2020-08). Pair that with a realistic public-option admin load (5%–6% rather than Medicare FFS's 2%), and a 100%-of-Medicare public option's net premium reduction shrinks by 8–12 percentage points.
4. **Budget Window & Phase-In Arithmetic:**
   - Starting a public option on January 1, 2029 inside a FY2026–2035 window yields only **6.75 fiscal years** of savings against 10 years of EPTC outlays; inside FY2027–2036 it yields **7.75 fiscal years**; and real-world CBO scoring typically phases in Marketplace enrollment/insurer repricing over 2029–2030 (reducing first-year savings by 30–50%).

---

## 6. Recommended Build Sequence for Future Sessions

1. **Wave 1 / Wave 2 — Mahoney Tier-1 Replication & Stress-Test Suite (Built in Wave 1; Ready to Run in Wave 2):**
   - Full Substack post and all four exhibit images verified from `references/The Case for a Public Option on the ACA Marketplace.html`.
   - Built standalone Tier-1 reduced-form module `choice_model/R/24_public_option_rf.R` and companion runner `choice_model/analysis/run_mahoney_public_option.R` (zero modifications to existing `choice_model/R/` files).
   - Run the Wave 2 grid: `125/110` and `100/100` Medicare reimbursement tiers × `po_bench_passthrough %in% c(0.50, 1.00)` × `po_util_mult %in% c(1.00, 1.06)`, comparing household-only vs. permanent employer-offer response and reproducing Mahoney's 15-row FY2027–2036 table.
2. **Session B — Structural Public Option (`PO` Competing Against Private Marketplace):**
   - Add MEPS service-category shares to `base_file/R/08_health_spending.R` and state commercial-to-Medicare ratios.
   - Implement the nested PO-vs-private choice structure, network/stigma shifter $\Delta_{\text{PO}}$, risk-adjustment transfer toggle, and optional ESI firewall removal (`po_drop_firewall`).
3. **Session C — Medicare Buy-In at Age 55 (Ages 55–64):**
   - Implement `choice_model/R/25_medicare_buyin.R` with Part A/B/D + Medigap / MA OOP functions, COBRA/retiree-ESI flags for ages 55–64, mixed-age family split patterns, and the 2-D `(phi_aca, phi_mbi)` two-pool equilibrium solver in `10_premium_loop.R`.
   - Quantify the **cross-pool spillover**: how removing 55–64 (42.5% of Marketplace spending) lowers under-55 ACA premiums and federal PTCs, vs. adverse selection inside a standalone 55–64 buy-in pool.

---

## 7. Wave 2 Replication Results (`run_mahoney_public_option.R`)

Executed `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_mahoney_public_option.R` on `asec2026_persons_v4.rds` (`s14` preset, after Wave 1 bug fixes and `06_gnl.R` speedup; calibration 73.0s). Curated outputs are archived in `results/public_option_mahoney_2026-12/mahoney_po_grid.csv` and `results/public_option_mahoney_2026-12/mahoney_po_10yr_table.csv`.

### 7.1 2026 Steady-State Stress-Test Grid (16 Cells)

Baseline EPTC-only counterfactual (2026 steady state):
- **Household-only (`eo = FALSE`):** Total PTC = **$141.36B** (`phi = 0.9402`)
- **Permanent employer offers (`eo = TRUE`):** Total PTC = **$150.89B** (`phi = 0.9522`)

| Tier | SLCSP Pass-Through ($\psi$) | Util. Mult ($u$) | Employer Offers | Cost Mult ($m_{\text{PO}}$) | Eq. Benchmark ($\phi$) | Total PTC ($B) | **% PTC Saving** | $\Delta$ Uninsured (M) | $\Delta$ MKT (M) | $\Delta$ ESI (M) |
|---|---:|---:|:---:|---:|---:|---:|---:|---:|---:|---:|
| **125/110** | 1.00 | 1.00 | TRUE | 0.754 | 0.695 | 102.16 | **32.3%** | -1.52 | +1.81 | -5.10 |
| 125/110 | 1.00 | 1.00 | FALSE | 0.754 | 0.680 | 94.48 | **33.2%** | -1.74 | +1.77 | -4.64 |
| 125/110 | 1.00 | 1.06 | TRUE | 0.800 | 0.741 | 110.59 | **26.7%** | -1.20 | +1.29 | -3.57 |
| 125/110 | 0.50 | 1.00 | TRUE | 0.877 | 0.821 | 125.51 | **16.8%** | -0.69 | +0.62 | -1.72 |
| 125/110 | 0.50 | 1.06 | TRUE | 0.900 | 0.845 | 130.19 | **13.7%** | -0.53 | +0.44 | -1.30 |
| **100/100** | 1.00 | 1.00 | TRUE | 0.671 | 0.610 | 87.00 | **42.3%** | -2.32 | +3.06 | -9.11 |
| 100/100 | 1.00 | 1.00 | FALSE | 0.671 | 0.594 | 79.74 | **43.6%** | -2.68 | +2.88 | -8.27 |
| 100/100 | 1.00 | 1.06 | TRUE | 0.711 | 0.651 | 94.22 | **37.6%** | -1.92 | +2.40 | -6.95 |
| 100/100 | 0.50 | 1.00 | TRUE | 0.836 | 0.778 | 117.40 | **22.2%** | -0.95 | +0.93 | -2.63 |
| 100/100 | 0.50 | 1.06 | TRUE | 0.856 | 0.798 | 121.33 | **19.6%** | -0.82 | +0.77 | -2.17 |

*(Full 16-row table including all `eo = FALSE` rows is in `results/public_option_mahoney_2026-12/mahoney_po_grid.csv`.)*

### 7.2 Direct Comparison Against Mahoney's FY2027–2036 Table

Mapping our headline full-pass-through (`psi = 1.00, u = 1.00, eo = TRUE`) percentage savings (**32.3%** for 125/110; **42.3%** for 100/100) onto Mahoney's CBO-anchored FY2027–2036 baseline via `po_mahoney_10yr_table()`:

| EPTC Design & Public Option Variant | Mahoney Published (20% / 30%) | Our Tier-1 Reconstruction (20% / 30%) | **Our HISIM2 Headline (32.3% / 42.3%)** |
|---|---:|---:|---:|
| Full Enhanced Credits — No PO | $340B | $339.0B | $339.0B |
| Full EPTC + 125/110 PO, Jan 2029 | **$114B** | $118.4B | **-$17.1B** |
| Full EPTC + 125/110 PO, Jan 2030 | **$139B** | $148.3B | **$31.1B** |
| Full EPTC + 100/100 PO, Jan 2029 | **$1B** | $8.1B | **-$128.0B** |
| Full EPTC + 100/100 PO, Jan 2030 | **$38B** | $52.9B | **-$64.7B** |
| 600% FPL Cap + 125/110 PO, Jan 2029 | **$95B** | $98.5B | **-$34.7B** |
| 600% FPL Cap + 100/100 PO, Jan 2029 | **-$15B** | -$9.9B | **-$143.6B** |
| Progressive (>300%) + 125/110 PO, Jan 2029 | **$60B** | $61.5B | **-$67.4B** |
| Progressive (>300%) + 100/100 PO, Jan 2029 | **-$45B** | -$43.4B | **-$172.7B** |

### 7.3 Surprises, Misses, and Economic Diagnostics (Honest Assessment)

1. **Why our Tier-1 full-pass-through savings (32.3% / 42.3%) overshoot Mahoney's 20% / 30% by ~12 percentage points:**
   - **Fixed-contribution leverage + endogenous risk-pool amplification:** Our `po_params()` baseline combined hospital/physician rate cuts with an 8 pp admin cut (`13% -> 5%`, `admin_mult = 0.916`) and a 5% Rx cut, producing static cost cuts of -24.6% (`125/110`) and -32.9% (`100/100`). Endogenous risk-pool improvement amplified those into -27.0% and -35.9% equilibrium benchmark drops (`phi` falling from `0.952` to `0.695` and `0.610`). Because `PTC = max(Benchmark - cap(income), 0)`, every 1% benchmark drop cuts PTCs by >1.15% on average.
   - **Mahoney's 20% / 30% sits squarely inside our stress-test bracket:** Adding a 6% utilization offset (`u = 1.06`) cuts our savings to **26.7% / 37.6%**; dropping statutory benchmark override to partial pass-through (`psi = 0.50`) cuts them to **16.8% / 22.2%** (`u = 1.00`) or **13.7% / 19.6%** (`u = 1.06`). Thus, Mahoney's 20% / 30% is *not* aggressive given his statutory benchmark override—it is consistent with smaller admin/Rx savings or ~6–10% utilization/network friction.
   - **Key policy vulnerability confirmed:** If Congress omits Mahoney's statutory benchmark override (leaving current ACA SLCSP rules intact, approximated by `psi = 0.50`), PTC savings fall *below* Mahoney's 20% / 30%, leaving a large net 10-year cost (~$150B–$200B for 125/110 and ~$90B–$120B for 100/100).
2. **Major Tier-1 caveat — Off-exchange (`OFF`) ESI crowd-out (-5.1M to -9.1M ESI):**
   - Look at `d_esi_m = -9.11M` vs. `d_mkt_m = +3.06M` and `d_uninsured_m = -2.32M` in the `100/100, psi = 1.0` row. Because Tier-1 scales the entire ACA single risk pool (`MKT` and `OFF` together), unsubsidized off-exchange nongroup plans become 35%+ cheaper, pulling millions of higher-income ESI workers (who are barred from PTCs by the employer firewall) out of ESI and into unsubsidized `OFF` plans.
   - If the public option is **Marketplace-only** (not offered off-exchange) or if Tier-2 models private plans separately from the PO, ESI crowd-out will be substantially smaller. Tier-2 structural modeling (`poB/poS/poG` competing against private `mB/mS/mG` and `oB/oS/oG`) is required before publishing ESI crowd-out or JCT-style ESI tax-exclusion offsets.
3. **Employer-offer feedback on PTC savings is minor (-0.3 to -1.3 pp):** Across every cell in the grid, enabling permanent employer-offer drops (`eo = TRUE`) reduces the % PTC saving by only 0.3 to 1.3 percentage points relative to household-only (`eo = FALSE`).

---

## 8. Wave 3 Tier-2 Structural Public Option Results

Code: `choice_model/R/25_public_option_struct.R` (on-exchange `MKT` carries the PO cost multiplier; off-exchange `OFF` stays at private rates; `delta_po` utility shifter; exact log-sum WTP for employer-offer drops; net deficit = PTC change + Medicaid change - ESI tax-exclusion revenue gain). Runner: `choice_model/analysis/run_public_option_tier2.R` (20 cells, exit 0, same `s14` base and EPTC-only reference). Outputs: `results/public_option_mahoney_2026-12/tier2/po_tier2_{grid,10yr_table}.csv`.

Tier-2 EPTC-only reference (2026 steady state): household-only PTC $144.76B (net vs current law +$42.66B); permanent employer offers PTC $153.35B (net +$46.06B).

### 8.1 Tier-1 vs Tier-2, headline cells (`psi = 1.0`, `u = 1.0`, `delta_po = 0`, permanent offers)

| Metric | 125/110 Tier-1 | 125/110 Tier-2 | 100/100 Tier-1 | 100/100 Tier-2 | Mahoney |
|---|---:|---:|---:|---:|---|
| % PTC saving | 32.3% | **31.2%** | 42.3% | **40.9%** | 20% / 30% |
| Δ ESI (M) | -5.10 | **-1.43** | -9.11 | **-2.65** | not published |
| Δ off-exchange (M) | not split | -0.10 | not split | -0.18 | not published |
| Δ Marketplace (M) | +1.81 | +2.02 | +3.06 | +3.63 | not published |
| Δ Uninsured (M) | -1.52 | -0.25 | -2.32 | -0.41 | not published |
| Δ net federal cost vs EPTC-only ($B/yr, CY2026) | n/a | **-57.3** (PTC -47.9, Medicaid -2.6, ESI revenue gain +6.8) | n/a | **-79.0** (PTC -62.8, Medicaid -4.4, ESI revenue gain +11.9) | n/a |

(Tier-1 Δ uninsured and Δ MKT are from `results/public_option_mahoney_2026-12/mahoney_po_grid.csv`; Tier-1 netted off-exchange into one pool, so the OFF column is not comparable.)

### 8.2 Stress grid (`delta_po = 0`, permanent offers; household-only rows are in the CSV)

| Tier | `psi` | `u` | % PTC saving | Δ ESI (M) | Δ Uninsured (M) | Δ net federal ($B/yr) |
|---|---:|---:|---:|---:|---:|---:|
| 125/110 | 1.0 | 1.00 | 31.2% | -1.43 | -0.25 | -57.3 |
| 125/110 | 1.0 | 1.06 | 25.8% | -0.99 | -0.18 | -46.4 |
| 125/110 | 0.5 | 1.00 | 16.2% | -0.45 | -0.09 | -28.2 |
| 125/110 | 0.5 | 1.06 | 13.3% | -0.33 | -0.05 | -23.0 |
| 100/100 | 1.0 | 1.00 | 40.9% | -2.65 | -0.41 | -79.0 |
| 100/100 | 1.0 | 1.06 | 36.1% | -1.98 | -0.34 | -67.9 |
| 100/100 | 0.5 | 1.00 | 21.5% | -0.71 | -0.13 | -38.0 |
| 100/100 | 0.5 | 1.06 | 19.0% | -0.58 | -0.12 | -33.4 |

### 8.3 Network and stigma shifter (`psi = 1.0`, `u = 1.0`, permanent offers)

| Tier | `delta_po` ($/yr) | % PTC saving | Δ ESI (M) | Δ MKT (M) | Δ Uninsured (M) | Δ net federal ($B/yr) |
|---|---:|---:|---:|---:|---:|---:|
| 125/110 | 0 | 31.2% | -1.43 | +2.02 | -0.25 | -57.3 |
| 125/110 | -300 | 35.6% | -0.04 | -0.54 | +0.94 | -59.4 |
| 125/110 | -600 | 39.9% | +1.18 | -2.99 | +2.21 | -62.0 |
| 100/100 | 0 | 40.9% | -2.65 | +3.63 | -0.41 | -79.0 |
| 100/100 | -300 | 44.7% | -1.04 | +0.76 | +0.80 | -79.1 |
| 100/100 | -600 | 48.4% | +0.42 | -1.97 | +2.10 | -79.6 |

### 8.4 Findings, surprises and misses

1. **The Tier-1 ESI artifact is confirmed and fixed.** Holding off-exchange plans at private rates cuts ESI exit from -5.1M to -1.4M (125/110) and -9.1M to -2.7M (100/100). Off-exchange exits are only 0.1M to 0.2M, so the Tier-1 story that off-exchange plans pulled ESI workers was mostly the cheap unsubsidized pool; most Tier-2 ESI loss now comes through subsidized Marketplace entry and employer drops (2.5M offers lost in every permanent-offer cell, a figure that barely moves with the policy).
2. **% PTC saving barely changed (32.3% to 31.2%; 42.3% to 40.9%), so the overshoot versus Mahoney's 20% and 30% stands.** Tier-2 does not reconcile us to Mahoney. His numbers sit between our `u = 1.06` cells (25.8% / 36.1%) and our `psi = 0.5` cells (16.2% / 21.5%). That means his result is consistent with either a smaller effective cost cut than our 13% to 5% admin assumption plus 5% Rx cut, or some benchmark leakage. The admin and Rx weights are my assumptions, not his (he does not publish them), so this is a calibration gap, not a verified disagreement.
3. **Stigma raises measured PTC savings, which is the wrong reason.** At `delta_po = -600`, % PTC saving rises to 39.9% / 48.4% because 3.0M / 2.0M fewer people enroll, uninsurance rises by 2.1M to 2.2M, and ESI rises. Savings come from less coverage, not cheaper premiums. Any headline savings number should be reported with its coverage change beside it.
4. **Net federal cost falls by more than the PTC line alone** (PTC -47.9 plus Medicaid -2.6 plus ESI revenue gain 6.8 in the 125/110 headline) because ESI exit raises taxable wages in the JCT-style offset. Per the ledger notes, treat the Medicaid line and the ESI line as upper bounds; this is CY2026 steady state, not a fiscal-year path, and not directly comparable to Mahoney's FY2027-36 table.
5. **Uninsurance effect is small (-0.25M to -0.41M).** Without a subsidy-eligibility change, a cheaper benchmark mostly moves people between plans; this matches CBO 57020's statement that the net effect on subsidized enrollment would be relatively small.
6. **Not done (flagged):** the 10-year table in `po_tier2_10yr_table.csv` reuses Mahoney's own CBO-anchored dollar baseline with our Tier-2 percentages, so it inherits his baseline, not our D34 gross-PTC level. The ledger is not wired into the 2026-36 projection loop, no risk-adjustment toggle is implemented (the PO is assumed pooled), and no private-insurer repricing response beyond `psi` is modeled.

---

## 9. Wave 4 Medicare Buy-In at 55 Results

Code: `choice_model/R/26_medicare_buyin.R` (default OFF, `mbi_*` in `cm_params()`), data `choice_model/data/meps_55_64_service_shares.csv` (MEPS-HC 2023-24, ages 55-64, by spending group), runner `choice_model/analysis/run_medicare_buyin.R`, test `choice_model/tests/test_medicare_buyin.R` (in `run_gates.sh`). Pre-registered before any equilibrium run (`docs/research/preregistrations/mbi_55_prereg.md`, `965a49d`). Full write-up and grading: `docs/research/results/mbi_55_results.md`. Outputs: `results/medicare_buyin_2026-12/`.

**Build.** Medicare OOP engine on Medicare-priced spending (CBO WP 2020-08 ratios 2.282 hospital, 1.466 physician, 1.125 Rx; 2026 CMS cost sharing), three designs (FFS + Plan-G-style wrap, MA with $5,421 MOOP, bare FFS). Singles get an `MBI` alternative; families get buy-in variants inside existing GNL columns (mBk composite pattern; covers `MBI_1 + MKT_2`, `MBI_1 + ESI_2`, all on the buy-in). Two pools solved jointly: ACA single risk pool with silver loading, and a community-rated 55-64 buy-in pool (outer secant on the premium, inner ACA root). Optional COBRA (102%) and retiree (30-70%) ESI repricing. Ledger: PTC (buy-in and ACA, units with vs without an eligible member), Medicaid, ESI exclusion (on/off budget), buy-in receipts vs outlays, retiree memo.

**Disclosed code error.** The first batch (v1) offered the same "everyone on the buy-in" family pattern in up to seven GNL columns and roughly doubled take-up (5.01M vs 2.53M). Fixed, tested, rerun once (v2). v1 outputs kept in `v1_duplicate_variant_bug/`.

| Cell (v2) | P | P / P_pop | Enrollees | dUN | dESI | ACA phi | dPTC | Net federal |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Headline: FFS + wrap, standalone, PTC on | $11,513 | 1.02 | 2.53M | -1.76M | -0.54M | -4.1% | +$5.4B | **+$3.2B** |
| Same, pooled premium | $11,282 | 1.00 | 2.63M | -1.84M | -0.56M | -4.2% | +$5.3B | +$3.5B |
| MA, standalone, PTC on | $8,159 | 0.78 | 2.04M | -1.32M | -0.20M | +0.1% | +$4.4B | +$3.7B |
| Bare FFS, standalone, PTC on | $5,520 | 0.58 | 3.25M | -1.78M | -0.79M | +2.7% | +$5.0B | +$1.9B |
| FFS + wrap or MA, standalone, no PTC | VOID: enrollee cost above premium at every premium tried ($5.4k to $16.3k) | | | | | | | |

**Findings.**
1. **The credit rule drives the score.** With the credit pegged to the age-rated silver benchmark and a community-rated buy-in premium, the buy-in is free for many credit-eligible people in their 60s. Uninsured fall 1.76M (pre-registered: 0.1M to 0.8M) and PTC rises $5.4B (pre-registered: a fall), with $24.9B of credits applied to buy-in premiums. The ACA benchmark still falls 4.1%, saving $2.7B on units with no 55-64 member.
2. **Selection depends on the benefit design.** The wrap design attracts slightly sicker enrollees (premium 2% above the cohort average). Bare FFS and the MA cap attract healthier ones (premium 22% to 42% below), and the ACA benchmark then rises.
3. **Without the credit, the rich standalone pools have no equilibrium** (adverse-selection spiral; cells void under the pre-registered rule).
4. **COBRA/retiree repricing barely matters** (+0.02M take-up), as pre-registered: even 102% of an average single ESI premium is below a $11,500 buy-in premium for this cohort.
5. Not modeled: employer offer response, induced utilization, 65+ pooling, 10-year path. Diagnostic numbers only (D34).
