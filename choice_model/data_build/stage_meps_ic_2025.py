"""Extract 2025 MEPS-IC offer and population tables, including reliability flags."""
import argparse
import csv
from pathlib import Path
import re
import subprocess


MEASURES = {
    "I.A.1": ("I", "ic25_ia_g.pdf", "establishments"),
    "I.A.2": ("I", "ic25_ia_g.pdf", "offer_percent"),
    "I.B.1": ("I", "ic25_ia_g.pdf", "employees"),
    "V.A.2": ("V", "ic25_va_e.pdf", "offer_percent"),
    "VII.A.2": ("VII", "ic25_viia_e.pdf", "offer_percent"),
}
COLUMNS = {
    "I": ("all", "lt10", "s10_24", "s25_99", "s100_999", "s1000p", "lt50", "s50p"),
    "V": ("all", "agriculture_construction", "mining_manufacturing",
          "retail_other_services", "professional_services", "all_other"),
    "VII": ("all", "full_time_75p", "full_time_50_74", "full_time_lt50",
            "low_wage_50p", "low_wage_lt50"),
}
SECTIONS = {
    "Industry group **": "industry",
    "Percent low-wage employees": "low_wage",
}
CELL = re.compile(r"(?<!\S)(--|[\d,]+(?:\.\d+)?%?)(?:\s*(\*))?(?!\S)")


def extract(directory):
    pages = {
        file: subprocess.check_output(
            ["pdftotext", "-layout", str(directory / file), "-"], text=True
        ).split("\f")
        for file in sorted({entry[1] for entry in MEASURES.values()})
    }
    for table, (series, file, measure) in MEASURES.items():
        relevant = [p for p in pages[file] if p.lstrip().startswith(f"Table {table} ")]
        if len(relevant) != 2 or "Standard errors" not in relevant[1].splitlines()[0]:
            raise ValueError(f"{table}: expected one estimates page and one standard errors page")
        for statistic, page in zip(("estimate", "se"), relevant, strict=True):
            section = "national" if series == "I" else "geography"
            for line in page.splitlines()[1:]:
                if not line.strip():
                    continue
                if line.startswith(("Source:", "Note:")):
                    break
                label, *numbers = re.split(r"\s{2,}", line.strip(), maxsplit=1)
                if not numbers:
                    if series == "I":
                        section = SECTIONS.get(label, "other")
                    continue
                cells = CELL.findall(numbers[0])
                if len(cells) != len(COLUMNS[series]):
                    continue
                if label == "United States" and series == "I":
                    section = "national"
                if series == "I" and section == "other":
                    continue
                for column, (value, flag) in zip(COLUMNS[series], cells, strict=True):
                    yield (table, measure, statistic, section, label, column,
                           "" if value == "--" else value.replace(",", "").rstrip("%"),
                           "suppressed" if value == "--" else "unreliable" if flag else "")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    rows = list(extract(args.directory))
    for table in MEASURES:
        if not any(row[0] == table and row[4] == "United States" for row in rows):
            raise ValueError(f"{table}: missing national estimates")
    with args.output.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("table", "measure", "statistic", "section", "label", "column", "value", "flag"))
        writer.writerows(rows)
