# Dual-convention check on the enhanced-credit scenarios: expectations, written before any run (2026-11-28)

Branch `p3-dual-convention`. ANALYSIS ONLY, no model code. Same method as `p3_pubchild_diag.md` (flows allocated pro rata within each
HIU; Medicaid change = sum over alternatives of the probability shift times the weight of members counted as Medicaid under that
alternative), applied to the two Session 14 scenarios of the 2026 base year that `run_projection.R` reports: **perm_offers**
(enhanced credits, permanent offer response, kappa 2.45e-4; reported Medicaid +0.50M, employer -3.50M) and the **temporary** one,
`s3385_offers` (same enhanced schedule, kappa_temp 9.75e-5; reported Medicaid +0.41M, employer -2.10M). I have read the refresh
CSV for those headline numbers, nothing else from these scenarios; no decomposition of them exists yet.

## Conventions compared (for a child covered by both employer coverage and Medicaid, cover code `D` in ECD)

1. **current**: `D` counted as ESI only (`fm_member_type`, 08:66).
2. **D as Medicaid**: `D` counted as Medicaid only.
3. **split 50/50**: as `fm_alpha` does.
4. **both** (added by me): `D` counted in each source. This is how CBO's table is built: Figure 7 of 62539 says its components
   double-count people with more than one source.

## Comparator for the base-year table (stated now so it cannot be chosen after the fact)

CBO publication 62539 (*Federal Subsidies for Health Insurance: 2026 to 2036*, July 2026), workbook
`references/baselines/2026-07_62539_federal_subsidies_2026-2036_data.xlsx`, sheet **Figure 7**, "Health Insurance Coverage, by Age, 2026 and 2036",
the **ages 0-18** column for 2026, as extracted in `targets/coverage_targets_long.csv` (`edition_pub` 62539, `age_group` age_0_18, `period` 2026):
employment-based coverage 38.384M, Medicaid and CHIP 37.324M, uninsured 4.792M, total population 76.778M (components double-count
people with multiple sources). The base file's children (`A_AGE <= 18`) are the model's counterpart.

## Predictions

**Source of the Medicaid change.** The enhanced credits make the marketplace (SM1x, mB) more attractive for exactly the same HIUs
that the glitch fix moved: families on the dual-child alternative ECD1. So I expect the same artifact:
- perm_offers: 60-85% of the +0.50M is flows out of ECD1/ECD2 relabeled ESI to Medicaid; singles contribute under 0.03M.
  Under **D as Medicaid** the family Medicaid change falls to **+0.08 to +0.22M** (total with singles under 0.25M); under 50/50 about +0.25-0.35M.
- temporary: the same share (60-85%) of +0.41M; D as Medicaid +0.06 to +0.18M.
- Consequence: the Session 14 "M4 closes the Medicaid miss" match (+0.50M vs CBO +0.5M) is partly or wholly a coincidence of the count
  convention, since M4 fixed the singles' leak while the family artifact stayed. Under the CBO-comparable convention I expect the model to be
  **below** CBO's Medicaid change, not on it.

**Employer change.** D children leave the ESI count when their family leaves ECD:
- current: -3.50M (perm) and -2.10M (temp), as reported.
- D as Medicaid: **less negative by 0.25-0.45M** (the dual children were never counted as ESI persons): about -3.1M to -3.25M (perm), -1.8M (temp).
- split 50/50: halfway. **both**: same as current for ESI, same as D as Medicaid for Medicaid; this is the CBO-comparable pair.
- Insured (uninsured change) does not depend on the convention.

**Base-year children (0-18).** The base file's Medicaid adjustment targets CBO's child levels with duals counted in each source, so the
adjusted flags with duals counted in each source (convention 4) should reproduce CBO: ESI about 38.4M, Medicaid about 37.3M, within
about 1M. The model's internal convention 1 reports Medicaid without the duals: **about 5-6M below CBO's 37.3M** (the dual count, 5.2M pub duals
seen in the member table plus non-pub duals), with ESI at CBO's level (duals inside ESI). D as Medicaid is the mirror image (ESI about 5M below),
split 50/50 about 2.5-3M below on each. The model-predicted base (calibrated by cell on the priority types) should track convention 1
within 1-2% for children.

## What would change my view

- Share of the perm_offers gain from ECD sources under 40%: the enhanced-credit Medicaid change has a different source than the glitch one and the
  pub-child mapping (take-up by flag) is back on the table.
- D as Medicaid gain above +0.30M for perm_offers: the artifact is not the main story in the enhanced-credit scenario.
- Convention 4 off CBO by more than 3M for either source: the base-file adjustment does not reproduce CBO's children as I read the table, and the comparison needs a
  different CBO row.
