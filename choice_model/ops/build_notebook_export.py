"""Rebuild notebook_export/ (gitignored) from the repo: the AI / NotebookLM reading bundle.

Run from the repository root after rendering the report and slides:
    python3 choice_model/ops/build_notebook_export.py
Writes 01 (results, miss map from prompt_v02_report.html, CSVs), 02 (core R codebase), 03 (rules, HISIM2 spec,
outside estimates) and copies the slides PDF to 04. Every embedded file is copied verbatim.
"""
import html
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "notebook_export"
RULE = "=" * 80
OUT.mkdir(exist_ok=True)


def read(rel):
    return (ROOT / rel).read_text()


def csv_block(title, rel):
    return f"## {title} ({rel})\n```csv\n{read(rel).rstrip()}\n```\n"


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


# ---- 01: results and miss map ----
p01 = [
    "# PROMPT v0.2.5: Master Results, Validation & Miss-to-Code Map",
    "This file bundles the v0.2.5 headline results, federal ledger lines, outside benchmarks, historical tests, the "
    "Tier 1 fit, held-out checks, sensitivities, the frozen 2027 forecasts and the structural miss map for PROMPT "
    "(locked literature calibration `choice_model/config/v02_literature.R`: age-specific logit scale beta(age) fit to "
    "Tebaldi (2025) Table 3 in 2026 dollars, theta = 0; no behavioral parameter fit to a CBO score). "
    "v0.2.5 changes and every judgment call are in docs/v025_decisions.md (W1-W20); the preregistration is "
    "docs/prereg_v025_age_beta.md; the referee record is docs/research/age_beta_consensus/.\n",
    "## 1. Executive Results Note (results/scorecard_v025/RESULTS.md)",
    read("results/scorecard_v025/RESULTS.md").rstrip() + "\n",
    "## 2. Structural Misses & Code Map (prompt_v02_report.html, Tab 7)",
    miss_map_markdown(),
    csv_block("3. Policy Scores CSV (v0.2.5)", "results/scorecard_v025/policy_scores.csv"),
    csv_block("4. Federal Budget Ledger CSV (v0.2.5)", "results/scorecard_v025/policy_scores_ledger.csv"),
    csv_block("5. Outside Model Benchmarks", "results/scorecard_v02/benchmarks.csv"),
    csv_block("6. Historical Tests (v0.2.5)", "results/scorecard_v025/historical_tests.csv"),
    csv_block("7. Tier 1 Fit at v0.2.5 L: seven Tebaldi bins + CommCare (by construction)", "results/validation_v2/v025_fit/knots/moments_table.csv"),
    csv_block("8. Tier 1 Fit at v0.2.5 L: parameters (beta knots, offer slopes)", "results/validation_v2/v025_fit/knots/parameters.csv"),
    csv_block("9. Held-Out Check: Tebaldi Table 3 Row 4 (Silver own-premium)", "results/validation_v2/v025_fit/heldout/tebaldi_row4_silver.csv"),
    csv_block("10. Held-Out Checks: worker ESI take-up, child crowd-out", "results/validation_v2/v025_fit/heldout/checks.csv"),
    csv_block("11. Real-World Backcasts, v0.2.5 (post-revision)", "results/validation_v2/tier2_real_world_scorecard_v025.csv"),
    csv_block("12. Frozen 2027 Prospective Forecasts (Dec 11 bets, graded as made)", "results/validation_v2/prospective_2027_forecasts_addendum1.csv"),
    csv_block("13. Ungraded v0.2.5 2027 Re-forecast", "results/validation_v2/prospective_2027_v025_ungraded.csv"),
    csv_block("14. Medicare Buy-In Sensitivities (v0.2.3, v0.2.4 record)", "results/scorecard_v02/mbi_sensitivities_v023.csv"),
    "Note: results/validation_scorecard.csv (42 tests) holds v0.2.0-build values and was not regenerated for v0.2.1-v0.2.5. "
    "v0.2.4 results remain in results/scorecard_v02/ as the graded record.\n",
    csv_block("15. All 42 Validation Scorecard Tests (v0.2.0 build)", "results/validation_scorecard.csv"),
]
(OUT / "01_PROMPT_RESULTS_AND_MISS_MAP.md").write_text("\n".join(p01))

# ---- 02: core codebase ----
code = ["choice_model/config/v02_literature.R"] + sorted(
    str(p.relative_to(ROOT)) for p in (ROOT / "choice_model/R").glob("[0-9]*.R")
) + ["choice_model/scorecard/run_scorecard.R", "choice_model/scorecard/run_historical_tests.R"]
head = [
    f"# PROMPT v0.2.5 CORE CHOICE-MODEL R CODEBASE ({len(code)} files, concatenated for AI / code inspection)",
    "# Scope: choice_model/config/v02_literature.R, choice_model/R/*, and the two scorecard runners.",
    "# Omitted: base_file/R/, data_build/, choice_model/validation_v2/, render_report.R, and tests.",
    "# Locked PROMPT is defined by v02_literature.R (v0.2.5: beta(age) knots fit to Tebaldi 2025 in 2026 dollars, theta 0, BDS-based offer_temp_mult; no behavioral parameter fit to a CBO score).",
    "",
]
body = [f"\n{RULE}\nFILE: {f}\n{RULE}\n{read(f).rstrip()}\n" for f in code]
(OUT / "02_PROMPT_CODEBASE.txt").write_text("\n".join(head) + "".join(body))

# ---- 03: rules, HISIM2 spec, outside estimates ----
spec = ["AGENTS.md"] + sorted(str(p.relative_to(ROOT)) for p in (ROOT / "hisim2_spec").glob("*.md")) + [
    "references/other_model_estimates.md"]
note = ("# PROMPT Working Rules, HISIM2 Reference Spec & Outside Model Estimates\n\n"
        "> **Scope note:** `hisim2_spec/*.md` documents CBO's HISIM2 methodology (and early indirect-inference notes). "
        "Locked **PROMPT v0.2.5** follows `AGENTS.md` working rules 1 and 1a (no refitting to outside scores; literature inputs matched "
        "in their own estimand and in 2026 dollars) and is defined by `choice_model/config/v02_literature.R` (beta(age), theta = 0). "
        "The v0.1/CBO holdovers that remain are disclosed in results/scorecard_v025/RESULTS.md.\n")
(OUT / "03_HISIM2_SPEC_AND_OUTSIDE_MODELS.md").write_text(
    note + "".join(f"\n{RULE}\nFILE: {f}\n{RULE}\n{read(f).rstrip()}\n" for f in spec))

shutil.copyfile(ROOT / "healthcare_model_slides.pdf", OUT / "04_healthcare_model_slides.pdf")

# ---- 05: Plain-English narrative & v0.2.1-v0.2.5 scientific-integrity story (ideal for NotebookLM podcasts/slides/flashcards) ----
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

narr_files = [
    "README.md",
    "docs/offer_temp_mult_derivation.md",
    "docs/prereg_v021_remove_cbo_fits.md",
    "docs/v021_decisions.md",
    "docs/research/preregistrations/medicare_buyin_v02_score_decisions.md",
    "docs/first_audit.md",
    "docs/v024_consensus.md",
    "docs/prereg_v025_age_beta.md",
    "docs/v025_decisions.md",
    "docs/research/age_beta_consensus/consensus.md",
    "docs/research/age_beta_consensus/audit_v01_holdovers.md",
    "docs/research/age_beta_consensus/final_review_brief.md",
]
p05 = [
    "# PROMPT v0.2.5: Plain-English Narrative, Policy Walkthroughs & Scientific-Integrity Story",
    "",
    "> **NotebookLM tip:** Upload files `01`, `03`, `04`, and `05` for podcasts, slideshows, and flashcards. Omit `02_PROMPT_CODEBASE.txt` unless you specifically want code debugging.",
    "",
    RULE,
    "SECTION: Plain-English Report Narrative (extracted from prompt_v02_report.html)",
    RULE,
    extract_report_prose(),
    "",
]
for rel in narr_files:
    p05.append(f"\n{RULE}\nFILE: {rel}\n{RULE}\n{read(rel).rstrip()}\n")
(OUT / "05_PROMPT_NARRATIVE_AND_V021_STORY.md").write_text("\n".join(p05))
print(f"Wrote {OUT}: 01, 02 ({len(code)} code files), 03 ({len(spec)} files), 04, 05 (narrative + {len(narr_files)} docs)")
