# State-level paid-enrollment contrast: feasibility (D34)

2026-12-07, Programmer. Schemas and coverage only. **No CMS 2025 or 2026 state values are reported here.** Model values are reported, since model-side work is allowed.

## 1. CMS sources for February 2025 vs. February 2026 by state

| Need | Source in repo | Status |
|---|---|---|
| Effectuated enrollment by state, Feb 2025 and Feb 2026 | `references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv` (data.cms.gov, md5 in MANIFEST) | **Available.** Columns: `State`, `Platform`, `Year`, `Month` (month name), `Effectuated_Enr`. Months: Jan 2025 to Feb 2026. February in each year has 51 two-letter rows (50 states + DC), one row per state with its platform (`HealthCare.gov` or `SBE`), and no duplicates. `Total` rows exist per platform and for `All`. No suppression or non-numeric cells in the February rows. One state changes platform between years: **IL, HealthCare.gov to SBE**. Summing by state avoids any problem from this. |
| APTC recipients by state, Feb 2025 | `references/cms_effectuated/february-effectuated-enrollment-tables.xlsx`, sheet "February 2025" | **Available.** State x platform: total enrollment, APTC enrollment and %, CSR enrollment and %, average premium, average APTC (recipients) and premium after APTC. |
| APTC recipients by state, Feb 2026 | none | **Not published as of 2026-12-07.** The current CMS `february-effectuated-enrollment-tables.xlsx` was re-downloaded today and is byte-identical to our copy (md5 `79e271ce...`), with sheets Feb 2017 to Feb 2025 only. The data.cms.gov catalog lists only the annual (through 2025) and monthly (enrollment only) effectuated datasets, both modified 2026-06-26. No "early 2026 snapshot" report is listed on the CMS archive or "other resources" pages. Nothing to download. |
| APTC recipients by state, full year 2025 (annual average) | data.cms.gov annual CSV (`APTC_Enr`, `Pct_APTC_Enr`, `Avg_APTC` by State x Year x Platform, 2016-2025) | Available for 2025, but there is no 2026 counterpart yet. The annual dataset would add 2026 only after the plan year ends. |
| APTC by state, PY2025 and PY2026, plan selections (not paid) | OEP state-level PUFs (`APTC_Cnsmr`, `APTC_Cnsmr_Avg_APTC`), already in `references/cms_oep_puf/` | Available for both years. These are OEP selections, not effectuated, and they were already used in the expiration contrast (E2 totals). |

**Where a Feb 2026 APTC-by-state series would come from:** CMS's next February effectuated tables, or an "Effectuated Enrollment: Early 2026 Snapshot and Full Year 2025 Average" report, if CMS resumes them. The CMS archive page now points to the data.cms.gov monthly and annual datasets, and the monthly dataset carries no APTC field. Secondary compilations (KFF, CBPP) appear to use the same monthly enrollment series. CRS IN12736 ("Health Insurance Exchanges: Sources for Enrollment Data", September 2026) may confirm the current CMS publication plan. I have not read it.

**Feasible design now:** Feb 2025 to Feb 2026 change in **all effectuated enrollment** by state against the model's all-people change. An APTC-recipient contrast for 2026 is not feasible from CMS paid data today. OEP `APTC_Cnsmr` by state is a selection-based substitute.

## 2. Model side by state (`results/aca_ptc_reconciliation/state_contrast/model_by_state.csv`)

Script: `choice_model/analysis/state_contrast_model.R`, reading the trace file (md5 `10c79011...`). For each state (GESTFIPS of the insurance unit) it gives people under the enhanced and current-law schedules, all and positive-credit, and the change from enhanced to current law (`base/scen - 1`). It also gives the 400%+ share of the enhanced stock and CPS sample sizes.

- **Change, all people:** national -0.313. Across 51 states: min -0.548, p10 -0.460, p25 -0.430, median -0.399, p75 -0.310, p90 -0.250, max -0.201.
- **Change, positive-credit people:** national -0.346. Across states: min -0.577, p10 -0.518, p25 -0.494, median -0.457, p75 -0.414, p90 -0.273, max -0.206.
- **400%+ share of the enhanced stock:** min 0.071, p25 0.207, median 0.273, p75 0.317, max 0.537. Small states have higher shares than the national 0.189.
- **The state change is driven by the 400%+ share.** The enrollment-weighted correlation between change_all and share_ge400_scen is -0.844. A state contrast would therefore mostly test the same high-income response as E1, plus each state's mix.
- **Sample sizes.** Under the logit nearly every modeled unit has a positive enhanced marketplace probability, so unit counts (min 264, ME) overstate the usable sample. The expected *unweighted* CPS persons enrolled (sum of probability x covered members) is the better measure:
  - Enhanced: min 45 (ME), p10 54, p25 79, median 113. Nine states are below 60: ME 45, CT 51, DE 54, KY 54, DC 54, RI 54, IA 56, VT 56, IN 57. 19 states are below 100.
  - Current law: min 23.5 (CT), median 70. 12 states are below 40.
  - 400%+ under enhanced: 14 to 29 expected persons in those smallest states.

  State-level model changes therefore rest on a few dozen CPS records in many states. Any state test needs a precision step (pooling small states into groups, or a replicate-weight or bootstrap variance), registered in advance.

## 3. Points for the design

- The Feb-to-Feb effectuated change includes non-payment after auto re-enrollment, the 2026 premium increase and the confounders listed in the expiration-contrast decisions. Their mix differs by state (SBE state subsidies, Medicaid expansion, IL platform change).
- The model's state is the CPS state of residence (GESTFIPS), and the model's benchmark is a state-level imputation outside one-person PolicyEngine units. State price variation is captured only partly.
- The national model changes match those used in E2 (-0.313 all people).
