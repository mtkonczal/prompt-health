"""Fetch and hash public primary papers, Census BDS API, and AHRQ MEPS-IC historical tables for PROMPT v0.3.5."""
import hashlib
import json
import os
from pathlib import Path
import sys
import urllib.request


UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) PROMPT-Health-Microsim/0.3.5"


MAX_BYTES = 100 * 1024 * 1024  # the largest source is about 36 MB


def fetch(url: str, dest: Path, timeout: int = 45, key: str = "", is_json: bool = False) -> dict:
    """Download url to dest. An existing dest is replaced only by a complete download.
    key is sent with the request and left out of everything that is recorded."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url + (f"&key={key}" if key else ""), headers={"User-Agent": UA})
    part = dest.with_name(dest.name + ".part")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            chunks, size = [], 0
            while chunk := resp.read(1 << 20):
                size += len(chunk)
                if size > MAX_BYTES:
                    raise ValueError(f"larger than {MAX_BYTES} bytes")
                chunks.append(chunk)
            status = getattr(resp, "status", 200)
            expected = resp.headers.get("Content-Length")
        data = b"".join(chunks)
        if expected is not None and size != int(expected):
            raise ValueError(f"got {size} of {expected} bytes")
        if is_json:
            json.loads(data)  # the Census API answers a missing key with an HTML page
        part.write_bytes(data)
        part.replace(dest)
        sha = hashlib.sha256(data).hexdigest()
        return {"ok": True, "url": url, "dest": str(dest), "status": status, "bytes": len(data), "sha256": sha}
    except Exception as exc:
        part.unlink(missing_ok=True)
        error = str(exc).replace(key, "KEY") if key else str(exc)
        return {"ok": False, "url": url, "dest": str(dest), "error": error}


def write_provenance(path: Path, header: str, records: list[dict]) -> None:
    lines = [header, "Retrieved 2026-12-19.", ""]
    for r in records:
        if r["ok"]:
            lines.append(f"{Path(r['dest']).name} | {r['bytes']} bytes | SHA-256 {r['sha256']}")
            lines.append(r["url"])
        else:
            lines.append(f"FAILED | {Path(r['dest']).name} | {r['url']} | {r['error']}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    # 1. Primary papers
    paper_jobs = [
        (
            "references/external/afg_2014_ces/CES-WP-14-01.pdf",
            "https://www2.census.gov/ces/wp/2014/CES-WP-14-01.pdf",
        ),
        (
            "references/external/abraham_2016_ha/CoveredCA_2016-11-17_packet.pdf",
            "https://board.coveredca.com/meetings/2016/11-17/Reports%20and%20Research%20Packet%20-%20Final.pdf",
        ),
        (
            "references/external/ahrq_meps_ic_briefs/stat492.shtml",
            "https://meps.ahrq.gov/data_files/publications/st492/stat492.shtml",
        ),
        (
            "references/external/ahrq_meps_ic_briefs/stat492.pdf",
            "https://meps.ahrq.gov/data_files/publications/st492/stat492.pdf",
        ),
        (
            "references/external/ahrq_meps_ic_briefs/stat503.shtml",
            "https://meps.ahrq.gov/data_files/publications/st503/stat503.shtml",
        ),
        (
            "references/external/ahrq_meps_ic_briefs/stat503.pdf",
            "https://meps.ahrq.gov/data_files/publications/st503/stat503.pdf",
        ),
        (
            "references/external/vistnes_2017_ha/pubmed_28874491.json",
            "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&id=28874491&retmode=xml",
        ),
        (
            "references/external/abraham_2016_ha/pubmed_27831556.xml",
            "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&id=27831556&retmode=xml",
        ),
        (
            "references/external/lennon_2021_sej/SEJ_Employer_Mandate.pdf",
            "https://www.conorjlennon.com/SEJ%20Employer%20Mandate.pdf",
        ),
    ]
    paper_res = [fetch(u, Path(d)) for d, u in paper_jobs]
    for d in {Path(r["dest"]).parent for r in paper_res}:
        sub = [r for r in paper_res if Path(r["dest"]).parent == d]
        write_provenance(d / "download_info.txt", f"Primary reference archive ({d.name})", sub)

    # 2. Census BDS API (2017-2022)
    bds_dir = Path("data/raw/bds_2022_2026-12-19")
    bds_api = "https://api.census.gov/data/timeseries/bds?get="
    bds_where = "&for=us:1" + "".join(f"&YEAR={yr}" for yr in range(2017, 2023))
    bds_jobs = [
        (
            bds_dir / "bds_empszfii_2017_2022.json",
            bds_api + "YEAR,EMPSZFII,EMP,FIRMDEATH_EMP,FIRM,FIRMDEATH_FIRMS,ESTAB,ESTABS_ENTRY,ESTABS_EXIT" + bds_where,
        ),
        (
            bds_dir / "bds_fage_empszfii_2017_2022.json",
            bds_api + "YEAR,FAGE,EMPSZFII,EMP,FIRM,ESTAB" + bds_where,
        ),
    ]
    census_key = os.environ.get("CENSUS_API_KEY", "")  # the API refuses requests without one
    bds_res = [fetch(u, d, key=census_key, is_json=True) for d, u in bds_jobs]
    write_provenance(bds_dir / "download_info.txt", "U.S. Census Bureau Business Dynamics Statistics (BDS) API, 2017-2022", bds_res)

    # 3. AHRQ MEPS-IC Series I national (2008-2019) & Series II state x firm size (2012-2019) HTML tables
    hist_dir = Path("data/raw/meps_ic_hist_2026-12-19")
    meps_res = []
    # Each AHRQ page holds both the estimates and the standard errors.
    # Series I: national offer rates & employment (tia2, tib1, tib2, tib2a) for 2008-2019
    for yr in range(2008, 2020):
        for tbl in ("tia2", "tib1", "tib2", "tib2a"):
            name = f"{tbl}.htm"
            url = f"https://meps.ahrq.gov/data_stats/summ_tables/insr/national/series_1/{yr}/{name}"
            dest = hist_dir / "series_1" / str(yr) / name
            meps_res.append(fetch(url, dest, timeout=30))
    # Series II: state x firm size (tiib1, tiib2, tiib2a) for 2012-2019
    for yr in range(2012, 2020):
        for tbl in ("tiib1", "tiib2", "tiib2a"):
            name = f"{tbl}.htm"
            url = f"https://meps.ahrq.gov/data_stats/summ_tables/insr/state/series_2/{yr}/{name}"
            dest = hist_dir / "series_2" / str(yr) / name
            meps_res.append(fetch(url, dest, timeout=30))
    write_provenance(hist_dir / "download_info.txt", "AHRQ MEPS-IC Series I (2008-2019) & Series II (2012-2019) HTML tables", meps_res)

    summary = {
        "papers_ok": sum(r["ok"] for r in paper_res),
        "papers_total": len(paper_res),
        "bds_ok": sum(r["ok"] for r in bds_res),
        "bds_total": len(bds_res),
        "meps_ok": sum(r["ok"] for r in meps_res),
        "meps_total": len(meps_res),
        "failures": [r for r in (paper_res + bds_res + meps_res) if not r["ok"]][:20],
    }
    print(json.dumps(summary, indent=2))
    if any(not r["ok"] for r in paper_res + bds_res + meps_res):
        sys.exit(1)


if __name__ == "__main__":
    main()
