# Medicare Buy-In at 55: results (Wave 4, 2026-12-02)

Pre-registration: `docs/research/preregistrations/mbi_55_prereg.md` (commit `965a49d`, two dated addenda). Code: `choice_model/R/26_medicare_buyin.R`. Runner: `choice_model/analysis/run_medicare_buyin.R` (v2: 888 s, exit 0, 14 cells converged, 2 void). Outputs: `results/medicare_buyin_2026-12/` (v2) and `results/medicare_buyin_2026-12/v1_duplicate_variant_bug/` (v1, superseded). CY2026 static, current-law credits, households only (no employer-offer response), s14 baseline. Millions of persons; $B per year; deficit-increasing positive. Diagnostic numbers, not a publishable score (D34).

## 1. What changed between v1 and v2

v1 offered the same family pattern ("everyone on the buy-in") in up to seven GNL columns. A diagnostic found it after the batch. v2 keeps one variant per distinct coverage pattern, and a unit test now enforces that. Headline cell, v1 vs v2: take-up 5.01 vs 2.53; buy-in premium $10,789 vs $11,513; dUN -2.71 vs -1.76; dESI -1.22 vs -0.54; net federal -$1.3B vs +$3.2B. Every v2 number below is from the corrected code. v1 is kept only as the disclosed error.

## 2. Headline (cell 01: `ffs_medigap`, standalone 55-64 pool, PTC on the buy-in, COBRA/retiree repricing at 50%)

| Item | Value |
|---|---|
| Eligible (modeled, lawful, 55-64) | 34.82M |
| Loaded average cost of all eligible (`P_pop`) | $11,282 |
| Equilibrium buy-in premium (= enrollee loaded cost) | $11,513 (2.0% above `P_pop`; 4 outer steps) |
| Buy-in enrollees | 2.53M |
| ACA benchmark factor vs reference | -4.08% |
| dUN / dESI / dMKT / dOFF | -1.76 / -0.54 / -0.74 / +0.52 |
| of which ages 55-64 (dUN / dESI / dMKT) | -1.19 / -0.15 / -1.16 |
| of which under 55 (dUN / dESI / dMKT) | -0.57 / -0.39 / +0.42 |
| PTC change, total | +$5.38B |
| PTC applied to buy-in premiums | $24.9B |
| PTC change, units with no eligible member (secondary saving) | -$2.70B |
| Federal Medicaid change | -$0.28B |
| ESI exclusion revenue gain | +$1.94B |
| Buy-in receipts = outlays | $29.2B (net 0 by construction) |
| **Net federal** | **+$3.16B** (on-budget +$3.83B) |

## 3. Grid

| Cell | Design | Pool | PTC | Status | P ($) | P / P_pop | Enrollees | dUN | dESI | dphi % | dPTC | Buy-in net | Net fed |
|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 01 | medigap | standalone | on | ok | 11,513 | 1.02 | 2.53 | -1.76 | -0.54 | -4.08 | 5.38 | 0.00 | 3.16 |
| 02 | medigap | standalone | off | VOID | | | | | | | | | |
| 03 | medigap | pooled | on | ok | 11,282 | 1.00 | 2.63 | -1.84 | -0.56 | -4.19 | 5.30 | 0.52 | 3.53 |
| 04 | medigap | pooled | off | ok | 11,282 | 1.00 | 0.35 | -0.28 | -0.12 | -1.42 | -2.05 | 1.32 | -1.31 |
| 05 | MA | standalone | on | ok | 8,159 | 0.78 | 2.04 | -1.32 | -0.20 | +0.14 | 4.44 | 0.00 | 3.73 |
| 06 | MA | standalone | off | VOID | | | | | | | | | |
| 07 | MA | pooled | on | ok | 10,437 | 1.00 | 1.46 | -0.92 | -0.06 | +0.44 | 6.30 | -3.30 | 2.84 |
| 08 | MA | pooled | off | ok | 10,437 | 1.00 | 0.24 | -0.18 | -0.07 | -0.92 | -1.36 | 0.18 | -1.49 |
| 09 | bare FFS | standalone | on | ok | 5,520 | 0.58 | 3.25 | -1.78 | -0.79 | +2.72 | 5.01 | 0.00 | 1.88 |
| 10 | bare FFS | standalone | off | ok | 5,775 | 0.61 | 1.90 | -1.07 | -0.73 | -0.47 | -0.70 | 0.00 | -3.76 |
| 11 | bare FFS | pooled | on | ok | 9,477 | 1.00 | 1.23 | -0.68 | +0.11 | +3.39 | 8.91 | -5.32 | 4.35 |
| 12 | bare FFS | pooled | off | ok | 9,477 | 1.00 | 0.26 | -0.18 | -0.02 | -0.01 | -0.02 | -0.78 | -0.89 |
| 13 | headline, retiree 30% | | | ok | 11,497 | 1.02 | 2.52 | -1.75 | -0.54 | -4.11 | 5.25 | 0.00 | 3.04 |
| 14 | headline, retiree 70% | | | ok | 11,657 | 1.03 | 2.52 | -1.76 | -0.54 | -3.98 | 5.57 | 0.00 | 3.35 |
| 15 | headline, no repricing | | | ok | 11,384 | 1.01 | 2.51 | -1.74 | -0.54 | -4.15 | 5.14 | 0.00 | 2.95 |
| 16 | headline, lambda 0.5 | | | ok | 11,536 | 1.02 | 2.51 | -1.72 | -0.54 | -4.01 | 4.93 | 0.00 | 2.72 |

Void cells (pre-registered rule: void, not rerun). Cell 02: over 30 outer steps the enrollee cost exceeded the premium at every premium tried from $6,881 to $16,306 (AC - P between $3,189 and $14,390). Cell 06: same pattern from $5,400 to $13,396 (AC - P between $671 and $3,994). No fixed point exists in those ranges. That is the signature of an adverse-selection spiral, but my unraveling detector (P above 5 x `P_pop`) did not trip, so the cells stay VOID rather than "unraveled". Pooled cells 04 and 08 show the same selection as a federal loss ($1.3B and $0.2B).

## 4. Graded against the pre-registration (v2)

| # | Expectation | Result | Grade |
|---|---|---|---|
| 1 | `P_pop` $10k-$15k (medigap); bare 8-15% below; MA between | $11,282; bare 16.0% below; MA $10,437 between | Pass, bare just outside |
| 2 | Standalone P 2-12% above `P_pop`; no unraveling | Medigap +2.0%. MA -22%, bare -42% (favorable selection). Medigap and MA without PTC: no fixed point | **Miss** |
| 3 | Take-up 1.0-3.5M; dESI 0 to -0.4M | 2.53M; dESI -0.54M | Take-up pass; dESI miss |
| 4 | COBRA/retiree effect under 0.2M; retiree 30 vs 70% under 0.15M | +0.02M; 0.00M | Pass |
| 5 | phi falls 1-6% | Medigap -4.1%. MA +0.1% to +0.4%, bare +2.7% to +3.4% | Pass for headline; **rises** for MA and bare |
| 6 | PTC change -$1B to -$8B; ESI and Medicaid under $0.5B | PTC +$5.4B; ESI +$1.9B; Medicaid -$0.3B | **Miss** (sign of PTC) |
| 7 | Pooled more take-up than standalone; buy-in cost $0.5B-$5B | Medigap: 2.63 > 2.53, cost $0.5B (pass). MA, bare: pooled take-up lower, buy-in runs a surplus | Partial |
| 8 | PTC off cuts take-up by more than half | Pooled cells yes (2.63 to 0.35; 1.46 to 0.24; 1.23 to 0.26). Bare standalone 3.25 to 1.90 (42%) | Mostly pass |
| 9 | Bare FFS lowest take-up | Bare highest (3.25M) | **Miss** |
| 10 | dUN -0.1 to -0.8M | -1.76M | **Miss** |

## 5. Mechanisms behind the misses

1. **Zero-premium buy-in.** The credit is pegged to the age-rated ACA silver benchmark, but the buy-in premium is community rated across 55-64. For credit-eligible people in their 60s the credit exceeds the buy-in premium, so the buy-in costs them nothing, with an actuarial value near 0.88. In the v1 diagnostic, 0.66M of 1.02M single enrollees paid $0. This is why the uninsured fall so much and why total PTC rises: uninsured people who were not claiming a credit now claim one ($24.9B of credits go to buy-in premiums; units with an eligible member +$8.1B). It is the zero-premium bronze effect with a much richer plan. A bill that pegs the buy-in credit to the buy-in premium (or to a 55-64 benchmark) would score very differently. That is the main design lever.
2. **Selection depends on the design.** With the Plan-G-style wrap, enrollees cost about `P_pop` (slight adverse selection). With uncapped bare FFS or an MA cap with lower premiums, the cheap premium draws the healthy, so the standalone premium falls to 58-78% of `P_pop`, those healthier 55-64 leave the ACA pool, and the ACA benchmark rises. I predicted the variance penalty would deter bare FFS; at rho = 2e-4 the premium gap wins.
3. **No credit, rich plan: no equilibrium.** Without the credit, the medigap and MA standalone pools have no fixed point below $13k-$16k. The pooled versions run a federal loss. This is the classic adverse-selection result for a community-rated plan sold to an older cohort that can stay in ESI.
4. **ESI exits come mostly from families (dESI under 55: -0.39M).** When an older member takes the buy-in, the rest of the family moves from an employer family plan to the marketplace or self-only coverage. No employer-offer response is modeled, so this is household choice only.

## 6. Caveats (flagged, not resolved)

- The buy-in takes the Marketplace taste shifter (`mbi_delta = 0`). That is an assumption, not an estimate.
- Singles see the buy-in as a new alternative in the MKT nest; families see it as a log-sum composite inside existing columns (lambda 0.1; 0.5 moves take-up 0.02M). Different structures, same shifter.
- Dental, vision and other equipment (8% of 55-64 spending) are uncovered under the buy-in but count toward ACA plan cost sharing in this model's ACA designs, an asymmetry against the buy-in.
- No induced utilization from richer coverage; Part A is one benefit period; home health is put in Part A.
- COBRA/retiree repricing is applied without recalibration. It moves the reference ESI count by -0.34M to -1.03M (30% to 70% retiree share) before any buy-in.
- `pooled_65p` here means "premium fixed at the 55-64 population-average cost, selection borne federally". It does not pool with 65+ Medicare costs.
- Static CY2026. No 10-year path, no Trust Fund accounting, no employer offer response.
