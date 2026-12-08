# CBO 61734 path test: results

December 8, 2026. PROMPT v0.1.10 (`d72`), default projection, no knobs or refit. Pre-registered at `d6f365f` and `91e4f20` (`docs/research/decisions/vintage61734_decisions.md`, `docs/research/preregistrations/vintage61734_expectations.md`; cleared by adversarial review). Script: `choice_model/analysis/vintage61734_path_score.R`. Outputs: `results/vintage61734/` (`verdict.csv`, `path_by_year.csv`, logs).

**Bottom line.** Three of four items pass; cost level fails high. Over 2028-35, `d72` gets insured +3.75M against CBO's +3.66M (pass) and the benchmark premium effect -7.3% against -8.2% (pass). Its gross credit change of $496B is 1.36-1.37 times the $363-365B inferred from CBO's deficit (fail). Credit growth of 7.1% a year passes inside the band (3.9% to 7.3%), but most of the margin over CBO's 5.4-5.8% comes from the February 2026 baseline's marketplace recovery. Net of that channel, growth is 5.4%, right at CBO's deficit growth. The level fail was predicted; the insured and benchmark passes were not (both are registered surprises).

## Scored items

| Item | CBO | `d72` | Band | Verdict | Predicted |
|---|---:|---:|---|---|---|
| 1. Insured, 2028-35 average | 3.66M | 3.75M | 3.30-4.03M | **Pass** | borderline, expected 3.35M (3.10-3.60): **surprise, higher** |
| 2. Benchmark, 2027-35 average | -8.18% (derived) | -7.32% | -9.68% to -6.68% | **Pass** | fail, expected -6.2% (-5.3 to -7.2): **surprise, deeper** |
| 3. Gross credit change 2028-35 | $362.9-364.7B (inferred) | $495.8B | ±10% of both | **Fail, high** (1.37 / 1.36) | fail high, expected 1.22 (1.08-1.38): hit, upper end |
| 4. Gross growth 2028-35 | 5.41-5.78% | 7.09% | 3.91-7.28% | **Pass** (narrowly) | pass, expected 6.0% (5.0-7.0): slightly above range |

Reported, not scored: growth net of the base-level channel 5.36% (expected 4.6%, 3.6 to 5.6); insured 2026-35 average 3.69M against CBO's 3.48M (expected 3.33M); employer 2028-35 average -3.31M (expected -3.4 to -3.6M, slightly smaller); baseline R 1.035 to 1.117 (expected "1.01 rising to 1.03-1.06": the registration used the wrong 2026 value, which is 1.035 at `d72`, and the rise is larger).

## Path by year

| Year | Gross change ($B) | CBO deficit ($B) | CBO outlays ($B) | Insured | CBO insured | Employer | Marketplace | Medicaid | Benchmark | Base R | Base marketplace (M, under 65) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2026 | 48.6 | 23.4 | 24.6 | +3.39 | 2.0 | -3.50 | +6.66 | +0.48 | -5.1% | 1.035 | 15.16 |
| 2027 | 46.6 | 31.9 | 26.3 | +3.49 | 3.5 | -2.95 | +6.14 | +0.37 | -7.7% | 1.101 | 11.42 |
| 2028 | 48.0 | 30.4 | 24.1 | +3.51 | 3.7 | -2.87 | +6.04 | +0.36 | -8.3% | 1.117 | 10.81 |
| 2029 | 51.2 | 31.2 | 26.6 | +3.59 | 3.6 | -2.99 | +6.22 | +0.38 | -8.1% | 1.106 | 11.18 |
| 2030 | 54.9 | 32.8 | 28.3 | +3.64 | 3.6 | -3.11 | +6.44 | +0.40 | -7.6% | 1.090 | 11.60 |
| 2031 | 59.7 | 35.1 | 29.9 | +3.70 | 3.5 | -3.29 | +6.72 | +0.43 | -7.0% | 1.074 | 12.45 |
| 2032 | 63.8 | 38.8 | 32.0 | +3.80 | 3.6 | -3.41 | +6.93 | +0.44 | -6.9% | 1.070 | 12.71 |
| 2033 | 67.7 | 40.3 | 33.5 | +3.87 | 3.7 | -3.52 | +7.09 | +0.45 | -7.0% | 1.069 | 12.81 |
| 2034 | 73.0 | 42.0 | 34.7 | +3.93 | 3.8 | -3.57 | +7.23 | +0.46 | -6.6% | 1.062 | 12.94 |
| 2035 | 77.5 | 43.9 | 35.7 | +3.99 | 3.8 | -3.68 | +7.38 | +0.48 | -6.7% | 1.062 | 13.08 |

**Correction to the registration's mechanism text.** It quoted CBO's 62539 marketplace levels (16.6M in 2026, 12.2M in 2028, 14.5M in 2035). The model aligns *changes* from its own 2026 level, so its base runs 15.16M, 10.81M and 13.08M (by `run_projection.R`'s `level_MKT` count). The proportional changes are close (-29% to 2028 against -26%; +2.8% a year over 2028-35 against +2.4%). The verdicts do not depend on this.

## Reading

1. **The cost level is high, and higher on the path than in 2026.** Statically, `d72`'s 2026 gross ($48.6B) was already about 1.23 times the CBO comparator in `PROJECT_STATE`'s table (about $39.4B). On the path the ratio reaches 1.36. Two sources were named in advance: actual 2026 premiums above CBO's 2025-vintage premiums, since the credit scales with the benchmark; and the P.L. 119-21 eligibility gap (the model gives enhanced credits to lawfully present immigrants whom 61734's baseline makes ineligible from 2027). A third shows up here: the insured gain rises from +3.4M to +4.0M along the path, pulling more enrollees into the credit, while CBO's stays at 3.5-3.8M. None of the three is sized separately.
2. **Coverage tracks CBO's path closely, then drifts up.** From 2028 through 2031 the model is within 0.2M of CBO each year. It then climbs to +3.99M against +3.8M by 2035. The rise moves with the base marketplace's recovery and with CBO's rising baseline uninsured (28.6M to 35.4M under 65 in 62539), which gives the credit more people to reach. This is not decomposed. Because `beta` is fit to +3.40M at these inputs, the pass tests drift, not out-of-sample price response (as registered).
3. **The benchmark effect reaches CBO's range on the path, not statically.** -5.1% in 2026 (the standing D72 miss) becomes -7.6% to -8.3% in 2027-30, when the aligned base marketplace is smallest and the baseline pool sickest (R up to 1.117). It then eases to -6.6% to -6.9% as the base recovers. The 2027-35 average passes on the strength of the early years. This was not predicted, and it means the D72 benchmark miss is partly a feature of the 2026 base year rather than of the premium model.
4. **Growth matches CBO once the base-level channel is removed.** Gross growth is 7.1% a year; divided by base marketplace^0.6, it is 5.4%, against CBO's 5.4% (deficit) to 5.8% (outlays). The pass on item 4 is therefore mostly the February 2026 baseline's marketplace recovery, as the registration warned. Whether 61734's own baseline has that recovery is unknown (not on file).

## Scorecard so far (finish line item 1)

| CBO estimate | Inputs | Fitted | Coverage | Premium | Cost level | Cost growth |
|---|---|---|---|---|---|---|
| 60437 static (June 2024) | CBO's 2024 schedule and premium level | insured, employer (refit) | composition **miss** (400%+ share 35% vs 51%) | not scored | near, by offsetting gaps | n/a |
| 60437 path 2026-34 | same, plus CBO's index and marketplace path | as above, 2026 only | insured +3.3M, employer -3.1M (reported) | not scored | **indeterminate, low** (0.87-0.90) | **pass** (5.7% vs 4.8-5.1%) |
| 61734 path 2026-35 | 2026 (`d72` as is) | insured, employer (60437, 2026) | **pass** (3.75M vs 3.66M) | **pass** (-7.3% vs -8.2%) | **fail, high** (1.36) | **pass** (7.1%; 5.4% net of base level) |
| 58313 family glitch fix | 2026 (`d72`), glitch base recalibrated | nothing for this rule | nongroup, employer, uninsured **pass** (0.75, 0.67, 1.24 of CBO; uninsured share of the gain too high); Medicaid **fail** (2.2x) | not scored | credit per enrollee 2.0x (reported; premium vintage maybe 1.25-1.3x of it) | n/a |
| 61377 expansion repeal (Switch A) | 2026 (`d72`) | nothing | uninsured share of losers **fail** (0.63 vs 0.38-0.56) | not scored | not scored | n/a |
| 61837 sec. 71119 work requirements (Switch B) | 2026 (`d72`) | nothing | **pass** (0.88 vs at least 0.80) | not scored | not scored | n/a |
| 61734 + S.3385 net federal cost (item 3) | 2026 (`d72`), CBO 62539 prices | as 61734; S.3385 employer (static) | S.3385 2028 insured **pass** (4.06 vs 4.0); marketplace **fail, low** (5.50 vs 6.2) | S.3385 2028 **pass** (-8.9% vs -9.0%) | 61734 net FY2028-35 **fail, high** (1.37); S.3385 net **indeterminate** | n/a |

Item 3 row: `docs/research/results/cbo_comparison_results.md`. 58313 and 61377 rows: `docs/research/results/scorecard_58313_61377_results.md` (re-run of tests first done at `s14`; the glitch response shrank 34-49% from `s14` to `d72`, a registered miss).

The two cost levels bracket CBO from opposite sides for a reason the inputs explain: at CBO's lower 2024 premiums and without the 2024 marketplace level, PROMPT is 10-13% low; at actual 2026 premiums and without P.L. 119-21's eligibility limits, it is 36% high. Growth is right in both.

## Not established

Net federal cost (no tax ledger); the 2026-27 ramp; the size of each level source; whether 61734's baseline marketplace recovers as 62539's does. The P.L. 119-21 eligibility gap is a model limitation to fix before the grid reports dollars against post-2025 CBO estimates.

## Addendum (December 8, 2026): sec. 71301 arm (reported, not scored)

Registered at `cdb1731` (`docs/research/preregistrations/vintage61734_addendum_2026-12-08_71301.md`). Same run with `ptc_bar_71301_from = 2027`: 3.62M people barred from the credit (3.56M under 65), imputed by OHSS cell shares. Outputs: `results/vintage61734/v61734_d72_b71301/`. The scored verdicts above are unchanged.

| 2028-35 | Scored run | With the bar | Expected with the bar |
|---|---:|---:|---:|
| Gross credit change ($B) | 495.8 | 495.2 | 480 (465-492): **miss, smaller effect** |
| Ratio to CBO (inferred) | 1.36-1.37 | 1.36 | 1.32 (1.28-1.35) |
| Insured, average (M) | 3.75 | 3.69 | 3.68 (3.60-3.74): hit |
| Benchmark, 2027-35 average | -7.32% | -7.20% | within 0.3 points: hit |
| Growth | 7.09% | 7.13% | within 0.3 points: hit |

**Reading.** The bar works where it can: the insured gain falls about 0.07M a year, uninsured rise about 0.03-0.04M, and outside-marketplace nongroup falls by about the same. It does not change the credit cost, because the marketplace is aligned to CBO's level each year. The alignment constant rises about $40 (2026 income units) to replace the barred enrollees with eligible ones, so the base marketplace stays at CBO's count, and baseline credit outlays even rise slightly ($0.3-0.5B a year) because the replacements carry more credit. CBO's 62539 marketplace path already reflects sec. 71301, so with alignment on, the eligibility gap changes who is enrolled, not how many or how much credit they get. **The eligibility gap is not a source of the 36% level gap.** The registered expectation (a 1-4% drop) missed because it ignored the alignment's replacement. That leaves 2026 premiums and the rising insured gain as the named sources. The switch still matters for anything not aligned to a post-2025 CBO baseline (static scoring at 2027 law, or unaligned runs).

## Addendum (December 8, 2026): premium-level arms (reported, not scored)

Registered at `1a15598` (`docs/research/preregistrations/vintage61734_addendum_2026-12-08_premium.md`). Same run with `prem_scale` 0.95 and 0.89 (`spend_scale = s / 1.1253`). Outputs: `results/vintage61734/v61734_d72_s095/`, `.../v61734_d72_s089/`. The scored verdicts above are unchanged.

| 2028-35 | s = 1 (scored) | s = 0.95 | Expected | s = 0.89 | Expected |
|---|---:|---:|---|---:|---|
| Gross credit change ($B) | 495.8 | 454.2 | | 408.8 | |
| Ratio to CBO inferred gross | 1.36 | 1.25 | 1.26 (1.20-1.31): hit | 1.12-1.13 | 1.13 (1.05-1.20): hit |
| Insured, average (M) | 3.75 | 3.77 | 3.7-3.8: hit | 3.80 | 3.7-3.8: hit, at the edge |
| Employer, average (M) | -3.31 | -3.03 | -3.1 (-3.4 to -2.8): hit | -2.73 | -2.9 (-3.2 to -2.6): hit |
| Benchmark, 2027-35 average | -7.32% | -7.55% | within 0.5 points: hit | -7.84% | within 0.5 points: **narrow miss (0.52)** |
| Growth | 7.09% | 6.95% | within 0.4 points: hit | 6.78% | within 0.4 points: hit |

**Reading.** The premium channel works as the static slope said: each 1% off the 2026 benchmark takes about 1.6% off the gross change, and coverage barely moves. How much of the 1.36 it explains depends on 61734's premium level, which CBO did not publish. CBO's own revision from January 2025 to February 2026 (62380, Figures 10 and 11) puts credit per enrollee in an approximate 61734 baseline 3.5% *above* February 2026's, pointing to a matched scale of about 1.0 to 1.03. At that scale, **premiums explain none of the gap**. Even at the June 2024 equivalence (0.89), which over-corrects for 61734, PROMPT stays 12-13% above CBO's inferred gross, just outside ±10%. Both the matched-scale proxy and the gross inference are approximate (composition, BHP and risk adjustment sit inside CBO's totals; gross is inferred from the deficit).

So for 61734, with eligibility (sec. 71301 arm) and premiums (these arms) both ruled out as main sources, the 1.36 most likely comes from what the static 60437 test found: credit per entrant (too few 400%+ entrants, each with about 1.6 times CBO's credit), plus an insured gain that rises to +4.0M while CBO's stays at 3.5-3.8M. The model's 2026 current-law credit total ($102B) is close to CBO's February 2026 figure ($105B), so the gap is in the *change* from extension, not the baseline level. That is the D34 composition limitation showing up in dollars.
