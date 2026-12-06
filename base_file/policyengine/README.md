# Taxes, MAGI, and eligibility with PolicyEngine-US

Step 06 of the base file. It computes taxes, ACA modified adjusted gross income (MAGI), and Medicaid, CHIP, and premium tax credit eligibility for every person, on CBO's tax filing units.

**CBO does not use PolicyEngine.** CBO's 2019 data paper computed taxes with NBER TAXSIM, and HISIM2's eligibility rules live in unreleased SAS macros. PolicyEngine-US is our substitute because it encodes current federal and state law, including P.L. 119-21 and the end of the enhanced premium tax credits after 2025, along with state-by-state Medicaid, CHIP, and marketplace subsidy rules. Expect differences from CBO in MAGI details and state rule coding. Calibration absorbs some of that. If tax numbers look off, cross-check against TAXSIM.

## Install

```bash
python3 -m venv base_file/policyengine/.venv
base_file/policyengine/.venv/bin/pip install -r base_file/policyengine/requirements.txt
```

Pinned: policyengine-us 2.153.8, policyengine-core 3.37.2 (see `requirements.txt`).

## Run

It runs as part of `Rscript base_file/run_base_file.R`, through `add_taxes_eligibility_cached()` (`base_file/R/06b_pe_cache.R`).
- **Time.** A fresh run takes about **35 minutes**, mostly the marginal-tax-rate perturbation.
- **Cache.** Results are saved to `data/processed/base_file/policyengine/pe_results_<key>.rds`. The key hashes the PolicyEngine inputs (including legal status), `run_pe.py`, `06_taxes_eligibility.R`, and `requirements.txt`, so any change forces a rerun.
- **Forcing a rerun.** Use `add_taxes_eligibility_cached(p, root, force = TRUE)`.

Under the hood, `add_taxes_eligibility(p, root)` (`base_file/R/06_taxes_eligibility.R`) does four things:
1. Rebuilds income components with CBO's own tax-unit income code.
2. Writes one CSV row per person.
3. Calls `run_pe.py` in the venv.
4. Merges results back 1:1 on `pid` and builds disposable income.

## Entity mapping

| PolicyEngine entity | Our definition |
|---|---|
| person | `pid` = `PH_SEQ * 100 + A_LINENO` |
| tax unit | CBO's tax unit (`tu_id`), roles HEAD / SPOUSE / DEPENDENT from `status_on_tax_return`. Dependents' duplicate own returns are not separate PolicyEngine tax units. |
| marital unit | Head and spouse of a joint return; everyone else alone |
| family | CPS family (`PF_SEQ` within household) |
| SPM unit | Census `SPM_ID` |
| household | `PH_SEQ`; state from `GESTFIPS` |

## Timing

- **Taxes and AGI** are computed for **tax year 2025**, the CPS ASEC 2026 income year.
- **Eligibility** is for **coverage year 2026** under 2026 law, with the **same 2025 nominal incomes**, with no uprating.
- The 2026 premium tax credit uses the 2025 poverty guideline, the original ACA schedule, and the 400% FPL limit. The enhanced credits expired after 2025.
- Holding incomes fixed modestly overstates eligibility relative to a projected 2026 file. HISIM2's projection step will uprate incomes.

## Immigration status

Taken from `legal_status` (step 07, CBO's legal-status model):

| `legal_status` | PolicyEngine status |
|---|---|
| 1 (citizen by birth) | CITIZEN |
| 2 (lawfully present), naturalized | CITIZEN |
| 2 (lawfully present), not naturalized | LEGAL_PERMANENT_RESIDENT |
| 3 (not lawfully present) | UNDOCUMENTED |

The five-year bar runs off year of entry (`PEINUSYR`), not the date LPR status was granted, which understates the bar. Column `pe_immigration_source` records which source was used.

**Bug fixed 2026-11-25:** the exporter's column list omitted `legal_status`, so early runs used a placeholder that treated every noncitizen as an LPR. The cached results come from the fixed code: 10.0M UNDOCUMENTED.

## Output columns (all prefixed `pe_`)

- **Taxes:** `pe_agi`, `pe_aca_magi`, `pe_aca_magi_2026`, `pe_aca_magi_fpl_pct`, `pe_medicaid_magi_tu`, `pe_tu_medicaid_fpl_pct`, `pe_taxable_income`, `pe_fed_income_tax`, `pe_fed_income_tax_before_refundable`, `pe_eitc`, `pe_refundable_ctc`, `pe_state_income_tax`, payroll and self-employment tax, `pe_fed_mtr_wages`, `pe_fed_payroll_mtr_wages`, `pe_disposable_income_tu`, `pe_disposable_income_hiu`.
- **Eligibility:** `pe_medicaid_eligible`, `pe_medicaid_category`, `pe_medicaid_group`, `pe_chip_eligible`, `pe_chip_category`, `pe_medicare_eligible`, `pe_ptc_eligible`, `pe_ptc_amount_tu`, `pe_slcsp_tu`.

## Validation (2026 file, fixed legal status)

**Tax year 2025, weighted:**
- 175.1M tax units; AGI $15.6T; federal income tax after credits $1.96T.
- EITC $36.7B; refundable CTC $21.6B; state income tax $472B; employee payroll tax $862B.
- For orientation, the Census tax model on the same records gives AGI $16.4T and federal income tax $2.01T.
- The CPS underreports top incomes, so both run below IRS totals.

**Filing status:** agrees with CBO's tax-unit model for all but 0.3M units (head-of-household units PolicyEngine treats as single).

**Marginal rates:** mean federal income tax marginal rate on wages is 16.5% for 157.9M wage earners.

**Eligibility for coverage year 2026, people under 65:**

| | Medicaid | CHIP | Premium tax credit |
|---|---|---|---|
| Adults 19-64 | 28.0M (14.2%) | 0 | 67.3M |
| Children 0-18 | 26.0M (34.0%) | 8.7M (11.4%) | 14.0M |

**Premium tax credit eligibility** ignores employer offers. PolicyEngine sees no ESI, so 49.2M of the 81.3M eligible report employer coverage. HISIM2 handles the offer test in the choice model.

**Checks on the rules:**
- Adults 19-64 below 100% FPL are about 95% eligible in expansion states (CA, NY, IL, NC, OH, PA, MI, AZ) and 12-29% in non-expansion states (TX 12%, FL 17%, GA 17%, TN 29%).
- Children below 138% FPL are 98% eligible.

**Two investigated gaps:**
1. **Medicaid-eligible share is 20% of under-65s, vs CBO's ~30% in 2015 plus 5% CHIP.** The rules behave correctly (see the checks above). The gap comes from measuring eligibility on annual income against 2026 thresholds, versus CBO's 2015 base, and from the treatment of reporters (next item).
2. **47% of adult Medicaid reporters (12.7M of 26.8M) are ineligible on annual income.**
   - 10.3M of them report Medicaid as their only coverage.
   - By income: 3.9M at 138-200% FPL, 1.9M at 200-250%, 3.1M at 250-400%, 1.6M above 400%, 2.2M at or below 138% (mostly non-expansion-state adults).
   - Only 1.6M carry a disability flag.

   This is the familiar CPS pattern. Medicaid eligibility is monthly, so annual income overstates income in enrolled months; misreporting adds to it. It is not a coding bug. Step 09 therefore defines `medicaid_chip_elig_hisim` = rule-based eligible OR reports Medicaid: 79.6M people under 65, against 62.7M on the rules alone. The rule-based flag is kept as `medicaid_chip_elig_rules`.

Full tables: `base_file/output/pe_*.csv`, rewritten on each build.
