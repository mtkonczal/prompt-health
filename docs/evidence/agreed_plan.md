# Agreed plan for this round

December 23, 2026. Executor (Claude), Codex Astra and Gemini Neon. **Mike has not approved it yet.** Everything runs on locked v0.3.15 with no refit.

**Finish line:** one draft table of all the policies, same year and dollars, each beside outside estimates with policy differences noted. Employer offers fixed, gradual (years 1, 5, 10) and full wherever the policy has an employer response. Years 1, 5 and 10 are adjustment on a fixed 2026 population, not budget projections. Anything the table doesn't need waits.

1. **Checks and corrections.** Find why a public plan priced like private ones still changes results (-0.064M insured, -$0.67B, or 8.6% of CHOICE's savings with offers fixed). Start with silver loading. Keep the 0.05M limit. Correct the document errors. Make every run check premium caps, conservation and the ledger. *Stop:* cause found and sized, or one session spent; then disclose it. Not publishable until it is explained.
2. **Generic to CHOICE.** Generic, then exchange only, then Medicare rates. `rho` 0 and 0.25. Fixed, gradual and full. Add a `lambda` 0.15 row. Save every row, including the generic ones the handoff quotes but no file holds. Run one full recursive path for CHOICE at `rho` 0.25; it passes if every solved year is within 0.02M insured, 0.05M employer and $0.25B of the shortcut. *Stop:* table complete.
3. **Why credits tied to the public plan lower coverage, where RAND finds a gain.** One look, offers fixed, by income and credit eligibility, including `lambda` near 0 and `rho` 1. *Stop:* explained, or reported as unresolved.
4. **Medicare for America build plan.** Paper only. Firm-level offer-or-pay-8% rule with three employer cases, contributions that follow the worker, small employers, automatic enrollment. No code before Mike approves the spec. No score before step 5 is done.
5. **Core audit, four measurements.** (a) Offers that follow the wrong person's employer. (b) Why the mandate barely moves premiums. (c) Credits against CBO on matched years and premiums. (d) Where people go after losing Medicaid. *Stop:* each measured once. Fixes go into one new version that Mike approves.
6. **Fill in the other rows.** Mandate and buy-in get the gradual response, with mandate penalties recalculated each year. Buy-in also gets low-income cost sharing after Mike decides on supplemental coverage. MediKids stays a range that depends on assumed sign-up, with ages 19 to 25 shown separately.

**Deferred:** ten-year runs of new policies, insurer-hospital bargaining, new employer-response evidence, more credit work beyond 5(c).

## Approved and started

Mike approved steps 1 and 2 on December 23, 2026, and keeping the model's existing choice between public and private plans. Written after the runs started and before any result was read. The full and fixed CHOICE rows, and v0.3.10's generic rows, were already known.

- **Equal price:** the miss comes from the separate silver loads. Near zero with premiums held, near zero with one pooled load.
- **Exchange only:** cuts generic's employer loss by about a third to a half, since many of those workers were buying off the exchange.
- **Medicare rates:** adds back more employer loss and savings than exchange-only took away in coverage.
- **Gradual response:** by year 10, employer losses about 60% to 75% of the full figure.

## Step 1 result: equal-price check explained

The miss comes entirely from silver loading. `results/diagnosis/equal_price.csv`, exchange only, offers fixed:

| | Insured (M) | Benchmark | Net federal cost ($B) |
|---|---:|---:|---:|
| Premiums held at baseline | 0.000 | held | not computed |
| Solved, separate silver loads (the model) | -0.064 | -0.21% | -0.67 |
| Solved, one pooled silver load | 0.000 | 0.00% | 0.00 |

The public plan takes some silver enrollees who get cost-sharing help, so the private plans' load falls from 25.2% to 24.8% and the credit benchmark falls with it. The choice between plans adds nothing by itself. The public plan's own load is 27.2%, so at the private price it is slightly underpriced: "equal price" is not quite a neutral test. Whether plans should carry separate loads is a modeling choice, not a bug. The 0.05M limit is unchanged and the check still fails as written.
