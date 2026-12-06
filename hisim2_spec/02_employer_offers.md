# HISIM2 module 02: employer offer decisions (May 2020 code release)

Specification of CBO's firm offer module, written from the May 2020 SAS code segments and the accompanying documentation, for an R implementation.

**Sources read**

| Short name | File |
|---|---|
| run | `references/code_releases/extracted/2020-05/code_segments/run_employer_behavior.sas` (180 lines) |
| calc | `.../code_segments/calc_employer_wtp_taxbenefit.sas` (504 lines) |
| sim | `.../code_segments/sim_employer_offers.sas` (301 lines) |
| dm | `.../code_segments/list_vars_decision_maker.sas` (129 lines) |
| sf | `.../code_segments/list_vars_synthetic_firm.sas` (712 lines) |
| keep | `.../code_segments/keep_ind_vars_about_wtp.sas` (35 lines) |
| Overview | `.../docs/Overview_of_HISIM2_code.pdf` (May 2020, 5 pp.) |
| VarPDF / MacroPDF | `.../docs/HISIM2_variable_descriptions.pdf`, `.../docs/HISIM2_macro_variable_descriptions.pdf` |
| Deck 2020 | `references/model_docs/56303_firms_behavior_deck_2020-04.pdf` (slides cited by printed slide number) |
| WP 2021 | `references/model_docs/57431_synthetic_firms_WP2021-15.pdf` |
| WP 2019 | `references/model_docs/55087_HISIM2_data_sources_WP2019.pdf` (context only) |
| Deck 2021 | `references/model_docs/57205_HISIM2_deck_2021-07.pdf` (context only) |

Code citations are `file:line` using the short names above. "Inferred" marks anything not stated in the code or documents.

**Vintage.** The code accompanies the April 2020 deck, which describes CBO's baseline as of March 6, 2020: base year 2017, 2018 CPS (earnings and age for calendar 2017), projections through 2030 (Deck 2020 slide 6; Overview p. 2 to 3). WP 2021 describes a later, improved synthetic-firm method that adds marital status and health care spending to coworker selection ("Since the publication of that slide deck, CBO has improved its approach", WP 2021 abstract). For replicating the 2020 code, the 2020 deck's description of firm construction is the matching one; WP 2021 is the more detailed but newer method.

---

## 1. Purpose and where the module runs

The module decides, for each synthetic firm and each year, whether the firm offers employment-based insurance (ESI) and, if so, which of seven plan-type combinations it offers. Firms "make decisions by maximizing an objective function that depends on their employees' willingness to pay for health insurance, the tax benefit of offering employment-based insurance, the switching costs incurred by altering offer decisions from the previous year, and unobserved firm preferences. Firm decisions are deterministic." (Deck 2020 slide 3.)

### Call structure

`%run_employer_behavior(routine =, shock =)` is the shell (run:42-180). `routine` is `preparation`, `calibration`, or `simulation`; `shock` is `none` or `taxprice` (run:45-50, the macro aborts otherwise).

| Routine | Calls, in order (run lines) | What it produces |
|---|---|---|
| preparation | `%set_up_hiu_level(run_diagnostics = yes)`, `%calc_u_hiu2p` (75-76); `%calc_employer_wtp_taxbenefit(calibration = yes, firm_plan_assignment = yes, simulation = no)` (81-83); `%process_employer_values` (89); `%calc_employer_target_rates`, `%est_employer_intercepts_SASOR` (96-97); `%assign_employer_plans` (103) | Initial WTP and tax benefit without HIU alternative-specific constants (run:62-63); MEPS-IC target offer rates; first-pass intercepts; a randomly imputed plan-type alternative for every firm imputed to offer (run:66, 100-103). |
| calibration | `%calc_employer_wtp_taxbenefit(calibration = yes, firm_plan_assignment = no, simulation = no)` (123-125); `%process_employer_values` (131); if `shock = none`: `%calc_employer_target_rates`, `%est_employer_intercepts_SASOR`, `%gen_employer_disturbances` (133-151) | WTP now depends on the HIU model's estimated ASCs (run:111); final intercepts; firm-specific disturbances consistent with the imputed base-year choice (run:144-149). Output read later as `output.employer_behavior_final` (sim:33-39). With `shock = taxprice`, only the firm values are recomputed (calc:388-391), with no intercept estimation. |
| simulation | `%calc_employer_wtp_taxbenefit(calibration = no, firm_plan_assignment = no, simulation = yes)` (168-170); `%sim_employer_offers` (176) | Each year: firm WTP and tax benefit, objective values, and the chosen alternative (`tempx.firm_offers_&dsetname.`). |

Inside `%calc_employer_wtp_taxbenefit` (calc:32-504):

1. `%prep_data_parallel_process` (calc:43), not released.
2. Sort the synthetic-firm file `tempx.synth_firms_x` (rows with nonmissing `coworker_pid` only) and the HIU file `tempx.decision_maker_calib` (keeping `&list_vars_decision_maker.` from dm) by `h_seq hiu_id` (calc:48-62).
3. Merge them so each (firm, coworker) row carries the coworker's HIU record, and split rows into `&num_parallel_processes.` files in random blocks of 10 rows (calc:69-97; the assignment is `process = ceil(&num_parallel_processes. * rand("Uniform"))`, calc:84).
4. Launch `sim_er_PP.sas` once per split via `systask` (calc:114-204) and wait (calc:224). `sim_er_PP.sas` is **not released**: it "calculates the household utility and WTP for employment-based insurance of each coworker of each firm for each available alternative" (Overview p. 4 and footnote 5).
5. Stack the outputs into `tempx.syn_firm_calib_a_&dsetname.` and create the WTP weight (calc:241-253).
6. `%keep_ind_vars_about_wtp` (calc:259): in calibration only, saves the focal worker's row of each firm (`where = (pid = coworker_pid)`) with the variables in sf, for output-routine diagnostics (keep:24-31).
7. Aggregate to the firm (`pid`) level and compute the tax benefit and employer-mandate terms (calc:264-502). Output: `tempx.firm_surplus_base` (preparation, and calibration with `shock = none`), `tempx.firm_surplus_&shock.` (calibration with a shock), or `tempx.firm_surplus_&dsetname.` (simulation) (calc:380-398).

`%sim_employer_offers` (sim:21-301) merges firm values with intercepts and disturbances, adds switching costs, computes the objective for each of 7 alternatives, and picks the maximum. "This module is used only in the simulation routine." (Overview p. 5.)

---

## 2. Inputs

### 2.1 What a synthetic firm is

**Definition.** "Firms are synthetic decision-making units constructed to model employers' offer decisions." (Deck 2020 slide 3.) CBO "constructs a synthetic firm for every wage and salary worker in the 2018 CPS (referencing earnings and age in calendar year 2017) by assigning a set of coworkers to that worker and imputing the characteristics of each type of plan the firm may offer" (Deck 2020 slide 6). Synthetic firms are not built for workers under 18 or most self-employed workers (WP 2019 footnote 45).

**Identifiers in the code.** The firm key is `pid`. Each row of the firm file is one (firm, coworker) pair keyed by `coworker_pid`, with the coworker's household and HIU keys `h_seq` and `hiu_id` (calc:48-55, 74-80). The firm's `pid` equals the focal worker's person ID (inferred: keep:28 selects `pid = coworker_pid` to get "individual-level" variables, which only makes sense if the focal worker is a row of his or her own firm). `num_coworkers` is a row multiplicity: it is used as a frequency weight (calc:251, 314) and summed to `n_workers` (calc:369). The deck says "The same CPS respondent can be assigned to multiple firms or multiple times to the same firm" (Deck 2020 slide 8), which supports reading `num_coworkers` as the number of times that respondent fills a slot in the firm (inferred).

**How coworkers are drawn (2020 method).** "The probability that a coworker is sampled depends on the worker's age, earnings, state of residency, and firm size and on whether the worker's employer offers insurance. The probabilities are estimated from tax data for 2017." (Deck 2020 slide 7; same wording in Overview p. 3.) Coworkers are drawn from HISIM2's own CPS workers (Deck 2020 slide 8). Earnings bins used in the assignment: under $10,000, $10,000 to $15,000, $15,000 to $20,000, $20,000 to $25,000, $25,000 to $30,000, $30,000 to $35,000, $35,000 to $40,000, $40,000 to $50,000, $50,000 to $70,000, $70,000 to $90,000, and $90,000 or more (Deck 2020 slide 8). Age bins in the example: 18 to 29, 30 to 54, 55 to 64, 65 and over (Deck 2020 slide 8).

**Later method (WP 2021, for context).** Three steps: (1) CBO and JCT cluster tax-data employers, within size class (under 25, 25 to 99, 100 or more) and offer status, into types by k-means on each firm's joint CDF of employee age and earnings; 241 types (WP 2021 Table 1 and footnote 29). (2) For each worker, a type is drawn and the desired composition of coworkers (age, earnings, marital status, state, health care spending category) is specified from estimated conditional distributions. (3) CPS respondents with matching traits, same firm-size class and same offer status, are drawn with probability proportional to CPS weight, with traits prioritized (1) size and offer status, (2) age and earnings, (3) marital status, (4) health spending, (5) state; coworkers' ESI eligibility is then imputed from tax-data shares. Synthetic firms are capped at 300 employees (WP 2021 pp. 14-21). WP 2019 (pp. 27-30) describes the older version, with about two-thirds of firms drawing coworkers from a single state and one-third nationally.

**Firm size.** Two different size concepts appear in the code:
- `lf_firmsize`: "Firm size" / "Number of total employees in a firm" (VarPDF). It is the worker's CPS firm size after CBO edits and imputes it to match the MEPS-IC distribution (WP 2019 pp. 10-11; WP 2021 p. 22). It drives the coefficient size class (sim:187-189) and the employer-mandate calculation (calc:443, 458).
- `n_workers = sum(num_coworkers)` by firm (calc:366-370): the number of synthetic worker slots. It is used only as the denominator of the full-time share (calc:443). The relation between `n_workers` and `lf_firmsize` (for example, `min(lf_firmsize, 300)`) is not stated in the 2020 materials (inferred from WP 2021's 300 cap).

**Plan characteristics.** For each firm and each of HDHP, HMO, and PPO, single and family, CBO imputes total premium, employee and employer shares, deductible, pre- and post-deductible coinsurance, out-of-pocket maximum, and (HDHP) employer HSA/HRA contribution (dm:71-128; Deck 2020 slide 7; WP 2019 pp. 30-33). Premiums are built from the expected costs of the firm's eligible workers, weighted by predicted take-up, with a blended experience rating, a size-and-industry load with random variation, and small-group rating rules (WP 2019 pp. 31-32). These are firm-level synthetic values; the release does not include this imputation.

**What CBO says uses confidential IRS data.**
- 2017 Forms 941, 1095-B, 1095-C, and W-2, linked by employer identification number, used to estimate the coworker sampling probabilities (Deck 2020 slide 7; Overview p. 3).
- Supplemented with "the Social Security Administration's DM1 data that provide information on workers' ages" (Deck 2020 slide 7).
- WP 2021 Appendix A adds the IRS Business Entity File (employer industry) and Form 1040 (marital status) for the later method, and builds the tax-filing data set jointly with JCT. WP 2021 also uses proprietary Health Care Cost Institute claims data (not IRS) for coworker health spending.
- The firm-type clusters and conditional distributions are not published except as summary figures (WP 2021 pp. 21-43). An outside replicator must substitute a public approximation (for example, MEPS-IC tabulations, Census SUSB or QWI distributions, or published WP 2021 figures).

### 2.2 Person- and HIU-level values that feed the firm decision

The firm decision depends on HIU-level quantities computed by `sim_er_PP.sas` for each coworker row. The released inputs to that step are the variables kept from `decision_maker_calib` (dm:8-129), merged onto each coworker row:

| Group | Variables (dm lines) | Role (inferred where noted) |
|---|---|---|
| HIU keys and income | `h_seq`, `old_h_seq`, `hiu_id`, `disp_inc`, `joint_filer`, `n_esi_f_offer` (9-14) | Budget constraint, tax unit, other ESI offers in the HIU |
| Member demographics | `pid_`, `age_`, `fwgt_`, `undoc_`, `citizen_`, `hiu_member_type_`, `worker_choice_`, `lf_hrswk_` for members 1..`&dim.` (17-24) | Premium rating by age, marketplace and Medicaid eligibility, who is a worker |
| Taxes and poverty ratios | `mtr_inc_`, `mtr_fic_ee_`, `mtr_fic_er_`, `tx_exch_unit_id_`, `magipov_`, `magipov_&base_year._`, `agipov_`, `magi_inc_`, `agi_inc_`, `caidpov_` (27-36) | Value of the exclusion; PTC and Medicaid eligibility. MTRs come from NBER TAXSIM in the base year (WP 2019 p. 17) |
| Public eligibility | `schip_elig_`, `pub_elig_pe_kid_`, `pub_elig_pe_adult_`, `pub_elig_ne_`, `mcd_elig_disabled_` (39-43) | Alternatives in the HIU choice set |
| Pretax eligibility | `prem_convelig_inc_`, `prem_convelig_fic_` (49-50) | Whether premiums are excludable from income and FICA tax |
| Existing offers | `offer_single2_`, `offer_family2_`, `offer_PPO_`, `offer_HMO_`, `offer_HDHP_` (53-57) | Offers from members' own firms (needed to hold other members' offers fixed when valuing this firm's offer; inferred) |
| Health risk | `&probspendkeep.` (63) | "Individual probability of being in a specific health status and corresponding spending" (MacroPDF); list not released |
| Self-employed cap | `prem_max_se_ins_deduct_` (69) | Self-employed health insurance deduction cap |
| Plan characteristics of each member's firm | `prem_esi_*`, `prem_ee_esi_*`, `prem_er_esi_*`, `prem_deduct_*`, `prem_coins_pre_*`, `prem_coins_post_*`, `prem_oopmax_*`, `prem_hsa_*` (72-128) | Premiums and cost sharing |

From the synthetic-firm file, each row also carries `coworker_pid`, `num_coworkers`, and the coworker's pretax eligibility at this firm, `prem_convelig_inc` and `prem_convelig_fic`, renamed `can_exclude_inc` and `can_exclude_fic` (calc:48-52).

Outputs of `sim_er_PP.sas` used by the released code (calc:251-357):

| Variable | Level | Used for |
|---|---|---|
| `wtp_hiu_<alt>` for the 7 alternatives | coworker's HIU | Firm average WTP (calc:303) |
| `wage_pctile` | person | WTP weight (calc:251) |
| `num_fulltime` | person | Full-time share (calc:319) |
| `exp_taxsav_<alt>` | person row | Firm tax savings (calc:325) |
| `penalty_unafford_<alt>` | person row | Unaffordable-offer mandate penalty (calc:326) |
| `ee_taxprice` | person row | Averaged (calc:321) but not used in released code |
| `lf_firmsize`, `h_esi_firmoffers`, `offerppo`, `offerhmo`, `offerhdhp`, 18 firm plan premiums | firm | Carried as PROC MEANS ID variables (calc:274-296) |

The sf list (sf:8-712) documents the remaining 570 HIU-level intermediate outputs of `sim_er_PP.sas` (premiums `prem_*`, expected spending `es_*`, utilities `U_*`, `denom_*`, `marginal_utility`, take-up probabilities `p_*_from_er`, `exch_subsidy_*`, `afford_offer_*`). They are kept only for diagnostics (keep:17-35) but reveal the structure of the WTP calculation (Section 3.1).

Firm-level inputs not computed in this module: `lf_firmage` from `source.hisim_cps&CPS_base_year.` (sim:71-73), intercepts and disturbances from `output.employer_behavior_final` (sim:33-39), `uniform_rand1` from `source.randoms&cps_base_year.` (calc:408-411), state `gestfips` from `tempx.ind_file_for_synth_firm_setup` (calc:375-378), and last year's `offer_sim` (sim:80-86).

---

## 3. The algorithm

Notation: firm $k$ (`pid`); rows $i \in k$ are coworker slots with multiplicity $n_i$ (`num_coworkers`); $h(i)$ is coworker $i$'s HIU. Alternatives $l \in \{1,\dots,7\}$ in this fixed index order (run:13-24; sim:96-104; calc:264-270, 423-432):

| Index $l$ | Code | Suffix in calc | Plans offered |
|---|---|---|---|
| 1 | 1 | `hdhp` | HDHP |
| 2 | 2 | `hmo` | HMO |
| 3 | 3 | `ppo` | PPO |
| 4 | 12 | `hmohdhp` | HDHP and HMO |
| 5 | 13 | `ppohdhp` | HDHP and PPO |
| 6 | 23 | `ppohmo` | HMO and PPO |
| 7 | 123 | `all3` | HDHP, HMO, PPO |

$l = 0$ is "no offer".

### 3.1 Step 1: each worker's (HIU's) willingness to pay for each alternative

**What CBO states.** "An employee's WTP for an alternative is estimated as the difference between that employee's expected maximum household utilities under choice sets with and without the firm's insurance offer divided by the employee's marginal utility of income." (Overview p. 4; Deck 2020 slide 12.) WTP "is measured in dollars per employee" (Deck 2020 slide 12). It is computed in `sim_er_PP.sas` (not released) and enters the released code as `wtp_hiu_<alt>` (calc:303).

**Best reading of the formula (inferred).** The HIU model is a (generalized) nested logit with utility $U_{hn} = \beta_1 V_{hn} + \delta_n(y_h, a_h, e_h) + \varepsilon_{hn}$ and

$$
V_{hn} = \sum_{s} p_h(s)\, \ln\!\Big(Y^G_h - \tau_{hn} - \text{prem}_{hn} - k^{\pi}_h \pi_{hn} - \text{OOP}_{hn}(s) - \theta(w_h)\,\text{debt}_{hn}(s)\Big)
$$

(Deck 2021 slides 20-23, describing the household model that this module calls). Let $C_h(l)$ be the HIU's choice set when the worker's firm offers alternative $l$ (adds ESI options for the plan types in $l$ and changes marketplace subsidy eligibility through the affordability test), and $C_h(0)$ the set with no offer from this firm, holding other members' offers fixed. With a GEV model, expected maximum utility is the log of the model's denominator plus a constant, so

$$
\text{WTP}_{h,l} = \frac{\ln D_h\big(C_h(l)\big) - \ln D_h\big(C_h(0)\big)}{\text{MU}_h}.
$$

Support for this reading: sf lists `denom_s_<alt>`, `denom_s_no`, `denom_f_<alt>`, `denom_f_no`, described as "A component used to calculate HIU-level willingness-to-pay" for single-person and multi-person HIUs "when the person has an ESI offer of" each alternative or "no ESI offer" (VarPDF), plus `marginal_utility` ("Marginal utility", VarPDF) and the utilities `U_*` for every alternative under each offer scenario (`_o` suffix) or none (`_no`). What is not released: the exact denominator (GNL allocation parameters and nest scales), where the marginal utility of income is evaluated, and whether ASCs enter (in preparation they do not, run:62-63; in calibration and simulation they do, run:111).

WTP can be negative: workers whose affordable ESI offer would block subsidized marketplace coverage "would like to pay their employer not to offer insurance" (WP 2021 footnote 52). The diagnostics `neg_wtp`, `neg_wtp_fpl`, `neg_wtp_ercont_*` (calc:353-357) track this.

### 3.2 Step 2: firm-level weighted average WTP

Weight for each row (calc:251):

```sas
weight_wtp = ((1/3) + (1/3) * wage_pctile) * num_coworkers;
```

$$
\omega_i = \Big(\tfrac{1}{3} + \tfrac{1}{3}\,\text{wage\_pctile}_i\Big)\, n_i
$$

Firm average for each alternative, PROC MEANS `mean()` with `weight weight_wtp` by `pid` (calc:272-307):

$$
\overline{\text{WTP}}_{kl} = \frac{\sum_{i \in k} \omega_i\, \text{WTP}_{h(i),l}}{\sum_{i \in k} \omega_i},
$$

where the sums run over rows with nonmissing `wtp_hiu_<l>` (SAS PROC MEANS drops missing analysis values per statistic). Output names `wtp_hdhp` ... `wtp_all3`, renamed `wtp_1` ... `wtp_123` in sim (sim:52-58).

If `wage_pctile` is on a 0 to 1 scale, the top earner's weight is twice the bottom earner's, consistent with "the firms in CBO's model place a slightly higher weight on the willingness to pay of higher-income employees" (Deck 2020 slide 12). The scale is not stated (Section 6). Note the deck's equation calls $\text{WTP}_{kl}$ an "income-weighted average" (slide 11); the code weights by wage percentile.

Every coworker row of the HIU carries the HIU's WTP, so WTP is household WTP attributed to the worker.

### 3.3 Step 3: other firm-level averages

PROC MEANS with `weight num_coworkers` by `pid` (calc:312-360):

| Output | Statistic | Formula |
|---|---|---|
| `lf_fulltime` | `sum(num_fulltime)` (calc:319) | $\sum_i n_i\,\text{ft}_i$ (weighted sum) |
| `wage_pctile` (firm) | `sum(wage_pctile)` (calc:320) | $\sum_i n_i\,\text{wage\_pctile}_i$ (a weighted sum, not a mean; not used later) |
| `ee_taxprice` | `mean` (calc:321) | weighted mean; not used later |
| `exp_taxsav_<l>` | `mean` (calc:325) | $\overline{TS}_{kl} = \sum_i n_i TS_{il} / \sum_i n_i$ |
| `penalty_unafford_<l>` | `mean` (calc:326) | $\overline{PU}_{kl} = \sum_i n_i PU_{il} / \sum_i n_i$ |

and, unweighted, $N_k = \sum_i n_i$ (`n_workers`, calc:366-370).

### 3.4 Step 4: the employer mandate and the firm's tax benefit

All in one DATA step after merging the firm averages, `n_workers`, state, and the random draw (calc:380-502). Let $S_k$ = `lf_firmsize`.

Full-time employees and coverage by the mandate (calc:443-444):

$$
FT_k = S_k \cdot \frac{\sum_i n_i\,\text{ft}_i}{N_k}, \qquad M_k = \mathbf{1}\{FT_k \ge A\},\quad A = \texttt{\&er\_mandate\_size.}
$$

Statutory no-offer penalty, per employee of the whole firm (calc:446, 457-458):

```sas
er_mandate_no = &er_mandate_nooffer.
              * (fulltime_employees - &er_mandate_disregard.) / lf_firmsize;
```

$$
P^{0}_k = M_k \cdot a \cdot \frac{FT_k - d}{S_k}, \qquad a = \texttt{\&er\_mandate\_nooffer.},\ d = \texttt{\&er\_mandate\_disregard.}
$$

Statutory unaffordable-offer penalty for alternative $l$, capped at the no-offer penalty (calc:448-450, 463-465):

$$
P_{kl} = M_k \cdot \min\big(\overline{PU}_{kl},\, P^{0}_k\big).
$$

(SAS `min()` ignores missing arguments, so a missing $\overline{PU}_{kl}$ yields $P^0_k$ for a covered firm.)

Perceived penalties. "Employer compliance with the penalty is low. In the behavioral model, we assume that only &pct_er_respond_mandate. percent of employers act as if they are liable for the mandate penalty." (calc:469-471.) With $r_k$ = `rand_apply_ermand`, a uniform draw fixed in the preparation routine "so that the same firms see the employer mandate in each simulation year" (calc:404-411):

$$
R_k = \mathbf{1}\{r_k \le \rho\},\quad \rho = \texttt{\&pct\_er\_respond\_mandate.};\qquad
\tilde P^{0}_k = R_k P^{0}_k,\quad \tilde P_{kl} = R_k P_{kl} \quad\text{(calc:474-488)}.
$$

Tax benefit, "Tax savings plus foregone penalty" (calc:490-498):

```sas
taxbenefit(i_plan_type) = sum(exp_taxsav(i_plan_type),
                            - perceived_er_mandate(i_plan_type),
                              perceived_er_mandate_no);
```

$$
TB_{kl} = \overline{TS}_{kl} + \tilde P^{0}_k - \tilde P_{kl}.
$$

SAS `sum()` treats missing terms as 0. $TB_{kl}$ is in dollars per employee (VarPDF for `taxbenefit_1`). The deck says the tax benefit "includes the employer mandate penalty and a small portion of the tax benefit that is created by the offer of insurance to employees"; firms "pass back to their employees the tax benefit of offering insurance" in the long run but retain "a small portion" in the short run (Deck 2020 slide 13). The released code adds $\overline{TS}_{kl}$ at full weight, so the "small portion" scaling must already be inside `exp_taxsav` from `sim_er_PP.sas` (inferred).

### 3.5 Step 5: switching costs

Only if `&er_switch_costs. = yes` and `&index_year. > &base_year.` (sim:122); otherwise $SC_{kl} = 0$ for all $l$ (sim:175-182). The deck: "The switching cost is set to zero for all alternatives in the base year" (slide 15). With $o_k$ = `offer_sim_lastyear` (last year's `offer_sim`, sim:80-86) and firm age `lf_firmage` (1 = under 2 years, 2 = 2 years or older, VarPDF), the code as written is (sim:124-171):

```sas
if lf_firmage > 1 then do;
  if offer_sim_lastyear = 0 then switch_cost(i) = -&switch_cost_offer_nonofferers.;
  else if offer_sim_lastyear = 1 then do;
    switch_cost(i) = &switch_cost_offer_offerers.;
    if offer_sim_lastyear = i then switch_cost(i) = switch_cost(i) + &switch_cost_plantype.;
  end;
end;
else switch_cost(i) = 0;
```

Intended specification (best reading; see Section 6, item 1, for why the literal `= 1` test is almost certainly a defect):

$$
SC_{kl} =
\begin{cases}
0 & \text{if } \texttt{lf\_firmage}_k \le 1,\\
-c_{\text{start}} & \text{if } o_k = 0,\\
c_{\text{drop}} + c_{\text{plan}}\,\mathbf{1}\{l = o_k\} & \text{if } o_k \in \{1,\dots,7\},
\end{cases}
$$

with $c_{\text{start}}$ = `&switch_cost_offer_nonofferers.`, $c_{\text{drop}}$ = `&switch_cost_offer_offerers.`, $c_{\text{plan}}$ = `&switch_cost_plantype.`, all positive (code comments at sim:133, 147, 157). Because no offer is normalized to 0, a prior offerer pays $c_{\text{drop}} + c_{\text{plan}}$ to drop coverage and $c_{\text{plan}}$ to switch plan sets (relative to its prior alternative). The deck calls these large, medium, and small: "a large switching cost for not offering insurance if they previously offered it, a medium switching cost for offering it if they previously did not offer it, and a small switching cost for offering one set of plans if they previously offered another" (slide 15). Firms under two years old have no switching costs (Deck 2020 slide 19; sim:126).

### 3.6 Step 6: the objective function

Size class and coefficient (sim:187-189):

$$
\beta_k =
\begin{cases}
\beta_{\text{small}} & S_k < 100\\
\beta_{\text{medium}} & 100 \le S_k < 1000\\
\beta_{\text{large}} & S_k \ge 1000
\end{cases}
$$

Objective for each offer alternative (sim:191-201):

```sas
obj_function_value(i_plan_type) = beta_er * &beta_er_wtp. * wtp(i_plan_type)
                                + beta_er * taxbenefit(i_plan_type)
                                + intercept_offer
                                + intercept_offer_size
                                + intercept_offer_industry
                                + intercept_plan(i_plan_type)
                                + employer_disturbance(i_plan_type)
                                + switch_cost(i_plan_type)
```

$$
\Omega_{kl} = \beta_k\,\beta_{\text{wtp}}\,\overline{\text{WTP}}_{kl} + \beta_k\,TB_{kl} + \mu^{\text{offer}} + \mu^{\text{size}}_{k} + \mu^{\text{ind}}_{k} + \mu_{kl} + \varepsilon_{kl} + SC_{kl},\qquad l = 1,\dots,7,
$$

$$
\Omega_{k0} \equiv 0 .
$$

Mapping to the deck's notation $U_{kl} = \beta_1 WTP_{kl} + \beta_2 TB_{kl} - C_{kl} + \mu_l(\text{Size}_k, \text{Industry}_k) + \varepsilon_{kl}$ (slide 11): $\beta_1 = \beta_k \beta_{\text{wtp}}$, $\beta_2 = \beta_k$, $-C_{kl} = SC_{kl}$, and $\mu_l(\cdot) = \mu^{\text{offer}} + \mu^{\text{size}}_k + \mu^{\text{ind}}_k + \mu_{kl}$. "Each firm has three offer intercepts that affect the value of all alternatives in the offer nest: one that is common to all firms, a second that depends on the firm's size, and a third that depends on the industry the firm services. Each firm also has an alternative-specific intercept that affects the value of offering that alternative and that also depends on the firm's size and industry." (slide 16.) In the code all intercepts are per-firm values read from `employer_behavior_final` by `pid` (sim:33-39, 46-90), so the size and industry dependence is already resolved there. "The value of the objective function is measured on a per-employee basis." (slide 11.) "Obj. function value incl. disturbance" is CBO's label (sim:262-268).

The no-offer value is normalized to zero: "If the objective function value is negative for all plan types, then the value from not offering (0) is higher than the value from offering any type of plan." (sim:211-214.) There is no disturbance on no offer in the code, so $\varepsilon_{kl}$ are disturbances relative to no offer (inferred).

SAS arithmetic: `+` propagates missing values, so any missing term (for example a missing intercept or disturbance) makes $\Omega_{kl}$ missing.

### 3.7 Step 7: the decision

Deterministic maximization (sim:215-216):

```sas
if max(of obj_function_value[*]) < 0 then offer_sim = 0;
else offer_sim = whichn(max(of obj_function_value[*]), of obj_function_value[*]);
```

$$
\text{offer\_sim}_k =
\begin{cases}
0 & \text{if } \max_{l} \Omega_{kl} < 0,\\
\min\{\, l : \Omega_{kl} = \max_{l'} \Omega_{kl'} \,\} & \text{otherwise.}
\end{cases}
$$

Details an R port must replicate:
- A tie at exactly 0 goes to offering (strict `< 0`).
- Ties among alternatives go to the lowest index (`whichn` returns the first match).
- `max(of ...)` skips missing values, so an alternative with a missing $\Omega_{kl}$ is effectively unavailable. If all seven are missing, `max` returns missing, and in SAS missing is less than 0, so the firm does not offer. In R: treat `NA` alternatives as unavailable; return 0 if all are `NA`.
- `offer_sim` is the array index 1 to 7, not the code 12/13/23/123.

Plan indicators (sim:225-236): `h_esi_firmoffers = 1` if `offer_sim ~= 0`; `offer_hdhp_sim = 1` if `offer_sim in (1,4,5,7)`; `offer_hmo_sim = 1` if `in (2,4,6,7)`; `offer_ppo_sim = 1` if `in (3,5,6,7)`.

There is **no randomness at simulation time**. "The value of a firm's objective function is completely specified in each year of the model, and a firm chooses a single alternative in its choice set that maximizes its objective function. Thus, firms' decisions in HISIM2 are deterministic." (Deck 2020 slide 17.) Randomness enters only through the disturbances drawn once in calibration and the fixed mandate-perception draw.

### 3.8 Choice set

"Any firm may choose not to offer employment-based insurance. Firms with 50 or more employees are allowed to offer any combination of three types of plans ... Firms with fewer than 50 employees may offer only one of those three types of plans." (Deck 2020 slide 9.) Choice sets are nested: a "No Offer" nest with one alternative and an "Offer" nest with the seven alternatives (three for small firms) (slide 10). "Firms may only offer one plan of each type." (slide 9.)

The released `sim_employer_offers.sas` evaluates all 7 alternatives for every firm with no size test. The small-firm restriction must therefore be imposed upstream, most plausibly by setting `intercept_plan_12`, `_13`, `_23`, `_123` (or the corresponding disturbances) to missing for firms under 50 employees, which removes them through the missing-value rule in 3.7 (inferred; not shown). An R implementation should impose it explicitly: $\Omega_{kl} = -\infty$ (or `NA`) for $l \in \{4,5,6,7\}$ when the firm has fewer than 50 employees. Which size measure defines "50 employees" is not stated (inferred: `lf_firmsize`).

### 3.9 Calibration of intercepts and disturbances (not released; described)

- **Targets.** `%calc_employer_target_rates` computes "target offer rates from MEPS-IC data" (run:64, 112). The intercepts "are calibrated so that employers' offer rates in the base year of the model align with the offer rates from the 2018 CPS and the Medical Expenditure Panel Survey-Insurance Component (MEPS-IC)" (Deck 2020 slide 16). The code comments say the targets are the "MEPS-IC share of firms" offering each type of plan (run:93-94, 137-139).
- **Intercepts.** `%est_employer_intercepts_SASOR` estimates "intercepts that align predicted offer rates with target offer rates" (run:65, 113). "SASOR" presumably refers to SAS/OR optimization procedures (inferred). This runs once in preparation (with WTP that excludes HIU ASCs) and again in calibration.
- **Plan assignment.** In preparation, firm offer status comes from the data ("Firm offer decisions are imputed in the preparation routine because it allows us to make use of information about offers in the CPS", run:56-57); `%assign_employer_plans` then "randomly impute[s] an alternative to all firms that offer ESI" (run:66). WP 2019 (p. 13) describes the CPS offer and eligibility imputation from MEPS-HC regressions.
- **Disturbances.** `%gen_employer_disturbances` generates "firm-specific disturbances from a nested logit model such that they are consistent with the type(s) of plans employers are imputed to offer during calibration" (run:145-147). The deck: the component "is drawn from a simulated distribution that implies a nested logit model ... It is drawn so that the value of a given firm's objective function is the greatest for the offer decision imputed for that firm"; "The distribution of the drawn random components closely approximates a nested logit model"; they "are set to be constant over time" (slide 17).

Consequence: in the base year with no switching costs and unchanged inputs, the simulation reproduces each firm's imputed base-year alternative exactly. That is the first validation test for an R port.

Suggested R implementation of the unreleased calibration (not CBO's code; standard methods): with nest scale $\lambda \in (0,1]$ for the offer nest and $V_{kl}$ the systematic part of $\Omega_{kl}$,

$$
\Pr(\text{offer}) = \frac{\exp(\lambda I_k)}{1+\exp(\lambda I_k)},\quad I_k = \ln \sum_{l \in \mathcal{C}_k} \exp(V_{kl}/\lambda),\qquad
\Pr(l \mid \text{offer}) = \frac{\exp(V_{kl}/\lambda)}{\sum_{l' \in \mathcal{C}_k}\exp(V_{kl'}/\lambda)};
$$

solve for intercepts so weighted predicted shares match targets by size and industry cell (a contraction mapping on log shares works); then draw $\varepsilon_{kl}$ from the nested-logit error distribution conditional on the imputed alternative being the argmax (for example, exact conditional sampling via the Gumbel-max property at each nest level, or rejection sampling).

---

## 4. Parameters (macro variables)

"Calibrated" = estimated inside HISIM2 to hit targets. "Exogenous" = set outside the routine. Descriptions are verbatim from MacroPDF unless marked. **No numeric value for any behavioral parameter is given in the release or the documents.**

### 4.1 Behavioral and policy parameters

| Macro | Description (MacroPDF) | Code use | Value given? | Calibrated or exogenous |
|---|---|---|---|---|
| `&beta_er_small.` | The coefficient on tax benefit in the employer objective function for SMALL firms | sim:187, `lf_firmsize < 100` | No | Exogenous: "set separately to be consistent with the literature on the price elasticity of offering employment-based insurance [Gruber and Lettau 2004] and firms' responses to the employer mandate penalty [Sommers, Shepard, and Hempstead 2018]" (Deck 2020 slide 14). The `shock = taxprice` option (run:35-39) is presumably the tool for checking the implied elasticity (inferred). |
| `&beta_er_medium.` | ... for MEDIUM firms | sim:188, 100 to 999 | No | Same |
| `&beta_er_large.` | ... for LARGE firms | sim:189, 1,000 or more | No | Same |
| `&beta_er_wtp.` | The coefficient on average willingness to pay in the employer objective function | sim:192, multiplied by `beta_er` | No | Same |
| `&switch_cost_offer_nonofferers.` | Switching cost of going from not offering to offering | sim:137 | No (deck: "medium") | Not stated; no calibration step shown (inferred exogenous) |
| `&switch_cost_offer_offerers.` | Switching cost of going from offering to not offering | sim:151 | No (deck: "large") | Not stated (inferred exogenous) |
| `&switch_cost_plantype.` | Switching cost of going from one set of plans to another | sim:162 | No (deck: "small") | Not stated (inferred exogenous) |
| `&er_switch_costs.` | An indicator showing whether to assign switching costs or not | sim:122 | No | Run switch |
| `&er_mandate_size.` | Firm size at which the employer mandate applies | calc:444 | No | Exogenous, statutory. Law: 50 full-time-equivalent employees (IRC 4980H). |
| `&er_mandate_nooffer.` | Amount of the employer mandate if they do not offer coverage | calc:457 | No | Exogenous, statutory. Law: $2,000 per full-time employee, indexed (2017 indexed value $2,260 per IRS guidance; verify for the year used). |
| `&er_mandate_disregard.` | Number of employees disregarded in the employer mandate calculation | calc:458 | No | Exogenous, statutory. Law: first 30 full-time employees. |
| `&pct_er_respond_mandate.` | Fraction to which the employer mandate applies | calc:480 | No | Not stated. Compared with a uniform draw, so it must be in [0, 1] despite the "percent" in the comment (calc:470). Presumably set from the Sommers et al. evidence (Deck 2020 slide 14; inferred). |
| `&et_thresh_s.`, `&et_thresh_f.` | Excise tax threshold for single / family ESI plans | passed to `sim_er_PP` (calc:175-176) | No | Exogenous, statutory. The ACA excise tax was repealed in December 2019 (outside knowledge; verify), so likely inactive in the March 2020 baseline. |
| `&prem_factor_{b,s,g}_{on,off}_model.` | Premium factor for Bronze/Silver/Gold plans in / outside marketplace | calc:121-131, passed at 178-179 | No; default 1 when absent or outside simulation | Produced by the nongroup premium module each year (inferred; "non-group (NG) premium multiplication factors used to adjust premiums in the following year in the simulation routine", calc:117-119) |
| `&NUM_PLAN_TYPE_OPTIONS` | (no PDF entry) | run:24 | **7** | Fixed |

The wage-weight constants $1/3$ and $1/3$ (calc:251) are hard-coded, not macro variables. They are the only numeric behavioral constants in the release.

### 4.2 Calibrated or simulated firm-level quantities (data, not macros)

| Variable | Source | Status |
|---|---|---|
| `intercept_offer`, `intercept_offer_size`, `intercept_offer_industry`, `intercept_plan_1` ... `_123` | `output.employer_behavior_final` (sim:33-39) | Calibrated in `%est_employer_intercepts_SASOR`; values not released |
| `employer_disturbance_1` ... `_123` | same | Simulated once in `%gen_employer_disturbances`; held fixed over time |
| `rand_apply_ermand` (`uniform_rand1`) | `source.randoms&cps_base_year.` (calc:408-411) | Uniform draw fixed in preparation; seed not released |

### 4.3 Run-control macros

From MacroPDF unless noted: `&num_parallel_processes.` (number of parallel processes), `&dsetname.` (name stamp of output datasets), `&input_sheet_name.`, `&scenario_num.`, `&scenario_num_concurrent_run.`, `&suppress_macro_vars_in_log.`, `&firm_plan_assignment.` ("An indicator of running firm plan assignment"), `&dim.` ("Total number of household members"), `&dim_HC` ("Maximum number of nondependent children in an HIU held constant"), `&firm_extra_stats.` (diagnostics switch), `&location_dataprep_data.`, `&first_year.`, `&last_year.`, `&base_year.` ("base year of the simulation", 2017 for this vintage), `&cps_base_year.` ("CPS base year" / "CPS interview year"), `&which_shell.`, `&index_year.`, `&index_year_minus1.`, `&scenario_name.`, `&probspendkeep.`. Used but not in MacroPDF: `&routine.`, `&shock.`, `&calibration.`, `&simulation.` (macro parameters, run:42-43, calc:32-34), `&elasticity_run.`, `&elasticity_erbehavior.` (calc:183), `&SandBox_Root.`, `&f_drive.`, `&sas_config_file.`, `&sas_task_list.`, `&zz`, `&shell_type.` (keep:24), `&plan_type_options` (calc:264-270), and loop variables `&i`, `&i_process`, `&plan_type`, `&alt`, `&var`. All are listed in `02_employer_variables.csv`.

---

## 5. What the release leaves out, and what must be built or assumed

**Routines referenced but not included.**

| Routine | Called at | What it must do (from comments and docs) |
|---|---|---|
| `sim_er_PP.sas` | calc:152 | The core: for every coworker row, compute HIU utilities under each offer scenario, WTP, take-up probabilities, expected tax savings, unaffordable-offer penalties, full-time status, wage percentile, tax price. Overview footnote 5: omitted "because of its complexity and length". |
| `%prep_data_parallel_process` | calc:43 | Build `synth_firms_x`, `decision_maker_calib`, `ind_file_for_synth_firm_setup` (inferred) |
| `%set_up_hiu_level`, `%calc_u_hiu2p` | run:75-76 | HIU-level setup and utilities for preparation |
| `%process_employer_values` | run:89, 131 | "Put together the firm-level data about the average WTP and tax benefit necessary to calibrate employer behavior model" |
| `%calc_employer_target_rates` | run:96, 141 | MEPS-IC target offer rates |
| `%est_employer_intercepts_SASOR` | run:97, 142 | Intercept estimation |
| `%gen_employer_disturbances` | run:149 | Conditional nested-logit disturbance draws |
| `%assign_employer_plans` | run:103 | Random plan-type imputation for offering firms |
| Synthetic firm construction | preparation routine | Coworker sampling from confidential tax-data distributions |
| Firm plan imputation | preparation routine | Premiums, shares, cost sharing, HSA (WP 2019 pp. 30-33) |
| Firm age imputation | preparation routine | `lf_firmage` (Deck 2020 slide 19: "Imputed the firms' age") |
| Output routine | | Uses `wtp_mu_to_mrg_&dsetname.` diagnostics (keep:4-7) |

**Values not given.** All four $\beta$ coefficients; the three switching costs; `&pct_er_respond_mandate.`; mandate amounts (statutory, can be looked up); nest parameter(s) of the firm nested logit; the fraction of tax savings firms retain; MEPS-IC target rates and the size and industry cells used; all intercepts and disturbances; the HIU-model parameters and ASCs used inside WTP (partly covered by CBO's April 2019 code release, publication 55097, per Overview footnote 1); seeds.

**What an R build needs.**

1. Synthetic firms: a public-data substitute for the confidential coworker sampling (age by earnings by state by size by offer status), including multiplicities (`num_coworkers`), a size cap, and coworker ESI eligibility.
2. Firm plan menus: three plan types by single/family premiums, employee/employer shares, cost sharing, HSA contributions, following WP 2019 pp. 30-33, with MEPS-IC tables.
3. A WTP engine: the HIU choice model evaluated with and without each of the 7 offers, using the log-sum formula in 3.1. This depends on the household module (separate spec).
4. `exp_taxsav_<l>`: an assumed formula, for example take-up-weighted employer premium contribution times combined marginal income and payroll tax rates for workers who can exclude premiums, scaled by an assumed retained share (all inferred).
5. `penalty_unafford_<l>`: an assumed implementation of IRC 4980H(b): per-employee average of the $3,000-indexed penalty for full-time workers who would receive a premium tax credit because the offer is unaffordable (inferred).
6. Parameter values for the $\beta$s, switching costs, mandate response, chosen to match target elasticities.
7. Calibration of intercepts to MEPS-IC offer rates and conditional disturbance draws (3.9).
8. The small-firm choice-set restriction (3.8).
9. The mapping from each firm decision back to the focal worker's offer variables (`offer_PPO_&dim.` etc.) used by the household model next year (inferred link).

---

## 6. Open questions and ambiguities (best reading and why)

1. **Switching-cost test `offer_sim_lastyear = 1` (sim:149).** `offer_sim` takes values 0 to 7 (sim:215-216). As written, the offerer branch runs only when last year's choice was alternative 1 (HDHP only). For last-year alternatives 2 to 7, neither branch sets `switch_cost`, which stays missing, every $\Omega_{kl}$ becomes missing, `max()` returns missing, and missing `< 0` is true in SAS, so the firm would drop coverage. *Best reading:* a defect in the published segment; the intended test is `offer_sim_lastyear >= 1` (or `^= 0`). Reason: the nested test `offer_sim_lastyear = i_plan_type` (sim:159) only makes sense if the branch covers all offering alternatives, and the comment says "if a firm offered employment-based insurance in the previous year" (sim:141-142). Implement the intended version and document the departure. A firm missing from last year's file also gets missing switching costs under the literal code.
2. **Small-firm choice set.** Not enforced in sim. *Best reading:* encoded as missing intercepts or disturbances for alternatives 4 to 7 (3.8). Implement explicitly.
3. **Exact WTP formula.** *Best reading:* log-sum difference over marginal utility (3.1). Unknowns: GNL structure, where MU is evaluated (with or without the offer; at which alternative), whether WTP is annual dollars (inferred annual, since premiums and incomes are annual).
4. **`wage_pctile` scale and concept.** "Wage percentile in CPS" (VarPDF). *Best reading:* percentile rank in [0,1] of the worker's wage within the full CPS worker distribution; the 0 to 100 scale would make top earners weigh about 100 times bottom earners, contradicting "slightly higher weight". Which earnings measure (total wages or longest-job earnings, CPS `ERN_VAL`) and which weights define the percentile are unknown.
5. **Ineligible coworkers.** WP 2021 says employers "do not consider the preferences of ineligible employees" (p. 20), but the released averages (calc:272-307) have no eligibility filter. *Best reading:* `sim_er_PP` sets `wtp_hiu_*` to missing for ineligible coworkers so PROC MEANS drops them; if it set them to 0 instead, they would dilute the average. This matters for results; it is not settled by the release. Also unknown: whether ineligible workers count in `n_workers` and the full-time share (they do as coded).
6. **`num_fulltime`.** Not described. *Best reading:* 0/1 full-time indicator per coworker row; if it were already a count multiplied by `num_coworkers`, the weighted sum at calc:319 would double count. The full-time hours threshold is not given (ACA uses 30 hours; CPS convention 35).
7. **Mandate base.** The code applies the threshold to full-time employees only (`lf_firmsize` times the synthetic full-time share), not full-time equivalents as in the statute, and divides the penalty by `lf_firmsize` (all employees) to get a per-employee amount. Replicate as coded; flag as a modeling simplification.
8. **Retained share of the tax benefit.** The deck says firms keep "a small portion" of the tax benefit; the code adds `exp_taxsav` at weight $\beta_k$. *Best reading:* the share is applied inside `sim_er_PP` when computing `exp_taxsav`. Its value is unknown.
9. **Role of `&beta_er_wtp.`.** MacroPDF calls it the coefficient on WTP, but it is multiplied by the size-specific `beta_er` (sim:192). So the size gradient applies equally to WTP and tax benefit, and $\beta_{\text{wtp}}$ is the WTP coefficient relative to the tax-benefit coefficient.
10. **Firm age is static.** `lf_firmage` is read every year from the base-year CPS file (sim:71-73) and never incremented in the released code, so a firm imputed as under 2 years old never faces switching costs in any projection year (as coded). *Best reading:* accept as coded, or age firms forward; either way, flag it.
11. **Disturbance scale and nesting parameter.** Not given. The objective is in "utils" where one unit equals $1/\beta_k$ dollars of per-employee tax benefit; with standard-scale extreme-value errors, the $\beta$s set the elasticity. The nest parameter of the offer nest is unknown, as is how CBO's "simulated distribution" approximates the nested logit.
12. **Calibration weights.** Targets are described as the "share of firms" (run:93-94) but each synthetic firm represents a CPS worker with a person weight. Whether predicted shares are firm-weighted (for example worker weight divided by firm size) or worker-weighted (MEPS-IC also publishes the share of workers at offering establishments) is not stated. This changes the intercepts materially.
13. **Industry and size cells for intercepts.** Not given. Industry is presumably the focal worker's CPS industry (IPUMS `IND`, inferred). WP 2021 footnote 23 lists 10 industry groups used for a related tax-data imputation, which is a reasonable default.
14. **Feedback to individuals.** *Best reading:* each firm's decision sets the offer only for its focal worker (whose `pid` is the firm ID); coworkers are samples whose own offers come from their own synthetic firms. Supported by "Firms are created for each worker in the CPS" (Deck 2020 slide 8) and keep:28, but the mapping code is not released.
15. **Double counting within an HIU.** Each coworker row carries the full HIU's WTP. If two members of one HIU are drawn into the same synthetic firm, the HIU's WTP counts twice. Probably rare; replicate as coded.
16. **Unused merged variables.** `gestfips` is merged into the firm file "to calculate ... firms' average WTP of their employees and ... tax benefit" (calc:235-237), but no released computation uses it; firm-level `wage_pctile` (a weighted sum) and `ee_taxprice` are also unused. Presumably used in unreleased steps (diagnostics, intercept cells, or the tax-price shock; inferred).
17. **`firm_extra_stats` bug.** In calc:336-347 the loop sets `&alt.` but the variable names use `&plan_type.`, which still equals `all3` from the earlier loop, so the same diagnostic variables are requested 7 times. Diagnostic only; irrelevant to decisions. Similarly `%mend create_plan_array;` closes `%macro create_plan_arrays` (sim:96, 104), which SAS treats as a warning.
18. **Header inconsistencies.** sim's header lists input "firm_surplus_base" (sim:8) but the code reads `firm_surplus_&dsetname.` (sim:47). The VarPDF calls the firm plan premiums (`prem_esi_hdhp_f` etc.) "HIU-level", but calc uses them as firm-constant ID variables (calc:279-296; PROC MEANS ID keeps the maximum within firm).
19. **Health states.** WP 2019 uses 16 health spending groups; the 2021 deck says 14 health states. Which applies to the 2020 code is not stated.
20. **Version drift in firm construction.** The 2020 materials describe coworker selection on age, earnings, state, size, and offer status; WP 2021 adds marital status, health spending, and k-means firm types. For a 2020-vintage replication use the former; for current CBO practice use the latter.
21. **Parallel split randomness.** `rand("Uniform")` without a visible seed (calc:84). Harmless if `sim_er_PP` is row-wise; set a seed in R regardless.

---

## Companion file

`hisim2_spec/02_employer_variables.csv`: one row per variable used in the six SAS files (842 rows), with CBO's description (verbatim from the PDFs where available), level, kind, likely IPUMS-CPS variable where the match is clear, and notes. Conventions: per-member arrays are one row in the form `age_1 - age_&dim.`; alternative-indexed variables used in the decision (`wtp_*`, `taxbenefit_*`, `exp_taxsav_*`, `intercept_plan_*`, etc.) are expanded to one row per alternative; diagnostic-only families affected by the `&alt.` bug are single pattern rows (`p_f_hdhp_&alt.`); macro variables appear with level `macro/parameter`.
