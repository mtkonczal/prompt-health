# D34 ACS age-by-income test: design decisions

December 7, 2026, before any ACS direct-purchase share or count was computed. Follows Reviewer2 ruling 5. The question is whether PROMPT's high-income enrollees, and especially its high-income entrants, are older than observed. Above 400% FPL, age drives the credit per entrant (the $6.34B credit term of the reconciliation). ACS PUMS is the only public source with a joint age-by-income distribution for individually purchased coverage.

**Provenance.** No ACS use in building, fitting, targeting or assessing v4 or d72 (`d34_working_notes/acs_feasibility.md`). ACS is held out.

**Disclosed before registration (model side, `results/aca_ptc_reconciliation/acs_test/model_side.csv`).** On-exchange only, at or above 400% of annual FPL, share aged 50-64 among all ages: enhanced stock 0.386, proportionally allocated entrants 0.485, current-law stock 0.281; decline from enhanced to current law by age: 0-18 36%, 19-34 44%, 35-49 49%, 50-64 64%. The registered analogs (on- plus off-exchange, annual FPL, A2 as the net change by age) and their values at 350% and 450% are listed in the model-analog block below, computed before any ACS value was read.

**Data.** ACS 1-year PUMS person files 2019, 2023, 2024 from Census (`data/raw/acs_pums_<year>_2026-12-07/`, SHA-256 recorded). Weights `PWGTP`; standard errors from the 80 successive-difference replicate weights (`PWGTP1`-`PWGTP80`), variance factor 4/80. Income: `POVPIP` at or above 400 (Census family income over the prior 12 months; 501 = 501% or more). Ages under 65.

**Universe (primary).** Direct purchase only: `HINS2` = 1 and no other coverage (`HINS1`, `HINS3`-`HINS7` = 2). **Bound:** any direct purchase (`HINS2` = 1), including people who also report employer or other coverage. Direct purchase includes off-exchange and non-ACA plans; there is no marketplace flag.

**Model analogs.** A1: the model's enhanced CY2026 stock at or above 400% of annual FPL, on- and off-exchange individual coverage combined, under 65. A2: the model's enhanced minus current-law change in individual coverage (marketplace plus off-exchange alternatives) at or above 400% of annual FPL, by age, because ACS cannot separate on- from off-exchange and some marketplace entrants come from off-exchange plans. A2 uses the net enhanced-minus-current-law change by age, not the proportional entrant allocation (0.485). The marketplace-only figures are reported beside them.

**Model analog values (on- plus off-exchange, annual FPL, under 65):** from a rerun of the committed d72 diagnostic with an off-exchange tabulation (`choice_model/analysis/acs_model_side_offexchange.R`; reproduction guards pass at relative 1e-9).

| Cutoff (annual FPL) | A1: enhanced stock share aged 50-64 (people) | Current-law stock share 50-64 | A2: net change enhanced minus current law, 0-18 / 19-34 / 35-49 / 50-64 (M) | A2: 50-64 share of net change |
|---|---:|---:|---|---:|
| 350% | 0.349 (8.69M) | 0.288 | 0.508 / 0.448 / 0.623 / 1.384 (total 2.963) | 0.467 |
| **400% (primary)** | **0.352 (7.29M)** | 0.277 | 0.450 / 0.355 / 0.531 / 1.270 (total 2.606) | **0.487** |
| 450% | 0.368 (6.09M) | 0.292 | 0.387 / 0.261 / 0.433 / 1.103 (total 2.183) | 0.505 |

Marketplace only at 400%: A1 0.386, A2 0.488. Off-exchange coverage falls under enhanced credits at every age (net -0.36M at 400%), as people move on-exchange.

**Endpoints.**

- **A1, stock age mix.** Share aged 50-64 among under-65 direct purchasers at or above 400% FPL, ACS 2023 and 2024 pooled (both enhanced-credit years). Margin ±5 percentage points. Pass if the 90% interval of (model minus ACS) lies inside the margin, fail if wholly outside, otherwise inconclusive.
- **Price-vintage bias directions.** A1: the model runs at 2026 benchmarks, about 30% above 2023-24; above 400%, higher prices extend positive credits to older people first, so the model is biased *older* than ACS: a fail high is weakened, a pass or fail low is robust. A2: at 2023 prices the observed increase above 400% is more concentrated among older people than it would be at 2026 prices, and 2020-2023 early retirements at 55-64 (unrelated to ARPA) push the same way, so the ACS increase is biased *older*: a pass or fail low is weakened, a fail high is robust.
- **A2, age mix of the increase.** Share aged 50-64 of the increase in under-65 direct purchase at or above 400% FPL, ACS 2019 (400% cliff in force) to ACS 2023 (enhanced credits). Margin ±10 percentage points, wider because the endpoint is a ratio of differences of two survey years. If the ACS increase at or above 400% is not positive at the 90% level, A2 is inconclusive. **Variance:** the 2019 and 2023 samples are independent; for each year compute replicate variances (and the within-year covariance of the 50-64 count with the total) from its own 80 replicates, sum across years for each increase, and apply the delta method to the share. A per-replicate paired calculation is reported only as a cross-check.
- **Sensitivity (no verdict):** A1 and A2 at 350% and 450% cutoffs on both sides (POVPIP uses official Census thresholds and family income; the model uses HHS guidelines and tax-unit MAGI); A2 for 2019 to 2024; A2 on the bound universe (any direct purchase); A2 age-standardized to the 2019 age distribution of the under-65 population at or above 400% FPL (population aging 2019-2023 alone raises the 50-64 share); A1 by year; the bound universe; age bands 0-18, 19-34, 35-49 reported for both endpoints.

**Caveats registered.** Family versus tax-unit income at the 400% line; off-exchange and non-ACA plans in direct purchase; ACS coverage at time of interview versus annual model coverage; 2020-2023 Medicaid continuous enrollment and the pandemic in the A2 window (mostly below 400%); ACS 2019 to 2023 methodology unchanged for health insurance items as far as Census documentation states.

**Outputs.** `results/aca_ptc_reconciliation/acs_test/`; script `choice_model/analysis/acs_age_test.R`, committed before running; results memo in `docs/research/results/`.
