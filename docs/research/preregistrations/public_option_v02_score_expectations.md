# Public option score, v0.2: expectations (D28)

Registered December 12, 2026, before any v0.2 public option run. Companion: `public_option_v02_score_decisions.md`. Ranges are the drafter's judgment.

## Already seen (not blind)

- v0.1.10 exploratory 2026 smoke, enhanced credits, no-offer arm: public plan about 17% below private; 18.7M public enrollees at λ 0.25; 2.44M people left a still-offered ESI plan; benchmark −8.2% against enhanced alone (`public_option_score_decisions.md`).
- v0.1.10 registered expectation, current-law pairing: insured +2.5M to +4.0M, bound net change +$5B (likely a cost). The memo calls this the nongroup-only overshoot. No v0.1.10 results memo was found in `docs/research/results/`.

## Mechanism

1. **Price.** At 125/110 the public plan costs about 15% to 20% less than private plans in the same tier (provider ratios, loads, utilization). At 100/100 the gap is roughly twice as large.
2. **Who gains coverage.** Under current-law credits, subsidized enrollees' net premium is pegged to the benchmark, so a cheaper plan helps them only if it becomes the benchmark or they buy below it. Unsubsidized people (above 400% FPL, and people with an affordable ESI offer) see the full price cut. Hence the 57020 pattern: the largest uninsured-rate drop above 400% FPL.
3. **Benchmark.** Where the public silver plan is lowest or second lowest, the benchmark falls, cutting credits for everyone subsidized (saving) and slightly raising net prices for subsidized people who stay in private plans.
4. **Leakage from ESI.** Workers with an unchanged offer move to the cheaper nongroup nest. In v0.1.10 this was logit leakage that ignored the employer contribution they give up. v0.2's exact-CV employer WTP changes firm offers, not the worker's logit, so leakage should shrink but not vanish.
5. **β.** L's price response is about four times the 2026 enrollees' (A1). The response above 400% FPL, which drives coverage here, is weaker than observed in Backcast 1 (−31% against −35% to −55%), so L's coverage gain is not as inflated there as below 400%.

## Expected results, NG125, steady state (year 3)

| Item | L | A | Envelope (UNVERIFIED) | Expected grade |
|---|---|---|---|---|
| Insured gain | +1.2M to +2.8M | +0.8M to +2.0M | +0.1M to +1.2M | **likely above** (reported only unless filed) |
| Public enrollment | 6M to 14M | 5M to 12M | none | reported |
| Persons leaving offered ESI | 0.6M to 2.0M | 0.5M to 1.6M | under 0.5M | **likely above** (reported only unless filed) |
| Benchmark | −3% to −9% | −3% to −8% | Urban −13% | reported |
| Net federal (bound), per year, 2026 $ | cost of $4B to saving of $10B | similar | saving $5.5B to $24.1B (index 1.096); upper bracket $6.7B to $29.4B (1.336) | reported, not graded; likely below the band |
| 57020 pattern | holds | holds | verified | pass |

**Why coverage should still overshoot.** The overshoot in v0.1.10 came from people entering from uninsurance and from ESI, both sensitive to a large nongroup price cut under a high β. v0.2 keeps a similar household response (Backcast 1 is −26.5% against v0.1.10's −26.7%). Ramping does not affect the year-3 score.

**Why savings should fall short of the envelope (reported, not graded).** Under current-law credits the credit base is small, so benchmark savings are small, and every new subsidized enrollee is a cost. v0.1.10's registered current-law bound was a net cost. Urban's saving partly reflects its 2020 baseline with more subsidized enrollment at lower premiums.

## NG100 and EO125

- **NG100:** insured gain 1.3 to 1.8 times NG125's; benchmark falls further; the 57020 pattern holds.
- **EO125 (`small_group`; `all_firms` sensitivity):** offers fall among small firms whose workers prefer the public plan at the lower small-group-based price; some firms switch to buying the public plan instead of dropping. Insured gain above NG125 by 0.5M to 2.0M (Urban's −1.60M uninsured, UNVERIFIED, would be inside that). Under `all_firms`, large firms rarely switch (their offer slopes are small), so the gain rises by less than 0.5M more. Exclusion revenue rises with wage pass-through.

## Ramp

Year-1 public enrollment about 40% of year 3 (`po_inertia_y1`), coverage gain somewhat more than 40% because the uninsured enter first at the largest price cut.

## What would surprise us

- NG125 insured gain inside the envelope under L: the log utility and wealth caps damp the unsubsidized response more than the backcasts suggest.
- The largest uninsured-rate drop below 400% FPL: the benchmark channel dominates, which 57020 says it should not.
- Leakage from offered ESI above 2.44M (the v0.1.10 smoke).
- Public share of nongroup above 70% at λ 0.25.

## Addendum (December 12, 2026): sources filed

The Urban and RAND sources are filed (see the decisions addendum of the same date). If that addendum is committed before the first public option run, the rows "Insured gain" and "Persons leaving offered ESI" in the table above are graded, not reported, against +0.1M to +1.2M and under 0.5M. The expectations do not change: both are **likely misses high**, by the mechanisms stated above. RAND's off-Marketplace scenario (−2.8M, 2022) is reported beside the band and is not part of it. The dollar rows stay reported; EO125's dollars are compared with the convention net only, because Urban's $27.6B includes $17.5B of income tax revenue.
