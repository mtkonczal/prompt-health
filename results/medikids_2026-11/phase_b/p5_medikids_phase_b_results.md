# MediKids (S. 5037) Phase B Comparison: Old vs. Phase A vs. Phase B

Generated: 2026-12-01 22:30:32 | Elapsed: 387.5 s | Base file: `asec2026_persons_v4.rds`
Solved Phase B ECD dual hassle shifter: `g_dual = -828.5` $/dual child (Stage 1) / `-828.5` $/dual child (Full Bill) targeting 1.51M CPS-reported dual children.
Phase B settings: `esi_ee1_tier = TRUE` (MEPS-IC EE+1 at 0.70 x family), `ecd_cal_mode = "target"` (`1.51M` CPS dual target), plus Phase A (`anchored_decay`, `ledger_age_19_25_ratio = 0.5437`, `dual_cost_share = 0.25`, on-/off-budget ESI split, state CHIP).

| Stage | Arm | dUN (M) | dMCD-only (M) | dDual (M) | dESI (M) | Fed MCD ($B) | PTC ($B) | ESI Offset ($B) | On-Bdg ESI ($B) | Off-Bdg ESI ($B) | Net Fed ($B) | On-Bdg Net ($B) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Stage1_0_18 | Old_base_cell | -1.54 | 22.21 | 11.33 | -17.97 | 108.5 | -3.0 | -35.3 | -- | -- | 70.2 | -- |
| Stage1_0_18 | Old_donor_cell | -1.69 | 14.50 | 18.10 | -10.00 | 70.9 | -2.6 | -22.1 | -- | -- | 46.2 | -- |
| Stage1_0_18 | Old_neutral | -1.60 | 1.83 | 27.70 | 1.81 | 9.2 | 0.6 | 8.5 | -- | -- | 18.3 | -- |
| Stage1_0_18 | PhaseA_main_dual25 | -1.88 | 3.75 | 26.73 | 0.64 | 55.7 | -0.7 | 5.2 | 3.7 | 1.5 | 60.1 | 58.7 |
| Stage1_0_18 | PhaseB_EE1_only | -2.00 | 3.77 | 26.71 | 0.72 | 55.8 | -0.9 | 2.9 | 2.1 | 0.8 | 57.7 | 56.9 |
| Stage1_0_18 | PhaseB_main_dual25 | -1.75 | 4.27 | 12.31 | -0.19 | 40.4 | -0.7 | 0.6 | 0.7 | -0.0 | 40.3 | 40.4 |
| Stage1_0_18 | PhaseB_dual15 | -1.75 | 4.27 | 12.31 | -0.19 | 34.4 | -0.7 | 0.6 | 0.7 | -0.0 | 34.3 | 34.3 |
| Stage1_0_18 | PhaseB_dual35 | -1.75 | 4.27 | 12.31 | -0.19 | 46.5 | -0.7 | 0.6 | 0.7 | -0.0 | 46.4 | 46.4 |
| Stage1_0_18 | PhaseB_donor_dual25 | -1.65 | 14.93 | 6.59 | -10.77 | 85.4 | -3.0 | -22.8 | -15.1 | -7.8 | 59.6 | 67.4 |
| Stage1_0_18 | PhaseB_perm_offers | -1.41 | 4.86 | 12.31 | -0.18 | 43.3 | -3.4 | 0.6 | 0.6 | -0.1 | 40.4 | 40.5 |
| Full_0_25 | Old_base_cell | -4.68 | 34.89 | 11.14 | -21.57 | 215.7 | -7.3 | -45.0 | -- | -- | 163.4 | -- |
| Full_0_25 | Old_donor_cell | -3.56 | 20.18 | 17.88 | -11.66 | 117.7 | -6.4 | -26.6 | -- | -- | 84.7 | -- |
| Full_0_25 | Old_neutral | -2.96 | 6.68 | 27.53 | 1.01 | 47.5 | -6.6 | 6.4 | -- | -- | 47.3 | -- |
| Full_0_25 | PhaseA_main_dual25 | -4.44 | 11.52 | 26.54 | -1.16 | 91.6 | -7.2 | 0.5 | 1.1 | -0.6 | 85.0 | 85.5 |
| Full_0_25 | PhaseB_main_dual25 | -4.24 | 12.11 | 12.20 | -1.89 | 76.8 | -7.9 | -3.7 | -1.7 | -2.0 | 65.2 | 67.2 |
| Full_0_25 | PhaseB_dual15 | -4.24 | 12.11 | 12.20 | -1.89 | 70.8 | -7.9 | -3.7 | -1.7 | -2.0 | 59.2 | 61.2 |
| Full_0_25 | PhaseB_dual35 | -4.24 | 12.11 | 12.20 | -1.89 | 82.8 | -7.9 | -3.7 | -1.7 | -2.0 | 71.2 | 73.2 |
| Full_0_25 | PhaseB_donor_dual25 | -3.50 | 20.46 | 6.48 | -12.26 | 111.0 | -7.5 | -26.8 | -17.4 | -9.4 | 76.7 | 86.1 |
