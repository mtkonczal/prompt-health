# P.L. 119-21 reversal score: expectations (D28)

Registered December 12, 2026, before any reversal run. Companion: `pl119_reversal_score_decisions.md`. Ranges are the drafter's judgment from the evidence named.

## Already seen (not blind)

- v0.1.10 (`d72`, 2026): work-requirement losers' uninsured share 0.878 (pass); expansion repeal 0.634 overall (fail), 0.93 at 0–50% FPL, 0.80 at 50–100%, 0.16 at 100–138%, 0.30 at 138–200%, 0.81 above 200%, pooled 50–200% 0.47 (`scorecard_58313_61377_results.md`).
- Backcast 4 under old L (v0.2): unwinding cohort 9.82M, 69.9% uninsured, 5.79M of 6.87M uninsured below 100% FPL; outside that bin 29.2% uninsured, 62.1% Marketplace.
- §71301 arm in the v0.1.10 61734 path: 3.62M people barred; on an aligned path the insured gain moved only 0.07M a year.

## Mechanism by arm

**WR (§71119 repealed).** People who failed the requirement or lost coverage procedurally regain Medicaid. In the reference they have no credit (71119) and few ESI offers, so almost all were uninsured. β barely matters: the only private alternative is ESI, whose price is not changed. Expected uninsured share of losers **0.85 to 0.92 under L and A** (pass). The graded count is the screen-only noncompliance count, which comes from CPS hours, earnings and observable exemptions, not from choice. The CPS cannot see students, the medically frail, hardship exemptions or monthly dynamics, so the screen over-counts noncompliers relative to CBO, while CBO's 2034 population is larger. Expected **2.4M to 4.0M** against 2.9M (2.03M to 3.77M): pass more likely than not, with the risk on the high side. The total with procedural losers is about twice the screen count, so uninsured +4.0M to +7.0M against 5.3M, reported.

**Eligibility-ending destination (expansion rollback, reweighted).** The model's credit rule requires projected FPL of at least 100%, so below 100% FPL losers have no subsidized option (v0.1.10: 0.93 at 0–50% FPL, equal to CBO's). From 100% to 200% the Marketplace is cheap and L's high price response pulls losers in: s_UN 0.15 to 0.35, **below the 0.38 floor (miss low)**. A raises it (lower β, smaller pull) by 0.03 to 0.10, still likely below 0.38. Reweighted to CBO's band mix, the pooled share lands near or below the floor. Mechanism: the model's below-100% versus above-100% split is sharper than CBO's, where 50–100% FPL losers reach the Marketplace at 0.37.

**RD (§71107) and PT (§71115).** Counts follow their CBO-derived parameters. Destinations: 70% of RD losers are procedural and remain Medicaid-eligible, so in the central case they are barred from the credit (§36B(c)(2)(B)) and their uninsured share approaches the work-requirement share (0.85 or more). The 30% who are ineligible behave like rollback losers. Pooled RD share 0.70 to 0.85 central; 0.55 to 0.75 in the credit-eligible sensitivity. PT with 50% backfill: the eligibility-cut share (0.30) moves people as in a partial rollback; uninsured share as for the rollback.

**MKT (§§71301 to 71305 repealed).** §71301: about 3.6M lawfully present noncitizens regain the credit; insured +0.5M to +1.1M (CBO 1.0M), most of them entering from uninsured, some from unsubsidized off-exchange plans. §71302: lawfully present below 100% FPL regain the credit; +0.1M to +0.3M (CBO 0.2M after 71301). §71303 and §71304 depend on the friction size chosen in Step 6; no coverage expectation is registered until that size is fixed. The graded MKT statistic is 71301 + 71302 together: expected **+0.6M to +1.4M** against 1.2M (0.84M to 1.56M), pass more likely than not, with the risk on the low side because the barred population's base coverage already includes unsubsidized purchase. L above A by 10% to 25% (price-driven entries).

## Expected grades

| Item | L | A | Grade expected |
|---|---|---|---|
| WR losers' uninsured share | 0.85 to 0.92 | 0.86 to 0.93 | pass |
| Rollback, reweighted share | 0.25 to 0.40 | 0.28 to 0.45 | likely miss low |
| WR screen-only count, vs 2.9M ±30% | 2.4M to 4.0M | same (not choice-driven) | pass more likely than not |
| WR total uninsured vs 5.3M | +4.0M to +7.0M | about the same | reported |
| MKT 71301 + 71302, vs 1.2M ±30% | +0.6M to +1.4M | +0.5M to +1.2M | pass more likely than not |
| MKT total vs 2.9M | depends on 71303/71304 | | reported |
| ALL interactions | under 10% of the sum of arms | | reported |

Federal cost: the repeal of WR raises federal Medicaid spending in proportion to the regained enrollment; no dollar expectation is registered because the v0.2 Medicaid ledger uses state FMAPs (`ledger_state_fmap`) whose per-enrollee cost has not been checked against CBO's $317.0B.

## What would surprise us

- WR uninsured share below 0.80: the switch selects people with ESI access, or the 71119 credit bar is not applied to them.
- Rollback share above 0.56: the credit rule above 100% FPL is not binding as described.
- §71301 insured above 1.5M: off-exchange and uninsured noncitizens are more price sensitive than citizens in the model, or the OHSS cell shares bar more people than CBO assumes.
- Large differences between L and A on any Medicaid arm.

## Addendum (December 12, 2026): sources filed

Urban's March 2026 report is filed (see the decisions addendum of the same date). Its figures are drops in average monthly expansion enrollment in 2028, so they are compared with the model's Medicaid enrollment change among expansion adults, not with uninsured. Both comparisons are **reported only**. The figures follow mechanically from the switches, and RD's 1.03M on L was already known when this was written: WR total Medicaid loss is twice the screen-only count by construction (2.4M to 4.0M expected), so about 4.8M to 8.0M; WR + RD about 5.8M to 9.0M, beside 4.9M to 10.1M; WR incremental to RD about 4.6M to 7.8M, beside 3.0M to 7.0M; RD alone 1.03M, beside 2.0M to 3.1M. The behavioral test remains the graded screen-only count against CBO's 2.9M. A and L should differ by less than 0.1M on these counts, which are set by the switches, not by choice.
