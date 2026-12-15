# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Status: v0.2.5 on `main` (December 2026; tag `v0.2.5`).** An open-source R microsimulation model of U.S. under-65 health insurance coverage, premiums, subsidies, and federal outlays (283.4M Social Security area baseline in 2026; 238.12M modeled under-65 civilian non-Medicare choice universe), built independently from public data and the Congressional Budget Office's published **HISIM2** documentation.

> **Start here: Slides & Interactive 7-Tab Report** (v0.2.5; full results in [`results/scorecard_v025/RESULTS.md`](results/scorecard_v025/RESULTS.md))
> - **PDF slideshow:** [View on GitHub](healthcare_model_slides.pdf) | [Direct raw PDF](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.pdf)
> - **HTML slideshow (interactive):** [Open rendered deck in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/healthcare_model_slides.html) | [Direct raw HTML](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.html) | [Source (`.qmd`)](healthcare_model_slides.qmd)
> - **7-Tab Evaluation Report:** [Open interactive report in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/prompt_v02_report.html) | [Local file (`prompt_v02_report.html`)](prompt_v02_report.html) | [Markdown summary (`RESULTS.md`)](results/scorecard_v02/RESULTS.md)

PROMPT is not CBO's internal code, does not use confidential IRS or claims data, and is not an official CBO product. It combines public data (CPS ASEC, PolicyEngine tax and Medicaid rules, CMS PY2026 Marketplace plan designs, SCF wealth, synthetic MEPS-IC firms) with an R household choice engine (nested logit for singles, 26-alternative Generalized Nested Logit for families, 2021 log utility), endogenous risk-pool repricing with silver-only CSR loading, employer offer responses, and a one-year federal budget ledger.

## How PROMPT v0.2.5 is calibrated and tested

PROMPT uses one locked literature calibration ([`choice_model/config/v02_literature.R`](choice_model/config/v02_literature.R)). Published estimates enter as inputs and are matched in their own estimand and in 2026 dollars:
- **Tebaldi (2025), seven age bins.** Matched on his universe (subsidized adults 26 to 64 at 138 to 400% FPL, no dependents) by a continuous age-specific logit scale β(age).
- **CommCare (Finkelstein, Hendren and Shepard 2019).** Matched at its own standard error.
- **Abraham, Feldman and Graven (2014).** Three firm-size offer elasticities.

Validation uses held-out real-world backcasts and a 2027 forecast. CBO, Urban and RAND are comparisons, never fit targets. No behavioral parameter is fit to a CBO score.

**What v0.2.5 changed** ([`docs/prereg_v025_age_beta.md`](docs/prereg_v025_age_beta.md), [`docs/v025_decisions.md`](docs/v025_decisions.md)):
- **Literature shocks are now in real dollars.** v0.2.0 to v0.2.4 applied Tebaldi's 2014 to 2017 shock and CommCare's 2011 shock in nominal 2026 dollars. That understated both by about a third and roughly doubled β. On its own, fixing this moves a scalar β from 58.50 to 28.67, and CommCare and Tebaldi then agree.
- **The scalar logit scale is gone.** It was HISIM2 structure; one β cannot reproduce Tebaldi's age gradient. β(age) runs through knots at his bin midpoints: 35.5, 35.1, 36.3, 29.0, 31.7, 25.7, 25.9 at ages 28.5 to 63. All seven bins match within 0.004 pp, and the young/old ratio is 2.02 against his 2.00.
- **v0.1/CBO holdovers removed.** The transition-layer λ was fit to CBO's S.3385 path. The Calibration A β search fit β to a held-out backcast. Both are gone, along with dead v0.1 scripts. An Opus audit, confirmed by a Gemini reviewer, found no other CBO-fitted behavioral value.
- **Disclosed, not yet replaced.** The CBO-derived level inputs and the HISIM2 structural assumptions that remain are listed in [`RESULTS.md`](results/scorecard_v025/RESULTS.md#disclosures-inputs-and-structure-not-fit-to-the-literature).

### Headline scorecard (v0.2.5 vs. CBO, Urban, and RAND)

| Policy Proposal | Outside Benchmark (Insured) | PROMPT Insured | PROMPT MKT | PROMPT ESI | Bench. Prem. | 1-Yr Net Fed. (2026 $) |
|---|---|---:|---:|---:|---:|---:|
| **Permanent ACA Enhanced Credits** | CBO `+3.4M` / Urban `+4.9M` | **`+2.07M`** | `+7.93M` | `-6.29M` | `-3.6%` | `+$42.6B` |
| **3-Year ACA Enhanced Credits (2028)** | CBO `+4.0M` | **`+2.89M`** | `+6.04M` | `-3.18M` | `-3.9%` | `+$39.9B` |
| **P.L. 119-21 Work Rules + 6-Mo Checks** (not held out: uses CBO 61837 inputs) | CBO `-6.0M` (derived sum, matched scope) | **`-5.39M`** | `+0.03M` | `+0.40M` | `-0.0%` | `-$57.7B` |
| **Public Option (Marketplace)** | Urban 2020 / RAND RR-3153 `+0.16M to +1.2M` | **`+0.03M`** | `+2.19M` | `-5.00M` | `-14.4%` | `-$27.0B` |
| **Medicare Buy-In (Age 55+, `ma_integrated`, offers on)** | Take-up graded vs. prereg `1.5M-5.0M` (`2.45M`); insured reported vs. Urban `+0.07M` (50-64) | **`+0.43M`** | `-0.74M` | `-1.41M` | `+2.0%` | `n/a*` |

*\*Buy-in net federal cost is `NA` with employer offers on (gross PTC `+$8.61B`): `mbi_ledger()` does not yet split offer drops from voluntary exits.*

- **Real-world test (post-revision).** The 2025-26 enhanced-credit expiration now passes, labeled post-revision: individual market `-20.3%` against KFF's `-18%` (band `-22` to `-10`). It was `-26.2%` in v0.2.4. This backcast was seen before the revision; the revision came from a Tier 1 literature miss, and the expected direction was preregistered.
- **Where v0.2.5 misses (v0.3 targets).**
  1. The employer side still over-responds: ESI `-6.29M` vs. CBO `-3.5M`. With a smaller β the Marketplace no longer offsets it, so enhanced-credit insured gains now fall short (`+2.07M` vs. `+3.4M`).
  2. High-income response is too weak (>400% FPL expiration `-23.9%` vs. `-35` to `-55`). Log utility's income gradient is steeper than Tebaldi's estimates, and this is the v0.3 income-heterogeneity target.
  3. The buy-in draws more from ESI than from the Marketplace.
  4. The public option insured effect is below the Urban/RAND range.
  5. Silver loading overshoots about 3x. Arkansas work rules overshoot (`76%` vs. about `25%`).

  Full list in [`RESULTS.md`](results/scorecard_v025/RESULTS.md).

## Repository Map

| Path | Role |
|---|---|
| [`docs/read_me_first.md`](docs/read_me_first.md), [`docs/methods.md`](docs/methods.md), [`docs/calibration_and_evidence.md`](docs/calibration_and_evidence.md) | Start here: orientation and glossary; how the model works, mechanism by mechanism; which published estimates set its behavior and what is still an assumption |
| [`AGENTS.md`](AGENTS.md) | Concise working rules, compute limits, and known code traps (`CLAUDE.md` symlinks here) |
| [`prompt_v02_report.html`](prompt_v02_report.html) | 7-tab standalone interactive report (overview, slide graphics, plain-English guide, validation scorecard, AI-ready miss/code map) |
| [`healthcare_model_slides.qmd`](healthcare_model_slides.qmd) | Quarto RevealJS deck source (`healthcare_model_slides.html` + `healthcare_model_slides.pdf`, assets in `slides_assets/`) |
| `choice_model/` | Core R choice engine (`R/00`–`R/30`), locked config (`config/v02_literature.R`), unified scorecard runner (`scorecard/run_scorecard.R`), report generator (`scorecard/render_report.R`), fast/slow test runners (`ops/`), and validation scripts (`validation_v2/`) |
| `base_file/` | CPS ASEC 2026 base-file pipeline (`R/01`–`R/12`), PolicyEngine tax/eligibility cache, health spending, legal status, and wealth imputation |
| `results/` | Tracked outputs: `results/scorecard_v025/` (v0.2.5: `policy_scores.csv`, `historical_tests.csv`, `RESULTS.md`), `results/validation_v2/v025_fit/` (v0.2.5 Tier 1 fit), `results/scorecard_v02/` (v0.2.4 record: `policy_scores.csv`, `policy_scores_ledger.csv`, `benchmarks.csv`, `historical_tests.csv`, `mbi_sensitivities_v023.csv`, `RESULTS.md`), `results/validation_v2/`, and `results/validation_scorecard.csv` (v0.2.0 build) |
| `hisim2_spec/` | Formal HISIM2 household choice, employer offer, and base-file specifications |
| `targets/` | CBO under-65 coverage and spending target CSVs |
| `references/` | Curated CBO, Urban, RAND, KFF, and CMS documentation (`MANIFEST.md`, `other_model_estimates.md`, `text_extracts/`, `code_releases/`) |
| `tax_units/` & `pgm_r/` | Exact R translations of CBO's CPS tax-filing-unit builder and Premium Growth Model |
| `data/` | Gitignored raw and processed datasets (provenance tracked in `download_info.txt`) |

## Quickstart & Running Tests

Always run from the repository root with thread-pinned R (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`):

```bash
# 1. Fast unit & accounting test suite (~4 sec)
bash choice_model/ops/run_fast_tests.sh

# 2. Dry-run the unified scorecard runner (~2 sec)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --dry-run

# 3. Run one or more policies (v0.2.5 results were written with --out=results/scorecard_v025/policy_scores.csv)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --policy=eptc_perm,eptc_temp --out=results/scorecard_v025/policy_scores.csv

# 4. Regenerate the 7-tab HTML report and HTML/PDF slideshow from live CSVs
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 quarto render healthcare_model_slides.qmd && python3 slides_assets/export_pdf.py
```

## Starting Point for AI-Assisted Iteration (v0.3)

If you are pointing an AI coding assistant at this repo to iterate on v0.2, have it read [`docs/read_me_first.md`](docs/read_me_first.md), [`docs/methods.md`](docs/methods.md), [`docs/calibration_and_evidence.md`](docs/calibration_and_evidence.md), [`AGENTS.md`](AGENTS.md), [`results/scorecard_v025/RESULTS.md`](results/scorecard_v025/RESULTS.md), [`docs/v025_decisions.md`](docs/v025_decisions.md), and Tab 7 of [`prompt_v02_report.html`](prompt_v02_report.html) first. The highest-leverage next investigations are:

1. **Income heterogeneity in the logit scale** (`04_utility.R`): identify it from Tebaldi's online appendix Tables S2/S3 (premium coefficient linear in income by age bin and year; `references/external/tebaldi_2025_restud/`).
2. **Decompose enhanced-credit ESI drops** (`11_employer_offers.R`): rerun `eptc_perm` with fixed offers to separate firm offer drops from voluntary worker switching.
3. **Replace the remaining HISIM2 assumptions with sourced values**, each preregistered: nest μ, the 30% budget constraint, the worker WTP weight, Medicaid OOP share (MEPS-HC), ESI plan design (KFF EHBS).
4. **Add year-one auto-renewal inertia** (`15_transition.R`, after its CBO-fitted λ was removed) and **upgrade work requirements with SIPP monthly hours volatility** (`17_switches.R`).
5. **Add offer/voluntary split to `mbi_ledger()`** (`26_medicare_buyin.R`) so Medicare Buy-In net federal cost closes when employer offers are enabled.
