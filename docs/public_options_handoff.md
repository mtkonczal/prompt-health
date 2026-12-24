# Three public options: start here

*Superseded December 24, 2026. All three have been run; see [what v0.3.15 covers](v0315_policies.md) and the [current handoff](handoff_2026_12_24.md). Kept for the history.*

Written December 23, 2026, for a fresh session. A second agent traced the history independently, and its main findings were checked against the files.

## The goal

Compare three public options on the same model:

1. **Generic.** The public option PROMPT already tested. Not a bill.
2. **Affordable CHOICE Act (S. 3599).** The moderate bill. [Spec](specs/public_option.md).
3. **Medicare for America (H.R. 10924).** The large bill. [Spec](specs/medicare_for_america.md). Not built.

**Start from the generic option and change only what each bill requires.** Mike asked for this after the drafts drifted from it.

## What was already established

The generic option pays 125% of Medicare to hospitals and 110% to doctors, and is sold on and off the exchange. These are the `po_config()` defaults in `choice_model/R/28_public_option.R`.

| Version | Employer response | Insured (M) | Employer (M) | Net federal cost ($B) |
|---|---|---:|---:|---:|
| v0.3.15 | Full, one year | +1.50 | -3.60 | -19.1 |
| v0.3.10 | Full, one year | +1.50 | -3.58 | -19.0 |
| v0.3.10 | Slow, year 1 | +1.94 | -1.67 | see file |
| v0.3.10 | Slow, year 10 | +1.74 | -2.57 | see file |
| v0.3.10 | Slow, ten-year average | +1.83 | -2.16 | -16.4 |

Slow-response results: `results/validation_v2/v0310/option_b_po_v0310.csv`. **The slow response has never been run for any public option on v0.3.15.** That is the main gap.

## What went wrong in the drafts

The [breadth drafts](breadth_results.md) scored CHOICE with offers fixed and with the full response. They left out the slow response, and didn't say that slow results already existed. That was the assistant's choice, not a decision by Mike or a feature of the bill. The code still has the slow response.

| How draft CHOICE differs from generic | Why |
|---|---|
| No slow employer response | Assistant's choice. Fix it |
| Private insurers don't respond (`rho = 0`, generic uses 0.25) | Assistant's choice, changed after seeing results. It confuses policy with assumption |
| Medicare rates instead of 125/110 | The bill's default rate |
| Exchange only | The bill |
| Looser solver limits with enhanced credits | Needed to solve. See the [results page](breadth_results.md) |

With the generic settings, the first CHOICE draft gave exactly the established -$19.1B. The machinery is the same.

## Do we need more models?

Not for the first two. The problem was settings, plus weak evidence on a few parameters. Another model would have the same evidence gaps. Medicare for America does need new code: automatic enrollment, premiums tied to income, and the employer choice to offer or pay 8% of payroll. Don't stretch the current employer response to cover it.

## What the slow response does and doesn't cover

- Employers close 6.6% of the remaining gap each year: 7% of the full change by year 1, 29% by year 5, 49% by year 10.
- The speed comes from Abraham, Royalty and Drake (2016). In 2013 to 2014, 1.50% of workers were at places that dropped coverage and 0.73% at places that added it. That is ordinary turnover in an ACA transition year. It shows offers are sticky. It doesn't measure how fast firms react to a public option.
- The size of the full response comes from Abraham, Feldman and Graven's tax-price estimates.
- It slows **employers dropping or adding offers**. **Workers leaving offers they still have** respond at once, with no evidence behind the size. That is 1.5M of the generic option's 3.6M employer loss, and 1.3M of CHOICE's 3.5M.
- A test on the 2021 credit increase was stopped because public data can't settle it ([why](offer_test_plan.md)).

## Assumptions with no source

Effects on the generic option, v0.3.10, full response. The base is +1.50 insured, -3.58 employer, -$19.0B.

| Change | Insured (M) | Employer (M) | Net cost ($B) |
|---|---:|---:|---:|
| Extra use of care on the public plan, 5% to none (`util`) | +2.00 | -4.58 | -21.7 |
| Public plan overhead, 8% to 12% (`l_po`) | +1.06 | -2.74 | -16.6 |
| Buyers switch between the plans more readily (`lambda`, 0.25 to 0.15) | +1.28 | -3.99 | -25.5 |
| Private insurers don't respond (`rho`, 0.25 to 0) | +2.20 | -3.86 | -10.1 |

`rho` is the share of the public plan's cost advantage that private insurers match. Premiums, enrollment and employer offers are solved in the model, but what insurers pay providers is not. Solving for it needs a model of insurers bargaining with hospitals, and we don't have that data. On v0.3.15 with offers fixed, savings are $6.8B, $15.4B and $23.7B at `rho` of 0, 0.25 and 0.5.

## Do this next

1. Run generic and CHOICE on v0.3.15 with the **slow response at years 1, 5 and 10**, beside fixed and full. Run each at `rho` 0 and 0.25, so the policies are compared on equal assumptions.
2. Lead with the slow response. Show fixed and full as the range.
3. Add one row that moves generic to exchange-only, then one that moves it to Medicare rates. That walks from generic to CHOICE one change at a time.
4. Then write the build plan for Medicare for America. Mike has to approve its spec before it is scored.

Everything else stays the same: 2026 population and dollars, current-law credits, `util`, overhead and `lambda`.

### Running it

```r
source("choice_model/breadth/common.R")
bc <- breadth_base()
bc$prm$offer_persistence_r <- cm_params_from_config("choice_model/config/v0315_persistence.R")$offer_persistence_r
eo_persistence_option_b(bc, list(label = "generic", sched_scen = sch$current_law_2026, po = po_config(),
                                 offers = list(mode = "perm")), outer_tol = 1e-5)
```

This has not been run on v0.3.15. Traps:

- `eo_persistence_option_b()` raises the rate to the power of the year itself. Pass the yearly rate.
- Calling `score_policy()` with the persistence settings gives year 1 only, without saying so.
- `run_projection.R --persist` refuses public option scenarios.
- Years between 1, 5 and 10 are interpolated. That was checked on v0.3.5 only, so report the three solved years.
- With enhanced credits, use `prem_joint_stall_tol = 1e-4` and `outer_tol = 5e-4`. Its `checks_pass` will then be FALSE beside a price jump.
- At most two R runs at once. A full-response run takes 2 to 5 minutes.

## State of the repo

Branch `breadth-drafts`, not pushed. `choice_model/breadth/05_generic_public_option.R` is a draft: its three fixed-offer rows ran, its employer-response rows didn't, and it lacks the slow response. The CHOICE, buy-in and mandate drafts use the full response, so the same fix applies to their employer numbers. MediKids holds offers fixed. No public option score is citable. `swarm_review/` is Mike's and stays uncommitted.
