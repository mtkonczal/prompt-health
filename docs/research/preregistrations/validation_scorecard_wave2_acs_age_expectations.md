# Validation scorecard, wave 2: D34 ACS age test on v0.2 (expectations)

Registered December 11, 2026, before any v0.2 value for this test is computed. Seen beforehand, as listed in the decisions file: the v0.1.10 results and all ACS values, and in full the wave 1 results memo, the base-composition diagnostic and the D82a Tier 1 results. The values used below are wave 1's P2 (22.1% aged 55-64) and E1 (v0.2's 400%+ response 41.3% against v0.1.10's 62%), the base-composition finding that v0.2's Marketplace stock is too young against OEP (18-25 about +4 pp, 35-54 about -5 to -6 pp, 55-64 close), and the Tebaldi age gap (+1.74 pp).

## Mechanisms

- **The stock is the current-law base plus the net response.** A1's 50-64 share is a weighted average of two parts. In v0.1.10 at 400%+, the current-law stock was 0.277 aged 50-64 (of 4.68M) and the net change was 0.487 (of 2.61M), giving 0.352. The current-law part comes mostly from the CPS base and calibration. The response part comes from the credit schedule and the demand parameters.
- **Above 400%, the credit rises with age.** The enhanced credit equals the age-rated benchmark minus 8.5% of income, so at a given income it is positive and large mainly for older people. This concentrates the net change at 50-64 in both models, whatever the demand parameters. v0.2 takes its benchmark from rating-area premiums rather than v0.1.10's imputed benchmark, which changes the level of the credit but not its 3:1 age rating. v0.2's Tebaldi gate makes younger people more responsive per dollar (26-37 minus 56-64 = +1.7 pp), which pulls the A2 share down somewhat against the purely mechanical credit gradient.
- **v0.2's 400%+ response is smaller.** In wave 1, E1 was 41% against 62%. A smaller net change gives less weight to the older response part, pulling A1 toward the current-law stock's share. E1 is Marketplace only at projected FPL above 400%, not individual coverage at annual FPL, so it carries over only qualitatively. Scaling v0.1.10's net change by 41.3/62 gives an A1 of about 0.32 to 0.33, close to the pass boundary (about 0.32 at v0.1.10's JK SE). Holding offers fixed removes v0.1.10's offer-driven entry. Its age mix at 400%+ was not tabulated. If it was mostly workers and their children, as offer drops suggest, removing it raises the A2 share and lowers the child share. This is a weak prior.
- **Base composition.** The v6 stock's 55-64 share is close to OEP and to v0.1.10's (P2 22.1% against 22.0%). It is young at 18-25. Neither diagnostic is at 400%+ annual FPL, so this is weak guidance for the 400%+ cell.
- **A2 cannot pass.** The ACS SE of the A2 share is 0.079, and the ACS side is unchanged. The combined 90% half-width is therefore at least 1.645 × 0.079 = 0.13, which exceeds the ±0.10 margin. A fail needs the difference to exceed the margin plus the half-width, at least about 0.23. So A2 is inconclusive unless the v0.2 share lies above about 0.64 or below about 0.18 (further out if v0.2's JK SE is larger).

## Expectations

| Endpoint | v0.1.10 registered result | v0.2 expectation | Mechanism |
|---|---|---|---|
| A1, 50-64 share, 400%+ (ACS 0.353, ±5 pp) | 0.352, pass | v0.2 analog between 0.31 and 0.35, below v0.1.10's 0.352; **pass** if at or above about 0.32, **inconclusive (model younger)** below that | Smaller 400%+ response gives less weight to older entrants; base 55-64 share unchanged |
| A2, 50-64 share of the increase (ACS 0.413, ±10 pp) | 0.487, inconclusive | **Inconclusive**, v0.2 analog between 0.40 and 0.55, direction against v0.1.10 not predicted | Credit gradient by age concentrates entry at 50-64; Tebaldi's younger responsiveness pulls the share down, fixed offers may push it up; the ACS SE rules out a pass |
| A1 children share, 400%+ (ACS 0.193, descriptive) | 0.265 | Above ACS by more than 3 pp | Family construction (children covered through the parents' choice), shared by both models |
| A1 19-34 share (ACS 0.221, descriptive) | 0.175 | Below ACS, gap no larger than v0.1.10's -4.6 pp | v6 stock is younger at 18-25 overall; income concept (adult children carry parents' `POVPIP` in ACS) still pulls it below |
| Sensitivities at 350% and 450% | Differences A1 +0.004 / +0.008; A2 +0.128 / -0.003 | A1 difference inside ±5 pp at both cutoffs; A2 point difference within ±0.15 at both | Cutoff shifts move model and ACS together |
| A2 age-standardized (ACS 0.895, no verdict) | Model 0.41 below | Model minus ACS below -0.25 | Holding 2019 population fixed, observed take-up gains are at 55-64; neither model concentrates entry that sharply |

**Overall.** Mostly the same verdicts as v0.1.10: A2 inconclusive, A1 pass or, near the boundary, inconclusive with the model younger. v0.2's A1 is younger than v0.1.10's. Confidence is moderate on A1 and high on the A2 verdict, which is close to fixed by the ACS SE.

**Scoring.** An expectation hits when its value lies in the stated range and every stated direction holds. The verdict follows from the value, so it is not scored separately.

**Interpretation rules, unchanged from v0.1.10.** An A1 pass does not validate the credit per entrant. The vintage biases weaken an A1 fail high and an A2 pass or fail low. An A2 fail high would support "too old", an A2 fail low would mean age does not explain the credit gap, and an A2 inconclusive leaves the "too old" question open. No outcome changes a parameter, default or lock. Misses are reported as misses.
