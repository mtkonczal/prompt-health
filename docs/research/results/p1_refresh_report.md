# Phase 1, task 5: refreshed 2026-2036 projections under Session 14 defaults

Branch `p1-refresh` (from main bc28f2e). Run date 2026-11-28.

## What was run (like-for-like with session 12)

Session 12 outputs: `projection_aligned_s12{a,b,c}.csv` (aligned, 2026-2036 in three chunks, scenarios baseline,
perm_hh, perm_offers, s3385_offers for 2026-2028 and the first three for later years, default alignment MCD,MKT),
`projection_drift_s12.csv` (drift, baseline only, 2026-2036), `projection_drift_s12_pol.csv` (drift, all scenarios,
2028 and 2036 only). Defaults then: beta 1.05e-3, theta 0.027, offer kappa 2.52e-4 / 1.07e-4, silver-only CSR loading,
real plans, no M4 / O4. Session 12 PTC is the own-marketplace-alternatives measure (`ptc_outlay_*`, `d_ptc_nominal_b`).

Refresh, one R process at a time, fast path on, transition layer off (no `--fixprem`):

```
Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_hh,perm_offers,s3385_offers 2026-11-28_s14 --config=choice_model/config/s14.R --fast=1
Rscript choice_model/run_projection.R drift   2026:2036 baseline,perm_hh,perm_offers,s3385_offers 2026-11-28_s14 --config=choice_model/config/s14.R --fast=1
```

Outputs (new, dated; the session 12 files are untouched): `choice_model/output/projection_aligned_2026-11-28_s14.{csv,progress}`
and `projection_drift_2026-11-28_s14.{csv,progress}`. Scenario s3385_offers runs only in 2026-2028 by design (from 2029 it
is current law). Differences from session 12 in scope: the drift refresh runs all four scenarios in every year (session 12
ran policies in drift only for 2028 and 2036).

## (b) Path check: fast_singles / fast_families

Both runs wrote `fast_singles` and `fast_families` for each of the 11 years (22 rows each): **all 1**. The progress logs
show "proj_build path: singles FAST, families FAST" in every year; no FALLBACK line and no `proj_build warning` line in
either log. No fallbacks occurred.

## Runtimes and memory (single R process, another programmer's R running concurrently on the machine)

| | wall | setup_2026 | hom_prepare | proj_build per year | max RSS | peak footprint |
|---|---|---|---|---|---|---|
| aligned 2026-2036, 4 scenarios | 29.3 min | 95.9 s | 8.8 s | 2.4-3.7 s (one 6.3 s) | 4.40 GB | 4.84 GB |
| drift 2026-2036, 4 scenarios | 43.1 min | 207.6 s | 21.3 s | not logged separately | 4.30 GB | 4.13 GB |

Session 12 took about 40 min for the aligned and drift runs together in three workers under memory pressure; this is the
whole refresh in one process (72 min). The year cost is now dominated by the offer scenarios and the premium solves, not
proj_build.

## (a) Comparison with session 12

New / old. Aligned, baseline (levels are millions, under 65; modeled plus held-constant):

| Year | UN | MKT | OFF | MCD | ESI | benchmark factor | align const MCD / MKT ($/yr) |
|---|---|---|---|---|---|---|---|
| 2026 | 27.61 / 27.45 | 15.10 / 14.88 | 3.14 / 3.52 | 69.82 / 69.82 | 162.33 / 162.32 | 1.000 / 1.000 | 0 |
| 2027 | 31.96 / 31.83 | 11.35 / 11.14 | 2.45 / 2.79 | 67.51 / 67.51 | 163.91 / 163.92 | 1.072 / 1.072 | -160 / -171, -607 / -598 |
| 2028 | 33.64 / 33.53 | 10.75 / 10.53 | 2.23 / 2.55 | 65.54 / 65.54 | 164.33 / 164.33 | 1.090 / 1.089 | -284 / -296, -668 / -664 |
| 2030 | 35.52 / 35.49 | 11.54 / 11.32 | 2.23 / 2.49 | 61.67 / 61.67 | 164.58 / 164.57 | 1.061 / 1.060 | -502 / -510, -355 / -379 |
| 2033 | 36.71 / 36.75 | 12.75 / 12.53 | 2.14 / 2.34 | 59.13 / 59.13 | 164.66 / 164.64 | 1.042 / 1.040 | -630 / -634, +57 / +4 |
| 2036 | 38.10 / 38.22 | 13.19 / 12.97 | 1.92 / 2.05 | 57.53 / 57.53 | 164.38 / 164.35 | 1.042 / 1.040 | -709 / -711, +357 / +279 |

Medicaid and (nearly) employer levels match session 12 because the aligned mode pins the Medicaid and marketplace
changes since 2026 to CBO's February 2026 baseline. What moves is the base-year composition: outside marketplace -0.38M
(3.52 to 3.14), marketplace +0.22M, uninsured +0.16M in 2026, carried through every year. Drift (no alignment) shows the same
base shifts: 2036 UN 32.71 / 32.71, MKT 11.74 / 11.66, OFF 1.81 / 1.96, MCD 68.41 / 68.47, benchmark factor 1.075 / 1.070.

Baseline credit outlay, nominal $B, aligned:

| Year | new, `proj_ptc_full` (headline) | new, own-marketplace only | session 12 (own-marketplace only) |
|---|---|---|---|
| 2026 | 100.4 | 89.1 | 88.6 |
| 2027 | 90.3 | 79.9 | 78.4 |
| 2030 | 101.2 | 90.1 | 88.7 |
| 2036 | 143.3 | 128.3 | 126.9 |
| sum 2027-2036 | 1,136 | 1,014 | 999 |

The headline is about 11-12% above the own-marketplace figure in every year (SMk alternatives and offer-dropped states), and the
like-for-like measure moved only 1.5% from session 12 (88.6 to 89.1 in 2026), so the baseline is stable and the PTC measure
change is what drives the headline difference.

Policy effects, aligned, millions of people (insured effect, marketplace, employer, Medicaid, outside) and the credit change:

| | 2026 | 2028 | 2036 |
|---|---|---|---|
| perm_offers (permanent enhanced credits, offer module) insured | +3.41 / +3.41 | +3.40 / +3.42 | +3.86 / +3.91 |
| marketplace | +6.60 / +6.65 | +5.93 / +5.89 | +7.47 / +7.52 |
| employer | -3.50 / -3.51 | -3.01 / -3.08 | -4.09 / -3.98 |
| Medicaid | +0.50 / +0.22 | +0.43 / +0.22 | +0.60 / +0.27 |
| outside | -0.19 / +0.04 | +0.05 / +0.39 | -0.11 / +0.10 |
| benchmark premium change | -4.87% / -3.95% | -8.17% / -7.06% | -7.13% / -6.40% |
| credit change, full / own-mkt only / old | 49.8 / 37.0 / 41.2 | 48.6 / 37.3 / 41.2 | 83.7 / 62.4 / 68.9 |
| perm_hh (permanent enhanced credits, household premium loop, no employer-offer response) insured | +4.45 / +4.47 | +4.55 / +4.61 | +5.29 / +5.35 |
| s3385_offers insured | +4.04 / +4.03 | +4.09 / +4.11 | not run after 2028 |

Sum of the nominal credit change 2027-2036, aligned: perm_offers 632 (full) / 478 (own-marketplace only) vs 529 in session 12;
perm_hh 513 / 443 vs 494. Drift, 2028 and 2036 (compare `projection_drift_s12_pol.csv`): perm_offers insured +3.56 / +3.57 (2028),
+3.74 / +3.80 (2036); employer -3.52 / -3.53 and -3.64 / -3.63; Medicaid +0.47 / +0.19 and +0.46 / +0.23; credit change 55.1 full,
40.9 own-marketplace, 45.3 old (2028) and 79.6, 59.9, 65.6 (2036).

## Explaining the differences (inference from the documented Session 14 changes; no ablation was run)

I did not rerun the refresh with M4, O4 or the D19 refit switched off one at a time, so the attributions below are
mechanism-consistent readings of the README descriptions, not measured decompositions.

- **Total insured and employer effects barely move** (3.41 vs 3.41 in 2026, employer -3.50 vs -3.51). The D19 refit
  (theta 0.027 to 0.030, kappa 2.52e-4 to 2.45e-4) was calibrated to keep these targets, so a stable headline is the
  expected outcome.
- **Outside marketplace -0.38M in the base and the sign flip of the outside change** (+0.04 to -0.19 in 2026; +0.37 to +0.01 in
  2027). O4 (off-exchange dominance) relabels credit-eligible off-exchange observations to marketplace and stops newly
  credit-eligible units from buying off-exchange. The base-year outside count 3.14M is now close to CBO's 3.1M (README, Session 14).
- **Medicaid change +0.22 to +0.50 (perm_offers), +0.08 to +0.36 (perm_hh)**. M4 bars single Medicaid-eligible reporters from
  the credit, so the 3.86M single reporters that used to leak out of Medicaid when credits expand no longer do; the rise in
  the Medicaid change is the size one would expect. Session 15b also documents pub-flagged children moving from ESI to MCD when
  a family leaves its employer plan (+0.47M); that share is part of the new +0.50M.
- **Benchmark response about 1 point more negative** (-3.95% to -4.87% in 2026; about -1 point later). Higher theta makes the
  uninsured alternative costlier, so nongroup risk falls more under the credit; the new 2026 value is still below CBO's
  -7.6%, while 2027+ values (-7.1% to -9.3%) are at or beyond it, the "projection-year benchmark response overshoots" item
  already in the README (Session 15d).
- **Credit change +49.8 vs 41.2 (2026) and the decade sum 632 vs 529**: mostly the PTC measure change (full vs own-marketplace
  only; 49.8 vs 37.0 in 2026, the Session 15 number), partly the Session 14 base. Own-marketplace-only: 37.0 vs 41.2, so the
  like-for-like credit change fell about 10% (M4 removes the leaking Medicaid reporters from the credit pool).
- **Alignment constants** match session 12 closely through 2030; the marketplace constant is larger in later years (+357 vs
  +279 in 2036): the unaligned model undercounts marketplace growth against CBO slightly more than before.

## Flags (implausible or open)

1. **Outside marketplace falls in every year in every policy** (aligned perm_offers: -0.19 in 2026, about 0 in 2028, -0.11 in 2036)
   where CBO has it rising; session 12 had it positive in 2027-2036 (+0.04 to +0.39). This is the already-known miss (README, Session 15b:
   outside loss is price response with no mechanism moving marketplace losers into outside plans), and O4 makes the sign worse.
2. **Decade credit cost is high.** The 2027-2036 sum of the permanent-extension credit change is $632B on the headline measure.
   The README (Session 15) records $598B calendar for the decade, 27-33% above CBO's comparators ($349.8B deficit effect,
   about $434B on a gross-credit proxy); the window and definition of that $598B were not re-derived here, so I am not claiming
   $632B and $598B differ for a reason. The same caution applies: the model's credit per person is high (Session 15b).
3. **Benchmark response beyond CBO's -7.6% from 2027** (-8.2% to -9.3% in some years for perm_hh), as noted in Session 15d.
4. **Medicaid effect of +0.3 to +0.6M** from credit expansion is a documented artifact of pub-flagged children (Session 15b), not
   a behavioral result to quote.
5. The 2026 base is identical in both modes (R0 1.0347 in both logs, modeled plus held under 65: ESI 162.33, MCD 69.82, MKT 15.10, OFF 3.14,
   UN 27.61); the 2026 perm_offers credit change (49.8 full / 37.0 own-marketplace only) reproduces the Session 15 base-year numbers.
6. Not checked: the s3385_offers path for 2027-2028 against an external number; transition layer was off.
