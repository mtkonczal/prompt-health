# Public option as a plan people choose: design rulings

December 8, 2026. The owner made the public option the current project and delegated these rulings to the lead agent ("use your judgment") after two rounds with an adversarial reviewer (Opus). They are not the pre-registration: a `*_decisions.md` and `*_expectations.md` pair is still required before any reported score (D28, D74). The earlier modules that repriced the whole marketplace (`24_public_option_rf.R`, `25_public_option_struct.R`) are replaced. Mahoney's public option paper is not a source or comparator.

## Why the design turns on the benchmark

Under current law the credit is pegged to the second-lowest silver premium in each rating area. In the 349 HealthCare.gov rating areas (`choice_model/data/exchange_py2026_rating_areas.csv`), the lowest silver plan is on average 2.1% below the second-lowest (median 1.2%, 10th percentile 6.2%), and no area has only one silver plan. A public plan that undercuts every private plan therefore lowers the benchmark by about 2% on its own. Federal savings then depend on (a) private insurers lowering their prices in response or (b) a statute that makes the public silver plan the benchmark wherever it is cheaper. Both are shown explicitly, never buried in a pass-through parameter.

## Policy design

| # | Item | Ruling | Shown as a range or alternative |
|---|---|---|---|
| 1 | Provider payment rates | Two designs: hospital/physician at 100%/100% and 125%/110% of Medicare; drugs 0.95 of commercial; other services 1.00 | Private marketplace blended medical rate 1.3 to 1.7 times Medicare (central 1.5, scaling hospital and physician multiples proportionally). Unsourced judgment; needs a source before publication |
| 2 | Where offered | All rating areas; individual market; sold on and off the exchange like any qualified health plan; no employer or small-group access | State-based-marketplace prices are imputed (`exchange_puf_2026.R`): flagged |
| 3 | Metal tiers | Bronze, silver, gold | |
| 4 | Provider participation | Required (broad network). Network breadth enters only through the preference term and utilization; the model cannot produce selection on network breadth | |
| 5 | Risk adjustment | The public plan participates (full risk adjustment, central) | Partial risk adjustment as an exogenous public-plan risk wedge, bracketed |
| 6 | Financing | Self-financing from premiums. Ledger adds the public plan's receipts, outlays and a backstop line (nonzero only if pricing misses); start-up outlays priced separately | |
| 7 | Pairing and window | Two pairings, reported separately: with current law and with the enhanced credits. Start January 2028; window FY2026-2035 | |
| 8 | Benchmark statute | Central: current law (second-lowest silver recomputed from private silver premiums plus the public silver premium) | Alternative statute: the public silver plan is the benchmark wherever it is lower. Both in the headline table |

## Modeling

| # | Item | Ruling | Range |
|---|---|---|---|
| 9 | Public plan pricing | Ratio to the private premium for the same tier and area: P_po = P_priv x pi x util x (1 - l_priv) / (1 - l_po), where pi is the public-to-private provider price ratio. Under full risk adjustment selection does not move the public price; risk adjustment equalizes risk, not unit prices. This avoids carrying the model's base claims-to-premium ratio (R0 about 1.03) into the public price | |
| 9a | Administrative loads | Public 8% (CBO's Medicaid figure, 57020 p.16); private 17% (CBO's nongroup 2015-18 average, same page) | Public 5% to 12% |
| 10 | Utilization | 1.05 | 1.00 to 1.10 |
| 11 | Preference for the public plan | 0 after normalization (item 12) | -$600 to +$300 a year per covered person |
| 12 | Choice structure | Within each tier, a composite of private and public with scale lambda, the same structure for singles and families, inside the existing marketplace and off-exchange nests. Log-sum-neutral normalization: V_priv' = V_priv + (lambda/beta) ln(1 - s0), V_po' = V_po + (lambda/beta) ln(s0) + delta, so at equal price and delta = 0 the composite's log-sum is unchanged and the public share is s0. Normalization off when the plan is unavailable. s0 = 1/(I + 1), I = issuers in the area, collapsing to a fixed value if issuers vary little | lambda 0.1, 0.25 (central), 0.5 (must not exceed the marketplace nest's 0.5); s0 not bracketed separately (delta covers it) |
| 13 | Private insurer response | rho = 0.25 (labeled judgment): S_priv' = S_priv - rho (S_priv - S_po), applied to all private tiers through private claims (lower provider prices), not margins; private prices floored at the public price | rho = 0 and 0.5 in the same table as the headline; exit bound (public plan the only silver where there are two or fewer issuers) as a sensitivity |
| 14 | Risk pools and CSR loading | ACA single risk pool for private plans; one outer premium fixed point on the private index, with an inner iteration on separate private and public silver CSR loads computed from enrollment shares. Damped, with a no-convergence flag. The CSR component scales with pi | Under the alternative statute, the partial-risk-adjustment wedge is a headline range, not a sensitivity |
| 15 | Employer response | Existing permanent offer response (`d72` kappa) and wage pass-through; unblock composite family variants in `eo_f_eval` | If unblocking fails, report households only, labeled, with a bracket from the extension's offset ratio (about 17% of gross), labeled as borrowed from a different shock |
| 16 | Timing | Headline: full-effect steady state, labeled. Window totals also shown with the existing transition layer (`transition`, lambda 0.70) | The transition layer does not slow existing enrollees switching to the public plan, so first-year savings stay overstated: stated |
| 17 | Outside comparators | None for now (owner). CBO's 2009 and budget-options public plan estimates are the candidates if needed | |

Payment-rate growth: Medicare rates grow more slowly than commercial (57020 p.15: hospitals 2.3% vs 4.2% a year, physicians 0.3% vs 2.9%, 2020-2030 projection), so pi falls over the window. Labeled as an older-vintage projection stretched to 2028-2035. The projection fast path (`13b`) refuses public option runs, because the public-to-private price ratio changes over time.

## Stated gaps

Basic Health Program payments (95% of forgone credits, so they move with the benchmark) and section 1332 pass-through are not in the ledger. No state premium-tax exemption. Political pressure on a government price that sets federal credits is not modeled.

## Diagnostics before the build is final (exploratory, each with a stop rule)

1. Issuers per rating area from the HIOS issuer ID (first five characters of PlanId in `rate-puf.csv`). Stop when the mean and spread are known.
2. CSR load size: base silver load and the CSR share of silver enrollees from existing output. If the load is under 5%, treat plan-specific CSR loading as second-order.
3. Neutrality gate: the public plan at the private price with delta = 0 changes insured by under 0.05M. Otherwise the structure is wrong.

## Identity tests

Default OFF bit-identical (`ident_d72`, `projid_d72`); switch ON with the plan unavailable equals the no-option run; price ratio 1 under the current-law statute leaves the benchmark unchanged; the neutrality gate above.

## Addendum 2026-12-08: after the build review (owner-delegated)

From the adversarial code review of the phase 2 build. Nothing here was chosen by looking at a reported score; the smoke runs are exploratory.

- **Lambda (item 12).** The smoke showed lambda 0.25 makes the public plan a near-perfect substitute: about 85 to 90% of people with a positive net premium pick it at a 17% price gap, with no inertia or network difference in a static model. Lambda 0.25 and 0.5 get equal billing in the headline; 0.1 stays a sensitivity. Public enrollment is a headline diagnostic next to cost and coverage.
- **Risk adjustment (items 9, 14).** The `ra` switch (a private-only pool with the public plan still priced off the private index) is removed: it priced the public plan off the wrong pool and booked only the public excess to the backstop, so it lowered cost. Partial risk adjustment enters only as the ruled wedge. Under full risk adjustment the backstop is zero by construction of ratio pricing; self-financing is an assumption of the pricing rule, not a model result.
- **Only-public composite (item 12).** Where the private variant is unavailable (exit bound, or the private plan fails the budget test) the public plan keeps its (lambda/beta) ln(s0) term, the limit of the composite. Dropping it added about $570 a year of utility.
- **Private CSR load and rho (items 13, 14).** The private silver load is computed before the claims multiplier m, so the CSR part of private silver scales with m once, not twice.
- **Representative private silver (not changed, stated).** Private silver is priced at the second-lowest private silver, as in the base model. When the current-law benchmark falls to the lowest private silver, the credit cut raises the net price of every private plan by the same dollars, so the change is right; the level of the public-private gap is overstated by about 2% of the silver premium, which pushes the public share up. Stated as a limitation.
- **ESI exclusion line.** Shown separately in the decomposition, because it books revenue when workers decline an offered ESI plan to buy the unsubsidized public plan (the base model's fixed-compensation convention).
