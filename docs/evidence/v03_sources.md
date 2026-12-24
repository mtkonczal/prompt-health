# PROMPT Core v0.3 Source Extraction & Phase 0 Audit (`v03_sources.md`)

Date: 2026-12-18 (branch `v0.3`, amended after Phase 1 referee reviews from Claude Opus 5.5 and Codex Astra). All calculations below are read-only extractions from local files, published reports, and Tier 1 / base-file code audits. No v0.3 behavioral code edits or `offers = "none"` policy runs were executed prior to locking `docs/evidence/prereg_v03.md`.

---

## 1. Tebaldi (2025) Online Appendix Tables S2 & S3: Income Slope of the Premium Coefficient

- **Source on disk:** `references/external/tebaldi_2025_restud/2025_Tebaldi_RESTUD_estimating_equilibrium_health_insurance_exchanges.pdf` (RES 92(1): 586-620, Appendix A p. 615, Table 2 p. 594) and `2025_Tebaldi_RESTUD_online_appendix_rdae020.pdf` (Tables S2-S4, pp. xi-xiii).
- **Sample scope:** Subsidized Covered California adults aged 26-64 without dependent children, income 138-400% FPL (100-400% statutory; 138-400% under California Medicaid expansion), 2014-2017 (N = 3,381,971 enrolled; N = 12,433,055 ACS eligible). Mean income in Table 2 is **214.2% FPL** (SD 63.7) in the Enrolled panel and **233.6% FPL** (SD 75.5) in the Eligible panel.
- **Specification & verified units:**
  - Indirect utility: $u_{ijmt} = -\alpha_t(z_i)\,p_{ijmt} + \delta_{jmt}(z_i, \theta_i) + \varepsilon_{ijmt}$, where $\alpha_t(z_i) = \alpha_t^{0,k} + \alpha_t^{1,k} \cdot z_i^{\text{Inc}}$ for age bin $A_k$ ($k = 1, \dots, 7$) and year $t \in \{2014, 2015, 2016, 2017\}$.
  - $p_{ijmt}$ is annual premium paid in **$000/year** (2014-2017 dollars; verified in Table S4 header: `"Coefficient on premium ($000/year)"`).
  - $z_i^{\text{Inc}}$ is household income in **% FPL** (5% FPL bins, 100-400). Cross-check against Table S4: evaluating $\alpha_t^{0,k} + \alpha_t^{1,k} \cdot 214.2$ across the 28 age-year cells gives mean `1.332`, median `1.268`, P10 `1.033`, P90 `1.654`, matching Table S4's sample-weighted `1.364`, `1.322`, `1.012`, `1.789`. Because $z_i^{\text{Inc}}$ is dimensionless (% FPL), CPI-U deflation enters linearly on $p$ only (not squared), and log-log income slopes of $\alpha$ are unit-free and CPI-U invariant.

### Exact Table S2 & S3 Coefficients ($\alpha^0$ and $\alpha^1$, SEs in parentheses)

| Age bin | 2014 $\alpha^0$ | 2014 $\alpha^1$ | 2015 $\alpha^0$ | 2015 $\alpha^1$ | 2016 $\alpha^0$ | 2016 $\alpha^1$ | 2017 $\alpha^0$ | 2017 $\alpha^1$ |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 26-31 | 2.309 (0.266) | -0.00151 (0.00107) | 2.191 (0.226) | -0.00265 (0.000788) | 1.725 (0.176) | -0.00213 (0.000600) | 1.361 (0.181) | +0.000563 (0.000662) |
| 32-37 | 1.769 (0.253) | +0.000881 (0.00101) | 1.820 (0.203) | -0.00133 (0.000709) | 1.357 (0.155) | -0.00134 (0.000526) | 1.238 (0.203) | +0.00138 (0.000735) |
| 38-43 | 1.525 (0.209) | -0.0000874 (0.000776) | 1.512 (0.173) | -0.00111 (0.000606) | 1.526 (0.175) | -0.00121 (0.000611) | 1.029 (0.167) | +0.000774 (0.000605) |
| 44-49 | 1.536 (0.218) | +0.000886 (0.000909) | 1.799 (0.189) | -0.000939 (0.000700) | 1.560 (0.148) | -0.00154 (0.000518) | 1.256 (0.146) | -0.00000953 (0.000492) |
| 50-55 | 1.359 (0.174) | +0.000781 (0.000716) | 1.472 (0.155) | -0.00000543 (0.000607) | 1.310 (0.120) | -0.000918 (0.000432) | 1.236 (0.125) | -0.000400 (0.000440) |
| 56-61 | 1.321 (0.130) | -0.000109 (0.000490) | 1.036 (0.123) | +0.00102 (0.000504) | 1.169 (0.105) | -0.000450 (0.000396) | 1.106 (0.103) | +0.0000457 (0.000361) |
| 62-64 | 0.917 (0.102) | +0.000142 (0.000388) | 1.209 (0.108) | -0.000408 (0.000397) | 0.895 (0.0848) | -0.000212 (0.000307) | 0.807 (0.0830) | +0.000297 (0.000289) |

### Matched Income-Slope Target & Diagnostics

- **Matched age-FE WLS projection (Primary Tier 1 target, per referee review):** Projecting Tebaldi's published $\ln(\alpha_t^{0,k} + \alpha_t^{1,k} \cdot \text{fpl\_proj}_i)$ onto $\ln(\text{fpl\_proj}_i)$ + 7 age-bin fixed effects on PROMPT's exact fixed v0.2.5 baseline Tebaldi universe (`singles` + `childless family adults` aged 26-64, `fpl_proj` in `138-400%`, `ptc > 0`, no dependents, weighted by baseline Marketplace enrollment mass) yields by year:
  - 2014: **`+0.01374`**
  - 2015: **`-0.08503`**
  - 2016: **`-0.21072`**
  - 2017: **`+0.04991`**
  - **Equal-year mean: `-0.05803`**, **between-year SE (`SD / sqrt(4)`): `0.05834`**.
- **Reference local elasticity at 214.2% FPL (descriptive cross-check):** Assuming zero intercept-slope covariance, the equal-year mean of yearly IVW local elasticities is `-0.02873` (`SD / sqrt(4) = 0.04940`; with intercept-slope correlation `-0.9`, `-0.05382`). Unweighted 28-cell mean is `-0.0571`.
- **PROMPT v0.2.5 baseline diagnostic ($\eta = 0$, read-only):** On the exact same Tebaldi universe, PROMPT's finite-difference marginal utility of premium $\tilde{\alpha}_i = -\Delta V_i / (0.120 \cdot n_{\text{mkt}})$ for the real `+$165.56/yr` (`$120` in 2014-2017$) Marketplace shock has an age-FE WLS log-log slope of **`-0.7915`** against `fpl_proj` (singles MKT-weighted; `-0.8770` against annual `fpl`). Also note that `18.0%` of Tebaldi's `138-400%` `fpl_proj` Marketplace mass has annual `fpl > 400%` (mean annual `fpl = 423.8%` in the `300-400%` `fpl_proj` bin), which motivates evaluating the `[138, 400]` income clamp on fixed baseline `fpl_proj_base` rather than annual `fpl`.

---

## 2. Employer-Offer Module Code & Tier 1 Plumbing Audit (Pre-Policy)

Read-only audit of `choice_model/R/11_employer_offers.R`, `choice_model/R/18_esi_contrib.R`, `choice_model/data_build/build_synthetic_firms.R`, `choice_model/validation_v2/tier1_offer_experiment.R`, and `choice_model/validation_v2/tier1_offer_crosswalk.R` (before any `offers = "none"` policy run) uncovered **three demonstrable Tier 1 / offer-module defects**:

1. **Defect 1: Unmatched private workers left with zero signal (`tier1_offer_experiment.R:69-72`).**
   - `firms$workers[private == TRUE]` includes 13.33M workers (10.7%-12.5% of every firm-size stratum) who are held-constant or non-head family members not in `c(holders$pid, gain$nh$pid)`.
   - `tier1_firm_signal()` initializes `signal <- numeric(nrow(firms$workers))` to `0` and only fills matched `ids`, leaving `signal = 0` (`p1 - P0 = 0`) for all 13.33M unmatched workers even though they carry coworker links in `firms$M` and enter the AFG denominator `sum(wgt * P0)` in `tier1_offer_elasticities()` with full weight.
2. **Defect 2: Non-offering workers (`gain$nh`) receive zero employer-premium tax-price shock (`tier1_offer_experiment.R:20-35, 65`).**
   - `tier1_offer_elasticities()` sums over ALL private workers (`holders` + `gainers` + `unmatched`). Non-offering workers (`gain$nh`: 27.47M private workers) account for **39.6%** of the `lt25` denominator (`wgt * P0`), **30.9%** of `s25_99`, **17.2%** of `s100_999`, and **13.5%** of `s1000p`.
   - Zero wage pass-through for non-policyholders is intentional when an existing firm drops an offer (`18_esi_contrib.R:164-165`), but applying that state to a universal 10% ESI tax-price shock leaves all 27.47M non-offering workers (whose coworker pools are stratified by `offer` in `build_synthetic_firms.R:68`) with `mean_dw_own = -$6.10` to `-$9.21` and `mean_signal = -$9.30` to `-$12.98` (vs. `-$622` to `-$778` for `holders`).
   - **Distortion on Tier 1 AFG calibration:** Because 24%-51% of the AFG denominator receives zero or ~1% of the shock, the v0.2.5 calibrator inflated `offer_kappa_size` so that PROMPT's actual offering establishments (`holders`, the only units that drop offers in policy runs) exhibit exact AFG drop elasticities of **`-1.969` (`0-49`, 2.42x AFG's `-0.813`), `-0.406` (`50-499`, 1.55x AFG's `-0.262`), and `-0.163` (`500+`, 1.33x AFG's `-0.123`)**.
   - **Observed vs. expected offers comparison (`firms$workers[private == TRUE]`):**

| Size class | All private workers (M) | Observed offer workers (M) | Expected `wgt * P0` (M) | Matched private `holders` (M) |
|---|---:|---:|---:|---:|
| `lt25` | 21.74 | 9.53 | 7.72 | 8.63 |
| `s25_99` | 16.22 | 9.81 | 13.17 | 8.91 |
| `s100_999` | 23.65 | 18.58 | 22.59 | 17.01 |
| `s1000p` | 56.66 | 46.61 | 54.67 | 42.92 |

   - Because `P0` comes from external MEPS-IC tables (not CPS internal margins), `M` is stratified by `offer`, and `holders` covers modeled singles/heads (leaving 7.70M of 101.98M total holders outside `firms$workers`), `holders_drop` is justified as **direct estimand alignment with the policy drop mechanism `d = max(0, 1 - P1/P0)`**, not an unqualified Bayes identity.
3. **Defect 3: Public-sector employers drop coverage using private-sector AFG elasticities (caught by Claude Opus 5.5).**
   - `firms$workers` contains **21.77M government workers (`private == FALSE`, `LJCW %in% 2:4`)**, including **18.37M offer holders** (`14.27M` in `s1000p` with CPS-based `mean_P0 = 0.847` vs. private MEPS-IC `0.965`, giving government workers a logit slope `1 - P0 = 0.153` that is **4.3x larger** than private `1000+` firms!).
   - AFG (2014) is strictly private-sector establishments (`tier1_offer_crosswalk.R:27` filters `workers$private == TRUE`); public-sector employers are tax-exempt governments and should not drop or add ESI offers using private-sector tax-price elasticities.

### Symmetry & Other Employer-Offer Checks
- Checked for defects that could *understate* offer drops: among `holders`, non-policyholders (`is_ph == FALSE`, 20%-25% of holders) also receive `expect_wage = 0` in AFG (`mean_dw = -$24` to `+$8.66` vs. `-$843` to `-$963` for policyholders), slightly attenuating `holders`' mean `signal` and thus slightly *raising* `kappa` under `holders_drop` (conservative against over-cutting `kappa`).
- `offer_mix = "own_cell"` is overwritten by `eo_firm_rates()` for all workers in `firms$workers` (fallback only for the 7.70M holders outside `firms$workers`).
- Coworker WTP weight `(1 + percentile) / 3` (`build_synthetic_firms.R:58, 88`): HISIM2 assumption, tested via an equal-weight sensitivity arm in Phase 3.

---

## 3. Independent Sources for HISIM2 Assumptions & Hand-Set Constants

### 3.1 Nest Parameter $\mu$ (MKT / OFF)
- **Primary source:** **Saltzman (2019)**, *"Demand for health insurance: Evidence from the California and Washington ACA exchanges,"* *Journal of Health Economics* 63: 197-222; exact nested-logit parameter table verified from the June 2018 Wharton working paper Table 12 (`https://faculty.wharton.upenn.edu/wp-content/uploads/2017/02/ACA-Demand-Paper.pdf`; local JHE PDF not yet archived in `references/`, disclosed in `MANIFEST.md`).
  - **Exact Table 12 nesting parameter ($\lambda$) estimates:**
    - California: base **`0.308`**, inertia **`0.363`**, cheapest-plan **`0.328`** (SE `~0.020-0.022`).
    - Washington: base **`0.356`**, inertia **`0.564`**, cheapest-plan **`0.405`**.
    - Mean of the four non-inertia specifications: `(0.308 + 0.328 + 0.356 + 0.405) / 4 = 0.34925` -> **`0.35`**.
  - **Structural-transfer disclosure & firewall ruling:** (1) Saltzman (2019) nests 15-30 insurer x metal exchange plans against uninsured; transferring $\lambda = 0.35$ to PROMPT's 3-tier metal nest (`mB, mS, mG`), to `OFF`, and to family `MKT`/`OFF` is an explicit structural transfer assumption. `mu_family["ESI"] = 0.5` and `mu_family["PUB"] = 0.5` stay disclosed HISIM2 assumptions. (2) Adopting Saltzman (2019) for $\mu$ **retires Saltzman (2019) from held-out checks everywhere**. **Tebaldi (2025) Table 3 row 4** and **2018 Silver Loading** remain strictly held out.

### 3.2 Medicaid OOP Share (`mcd_oop_share`, replacing hand-set `0.02`)
- **Reproducible extraction script & output:** `choice_model/data_build/meps_medicaid_oop_share.R` -> `choice_model/data/meps_2023_2024_medicaid_oop_share.csv`.
- **Source on disk:** AHRQ MEPS-HC 2023 (`data/raw/meps/h251_2026-11-24/h251.dta`) and 2024 (`data/raw/meps/h256_2026-11-24/h256.dta`).
- **Exact definition:** Pooled 2023-2024 person-weighted aggregate $\sum w_i \text{TOTSLF}_i / \sum w_i \text{TOTEXP}_i$ among **full-year Medicaid-only enrollees aged 0-64** using the 12 edited monthly indicators (`MCDJA..MCDDE` with `X` suffix `== 1`), no private coverage (`PRVEV != 1`), no Medicare (`MCREV != 1`), and `PERWT > 0` (independently reproduced by Codex Astra to 7 digits: `0.0290752`; unsuffixed monthly indicators give `0.028827`).
- **Computed values:** 2023 (`n = 2,549`, 42.96M) `0.03036`; 2024 (`n = 2,443`, 41.47M) `0.02815`; **pooled 2023-2024 <65 = `0.0291`** (adults 19-64 `0.0322`; children 0-18 `0.0229`).

### 3.3 ESI Plan Design & 2026 Premium Growth (`esi_plan`, `esi_prem_growth_2026`)
- **Sources:** Local KFF EHBS 2025 (`references/external/kff_ehbs_2025/Employer-Health-Benefits-Survey-2025-Annual-Survey.pdf`) + 28th Annual KFF EHBS 2026 (`https://www.kff.org/health-costs/2026-employer-health-benefits-survey/`, Figure 7.9 and Figure 7.41 PNG verified directly; full 2026 PDF not yet archived locally, disclosed in `MANIFEST.md`).
- **Representative ESI single plan design (`esi_plan`):**
  - **Deductible `D = 1733`:** KFF EHBS 2026 **Figure 7.9** directly reported average general annual single deductible across **all covered workers** (including zero-deductible plans).
  - **Coinsurance `c1 = 0.20`:** KFF EHBS 2025 p. 123 & 2026 average coinsurance for hospital admissions and outpatient surgery (physician office visits 19%).
  - **Out-of-pocket maximum `M = 4573`:** KFF EHBS 2026 **Figure 7.41** visually verified all-firm average single in-network OOP maximum (small firms `$5,424`, large firms `$4,328`, >99% of covered workers).
- **Premium growth (`esi_prem_growth_2026 = 1.050`, replacing `1.06`):** KFF EHBS 2026 realized total premium growth (`$9,325 -> $9,804`, `+5.14%` single; `$26,993 -> $28,303`, `+4.85%` family; KFF headline `5%`), scaling local verified 2025 size-bin distributions (`choice_model/data/kff_ehbs_2025_esi_contrib.csv`). Verified that every live ledger caller (`18_ledger.R:576, 731`, `26_medicare_buyin.R:1017`, `28_public_option.R:562`, `13_projection.R:160`) reads `prm$esi_prem_growth_2026` (never the fallback constant `LEDGER_ESI_GROWTH_2026 = 1.06`). *Disclosure:* KFF 2026 worker payroll contributions grew faster (`+16%` single to `$1,672`; `+9%` family to `$7,471`) than total premiums (`+5%`); 2025 size-bin distributions scaled by `1.050` hold worker shares at 2025 levels.

### 3.4 Thin-Cell Shifter Audit (W12, Reconciled)
- Under v0.2.5's 8 age bands (`c(25, 31, 37, 43, 49, 55, 61)`) vs. CBO's 3 age bands (`<=30, 31-50, 51+`, using `hu$head_age` for families):
  - Singles thin (`< 25` unweighted observed choosers): `ESI 14/40 -> 0/15`, `MKT 13/40 -> 2/15`, `OFF 39/40 -> 12/15`, `MCD_elig 23/40 -> 5/15`, `MCD_rep 21/40 -> 2/15`.
  - Families thin: `ESI 3/40 -> 0/15`, `MKT 11/40 -> 3/15`, `OFF 26/40 -> 6/15`, `MCD_elig 9/40 -> 3/15`, `MCD_rep 9/40 -> 0/15`.
- Applying Tebaldi's 8 age cuts only to `c("MKT", "ESI")` while keeping CBO's 3 age bands for `OFF`, `MCD_elig`, and `MCD_rep` eliminates severe W12 OFF/MCD fragmentation while preserving exact Tebaldi age-bin calibration on `MKT` and `ESI`.

---

## 4. Phase 0.3 Scope Decomposition of the `>400% FPL` Expiration Miss (Read-Only, Non-Informative to Calibration)

From `results/evidence/validation_v2/tier2_real_world_scorecard_v025.csv` (recorded for interpretation only; strictly barred from informing $\eta$ or `beta_fpl_hi`):
- **Marketplace `>400% FPL`:** drops from `2.434M` to `1.852M` = `-0.582M` (`-23.9%`) vs. Families USA OEP reference `-34.7%` (preregistered effectuation band `-35%` to `-55%`).
- **Individual market (MKT + OFF) `>400% FPL`:** drops from `2.768M` to `2.234M` = `-0.534M` (`-19.3%`).
- **Off-exchange substitution:** Off-exchange `>400% FPL` rises from `0.335M` to `0.382M` (`+0.048M`, `+14.3%`), absorbing `8.2%` of Marketplace exits. OEP selections omit subsequent February non-payment attrition. Off-exchange substitution does not explain the 11+ pp gap.
