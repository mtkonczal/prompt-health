# D34 credit overshoot: hypothesis tracker

Source of truth for the "Hypotheses" slide in `aca_credit_overshoot.html`. Update this file first, then the slide. Last updated 2026-12-07 (after commit `9e828df`).

**The gap.** PROMPT's added credits to new enrollees exceed CBO's by $8.37B: $5.64B below 400% FPL, $2.73B at or above 400%. At or above 400%, credit per new enrollee is $5,215 vs $2,692 CBO-normalized. Most work so far is on the 400%+ half.

| # | Hypothesis | Status | What we found | Evidence |
|---|---|---|---|---|
| 1 | Benchmark price level and age mix | Partly tested | Price about 7% above KFF's verified PY2026 age-40 benchmark ($671 vs $625 a month; weights not matched), too small to explain much. KFF benchmarks rose 31% from 2024 to 2026, so price vintage matters for comparisons with 2024 data. Units whose oldest covered member is 50-64 carry 82% of 400%+ dollars. Overall marketplace age mix is, if anything, younger than CMS. Age of high-income entrants untestable with CMS OEP files. | Trace (`fcdccdd`); stock test P2 |
| 2 | Who enters, and how credits are assigned | Tested, leading, not settled | At 2026 prices the model's enhanced stock has 18.9% at or above 400% FPL vs 7.3% observed in PY2024 (worst-case bound 11.2%). 38% of the model's 400%+ stock gets zero credit; counting only credit recipients, the excess is about 1.7x the CMS point and near parity with its upper bound. Price vintage and income concept not yet bridged; response size untested. | Stock test (`9f1b9c6`, `9e828df`) |
| 3 | Family benchmark and tax-unit construction | Mostly done | Hand-priced cases match the model's rules. Contribution-split error is real but small (-$0.17B to -$0.22B). Second error (one contribution for an insurance unit spanning tax families) found in a case, not yet costed. | Trace, `cases_real_units.csv` |
| 4 | Geography and rating rules | Partly tested | New York/Vermont community rating not a driver. Within-state rating-area dispersion untested. | Trace cuts |
| 5 | Required contribution and income definition | Partly tested | Reclassification between income bands does not explain it. 2025 incomes against 2026 premiums (understates contributions) untested. | Reconciliation, trace |
| 6 | Credit capped at the chosen plan premium | Done | Cap rarely binds (about $24 per person). Model over-chooses bronze at high income (79% vs 59% observed) and has almost no silver above 200% FPL: a plan-choice specification issue, not a credit formula error. | Trace; stock test P3 |
| 7 | CBO comparison conventions | Open | CBO's 3.5M increase above 400% exceeds the entire observed PY2024 400%+ stock. CBO may not be the right yardstick; observed data are stronger for stock levels on the same income concept. | Reconciliation; stock test |
| 8 | Below 400% FPL ($5.64B, the larger share) | Barely started | Both more enrollees and higher credit per enrollee than CBO. | Reconciliation |

**Next tests, in order.** (1) PY2025 to PY2026 expiration contrast at 2026 prices (not held out; ratio band for first-year muting). (2) ACS PUMS direct-purchase age by income (held out; tests "too old"). (3) Rerun at PY2024 premiums to bridge price vintage. (4) Cost the two statutory errors and test the income vintage. (5) Below-400% decomposition.
