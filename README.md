# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Active priority on `v0.2-rebaseline`.** [Phase 1 foundation](rebaselining/prompt-rebaseline-01-foundation.md) is complete. [Phase 2 structural core overhaul](rebaselining/prompt-rebaseline-02-structural-core.md) is next. [Full rebaselining plan](rebaselining/README.md).

An experimental, open-source R microsimulation model of U.S. under-65 health insurance coverage, premiums, subsidies, and federal outlays (283.4M Social Security area baseline in 2026), built independently from public data and the Congressional Budget Office's published **HISIM2** documentation.

> **Start here: Model Overview Slideshow (22 slides)**
> - **PDF slideshow:** [View on GitHub](healthcare_model_slides.pdf) | [Direct raw PDF](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.pdf)
> - **HTML slideshow (interactive):** [Open rendered deck in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/healthcare_model_slides.html) | [Direct raw HTML](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.html) | [Source (`.qmd`)](healthcare_model_slides.qmd)

**Status: Experimental prototype.** PROMPT is not CBO's internal code, does not use confidential IRS or claims data, and is not an official CBO product. It combines CBO's published open-source components (Premium Growth Model, CPS tax-unit builder, legal-status framework) with an R implementation of a HISIM2-style household choice engine (nested logit for single-person HIUs, generalized nested logit for families), insurer risk-pool repricing with silver-only CSR loading, employer offer responses, and a 2026-2036 multi-year projection layer. Policy modules currently include enhanced ACA tax credits, MediKids (S. 5037), an ACA Marketplace Public Option, and a Medicare Buy-In at 55.

[What PROMPT can tell us about health reform](docs/research/results/prompt_model_assessment.md) summarizes the CBO and Urban comparisons and the limits on publishing federal cost estimates.

## Reproduce an ACA policy estimate

The [enhanced premium tax credit reconciliation](docs/research/results/aca_ptc_reconciliation.md) follows one permanent-extension scenario from marketplace enrollment to gross federal credits. It includes downloadable aggregate tables, the CBO comparison, and an R command to reproduce the analysis using the v4 base file. The scenario uses the current `d72` calibration.

## Earlier validation exercises (Session 14 calibration)

- **Strong:** 2026 under-65 baseline coverage totals; aggregate insured gains for temporary and permanent enhanced-PTC extensions (`+4.04M` vs CBO `+4.0M` on S. 3385; `+3.64M` vs `+3.64M` on CBO 61734); work-requirement Medicaid-loss blind test (Switch B PASS, uninsured share `0.880`); bit-identical default-OFF switch discipline.
- **Not yet publishable for federal dollar tables (D34):** Earlier enhanced-credit runs produced fewer higher-income entrants and higher average credits than the CBO comparison. D34 tracks the gross credit cost discrepancy. ACA-expansion repeal blind test failed (Switch A `s_UN = 0.634` vs CBO band `0.38-0.56`). MediKids (S. 5037) Stage 1 and Stage 2 runs are static CY2026 first scores with a wide taste-shifter range (`$43.7B` to `$215.3B`), not CBO-equivalent 10-year scores.

## Repository Map

| Path | Role |
|---|---|
| [`rebaselining/`](rebaselining/README.md) | Active v0.2 work, original memo, and four phase plans |
| `base_file/` | CPS ASEC 2026 base-file pipeline (`R/01`–`R/12`), PolicyEngine tax/eligibility cache, health spending, legal status, wealth imputation, and `v4`/`v5a` diagnostics |
| `choice_model/` | Household choice engine (`R/00`–`R/26`), configs (`s14.R`, `configA.R`), CMS PY2026 & KFF lookup CSVs, policy modules (MediKids, Public Option, Medicare Buy-In), unit/identity tests, and `ops/run_gates.sh` |
| `tax_units/` | R translation of CBO's CPS tax-filing-unit builder (exact replication) |
| `targets/` | CBO under-65 coverage targets across baseline editions |
| `pgm_r/` | R translation of CBO's Premium Growth Model |
| `data_pipeline/` | IPUMS CPS extraction helper |
| `hisim2_spec/` | Formal HISIM2 household choice, employer offer, and base-file specifications |
| `references/` | Curated CBO documentation (`MANIFEST.md`, `reading_notes/SYNTHESIS.md`, `text_extracts/`, `code_releases/`) |
| `docs/` | Narrative (`PROJECT_STORY.md`), research memos (`docs/research/`), and archived logs (`docs/archive/`) |
| `results/` | Curated tracked summary tables (MediKids, Public Option, Medicare Buy-In) |
| `reports/` | Active HTML briefs (`hisim2_public_memo.html`, `index.html`, `medikids_memo.html` at root) and historical checkpoints (`reports/archive/`) |
| `reviews/` | Independent technical reviews |
| `data/` | Gitignored raw and processed datasets (`download_info.txt` provenance tracked) |

## Prerequisites & Quickstart

- **R** (`data.table`, `tidyverse`, `fixest`, `ggplot2`) and **Python 3** (for `base_file/policyengine/.venv`, rebuilt from `requirements.txt`).
- **Data:** Raw public data (CPS ASEC, MEPS, SCF, CMS OEP/Exchange/URR PUFs, KFF EHBS, CBO Demographic Projections) are gitignored in `data/raw/` with download URLs and SHA256 hashes recorded in `data/raw/*/download_info.txt` and `references/MANIFEST.md`.
- **CBO reference clones:** `references/code_releases/github/` (pinned in `references/code_releases/github_clones.txt`); `premium-growth-model` is required by `test_homogeneity.R` and `check_projection_identity.R`.

```bash
# 1. Verify parameter/config invariants (~2 sec)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R

# 2. Run routine rebaseline gates (one R process, thread-pinned)
bash choice_model/ops/run_gates.sh

# 3. Run the 2026-2036 projection with Session 14 defaults
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R --config=choice_model/config/s14.R
```

## Key Docs

- **[Research path](path.html)**: owner's view of the enhanced-credit plan in `PROJECT_STATE.md`.
- **Archived reference** PROMPT v0.1.10 (preset `d72`). The [v0.2 foundation configuration](choice_model/config/rebaseline_phase1.R) uses the v6 civilian base.
- **`PROJECT_STATE.md`**: source of truth for the goal, finish line, owner decisions and next tasks.
- **`DECISIONS.md`**: rulings still in force (full D1-D73 log archived in `docs/archive/logs/`).
- **`AGENTS.md`**: Working rules, pre-registration protocol, compute limits, and known code traps.
- **`choice_model/README.md`**: Choice-model module map, presets, and CLI usage.
