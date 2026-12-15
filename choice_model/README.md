# PROMPT Choice Model (`choice_model/`)

Core household health insurance choice, risk-pool repricing, employer offer response, policy-scoring, and multi-year projection engine for **PROMPT** (Prompt-coded Reform Outlay Microsimulation & Policy Testbed).

## Locked Configuration

- **`choice_model/config/v02_literature.R`** (Calibration **L**, `preset = "v02"`, v0.2.5): 2021 expected log utility with an age-specific logit scale β(age) (continuous piecewise-linear, knots at Tebaldi's bin midpoints, fit to his seven Table 3 bins in 2026 dollars; families use the mean over adults), θ = 0, AFG firm-size offer slopes, BDS firm-death temporary-offer multiplier, shifter age cells at Tebaldi's edges. See `docs/prereg_v025_age_beta.md` and `docs/v025_decisions.md`.
- Legacy v0.1 presets (`d72`, `s14`, `p2`, `p4`, `p4s14`) and retired Calibration A (`v02_anchored_2026.R`) were removed in v0.2.2 (archived at tag `v0.2.0`). v0.2.5 removed the CBO-fitted transition λ, the Calibration A β search, and the broken `run_singles/families/combined.R` runners; superseded fit scripts are in `validation_v2/archive/`.

## Module Map (`choice_model/R/`)

| File(s) | Role |
|---|---|
| `00_params.R` | `cm_params(preset = "v02", ...)`, `cm_params_from_config()`, validated overrides |
| `01_plan_design.R` | CMS PY2026 plan designs by state/metal/CSR variant and OOP/AV functions |
| `02_nested_logit.R`, `06_gnl.R` | Nested logit (singles) and Generalized Nested Logit (families) choice probabilities and logsums |
| `03_singles_data.R`, `04_utility.R`, `05_calibrate.R` | Single-person HIU data prep, 2021 log utility, and exact cell/member shifter calibration |
| `07_family_data.R`, `08_family_utility.R`, `09_family_calibrate.R` | Multi-person HIU data prep (26 alternatives incl. `SMk`), family utility, and member-level shifter calibration |
| `10_premium_loop.R` | Nongroup risk-pool repricing (`solve_premiums`, `solve_premiums_silver` with silver-only CSR loading) |
| `11_employer_offers.R`, `18_esi_contrib.R` | Employer offer-loss and two-way offer-gain model (`eo_scenario`), KFF firm-size contributions, wage pass-through, coworker mixing |
| `12_uninsured_wealth.R` | SCF wealth-based uninsured debt cost cap |
| `13_projection.R`, `13b_projection_fast.R`, `14_ptc_full.R`, `15_transition.R` | 2026-2036 projection engine, fast path, full PTC outlay (`proj_ptc_full`), and transition layer |
| `16_scenario.R`, `17_switches.R`, `18_ledger.R`, `19_displaced_income.R` | Scenario engine (`calibrate_baseline`, `build_scenario_state`, `score_policy`), policy switches, federal budget ledger, and displaced-income rules |
| `20_kids_switch.R`, `21_kids_family_alt.R`, `21_nondep_par.R`, `22_nondep_par_scenario.R`, `23_age_coverage.R` | MediKids (S. 5037) kids switches, family alternatives, Stage 2 Route S (ages 19-25), and age-band coverage accounting |
| `26_medicare_buyin.R` | Medicare Buy-In at 55+ (default OFF, `mbi_*`): Medicare OOP engine (`oop_medicare`), `ma_integrated` / `ffs_medigap` / `ffs_bare` designs, two-pool `(phi_aca, P_mbi)` equilibrium, employer offer passes, and ledger |
| `28_public_option.R` | Public option as a chosen plan (default OFF, `po_config(...)`): within-tier composite of private and public plans, ratio pricing, outer premium root with inner silver-load loop, insurer response `rho`, and ledger lines |
| `27_pl119_ptc_bar.R`, `29_pl119_switches.R` | P.L. 119-21 lawful-noncitizen credit bar from 2027 (sec. 71301) and work requirements (sec. 71119) with six-month redeterminations (sec. 71107) |
| `30_d88_hold.R` | D88 hold-at-base sensitivity for children's Medicaid/CHIP (enhanced-credit extension) |

## Running Models & Tests

Always run from the repository root with one thread-pinned R process:

```bash
# Fast unit & accounting suite (<10s)
bash choice_model/ops/run_fast_tests.sh

# Slow end-to-end policy, ledger, and v0.2 fixture checks (on demand)
bash choice_model/ops/run_slow_tests.sh

# Unified scorecard runner (dry run ~2s, or run selected policies)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --dry-run
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --policy=eptc_perm

# Multi-year projection (defaults to choice_model/config/v02_literature.R)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2027:2030 perm_offers mytag
```

## Directory Layout

- `config/` - Locked calibration (`v02_literature.R`) and SHA-256 checksum (`v02_literature.sha256`).
- `data/` & `data_build/` - Tracked lookup CSVs (CMS PY2026 plans/tiers, KFF EHBS 2025, MEPS 55-64 service shares) and data build scripts.
- `ops/` - Fast and slow test runners (`run_fast_tests.sh`, `run_slow_tests.sh`).
- `scorecard/` - Unified scorecard runner (`run_scorecard.R`), historical test runner (`run_historical_tests.R`), and 7-tab HTML report generator (`render_report.R`).
- `tests/` - Unit, accounting, module, and v0.2 regression fixture tests. *(In v0.2.3, 6 legacy tests referencing removed `s14` presets and 2 legacy linear-utility tests `test_esi_passthrough.R` and `test_homogeneity.R` were removed.)*
- `validation_v2/` - Literature elasticity calibration (`15_v021_theta_fit.R`), real-world backcasts (`02_backcast_real_world.R`), and 2027 prospective forecasts (`predict_2027.R`).
- `output/` - **Gitignored runtime output directory** (CSVs, RDS, logs). Put curated headline tables in `results/`.
