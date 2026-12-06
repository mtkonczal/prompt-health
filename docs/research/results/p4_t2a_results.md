# Phase 4 T2a results: wage pass-through ON vs OFF (flat and size_mean)

Run 2026-11-29 on branch p4-t2a, Session 14 config, base file v4, one R process at a time, thread-pinned. Expectations committed first (`p4_t2a_expectations.md`, revised once after the Opus code review and still before any scenario run; decisions and the review in `p4_t2a_decisions.md`). Switch `esi_passthrough` (default FALSE). Nothing refit (D28). OFF = the committed T2b runs of the same mode (`p4_t2b_results.md`); the OFF flat numbers equal Session 14.
Scripts: `analysis/p4_t2b_anchors.R <mode> pt`, `analysis/p4_offer_drop_decomp.R <mode> pt`, `analysis/t3_family_glitch.R` and `analysis/t2_cost_match.R base` with `HISIM_ESI_PASSTHROUGH=1`.
Gates (all run on this branch): `check_defaults_identity` new and legacy (vs aa74f84) IDENTICAL; `check_projection_identity` PROJECTION IDENTICAL; test_params, test_esi_contrib, test_scenario_state, test_switches, test_hom_key, test_homogeneity and the new `test_esi_passthrough` pass. test_params, test_homogeneity and projection identity were run from a scratch tree whose data and references point at the main checkout (the worktree lacks the CBO CSVs and code_releases).

## What the unit tests showed (model property)
The 2019 utility is nearly quasilinear in income: for holders with no credit exposure the LEVEL of WTP for the offer falls by $3.4 against a $5,435 cash gain. For credit-exposed single holders above 400% FPL, dW (enhanced minus current-law WTP) is -1,749 without pass-through, -1,773 cash-only, -1,442 magi-only, -1,468 both. So T2a works through the MAGI (credit and 9.96% affordability) channel, not the income effect.

## 60437 and S.3385 (millions of people; change vs current law)
| | flat OFF | flat ON | size_mean OFF | size_mean ON |
|---|---|---|---|---|
| 60437 offers lost | 2.701 | 2.142 | 2.786 | 2.230 |
| 60437 employer | -3.50 | -2.99 | -3.47 | -2.97 |
| 60437 marketplace | +6.60 | +6.20 | +6.73 | +6.33 |
| 60437 Medicaid | +0.50 | +0.47 | +0.41 | +0.38 |
| 60437 insured | +3.41 | +3.49 | +3.47 | +3.55 |
| 60437 premiums | -4.87% | -5.07% | -5.01% | -5.21% |
| S.3385 offers lost | 1.067 | 0.849 | 1.100 | 0.883 |
| S.3385 employer | -2.10 | -1.91 | -2.05 | -1.86 |
| S.3385 insured | +4.04 | +4.07 | +4.11 | +4.14 |
| R0 | 1.0347 | 1.0347 | 1.0348 | 1.0348 |

## 60437 entrants and cost (model_path, base year)
| | flat OFF | flat ON | size_mean OFF | size_mean ON |
|---|---|---|---|---|
| entrants (M) | 6.61 | 6.21 | 6.74 | 6.34 |
| entrants above 400% FPL, projected (M) | 2.12 | 1.98 | 2.23 | 2.09 |
| entrants below 400% (M) | 4.49 | 4.23 | 4.51 | 4.25 |
| above-400 share of entrants | 32.0% | 31.8% | 33.1% | 33.0% |
| of which offer-loss entrants above 400% (M) | 0.48 | 0.34 | 0.51 | 0.36 |
| total change ($B/yr) | 49.8 | 46.5 | 50.2 | 46.9 |
| cost above / below 400% FPL ($B) | 12.7 / 37.1 | 11.7 / 34.8 | 13.3 / 36.9 | 12.4 / 34.5 |
| average new credit ($) | 6,549 | 6,514 | 6,494 | 6,457 |

## 58313 (mode 1, with permanent offer response)
| | flat OFF | flat ON | size_mean OFF | size_mean ON |
|---|---|---|---|---|
| nongroup (M) | +1.12 | +1.11 | +1.13 | +1.12 |
| uninsured (M) | -0.84 | -0.84 | -0.86 | -0.86 |
| employer (M) | -0.77 | -0.75 | -0.66 | -0.64 |
| Medicaid (M) | +0.48 | +0.48 | +0.39 | +0.38 |
| PTC outlay change ($B/yr) | 10.31 | 10.32 | 9.80 | 9.80 |

## Against the pre-registered expectations
Matched: offers lost DOWN (-21% flat, -20% size_mean; expected -10% to -35%); employer loss smaller in magnitude (-2.99 / -2.97, expected -2.8 to -3.3); marketplace gain smaller (+6.20 / +6.33, expected +6.1 to +6.5); Medicaid about unchanged (-0.03); entrants below 400% down to 4.23 / 4.25 (expected 4.2 to 4.5); cost DOWN -6.6% in both (expected -3% to -10%); R0 unchanged; 58313 within 0.03M and within 1% on cost (expected within 0.05M and 3%); crossing check small (below).
Did NOT match:
- Entrants above 400% FPL fell only to 1.98M (flat) and 2.09M (size_mean), above the expected range 1.4M to 1.9M (flat). The above-400 share of entrants did not move (32.0% to 31.8%): T2a shrinks entrants and cost about proportionally across the income range and does NOT correct the entrant mix toward CBO's 3.4M / 3.5M split. Cost is not concentrated above 400% FPL as expected (-7.3% above, -6.4% below).
- Insured goes UP, not down: +3.41M to +3.49M (flat), +3.47M to +3.55M (size_mean), against an expected -0.1M to -0.3M. Fewer offers dropped means fewer workers who lose ESI and end up uninsured, which outweighs the smaller marketplace gain.
- Average credit per head did not fall (6,549 to 6,514), because the entrants removed are lower-credit offer-loss entrants and the cost reduction comes from head count.
- The effect is nearly the same in size_mean as in flat (offers lost -20% vs -21%), not the larger effect I conjectured for small-firm families.

## Checks and flags
- Medicaid crossing (reviewer item 3; eligibility NOT recomputed): singles 0 weighted persons; expansion-adult members of family HIUs that cross 138% FPL after w: 2,379 (all members of those HIUs 782,534). Well under the 50,000 threshold, so base eligibility is kept; the simplification stands.
- Reporters (reviewer item 3): 2.36M weighted persons have w > 0 and ptc_reporter TRUE, NOT tiny. For those units fpl_proj is the CMS-mapped value and the reporter flag overrides the affordability firewall; w is added to the mapped value for consistency. Nothing was changed; this deserves a look before T2a is adopted (a sensitivity with w = 0 for reporters would separate it).
- Flags carried from the decisions log: employer FICA above the Social Security wage base not modeled (w understated for high earners); state income tax omitted; pe_fed_payroll_mtr_wages assumed to carry no credit phase-in (unverified); MAGI assumed gross of Sec. 125; dependents attributed to offer 1 when both heads are policyholders; fpl_cell and shifter cells not moved; projection years stop if the switch is on; the T1 ledger JCT line must not double count these drops.
- The top-line conclusion for the owner: T2a (as built) lowers offers lost and cost by about a fifth and a sixth, but leaves the above-400 entrant mix and insured effect unchanged or worse against CBO. It is a default-OFF switch; any adoption is an owner-level decision.

## Reviewer-requested additions (C1-C3)
**C1. T1 ledger interaction.** T2a books NO tax revenue anywhere: the wage gain w enters only `magi_proj` (so the PTC line) and the utility's disposable income. The JCT ESI-exclusion line in `18_ledger.R` section (c) is a separate item; there is no double count today. Two flags for the T1 owner: (a) the JCT line uses KFF 2025 dollars (9,325 / 26,993) while T2a uses 2026 dollars (x `esi_prem_growth_2026` = 1.06); harmonize on `esi_prem_growth_2026` when T1 is next touched. (b) The PTC outlay / tax-revenue-reduction split uses base-year tax liability, which does not rise by w in the dropped states, so with T2a ON the revenue-reduction share is slightly understated.

**C2. Size of the wage gain** (`analysis/p4_t2a_w_stats.R`, builds only, no scenario; offers-lost weights from the committed `p4_offer_drop_t2b_<mode>_pt_units_2026-11-29.rds`). Flat mode: mean w over holders with w > 0 is $7,761 for singles and $15,403 for family holders (33.3M single and 49.8M family holders with w > 0). Family-tier share among family holders with w > 0: 63.3% (family-tier mean w $19,835; single-tier $7,761). Per DROPPED holder (weights = 60437 offers lost): mean w $8,566 overall ($5,851 singles, $10,340 families); 59.0% of dropped family holders with w > 0 are family-tier; 71.8% of dropped holders have w > 0 (the rest are non-policyholder offer holders). size_mean: $8,300 overall ($5,871 singles, $9,872 families), family-tier share 59.2%, 72.0% with w > 0.

**C3. Why the singles Medicaid crossing count is exactly 0 (checked in the data).** 3.49M weighted singles (1,203 unweighted) are Medicaid-eligible on the rules and hold an offer, but NONE of them is an observed ESI policyholder (`esi_own`): among the 33.27M singles with w > 0, zero are Medicaid-eligible. Since w is 0 for non-policyholders, no Medicaid-eligible single gets a wage gain, so none can cross 138%. (Why the base file never combines rule-based Medicaid eligibility with own ESI for singles was not investigated; the rows with both are held constant or absent upstream.) The family count is 2,379 expansion-adult members.

**Reporter split of the 2.36M** (persons in units with w > 0 and ptc_reporter TRUE): singles 164,595 (0.5% of single w > 0 holders), family HIUs 2,195,712 (1.9% of family HIUs with w > 0) = 2,360,307. 93% are family HIUs. Sensitivity: `p4_t2a_reporter_sens.md`.
