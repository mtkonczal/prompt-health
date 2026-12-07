# Step 2c results (runner step2c_tau_size.R, prereg 30d916c; 1,147 s, exit 0)
Gates before the run: 25 steps, 0 nonzero; ident_legacy, ident_new IDENTICAL; projid PROJECTION IDENTICAL; test_tau_norm ALL PASS.

## Checks: all pass
- Reproduction under S:
  - E1 vs Step 2 A1_v4_s14: 3.7e-13.
  - E3 vs A3_v5notrim_p4: 3.6e-12.
  - MK vs PhaseB_main_dual25 (36 columns): 5.0e-14.
- Base fit, all 13 calibrations: max |log(pred/target)| <= 9.9e-7 (singles cells about 9e-8, family cells about 9.8e-7, tier shares, dual target). g_dual re-solved per spec: -829.8 (S), -842.4 (B), -835.4 (sum0), -839.8 (member).
- Singles base P vs S: B 1.1e-7, sum0 1.9e-8 to 4.2e-8, member 0.
- Untiered family alternatives carrying MKT or OFF members: none, so exact invariance is expected under member.
- Validation member vs memberB (E1): 24 of 24 outputs within tolerance. Worst is offers lost (abs 2.1e-5M vs tol 3.8e-4M).

## R0 by spec (base premium ratio moves with the family normalization)
| base | S | B | sum0 | member |
|---|---:|---:|---:|---:|
| v4_s14 | 1.0348 | 1.0284 | 1.0311 | 1.0427 |
| v4_s14 Phase B | 1.0236 | 1.0216 | 1.0206 | 1.0344 |
| v5_notrim p4 | 1.0437 | 1.0363 | 1.0398 | 1.0513 |

## Change vs S (material = > 0.1M or > $1B)
| | S level | sum0 | member | B |
|---|---:|---:|---:|---:|
| E1 offers lost (M) | 2.73 | +0.60 | +1.11 | +1.19 |
| E1 dESI (M) | -3.51 | -0.54 | -1.19 | -1.04 |
| E1 dUN (M) | -3.44 | +0.03 | -0.03 | +0.28 |
| E1 dPTC ($B) | 50.2 | +2.9 | +4.3 | +4.7 |
| E1 net federal ($B) | 42.7 | +1.4 | +1.4 | +1.8 |
| E3 offers lost (M) | 2.73 | +0.74 | +1.39 | +1.52 |
| E3 dESI (M) | -3.65 | -0.66 | -1.45 | -1.34 |
| E3 dUN (M) | -2.90 | +0.12 | +0.17 | +0.47 |
| E3 dPTC ($B) | 46.5 | +2.9 | +4.2 | +5.0 |
| E3 net federal ($B) | 38.5 | +1.1 | +0.7 | +1.5 |
| MK fed Medicaid ($B) | 40.6 | -1.9 | -2.1 | -3.5 |
| MK net federal ($B) | 40.2 | -1.1 | -1.9 | -2.5 |
| MK dUN (M) | -1.76 | +0.13 | +0.20 | +0.15 |
| MK dESI (M) | -0.25 | +0.07 | +0.05 | +0.01 |
| MK adult 19+ dUN (M) | +0.27 | +0.04 | +0.09 | +0.02 |

## Against the pre-registered ranges (section 4)
- Offers lost:
  - sum0 +0.60 / +0.74: in range (+0.35 to +1.2).
  - member +1.11 / +1.39: E1 in range, E3 above the +1.3 top.
  - B +1.19 / +1.52: in range. B is about 2.0x sum0, as predicted.
  - member is about 1.85x sum0, not "within about 30%" (miss). It is still under the factor-of-two surprise line.
- dESI: all in range.
- dPTC: all in range.
- dUN:
  - B +0.28 / +0.47: above the -0.4 to +0.1 range (miss).
  - sum0 E3 +0.12 and member E3 +0.17: just above +0.1.
- MediKids:
  - Fed Medicaid falls more than the ranges allow: sum0 -1.9 vs +/-1.5, member -2.1 vs +/-1.8, B -3.5 vs +/-2.5 (misses; sign negative).
  - dESI: small, inside the ranges.
  - Adult 19+ uninsured: sum0 +0.04 and member +0.09 in range; B +0.02, below its +0.05 floor.
- Materiality: every ePTC offers, dESI and dPTC output is material under every alternative spec. With E1 dESI at -4.0 to -4.7M against the CBO 60437 anchor of -3.5M, the kappa fit fails without a refit (owner ruling, D71).
