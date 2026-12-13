# Fact check: `notebook_export/` (2026-12-13)

Scope: the four files in `notebook_export/`, checked against the repo at `daaa850` (tag `v0.2.0`). I checked the repo's own files and saved outputs. I re-ran no model code.

Updated 2026-12-13: items fixed by the fact-check edits to the slides, report, `RESULTS.md`, benchmark and historical-test CSVs, and the regenerated bundle have been removed. What remains below is open.

## What is clean

- **02_PROMPT_CODEBASE.txt**: all 35 embedded files are byte-identical to the repo.
- **03_HISIM2_SPEC_AND_OUTSIDE_MODELS.md**: all six embedded files are identical to the repo.
- **01_PROMPT_RESULTS_AND_MISS_MAP.md**: `RESULTS.md` and all five embedded results CSVs match `results/`. In the saved CSVs the ledger identity holds (max residual 7.8e-14) and coverage sums to zero on all 12 rows.
- Headline numbers in the prose and slides match the CSVs, and the tool and data claims check out: PolicyEngine, CMS PY2026 plan PUF, SCF 2022, MEPS-IC 2025, SUSB 2022, the nested logit for singles, the 2021 log-utility form, and the state-FMAP ledger.

## Open items

1. **`offer_temp_mult = 0.4` is a CBO-fitted value** (`00_params.R:331`). It is the ratio of the pre-v0.2 kappas fit to CBO S.3385 and CBO 60437, so the `eptc_temp` employer margin is not held out. *Status:* the replacement $m_s$ = (0.411, 0.371, 0.338, 0.309) is preregistered (`docs/prereg_v021_remove_cbo_fits.md`, commit `b84b2f8`). The bridge run is under way, and the L config is not yet changed.

2. **θ = 0.025 is a rounded CBO-fitted value.** D82a fixed it with no source recorded. It equals D72's 0.02552 rounded, and D72 was jointly fit to CBO 60437, S.3385 and R0. β = 58.09 was fit with θ held there. *Status:* the replacement rule is preregistered: a joint β-θ fit if θ is identified, otherwise θ = 0 with β refit, plus a θ = 1 sensitivity.

3. **Arkansas wording overclaims** (`render_report.R`, Tab 3 misses list). It says the miss shows "the uniform 1:1 procedural ratio overstates state-level losses." Without the ratio the model still cuts 51.1% against Sommers' ~25%, so the ratio is only part of the miss. Suggested wording: "the 1:1 ratio contributes; even without it the model cuts 51.1%."

4. **Stale header comment in the source.** The `00_params.R` header still says parameters are "to be tuned to CBO's published policy responses (indirect inference)" and calls d72 the default. The bundle now carries a scope note, but the source comment itself is unchanged.

5. **CBO-derived inputs that are not score fits.** These are flagged for a decision, not yet changed:
   - The base file's population reweighting, its Marketplace level (`level = "cbo"`) and its Medicaid imputation target (74.4M, `09_medicaid_adjust.R`). These are baseline level targets, so they are disclosed without a row label.
   - The P.L. 119-21 inputs from CBO 61837: churn 10%, procedural share 70% and `procedural_ratio` = 1. The `pl119_wr_rd` row is compared with that same CBO score, so it should be labeled "not held out". The 70% has an independent near-match in KFF's unwinding tracker (69% procedural). The other two have no non-CBO source yet.

## Parameter audit: CBO-fitted values the locked config could inherit from d72

I read every default in `cm_params()` and checked whether `v02_literature.R` overrides it or whether the code ever reads it under L.

| Default | CBO-fitted? | Live under L? |
|---|---|---|
| `offer_temp_mult = 0.4` | Yes (ratio of the S14/D72 kappas fit to S.3385) | **Yes**: `eo_kappa()`, `11_employer_offers.R:393` (open item 1) |
| `offer_kappa`, `offer_kappa_temp` | Yes (60437, S.3385) | No: unused once `synthetic_firms_file` is set (`11_employer_offers.R:390-391`) |
| `beta` (2019 form) | Yes (joint refit) | No: replaced by `beta_single_2021` in 2021 mode (`00_params.R:750`) |
| `un_debt_theta` | Yes (61734 / loss ratio) | **Yes, through the override**: L sets θ = 0.025, the rounded D72 fit (open item 2) |
| `spend_scale = 1/1.1253` | Loss-ratio stand-in | No: overridden to 1 |

Everything else either comes from CMS, MEPS, MEPS-IC, KFF or SCF data, or is a labeled assumption that wasn't fit to any score (`budget_frac`, `tier_prem_ratio`, `ledger_dual_cost_share`, `mbi_lambda`, ...), or is switched off under L. `fam_obs_tie2` and `fam_pub_dominance` are code fixes (D87/D88), not fitted values.
