"""Stage PROMPT v0.3.5 empirical inputs from raw local downloads.

Standalone data-staging script (does not modify choice_model/R/, configs, or
existing offer_margins.csv). Produces four verified CSVs:
  1. data/raw/meps_ic_2025_2026-12-09/offer_margins_ib2.csv
       MEPS-IC 2025 Table I.B.2 and Table I.B.2.a (estimates + SEs + flags;
       national, industry, firm_age, low_wage sections; same schema as
       offer_margins.csv).
  2. choice_model/data/bds_firm_deaths_2017_2022.csv
       Census BDS 2017-2022 annual + pooled employment-weighted firm death
       rates and firm age 0-1 employment/firm shares by PROMPT firm-size bins.
  3. data/raw/meps_ic_hist_2026-12-19/meps_ic_series1_2008_2019.csv
       MEPS-IC Series I 2008-2019 (I.A.2, I.B.1, I.B.2, I.B.2.a; est + SE).
  4. data/raw/meps_ic_hist_2026-12-19/meps_ic_series2_state_2012_2019.csv
       MEPS-IC Series II 2012-2019 (II.B.1, II.B.2, II.B.2.a; state x size;
       est + SE).
"""
from collections import Counter
import csv
from html.parser import HTMLParser
import json
import math
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[2]

MEPS25_DIR = ROOT / "data/raw/meps_ic_2025_2026-12-09"
MEPS25_PDF = MEPS25_DIR / "ic25_ia_g.pdf"
MEPS25_OUT = MEPS25_DIR / "offer_margins_ib2.csv"

BDS_DIR = ROOT / "data/raw/bds_2022_2026-12-19"
BDS_DEATHS_JSON = BDS_DIR / "bds_empszfii_2017_2022.json"
BDS_FAGE_JSON = BDS_DIR / "bds_fage_empszfii_2017_2022.json"
BDS_OUT = ROOT / "choice_model/data/bds_firm_deaths_2017_2022.csv"

HIST_DIR = ROOT / "data/raw/meps_ic_hist_2026-12-19"
HIST_S1_OUT = HIST_DIR / "meps_ic_series1_2008_2019.csv"
HIST_S2_OUT = HIST_DIR / "meps_ic_series2_state_2012_2019.csv"

SIZE_COLS = ("all", "lt10", "s10_24", "s25_99", "s100_999", "s1000p", "lt50", "s50p")
PDF_CELL_RE = re.compile(r"(?<!\S)(--|[\d,]+(?:\.\d+)?%?)(?:\s*(\*))?(?!\S)")
HTML_CELL_RE = re.compile(r"^(--|[\d,]+(?:\.\d+)?%?)(?:\s*(\*))?$")


# ---------------------------------------------------------------------------
# 1. MEPS-IC 2025 Table I.B.2 and Table I.B.2.a from ic25_ia_g.pdf
# ---------------------------------------------------------------------------
MEPS25_TABLES = {
    "I.B.2": "emp_in_offering_estab_percent",
    "I.B.2.a": "emp_elig_at_offering_estab_percent",
}
MEPS25_SECTIONS = {
    "Industry group **": "industry",
    "Age of firm": "firm_age",
    "Percent low-wage employees": "low_wage",
}


def stage_meps25_ib2():
    if not MEPS25_PDF.exists():
        raise FileNotFoundError(f"Missing {MEPS25_PDF}")
    pages = subprocess.check_output(
        ["pdftotext", "-layout", str(MEPS25_PDF), "-"], text=True
    ).split("\f")

    rows = []
    for table, measure in MEPS25_TABLES.items():
        relevant = [p for p in pages if p.lstrip().startswith(f"Table {table} ")]
        if len(relevant) != 2 or "Standard errors" not in relevant[1].lstrip().splitlines()[0]:
            raise ValueError(f"{table}: expected 1 estimate page + 1 SE page, found {len(relevant)}")
        for statistic, page in zip(("estimate", "se"), relevant, strict=True):
            section = "national"
            for line in page.splitlines()[1:]:
                if not line.strip():
                    continue
                if line.lstrip().startswith(("Source:", "Note:")):
                    break
                parts = re.split(r"\s{2,}", line.strip(), maxsplit=1)
                label = parts[0]
                if len(parts) == 1:
                    section = MEPS25_SECTIONS.get(label, "other")
                    continue
                cells = PDF_CELL_RE.findall(parts[1])
                if len(cells) != len(SIZE_COLS):
                    continue
                if label == "United States":
                    section = "national"
                if section == "other":
                    continue
                for col, (raw_val, star) in zip(SIZE_COLS, cells, strict=True):
                    val = "" if raw_val == "--" else raw_val.replace(",", "").rstrip("%")
                    flag = "suppressed" if raw_val == "--" else ("unreliable" if star else "")
                    rows.append((table, measure, statistic, section, label, col, val, flag))

    # Sanity checks
    for table in MEPS25_TABLES:
        for stat in ("estimate", "se"):
            nat = [r for r in rows if r[0] == table and r[2] == stat and r[3] == "national" and r[5] == "all"]
            if len(nat) != 1 or not nat[0][6]:
                raise ValueError(f"{table} ({stat}): missing/empty national total")
        secs = {r[3] for r in rows if r[0] == table}
        expected_secs = {"national", "industry", "firm_age", "low_wage"}
        if secs != expected_secs:
            raise ValueError(f"{table}: expected sections {expected_secs}, got {secs}")

    with MEPS25_OUT.open("w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(("table", "measure", "statistic", "section", "label", "column", "value", "flag"))
        w.writerows(rows)

    flags = Counter(r[7] for r in rows if r[7])
    nat_ib2 = {r[5]: r[6] for r in rows if r[0] == "I.B.2" and r[2] == "estimate" and r[3] == "national"}
    nat_ib2a = {r[5]: r[6] for r in rows if r[0] == "I.B.2.a" and r[2] == "estimate" and r[3] == "national"}
    print(f"[1/3] Wrote {MEPS25_OUT.relative_to(ROOT)}: {len(rows)} rows, flags={dict(flags)}")
    print(f"      I.B.2   US est: all={nat_ib2['all']}%, lt10={nat_ib2['lt10']}%, 10-24={nat_ib2['s10_24']}%, "
          f"25-99={nat_ib2['s25_99']}%, 100-999={nat_ib2['s100_999']}%, 1000+={nat_ib2['s1000p']}%")
    print(f"      I.B.2.a US est: all={nat_ib2a['all']}%, lt10={nat_ib2a['lt10']}%, 10-24={nat_ib2a['s10_24']}%, "
          f"25-99={nat_ib2a['s25_99']}%, 100-999={nat_ib2a['s100_999']}%, 1000+={nat_ib2a['s1000p']}%")


# ---------------------------------------------------------------------------
# 2. Census BDS 2017-2022 firm death rates & firm age 0-1 shares by size
# ---------------------------------------------------------------------------
BDS_BINS = (
    ("lt25", "1-19", ("612", "620", "630")),
    ("s25_99", "20-99", ("640",)),
    ("s100_999", "100-999", ("649", "658")),
    ("s1000p", "1000+", ("661", "671", "672", "680")),
    ("all", "All", ("001",)),
)
EXPECTED_POOLED_DEATH_RATES = {
    "lt25": 0.05472,
    "s25_99": 0.03247,
    "s100_999": 0.01534,
    "s1000p": 0.00131,
}
EXPECTED_TEMP_MULT = {
    "lt25": 0.411,
    "s25_99": 0.371,
    "s100_999": 0.338,
    "s1000p": 0.309,
}


def stage_bds():
    d1 = json.loads(BDS_DEATHS_JSON.read_text())
    d2 = json.loads(BDS_FAGE_JSON.read_text())

    # Note: BDS API JSON repeats YEAR column; index explicitly by first occurrence.
    h1 = d1[0]
    i1 = {k: h1.index(k) for k in ("YEAR", "EMPSZFII", "EMP", "FIRMDEATH_EMP", "FIRM", "FIRMDEATH_FIRMS", "ESTAB", "ESTABS_ENTRY", "ESTABS_EXIT")}
    h2 = d2[0]
    i2 = {k: h2.index(k) for k in ("YEAR", "FAGE", "EMPSZFII", "EMP", "FIRM", "ESTAB")}

    years = sorted({r[i1["YEAR"]] for r in d1[1:]})
    if years != ["2017", "2018", "2019", "2020", "2021", "2022"]:
        raise ValueError(f"Unexpected BDS years: {years}")

    # Index raw counts by (year, empszfii) and (year, fage, empszfii)
    deaths_by = {}
    for r in d1[1:]:
        key = (r[i1["YEAR"]], r[i1["EMPSZFII"]])
        deaths_by[key] = {
            "emp": int(r[i1["EMP"]]),
            "firmdeath_emp": int(r[i1["FIRMDEATH_EMP"]]),
            "firms": int(r[i1["FIRM"]]),
            "firmdeath_firms": int(r[i1["FIRMDEATH_FIRMS"]]),
            "estab": int(r[i1["ESTAB"]]),
            "estabs_entry": int(r[i1["ESTABS_ENTRY"]]),
            "estabs_exit": int(r[i1["ESTABS_EXIT"]]),
        }

    fage_by = {}
    for r in d2[1:]:
        key = (r[i2["YEAR"]], r[i2["FAGE"]], r[i2["EMPSZFII"]])
        fage_by[key] = {
            "emp": int(r[i2["EMP"]]),
            "firms": int(r[i2["FIRM"]]),
            "estab": int(r[i2["ESTAB"]]),
        }

    def agg_period(period_label, yr_list, size_bin, size_label, codes):
        emp = sum(deaths_by[(y, c)]["emp"] for y in yr_list for c in codes)
        d_emp = sum(deaths_by[(y, c)]["firmdeath_emp"] for y in yr_list for c in codes)
        firms = sum(deaths_by[(y, c)]["firms"] for y in yr_list for c in codes)
        d_firms = sum(deaths_by[(y, c)]["firmdeath_firms"] for y in yr_list for c in codes)
        estab = sum(deaths_by[(y, c)]["estab"] for y in yr_list for c in codes)
        e_ent = sum(deaths_by[(y, c)]["estabs_entry"] for y in yr_list for c in codes)
        e_ext = sum(deaths_by[(y, c)]["estabs_exit"] for y in yr_list for c in codes)

        # Verify fage FAGE=001 total matches deaths_by emp
        fage_tot_emp = sum(fage_by[(y, "001", c)]["emp"] for y in yr_list for c in codes)
        if fage_tot_emp != emp:
            raise ValueError(f"BDS EMP mismatch {period_label} {size_bin}: {fage_tot_emp} != {emp}")

        emp_a0 = sum(fage_by.get((y, "010", c), {"emp": 0})["emp"] for y in yr_list for c in codes)
        emp_a1 = sum(fage_by.get((y, "020", c), {"emp": 0})["emp"] for y in yr_list for c in codes)
        emp_a01 = emp_a0 + emp_a1
        firms_a01 = sum(fage_by.get((y, fa, c), {"firms": 0})["firms"]
                        for y in yr_list for fa in ("010", "020") for c in codes)

        emp_rate = d_emp / emp
        firm_rate = d_firms / firms
        age01_emp_sh = emp_a01 / emp
        age01_firm_sh = firms_a01 / firms
        temp_mult = 1.0 - math.exp(-(0.122 + emp_rate) * 3.0)

        return {
            "period": period_label,
            "size_bin": size_bin,
            "bds_empszfii_codes": "+".join(codes),
            "bds_size_label": size_label,
            "emp": emp,
            "firmdeath_emp": d_emp,
            "emp_death_rate": f"{emp_rate:.6f}",
            "firms": firms,
            "firmdeath_firms": d_firms,
            "firm_death_rate": f"{firm_rate:.6f}",
            "estab": estab,
            "estabs_entry": e_ent,
            "estabs_exit": e_ext,
            "emp_age0": emp_a0,
            "emp_age1": emp_a1,
            "emp_age0_1": emp_a01,
            "age0_1_emp_share": f"{age01_emp_sh:.6f}",
            "firms_age0_1": firms_a01,
            "age0_1_firm_share": f"{age01_firm_sh:.6f}",
            "offer_temp_mult_T3_r122": f"{temp_mult:.6f}",
        }

    out_rows = []
    # Pooled 2017-2022 first, then annual 2017..2022
    for size_bin, size_label, codes in BDS_BINS:
        out_rows.append(agg_period("2017-2022", years, size_bin, size_label, codes))
    for y in years:
        for size_bin, size_label, codes in BDS_BINS:
            out_rows.append(agg_period(y, [y], size_bin, size_label, codes))

    # Strict verification against preregistered/locked values
    pooled = {r["size_bin"]: r for r in out_rows if r["period"] == "2017-2022"}
    part_emp = sum(pooled[k]["emp"] for k in ("lt25", "s25_99", "s100_999", "s1000p"))
    if part_emp != pooled["all"]["emp"]:
        raise ValueError(f"BDS size partition EMP {part_emp} != all {pooled['all']['emp']}")
    for k, target in EXPECTED_POOLED_DEATH_RATES.items():
        got = float(pooled[k]["emp_death_rate"])
        if round(got, 5) != target:
            raise ValueError(f"BDS death rate mismatch for {k}: got {got:.6f}, expected {target:.5f}")
    for k, target_m in EXPECTED_TEMP_MULT.items():
        got_m = float(pooled[k]["offer_temp_mult_T3_r122"])
        if round(got_m, 3) != target_m:
            raise ValueError(f"BDS offer_temp_mult mismatch for {k}: got {got_m:.6f}, expected {target_m:.3f}")

    fieldnames = list(out_rows[0].keys())
    with BDS_OUT.open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames, lineterminator="\n")
        w.writeheader()
        w.writerows(out_rows)

    print(f"[2/3] Wrote {BDS_OUT.relative_to(ROOT)}: {len(out_rows)} rows (pooled + 6 annual x 5 bins)")
    for k in ("lt25", "s25_99", "s100_999", "s1000p", "all"):
        r = pooled[k]
        print(f"      2017-22 {k:8s}: emp_death_rate={float(r['emp_death_rate']):.5f} "
              f"(m_s={float(r['offer_temp_mult_T3_r122']):.4f}), "
              f"age0_1_emp_share={float(r['age0_1_emp_share']):.5f}, "
              f"age0_1_firm_share={float(r['age0_1_firm_share']):.5f}")


# ---------------------------------------------------------------------------
# 3. Historical MEPS-IC HTML tables (Series I 2008-2019 & Series II 2012-2019)
# ---------------------------------------------------------------------------
class SimpleTableParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.tables = []
        self._in_table = False
        self._in_tr = False
        self._in_cell = False
        self._cur_table = []
        self._cur_row = []
        self._cur_cell = []

    def handle_starttag(self, tag, attrs):
        t = tag.lower()
        if t == "table":
            self._in_table = True
            self._cur_table = []
        elif t == "tr" and self._in_table:
            self._in_tr = True
            self._cur_row = []
        elif t in ("td", "th") and self._in_tr:
            self._in_cell = True
            self._cur_cell = []

    def handle_endtag(self, tag):
        t = tag.lower()
        if t in ("td", "th") and self._in_cell:
            self._in_cell = False
            self._cur_row.append(" ".join("".join(self._cur_cell).split()))
        elif t == "tr" and self._in_tr:
            self._in_tr = False
            if self._cur_row:
                self._cur_table.append(self._cur_row)
        elif t == "table" and self._in_table:
            self._in_table = False
            self.tables.append(self._cur_table)

    def handle_data(self, data):
        if self._in_cell:
            self._cur_cell.append(data)


S1_TABLE_META = {
    "tia2": ("I.A.2", "offer_percent"),
    "tib1": ("I.B.1", "employees"),
    "tib2": ("I.B.2", "emp_in_offering_estab_percent"),
    "tib2a": ("I.B.2.a", "emp_elig_at_offering_estab_percent"),
}
S2_TABLE_META = {
    "tiib1": ("II.B.1", "employees"),
    "tiib2": ("II.B.2", "emp_in_offering_estab_percent"),
    "tiib2a": ("II.B.2.a", "emp_elig_at_offering_estab_percent"),
}
S1_SECTION_MAP = {
    "Industry group **": "industry",
    "Ownership": "ownership",
    "Age of firm": "firm_age",
    "Multi/single status": "multi_single",
    "Percent full-time employees": "full_time",
    "Union presence": "union",
    "Percent low wage employees": "low_wage",
    "Percent low-wage employees": "low_wage",
    "Percent women employees": "women",
    "Percent age 50 or older employees": "age_50p",
}


def parse_html_cell(raw_text, context):
    m = HTML_CELL_RE.match(raw_text)
    if not m:
        raise ValueError(f"Unrecognized cell {raw_text!r} in {context}")
    token, star = m.groups()
    if token == "--":
        return "", "suppressed"
    val = token.replace(",", "").rstrip("%")
    flag = "unreliable" if star else ""
    return val, flag


def parse_html_tables(path):
    p = SimpleTableParser()
    p.feed(path.read_text(errors="replace"))
    if len(p.tables) != 2:
        raise ValueError(f"{path}: expected 2 tables (est + SE), found {len(p.tables)}")
    for ti, tbl in enumerate(p.tables):
        if len(tbl[0]) != 9:
            raise ValueError(f"{path} table {ti}: expected 9 header columns, found {len(tbl[0])}")
    return p.tables


def stage_meps_hist():
    # --- Series 1 (2008-2019) ---
    s1_files = sorted((HIST_DIR / "series_1").glob("*/*.htm"))
    if len(s1_files) != 48:
        raise ValueError(f"Expected 48 Series 1 HTML files, found {len(s1_files)}")

    s1_rows = []
    for path in s1_files:
        year = int(path.parent.name)
        stem = path.stem.lower()
        table, measure = S1_TABLE_META[stem]
        tables = parse_html_tables(path)
        for statistic, tbl in zip(("estimate", "se"), tables, strict=True):
            section = "national"
            for r in tbl[1:]:
                if len(r) == 1:
                    if r[0] not in S1_SECTION_MAP:
                        raise ValueError(f"Unknown Series 1 section {r[0]!r} in {path}")
                    section = S1_SECTION_MAP[r[0]]
                    continue
                if len(r) != 9:
                    raise ValueError(f"Unexpected row len {len(r)} in {path}: {r}")
                label = r[0]
                if label == "United States":
                    section = "national"
                for col, raw_cell in zip(SIZE_COLS, r[1:], strict=True):
                    val, flag = parse_html_cell(raw_cell, f"{path} {statistic} {label} {col}")
                    s1_rows.append((year, table, measure, statistic, section, label, col, val, flag))

    # --- Series 2 (2012-2019) ---
    s2_files = sorted((HIST_DIR / "series_2").glob("*/*.htm"))
    if len(s2_files) != 24:
        raise ValueError(f"Expected 24 Series 2 HTML files, found {len(s2_files)}")

    s2_rows = []
    for path in s2_files:
        year = int(path.parent.name)
        stem = path.stem.lower()
        table, measure = S2_TABLE_META[stem]
        tables = parse_html_tables(path)
        for statistic, tbl in zip(("estimate", "se"), tables, strict=True):
            division = "United States"
            states_seen = 0
            for r in tbl[1:]:
                if len(r) == 1:
                    division = r[0].rstrip(":").strip()
                    continue
                if len(r) != 9:
                    raise ValueError(f"Unexpected row len {len(r)} in {path}: {r}")
                state = r[0]
                div_val = "United States" if state == "United States" else division
                states_seen += 1
                for col, raw_cell in zip(SIZE_COLS, r[1:], strict=True):
                    val, flag = parse_html_cell(raw_cell, f"{path} {statistic} {state} {col}")
                    s2_rows.append((year, table, measure, statistic, div_val, state, col, val, flag))
            if states_seen != 52:
                raise ValueError(f"{path} ({statistic}): expected 52 geo rows (US+50+DC), got {states_seen}")

    # Cross-series verification: Series 2 US totals must match Series 1 US totals (2012-2019)
    s1_us = {
        (r[0], r[1].replace("I.", ""), r[3], r[6]): r[7]
        for r in s1_rows if r[4] == "national" and r[5] == "United States"
    }
    s2_us = {
        (r[0], r[1].replace("II.", ""), r[3], r[6]): r[7]
        for r in s2_rows if r[5] == "United States"
    }
    mismatches = 0
    for k, v2 in s2_us.items():
        if not v2:
            raise ValueError(f"Empty Series 2 US value for {k}")
        v1 = s1_us.get(k)
        if v1 != v2:
            mismatches += 1
    if mismatches:
        raise ValueError(f"Found {mismatches} US value mismatches between Series 1 and Series 2 (2012-2019)")

    # Verify all Series 1 national totals non-empty across all 12 years x 4 tables x 2 stats
    s1_nat_all = [r for r in s1_rows if r[4] == "national" and r[5] == "United States" and r[6] == "all" and r[7]]
    if len(s1_nat_all) != 12 * 4 * 2:
        raise ValueError(f"Expected 96 non-NA Series 1 national 'all' totals, got {len(s1_nat_all)}")

    with HIST_S1_OUT.open("w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(("year", "table", "measure", "statistic", "section", "label", "column", "value", "flag"))
        w.writerows(s1_rows)

    with HIST_S2_OUT.open("w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(("year", "table", "measure", "statistic", "division", "state", "column", "value", "flag"))
        w.writerows(s2_rows)

    s1_flags = Counter(r[8] for r in s1_rows if r[8])
    s2_flags = Counter(r[8] for r in s2_rows if r[8])
    s2_non_na_all = sum(1 for r in s2_rows if r[3] == "estimate" and r[6] == "all" and r[7])
    print(f"[3/3] Wrote {HIST_S1_OUT.relative_to(ROOT)}: {len(s1_rows)} rows "
          f"(48 files, 2008-2019), non-NA national 'all'={len(s1_nat_all)}/96, flags={dict(s1_flags)}")
    print(f"      Wrote {HIST_S2_OUT.relative_to(ROOT)}: {len(s2_rows)} rows "
          f"(24 files, 2012-2019, 52 geos/yr), non-NA state 'all' est={s2_non_na_all}/{8*3*52}, "
          f"flags={dict(s2_flags)}, Series1==Series2 US check: 0 mismatches ({len(s2_us)} cells)")


if __name__ == "__main__":
    stage_meps25_ib2()
    stage_bds()
    stage_meps_hist()
    print("ALL PHASE 1 STAGING CHECKS PASSED.")
