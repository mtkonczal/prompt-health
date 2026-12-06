# MediKids (S. 5037) Phase A Comparison: Old vs. Phase A

Generated: 2026-12-01 21:12:35 | Elapsed: 459.9 s | Base file: `asec2026_persons_v4.rds`
Static CY2026, S. 5037 as written, current-law 2026 PTC schedule, offers OFF. Units: millions of persons (M), billions of 2026 dollars per year ($B, deficit-increasing positive).

Phase A settings: `new_mcd_rule = "anchored_decay"` (anchor `f_138_250`, decay `exp(-0.50 * max(0, fpl - 200) / 100)`), `ledger_age_19_25_ratio = 0.5437` (MEPS `hs_mean` ratio 19-25 / 19-64), `ledger_dual_cost_share = 0.25` (bracket `[0.15, 0.35]`), `ledger_esi_budget_split = TRUE` (OASDI capped at $184,500), `ledger_chip_reading = "state"`.

| Stage | Arm | dUN (M) | dMCD-only (M) | dDual (M) | dESI (M) | Fed MCD ($B) | PTC ($B) | ESI Offset ($B) | On-Bdg ESI ($B) | Off-Bdg ESI ($B) | Net Fed ($B) | On-Bdg Net ($B) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Stage1_0_18 | Old_base_cell | -1.54 | 22.21 | 11.33 | -17.97 | 108.5 | -3.0 | -35.3 | -- | -- | 70.2 | -- |
| Stage1_0_18 | Old_donor_cell | -1.69 | 14.50 | 18.10 | -10.00 | 70.9 | -2.6 | -22.1 | -- | -- | 46.2 | -- |
| Stage1_0_18 | Old_neutral | -1.60 | 1.83 | 27.70 | 1.81 | 9.2 | 0.6 | 8.5 | -- | -- | 18.3 | -- |
| Stage1_0_18 | Old_neutral_dual25 | -1.60 | 1.83 | 27.70 | 1.81 | 47.5 | 0.6 | 8.4 | 5.6 | 2.8 | 56.6 | 53.7 |
| Stage1_0_18 | PhaseA_main_dual25 | -1.88 | 3.75 | 26.73 | 0.64 | 55.7 | -0.7 | 5.2 | 3.7 | 1.5 | 60.1 | 58.7 |
| Stage1_0_18 | PhaseA_dual15 | -1.88 | 3.75 | 26.73 | 0.64 | 42.5 | -0.7 | 5.2 | 3.7 | 1.5 | 46.9 | 45.5 |
| Stage1_0_18 | PhaseA_dual35 | -1.88 | 3.75 | 26.73 | 0.64 | 68.9 | -0.7 | 5.2 | 3.7 | 1.5 | 73.3 | 71.9 |
| Stage1_0_18 | PhaseA_decay025 | -1.92 | 4.33 | 26.41 | 0.26 | 58.2 | -1.2 | 4.0 | 3.0 | 1.0 | 60.9 | 59.9 |
| Stage1_0_18 | PhaseA_decay075 | -1.85 | 3.41 | 26.91 | 0.87 | 54.3 | -0.4 | 5.8 | 4.1 | 1.8 | 59.7 | 57.9 |
| Full_0_25 | Old_base_cell | -4.68 | 34.89 | 11.14 | -21.57 | 215.7 | -7.3 | -45.0 | -- | -- | 163.4 | -- |
| Full_0_25 | Old_base_age1925_only | -4.68 | 34.89 | 11.14 | -21.57 | 171.7 | -7.3 | -44.4 | -29.9 | -14.6 | 119.9 | 134.5 |
| Full_0_25 | Old_donor_cell | -3.56 | 20.18 | 17.88 | -11.66 | 117.7 | -6.4 | -26.6 | -- | -- | 84.7 | -- |
| Full_0_25 | Old_donor_phaseA_ledger | -3.56 | 20.18 | 17.88 | -11.66 | 123.6 | -6.4 | -26.4 | -17.2 | -9.2 | 90.9 | 100.1 |
| Full_0_25 | Old_neutral | -2.96 | 6.68 | 27.53 | 1.01 | 47.5 | -6.6 | 6.4 | -- | -- | 47.3 | -- |
| Full_0_25 | PhaseA_main_dual25 | -4.44 | 11.52 | 26.54 | -1.16 | 91.6 | -7.2 | 0.5 | 1.1 | -0.6 | 85.0 | 85.5 |
| Full_0_25 | PhaseA_dual15 | -4.44 | 11.52 | 26.54 | -1.16 | 78.5 | -7.2 | 0.5 | 1.1 | -0.6 | 71.8 | 72.4 |
| Full_0_25 | PhaseA_dual35 | -4.44 | 11.52 | 26.54 | -1.16 | 104.7 | -7.2 | 0.5 | 1.1 | -0.6 | 98.1 | 98.6 |
