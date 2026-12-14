# Tier 2 under the Option A parameters: decisions

Registered December 11, 2026, before any run. This is a comparison, not a regrade. The D80 Tier 2 record under the locked D82a config (SHA-256 `9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079`, Addendum 1 corrected) remains the graded record. Nothing in this run can change the lock, a parameter, a band, or a status of record. A pass under Option A would not reinstate it.

## Question

Did the D82a amendment change real-world performance? Rerun the D80 Tier 2 backcasts with the beta and theta from the original Option A fit (`d28c70a`) and report the results beside the locked results.

## Parameter vector

Build the vector from the locked config with five named overrides:

`cm_params_from_config("choice_model/config/v02_literature.R", beta_single_2021 = 57.5808701096981, beta_family_2021 = 57.5808701096981, un_debt_theta_2021 = 0.00805932559326952, un_debt_theta = 0.00805932559326952, offer_kappa_size = c(lt25 = k1, s25_99 = k1, s100_999 = k2, s1000p = k3))`

Here `k1`, `k2` and `k3` are the three slopes in `results/validation_v2/option_a_d28c70a/tier1_parameters.csv`, mapped the same way the locked config maps them. This reproduces the Option A fit's parameters because the locked config differs from `rebaseline_phase2.R` only in these fields and in `mu` and `mu_family`. Those two equal the preset defaults, so the Option A fit's nest override at 0.50 left them unchanged. The offer slopes do not enter the backcast, which never calls the employer offer model, so in practice this is a beta-and-theta comparison.

Before any backcast runs, compare every field of this list with the locked list. Only `beta`, `beta_single_2021`, `beta_family_2021`, `un_debt_theta`, `un_debt_theta_2021` and `offer_kappa_size` may differ. Any other difference stops the run, and the stop is reported.

## Run

- Use `02_backcast_real_world.R` with every Addendum 1 input correction in place.
- Add an optional override, `--param-vector option_a`. It applies the five overrides inside `settings_2025()` and to the 2026 `prm`, writes to `choice_model/output/tier2-option-a/`, and labels rows `option_a_counterfactual`.
- With no argument, the script's behavior and outputs stay byte-identical. One default run is checked against the committed Addendum 1 CSVs to the last digit before the Option A run.
- Add these two files to the script's `records` check.
- Run Backcasts 1, 2 and 4 with identical inputs, universes, metrics, bands and status rules. Backcast 3 remains `DEFERRED_BY_D80`. The D81 forecast is out of scope.
- One run. No variants, no further parameter vectors.

## Report

- One table with the locked value, the Option A value and the difference for every Backcast 1, 2 and 4 row, plus both statuses under the D80 bands. Both Backcast 1 baselines in millions.
- **First stage, Backcast 1.** The weighted mean annual change in the benchmark net premium (benchmark premium less credit, floored at zero) between the enhanced and statutory arms. Report it for baseline modeled Marketplace enrollees in each graded cohort, under each vector.
- The output CSV is committed to `results/validation_v2/option_a_d28c70a/tier2_backcasts.csv`.
- No sampling uncertainty is computed. Small differences are reported, not interpreted.
