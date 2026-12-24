# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Status: Core v0.3.15 on `main` (December 23, 2026; tag `v0.3.15`).** Earlier versions are tagged; `v0.4` is reserved for the launch lock. An open-source R microsimulation model of U.S. under-65 health insurance coverage, premiums, subsidies, and federal outlays (283.4M Social Security area baseline in 2026; 238.12M modeled under-65 civilian non-Medicare choice universe), built independently from public data and the Congressional Budget Office's published **HISIM2** documentation.

> **Start here: [v0.3.15 release note](docs/v0315_release.md)**, with the current results, the known problems and which scores can be cited. Then [what v0.3.15 covers](docs/v0315_policies.md): every policy we've run, beside outside estimates. The interactive reports below cover earlier versions.

## Core v0.3.15 at a glance

| | PROMPT v0.3.15 | CBO |
|---|---:|---:|
| Permanent enhanced credits: insured, one year / yearly average | +3.15M | +3.4M |
| Permanent enhanced credits: net cost, FY2027-35 | $462B | $326B |
| Credits under current law, FY2027-35 | $850B | $853B |
| Work requirements and redeterminations: insured, one year | -5.30M | -6.0M (derived sum) |

Permanent credits cost about 40% more here than at CBO, and two of three graded backcasts still fail. Draft runs that follow actual bills now cover a public option, Medicare for America, a Medicare buy-in, MediKids and the individual mandate. [None of those can be cited yet](docs/v0315_policies.md). The locked settings are `choice_model/config/v0315_literature.R` and `choice_model/config/v0315_persistence.R`.

> **Earlier: Interactive 7-Tab Core v0.3.5 Report & Slides** (full results in [`results/scorecard_v035/RESULTS.md`](results/scorecard_v035/RESULTS.md))
> - **7-Tab Core v0.3.5 Evaluation Report:** [Local file (`prompt_v035_report.html`)](prompt_v035_report.html) | [Markdown summary (`RESULTS.md`)](results/scorecard_v035/RESULTS.md)
> - **Prior Core v0.3 Report & Slides (preserved):** [`prompt_v03_report.html`](prompt_v03_report.html) | [`results/scorecard_v03/RESULTS.md`](results/scorecard_v03/RESULTS.md) | [PDF slideshow](healthcare_model_slides.pdf)
> - **Prior v0.2.5 Report (preserved):** [`prompt_v02_report.html`](prompt_v02_report.html) | [`results/scorecard_v025/RESULTS.md`](results/scorecard_v025/RESULTS.md)

PROMPT is not CBO's internal code, does not use confidential IRS or claims data, and is not an official CBO product. It combines public data (CPS ASEC, PolicyEngine tax and Medicaid rules, CMS PY2026 Marketplace plan designs, SCF wealth, MEPS-HC Medicaid OOP shares, KFF EHBS 2026 employer plans, synthetic MEPS-IC firms) with an R household choice engine (nested logit for singles, 26-alternative Generalized Nested Logit for families, 2021 log utility), endogenous risk-pool repricing with silver-only CSR loading, employer offer responses, and a closed one-year federal budget ledger.

## What Core v0.3.5 adds on top of Core v0.3

Core v0.3.5 keeps Core v0.3 household Tier 1 parameters and AFG private-sector `kappa` locked untouched, adding two locked configs ([`choice_model/config/v035_literature.R`](choice_model/config/v035_literature.R), SHA-256 `1b40c790...`, `r = 0` converged `1e-8`; and [`choice_model/config/v035_persistence.R`](choice_model/config/v035_persistence.R), SHA-256 `4bebe589...`, 10-year Abraham employee-weighted `r_w = 0.9340`) covering E1 nonworker offer freeze (`3.05M` retired/disabled/NILF holders), E2 matched private donor imputation (`COW 4/5`), E3 room-based 2026 OASDI cap proration and federal on/off-budget split, E4 joint outer convergence (`1e-8`) + in-loop MEPS-IC Markov-persistence offer recursion, and `mbi_stable_sum = TRUE` (`-4.84e-14 M` MBI conservation). Full scorecard, 10-year trajectories, sensitivity matrix, external DiD/W19 checks, and dated stop-rule exceptions live in [`results/scorecard_v035/RESULTS.md`](results/scorecard_v035/RESULTS.md), [`docs/v035_decisions.md`](docs/v035_decisions.md), [`docs/v035_referee_log.md`](docs/v035_referee_log.md), and [`prompt_v035_report.html`](prompt_v035_report.html).

## How PROMPT Core v0.3 is calibrated and tested

PROMPT Core v0.3 uses one locked literature calibration ([`choice_model/config/v03_literature.R`](choice_model/config/v03_literature.R), SHA-256 `8fac98ce...`; `v02_literature.R` preserved). Published estimates enter strictly as Tier 1 inputs, matched in their own estimand and in real 2026 dollars:
- **Tebaldi (2025), seven age bins + Online Appendix Tables S2/S3 income slope.** Matched on his universe (subsidized adults 26 to 64 at 138 to 400% FPL, no dependents) by `beta(age, fpl) = beta(age) * (clamp(fpl_proj_base, 138, 400) / 214.2)^eta` with `eta = 0.8767` (SE `0.0585`).
- **CommCare (Finkelstein, Hendren and Shepard 2019).** Matched at its own standard error (`-24.93%` vs. `-25.53%`, `z = +0.08`).
- **Abraham, Feldman and Graven (2014).** Three firm-size offer elasticities matched under policy-path holder mechanics (`holders_drop`).

Validation uses post-revision real-world backcasts, frozen Dec 11, 2026 prospective 2027 bets, and held-out literature checks. CBO, Urban, and RAND are comparisons, never fit targets. No behavioral parameter is fit to an outside score.

**What Core v0.3 changed** ([`docs/prereg_v03.md`](docs/prereg_v03.md), [`docs/v03_decisions.md`](docs/v03_decisions.md), [`docs/v03_referee_log.md`](docs/v03_referee_log.md)):
- **Employer-offer calibration defect fixed (`holders_drop`).** v0.2 evaluated AFG's +10% price shock across all workers (including nonholders with zero pass-through wage), inflating small-firm `kappa` ~2.5x. Matching policy-path holder mechanics lowers `kappa` to `(3.19, 6.23, 3.57)e-4` and cuts permanent ePTC ESI loss from `-6.29M` to `-4.04M` (`-4.85M` with public-sector offers unfrozen in Rung 3b).
- **Income heterogeneity `eta = 0.8767`.** Identified from Tebaldi Tables S2/S3 inside `[138, 400]`% FPL; improves the >400% FPL expiration backcast by +4.6 pp (`-23.9%` -> `-28.5%`, SBM `-32.7%`).
- **Sourced constants and W12 cells.** Saltzman (2019) `mu = 0.35` on MKT/OFF (retired from held-out), MEPS-HC 2023-24 `mcd_oop_share = 0.0291`, KFF EHBS 2026 ESI plan design `(D = $1,733, c1 = 0.20, M = $4,573)` with split premium/contribution growth (`1.050` total; `+16.1%` single / `+9.1%` family worker contributions), and W12 cell cuts on `MKT`/`ESI` only.
- **Closed Medicare Buy-In ledger & PO Anderson solver.** `mbi_ledger()` now closes with offers on (`0` residual on all 6 policies), includes BHP/1332, and fixes a state-FMAP omission (`0.00e+00` cross-impl diff vs. `ledger_compute()`). Type-II Anderson acceleration eliminates all public-option inner CSR cap hits (`gap <= 1.3e-10`).
- **Disclosures:** Search asymmetry is disclosed (every defect fix moved ePTC toward CBO); `offer_public_freeze = TRUE` was confirmed by the owner on structural grounds (2026-12-19) with Rung 3b (`FALSE`) shown beside Core v0.3 everywhere.

### Headline scorecard (Core v0.3 vs. CBO, Urban, and RAND)

| Policy Proposal | Outside Benchmark (Insured) | PROMPT v0.3 Insured | PROMPT MKT | PROMPT ESI | Bench. Prem. | 1-Yr Net Fed. (2026 $) |
|---|---|---:|---:|---:|---:|---:|
| **Permanent ACA Enhanced Credits** | CBO `+3.4M` / Urban `+4.9M` | **`+3.12M`** | `+7.10M` | `-4.04M` | `-3.3%` | `+$43.2B` |
| **3-Year ACA Enhanced Credits (2028)** | CBO `+4.0M` (ESI `-2.1M`) | **`+3.44M`** | `+5.74M` | `-2.14M` | `-3.8%` | `+$40.3B` |
| **P.L. 119-21 Work Rules + 6-Mo Checks** (not held out: uses CBO 61837 inputs) | CBO `-6.0M` (derived sum, matched scope) | **`-5.26M`** | `+0.05M` | `+0.19M` | `-0.0%` | `-$57.4B` |
| **Public Option (Marketplace)** | Urban 2020 / RAND RR-3153 `+0.16M to +1.2M` | **`+1.47M`** | `+2.56M` | `-3.91M` | `-12.8%` | `-$19.8B` |
| **Medicare Buy-In (Age 55+, `ma_integrated`, offers on)** | Take-up graded vs. `1.5M-5.0M` (`2.73M`); insured reported vs. Urban `+0.07M` (50-64) | **`+0.67M`** | `-1.05M` | `-0.95M` | `+1.9%` | `+$5.4B` |
| **MediKids (Ages 0-18, ungraded)** | No outside score | **`+1.18M`** | `-0.81M` | `+1.32M` | `+0.6%` | `+$30.6B` |

- **Real-world tests (post-revision):** 2025-26 individual market `-21.2%` vs. KFF `-18%` (`pass_post_revision`, band `-22%` to `-10%`, prereg `"Slightly more negative"`); >400% FPL cliff `-28.5%` (`fail_post_revision`, +4.6 pp closer than v0.2.5's `-23.9%`, prereg `"Substantially more negative, toward -35% to -55%"` direction match / magnitude short); 2018 silver loading `250-400%` `+47.6%` (`fail_post_revision`, prereg `"Uncertain / likely still overshoots"`, bronze `-13.12 pp`).
- **Honest remaining misses (v0.3.5 backlog):**
  1. **Within-Marketplace Silver substitution (Tebaldi Table 3 row 4, held out):** `-1.46%` to `-0.49%` vs. `-2.48%` to `-1.49%` (weakened across all 7 bins; rung decomposition shows `mu = 0.50 -> 0.35` moved row 4 by only `-0.02` to `+0.02 pp`, while `eta = 0.8767` drove ~88-90% of the weakening).
  2. **Public option insured (`+1.47M`, R3b `+1.30M`) sits above Urban/RAND (`+0.16M` to `+1.2M`):** solver-only check confirms 100% of the `+0.03M -> +1.47M` move comes from v0.3 calibration changes, not Anderson acceleration (`-1.6e-6 M`).
  3. **2018 silver loading (`+47.6%` vs. `+8%` to `+14%`)** and **>400% FPL expiration cliff (`-28.5%` vs. `-34.7%`)**.
  4. **Year-one auto-renewal inertia** (Feb Marketplace `-22.6%` vs. `-11.9%`) and **SIPP monthly hours volatility** (Arkansas work rules `72.2%` vs. `~25%`).
  5. **Benchmark silver premium feedback (`-3.3% / -3.8%` vs. `-7.6% / -9.0%`)**, claims level (`R0 = 1.016` vs. CMS `0.842`), MediKids dual-coverage stacking (`+20.4M`), and `5.55M` unmatched `PEIO1COW 0/6-8` offer holders (`22.2%` of lost offers, including `2.7M` retired/NILF losing `0.21M` offers at `mean d = 0.090`).

  Full analysis in [`results/scorecard_v03/RESULTS.md`](results/scorecard_v03/RESULTS.md).

## Repository Map

| Path | Role |
|---|---|
| [`docs/prereg_v03.md`](docs/prereg_v03.md), [`docs/v03_decisions.md`](docs/v03_decisions.md), [`docs/v03_referee_log.md`](docs/v03_referee_log.md) | Core v0.3 preregistration, V1-V16 decisions log, and independent Claude Opus 5.5 + Codex Astra referee audit record |
| [`docs/read_me_first.md`](docs/read_me_first.md), [`docs/methods.md`](docs/methods.md), [`docs/calibration_and_evidence.md`](docs/calibration_and_evidence.md) | Orientation, glossary, mechanism-by-mechanism methods, and evidence map |
| [`AGENTS.md`](AGENTS.md) | Working rules, compute limits, and known code traps (`CLAUDE.md` symlinks here) |
| [`prompt_v03_report.html`](prompt_v03_report.html) (`prompt_v02_report.html`) | 7-tab standalone interactive Core v0.3 report (v0.2.5 preserved) |
| [`healthcare_model_slides.qmd`](healthcare_model_slides.qmd) | Quarto RevealJS deck source (`healthcare_model_slides.html` + `healthcare_model_slides.pdf`, assets in `slides_assets/`) |
| `choice_model/` | Core R choice engine (`R/00`-`R/30`), locked configs (`config/v03_literature.R`, `config/v02_literature.R`), unified scorecard runner (`scorecard/run_scorecard.R`), report generators (`scorecard/render_report_v03.R`, `render_report.R`), fast/slow test runners (`ops/`), and validation scripts (`validation_v2/`) |
| `base_file/` | CPS ASEC 2026 base-file pipeline (`R/01`-`R/12`), PolicyEngine tax/eligibility cache, health spending, legal status, and wealth imputation |
| `results/` | Tracked outputs: `results/scorecard_v03/` (Core v0.3 scorecard, ledger, R3b side-by-side, historical tests, `RESULTS.md`), `results/validation_v2/v03_fit/` (Phase 3 ladder, SEs, sensitivities, held-out & PO Anderson verification), plus archived v0.2.5 (`results/scorecard_v025/`) and v0.2.4 (`results/scorecard_v02/`) records |
| `hisim2_spec/`, `targets/`, `references/`, `tax_units/`, `pgm_r/` | Formal HISIM2 specifications, CBO target CSVs, curated external docs, and CBO tax-unit / PGM R translations |

## Quickstart & Running Tests

Always run from the repository root with thread-pinned R (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`):

```bash
# 1. Fast unit & accounting test suite (~6 sec)
bash choice_model/ops/run_fast_tests.sh

# Current version: check the v0.3.15 scorecard setup without running it
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --dry-run --config=choice_model/config/v0315_literature.R

# 2. Dry-run the Core v0.3 scorecard runner (~2 sec)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --dry-run --config=choice_model/config/v03_literature.R

# 3. Run Core v0.3 policies
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --config=choice_model/config/v03_literature.R --out=results/scorecard_v03/policy_scores.csv --rds-dir=choice_model/output/scorecard_v03

# 4. Regenerate the Core v0.3 7-tab HTML report and HTML/PDF slideshow from live CSVs
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report_v03.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 quarto render healthcare_model_slides.qmd && python3 slides_assets/export_pdf.py
```
