# HISIM2 household choice module

How health insurance units (HIUs) choose coverage in HISIM2, written so it can be implemented in R. Built from CBO's April 2019 code release and the 2019 and 2021 slide decks.

**Sources** (all in `references/`):
- `code_releases/extracted/2019-04/`: six SAS segments, variable dictionaries, and *How Code Segments Published in April 2019 Are Used in HISIM2* (`how_code_segments_used.pdf`, cited below as "guide").
- `model_docs/55097_HISIM2_slide_deck_2019-04.pdf` (cited as "2019 deck", slide numbers as printed).
- `model_docs/57205_HISIM2_deck_2021-07.pdf` (cited as "2021 deck").

Code references are `file:line` in the 2019 release. "Inferred" marks anything not read directly from code or CBO text.

**The key fact up front:** the released code implements the 2019 specification. CBO's 2021 deck describes a materially different utility function (Section 9). A replica of CBO's current model should follow the 2021 functional form while using the 2019 code for structure: units, choice sets, nesting, cost-sharing mechanics, and aggregation.

---

## 1. Where the module sits

HISIM2 has four routines (guide p. 2): data preparation, calibration, simulation, and output. All six released segments belong to the simulation routine, which runs in this order (guide p. 3):

1. Read person-level prepared data; build HIU-level records.
2. Set parameters (some calibrated, some from the literature).
3. For each projection year:
   a. Simulate firms' offers (employer module, `02_employer_offers.md`).
   b. Merge offers onto HIUs and set up markets: `prep_for_simulated_hiu_file.sas`.
   c. Simulate HIU choices: multiperson HIUs first (`simulate_multi_person_HIUs.sas`), then single-person HIUs (`simulate_single_person_HIUs.sas`), then count held-constant people (`simulate_HIUs_cvrg_held_const.sas`). Utility pieces come from `calc_U_*` macros, two of which are released.
   d. Balance insurer costs and revenue in the nongroup market to set premiums. **Not released.**
4. Reshape to person level and tabulate enrollment.

## 2. Decision units

**HIU.** A single person is their own HIU. Otherwise an HIU is the set of people who could be covered by one family plan if an employer offered it (2019 deck slide 13). Member types (`hiu_member_type`): 1 = unmarried head, 2 = one of a married couple, 3 = dependent child (dictionary).

**Limits built into the code.**
- At most three ESI offers per HIU; a fourth or later worker is ignored (`worker_ignored`, `prep_for_simulated_hiu_file.sas:94-104`; `simulate_multi_person_HIUs.sas`, `p_index{3}`).
- Heads with a single-coverage offer are assumed to also have a family offer (`simulate_multi_person_HIUs.sas` comment at the `p_index` block; `prep_for_simulated_hiu_file.sas:123-150`). Dependent children with their own offer get single only.
- HIU income is capped at $500,000 to keep exponentials finite: `hiuinc = min(DISP_INC, 500000)` (`prep_for_simulated_hiu_file.sas:364`).

**Nondependent children (ages 19-26).** They can stay on a parent's ESI family plan or act alone. Each appears twice: once inside the parents' multiperson HIU and once as a single-person HIU. The single-person copy's weight is multiplied by `wgt_adj` = 1 minus the probability of being on the parents' family plan (`simulate_single_person_HIUs.sas:80-94`; `prep_for_simulated_hiu_file.sas:365-374`). This is why multiperson HIUs are simulated first.

**Primary marketplace unit.** Within an HIU, members other than nondependent children form the primary marketplace unit (`market_ID_primary = 1`); nondependent children get values above 1 (`prep_for_simulated_hiu_file.sas:377-394`).

**People held constant.** These keep their base-year coverage and are excluded from choice (guide pp. 5-6; `simulate_HIUs_cvrg_held_const.sas`):
- Medicare enrollees without an ESI offer; dual Medicare-Medicaid enrollees; Medicare enrollees under 65;
- foster children with Medicaid; people Medicaid-eligible through disability;
- military and veterans' coverage; other coverage (student plans, IHS, foreign);
- COBRA policyholders or dependents; adults with both Medicaid and ESI;
- ESI dependents living outside the policyholder's home.

After removing them, an HIU is routed by remaining size: 0 → `hiu_size_0`, 1 → `hiu_size_1`, 2+ → `hiu_size_2p` (`prep_for_simulated_hiu_file.sas:488-490`).

## 3. Choice sets

**Single-person HIUs: 10 alternatives, nested logit** (guide Table 2):

| # | Alternative | Nest |
|---|---|---|
| 1 | Uninsured | Uninsured |
| 2 | Medicare (only if eligible, 65+, with an ESI offer) | Public |
| 3 | Medicaid | Public |
| 4 | ESI single | ESI |
| 5-7 | Marketplace bronze, silver, gold | Nongroup in marketplace |
| 8-10 | Off-marketplace bronze, silver, gold | Nongroup outside marketplace |

CHIP is not an option for a single-person HIU because a child cannot be their own HIU (2019 deck slide 17).

**Multiperson HIUs: 36 alternatives, generalized nested logit** (guide Table 1). In the code they are named as follows (`simulate_multi_person_HIUs.sas`, `%exp_f` calls):

| Code name | What it means | Count |
|---|---|---|
| `ESI_F_1`, `ESI_F_2` | Everyone on head 1's (or head 2's) family plan | 2 |
| `ESI_Fpo_1`, `ESI_Fpo_2` | Family plan, members eligible for Medicaid/CHIP take public coverage | 2 |
| `ESI_FpCD_1`, `ESI_FpCD_2` | Family plan, eligible children also enrolled in Medicaid (double coverage) | 2 |
| `ESI_S_k_x` | Single-coverage offers taken up by subset x of the HIU's k offers; everyone else uninsured | 11 |
| `ESI_Spo_k_x` | Same, but non-takers eligible for public coverage take it | 11 |
| `onB_F`, `onS_F`, `onG_F` | Marketplace family coverage by tier; public-eligible take public; people not lawfully present uninsured | 3 |
| `offB_F`, `offS_F`, `offG_F` | Same outside the marketplace | 3 |
| `public_HIU2p` | Public coverage for the eligible, rest uninsured | 1 |
| `UN` | Everyone uninsured | 1 |

For `ESI_S` and `ESI_Spo`, `k` is the number of offers and `x` lists whose offers are taken: 1 offer gives {1}; 2 give {1, 2, 12}; 3 give {1, 2, 3, 12, 13, 23, 123}, so 1 + 3 + 7 = 11.

**When an alternative is unavailable.** An HIU cannot choose an alternative if any of these hold:
- its utility is never computed, because the HIU is ineligible;
- the post-tax premium for the HIU's own contribution is at least `budget_constraint_frac` times disposable income (`calc_U_nongroup_hiu1.sas:446-452`; `calc_U_ESI_Fpo_hiu2p.sas:511-513`);
- for `ESI_Fpo` and `ESI_FpCD`, unless some, but not all, members of the primary unit are Medicaid/CHIP-eligible: `split_decision_hiu = 1` only when `0 < N_medicaid_CHIP_elig < HIU_size_primary` (`prep_for_simulated_hiu_file.sas:446-448`). (Corrected 2026-11-25; an earlier version of this line misstated the condition.)

Missing utilities are excluded from the exponentials. SAS `sum()` treats missing as zero.

## 4. Utility (2019 code)

For HIU $i$ and alternative $n$ (2019 deck slides 18-19, 25):

$$
U_{in} = \beta \, V_{in} + \varepsilon_{in}, \qquad
V_{in} = y_i - C_{in} - E[H_{in}] - \tfrac{1}{2}\rho\,\mathrm{Var}(H_{in}) + \delta_{in}
$$

- $\beta$ is `beta_hiu1` for single-person HIUs and `beta_hiu2p` for multiperson ones.
- The code divides by a constant before exponentiating: `exp(beta_hiu1*U/&DIV_HIU1.)`, capped at `exp(709)` (`simulate_single_person_HIUs.sas:146-151`). So the effective scale is $\beta/\text{DIV}$.

The components as coded:

**Income $y_i$.** `hiuinc` is disposable income capped at $500,000. How `DISP_INC` is built is not released; the data paper says the CPS is supplemented with tax calculations.

**Cost $C_{in}$.** The post-tax premium for the alternative:
- ESI: the employee's after-tax contribution (`esi_ee_f_prem_<TYP>_post` for family, `esi_ee_s_prem_<TYP>_post` for single), built by the unreleased `%calc_post_tax_ESI_prem`;
- marketplace: premium net of the premium tax credit (`prem_onmarket_posttax_<tier>`);
- off-marketplace: `prem_offmarket_posttax_<tier>`.

The individual mandate penalty enters for alternatives that leave people uninsured (`IM_HIU1`, `IM_HIU2p_*` in the dictionary).

**Expected out-of-pocket spending $E[H_{in}]$.** Each person has a discrete distribution over **16 health states**, $j = 1..16$, with probabilities `PROB<p>[j]` and spending levels `SPEND<p>[j]` imputed in data preparation. Out-of-pocket spending in state $j$ uses the plan's cost-sharing function. For a plan with deductible $D$, pre-deductible cost-sharing rate $c_0$, post-deductible coinsurance $c_1$, and out-of-pocket maximum $M$ (`calc_U_nongroup_hiu1.sas:123-161`):

$$
\mathrm{OOP}(s) = \begin{cases}
c_0\, s & s \le D/c_0 \\
\min\{D + (s - D/c_0)\,c_1,\ M\} & s > D/c_0
\end{cases}
\quad (c_0 > 0)
$$

When $c_0 = 0$, the kink is at $D$: $\mathrm{OOP}(s) = 0$ for $s \le D$ and $\min\{D + (s-D)c_1, M\}$ above. That produces a jump of size $D$ at the deductible (as coded). Plan-type adjustments:
- **HMO:** spending is first multiplied by `(1 - HMO_mgmt_fact)`, a managed-care discount (`calc_U_ESI_Fpo_hiu2p.sas`, HMO branches).
- **HDHP:** the employer HSA contribution is subtracted, floored at zero.
- **Medicaid/CHIP:** $\mathrm{OOP} = \text{MCD\_pct} \times s$ (`&MCD_pct.`).
- **Marketplace silver with cost-sharing reductions:** CSRs enter as a lump-sum reduction, $\max(E[\mathrm{OOP}] - \text{CS\_VALUE}, 0)$, and likewise state by state in the variance (`calc_U_nongroup_hiu1.sas:203-204, 447`).
- **Nongroup:** plan parameters are identical in and outside the marketplace for a given state and tier (comment at `calc_U_nongroup_hiu1.sas:114-117`).

For multiperson HIUs on a family plan, the cost-sharing function is applied to an HIU-level spending distribution (`prob_hlth_hiu`, `spend_hlth_hiu`) built by `%estimate_HIU_HS_probs`, which is **not released**. How 16-state individual distributions are combined into one 16-state family distribution is unknown (inferred: some binning of a convolution).

**Risk $\tfrac12 \rho\,\mathrm{Var}(H_{in})$.** The variance is computed over the same 16 states. $\rho$ is `&RA_param.`, a CARA coefficient. The 2019 deck (slide 21) says the uninsured alternative uses a smaller $\rho$, and that uninsured out-of-pocket spending is capped at a value rising with income. Both live in the unreleased `%calc_U_uninsured_hiu1`.

**Shifters $\delta_{in}$** (alternative-specific constants). These are additive dollar terms.

*Single-person, marketplace.* Subsidized enrollees get a cell-specific shifter plus a network-breadth term (`calc_U_nongroup_hiu1.sas:459-504`):

| Tier | Cells (FPL is HIU MAGI as a multiple of poverty) |
|---|---|
| Bronze | <0.7; 0.7-2.5; 2.5-4; >4 |
| Silver | <0.7; 0.7-1.38 × age (≤30, 31-50, 51+); 1.38-2.5 × same ages; 2.5-4; >4. Extra age terms `nb_lt30`, `nb_30to50`, `nb_50p` in the 0.7-2.5 cells |
| Gold | <0.7; 0.7-4; >4 |

Unsubsidized marketplace enrollees get one shifter per tier, plus `network_breadth_<tier>_ns`. Off-marketplace plans get one shifter per tier, plus `network_breadth_offmarket`.

*Multiperson.* The HIU shifter is the sum of member shifters by the coverage each member gets under the alternative (2019 deck slide 25; `calc_U_ESI_Fpo_hiu2p.sas`, end of the HIU branch):

$$
\delta_{in} = \sum_{\text{types } t} N_{t}(n)\,\delta_t
$$

$N_t(n)$ is the unweighted count of members of type $t$, and the types are:
- ESI family by plan type: PPO, HMO, HDHP;
- nondependent child on a family plan;
- Medicaid previously-eligible child; Medicaid previously-eligible adult; Medicaid newly eligible (ACA expansion) adult;
- CHIP.

The shifter values themselves are read from an input sheet (`%set_U_params_hiu1/2p(set_input_sheet=yes)`, `prep_for_simulated_hiu_file.sas:480-481`).

## 5. Choice probabilities

**Single-person HIUs: nested logit** (`simulate_single_person_HIUs.sas:160-288`). Write $x_n = \exp(\beta U_n/\text{DIV})$ and nest dissimilarity $\mu_m$:

$$
S_m = \sum_{n \in m} x_n^{1/\mu_m}, \qquad
P(m) = \frac{S_m^{\mu_m}}{\sum_{m'} S_{m'}^{\mu_{m'}}}, \qquad
P(n \mid m) = \frac{x_n^{1/\mu_m}}{S_m}
$$

The uninsured alternative is its own nest and enters the denominator as $x_{UN}$. There are four dissimilarity parameters: `mu_esi`, `mu_onmarket`, `mu_offmarket`, `mu_public`.

**Multiperson HIUs: generalized nested logit** (Wen and Koppelman 2001; `simulate_multi_person_HIUs.sas:188-650`). With allocation parameters $\alpha_{nm}$:

$$
S_m = \sum_{n} (\alpha_{nm} x_n)^{1/\mu_m}, \qquad
P_n = \sum_m \frac{S_m^{\mu_m}}{\sum_{m'} S_{m'}^{\mu_{m'}}} \cdot \frac{(\alpha_{nm} x_n)^{1/\mu_m}}{S_m}
$$

The code computes each nest's probability, then each alternative's within-nest share, then sums over nests (lines 489-650). This matches the 2021 deck's formula (slide 31). The allocations as coded:

| Alternative group | ESI | Marketplace | Off-marketplace | Public | Uninsured |
|---|---|---|---|---|---|
| `ESI_F` | 1 | | | | |
| `ESI_Fpo` | `alpha_ESI_Fpo_ESI` | | | `alpha_ESI_Fpo_public` | |
| `ESI_FpCD` | `alpha_ESI_FpCD_ESI` | | | `alpha_ESI_FpCD_public` | |
| `ESI_S` | `alpha_ESI_S_ESI` | | | | `alpha_ESI_S_UN` |
| `ESI_Spo` | `alpha_ESI_Spo_ESI` | | | `alpha_ESI_Spo_public` | `alpha_ESI_Spo_UN` |
| marketplace tiers | | `alpha_onmarket_onmarket` | | `alpha_onmarket_F_public` | `alpha_onmarket_F_UN` |
| off-marketplace tiers | | | `alpha_onmarket_onmarket` (reused) | `alpha_onmarket_F_public` | `alpha_onmarket_F_UN` |
| `public_HIU2p` | | | | `alpha_public_public` | `alpha_public_UN` |
| `UN` | | | | | 1 |

The off-marketplace tiers deliberately reuse the marketplace allocations (comment at lines 289-300). In the code the $\alpha$ values are global macro constants, the same for every HIU. The guide (p. 4) says CBO sets them from "the fraction of people eligible to take up each coverage type ... within an alternative"; the 2021 deck (slide 32) says they match the fraction of individuals in the data covered by each source. Whether the constants are those fractions computed once for the whole population, or something more granular, is not shown. The usual GNL normalization, $\sum_m \alpha_{nm} = 1$ for each alternative, is not enforced in the released code.

## 6. From probabilities to enrollment

Enrollment in coverage type $t$ is the choice probability times the weighted count of members who would get type $t$ under that alternative (`Nw_*` variables). For example, `cvrg_ESI_S_PPO_hiu1 = P_ESI_nstESI * Nw_ESI_PPO_HIU1` (`simulate_single_person_HIUs.sas:297-346`; multiperson equivalents at `simulate_multi_person_HIUs.sas:653-795`). Marketplace enrollment is split into subsidized and unsubsidized with `GET_SUB` (premium tax credit greater than zero). Medicaid is split three ways: previously eligible children, previously eligible adults, and newly eligible adults. Held-constant people are added from their base-year coverage.

## 7. Policy and market outputs computed alongside choice

- **Expected individual mandate penalty:** sum over alternatives of $P_n \times$ penalty (`simulate_single_person_HIUs.sas:376-377`).
- **Expected premium tax credit:** $\sum_{\text{tier}} P_{\text{tier}} \min(\text{subsidy}, \text{premium}_{\text{tier}})$ (line 390).
- **Excise ("Cadillac") tax** on ESI premiums above a threshold (lines 397-405).
- **Insurer cost and revenue for each marketplace and off-marketplace tier:**
  - expected insurer spending = (expected total spending − expected OOP) × $P$ × weight;
  - expected premium revenue = premium × $P$ × weight;
  - CSR payments = weight × `CS_VALUE` × $P_{\text{silver}}$ (lines 425-501).

  These feed the unreleased premium-balancing step that sets nongroup premiums each year.

## 8. Calibration

- **Shifters ($\delta$, the alternative-specific constants)** are chosen to minimize the distance between predicted and target coverage by insurance type, age, and income. CBO's example target is people under 30 in multiperson HIUs at 138-250% of poverty enrolled in subsidized marketplace silver (2019 deck slide 27; 2021 deck slide 33). Predicted coverage is choice probability times sample weight.
- **Scaling factors ($\beta$):**
  - *2019:* estimated by minimizing squared differences between the predicted and base-data number of insured people in each HIU (2019 deck slide 28).
  - *2021:* set exogenously "to produce responses to changes in health insurance premiums that are consistent with available evidence" (2021 deck slide 32).
- **Set from the literature, not estimated:** $\rho$, $\mu$, and $\alpha$ (2019 deck slide 26; 2021 deck slide 32).
- **Target sources** (2019 deck slide 29):
  - ESI: MEPS-IC, MEPS-HC, OPM;
  - nongroup: CMS medical loss ratio data, CMS effectuated enrollment, HealthCare.gov, MEPS-HC, Covered California, New York State of Health;
  - uninsured: MEPS-HC and NHIS;
  - Medicaid and CHIP: CMS-64, MSIS, MAX, SEDS.

**No parameter values are published.** The macro-variable dictionary names and describes every parameter (`hisim_dictionary_macrovars.csv`) but gives no values.

## 9. How the 2021 specification differs

| Element | 2019 (released code) | 2021 deck |
|---|---|---|
| Value function | Linear in income with a CARA mean-variance penalty: $y - C - E[H] - \frac12\rho\mathrm{Var}(H) + \delta$ | Expected log utility over health states (slides 23, 30): $\sum_s p(s)\ln\big(Y^G - \tau - \text{prem} - k^\pi\pi - \mathrm{OOP}(s) - \theta(w)\,\text{debt}(s)\big)$ |
| Health states | 16 | 14 (slide 21) |
| Income concept | Disposable income | Gross income minus total tax burden, shown separately |
| Mandate penalty | Full dollar value in $C$ | Scaled by $k_i^\pi < 1$, a random coefficient across HIUs (slide 23) |
| Uninsured | OOP capped at a value rising with income; lower $\rho$ | Spending scaled down for lower-income people (charity care); OOP capped by income and wealth; separate bad-debt cost $\theta(w)\,\text{debt}$ rising with wealth (slides 25-26) |
| Wealth | Not used | Used in the OOP cap and $\theta(w)$; wealth is imputed onto the CPS |
| Multiperson OOP | 16-state HIU-level distribution from an unreleased macro | Product of members' state probabilities over all state combinations, with cost-sharing applied to total spending of members on the same policy (slide 30). Independence across members is implied (inferred). |
| $\beta$ | Estimated | Set exogenously |

The choice sets, nests, GNL formula, shifter structure, and cell definitions appear unchanged in the 2021 deck (slides 19-20, 27-28, 31-33).

## 10. Apparent problems in the released code

These are read from the published files. CBO's production code may differ, since the segments were prepared for publication.

1. **Gold expected OOP uses the bronze array.** `calc_U_nongroup_hiu1.sas:170`: `e_oop_spend_onG_hiu1 = sum(of e_oop_spend_onB_hlth[*]);`. Gold's expected OOP equals bronze's, which makes gold look worse than it is. The gold variance is then computed around the bronze mean (lines 213-216, 254-257).
2. **The OOP formula differs between the utility and insurer-cost code.** For $c_0 > 0$, `calc_U_nongroup_hiu1.sas:124-125` uses $s - D/c_0$ above the kink, which is continuous. `simulate_single_person_HIUs.sas:443-449` uses $s - D$, which jumps by $D(1/c_0 - 1)c_1$. When $c_0 = 1$ they agree.
3. **Undefined variables in the employer-perspective branch.**
   - `calc_U_nongroup_hiu1.sas:300, 313` reference `v_oop_spend_g_offmarket_hiu1`, which is never created.
   - Line 297 references `v_oop_spend_onS_hiu1_&TYP.`; the variable created is `v_oop_spend_onS_<typ>_hiu1` (lines 274-276).

   SAS treats undefined variables as missing. Inside `sum()` (lines 297, 300, 313) a missing value is skipped, so the risk term drops out for those cases. At line 317 the term is outside `sum()`, so the off-marketplace gold utility becomes missing and that alternative silently disappears. Both happen only in the branch where firms evaluate workers' willingness to pay.
4. **Jump at the deductible when $c_0 = 0$.** See Section 4. This may be intended: services below the deductible are free, and the deductible is then owed in full. It is as coded either way.

## 11. Not released

**Macros called but not included:**
- **Setup and parameters:** `%Set_Arrays`, `%Ignored_Individuals`, `%ignore_nondep_children_constant`, `%initialize_array_0`, `%initialize_n_to_0`, `%set_U_params_hiu1`, `%set_U_params_hiu2p`, `%carry_over_nongroup_prem_factor`.
- **Policy rules:** `%calc_post_tax_ESI_prem`, `%set_up_public_insurance_elig`, `%set_up_nongroup_markets`, `%adjust_csr_value`, `%set_up_individual_mandate`.
- **Single-person utilities:** `%calc_U_ESI_S_hiu1`, `%calc_U_public_hiu1`, `%calc_U_uninsured_hiu1`.
- **Multiperson utilities:** `%calc_U_nongroup_hiu2p`, `%calc_U_ESI_F_hiu2p`, `%calc_U_ESI_FpCD_hiu2p`, `%calc_U_ESI_S_hiu2p`, `%calc_U_ESI_Spo_hiu2p`.
- **Health spending:** `%estimate_HIU_HS_probs`.

**Whole routines:** data preparation, calibration, the nongroup premium-balancing loop, output tabulation, and projection of the base file to later years.

**All parameter values:** $\beta$, DIV, $\rho$, $\mu$, $\alpha$, every shifter, network-breadth terms, `budget_constraint_frac`, `MCD_pct`, HMO management factors, HSA contributions, plan cost-sharing parameters by state and tier, and mandate and excise parameters.

## 12. Implementation notes for an R replica

- **Representation.** Store HIUs long, one row per HIU × alternative, with a list-column or side table of member assignments. The 36 multiperson alternatives are a fixed template; eligibility masks rows out.
- **Out-of-pocket function.** Implement one vectorized function `oop(spend, D, c0, c1, M, hmo_factor = 0, hsa = 0)` and use it everywhere, so problem 2 in Section 10 cannot recur. Keep a switch that reproduces CBO's as-coded behavior for replication tests.
- **GNL.** Implement it as a general function of a utility matrix, an allocation matrix, and a $\mu$ vector, and test it against the nested logit special case (all $\alpha \in \{0, 1\}$).
- **Choice of functional form.** Expected log utility (2021) is the target. Use the 2019 linear form as a first working version, since the released code can then serve as a unit test.
- **Parameters.** Without CBO's values, calibrate the shifters to the targets in `targets/`. Set $\beta$ and $\mu$ from the literature, then tune them to reproduce CBO's published policy responses (indirect inference, see the project page).
  - **Superseded (PROMPT v0.2, December 2026).** The indirect-inference step above was the v0.1 approach and is no longer used: no PROMPT behavioral parameter is tuned to a CBO score. PROMPT sets β(age) and the employer offer slopes from published estimates matched in their own estimand and in 2026 dollars, and uses CBO only as a comparison. See `docs/calibration_and_evidence.md`.
