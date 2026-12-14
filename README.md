# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Status: v0.2.4 on `main` (December 2026).** An open-source R microsimulation model of U.S. under-65 health insurance coverage, premiums, subsidies, and federal outlays (283.4M Social Security area baseline in 2026; 238.12M modeled under-65 civilian non-Medicare choice universe), built independently from public data and the Congressional Budget Office's published **HISIM2** documentation.

> **Start here: Slides & Interactive 7-Tab Report**
> - **PDF slideshow:** [View on GitHub](healthcare_model_slides.pdf) | [Direct raw PDF](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.pdf)
> - **HTML slideshow (interactive):** [Open rendered deck in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/healthcare_model_slides.html) | [Direct raw HTML](https://raw.githubusercontent.com/mtkonczal/prompt-health/main/healthcare_model_slides.html) | [Source (`.qmd`)](healthcare_model_slides.qmd)
> - **7-Tab Evaluation Report:** [Open interactive report in browser](https://htmlpreview.github.io/?https://github.com/mtkonczal/prompt-health/blob/main/prompt_v02_report.html) | [Local file (`prompt_v02_report.html`)](prompt_v02_report.html) | [Markdown summary (`RESULTS.md`)](results/scorecard_v02/RESULTS.md)

PROMPT is not CBO's internal code, does not use confidential IRS or claims data, and is not an official CBO product. It combines public data (CPS ASEC, PolicyEngine tax and Medicaid rules, CMS PY2026 Marketplace plan designs, SCF wealth, synthetic MEPS-IC firms) with an R household choice engine (nested logit for singles, 26-alternative Generalized Nested Logit for families, 2021 log utility), endogenous risk-pool repricing with silver-only CSR loading, employer offer responses, and a one-year federal budget ledger.

## How PROMPT v0.2.4 is calibrated and tested

PROMPT uses one locked literature calibration ([`choice_model/config/v02_literature.R`](choice_model/config/v02_literature.R), $\beta = 58.50$, $\theta = 0$) anchored to published health-economics studies (CommCare, Tebaldi, Abraham-Feldman-Graven). **Zero behavioral parameters are refit to real-world backcasts or outside policy scores, and no behavioral parameter is fit to a CBO score.** *(CBO-derived base inputs that are not behavioral fits remain: base-file population reweighting, Marketplace level `level = "cbo"`, Medicaid target 74.4M, and the P.L. 119-21 administrative-loss inputs from CBO 61837.)*

**Calibration disclosures:**
- $\beta = 58.50$ sits at the upper edge of the CommCare `-24%` to `-27%` point-estimate range (a gate-constrained corner, not an unconstrained best fit; unconstrained loss bottoms out near $\beta \approx 70$).
- $\theta = 0$ is the preregistered fallback, not a data-preferred value: CommCare and pooled Tebaldi cannot pin $\theta$, and at $\theta = 1$ no $\beta$ reaches the CommCare band.
- All five individual Tebaldi age bins miss outside the paper's standard errors (`26-31`: `-5.82%` vs. `-7.43%`, SE `0.20`; `62-64`: `-3.83%` vs. `-3.14%`, SE `0.08`): the model's age gradient is too flat.
- The temporary-extension employer multiplier is a firm-size vector `(0.411, 0.371, 0.338, 0.309)` from Census BDS firm death rates ($r = 0.122$, $T = 3$). Legacy v0.1 presets and retired Calibration A were removed in v0.2.2 (archived at tag `v0.2.0`).

### Headline scorecard (v0.2.4 vs. CBO, Urban, and RAND)

| Policy Proposal | Outside Benchmark (Insured) | PROMPT Insured | PROMPT MKT | PROMPT ESI | Bench. Prem. | 1-Yr Net Fed. (2026 $) |
|---|---|---:|---:|---:|---:|---:|
| **Permanent ACA Enhanced Credits** | CBO `+3.4M` / Urban `+4.9M` | **`+3.16M`** | `+9.86M` | `-7.34M` | `-3.8%` | `+$50.0B` |
| **3-Year ACA Enhanced Credits (2028)** | CBO `+4.0M` | **`+3.88M`** | `+7.51M` | `-3.81M` | `-4.6%` | `+$46.3B` |
| **P.L. 119-21 Work Rules + 6-Mo Checks** (not held out: uses CBO 61837 inputs) | CBO `-6.0M` (derived sum, matched scope) | **`-5.27M`** | `+0.05M` | `+0.10M` | `-0.1%` | `-$57.0B` |
| **Public Option (Marketplace)** | Urban 2020 / RAND RR-3153 `+0.16M to +1.2M` | **`+0.28M`** | `+2.29M` | `-6.53M` | `-18.0%` | `-$33.9B` |
| **Medicare Buy-In (Age 55+, `ma_integrated`, offers on)** | Take-up graded vs. prereg `1.5M-5.0M` (`2.94M`); insured reported vs. Urban `+0.07M` (50-64) | **`+0.54M`** | `-0.85M` | `-1.57M` | `+2.3%` | `n/a*` |

*\*On Medicare Buy-In with employer offers enabled, gross PTC (`+$9.54B`), Medicaid (`+$0.23B`), and buy-in pool net (`$0.00B` at `$10,030/yr`) are computed, while the ESI tax-exclusion offset and net federal cost are `NA` because `mbi_ledger()` has not yet built the offer-drop vs. voluntary-exit split. The prior `ffs_medigap` / fixed-offers run (`2.76M` take-up, `+1.02M` insured, `+$9.9B` net federal) is preserved in [`mbi_sensitivities_v023.csv`](results/scorecard_v02/mbi_sensitivities_v023.csv).*

- **Where v0.2.4 aligns:** Medicare Buy-In take-up (`2.94M`, preregistered `ma_integrated` / offers-on specification) is inside the preregistered `1.5M-5.0M` band for ages 55-64, graded after an exploratory pass was seen; net insured (`+0.54M`) and the ACA spillover (`+2.3%` benchmark) are reported, not graded, beside Urban 103577 (`+0.07M`) and RAND RR-4246 (about `1M` from uninsured), both ages 50-64. ACS cross-section age mix matches (`36.2%` vs. `35.3%`, v0.2.0 check). On permanent and temporary enhanced credits, total insured (`+3.16M` vs. `+3.4M`; `+3.88M` vs. `+4.0M`) is close to CBO, **but** that headline is the net of two ~2x offsetting misses in Marketplace and ESI.
- **Not held out or by construction:** P.L. 119-21 (`-5.27M` vs. CBO `-6.0M`, driven largely by CBO 61837 administrative-loss inputs), temporary > permanent insured gains (follows from the `0.31-0.41` temporary-offer multiplier), AFG offer elasticities (three slopes fit to three targets), and mechanical silver-loading pricing (`+10.8%` vs. `+11.4%` mechanical reference).
- **Where v0.2.4 misses (open v0.3 targets):** (1) Employer offer drop-off is ~2x too large on enhanced credits (`-7.34M` vs. CBO `-3.5M`) and public option (`-6.53M`), and the Medicare Buy-In draws more enrollees from ESI (`-1.57M`) than from the Marketplace (`-0.85M`), where Urban draws 1.9M of 2.1M from the Marketplace; Buy-In PTC plus Medicaid rise `+$9.8B` before the ESI offset, against Urban's `+$95M` net federal change. On enhanced credits the over-response inflates Marketplace enrollment (`+9.86M` vs. `+6.9M`) and **net federal cost** (`$50.0B` vs. CBO `$35.0B` 10-yr nominal avg; `$46.3B` vs. `$27.6B` temporary); (2) Tebaldi age-bin elasticities miss on all five age bins (age gradient too flat; older adults too elastic, which bears on the 55+ buy-in); (3) 2023 Family Glitch total insured is close (`+0.33M` vs. CBO 58313 `+0.4M` 2023-32 avg) but misses on composition (nongroup `+0.37M` vs. `+0.9M`, ESI `-0.09M` vs. `-0.6M`); (4) voluntary Medicaid-to-ESI switching is too weak (unwinding to ESI `3.8%` vs. KFF `30.2%`) and 2018 Arkansas work rules overshoot (`75.9%` vs. Sommers `~25%`, source not yet filed); (5) steady-state elasticities overshoot 2026 year-one attrition (`-26.2%` vs. KFF `-18.0%`) due to missing auto-renewal inertia; (6) ePTC benchmark silver premiums fall less than CBO expects (`-3.8%` vs. `-7.6%`); (7) the base claims-to-premium ratio is `1.017` vs. CMS PY2026 `0.842` (`0.870` on PROMPT's basis).

## Repository Map

| Path | Role |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Concise working rules, compute limits, and known code traps (`CLAUDE.md` symlinks here) |
| [`prompt_v02_report.html`](prompt_v02_report.html) | 7-tab standalone interactive report (overview, slide graphics, plain-English guide, validation scorecard, AI-ready miss/code map) |
| [`healthcare_model_slides.qmd`](healthcare_model_slides.qmd) | Quarto RevealJS deck source (`healthcare_model_slides.html` + `healthcare_model_slides.pdf`, assets in `slides_assets/`) |
| `choice_model/` | Core R choice engine (`R/00`–`R/30`), locked config (`config/v02_literature.R`), unified scorecard runner (`scorecard/run_scorecard.R`), report generator (`scorecard/render_report.R`), fast/slow test runners (`ops/`), and validation scripts (`validation_v2/`) |
| `base_file/` | CPS ASEC 2026 base-file pipeline (`R/01`–`R/12`), PolicyEngine tax/eligibility cache, health spending, legal status, and wealth imputation |
| `results/` | Tracked outputs: `results/scorecard_v02/` (`policy_scores.csv`, `policy_scores_ledger.csv`, `benchmarks.csv`, `historical_tests.csv`, `mbi_sensitivities_v023.csv`, `RESULTS.md`), `results/validation_v2/`, and `results/validation_scorecard.csv` |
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
5. **Add offer/voluntary split to `mbi_ledger()`** (`26_medicare_buyin.R`) so Medicare Buy-In net federal cost closes when employer offers are enabled.
