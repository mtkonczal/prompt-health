# Credit cost at CBO-vintage premium levels on PROMPT v0.1.10: results

December 7, 2026. Protocol: `docs/research/decisions/aca_credit_vintage_decisions.md`; expectations: `docs/research/preregistrations/aca_credit_vintage_expectations.md` (both `d675e9e`). Script committed before running (`623c4bb`): `choice_model/analysis/d34_prem_scale_credit.R`. One thread-pinned R process, five scales at about 1.3 minutes each, exit 0. The scale-1 guard reproduced the reconciliation exactly (4.1535M below-400% entrants, $29.0508B, gross change $48.5505B).

**Bottom line.** Label: **price vintage**. At the central matched scale (0.89), PROMPT's credit per added enrollee below 400% of poverty is 0.983 times CBO's, and the break-even scale is 0.902, inside the supported range of 0.85 to 0.92. The behavioral residual is under 0.01 at every primary scale: almost all of the change is the arithmetic of a lower benchmark. Coverage barely moves. So the below-400% credit-per-person term ($3.31B at scale 1) is not evidence of a model error. It drops out of the D34 list. The below-400% count term (4.15M entrants against CBO's 3.78M) is untouched by price and stays open.

## Registered quantities

| Scale | r (lt400 credit per entrant / $6,196) | Static r | Behavioral residual | lt400 entrants (M) | lt400 credit per entrant | Credit term ($B) |
|---:|---:|---:|---:|---:|---:|---:|
| 1.00 | 1.129 | 1.129 | 0.000 | 4.154 | $6,994 | +3.31 |
| 0.92 | 1.024 | 1.020 | +0.004 | 4.168 | $6,347 | +0.63 |
| 0.89 | 0.983 | 0.979 | +0.004 | 4.186 | $6,094 | −0.43 |
| 0.85 | 0.933 | 0.925 | +0.008 | 4.196 | $5,780 | −1.75 |
| 0.83 (sensitivity) | 0.911 | 0.897 | +0.013 | 4.172 | $5,643 | −2.31 |

Break-even scale s* = 0.902 (within 0.85 to 0.92). 0.85 / phi(0.89) = 0.902. Below-400% entrants move +0.78% from scale 1 to 0.89 (under the 5% composition flag).

## Expectations scored

| Expectation | Result | Verdict |
|---|---|---|
| Label price vintage, s* 0.90 to 0.92 | price vintage, s* 0.902 | Hit |
| r(0.89) 0.96 to 1.00 | 0.983 | Hit |
| r(0.92) 0.99 to 1.03 | 1.024 | Hit |
| r(0.85) 0.90 to 0.94 | 0.933 | Hit |
| Behavioral residual −0.02 to +0.01 at every scale | +0.004, +0.004, +0.008; +0.013 at the 0.83 sensitivity | Hit on primary scales; 0.83 slightly above |
| r(0.83) about 0.89 | 0.911 | Close (over-accounted, as expected) |
| Entrants move under 5% | +0.78% | Hit |

The result was largely fixed before the run (Reviewer2 ruling 14 static arithmetic), so this is a replication on v0.1.10, not an independent test. Secondaries 2 and 3 (fine bands, unit type and age) were conditional on residual excess or a residual above 0.02 and were not triggered. **Not run:** the registered R0-held sensitivity (`spend_scale = s / 1.1253`), and the income-index variant.

## Other outcomes by scale (registered secondary 4)

| Scale | R0 | phi | Offers lost (M) | Insured (M) | Employer (M) | Marketplace (M) | Gross credit change ($B) | Net federal ($B) |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1.00 | 1.035 | 0.949 | 2.62 | +3.39 | −3.50 | +6.66 | 48.55 | 40.79 |
| 0.92 | 1.125 | 0.945 | 2.18 | +3.43 | −3.12 | +6.30 | 42.37 | 35.53 |
| 0.89 | 1.163 | 0.943 | 2.03 | +3.48 | −2.99 | +6.17 | 40.18 | 33.64 |
| 0.85 | 1.218 | 0.941 | 1.85 | +3.46 | −2.84 | +6.00 | 37.53 | 31.35 |
| 0.83 | 1.247 | 0.940 | 1.76 | +3.43 | −2.76 | +5.90 | 36.29 | 30.36 |

R0 rises because claims are not scaled with premiums (as registered); the R0-held arm would address this.

## Post hoc, not registered: net federal cost against CBO

Against CBO 60437's steady-state deficit at 2026 premiums ($32.6B a year, compendium), net federal cost is 1.25 at scale 1, **1.09 at 0.92, 1.03 at 0.89 and 0.96 at 0.85**. The 2026-premium conversion of CBO's figure uses actual premium growth, so it does not remove CBO's lower 2026 level; scaling PROMPT's premiums to that level is the matched comparison. Against September 2025 (61734, $28.4B) the scaled runs give 1.18 to 1.25 at 0.89 to 0.92, but the 0.85 to 0.92 range was derived for the June 2024 vintage only; 61734's premium assumption is not published, so that comparison is not matched. Employer coverage loss falls from 3.50M to 2.99M at 0.89, so the fitted −3.5M employer target is scale-dependent: `kappa` was fitted at 2026 actual premiums against a CBO figure produced at lower premiums.

## Above 400% (not registered; from `cbo_by_scale.csv`, nine-year reading)

Price does not fix the 400%+ pattern; it sharpens it. Entrants fall from 2.51M at scale 1 to 1.98M at 0.89 (CBO 3.85M), while credit per entrant stays 1.6 times CBO's ($4,399 against $2,692; $5,215 at scale 1). Fewer people with bigger credits each is the t8b selection pattern again: only those with a large gap between benchmark and contribution enter.

## What this changes

No parameter, default or fixture. D34: the below-400% credit-per-person term is price vintage. Remaining open: the below-400% count term and the 400%+ credit per entrant. The model's cost at June 2024 premium levels sits near CBO's June 2024 estimate.

Outputs: `results/aca_ptc_reconciliation/credit_vintage/` (`by_scale.csv`, `cbo_by_scale.csv`, `summary.csv`); log `choice_model/output/d34_prem_scale_credit.log` (gitignored).
