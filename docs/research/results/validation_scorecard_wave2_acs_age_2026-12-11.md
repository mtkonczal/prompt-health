# Validation scorecard, wave 2: D34 ACS age test on v0.2 (results)

December 11, 2026. Preregistered in `0b769d0`, with Addendum 1 (v0.2 model analogs) in `04b6144` before any ACS run. Scripts committed before running: `fe258d1`, with the guard constants in `a3d0502`. Outputs: `results/validation_v2/d34_v02/acs/` (`8f38779`). The locked v0.2 config is unchanged, and no parameter, margin or status of record changed.

## Result

v0.2 gets the same verdicts as v0.1.10: A1 passes and A2 is inconclusive. Among under-65 direct purchasers at or above 400% of poverty in 2023-24, ACS puts 35.3% at ages 50-64. v0.2's enhanced-credit individual stock is 36.2%, so the difference is +0.9 points [-1.3, +3.0], a pass. Of the 2019-2023 ACS increase, 41.3% was at 50-64, against 57.8% of v0.2's enhanced-minus-current-law net change. The difference is +16.5 points [+3.0, +30.0]. That is inconclusive under the ±10 margin, and the ACS standard error rules out a pass for any model value. **v0.2 is older than v0.1.10 on both endpoints. I had registered that it would be younger, so both point expectations missed.**

| Endpoint | Margin | v0.1.10 (registered) | v0.2 | Expected for v0.2 |
|---|---|---|---|---|
| A1: share aged 50-64, 400%+, ACS 2023+2024 (0.353, SE 0.002) | ±5 pp | 0.352 (JK SE 0.010); -0.1 [-1.7, +1.6]; **pass** | 0.362 (JK SE 0.013); +0.9 [-1.3, +3.0]; **pass** | 0.31 to 0.35, below 0.352: **miss** (above the range and older than v0.1.10) |
| A2: 50-64 share of 2019-2023 increase, 400%+ (0.413, SE 0.079) | ±10 pp | 0.487 (JK SE 0.013); +7.5 [-5.7, +20.6]; **inconclusive** | 0.578 (JK SE 0.022); +16.5 [+3.0, +30.0]; **inconclusive** | Inconclusive, 0.40 to 0.55: **miss** on the value; verdict as expected |

Intervals are 90%, model minus ACS, in points, combining ACS replicate and model jackknife SEs. The ACS-only intervals give the same verdicts: A1 [+0.5, +1.2], A2 [+3.5, +29.5]. The A2 precondition holds: the increase is 0.36M [0.24M, 0.48M]. Vintage note, as registered: 2026 prices bias the A1 model value older, so the A1 pass is robust. A2 is inconclusive, so the A2 direction does not apply.

**Estimand differences.** v0.2 holds employer offers fixed, while v0.1.10 let them respond. The base file is v6 areas, not v4, and v0.2 uses rating-area benchmarks and the D82a parameters. Both models assign family members the HIU head's annual tax-unit FPL. Universe: modeled people only. **Not blinded:** the ACS values, the v0.1.10 results, wave 1 and the base-composition diagnostic were all seen before registration.

## Sensitivities (no verdict)

| Variant | ACS | v0.1.10 model; difference [90%] | v0.2 model; difference [90%] |
|---|---:|---|---|
| A1 at 350% / 450% | 0.345 / 0.361 | 0.349 / 0.368; +0.4 [-1.0, +1.8] / +0.8 [-0.8, +2.4] | 0.350 / 0.374; +0.5 [-1.7, +2.7] / +1.4 [-0.8, +3.6] |
| A1 2023 only / 2024 only | 0.361 / 0.346 | -0.8 [-2.5, +0.8] / +0.6 [-1.1, +2.3] | +0.1 [-2.1, +2.3] / +1.6 [-0.6, +3.7] |
| A1 bound universe (any direct purchase) | 0.347 | +0.5 [-1.2, +2.1] | +1.4 [-0.7, +3.6] |
| A1 band shares 0-18 / 19-34 / 35-49 | 0.193 / 0.221 / 0.233 | 0.265 / 0.175 / 0.208; +7.2 [+5.8, +8.6] / -4.7 [-6.2, -3.2] / -2.4 [-3.7, -1.2] | 0.219 / 0.181 / 0.238; +2.6 [+1.0, +4.3] / -4.0 [-5.3, -2.7] / +0.5 [-0.8, +1.8] |
| A2 at 350% / 450% | 0.339 / 0.508 | 0.467 / 0.505; +12.8 [+2.1, +23.5] / -0.3 [-20.8, +20.2] | 0.521 / 0.604; +18.2 [+7.2, +29.2] / +9.6 [-11.0, +30.3] |
| A2 2019 to 2024 | 0.252 | +23.5 [+18.2, +28.8] | +32.5 [+26.5, +38.6] |
| A2 bound universe | 0.262 | +22.5 [+17.1, +27.9] | +31.5 [+25.4, +37.7] |
| A2 band shares 0-18 / 19-34 / 35-49 | 0.103 / 0.151 / 0.333 | 0.173 / 0.136 / 0.204; +6.9 / -1.4 / -12.9 [-23.4, -2.5] | 0.134 / 0.102 / 0.186; +3.1 / -4.8 / -14.8 [-25.4, -4.1] |
| A2 age-standardized, 5-year cells | 0.895 (SE 0.28) | -40.8 [-86.5, +5.0] | -31.8 [-77.6, +14.1] |
| A2 age-standardized, four bands | 0.934 (SE 0.31) | -44.7 [-96.2, +6.8] | -35.7 [-87.3, +15.9] |

Marketplace only, at 400%: A1 0.389 (v0.1.10 0.386), A2 0.515 (v0.1.10 0.488).

## Expectations scored

| Registered expectation | Result | Scored |
|---|---|---|
| A1 pass, analog 0.31 to 0.35, below v0.1.10 | 0.362, pass | **Miss** |
| A2 inconclusive, analog 0.40 to 0.55 | 0.578, inconclusive | **Miss** |
| A1 children share above ACS by more than 3 pp | +2.6 pp | **Miss** (narrowly) |
| A1 19-34 below ACS, gap no larger than v0.1.10's -4.6 (-4.7 unrounded) | -4.0 | Hit |
| Cutoff sensitivities: A1 inside ±5 pp at both; A2 point within ±0.15 at both | A1 +0.5, +1.4; A2 +18.2, +9.6 | **Miss** (A2 at 350%) |
| A2 age-standardized: model minus ACS below -0.25 | -31.8 | Hit |

Two of six hit. Both verdicts came out as predicted, but the registered scoring rule does not score verdicts separately.

## Why v0.2 is older

A1 is a weighted average of the current-law stock's 50-64 share and the net change's 50-64 share, with the net change's weight equal to its share of the enhanced stock. Model-side values at 400%:

| | Current-law stock share 50-64 | Net change share of enhanced stock | Net change share 50-64 | A1 |
|---|---:|---:|---:|---:|
| v0.1.10 | 0.277 (of 4.68M) | 0.357 (2.61M of 7.29M) | 0.487 | 0.352 |
| v0.2 | 0.314 (of 5.48M) | 0.180 (1.20M of 6.68M) | 0.578 | 0.362 |

Writing A1 = s_b + w(s_n - s_b) and splitting the +0.9-point change at midpoints, which does not depend on order:
- the older current-law stock adds +2.7 points;
- the smaller net change (weight 0.357 to 0.180) subtracts 4.2 points;
- the older net change adds +2.4 points.

The registered mechanism, a smaller response pulling A1 toward the current-law share, did operate and was the largest term. The expectation missed because it assumed the current-law stock and the response mix would look like v0.1.10's, and neither did. The current-law stock is older, and children make up less of the enhanced stock (21.9% against 26.5%) and of the net change (13.4% against 17.3%). The net change is more concentrated at 50-64. Off-exchange coverage falls under enhanced credits at every age, as in v0.1.10 (net -0.41M at 400%).

**Independent review (Opus, adversarial, not refuted).** The reviewer tried to show that the v0.2 values are a port artifact and found none. They recomputed every 400%+ value from the person table outside R and checked four things:
- member age, FPL and weight assignment, and the alternative typing, against the v0.1.10 tag;
- the arm orientation;
- the universe;
- whether one subgroup drives the result. The net change is older among singles (61% aged 50-64) and among family members (57%) alike.

**Candidate causes (unverified; not tested here).**
- **Offers held fixed.** v0.1.10's offer response moved workers' families, with children, into individual coverage, which would explain the younger v0.1.10 net change.
- **Rating-area benchmarks.** They set the age gradient of the credit above 400%.
- **The v6 base file.** Its current-law 400%+ stock is larger (5.48M against 4.68M) and older.
- **The D82a parameters.**

The cheapest discriminating check is a v0.1.10 run with offers fixed. If its A2 moves toward 0.58, the offer convention explains most of the gap. That run would be exploratory and is outside this wave's stop rule.

## What it means

- **Hypothesis 1 ("too old").** Unchanged. The 400%+ stock's 50-64 share matches ACS within a point. The entrant age mix is still unresolved: v0.2's point estimate is further above the raw ACS share than v0.1.10's, but the interval still crosses the margin. Against the age-standardized ACS share, the closer analog per the addendum, both models' point estimates are younger than observed, but both intervals include zero.
- **Band composition improves.** v0.2's 400%+ stock is closer to ACS in every band than v0.1.10's. The child excess falls from +7.2 to +2.6 points and 35-49 moves from -2.4 to +0.5. The 19-34 shortfall (-4.0, from -4.7) remains, consistent with the income-concept explanation (adult children carry parental `POVPIP` in ACS).
- No parameter, default, lock or status of record changes. Phase 3 still awaits the owner's ruling, and this result does not bear on it.

## Implementation

- **Port check.** In `v0110` mode, fed the committed v0.1.10 model files, the ported ACS script reproduced all six v0.1.10 output files byte for byte: endpoints, sensitivity, cells, decomposition, missing `POVPIP` and guard report. The manifest differs only in run fields. The cache was rebuilt from the raw zips under the SHA-256 guards, with weighted totals of 328.2M, 334.9M and 340.1M. The v0.2 run reused that cache.
- **Model side.** `acs_model_side_v02.R` copies the v0.1.10 tabulation and jackknife blocks verbatim (diff against the templates: no changes). Only the table build from the wave 1 person file is new. The script found 37,408 households, no missing FPL and no one aged 65 or older. An independent recompute outside R matched A1 and A2 to about 1e-14.
- **Plumbing fixes: none.** No input column was recoded. One run of each script.
