# PROMPT methods: how the model works

This describes the model as it runs today. For results, see [results and known problems](results_and_known_problems.md) and [what the model covers](policies.md). It is written from the code. Where a statement rests on another document, the source is named. Anything not confirmed in code is marked "(unverified)".

Code references use the form `file.R: function()`. Unless noted, R files are in `choice_model/R/`. The settings are in `choice_model/settings.R`, read by `00_params.R: cm_params()`.


---

## 1. What PROMPT is and is not

PROMPT is a microsimulation of health insurance coverage for the U.S. population under 65. It predicts, for each household unit in a survey file, the probability of choosing each available coverage alternative; solves for nongroup premiums that balance the individual-market risk pool; lets employers drop or add offers in response to a policy; and books the federal cost of premium tax credits (PTC), Medicaid/CHIP, and the tax exclusion for employer coverage. Two policies depart from this. MediKids enrollment is assumed from published sign-up rates, and Medicare for America has its own accounting and firm rules (Section 9).

Its architecture follows CBO's HISIM2 (the 2019 code release and the 2021 specification described in `hisim2_spec/`). It departs from HISIM2 in data, in several structural choices, and above all in calibration: no behavioral parameter is fit to a CBO policy score (Section 12).

**Framing.** Each scored policy is a comparison of two steady states in one year. The base year is 2026, calibrated once to observed coverage. A policy changes premiums, credits, eligibility, or offers; the model re-solves choices, premiums, and offers to a new equilibrium; the score is scenario minus base. There is no dynamics within the scored year, no enrollment inertia, and no lagged premium setting. The one exception is employers, who can be made to adjust gradually (Section 8.6).

**Units.**
- Dollars are annual 2026 dollars. In projection years the model works in 2026 income-equivalent dollars, but the ten-year budget results are reported in each year's current dollars (Section 11).
- Persons are reported in millions; fiscal lines in billions of dollars per year, deficit-increasing positive.
- Coverage is a point-in-time concept (CPS coverage at interview).
- Income is HIU disposable income for utility and tax-unit MAGI as a percent of the HHS poverty guideline for eligibility and credits.

**Scope limits.** People 65 and over are outside the choice model. Single-person HIUs aged 65+ are dropped from the singles file entirely (`03_singles_data.R: build_singles()`). Members 65+ of larger HIUs are held constant (`07_family_data.R: fm_member_held_constant()`). Several groups under 65 are also held at their observed coverage (Section 2.3).

---

## 2. Population and data

### 2.1 The base file

The person file is `data/processed/base_file/asec2026_persons_v6_areas.rds`, built from the Census Bureau's 2026 CPS ASEC public-use files. Income refers to tax year 2025. Coverage is measured at interview (February to April 2026). The build chain:

The table follows file numbering. The build order differs: `build_v5.R` reweights (10) before the Medicaid adjustment (09) and the Marketplace adjustment (11), so the Medicaid targets apply to the reweighted population.

| Step | Code | What it does |
|---|---|---|
| Read, code coverage | `base_file/R/01_read_asec.R`, `02_coverage.R` | CBO coverage categories from the `NOW_*` items. Person weight `MARSUPWT / 100`. In v5+, people whose only coverage is IHS are recoded insured under "other" (D39b, `base_file/build_v5.R`). |
| HIUs | `base_file/R/03_hiu.R` | Health insurance units (Section 2.2) |
| Tax units | `base_file/R/05_tax_units.R`, `tax_units/` | R translation of CBO's CPS tax-filing-unit model |
| Legal status | `base_file/R/07_legal_status.R`, `R/legal_status/` | R translation of CBO's legal-status model, raked to OHSS controls, seed 731 |
| Taxes and eligibility | `base_file/R/06_taxes_eligibility.R`, `policyengine/run_pe.py` | PolicyEngine-US 2.153.8 on CBO tax units (Section 2.4) |
| Health spending | `base_file/R/08_health_spending.R`, `R/health_spending/` | 16-state spending distribution per person (Section 2.5) |
| Medicaid adjustment | `base_file/R/09_medicaid_adjust.R` | Imputes Medicaid to CBO levels (Section 2.6) |
| Reweighting | `base_file/R/10_reweight.R` | CBO's adjusted CPS weights, stage 1 only in v5/v6 |
| Marketplace adjustment | `base_file/R/11_marketplace_adjust.R` | Relabels off-exchange reporters and maps projected income to CMS (Section 2.6) |
| Wealth | `base_file/R/12_wealth.R` | SCF 2022 net worth and liquid assets by predictive mean matching |
| v6 spending reimputation | `base_file/build_v6.R` | Re-imputes spending on the reweighted file with no level scalar |
| Rating areas | `choice_model/data_build/assign_rating_areas.R` | One seeded PY2026 rating area per HIU in the 30 HealthCare.gov states |

**Weights.** `base_file/build_v5.R` calls `reweight_to_cbo(..., stage2_ss_area = FALSE)`, and `build_v6.R` asserts that `wgt` equals `wgt_cbo_civ`. Base-year weights are therefore CBO's published adjustment factors for the civilian noninstitutional population (by age, sex, detailed race and Hispanic origin; CBO 57059 "Adjusted CPS Weights"). They are not scaled to the Social Security area population. The gap to the SS-area total is saved as a bridge (`base_file/output/population_scope_bridge_v6.csv`).

### 2.2 Health insurance units and member types

An HIU is the set of people one family policy could cover (`base_file/R/03_hiu.R`):
- married couples share an HIU;
- children under 19 join a parent's HIU, and minors with no parent present join the family reference person or householder;
- adults 19-25 living with a parent are their own HIU, flagged as nondependent children;
- unmarried partners are separate HIUs.

`hiu_member_type` is 1 (unmarried head), 2 (member of a married couple) or 3 (dependent child). HIUs of size 1 enter the singles model. HIUs of size 2+ enter the family model, with each member's coverage tracked separately.

### 2.3 Held-constant people

Some people keep their observed coverage in the core model's scenarios and are excluded from choice, following CBO's guide (pp. 5-6). In PROMPT these are (`03_singles_data.R: build_singles()`, `07_family_data.R: fm_member_held_constant()`):
- people with Medicare (under 65: disability or ESRD);
- people with military, VA or other coverage;
- employer coverage held as a dependent, for singles. This includes nondependent children on a parent's plan;
- for family members, employer coverage from outside the home;
- adults with both Medicaid and employer coverage;
- people Medicaid-eligible through disability (PolicyEngine categories SSI, senior or disabled, working-disabled buy-in, medically needy);
- family members 65+.

Held-constant people enter coverage totals at their observed status (`13_projection.R: proj_held()`). Held-constant Medicaid enrollees are priced in the ledger (Section 10) but do not move. Medicare for America is the exception: it moves people under 65 on Medicare to the public plan (Section 9).

Nondependent children not on a parent's plan are modeled as singles with no option to join the parent's plan.

### 2.4 Taxes, MAGI and eligibility (PolicyEngine)

PolicyEngine-US computes 2025 taxes and 2026 eligibility on CBO tax units, with 2025 incomes not uprated (`base_file/policyengine/README.md`). The columns the choice model reads:

| Column | Use |
|---|---|
| `pe_aca_magi_2026`, `pe_aca_magi_fpl_pct` | Tax-unit MAGI and MAGI as % of the 2025 HHS guideline (the guideline in force for 2026 coverage). Checked at load by `00_params.R: cm_check_pov_guideline()`. |
| `pe_disposable_income_hiu` | HIU disposable income: Census money income (`PTOTVAL`) minus federal income tax after refundable credits other than the PTC, state income tax, employee payroll tax and self-employment tax (`base_file/R/06_taxes_eligibility.R`). This is Y in utility. |
| `pe_fed_payroll_mtr_wages` | Federal income plus the federal employee payroll rate on wages, without state payroll taxes, clipped to [0, 0.5]. Converts the pre-tax worker ESI contribution to an after-tax cost. |
| `pe_medicaid_eligible`, `pe_chip_eligible`, `pe_medicaid_category`, `pe_medicaid_group` | Rule-based Medicaid/CHIP eligibility and the ledger group |
| `pe_slcsp_tu` | Second-lowest-cost silver premium for the tax unit, where PolicyEngine reports it |
| `pe_fed_income_tax_before_refundable` | Income tax liability, used to split PTC into outlays and revenue (Section 10) |

Two Medicaid flags are carried. `medicaid_chip_elig_rules` is eligibility on the rules. `medicaid_chip_elig_hisim` is rules OR reports Medicaid, because about half of adult CPS Medicaid reporters fail the rules on annual income (`base_file/policyengine/README.md`). The choice model makes Medicaid available on `_hisim`. The shifter calibration separates rule-eligible members from reporter-only members (Section 6).

Lawful presence (`lawful_present`) gates Marketplace purchase and credits.

### 2.5 Health-spending states

Each person under 65 carries a discrete distribution of annual spending in a typical private plan: 16 states with probabilities `hs_prob_1..16` and amounts `hs_spend_1..16` (2026 dollars). The method follows CBO's data paper (WP 2019-04, pp. 24-27; `base_file/R/health_spending/README.md`):
- **Alignment.** MEPS-HC 2023 and 2024 are aligned to NHEA by the Bernard-Selden-Pylypchuk method.
- **State models.** Logit for any spending, ordered logit for groups 2-14, and a pooled model above $25,000, estimated on full-year privately insured people under 65. Regressors are CBO's list, including imputed prior-year spending.
- **Group boundaries.** CBO's 14 Figure 8 groups, with the top group split at $50,000 and $100,000.
- **Amounts.** Drawn from MEPS donors within each state.
- **Aging and state factors.** Aged to 2026 with the PGM premium growth series and scaled by NHEA state factors.

v6 uses `alignment = "nhea_phc"` and `calibrate = "meps_by_group"` with no level scalar (`base_file/build_v6.R`). The README records that PROMPT's spending level sits well below CBO's implied 2015 level. That gap is an open data question, not a calibration target.

Spending does not vary with the plan chosen.

### 2.6 CBO-derived level adjustments to observed coverage

The coverage observed in the base file is adjusted before calibration. These adjustments set levels and use CBO targets:

1. **Medicaid undercount** (`base_file/R/09_medicaid_adjust.R`). Rule-eligible people who do not report Medicaid are imputed onto Medicaid at rates by age group and reported coverage. The rates are chosen so Medicaid/CHIP hits CBO's July 2026 level (children at CBO levels; adults at CBO's rate times the CPS adult population). Imputed Medicaid replaces reported uninsurance, nongroup and other coverage. For children with employer coverage, it is added alongside (the "dual" children) or replaces ESI at an estimated share. In v5+ the dual-versus-replaced draw is shared within an HIU (`dual_draw = "hiu"`, `base_file/v5_dual_decisions.md`). Adjusted flags are `cov_*_adj`.
2. **Marketplace level and income** (`base_file/R/11_marketplace_adjust.R`).
   - Lawful off-exchange reporters are relabeled as Marketplace enrollees until the under-65 Marketplace level reaches CBO's February 2026 baseline (16.891M x CMS's under-65 share 0.982).
   - Each enrollee tax unit gets a projected income `fpl_proj_mkt` from a quantile map of annual FPL onto CMS's 2026 attested-income distribution by state group.
   - v5+ trims the 100-150% FPL concentration to 30% of enrollees (`oep_100_150_target = 0.30`, `base_file/build_v5.R`).
   - `mkt_sub_adj` flags projected income in 100-400% FPL.

### 2.7 Wealth

SCF 2022 net worth and liquid assets are hot-decked onto each HIU (`base_file/R/12_wealth.R`). Only the householder's own unit is matched as a homeowner. The file `asec2026_hiu_wealth_v5.rds` is attached by `12_uninsured_wealth.R: cm_attach_wealth()`. Wealth enters only the uninsured out-of-pocket cap (Section 4.3). On current settings that has no effect on choices, because an unpaid bill carries no cost.

### 2.8 Synthetic firms

There is no employer-employee link in the CPS. `choice_model/data_build/build_synthetic_firms.R` builds one synthetic firm per wage-and-salary worker aged 19-64 with earnings of at least $5,000. Output: `synthetic_firms_M_v6.rds`, a sparse coworker matrix M and a per-worker baseline offer probability P0.

- **Firm size.** CPS `NOEMP` brackets are mapped by weighted rank onto the average of the SUSB 2022 and MEPS-IC 2025 employment-share distributions over four classes: <25, 25-99, 100-999, 1000+.
- **Coworkers.** 8, 24, 48 or 72 coworkers, by size class, are drawn with replacement from a pool with the same sector, size, industry, Medicaid-expansion status and offer status. The draw is weighted by survey weight and by kernels in age, wage-percentile type and marital sorting. Row entries of M carry the CBO WTP weight (1 + wage percentile)/3, and rows are normalized to 1.
- **Baseline offer rate P0.** MEPS-IC 2025 Series I private-sector offer rates by size x industry, with a low-wage-share log-odds contrast, shrunk toward the national size margin by reliability. Public-sector workers get the CPS offer rate by size.

### 2.9 Plans and prices (CMS PY2026)

With `real_plans = TRUE` (default) `00_params.R: cm_apply_real_plans()` loads:
- **State tier ratios** (`choice_model/data/exchange_py2026_state_tiers.csv`): lowest bronze and lowest gold premium over the benchmark at age 21, mean over rating areas. State-based-exchange states get the HealthCare.gov average.
- **Plan designs** (`exchange_py2026_designs.csv`): enrollment-weighted average deductible by metal and CSR level, with plan-count median coinsurance and out-of-pocket maximum.

| Plan | Deductible | Coinsurance | OOP max |
|---|---:|---:|---:|
| Bronze | 6,500 | 0.50 | 10,000 |
| Silver | 5,500 | 0.40 | 8,900 |
| Gold | 1,600 | 0.25 | 8,200 |
| Silver CSR 73 | 3,650 | 0.40 | 7,500 |
| Silver CSR 87 | 600 | 0.30 | 3,300 |
| Silver CSR 94 | 0 | 0.25 | 1,750 |
| ESI (KFF EHBS 2026, `esi_plan`) | 1,733 | 0.20 | 4,573 |

Copays are not represented.

**Benchmark premium** (`03_singles_data.R: person_benchmark()`). The age-21 base premium is the weighted state median of `pe_slcsp_tu / age_curve` among one-person tax units. In the 30 HealthCare.gov states, the HIU's assigned rating area replaces it with that area's second-lowest silver at age 21 (`ra_bench21`) and supplies area-specific tier ratios. A person's benchmark is base21 x the federal default age curve (`01_plan_design.R: aca_age_curve()`), except that one-person tax units with a PolicyEngine figure use their own `pe_slcsp_tu` directly (`bench_own`) where there is no rating-area benchmark. Where there is one, `ra_bench21` x the age curve replaces it. In families, only the three oldest children under 21 are rated (`07_family_data.R: build_families()`, 45 CFR 147.102).

---

## 3. Choice sets

### 3.1 Singles

Nine alternatives (`03_singles_data.R`, `cm_alts`):

| Alt. | Meaning | Nest | Availability |
|---|---|---|---|
| UN | uninsured | UN | always |
| MCD | Medicaid/CHIP | MCD | `medicaid_chip_elig_hisim` |
| ESI | own employer single coverage | ESI | holds ESI as policyholder or reports eligibility (`NOW_OWNGRP`, `ESICOULD`) |
| mB, mS, mG | Marketplace bronze, silver, gold | MKT | lawfully present |
| oB, oS, oG | off-exchange bronze, silver, gold | OFF | always, except under off-exchange dominance |

Employer offers are observed in the 2026 CPS, not imputed.

### 3.2 Families

Twenty-six alternatives over up to two offers held by HIU heads aged 19+ (`08_family_utility.R`, `fm_alts`). Each assigns every modeled member a cover code: F family plan, S own self-only employer plan, D on the employer family plan with Medicaid secondary, M Medicaid/CHIP, U uninsured.

| Alternatives | Members' coverage |
|---|---|
| UN | everyone U |
| PUB | public-eligible M, rest U |
| EF1, EF2 | everyone on head k's family plan |
| EPO1, EPO2 | family plan; public-eligible members M |
| ECD1, ECD2 | family plan; public-eligible children under 19 D |
| S1, S2, S12 | offer holder(s) self-only, rest U |
| SPO1, SPO2, SPO12 | same, public-eligible non-takers M |
| mB, mS, mG | Marketplace family plan; public-eligible M; not lawfully present U |
| oB, oS, oG | off-exchange plan for all non-public members |
| SM1B/S/G, SM2B/S/G | holder k self-only ESI; rest Marketplace (public-eligible M) |

The SM alternatives are not in CBO's released code. They were added because the 2023 family-glitch fix makes "worker on self-only ESI, family on the Marketplace" a real option.

Availability rules (`08_family_utility.R: fm_availability()`):
- offers gate the E, S, SPO and SM alternatives;
- EPO and ECD need a split decision (`0 < n_pub < n_mod`), and ECD also needs a public-eligible child;
- self-only alternatives need two or more modeled members;
- Marketplace alternatives need a lawful non-public member;
- the employer plan for members not eligible for Medicaid (EPO) needs at least two people on it, one of them the policyholder (`fam_split_dedupe`). Otherwise it would repeat an SPO alternative or put dependents on the plan of a worker who is on Medicaid. Imputed offers (below) follow a looser version of this rule.

An HIU with observed ESI but no head offer gets an imputed first offer (`offer_imputed`). In most of these families the coverage comes from someone the model holds constant, usually a spouse. Such an offer uses that person's firm, pay, tax rate and tax return, and counts them on the plan (`held_noemp1` and the other `held_` columns). Known limitation: dependents who drop the plan are charged the full worker contribution, though the holder keeps paying for self-only coverage. These families can't gain a second offer.

### 3.3 Budget constraint

An alternative with net premium C > 0 is unavailable if C >= Y, all of disposable income (`budget_frac = 1`; `04_utility.R: cm_availability()`, `08_family_utility.R: fm_availability()`). UN is always available except to families whose child is observed on Medicaid (Section 3.5). A choice someone was actually observed making stays available whatever it costs (Section 3.4).

CBO's rule, and ours until December 2026, was 30% of income. A preregistered test rejected it: people with no other option still buy when the cheapest plan costs 30% to 40% of income. The 100% limit is a safeguard, not a finding. Without one, the $1,000 consumption floor makes further premium increases costless to anyone already below it. Moving from 30% to 100% changes the permanent-credits score by $0.02B ([Stage 3](evidence/v0315_stage3.md)).

### 3.4 Forced observed choices

The base-year observed choice must have positive probability, or the shifters cannot match it.
- **Singles** (`cm_availability()`). If no alternative in the observed group survives eligibility and the budget test, the group is forced available (silver only for MKT and OFF). The counts forced, and the subset forced only because of the budget test, are reported (`16_scenario.R: p2_forced_counts()`).
- **Families** (`09_family_calibrate.R: fm_observed_alt()`). The observed alternative is the one whose member coverage types best match members' observed types, by person weight, searched over eligibility. Ties are broken by a second score, which lets public-eligible nongroup reporters match MCD and observed OFF match MKT (`fam_obs_tie2`), and, because `fam_ecd_shifter` is on in L, also on the observed dual child (`obs_dual`), then by order. That alternative is made available.
- **Scenarios.** Forcing applies only where the observed choice is still reachable under the scenario's eligibility (`no_force_*` columns, `F$force`). A person who loses Medicaid is not pushed back onto it.

### 3.5 Other availability rules

- **Off-exchange dominance** (`off_dominance`). A unit with a positive credit cannot buy off-exchange, since it would buy the same plan on the exchange. For families this applies only when every member can buy on the exchange (`n_on == n_off`, `fm_availability()`). In the base year, singles observed off-exchange with a positive current-law credit are relabeled MKT (`build_singles()`).
- **Child public dominance** (`fam_pub_dominance`; `08_family_utility.R: fm_pub_dominance()`). An HIU whose public-eligible child is observed on Medicaid loses UN, and loses S_k where SPO_k is available. This reflects 12-month continuous eligibility for children.

---

## 4. Utility

The model uses CBO's 2021 form, expected log consumption.

### 4.1 Singles

For person i and alternative j (`04_utility.R: cm_log_utility()`, `log_choice_utility()`, `log_eu()`):

$$
V_{ij} = \beta(a_i, f_i)\sum_{s=1}^{16} p_{is}\,\ln\!\Big(\max\big(Y_i - C_{ij} - O_{ijs},\ \underline{c}\big)\Big) + \delta_{g(j),\,\text{cell}(i)} + \tau_{t(j)}
$$

- $\beta(a_i, f_i)$: the logit scale, by age and baseline income as a share of poverty (Section 4.5).
- $Y_i$: HIU disposable income, floored at 0.
- $C_{ij}$: net premium (Section 7). Employer contributions are after tax: contribution x (1 - mtr).
- $O_{ijs}$: out-of-pocket cost in health state s.
- $\underline{c}$ = $1,000 (`log_cons_floor`, hand-set).
- $\delta$: group shifter by cell; $\tau$: tier offset (Section 6).

Shifters are in choice-index units, because $\beta$ multiplies the log term inside utility.

Income does not cancel. A dollar of premium costs about $\beta / (Y - C - O)$ utils, so price sensitivity falls with income.

### 4.2 Out-of-pocket functions

One OOP function is used everywhere (`01_plan_design.R: oop()`). For spending s, deductible D, coinsurance $c_1$ and maximum M (with $c_0 = 1$):

$$
\text{OOP}(s) = \min\big(s,\ D + c_1 \max(s - D, 0),\ M\big)
$$

- Marketplace silver uses the person's CSR variant. Off-exchange silver uses the standard design.
- Medicaid OOP = 0.0291 x s (`mcd_oop_share`, MEPS-HC 2023-24 pooled full-year Medicaid-only `<65`).
- Family plans apply the deductible and maximum to members' total spending, at 2x the single values when two or more members are on the plan (`family_multiplier = 2`). This is an aggregate deductible; embedded individual limits are ignored. S members are on their own single ESI plan.

### 4.3 Uninsured cost

The uninsured cost follows CBO's 2021 wealth structure (`un_wealth = TRUE`; `04_utility.R: uninsured_cost()`):

$$
\text{paid}(s) = \min\big(\kappa(f)\, s,\ \text{cap}\big),\qquad \kappa(f) = \min\!\big(1,\ 0.0542 + 0.00310\, f/100\big)
$$
$$
\text{cap} = 1.042\,Y + \text{liquid assets},\qquad \text{cost}(s) = \text{paid}(s) + \theta\, c(f)\,\big(s - \text{paid}(s)\big)
$$

- f is annual MAGI FPL.
- $\kappa$ and the cap were fit to MEPS 2023-24 uninsured adults (comments in `00_params.R`).
- $c(f) = \min(1, f/400)$.
- $\theta = 0$, so unpaid bills carry no utility cost and the uninsured cost is the charity-scaled, capped amount paid. $\theta = 0$ is the preregistered fallback of v0.2.1 (`docs/evidence/prereg_v021_remove_cbo_fits.md`).

For families, uninsured members' spending is summed per draw and the cost is applied once per HIU, using the head's FPL, HIU income and HIU liquid assets (`08_family_utility.R: fm_oop_moments()`).

### 4.4 Families

Family spending is simulated with R = 200 draws per member from the member's 16-state distribution (`family_draws`, `family_seed = 20261125`). Each person's draws are spread evenly across the distribution and belong to that person, so row order doesn't matter. Members are independent. The same draws are used across alternatives and scenarios (`07_family_data.R: build_families()`). HIU utility (`08_family_utility.R: fm_log_utility()`):

$$
V_{hj} = \beta_h\,\frac{1}{R}\sum_{r=1}^{R}\ln\!\Big(\max\big((Y_h - C_{hj} - O_{hjr})/e_h,\ \underline{c}\big)\Big) + \text{Sh}_{hj}
$$

The equivalence scale is $e_h = \sqrt{n_h}$, with $n_h$ the full HIU size including held-constant members (`fm_log_scale()`). Because $\ln(x/e) = \ln x - \ln e$ is common to all alternatives, the scale cancels from choice probabilities. It matters only where the consumption floor binds. The shifter term $\text{Sh}_{hj}$ is defined in Section 6.

### 4.5 The logit scale β(age, fpl)

The scale varies by age (`04_utility.R: cm_beta_age()`) and is multiplied by an income factor (`cm_beta_fpl_mult()`). Both are fit jointly to Tebaldi (2025) Table 3 row 3, CommCare, and Tebaldi Online Appendix Tables S2/S3.

β(age) is continuous and piecewise linear through seven knots at Tebaldi's bin midpoints, and flat outside the outer knots (`stats::approx(..., rule = 2)`):

| Knot (age) | 28.5 | 34.5 | 40.5 | 46.5 | 52.5 | 58.5 | 63 |
|---|---|---|---|---|---|---|---|
| β | 43.03 | 43.41 | 44.81 | 37.28 | 38.98 | 32.25 | 34.44 |

`cm_beta_fpl_mult()` multiplies β(age) by `(clamp(fpl_proj_base, 138, 400) / 214.2)^η` with `η = 0.8740` (conditional SE `0.0585`, from an earlier fit). The factor is indexed to fixed baseline `fpl_proj_base` (the code stops if it is missing when `eta != 0`) and clamped to Tebaldi's California expansion support `[138, 400]`% FPL.

- **Singles** use their own age and `fpl_proj_base` (`cm_beta_single()`).
- **Families** (`fm_beta_hiu()`, `beta_family_rule = "adult_mean"`). β is the mean of β(age) over modeled members aged 19+, times the HIU's income multiplier from `fpl_proj_base`. HIUs with no such member use β(26).
- **No-offer family states.** These drop member rows, so the HIU scale is stamped at build time (`hiu$beta_hiu`, `hiu$beta_sig`), and a mismatched stamp is an error (W5, W14).

The age profile stays non-monotone (a dip at 44-49). Monotonicity was reported, not imposed (Section 12). Don't read the bends as real differences between ages. The scalar field `beta` is inert when knots are set.

---

## 5. Choice probabilities

### 5.1 Singles: nested logit

Nests are UN, MCD and ESI (singletons, μ = 1), MKT (μ = 0.35) and OFF (μ = 0.35) (`config`, `mu`). With V already in index units (`02_nested_logit.R: nl_probs()`):

$$
S_m = \sum_{k \in m,\ \text{avail}} e^{V_k/\mu_m},\qquad
P_j = \frac{e^{V_j/\mu_m}}{S_m}\cdot\frac{S_m^{\mu_m}}{\sum_{m'} S_{m'}^{\mu_{m'}}}
$$

The computation is in log space. Unavailable alternatives get zero probability.

### 5.2 Families: generalized nested logit

Families use the Wen and Koppelman (2001) GNL as CBO codes it (`06_gnl.R: gnl_probs()`). Nests are ESI, PUB (μ = 0.5 each), MKT, OFF (μ = 0.35 each) and UN (μ = 1):

$$
S_m = \sum_n \big(\alpha_{nm} e^{V_n}\big)^{1/\mu_m},\qquad
P_n = \sum_m \frac{S_m^{\mu_m}}{\sum_{m'} S_{m'}^{\mu_{m'}}}\cdot\frac{(\alpha_{nm} e^{V_n})^{1/\mu_m}}{S_m}
$$

The allocations $\alpha_{nm}$ are computed from the data (`08_family_utility.R: fm_alpha()`). For each alternative family, $\alpha$ is the person-weighted share of members in each nest, among HIUs where the alternative is available:
- F and S members go to the plan's nest;
- M members go to PUB and U members to UN;
- D members count half to ESI and half to PUB;
- off-exchange alternatives reuse the Marketplace shares with MKT relabeled OFF.

Alpha is computed once in the base year and kept in scenarios (`alpha_rule = "base"`).

MKT and OFF μ = 0.35 come from Saltzman (2019) Table 12 (non-inertia CA/WA mean `0.349`). This imports a parameter from a 15-30 insurer-by-metal nest to PROMPT's 3-tier metal nest, OFF, and families; Saltzman is retired from held-out checks. Family ESI and PUB μ = 0.5 remain HISIM2-style assumptions. The held-out Tebaldi own-price test still misses sharply (Section 14).

### 5.3 Enrollment

- **Singles.** Expected enrollment is weight x probability.
- **Families.** Members are counted by the coverage type their cover code implies under each alternative (`fm_member_type()`, `fm_type_counts()`), weighted by member weights and the HIU's probabilities (`fm_enrollment()`).

---

## 6. Shifters and base-year calibration

### 6.1 Structure

Shifters are alternative-specific constants that make base-year predicted enrollment match adjusted observed enrollment. They absorb everything the utility function leaves out: tastes, information, take-up frictions, and measurement error in eligibility and prices. They are held fixed in every scenario and projection year. The one addition is in aligned ten-year runs, which add yearly Medicaid and Marketplace constants (Section 11). They set levels; responses to policy come from β(age, fpl), μ, the utility's curvature, the premium loop and the offer model.

Shifter values depend on β, however. Raising β steepens premium sensitivity, but the recalibrated shifters offset part of the change. The v0.2.5 results put the response elasticity in β at about 0.45 for this reason.

**Singles** (`05_calibrate.R: cm_shift_matrix()`). One shifter per coverage group per cell, applied to every alternative in the group, plus national tier offsets $\tau_B, \tau_G$ shared by on- and off-exchange plans, with $\tau_S = 0$. The groups are ESI, MKT, OFF and Medicaid. In L, Medicaid is split into MCD_elig (rule-eligible) and MCD_rep (eligible only because they report Medicaid). UN is the reference with shifter 0.

**Families** (`09_family_calibrate.R: fm_apply_shifters()`). Shifters are per member, as in CBO:

$$
\text{Sh}_{hj} = \sum_{t} N_{ht}(j)\,\delta_t[\text{cell}_h] + \tau_{t(j)}\,N_{h,\text{MKT/OFF}}(j) + \text{segment and dual terms}
$$

$N_{ht}(j)$ is the number of the HIU's members of type t (ESI, MCD_elig, MCD_rep, MKT, OFF) under alternative j. The tier offset is scaled by the number of nongroup members (`fam_tau_scale = "member"`). L adds two calibration devices:
- **Glitch-exposed segment** (`fam_segment = TRUE`; `fm_glitch_exposed()`). ESI and MCD_elig intercepts for HIUs whose credit eligibility differs between the 2023 rule and the pre-2023 family-glitch rule. They are calibrated so segment ESI and Medicaid person counts match observed counts.
- **Dual-child shifter** (`fam_ecd_shifter = TRUE`). One constant g per D member (one cell), calibrated so predicted dual-child persons equal the dual-child persons under the observed alternatives. The target is the base file's dual imputation, so this is a calibration device, not behavioral evidence (comment in `00_params.R`).

### 6.2 Cells

A cell is income band x age band (`05_calibrate.R: cm_cell_map()`, `09_family_calibrate.R: fm_member_cells()`):
- **Income bands**: <100, 100-138, 138-250, 250-400, >400 % FPL. Measured on projected income `fpl_proj` (CMS-mapped for Marketplace enrollees, annual otherwise; `cells_on_proj_income`).
- **Age bands** (`shifter_age_cuts`, `shifter_age_cuts_groups = c("MKT", "ESI")`; `05_calibrate.R: cm_age_band_group()`). The model applies Tebaldi's 8 age bands (`<=25`, `26-31`, `32-37`, `38-43`, `44-49`, `50-55`, `56-61`, `62+`) to `MKT` and `ESI` only, while keeping CBO's 3 age bands (`<=30`, `31-50`, `51+`) on `OFF`, `MCD_elig`, and `MCD_rep` to fix W12 thin-cell fragmentation. Singles use own age; families use the first head's age.

**Pooling** (`cm_pool_cells()`). A cell needs at least `min_cell_n = 25` unweighted observed choosers of the group. A thin cell joins the more populated adjacent age band in the same income band, if that band clears 25 (`shifter_pool_adjacent`). Failing that, it pools to the income band, then to "all". For families, cells that pass the count but have zero target after the observed-alternative mapping are merged up (`fm_pool_zero_cells()`). Rule-eligible Medicaid cells above 400% FPL get their own pooling: age-specific if Kish n_eff >= 100, else one high-income cell, else no shifter (`cm_high_mcd_cells()`).

### 6.3 Targets and algorithm

**Targets.**
- Singles: weighted observed choosers by group and cell.
- Families: member type counts under each HIU's observed alternative, by type and cell. These are reachable by construction.
- Tier offsets: CMS 2026 OEP national metal shares of Marketplace selections: bronze 39.85%, silver 42.87%, gold 17.28% (`tier_share_target`).

**Algorithm** (`05_calibrate.R: cm_calibrate()`, `09_family_calibrate.R: calibrate_member_shifters()`). Each group's shifters are updated by a damped Newton-style contraction:

$$
\delta \leftarrow \delta + \frac{\ln(\text{target}) - \ln(\text{pred})}{\bar n_t \cdot \max(1 - \text{pred}/W_\text{avail},\ 0.05)}
$$

where $\bar n_t$ (families only) is the mean number of type-t members among HIUs with any. This is the singles form; for families, `calibrate_member_shifters()` divides by the whole cell's HIU weight (`Wcell`) rather than the available weight, and under `fam_tau_scale = "member"` the tier-offset step is also divided by `nbar_tau`. Tier offsets move by $\mu_\text{MKT}$ x the log tier-share error, then are renormalized so silver is 0. Convergence tolerance is 1e-7 (singles) and 1e-6 (families), measured on max |log ratio|.

**Shrinkage** (`regularize_shifters = TRUE`; `cm_shifter_prior()`, `cm_shifter_step()`). Cells with low effective sample size are shrunk toward the weighted mean of the other age cells in their income band. The penalty is $0.1 \cdot \max(100/n_\text{eff} - 1, 0)$, with $n_\text{eff}$ the Kish effective size of observed choosers' weights. MCD_rep cells get a penalty of at least 0.005 centered on 0, to avoid separation. At convergence the residual satisfies $\ln(\text{target}/\text{pred}) = \text{penalty} \times (\delta - \text{prior})$. The base-year fit is therefore exact only in cells with $n_\text{eff} \ge 100$. Calibration prints the largest misfit in each group.

### 6.4 Why this is level calibration

The shifters are the only parameters fit to coverage levels, and they are fit only to the base year. Their targets are the adjusted 2026 coverage mix, which embeds CBO levels for Medicaid and the Marketplace (Section 2.6). No shifter is tuned to a policy response. In scenarios, the shifters of members whose eligibility changes follow fixed rules: `shifter_rule = "base_cell"` keeps the base cell's MKT/OFF value for displaced members, and `new_mcd_rule` sets the MCD shifter of newly eligible members (`16_scenario.R: build_scenario_state()`). The "neutral" and "donor_cell" rules are sensitivities.

---

## 7. Premiums, credits and insurer pricing

### 7.1 Gross premiums

For a person or HIU, the gross premium for tier t is base21 x rating weight x tier ratio_t x φ_t (`10_premium_loop.R: tier_gross()`):
- the rating weight is the age-curve value for a person, or the sum over rated members for an HIU;
- φ_t is the premium-loop factor, equal to 1 in the base year.

Off-exchange premiums equal on-exchange premiums.

### 7.2 Premium tax credit

The credit (`01_plan_design.R: ptc_amount()`, `applicable_pct()`) is

$$
\text{PTC} = \max\big(B \cdot \varphi_S - \text{ap}(f)\cdot \text{MAGI}\cdot \text{share},\ 0\big)
$$

B is the benchmark of the eligible members and ap(f) is the applicable percentage, linear between knots. The credit is zero above the schedule's income limit. The credit on a plan is capped at that plan's gross premium for the eligible members (IRC 36B(b)(2)(A)). For families, excess bronze credit cannot subsidize a barred worker (`fm_premiums()`).

Schedules (`00_params.R: applicable_pct_schedules()`):

| FPL | <133 | 133 | 150 | 200 | 250 | 300 | 400 | limit |
|---|---|---|---|---|---|---|---|---|
| Current law 2026 (%) | 2.10 | 3.14 | 4.19 | 6.60 | 8.44 | 9.96 | 9.96 | 400% |
| Enhanced (ARPA/IRA) (%) | 0 | 0 | 0 | 2 | 4 | 6 | 8.5 | none |

**Eligibility before the income test** (`03_singles_data.R: cm_single_ptc_base_elig()`). A person is eligible if lawfully present, not rule-eligible for Medicaid, at or above 100% FPL, and without an affordable offer. Alternatively, they are a "reporter": lawfully present with CMS-mapped projected income in 100-400% FPL (`project_ptc_income()`, `mkt_proj_income = TRUE`), which overrides the three tests. Singles flagged Medicaid-eligible are barred in either case (`mcd_credit_bar`). A person-level statutory bar (`ptc_barred`) overrides every route.

**Firewall.** An offer is affordable if the worker's single contribution is at most 9.96% of projected MAGI. Families follow the post-2023 rule (`07_family_data.R: fm_ptc_eligibility()`): members are barred if the family contribution is affordable, and the worker if the self-only contribution is affordable. The pre-2023 glitch rule is a switch (`family_glitch`).

**Credit income.** Credits run on projected income: CMS-mapped `fpl_proj_mkt` for enrollees, annual FPL otherwise. The poverty line is the 2025 HHS guideline (`poverty_line()`).

### 7.3 Net premium and CSR

- Marketplace net premium = max(gross - credit, 0). Off-exchange pays gross.
- Credit recipients get the silver CSR variant by projected income: 94% at <=150% FPL, 87% at <=200%, 73% at <=250% (`cm_premiums()`, `fm_premiums()`).
- SM alternatives price the taker's self-only contribution plus the rest of the family's Marketplace premium, net of a credit on the non-takers' benchmark.

### 7.4 Risk pool and the premium fixed point

There is one national nongroup pool covering on- and off-exchange plans (`10_premium_loop.R`). State pools are not modeled. Insurer claims for a unit on tier t are $E[\text{spending of plan members}] - E[\text{OOP under the plan}]$. Silver CSR enrollees use the CSR plan's OOP, so insurers bear the CSR cost (CSRs are unfunded). Families' dollars enter at weight W/n_mod.

**Silver-only loading** (`silver_load = TRUE`; `solve_premiums_silver()`, `silver_components()`). Define:
- $R_\text{std}(\varphi)$ = standard (non-CSR) claims / premiums at factor 1;
- $L(\varphi)$ = (claims - standard claims) / silver premiums at factor 1, the CSR cost per dollar of silver premium.

The model solves

$$
\varphi_\text{std} = R_\text{std}(\varphi)/R_\text{std,0},\qquad
\varphi_B = \varphi_G = \varphi_\text{std},\qquad
\varphi_S = \varphi_\text{std}\,\frac{1 + L}{1 + L_0}
$$

The zero subscript denotes the base evaluation.

**Solver** (`prem_solver = "joint"`; `joint_solve()`). $\varphi_\text{std}$ and L are solved together by Broyden's method, along with the public option's silver load or the buy-in premium when there is one. It stops at 1e-7. Premiums can jump slightly when one household crosses an eligibility line, so an exact solution sometimes doesn't exist. If the solver stalls within 1e-5 it accepts that point and flags the result `prem_discontinuous`; if it is further off, the older nested search takes over. Ten-year runs loosen the 1e-5 to 1e-4.

Anchoring the base year at φ = 1 means insurers' administrative loading never has to be specified. Standard claims and the CSR load are each measured against their own base-year value. The base ratio is `R0 = 1.015` (claims above premiums), against a CMS loss ratio of `0.842`. That level miss is known. Because the benchmark is silver, $\varphi_S$ moves the credits of everyone eligible, up to the price of the plan they pick.

**Policy modules.** The public option uses `po_solver = "anderson"` for its inner loop when the joint solver falls back, and the buy-in uses `mbi_av_basis = "covered"`.


---

## 8. Employer offers

### 8.1 Worker contributions and plans

With `esi_contrib_mode = "size_bins"` (`18_esi_contrib.R`), each offer holder's single and family contributions are drawn from KFF EHBS 2025 contribution distributions (Figures 6.13, 6.14) by firm class. The classes are Small 10-199 and Large 200+, and the top bin is an exponential tail whose mean reproduces Figure 6.7. Draws use one uniform rank per worker for both tiers. Total premiums scale by `esi_prem_growth_2026 = 1.050` (KFF EHBS 2026 headline 5%), and worker contributions scale separately by `esi_contrib_growth_2026 = c(single = 1.1611, family = 1.0907)` (`+16.1%` single, `+9.1%` family). Two people on one plan pay the employee-plus-one contribution, 65.3% of the family one (`esi_ee1_tier`, `esi_ee1_contrib_ratio`; 2025 MEPS-IC). The same contribution feeds utility (after tax) and the affordability test.

### 8.2 Willingness to pay: exact compensating variation

A holder's WTP for their own offer is the income charge x that equates the expected maximum utility with the offer to that without it (`11_employer_offers.R: eo_wtp()`, `eo_log_cv()`, `eo_log_value()`):

$$
\mathcal{L}^{\text{with}}(Y - x) = \mathcal{L}^{\text{without}}(Y),\qquad \mathcal{L} = \ln\sum_m S_m^{\mu_m}
$$

$\mathcal{L}$ is the nested-logit (singles) or GNL (families) log-sum, with V recomputed at each charge, including the consumption floor. It is solved by bracketed, safeguarded Newton.

The without-offer state removes the offer's alternatives, lifts the firewall, and recomputes credit eligibility (`eo_singles_no_offer()`, `eo_family_variant()`). Under wage pass-through (8.4) it also raises income. WTP can be negative, for example when an affordable offer blocks a credit.

The scenario-minus-base change is $\Delta W_i = \text{WTP}_i^\text{scen} - \text{WTP}_i^\text{base}$. Base WTP is measured on the base calibration state, so eligibility changes count. Offers and premiums are then solved back and forth until no offer probability moves by more than 1e-5 (`offer_outer_tol`; `eo_scenario()`). Ten-year runs use 5e-4. The search for each WTP stops at one cent (`offer_cv_tol`). When no finite charge would make the worker indifferent, WTP is set to all of their income.

### 8.3 Firm response

Each worker's firm signal mixes own and coworker WTP changes (`eo_firm_changes()`):

$$
\overline{\Delta W}_i = \frac{n_i \sum_j M_{ij}\,\Delta W_j + \Delta W_i}{n_i \sum_j M_{ij}\,\mathbb{1}_j + \mathbb{1}_i}
$$

- $n_i \in \{8, 24, 48, 72\}$ by size class.
- $M_{ij}$ carries CBO's weight (1/3 + wage percentile/3), normalized by row (Section 2.8).
- $\mathbb{1}_j$ marks coworkers with a computed WTP.

The offer probability shifts on the logit scale (`eo_offer_response()`):

$$
P^* = \Lambda\!\big(\Lambda^{-1}(P_0) + \kappa_{\text{size}}\,\overline{\Delta W}\big),\qquad d = \max(0,\ 1 - P_\text{eff}/P_0)
$$

$P_\text{eff} = P^*$ when employers respond fully. Under the gradual response it is the partly adjusted value in Section 8.6. d is the probability the holder's offer is dropped. `κ_size` is `3.332e-4` for firms `<25` and `25-99`, `6.647e-4` for `100-999`, and `3.787e-4` for `1000+` (per 2026 dollar). These slopes are fit to Abraham, Feldman and Graven (2014, Table 3) offer elasticities for a 10% increase in the employer tax price: -0.813 (0-49 workers), -0.262 (50-499), -0.123 (500+). The fit uses the same rules for who holds an offer as the policy runs do (`holders_drop`).

These elasticities describe firms' response to the price of offering. The model also applies them when a worker's outside options improve, as under a public option. That step is untested, and [public data can't test it](evidence/offer_test_plan.md).

**Offers that don't move.**
- Government employers neither drop nor add offers (`offer_public_freeze = TRUE`).
- Neither do offers held by people who aren't working, such as retirees and people with disabilities, about 3.05M holders (`offer_nonworker_freeze = TRUE`).

**Workers with no matched firm.** Private wage workers missing from the synthetic firms borrow a baseline offer rate and coworker signal from matched private workers of similar firm size, group and wage (`offer_unmatched_priv_impute = "dw_and_p0"`). People with an offer borrow from matched people with one, and people who might gain one borrow from matched gainers. Unmatched self-employed people still respond at private-sector slopes.

**Two-way offers** (`offer_two_way = TRUE`; `eo_gain_universe()`, `eo_gain_targets()`). Wage-and-salary workers 19-64 without an offer, who are modeled singles or family heads, can gain one with probability

$$
g = \min\big(1,\ \max(0, (P_\text{eff} - P_0)/(1 - P_0))\big)
$$

computed from their own firm signal. Someone who takes a new offer gives up the pay that covers the employer's share, the mirror image of a dropped plan (Section 8.4). The premium loop then runs on a "full-offer universe" in which gainers hold offers with probability g.

**Mixing.** Household probabilities mix the kept and dropped offer states before the premium equilibrium. A family's two offers drop independently, with weights $(1-d_1)(1-d_2)$, $d_1(1-d_2)$, and so on (`eval_both_offers()`).

### 8.4 Wage pass-through

When an offer is dropped, the employer-paid premium of an observed policyholder becomes taxable wages, holding total compensation fixed (`esi_passthrough = TRUE`; `18_esi_contrib.R: cm_esi_pt_wage()`): w = er/1.0765. With the OASDI cap on (`esi_passthrough_oasdi_cap`), wages above the 2026 cap bear only the 1.45% HI rate. The wage raises MAGI, FPL and credit income, and raises disposable income by w(1 - mtr). Medicaid eligibility is not recomputed. For families, the tier follows the number of people on the plan (single, employee-plus-one or family), and dependents are attributed to offer 1. A dependent the model holds constant still counts.

### 8.5 Temporary policies

For a temporary policy (mode `"temp"`), κ is multiplied by $1 - e^{-(r + \delta_s)T}$ (`eo_kappa()`, `docs/evidence/offer_temp_mult_derivation.md`):
- r = 0.122 (Poterba and Summers 1995 hurdle rate);
- $\delta_s$ = employment-weighted firm death rates by size from Census BDS 2017-2022;
- T = 3.

The resulting multipliers are 0.411, 0.371, 0.338 and 0.309 by size class.

### 8.6 Gradual employer response

By default employers respond fully in the first year. With a gradual response (`employer_response = "gradual"`), each worker's offer probability moves part of the way toward its new long-run level each year (`11_employer_offers.R: eo_offer_response()`):

$$
P_t = P_{t-1} + (1 - r)(P^*_t - P_{t-1}),\qquad r = 0.934
$$

About 7% of the response has happened after one year, 29% after five and 50% after ten. The rate comes from ordinary year-to-year changes in firms' offers, so it may be too slow for a lasting policy change. The same option sets the temporary-policy multiplier (Section 8.5) to 1, so the response isn't weakened twice. Ten-year credits runs carry offers forward year by year (`run_projection.R --employers=gradual`). For the public options, years 1, 5 and 10 are solved directly at $r^t$ on the 2026 population; for the CHOICE Act this matches the year-by-year solution to about 0.002M insured and $0.02B.

---

## 9. Policy scoring

The scoring engine is `16_scenario.R`.

1. **`calibrate_baseline(p_base, prm, sched_base)`** builds singles and families, calibrates shifters, and evaluates the base at φ = 1. It stores R0 and the silver components b0, offer holders, the no-offer variants, the base complete PTC and the forced-choice counts. The result is immutable.
2. **`build_scenario_state(base_cal, elig_modifier, ...)`** applies an eligibility modifier (a function of the person file) when there is one. Modifiers change only `medicaid_chip_elig_*`, `lawful_present` and `ptc_barred`, plus the projected-income columns for the sec. 71302 repeal. Singles are rebuilt. Moments, claims, type counts and shifter matrices are recomputed only for HIUs whose structure changed. Spending draws, base shifters, cells, tau, alpha and the observed choice are reused. When nothing changes, a fast path returns the base state.
3. **`score_policy(base_cal, scenario_spec)`** solves the scenario. The spec sets the credit schedule and an optional modifier. `offers$mode` is "none", "perm" or "temp"; `premium_loop` is "solve" or "fixed". Optional modules are listed below. The premium loop and offer response are anchored on the base calibration: R0, b0, base WTP. Year 2026 only.

**Policy modules.** Each one changes eligibility, plan prices, or what firms do. All are off unless a policy asks for them. [What the model covers](policies.md) gives results and limits.

| Policy | Code | What it changes |
|---|---|---|
| Enhanced credits | credit schedule in `00_params.R` | The share of income people pay |
| Work requirements, redeterminations, credit bars | `17_switches.R`, `27_pl119_ptc_bar.R`, `29_pl119_switches.R` | Who is eligible for Medicaid and credits |
| Public option, generic and CHOICE Act | `28_public_option.R` | Adds a public plan at each metal tier, priced from what it pays providers |
| Medicare buy-in | `26_medicare_buyin.R` | Adds a Medicare plan with its own risk pool and premium |
| Individual mandate | `31_mandate.R` | Adds the 2018 penalty, in 2026 dollars, to the cost of being uninsured |
| Medicare for America | `32_m4a.R` | Moves people to a public plan, then lets workers and firms choose |
| MediKids | `20_kids_switch.R`, `21_kids_family_alt.R`; under-26 version in `choice_model/policies/medikids.R` | Opens Medicaid to children and young adults |

**Medicare for America works differently.** It is accounting plus two choices, for one year and people under 65:
1. The uninsured and people on Medicaid, CHIP and individual plans move to the public plan by rule. So do people under 65 on Medicare, whom the model otherwise holds constant.
2. Workers with an offer choose between it and the public plan, using the same utility as everywhere else. A contribution follows those who leave, except at small firms and for imputed offers, which pay nothing in the main case.
3. The program's cost is repriced to the bill's provider rates and its premium is solved together with those choices. Unlike the rest of the model, people use more care when their share of costs falls: spending rises with the share the plan covers, to the power 0.3. That exponent is assumed.
4. Each firm compares the cost of offering with 8% of its payroll, or with nothing if it is small. A firm counts as large if it has 100 or more workers and a payroll above $2M. Government employers always keep offering. Firms decide once; then workers choose again and the premium is solved again.

These firms are simulated from the CPS for this policy and are separate from those in Section 2.8. The offer slopes in Section 8.3 aren't used.

The [build plan](specs/medicare_for_america_build.md) has the details.

**MediKids enrollment is an input.** The under-26 version counts who becomes eligible and applies published sign-up and crowd-out rates. It doesn't use the choice model. Employer offers and Marketplace premiums stay fixed, and the calibrated base is used only to value the credits of young people who leave the Marketplace.

**Coverage accounting** (`p2_coverage()`, `p2_family_groups()`). Coverage tables cover the modeled population, with held-constant people reported separately. Two conventions are produced:
- **`esi_priority`**: the model's count. A D child counts as ESI only.
- **`any_source`**: CBO's convention, and the headline. A D child counts in ESI and in Medicaid, with a memo line DUAL_ESI_MCD, so UN + MCD + ESI + MKT + OFF - DUAL = persons.

Bands are reported on annual MAGI FPL (primary) and on the cell income measure. Unit sets are all units, changed units only, and unchanged units (spillover through premiums and offers).

---

## 10. Federal ledger

`18_ledger.R: ledger_compute()` is accounting only; it never changes coverage. All lines are scenario minus base.

**PTC.** Gross credit = Σ over units, offer states and Marketplace tiers of probability x min(credit, gross premium of the eligible members). This includes the SM alternatives and the offer-dropped states (`14_ptc_full.R: proj_ptc_full()`). It is split by `ledger_ptc_split()`: the credit up to the unit's income tax liability before refundable credits is a revenue reduction, and the excess is an outlay. The PTC is given first claim on liability, which overstates the revenue share where the EITC or refundable CTC would be ordered first (flagged in the code). A tax unit's liability is split evenly among its household units that can get a credit, so it is counted once (`ledger_liab_once`). That moves dollars between revenue and outlays and leaves net cost alone.

**Medicaid/CHIP** (`ledger_medicaid()`). Persons by CBO eligibility group (ACA expansion adults, other adults, children, CHIP, disabled, aged) are priced at federal outlay per enrollee. Modeled persons use the esi_priority MCD type; held-constant enrollees are counted at observed status. The per-enrollee price comes from CBO 62539 Tables A-1 (FY2026 federal outlays) and A-2 (enrollment, put on a fiscal-year basis).

The model uses state FMAPs (`ledger_state_fmap = TRUE`; `choice_model/data/state_fmap_2026.csv`, Federal Register FY2026). The price is the national total cost per enrollee (federal outlay / national FMAP) x the state's FMAP: 90% for expansion adults and the state's CHIP enhanced FMAP for CHIP. Dual (cover D) children are also priced, at `ledger_dual_cost_share` = 0.25 of their group's federal per-enrollee cost (secondary-payer wraparound). This is the `cm_params()` default: `ledger_compute()` passes the share to `ledger_medicaid()`, which adds the dual line whenever the share is above 0, whatever `ledger_state_fmap` says. A child who moves from ECD to EPO or PUB then counts at the full per-enrollee cost in place of the 0.25 share, so the added cost is 0.75 of it. A dual child's Medicaid cost is below the average, so the code treats child Medicaid changes as an upper bound.

**ESI exclusion offset** (`ledger_esi_state()`, `ledger_esi_change()`). This follows the JCT constant-compensation convention.
- Premium base: KFF 2025 total premium (\$9,325 single, \$26,993 family) x `prm$esi_prem_growth_2026` (1.050). Two people on one plan count at 68.1% of the family premium, the employee-plus-one share in the 2025 MEPS-IC (`ledger_ee1_tier`). Choices, the pay after a dropped plan and credit eligibility use the same tier (`esi_ee1_tier`).
- Tax per dollar of employer premium: (mtr + 0.0765)/1.0765 below the Social Security cap. A wage change that crosses the 2026 cap pays Social Security tax only on the part below it (`ledger_oasdi_cap_prorate`).
- The change is reported on-budget and off-budget (`ledger_esi_budget_split`).
- In families with two offers, both are taxed at the first holder's wages and marginal rate (`ledger_holder2_mtr = FALSE`). A second worker who is newly offered a plan is the exception: their own wages and rate apply.
- The change splits into offer changes, where the whole premium, worker's share included, becomes wages at fixed total compensation (premium / 1.0765 below the Social Security cap), and voluntary exits, where the worker's pretax deduction ends. The employer share of voluntary exits is passed through at `esi_decline_passthrough`, which is 0 in L.
- A revenue gain lowers net cost.

**BHP and section 1332** (`ledger_bhp_1332 = TRUE`; `ledger_bhp_1332()`).
- BHP: 0.95 x administrative enrollment (DC, MN, NY, OR) x months/12 x the mean credit of a proxy CPS cohort in the state (lawful adults 19-64 at 138-200% FPL without ESI or an affordable offer) under the scenario schedule and benchmark. The credit is worked out per tax return on the return's own income, for the adults who would be on the plan. The donors come from the baseline.
- 1332: reinsurance pass-through awards x the state's benchmark factor.

**Net federal cost** = Δ PTC gross + Δ Medicaid/CHIP - ESI revenue gain + Δ BHP/1332, plus module lines where present (MediKids 100% FMAP adjustment, public-option backstop, less individual mandate penalties). Fiscal-year lines use FY(t) = 0.75 CY(t) + 0.25 CY(t-1). The buy-in has its own ledger, `mbi_ledger()` in `26_medicare_buyin.R`, which a slow test holds to `ledger_compute()`.

---

## 11. Projection (2027-2036)

`13_projection.R` and `run_projection.R` score each year as a steady state on the same people, with the 2026 calibration held fixed. Nothing is recalibrated.

**Units.** Inside the model, dollars are 2026 income-equivalents: year-t dollars divided by $I_t$, CBO's nominal disposable income per capita relative to 2026 (macro forecast b251028i).
- Health spending, premiums, plan deductibles and maximums, and worker contributions (including `esi_contrib_growth_2026` in `13_projection.R`) scale by $r_t = H_t / I_t$. $H_t$ is the PGM age/sex-adjusted premium per enrollee.
- FPL ratios scale by $k_t = I_t / P_{t-2}$ (PCE, two-year guideline lag).
- Current-law applicable percentages and the affordability threshold scale by $a_t = r_{t-1}/r_{2025}$. The enhanced schedule is fixed.

β(age, fpl), shifters and κ stay fixed in these units. Scaling every dollar by the same amount adds the same constant to every option's log utility, so choices don't change and this equals growing every dollar nominally (`proj_indices()`, `proj_inputs()`). For κ, which is a response per dollar, holding it fixed in these units means the response per current dollar falls as $1/I_t$. The ledger converts back, so ten-year budget results are in current dollars.

**Population.** Weights scale by the CBO Social Security area population ratio (year t / 2026) by 5-year age group x sex (`proj_pop_ratios()`). Employment reweighting is off.

**Premiums.** The baseline premium loop of each year is re-solved against the 2026 anchors R0 and b0 (`proj_baseline()`).

**Modes.**
- **`drift`** (the default): no year-specific constants.
- **`aligned`**: used for the published ten-year credits scores. Year-specific constants are added to the MCD and MKT shifters so modeled plus held-constant under-65 enrollment tracks the changes since 2026 in CBO's February 2026 baseline (`proj_align()`, `proj_cbo_baseline()`). So Marketplace and Medicaid trends follow CBO by construction, and only employer coverage, other nongroup coverage and the uninsured are the model's own.

Medicaid alignment targets people mainly on Medicaid, not everyone who has it.

By default the budget lines use the model's own employer premium path (`--esi_path=model`), and two solver limits are looser than in one-year runs (`prem_joint_stall_tol = 1e-4`, `offer_outer_tol = 5e-4`). Without the looser limits 2033 doesn't solve.

---

## 12. Calibration philosophy and the firewall

The rule (`AGENTS.md`; `docs/evidence/prereg_v021_remove_cbo_fits.md`): behavioral parameters come from published elasticities, matched in their own estimand, and are never refit to held-out targets or outside scores.

### Tier 1: literature inputs, matched by construction

These are inputs, not tests.
- **Tebaldi (2025, RES 92), Table 3 row 3, seven age bins.** The estimand is the percent change in Marketplace enrollment for +$120/yr per member in 2014-17 dollars, restated as $165.56 in 2026 CPI-U. It is matched on Tebaldi's universe: Marketplace members 26-64 with a positive baseline benchmark credit, projected income 138-400% FPL, in units with no dependents.
- **Tebaldi (2025), Online Appendix Tables S2/S3 income slope.** Exact age-demeaned WLS projection of Tebaldi's 28 age-by-year coefficients onto `ln(fpl_proj_base)` on PROMPT's frozen baseline Tebaldi universe (`-0.05803`, between-year SE `0.05834`).
- **CommCare (Finkelstein, Hendren and Shepard 2019).** -25.53% (SE 7.45 pp) for $39/month per adult in FY2011 dollars ($688/yr in 2026 CPI-U), among eligible adults below 200% FPL.

The seven knots and η form a diagonal-weight minimum-distance fit with 9 moments and 8 parameters, so it has almost no power to reject. All seven Tebaldi age bins are matched within 0.001 points, CommCare is -25.03% (`z = 0.07`), and the income slope is -0.05812 (`z = -0.002`). The three offer slopes match their targets to seven digits. Saltzman (2019) sets MKT/OFF `μ = 0.35`, MEPS-HC 2023-24 sets `mcd_oop_share = 0.0291`, and KFF EHBS 2026 sets `esi_plan` and ESI growth. `θ = 0` and the BDS temporary-offer multiplier were not fit. Tables: `results/v0315_stage3/moments_b100.csv`, `offers_b100.csv` and `parameters_b100.csv`.

### Tier 2: backcasts and prospective forecasts

`choice_model/comparisons/backcasts.R`:
- **2025 to 2026 enhanced-credit expiration.** Calibrated on a 2025 base file under the enhanced schedule, then re-solved under 2026 current law. Compared with KFF individual-market and CMS >400% FPL changes.
- **Silver loading.** Starts from 2026 prices with the CSR cost spread over every tier (broad loading) and ends at actual 2026 prices, with employer offers fixed. Compared with Drake et al. (2026, NBER 35955), by income. The band is their border-county estimate, the design they prefer, plus or minus two standard errors. We chose that band after seeing the result. It counts as one test, and both income groups have to pass.
- **Medicaid unwinding destinations.**

| | Observed or band | Model | Grade |
|---|---:|---:|---|
| Credits expire: individual market | -18% (-22 to -10) | -21.5% | Pass |
| Credits expire: Marketplace above 400% of poverty | -35% (-55 to -35) | -30.9% | Fail |
| Silver loading: credit-eligible enrollment at 250-300% of poverty | +7.9% (0.9 to 14.9) | +23.7% | Fail |
| Silver loading: same, at 300-400% of poverty | +16.5% (-0.3 to 33.3) | +27.0% | In the band, but both groups have to pass |

We had seen these outcomes before the current version was set, so they are labeled post-revision. The silver loading test was corrected on December 25, 2026, after we had seen its result. The old one added a silver load to prices that already had one, and compared the result with the study's estimate for a different change. It gave 47.5% against 8% to 14%. The study's other design, using all counties, finds 28.3% (standard error 10.5) and 38.9% (12.3). The band at 300-400% is too wide to test much. The unwinding rows are ungraded, and later work found the comparison isn't like for like ([core checks](evidence/core_checks.md)). The graded forecasts are the ones frozen on December 11, 2026, for 2027 (`results/forecasts_2027/`).

### Tier 3: comparisons, never fit

CBO, Urban, RAND and Avalere policy scores (except work requirements and redeterminations, which use CBO's loss rate as an input, so that comparison isn't independent); historical tests (Arkansas work requirements, the 2023 family-glitch fix); held-out literature checks (Tebaldi Table 3 row 4, Cutler worker take-up, child crowd-out). Saltzman (2019) is retired from held-out checks because `μ = 0.35` is sourced from it.

### Still a HISIM2 assumption or set by hand

- **HISIM2 structure:** expected log consumption utility (partially offset in 138-400% FPL by η); family ESI and PUB `μ = 0.5`; the WTP weight 1/3 + percentile/3; the sqrt equivalence scale; CBO's income bands.
- **Hand-set or fallback:** the $1,000 floor; the 100%-of-income budget limit; shrinkage strength and `min_cell_n`; the family deductible multiplier 2; `θ = 0` as a fallback.
- **CBO-derived levels:** Medicaid and Marketplace levels; the dual-child imputation; CBO-adjusted CPS weights; Medicaid per-enrollee cost; macro and demographic projections.
- **Transfers and selection:** Saltzman's `μ = 0.35` comes from a finer plan nest than ours. Every defect fixed in the December 2026 refit moved enhanced credits toward CBO.

---

## 13. Where PROMPT departs from HISIM2

| Element | HISIM2 (spec) | PROMPT |
|---|---|---|
| Base data | CPS with CBO imputations; offers imputed from MEPS-HC | CPS ASEC 2026; offers observed in CPS; CBO-adjusted civilian weights |
| Taxes, eligibility | TAXSIM and unreleased SAS rules | PolicyEngine-US on CBO tax units |
| Utility | 2021 expected log utility; θ(w) > 0; mandate penalty term | Same form; θ = 0; a mandate penalty only when that policy is run |
| Health states | 14 (2021 deck) / 16 (2019 code) | 16; family joint distribution by 100 Monte Carlo draws |
| β | Set "consistent with evidence"; scalar | β(age, fpl): seven knots × `(clamp(fpl_proj_base, 138, 400)/214.2)^0.8768`, fit to Tebaldi + S2/S3 + CommCare in 2026 dollars |
| Shifter cells | Age <=30, 31-50, 51+ x income; finer member types | Tebaldi age edges on MKT/ESI, CBO 3 bands on OFF/MCD; adjacent pooling, shrinkage; MCD split rules vs reporters |
| Offers per HIU | Up to 3 | Up to 2 |
| Nondependent children | In parent HIU and as singles, weight split | Singles; on-plan ones held constant (Route S off) |
| Family alternatives | CBO set | CBO set plus SM (self-only ESI + family Marketplace) |
| Budget limit | Plans costing 30% of income or more are ruled out | Only plans costing all of income |
| Firm decision | Deterministic max over 7 plan-type alternatives with calibrated intercepts and disturbances | Logit shift of baseline offer rate P0 with size slopes κ fit to AFG; one ESI plan; two-way gains |
| WTP | Log-sum difference / marginal utility | Exact compensating variation by root-finding |
| Premiums | Unreleased balancing by market | One national pool, φ fixed point anchored at observed 2026 premiums, silver-only CSR load |
| HIU income | Capped at $500,000 | No cap; floored at 0 |
| Calibration of behavior | Not published | Literature-only, preregistered, firewall |

---

## 14. Known limitations

PROMPT scores steady states. Households have no enrollment inertia, premiums adjust at once, and only employers can adjust gradually. Shifters are fixed across scenarios, so taste changes that a policy might cause are excluded. One national risk pool ignores state market dynamics. Spending does not respond to plan generosity, except in Medicare for America.

The [release note](results_and_known_problems.md) lists the known problems. The main ones:
- **Permanent credits cost more than CBO's estimate:** $468B against $326B over 2027 to 2035. Coverage is close. Higher premiums in PROMPT than in CBO's 2025 baseline explain about 57% to 69% of the gap ([memo](cbo_and_our_number.html)).
- **Benchmark premiums respond too little:** they fall 3.3% under permanent credits in one year, against 7.6% at CBO. A restored mandate barely moves them ([core checks](evidence/core_checks.md)).
- **Silver loading** raises enrollment too much at 250-300% of poverty: 23.7%, against 7.9% in the study's preferred design. At 300-400% it's 27.0% against 16.5%, inside a wide margin of error.
- **The credit cliff** is too small above 400% of poverty: -30.9% against -35%.
- **Employer losses under a public option** are several times RAND's, even with offers held fixed.
- **The $1,000 floor** affects some single buyers in the baseline (1.61M when last counted, in 0.3.15). Below it, price stops mattering.
- **Work rules in Arkansas:** the model loses about three times as many people as the state did. Medicaid enrollment falls by 30.8% of everyone eligible aged 30 to 49, enrolled or not. Of people enrolled in the model, that's 38%, or 49% leaving out people the model holds constant. By December 2018 the state had removed 18,164 people ([Urban Institute 2019](https://www.urban.org/research/publication/lessons-launching-medicaid-work-requirements-arkansas)). That is 14.5% of all its enrolled expansion adults aged 30 to 49, the closest match to our 38%. It is 25% of the people subject to the rule, which in 2018 reached only those at or below 100% of poverty. Our survey has 38 people on Medicaid in that group, too few to test the model against the 25%. Paperwork losses in our test are drawn at the rate for ages 19 to 64, which is higher than for 30 to 49. We used to report 72.2%, because a bug let the rule reach other ages. It isn't a pass yet: the test uses the work rules now under review, which fail too many people. In a survey, over 95% of the target group already met the rule or should have been exempt ([Sommers et al. 2019](https://doi.org/10.1056/NEJMsr1901772)).

Measured on earlier settings:
- **Switching between plans** when silver prices rise (Tebaldi Table 3 row 4, held out): -1.46% to -0.49%, against -2.48% to -1.49%. This needs more than one plan per tier.
- **Claims level:** base claims are 1.015 of premiums, against a CMS loss ratio of 0.842.
