# MediKids Stage 2 (young adults 19-25) and the full bill: results (lead, 2026-11-30; v2 after the reviewer's results and write-up passes)

Governs with `p5_medikids_stage2_prereg.md` (v2, addenda 1-2) and D57-D61.

Batch: `choice_model/analysis/p5_medikids_stage2_batch.R`, rerun from scratch after the roundoff abort fix (addendum 2, commits ff92ae4 and bab763d). The rerun ran 23 runs and passed every check; iterate-once was never adopted. Outputs are `choice_model/output/p5_medikids_stage2_batch_2026-11-30_{stats.csv,runs.csv,.rds,.log}`. There is no Stage 2 tables script; numbers are read from `_stats.csv`.

Exposure: Stage 2 is SOFT for H (pre-registration section 0, one R26 level seen before the pre-registration).

Scope: static calendar year 2026, S. 5037 as written, ECD OFF only (EA not run, pre-registration section 3). Persons in millions; dollars billions per year, 2026 dollars. NOT a CBO-equivalent score, NOT a forecast, NOT a 10-year or fiscal-year number.

## 1. Young adults 19-25: against current law, and the 19-25 provision's own increment

Two quantities, and they must not be confused:
- **Against current law (R26_ON vs base):** the bill as a whole, as it applies to 19-25 year-olds.
- **The 19-25 increment (R26_ON - R19_ON):** what the 19-25 provision adds given the children provision. It partly UNDOES the spillover (section 3), so its uninsured fall is larger than the fall against current law.

| 19-25 year-olds | H | M-D (donor_cell) | M-N (neutral) |
|---|---|---|---|
| **Uninsured vs current law** | **-3.18** | -1.84 | -1.92 |
| Medicaid vs current law | +12.39 | +5.26 | +4.03 |
| On a parent's plan (PAR) vs current law | -4.05 | -1.26 | -0.48 |
| Own employer coverage vs current law | -3.58 | -1.46 | -0.82 |
| Nongroup (marketplace + off) vs current law | -1.57 | -0.71 | -0.80 |
| Uninsured, 19-25 increment (given the children provision) | -3.94 | -2.39 | -1.92 |
| Medicaid, 19-25 increment | +12.35 | +5.23 | +4.01 |
| Take-up among newly eligible 19-25 (all base states; 16.90M modeled, 3.82M held) | 72.4% | 30.4% | 23.1% |
| CO_priv, newly eligible (PAR part / own-ESI part / nongroup) | 0.68 (0.24 / 0.31 / 0.14) | 0.55 | 0.53 |
| **Total (= federal) Medicaid cost, increment** | **106.9** | 46.1 | 34.8 |
| PTC change, increment | -4.0 | -3.4 | -3.2 |
| ESI exclusion offset, increment (revenue gain) | -9.6 | -4.6 | -2.2 |
| Net federal, increment | 93.0 | 37.7 | 29.1 |

Federal cost about equals total because the newly eligible are at 100% FMAP. P2 is the headline, and the regular-FMAP line is 64.5B (H). Already-eligible 19-25 year-olds (8.93M) move very little under the cost-sharing exemption: +0.11M Medicaid in H, outside crowd-out.

**Nothing but the Medicaid-taste rule matters.** The other arms all sit within 3% of H:
- the cost-sharing bracket m: M05 107.6, M15 105.6;
- 2% cost sharing (C02): 103.3;
- the pooled cell (POOL): 108.1;
- P_parent fixed at base (PB): 103.6.

The new_mcd_rule moves the increment from 106.9 to 34.8, about threefold. Unlike Stage 1 this is NOT a dual-pricing convention: 19-25 singles have no dual alternative (dual 0 in every arm), so the M-N gap is a genuine difference in assumed Medicaid taste.

**What H implies, and why it is fragile:**
- 4.06M of the 6.05M on a parent's plan (67%) move from PAR to Medicaid, although PAR costs them nothing.
- Own-employer coverage among 19-25 year-olds falls from 5.27M to 1.69M (68%).
- Both follow from base_cell's Medicaid shifter set against the PAR (delta_NDC) and ESI shifters, a contrast the pre-registration flagged as unidentified (design item (i)).

Every H number must appear beside M-D and M-N.

**Per-enrollee cost:**
- The headline prices 19-25 enrollees at the adult_other group average: total $8.55k (73B / 14.2M / 0.60, `LEDGER_A1`). That gives 106.9 / 12.35 = $8.65k.
- The pre-registered per-enrollee sensitivity is NOT available as a 19-25 range. The ledger's `fmap_sensitivity_uniform_*` reprices only the 100% FMAP adjustment, imposes that group's FMAP, and applies it to children too, so its 38.3 / 118.2 are not reported.
- By hand, aca_adult pricing ($11.1k total) would RAISE the increment by about 12.25M x $2.5k = about 31B.
- The pre-registered bias 5 (the group average likely overstates for 19-25 year-olds) is plausible but unverified, and the only sensitivity in hand moves the other way. No age-specific cost is in `references/`.

**Premiums:** the nongroup premium factor rises 1.8 to 2.1% in R26 relative to R19 (1.04 vs 1.02 in H), as young adults leave the pool. The increment includes that premium effect through the PTC line. Under M-N and M-D the two factors are about equal.

**Comparator:** Urban's 73% is take-up among UNINSURED newly eligible (all ages, ACA). The 72.4% above is over ALL newly eligible, so the two are not comparable. The comparable post-hoc figure is in section 4.

## 2. The full bill (children 0-18 plus young adults 19-25), ECD OFF

| All ages | H (+ Stage 1 base_cell) | M-D | M-N |
|---|---|---|---|
| Uninsured | -4.71 | -3.60 | -3.52 |
| Medicaid, any source | +45.92 | +37.86 | +33.40 |
| of which Medicaid-only | +34.78 | +19.99 | +5.90 |
| of which dual (children with employer plan + Medicaid, costed 0) | +11.14 | +17.87 | +27.50 |
| **Federal Medicaid cost, reading (a)** | **215.3** | 116.7 | 43.7 |
| Total (federal + state) Medicaid cost | 215.9 | 117.3 | 43.8 |
| State change (total - federal (a)) | 0.6 | 0.6 | 0.1 |
| PTC change | -6.9 | -5.8 | -2.6 |
| ESI exclusion offset (revenue gain) | -42.5 | -25.1 | +5.8 |
| Net federal, reading (a) | 165.9 | 85.8 | 46.9 |

Reading (b), with previously eligible separate-CHIP children federalized at 100% (an upper bound), adds about 9.2 to 9.3B to federal and net in each column. That figure is carried from Stage 1 and not recomputed in the Stage 2 ledger; under (b) the states save the same amount. **Scale:** CBO's FY2026 federal Medicaid plus CHIP outlay in `LEDGER_A1` is 668B, so the H full bill is about +32%.

The full bill is R26_ON plus the mBk correction, and it reproduces Stage 1 exactly (R19_OFF_mBk = Stage 1 P OFF, 108.8). How to read it:
1. It inherits BOTH taste ranges, about fivefold. The low end is still a floor that holds only if the Stage 1 dual coverage costs nothing: 11.1M children in H, 27.5M in M-N, the low end.
2. It is ECD OFF only. Stage 1 arm A was 42B lower, and any arm-A full bill would be post-hoc arithmetic.
3. The uninsured fall already nets adults becoming uninsured inside self-only alternatives (Stage 1) and the spillover. Per section 4, the spillover changes that line by only about 0.01M.
4. The net leans on a -42.5B ESI offset (H) that includes off-budget payroll tax.
5. Under M-N the offset flips sign, so net exceeds Medicaid cost.
6. It is static CY2026.

## 3. Spillover: the children provision and young adults on a parent's plan

Measured as R19_ON against the sg_par base: R19_OFF holds the 6.05M on-plan rows constant, so the universes differ. In H the children provision alone raises 19-25 uninsured by 0.75M and lowers PAR by 1.13M. M-D gives +0.54M. M-N gives about 0: the children go dual through ECD, which keeps the parent on a family employer alternative. PB gives 0 by construction (P_parent fixed), so PB is a bound, not evidence.

**Mechanism.** P_parent is the probability that the parent HIU chooses a family employer alternative (EF, EPO or ECD). A parent who keeps employer coverage and moves the children to Medicaid (EPO) does not lower it. P_parent falls only when the parent HIU moves to self-only (S/SPO), public coverage, nongroup or uninsured.
- **Partly an artifact.** The on-plan young adult is a separate single HIU, so the parent's choice between a family tier and self-only ignores the value of covering that child. The model also has only single and family employer tiers, with no employee-plus-child or employee-plus-spouse tier (`R/08_family_utility.R:131-138`). Once the minor children leave, a multiperson HIU staying on employer coverage still pays the family contribution, which makes self-only cheap. This is the same two-tier mechanism behind the Stage 1 adults who become uninsured. In reality a parent covering a 22-year-old could keep an employee-plus-child tier.
- **Possibly real in part.** Some parents would drop the family plan. The model gives no estimate of how many.

Reported as a RANGE, 0 (PB) to +0.75M (H). The destination split in section 4(c), parents moving to self-only employer coverage, is consistent with the artifact; the model gives no estimate of the real component. The spillover sits inside the full bill's uninsured line but changes it by only about 0.01M (section 4).

## 4. Post-hoc (not pre-registered)

Source: programmer-a, `p5_medikids_stage2_posthoc.md` and `analysis/p5_medikids_stage2_posthoc.R` (commit d4fd0b4). Only base B_H and the R26_ON and R19_ON runs for H, M-N and M-D were re-executed, to the batch specification. The recomputed per-person masses equal the batch rds exactly. No code changed.

**(a) Take-up among UNINSURED newly eligible 19-25 (Urban-comparable).** The model has no joint of base state and scenario choice, so this is an apportioned estimate A with bounds.

| | base UN | A | bounds |
|---|---|---|---|
| H | 3.61M | 87% | 70-98% |
| M-D | | 55% | 42-82% |
| M-N | | 52% | 39-80% |

A assumes independence within a person: the uninsured share times dMCD. H's figure is computed on R26 - R19, and in H R19 itself raises uninsured among these people, so part of H's 87% is undoing the spillover. Urban's ACA figure is about 73% (all ages, a calibration output). It lies inside the bounds of all three arms, so the soft comparator does not select an arm.

**(b) Newly eligible 19-25 by FPL band (H, increment).**

| FPL band | persons | base UN | dMCD | dUN |
|---|---|---|---|---|
| 0-138 | 2.32 | 1.15 | +1.61 | -0.98 |
| 138-200 | 2.76 | 0.63 | +1.78 | -0.52 |
| 200-400 | 6.41 | 1.42 | +5.01 | -1.47 |
| 400+ | 5.41 | 0.41 | +3.85 | -0.90 |

The 2.32M below 138% FPL are newly eligible despite the ACA expansion. They are presumably residents of non-expansion states and the immigration-barred; this was not decomposed. Overall, 3.16 Medicaid enrollees per uninsured person covered. The share coming from other coverage rises with income. In H the increment's uninsured fall (3.87M on this population) exceeds base uninsured (3.61M), because R19 itself raises uninsured (the spillover).

**(c) Destination behind the spillover.** This covers 1,608 parent HIUs of the 1,912 on-plan 19-25 rows, R19_ON vs base, as probability mass per HIU.

| | P_parent, base | P_parent, R19_ON | change | to self-only ESI | to uninsured | to Medicaid-only alternatives | to nongroup |
|---|---|---|---|---|---|---|---|
| H | 0.597 | 0.405 | -0.193 | +0.212 | -0.002 | +0.002 | -0.019 |
| M-D | | | -0.131 | +0.154 | | | |
| M-N | | | +0.035 | -0.007 | | | -0.028 |

In H, essentially ALL of the lost family-employer mass goes to SELF-ONLY employer coverage, and almost none to uninsured. This is exactly the artifact described in section 3: the parent keeps employer coverage, drops the family tier because the minor children left for Medicaid, and the model does not see the value of covering the young adult (a separate HIU). This is consistent with the artifact; it does not measure what a parent who valued the adult child would do. The 0 to +0.75M range stands. Programmer-a's reading, that the gap between neutral and base_cell is driven by the newly eligible Medicaid shifter, is a hypothesis: no run isolates the premium channel.

**Consequence for the headline: none for the bill.** Against current law, 19-25 uninsured falls by 3.18M with or without the P_parent channel: PB, the artifact-free run, gives -3.19M. In R26 the young adults who lose PAR are themselves Medicaid-eligible and mostly go to Medicaid. The spillover only shifts how the total is split between the two provisions: the increment is -3.94M in H vs -3.20M in PB. Cost behaves the same way (increment 106.9 in H vs 103.6 in PB).

## 5. Admitted biases

**From the pre-registration (section 6):**
1. Employer saving zero when an adult child leaves PAR.
2. P_parent not re-iterated with the premium loop.
3. Married 19-25 family members keep 2% cost sharing (2.84M).
4. 1.398M + 0.176M held constant.
5. Per-enrollee cost: the direction is now ambiguous (section 1).
6. No young-adult comparator from CBO.
7. Soft exposure.

**Added:**

0. The main one: the base_cell Medicaid taste is extrapolated to young adults at 200 to 400+% FPL (11.8M of the 16.9M newly eligible are above 200%, and 5.41M are above 400%).

8. The spillover is partly an artifact of treating the adult child as a separate HIU.
9. ECD OFF only.
10. The ESI offset includes off-budget payroll tax.
11. Singles have no dual alternative, so a 19-25 year-old with their own employer coverage cannot add Medicaid as a wraparound. They either drop employer coverage or forgo Medicaid.
12. The model has only single and family employer tiers (no employee-plus-one), which drives both the spillover and the Stage 1 adults becoming uninsured.

## 6. Reviewer log

Results pass (Opus reviewer, 2026-11-30). It verified the identities:
- the increment equals delta_R26 - delta_R19;
- each block conserves persons within 1e-4;
- flows sum to the on-plan weight;
- the ledger net reconciles;
- the full bill equals R26 plus the mBk correction;
- the cross-batch match to Stage 1 E0 OFF and P OFF holds;
- counts and take-up check out;
- the FMAP adjustment equals 12.25M x ($8.55k - $5.13k).

Its blocking items are applied in this draft:
- the uninsured figure is stated against current law (-3.18M) and the increment (-3.94M) is labeled;
- the per-enrollee "sensitivity" is not reported, and its direction is stated.

The should-fix items are applied too: the spillover is measured against the sg_par base, PB is a bound by construction, the premium factors are discussed, and the Urban comparability is stated. Post-hoc items in section 4.

Write-up review of v1 (2026-11-30): APPROVE WITH CHANGES. All nine items are applied in v2:
- the bill's uninsured effect is the same with or without the P_parent channel (PB);
- the spillover wording is cut back to 'consistent with the artifact';
- dual coverage at the low end;
- the post-hoc take-up caveats;
- rounding;
- the full bill shows federal, reading (b), state, any-source and dual;
- the 668B scale;
- the main base_cell bias and the missing dual alternative for singles;
- the 0-138% FPL group.
