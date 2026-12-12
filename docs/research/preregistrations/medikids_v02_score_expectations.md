# MediKids score, v0.2: expectations (D28)

Registered December 12, 2026, before any v0.2 MediKids run. Companion: `medikids_v02_score_decisions.md`. Ranges are the drafter's judgment.

## Already seen (not blind)

v0.1.10, 2026 static, offers off (`p5_medikids_stage1_results.md`, `p5_medikids_stage2_results.md`):
- K18: 35.46M newly eligible modeled children, 98% above 200% FPL, about 68% above 400%; only 7.3% uninsured at base. Uninsured newly eligible children −2.47M (headline), −1.67M to −2.50M across arms. Medicaid-only take-up 62.2% (headline) against 5.2% under `neutral`. Federal cost $108.5B (headline) to $9.2B (`neutral`): not identified within an order of magnitude.
- K18 crowd-out: 0.8 to 0.9 by arithmetic in every arm with material take-up.
- Ages 19–25 (H): uninsured −3.18M, Medicaid +12.39M, parent's plan −4.05M, take-up 72.4%, CO_priv 0.68 (0.53 to 0.55 under the bracket).

## Mechanism

1. **Crowd-out is set by who is newly eligible.** Nearly all newly eligible children already have private coverage. By conservation, CO_priv = 1 − (−ΔUN)/ΔMCD. With 2.6M uninsured among 35M, any take-up above about 15% gives crowd-out above 50%. The 25% to 55% band comes from expansions to low-income children with high uninsured rates; it does not transfer to a universal program.
2. **Take-up is set by the Medicaid taste of newly eligible children,** which is not identified: their income-age cells hold mostly adults and reporters (v0.1.10 finding). Regularized shifters (v0.2) pull high-income cells toward the pooled mean, which should lower `base_cell` take-up from v0.1.10's 62%.
3. **Offers on.** When children leave family ESI, family coverage is worth less to workers; some firms in the synthetic-firm matrix drop offers. Parents then lose ESI too, raising parent uninsurance and Marketplace entry. This is new in v0.2.
4. **β.** Lower β (A) weakens the pull of a free public plan relative to a priced private one for families with net premiums, so A's take-up and crowd-out are slightly lower. The effect is small because Medicaid's price is zero and most families' ESI contribution changes only by the family-to-EE+1 step.
5. **Ages 19–25.** Route S moves adult children off a parent's plan; the parent-plan exit dominates crowd-out at these ages.

## Expected results (L; A within 10% of L unless stated)

| Item | K18 | K25 (ages 19–25 part) | Envelope | Expected grade |
|---|---|---|---|---|
| Uninsured, newly eligible | −1.8M to −2.6M | −2.0M to −3.5M | none | reported |
| Medicaid-only take-up, `base_cell` | 30% to 60% | 35% to 70% | 90.2% / 48.5% (calibrated rates, not for newly eligible) | reported |
| CO_priv, all newly eligible | 0.80 to 0.92 | 0.55 to 0.75 | 25% to 55% (UNVERIFIED) | expected miss by arithmetic; **PENDING OWNER RULING** (fail or not applicable) |
| CO_priv, 200–300% FPL (graded only if sources filed first) | 0.55 to 0.80 | n/a | 25% to 55% | likely miss high |
| Parents' ESI change | −0.3M to −1.5M | | stable under EE+1 swap | pass |
| Federal cost, `base_cell` | $50B to $110B a year | $40B to $110B | none | reported |
| Federal cost, `neutral` | $5B to $20B | $25B to $45B | none | reported |

The cost bracket stays wider than any other number in this debate. The record should lead with coverage, which is stable across the bracket, as the v0.1.10 results did.

**Why the crowd-out miss is not a model failure.** The graded statistic is a ratio whose value is fixed mostly by the base composition of the eligible group, not by behavior. A miss is expected and explained in advance; the 200–300% FPL statistic is the behavioral test. It should also run high: even at 200–300% FPL most children in the CPS base have ESI, unlike the low-income children of the CHIP-era expansions, so a miss there is about base composition first and Medicaid taste second.

## What would surprise us

- CO_priv below 0.70 for all newly eligible children: take-up would be under 10%, or the uninsured would enroll at far higher rates than the insured.
- Coverage results moving by more than 0.5M across the taste bracket: v0.1.10 found coverage stable.
- Offer drops of more than 1.5M parents: the synthetic-firm offer slopes are larger for family coverage than the employer literature allows.
- Any D87 gate leak in mBk variants (would show as eligible children moving to uninsured in gated families).
