"""Fetch and hash public primary papers, Census BDS API, and AHRQ MEPS-IC historical tables for PROMPT v0.3.5."""
import hashlib
import json
from pathlib import Path
import ssl
import sys
import urllib.error
import urllib.request


UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) PROMPT-Health-Microsim/0.3.5"


def fetch(url: str, dest: Path, timeout: int = 45) -> dict:
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = resp.read()
            status = getattr(resp, "status", 200)
        dest.write_bytes(data)
        sha = hashlib.sha256(data).hexdigest()
        return {"ok": True, "url": url, "dest": str(dest), "status": status, "bytes": len(data), "sha256": sha}
    except Exception as exc:
        return {"ok": False, "url": url, "dest": str(dest), "error": str(exc)}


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
    bds_jobs = [
        (
            bds_dir / "bds_empszfii_2017_2022.json",
            "https://api.census.gov/data/timeseries/bds?get=YEAR,EMPSZFII,EMPSZFII_LABEL,EMP,FIRMDEATH_EMP,FIRM,FIRMDEATH_FIRMS,ESTABS,ESTABS_ENTRY,ESTABS_EXIT&for=us:*&YEAR=2017,2018,2019,2020,2021,2022",
        ),
        (
            bds_dir / "bds_fage_empszfii_2017_2022.json",
            "https://api.census.gov/data/timeseries/bds?get=YEAR,FAGE,FAGE_LABEL,EMPSZFII,EMPSZFII_LABEL,EMP,FIRM,ESTABS&for=us:*&YEAR=2017,2018,2019,2020,2021,2022",
        ),
    ]
    bds_res = [fetch(u, d) for d, u in bds_jobs]
    write_provenance(bds_dir / "download_info.txt", "U.S. Census Bureau Business Dynamics Statistics (BDS) API, 2017-2022", bds_res)

    # 3. AHRQ MEPS-IC Series I national (2008-2019) & Series II state x firm size (2012-2019) HTML tables
    hist_dir = Path("data/raw/meps_ic_hist_2026-12-19")
    meps_res = []
    # Series I: national offer rates & employment (tia2, tib1, tib2, tib2a) for 2008-2019
    for yr in range(2008, 2020):
        for tbl in ("tia2", "tib1", "tib2", "tib2a"):
            for sfx in ("", "_se"):
                # AHRQ uses lowercase or mixed: check standard summ_tables/insr/national/series_1/{yr}/{tbl}.htm
                name = f"{tbl}{sfx}.htm"
                url = f"https://meps.ahrq.gov/data_stats/summ_tables/insr/national/series_1/{yr}/{name}"
                dest = hist_dir / "series_1" / str(yr) / name
                meps_res.append(fetch(url, dest, timeout=30))
    # Series II: state x firm size (tiib1, tiib2, tiib2a) for 2012-2019
    for yr in range(2012, 2020):
        for tbl in ("tiib1", "tiib2", "tiib2a"):
            for sfx in ("", "_se"):
                name = f"{tbl}{sfx}.htm"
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


if __name__ == "__main__":
    main()
