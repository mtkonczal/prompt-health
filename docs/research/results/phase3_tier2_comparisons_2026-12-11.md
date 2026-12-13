# Phase 3 Tier 2 comparisons and the 2025 Marketplace gap

December 11, 2026. This memo is evidence for the owner's Phase 3 ruling and is not a ruling. The D80 Tier 2 record under the locked D82a config, Addendum 1 corrected, is unchanged. No parameter, band, config or status of record changed. Preregistrations are in `533117c`, the code in `7075403` and `1a37e01`.

## Summary

| Graded Tier 2 metric | D80 band | v0.2 locked (D82a) | v0.2 Option A | v0.1.10 d72 |
|---|---|---|---|---|
| Individual market, 2025→2026 | [−22, −10] | −26.48 fail | −26.11 fail | −26.73 fail |
| Marketplace >400% FPL | [−55, −35] | −31.42 fail | −30.31 fail | **−46.13 pass** |
| Marketplace 250–400% FPL, silver loading | [8, 14] | +52.35 fail | +50.62 fail | +56.31 fail |
| Gross silver premium (mechanical, 11.4 ± 3) | [8.4, 14.4] | +10.64 | +10.76 | +8.62 |
| Metal signs, silver loading | 3 of 3 | 2 of 3 | 2 of 3 | 2 of 3 |

The D82a amendment did not change real-world performance. On the individual market, the archived v0.1.10 model does as badly as v0.2. Above 400% FPL it hits the band where v0.2 misses by 3.6 pp. No model passes all three graded magnitudes.

## Run record

| Run | Output | Check |
|---|---|---|
| Gates with `test_scenario_projected_bench` | `choice_model/output/gates-addendum1b-20261211` | 39 of 39 steps exit 0 |
| v0.2 default path after the code change | `tier2-default-check-20261211` | `backcast_1`, `backcast_2`, scorecard byte-identical to the Addendum 1 CSVs |
| Option A | `tier2-option-a` | Differing fields exactly the six preregistered ones, in both parameter builds |
| v0.2 locked first stage and person-level output | `tier2-locked-firststage-20261211`, `tier2-locked-personlevel-20261211` | `backcast_1` byte-identical. The person-level run was stopped by hand in Backcast 2, after Backcast 1 was written, because it ran past 10 minutes under memory pressure. Backcast 2 had already reproduced exactly in the default check. |
| v0.1.10 smoke, b1, b2 | `v0110-smoke`, `v0110-b1`, `v0110-b2` (`-20261211`) | Calibration feasible on the 2025 file. Statutory and enhanced schedules `identical()` across the two code bases. 2024 guideline size-1 check passed. |
| 2025 Marketplace gap | `mkt-gap-2025-20261211` | Pieces sum to the net gap; remainder 4e-14M |

Curated tables are in `results/validation_v2/option_a_d28c70a/`, `results/validation_v2/v0110_comparison/`, `results/validation_v2/tier2_first_stage_locked.csv` and `results/validation_v2/exploratory/mkt_gap_2025.csv`. v0.1.10 ran from `git archive archive/v0.1.10-d72` extracted to a scratch folder with `data/` linked. The archived code was not edited.

## Option A against the locked vector

Every status is unchanged. Graded moves: individual market +0.37 pp, Marketplace >400% +1.10 pp, silver loading 250–400% −1.72 pp. Unwinding uninsured share +0.11 pp. Baselines: 18.254M against 18.247M (individual market), 16.876M against 16.872M (Marketplace). Under Option A the expiration declines are slightly smaller.

| Expectation | Result |
|---|---|
| 1. No status changes | Met |
| 2. Each graded move at most 3 pp | Met (largest 1.72 pp) |
| 3. Backcast 1 direction not predicted | Option A declines are smaller by 0.4 to 1.1 pp |
| 4. Unwinding uninsured share 0 to 5 pp higher | Met (+0.11 pp) |
| 5. First-stage net-premium changes within 1% | **Missed.** Option A changes are 1.5% to 4.4% smaller. The cohort weights are baseline enrollment, which differs between vectors, and the premium solve differs. The expectation ignored both. |

## v0.1.10 against v0.2

The two models simulate the same 102,180 people, with the same single and family split and the same projected FPL for every person. The common-person metrics therefore equal the full-sample metrics, and universe differences explain none of the gap. The models still differ in utility form (2019 CARA, linear in dollars, against the 2021 form), parameters, wealth handling, ESI contribution mode and calibration code. **No difference is attributed to a single component.**

**Backcast 1 baselines.** v0.1.10 Marketplace is 16.795M against v0.2's 16.872M. Both are about 81% of the 20.80M target. Individual market is 17.957M against 18.247M.

**First stage.** The table shows the mean annual change in the silver net premium, `C[, "mS"]`, for baseline enrollees.

| Cohort | Unit | v0.2 | v0.1.10 | v0.1.10 against v0.2 |
|---|---|---|---|---|
| Individual market | singles | $986 | $1,011 | +2.5% |
| Individual market | families | $2,921 | $3,010 | +3.0% |
| Marketplace >400% | singles | $2,342 | $2,776 | +18.5% |
| Marketplace >400% | families | $6,981 | $7,705 | +10.4% |

Above 400% FPL, v0.1.10's enrollees face a 10% to 19% larger price shock, and its percent decline is 47% larger (−46.1 against −31.4). The larger shock accounts for part of the difference, and a larger response for the rest. This is a comparison of two ratios, not a decomposition.

| Expectation | Result |
|---|---|
| 1. Feasibility about even | Feasible |
| 2. Individual market decline larger than v0.2, fails below the floor | Met in letter. The difference is 0.25 pp, which is not meaningful. Fails. |
| 3. >400% decline larger (low confidence); band not predicted | Larger (−46.1). Inside the band. |
| 4. First-stage changes within 5% | **Missed** above 400% FPL (+10% and +19%). Met for the individual market. |
| 5. Silver loading overshoots the band, 2 of 3 signs | Met (+56.3%, Bronze misses) |
| 6. Neither model passes all three | Met |

**Reading.** The individual-market miss is shared and nearly identical across two models that were fit to completely different targets: CBO aggregates for v0.1.10, local price shocks for v0.2. That points to something common to both, such as the shared 2025 base file, the fixed-offer design, or the D80 band's allowance for removals outside the policy, more than to either fit. The >400% result separates them. The model fit to a large CBO contrast responds more at the cliff. The silver-loading overshoot is shared, which points to the common fixed-point and pass-through structure.

## The 2025 Marketplace gap (exploratory, D74)

This section is not preregistered, and its results are not used to change parameters. Stop rule met: the 3.93M gap is broken down by cause, with no residual.

The baseline calibration matches the model's observed-state Marketplace mass cell by cell. Gross churn within cells nets to zero: 6.06M of observed Marketplace enrollees predicted elsewhere, against 6.06M of others predicted into Marketplace, a net of +0.0005M. **The entire 3.93M is people the CPS labels Marketplace whom the model's observed-choice rules assign to another state.**

| Assigned observed state | Labeled MKT (M) | Net gap contribution (M) | Unit |
|---|---|---|---|
| Medicaid | 1.666 | 1.666 | 1.579 family members, 0.087 singles |
| Employer | 1.311 | 1.176 | 1.063 family, 0.248 single |
| Uninsured | 1.233 | 1.063 | families only |
| Off-exchange | 0.053 | 0.026 | families only |
| **Total** | 4.262 | **3.930** | |

The reviewer's figures are partly confirmed. Among all labeled-Marketplace people, 1.260M also report ESI and 0.691M also report Medicaid (the reviewer said 0.67M). But the reassignment is larger and differs in kind:
- 1.58M family members go to Medicaid, more than the 0.45M modeled family members who report Medicaid. So most of these come from the family alternative matched to the household, not from a Medicaid report.
- 1.23M labeled-Marketplace family members are assigned **uninsured**.

Both family pieces come from how `fm_observed_alt` maps a household onto one family alternative. This run did not trace which households or rules produce them. That would be a new diagnostic and needs its own stop rule.

**Why it matters for Tier 2.** The Backcast 1 percent changes are computed on the 16.87M base. The 3.93M of CPS Marketplace reporters outside it, mostly family members, do not enter the graded numbers. If they would respond differently to expiration, the graded percent changes are biased in an unknown direction. v0.1.10 shares the file and the observed-choice logic at the same scale (16.795M), so this does not separate the two models.

## Not inferred

- No sampling uncertainty was computed. The 3.6 pp v0.2 miss above 400% and v0.1.10's 8.9 pp margin inside the band are point estimates on CPS microdata.
- A v0.1.10 pass does not reinstate v0.1.10 (preregistered).
- These results do not choose between closing Phase 3 and treating the misses as blocking.

## Expiration response by income (exploratory, D74)

This section is not preregistered, and its results are not used to change parameters. Script `choice_model/validation_v2/05_explore_fpl_gradient.R`, table `results/validation_v2/exploratory/fpl_gradient_2025_2026.csv`. The observed side is national CMS OEP plan selections, 2025 to 2026. The nine non-overlapping FPL bands reproduce total consumers in both years. The models' figures are Marketplace enrollment by projected FPL, 2025 base, enhanced against statutory.

| FPL band | Share of OEP 2025 | Share of v0.2 base | OEP selections | v0.2 | v0.1.10 |
|---|---|---|---|---|---|
| <100 | 2.3 | 2.0 | −44.5 | −3.2 | −16.8 |
| 100–150 | 46.6 | 31.8 | −1.8 | −16.8 | −11.6 |
| 150–200 | 18.5 | 23.9 | −5.1 | −40.6 | −27.4 |
| 200–250 | 10.7 | 9.2 | −5.3 | −38.0 | −45.4 |
| 250–300 | 7.3 | 9.1 | −7.5 | −32.3 | −37.4 |
| 300–400 | 7.6 | 9.6 | +7.4 | −21.8 | −33.9 |
| 400–500 | 3.1 | 4.6 | −44.3 | −60.0 | −67.2 |
| >500 | 3.9 | 9.8 | −27.0 | −17.9 | −26.3 |
| 300+ pooled | 14.6 | 24.0 | −12.8 | −27.5 | −41.5 |
| 400+ pooled | 7.0 | 14.4 | −34.7 | −31.4 | −46.1 |
| All known bands | 100 | 100 | −5.8 | −28.1 | −27.9 |

**Caveats.**
- OEP counts selections. It misses non-payment after auto-renewal, which the effectuated figures include (KFF matched Marketplace −11.9%).
- The 300–400% band grew while every other band fell. That is consistent with enrollees reporting income just under the cliff, a margin neither model has, so the 300+ pooled row is the comparison least affected by income re-reporting.
- The <100% band is small and moved for eligibility reasons outside the simulation.
- No 2026 effectuated enrollment by FPL is on disk.

**Bound.** Suppose the whole 7 pp gap between effectuated (−11.9%) and selected (−4.9%) Marketplace enrollment fell only on the 150–300% bands. Those bands would still fall only about 24% to 27%, against v0.2's 32% to 41%. Reweighting v0.2's band changes to the OEP income mix gives about −27%, so the CPS base's composition does not explain the miss.

**Reading (stop rule met).**
- Both models overshoot most at 150–300% FPL, where subsidized enrollees saw the net premium rise from about 0–4% of income to about 4–8%, and where observed selections barely moved.
- The observed response is concentrated at the 400% cliff: it is 6.0 times the all-band rate above 400%, against 1.1 for v0.2 and 1.7 for v0.1.10. Both models spread the response far too evenly across income.
- The largest overshoot is not at the $0-premium margin (100–150%), so the $0-premium hypothesis is not the main driver.
- Overshoot in every band is not supported either: v0.2 undershoots above 500%.
- v0.1.10's pass above 400% comes with a larger overshoot on the 300+ pool (−41.5% against −12.8% observed; v0.2 −27.5%). That is a model more elastic above 200% FPL, not one with a better income gradient.
- The shared problem is that both models turn moderate subsidy reductions into large exits. Observed behavior looks closer to a threshold response: little exit until the whole subsidy disappears.

## Addendum 1 (December 11, 2026): why v0.2 over-responds (exploratory, D74)

Diagnostics on the locked v0.2 Backcast 1, with no parameter or model code changed. Full tables, stop rules and the peer read are in the [mechanisms memo](expiration_mechanisms_2026-12-11.md). Scripts: `choice_model/validation_v2/08_explore_expiration_mechanisms.R` and `09_explore_2026_prices.R`.

| Check | Result | Cause |
|---|---|---|
| Gross premiums frozen at 2025 | Individual market −25.5% (graded run −26.5%) | Premium feedback ruled out |
| Real 2026 benchmarks (+26%) and tier ratios | −25.7%; bronze +9.4%, silver −40.4%, gold −44.5%, against OEP +25.9%, −28.0%, +24.1% | 2026 prices ruled out for the total; partly in for bronze |
| Response per $10/month, singles at 100–400% FPL | 2.7 to 4.7, against 5.7 to 6.9 in the two Tier 1 studies and 0.7 to 1.5 observed | Literature transport ruled in as the source of the level |
| Value of each metal tier over uninsured, without shifters | Negative for about 99% of subsidized singles; uninsured pay about 8% of bills in every state | No structural value of insurance, ruled in |
| Exits by baseline probability and spending | 81% of exits from probability below 0.9; exit rates 22 to 34% across spending quintiles; about 90% go uninsured | No selection on health risk, ruled in |
| Family Medicaid/CHIP mass under expiration | −0.42M | Likely artifact of the all-uninsured family alternative; not fixed |

This sharpens the reading above. The shared problem is not only a smooth response where the data show a threshold. In the model, insurance has no value of its own against health risk, so enrollment rests on calibration constants and price alone moves people. The model also routes the shock to uninsured, while in 2026 people moved from silver to bronze and gold. OEP new consumers fell 12.8% and returning consumers 3.3%, so the gap from the literature is not only about incumbents.
