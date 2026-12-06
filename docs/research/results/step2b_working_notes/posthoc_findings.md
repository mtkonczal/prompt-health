# Step 2b post-hoc reads (POST HOC, DESCRIPTIVE; not pre-registered)

Script: choice_model/analysis/step2b_posthoc_reads.R (322 s, exit 0). Outputs: results/step2b_oep_trim_decomp_2026-12/step2b_posthoc_*.csv

## Checks (step2b_posthoc_checks.csv): all pass
- Shifters, A3/A4/D3/D4: value-identical to the saved extracts (sorted; identical(names) + identical(as.list)). The first run's FALSE was the data.table attribute issue.
- A3/A4 re-solve: scorecard max |diff| 0 (12 cols); dW max |diff| 1.3e-11 (A3), 9.4e-12 (A4).
- Final-pass WTP factors: A3 B=G=0.966754, S=0.953648; A4 B=G=0.970171, S=0.955381.

## Read 1: price attribution (step2b_posthoc_price_slopes.csv, _by_cell.csv)
Per MKT cell: change in the MKT shifter vs change in the current-law net premium of MKT choosers (per MKT member, base-state P-weighted; families use mB/mS/mG only). Means and slopes are weighted by the post-trim target.

| pair | unit | cells | mean dDelta | mean dNetPrem | slope | R2 |
|---|---|---:|---:|---:|---:|---:|
| A3->A4 | single | 13 | +$226 | +$109 | 4.54 | 0.50 |
| A3->A4 | family | 12 | +$962 | +$177 | 0.86 | 0.29 |
| A3->A4 | pooled | 25 | +$646 | +$148 | 1.44 | 0.24 |
| D3->D4 | single | 15 | +$487 | +$286 | 0.47 | 0.20 |
| D3->D4 | family | 15 | +$1,431 | +$269 | 1.75 | 0.21 |
| D3->D4 | pooled | 30 | +$1,023 | +$276 | 0.81 | 0.05 |

Reading: the current-law net premium of MKT choosers does rise in their cells, by +$148 per member pooled for A3->A4 and +$276 for D3->D4. But the shifter rises about 4x as much. Under a dollar-for-dollar price offset (slope 1, zero intercept), the price channel would account for roughly 23% (A3->A4) to 27% (D3->D4) of the mean shifter rise. The cross-cell fit is weak (R2 0.05-0.50) and the intercepts are large. So most of the shifter rise is not a cell-level price offset. It is consistent with composition: the trim moves low-income, high-take-up enrollees out of the cells.

## Read 2: holder channel, A3 vs A4 (step2b_posthoc_holder_channel_by_band.csv, _shiftshare.csv)
dW per holder (exact, wtp_w-weighted) split by a trapezoid expansion of each logsum into marketplace and other alternatives, in the with-offer and no-offer states. Residual = exact minus the expansion.

| band | mean dW A3 | mean dW A4 | P(MKT\|no offer) base A3->A4 | P(MKT\|no offer) ePTC A3->A4 | own dPTC (no offer) A3, A4 |
|---|---:|---:|---|---|---|
| all | -420 | -630 | 0.119 -> 0.135 | 0.245 -> 0.284 | $1,783, $1,800 |
| <138 | -114 | -126 | 0.222 -> 0.210 | 0.244 -> 0.237 | $149, $159 |
| 138-250 | -314 | -332 | 0.295 -> 0.286 | 0.448 -> 0.450 | $1,301, $1,331 |
| 250-400 | -223 | -337 | 0.130 -> 0.158 | 0.248 -> 0.300 | $2,174, $2,198 |
| >400 | -518 | -800 | 0.080 -> 0.099 | 0.210 -> 0.253 | $1,818, $1,832 |

Shift-share of the change in dW, A3 -> A4 (all holders, -$209):
- Via P(MKT | no offer): -$119 (57%)
- Via the marketplace net-price change: -$6 (3%)
- Other alternatives and the with-offer state: +$3 (-1%)
- Residual: -$86 (41%)

In the 250-400 band, the P(MKT) channel is 134% of the -$114 change, and the residual is -41%. Above 400% FPL, the P(MKT) channel is 48% of -$282 and the residual is 53%.

Reading: the holder's own credit gain barely changes between A3 and A4 (+$18 on $1,783). The larger offer-value loss comes from a higher probability of choosing the marketplace without the offer, in the 250%+ bands. That is the shifter rise from Read 1 showing up in holders' choice probabilities. Below 250% FPL, the small dW changes come from the net-price term, and P(MKT) slightly falls.

## Caveat: residual is large
The expansion residual is +$144 of -$420 in A3 and +$57 of -$630 in A4. Its change, -$86, is 41% of the dW change. Above 400% FPL, the residual is +$180 (A3) vs +$31 (A4).

Two likely sources, not yet separated:
1. Alternatives available in only one schedule. Under off_dominance, a family's OFF plans are blocked once ptc > 0, so above-400% units that gain a credit under ePTC lose OFF. Those terms go to the residual by construction.
2. Trapezoid error for large utility changes (credits of about $1.8k).

Separating them needs one more cheap R pass (no solve): report the residual split for rows with any availability change vs rows without. Not run.

# Follow-up: step2b_posthoc_avail.R (POST HOC; 235 s, exit 0, no solve)
Checks: shifters value-identical in A3/A4/D3/D4. Recovered B=G factor A3 0.966753790917, A4 0.970171342260. dW max |diff| 1.3e-11 and 1.1e-11.

## (0) Units
Family utility is V_HIU - C_HIU (08:212) + N_MKT x delta (09:129), so delta is per member. Read 1 was already per member on both sides. Families on both bases (step2b_posthoc_price_units_slopes.csv):

| pair | basis | mean d_shifter | mean d_prem | offset share | slope | R2 |
|---|---|---:|---:|---:|---:|---:|
| A3->A4 | per member | $778 | $98 | 13% | 0.12 | 0.00 |
| A3->A4 | per HIU | $1,637 | $292 | 18% | 2.35 | 0.29 |
| D3->D4 | per member | $1,368 | $246 | 18% | 1.81 | 0.20 |
| D3->D4 | per HIU | $2,950 | $548 | 19% | 2.94 | 0.49 |

Verdict: the basis does not matter. On either basis the current-law price rise offsets only 13-19% of the family shifter rise.

## (1) Holder residual, within arm, base vs ePTC (step2b_posthoc_avail_holder_resid.csv)
Residual contribution per holder (wtp_w-weighted, $):

| arm | total | holders w/ avail change (25M) | of which OFF blocked under ePTC (21M) | holders w/o change (77M) |
|---|---:|---:|---:|---:|
| A3 | +144 | +141 | +161 | +3 |
| A4 | +57 | +55 | +79 | +2 |

Above 400% FPL, holders with an availability change (16.4M) have mean dW of -$1,800 (A3) and -$2,868 (A4); their residual contribution falls from +$180 to +$31.

Verdict: essentially all of the residual is the existing ePTC OFF block (OFF lost once ptc > 0). With the higher MKT shifter in A4, the blocked units lean further to MKT, so the residual shrinks and more of dW goes through the MKT term. Availability does not differ between arms for holders.

## (2) Enrollee availability, A3->A4 (identical for D3->D4: base availability does not depend on the cell definition)
Share of observed MKT choosers (14.6M) whose current-law availability set changes: 3.8%. OFF newly available: 2.2%, all with the current-law credit going from >0 to 0. All units: 0.3%.

Across cells, the shifter excess (d_delta - d_net_prem) is weighted-correlated with the observed-MKT OFF-new share:
- A3->A4: r = 0.34, R2 0.11. Slope $4.7k per unit share; at the mean share of 0.020 that is about $96 of a $499 mean excess (~19%).
- D3->D4: r = 0.40, R2 0.16. Slope $8.3k; about $179 of $747 (~24%).

Verdict: the hypothesis is rejected as the main driver. OFF re-entry is real and lines up with the excess across cells, but it accounts for roughly 20-25% of the excess. Net premium accounts for 13-19% of the shifter rise. About 60% remains unexplained by either price or availability. Because D3/D4 hold cell membership fixed and the shifters still rise more, this remainder is not cell reassignment. Candidate, not tested: the required shift is nonlinear when large credit losses fall on a minority of high-P enrollees within a cell, so the cell-mean price change understates the needed shifter.
