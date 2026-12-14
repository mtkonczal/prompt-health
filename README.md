# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Status: v0.2.1 on branch `v0.2.1-remove-cbo-fits` (December 2026; not yet merged or tagged).** An open-source R microsimulation model of U.S. under-65 health insurance coverage, premiums, subsidies, and federal outlays (283.4M Social Security area baseline in 2026), built independently from public data and the Congressional Budget Office's published **HISIM2** documentation.

> **Start here: Slides & Interactive 7-Tab Report**
> - **PDF slideshow:** [View on GitHub](healthcare_model_slides.pdf) | [Direct raw PDF](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.pdf)
> - **HTML slideshow (interactive):** [Open rendered deck in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/healthcare_model_slides.html) | [Direct raw HTML](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.html) | [Source (`.qmd`)](healthcare_model_slides.qmd)
> - **7-Tab Evaluation Report:** [Open interactive report in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/prompt_v02_report.html) | [Local file (`prompt_v02_report.html`)](prompt_v02_report.html) | [Markdown summary (`RESULTS.md`)](results/scorecard_v02/RESULTS.md)

PROMPT is not CBO's internal code, does not use confidential IRS or claims data, and is not an official CBO product. It combines public data (CPS ASEC, PolicyEngine tax and Medicaid rules, CMS PY2026 Marketplace plan designs, SCF wealth, synthetic MEPS-IC firms) with an R household choice engine (nested logit for singles, 26-alternative Generalized Nested Logit for families, 2021 log utility), endogenous risk-pool repricing with silver-only CSR loading, employer offer responses, and a closed one-year federal budget ledger.

## How PROMPT v0.2.1 is calibrated and tested

PROMPT uses one locked literature calibration ([`choice_model/config/v02_literature.R`](choice_model/config/v02_literature.R), $\beta = 58.50$, $\theta = 0$) fitted strictly to published health-economics experiments (CommCare, Tebaldi, Abraham-Feldman-Graven). **Zero parameters are refit to real-world backcasts or outside policy scores, and no parameter is fit to a CBO score.** The 2026-anchored Calibration A ($\beta = 25.01$, $\theta = 0.025$) is retired as of v0.2.1.

**v0.2.1 note.** v0.2.1 removes the two parameters that traced to fits to CBO scores ([`docs/prereg_v021_remove_cbo_fits.md`](docs/prereg_v021_remove_cbo_fits.md), [`docs/v021_decisions.md`](docs/v021_decisions.md)). The temporary-extension employer multiplier (0.4, from offer slopes fit to CBO S. 3385 and 60437) is now a firm-size vector (0.411, 0.371, 0.338, 0.309) from Census BDS firm death rates. The uninsured unpaid-debt cost share $\theta$ (0.025, a rounded CBO-fitted value) is now 0: the preregistered fallback, not a data-preferred value, since CommCare and pooled Tebaldi cannot pin $\theta$ and at $\theta = 1$ no $\beta$ reaches the CommCare band. $\beta$ was refit to 58.50 (was 58.09). Headlines move little (permanent enhanced credits +3.21M to +3.16M insured, +$49.7B to +$50.0B). CBO-derived inputs that are not fits remain: base-file population reweighting, Marketplace level and Medicaid target (74.4M), and the P.L. 119-21 churn, procedural share and procedural ratio from CBO 61837, so the P.L. 119-21 row is not held out.

### Headline scorecard (v0.2.1 vs. CBO, Urban, and RAND)

| Policy Proposal | Outside Benchmark (Insured) | PROMPT Insured | PROMPT MKT | PROMPT ESI | Bench. Prem. | 1-Yr Net Fed. (2026 $) |
|---|---|---:|---:|---:|---:|---:|
| **Permanent ACA Enhanced Credits** | CBO `+3.4M` / Urban `+4.9M` | **`+3.16M`** | `+9.86M` | `-7.34M` | `-3.8%` | `+$50.0B` |
| **3-Year ACA Enhanced Credits (2028)** | CBO `+4.0M` | **`+3.88M`** | `+7.51M` | `-3.81M` | `-4.6%` | `+$46.3B` |
| **P.L. 119-21 Work Rules + 6-Mo Checks** (not held out: uses CBO 61837 administrative-loss inputs) | CBO `-6.0M` (matched scope) | **`-5.27M`** | `+0.05M` | `+0.10M` | `-0.1%` | `-$57.0B` |
| **Public Option (Marketplace)** | Urban / RAND `+0.3M to +1.8M` | **`+0.28M`** | `+2.29M` | `-6.53M` | `-18.0%` | `-$33.9B` |
| **Medicare Buy-In (Age 55+)** | Urban / RAND `+0.2M to +1.0M` | **`+1.02M`** | `-1.37M` | `-0.35M` | `+0.0%` | `+$9.9B` |

- **Where v0.2.1 hits:** Total insured counts on permanent and temporary ACA enhanced credits (0.24M and 0.12M below CBO), matched-scope P.L. 119-21 Medicaid losses, Medicare Buy-In take-up (`2.77M`; the insured gain of `+1.02M` is a narrow miss just above the `+1.0M` ceiling), 2023 Family Glitch (`+0.33M` insured / `+0.44M` MKT), mechanical silver-loading pricing (`+10.8%` vs. `+11.4%`), and ACS age mix (`36.2%` vs. `35.3%`, v0.2.0 check, not rerun).
- **Where v0.2.1 misses (open v0.3 targets):** (1) Employer offer drop-off is ~2x too large on enhanced credits (`-7.34M`) and public option (`-6.53M`), inflating Marketplace enrollment and federal credit cost; (2) voluntary Medicaid-to-ESI switching is too weak (unwinding to ESI `3.8%` vs. KFF `30.2%`); (3) steady-state elasticities overshoot 2026 year-one attrition (`-26.2%` vs. KFF `-18.0%`) due to missing auto-renewal inertia; (4) benchmark silver premiums fall less than CBO expects (`-3.8%` vs. `-7.6%`); (5) the base claims-to-premium ratio is 1.017 vs. CMS PY2026 0.842 (0.870 on PROMPT's basis), a known claims-level miss.

## Repository Map

| Path | Role |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Concise working rules, compute limits, and known code traps (`CLAUDE.md` symlinks here) |
| [`prompt_v02_report.html`](prompt_v02_report.html) | 7-tab standalone interactive report (overview, slide graphics, plain-English guide, validation scorecard, AI-ready miss/code map) |
| [`healthcare_model_slides.qmd`](healthcare_model_slides.qmd) | Quarto RevealJS deck source (`healthcare_model_slides.html` + `healthcare_model_slides.pdf`, assets in `slides_assets/`) |
| `choice_model/` | Core R choice engine (`R/00`–`R/30`), locked config (`config/v02_literature.R`), unified scorecard runner (`scorecard/run_scorecard.R`), report generator (`scorecard/render_report.R`), fast/slow test runners (`ops/`), and validation scripts (`validation_v2/`) |
| `base_file/` | CPS ASEC 2026 base-file pipeline (`R/01`–`R/12`), PolicyEngine tax/eligibility cache, health spending, legal status, and wealth imputation |
| `results/` | Tracked v0.2.1 outputs: `results/scorecard_v02/` (`policy_scores.csv`, `policy_scores_ledger.csv`, `benchmarks.csv`, `historical_tests.csv`, `RESULTS.md`), `results/validation_v2/`, and `results/validation_scorecard.csv` |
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

# 3. Run one or more policies (saves incrementally to results/scorecard_v02/policy_scores.csv)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --policy=eptc_perm,eptc_temp

# 4. Regenerate the 7-tab HTML report and HTML/PDF slideshow from live CSVs
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 quarto render healthcare_model_slides.qmd && python3 slides_assets/export_pdf.py
```

## Starting Point for AI-Assisted Iteration (v0.3)

If you are pointing an AI coding assistant at this repo to iterate on v0.2, have it read [`AGENTS.md`](AGENTS.md), [`results/scorecard_v02/RESULTS.md`](results/scorecard_v02/RESULTS.md), and Tab 7 of [`prompt_v02_report.html`](prompt_v02_report.html) first. The highest-leverage next investigations are:

1. **Decompose enhanced-credit ESI drops** (`11_employer_offers.R`): rerun `eptc_perm` with fixed offers to separate firm offer drops from voluntary worker switching.
2. **Diagnose weak voluntary Medicaid-to-ESI switching** (`04_utility.R`, `08_family_utility.R`, `05_calibrate.R`).
3. **Add year-one auto-renewal inertia** (`15_transition.R`) for short-run price shocks like 2026.
4. **Upgrade work requirements with SIPP monthly hours volatility** (`17_switches.R`; see initial test in `choice_model/scorecard/run_historical_tests.R`).
