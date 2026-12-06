# CBO's Medicaid Labor Supply Model 

This repository contains the files and code used to estimate the labor supply response to changes in Medicaid policy.

CBO estimates the labor supply response to changes in Medicaid policies as a change in total earnings. This is calculated as:

$$ \text{Change in total earnings} = \text{number of affected individuals} \times \text{average earnings} \times \text{percent change in labor supply} $$

For community engagement policies (referred to here as work requirements), affected individuals are adults subject to the requirements. For other Medicaid policies that lead to loss of Medicaid coverage, affected individuals include adults, children, and disabled enrollees whose enrollment changes under the policy.

---

## How to Install the Model

- Install the [Anaconda distribution of Python](https://www.anaconda.com/products/distribution) (Python 3.12 recommended)
- Clone or download this repository from GitHub
- Create the conda virtual environment: `conda env create -f environment.yaml`
- Activate the environment: `conda activate CBO-Medicaid-Labor-Supply`

See [`/docs/installation.md`](/docs/installation.md) for detailed instructions.

---

## How to Run the Model

`/scripts/main.py` is the main file that estimates the earnings response to a change in Medicaid policy. It reads in parameters and microdata, computes the labor supply response, and exports results:

```python
for key in main_dict:
    elasticity_adjustment, df = elasticity_adjustments(...)
    percent_earnings_change = general_dict["mdcd_base_elasticity"] * elasticity_adjustment
    export(...)
```

### Directory Roles

- **parameters:** YAML files defining policy rules and modeling assumptions
- **inputs:** CSV files containing microdata used for modeling
- **outputs:** Model results exported as CSV files
- **scripts:** Scripts for the Medicaid labor supply model
- **scripts/tools:** Submodules used within Medicaid labor supply model

---

### Supporting Scripts

`/scripts/main.py` uses the following supporting scripts:

- `readin_parameters.py`  
  Reads parameter YAMLs and data CSVs; determines which policy type is being analyzed
  (Medicaid work requirement or other Medicaid policies that lead to coverage losses).

- `elasticity_adjustments.py`  
  Main orchestration function for the elasticity calculation. Applies `dhoursworked_calc` to every microdata row, computes weighted-average hours responses by subgroup, and constructs adjustment factors to scale the base literature elasticity to the specific policy and population being analyzed.
  - `tools/constants.py`  
    Defines shared constants (time conversions) and the list of output columns returned from `dhoursworked_calc`.
  - `tools/medicaid_eligibility.py`  
    Implements `mdcd_calc`, which determines Medicaid eligibility based on family size, income relative to FPL, hours worked relative to any work requirement, and exemption status.
  - `tools/income_calculator.py`  
    Implements `income_calc`, which calculates monthly household income (earnings + health insurance value) under current law and policy scenarios, routing to sub-functions based on policy type (work requirements or ending eligibility) and subgroup (adults, children, disabled).
  - `tools/work_response.py`  
    Implements `dhoursworked_calc`, which computes the percent change in hours worked for each microdata observation via the income and substitution channels. 

- `export_results.py`  
  Exports formatted CSV output files containing intermediate and final results.

---

### Inputs Organization

**Master Configuration File** (in `/parameters`):

- `specification_params.yml` is the main parameterization file with key assumptions. It includes:
  - A flag for whether running a work requirement or non-work-requirement policy that ends eligibility
  - If running a work requirement, a flag for whether to run for parents or childless adults
  - Income and substitution elasticities
  - Base percent change in labor supply from the literature
  - Values of other income sources (CTC, SSI, TANF/general assistance)
  - FPL thresholds
  - References to all other parameter file names

**Parameter Files** (in `/parameters`):

All parameters are stored as YAML files:

- `eitc_params.yml` — EITC phase-in/phase-out rates and max credits by family composition
- `policy_params.yml` — Medicaid eligibility rules (current law, work requirement policy option, policy leading to coverage losses)
- `params_wr.yml` — Work requirement policy parameters by population
- `params_ee.yml` — Policy parameters for non-work-requirement Medicaid policy that leads to coverage lossess
- `share_hius_with_kids.yml` — Share of HIUs with children by eligibility pathway
- `dollar_value_medicaid.yml` — Dollar value of Medicaid by eligibility pathway
- `alternate_coverage_rates.yml` — Probability of gaining alternate health insurance coverage after Medicaid loss
- `average_earnings_end_eligibility.yml` — Average earnings of the affected HIUs for non-WR policy scenarios that lead to coverage losses
- `average_earnings_work_requirements_parents.yml` — Average earnings of the affected adults for parent WR scenarios
- `average_earnings_work_requirements_childlessadults.yml` — Average earnings of the affected adults for childless adult WR scenarios
- `number_hius_affected_end_eligibility.yml` — Number of affected HIUs for non-WR policies that lead to coverage losses
- `number_affected_work_requirements_parents.yml` — Number of affected adults (parents)
- `number_affected_work_requirements_childlessadults.yml` — Number of affected adults (childless)

**Data Files** (in `/inputs`):

- `microdata.csv` — Cleaned microdata 

---

## Policy Analysis

This model analyzes the labor supply responses to: 

  1. A requirement to work 80 hours a month for non-disabled, non-elderly adults without dependents (when `work_requirements = 1` and `parents = 0` in `parameters/specification_params.yml`)
  2. A requirement to work 80 hours a month for non-disabled, non-elderly adults with dependents age 14 and older (when `work_requirements = 1` and `parents = 1` in `parameters/specification_params.yml`)
  3. Other Medicaid policies that lead to changes in Medicaid enrollment for non-elderly adults, children, and the disabled, modeled as ending Medicaid eligibility (when `work_requirements = 0` in `parameters/specification_params.yml`)

The counterfactual in these analyses is Medicaid policy as of the first half of calendar year 2025, when there was no work requirement and the maximum earnings for non-disabled, non-elderly adults to be eligible for Medicaid under the traditional income pathway could not exceed 138% of the federal poverty line.

Work requirement policies, also known as community engagement policies, requires certain Medicaid enrollees spend a fixed number of hours each month performing certain activities -- such as work, job training, education, or community service -- as a condition of eligibility. Given this model's focus on effects on the labor supply, the community engagement policy is modeled and referred to as a work requirement. 

---

## Acknowledgements 

CBO's Medicaid Labor Supply Model was developed by CBO analysts Justin Falk, Lea Bart, and Shannon Mok. Xiaotong Niu, Kevin Perese, and Julie Topoleski reviewed the code for this project.

The microdata used in this analysis are a subsample of the IPUMS CPS data available from [cps.ipums.org](https://cps.ipums.org/cps/):

Sarah Flood, Miriam King, Renae Rodgers, Steven Ruggles, J. Robert Warren, Daniel Backman, Etienne Breton, Grace Cooper, Julia A. Rivera Drew, Stephanie Richards, David Van Riper, and Kari C. Williams. IPUMS CPS: Version 13.0 [dataset]. Minneapolis, MN: IPUMS, 2025. [https://doi.org/10.18128/D030.V13.0](https://doi.org/10.18128/D030.V13.0). 

The attached data file is intended only for replication purposes. Individuals are not to redistribute the data without permission. Contact ipums@umn.edu for redistribution requests. For all other uses of these data, please access data directly via cps.ipums.org. 


## Contact 

For questions regarding the data, model, or documentation, contact CBO's Office of Communications at communications@cbo.gov. CBO will respond to inquiries as its workload permits.
