# Generic public option to the Affordable CHOICE Act

December 23, 2026. **Draft, not for citing.** Locked v0.3.15, 2026 population and dollars, current-law credits. [All runs](../../results/policies/generic_to_choice.csv).

## Main results

After ten years of gradual employer response. Private insurers match a quarter of the public plan's cost advantage (`rho` 0.25) or none of it (`rho` 0).

| | Insured (M) | Employer (M) | On the public plan (M) | Net federal cost ($B) | From credits ($B) | From tax and other ($B) |
|---|---:|---:|---:|---:|---:|---:|
| **Insurers match a quarter** | | | | | | |
| Generic | +1.7 | -2.6 | 16.7 | -17.3 | -11.3 | -6.0 |
| Generic, exchange only | +1.2 | -1.6 | 12.8 | -16.0 | -11.4 | -4.5 |
| CHOICE Act | +2.1 | -2.6 | 15.3 | -20.2 | -13.7 | -6.5 |
| **Insurers don't respond** | | | | | | |
| Generic | +2.4 | -2.7 | 18.5 | -8.5 | -2.8 | -5.6 |
| Generic, exchange only | +1.8 | -1.4 | 14.5 | -6.5 | -2.8 | -3.6 |
| CHOICE Act | +2.7 | -2.4 | 17.0 | -9.5 | -4.1 | -5.4 |

"Tax and other" is mostly tax revenue gained as people leave employer coverage, plus Medicaid and state programs tied to the credits. "Ten years" means ten years of adjustment on the 2026 population. It is not a budget projection.

## CHOICE over time

| Employer offers | Insured (M) | Employer (M) | Net federal cost ($B) |
|---|---:|---:|---:|
| Fixed | +2.4 to +3.0 | -1.5 to -1.3 | -18.1 to -7.8 |
| Gradual, year 1 | +2.4 to +3.0 | -1.6 to -1.4 | -18.4 to -8.1 |
| Gradual, year 5 | +2.2 to +2.8 | -2.1 to -2.0 | -19.4 to -8.8 |
| Gradual, year 10 | +2.1 to +2.7 | -2.6 to -2.4 | -20.2 to -9.5 |
| Full | +1.9 to +2.5 | -3.7 to -3.5 | -22.3 to -11.3 |

First number: insurers match a quarter. Second: they don't respond.

## Three modeling choices move the savings more than the bill does

| Choice | Change in CHOICE's savings | Tested at |
|---|---:|---|
| Insurers match a quarter rather than nothing | $10.7B more | Year 10 |
| Buyers switch between plans more readily (`lambda` 0.25 to 0.15) | $7.0B to $7.3B more | Year 10 |
| One silver load shared by public and private plans, rather than separate loads | $3.9B to $5.3B less | Offers fixed |
| *For scale: CHOICE rather than generic* | *$1.1B to $2.9B more* | *Year 10; $1.1B to $2.7B with offers fixed* |

With faster switching, CHOICE saves $0.7B to $4.0B more than generic. The first two choices have no source. The third is a question of how plans price, covered next.

**Silver loads.** With separate loads, the public plan draws off some of the enrollees who get cost-sharing help. Private silver premiums fall, and credits fall with them. A shared load cuts savings to $12.8B or $3.9B with offers fixed, from $18.1B or $7.8B, and adds 0.3M to 0.5M insured. [Results](../../results/diagnosis/choice_silver_load.csv).

This tests an assumption. It doesn't show that separate loads are wrong:

- **For separate loads:** if each insurer prices its own cost-sharing help, private loads really would fall as those enrollees move.
- **For doubt about the size:** the model overstates silver loading in its backcast. Enrollment at 250% to 400% of poverty rises 47.5%, against 8% to 14% observed.
- **What the shared load means:** private plans would subsidize the public plan's cost-sharing help. The test weights both plans at private prices, so it is approximate, and we haven't shown that every dollar is covered.

## What we take from it

1. **CHOICE and the generic option land close together, for offsetting reasons.** Selling only on the exchange lowers coverage and savings. Paying Medicare rates raises both by more. Net, CHOICE covers 0.3M to 0.4M more.
2. **The direction of the savings holds in every run here. The size doesn't.** It depends on the three choices above.
3. **Lower private premiums cut federal cost more than they help coverage,** because credits follow the benchmark down.
4. **The gradual response matters more for employer coverage than for the budget.** For CHOICE at year 10, employer losses are about 70% of the full figure and savings 85% to 91%, because much of both happens with offers fixed. The part that comes from employers responding is about half done.
5. **Employer losses are above RAND's even with offers fixed:** 1.3M to 1.5M against 0.1M to 0.4M. RAND ties credits to the public plan and CHOICE doesn't, so this isn't a direct test. Under RAND's rule our employer loss shrinks, but our insured count falls where RAND's rises.
6. **Part of the off-exchange effect may be the model.** For buyers without credits, the same discounted plan improves two choices, on and off the exchange. We haven't separated that from real added access.

## Checks

- Coverage changes sum to zero and the budget lines close in every solved run.
- **The shortcut for the gradual response holds.** Solving CHOICE year by year at `rho` 0.25 differs by about 0.002M insured, 0.008M employer and $0.02B at most, across years 1, 5 and 10. The limits set beforehand were 0.02M, 0.05M and $0.25B. [Results](../../results/policies/choice_recursive_check.csv).
- 49 of 50 runs solved. The other (CHOICE, full response, `rho` 0, `lambda` 0.15) didn't solve at the locked limits, so it is missing.
- Two runs stopped beside a small price jump, within the locked tolerance: exchange only at year 10 and CHOICE at year 5, both at `rho` 0.25.
- The fixed and full CHOICE rows match the earlier drafts.
- The equal-price check still fails its limit. The cause is the [separate silver loads](../../results/diagnosis/equal_price.csv).
