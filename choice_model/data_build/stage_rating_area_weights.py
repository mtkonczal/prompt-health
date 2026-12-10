"""Join CMS county plan selections to CMS's individual-market rating areas."""
import argparse
from collections import defaultdict
import csv
from pathlib import Path
import re
import unicodedata

from bs4 import BeautifulSoup


def normalize(name):
    name = re.sub(r"\s+(county|parish|borough|census area|municipality)$", "", name, flags=re.I)
    name = unicodedata.normalize("NFKD", name.casefold())
    return re.sub("[^a-z0-9]", "", name)


def crosswalk(directory, states):
    county, zip_area = {}, {}
    for state in sorted(states):
        html = (directory / f"{state}.html").read_text()
        table = BeautifulSoup(html, "html.parser").select_one(".rxbodyfield table")
        for row in table.select("tr")[1:]:
            area, name, *zip3 = [cell.get_text(" ", strip=True) for cell in row.find_all("td")]
            area = f"Rating Area {int(re.search(r'\d+', area).group())}"
            if name:
                key = (state, normalize(name))
                if key in county and county[key] != area:
                    raise ValueError(f"Conflicting areas for {key}")
                county[key] = area
            elif zip3:
                zip_area[state, zip3[0]] = area
    return county, zip_area


def weights(directory, oep, rates):
    with rates.open() as stream:
        areas = {(row["state"], row["rating_area"]) for row in csv.DictReader(stream)}
    county, zip_area = crosswalk(directory, {key[0] for key in areas})

    # The Census 2020 relationship file supplies county FIPS and names. In
    # Alaska, apportion county selections across ZIP3 areas by ZCTA overlap
    # land area. Public county enrollment alone cannot identify ZIP3 shares.
    names, overlap = {}, defaultdict(lambda: defaultdict(float))
    with (directory / "zcta_county_2020.txt").open(encoding="utf-8-sig") as stream:
        for row in csv.DictReader(stream, delimiter="|"):
            fips = row["GEOID_COUNTY_20"]
            if not fips:
                continue
            names[fips] = normalize(row["NAMELSAD_COUNTY_20"])
            zip3 = row["GEOID_ZCTA5_20"][:3]
            if fips.startswith("02") and ("AK", zip3) in zip_area:
                overlap[fips][zip_area["AK", zip3]] += float(row["AREALAND_PART"])

    # CMS labels a few counties with spelling variants.
    aliases = {("IN", "daviess"): "davless", ("IN", "delaware"): "deleware",
               ("IN", "dubois"): "dubols", ("IN", "kosciusko"): "kosclusko",
               ("KS", "chautauqua"): "chautaugua", ("LA", "vermilion"): "vermillion",
               ("ND", "traill"): "trail", ("OH", "gallia"): "galia"}
    locations = defaultdict(float)
    unmatched = []
    with oep.open(encoding="utf-8-sig") as stream:
        for row in csv.DictReader(stream):
            state, fips = row["State_Abrvtn"], row["County_FIPS_Cd"]
            if not (fips.isdigit() and state in {key[0] for key in areas}):
                continue
            val = row["Cnsmr"].strip().replace(",", "")
            if not val.isdigit():
                continue
            n = int(val)
            if state == "AK" and overlap[fips]:
                total = sum(overlap[fips].values())
                for area, part in overlap[fips].items():
                    locations[state, area] += n * part / total
                continue
            name = names.get(fips)
            if state == "MO" and fips == "29510":
                name = "stlouiscity"
            area = county.get((state, name)) or county.get((state, aliases.get((state, name))))
            if area is None:
                unmatched.append((state, fips, name, n))
            else:
                locations[state, area] += n
    if unmatched:
        raise ValueError(f"Unmatched CMS county rows: {unmatched}")
    if unknown := locations.keys() - areas:
        raise ValueError(f"CMS areas absent from PY2026 rate file: {sorted(unknown)}")
    for state, area in sorted(areas):
        yield state, area, locations[state, area]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("directory", "oep", "rates", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    rows = list(weights(args.directory, args.oep, args.rates))
    with args.output.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("state", "rating_area", "selections"))
        writer.writerows(rows)
