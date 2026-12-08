# CBO comparison (finish line item 3): results

December 8, 2026. PROMPT v0.1.10 (`d72`). Registered at `b2fb3f3` (`docs/research/decisions/cbo_comparison_decisions.md`, `docs/research/preregistrations/cbo_comparison_expectations.md`; revised before the run after adversarial review). Run: `run_projection.R aligned 2026:2035 baseline,perm_offers,s3385_offers v_item3 --preset=d72 --ledger`. Scoring: `choice_model/analysis/cbo_comparison_score.R`. Tables: `results/cbo_comparison/` (`items.csv`, `path.csv`). Nothing refit.

**Bottom line.** The model's net federal cost of the permanent extension is 1.37 times CBO's over FY2028-35 ($405B against $294B), the same factor as the gross-credit gap in the 61734 path test. The offsets are not the source: the model's net/gross ratio (0.83) is close to the one implied by CBO's deficit and inferred gross (0.81). For the temporary extension through 2028, insured and the benchmark premium pass, marketplace misses narrowly low, and net cost is indeterminate. Every registered expectation held.

## Scored items

| Item | CBO | `d72` | Band | Verdict | Expected |
|---|---:|---:|---|---|---|
| 1. 61734 net, FY2028-35 | $294.5B | $404.6B (1.37) | $265.0-323.9B | **Fail, high** | $390-420B, fail high: **held** |
| 2. S.3385 insured, 2028 | +4.0M | +4.06M | 3.60-4.40 | **Pass** | 3.9-4.1, pass: **held** |
| 3. S.3385 marketplace, 2028 | +6.2M | +5.50M | 5.58-6.82 | **Fail, low** (by 0.08M) | 5.5-5.7, a coin flip: **held** |
| 4. S.3385 benchmark, 2028 | -9.0% | -8.9% | -10.5% to -7.5% | **Pass** | -8.5% to -9.3%, pass: **held** |
| 5. S.3385 net, CY2027-28 | A $66.13B; B $60.54B | $75.7B (1.14 A; 1.25 B) | pass if within ±15% of both | **Indeterminate** (inside A's band, outside B's) | $74-80B, fail or indeterminate: **held** |

Reported, not scored:
- 61734 net FY2026-35: $474.7B against $349.8B (1.36). The model has no 2026 ramp, so FY2026 runs high by construction.
- S.3385 net FY2026-35 (model 2026-28 at full effect): $113.7B against $82.9B (1.37).
- S.3385 2028 composition: Medicaid +0.27M (CBO +0.4M), outside-marketplace nongroup -0.06M (CBO -0.5M), employer -1.65M (CBO -2.1M, fitted statically; expected about -1.8M on the path, came in smaller).
- Net/gross: permanent CY2028-35 0.83 (CBO deficit over inferred gross 0.81, assumed); temporary CY2027-28 0.89.

## Reading

1. **The cost gap is a credit-level gap.** Net and gross are both about 1.37 times CBO's, because the offsets are proportionally the same size. That rules out the Medicaid and exclusion lines as the source and points back to the named level sources (D34's 400%+ credits, insured rising to +4.0M, 2026 premiums).
2. **The temporary arm's gap is smaller in dollars on comparator A, but A's window flatters it.** Against B, which removes the 2026 spillover, the ratio is 1.25, closer to item 1's 1.37 than the window difference alone suggests. The temporary arm has fewer offer drops (employer -1.65M against -2.87M), so less credit flows to former ESI holders, many of them above 400% FPL, where the model's credit per entrant runs about 1.6 times CBO's.
3. **Coverage composition in 2028.** The model gets the insured total and the premium effect but puts too few people in the marketplace (5.50M against 6.2M). The other components are all smaller than CBO's: employer loses less (-1.65M against -2.1M), and outside-marketplace nongroup barely moves (-0.06M against -0.5M). Fewer people moving from employer coverage and from off-marketplace plans means fewer marketplace entrants for the same insured gain. The outside-nongroup miss is the standing static miss (-0.25M against -0.5M), made larger on the aligned path.

## Scorecard row

| CBO estimate | Inputs | Fitted | Coverage | Premium | Cost level | Cost growth |
|---|---|---|---|---|---|---|
| 61734 + S.3385, net federal cost | 2026 (`d72`), CBO 62539 prices in the ledger | insured, employer (60437); S.3385 employer (static) | S.3385 2028 insured **pass** (4.06 vs 4.0); marketplace **fail, low** (5.50 vs 6.2) | S.3385 2028 **pass** (-8.9% vs -9.0%) | 61734 net **fail, high** (1.37); S.3385 net **indeterminate** (1.14 / 1.25) | n/a |

## Not established

The size of each credit-level source; the OASDI part of the exclusion line against CBO's off-budget line (not split on the path); the 2026-27 ramp and post-2028 persistence (no transition layer in the default).
