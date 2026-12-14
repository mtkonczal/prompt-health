# Fact check: `notebook_export/` (2026-12-13)

Scope: the four files in `notebook_export/`, checked against the repo at `daaa850` (tag `v0.2.0`). I checked the repo's own files and saved outputs. I re-ran no model code.

Updated 2026-12-13: items fixed by the fact-check edits to the slides, report, `RESULTS.md`, benchmark and historical-test CSVs, and the regenerated bundle have been removed. What remains below is open.

## What is clean

- **02_PROMPT_CODEBASE.txt**: all 35 embedded files are byte-identical to the repo.
- **03_HISIM2_SPEC_AND_OUTSIDE_MODELS.md**: all six embedded files are identical to the repo.
- **01_PROMPT_RESULTS_AND_MISS_MAP.md**: `RESULTS.md` and all five embedded results CSVs match `results/`. In the saved CSVs the ledger identity holds (max residual 7.8e-14) and coverage sums to zero on all 12 rows.
- Headline numbers in the prose and slides match the CSVs, and the tool and data claims check out: PolicyEngine, CMS PY2026 plan PUF, SCF 2022, MEPS-IC 2025, SUSB 2022, the nested logit for singles, the 2021 log-utility form, and the state-FMAP ledger.

## Open items

Status as of 2026-12-13, after v0.2.1 (branch `v0.2.1-remove-cbo-fits`).

1. **Resolved in v0.2.1: `offer_temp_mult = 0.4` was a CBO-fitted value.** Replaced by the BDS-based size vector (0.411, 0.371, 0.338, 0.309), installed in L (`f321329`). Sensitivities are in `results/scorecard_v02/eptc_temp_sensitivities_v021.csv`.

2. **Resolved in v0.2.1: θ = 0.025 was a rounded CBO-fitted value.** Replaced by θ = 0, the preregistered fallback (`docs/v021_decisions.md` R1, R2, R5). The moments cannot pin θ, and they mildly prefer θ near 0.25.

3. **Fixed: Arkansas wording overclaimed** (`6f249f6`).

4. **Open: stale header comment in the source.** The `00_params.R` header still says parameters are "to be tuned to CBO's published policy responses (indirect inference)" and calls d72 the default. The bundle carries a scope note, but the source comment is unchanged.

5. **Open: CBO-derived inputs that are not score fits.**
   - The base file's population reweighting, its Marketplace level (`level = "cbo"`) and its Medicaid target (74.4M). These are baseline level targets, disclosed without a row label.
   - The P.L. 119-21 inputs from CBO 61837: churn 10%, procedural share 70% and `procedural_ratio` = 1. The `pl119_wr_rd` row is labeled "not held out". The 70% has an independent near-match in KFF's unwinding tracker (69% procedural).

6. **Open: `results/validation_scorecard.csv` (42 tests) holds v0.2.0-build values.** It was not regenerated for v0.2.1, and the report labels that tab "v0.2.0 build".

## Parameter audit: CBO-fitted values the locked config could inherit from d72

I read every default in `cm_params()` and checked whether `v02_literature.R` overrides it or whether the code ever reads it under L.

| Default | CBO-fitted? | Live under L? |
|---|---|---|
| `offer_temp_mult = 0.4` | Yes (ratio of the S14/D72 kappas fit to S.3385) | Was live; replaced in v0.2.1 (item 1) |
| `offer_kappa`, `offer_kappa_temp` | Yes (60437, S.3385) | No: unused once `synthetic_firms_file` is set (`11_employer_offers.R:390-391`) |
| `beta` (2019 form) | Yes (joint refit) | No: replaced by `beta_single_2021` in 2021 mode (`00_params.R:750`) |
| `un_debt_theta` | Yes (61734 / loss ratio) | Was live through the override; L now sets θ = 0 (item 2) |
| `spend_scale = 1/1.1253` | Loss-ratio stand-in | No: overridden to 1 |

Everything else either comes from CMS, MEPS, MEPS-IC, KFF or SCF data, or is a labeled assumption that wasn't fit to any score (`budget_frac`, `tier_prem_ratio`, `ledger_dual_cost_share`, `mbi_lambda`, ...), or is switched off under L. `fam_obs_tie2` and `fam_pub_dominance` are code fixes (D87/D88), not fitted values.
