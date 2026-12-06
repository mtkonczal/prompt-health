# MediKids (S. 5037) Phase B Comparison: Old vs. Phase A vs. Phase B

Generated: 2026-12-02 07:25:50 | Elapsed: 578.6 s | Base file: `asec2026_persons_v4.rds`
Solved Phase B ECD dual hassle shifter: `g_dual = -829.8` $/dual child (Stage 1) / `-829.8` $/dual child (Full Bill) targeting 1.51M CPS-reported dual children.
EE+1 ratios used (cm_params defaults since Wave 4, MEPS-IC 2025): contribution 0.653, premium 0.681 of family.
Phase B settings: `esi_ee1_tier = TRUE` (MEPS-IC EE+1 tier), `ecd_cal_mode = "target"` (`1.51M` CPS dual target), plus Phase A (`anchored_decay`, `ledger_age_19_25_ratio = 0.5437`, `dual_cost_share = 0.25`, on-/off-budget ESI split, state CHIP).

| Stage | Arm | dUN (M) | dMCD-only (M) | dDual (M) | dESI (M) | Fed MCD ($B) | PTC ($B) | ESI Offset ($B) | On-Bdg ESI ($B) | Off-Bdg ESI ($B) | Net Fed ($B) | On-Bdg Net ($B) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Stage1_0_18 | Old_base_cell | -1.54 | 22.21 | 11.33 | -17.97 | 108.5 | -3.0 | -35.3 | -- | -- | 70.2 | -- |
| Stage1_0_18 | Old_donor_cell | -1.69 | 14.50 | 18.10 | -10.00 | 70.9 | -2.6 | -22.1 | -- | -- | 46.2 | -- |
| Stage1_0_18 | Old_neutral | -1.60 | 1.83 | 27.70 | 1.81 | 9.2 | 0.6 | 8.5 | -- | -- | 18.3 | -- |
| Stage1_0_18 | PhaseA_main_dual25 | -1.88 | 3.75 | 26.73 | 0.64 | 55.7 | -0.7 | 5.2 | 3.7 | 1.5 | 60.1 | 58.7 |
| Stage1_0_18 | PhaseA_main_rerun_dual25 | -1.88 | 3.75 | 26.73 | 0.64 | 55.7 | -0.7 | 5.2 | 3.7 | 1.5 | 60.1 | 58.7 |
| Stage1_0_18 | PhaseB_EE1_only | -2.03 | 3.79 | 26.69 | 0.71 | 55.9 | -1.0 | 2.7 | 1.9 | 0.7 | 57.6 | 56.8 |
| Stage1_0_18 | PhaseB_main_dual25 | -1.76 | 4.32 | 12.26 | -0.25 | 40.6 | -0.8 | 0.3 | 0.5 | -0.1 | 40.2 | 40.3 |
| Stage1_0_18 | PhaseB_dual15 | -1.76 | 4.32 | 12.26 | -0.25 | 34.6 | -0.8 | 0.3 | 0.5 | -0.1 | 34.1 | 34.3 |
| Stage1_0_18 | PhaseB_dual35 | -1.76 | 4.32 | 12.26 | -0.25 | 46.6 | -0.8 | 0.3 | 0.5 | -0.1 | 46.2 | 46.3 |
| Stage1_0_18 | PhaseB_donor_dual25 | -1.69 | 14.80 | 6.65 | -10.63 | 84.9 | -3.1 | -22.6 | -14.9 | -7.7 | 59.2 | 66.9 |
| Stage1_0_18 | PhaseB_perm_offers | -1.41 | 4.92 | 12.27 | -0.23 | 43.6 | -3.6 | 0.3 | 0.5 | -0.2 | 40.3 | 40.4 |
| Full_0_25 | Old_base_cell | -4.68 | 34.89 | 11.14 | -21.57 | 215.7 | -7.3 | -45.0 | -- | -- | 163.4 | -- |
| Full_0_25 | Old_donor_cell | -3.56 | 20.18 | 17.88 | -11.66 | 117.7 | -6.4 | -26.6 | -- | -- | 84.7 | -- |
| Full_0_25 | Old_neutral | -2.96 | 6.68 | 27.53 | 1.01 | 47.5 | -6.6 | 6.4 | -- | -- | 47.3 | -- |
| Full_0_25 | PhaseA_main_dual25 | -4.44 | 11.52 | 26.54 | -1.16 | 91.6 | -7.2 | 0.5 | 1.1 | -0.6 | 85.0 | 85.5 |
| Full_0_25 | PhaseB_main_dual25 | -4.23 | 12.18 | 12.15 | -1.96 | 77.1 | -8.1 | -4.0 | -1.9 | -2.1 | 65.0 | 67.1 |
| Full_0_25 | PhaseB_dual15 | -4.23 | 12.18 | 12.15 | -1.96 | 71.1 | -8.1 | -4.0 | -1.9 | -2.1 | 59.0 | 61.1 |
| Full_0_25 | PhaseB_dual35 | -4.23 | 12.18 | 12.15 | -1.96 | 83.1 | -8.1 | -4.0 | -1.9 | -2.1 | 71.0 | 73.1 |
| Full_0_25 | PhaseB_donor_dual25 | -3.53 | 20.32 | 6.54 | -12.12 | 110.4 | -7.7 | -26.5 | -17.2 | -9.3 | 76.2 | 85.6 |

Age-band coverage changes (M persons, modeled, esi_priority; base = each arm's own calibrated baseline; 19+ = 19-64):

| Stage | Arm | dUN 0-18 | dUN 19-25 | dUN 26-64 | dUN 19+ | dESI 19+ | dMCD 19+ | dMKT 19+ |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Stage1_0_18 | PhaseA_main_rerun_dual25 | -2.12 | 0.00 | 0.24 | 0.24 | 0.07 | 0.03 | -0.15 |
| Stage1_0_18 | PhaseB_EE1_only | -2.24 | 0.00 | 0.21 | 0.21 | 0.11 | 0.03 | -0.15 |
| Stage1_0_18 | PhaseB_main_dual25 | -2.03 | 0.01 | 0.26 | 0.27 | -0.01 | 0.03 | -0.11 |
| Stage1_0_18 | PhaseB_dual15 | -2.03 | 0.01 | 0.26 | 0.27 | -0.01 | 0.03 | -0.11 |
| Stage1_0_18 | PhaseB_dual35 | -2.03 | 0.01 | 0.26 | 0.27 | -0.01 | 0.03 | -0.11 |
| Stage1_0_18 | PhaseB_donor_dual25 | -2.52 | 0.01 | 0.82 | 0.83 | -0.77 | 0.03 | 0.04 |
| Stage1_0_18 | PhaseB_perm_offers | -1.94 | 0.00 | 0.52 | 0.53 | -0.04 | 0.03 | -0.21 |
| Full_0_25 | PhaseB_main_dual25 | -1.95 | -2.81 | 0.53 | -2.29 | -1.70 | 7.22 | -1.43 |
| Full_0_25 | PhaseB_dual15 | -1.95 | -2.81 | 0.53 | -2.29 | -1.70 | 7.22 | -1.43 |
| Full_0_25 | PhaseB_dual35 | -1.95 | -2.81 | 0.53 | -2.29 | -1.70 | 7.22 | -1.43 |
| Full_0_25 | PhaseB_donor_dual25 | -2.53 | -1.85 | 0.84 | -1.01 | -2.16 | 5.08 | -0.56 |
