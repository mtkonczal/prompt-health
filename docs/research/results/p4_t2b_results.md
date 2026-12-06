# Phase 4 T2b results: old (flat, this tree) vs new (size_mean, size_bins)

Run 2026-11-29 on p4-employer, Session 14 config, base file v4, one R process at a time, thread-pinned. Expectations were committed first (626c1ca, `p4_t2b_expectations.md`). Nothing refit (D28). Default stays `flat`; flat reproduces the committed Session 14 numbers (R0 1.0347; 60437 insured +3.41M, employer -3.50M; S.3385 insured +4.04M, employer -2.10M; glitch cost $10.31B).
Scripts: `analysis/p4_t2b_anchors.R`, `analysis/p4_offer_drop_decomp.R <mode>`, `analysis/t3_family_glitch.R`, `analysis/t2_cost_match.R base` (HISIM_OFFERS=1, HISIM_ESI_CONTRIB_MODE=<mode>). Run times in each file's timestamp.

## Anchors (millions of people; change vs current law)
| | flat | size_mean | size_bins |
|---|---|---|---|
| R0 | 1.0347 | 1.0348 | 1.0506 |
| 60437 insured | +3.41 | +3.47 | +3.66 |
| 60437 employer | -3.50 | -3.47 | -3.79 |
| 60437 marketplace | +6.60 | +6.73 | +7.23 |
| 60437 Medicaid | +0.50 | +0.41 | +0.35 |
| 60437 offers lost | 2.701 | 2.786 | 3.237 |
| 60437 premiums | -4.87% | -5.01% | -5.46% |
| S.3385 insured | +4.04 | +4.11 | +4.38 |
| S.3385 employer | -2.10 | -2.05 | -2.07 |

Firewall counts: share of single offer holders with an affordable offer 95.5% / 95.6% / 93.6%; PTC-base-eligible singles with an offer 2.6% / 2.6% / 4.3%; family affordable 78.2% / 77.9% / 80.2%; family PTC-base-eligible with an offer 8.7% / 9.2% / 10.5%.

## 60437 entrants and cost (model_path, base year)
| | flat | size_mean | size_bins |
|---|---|---|---|
| entrants (M) | 6.61 | 6.74 | 7.24 |
| entrants above 400% FPL, projected band (M) | 2.12 | 2.23 | 2.60 |
| entrants below 400% (M) | 4.49 | 4.51 | 4.64 |
| new-enrollee cost ($B) | 43.3 | 43.8 | 46.3 |
| total change ($B/yr) | 49.8 | 50.2 | 52.3 |
| cost above / below 400% FPL ($B) | 12.7 / 37.1 | 13.3 / 36.9 | 15.2 / 37.2 |
| avg new credit ($) | 6,549 | 6,494 | 6,400 |

## 58313 family glitch (mode 1, with permanent offer response; CBO in brackets)
| | flat | size_mean | size_bins |
|---|---|---|---|
| nongroup (M) [+0.9] | +1.12 | +1.13 | +0.72 |
| uninsured (M) [-0.4] | -0.84 | -0.86 | -0.75 |
| employer (M) [-0.6] | -0.77 | -0.66 | -0.21 |
| Medicaid (M) [+0.1] | +0.48 | +0.39 | +0.23 |
| PTC outlay change ($B/yr) [about 4-4.6] | 10.31 | 9.80 | 9.93 |

## Against the pre-registered expectations
Matched: R0 within 0.03 (size_mean +0.0001, size_bins +0.016); S.3385 and 60437 insured UP; marketplace UP (+0.13M size_mean, +0.63M size_bins); cost UP (+0.9% size_mean, +5.2% size_bins, expected +3 to +12); employer change within 0.3M of -3.5M; no change in flat (identity gates IDENTICAL).
Did NOT match (the expectation file lists the first two as surprises):
- Offers lost went UP in size_mean (2.70 to 2.79M), expected DOWN 5 to 20%. UP again in size_bins (3.24M).
- Entrants above 400% FPL went UP (2.12 to 2.23 to 2.60M), expected DOWN. Mix moves toward the CBO 3.4 / 3.5 split only in the sense that the above-400 count rises; below-400 is nearly flat (4.49, 4.51, 4.64M), so the above-400 share rises (32%, 33%, 36%).
- 58313 cost went DOWN (10.31 to 9.80 to 9.93), expected UP to 11-15; size_bins nongroup fell to +0.72M and employer to -0.21M, expected UP. size_bins is closer to CBO on nongroup and uninsured is not.
- size_bins differs from flat by more than size_mean does (expected the reverse for dispersion beyond the means).
- Medicaid DOWN in both (+0.50 to +0.41 to +0.35), expected about unchanged.
Not diagnosed here; the mechanism is not yet separated into the utility channel and the firewall channel (a one-channel-at-a-time run would do that).
