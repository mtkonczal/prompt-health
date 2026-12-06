# Phase 4, task 1: who loses employer offers, and who are the above-400% FPL entrants? (report)

ANALYSIS ONLY. No model code, default or switch changed. Branch `p4-diag`. Script:
`choice_model/analysis/p4_offer_drop_decomp.R` (Session 14 config through `cm_params_from_config`, no environment variables).
Expectations were committed first (`p4_offer_diag_expectations.md`, commit a99f9bd); this report scores them.
Setting: base year 2026, current law versus the enhanced credits, permanent offer response (kappa 2.45e-4), the model's
solved premium path (benchmark factor 0.9513), two WTP passes. Run: setup 2.3 min, whole script 4.1 min, max RSS 3.14 GB,
one R process, log `p4.log` in the session scratch; the script was run twice (the second run added section (d) and printed
identical tables for (a)-(c)). One cosmetic edit after the second run (a progress-line unit fix, no table affected) was not rerun.
Tables: `choice_model/output/p4_offer_drop_*_2026-11-28.csv`, unit data `p4_offer_drop_units_2026-11-28.rds`.

**Reproduction checks (t7a): pass.** Offers lost 2.701M workers (t7a 2.70M). New marketplace persons 6.61M, above 400% projected
FPL 2.12M (t7a 2.11M), via offer loss 1.11M, marketplace 14.6M to 21.2M. Mean drop probability 2.50% of 107.8M offer holders
(the model's offer concept: holds or is eligible for an employer plan, workers 19-64 in modeled units).

Definitions. Losers: holders weighted by person weight x cell drop probability. Entrants: as t7a/t2 (unit-level net increase in
marketplace persons; offer-loss channel = enhanced state mixed over offer states minus offer-kept state; origin pro rata over
coverage types whose person count falls). "Above 400%" entrants use projected FPL (the income used for credits), as in t7a;
bands for the loser tables use annual FPL (annual MAGI, `pe_aca_magi_fpl_pct`), with the projected-FPL version beside it in the CSV.

## (a) The 2.70M offer-losers

| Dimension | holders (M) | lost (M) | drop rate | share of holders | share of losers |
|---|---|---|---|---|---|
| FPL <138 | 6.58 | 0.273 | 4.15% | 6.1% | 10.1% |
| 138-200 | 7.62 | 0.261 | 3.42% | 7.1% | 9.7% |
| 200-250 | 6.46 | 0.193 | 2.98% | 6.0% | 7.1% |
| 250-400 | 24.11 | 0.660 | 2.74% | 22.4% | 24.4% |
| 400-600 | 23.51 | 0.553 | 2.35% | 21.8% | 20.5% |
| 600+ | 39.55 | 0.761 | 1.92% | 36.7% | 28.2% |
| Firm size under 100 | 26.09 | 1.427 | 5.47% | 24.2% | **52.8%** |
| 100-999 | 21.22 | 0.316 | 1.49% | 19.7% | 11.7% |
| 1000+ | 55.72 | 0.753 | 1.35% | 51.7% | 27.9% |
| Size unknown | 4.79 | 0.205 | 4.28% | 4.4% | 7.6% |
| Age 19-34 | 33.56 | 0.883 | 2.63% | 31.1% | 32.7% |
| 35-49 | 40.85 | 0.918 | 2.25% | 37.9% | 34.0% |
| 50-64 | 33.42 | 0.900 | 2.69% | 31.0% | 33.3% |
| Single | 40.28 | 1.060 | 2.63% | 37.4% | 39.2% |
| Family | 67.54 | 1.641 | 2.43% | 62.6% | 60.8% |
| Wage under $30k | 15.85 | 0.738 | 4.66% | 14.7% | 27.3% |
| $30-70k | 40.03 | 1.070 | 2.67% | 37.1% | 39.6% |
| $70k+ | 51.95 | 0.892 | 1.72% | 48.2% | 33.0% |

Below 400% annual FPL: 1.39M losers (51.3%). **At 400% and above: 1.31M (48.7%)**, and 600%+ alone supplies 0.76M.
Within firm size under 100 the drop rate is flat across income (5.2-5.5%; 6.8% below 138%), while within 1000+ firms it runs
2.5% at <138% down to 0.9% at 600%+ (`losers_band_x_size`). Family and single losers have the same income gradient
(`losers_band_x_tier`). The cell inputs by annual band (`losers_cell_wtp`): base offer rate P0 0.52 (<138) rising to 0.86 (600+);
average cell WTP change dWbar -$374 per worker per year (<138) growing in size to -$523 (600+); P1 0.50 to 0.85.

## (b) The 2.12M above-400% (projected FPL) entrants, by source

| | entrants (M) | dropped offer | uninsured | outside marketplace | held ESI (offer kept) | Medicaid | share of entrants |
|---|---|---|---|---|---|---|---|
| All above 400% | 2.116 | 0.483 | 0.987 | 0.544 | 0.101 | 0.001 | 100% |
| Projected 400-600 | 1.391 | 0.297 | 0.706 | 0.348 | 0.040 | 0.000 | 65.8% |
| 600+ | 0.725 | 0.187 | 0.281 | 0.196 | 0.061 | 0.000 | 34.2% |
| Holder's firm under 100 | 0.298 | 0.274 | 0.003 | 0 | 0.021 | 0 | 14.1% |
| 100-999 | 0.075 | 0.048 | 0.004 | 0 | 0.023 | 0 | 3.5% |
| 1000+ | 0.198 | 0.132 | 0.010 | 0 | 0.056 | 0 | 9.4% |
| No offer in the unit | 1.513 | 0 | 0.969 | 0.544 | 0 | 0 | 71.5% |
| Age (head) 19-34 / 35-49 / 50-64 | 0.266 / 0.371 / 1.479 | | | | | | 12.6 / 17.5 / 69.9% |
| Single / family | 0.677 / 1.440 | 0.150 / 0.334 | 0.382 / 0.605 | 0.122 / 0.423 | 0.023 / 0.078 | | 32.0 / 68.0% |

(The source columns sum to the entrant total; `src_resid` is zero to rounding.)
Annual band by projected band (`entrants_proj_by_annual`): projected 400-600: 1.167M annual 400-600 and 0.224M annual 600+; projected 600+: 0.725M
annual 600+ and none below. **No projected-400%+ entrant has annual FPL below 400%**; 2.64M entrants have annual FPL at 400%+ against 2.12M on projected FPL.

For reference, all 6.61M entrants: dropped offer 1.11M, uninsured 4.22M, outside 0.58M, held ESI 0.68M, Medicaid 0.02M.

## (c) Workers above 400% FPL with offers: firewall and contributions

Projected FPL 400%+, enhanced schedule:

| | holders (M) | affordable offer | barred with offer kept | credit if offer dropped | mean credit if dropped (positive only) | required contribution (mean) | worker ESI contribution | required / ESI median (p10) | drop rate |
|---|---|---|---|---|---|---|---|---|---|
| Families | 44.7 | 99.95% | 100% | 65.4% | $10,241 | $20,935 | $6,902 | 2.34 (1.35) | 2.11% |
| Singles | 17.6 | 100% | 100% | 46.9% | $3,971 | $10,535 | $1,530 | 5.53 (3.83) | 1.95% |
| For comparison, projected <400%: families | 22.9 | 46.1% | 80.6% | 81.0% | $14,793 | $3,692 | $6,758 | 0.47 | 3.05% |
| singles | 22.7 | 92.0% | 95.4% | 77.8% | $6,415 | $1,970 | $1,530 | 1.10 | 3.16% |

No above-400% holder is a credit reporter. By band (`firewall_above400_by_band`): 400-600% 85.0% would get a positive credit if the
offer were dropped (mean $9,382), 600%+ 45.5% ($8,282). The drop rate with a positive credit if dropped versus without:
2.38% vs 2.08% (400-600%) and 2.09% vs 1.76% (600%+). Above-400% losers split 0.840M with a credit if dropped and 0.448M without.
By age (`firewall_above400_age`): 50-64: 17.2M holders with a credit if dropped (0.427M lost) vs 5.0M without (0.111M).

**(d) The held-ESI entrants above 400% (0.101M).** Offer-kept state, above-400% units: persons leaving ESI 0.054M (singles) and 0.102M
(families) under the enhanced schedule with the solved premium path; under the CURRENT-LAW schedule with the same solved premium
factors, exactly the same: 0.0545M and 0.1018M (`heldESI_premium_path`). The enhanced credits do not move any ESI holder above
400% who keeps the offer; the lower nongroup premium path alone does (unsubsidized marketplace entry; the marketplace gain from
this channel is 0.145M of the 1.63M offer-kept entry above 400%, the rest being uninsured and outside people with credits).

## Expectations versus results

| Item (expectation) | Result | Verdict |
|---|---|---|
| Total losers 2.70M | 2.701M | match [repeat] |
| Drop rate falls with income | 4.15% to 1.92%; above 400% 2.0-2.1% vs 3.05-3.16% below (33-36% lower; predicted 25-40%) | match |
| **Losers below 400% FPL 65-75%; above 25-35%** | **51.3% / 48.7%** | **surprise** (holders are 58.5% above 400%, a far richer holder base than I had implicitly assumed; the drop-rate gradient trims the above-400% share only from 58.5% of holders to 48.7% of losers) |
| Under-100 firms 40-50% of losers at 30-35% of holders | 52.8% at 24.2% | direction right, stronger |
| 1000+ firms 25-30% of losers at 40% of holders | 27.9% at 51.7% | losers match, holder share higher |
| Age of losers within 3 points of holders | 50-64 +2.3, 35-49 -3.9, 19-34 +1.6 | mostly; one band 0.9 point outside |
| Families 55-65% of losers | 60.8% (62.6% of holders) | match |
| Wage under $30k 28-35%; $70k+ 20-28% | 27.3%; 33.0% | slightly under; over |
| Dropped-offer entrants above 400% about 0.49M (23%) | 0.483M (22.8%) | match [repeat] |
| Uninsured plus outside origin about 1.54M | 0.987 + 0.544 = 1.53M | match [repeat] |
| **Held-ESI entrants below 0.05M (3%)** | **0.101M (4.8%)** | **surprise**, explained exactly by the premium path (section (d)) |
| Families 60-70% of above-400% entrants | 68.0% | match |
| 50-64 about 52-69% | 69.9% | match (top of range) |
| No-offer units about 70% of entrants | 71.5% | match |
| Offer-loss entrants concentrated in small firms | 0.274M of 0.483M (57%) in firms under 100 | match |
| **Annual band 250-400% holds 5-10% of "above 400% projected" entrants** | **0%** (all in 400-600 or 600+); instead 0.52M with annual 400%+ have projected FPL below 400% | **surprise (reversed)** |
| 98-100% of above-400% holders barred | 100% (100%, 99.95% affordable) | match |
| Required/ESI ratio singles at least 3.5, median 6-8 | p10 3.83, median 5.53 | at least 3.5 holds; median a bit lower |
| Required/ESI ratio families median 1.5-3 | 2.34 | match |
| **35-45% of above-400% holders have a credit if the offer is dropped** | **60% weighted (families 65.4%, singles 46.9%; 400-600% band 85%)** | **surprise** |
| Mean credit if dropped $4-7k | families $10.2k, singles $4.0k (about $8.9k weighted) | families above range |
| Drop rate with credit sharply above drop rate without (own dW drives drops) | 2.38% vs 2.08%, 2.09% vs 1.76%: only 14-19% higher | **surprise**: weak link (cell construction) |
| Above-400% losers about 0.5M | 1.31M (annual) or 1.29M (projected) | **surprise** (the 0.48M is the entrants, not the losers) |

## Surprises, each with what it means

1. **Nearly half of offer-losers are above 400% FPL (1.31M), and only 0.48M of them enter the marketplace.** The rest either
   have no credit if they drop (0.45M of 1.29M above-400% losers) or end up uninsured or outside. The model drops offers by
   firm-type cell, not by the worker's own credit incentive: the drop rate of above-400% workers with no credit to gain is within
   0.3 points of those with a credit (1.76-2.08% against 2.09-2.38%). Above-400% workers with no credit lose offers
   that no subsidy rationalizes. This is a structural feature of `eo_drop_probs()` (cell mean dW, wage-percentile weights), not a
   calibration accident.
2. **The income gradient is a P0 effect, not a WTP effect.** The cell WTP loss |dWbar| rises with income ($374 to $523 per year);
   the drop rate still falls because d is about (1 - P0) x kappa x |dWbar| and P0 climbs from 0.52 to 0.86. Check: 0.48 x 2.45e-4 x 374 = 4.4% (actual 4.15%), 0.136 x 2.45e-4 x 523 = 1.7% (1.92%). So who loses offers is mostly decided by
   how rare offers already are in the cell (small firms, low wages) and not by how much the credit helps.
3. **Firm size is the dominant dimension.** Firms under 100 hold 24% of offers and lose 53%; the within-small-firm drop rate is
   about 5.3% at every income level. Entrants from dropped offers above 400% are 57% from firms under 100.
4. **Above-400% entrants come mainly from people with no employer offer.** 71.5% of the 2.12M are in units without any offer;
   uninsured 0.99M plus outside 0.54M is 72% of the total; employer offer loss is 23%; held ESI 5%. The employer channel is not
   what makes the above-400% count; the uninsured/outside pool with a positive credit is (consistent with t7a: 44% of that pool has a
   positive enhanced credit; benchmark-minus-8.5%-of-income is large for older and high-premium households: 70% of the entrants
   are 50-64).
5. **Projected-income device reaches in the other direction than I expected.** No entrant with projected FPL 400%+ has annual FPL
   below 400%; the projected-income override pulls 0.52M entrants with annual 400%+ below the line, not the other way.
6. **The firewall is not leaking.** Every above-400% holder is barred with the offer kept; the 0.10M held-ESI entrants are the
   premium-path effect (section (d)). The credit-if-dropped share is larger than I expected because the enhanced schedule
   caps the required contribution at 8.5% of income, so families with a large benchmark (about $10k mean credit) clear it far
   above 400% FPL.

## What this implies for Phase 4 (diagnosis only, no change made)

- **Direction of the miss: the model is SHORT above 400% FPL and its credits per head are too high.** The model has 2.12M entrants
  above 400% against CBO's 3.5M (1.4 + 1.0 + 0.7 + 0.4), and an average credit 2.1x CBO's (t7a). The above-400% uninsured and
  outside pool that can enter is limited (t7a: about 2.6M with a positive enhanced credit), and the model already draws 1.53M of it.
  So the missing 1.4M entrants must mostly come from people who are on employer coverage now. This diagnosis says the model's
  employer channel is the weak link in exactly that place: 1.29M above-400% workers lose offers (projected FPL basis), but only
  0.48M enter the marketplace, because drops are assigned by firm-type cell and are not targeted at the workers who gain a credit
  (0.45M of those losers have no credit to gain, and drop at nearly the same rate as those who do). Reducing above-400% drops, as
  a first reading might suggest, would make the shortfall worse; targeting them at credit-gaining workers would raise
  entry. (The 0.48M that do enter are the credit-eligible ones.)
- **The high credit per head is likely a composition effect of who enters:** 70% of the above-400% entrants are aged 50-64 and 68%
  are in families, the households with the largest benchmark premiums, so the benchmark-minus-8.5%-of-income gap is large (mean credit
  if dropped about $10.2k for families, $4.0k for singles). Adding entrants from the employer channel who are younger or single would
  also lower the average credit per head. Not tested here.
- Candidate model changes this diagnosis supports testing (each needs its own pre-registered design): (i) individual-level
  or income-weighted offer-drop probabilities (the cell mean dilutes a worker's own gain); (ii) a drop probability that depends on the
  worker's own credit gain, so credit-gaining above-400% workers drop more and credit-less ones stop dropping (0.45M workers, about 17%
  of all losers); (iii) firm size as an explicit driver, since it explains most of the variation.
- Not diagnosed here: CBO's own offer-drop distribution by income (not published in what I read); the share of the 1.31M above-400%
  losers who would plausibly move to the marketplace; the above-400% uninsured/outside base counts.

## Limitations

Origin of entrants is a probabilistic pro rata allocation over types whose person count falls, not individual tracking; a unit's
firm size is that of the first offer holder, age is the head's age; family holders are weighted by the holder's own person weight; the
holder concept (offer or eligible) gives 107.8M holders, more than ESI enrollees; credit-if-dropped uses the all-offers-dropped state for
families (f00); the solved premium path (factor 0.9513) is applied in every state; the model's worker contribution is flat ($1,530 single,
$7,260 family), so the firewall result is a property of that simplification (t7a note 3).
