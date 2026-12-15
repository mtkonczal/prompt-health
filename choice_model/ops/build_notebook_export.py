"""Rebuild notebook_export/ (gitignored) from the repo: the AI / NotebookLM reading bundle.

Run from the repository root after rendering the report and slides:
    python3 choice_model/ops/build_notebook_export.py

The bundle is organized around the model's fundamentals first and version history last (v0.2.5 restructure):
  00 read me first (scope, testing rules, glossary)
  01 model fundamentals (docs/methods.md, module map, plain-English walkthrough from the report)
  02 data foundation (base file, eligibility rules, health spending, legal status, wealth, coverage targets)
  03 calibration and evidence (literature inputs, estimands, units, Tier 1 fit, held-out checks, disclosures)
  04 results and misses (RESULTS.md, miss-to-code map, result CSVs)
  05 slides (PDF)
  06 CBO HISIM2 reference (CBO's model as documented, with PROMPT's departures noted; outside model estimates)
  07 how we got here (decision logs, audits, referee records: process history, optional)
  08 code: 08a choice model, 08b base file
  sources/ source papers (PDFs; private use only, not for redistribution)
Every embedded file is copied verbatim. Stale outputs from earlier layouts are removed first.
"""
import html
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "notebook_export"
RULE = "=" * 80
OUT.mkdir(exist_ok=True)
for old in list(OUT.glob("*.md")) + list(OUT.glob("*.txt")) + list(OUT.glob("*.pdf")):
    old.unlink()   # generated files only (the folder is gitignored and rebuilt here)
VERSION = "v0.2.5"


def read(rel):
    return (ROOT / rel).read_text()


def csv_block(title, rel):
    return f"## {title} ({rel})\n```csv\n{read(rel).rstrip()}\n```\n"


def embed(rels):
    return "".join(f"\n{RULE}\nFILE: {rel}\n{RULE}\n{read(rel).rstrip()}\n" for rel in rels)


def miss_map_markdown():
    """Tab 7 miss-to-code table from the rendered report, as a Markdown table."""
    page = read("prompt_v02_report.html")
    start = page.index("<th>Miss / Flag</th>")
    table = page[page.rindex("<table", 0, start):page.index("</table>", start)]
    rows = re.findall(r"<tr>(.*?)</tr>", table, flags=re.S)
    out = []
    for i, row in enumerate(rows):
        cells = re.findall(r"<t[hd][^>]*>(.*?)</t[hd]>", row, flags=re.S)
        cells = [html.unescape(re.sub(r"<[^>]+>", "", c)).replace("|", "/").strip() for c in cells]
        cells = [re.sub(r"\s+", " ", c) for c in cells]
        out.append("| " + " | ".join(cells) + " |")
        if i == 0:
            out.append("|" + "---|" * len(cells))
    return "\n".join(out)


def extract_report_prose():
    page = read("prompt_v02_report.html")
    blocks = re.findall(r'<div class="prose">(.*?)</div>', page, flags=re.S)
    out = []
    for b in blocks:
        t = re.sub(r"<h2[^>]*>(.*?)</h2>", r"\n## \1\n", b, flags=re.S)
        t = re.sub(r"<h3[^>]*>(.*?)</h3>", r"\n### \1\n", t, flags=re.S)
        t = re.sub(r"<li[^>]*>(.*?)</li>", r"- \1\n", t, flags=re.S)
        t = re.sub(r"<p[^>]*>(.*?)</p>", r"\1\n\n", t, flags=re.S)
        t = html.unescape(re.sub(r"<[^>]+>", "", t))
        t = re.sub(r"\n{3,}", "\n\n", t).strip()
        if t:
            out.append(t)
    return "\n\n---\n\n".join(out)


def write(name, parts):
    (OUT / name).write_text("\n".join(parts))


# ---- 00: read me first ----
write("00_READ_ME_FIRST.md", [read("docs/read_me_first.md").rstrip(), ""])

# ---- 01: model fundamentals ----
write("01_MODEL_FUNDAMENTALS.md", [
    f"# PROMPT {VERSION}: Model Fundamentals",
    "How the model works, mechanism by mechanism (docs/methods.md), the code module map, and the plain-English "
    "walkthrough from the evaluation report.\n",
    embed(["docs/methods.md", "choice_model/README.md"]),
    f"\n{RULE}\nSECTION: Plain-English walkthrough (extracted from prompt_v02_report.html)\n{RULE}\n",
    extract_report_prose(),
])

# ---- 02: data foundation ----
write("02_DATA_FOUNDATION.md", [
    f"# PROMPT {VERSION}: Data Foundation",
    "How the 2026 under-65 population file is built from public data: CPS ASEC, PolicyEngine tax and eligibility rules, "
    "health-spending distributions, legal status, wealth, synthetic firms and coverage targets. Note: base-year coverage "
    "levels are aligned to CBO's published 2026 baseline; these are level inputs, not behavioral fits (see 03).\n",
    embed(["base_file/README.md", "base_file/policyengine/README.md", "base_file/R/health_spending/README.md",
           "base_file/R/legal_status/README.md", "base_file/v5_dual_decisions.md", "data_pipeline/README.md",
           "targets/README.md", "references/medicaid_chip_takeup_sources.md"]),
])

# ---- 03: calibration and evidence ----
write("03_CALIBRATION_AND_EVIDENCE.md", [
    f"# PROMPT {VERSION}: Calibration and Evidence",
    "Which published estimates set the behavioral parameters, in what units, how they are matched, what is held out, "
    "and what remains an assumption.\n",
    embed(["docs/calibration_and_evidence.md", "docs/prereg_v025_age_beta.md", "docs/offer_temp_mult_derivation.md"]),
    csv_block("Tier 1 fit: seven Tebaldi bins + CommCare", "results/validation_v2/v025_fit/knots/moments_table.csv"),
    csv_block("Tier 1 fit: parameters (beta knots, offer slopes)", "results/validation_v2/v025_fit/knots/parameters.csv"),
    csv_block("Tier 1 fit: AFG offer elasticities", "results/validation_v2/v025_fit/knots/offers.csv"),
    csv_block("Scalar-beta decomposition (real dollars, one beta)", "results/validation_v2/v025_fit/scalar/moments_table.csv"),
    csv_block("Held out: Tebaldi Table 3 row 4 (Silver)", "results/validation_v2/v025_fit/heldout/tebaldi_row4_silver.csv"),
    csv_block("Held out: worker take-up, child crowd-out", "results/validation_v2/v025_fit/heldout/checks.csv"),
] + [csv_block(f"Sensitivity: {m} (moments)", f"results/validation_v2/v025_fit/sensitivities/{m}/moments.csv")
     for m in ("step", "monotone", "quadratic")]
  + [csv_block("Sensitivity: family rule and CommCare CPI basis", "results/validation_v2/v025_fit/sensitivities/rules/rules.csv")])

# ---- 04: results and misses ----
write("04_RESULTS_AND_MISSES.md", [
    f"# PROMPT {VERSION}: Results and Misses",
    "Current results against real-world data and against CBO, Urban and RAND, with every miss traced to code. "
    "Backcasts rerun after the v0.2.5 revision are labeled post-revision. v0.2.4 results remain in results/scorecard_v02/ "
    "as the graded record.\n",
    "## 1. Results note (results/scorecard_v025/RESULTS.md)",
    read("results/scorecard_v025/RESULTS.md").rstrip() + "\n",
    "## 2. Structural misses and code map (prompt_v02_report.html, Tab 7)",
    miss_map_markdown() + "\n",
    csv_block("3. Policy scores", "results/scorecard_v025/policy_scores.csv"),
    csv_block("4. Federal budget ledger", "results/scorecard_v025/policy_scores_ledger.csv"),
    csv_block("5. Outside model benchmarks", "results/scorecard_v02/benchmarks.csv"),
    csv_block("6. Historical tests", "results/scorecard_v025/historical_tests.csv"),
    csv_block("7. Real-world backcasts (post-revision)", "results/validation_v2/tier2_real_world_scorecard_v025.csv"),
    csv_block("8. Frozen 2027 forecasts (Dec 11 bets, graded as made)", "results/validation_v2/prospective_2027_forecasts_addendum1.csv"),
    csv_block("9. Ungraded v0.2.5 2027 re-forecast", "results/validation_v2/prospective_2027_v025_ungraded.csv"),
    csv_block("10. Medicare buy-in sensitivities (v0.2.3; v0.2.4 record)", "results/scorecard_v02/mbi_sensitivities_v023.csv"),
])

# ---- 05: slides ----
shutil.copyfile(ROOT / "healthcare_model_slides.pdf", OUT / "05_SLIDES.pdf")

# ---- 06: CBO HISIM2 reference ----
spec = ["hisim2_spec/README.md"] + sorted(str(p.relative_to(ROOT)) for p in (ROOT / "hisim2_spec").glob("0*.md"))
write("06_CBO_HISIM2_REFERENCE_AND_OUTSIDE_MODELS.md", [
    "# CBO HISIM2 Reference and Outside Model Estimates",
    "> **Reading note.** These files document CBO's HISIM2, the model PROMPT started from. They are a reference, not "
    "PROMPT's specification (that is 01). Where they describe fitting parameters to CBO's published scores, that was "
    "PROMPT's v0.1 approach, dropped in v0.2: PROMPT sets behavioral parameters from published studies and uses CBO, "
    "Urban and RAND only as comparisons.\n",
    embed(spec + ["references/other_model_estimates.md"]),
])

# ---- 07: how we got here (process history) ----
history = [
    "docs/v025_decisions.md", "docs/research/age_beta_consensus/consensus.md",
    "docs/research/age_beta_consensus/audit_v01_holdovers.md", "docs/research/age_beta_consensus/audit_proposed_split.md",
    "docs/research/age_beta_consensus/review_beta_plumbing.md", "docs/research/age_beta_consensus/final_review_brief.md",
    "docs/v024_consensus.md", "docs/first_audit.md", "docs/v021_decisions.md", "docs/prereg_v021_remove_cbo_fits.md",
    "docs/research/preregistrations/medicare_buyin_v02_score_decisions.md",
    "docs/research/preregistrations/tier2_backcasts_decisions.md",
    "docs/research/preregistrations/prospective_2027_decisions.md",
    "docs/PROJECT_STORY.md", "references/score_matching_inventory.md",
]
write("07_HOW_WE_GOT_HERE_PROCESS_HISTORY.md", [
    "# PROMPT: How We Got Here (process history)",
    "> **Optional.** Decision logs, audits, preregistrations and referee records, newest first. Read these to audit how a "
    "decision was made, not to learn the model. PROJECT_STORY.md and score_matching_inventory.md (last) are November 2026 v0.1-era documents, when the "
    "project aimed to replicate CBO's HISIM2 and fit parameters to CBO scores; v0.2 abandoned that approach.\n",
    embed(history),
    "Note: results/validation_scorecard.csv (42 tests) holds v0.2.0-build values and was never regenerated.\n",
    csv_block("Legacy: 42-test validation scorecard (v0.2.0 build)", "results/validation_scorecard.csv"),
])

# ---- 08: code ----
code = ["AGENTS.md", "choice_model/config/v02_literature.R"] + sorted(
    str(p.relative_to(ROOT)) for p in (ROOT / "choice_model/R").glob("[0-9]*.R")
) + ["choice_model/scorecard/run_scorecard.R", "choice_model/scorecard/run_historical_tests.R",
     "choice_model/run_projection.R"] + [
    f"choice_model/validation_v2/{f}" for f in ("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
                                               "tier1_diagnostic_helpers.R", "tier1_v025.R", "16_v025_step0.R", "17_v025_fit.R",
                                               "18_v025_sensitivities.R", "19_v025_heldout.R", "02_backcast_real_world.R",
                                               "predict_2027.R")]
write("08a_CODE_CHOICE_MODEL.txt", [
    f"# PROMPT {VERSION} CHOICE-MODEL R CODE ({len(code)} files, concatenated for AI / code inspection)",
    "# Scope: AGENTS.md (working rules), the locked config, choice_model/R/*, the scorecard and projection runners, and "
    "the v0.2.5 Tier 1 fit, held-out, backcast and 2027 forecast scripts. Base-file code is in 08b.",
    "# Locked PROMPT: v02_literature.R (beta(age) knots fit to Tebaldi 2025 in 2026 dollars; theta 0; AFG offer slopes; "
    "BDS temporary-offer multiplier). No behavioral parameter is fit to a CBO score.",
    "",
    embed(code),
])
base = sorted(str(p.relative_to(ROOT)) for p in (ROOT / "base_file").rglob("*.R"))
write("08b_CODE_BASE_FILE.txt", [
    f"# PROMPT {VERSION} BASE-FILE R CODE ({len(base)} files): builds the 2026 population file (see 02 for the narrative).",
    "",
    embed(base),
])

# ---- sources: papers (private use only) ----
src = OUT / "sources"
src.mkdir(exist_ok=True)
for f in src.glob("*.pdf"):
    f.unlink()
papers = ["references/external/tebaldi_2025_restud/2025_Tebaldi_RESTUD_estimating_equilibrium_health_insurance_exchanges.pdf",
          "references/external/tebaldi_2025_restud/2025_Tebaldi_RESTUD_online_appendix_rdae020.pdf",
          "references/external/2019_Finkelstein_Hendren_Shepard_AER_subsidizing_insurance_Massachusetts.pdf",
          "references/external/2000_Wen_Koppelman_GNL_working_paper.pdf"]
n_src = 0
for rel in papers:
    if (ROOT / rel).exists():
        shutil.copyfile(ROOT / rel, src / Path(rel).name); n_src += 1
(src / "README.txt").write_text("Source papers for private study (e.g. a personal NotebookLM notebook). Copyrighted; "
                                "do not redistribute. Provenance: references/MANIFEST.md and download_info.txt files.\n")
print(f"Wrote {OUT}: 00-07, 08a ({len(code)} files), 08b ({len(base)} files), sources/ ({n_src} papers)")
