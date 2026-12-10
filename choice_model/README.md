# PROMPT Choice Model (`choice_model/`)

Core household health insurance choice, risk-pool repricing, employer offer response, policy-scoring, and multi-year projection engine for **PROMPT** (Prompt-coded Reform Outlay Microsimulation & Policy Testbed).

> The chronological Sessions 1–15d lab notebook previously in this file is archived at `docs/archive/logs/choice_model_lab_notebook_s1_p3.md`.

## Module Map (`choice_model/R/`)

| File(s) | Role |
|---|---|
| `00_params.R` | `cm_params(preset = "d72", ...)`, `cm_params_from_config()`, validated overrides, and legacy env shim `cm_params_from_env()` |
| `01_plan_design.R` | Plan designs (CMS PY2026 PUFs by state/metal/CSR variant) and OOP/AV functions |
| `02_nested_logit.R`, `06_gnl.R` | Nested logit (singles) and Generalized Nested Logit (families) choice probabilities & logsums |
| `03_singles_data.R`, `04_utility.R`, `05_calibrate.R` | Single-person HIU data prep, 2019 linear / 2021 log utility, and exact cell/member shifter calibration |
| `07_family_data.R`, `08_family_utility.R`, `09_family_calibrate.R` | Multi-person HIU data prep (12 alternatives incl. `SMk`), family utility, and member-level shifter calibration |
| `10_premium_loop.R` | Nongroup risk-pool repricing (`solve_premiums`, `solve_premiums_silver` with silver-only CSR loading) |
| `11_employer_offers.R`, `18_esi_contrib.R` | Employer offer-loss & two-way offer-gain model (`eo_scenario`), KFF firm-size contributions (T2b), wage pass-through (T2a), coworker mixing (T2c) |
| `12_uninsured_wealth.R` | Optional SCF wealth-based uninsured debt cost (`HISIM_UN_WEALTH`) |
| `13_projection.R`, `13b_projection_fast.R`, `14_ptc_full.R`, `15_transition.R` | 2026-2036 projection engine, exact 1-homogeneous fast path, full PTC outlay (`proj_ptc_full`), and transition layer |
| `16_scenario.R`, `17_switches.R`, `18_ledger.R`, `19_displaced_income.R` | Decoupled scenario engine (`calibrate_baseline`, `build_scenario_state`, `score_policy`), Phase 3 switches, federal budget ledger, and displaced-income rules |
| `20_kids_switch.R`, `21_kids_family_alt.R`, `21_nondep_par.R`, `22_nondep_par_scenario.R`, `23_age_coverage.R` | Phase 5 MediKids (S. 5037) kids switches, family alternatives, Stage 2 Route S (ages 19-25), and age-band coverage accounting |
| `28_public_option.R` | Public option as a chosen plan (default OFF; `score_policy(po = po_config(...))`, `run_projection.R` scenarios `po`, `po_enh`, `po_offers`, `po_enh_offers`): within-tier composite of the private and public plan (singles and families, on and off exchange), ratio pricing, one outer premium root with an inner private/public silver-load iteration, benchmark statutes, insurer response `rho`, market-pool risk adjustment `ra`, ledger lines (receipts, backstop, start-up), per-run diagnostic tables. Design: `docs/research/designs/public_option_choice_design.md`; rulings: `docs/research/decisions/public_option_design_rulings.md`. The Tier-1/Tier-2 reduced-form modules (24, 25) were retired. Tests: `tests/test_public_option_choice.R` |
| `26_medicare_buyin.R` | Medicare Buy-In at 55 (default OFF, `mbi_*`): Medicare OOP engine (`oop_medicare`), COBRA/retiree repricing, singles `MBI` alternative and family composite variants, two-pool `(phi_aca, P_mbi)` equilibrium, ledger. Data: `choice_model/data/meps_55_64_service_shares.csv` |

## Presets & Configs

- **`d72`** is the current default of `cm_params()`. It uses per-member family tier constants and the D72 refit on the v4 base. The [enhanced-credit reconciliation](../docs/research/results/aca_ptc_reconciliation.md) pins this preset explicitly.
- **Phase 1 foundation (`choice_model/config/rebaseline_phase1.R`)** uses the v6 civilian base with `spend_scale = 1`, state FMAPs, and BHP and Section 1332 accounting. It supplies the starting configuration for Phase 2.
- **`s14` (frozen, `choice_model/config/s14.R`):** Base file `v4`, CMS PY2026 real plans, silver-only CSR loading, 2019 linear utility, `beta = 1.05e-3`, `theta = 0.030`, `spend_scale = 1/1.1253`, `mcd_credit_bar = TRUE`, `off_dominance = TRUE`, `offer_kappa = 2.45e-4` (perm) / `9.75e-5` (temp). All Phase 4–5 extensions default OFF.
- **`configA` (`choice_model/config/configA.R`):** Session 15d diagnostic config (`prem_scale = 0.89`, `spend_scale = 0.7909`, `fam_segment = TRUE`); analysis-only, not default (D29).

## Running Models & Tests

Always run from the repository root with one thread-pinned R process:

```bash
# Parameter & config invariants (~2s)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R

# v0.2 rebaseline gate suite. Use GATE_SCOPE=full only to compare historical score identities.
bash choice_model/ops/run_gates.sh

# Base-year combined enhanced-PTC run (~2 min)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_combined.R

# 2026-2036 projection with config overrides
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R \
  --config=choice_model/config/s14.R --set=offers=perm
```

## Directory Layout

- `config/` — Named parameter configs (`s14.R`, `configA.R`).
- `data/` & `data_build/` — Small tracked lookup CSVs (CMS PY2026 plans/tiers, KFF EHBS 2025) and build script.
- `tests/` — 32 unit and bit-identity test scripts.
- `validation/` — Held-out validation scripts (`validate.R`, `credit_check.R`, `diagnose_esi.R`, `oep_2025_2026_change.R`).
- `analysis/` — Active Phase 5 MediKids runners; historical Session 5–15d and Phase 2–4 scripts live in `analysis/archive/`.
- `output/` — **Gitignored runtime output directory** (CSVs, RDS, logs). Put prose reports in `docs/research/` and curated headline tables in `results/`.

## Phase 2 candidate

Use `choice_model/config/rebaseline_phase2.R` for the structural candidate. It inherits the civilian Phase 1 base, statewide FMAP, and BHP and Section 1332 accounting. Phase 3 will fit responsiveness to literature and lock the default.

- The 2021 model uses separate single and family scales, a $1,000 floor per equivalent adult, and one SCF cash cap per HIU draw. The initial scales both equal 27 pending independent calibration. The employer calculation holds plan availability, spending, and schedule terms fixed under the compensating transfer. If the log consumption floor puts the no-offer target below the attainable range, the solver uses the cash-exhaustion bound.
- Synthetic firms use the 2025 MEPS-IC margins and the 2022 Census SUSB employment weights. CPS NOEMP already counts all locations. The public tables publish size-by-industry and size-by-low-wage rates separately. The build combines their log-odds contrasts and pools flagged cells. Size-specific offer slopes are provisional.
- CMS PY2026 county selections weight the rating-area draw. Alaska's ZIP3 areas use Census ZCTA land overlap to allocate county selections. The Rate PUF supplies age-21 prices and issuer counts. Under D78, SBM states continue to use the state-level fallback.
- The 2025 backcast build uses the 2025 CPS ASEC, 2024 tax and income years, 2025 coverage law and CMS controls. The default keeps raw CMS enrollment. Set the build's argument to `2300000` for the improper-enrollment sensitivity. The 2026 ASEC remains a separate sensitivity under D79.

Build inputs from the repository root after staging the files listed in the corresponding data provenance notes.

```bash
python3 choice_model/data_build/stage_meps_ic_2025.py \
  data/raw/meps_ic_2025_2026-12-09 data/raw/meps_ic_2025_2026-12-09/offer_margins.csv
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/build_synthetic_firms.R

python3 choice_model/data_build/stage_rating_area_weights.py \
  data/raw/cms_rating_areas_2026-12-09 \
  'data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP County-Level Public Use File.csv' \
  choice_model/data/exchange_py2026_rating_areas.csv \
  data/raw/cms_rating_areas_2026-12-09/area_weights.csv
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/assign_rating_areas.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript base_file/build_2025_v6.R
```
