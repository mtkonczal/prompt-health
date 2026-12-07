# D34 ACS age-by-income test: are PROMPT's high-income enrollees too old?

December 7, 2026. Protocol: `docs/research/decisions/aca_acs_age_test_decisions.md` (`d159e59`; implementation addendum and model jackknife `f6eb14c`) and `docs/research/preregistrations/aca_acs_age_test_expectations.md`. Scripts committed before running: `choice_model/analysis/acs_model_jk.R` (md5 `8d3ce8b0`) and `choice_model/analysis/acs_age_test.R` (`f6eb14c`; run version md5 `cdcc6bc9` after a names-only fix, see below). Outputs: `results/aca_ptc_reconciliation/acs_test/`. Reviewed by Reviewer2 (`d34_working_notes/reviewer2_ruling_7.md` spec, `_8.md` code, `_9.md` interpretation). Conductor and Reviewer2 agree on everything below except where noted.

## Result

The ACS test passes on the stock and is inconclusive on entrants. Among direct purchasers under 65 at or above 400% of poverty in 2023-24, 35.3% were aged 50-64 (SE 0.2 points), against 35.2% in PROMPT's enhanced-credit stock: a difference of -0.1 points (90% interval -1.7 to +1.6, including model jackknife noise; margin ±5), a pass. That pass covers the 50-64 share only. The model's stock has too many children (26.5% vs 19.3%) and too few adults aged 19-49. Of the 2019-to-2023 increase, 41% was aged 50-64, against 49% in the model (difference +7.5 points; 90% interval -5.7 to +20.6; margin ±10). That is inconclusive, because the increase was small (360,000, SE 70,000). The sensitivities split, mainly over population growth. In the primary window, 59% of the increase was population growth, all of it under age 50, which the model's fixed-population change leaves out. Holding the 2019 population fixed, the rise in take-up was concentrated at ages 55-64. The test does not show that PROMPT's high-income entrants are too old, and it does not rule it out.

| Endpoint | Model | ACS | Model minus ACS, 90% interval | Verdict | Pre-registered expectation |
|---|---:|---:|---|---|---|
| A1: share aged 50-64, direct purchase only, 400%+, ACS 2023+2024 | 0.352 (JK SE 0.010) | 0.353 (SE 0.002) | -0.001 [-0.017, +0.016]; ACS-only [-0.004, +0.002] | **Pass** (±5 points) | Pass or model slightly younger: **hit** |
| A2: 50-64 share of the 2019-to-2023 increase, 400%+ | 0.487 (JK SE 0.013) | 0.413 (SE 0.079) | +0.075 [-0.057, +0.206]; ACS-only [-0.055, +0.204] | **Inconclusive** (±10 points) | Pass: **not confirmed** (not a miss) |

The A2 precondition held: the increase was 0.36M [0.24M, 0.48M], positive at 90%. The A2 SE is large because the increase is small relative to the stock (0.36M on 7.49M). Vintage note, as registered: the model's 2026 prices bias A1 older, so the A1 pass is robust.

## Sensitivities (no verdict)

| Variant | ACS | Model | Model minus ACS [90%] |
|---|---:|---:|---|
| A1 2023 only / 2024 only | 0.361 / 0.346 | 0.352 | -0.008 / +0.006 |
| A1 at 350% / 450% | 0.345 / 0.361 | 0.349 / 0.368 | +0.004 / +0.008 |
| A1 bound universe (any direct purchase) | 0.347 | 0.352 | +0.005 |
| A1 band shares 0-18 / 19-34 / 35-49 | 0.193 / 0.221 / 0.233 | 0.265 / 0.175 / 0.208 | +0.072 [0.058, 0.086] / -0.046 [-0.062, -0.031] / -0.024 [-0.037, -0.011] |
| A2 at 350% / 450% | 0.339 / 0.508 | 0.467 / 0.505 | +0.128 [0.021, 0.235] / -0.003 [-0.208, 0.202] |
| A2 2019 to 2024 | 0.252 | 0.487 | +0.235 [0.182, 0.288] |
| A2 bound universe | 0.262 | 0.487 | +0.225 [0.171, 0.279] |
| A2 age-standardized to 2019 population (5-year cells) | 0.895 (SE 0.28) | 0.487 | -0.407 [-0.865, +0.050] |

**Why the A2 variants split.** The raw ACS increase is mostly population change (`acs_a2_decomp.csv`, 2019 to 2023 at 400%+): 213k of the 360k is population growth, all of it under age 50. The 50-64 population at or above 400% fell by 0.16M. Holding the 2019 population fixed, the rise in take-up (147k, SE 64k) is at ages 50-64 (163k), and 155k of that is at 55-64. Rate effects at younger ages are about zero. The model's net change holds population fixed, so the addendum named the age-standardized share the closer analog.

The two readings have known biases in opposite directions. The raw variants are biased young by population growth. The age-standardized share is biased old by 2023 prices and by 2020-2023 early retirements (both registered), and its delta-method interval is too narrow because its denominator has a CV of about 35% [Reviewer2]. The 2019-to-2024 variant is the most contaminated: the 2023-to-2024 step added 0.59M, only about 0.09M of it at 50-64, while total ACS weights rose 5.2M in one year [Reviewer2]. The 450% cutoff does not fit the "model older" pattern.

**Miss.** The protocol said population aging would raise the observed 50-64 share. Over 2019-2023 at 400%+ it lowered it.

**Not interpreted.** The ACS 50-64 share fell from 0.361 in 2023 to 0.346 in 2024 (about 3.7 SE).

**Missing income.** `POVPIP` is blank for 0.66M, 0.70M and 0.80M under-65 direct purchasers (2019, 2023, 2024), about two-thirds of them aged 19-34 (college dorms, unrelated children). Counting all 2023-24 missing cases at 400%+ moves the A1 difference to +0.028, upper bound +0.045, still inside the margin [Reviewer2].

**Implementation note.** The first registered run crashed before printing any value. `indep_se()` returned unnamed SE vectors (`rowSums` drops names). The fix wraps them in `setNames()` and changes no arithmetic (Reviewer2 ruling 9). The run is reproducible from the cached cell aggregates. All guards passed: zip SHA-256 values, HINS and AGEP coding, unique person keys, weighted totals of 328.2M, 334.9M and 340.1M, and replicate totals.

## Band composition (registered descriptive)

A1 passes on the 50-64 share only. Within the 400%+ stock, the model has 7 points too many children and 5 and 2 points too few adults aged 19-34 and 35-49. Every interval excludes zero by a wide margin. Two leading explanations, untested:

- **Income concept.** Non-dependent adult children living with their parents carry their parents' `POVPIP` in ACS but their own lower MAGI in the model, so ACS puts more 19-34-year-olds at 400%+.
- **Family composition.** The model covers children through their parents' choice. Its current-law 400%+ base is 34% children [Reviewer2]. That points to hypothesis 3 (family benchmark and unit construction), not to age.

Cheapest checks: in ACS 2023-24, the share of 19-34 direct purchasers at 400%+ who are adult children of the householder (`RELSHIPP`); in the model, the share of 400%+ credit dollars in units with children.

## Unregistered, post hoc, no verdict: size of the change

This comparison was chosen after seeing the results and carries no verdict. It changes no hypothesis status. Holding the 2019 population fixed, ACS direct purchase at or above 400% rose by about 0.15M from 2019 to 2023 (rate 6.81% to 6.94%). PROMPT's enhanced-minus-current-law net change at or above 400% (on- plus off-exchange) is +2.61M, on a current-law base of about 4.68M.

The two are not like-for-like:

- 2019 to 2023 is not a policy contrast. The pandemic, the labor market and employer coverage all moved.
- 2023 prices bias the ACS change down, possibly by a lot.
- ACS direct purchase includes non-ACA and off-exchange plans: 7.85M at 400%+ in 2023, against 1.56M on-exchange 400%+ selections in PY2025.
- `POVPIP` is family income over the poverty thresholds; the model uses tax-unit MAGI over the HHS guidelines.
- ACS measures coverage at the interview date.

The ACS gap implies a model response about 7 to 18 times the observed one. The registered expiration contrast (E1) put the model's 400%+ response at 1.4 to 2.5 times the observed. Until the two are reconciled, Reviewer2 reads the ACS gap as pointing more to measurement than to the model. The Conductor agrees that it cannot carry a verdict, and notes that its direction matches the held-out PY2024 stock test, where the model's 400%+ share was 18.9% against 7.3% observed.

**Addendum, 2026-12-07.** The registered follow-up (`aca_acs_size_test_results.md`) found the 2022 gap at 6.8x but labeled the direct-purchase-only instrument measurement-limited (it captured 0.43 of CMS growth), so this observation no longer counts as support for hypothesis 2.

**Pre-registerable follow-up.** ACS 2019 to 2022 (2022 not yet read): the age-standardized change in the under-65 individual-coverage rate at 400%+ against the model's change in the same rate, with an E1-style ratio band and the vintage bias registered as pushing the ACS change down. The protocol must disclose that 2019 and 2023 were seen. The clean held-out version is ACS 2025 to 2026, expected around September 2027. Pre-ARPA CMS open-enrollment counts, bounded with the unknown-income column, are a weaker cross-check.

## What it means

- **Hypothesis 1 ("too old").** The stock's 50-64 share matches ACS closely, so the age mix of the 400%+ stock does not explain the high credit per entrant. The age mix of entrants is unresolved. Holding population fixed, observed take-up gains were concentrated at 55-64, in the direction the model predicts, so the test gives no support for "too old". Per the registered interpretation rules, benchmark level, family pricing and the income concept remain untested, and a pass does not validate the credit.
- **Hypothesis 3.** The model's 400%+ stock is too young at the bottom (children) and short of adults aged 19-49. This is new descriptive evidence on family composition or the income concept.
- **Hypothesis 2 (high-income entry).** Status unchanged: still leading. The size-of-change observation is unregistered, consistent in direction with the stock test, and not evidence on its own.
- No parameter, default or fixture changes. D34 stays open.

## Not established

The age of high-income entrants (A2 inconclusive); whether the band-composition gap comes from the income concept or from family structure; whether the size of the change survives a registered test; and the credit per entrant below 400% (the reconciliation's credit term, $3.31B).
