"""Extract the 2026 child income limits from PolicyEngine US 2.153.8."""
import csv
import importlib.metadata as metadata
from datetime import date
from pathlib import Path

import yaml

distribution = metadata.distribution("policyengine-us")
if distribution.version != "2.153.8":
    raise ValueError(f"Expected policyengine-us 2.153.8, got {distribution.version}")
root = Path(distribution.locate_file("policyengine_us/parameters/gov/hhs"))
as_of = date(2026, 1, 1)
columns = {}
for category in ("infant", "young_child", "older_child", "chip"):
    path = ("chip/child" if category == "chip"
            else f"medicaid/eligibility/categories/{category}")
    with (root / path / "income_limit.yaml").open() as source:
        entries = yaml.safe_load(source)
    columns[category] = {
        state: values[max(day for day in values if day <= as_of)]
        for state, values in entries.items()
        if len(state) == 2 and state.isupper()
    }
states = (
    "AL AK | AZ AR CA | CO CT DE DC FL GA | HI ID IL IN IA KS KY LA ME MD "
    "MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA | RI SC SD TN TX "
    "UT VT VA | WA WV WI WY"
).split()
output = Path(__file__).parents[1] / "data" / "child_income_limits_2026.csv"
with output.open("w", newline="") as target:
    writer = csv.writer(target, lineterminator="\n")
    writer.writerow(["fips", "state", *columns])
    for fips, state in enumerate(states, 1):
        if state != "|":
            writer.writerow([fips, state, *(values[state] for values in columns.values())])
