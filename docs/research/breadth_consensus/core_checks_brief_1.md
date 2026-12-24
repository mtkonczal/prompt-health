# Review brief: RAND credit rule, and why the mandate barely moves premiums

December 23, 2026. Diagnosis on locked v0.3.15, not scores. Attack the conclusions, not only the code.

## 1. RAND credit rule (agreed plan, step 3)

Script `choice_model/diagnosis/rand_credit_rule.R`, results `results/diagnosis/rand_credit_rule.csv` and `rand_credit_rule_by_income.csv`. CHOICE design, employer offers fixed.

| Credits tied to | rho | lambda | Insured (M) | Credits ($B) |
|---|---:|---:|---:|---:|
| Private silver | 0 | 0.25 | +3.0 | -5.4 |
| Public plan | 0 | 0.25 | -0.9 | -41.0 |
| Public plan | 0.25 | 0.25 | -0.6 | -41.3 |
| Public plan | 0 | 0.05 | +0.1 | -38.0 |
| Public plan | 1 | 0.25 | +1.6 | -43.2 |

RAND (RR3153, 2022, exchange options with credits tied to the public plan): +1.2M with public rates at 79% of private, +0.1M at 93%.

My hypothesis, written before the run: if coverage still falls at rho 1 and lambda 0.05, plan choice isn't the cause and smaller credits are. **Coverage didn't fall in either, so that is rejected.**

Proposed conclusion: the sign depends on lambda and rho, neither of which has a source. Proposed mechanism, read from `po_compose` and not separately tested: when credits fall and only the public plan stays affordable, a buyer's value is the public plan's value plus (lambda/beta) ln(s0), with s0 = 1/(issuers + 1). Someone whose net price for the public plan hasn't changed is still treated as worse off, and some drop coverage. Lower lambda shrinks that loss. RAND has no such term, but does lower the plan's value in proportion to provider rates.

Proposed action: stop here, as agreed. Report coverage under RAND's credit rule as a range whose sign we can't settle. CHOICE and the generic option use current-law credits, so their headline rows don't use this rule, but the same lambda term is in them.

## 2. Mandate and premiums (core check b)

Script `choice_model/diagnosis/core_checks_ab.R b`, results `results/diagnosis/mandate_pool_cost.csv`. Standard-silver claims per dollar of premium at baseline prices, so age rating is netted out. Premiums and offers held.

| Group | Claims per premium dollar | Against current enrollees |
|---|---:|---:|
| Current enrollees | 0.904 | |
| Net added by the mandate | 0.858 | -5% |
| Net added by enhanced credits | 0.778 | -14% |

Net added premium is $12.7B on a $138.6B base for the mandate and $39.5B for credits. Pooling gives about -0.4% and -3.1%. The solved benchmark changes with offers fixed are -0.2% for the mandate; I haven't matched the credits figure to a fixed-offer solve.

Proposed conclusion: no accounting error found. The mandate barely moves premiums because the people it adds cost nearly as much, for their age, as those already enrolled. **Why** the model adds people that costly is open. Outside estimates of the 2017 repeal had premiums about 10% higher without a mandate (CBO); check that figure before relying on it.

## Questions

1. Is each conclusion supported by what was run? What else would explain it?
2. Is the mechanism in part 1 right? Check `po_compose` in `choice_model/R/28_public_option.R`.
3. Does the net-added measure in part 2 hide gross flows that matter, such as people moving between metal tiers or on and off the exchange?
4. Is the mandate finding a model weakness we must disclose, a reason for a new version, or neither?
