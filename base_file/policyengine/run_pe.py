"""
run_pe.py: taxes, ACA MAGI and Medicaid/CHIP/premium tax credit eligibility for
the HISIM2 base file with PolicyEngine-US.

Called by base_file/R/06_taxes_eligibility.R:

    .venv/bin/python run_pe.py --input pe_input_<stamp>.csv --output pe_output_<stamp>.csv

Input: one row per person (see the R exporter for columns). Entities:
    person       person_id (= pid = PH_SEQ * 100 + A_LINENO)
    tax unit     tax_unit_id (= CBO's tu_id) with roles HEAD/SPOUSE/DEPENDENT
    marital unit marital_unit_id (head + spouse of a joint return, else alone)
    family       family_id (CPS family, PF_SEQ within household)
    SPM unit     spm_unit_id (Census SPM_ID)
    household    household_id (= PH_SEQ), state from state_fips (GESTFIPS)

Periods: incomes are calendar 2025. Tax outputs are for tax year 2025.
Eligibility is for coverage year 2026 under 2026 law, with the same 2025
incomes entered again as 2026 inputs (no uprating).

Output: one row per person, person_id plus pe_* columns.
"""

import argparse
import importlib.metadata
import subprocess
import sys
import tempfile
import time

import numpy as np
import pandas as pd
from policyengine_core.data import Dataset
from policyengine_us import Microsimulation
from policyengine_us.variables.gov.states.tax.payroll.employee_state_payroll_tax import (
    EMPLOYEE_STATE_PAYROLL_TAX_COMPONENTS,
)

TAX_YEAR = 2025
COV_YEAR = 2026
PERTURB = 100.0

# CSV column -> PolicyEngine input variable (person level, both years).
INCOME_MAP = {
    # Wages: the "_before_lsr" inputs feed employment_income and
    # self_employment_income without behavioral responses.
    "employment_income": "employment_income_before_lsr",
    "self_employment_income": "self_employment_income_before_lsr",
    "farm_income": "farm_income",
    "taxable_interest_income": "taxable_interest_income",
    "qualified_dividend_income": "qualified_dividend_income",
    "non_qualified_dividend_income": "non_qualified_dividend_income",
    "rental_income": "rental_income",
    "estate_income": "estate_income",
    "taxable_private_pension_income": "taxable_private_pension_income",
    "taxable_public_pension_income": "taxable_public_pension_income",
    "military_retirement_pay": "military_retirement_pay",
    "taxable_ira_distributions": "taxable_ira_distributions",
    "tax_exempt_ira_distributions": "tax_exempt_ira_distributions",
    "social_security_retirement": "social_security_retirement",
    "social_security_disability": "social_security_disability",
    "social_security_survivors": "social_security_survivors",
    "social_security_dependents": "social_security_dependents",
    "ssi_reported": "ssi_reported",
    "unemployment_compensation": "unemployment_compensation",
    "workers_compensation": "workers_compensation",
    "veterans_benefits": "veterans_benefits",
    "child_support_received": "child_support_received",
    "alimony_income": "alimony_income",
    "miscellaneous_income": "miscellaneous_income",
    "long_term_capital_gains": "long_term_capital_gains_before_response",
}

MEDICAID_GROUP = {
    "INFANT": "child",
    "YOUNG_CHILD": "child",
    "OLDER_CHILD": "child",
    "PARENT": "parent_caretaker",
    "ADULT": "aca_expansion_adult",
    "SSI_RECIPIENT": "aged_disabled_ssi",
    "SENIOR_OR_DISABLED": "aged_disabled_ssi",
    "WORKING_DISABLED_BUY_IN": "aged_disabled_ssi",
    "MEDICALLY_NEEDY": "other",
    "PREGNANT": "other",
    "YOUNG_ADULT": "other",
    "SECTION_1115_MEC_ADULT": "other",
    "HEALTHIER_MISSISSIPPI_WAIVER": "other",
    "NONE": "other",
}


def log(msg):
    print(f"[run_pe {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def first_by(ids, values):
    """Group-level array: the value of the first person in each group, groups
    ordered by first appearance (the order PolicyEngine's builder uses after
    np.unique on sorted ids is ascending id; we sort ids explicitly)."""
    s = pd.Series(values).groupby(ids).first()
    return s.index.to_numpy(), s.to_numpy()


def build_data(df, wage_bump=None):
    """TIME_PERIOD_ARRAYS dict for policyengine-core. wage_bump: optional
    person-level array added to 2025 wages (for marginal rates)."""
    years = [TAX_YEAR, COV_YEAR]
    data = {}

    def person_var(name, values, yrs=years):
        data[name] = {y: np.asarray(values) for y in yrs}

    # Id variables are YEAR-defined in policyengine-us, so they are supplied for
    # both years: parent_1_id/parent_2_id are matched against person_id in the
    # 2026 Medicaid household rules, and a missing 2026 person_id (default 0)
    # silently breaks every parent link.
    pid = df.person_id.to_numpy().astype(np.int64)
    data["person_id"] = {y: pid for y in years}
    for ent in ["household", "tax_unit", "marital_unit", "family", "spm_unit"]:
        member = df[f"{ent}_id"].to_numpy().astype(np.int64)
        ids = np.unique(member)
        data[f"{ent}_id"] = {y: ids for y in years}
        data[f"person_{ent}_id"] = {y: member for y in years}

    # Household variables: state and weight (first member's value).
    hh_ids, state = first_by(df.household_id.to_numpy(), df.state_fips.to_numpy())
    assert np.array_equal(hh_ids, data["household_id"][TAX_YEAR])
    data["state_fips"] = {y: state.astype(np.int64) for y in years}
    _, hw = first_by(df.household_id.to_numpy(), df.weight.to_numpy())
    data["household_weight"] = {y: hw.astype(float) for y in years}

    # Roles in CBO's tax unit.
    person_var("tax_unit_role_input", df.tax_unit_role.to_numpy().astype(str))
    person_var("parent_1_id", df.parent_1_id.to_numpy().astype(np.int64))
    person_var("parent_2_id", df.parent_2_id.to_numpy().astype(np.int64))

    # Demographics.
    person_var("age", df.age.to_numpy().astype(float))
    person_var("is_female", df.is_female.to_numpy().astype(bool))
    person_var("is_disabled", df.is_disabled.to_numpy().astype(bool))
    person_var("is_blind", df.is_blind.to_numpy().astype(bool))
    person_var("is_full_time_college_student", df.is_full_time_college_student.to_numpy().astype(bool))
    imm = df.immigration_status.to_numpy().astype(str)
    person_var("immigration_status", imm)
    person_var("years_since_us_entry", df.years_since_us_entry.to_numpy().astype(float))
    # SSN type: citizens and LPRs hold work-valid SSNs; people not lawfully
    # present are treated as having none (no EITC/CTC for them).
    ssn = np.where(imm == "CITIZEN", "CITIZEN",
                   np.where(imm == "UNDOCUMENTED", "NONE", "NON_CITIZEN_VALID_EAD"))
    person_var("ssn_card_type", ssn)

    # Medicare's disability route: PolicyEngine needs 24 months of SSDI. CPS
    # does not record months, so SSDI recipients under 65 who report Medicare
    # at interview are given 24 months; other SSDI recipients 0 (waiting period).
    ssdi = df.social_security_disability.to_numpy() > 0
    months = np.where(ssdi & df.reports_medicare.to_numpy().astype(bool), 24, 0)
    person_var("months_receiving_social_security_disability", months.astype(float))

    # SSI: use reported receipt, not PolicyEngine's simulated SSI, for the
    # SSI-linked Medicaid pathway. Non-reporters do not take up SSI.
    ssi_rec = df.receives_ssi.to_numpy().astype(bool)
    person_var("takes_up_ssi_if_eligible", ssi_rec)
    for y in years:
        for m in range(1, 13):
            data.setdefault("receives_ssi", {})[f"{y}-{m:02d}"] = ssi_rec

    # Incomes: same nominal 2025 values in both years.
    for col, var in INCOME_MAP.items():
        v = df[col].to_numpy().astype(float)
        data[var] = {TAX_YEAR: v.copy(), COV_YEAR: v.copy()}
    if wage_bump is not None:
        data["employment_income_before_lsr"][TAX_YEAR] = (
            data["employment_income_before_lsr"][TAX_YEAR] + wage_bump
        )
    return data


def make_sim(data):
    ds = type(
        "HISIM2PersonFile",
        (Dataset,),
        {
            "name": "hisim2_asec2026",
            "label": "HISIM2 base file, CPS ASEC 2026",
            "data_format": Dataset.TIME_PERIOD_ARRAYS,
            "file_path": "in_memory_hisim2",
            "time_period": TAX_YEAR,
            "load": lambda self, *a, **k: data,
        },
    )()
    return Microsimulation(dataset=ds)


def calc(sim, var, period, to_person=True):
    out = sim.calculate(var, period, map_to="person" if to_person else None)
    return np.asarray(out.values if hasattr(out, "values") else out)


def tax_outputs(sim):
    y = TAX_YEAR
    o = {}
    o["pe_filing_status"] = calc(sim, "filing_status", y).astype(str)
    o["pe_wages"] = calc(sim, "employment_income", y)
    o["pe_agi"] = calc(sim, "adjusted_gross_income", y)
    o["pe_aca_magi"] = calc(sim, "aca_magi", y)
    o["pe_medicaid_magi_tu"] = calc(sim, "medicaid_magi", y)
    o["pe_taxable_income"] = calc(sim, "taxable_income", y)
    o["pe_fed_income_tax"] = calc(sim, "income_tax", y)
    o["pe_fed_income_tax_before_refundable"] = calc(sim, "income_tax_before_refundable_credits", y)
    o["pe_eitc"] = calc(sim, "eitc", y)
    o["pe_refundable_ctc"] = calc(sim, "refundable_ctc", y)
    o["pe_state_income_tax"] = calc(sim, "state_income_tax", y)
    # PolicyEngine's employee payroll tax: FICA, the Additional Medicare Tax, and
    # state payroll taxes (disability insurance, paid leave) in the states that have them.
    o["pe_employee_payroll_tax_tu"] = calc(sim, "employee_payroll_tax", y)
    o["pe_state_payroll_tax_tu"] = calc(sim, "employee_state_payroll_tax", y)
    # Each worker's own state payroll taxes, and the unit's Additional Medicare Tax (head and spouse only).
    o["pe_state_payroll_tax_person"] = sum(calc(sim, v, y) for v in EMPLOYEE_STATE_PAYROLL_TAX_COMPONENTS)
    o["pe_additional_medicare_tax_tu"] = calc(sim, "additional_medicare_tax", y)
    o["pe_employee_payroll_tax_person"] = calc(sim, "employee_social_security_tax", y, ) + calc(
        sim, "employee_medicare_tax", y
    )
    o["pe_self_employment_tax_person"] = calc(sim, "self_employment_tax", y)
    o["pe_taxable_self_employment"] = calc(sim, "taxable_self_employment_income", y)
    return o


def eligibility_outputs(sim):
    y = COV_YEAR
    o = {}
    o["pe_aca_magi_2026"] = calc(sim, "aca_magi", y)
    # PTC: MAGI over the prior-year (2025) guideline, as Form 8962 uses for 2026.
    o["pe_aca_magi_fpl_pct"] = 100 * calc(sim, "aca_magi_fraction", y)
    # Medicaid/CHIP: tax unit MAGI over the 2026 guideline, and the person's
    # Medicaid-household income level (42 CFR 435.603 household rules).
    o["pe_tu_medicaid_fpl_pct"] = 100 * calc(sim, "tax_unit_medicaid_income_level", y)
    o["pe_medicaid_income_level"] = calc(sim, "medicaid_income_level", y)
    o["pe_medicaid_eligible"] = calc(sim, "is_medicaid_eligible", y).astype(bool)
    cat = calc(sim, "medicaid_category", y).astype(str)
    o["pe_medicaid_category"] = cat
    grp = np.array([MEDICAID_GROUP.get(c, "other") for c in cat])
    o["pe_medicaid_group"] = np.where(o["pe_medicaid_eligible"], grp, "not_eligible")
    o["pe_chip_eligible"] = calc(sim, "is_chip_eligible", y).astype(bool)
    o["pe_chip_category"] = calc(sim, "chip_category", y).astype(str)
    o["pe_medicare_eligible"] = calc(sim, "is_medicare_eligible", y).astype(bool)
    # PTC eligibility: income/tax-family test AND the Marketplace conditions
    # (immigration status, not eligible for Medicaid/CHIP/Medicare, not in the
    # coverage gap). ESI offers are not supplied, so they do not disqualify.
    before = calc(sim, "is_aca_ptc_eligible_before_premium", y).astype(bool)
    enrollee = calc(sim, "is_aca_marketplace_enrollee", y).astype(bool)
    o["pe_ptc_eligible"] = before & enrollee
    # Credit if every eligible tax-family member enrolled in the benchmark plan.
    o["pe_ptc_amount_tu"] = calc(sim, "aca_ptc_before_filing_gate", y)
    o["pe_slcsp_tu"] = calc(sim, "aca_ptc_slcsp", y)
    return o


def run_in_parts(df, args):
    """Run this script on separate sets of households at the same time and join the
    results in input order. Households don't affect each other, so the answers are
    the same as in a single run."""
    jobs = min(args.jobs, df.household_id.nunique())
    part = pd.factorize(df.household_id)[0] % jobs
    with tempfile.TemporaryDirectory() as tmp:
        runs = []
        for i in range(jobs):
            src, dst = f"{tmp}/in_{i}.csv", f"{tmp}/out_{i}.csv"
            df[part == i].to_csv(src, index=False)
            cmd = [sys.executable, sys.argv[0], "--input", src, "--output", dst] + ["--no-mtr"] * args.no_mtr
            runs.append((dst, subprocess.Popen(cmd)))
        codes = [r.wait() for _, r in runs]
        if any(codes):
            sys.exit(f"a part failed (exit codes {codes})")
        res = pd.concat([pd.read_csv(dst, dtype=str, keep_default_na=False) for dst, _ in runs])
    res = res.set_index(res.person_id.astype(np.int64)).loc[df.person_id.to_numpy()]
    res.to_csv(args.output, index=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--output", required=True)
    ap.add_argument("--no-mtr", action="store_true", help="skip the marginal-rate perturbation runs")
    ap.add_argument("--jobs", type=int, default=1, help="split the households across this many processes")
    args = ap.parse_args()

    t0 = time.time()
    pe_version = importlib.metadata.version("policyengine-us")
    log(f"policyengine-us {pe_version}")
    df = pd.read_csv(args.input)
    log(f"read {len(df):,} people, {df.household_id.nunique():,} households, {df.tax_unit_id.nunique():,} tax units")
    if df.person_id.duplicated().any():
        sys.exit("duplicate person_id")
    if df.isna().any().any():
        sys.exit("missing values in input: " + ", ".join(df.columns[df.isna().any()]))
    # Each tax unit and marital unit must sit inside one household.
    for ent in ["tax_unit_id", "marital_unit_id", "family_id", "spm_unit_id"]:
        n = df.groupby(ent).household_id.nunique()
        if (n > 1).any():
            sys.exit(f"{ent}: {(n > 1).sum()} groups span households")
    roles = df.groupby("tax_unit_id").tax_unit_role.agg(
        heads=lambda r: (r == "HEAD").sum(), spouses=lambda r: (r == "SPOUSE").sum()
    )
    if ((roles.heads != 1) | (roles.spouses > 1)).any():
        sys.exit("tax units must have exactly one HEAD and at most one SPOUSE")

    if args.jobs > 1 and df.household_id.nunique() > 1:
        run_in_parts(df, args)
        log(f"wrote {args.output} ({len(df):,} rows) in {time.time() - t0:.0f}s total")
        return

    sim = make_sim(build_data(df))
    log(f"built simulation in {time.time() - t0:.0f}s")

    # Sanity: PolicyEngine's persons are in input order.
    pe_pid = calc(sim, "person_id", TAX_YEAR)
    if not np.array_equal(pe_pid.astype(np.int64), df.person_id.to_numpy().astype(np.int64)):
        sys.exit("PolicyEngine person order differs from input order")
    # Sanity: the roles were taken as supplied.
    head = calc(sim, "is_tax_unit_head", TAX_YEAR).astype(bool)
    spouse = calc(sim, "is_tax_unit_spouse", TAX_YEAR).astype(bool)
    if not (np.array_equal(head, (df.tax_unit_role == "HEAD").to_numpy())
            and np.array_equal(spouse, (df.tax_unit_role == "SPOUSE").to_numpy())):
        sys.exit("PolicyEngine did not use the supplied tax unit roles")

    out = {"person_id": df.person_id.to_numpy()}
    out.update(tax_outputs(sim))
    log(f"tax year {TAX_YEAR} computed ({time.time() - t0:.0f}s)")
    out.update(eligibility_outputs(sim))
    log(f"coverage year {COV_YEAR} eligibility computed ({time.time() - t0:.0f}s)")

    # Marginal rates on wages: +$100 to every head's wages in one run and to
    # every spouse's in another (tax units are independent, so all heads can
    # move at once; head and spouse cannot). Rate = change in tax / 100.
    fed_mtr = np.full(len(df), np.nan)
    fed_pay_mtr = np.full(len(df), np.nan)
    if not args.no_mtr:
        base_fed = out["pe_fed_income_tax"]
        # Federal payroll tax only: the ledger counts this rate as federal revenue.
        base_pay_tu = out["pe_employee_payroll_tax_tu"] - out["pe_state_payroll_tax_tu"]
        for role in ["HEAD", "SPOUSE"]:
            who = (df.tax_unit_role == role).to_numpy()
            bump = np.where(who, PERTURB, 0.0)
            s2 = make_sim(build_data(df, wage_bump=bump))
            fed2 = calc(s2, "income_tax", TAX_YEAR)
            pay2 = calc(s2, "employee_payroll_tax", TAX_YEAR) - calc(s2, "employee_state_payroll_tax", TAX_YEAR)
            fed_mtr[who] = ((fed2 - base_fed) / PERTURB)[who]
            fed_pay_mtr[who] = ((fed2 + pay2 - base_fed - base_pay_tu) / PERTURB)[who]
            del s2
            log(f"marginal-rate run for {role.lower()}s done ({time.time() - t0:.0f}s)")
    out["pe_fed_mtr_wages"] = fed_mtr
    out["pe_fed_payroll_mtr_wages"] = fed_pay_mtr

    res = pd.DataFrame(out)
    # Dependents have no own return in this setup: their marginal rate is NA in
    # the file, written as -99 so the CSV has no blanks (R recodes to NA).
    res["pe_fed_mtr_wages"] = res["pe_fed_mtr_wages"].fillna(-99)
    res["pe_fed_payroll_mtr_wages"] = res["pe_fed_payroll_mtr_wages"].fillna(-99)
    res["pe_version"] = pe_version
    res.to_csv(args.output, index=False)
    log(f"wrote {args.output} ({len(res):,} rows) in {time.time() - t0:.0f}s total")


if __name__ == "__main__":
    main()
