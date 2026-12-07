# Conductor's first read of the D34 trace (2026-12-07)

Source: `results/aca_ptc_reconciliation/trace/` (all 40 guards and identities pass, `checks.csv`). Entrant figures use the registered proportional allocation; at or above 400% of projected poverty income: 2.51M people, $13.10B, $5,215 per person.

**1. Tax-family contribution (`bench_share`): a clear miss against expectations, small in dollars.** Statutory column on entrants at or above 400%: -$0.17B to -$0.22B across bounds (pre-registered: -15% to -50% of the $3.75B single-plan increase, i.e. -$0.56B to -$1.9B). Below 400%: -$0.12B to -$0.21B. The 6.3M exposed people above 400% are mostly not marketplace entrants. It remains a statutory error worth a default-OFF fix, but it does not explain D34.

**2. Age of the oldest covered member drives the high-income mean.** Units whose oldest covered member is 50-64 are 1.53M of 2.51M entrants (61%) and $10.78B of $13.10B (82%). Mean credit: oldest 60-64 $9,519; 50-59 $5,498; 35-49 $2,409; 19-34 $2,493. Per-person benchmark for covered adults 60-64 is about $17,000-18,000. Under the enhanced schedule the credit above 400% is B minus 8.5% of income, which is large only for older enrollees, so the model's entry response selects on age as the mechanism implies. The question is whether CBO (or reality) has a much younger 400%+ entrant mix.

**3. Positive-credit share is not the story.** 90% of 400%+ entrants are on credit-receiving alternatives. The pre-registered expectation that the conditional mean would exceed the unconditional one by a quarter or more is a miss (about 11%).

**4. Price level: modest excess at most.** Marketplace-weighted model age-40 benchmark: $671/month current law, $637 under enhanced credits. Unverified recollection of KFF PY2026 average: about $625. If confirmed, the level is about 7% high under current law, worth roughly 10% of the high-income mean through the B/(B-RC) amplification, not 94%.

**5. Not the drivers:** NY/VT (mean $5,538 vs $5,199 elsewhere, 0.14M people), benchmark source (PE rating area $5,442 vs imputed $5,162), offer loss ($4,868 vs $5,323). 85% of 400%+ entrants choose bronze (mean $5,535 vs gold $3,415).

**6. Below 400%:** older ages again carry high means (family 60-64 $15,618). Count and credit both exceed CBO.

**Tentative conclusion.** The overshoot looks like composition (an old entrant pool, with bronze plans whose net price nearly vanishes) rather than a formula error. That is a behavioral or calibration question, which the trace cannot settle against CBO alone because CBO publishes no age split. The natural held-out test is observed marketplace data under enhanced credits (PY2022-2025): enrollment by FPL band and by age, and mean APTC by FPL band, compared with the model's reform state (400%+ marketplace stock 4.03M; mean credit per enrollee by band). That comparison needs its own pre-registration before anyone looks at the CMS numbers against model output.
