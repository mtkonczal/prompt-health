# Scenario grid: expectations (D28/D74)

December 8, 2026. PROMPT v0.1.10 (`d72`). Written before any grid run; companion to `docs/research/decisions/grid_decisions.md`. Static 2026 unless stated.

## High (ARPA/IRA)

Known, and a registered check (not a prediction): insured +3.39M, marketplace +6.66M, employer -3.50M, Medicaid +0.48M, benchmark -5.1%, gross credit $48.6B, net federal cost $40.8B (the `d72` static enhanced run, `d72_member_joint_refit_results.md`). Net/gross is 0.84. By band (a prediction): most of the gross credit goes below 400%, with 400%+ getting $10-14B (2.0-3.0M entrants at about $4-5k, plus existing unsubsidized enrollees who become eligible).

## Low (reset to the 2014 percentages)

**Mechanism.** Every required contribution falls by about 4.6% (9.96 to 9.50 at the top, 2.10 to 2.00 below 133%). There is no new eligibility. The credit rises dollar for dollar with the contribution cut for enrollees already subsidized, and a few marginal enrollees enter. The closest past run is session 15's indexing scenario (percentages and affordability ×0.957, `s14`): insured +0.27M, gross +$2.5B a year with offers. Low leaves the affordability threshold alone, so fewer employer exits. `d72`'s lower `beta` trims the take-up response by about a fifth.

**Expected:** insured +0.18 to +0.30M; marketplace +0.25 to +0.40M; employer -0.05 to -0.15M (affordability kept at 9.96%, so fewer exits than a full reset); Medicaid about 0; benchmark -0.2% to -0.6%; gross credit +$2.0-3.2B, nearly all below 400%; net federal cost at 0.85-0.95 of gross, +$1.7-3.0B.

## Medium (halfway, 600% cap)

**Mechanism (restated after review).** Two pieces. (1) Below 400%: contributions fall by half of high's cut. The model has no zero-premium effect; two nonlinearities pull in opposite directions. The credit cap (credit at most the plan's gross premium) means part of high's cut is wasted on plans that are already free at current law or become free under high, so medium gets more than half of high's incumbent cost and coverage gain from the same contribution change. Logit convexity at low take-up shares pushes the coverage gain below half. I expect the cap to dominate for cost and the two to roughly offset for coverage. (2) 400-600%: eligibility with a 9.00% cap against high's 8.50%, so most of high's 400-600 response. No credit above 600%: that band shows premium-loop effects only (a cliff at 600%).

**Expected:** insured +1.4 to +2.1M (40-60% of high); marketplace +2.8 to +3.9M; employer -1.3 to -2.0M; Medicaid +0.15 to +0.30M; benchmark -2% to -3.5%; gross credit $22-31B (45-65% of high); net federal cost at 0.84-0.92 of gross (weaker employer response than high, so a smaller exclusion offset per credit dollar): $19-28B. By band: 400-600 gets $3-6B and 0.6-1.1M of the marketplace gain; 600+ about zero.

## Path 2026-34

Each arm's gross credit grows with premiums (the credit is benchmark minus a fixed contribution), so faster than premiums for low and medium. Low's gap with current law widens over the path, because current law's percentages keep indexing up while low's stay frozen. **Expected 2028-34 average insured gain:** low +0.25 to +0.45M (rising over time), medium +1.5 to +2.2M, high +3.6 to +4.1M (the 61734 run gave +3.75M over 2028-35). Order of gross credit sums: low well under a tenth of high, medium 45-65% of high.

## What would be a surprise

- Medium's coverage above 60% of high's: the credit cap or the 400-600 band matters more than stated.
- Low's insured gain above 0.4M statically: the marginal-enrollee response is larger than the session 15 indexing run implies.
- Medium's net/gross below 0.84: its employer response is stronger per credit dollar than high's.
