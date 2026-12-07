# Reviewer2: state-level paid-enrollment contrast, recommended design

2026-12-07. Written without reading any CMS state values.

## Endpoints

- **S1, national ratio.** R = model decline (enhanced to current law, all people, summed over included states) / observed decline (effectuated enrollment, February 2025 to February 2026, same states). Pass if R is in [1, 3]. Keep the 2% floor rule. Bound the observed side for 65+, since the model covers only people under 65.
- **S2, cross-state slope.** Regress each state's observed decline on its model decline, with an intercept.
  - If observed = m × model, with m a common first-year muting factor, the slope is m. k = 3 implies m in [1/3, 1], so the **acceptable range is [0.33, 1.0]**.
  - The intercept absorbs national confounders, such as the federal integrity provisions and OBBBA.
  - A slope at or below zero fails.
  - Pass if the corrected 90% interval lies inside the range, fail if it lies wholly outside, and otherwise inconclusive. With about 40 states, inconclusive is likely; say so in advance.
- **S3, APTC recipients (secondary).** Compare the state decline in recipients with the model's positive-credit decline, using the S1 and S2 rules.
- **Descriptive.** Plot S2 residuals against each state's PY2025 share at or above 400%, its share at 100-150% and KFF's state benchmark change.

## Exclusions

Freeze these from the verified confounder table before any values are read.

1. **BHP or 1332 basic-program states in either year:** MN, NY, OR (and DC if applicable).
2. **Substantial 2026 backfill.** Exclude a state if its program replaces at least 50% of the lost enhanced credit for bands holding at least 10% of PY2025 enrollment (likely NM). Run partial-backfill states as a sensitivity with an indicator.
3. **Platform move between the two Februaries:** IL, as a sensitivity. GA moved before PY2025, so keep it.
4. **Small model samples:** fewer than 50 unweighted marketplace HIUs in either model state.
5. **`NR` or missing cells:** drop the state from both years. If more than 5% of enrollment is dropped, the result is inconclusive.

Report the share of enrollment excluded under each rule. Test state-based marketplace auto re-enrollment rules with an indicator in a sensitivity, not as an exclusion.

## CPS state sampling noise

The model's state changes are weighted sums over trace units, so this needs no new scenario run.

- **Variance:** a delete-a-group jackknife, with 20 PH_SEQ groups and a fixed seed. It gives the sampling error conditional on the fitted parameters, not calibration re-fit noise; say so.
- **Attenuation:** noise in the regressor biases the S2 slope toward zero, which favors the low end of the range. **A split-half IV estimate governs the verdict**: the model change computed on one random half of households, instrumented by the other half. Also report OLS and a reliability-corrected slope.
- **Weights:** inverse jackknife variance; report the unweighted estimate as a sensitivity.
- **S1:** a national sum, so its noise is small. Widen the R interval by its jackknife interval.
