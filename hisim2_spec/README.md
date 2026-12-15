# HISIM2 specification

> **Reading note (PROMPT v0.2.5).** These files document CBO's HISIM2, the model PROMPT started from. They are a reference, not PROMPT's specification. PROMPT's own model is described in `docs/methods.md`, and its calibration in `docs/calibration_and_evidence.md`. Where these files suggest fitting parameters to CBO's published scores, that was the v0.1 approach. PROMPT dropped it in v0.2.

A plain-language specification of CBO's HISIM2, written from CBO's released SAS code and documentation so it can be implemented in R. Each file cites the SAS code by `file:line` and CBO's decks by slide number, and marks anything inferred.

| File | Covers | Built from |
|---|---|---|
| `01_household_choice.md` | How health insurance units choose coverage: units, choice sets (10 and 36 options), utility, nested and generalized nested logit, enrollment, calibration, 2019 vs. 2021 specification | April 2019 code release; 2019 and 2021 decks |
| `02_employer_offers.md` | How synthetic firms decide whether to offer coverage and which plans: worker willingness to pay, tax benefit, objective function, switching costs | May 2020 code release; April 2020 firms deck; 2021 synthetic-firms working paper |
| `02_employer_variables.csv` | Every variable the employer code uses, with CBO's description and level | Same |
| `03_base_file_inputs.md`, `03_base_file_inputs.csv` | Every person-level input the model needs, CBO's source, and candidate Census and IPUMS variable names | All of the above, plus CBO's data paper and tax-unit repo |
| `../targets/` | CBO's published coverage projections, 2016-2026 editions, in one tidy file: what a replica must reproduce | CBO subsidy reports and data workbooks |

## The short version

**Households.** Each unit picks the option that maximizes utility: income minus premiums, expected out-of-pocket costs, a penalty for risk, and estimated "shifters" that capture everything else. Choice probabilities come from a nested logit (single people) or a generalized nested logit (families, whose members can be in different coverage).

**Firms.** Each worker gets a synthetic firm of coworkers. The firm offers the plan set with the highest score, where the score combines:
- workers' average willingness to pay;
- the tax benefit of offering;
- estimated intercepts;
- a fixed disturbance;
- switching costs.

The firm offers nothing if every score is negative.

**What is public.** The model structure, the choice sets, the formulas, and the out-of-pocket mechanics.

**What is not.** Every parameter value, about 20 helper routines on the household side, the employer willingness-to-pay routine (`sim_er_PP.sas`), the nongroup premium-balancing step, data preparation, and calibration. The synthetic-firm inputs rest on confidential IRS data.

**Version gap.** The released household code is the 2019 model. By 2021 CBO had moved to expected log utility over 14 health states, with charity care, unpaid medical debt and wealth, and it now sets the key scaling parameter rather than estimating it.

## Apparent defects in the released code

| Where | Issue | Effect |
|---|---|---|
| `calc_U_nongroup_hiu1.sas:170` | Gold expected out-of-pocket summed from the bronze array | Gold plans valued as if they had bronze cost sharing |
| `calc_U_nongroup_hiu1.sas:124` vs. `simulate_single_person_HIUs.sas:443` | Different out-of-pocket formulas above the deductible | Utility and insurer-cost calculations disagree when pre-deductible cost sharing is below 100% |
| `calc_U_nongroup_hiu1.sas:297, 300, 313, 317` | References to variables that are never created | In the employer-side calculation, the risk term drops out, and off-marketplace gold disappears |
| `sim_employer_offers.sas:149` | Switching-cost test `offer_sim_lastyear = 1` | Taken literally, firms that offered anything other than alternative 1 last year get missing scores and drop coverage; almost certainly meant "offered anything" |

The released files are excerpts prepared for publication, and CBO's production code may differ. For replication, implement the evident intent and keep a switch that reproduces the code as written.
