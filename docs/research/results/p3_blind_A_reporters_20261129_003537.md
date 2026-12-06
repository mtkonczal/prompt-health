# p3 blind run A_reporters (20261129_003537)

Protocol: choice_model/output/p3_preregistration.md. Definitions: scope total, band ALL, annual MAGI FPL, unit_set all, convention esi_priority; millions of persons.

## Grade

not graded (bracket or diagnostic run)

## Headline statistics

```
     stat      value
   <char>      <num>
1:      L 2.3654e+01
2:    dUN 1.3452e+01
3:   dMKT 6.4691e+00
4:   dESI 3.7207e+00
5:   dOFF 1.1358e-02
6:   s_UN 5.6873e-01
7:  s_MKT 2.7349e-01
8:  s_ESI 1.5730e-01
9:  s_OFF 4.8019e-04
```

All statistics (band, unit set, convention) are in the CSV: 
p3_blind_A_reporters_20261129_003537.csv

## Log (count gate, hashes, conservation, split, timings)

```
# p3 blind run A_reporters, started 2026-11-29 00:35:37, pid 28603
R: R version 4.4.2 (2024-10-31); RNGkind: Mersenne-Twister/Inversion/Rejection; OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
git HEAD 10418558ddda77d96b951d3d4310efb4375a38c6; branch main; working tree dirty files: 20
protocol file: blob f397e3770e63154ca9643d95b7104138ccff895b, last commit 2b63320b0600d862cbc59b62d92aa644dcd56536
17_switches.R: blob 29b956b2d7b70233d6c7b4a0095a67de8ac029a4, last commit 6fa6043dd3abc11034ed9f94676ffb7564bc5f4e
provenance pins: protocol and 17_switches.R blobs match; choice_model/R clean
spec: run A_reporters, switch A, params s14, shifter_rule base_cell, premium_loop solve, headline FALSE
SHA-256 asec2026_persons_v4.rds = ea0bc39f344e54d1671a3f2b6f5ab62bcc7aac202010240459125ab705de4e01
COUNT GATE (A_reporters): reporters-only included: gated on the headline expansion counts only; reporters-only rows are logged; affected totals and held duals are not gated (they include the added rows)
  n_states                           expected      41.00  got      41.00  ok
  expansion_rows                     expected    7353.00  got    7353.00  ok
  expansion_persons_m                expected      19.24  got      19.24  ok
  other describe() fields (logged, not gated): seed=20261128, reporters_only_rows=3828, reporters_only_persons_m=10.3271, affected_rows=11181, affected_persons_m=29.5714, affected_reporting_medicaid_m=18.2208, affected_adj_medicaid_m=25.5634, held_constant_dual_adults_rows=975, held_constant_dual_adults_m=2.40078
calibrating the base (s14)...
calibrate_baseline: 90.5 s (setup_singles 2.5s, setup_families 86.0s, base_eval 0.2s, holders 0.2s, eo_setup 0.4s, ptc_full 0.3s, total 90.4s)
score_policy: 11.8 s; warnings: none
premium loop: iterations 5, phi_std 1.045273, silver phi 1.049073, csr_load 0.317108; residual outer -5.34e-10, inner (load) 1.05e-10
CONSERVATION (sum of group changes, gate: |residual| < 1e-06 million):
  all                  esi_priority  residual -3.642e-14
  all                  any_source    residual -1.741e-13
  changed_only         esi_priority  residual -3.908e-14
  changed_only         any_source    residual -1.754e-14
  unchanged_spillover  esi_priority  residual -1.124e-13
  unchanged_spillover  any_source    residual -3.331e-14
GATE L > 0: ok
denied (ptc_barred) modeled persons in the scenario state: 0 rows
GATE split: levels and change reproduce the coverage table (|difference| < 1e-06): ok
ALL GATES PASSED; outcomes follow.
HEADLINE STATISTICS (esi_priority, unit_set all, total, band ALL, annual MAGI FPL), millions of persons:
  L (Medicaid loss) 23.6536 | dUN +13.4525 | dMKT +6.4691 | dESI +3.7207 | dOFF +0.0114
  s_UN 0.5687 | s_MKT 0.2735 | s_ESI 0.1573 | s_OFF 0.0005
  held-constant dual adults (ungraded bound): 2.400776 M; s_UN_any = 0.5424
  unit_set changed_only         L 23.6420 | dUN +13.3077 | dMKT +6.4529 | dESI +3.4736 | dOFF +0.4078 | s_UN 0.5629
  unit_set unchanged_spillover  L 0.0116 | dUN +0.1447 | dMKT +0.0162 | dESI +0.2471 | dOFF -0.3964 | s_UN 12.4763
  by band (s_UN, s_MKT, s_ESI; L):
    ALL                s_UN  0.5687  s_MKT  0.2735  s_ESI  0.1573  L  23.6536
    0-50               s_UN  0.9336  s_MKT  0.0418  s_ESI  0.0184  L   4.9153
    50-100             s_UN  0.8026  s_MKT  0.0610  s_ESI  0.1153  L   4.6279
    100-138            s_UN  0.1572  s_MKT  0.6731  s_ESI  0.1643  L   4.4708
    138-200            s_UN  0.2859  s_MKT  0.4962  s_ESI  0.2268  L   3.5618
    200+               s_UN  0.5641  s_MKT  0.1981  s_ESI  0.2557  L   6.0778
    pooled_50_200      s_UN  0.4293  s_MKT  0.3996  s_ESI  0.1640  L  12.6605
    ALL_minus_50_100   s_UN  0.5118  s_MKT  0.3252  s_ESI  0.1675  L  19.0257
MARKETPLACE SPLIT (persons, millions): scenario sub 18.8945 unsub 2.1394 | base sub 12.3485 unsub 2.2164
  dMKT_sub +6.5460, dMKT_unsub -0.0769, sum +6.469065 vs coverage dMKT +6.469065
  denied persons: scenario sub 0.000e+00, unsub 0.0000 | base sub 0.0000, unsub 0.0000 | dMKT_sub_denied +0.0000, dMKT_unsub_denied +0.0000
  net subsidized marketplace for non-denied persons (spillover, reported, not required to be zero): +6.5460; dMKT_unsub / L -0.0033; dMKT_unsub_denied / L +0.0000
GRADE: not graded (bracket or diagnostic run)
premium loop: converged: iterations 5, residual outer -5.34e-10, inner 1.05e-10
TIMINGS: calibrate 90.5 s, score_policy 11.8 s, total 103.8 s (one R process, pid 28603)
```
