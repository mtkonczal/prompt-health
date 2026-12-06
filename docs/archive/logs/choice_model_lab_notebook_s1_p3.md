# Choice model: single-person HIUs and families (pass 1)

The HISIM2 household choice model, calibrated to base-year coverage from the CPS ASEC 2026. The default is CBO's 2019 utility form (linear in dollars); CBO's 2021 expected log utility is available with `HISIM_UTILITY_FORM=2021` (session 7, see "2021 utility form" below). Single-person health insurance units (HIUs) were built first; families (multiperson HIUs, pass 1) were added on 2026-11-25. The single-person sections come first, then **Families (pass 1)** near the end.

## Run

From the `cracking_HISIM2` folder:

```bash
Rscript choice_model/tests/test_core.R
Rscript choice_model/analysis/meps_uninsured_oop.R    # only to refit the uninsured rule
Rscript choice_model/analysis/fit_uninsured_rule.R
Rscript choice_model/run_singles.R
OMP_NUM_THREADS=1 Rscript choice_model/run_families.R    # families + combined enhanced-PTC test, about 5 minutes
OMP_NUM_THREADS=1 Rscript choice_model/run_combined.R    # singles + families with the nongroup premium loop, about 5 minutes
```

**Defaults since session 11:** real 2026 plans, silver-only CSR loading, β 1.05e-3, θ 0.027, offer κ 2.52e-4 / 1.07e-4 (session 12 refit after the `eo_scenario()` fix; see "Joint refit and new defaults" and "Projection years"); `HISIM_DEFAULTS=p2` restores the session 6-10 default.

Since session 6 the fit, validation and combined runs read base file v4 through `cm_base_file()` in `R/00_params.R` (override with `HISIM_BASE_FILE`); see "CMS marketplace calibration" below. The singles run takes about a minute. It reads `data/processed/base_file/asec2026_persons_v2.rds` and writes dated CSVs to `choice_model/output/`. The fitted model goes to `data/processed/choice_model/`.

| File | What it does |
|---|---|
| `R/00_params.R` | Every parameter, with its source or an ASSUMPTION flag; the applicable-percentage schedules (2026 current law, enhanced) |
| `R/01_plan_design.R` | One out-of-pocket function, OOP mean and variance over the 16 health states, AV, ACA age curve, premium tax credit |
| `R/02_nested_logit.R` | Nested logit in log space (spec s. 5) |
| `R/03_singles_data.R` | Who is modeled or held constant, eligibility, observed choice, shifter cells, benchmark premiums, plan designs |
| `R/04_utility.R` | Premiums net of credits, OOP moments, utility, availability |
| `R/05_calibrate.R` | Shifter calibration (contraction), prediction, enrollment |
| `R/06_gnl.R` | Generalized nested logit (CBO's family formula) and a generic shifter calibrator |
| `R/07_family_data.R`, `R/08_family_utility.R`, `run_families.R` | Family data (members, offers, credit eligibility, spending draws), the 12 pass-1 alternatives, and the run |
| `tests/test_core.R` | Unit tests, including the nested logit and GNL against direct translations of CBO's SAS formulas |
| `analysis/meps_uninsured_oop.R`, `analysis/fit_uninsured_rule.R` | MEPS 2023-24 targets for what the uninsured pay, and the fit of the uninsured rule to them |
| `R/12_uninsured_wealth.R`, `analysis/fit_uninsured_wealth.R`, `analysis/wealth_theta_summary.R` | Session 10: imputed wealth for CBO's 2021 uninsured cost (switch `HISIM_UN_WEALTH=1`), the MEPS fit of a wealth-based payment cap, and the θ(w) test summary (see "Wealth-based uninsured cost") |
| `analysis/response_grid.R`, `analysis/fhs_comparison.R`, `analysis/plot_beta_anchors.R` | Response map over beta, mu, rho; the FHS-comparable price test; the anchor chart |

## Model

The utility for alternative *n* is $V_n = -C_n - E[\text{OOP}_n] - \tfrac{\rho}{2}\text{Var}[\text{OOP}_n] + \delta_n$, with nested-logit choice and scale $\beta$ (`hisim2_spec/01_household_choice.md`, ss. 4-5).

There are nine alternatives in five nests:
- uninsured
- Medicaid
- employer single coverage
- marketplace bronze, silver and gold
- the same three tiers outside the marketplace

Medicare is an alternative only at 65 and over, so it isn't in this slice.

- **Premiums.** The benchmark premium is PolicyEngine's second-lowest-cost silver plan for one-person tax units. For everyone else it is a state age-21 base premium times the federal age curve. In one-person units the imputed value matches PolicyEngine's to within 2% at the 95th percentile. Bronze and gold premiums are fixed ratios to the benchmark. The premium tax credit uses the person's benchmark and the tax unit's ACA MAGI, with the unit's required contribution split by benchmark.
- **Credit eligibility and projected income** (added 2026-11-25, `ptc_reporters_eligible = TRUE`).
  - The rules: lawfully present, not Medicaid-eligible on the rules, at least 100% of poverty, and no affordable employer offer.
  - Override: anyone lawfully present who reports subsidized marketplace coverage in the CPS (`NOW_MRKS = 1`) also counts as eligible. This mirrors the base file's Medicaid rule ("meets the rules OR reports Medicaid").
  - Their income for the credit is **projected income**: annual income moved to 100% or 400% of poverty if it falls outside that range, converted to dollars with the 2025 HHS poverty guidelines. Projected income is the same in every policy scenario.
  - **Why:** the CPS measures last year's income; the credit runs on income projected at enrollment, and the safe harbor lets people who projected at least 100% of poverty keep it.
  - **Caveat:** only reporters get this treatment. Uninsured people with the same annual income don't, which can overstate how price-sensitive the model is. Modeling income uncertainty for everyone is the symmetric alternative.
- **Silver plans with cost-sharing reductions** are separate plan designs at the 73%, 87% and 94% actuarial-value levels. CBO instead enters them as a lump-sum cut to expected OOP. This is a modeling choice, not a change in eligibility.
- **Employer coverage.** The worker contribution is a single national figure, made post-tax with PolicyEngine's federal income plus payroll marginal rate. The affordability firewall is applied at 9.96% of income.
- **Cost of being uninsured** (reworked 2026-11-25). This follows the structure in CBO's 2021 deck (slides 25-26):
  - bills are typical-plan spending scaled down for charity care, more so at low income: κ(fpl) × s;
  - out-of-pocket payments are capped at a value rising with income;
  - unpaid bills cost θ < 1 per dollar.

  κ is fitted to what full-year uninsured adults 19-64 actually pay in MEPS 2023-24, by income band ([analysis/fit_uninsured_rule.R](analysis/fit_uninsured_rule.R), targets from [analysis/meps_uninsured_oop.R](analysis/meps_uninsured_oop.R)). The fit is κ = 0.042 + 0.0047 × fpl/100, so the uninsured pay about 4-9% of typical-plan spending. Model means match MEPS within about $140 per band ($494 vs $470 below 100% of poverty, $1,084 vs $958 above 400%), but the model's spread is about 20% too narrow.

  The data don't pin down a cap: the fit drives it above every spending state. So the cap is set to infinity and the debt term (θ = 0.25) is inactive until we have wealth data.

  The old rule (half of spending, capped at the larger of $1,000 and 20% of income) implied $2,095 a year against MEPS's $625. Risk aversion for the uninsured is still lower than for the insured (2019 deck, slide 21).
- **Held constant** (CBO guide pp. 5-6): people with Medicare, military/VA or other coverage, and employer dependents (including nondependent children on a parent's plan). Also adults with both Medicaid and employer coverage, and people eligible for Medicaid through disability. That is 22.0M people. The model covers 64.1M.
- **Calibration.**
  - Shifters are set for each coverage group (Medicaid, employer, marketplace, outside the marketplace), using CBO's age bands crossed with income bands. A cell with fewer than 25 observed choosers pools to its income band.
  - National tier offsets hit a 30/56/14 bronze/silver/gold split.
  - Uninsured is the reference (shifter 0).
  - Because there is one shifter per cell, the base-year fit is exact by construction. The test of the model is how it responds to policy changes, not the base-year fit.

## Results (run 20261125_134917: credit-eligibility fix plus MEPS-fitted uninsured rule)

**Base year, millions of single-person HIUs under 65:**

| Coverage | Count |
|---|---|
| Uninsured | 13.1 |
| Medicaid | 11.9 |
| Employer | 31.9 |
| Marketplace | 4.3 |
| Outside the marketplace | 2.8 |

**Plan designs.** Their actuarial values on our population are:

| Plan | Bronze | Silver | Gold | CSR 73 | CSR 87 | CSR 94 | Employer |
|---|---|---|---|---|---|---|---|
| AV | 0.646 | 0.676 | 0.802 | 0.715 | 0.883 | 0.933 | 0.818 |

Metal levels are defined on CMS's lower-spending standard population, so bronze and silver come out above 60% and 70% here. On our spending, no bronze design with the legal $10,600 maximum gets below an AV of 0.64.

**Responses, shifters held fixed, no premium feedback:**

| Scenario | Marketplace | Uninsured | Outside marketplace |
|---|---|---|---|
| Net marketplace premiums +$100/month | -1.34M (-31%) | +0.88M | +0.23M |
| Enhanced PTCs restored for 2026 | +1.63M (+38%) | -1.25M | -0.24M |

The marketplace changes in earlier runs were:
- **First build** (run 20261125_125244): -1.51M and +1.68M.
- **After the eligibility fix** (run 20261125_132138): -1.39M and +1.67M. Credit-eligible singles rose from 10.7M to 12.6M; 3.30M people report a subsidy, and 1.84M of them fail the rules.

The implied marketplace semi-elasticity is -3.1% per $10 a month of net premium (-3.5% in the first build). That is about half of Finkelstein, Hendren and Shepard's (2019, *AER* 109(4), abstract) Massachusetts estimate: take-up drops about 25 percent per $40 increase in monthly premiums, roughly 6% per $10 a month. Their population is adults below 300% of poverty facing low premiums, so the comparison is approximate. The paper is in `references/external/`. The enhanced-PTC response covers singles only, for one year, with no improvement in the risk pool. It is a smoke test, not a comparison to CBO's score.

## Price sensitivity: what the outside anchors imply (2026-11-25)

[analysis/response_grid.R](analysis/response_grid.R) recalibrated the model at 60 combinations of β (2e-4 to 1.2e-3), μ (0.3 to 1.0) and ρ (5e-5 to 5e-4). [analysis/fhs_comparison.R](analysis/fhs_comparison.R) extended β to 2.4e-3 at μ = 0.5, ρ = 2e-4. The chart is `output/beta_anchors_20261125_145536.png` ([analysis/plot_beta_anchors.R](analysis/plot_beta_anchors.R)).

- **β drives almost everything.** Across the grid, μ moves the enhanced-credit response by at most 0.02M, and ρ by at most 0.15M (at the highest β).
- **The two outside anchors disagree by about 2x:**

| β | Take-up drop per +$40/month, credit-eligible singles at 100-300% FPL | Enhanced credits restored: fewer uninsured singles |
|---|---|---|
| 4e-4 | 9.0% | 0.95M |
| **6e-4 (current default)** | **11.9%** | **1.25M** |
| 8e-4 | 14.3% | 1.48M |
| 1.2e-3 | 18.3% | 1.81M |
| 1.8e-3 | 22.7% | 2.12M |
| 2.4e-3 | 25.8% | 2.31M |

- **Finkelstein, Hendren and Shepard (2019):** about 25% per $40 a month, which needs β ≈ 2.3e-3. Their setting is Massachusetts CommCare, 2011-13, below 300% of poverty, near-zero premiums and an individual mandate, estimated at subsidy discontinuities. It is a local estimate in a low-premium market.
- **CBO bridge: 1.4M to 1.9M fewer uninsured singles.** This scales CBO 61734 (+3.6M insured in 2030, all ages) by the singles' share of subsidized marketplace enrollment (0.39) or of lawfully present uninsured at 100-400% of poverty (0.53). It needs β ≈ 8e-4 to 1.3e-3. The bridge is crude: CBO's figure includes premium feedback (benchmark premiums 7.6% lower) and is for 2030, while this model is static and for 2026. Adding feedback would lower the β the bridge implies.
- The default (6e-4) is below both anchors. If the goal is to replicate CBO, the CBO-consistent range is the relevant one, and the real fit has to wait for families and the premium loop.
- **Calibration iterations grow with β:** 890 at 6e-4, 4,229 at 2.4e-3, against a cap of 5,000. Add a warm start or a larger step before going higher.
- **Run note:** the first grid run took 49 minutes because the forked workers multithreaded (load average 65 on 8 cores). The script now pins one thread per worker. In that run's CSV, `semi_per_10_month` is actually percent per $100 a year; multiply it by 1.2. The script is fixed for future runs.

## Families (pass 1, 2026-11-25)

**Scope.**
- 25,875 multiperson HIUs, 171.6M people under 65.
- Members held constant follow the singles rules, plus anyone 65 or older.
- **12 of CBO's 36 alternatives:** everyone uninsured; public coverage for eligible members (rest uninsured); each head's employer family plan; the family plan with eligible members on public coverage (only when some but not all are eligible, CBO's `split_decision_hiu`); and marketplace and outside-marketplace bronze, silver and gold.
- **Left for pass 2:** single-coverage combinations for multiple workers (22 alternatives), children double-covered by Medicaid and the family plan (2), and nondependent children joining a parent's plan.
- No household has more than two heads with an employer offer.

**Mechanics.**
- **Family spending:** 100 health-state draws per HIU, members independent (2021 deck slide 30), common random numbers across alternatives.
- **Plan out-of-pocket costs:** charged on the plan members' total spending, with family deductible and maximum at twice self-only.
- **Premiums:** the federal age curve, with only the three oldest children under 21 charged. The credit is computed on the family benchmark at the head's tax-unit income (projected income for reporters).
- **Family employer contribution:** $7,260, an ASSUMPTION based on KFF 2025 grown 6%.
- **GNL allocations:** the share of members getting each kind of coverage under the alternative, computed from the data (2021 deck slide 32). Under the family-plus-public option, 44% are on the employer plan and 56% on public coverage. Under the marketplace options, 87% are on the plan, 11% on public coverage and 1.5% uninsured.
- **Shifters:** set by HIU, head's age band x income band, calibrated to people in each household's chosen alternative group.

**Base year.** The household-level fit is exact. Person-level coverage is not, because pass 1 has no mixed alternatives (for example, one member on the employer plan and another uninsured). Predicted vs observed, millions:

| Coverage | Predicted | Observed |
|---|---|---|
| Employer | 106.6 | 107.5 |
| Medicaid | 46.1 | 40.9 |
| Marketplace | 5.3 | 6.8 |
| Outside the marketplace | 3.1 | 3.6 |
| Uninsured | 10.5 | 12.8 |

The public-coverage option puts every eligible member on Medicaid, including people the CPS shows as uninsured.

**First all-household test: enhanced credits restored for 2026, static, β = 1.0e-3** (run 20261125_173715):

| Change, millions | Families | Singles | All |
|---|---|---|---|
| Uninsured | -1.94 | -1.81 | **-3.75** |
| Marketplace | +4.15 | +2.40 | +6.55 |
| Outside marketplace | -0.90 | -0.33 | -1.23 |
| Employer | -1.34 | -0.05 | -1.39 |
| Medicaid | +0.03 | -0.20 | -0.17 |

CBO 61734: +3.6M insured in 2030 and +3.8M in 2035. **Treat the near match with caution:**
- **Not fully independent.** β was set from a CBO bridge that used singles' shares. The family response itself played no part in choosing β, so it is a partial check.
- **The model lacks premium feedback.** CBO has benchmark premiums 7.6% lower, which would add coverage.
- **Family credit eligibility is overstated, which inflates the family response and crowd-out.** Pass 1 makes the whole family eligible when the family contribution is unaffordable. Under the 2023 family-glitch fix, the worker stays ineligible if self-only coverage is affordable. That likely explains the 1.34M drop in families' employer coverage.
- **Different years:** 2026 here, 2030 for CBO.

**Family shifters are large.** Employer family coverage: $11,000-$26,000 per household per year. Marketplace and outside-marketplace: up to $38,000-$39,000 for older heads. This is the singles story at family scale: being uninsured is cheap in cash (MEPS fit), family premiums are large, and the shifters carry the non-financial value of coverage.

**Run time.** The first family runs took 37 minutes, almost all in calibration (7,596 iterations at 0.26 s). Two fixes brought it to 1.7 minutes with the same solution (shifters within $1, responses identical):
- row maxima with `max.col` instead of `apply(A, 1, max)`;
- a Newton-style calibration step that divides the log error by β(1 − share) instead of β, since the old step was up to 10x too small for groups with large shares.

The singles calibration went from 1,455 iterations to 295.

**Bug fixed on the way.** Shifter cells were blank for people whose coverage group was unavailable in the base year, so a policy that made it available gave them a shifter of 0. Keys are now set for everyone. This raised the singles enhanced-credit response from 1.67M to 1.81M fewer uninsured.

## Families pass 2 (2026-11-25, run 20261125_182351)

**What changed from pass 1:**
- **Credit eligibility follows the 2023 family-glitch rule.** A worker with affordable self-only coverage is barred; the rest of the family is eligible if family coverage is unaffordable. This bars 7.4M workers. Credit-eligible family members under current law fall from 28.3M to **11.8M**.
- **CBO's remaining options for HIUs with up to two offers:** single-coverage combinations (S1, S2, S12 with the rest uninsured; SPO1, SPO2, SPO12 with eligible non-takers on public) and double coverage for children (ECD1, ECD2: family plan with Medicaid secondary).
- **New, not in CBO's 2019 code: worker on self-only employer coverage plus the rest of the family in the marketplace** (SM1/SM2 × bronze/silver/gold). It sits in both the employer and marketplace nests of the GNL. The 2023 rule makes this arrangement real, and 2.25M CPS family members are in employer-plus-nongroup mixes that no CBO option produces. **Flagged departure from CBO.**
- **Shifters are per member by coverage type** (`R/09_family_calibrate.R`), as in CBO's sum over members.
- **Calibration targets are feasible by construction.** Each HIU's observed alternative is the available alternative that best matches its members' observed coverage. That reproduces **97.4%** of family members' observed types; the rest are mixes no alternative represents.

**Base year, modeled family members, millions:**

| Coverage | Predicted | Raw CPS | Pass 1 predicted |
|---|---|---|---|
| Employer | 108.0 | 107.5 | 106.6 |
| Medicaid | 41.3 | 40.9 | 46.1 |
| Marketplace | 5.9 | 6.1 | 5.3 |
| Outside the marketplace | 3.7 | 4.4 | 3.1 |
| Uninsured | 12.7 | 12.8 | 10.5 |

**Shifters per member per year** (median across cells, range in parentheses):

| Coverage | Median | Range |
|---|---|---|
| Employer | $4,700 | $2,200-$10,900 |
| Medicaid | $2,700 | $600-$10,200 |
| Marketplace | $6,900 | -$300 to $16,300 |
| Outside the marketplace | $9,900 | $4,700-$21,600 |

**Enhanced PTCs restored for 2026, static, β = 1e-3, change in millions:**

| | Families | Singles | All | All, pass 1 |
|---|---|---|---|---|
| Uninsured | -2.26 | -1.81 | **-4.07** | -3.75 |
| Marketplace | +3.73 | +2.40 | +6.12 | +6.55 |
| Employer | -0.88 | -0.05 | -0.94 | -1.39 |
| Medicaid | +0.43 | -0.20 | +0.22 | -0.17 |
| Outside marketplace | -1.01 | -0.33 | -1.34 | -1.23 |

CBO 61734: +3.6M insured in 2030 and +3.8M in 2035.
- **Employer crowd-out fell, as expected from the worker rule:** -0.88M among families vs -1.34M in pass 1.
- **The uninsured response rose.** The new worker-ESI + family-marketplace options let families whose worker has employer coverage but whose spouse and children are uninsured buy subsidized marketplace coverage. Those are exactly the families the family-glitch fix targets.
- **Families' Medicaid rises 0.43M:** eligible children enroll when the family moves into coverage.
- **The model is now 0.5M above CBO without premium feedback,** which would add more. Two readings: either β (set from a crude singles bridge) is somewhat high, or CBO's family response is smaller. The premium loop and a direct fit to CBO's numbers will settle it.

Families' price test: marketplace net premium +$100 a month gives -13.8% family marketplace enrollment (pass 1: -28.6%).

**Known artifacts to fix next:**
- **The double-coverage option (ECD) dominates the family plan in our utility.** Medicaid as secondary payer is free, with no hassle cost, so 7.5M people are predicted in ECD although its observed type counts are the same as EF.
- **Dual-offer couples without eligible children are predicted largely in S12** (each spouse on their own self-only plan; 16.9M people). That is cheaper than family coverage and covers both, so it is economically right for childless couples. The matching, though, labels them EF1, which ranks earlier in the alternative list.

Neither changes person-level coverage types, but both matter for the employer model and for premiums by plan type. Fix candidates: a double-coverage shifter, and matching observed alternatives on enrollment type (single vs family) using CPS `NOW_GRPFTYP`.

## Nongroup premium loop (2026-11-25, run 20261125_183324)

[R/10_premium_loop.R](R/10_premium_loop.R), [run_combined.R](run_combined.R) (singles and families together, about 4.5 minutes).

**How it works.**
- **One national single risk pool:** marketplace plus outside-marketplace plans (ACA single risk pool). State pools are a later refinement; flagged.
- **Insurer claims:** members' expected spending minus expected plan out-of-pocket. For silver with cost-sharing reductions, the reduction is counted as a claim, since CSRs are unfunded and loaded onto silver.
- **Premium scaling:** every nongroup premium and the benchmark scale by φ. The base year is anchored at φ = 1 with observed premiums, so the insurer loading cancels. In a scenario, φ solves φ = R(φ) / R0, where R = claims / base premiums over predicted enrollment. Credits are recomputed at each φ.
- **Solver:** damped iteration, converges in about 11 steps.

**Base year.** The modeled pool is 16.7M people, with $130B of expected claims against $133B of premiums. The implied loss ratio is **R0 = 0.973**.

*Correction (2026-11-25 evening):* an earlier version of this note compared R0 with medical loss ratios of 0.80-0.90. That range is the market's historical norm, not the recent individual market. Insurers' own Unified Rate Review filings show individual-market claims / premiums of **1.03 in 2024** (19.7M member-years) and **1.00 in 2022** (`data/raw/cms_urr_puf_2026-11-25/`). So 0.97 is realistic. The loading cancels in the loop, so R0 does not bias the premium response directly.

**Enhanced PTCs restored for 2026, all modeled people under 65, millions:**

| | Base | Static change | With premium feedback |
|---|---|---|---|
| Uninsured | 25.82 | -4.07 | **-4.15** |
| Marketplace | 10.25 | +6.12 | +6.14 |
| Outside marketplace | 6.49 | -1.34 | -1.10 |
| Employer | 139.98 | -0.94 | -1.10 |
| Medicaid | 53.16 | +0.22 | +0.21 |

The nongroup premium factor is **0.990: premiums 1.0% lower, against CBO's 7.6%.**

**Why the premium effect is small: almost no adverse selection.** The MEPS-fitted uninsured rule has the uninsured paying about 5% of typical-plan spending, proportionally, with no binding cap and no debt cost. So the financial value of coverage barely rises with expected spending, and new enrollees are about as costly as the existing pool. Removing the 400% cliff also adds older enrollees, who are costly per rated dollar under the 3:1 age band, which pushes the other way.

CBO's 2021 uninsured structure has three parts:
- bills scaled down for charity care only at low income;
- payments capped by income and wealth;
- unpaid bills that cost θ per dollar.

That makes the value of coverage rise steeply with expected spending, which is what generates selection and CBO's 7.6%.

**Identification.** MEPS pins what the uninsured *pay*, but it cannot see unpaid bills, so it cannot pin θ or the cap. CBO's premium response can. The natural next step is a joint fit:
- β to CBO's coverage response;
- θ, with the cap re-fit to MEPS under CBO's structure, to CBO's -7.6%;
- then check against held-out CBO scores.

## Joint fit of β and θ, first grid (2026-11-25, `analysis/fit_joint.R`, run 20261125_184142, 32 minutes)

**Setup.** θ is the utility cost per dollar of unpaid medical bills for the uninsured, applied to c(fpl) × (typical spending − paid), with c rising from 0 to 1 at 400% FPL (00_params.R). What the uninsured pay stays at the MEPS fit. For each (β, θ), both models are recalibrated at base premiums and the premium loop is solved with enhanced PTCs restored.

**Targets** from CBO 61734:
- 3.6M more insured in the steady-state years 2027-2033, scaled to our population: 3.48M;
- benchmark premiums -8.2% in steady state. CBO gives a 10-year average of -7.6%, with 2026 at only -2.4%.

**Results** (15 of 16 points converged; the premium loop failed at β 1e-3, θ 0.1):

| β | θ | Fewer uninsured | Premiums | Marketplace | Employer | Base loss ratio R0 |
|---|---|---|---|---|---|---|
| 6e-4 | 0 | 3.38 | -0.7% | +5.07 | -0.80 | 0.98 |
| 6e-4 | 0.10 | 4.09 | -8.5% | +5.14 | -2.04 | 1.15 |
| 6e-4 | 0.25 | 4.12 | -12.7% | +4.76 | -2.51 | 1.28 |
| 6e-4 | 0.50 | 2.72 | -9.5% | +3.86 | -1.39 | 1.32 |
| 1e-3 | 0 | 4.15 | -1.0% | +6.14 | -1.10 | 0.97 |
| 1e-3 | 0.25 | 5.75 | -17.8% | +5.93 | -4.67 | 1.31 |
| 1.5e-3 | 0 | 4.64 | -1.3% | +6.86 | -1.29 | 0.97 |
| 1.5e-3 | 0.10 | 6.29 | -13.5% | +7.23 | -4.66 | 1.18 |
| 2.2e-3 | 0.10 | 7.01 | -14.9% | +7.98 | -5.82 | 1.19 |
| 2.2e-3 | 0.25 | 8.86 | -26.2% | +7.77 | -11.06 | 1.33 |

Coverage, marketplace and employer columns are changes in millions.

**What it shows:**
1. **θ drives the premium response** and adds to the coverage response up to θ ≈ 0.25. At θ = 0.5 the response falls, because nearly everyone who values coverage is already insured in the base year. **β drives the marketplace response.**
2. **Hitting both CBO numbers is possible** (by extrapolation, β ≈ 4.5e-4 and θ ≈ 0.11), but at θ ≈ 0.1 the base pool's loss ratio is about 1.15 against the actual 1.03. The debt cost changes *who* insures in the base year toward the sick.
3. **Dropping the D1 level scalar (1.125) would bring θ ≈ 0.1 to R0 ≈ 1.02,** matching the rate filings. Hypothesis to test: no level scalar and θ ≈ 0.1. That would mean observed premiums argue against scaling spending to CBO's published $6,700.
4. **Employer crowd-out grows quickly with β and θ** (-4.7M to -11M at θ = 0.25). That is not plausible for this policy and needs a look at which family alternatives drive it.

**CBO's coverage target mixes household and employer responses.** CBO 60437 (June 2024 letter, permanent extension, 2025-2034 average):

| Coverage | Change |
|---|---|
| Insured | +3.4M |
| Marketplace | **+6.9M** (subsidized +7.4M, unsubsidized -0.6M) |
| Medicaid/CHIP | +0.5M |
| Outside the marketplace | -0.5M |
| Employer | **-3.5M**, "driven primarily by a reduction in offers of employment-based coverage" |

We have no employer offer model yet. So **β should be fitted to the marketplace gain (+6.9M), not the net insured change**, and net insured compared only once employer offers exist. (At β = 1.5e-3 and θ = 0 the marketplace gain is +6.86M.)

**Next fit:**
- a robust 1-D root finder for the premium loop instead of damped iteration;
- 2026 OEP tier shares (40/43/17) instead of the 2025-like 30/56/14;
- targets: marketplace +6.9M (β), premiums -8.2% (θ), base loss ratio about 1.0-1.03 (spending level: with and without the D1 scalar);
- outputs to compare later: net insured, employer, Medicaid.

## Joint fit, second pass (2026-11-25, run 20261125_193018, 43 minutes)

**Setup.** Base file **v3** (CBO's population, 283.4M under 65), 2026 OEP tier shares, root-finder premium loop. The grid is β × θ × spending level: 1 = with the D1 level scalar, 0.889 = without it. What the uninsured *pay* is held at the MEPS fit either way.

**Results:**

| β | θ | Spending | Base loss ratio R0 | Premiums | Marketplace | Fewer uninsured | Employer |
|---|---|---|---|---|---|---|---|
| 1.1e-3 | 0.03 | 0.889 | 0.920 | -4.0% | +6.66 | 4.86 | -1.81 |
| 1.1e-3 | 0.06 | 0.889 | 0.968 | -6.7% | +6.72 | 5.22 | -2.47 |
| 1.1e-3 | 0.10 | 0.889 | 1.023 | -9.8% | +6.73 | 5.58 | -3.31 |
| 1.5e-3 | 0.06 | 0.889 | 0.973 | -7.5% | +7.33 | 5.78 | -2.91 |
| 1.5e-3 | 0.10 | 0.889 | 1.030 | -10.9% | +7.39 | 6.25 | -4.05 |
| 1.1e-3 | 0.06 | 1 | 1.125 | -7.1% | +6.68 | 5.20 | -2.55 |
| 1.1e-3 | 0.10 | 1 | 1.193 | -10.5% | +6.66 | 5.59 | -3.49 |
| 1.5e-3 | 0.10 | 1 | 1.199 | -11.4% | +7.31 | 6.23 | -4.19 |

Marketplace, uninsured and employer columns are changes in millions.

**Findings:**
1. **Without the D1 level scalar, the premium response and the actual loss ratio agree.** θ ≈ 0.075 gives premiums about -8.2% with R0 ≈ 0.99, against insurers' 1.03 in 2024. With the scalar, the same premium response comes with R0 ≈ 1.13. Observed premiums are an independent argument against scaling health spending up to CBO's published $6,700 (decision D1).
2. **The β target needs rethinking.** Matching CBO's +6.9M marketplace gain (β ≈ 1.2e-3) gives about 5.4M fewer uninsured, against CBO's 3.4-3.6M. Employer offer changes mostly move people *between* coverage types (employer to marketplace), so CBO's marketplace gain includes switching that a household-only model cannot produce, while its net insured gain is mostly household behavior.
3. **Household-driven employer losses are already -2.5M to -3.3M** at these parameters, although CBO attributes most of its -3.5M to employer offers. That is too much household switching out of employer plans (diagnosed in `validation/diagnose_esi.R`).

## Validation on held-out targets (2026-11-25, `validation/validate.R`, `validation/diagnose_esi.R`)

**(a) CBO S. 3385 / H.R. 1834 (extension through 2028), 2028 effects.** Not used in fitting. Base file v3, spend_scale 0.889.

| 2028 effect | CBO | P2: β 6.5e-4, θ 0.08 (**current default**) | P1: β 1.23e-3, θ 0.075 |
|---|---|---|---|
| Insured | +4.0M | **+4.20M** | +5.60M |
| Marketplace | +6.2M | +5.52M | +6.96M |
| Medicaid/CHIP | +0.4M | +0.17M | +0.10M |
| Outside marketplace | -0.5M | +0.36M (wrong sign) | +1.55M (wrong sign) |
| Employer | -2.1M | **-1.85M** | -3.01M |
| Benchmark premiums | -9.0% | -6.3% | -8.3% |
| Base loss ratio (insurers: 1.03) | | 0.98 | 0.99 |

P2 reproduces the insured total and the employer change. P1 reproduces premiums and marketplace but overshoots coverage and employer losses. Neither gets the outside-marketplace change right.

**Why the employer and outside-marketplace changes go wrong** (`diagnose_esi.R`, P1). Families with *no* credit-eligible member lose 1.3M employer coverage, and families with an affordable family offer above 400% FPL lose 0.8M. The cause is the premium loop cutting unsubsidized premiums about 8%, roughly $1,600 on a $20,000 family policy. In the 2019 linear utility, a dollar moves a high-income family as much as a low-income single person, so unsubsidized families switch from employer coverage to unsubsidized nongroup plans. CBO's 2021 expected log utility makes dollars matter less at higher incomes, which is the structural fix.

**(b) CMS open enrollment 2025 → 2026 (enhanced credits expired).** Change in plan selections, actual vs model:

| Group | Actual (first year) | Model, P2 (steady state) |
|---|---|---|
| Total | -4.9% | -34% |
| 400-500% FPL | -45% | -35% |
| Over 500% FPL | -27% | -49% |
| 100-400% FPL | -9% to +7% | -16% to -51% |

The pattern correlation across income and age bands is about 0. Two reasons:
- **Timing.** The first year is muted by automatic re-enrollment; effectuated enrollment fell about 13%, and CBO's own 2026 effect is about half its steady state.
- **The base data, more fundamentally.** The model has 10.7M marketplace enrollees against 23M CMS plan selections, and **17% of the model's enrollees are at 100-150% FPL against 46% in CMS data**. The CPS undercounts marketplace coverage and measures annual rather than projected income.

CBO calibrates to CMS enrollment data. Calibrating marketplace enrollment by income to the CMS files is the highest-value next step.

## CMS marketplace calibration (session 6, 2026-11-25): base file v4

**What changed.**
- **Base file v4** ([base_file/R/11_marketplace_adjust.R](../base_file/R/11_marketplace_adjust.R), `Rscript base_file/run_marketplace_adjust.R`, 41 s). Details in `base_file/README.md`.
  - Marketplace under 65 goes from 12.5M to 16.6M, CBO's February 2026 baseline level (16.9M all ages), by relabeling lawful off-marketplace reporters. The relabel rates are chosen toward CMS 2026's mix by state group, age and income.
  - Off-marketplace goes from 8.0M to 3.9M (CBO: 3.1M outside plus 1.0M BHP). Total nongroup, uninsured, Medicaid and employer coverage are unchanged.
  - Every enrollee tax unit gets a **projected FPL** (`fpl_proj_mkt`): a monotone quantile map of annual FPL onto CMS's 2026 income distribution, separately for expansion and non-expansion states.
- **Why not CMS's level (about 21M effectuated)?** It does not fit inside CBO's 20.7M under-65 nongroup total next to CBO's 3.1M off-marketplace and 1.0M BHP. CBO's baseline is the CMS-calibrated level our base year has to match. A CMS-level variant can be built (`run_marketplace_adjust.R cms`) but was not run through the model.
- **Choice model, two new switches in `00_params.R`, both TRUE by default:**
  - `mkt_proj_income`: enrollees' credit runs on the CMS-mapped projected income. Credit-eligible "reporter" status means projected income in 100-400% FPL; the CPS subsidy question `NOW_MRKS` is no longer used.
  - `cells_on_proj_income`: shifter cells use projected income (CMS-measured, as in CBO's targets) instead of annual income. With annual-income cells, a cell's predicted enrollment leaks to uninsured people with higher projected income: the base-year share at 100-150% FPL fell to 34%.
- **Plumbing.** `cm_base_file()` points `fit_joint.R`, `validate.R`, `diagnose_esi.R` and `run_combined.R` at v4; the environment variable `HISIM_BASE_FILE` overrides it. `validate.R` takes optional 4th and 5th arguments (the two switches). `fit_joint.R point beta theta` now uses the default `spend_scale`; it used to silently use 1.

**Base year.** The modeled marketplace is 14.3M. Of the 16.6M in the base file, 0.7M also have employer coverage (typed employer), 0.5M also have Medicaid, 0.5M are held constant, and 0.3M are public-eligible family members. The modeled share at 100-150% FPL is 39.5%, against CMS's 46%. The ceiling is about 42%, because those leaks are concentrated at low income. Above 150% the shares are within 2 points of CMS.

**Refit grid on v4** (run 20261125_212916, 26 minutes, spend_scale 1/1.1253; enhanced credits, change in millions):

| β | θ | Fewer uninsured | Premiums | Marketplace | Employer | R0 |
|---|---|---|---|---|---|---|
| 4.5e-4 | 0.05 | 3.33 | -2.8% | +4.40 | -0.96 | 0.996 |
| 4.5e-4 | 0.08 | 3.34 | -3.9% | +4.40 | -1.03 | 1.030 |
| 4.5e-4 | 0.14 | 3.28 | -5.4% | +4.32 | -1.10 | 1.083 |
| **5e-4 (P3)** | **0.08** | **3.58** | **-4.2%** | **+4.67** | **-1.10** | **1.033** |
| **6.5e-4 (P2)** | **0.08** | **4.20** | **-4.9%** | **+5.35** | **-1.28** | **1.039** |
| 6.5e-4 | 0.14 | 4.14 | -6.8% | +5.26 | -1.40 | 1.096 |
| 9e-4 | 0.08 | 5.00 | -5.8% | +6.20 | -1.49 | 1.045 |
| 9e-4 | 0.14 | 4.91 | -8.0% | +6.06 | -1.66 | 1.105 |

All 12 points are in `output/fit_joint_grid_20261125_212916.csv`; P3 is a separate point run.

- **The premium response is smaller on v4.** CBO's -8.2% would need θ ≈ 0.14 at β 9e-4, or well above 0.14 at the β that matches coverage. Either way R0 would be 1.10 or more, against insurers' 1.03. A pool weighted toward low-income, heavily subsidized enrollees has less room for selection. The 2021 utility form (step 2) is the structural candidate.
- **P3 (β 5e-4, θ 0.08)** hits CBO 61734's steady-state -3.6M uninsured and R0 1.03. **P2 (β 6.5e-4, θ 0.08)** hits S.3385's 2028 +4.0M.
- **The model cannot tell these two targets apart.** The 61734 fit experiment and the S.3385 validation are the same static experiment, enhanced credits with premium feedback. So "held-out" here only means a different CBO number for the same experiment: CBO's two scores differ by 0.4M (different baselines and years).
- **Defaults left at P2.** Moving to P3 is an owner decision (`PROGRESS_PLAN.md` D8).

**Validation: CBO S.3385 2028 composition and the CMS 2025→2026 OEP pattern** (`validate.R`; outputs `output/validation_*_20261125_21*.csv`):

| | CBO | v3, P2 (session 5) | **v4, P2 (default)** | v4, P2, annual cells | v4, P2, Step A only | v4, P3 | v4, P2, spend_scale 1 |
|---|---|---|---|---|---|---|---|
| Insured | +4.0 | +4.20 | **+4.20** | +3.91 | +4.39 | +3.58 | +4.18 |
| Marketplace | +6.2 | +5.52 | **+5.35** | +5.15 | +5.97 | +4.67 | +5.31 |
| Medicaid/CHIP | +0.4 | +0.17 | **+0.21** | +0.20 | +0.25 | +0.19 | +0.21 |
| Outside marketplace | -0.5 | +0.36 | **-0.08** | -0.14 | -0.07 | -0.18 | -0.03 |
| Employer | -2.1 | -1.85 | **-1.28** | -1.30 | -1.75 | -1.10 | -1.30 |
| Benchmark premiums | -9.0% | -6.3% | **-4.9%** | -5.0% | -6.4% | -4.2% | -5.4% |
| Base loss ratio R0 (insurers 1.03) | | 0.98 | **1.04** | 1.05 | 0.99 | 1.03 | 1.20 |
| OEP correlation, all 14 bands | | -0.06 | **0.38** | 0.52 | -0.02 | 0.42 | 0.42 |
| OEP correlation, income bands ≥100% FPL | | 0.19 | **0.73** | 0.86 | 0.25 | 0.79 | 0.74 |
| OEP correlation, age bands | | 0.79 | **-0.33** | 0.07 | 0.48 | -0.51 | -0.31 |
| Base-year marketplace at 100-150% FPL (CMS 46%) | | 17% | **39.5%** | 34% | 14.5% | 39% | 39.4% |

Coverage rows are changes in millions. "Step A only" turns off the income map (`mkt_proj_income = FALSE`), with annual-income cells. "Annual cells" keeps the map but uses annual-income shifter cells.

**What it shows:**
1. **The income map is what reproduces the OEP pattern.** The model's 2025→2026 drop by income band now lines up with CMS's: small at 100-150% FPL (-11.5% vs CMS -1.8%), largest at 400-500% (-61% vs -45%). Correlation across income bands at 100%+ is 0.73 (0.19 on v3); across all 14 bands, 0.38. Relabeling alone (Step A) does nothing for the pattern.
   - The level still differs: -27% vs -4.9%. CMS's number is first-year plan selections, muted by automatic re-enrollment; the model's is a steady state.
   - The age pattern does not match, but CMS's age changes are small (+3% to -9%) and carry little signal.
2. **S.3385 composition at the default (P2): mixed against session 5, not uniformly better.**
   - Better: the outside-marketplace change has the right sign (-0.08M vs CBO -0.5M; was +0.36M); Medicaid is slightly closer.
   - Same: insured.
   - Worse: marketplace (+5.35M vs +5.52M), employer (-1.28M vs -1.85M against CBO -2.1M) and premiums (-4.9% vs -6.3% against -9.0%).
   - The employer and premium losses go together: smaller premium cuts mean fewer unsubsidized families leaving employer plans. That family switching was the mechanism diagnosed as wrong in `diagnose_esi.R`, so part of the "worse" employer number may be the model relying less on a wrong channel.
3. **The trade-off is visible in the "Step A only" column:** CPS incomes fit CBO's composition better, CMS incomes fit CMS's enrollment pattern better. CBO calibrates to CMS by income, so its model should behave like the CMS-income version. Its larger premium response and employer decline must then come from structure we lack (2021 log utility, the employer offer model).
4. **spend_scale (owner decision: keep 1/1.1253).** At 1 the coverage effects are nearly unchanged (insured +4.18M, premiums -5.4%), but R0 is 1.20 against insurers' 1.03.

**Flagged changes in empirical meaning:**
- Enrollees' projected income is often well below their annual income. The median goes from 260% to 135% FPL in non-expansion states and from 281% to 209% in expansion states, so their credits and cost-sharing reductions are larger.
- Only enrollees get projected income. Uninsured people with the same annual income keep it, an asymmetry that grows with this change.
- The CPS subsidy question no longer sets credit eligibility for enrollees.
- 0.85M marketplace reporters imputed as not lawfully present are recoded off-marketplace in the base file (no change in modeled behavior).
- 5.0M off-marketplace reporters are relabeled marketplace.
- CMS's 100-150% FPL concentration is taken at face value, though part of it may reflect improper broker enrollment reported in 2024-25.

**Credit check: does the income map give enrollees the credits CMS reports?** (`validation/credit_check.R`, 19 s, `output/credit_check_20261125_221317.csv`). No calibration is involved: the model's premium and credit functions are applied to observed base-year enrollees (2026 premiums, current law), averaged over CMS's 2026 tier shares, with the credit capped at the plan premium. The comparison is CMS's 2026 OEP state-level file.

| Per enrollee per month, 2026 | CMS 2026 OEP | v4 with map (default) | v4, legacy rule | v3 (session 5) |
|---|---|---|---|---|
| Share with a credit | 86.6% | 87.8% | 68.4% | 78.4% |
| Average credit among recipients | $650 | $672 | $603 | $606 |
| Gross premium | $741 | $774 | $774 | $791 |
| Net premium, all enrollees | $178 | $184 | $362 | $316 |
| Expansion states: share with credit / average credit / net premium | 79.8% / $580 / $252 | 81.0% / $625 / $264 | 68.7% / $577 / $374 | |
| Non-expansion states | 92.4% / $701 / $116 | 94.6% / $712 / $103 | 68.1% / $628 / $349 | |

- **The map passes.** Credits are within 3% of CMS nationally (8% high in expansion states, 2% in non-expansion states), and net premiums are within $6.
- **Without the map, enrollees pay about twice CMS's net premium**, because too few get a credit (68% vs 87%). That is the base the session 5 responses were computed on.
- **Gross premiums run 4% high.** This is the benchmark imputation or the tier-price ratios, not the income map.
- **The CSR mix is not comparable as measured.** The model's 94% CSR share among CSR-eligible enrollees is 59%, against 81% among CMS's CSR recipients. CMS counts only silver buyers, and the 94% level is the one worth buying silver for, so CMS's mix is selected toward 94%.
- This settles the main doubt in D9(b): the mapped incomes are not too aggressive, judged by the dollars enrollees actually receive. The face-value caveat about improper enrollment still applies, since those enrollees' credits are real dollars too.

## 2021 utility form: expected log utility (session 7, 2026-11-25)

**What it is.** CBO's 2021 deck (slide 23) replaces the 2019 linear utility with expected log utility over health states:

$$V_n = \sum_s p(s)\,\ln\big(Y - C_n - \text{OOP}_n(s) - \theta\,\text{debt}_n(s)\big) + \delta_n$$

- $Y$ is the HIU's disposable income (`pe_disposable_income_hiu`, the deck's gross income minus taxes). $C_n$ is the post-tax, post-credit premium, as in the 2019 form.
- A premium dollar costs $1/\text{consumption}$ in utility, so it moves a $200,000 family about a tenth as much as a $20,000 one. Risk aversion comes from the curvature (relative risk aversion 1); $\rho$ is not used.
- The uninsured keep the MEPS-fitted paid share and the unpaid-debt term $\theta \times \text{debt}(s)$, now inside the log.
- Singles: the 16 MEPS health states. Families: the 100 member-independent spending draws, with family cost sharing on plan members' total spending (deck slide 30).
- Shifters $\delta_n$ are in log points. The calibrators (`R/05_calibrate.R`, `R/09_family_calibrate.R`) and the premium loop work unchanged: calibration only adds shifters to a fixed $V$, and the loop recomputes $V$ at each premium factor.

**Switch and code.**
- `utility_form` in `R/00_params.R`, set by the environment variable `HISIM_UTILITY_FORM` (default `"2019"`). Under `"2021"`, `beta` and `un_debt_theta` take `beta_2021` (27) and `un_debt_theta_2021` (0.10).
- `log_eu()` and `cm_log_utility()` in `R/04_utility.R`; `fm_log_utility()` in `R/08_family_utility.R`. Moments carry per-state (singles) or per-draw (families) costs when the form is 2021: 0.84 GB per process for families.
- Tests: seven hand-computed cases in `tests/test_core.R` (switch, log utility, floor, diminishing marginal utility, singles end to end with $\theta$ debt and CSR silver, family per-draw OOP and family log utility).
- Run: `HISIM_UTILITY_FORM=2021 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_joint.R u2021 [betas] [thetas]`; `validate.R` and `diagnose_esi.R` take the same prefix. Outputs are tagged `u2021`.

**Departures from CBO's 2021 form, flagged:**
- **No wealth on our base file.** The uninsured OOP cap rising with wealth and $\theta(w)$ rising with wealth are left out; $\theta$ is one constant and the cap stays infinite (as in the 2019 runs).
- **Consumption floor.** $\ln()$ needs positive consumption, but 4.8% of people under 65 have disposable HIU income of zero or less in the CPS. Consumption in each state is floored at `log_cons_floor` = $1,000 (ASSUMPTION). 13% of modeled singles and 2% of family HIUs have income at or below it; they are price-insensitive. Raising the floor to $5,000 barely changes results (table below).
- 16 health states, not CBO's 14. Mandate-penalty discount $k^\pi$ is moot (no federal penalty in 2026).

**Profile** (β 25, θ 0.08): singles calibrate in 3.5 s (80 iterations), families in 106 s (245 iterations), one evaluation of both models 3.5 s, premium loop 47 s. One fit point is about 2-3 minutes alone, 5 minutes with 4 processes sharing the machine.

**Refit on v4** (grid run 20261125_221821, 7.8 minutes, 3 workers; point runs separately; enhanced credits with premium feedback, changes in millions):

| β (log scale) | θ | Fewer uninsured | Premiums | Marketplace | R0 |
|---|---|---|---|---|---|
| 22 | 0.08 | 3.11 | -2.6% | +3.90 | 1.003 |
| 22 | 0.16 | 3.12 | -3.9% | +3.88 | 1.052 |
| 22 | 0.30 | 2.98 | -5.6% | +3.70 | 1.113 |
| 25 | 0.08 | 3.42 | -3.0% | +4.26 | 1.007 |
| **27** | **0.10** | **3.62** | **-3.6%** | **+4.48** | **1.024** |
| 30 | 0.08 | 3.87 | -3.6% | +4.79 | 1.013 |
| 30 | 0.16 | 3.90 | -5.2% | +4.76 | 1.066 |
| 30 | 0.30 | 3.69 | -7.2% | +4.50 | 1.132 |
| 33 | 0.10 | 4.13 | -4.3% | +5.07 | 1.030 |
| 40 | 0.08 | 4.57 | -4.5% | +5.62 | 1.019 |
| 40 | 0.16 | 4.64 | -6.3% | +5.61 | 1.076 |
| 40 | 0.30 | 4.36 | -8.7% | +5.24 | 1.146 |

Files: `output/fit_joint_grid_u2021_*.csv`, `output/fit_joint_point_u2021_20261125_222622.csv`, `output/validation_*_u2021_*`.

- **The 2021 fit is β 27, θ 0.10.** It hits CBO 61734's -3.6M uninsured and R0 near insurers' 1.03, the same rule that picked P3 in session 6. β 33 (same θ) instead matches S.3385's +4.0M, the 2021 analogue of P2.
- **β is on a new scale.** 27 per log point is about the 2019 β (6.5e-4 per dollar) times consumption of $40,000, as expected.
- **θ still drives premiums and R0 together.** CBO's -8.2% needs about β 40 and θ 0.30, with R0 1.15 and coverage overshooting by 0.8M. Same trade-off as the 2019 form.

**Floor sensitivity** (β 25, θ 0.08): floor $1,000 vs $5,000 gives uninsured -3.42M vs -3.40M, premiums -3.0% vs -2.5%, employer -0.75M vs -0.73M, R0 1.007 vs 0.996.

**Validation: 2019 vs 2021 on base file v4** (CBO S.3385/H.R.1834 2028 effects; spend_scale 1/1.1253; changes in millions):

| | CBO | 2019 P2 (β 6.5e-4, θ 0.08) | 2019 P3 (β 5e-4, θ 0.08) | **2021 fit (β 27, θ 0.10)** | 2021, β 33, θ 0.10 |
|---|---|---|---|---|---|
| Insured | +4.0 | +4.20 | +3.58 | **+3.62** | +4.13 |
| Marketplace | +6.2 | +5.35 | +4.67 | **+4.48** | +5.07 |
| Medicaid/CHIP | +0.4 | +0.21 | +0.19 | **+0.14** | +0.15 |
| Outside marketplace | -0.5 | -0.08 | -0.18 | **-0.18** | -0.17 |
| Employer | -2.1 | -1.28 | -1.10 | **-0.81** | -0.92 |
| Benchmark premiums | -9.0% | -4.9% | -4.2% | **-3.6%** | -4.3% |
| Base loss ratio R0 (insurers 1.03) | | 1.04 | 1.03 | **1.02** | 1.03 |
| OEP correlation, all 14 bands | | 0.38 | 0.42 | **0.23** | 0.19 |
| OEP correlation, income bands ≥100% FPL | | 0.73 | 0.79 | **0.75** | 0.73 |
| OEP correlation, age bands | | -0.33 | -0.51 | **0.42** | 0.46 |
| Model marketplace change, current law vs enhanced (OEP -4.9%) | | -27% | -25% | **-24%** | -26% |

The like-for-like comparisons are P3 vs the 2021 fit (both at 3.6M) and P2 vs 2021 β 33 (both near 4.2M).

**Where the employer decline comes from** (`diagnose_esi.R`; families' change in people with employer coverage, millions):

| | 2019 P2 | 2021 β 33 (matched to P2's coverage) | 2021 fit β 27 |
|---|---|---|---|
| Employer, all | -1.28 | -0.92 | -0.81 |
| Singles | -0.16 | -0.15 | -0.12 |
| Families | -1.12 | -0.77 | -0.69 |
| Families with no credit-eligible member | -0.25 | -0.12 | -0.10 |
| Families with an affordable family offer | -0.24 | -0.13 | -0.10 |
| Families above 400% FPL | -0.14 | -0.06 | -0.05 |
| Credit-eligible families | -0.87 | -0.65 | -0.59 |
| of which 138-250% FPL, unaffordable family offer | -0.65 | -0.52 | -0.47 |
| Family plan (EF1) leavers | -0.96 | -0.59 | -0.56 |

Logs: `output/diagnose_esi_u2019_P2_v4.log`, `output/diagnose_esi_u2021_b33_t010.log`, `output/diagnose_esi_u2021_b27_t010.log`.

**The key question, answered:**
1. **Does log utility reduce unsubsidized families' employer-to-nongroup switching? Yes, by about half.** At matched coverage, families with no credit-eligible member lose 0.12M employer coverage instead of 0.25M. Families above 400% FPL lose 0.06M instead of 0.14M. The premium loop's 4-5% cut in unsubsidized premiums no longer moves high-income families much. Session 5 diagnosed exactly this channel as wrong.
   - On v4 the channel was already small. Most of the remaining loss is credit-eligible families at 138-250% FPL with unaffordable family offers, the family-glitch population. Log utility trims that too (-0.65M vs -0.87M). A dollar is worth β/Y in log utility; at β 33 that equals the 2019 β of 6.5e-4 at Y of about $51,000, and these families mostly have more income than that, so they respond less than in the linear form.
   - So the total employer decline moves **further** from CBO's -2.1M (-0.92M vs -1.28M). If CBO's S.3385 employer effect is household behavior, log utility makes the miss worse. If, as CBO 60437 says for a permanent extension, it is mostly offer changes, it belongs in the employer model (section 7 step 2), and log utility removes a channel that was standing in for it for the wrong people.
2. **Does it raise the premium response toward CBO's -9%? No.** At matched coverage and R0 it is slightly smaller: -4.3% vs -4.9% (near 4.2M insured), -3.6% vs -4.2% (at 3.6M). Hypothesis, not tested: the same mechanism that stops high-income families from switching also damps the premium loop's feedback through unsubsidized enrollees, who respond less to a premium cut under log utility. A decomposition of the pool change (entrants' claims vs the base pool, subsidized vs not) would settle it.
3. **Other changes.** The OEP income pattern is kept (0.75 at 100%+ FPL). The age pattern turns positive (0.42), though CMS's age changes are small. The all-band correlation falls to 0.23 because the below-100% band barely responds under log utility (-2%), while CMS shows -45%. Neither credit schedule changes much below 100% FPL in the model, so it has no channel for that drop; its cause in the CMS data is not established here. Marketplace gains are smaller at the same coverage (+4.48M vs +4.67M), and Medicaid gains slightly smaller.

**Recommendation.** Keep 2019 as the default for now; the 2021 form is the more defensible structure (CBO's current form, and it fixes the high-income switching channel) but it fits CBO's S.3385 composition no better, and the two misses that remain (premiums, employer) are not utility-form problems. Next: the employer offer model, and a decomposition of the premium response. Owner decision D10 in `PROGRESS_PLAN.md`.

## Why the premium response is half of CBO's (session 8, 2026-11-25)

[analysis/premium_gap.R](analysis/premium_gap.R). Analysis only: no defaults changed, nothing refit. About 2 minutes per configuration.
- Run: `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/premium_gap.R [beta theta [tag]]`, with the prefix `HISIM_UTILITY_FORM=2021` for the log form.
- Outputs: `output/premium_gap_<tag>_20261125_224830_*.csv` (decomposition, pools, rating, reweighting, employer test, silver load, summary) and logs `output/premium_gap_u2019_P2.log`, `_u2019_t0.log`, `_u2019_t014.log`, `_u2021_b33.log`.

**Method.** The loop solves φ = R(φ)/R0. Split each nongroup choice's claims into standard-tier claims and, for CSR silver, the cost-sharing reduction. Because base-year claims equal R0 × base premiums, the solved change is exactly

$$\varphi - 1 = \frac{\sum_i \big[\Delta P_i\,(c^{std}_i - R^s_0 g_i) + (P^1 \text{csr}^1 - P^0 \text{csr}^0 - R^c_0\,\Delta P\, g)_i\big]}{R_0\, G_1},\qquad R_0 = R^s_0 + R^c_0 .$$

- The first term is standard claims against premium, measured against the pool's own standard ratio. Per person it splits into **entry/exit** (the change in the probability of being in the pool, valued at the scenario tier mix) and **tier switching**.
- The second is the **CSR silver-loading channel**, net of the pool-average CSR load.
- Families' HIU dollars go to members by expected spending (claims) and rating weight (premium), so tables can be by person age.
- The pieces add to the loop's result to 1e-12 (checked in the script).

**Decomposition at the default (2019 form, P2: β 6.5e-4, θ 0.08, spend_scale 1/1.1253, base file v4):**

| Piece | Points of premium change |
|---|---|
| Entry: 5.28M net entrants | -3.50 |
| Exit | +0.01 |
| Tier switching by people already in the pool | -0.87 |
| CSR load, net of the pool average | -0.51 |
| **Total (benchmark change)** | **-4.87** |

- Base pool R0 = 1.039: 0.925 standard claims plus 0.114 CSR cost per premium dollar.
- First round, at base premiums: -4.21%. The loop feedback multiplies it by 1.16.
- Almost nobody leaves: enhanced credits only lower net premiums, so the pool change is entry.

**Who enters (P2).** Ratio = entrants' claims (including CSR) per premium dollar, relative to R0.

| Group | Entrants (M) | Ratio vs R0 | Claims per person vs base pool |
|---|---|---|---|
| All | 5.28 | **0.815** | 0.88 |
| Age 0-17 / 18-25 / 26-34 | 0.66 / 0.68 / 0.86 | 0.63 / 0.79 / 0.90 | 0.34 / 0.54 / 0.71 |
| Age 35-44 / 45-54 / 55-64 | 0.90 / 0.94 / 1.23 | 0.88 / 0.78 / 0.82 | 0.79 / 0.98 / 1.49 |
| 100-150% FPL | 0.77 | **1.19** (+0.65 pp in total; CSR +1.04) | 1.30 |
| 150-400% FPL | 3.20 | 0.73-0.83 | 0.69-0.88 |
| Above 400% FPL | 1.22 (23%) | 0.64-0.75 | 0.86-0.98 |
| From uninsured | 4.09 | 0.75 (-3.94 pp) | 0.85 |
| **From employer coverage** | 0.94 | **1.05** (+0.33 pp) | 0.97 |
| From Medicaid | 0.24 | 1.19 (+0.11 pp) | 1.22 |

Risk mix: with own standard silver claims over own age-rated benchmark (relative to the pool), 57% of entrants are below 0.5 (pool: 60%) and 7.8% are at 2 or above (pool: 11.3%).
- Adults under 35 are 33% of adult entrants and 39% of the adult base pool, so entrants are older than the pool.

**Size of the gap in these terms.** Entrants are 24% of scenario premium dollars. At that volume, CBO's -9.0% needs entrants at about 0.62 × R0, against the model's 0.815. Selection would have to be about twice as strong, or the cheap entrants about twice as many.

**All of the selection comes from θ.** At θ = 0 the premium response is **+0.1%**: entrants are 1.02 × R0, sicker per premium dollar than the pool. The unpaid-debt cost is scaled by c(fpl) = fpl/400, so it is weak at low income.
- Base file v4 put 40% of the pool at 100-150% FPL, which is why the CMS calibration cut the response from -6.3% to -4.9%.
- It is also why the non-expansion pool (R0 1.08, heavy at 100-150%) responds -2.6% while the expansion pool (R0 1.00) responds -6.4%.

**Counterfactuals across configurations** (no refit; premium changes in %, contributions in points):

| | **2019 P2 (θ 0.08)** | 2019, θ 0 | 2019, θ 0.14 | 2021, β 33, θ 0.10 |
|---|---|---|---|---|
| R0 (insurers 1.03) | 1.039 | 0.920 | 1.096 | 1.030 |
| Benchmark premium change | **-4.87** | +0.10 | -6.82 | -4.34 |
| Insured (M) | +4.20 | +4.01 | +4.14 | +4.13 |
| Entrants (M); ratio vs R0 | 5.28; 0.815 | 4.74; 1.017 | 5.32; 0.729 | 4.91; 0.828 |
| Employer-to-nongroup entrants: ratio vs R0 | 1.05 | 1.16 | 0.99 | 1.02 |
| Entrants above 400% FPL | 23% | 20% | 24% | 18% |
| (a) 2 pools, expansion group (enrollment-weighted mean) | -4.42 | +0.62 | -6.39 | -3.82 |
| (a) 51 state pools (enrollment-weighted mean) | -3.25 | +2.21 | -5.35 | -3.19 |
| (b1) flat age rating, choices fixed | -3.94 | +1.72 | -6.33 | -4.31 |
| (b1) 5:1 age rating, choices fixed | -5.29 | -0.68 | -7.02 | -4.30 |
| (b2) adult entrants at CMS leavers' age mix, change in points | +0.06 | -0.15 | +0.02 | -0.13 |
| Entrants at CBO 60437's income mix (half above 400%), points | -1.70 | n/a | -1.85 | -0.51 |
| Entrants at CMS 2025→26 leavers' income mix, points | -1.39 | n/a | -1.23 | -0.77 |
| (d) employer enrollees 100-400% FPL, ratio vs pool | 0.78 | 0.88 | 0.74 | 0.78 |
| (d) add 0.8M / 2.2M of them, points | -0.79 / -2.06 | -0.46 / -1.20 | -0.92 / -2.39 | -0.71 / -1.85 |
| (e) silver-only CSR loading, benchmark change | -5.61 | -0.27 | -7.78 | -5.26 |

At θ 0 the income reweighting is undefined, because the model's entrants by band do not all enter with the same sign. The income and age reweightings are first order, with the loop multiplier applied to the income rows.

**What each test shows.**
- **(a) State pools: not the explanation.** Solving the loop by state makes the average smaller (-3.25%), not larger. The state results are noisy: Georgia +7.6% on 206 unweighted pool members, 10th-90th percentile -12.7% to +4.4%. The two-pool split (-4.42%) is the robust read. State pools matter for the distribution across states, not for the national average.
- **(b) Age rating and young entrants: not the explanation.** The model's adult entrant age mix is already close to CMS's 2025→26 leavers: 18-25 15% vs 15%; 26-34 19% vs 27%; 35-44 20% vs 12%; 45-54 21% vs 21%; 55-64 27% vs 25%. Reweighting to CMS's mix moves the premium response by less than 0.2 points. Re-pricing the same choices under 5:1 rating gives -5.3%, under flat rating -3.9%.
- **(c) θ and the 2021 form.** θ is the only selection lever, and it moves R0 with it (θ 0.14: -6.8% but R0 1.10). The 2021 form does not change the entrants' risk mix (0.83 vs 0.815). It lowers the premium response because fewer entrants come from above 400% FPL (18% vs 23%), and those entrants are the cheap ones. This confirms the hypothesis left open in session 7.
- **(d) Employer-offer entrants are cheap.** The household model's employer-to-nongroup switchers are self-selected and slightly *worse* than the pool (1.05 × R0). Non-selected employer enrollees at 100-400% FPL (average age 33) are 0.78 × the pool on the same measure. An offer model moves whole firms' workers. Adding 0.8M of them is worth -0.8 points; 0.8M is the S.3385 employer gap, CBO's -2.1M less the model's -1.28M. Adding 2.2M is worth -2.1 points; 2.2M is roughly CBO 60437's -3.5M employer decline less the household channel.
- **Income mix: the model's entrants are poorer than CBO's.** CBO 60437 says "about half of the increase in enrollment" is below 400% FPL. In the model, 23% of entrants are above 400%, and CMS's 2025→26 leavers were 38% above 400% (counting the 300-400% band, which grew, as zero). Entrants above 400% are cheap (0.64-0.75 × R0). Reweighting to half above 400% is worth -1.7 points. CBO ties the higher-income entrants partly to offer changes, so this overlaps with (d).
- **(e) The benchmark is silver, and silver carries the CSR load.** The model scales every tier by one φ, so CSR cost is spread over all premiums. Loading CSR on silver only (index rate from standard claims, silver × (1 + CSR cost / silver premiums)) gives -5.6% at P2, 0.7 points more. The CSR load per silver dollar falls from 0.322 to 0.312, as more non-CSR enrollees buy silver. Choices are held fixed.

**What CBO publishes for comparison.** CBO does not publish a decomposition of its premium effect by entrants' age, income or risk, in 61734, 60437, S.3385/H.R.1834 or the 2023-2026 baseline reports.
- **What it does say:** the decline is because enrollees "would be healthier" on average (61734, S.3385). The S.3385 path is 0 / -5.7 / -9.0 / -3.3% in 2026-29, with 2026 premiums already set. For 61734: -2.4% in 2026, -7.6% averaged over 2026-35.
- **60437:** about half of the enrollment increase is below 400% FPL, and new enrollees get an average credit of $5,370. About 30% of enrollees would be in fully subsidized plans. The employer decline (-3.5M) is "driven primarily by a reduction in offers", and the added enrollees who would otherwise have employer coverage would have higher income.
- **62539 (July 2026), Figure 18:** the 2026 benchmark rose 25.2% against 7.15% growth in private spending per enrollee. CBO attributes the excess to healthier enrollees leaving, higher recent claims and insurer uncertainty, without splitting the three.

**Outside check.** KFF's reviews of insurer rate filings report that insurers attributed about 4 points of 2026 increases to healthier enrollees leaving when the enhanced credits expired. They expect about 4 more points in 2027.
- That is roughly 8% cumulative, close to CBO's steady state. So the model's -4.9% looks too small, rather than CBO's too large.
- Caveats: these are filings, not outcomes. They cover a two-year transition. The figures were taken from KFF's release text, not the full briefs. Sources: [KFF, 2026 premiums](https://www.kff.org/affordable-care-act/how-much-and-why-aca-marketplace-premiums-are-going-up-in-2026/); [KFF, 2027 preliminary filings](https://www.kff.org/affordable-care-act/in-preliminary-rate-filings-aca-marketplace-insurers-largely-propose-double-digit-premium-increase-for-2027-following-a-steep-climb-this-year/).

**Ranking of missing structure** (P2 gap: 4.1 points to S.3385's -9.0%, 3.3 to 61734's -8.2%):
1. **Employer offer model (section 7 step 2): about 1.5-2.5 points.** It adds non-selected, younger entrants (-0.8 points for S.3385's employer gap, -2.1 for 60437's) and moves the entrant income mix toward CBO's half above 400% (-1.7 points). The two overlap, so they are not additive. It is also the fix for the employer decline (-1.28M vs -2.1M).
2. **Silver-only CSR loading: about 0.7 points.** Tier-specific pricing in the loop; cheap. It changes what "premium" means in the loop, so it needs the owner's sign-off. It belongs with real plan premiums (step 3) but does not depend on them.
3. **Strength of selection in the uninsured cost: unquantified.** θ is the only selection lever, and it cannot raise the response without pushing R0 above insurers' 1.03. CBO's 2021 structure caps payments by income and wealth and raises θ with wealth. That would put more selection where incomes are high, without loading the low-income pool. It needs a wealth imputation.
4. **Not supported:** state pools (smaller average), age band and young entrants (entrant age mix already matches CMS's), the 2021 utility form (smaller response).

Items 1 and 2 together take P2 from -4.9% to roughly -7% to -8%. The rest could be item 3, or timing: CBO's 2028 S.3385 figure exceeds its own steady state.

**Caveats.**
- All counterfactuals hold choices fixed or reweight at first order. None re-solves an equilibrium except (a).
- The (d) measure prices each person on a standalone silver plan at their CSR level; family members' plan out-of-pocket is overstated a little. Candidates are all employer enrollees at 100-400% FPL, not the workers of the firms that would actually drop coverage.
- CMS leaver mixes are first-year plan selections.

## Employer offer response (session 9, 2026-11-26)

[R/11_employer_offers.R](R/11_employer_offers.R) (header has the full method and every departure from CBO), [analysis/fit_offers.R](analysis/fit_offers.R). Opt-in: `validate.R` and `analysis/premium_gap.R` use it with `HISIM_OFFERS=1` (`HISIM_OFFER_KAPPA` overrides κ). Every other script is unchanged. 2019 utility form only.

**Method (CBO's structure, public data).**
- **WTP for an offer:** the household's log-sum (expected maximum utility) with the offer minus without it, divided by β (dollars in the 2019 form), shifters included. This is CBO's definition (spec `hisim2_spec/02_employer_offers.md` s. 3.1). "Without" also removes the affordability firewall, so the household can get credits.
- **Synthetic firms:** coworker cells of firm size (CPS `NOEMP`: under 100, 100-999, 1,000+) × major industry × wage band (<$30k, $30-70k, $70k+) × expansion group. These stand in for CBO's coworker sampling from IRS data. 183 cells; 93% of holders sit in full cells, the rest pool upward.
- **Firm decision:** WTP is averaged over the cell's offer holders with CBO's wage-percentile weight (1/3 + 1/3 × percentile). The offer probability moves from the cell's base offer rate P0 to logistic(logit P0 + κ × ΔWTP). A holder drops the offer with probability 1 − P1/P0. Offer gains are not modeled.
- **Outcomes:** each household mixes its with-offer and without-offer choice probabilities (four states for two-offer families), and the premium loop runs on the mixture. WTP is recomputed once at the solved premium factor (2 passes).
- **Cost:** checked against the existing model with no drops: identical (max difference 0). Setup 1.6 min; one scenario with the loop 25 s. New tests: log-sum functions vs plain logit, and derivatives equal to choice probabilities.

**Calibration.** κ = **1.879e-4** per dollar of annual WTP per worker, fitted to CBO 60437 (permanent enhanced credits): employment-based coverage -3.5M, "driven primarily by a reduction in offers". Run `fit_offers.R fit`, 6 min.

Enhanced credits, base file v4, P2, change in millions (`output/fit_offers_*_20261126_*.csv`):

| κ | Employer | Insured | Marketplace | Medicaid | Outside | Premiums | Offers lost |
|---|---|---|---|---|---|---|---|
| 0 (household only) | -1.28 | +4.20 | +5.35 | +0.21 | -0.08 | -4.87% | 0 |
| 7e-5 ("temporary") | -2.09 | +3.88 | +5.70 | +0.26 | +0.01 | -4.62% | 0.95 |
| 1e-4 | -2.45 | +3.74 | +5.85 | +0.28 | +0.05 | -4.52% | 1.36 |
| **1.879e-4 (fitted)** | **-3.50** | **+3.32** | **+6.30** | **+0.34** | **+0.18** | **-4.21%** | **2.56** |
| 4e-4 | -6.11 | +2.26 | +7.40 | +0.49 | +0.49 | -3.56% | 5.51 |
| CBO 60437 (permanent) | -3.5 | +3.4 | +6.9 | +0.5 | -0.5 | n/a (61734: -7.6%) | |
| CBO S.3385 (to 2028), 2028 | -2.1 | +4.0 | +6.2 | +0.4 | -0.5 | -9.0% | |

**What it shows:**
1. **Held-out fit to 60437 is good.** κ was fitted only to the employer change. Insured lands at +3.32M (CBO +3.4M), marketplace at +6.30M (+6.9M) and Medicaid at +0.34M (+0.5M). Without offers the model was at +4.20M, +5.35M and +0.21M.
   - **The two CBO scores now reconcile.** P2 households plus the permanent offer response reproduce 60437. P2 households plus a smaller offer response (κ 7e-5, which hits S.3385's -2.1M employer change by construction) reproduce S.3385's insured (+3.88M vs +4.0M). That is CBO's own explanation of why a temporary extension moves fewer offers.
2. **Who loses offers.** WTP for employer coverage falls by about $640 per holder on average, and more for workers above $70k ($690-760) than below $30k ($420-470). Enhanced credits remove the 400% cliff, so higher earners gain a marketplace alternative. CBO 60437 says the same: offer losses under a permanent extension fall on people with higher incomes. Drop probabilities are highest at small firms (8.3% vs about 2% at large ones), because their base offer rates are lower.
3. **Offers do not close the premium gap; they widen it slightly** (-4.87% to -4.21%). In the decomposition (`premium_gap.R` with `HISIM_OFFERS=1`, `output/premium_gap_u2019_P2_offers.log`):
   - 2.20M entrants come from employer coverage, at claims per premium dollar 1.05× the base pool. They add +1.15 points to premiums.
   - 4.04M entrants come from uninsurance, at 0.75×, and drive the decline (-3.71 points).
   - Session 8 had assumed offer-driven entrants would be healthier than the pool (about 0.8×). In the model they self-select: among workers who lose an offer, those with higher expected spending buy coverage and the healthier ones go uninsured. Whether real offer-losers select like this is the open empirical question. CBO publishes nothing on it.
4. **Outside-marketplace has the wrong sign again** (+0.18M vs -0.5M): some high-income offer-losers buy unsubsidized plans outside the marketplace.
5. **OEP correlation** across all bands: 0.33 at κ 1.88e-4 and 0.37 at 7e-5, vs 0.38 without offers. The first-year OEP data are not an offer-response test anyway.

**Departures from CBO (flagged):**
- Coworker cells instead of IRS-sampled synthetic firms.
- A logit response instead of deterministic firms with calibrated disturbances.
- One κ for all firm sizes; no switching costs or dynamics (the response is long-run).
- No offer gains.
- Mandate and tax-benefit terms held in the intercept.
- Held-constant workers and dependents (e.g., nondependent children on a parent's plan) keep their coverage.
- No wage pass-through.
- The premium decomposition with offers is approximate: 1.9% residual, from dropped holders' cost-sharing levels.

## Premium gap, continued: selection test and silver-only CSR loading (session 9, 2026-11-26)

**(1) Does the income scaling of the debt cost limit selection? No.** Session 8 found that all of the model's adverse selection comes from θ, the cost per dollar of unpaid medical bills for the uninsured. That cost is scaled by c(fpl) = min(1, fpl/400), so the low-income-heavy v4 pool has little of it. Test: `HISIM_DEBT_FULL_FPL=100` or `1` (flat) with `fit_joint.R pairs`, P2's β, θ varied. Outputs: `output/fit_joint_grid_20261126_020701_debtfull*.csv`.

| c(fpl) reaches 1 at | θ | R0 | Premiums | Fewer uninsured | Marketplace |
|---|---|---|---|---|---|
| 400% FPL (default) | 0.08 | 1.039 | -4.87% | 4.20 | +5.35 |
| 100% FPL | 0.04 | 1.008 | -3.59% | 4.18 | +5.34 |
| 100% FPL | 0.06 | 1.043 | -4.93% | 4.20 | +5.33 |
| 100% FPL | 0.08 | 1.072 | -5.88% | 4.19 | +5.29 |
| flat (1% FPL) | 0.02 | 0.968 | -2.02% | 4.11 | +5.33 |
| flat | 0.04 | 1.009 | -3.64% | 4.18 | +5.34 |
| flat | 0.06 | 1.044 | -5.00% | 4.21 | +5.33 |

- **The premium response is pinned by the base loss ratio, whatever the income shape:** about -0.3 points per 0.01 of R0. At insurers' R0 of about 1.03-1.04 it is -4.9% to -5.0%. Coverage barely moves.
- **Implication:** within this uninsured-cost structure, CBO's -8% needs R0 near 1.15. The constraint is the level check, R0 against insurers' 1.03, which depends on `spend_scale` (owner decision D1: keep). Either CBO's base pool is not anchored the way ours is, or the selection comes from structure we lack: a wealth-based payment cap and θ(w), or a different health-risk distribution among the uninsured.
- `un_debt_full_fpl` stays 400.

**(2) Silver-only CSR loading (D11), built as a switch.** `HISIM_SILVER_LOAD=1` (`prm$silver_load`, default off).
- **Mechanics:** the premium functions take tier factors c(B, S, G) (a single number behaves exactly as before, verified identical to the committed code at factors 1 and 0.95). `solve_premiums_silver()` (`R/10_premium_loop.R`) sets the index rate from standard claims and puts the CSR cost on silver premiums only, solving the silver load inside the loop.
- **Bug avoided:** the first version changed the floating-point order. For zero-contribution households the net premium became 1e-12 instead of 0, which flipped the budget-availability test. `tier_gross()` keeps the old order; the identity check caught it.

| Enhanced credits, P2 | Benchmark | Index rate | CSR load on silver (base 0.322) | Insured | Marketplace | Employer | OEP corr. |
|---|---|---|---|---|---|---|---|
| One factor (default) | -4.87% | | | +4.20 | +5.35 | -1.28 | 0.38 |
| Silver-only loading | **-5.57%** | -4.76% | 0.311 | +4.07 | +5.19 | -1.25 | 0.41 |
| Offers on, one factor | -4.21% | | | +3.32 | +6.30 | -3.50 | 0.33 |
| Offers on, silver-only | -4.35% | -3.49% | 0.310 | +3.11 | +6.09 | -3.43 | 0.30 |

- Silver loading adds 0.7 points to the benchmark response, as session 8 estimated with choices held fixed. Entrants bring less CSR cost per silver dollar, so the load falls from 0.322 to 0.311. With offers the gain is smaller (0.14 points).
- Insured falls slightly: a larger silver (benchmark) cut lowers credits, which raises net bronze and gold premiums.
- **Default stays off** (AI decision, delegated): the tier ratios are still representative (B 0.80, S 1.00, G 1.05), so tier-specific pricing should become the default together with real tier premiums (step 3).

**Where the premium gap stands.** Best structural configuration: offers on (60437's composition) plus silver loading gives -4.35%, against CBO's -7.6% (61734, 10-year average) and -9.0% (S.3385, 2028 peak). Remaining candidates:
- wealth-based selection (CBO 2021 θ(w) and the payment cap);
- the uninsured's health-risk distribution;
- CBO's timing (2028 is a peak year).

## Real plan prices and designs (session 10, 2026-11-26)

Step 3 of `PROGRESS_PLAN.md` section 7. Build script [data_build/exchange_puf_2026.R](data_build/exchange_puf_2026.R) (2 s); outputs in `choice_model/data/` (committed). Switch `HISIM_REAL_PLANS=1` (`prm$real_plans`, default off); `=prices` or `=designs` applies one part. All runs at P2's β (6.5e-4), `spend_scale` 1/1.1253, base file v4; logs in `output/logs/s10_*.log`.

**Data and choices.**
- **Sources.** CMS PY2026 Exchange PUFs (plan attributes, rates; HealthCare.gov's 30 states, 349 rating areas, 3,925 medical plans) and the 2026 OEP plan design PUF (enrollment-weighted deductibles).
- **Plans.** Individual market, medical, not child-only, offered on the exchange. Expanded bronze counts as bronze. Catastrophic and platinum dropped.
- **Prices.** Age-21 non-tobacco monthly rates. Per rating area: lowest bronze, second-lowest silver (the benchmark), lowest gold. State ratio = unweighted mean over rating areas (no county crosswalk in the downloaded files, so no enrollment weights). The 21 state-based-exchange states get the HealthCare.gov average, weighted by 2026 plan selections.
- **Limitation.** The rate PUF has no county detail, so every plan counts as available in its whole rating area. Rating-area minimums are therefore at or below what any one county sees; levels are biased down more than ratios.
- **Benchmark level unchanged.** The model keeps PolicyEngine's benchmark (state, or rating area for one-person units). PolicyEngine is 2.2% above the PUF's state means, weighted by plan selections (2.5% weighted by v4 enrollees), within the rating-area bias above. State gaps are large: Utah 1.60, Arizona 1.38, Oklahoma 1.27, South Carolina 0.82. Worth a check against KFF's state benchmark series (not downloaded).
- **Designs.** Deductible = CMS's enrollment-weighted 2026 average (medical + drug). Coinsurance and MOOP = plan-count medians from the plan set whose mean deductible is closest to CMS's average (all on-exchange plans; the 3 cheapest per rating area have higher deductibles than what people buy). Copays are not representable in the model's out-of-pocket function and are ignored, as before.

**Tier price ratios** (lowest plan / benchmark, HealthCare.gov average weighted by plan selections):

| | Bronze | Silver | Gold |
|---|---|---|---|
| Representative (default) | 0.80 | 1.00 | 1.05 |
| Real, lowest plan | **0.719** | 1.00 (lowest silver 0.976) | **0.980** |
| Real, median plan | 0.864 | | 1.192 |
| Range across 30 states | 0.58 (AR) to 0.91 (MS) | | 0.84 (AR) to 1.37 (IN) |

Gold is below the benchmark in 11 of 30 states: silver loading puts CSR costs on silver premiums.

**Plan designs** (deductible / coinsurance / MOOP; AV on our privately insured population at `spend_scale` 1/1.1253):

| | Representative (default) | Real 2026 | Issuer AV (PUF) |
|---|---|---|---|
| Bronze | 7,500 / 40% / 10,600 (0.625) | 6,500 / 50% / 10,000 (0.636) | 0.637 |
| Silver | 5,300 / 30% / 10,600 (0.656) | 5,500 / 40% / 8,900 (0.665) | 0.707 |
| Gold | 1,600 / 20% / 8,000 (0.790) | 1,600 / 25% / 8,200 (0.774) | 0.797 |
| Silver 73% | 4,500 / 25% / 8,450 (0.697) | 3,650 / 40% / 7,500 (0.707) | 0.735 |
| Silver 87% | 800 / 15% / 3,500 (0.875) | 600 / 30% / 3,300 (0.859) | 0.874 |
| Silver 94% | 100 / 10% / 3,500 (0.930) | 0 / 25% / 1,750 (0.924) | 0.943 |

The old designs were close on deductibles. The real ones have higher coinsurance and much lower CSR maximums (94%: $1,750, not the legal $3,500). AVs on our population move by at most 0.016.

**Credit check** (`validation/credit_check.R`, 12 s, `output/credit_check_20261126_095434.csv`; per enrollee per month, observed 2026 enrollees, current law):

| | CMS 2026 OEP | Representative ratios | Real ratios |
|---|---|---|---|
| Gross premium | $741 | $774 (+4.5%) | **$737 (-0.5%)** |
| Credit among recipients | $650 | $672 | **$648** |
| Net premium | $178 | $184 | $168 |
| Share with a credit | 86.6% | 87.8% | 87.8% |

Real tier prices close the 4% gross-premium gap the session 6 check found. The credit falls because it is capped at the cheaper bronze premium.

**Enhanced credits, held-out S.3385 composition** (`validation/validate.R`; changes in millions; R0 = base pool claims per premium dollar, insurers' 2024 experience 1.03):

| Configuration | θ | R0 | Benchmark | Insured | Marketplace | Employer | Outside | OEP corr. |
|---|---|---|---|---|---|---|---|---|
| Representative, one factor (default) | 0.08 | 1.039 | -4.87% | +4.20 | +5.35 | -1.28 | -0.08 | 0.38 |
| Representative, silver loading | 0.08 | 1.039 | -5.57% | +4.07 | +5.19 | -1.25 | | 0.41 |
| Real prices only | 0.08 | 1.096 | -4.32% | +3.74 | +4.80 | -1.01 | -0.19 | 0.44 |
| Real designs only | 0.08 | 1.052 | -6.13% | +4.31 | +5.45 | -1.42 | +0.05 | 0.46 |
| Real plans, one factor | 0.08 | 1.114 | -5.39% | +3.82 | +4.89 | -1.10 | -0.12 | 0.48 |
| Real plans, silver loading | 0.08 | 1.114 | -7.09% | +3.70 | +4.71 | -1.12 | -0.04 | 0.55 |
| Real plans, one factor | 0 | 0.990 | -1.02% | +3.68 | +4.89 | -0.83 | -0.51 | 0.24 |
| **Real plans, one factor** | **0.03** | **1.043** | **-3.01%** | +3.77 | +4.92 | -0.95 | -0.33 | 0.35 |
| **Real plans, silver loading** | **0.03** | **1.043** | **-4.62%** | +3.67 | +4.75 | -0.97 | -0.26 | 0.44 |
| Real plans, one factor | 0.05 | 1.074 | -4.08% | +3.82 | +4.91 | -1.02 | -0.22 | 0.43 |
| CBO S.3385 (2028) | | | -9.0% | +4.0 | +6.2 | -2.1 | -0.5 | |

With the employer offer response (`HISIM_OFFERS=1`, κ 1.879e-4 as fitted on representative plans):

| Configuration | θ | R0 | Benchmark | Insured | Marketplace | Medicaid | Employer | Outside |
|---|---|---|---|---|---|---|---|---|
| Representative, one factor | 0.08 | 1.039 | -4.21% | +3.32 | +6.30 | +0.34 | -3.50 | +0.18 |
| Representative, silver loading | 0.08 | 1.039 | -4.35% | +3.11 | +6.09 | | -3.43 | |
| Real plans, one factor | 0.08 | 1.114 | -4.66% | +2.93 | +5.91 | +0.28 | -3.41 | +0.15 |
| Real plans, silver loading | 0.08 | 1.114 | -5.75% | +2.75 | +5.70 | +0.28 | -3.41 | +0.18 |
| Real plans, one factor | 0.03 | 1.043 | -2.60% | +2.94 | +5.86 | +0.26 | -3.11 | -0.08 |
| Real plans, silver loading | 0.03 | 1.043 | -3.65% | +2.77 | +5.66 | +0.26 | -3.10 | -0.06 |
| CBO 60437 (permanent) | | | (61734: -7.6%) | +3.4 | +6.9 | +0.5 | -3.5 | -0.5 |

**Premium decomposition at θ 0.08** (`analysis/premium_gap.R`, outputs `premium_gap_u2019_P2_real*_20261126_101233_*`; percentage points of the benchmark change):

| | Representative | Real plans | Real plans, offers |
|---|---|---|---|
| R0 = standard claims + CSR cost | 0.925 + 0.114 | 0.997 + 0.118 | 0.997 + 0.118 |
| Entry | -3.50 (5.28M, 0.81 × R0) | -3.67 (4.77M, 0.80 × R0) | -2.54 (6.06M, 0.86 × R0) |
| Tier switching | -0.87 | -1.72 | -1.68 |
| CSR load net of pool average | -0.51 | 0.00 | -0.52 |
| Silver-loaded, choices fixed | -5.61% | -7.08% | -6.01% |
| 51 state pools (enrollment-weighted) | -3.25% | -3.84% | |

**What it shows.**
1. **Real prices are right; they break the R0 anchor that set θ.** Prices now match CMS (gross $737 vs $741). With representative ratios premiums were 4.5% too high, and θ 0.08 was chosen to put R0 at insurers' 1.03 on those inflated premiums. On real prices, θ 0.08 gives R0 1.11: base-pool claims are 8% above what insurers' loss ratio implies. Cheaper bronze and gold account for most of it (prices only: R0 1.096).
2. **At matched R0, real plans lower the premium response.** θ 0.03 restores R0 1.043, and the benchmark falls 3.0% instead of 4.9%. The rule from session 9 holds: about -0.3 points per 0.01 of R0 (θ 0, 0.03, 0.05, 0.08 give R0 0.99, 1.04, 1.07, 1.11 and -1.0%, -3.0%, -4.1%, -5.4%). The apparent gain at θ 0.08 (-5.4%) is the R0 drift, not structure.
3. **Silver-only loading matters more with real plans:** +1.6 points at θ 0.03 and +1.7 at θ 0.08, against +0.7 on representative plans. Real CSR designs are richer (94% MOOP $1,750) and real prices put the silver load into the base-year benchmark, so the loop's one-factor scaling spreads a large silver-specific cost over bronze and gold.
4. **Like-for-like (R0 about 1.04), real plans plus silver loading give -4.6%** household-only, about the same as the current default (-4.9%), and -3.6% with offers (default with offers -4.2%). The premium gap to CBO (-7.6% to -9.0%) does not close; it is 3-5 points.
5. **Coverage falls.** Insured +3.7M to +3.8M instead of +4.2M; marketplace +4.8M to +4.9M; employer -1.0M instead of -1.3M. With offers, insured +2.8M to +2.9M (CBO 60437 +3.4M) and employer -3.1M at θ 0.03 (κ was fitted to -3.5M on representative plans). Both β and κ would need refitting with real plans.
6. **OEP correlation** across all bands: 0.35 (one factor) and 0.44 (silver loading) at θ 0.03, against 0.38 now.

**Flagged changes in empirical meaning (if made the default):** tier prices are lowest-cost plans by state (cheaper bronze and gold, gold below silver in 11 states); designs are CMS-measured; θ would fall from 0.08 to about 0.03 to keep R0 at insurers' level; and the loop would price tiers separately.

**Recommendation (D13): adopt real plans and silver-only loading as the default together, but only inside the step-4 refit, not now.** The two belong together: real base-year prices already embed silver loading, so scaling every tier by one factor is inconsistent with them. They should not be switched on alone at P2, because θ 0.08 then gives R0 1.11 and a premium response that looks better only because of the R0 drift. The refit should fit β, θ and κ jointly on real plans with silver loading, with R0 at 1.03-1.04 as a constraint. Starting point: θ about 0.03; β somewhat above 6.5e-4, to restore S.3385's +4.0M insured.

## Wealth-based uninsured cost: CBO's 2021 payment cap and θ(w) (session 10, 2026-11-26)

**Question.** Sessions 8-9 found the benchmark premium response to enhanced credits pinned by the base pool's loss ratio R0, about -0.3 to -0.4 points per 0.01 of R0, whatever the income shape of the debt cost. At insurers' R0 of about 1.03 that is -4.8% to -4.9% (household-only), against CBO's -7.6% (61734) to -9.0% (S.3385, 2028). CBO's 2021 uninsured structure caps out-of-pocket payments "at a dollar value that increases with income and wealth" and costs unpaid medical debt at θ(w), which "increases discretely" with wealth (2021 deck, slides 23, 25-26). Could wealth-based selection raise the response without raising R0?

**Answer: a little, not enough.** At matched coverage (+4.2M insured) and R0 near insurers' level, the best θ(w) profiles give -5.3% to -5.6%, against -4.8% with a flat θ. The gain is 0.5-0.8 points, and it has a cost: the model then needs a higher β. The payment cap does nothing. CBO's -7.6% to -9.0% stays out of reach.

### 1. Wealth imputation (SCF 2022 onto base file v4)

[base_file/R/12_wealth.R](../base_file/R/12_wealth.R) (method in the header), [base_file/run_wealth_impute.R](../base_file/run_wealth_impute.R), 43 s. Output `data/processed/base_file/asec2026_hiu_wealth_v4.rds`: one row per HIU with net worth, liquid assets (transaction accounts), non-retirement financial assets and home equity, in 2025 dollars. Validation tables are in `base_file/output/wealth_*.csv` and the log in `wealth_impute.log`.

- **Source:** the SCF 2022 summary extract (Federal Reserve, public; `data/raw/scf_2022_2026-11-26/`, provenance in `download_info.txt`): 4,595 households × 5 implicates. Dollars go from 2022 to 2025 by CPI-U annual averages (×1.1001; `data/raw/bls_cpiu_2026-11-26/`). Real wealth is held at its 2022 level, which understates the upper tail a little (equities rose); flagged.
- **Method:** predictive-mean-matching hot deck. Weighted OLS on the SCF of asinh(net worth) and asinh(liquid assets) on the head's age (spline × couple), couple, children, education, race and Hispanic origin, homeownership, income, and interest-plus-dividend income (R² 0.55 and 0.51). For each CPS HIU, one of the 20 SCF records nearest in the plane of the two predictions (same homeownership) is drawn with probability proportional to weight. The HIU takes the donor's whole wealth vector, so the SCF's joint distribution is kept. Seeded and deterministic.
- **Measurement alignment (the one non-standard step).** A first pass with dollar predictors made CPS households far too rich: median net worth $378k vs the SCF's $232k. The CPS reports interest or dividends for 69% of households and the SCF for 23%, and CPS income runs lower. CPS income and interest-plus-dividends are therefore rank-aligned to the SCF: each value is replaced by the SCF quantile at its weighted percentile among CPS HIUs containing the household reference person, so zeros stay zero. Business and retirement income are dropped as predictors, because their reporting differs too much to align (any business income: CPS 8%, SCF 23%).
- **Unit:** the SCF's primary economic unit matches the HIU of the household reference person. The other HIUs (adult children at home, other relatives: 55M of 202M) have no SCF counterpart. They are imputed as non-owners from PEUs with their characteristics; flagged as an extrapolation.

| Net worth, 2025 $ | p25 | Median | p75 | ≤ 0 | < $10k | Liquid median |
|---|---|---|---|---|---|---|
| SCF 2022 households (actual) | 32.5k | 232k | 793k | 7.9% | 16.3% | 9.5k |
| CPS HIUs with the reference person (imputed) | 34.1k | 233k | 812k | 7.4% | 15.9% | 8.5k |
| SCF cross-validation: odd households imputed from even ones | 37.8k | 243k | 908k | 7.1% | 14.5% | 8.4k |
| All CPS HIUs (imputed) | 8.0k | 95k | 505k | 13.2% | 26.8% | 5.0k |

- By age, income quintile and homeownership, the imputed medians track the SCF's. For example, income quintile 3: $192k vs $206k; under 35: $47k vs $47k; renters: $14k vs $13k. The 55-74 groups are 10-20% low. Cross-validation rank correlation with actual wealth is 0.84 for net worth and 0.68 for liquid assets.
- **Who the uninsured cost applies to** (HIUs with head under 65): with the head uninsured, median net worth is $13.5k, 45% below $10k, median liquid assets $1.2k. Marketplace heads: $45k. Other coverage: $70k. Uninsured at 400%+ FPL: $113k.
- No external check of wealth by insurance status was run (the SCF summary extract has no coverage variable).

### 2. The payment cap: MEPS does not identify one

[analysis/fit_uninsured_wealth.R](analysis/fit_uninsured_wealth.R) (34 s) refits what the uninsured pay to MEPS-HC 2023-24 (mean and SD by income band, full-year uninsured adults 19-64) on v4. The rule is paid = min(κ(fpl)·s, cap), with cap = c0 + c1·income + c2·liquid assets. Outputs: `output/uninsured_wealth_fit*.csv`, `.log`.

| Spec | Cap | Loss | κ (k0, k1) | Share of person-states where the cap binds |
|---|---|---|---|---|
| A | none (default structure, refit on v4) | 0.0700 | 0.042, 0.0047 | 0 |
| B | c0 + c1·y | 0.0700 | same | 0 (cap → $185k) |
| C | c0 + c1·y + c2·liq, all free | 0.0694 | 0.045, 0.0043 | 0.1% |
| D | c0 + c1·y + liq | 0.0619 | 0.048, 0.0040 | 3.6% (only zero-income units; c1 runs off to infinity) |
| **E** | **liq + 1.04·y** | **0.0723** | **0.054, 0.0031** | **4.4%** |
| F | CBO literal: bills scaled only for charity (κ = min(1, fpl/400)), then capped | 0.538 | fixed | 44% |

- The uninsured pay about 5-6% of typical-plan spending (MEPS), so payments almost never reach a plausible cap. Any cap from "liquid assets plus about a year of income" upward fits as well as no cap.
- **F, the literal reading** (spending scaled down only for charity, then a cap), is rejected. To bring payments down to MEPS's level, the cap must fall to about $600, and then the SD of payments is 2-5 times too small at low incomes. CBO's structure fits MEPS only if spending is also scaled down for utilization, which is what κ does.
- **Built: spec E** (DECIDED, AI, delegated; D15): it is interpretable, wealth-based, and within noise of the best fit.

### 3. θ(w): the switch and the test

**Switch** `HISIM_UN_WEALTH=1` (`prm$un_wealth`, default **off**; [R/12_uninsured_wealth.R](R/12_uninsured_wealth.R) attaches wealth; `uninsured_cost()` in [R/04_utility.R](R/04_utility.R)):

$$\text{cost}(s) = \text{paid}(s) + \theta(w)\,c(\text{fpl})\,\big(s - \text{paid}(s)\big),\qquad \text{paid} = \min\big(\kappa_w(\text{fpl})\,s,\ \text{liq} + 1.04\,y\big),$$
$$\theta(w) = \theta\cdot\ell \text{ if net worth} < W,\quad \theta \text{ otherwise}.$$

- `HISIM_THETA_W_CUT` sets W, `HISIM_THETA_W_LOW` sets ℓ, and `un_debt_theta` (the fit scripts' θ) is the high-wealth θ.
- ℓ = 1 is a flat θ.
- Each uninsured family member gets the HIU's wealth and their own cap, as with the income cap before (flagged).
- **Checks:**
  - with ℓ = 1, no cap and the old κ, the cost equals the default exactly (max difference 0);
  - the defaults reproduce P2 (R0 1.039, -4.87%, +4.20M);
  - `tests/test_core.R` passes.

**Runs:** `fit_joint.R pairs` with the switch on, summarized by [analysis/wealth_theta_summary.R](analysis/wealth_theta_summary.R) (`output/wealth_theta_summary*.csv`; raw `output/fit_joint_*_s10w_<tag>.csv`). Enhanced credits with the premium loop, household-only, base file v4, spend_scale 1/1.1253. "Flat line" = flat θ with the cap on, at P2's β: premiums = 34.2 - 37.7 × R0 (%), i.e. -0.38 points per 0.01 of R0. At R0 1.035 it gives -4.83%, against about -4.7% for the default structure at that R0 (session 6 grid): **the cap and the κ refit change nothing**.

| θ(w) profile | β | θ (high wealth) | R0 | Premiums | Flat line at that R0 | Gain (pp) | Insured (M) |
|---|---|---|---|---|---|---|---|
| Default (switch off), P2 | 6.5e-4 | 0.08 | 1.039 | -4.87% | -4.97% | +0.10 | 4.20 |
| Flat θ, cap on | 6.5e-4 | 0.076 | 1.035 | -4.83% | -4.83% | 0 | 4.17 |
| Step at $10k, ℓ 0.25 | 6.5e-4 | 0.097 | 1.035 | -5.03% | -4.83% | -0.20 | 4.12 |
| Step at $10k, ℓ 0 | 6.5e-4 | 0.106 | 1.035 | -5.15% | -4.83% | -0.32 | 4.09 |
| Step at $100k, ℓ 0.25 | 6.5e-4 | 0.137 | 1.035 | -5.09% | -4.83% | -0.26 | 4.01 |
| Step at $100k, ℓ 0 | 6.5e-4 | 0.26 | 1.026 (max) | -5.00% | -4.51% | -0.50 | 3.57 |
| **Step at $10k, ℓ 0, coverage matched** | **7e-4** | **0.104** | **1.035** | **-5.33%** | -4.83% | **-0.50** | **4.26** |
| **Step at $100k, ℓ 0, coverage matched** | **9e-4** | **0.26** | **1.026 (max)** | **-5.63%** | -4.50% | **-1.13** | **4.18** |

Rows at P2's β and the coverage-matched $10k row are interpolated to R0 = 1.035 between two θ points. The "(max)" rows are the highest R0 that profile reaches.

**What it shows.**
1. **At P2's β, θ(w) adds 0.2-0.3 points at insurers' R0.** Concentrating the debt cost on people with assets selects a little harder at the margin than a flat θ at the same base loss ratio.
2. **It also flattens the coverage response,** by 0.1-0.6M insured. θ·s adds dispersion to the value of coverage within each shifter cell, which lowers the logit's price response. Restoring +4.2M insured needs a higher β (7e-4 for the $10k step, 9e-4 for the $100k step), and a higher β raises the premium response at a given R0 by itself. Session 6's grid with flat θ shows the size: at R0 1.045, β 6.5e-4 gives -5.1% and β 9e-4 gives -5.8%. That is why the coverage-matched rows gain more.
3. **The zero-θ-below-$100k profile saturates.** R0 never passes 1.026. Raising θ_high beyond about 0.21-0.26 lowers both R0 and the premium response, as coverage collapses (θ 0.40: R0 1.022-1.023, +3.25-3.52M insured). Its best point, -5.6% to -5.7% at R0 1.025-1.026, is below insurers' 1.03 and needs β 9e-4, 40% above P2. The offer response's κ was fitted at P2's β and would need refitting.
4. **Decomposition at the $10k, ℓ 0, coverage-matched point** (`premium_gap.R 7e-4 0.104` with the switch on; `output/premium_gap_u2019_s10w_m10k_l0.log`):
   - -5.34%: entry -3.89, tier switching -0.84, CSR -0.62;
   - entrants 5.40M (P2: 5.28M) at 0.799 × R0 (P2: 0.815);
   - by net worth: entrants with negative net worth get worse (0.98 vs 0.90 × R0), those above $100k get better (0.75-0.77 vs 0.78-0.80); over half of entrants have net worth above $100k in both runs;
   - silver-only CSR loading, choices held fixed: -6.13% (P2: -5.61%);
   - the state-pool counterfactual now runs again; it had been broken since commit b8dbe81 and was fixed in `tier_factor()` (35403a5).
5. **The R0 pin loosens, but only slightly.** In the best case CBO's -8% would still need entrants at about 0.62-0.63 × R0 at this volume, against 0.80.

**Trade-off.** At insurers' R0 (1.03-1.04) and CBO's coverage (+4.2M insured):

| Configuration | Benchmark change |
|---|---|
| Flat θ | -4.8% |
| θ(w), step at $10k (β 7e-4) | -5.3% |
| θ(w), step at $100k (β 9e-4, R0 only 1.026) | -5.6% |
| Add silver-only CSR loading (choices fixed) | about 0.7-0.8 points more (P2 -5.61%; $10k step -6.13%) |
| CBO | -7.6% to -9.0% |

Offers were not rerun with θ(w); in session 9 they lowered the response by about 0.7 points.

**Recommendation (D16, AI, delegated): keep the switch off by default; keep the $10k step with ℓ = 0 as the documented CBO-2021 variant.**
- The economics of a step near zero wealth are defensible: households with no assets are close to judgment-proof (Mahoney 2015, "Bankruptcy as Implicit Health Insurance", AER). Both Mahoney and Dobkin et al. (2018) are among the deck's slide-25 sources. That makes the profile CBO's θ(w) with the step where the deck's bankruptcy argument puts it.
- But θ(w)'s shape is identified only by the premium response it is meant to explain (MEPS sees payments, not debt), and it buys at most 0.5-0.8 points while forcing β up.
- **The remaining 2.5-3.5 points are not in the uninsured cost structure.** With pools, age rating, the 2021 form, offers, the income shape of the debt cost and now wealth all tested, the evidence points to the level anchor: R0 against insurers' 1.03 under `spend_scale` 1/1.1253 (D1), and how CBO anchors its base pool. Or to timing: CBO's 2028 S.3385 figure exceeds its own steady state. The plan-generosity spending adjustment (section 7, step 6) is the structural item that would move that anchor.

**Departures and flags.**
- Wealth is imputed from the SCF, not CBO's (unpublished) source. Values are in 2025 dollars, used against 2026 incomes.
- The cap is per uninsured member, not per family.
- Non-reference HIUs' wealth is extrapolated.
- c(fpl) (the charity share of unpaid bills) is kept; CBO's charity scaling is folded into κ and c.
- θ(w) is a single step; CBO says "discretely", with no levels published.
- No refit to CBO's composition (employer, marketplace) and no held-out validation with the switch on.

## Does the premium gap matter for coverage? (session 9, 2026-11-26)

[analysis/premium_coverage_check.R](analysis/premium_coverage_check.R), run on committed code 1c6c78a (defaults: 2019 form, P2, representative plans, one premium factor), 11 min. Outputs: `output/premium_coverage_check_20261126_105320.csv` and `.log`.
- **Method:** forces the nongroup premium factor to CBO's values, holding the model's behavior fixed, and reports coverage and premium-tax-credit outlays. Outlays are min(credit, plan premium) over marketplace choices. The worker-ESI-plus-family-marketplace alternatives are left out, so outlays are slightly understated. With offers on, offer drops are recomputed at each factor.
- **Base:** credit outlays for the modeled pool are $89.4B under current law.

Enhanced credits, change vs current law (millions; outlays in billions a year):

| Offers | Premiums | Insured | Marketplace | Employer | Medicaid | Outside | Credit outlays |
|---|---|---|---|---|---|---|---|
| off | 0% (static) | +3.94 | +5.23 | -0.93 | +0.23 | -0.59 | +$43.7B |
| off | **-4.87% (model)** | **+4.20** | +5.35 | -1.28 | +0.21 | -0.08 | **+$35.8B** |
| off | -7.6% (CBO 61734) | +4.39 | +5.43 | -1.51 | +0.20 | +0.26 | +$31.4B |
| off | -9.0% (CBO S.3385, 2028) | +4.48 | +5.48 | -1.64 | +0.20 | +0.44 | +$29.1B |
| on | -4.21% (model) | +3.32 | +6.30 | -3.49 | +0.34 | +0.18 | +$37.8B |
| on | -7.6% | +3.52 | +6.41 | -3.88 | +0.34 | +0.66 | +$32.3B |
| on | -9.0% | +3.61 | +6.47 | -4.06 | +0.33 | +0.87 | +$30.0B |

**What it shows:**
1. **For coverage, the premium gap is second-order.** Each extra point of premium decline adds about 0.06M insured. Closing the full gap to CBO's -7.6% to -9.0% adds 0.2-0.3M insured, 5-8% of the effect. Employer losses grow by 0.2-0.6M as cheaper unsubsidized premiums pull people out of employer plans.
2. **For cost, it matters.** Lower premiums mean smaller credits, so the model's own response overstates the increase in credit outlays by $4.5-6.7B a year (12-19%) without offers, and $5.5-7.8B (15-21%) with offers.
3. **Larger premium cuts move outside-marketplace coverage the wrong way** (up, not CBO's -0.5M). The wrong sign there is not caused by the premium gap.

**Recommendation (AI, delegated):** treat the premium response as a documented limitation for coverage estimates. For cost estimates, report credit outlays at both the model's premium path and CBO's (forced factor) until the gap is understood. Stop structural searches for it in the household and uninsured modules. The remaining candidates are the R0 anchor (`spend_scale`, owner decision D1; plan-generosity spending, step 6) and CBO's timing.

## Joint refit and new defaults (session 11, 2026-11-26)

Step 4 of `PROGRESS_PLAN.md` section 7. The session 9-10 opt-ins become one default: **real 2026 plan prices and designs plus silver-only CSR loading, with β, θ and κ refit jointly** (D13, D17). Base file v4, 2019 form, `spend_scale` 1/1.1253 (unchanged, owner decision). Logs: `output/logs/s11_*.log`; fit outputs `output/fit_joint_*_s11_*.csv`, `output/fit_offers_*_s11_*.csv`; validations `output/validation_*_20261126_114*`; decompositions `output/premium_gap_s11_default*`.

**New defaults (no environment switches):** β **1.05e-3**, θ **0.027**, offer κ **2.36e-4** (permanent policy) and **1.0e-4** (temporary policy, `HISIM_OFFERS=temp`), real plans and silver-only loading on. The offer response itself stays opt-in (`HISIM_OFFERS=1`, D12). **Old configurations:** `HISIM_DEFAULTS=p2` restores the session 6-10 default exactly (P2, representative plans, one premium factor); `HISIM_REAL_PLANS=0|prices|designs` and `HISIM_SILVER_LOAD=0` switch single parts off. Both directions are verified bit-identical (`tests/check_defaults_identity.R`: `eval_both` choice probabilities and pool ratio at current law and enhanced credits, factors 1 and 0.95): the new code with no switches equals commit 1c6c78a with `HISIM_REAL_PLANS=1 HISIM_SILVER_LOAD=1` at β 1.05e-3, θ 0.027; the new code with `HISIM_DEFAULTS=p2` equals 1c6c78a with no switches.

**Fitting rule (DECIDED, AI, delegated; D17).**
- θ to R0 = 1.035 (insurers' 2024 loss ratio 1.03; the band 1.03-1.04). R0 hardly depends on β here: θ 0.026 gives 1.035 at β 8e-4, θ 0.027 gives 1.035 at β 1.05e-3.
- β and the permanent κ to CBO 60437 (permanent extension): insured **+3.4M** with employer **-3.5M**. 60437 is the one CBO score that publishes the full composition of a permanent policy, which is what a static steady-state model represents.
- The temporary κ to S.3385's employer change (-2.1M). S.3385's insured (+4.0M) is then a held-out check, and it is hit (+4.03M). So one β reconciles both CBO scores again, as P2 did on representative plans (D8, D12).
- CBO 61734's steady-state coverage (3.5-3.7M more insured, 2027-2033) is 0.1-0.3M above the permanent-κ result (+3.40M) and was not targeted separately.

**Search** (`fit_joint.R pairs`, household only; `fit_offers.R points`/`fit`, with offers; real plans and silver loading):

| β | θ | R0 | Household-only insured | κ | Employer | Insured with offers | Benchmark with offers |
|---|---|---|---|---|---|---|---|
| 8e-4 | 0.020 / 0.035 | 1.024 / 1.051 | +3.99 / +4.04 | | | | |
| 8e-4 | 0.026 | 1.035 | about +4.01 | 1.5e-4 | -2.61 | +3.32 | -3.86% |
| 9e-4 | 0.020 / 0.035 | 1.023 / 1.050 | +4.19 / +4.24 | | | | |
| 9e-4 | 0.024 | 1.031 | about +4.21 | 2.35e-4 (fit) | -3.50 | +3.13 | -3.50% |
| **1.05e-3** | **0.027** | **1.035** | **+4.47** | 1.0e-4 | -2.09 | +4.03 | -4.58% |
| | | | | 1.7e-4 | -2.82 | +3.71 | -4.24% |
| | | | | 2.3e-4 | -3.45 | +3.43 | -3.97% |
| | | | | **2.36e-4** (interpolated, validated) | **-3.51** | **+3.40** | **-3.94%** |

κ 2.36e-4 and 1.0e-4 are log-linear interpolations between the swept points (fit precision about 1%), confirmed by the validation runs below (-3.51M and -2.09M).

**Results table: old default vs new default vs wealth variant** (enhanced credits, static steady state with the premium loop, changes in millions; benchmark = second-lowest silver premium):

| Configuration | β | θ | κ | R0 | Insured | Marketplace | Medicaid | Outside | Employer | Benchmark | OEP corr. |
|---|---|---|---|---|---|---|---|---|---|---|---|
| *Household only (CBO 61734: about +3.6M insured, premiums -7.6% average, -8.2% steady state)* | | | | | | | | | | | |
| Old default (P2, representative, one factor) | 6.5e-4 | 0.08 | | 1.039 | +4.20 | +5.35 | +0.21 | -0.08 | -1.28 | -4.87% | 0.38 |
| **New default** | 1.05e-3 | 0.027 | | 1.035 | **+4.47** | +5.61 | +0.08 | -0.14 | -1.08 | **-5.13%** | 0.37 |
| Wealth variant ($10k step, θ 0 below) | 1.10e-3 | 0.035 (high) | | 1.035 | +4.49 | +5.65 | +0.10 | -0.12 | -1.12 | -5.37% | |
| *Permanent offer response (CBO 60437)* | | | | | | | | | | **CBO: +3.4 / +6.9 / +0.5 / -0.5 / -3.5; 61734 -7.6%** | |
| Old default | 6.5e-4 | 0.08 | 1.879e-4 | 1.039 | +3.32 | +6.30 | +0.34 | +0.18 | -3.50 | -4.21% | 0.33 |
| **New default** | 1.05e-3 | 0.027 | 2.36e-4 | 1.035 | **+3.40** | **+6.65** | +0.22 | +0.04 | **-3.51** | **-3.94%** | 0.24 |
| Wealth variant | 1.10e-3 | 0.035 (high) | 2.3e-4 | 1.035 | +3.43 | +6.68 | +0.23 | +0.04 | -3.52 | -4.05% | |
| *Temporary offer response (CBO S.3385, 2028)* | | | | | | | | | | **CBO: +4.0 / +6.2 / +0.4 / -0.5 / -2.1 / -9.0%** | |
| Old default | 6.5e-4 | 0.08 | 7e-5 | 1.039 | +3.88 | +5.70 | +0.26 | +0.01 | -2.09 | -4.62% | 0.37 |
| **New default** | 1.05e-3 | 0.027 | 1.0e-4 | 1.035 | **+4.03** | **+6.06** | +0.14 | -0.07 | **-2.09** | **-4.58%** | 0.32 |
| Wealth variant | 1.10e-3 | 0.035 (high) | 1.0e-4 | 1.035 | +4.03 | +6.09 | +0.15 | -0.06 | -2.15 | -4.80% | |

Wealth-variant rows come from `fit_offers.R points` (κ 0 is the household-only row); the others from `validate.R` (new default) and sessions 6-9 (old default). OEP correlation: model vs CMS 2025->26 percentage changes across income and age bands (`validate.R` part b).

**Credit check** (`validation/credit_check.R`, new default; per enrollee per month): gross premium **$737** vs CMS $741 (old default $774), credit among recipients $648 vs $650 ($672), net premium $168 vs $178 ($184), share with a credit 87.8% vs 86.6%. Under the new default every row of the check uses real tier prices.

**Premium decomposition at the new default** (`premium_gap.R 1.05e-3 0.027`; percentage points). With silver-only loading the loop prices tiers separately, so the decomposition explains the pool ratio change R1/R0 - 1 and section (e) maps it to the benchmark:

| | Household only | Permanent offers (κ 2.36e-4) |
|---|---|---|
| R0 = standard claims + CSR cost | 0.915 + 0.120 | 0.915 + 0.120 |
| Entry | -1.75 (5.48M, 0.91 × R0) | -0.70 (6.71M, 0.94 × R0) |
| Tier switching | -1.68 | -1.64 |
| CSR cost vs pool average | +0.27 | -0.27 |
| Pool ratio R1/R0 - 1 | -3.14% | -2.48% (pieces sum to -2.57%; 4% residual from the offer mixture, as in session 9) |
| Silver load 0.315 → | 0.297 | 0.294-0.297 |
| **Benchmark** | **-5.13%** | **-3.94%** (choices-fixed silver formula -4.14%) |

The state-pool counterfactual in `premium_gap.R` still uses one factor per state for all tiers, so under silver loading its -1.1% is not comparable to the benchmark change; not used.

**What it shows.**
1. **β rises 62%, from 6.5e-4 to 1.05e-3.** Real plans flatten the coverage response: at P2's β with R0 matched, household-only insured fell to +3.67M (session 10). A likely reason (not decomposed): real lowest bronze premiums are 72% of the benchmark, not 80%, so more low-income households already face near-zero net premiums under current law, and the enhanced schedule lowers their net price by less. The new β sits inside the CBO bridge range of session 5 (8e-4 to 1.3e-3) and equals the earlier D7 value (1.0e-3); Finkelstein-Hendren-Shepard (2019) imply about 2.3e-3.
2. **θ falls from 0.08 to 0.027** to hold R0 at insurers' level on real premiums. The debt cost of being uninsured is about a third of what it was, so adverse selection through θ is much weaker: entrants come in at 0.91 × R0 (P2: 0.815).
3. **κ rises 26%** (1.879e-4 to 2.36e-4) for the same -3.5M employer change, because WTP for an offer falls less per holder (mean -$560 vs about -$640 at P2). Likely reason (not decomposed): cheaper real bronze plans already make the marketplace a closer substitute under current law.
4. **Coverage fits are as good as or better than P2's.** 60437: insured +3.40 (CBO +3.4), marketplace +6.65 (+6.9; P2 +6.30). S.3385 with the temporary κ: insured +4.03 (+4.0), marketplace +6.06 (+6.2; P2 +5.70), employer -2.09 (-2.1). Medicaid gets a little worse (+0.14 to +0.22 vs +0.4 to +0.5) and outside-marketplace is still about zero, not -0.5.
5. **The premium response barely moves:** -5.13% household only (P2 -4.87%), -3.94% with permanent offers (-4.21%), -4.58% with temporary offers (-4.62%). The higher β adds response; the smaller θ takes selection away; and silver loading converts the pool's -3.1% into a -5.1% benchmark change. **The gap to CBO stays 3.5-5 points** (61734 -7.6% to -8.2%; S.3385 -9.0%).
6. **The wealth-based uninsured cost adds only 0.1-0.25 points on real plans** at matched coverage (+4.49M vs +4.47M household only) and R0 (1.035): -5.37% vs -5.13%, -4.05% vs -3.94% with permanent offers, -4.80% vs -4.58% with temporary offers. On representative plans the gain was 0.5 points (session 10w); with θ at 0.035 rather than 0.10, there is less debt cost to concentrate. It needs a 5% higher β (1.10e-3).
7. **OEP correlation** is about the same household-only (0.37 vs 0.38) and lower with offers (0.24 vs 0.33). The first-year OEP data are not a test of the offer response (session 9).

**Flagged changes in empirical meaning (now the default):**
- tier prices are lowest-cost plans by state, and designs are CMS-measured (D13, D14);
- the loop loads CSR costs on silver only;
- β 1.05e-3 instead of 6.5e-4: the logit is 62% more price-sensitive;
- θ 0.027 instead of 0.08;
- κ 2.36e-4 instead of 1.879e-4 (offers opt-in);
- the 2021 form (`HISIM_UTILITY_FORM=2021`) now also runs on real plans with silver loading by default, but its β and θ were fitted on representative plans (session 7) and were not refit; use `HISIM_DEFAULTS=p2` to reproduce session 7;
- slice scripts `run_singles.R` and `run_families.R` were not rerun under the new defaults; `run_combined.R` and `diagnose_esi.R` now pass the base evaluation that silver loading needs.

**Recommendation (D17, AI, delegated):** adopt real plans + silver loading + β 1.05e-3, θ 0.027, κ 2.36e-4 / 1.0e-4 as the default (done). Keep the wealth-based uninsured cost opt-in (D16 confirmed: worth 0.1-0.25 points here). Keep the offer response opt-in (D12). Report permanent policies with `HISIM_OFFERS=1` and temporary ones with `HISIM_OFFERS=temp`. The premium gap is now the one large miss, and none of the structural pieces built so far closes it. Next candidates: the R0 anchor (`spend_scale`, D1, and the plan-generosity adjustment, step 6) and CBO's timing (2028 is a peak year).

**Script changes.** `fit_joint.R` passes the base evaluation to the loop (silver loading needs it; the first profile point failed without it) and tags outputs by configuration; `fit_offers.R` takes `HISIM_FIT_BETA`, `HISIM_FIT_THETA`, `HISIM_PROGRESS_TAG` and an optional κ bracket; `validate.R` and `premium_gap.R` accept `HISIM_OFFERS=temp`, and `premium_gap.R` runs with silver loading on; `tests/test_core.R` checks the new defaults and the P2 preset; new `tests/check_defaults_identity.R`.

## Premium-gap check at the session 11 defaults (2026-11-26)

`analysis/premium_coverage_check.R`, rerun on committed code 004ba55 (real plans, silver loading, β 1.05e-3, θ 0.027, κ 2.36e-4). Outputs: `output/premium_coverage_check_20261126_120858.csv`, `output/premium_coverage_check_s11defaults.log`.
- **Script fix:** with silver loading the solved loop prices tiers separately. The first version re-evaluated at a single factor for all tiers, which made bronze and gold too cheap (household-only insured +4.75M instead of the loop's +4.47M). Forced scenarios now scale the solved tier factors so silver hits the target. The run made with the bug was deleted. The earlier run on 1c6c78a (one factor, silver loading off) is unaffected.

| Enhanced credits | Benchmark | Insured | Employer | Outside | Credit outlays (current law $88.6B) |
|---|---|---|---|---|---|
| Household only, model | -5.13% | +4.47 | -1.08 | -0.14 | +$38.3B |
| forced -7.6% | | +4.60 | -1.29 | +0.19 | +$34.1B |
| forced -9.0% | | +4.68 | -1.42 | +0.38 | +$31.7B |
| Offers (κ 2.36e-4), model | -3.94% | +3.47 | -3.34 | +0.02 | +$41.2B |
| forced -7.6% | | +3.65 | -3.71 | +0.56 | +$34.9B |
| forced -9.0% | | +3.73 | -3.88 | +0.78 | +$32.5B |

Same conclusion as on P2: closing the gap adds 0.1-0.3M insured but cuts the rise in credit outlays by $4.2-6.5B a year household-only, and $6.3-8.7B with offers.

**Fixed in session 12 (D18):** the second pass now uses the solved tier factors, and κ was refit (2.52e-4 permanent, 1.07e-4 temporary). Original note: **Known issue found here (not fixed; the projection session works in this code):** `eo_scenario()` computes the second-pass WTP at the scalar benchmark factor `lp$phi`. Under silver loading it should use the solved tier factors `lp$factors`. With tier factors, the employer change at κ 2.36e-4 is **-3.34M**, not the -3.51M the refit reported, and insured is +3.47M, not +3.40M. Fix: in `R/11_employer_offers.R`, pass `if (!is.null(lp$factors)) lp$factors else lp$phi` to the next pass. Then refit κ (it will rise about 5%).

## Projection years 2027-2036 (session 12, 2026-11-26)

Step 5 of `PROGRESS_PLAN.md` section 7. Code: [R/13_projection.R](R/13_projection.R), [run_projection.R](run_projection.R). Decisions D18 (a)-(k) in `PROGRESS_PLAN.md` section 6.

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 all <tag>   # scoring baseline (D18j)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R drift 2026:2036 baseline <tag> # structural path, no alignment
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R profile 2030                    # timing of each step for one year
```

**Current usage (NewPath Phase 1, 2026-11-28; the commands above are the session 12 forms).** Session 14 defaults are the `s14` preset; the configuration is passed as a file, and no environment variable is read:

```bash
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_hh,perm_offers,s3385_offers <tag> --config=choice_model/config/s14.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R drift   2026:2036 baseline,perm_hh,perm_offers,s3385_offers <tag> --config=choice_model/config/s14.R
```

- **Config file:** `--config=choice_model/config/s14.R` (Session 14 / v0.9 anchor) or `configA.R` (session 15d config A); `--set=name=value,...` overrides on top; `--preset=s14|p2`. Unknown names are an error. Options are listed at the top of [run_projection.R](run_projection.R).
- **Headline PTC is `proj_ptc_full()`** (R/14_ptc_full.R): `ptc_full_outlay_nominal_b`, `ptc_full_outlay_2026inc_b`, `d_ptc_full_nominal_b`, `d_ptc_full_2026inc_b`. It includes the worker-ESI plus marketplace alternatives (SM1*, SM2*) and offer-dropped states. `proj_ptc()` is still written as `ptc_ownmkt_only_outlay_*_b` / `d_ptc_ownmkt_only_nominal_b` (own marketplace alternatives only; about 11-12% lower in the baseline outlay, 26% lower in the 2026 enhanced-credit change, $37.0B vs $49.8B). Session 12 CSVs carry that older figure as `ptc_outlay_nominal_b` / `d_ptc_nominal_b`.
- **`--fast=1|0` (default 1):** the 1-homogeneous fast path in `proj_build()` ([R/13b_projection_fast.R](R/13b_projection_fast.R)). Under the 2019 form every year-t dollar input is r_t times its 2026 value, so plan, self-only and Medicaid out-of-pocket moments and claims are r_t (mean) and r_t^2 (variance) times the 2026 ones. The uninsured cost is not (kappa(fpl) and c(fpl) move with the poverty-line ratio k_t), so it is carried exactly through five per-HIU draw moments. Agrees with the full rebuild to floating-point rounding (`tests/test_homogeneity.R`: choice probabilities and R to about 1e-13, 2027 and 2028); about 6 times faster per year (2.4-3.7 s against 17 s for `proj_build`). Every precondition is checked in code and fails closed (any prm field not on a whitelist, any plan-table column or rate that is not r_t x 2026, changed state probabilities or coverage pattern, finite uninsured cap, `un_wealth`, generosity, 2021 form): a fallback to the full rebuild is logged and shown in the output. `--fast=0` forces the full rebuild every year (used by `tests/check_projection_identity.R`). Derivation and audit: `output/p1_homog_audit.md`.
- **Which path ran** is written per year: measures `fast_singles`, `fast_families` (1 = fast) in the CSV, and a `proj_build path:` line (with `FALLBACK:` and the reason) in the progress file.
- **Transition layer** stays off (no `--fixprem`) until its lambdas are refit on the refreshed projections.

**Refresh under Session 14 defaults (2026-11-28).** `output/projection_aligned_2026-11-28_s14.csv` and `projection_drift_2026-11-28_s14.csv` (2026-2036, all four scenarios; s3385_offers only through 2028), fast path in every year, no fallbacks. Comparison with session 12 and flags: `output/p1_refresh_report.md`. Wall time 29 min (aligned) and 43 min (drift), one process. Highlights: outside marketplace 3.14M in 2026 (was 3.52M), the outside change from enhanced credits is now negative (-0.19M 2026), the Medicaid change +0.50M (was +0.22M), permanent-credit change $49.8B in 2026 and $632B over 2027-2036 on the headline measure ($478B own-marketplace-only; session 12: $529B).

### Design: what changes by year

The base year is calibrated once (session 11 defaults). Each projection year re-weights and re-prices the same 2026 records, keeps every person's 2026 shifters, and re-solves the nongroup premium loop against the 2026 loading. Nothing is recalibrated. This is the structure in CBO's data paper (55087, "Projecting Data to the End of the Baseline Budget Projection Period"): growth factors for dollar variables, reweighting for demographics, and nongroup premiums set each year by enrollees' expected spending and the premium growth factor.

| Piece | What we do | Source | Flag |
|---|---|---|---|
| (a) Units | Everything runs in **2026 income-equivalent dollars**: year-t dollars divided by I_t, nominal disposable income per capita relative to 2026. β, shifters and κ are fixed in these units. | | Equivalent to growing all dollars nominally with β/I_t and shifters × I_t. CBO's 2021 log utility has this property by construction (homogeneous of degree zero). Fixing the 2019 form's dollar shifters in *nominal* dollars instead would make coverage decay with nominal premium growth, an artifact of the money unit. |
| (b) Population | Each person's weight × SS-area population(t) / population(2026), by 5-year age × sex | CBO Demographic Outlook, January 2026 (`ssArea_pop_byYearAgeMaritalSex.csv`), as in base file v3 | CBO also targets race, employment, earnings and immigration status; we do not. |
| (c) Incomes | Grow with nominal per-capita disposable income (so unchanged in model units): 1.44× by 2036, 18% above PCE prices | CBO macro forecast `b251028i` (the vintage behind the PGM's Winter 2026 baseline; `references/code_releases/github/premium-growth-model/prepped_data/mad/`) | CBO grows wages, self-employment and property, and other income at different rates by filing status and wage percentile; we use one aggregate rate. Not CBO's wage series (not in the repo). |
| (d) Poverty guidelines | Grow with PCE prices, two-year lag (coverage year t uses the guidelines of t-1, indexed to the CPI of t-2). Every FPL ratio is multiplied by k_t = I_t / P_{t-2}: 1.16 by 2036. | Same file | The law uses CPI-U, which usually grows 0.3-0.4 points a year faster than PCE; with CPI-U, FPL ratios would rise about 3% less by 2036. |
| (e) Health spending and premiums | Spending, benchmark premiums, deductibles, out-of-pocket maximums and workers' employer contributions grow with the PGM's age/sex-adjusted premium per enrollee (H: 1.58× by 2036). In model units they are multiplied by r_t = H_t / I_t: 1.098 by 2036. | `pgm_r/` (exact replication), `prem_demo_b2026` | Age/sex-*adjusted* growth because demographic change comes from the reweighting (no double count). Workers' share of employer premiums is held at 2026 (CBO projects a slow decline in employers' share). Coinsurance rates fixed. |
| (f) Subsidy schedule | Current-law applicable percentages and the 9.96% affordability threshold × a_t = r_{t-1}/r_2025 (statutory indexing: premium growth over income growth through the prior year): 1.022 in 2027, 1.11 by 2036. The enhanced (ARPA) schedule is fixed in statute; the 400% cliff stays. | PGM and macro file | IRS uses specific NHE premium and income series. Our index rises 12% from 2025 to 2034, against CBO/JCT's 5.5% in the 2024-vintage 60437 letter (Table 1); the Winter 2026 PGM has much faster premium growth (judgmental boosts of 1.5-2 points in 2024-2026). |
| (g) Shifters | Fixed per person (2026 cells), as CBO does | | |
| (h) Premium loop | Each year (baseline and policy) solves the loop with R0, the standard-claims ratio and the silver load of the **2026** base evaluation: premiums are set by enrollees' expected claims at the 2026 loading. In 2026 the baseline is the observed premiums (factor 1). | | The baseline premium factor can drift from 1 if the pool's composition changes. |
| (i) Eligibility and offers | Medicaid/CHIP eligibility flags (PolicyEngine 2026 rules) and employer offers held at 2026; the offer response is relative to each year's baseline (base offer rates by coworker cell recomputed on year-t weights). | | Rising FPL ratios do not move anyone out of Medicaid eligibility; with alignment (j) the Medicaid total follows CBO anyway. No firm dynamics. |
| (j) Medicaid and marketplace baselines | **Aligned** (scoring mode): one year-specific constant on all Medicaid shifters and one on all marketplace shifters (singles' cells and families' member-level shifters), solved so that the baseline's under-65 Medicaid and marketplace changes since 2026 match CBO's February 2026 baseline. Employer, outside-marketplace and uninsured drift. **Drift** mode runs without constants. | CBO 62539 Table A-2, under 65 derived (below) | CBO's 2026-2036 Medicaid and marketplace paths are mostly current-law changes the model does not contain: P.L. 119-21's work requirements and six-month redeterminations (2027), immigrant eligibility limits (2026-2027), marketplace pre-enrollment verification and ended auto-reenrollment (2028), the end of the 2026 transition after the enhanced credits expired, and CHIP. CBO itself adjusts HISIM2's coverage with its Medicaid enrollment model and "other models that analyze aspects of current law that are simplified in HISIM2" (55087, p. 38). A shifter constant moves the affected people mostly to uninsured, as those provisions do. |
| (k) Policies | S.3385: enhanced credits 2026-2028 with the temporary κ (D12, D17); from 2029 the schedule is current law, so its static effect is zero. Permanent extension: enhanced every year with the permanent κ. Household-only permanent as a diagnostic. | | Static: every year is a steady state. See "Transition years" below. |

**CBO's under-65 baseline by year.** CBO publishes the annual table for all ages only (62539 Table A-2) and under-65 figures for 2026 and 2036 (Figure 7). Under 65 = all ages minus 65+, with Medicaid/CHIP 65+ published every year and the other 65+ cells interpolated linearly between 2026 and 2036; marketplace under 65 = 0.982 × all ages (CMS's under-65 share, as in base file v4). Comparisons are in **changes since 2026**, because 2026 levels differ slightly by construction (v4 vs CBO; CBO counts people with two sources twice).

### Offer κ refit after the `eo_scenario()` fix (D18)

Session 9 found that `eo_scenario()`'s second pass computed WTP with every tier at the scalar benchmark factor; under silver loading it now uses the solved tier factors (`lp$factors`). κ was refit with `analysis/fit_offers.R fit` (logs `output/logs/s12_fit_kappa_*.log`, progress `output/fit_offers_progress_s12_{perm,temp}.txt`, 9.5 min each, run in parallel):

| κ | Employer | Insured | Marketplace | Medicaid | Outside | Benchmark |
|---|---|---|---|---|---|---|
| Permanent, old 2.36e-4 with the fix | -3.34 | +3.47 | | | +0.02 | -3.94% |
| 2.50e-4 | -3.49 | +3.42 | +6.64 | +0.22 | +0.04 | -3.96% |
| **2.52e-4 (new default)** | **-3.51** (2026 projection run) | **+3.41** | +6.65 | +0.22 | +0.04 | **-3.95%** |
| 2.53e-4 | -3.51 | +3.40 | +6.65 | +0.22 | +0.04 | -3.95% |
| **Temporary 1.07e-4 (new default)** | **-2.10** | **+4.03** | +6.06 | +0.14 | -0.07 | **-4.59%** |

κ rises 7% (permanent) and 7% (temporary); coverage and premiums at the new κ equal session 11's within 0.01M and 0.01 points, so β and θ stand. `HISIM_DEFAULTS=p2` keeps κ 1.879e-4 / 7e-5, but its offer results change slightly with the fix.

### Results

Runs (2026-11-26, about 40 min wall time in three workers under memory pressure): `run_projection.R aligned` for 2026-2028, 2029-2032 and 2033-2036 (`output/projection_aligned_s12{a,b,c}.csv`), `drift` 2026-2036 baseline (`output/projection_drift_s12.csv`), drift decomposition (`output/projection_drift_s12_parts_*.csv`) and the mechanism runs below. Tables from `analysis/projection_report.R` (`output/logs/s12_report_main.log`, `output/projection_report_*_20261126_154029.csv`). One aligned year takes 5-10 min with both offer scenarios (offer runs 3.5-4.5 min each under swap, about 1.5 min alone); a drift baseline year about 40 s.

**Identity check.** The projection machinery's 2026 row reproduces the session 11 setup exactly: baseline factor 1, permanent offers +3.41 / employer -3.51 / -3.95%, S.3385 +4.03 / -2.10 / -4.59%.

**1. Baseline path vs CBO, under 65, change since 2026 (millions).** Medicaid and marketplace are aligned by construction in the aligned mode.

| Year | Uninsured: drift | aligned | CBO | Employer: drift | aligned | CBO | Outside + BHP: drift | aligned | CBO | Medicaid: drift | CBO | Marketplace: drift | CBO |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2027 | +0.70 | +4.38 | +3.97 | -0.57 | +1.60 | +0.66 | -0.26 | -0.74 | +0.61 | -0.20 | -2.31 | -0.48 | -3.74 |
| 2028 | +1.20 | +6.07 | +5.14 | -1.03 | +2.01 | +1.55 | -0.45 | -0.98 | +0.76 | -0.42 | -4.28 | -0.82 | -4.35 |
| 2030 | +2.32 | +8.03 | +6.49 | -1.68 | +2.25 | +2.25 | -0.75 | -1.04 | +1.04 | -0.78 | -8.15 | -1.58 | -3.56 |
| 2032 | +3.15 | +8.90 | +6.80 | -1.75 | +2.34 | +2.67 | -1.01 | -1.09 | +1.17 | -0.99 | -10.35 | -2.03 | -2.44 |
| 2034 | +4.15 | +9.75 | +6.77 | -1.73 | +2.32 | +3.20 | -1.24 | -1.23 | +1.26 | -1.18 | -11.24 | -2.63 | -2.21 |
| 2036 | +5.26 | +10.77 | +6.76 | -2.00 | +2.03 | +3.67 | -1.57 | -1.47 | +1.40 | -1.35 | -12.28 | -3.22 | -1.91 |

Population under 65 (SS area): 283.4M in 2026 to 280.6M in 2036 (-2.85M; CBO's derived under-65 total -2.40M).

Drift decomposition, 2036 change since 2026 (`HISIM_PROJ_PARTS`):

| Parts | Uninsured | Employer | Medicaid | Marketplace | Outside | Benchmark factor |
|---|---|---|---|---|---|---|
| Population only | +0.03 | -0.34 | -2.59 | -0.04 | +0.06 | -0.4% |
| + prices (r, a) | +4.31 | -2.93 | -1.28 | -1.58 | -1.39 | +3.4% |
| + income (k): full drift | +5.26 | -2.00 | -1.35 | -3.22 | -1.57 | +7.0% |

What it shows:
- **Drift misses CBO's path badly, and the reasons are identifiable.** CBO's Medicaid falls 12.3M and its marketplace 3.7-4.4M in 2027-2028; the model's mechanics give -1.4M and -0.5 to -0.8M. That is P.L. 119-21 and the end of the 2026 transition, which the model does not contain, so aligning those two paths (D18j) is necessary for scoring.
- **Premiums growing faster than incomes** (r = 1.098 by 2036) is the largest structural force: +4.3M uninsured, -2.9M employer and +3.4% on benchmark premiums through adverse selection. FPL creep from real income growth (k = 1.16) moves 1.6M more out of the marketplace and adds another 3.6% to premiums.
- **Employer coverage misses.** Aligned, the model gains 2.0M by 2036 (people leaving Medicaid who have offers take them) against CBO's +3.7M; it matches in 2030 but overshoots in 2027 (+1.6 vs +0.7) and falls behind later. Drift loses 2.0M. Likely reasons, not decomposed: workers' share of premiums held at 2026 (CBO projects it falling), no reweighting to employment and earnings, offers fixed (no firm response to the rising tax value of the exclusion).
- **Uninsured overshoots in the aligned mode** (+10.8M vs +6.8M by 2036): the employer shortfall (1.6M) and outside-marketplace coverage falling 1.5M where CBO's rises 1.4M account for it. Both are in the drifting groups.
- **The baseline premium path.** The aligned baseline's benchmark is 7-9% above the PGM path in 2027-2029, as the aligned marketplace shrinks selectively (the healthier, less subsidized leave first under a uniform shifter cut), then 4% above it from 2031. CBO's own baseline premiums for these years are not published by tier, so this is not validated.
- **Indexing check.** The applicable-percentage index a_t rises 12.4% from 2025 to 2034 (2.2% in 2027 alone), against CBO/JCT's 5.5% in the 2024-vintage 60437 letter; the difference is the Winter 2026 PGM's faster premium growth.

**2. Policies by year vs CBO (aligned mode).**

S. 3385 (enhanced credits 2026-2028, temporary κ 1.07e-4):

| Year | Insured | CBO | Benchmark | CBO | Marketplace | Medicaid | Outside | Employer | Credit outlays, nominal |
|---|---|---|---|---|---|---|---|---|---|
| 2026 | +4.03 | +0.4 | -4.59% | 0.0% | +6.06 | +0.14 | -0.07 | -2.10 | +$39.6B |
| 2027 | +4.12 | +3.0 | -7.12% | -5.7% | +5.56 | +0.13 | +0.29 | -1.86 | +$38.4B |
| 2028 | +4.11 | +4.0 | -7.68% | -9.0% | +5.49 (CBO +6.2) | +0.12 (+0.4) | +0.30 (-0.5) | -1.80 (-2.1) | +$39.8B |
| 2029 | 0 (static) | +1.1 | 0 | -3.3% | | | | | |

Permanent extension (permanent κ 2.52e-4) vs CBO 61734 (Table 2; premiums -7.6% on average 2026-2035, -2.4% in 2026):

| Year | Insured | CBO | Benchmark | Marketplace | Medicaid | Outside | Employer | Credit outlays, nominal |
|---|---|---|---|---|---|---|---|---|
| 2026 | +3.41 | +2.0 | -3.95% | +6.65 | +0.22 | +0.04 | -3.51 | +$41.2B |
| 2027 | +3.44 | +3.5 | -6.49% | +6.00 | +0.22 | +0.37 | -3.14 | +$39.9B |
| 2028 | +3.42 | +3.7 | -7.06% | +5.89 | +0.22 | +0.39 | -3.08 | +$41.2B |
| 2029 | +3.52 | +3.6 | -7.02% | +6.13 | +0.21 | +0.35 | -3.18 | +$44.1B |
| 2030 | +3.58 | +3.6 | -6.53% | +6.35 | +0.22 | +0.27 | -3.26 | +$47.4B |
| 2031 | +3.65 | +3.5 | -6.21% | +6.63 | +0.23 | +0.21 | -3.43 | +$50.9B |
| 2032 | +3.71 | +3.6 | -6.14% | +6.82 | +0.24 | +0.18 | -3.54 | +$54.2B |
| 2033 | +3.77 | +3.7 | -6.36% | +7.00 | +0.25 | +0.18 | -3.66 | +$57.2B |
| 2034 | +3.82 | +3.8 | -6.16% | +7.16 | +0.25 | +0.13 | -3.72 | +$61.2B |
| 2035 | +3.85 | +3.8 | -6.49% | +7.31 | +0.26 | +0.13 | -3.84 | +$64.3B |
| 2036 | +3.91 | | -6.40% | +7.52 | +0.27 | +0.10 | -3.98 | +$68.9B |
| Avg 2026-35 | **+3.62** | +3.48 | **-6.24%** | | | | | |
| Avg 2027-35 | +3.64 | +3.64 | -6.50% (CBO about -8.2%) | | | | | |

Household only (no offer response), average 2026-2035: insured +4.86, benchmark -7.45% (2027-2035 -7.71%).

Credit outlays are the model's change in premium tax credits for the modeled pool (singles and families' own marketplace plans), annual, converted back to nominal dollars with I_t. They are not CBO's budget numbers (no reconciliation, no JCT tax effects, calendar not fiscal years); CBO's 61734 outlays rise from $24.6B (FY2026) to $35.7B (FY2035), so the model's increase in credits is larger and grows faster (FPL creep and indexing raise current-law net premiums every year, so the enhanced schedule is worth more each year).

What it shows:
- **The permanent extension's coverage path matches CBO from 2027:** +3.42 to +3.91M against CBO's +3.5 to +3.8M; 2027-2035 average +3.64M vs +3.64M. Not targeted: κ and β were fitted to 60437's 2025-2034 average on the 2026 base. The slow rise matches CBO's rise in later years.
- **S.3385's 2028 is held out and matches** (+4.11M vs +4.0M; employer -1.80 vs -2.1, marketplace +5.49 vs +6.2). The static model has no ramp-up or persistence, so it misses 2026 (+4.03 vs +0.4: CBO assumed late enactment and premiums already set), 2027 (+4.12 vs +3.0) and 2029 (0 vs +1.1).
- **The 2028 composition drifts a little from session 11's 2026 numbers:** outside-marketplace +0.30M (CBO -0.5; it was -0.07 in 2026); Medicaid +0.12 (+0.4).

**3. How much of the premium gap is timing?**

Mechanism runs: `run_projection.R drift 2028,2036 perm_hh,perm_offers,s3385_offers` (`output/projection_drift_s12_pol.csv`), the same policies scored against the unaligned baseline.

| | Baseline benchmark factor (vs 2026 premiums × r_t) | Permanent, offers | Permanent, household only | S.3385, temporary offers |
|---|---|---|---|---|
| 2026 | 1.000 | -3.95% | -5.13% | -4.59% |
| 2028 drift | 1.013 | -4.80% | -5.90% | -5.44% |
| 2028 aligned | 1.089 | -7.06% | -8.16% | -7.68% |
| 2036 drift | 1.070 | -7.18% | -8.57% | |
| 2036 aligned | 1.040 | -6.40% | -7.80% | |
| CBO | | 61734: -7.6% average 2026-2035, about -8.2% in 2027-2035 | | S.3385: 0, -5.7, **-9.0**, -3.3% in 2026-2029 |

**The premium response depends on how adversely selected the baseline pool is.** The worse the baseline pool (its benchmark factor above the PGM path), the more the enhanced credits lower premiums by bringing healthier people back. In 2026 the calibrated pool is the observed, healthier one. By 2028 CBO's baseline has a smaller marketplace (the end of the 2026 transition after expiry, P.L. 119-21's verification and eligibility rules), and the aligned model's pool is 9% costlier. Rising premiums relative to income and FPL creep do the same more slowly (drift factor 1.07 by 2036).

**Decomposition of session 11's gap for S.3385's 2028 number** (CBO -9.0% vs the 2026 static -4.59%, 4.4 points):

| Piece | Points | How measured |
|---|---|---|
| Scoring year: 2028 economics (premium growth over income, FPL creep, population) | 0.85 | 2028 drift (-5.44%) minus 2026 |
| Scoring year: CBO's 2028 baseline composition (Medicaid and marketplace alignment) | 2.24 | 2028 aligned (-7.68%) minus 2028 drift |
| CBO's 2028 peak above its own steady state | about 0.8 | CBO S.3385 2028 (-9.0%) vs CBO 61734 2027-2035 average (about -8.2%) |
| Residual: model 2028 vs CBO's steady state | about 0.5 | -7.68% vs about -8.2% |

So **timing in the narrow sense (CBO's 2028 peak) is about 0.8 points**. The larger part of the old gap, about 3.1 points, came from scoring a 2026 base against CBO's later-year numbers: the 2026 pool is not the pool CBO projects for 2027-2029. What remains:
- S.3385 in 2028: -7.68% vs -9.0% (1.3 points; 0.5 against CBO's steady state).
- Permanent extension, 2027-2035 average: -6.50% with offers vs about -8.2% (1.7 points); household only -7.71% (0.5 points). With offers the model's entrants include adversely selected offer-losers (session 9), so the offer response is where the residual sits.
- 2027: the model's static -7.12% overshoots CBO's -5.7% for S.3385 (CBO phases in the risk-pool change).
- For credit outlays, the session 11 defaults' rate in "Premium-gap check at the session 11 defaults" (about $1.7B a year per point of benchmark premium, 2026) puts the residual overstatement at roughly $1-3B a year in 2027-2035, against $4.5-7.8B on the 2026 comparison (extrapolated, not rerun at forced factors).

**Caveats.**
- The size of the composition effect depends on who leaves in the aligned baseline. A uniform shifter cut removes the least attached (and on average healthier, less subsidized) enrollees first. CBO's P.L. 119-21 leavers (verification, ended auto-reenrollment, immigrant rules) may be selected differently.
- The split between the Medicaid and marketplace constants was not run (two runs were stopped for memory). Medicaid-eligible people cannot get credits, so the marketplace constant is the likely channel; this is an inference.
- CBO does not publish its baseline premium path by tier, so the 9% baseline premium rise is not validated.

**Transition years (static model).** Every year is a steady state:
- 2026: the model gives the full response; CBO gives +0.4M and 0% because enactment came after plan selection and premiums were set.
- 2027: CBO's +3.0M and -5.7% are a ramp; the model's +4.1M and -7.1% are the steady state.
- 2029 and later for S.3385: the model returns to the baseline at once; CBO keeps +1.1M and -3.3% in 2029 (lagged re-enrollment and premiums set on 2028 experience).

For year-by-year scores of temporary policies, the static path is an upper bound in the first year and a lower bound after expiry. Any dynamics (enrollment inertia, lagged premium setting, offer switching costs) would have to be added on top.

**Flags (empirical meaning).**
- Aligned baselines (D18j) carry year constants on Medicaid and marketplace shifters (MCD -171 to -711, MKT -664 to +279 in 2026 income-equivalent dollars a year). Policy scores in later years depend on them.
- κ refit after a bug fix (2.52e-4 / 1.07e-4).
- Income growth is uniform; poverty guidelines use PCE.
- Medicaid eligibility and offers are fixed; workers' premium share is fixed.
- Uninsured overshoots CBO by 4M by 2036 in the aligned baseline; employer and outside-marketplace coverage drift low.


## Why Medicaid and outside-marketplace coverage miss CBO (session 13, 2026-11-26)

Analysis only; no defaults changed. Script [analysis/medicaid_outside_diagnosis.R](analysis/medicaid_outside_diagnosis.R), run on a frozen copy of committed code d4dbb19 (`CM_R_DIR`; session 11 defaults: real plans, silver loading, β 1.05e-3, θ 0.027, κ 2.36e-4 / 1.0e-4). Outputs `output/medicaid_outside_20261126_155210_*.csv`, log `output/logs/s13_mcd_off_final.log`. The `eo_scenario()` WTP bug (step 4b) is in this code, so the offer rows reproduce the session 11 numbers.

| Enhanced credits, change in millions | Insured | Marketplace | Medicaid/CHIP | Outside | Employer |
|---|---|---|---|---|---|
| Household only | +4.47 | +5.61 | +0.08 | -0.14 | -1.08 |
| Permanent offers (CBO 60437: +3.4 / +6.9 / +0.5 / -0.5 / -3.5) | +3.40 | +6.65 | **+0.22** | **+0.04** | -3.51 |
| Temporary offers (CBO S.3385 2028: +4.0 / +6.2 / +0.4 / -0.5 / -2.1) | +4.03 | +6.06 | **+0.14** | **-0.07** | -2.09 |

### Medicaid/CHIP: families match CBO; singles leak out of Medicaid

**Who gains.** The total hides two opposite pieces (A1, A2):

| Medicaid change, millions | Household only | Permanent | Temporary |
|---|---|---|---|
| Families (almost all children) | +0.39 | **+0.51** | **+0.44** |
| Singles | -0.31 | -0.29 | -0.30 |
| of which observed on Medicaid | -0.22 | -0.20 | -0.21 |
| of which observed marketplace, Medicaid-flagged | -0.09 | -0.09 | -0.09 |

- **Families already give CBO's number.** Children in families who move into a marketplace plan go onto Medicaid or CHIP (the `mS`, `mG` and `SM1*` alternatives carry them; `PUB` and `SPO1` lose them; A6). This is the woodwork effect inside families. Employer-covered families hold 5.24M Medicaid/CHIP-eligible children.
- **Singles lose 0.3M from Medicaid, which is a code inconsistency, not behavior CBO would produce.** Singles' credit eligibility tests `medicaid_chip_elig_rules`, but their Medicaid alternative uses `medicaid_chip_elig_hisim` (rules plus Medicaid reporters). Families exclude every `pub` member (the hisim flag) from marketplace plans. So **3.86M single Medicaid reporters who are ineligible on PolicyEngine's rules are also credit-eligible**, plus 0.64M rules-eligible marketplace reporters who keep a credit through the reporter override (M4). Enhanced credits make the marketplace cheaper for them, and about 0.3M leave Medicaid. Under §36B, Medicaid enrollment is minimum essential coverage and bars the credit; CBO treats Medicaid enrollees as eligible.

**The offer channel is real but small** (A3, at the scenario's solved premiums, with offer drops minus without): +0.14M Medicaid for 2.52M employer enrollees lost (permanent), +0.06M for 1.06M (temporary), so 0.056 Medicaid enrollees per employer enrollee lost. 0.11M of it is children of workers whose offer is dropped. CBO's whole Medicaid gain is 0.14 per employer enrollee lost, but that ratio covers every channel, and CBO calls offers only the main one.

**What does not explain the gap:**
- **Who loses offers (M1, M2).** Drops already fall hardest on low-wage workers (4.7% of offers below $30k, 2.7% at $30-70k, 1.9% above $70k), because low base offer rates make the logit more responsive. Low-wage holders carry 0.67 Medicaid-eligible family members each, high-wage 0.09. Spreading drops uniformly at the same employer loss lowers Medicaid (+0.19M permanent). Coworker cells without the wage band, as in CBO's mixed-wage synthetic firms, at κ rescaled to the same employer change: +0.21M permanent, +0.13M temporary.
- **Held-constant workers (M3).** 4.22M Medicaid-flagged people on employer coverage are held constant (adults with both, 1.65M; employer coverage from outside the HIU, 0.83M eligible). At the permanent drop rate (2.6%) and the model's Medicaid take-up after a drop (15%), they would add 0.017M; 0.11M even at full take-up.

**Candidate fix M4 (tested): singles get no credit if flagged Medicaid-eligible**, matching families. Singles are rebuilt and their shifters recalibrated; β, θ and κ are unchanged.

| M4, change in millions | Insured | Marketplace | Medicaid | Outside | Employer | Benchmark | R0 |
|---|---|---|---|---|---|---|---|
| Household only | +4.39 | +5.24 | **+0.35** | -0.09 | -1.11 | -5.47% | 1.030 |
| Permanent (60437: +3.4 / +6.9 / +0.5 / -0.5 / -3.5) | +3.32 | +6.29 | **+0.50** | +0.09 | -3.56 | -4.19% | 1.030 |
| Temporary (S.3385: +4.0 / +6.2 / +0.4 / -0.5 / -2.1) | +3.94 | +5.67 | **+0.42** | -0.01 | -2.14 | -4.94% | 1.030 |

- It closes the Medicaid miss in both scores.
- Elsewhere: marketplace falls 0.37-0.39M (the Medicaid leavers had been counted there), insured falls 0.08M, R0 drops to 1.030 and the benchmark response grows by 0.25-0.36 points (the leavers were costly enrollees). Restoring insured +3.4M and R0 1.035 needs a small refit of β, θ and κ, which would also raise the marketplace back toward CBO.
- **Flags empirical meaning:** 3.86M single Medicaid reporters lose credit eligibility (as family members already do).

### Outside-marketplace: the model moves people out, then refills it

**Who holds it in the base year** (B1, B1b; modeled 3.39M, observed 3.73M; the difference is families whose observed alternative types some members differently):
- lawful 2.86M, not lawfully present 0.53M (they cannot move);
- annual income: 1.91M above 400% FPL (0.71M at 400-600%, 1.20M above 600%), 0.73M at 250-400%, 0.75M below 250%;
- credit at current law 0.63M; credit under enhanced credits 1.30M; **gaining a credit 0.68M**;
- singles 1.14M, family members 2.25M (0.68M children); BHP states (NY, MN, OR) 0.28M.
- **The logit spreads it.** Shifters fit totals by cell, not who holds the coverage, so only 0.59M of the 3.39M modeled probability sits on observed holders. The rest sits on cellmates observed uninsured (1.46M), in the marketplace (0.69M) and on employer coverage (0.57M).

**Why the change nets to zero** (B2, B3, N1; household only / permanent / temporary):
- **Units that gain a credit do leave:** -0.31M / -0.33M / -0.32M. Singles holding outside coverage who gain a credit (0.25M; mean credit $3,607, mean 544% FPL, age 33) see P(outside) fall from 0.25 to 0.15 and P(marketplace) rise from 0.07 to 0.48. Their outside shifter is only $614 above the marketplace one, and the credit turns a $614 gap in favor of outside into $2,990 in favor of the marketplace. **0.34-0.36M of outside coverage stays with newly credit-eligible units**, the logit tail across two nests.
- **Inflows refill it.** People above 400% FPL who get no credit even with enhanced credits (high income, affordable offers, not lawfully present) add +0.10M / +0.35M / +0.21M; groups below 400% net about zero (+0.04M household only). The premium decline makes unsubsidized plans cheaper, and with offers, workers whose offer is dropped buy unsubsidized plans (+0.39M from people observed on employer coverage, permanent).
- **Nongroup by subsidy status vs CBO 60437:** subsidized marketplace +6.60M (CBO +7.4M), unsubsidized marketplace +0.05M (CBO -0.6M), outside +0.04M (-0.5M). CBO's unsubsidized nongroup falls 1.1M; the model's does not fall at all. Conversion is small in the model: of the base's 1.97M unsubsidized marketplace enrollees, only 0.12M gain a credit, as do 0.68M of the outside holders.

**Counterfactuals at the solved premiums** (no re-solve, no refit; C):

| Outside change, millions | Household | Permanent | Temporary | Side effects (permanent) |
|---|---|---|---|---|
| Model | -0.14 | +0.04 | -0.07 | |
| O1 outside premiums held at base | -0.61 | -0.29 | -0.48 | insured -0.16, employer +0.09 |
| O2 outside silver at the index rate (no silver load) | -0.14 | +0.04 | -0.08 | none |
| O3 dominance: outside unavailable to every unit with a credit | -0.98 | -0.89 | -0.95 | marketplace +0.60, insured -0.32 |
| **O4 dominance for the newly credit-eligible** | **-0.50** | **-0.45** | **-0.49** | marketplace +0.28, insured -0.20 |
| O5 newly eligible buy the same plan on the exchange (accounting) | -0.50 | -0.30 | -0.42 | marketplace +0.34, insured unchanged |
| O1 + O4 | -0.91 | -0.73 | -0.83 | |

- **O1 is a decomposition, not a fix:** the single risk pool cuts outside premiums too, and that pass-through adds 0.33-0.47M to outside coverage.
- **O2: outside silver does carry the silver load** (the loop prices on- and off-exchange silver alike), **but it does not matter.** Outside silver has a small share; real gold is below silver in 11 states and the tier offsets are shared.
- **O4 is CBO's logic:** a unit that can get a credit buys the identical plan on the exchange. Applied to units that gain a credit (including families whose dropped offer removes the firewall), it gives CBO's -0.5M in both scores, and the marketplace moves toward CBO (60437 +6.93M, S.3385 +6.30M). Removing an option sends some people to uninsurance, so insured falls 0.14-0.20M; O5 shows the coverage-neutral accounting version.
- **O3 overshoots**, because the logit has spread 0.63M of base-year outside probability onto cellmates who already have a credit under current law. A structural rule applied in the base year too would move that probability onto non-eligible cellmates through recalibration; not tested here.
- **A difference in CBO's structure, not tested:** CBO's single-person marketplace shifters differ for subsidized (by cell) and unsubsidized (one per tier) enrollees (`hisim2_spec/01_household_choice.md` s. 4), so a person who gains a credit switches shifters. Ours are by cell, whatever the subsidy. The 2026 base year has no subsidized enrollees above 400% FPL, so a separate shifter is not identified there.

### Recommendation (DECIDED, AI, delegated; nothing changed here)

1. **Medicaid: fix the singles' credit test (M4) and refit.** In `build_singles()` and `eo_singles_no_offer()`, add `& !elig_mcd` to `ptc_base_elig`, as families already do. Do it with the step 4b `eo_scenario()` fix and one refit of β, θ (R0 1.035) and κ. Expected: Medicaid +0.50M (60437) and +0.42M (S.3385); the refit should lift marketplace and insured back. Reason: it removes an inconsistency between singles and families and follows §36B and CBO; it closes the whole Medicaid miss; and it improves premiums slightly.
2. **Outside-marketplace: a dominance rule.** Outside alternatives become unavailable to units whose plan members can all buy on the exchange and who have a positive credit, in the base year and in scenarios, with shifters recalibrated. Test it before adopting: O4 sizes it at -0.45M to -0.50M (CBO -0.5M), but O3 shows the base-year version can overshoot until recalibration moves base outside probability off credit-eligible people. Reason: it is CBO's reading of identical on- and off-exchange plans, and it moves the marketplace toward CBO's figures. It costs 0.1-0.2M insured, which a refit absorbs.
3. **Not worth pursuing for these targets:** offer incidence and wage-pooled coworker cells (M1, M2), held-constant workers (M3), off-exchange silver loading (O2).
4. M4 and O4 were not run together. Read additively, the permanent scenario would come to Medicaid +0.50M, outside about -0.4M, marketplace about +6.6M and insured about +3.1M before refitting. The joint run belongs in the refit session.

## Medicaid and off-exchange fixes (session 14, 2026-11-26)

Task 1 of `second_next_steps.md`. The two held-out coverage misses diagnosed in session 13 are fixed, and β, θ, κ are refit (D19). Both fixes are default ON; `HISIM_MCD_BAR=0` and `HISIM_OFF_DOMINANCE=0` turn them off (both also off under `HISIM_DEFAULTS=p2`). Code: `R/03_singles_data.R` (M4 in `build_singles()`, O4 base-year relabeling), `R/04_utility.R` (`cm_availability`), `R/08_family_utility.R` (`fm_availability`), `R/10_premium_loop.R` (`eval_both`), `R/11_employer_offers.R` (`eo_singles_no_offer`, `eo_f_eval`).

**M4, Medicaid credit bar (`mcd_credit_bar`).** Singles' PTC eligibility now requires `& !elig_mcd`, exactly as families already exclude `pub` members from marketplace plans. In the old code, singles' credit test used `medicaid_chip_elig_rules` while their Medicaid alternative used `medicaid_chip_elig_hisim` (rules plus Medicaid reporters), so 3.86M single Medicaid reporters ineligible on the rules were credit-eligible and left Medicaid when the credits expanded. The fix removes that inconsistency (and follows §36B: Medicaid enrollment bars the credit). It flags 3.86M singles losing credit eligibility.

**O4, off-exchange dominance (`off_dominance`).** Outside-marketplace alternatives become unavailable to a unit whose plan members can all buy on the exchange (`lawful` for singles, `n_on == n_off` for families) and who has a positive credit — CBO's reading of identical on- and off-exchange plans, with the credit only on the exchange. Two parts:
- **Base year:** observed off-marketplace holders with a current-law credit are relabeled marketplace (`build_singles()`), and `fm_observed_alt()` does it for families, so the base-year shifters no longer spread outside probability onto credit-eligible cellmates. Base-year outside moves toward CBO's 3.1M.
- **Scenario:** a unit that gains a credit cannot buy off-exchange, applied after the observed-choice forcing in `cm_availability`, `fm_availability`, `eval_both` and `eo_f_eval`.

**Refit (D19).** Fitting rule as in D17: θ to R0 1.035 (insurers' 2024 loss ratio 1.03); β and the permanent κ to CBO 60437 (insured +3.4M, employer -3.5M); the temporary κ to S.3385's employer -2.1M.

| Parameter | Old (session 12) | New (session 14) |
|---|---|---|
| θ (R0) | 0.027 (1.035) | **0.030 (1.035)** |
| β | 1.05e-3 | 1.05e-3 (unchanged) |
| κ permanent | 2.52e-4 | **2.45e-4** |
| κ temporary | 1.07e-4 | **9.75e-5** |

θ rises because M4 removes costly single Medicaid reporters from the credit-eligible pool, which dropped R0 to 1.029 at θ 0.027. κ falls slightly because the fixes change the offer-driven employer loss for a given κ.

**Results** (`fit_offers.R fit`, `validate.R` with `HISIM_OFFERS=1` and `=temp`; enhanced credits vs current law, changes in millions):

| Measure | Permanent (κ 2.45e-4) | CBO 60437 | Temporary (κ 9.75e-5) | CBO S.3385 2028 |
|---|---|---|---|---|
| Insured | +3.41 | +3.4 | +4.04 | +4.0 |
| Marketplace | +6.60 | +6.9 | +5.96 | +6.2 |
| Medicaid/CHIP | **+0.50** | +0.5 | **+0.41** | +0.4 |
| Outside | -0.19 | -0.5 | -0.23 | -0.5 |
| Employer | -3.50 | -3.5 | -2.10 | -2.1 |
| Benchmark premiums | -4.87% | (61734: -7.6%) | -5.57% | -9.0% |
| Base loss ratio R0 | 1.035 | (insurers 1.03) | 1.035 | |

**What it shows:**
1. **The Medicaid miss is closed.** M4 gives +0.50M (60437) and +0.41M (S.3385), against CBO's +0.5M and +0.4M. Insured and employer stay at CBO's. This was the largest remaining coverage miss after the session 11 refit.
2. **Off-exchange improves but stays 0.3M short.** Outside goes from roughly zero to -0.19M (permanent) / -0.23M (temporary), against CBO -0.5M. The base-year version does **not** overshoot, as session 13's O3 counterfactual did: the base-year relabeling plus recalibration moves base outside probability off credit-eligible people first, so the scenario change is the newly-eligible leaving minus the inflow. The residual is the single-risk-pool premium cut refilling outside with unsubsidized buyers above 400% FPL and employer offer-losers (session 13's O1 decomposition: holding outside premiums at base gives -0.61M, so the pass-through is worth about +0.4M). That residual maps one-for-one onto the marketplace shortfall (+6.60 / +5.96 vs CBO +6.9 / +6.2).
3. **The premium gap is unchanged** (-4.87% / -5.57% vs CBO -7.6% / -9.0%): these fixes change *who* is credit-eligible and the outside choice set, not the selection strength that drives the benchmark premium, which remains the step-6 (`spend_scale` / plan-generosity) item.
4. **Base-year marketplace** is 14.56M modeled (was 14.3M), up by the off-marketplace holders relabeled into it; the OEP income-pattern correlation is 0.41.

**Flagged changes in empirical meaning (now the default):**
- 3.86M single Medicaid reporters lose credit eligibility (as family members already do).
- Base-year off-marketplace holders with a credit are relabeled marketplace, so the base outside count falls toward CBO's 3.1M; newly credit-eligible units cannot buy off-exchange.
- θ 0.030 instead of 0.027; κ 2.45e-4 / 9.75e-5 instead of 2.52e-4 / 1.07e-4.
- Projection years (`run_projection.R`) were not rerun after this refit; their session-12 numbers are stale until they are.

**Reversal:** `HISIM_DEFAULTS=p2` restores the session 6-10 default (no fixes); `HISIM_MCD_BAR=0 HISIM_OFF_DOMINANCE=0` turns off just the two fixes on the current defaults. Identity checked bit-identical to 1c6c78a before the refit (`check_defaults_identity.R`, both configs).

## Known issues and what is next

1. **The parameters are placeholders.** These are $\beta$, $\rho$, $\mu$, the uninsured OOP rule, plan designs and tier shares. The responses above depend on them, and the base-year fit does not. The plan is to tune $\beta$ and $\rho$ to CBO's published responses (the enhanced-PTC scores in `references/cost_estimates/`) once families and the premium loop exist.
2. **Annual vs. projected income: partly fixed.** Reporters of subsidized coverage are now eligible at projected income (see Model). Marketplace shifters below 100% of poverty fell from $10,500-$29,300 to $7,800-$15,500. Assigning shifter cells by projected income instead of annual income changes little (enhanced-credit response +1.77M instead of +1.67M), so cells stay on annual income. Of the 1.6M with income outside the range, 0.38M above 400% and 0.18M below 100% still show no credit; they report unsubsidized marketplace coverage.
3. **Shifters are large because the utility counts only financial value, and the data say being uninsured is cheap.** After fitting the uninsured rule to MEPS, shifters got larger, not smaller. Weighted means, old to new rule:

   | Coverage | Old rule | New rule |
   |---|---|---|
   | Employer | $5,800 | $8,150 |
   | Marketplace | $4,850 | $6,480 |
   | Medicaid | $3,100 | $3,790 |

   The uninsured pay about $625 a year in MEPS, so a plan's financial advantage over going uninsured is small, and the observed popularity of coverage has to come from the shifters. CBO's 2019 and 2021 forms hold spending fixed across coverage options, so the extra care insurance buys, and its value, never appear in utility. The shifters absorb it. This fits Finkelstein, Hendren and Luttmer's (2019) finding that low-income people's willingness to pay for coverage, measured financially, is well below its cost.
4. **With exact calibration, policy responses are governed by β (and μ), not by the uninsured rule.** The uninsured rule moved the enhanced-credit response by only 0.04M, because a change in the uninsured alternative mostly shifts each cell's shifter. It matters only through differences between people within a cell. So the lever that matters for scoring is tuning β, ρ and μ against CBO's published responses.
5. **Medicaid shifters are positive.** Take-up after the Medicaid undercount adjustment is high relative to the modeled cost of being uninsured. That is plausible, but it depends on the uninsured OOP rule.
6. **Not yet in the model:** nondependent children's option to join a parent's plan, families (36-alternative GNL), employer offers, the nongroup premium loop, projection years.

## Session 15: cost, held-out scores, transition layer, projection drift, plan generosity

Written by the lead from five agent reports (each has the runs, decisions, files and exact commands): `output/session15_t2_report.md` (cost, 60437), `session15_t3_report.md` (family glitch, premium adjustment methodology, housekeeping), `session15_t4_report.md` (full PTC outlay, transition layer), `session15_t5_report.md` (projection drift), `session15_t6_report.md` (plan generosity). Decisions D20-D24 are in `PROGRESS_PLAN.md` section 6. Verified on the combined tree: `check_defaults_identity.R new` IDENTICAL against `git archive HEAD`, `test_core.R`, `test_generosity.R`, `test_transition.R` pass. All new switches default OFF.

**Cost (60437, base year, permanent offers, 2026 dollars).** Enhanced credits add $49.8B a year on the model's premium path ($44.5B on CBO's -7.6% path) vs CBO's $38.0B ($415B over 2026-2034 / 9, deflated by 1.212). New enrollees 6.6M vs 6.9M; average new credit $6,549 (CBO $5,370 as published; $7,941 model vs $6,163 CBO-scaled); 87% of the increase goes to new enrollees (CBO 89%), 72-75% to under 400% FPL (CBO 69%); entrants 68% under 400% FPL (CBO 50%); fully subsidized 46% (CBO about 30%, denominator unchecked). Decade (projection years, `HISIM_PROJ_PTC_FULL=1`): $598B calendar, $579B fiscal vs CBO 61734's $349.8B deficit and about $434B on a gross-credit proxy; 27-33% high.

**Held-out scores (not refit).** Family glitch fix (58313): nongroup +1.12M (CBO +0.9), uninsured -0.84M (-0.4), employer -0.77M (-0.6), Medicaid/CHIP +0.48M (+0.1); credits +$10.3B a year vs about $4-4.6B. Premium adjustment methodology (61734): insured +0.27M (+0.2), cost $2.5B a year vs $14.4B over 10 years.

**Transition layer** (`R/15_transition.R`, `HISIM_TRANSITION`): S.3385 insured 0.40 / 3.06 / 3.81 / 1.07 vs CBO 0.4 / 3.0 / 4.0 / 1.1 (fitted lambda_c 0.72, lambda_p 0.61); 61734 held out, mean absolute error 0.16M vs static 0.22M. The static model's coverage effect has no premium-decline channel.

**Projection drift** (`HISIM_ESI_SHARE_G`, `HISIM_EMP_REWEIGHT`): the Medicaid constant drives the 2036 uninsured rise (+11.9M Medicaid-only, +3.8M marketplace-only, +10.5M both; CBO +6.8M). Outside-marketplace stays -1.2M vs CBO +1.4M in every variant.

**Plan generosity** (`HISIM_GENEROSITY=1`): does not replace `spend_scale`; R0 is 1.195-1.243 at `spend_scale` 1 and returns to about 1.04 only with eps 0.3, AV_ref 0.90 (V2). V2 at beta 1.05e-3: benchmark -9.0% / -9.5% (CBO -7.6% / -9.0%), insured +2.4M / +3.1M (CBO +3.4 / +4.0). Partial refit. Mechanism: silver CSR load falls 0.917 to 0.763.

**Pattern across all five:** coverage lines up; dollars and premiums do not. The likely common cause is the entrant income mix (68% under 400% FPL vs CBO 50%, credits above 400% about twice CBO's). Not yet tested.

## Session 15b: diagnostics (entrant mix, CSR, glitch and Medicaid, outside sign, 2021 form)

Reports: `output/session15b_t7{a,b,c,d,e}_report.md`; consolidated findings and the replicate-or-fork assessment are in `PROGRESS_PLAN.md` section 0 ("Session 15b"). Headlines: the cost miss is credit size per person (above 400% FPL $5,740 vs CBO's $3,271; entrants older, 2026 prices above CBO's 2024 vintage), not the income mix; the t2 baseline discrepancy ($89.1B vs $100.4B) was the SMk alternatives added to the script; CBO's 60437 Table 3 is consistent with 10 years of cost, so the 9-year division may overstate the model's miss (+42% vs +28%, unresolved); the generosity premium response is a CSR-load artifact (index-rate term -4.2% to -4.8% in every configuration); the glitch cost miss is 2.0x on the steady-state comparator and comes mostly from segment misfit in the family base (a segment-intercept counterfactual gives uninsured -0.33M, nongroup +0.91M vs CBO -0.4 / +0.9); Medicaid +0.47M is pub-flagged children moving from ESI to MCD whenever a family leaves its employer plan; outside-marketplace loss in projection years is unsubsidized price response, with no mechanism moving marketplace losers into outside plans; the 2021 form still gives a smaller employer decline and premium response than the 2019 form, so the 2019 form stays default.

## Session 15c: comparator, price vintage, family segment, consistent CSR rule

Reports: `output/session15c_t8{a,b,c,d}_report.md`; consolidated results and decisions D25-D27 are in `PROGRESS_PLAN.md` section 0 ("Session 15c"). New opt-in switches (all default OFF; defaults identical to the committed code, verified): `HISIM_FAM_SEGMENT` (exposed-segment intercepts), `HISIM_FAM_MCDKEEP` (does not converge; do not use), `HISIM_GEN_FORM=csr` with `HISIM_GEN_CSR_IDF` (federal induced-utilization factors by plan AV), `HISIM_PREM_SCALE` (premium-level counterfactual, analysis script only). Headlines: CBO's 60437 Table 3 is annual averages over a ten-year window (cost = count x average x 10); the cost miss against CBO is 31% (/9) or 45% (/10) and the average-credit overshoot is 48% either way; premiums at 0.85-0.90 of 2026 levels (CBO's 2024-vintage level) cut the average-credit ratio to 1.23-1.31 and the cost ratio to 1.02-1.11 (/9) but mainly by removing above-400% entrants, with the loss ratio unrefit; the segment calibration pulls the glitch response toward CBO (uninsured -0.30M, nongroup +1.01M, cost $6.5B) but worsens the fitted enhanced-credit scores; the consistent CSR rule leaves the base loss ratio at 1.17 at `spend_scale` 1 (no theta solution) and moves the premium response about 1 point toward CBO, so `spend_scale` stays.

## Session 15d: joint refit of config A (vintage-scaled premiums and spending, segment calibration ON)

Report: `output/session15d_t9_report.md`; protocol (D28) and decision D29 in `PROGRESS_PLAN.md` section 0. Scripts: `analysis/t9_*` (an analysis prelude scales the benchmark premium and every held-out analysis runs the unchanged original script; `. analysis/t9_cfgA.sh 0.89` sets the environment). Fitted: theta 0.0528, beta 1.085e-3, permanent kappa 2.304e-4, temporary kappa 5.173e-5 at premium scale 0.89 and spend scale 0.7909, R0 1.0352, insured +3.40M, employer -3.50M / -2.10M. Held out: total cost 1.03x CBO at /9 (1.15x at /10), average credit 1.25x, benchmark response -7.05% / -7.84%, glitch uninsured -0.29M / nongroup +0.93M / cost $5.1B, OEP correlation 0.41 / 0.51. Worse or missing: marketplace about 0.5M short, outside marketplace now +0.02 to +0.07M (CBO -0.5M), glitch employer -1.0M (CBO -0.6M), entrant mix unchanged (4.6M vs 3.4M under 400% FPL, 1.7M vs 3.5M above), projection-year benchmark response overshoots. Not a default change.

## NewPath Phase 1: explicit configuration and the complete PTC figure (2026-11-28)

**Configuration is explicit now.** `cm_params(preset = c("s14", "p2"), ...)` in `R/00_params.R` is the only constructor. `s14` is the Session 14 configuration (the v0.9 anchor; it was called "s11" in the code before), `p2` the session 6-10 default. `...` are named overrides, validated against the field names: an unknown name is an error. `cm_params()` reads no environment variable. New fields: `pov_scale` (poverty guidelines relative to income, passed through `prm` by `proj_build()`, replacing `options(hisim.pov_scale)`), `prem_scale` (benchmark premium level, applied in exactly one place, `person_benchmark()`, to `pe_slcsp_tu`: state base premium, singles' own benchmark and families' base premium scale together; worker contributions, designs and claims do not; replaces the masked `readRDS()` of `t9_prelude.R`), `proj_parts`, `emp_reweight`, `esi_share_g` (projection switches, were `HISIM_PROJ_PARTS`, `HISIM_EMP_REWEIGHT`, `HISIM_ESI_SHARE_G`), `plan_data_dir`, `wealth_file`. `fam_mcd_keep` (`HISIM_FAM_MCDKEEP`) is pruned: it never converged (t8c).

**Legacy shim.** The older analysis and validation scripts still set `HISIM_*` in the shell. They now call `cm_params_from_env()` and `cm_base_file_from_env(root)`, the only code in `choice_model/R/` that reads the environment; they map each variable to the equivalent override (checked field by field against the old constructor in `tests/test_params.R`). `HISIM_PREM_SCALE` is deliberately not mapped (`t8b_prem_scale.R` scales the person file itself). New work should call `cm_params(preset, ...)` and record the call.

**`run_projection.R`** takes explicit options instead of environment variables: `--align=`, `--parts=`, `--fixprem`, `--preset=`, `--set=name=value,...` (cm_params overrides; e.g. config A is `--set=prem_scale=0.89,spend_scale=0.7909,fam_segment=TRUE,un_debt_theta=0.0528,beta=1.085e-3`).

**CHANGE IN MEANING: the headline PTC figure is `proj_ptc_full()`.** `run_projection.R` now always writes `ptc_full_outlay_nominal_b`, `ptc_full_outlay_2026inc_b` (baseline) and `d_ptc_full_nominal_b`, `d_ptc_full_2026inc_b` (policy minus baseline). It includes the worker-ESI plus marketplace alternatives (SM1*, SM2*) and the offer-dropped states. The base-year enhanced-credit change moves from about $37.0B (`proj_ptc()`) to about $49.8B. `proj_ptc()` is still computed and written under `ptc_ownmkt_only_outlay_*_b` and `d_ptc_ownmkt_only_nominal_b`: own-marketplace-alternatives only, excludes SM1/SM2 and offer-dropped states. Projection CSVs written before this change carry that figure as `ptc_outlay_nominal_b` / `d_ptc_nominal_b`; the summary scripts (`projection_report.R`, `t2_cost_match.R proj`, `t8b_prem_scale.R proj`, `t4_transition.R`) read both and say which one they use.

**`t9_prelude.R` is retired** (moved with the `t9_*` wrappers to `analysis/archive/`, header notes inside). No script masks `readRDS()` or `source()`; `tests/test_params.R` checks this statically.

## NewPath Phase 2: scenario state decoupled from the base calibration (2026-11-28)

Design and decisions: `output/p2_design.md`, `output/p2_consensus_2026-11-28.md`. Code: `R/16_scenario.R`; tests: `tests/test_scenario_state.R`; calibrated shifter printout: `analysis/p2_print_deltas.R` -> `output/p2_deltas.csv` (no scenario is run).

- `calibrate_baseline(p_base, prm, sched_base)` returns an immutable `base_cal` (singles and family base states, `R0`, silver components `b0`, holders, base evaluation and credit outlays, donor-cell maps, held-constant counts).
- `build_scenario_state(base_cal, elig_modifier, shifter_rule, alpha_rule)` rebuilds the eligibility-dependent objects. `elig_modifier(p)` edits `medicaid_chip_elig_hisim`, `medicaid_chip_elig_rules` (never TRUE where `_hisim` is FALSE), `lawful_present`, `ptc_barred`; rows, `pid`, `hiu_id` and held-constant membership must not change. No eligibility change = the base objects by reference (bit-identical). Family moments, claims, type counts and the shifter matrix are recomputed only for HIUs whose structure changed (row replacement; equal to a full rebuild at tolerance 0); `ptc_barred`-only HIUs rerun `fm_ptc_eligibility()` only.
- Observed-alternative forcing is gated on scenario eligibility (singles: `no_force_mcd` / `no_force_mkt` columns in `cm_availability()`; families: `F$force` via `fm_force_index()` in `eval_both()` / `eo_f_eval()`); `fm_observed_alt()` is never re-run. Counts of forced and forced-over-budget choices are returned in the diagnostics.
- `score_policy(base_cal, scenario_spec)`: coverage (annual MAGI fpl bands primary, `fpl_cell` secondary; `unit_set` all / changed_only / unchanged_spillover; modeled population only, held-constant counts returned), premiums, offer response (base offer values come from the base state), complete and own-marketplace-only PTC, diagnostics. The premium loop is anchored on `base_cal$R0`, `b0`, base factors.
- Rules (spec fields): `shifter_rule` `base_cell` (headline), `neutral`, `donor_cell` (MKT and OFF shifters of displaced members only, never ESI); `alpha_rule` `base` or `scenario` (fallback to base where undefined). The shared singles credit rule is `cm_single_ptc_base_elig()` (reads `ptc_barred`).

## Phase 3 switches as modifier functions (2026-11-28)

`R/17_switches.R`; design `output/p3_switch_design.md`, decisions D42; tests `tests/test_switches.R` (hand-built tables and structural counts of affected people; no coverage outcome). A modifier is `function(p) -> p` for `score_policy(elig_modifier = )`; each carries `describe(p)` (`p3_switch_describe()`: counts of affected people, the state list, held-constant Medicaid+ESI dual adults).
- `p3_switch_a(states = "all_expansion", target_adult_share = NULL, seed, include_reporters_only = FALSE)`: removes `medicaid_chip_elig_rules` and `_hisim` for expansion adults (`pe_medicaid_eligible` and `pe_medicaid_category == "ADULT"`) in the state set. Default set: the 41 jurisdictions with expansion-group adults in the file, Wisconsin excluded. Reporters-only adults are untouched unless the flag is on (a stated bound). `target_adult_share` (diagnostic, e.g. 0.35) shuffles the states with a fixed seed and takes them until the cumulative weighted expansion-adult mass is closest to that share of the total.
- `p3_switch_b(states = "all_adult_group", procedural_ratio = 1, seed, ...)`: PolicyEngine's applicable adults who fail an observable activity screen (80 hours a month or 80 x $7.25 a month; `A_USLHRS` -4 is "hours vary", never zero hours; disability, Medicare and parent-of-a-child-13-or-under exemptions) are the non-compliers; `procedural_ratio = 1` adds an equal weighted mass drawn at random (fixed seed) from the compliant or exempt applicable adults, `0` is the screen-only diagnostic. Denied people lose eligibility and get `ptc_barred = TRUE` (PTC and CSR only; unsubsidized purchase stays open, an assumption pending the statute check). The headcount is not scaled to CBO.
- `p3_compose()` applies several modifiers (state sets must be disjoint).
