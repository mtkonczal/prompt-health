# MediKids Stage 1: headline tables (prereg 2505827, section 6)

Units: persons in millions unless stated; ratios dimensionless; dollars are billions per year, 2026 dollars, deficit-increasing positive. Static 2026, S. 5037 as written, children 0-18.
P is the headline configuration (mBk on, lambda_rel 0.2, as-written credit rule, FMAP proxy P2, endpoint A). ECD OFF is listed first, arm A beside it. The ECD range is a SENSITIVITY range between two shifter treatments (ECD1 uncalibrated, D37a), NOT bounds on the truth.
E0 (mBk off) is the mechanical exit and an UPPER bound on nongroup exit; U (lambda_rel 1) is the column-adding upper arm; M-N and M-D bracket the extrapolation of low-income Medicaid tastes. These are model sensitivities, not CBO-equivalent scores or forecasts.

## 1. Headline rows and beside-values

| Row | P OFF | P A | ECD range (A - OFF) | E0 OFF | E0 A | U OFF | U A | M-N OFF | M-N A | M-D OFF | M-D A | X bound |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Newly eligible modeled persons (M) | 35.46 | 35.46 | 0.00 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 |  |
| dMCD (M), esi_priority | 22.65 | 13.77 | -8.88 | 22.78 | 14.05 | 22.64 | 13.77 | 1.87 | 2.15 | 15.88 | 10.66 |  |
| dMCD (M), any_source | 33.49 | 30.82 | -2.67 | 33.63 | 31.10 | 33.49 | 30.82 | 29.49 | 27.53 | 32.66 | 30.20 |  |
| dESI (M) | -17.59 | -8.74 | 8.85 | -17.58 | -8.73 | -17.59 | -8.74 | 1.57 | 1.36 | -10.87 | -5.69 |  |
| dMKT (M) | -2.14 | -2.12 | 0.02 | -2.25 | -2.31 | -2.14 | -2.12 | -1.62 | -1.66 | -2.14 | -2.12 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| dOFF (M) | -0.47 | -0.43 | 0.04 | -0.52 | -0.54 | -0.47 | -0.43 | -0.15 | -0.16 | -0.42 | -0.38 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| dUN (M) | -2.45 | -2.48 | -0.03 | -2.44 | -2.47 | -2.45 | -2.48 | -1.67 | -1.68 | -2.44 | -2.47 |  |
| d dual (M, cover D) | 10.84 | 17.05 | 6.21 | 10.85 | 17.05 | 10.84 | 17.05 | 27.62 | 25.38 | 16.78 | 19.54 |  |
| Held-constant newly eligible (M; person-file count, outside the modeled persons; source 01_count_gate.txt) | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a |  |
| Model-implied take-up (%), esi_priority | 63.9 | 38.8 | -25.0 | 64.3 | 39.6 | 63.9 | 38.8 | 5.3 | 6.1 | 44.8 | 30.1 |  |
| Model-implied take-up (%), any_source | 94.5 | 86.9 | -7.5 | 94.9 | 87.7 | 94.4 | 86.9 | 83.2 | 77.6 | 92.1 | 85.2 |  |
| CO_priv | 0.89 | 0.82 | -0.07 | 0.89 | 0.82 | 0.89 | 0.82 | 0.11 | 0.22 | 0.85 | 0.77 |  |
| CO_esi (see note: esi_priority convention) | 0.78 | 0.63 | -0.14 | 0.77 | 0.62 | 0.78 | 0.63 | -0.84 | -0.63 | 0.68 | 0.53 |  |
| CO_ng | 0.12 | 0.19 | 0.07 | 0.12 | 0.20 | 0.12 | 0.18 | 0.94 | 0.85 | 0.16 | 0.23 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| CO_elig (RAND-comparable) | 0.58 | 0.29 | -0.29 | 0.58 | 0.29 | 0.58 | 0.29 | -0.05 | -0.05 | 0.36 | 0.19 |  |
| CO_priv, any_source | 0.60 | 0.37 | -0.24 | 0.60 | 0.37 | 0.60 | 0.37 | 0.01 | 0.02 | 0.41 | 0.27 |  |
| CO_ng, any_source | 0.08 | 0.08 | 0.00 | 0.08 | 0.09 | 0.08 | 0.08 | 0.06 | 0.07 | 0.08 | 0.08 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| Switch ratio -(dESI+dMKT+dOFF)/dMCD, Medicaid-only denominator (Urban-comparable candidate) | 0.89 | 0.82 | -0.07 | 0.89 | 0.82 | 0.89 | 0.82 | 0.11 | 0.22 | 0.85 | 0.77 |  |
| Switch ratio, Medicaid incl. duals denominator (dMCD + d dual) (Urban-comparable candidate) | 0.60 | 0.37 | -0.24 | 0.60 | 0.37 | 0.60 | 0.37 | 0.01 | 0.02 | 0.41 | 0.27 |  |
| Total Medicaid/CHIP cost change ($B/yr, 2026 $, deficit-increasing +) | 111.6 | 67.4 | -44.2 | 112.3 | 68.8 | 111.6 | 67.4 | 9.2 | 10.0 | 78.5 | 52.1 |  |
| Federal Medicaid/CHIP cost change, ordinary line (ledger medicaid change_B) ($B) | 67.0 | 40.5 | -26.5 | 67.4 | 41.3 | 67.0 | 40.5 | 5.6 | 6.1 | 47.1 | 31.3 |  |
|   plus: 100% FMAP adjustment, P2, separate-CHIP reading (a) ($B) | 44.3 | 27.0 | -17.4 | 44.6 | 27.5 | 44.3 | 27.0 | 3.7 | 4.2 | 31.1 | 20.9 |  |
|   plus: 100% FMAP adjustment, P2, reading (b) upper bound ($B) | 53.8 | 36.5 | -17.3 | 54.0 | 37.0 | 53.8 | 36.5 | 13.1 | 13.7 | 40.5 | 30.4 |  |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (a) ($B) | 111.4 | 67.5 | -43.9 | 112.0 | 68.8 | 111.3 | 67.4 | 9.2 | 10.3 | 78.2 | 52.2 |  |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (b) ($B) | 120.8 | 77.0 | -43.8 | 121.5 | 78.3 | 120.8 | 77.0 | 18.7 | 19.8 | 87.7 | 61.7 |  |
| State change = total cost change - federal (a) ($B; negative = state saving) | 0.3 | -0.0 | -0.3 | 0.3 | -0.0 | 0.3 | -0.0 | -0.1 | -0.2 | 0.2 | -0.1 |  |
| PTC change, full credit outlay incl. k-variant credit ($B; credit window 400% FPL) | -3.4 | -2.9 | 0.5 | -3.8 | -3.7 | -3.3 | -2.8 | 0.3 | 0.2 | -2.9 | -2.7 |  |
| ESI exclusion offset (JCT-style, full wage pass-through, both directions; ledger ESI revenue term, revenue gain shown negative) ($B) | -34.3 | -20.2 | 14.1 | -34.3 | -20.2 | -34.3 | -20.2 | 8.0 | 7.0 | -23.7 | -13.3 |  |
| Net federal cost, reading (a) = federal (a) + PTC change + ESI offset ($B) | 73.7 | 44.3 | -29.3 | 74.0 | 44.9 | 73.7 | 44.4 | 17.5 | 17.5 | 51.6 | 36.2 |  |
| Net federal cost, reading (b) = federal (b) + PTC change + ESI offset ($B) | 83.1 | 53.8 | -29.3 | 83.4 | 54.4 | 83.1 | 53.9 | 27.0 | 27.0 | 61.1 | 45.7 |  |

Notes: CO_esi follows the esi_priority convention: a child who moves from UN or MKT to cover D (Medicaid with ESI present) is counted as ESI, so a negative CO_esi (as in M-N) is NOT a crowd-out estimate. CO_elig is the RAND-comparable crowd-out measure. Both switch ratios are candidates for comparison with Urban (the first with a Medicaid-only denominator, the second with duals included).

## 2. Sensitivity arms (NOT the bill), ECD OFF: S-U keep PolicyEngine undocumented status; S-L keep the five-year LPR bar; S-F as written with an FPL cap of 400

| Row | P OFF | S-U | S-L | S-F |
|---|---|---|---|---|
| Newly eligible modeled persons (M) | 35.46 | 34.55 | 35.19 | 11.39 |
| dMCD (M), esi_priority | 22.65 | 21.91 | 22.48 | 7.33 |
| dMCD (M), any_source | 33.49 | 32.65 | 33.23 | 10.77 |
| dESI (M) | -17.59 | -17.34 | -17.47 | -4.43 |
| dMKT (M) | -2.14 | -2.14 | -2.12 | -1.25 |
| dOFF (M) | -0.47 | -0.42 | -0.47 | -0.06 |
| dUN (M) | -2.45 | -2.00 | -2.42 | -1.59 |
| d dual (M, cover D) | 10.84 | 10.74 | 10.76 | 3.44 |
| Held-constant newly eligible (M; person-file count, outside the modeled persons; source 01_count_gate.txt) | n/a | n/a | n/a | n/a |
| Model-implied take-up (%), esi_priority | 63.9 | 63.4 | 63.9 | 64.4 |
| Model-implied take-up (%), any_source | 94.5 | 94.5 | 94.4 | 94.6 |
| CO_priv | 0.89 | 0.91 | 0.89 | 0.78 |
| CO_esi (see note: esi_priority convention) | 0.78 | 0.79 | 0.78 | 0.60 |
| CO_ng | 0.12 | 0.12 | 0.11 | 0.18 |
| CO_elig (RAND-comparable) | 0.58 | 0.58 | 0.58 | 0.54 |
| CO_priv, any_source | 0.60 | 0.61 | 0.60 | 0.53 |
| CO_ng, any_source | 0.08 | 0.08 | 0.08 | 0.12 |
| Switch ratio -(dESI+dMKT+dOFF)/dMCD, Medicaid-only denominator (Urban-comparable candidate) | 0.89 | 0.91 | 0.89 | 0.78 |
| Switch ratio, Medicaid incl. duals denominator (dMCD + d dual) (Urban-comparable candidate) | 0.60 | 0.61 | 0.60 | 0.53 |
| Total Medicaid/CHIP cost change ($B/yr, 2026 $, deficit-increasing +) | 111.6 | 107.9 | 110.8 | 36.4 |
| Federal Medicaid/CHIP cost change, ordinary line (ledger medicaid change_B) ($B) | 67.0 | 64.8 | 66.5 | 21.9 |
|   plus: 100% FMAP adjustment, P2, separate-CHIP reading (a) ($B) | 44.3 | 42.9 | 44.0 | 14.3 |
|   plus: 100% FMAP adjustment, P2, reading (b) upper bound ($B) | 53.8 | 52.3 | 53.4 | 23.8 |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (a) ($B) | 111.4 | 107.7 | 110.5 | 36.2 |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (b) ($B) | 120.8 | 117.1 | 120.0 | 45.7 |
| State change = total cost change - federal (a) ($B; negative = state saving) | 0.3 | 0.2 | 0.3 | 0.2 |
| PTC change, full credit outlay incl. k-variant credit ($B; credit window 400% FPL) | -3.4 | -3.3 | -3.4 | -2.0 |
| ESI exclusion offset (JCT-style, full wage pass-through, both directions; ledger ESI revenue term, revenue gain shown negative) ($B) | -34.3 | -33.8 | -34.1 | -7.8 |
| Net federal cost, reading (a) = federal (a) + PTC change + ESI offset ($B) | 73.7 | 70.5 | 73.0 | 26.5 |
| Net federal cost, reading (b) = federal (b) + PTC change + ESI offset ($B) | 83.1 | 80.0 | 82.5 | 35.9 |

## 3. Endpoints (below the line)

B1 = endpoint A (the scored scenario of that column) PLUS a sweep of the children still uninsured in that scenario (the remaining P(UN) mass of eligible children 0-18, moved to Medicaid); FMAP split on that remainder only (newly eligible at 100 percent, previously eligible at the regular FMAP); group-average cost, an upper bound per enrollee; a ~19-year cohort limit, NEVER a 10-year figure.
B2 = ENROLLMENT only, cost NOT estimated: scenario ESI-type newly eligible children (esi_priority, duals included), all counted as enrolled secondary payers (payer-of-last-resort wrap-around; opt-out unresolved), an upper bound. B3 = the model's own ECD1 + ECD2 mass. Note: for newly eligible children B3 equals d dual by construction (base dual is 0).
Scale (printed for scale only): base UN mass of PREVIOUSLY eligible children 1.252 M; base UN mass of NEWLY eligible children 2.560 M; uninsured newly eligible children, FLAG-rule count 2.219 M (previously eligible 2.216 M); uninsured newly eligible children, official count 2.219 M; the two counts are different variables (official = the person file's `uninsured` column, NOW_COV == 2, present in this file and used at R/20_kids_switch.R:185; FLAG rule = no coverage flag set) that give equal totals for newly eligible children here

B1 totals (~19-year cohort limit, NEVER a 10-year figure): dMCD = endpoint-A dMCD of newly eligible children + endpoint-A dMCD of previously eligible children (spillover) + all swept children (newly and previously eligible), so the persons row and the cost rows cover the same population (all eligible children 0-18); total cost = endpoint-A total cost change + sweep cost; federal (P2 split, reading (a)) = endpoint-A federal Medicaid/CHIP cost + sweep federal.

| Arm | sweep, newly eligible (M) | sweep, previously eligible (M) | B1 dMCD = endpoint A + sweep (M) | sweep cost ($B) | B1 total cost = endpoint A + sweep ($B) | sweep federal, P2 split ($B) | B1 federal = endpoint A + sweep ($B) | sweep federal, regular FMAP all ($B) | B2 ESI-type enrolled secondary (M) | B2 dual only (M) | B3 ECD1+ECD2 mass (M) | sweep persons (M) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| P OFF | 0.11 | 1.23 | 24.11 | 6.6 | 118.2 | 4.2 | 115.6 | 4.0 | 12.54 | 10.84 | 10.84 | 1.35 |
| P A | 0.18 | 1.40 | 15.30 | 7.7 | 75.2 | 5.1 | 72.5 | 4.7 | 21.21 | 17.05 | 17.05 | 1.58 |
| E0 OFF | 0.12 | 1.23 | 24.26 | 6.6 | 118.9 | 4.3 | 116.3 | 4.0 | 12.55 | 10.85 | 10.85 | 1.35 |
| E0 A | 0.19 | 1.40 | 15.58 | 7.8 | 76.5 | 5.1 | 73.9 | 4.7 | 21.22 | 17.05 | 17.05 | 1.59 |
| U OFF | 0.11 | 1.23 | 24.11 | 6.6 | 118.2 | 4.2 | 115.6 | 4.0 | 12.54 | 10.84 | 10.84 | 1.35 |
| U A | 0.18 | 1.40 | 15.30 | 7.7 | 75.1 | 5.1 | 72.5 | 4.7 | 21.21 | 17.05 | 17.05 | 1.58 |

### Other members of the HIUs with a newly eligible child (beside the newly eligible children; not the primary population)

| Row | P OFF | P A | A - OFF |
|---|---|---|---|
| dMCD (M) | 0.134 | -0.040 | -0.174 |
| dESI (M) | -1.196 | -0.477 | 0.719 |
| dMKT + dOFF (M) | 0.088 | -0.033 | -0.121 |
| dUN (M) | 0.973 | 0.549 | -0.424 |

## 4. 100% FMAP adjustment grid ($B): proxy by separate-CHIP reading (total cost identical in every cell)

P2 = headline (flipped rows); P1 = adds reporters-only children; P3 = federal takeover of existing state-funded coverage (own line). (a) previously eligible separate-CHIP stays at the CHIP FMAP; (b) adds them at 100 percent, an UPPER bound (program type not in references/).

| Arm | CHIP reading | P1 | P2 | P3 |
|---|---|---|---|---|
| P OFF | a | 51.3 | 44.3 | 44.5 |
| P OFF | b | 60.7 | 53.8 | 53.9 |
| P A | a | 33.8 | 27.0 | 27.1 |
| P A | b | 43.3 | 36.5 | 36.6 |

## 5. Separate lines (never folded into the headline)

### 5a. Credit of children on the family nongroup plan (36B(c)(2)(D); its own PTC line), solved factors ($B/yr)

| Arm | total | revenue part (capped at HIU liability) | outlay part |
|---|---|---|---|
| P OFF | 1.31 | 0.10 | 1.21 |
| P A | 2.20 | 0.28 | 1.92 |
| E0 OFF | not applicable (mBk off) | not applicable (mBk off) | not applicable (mBk off) |
| E0 A | not applicable (mBk off) | not applicable (mBk off) | not applicable (mBk off) |

### 5b. Availability gain/loss HIUs (budget feasibility, a model effect; scenario M-variant availability at factor 1 vs base A0, six nongroup columns; p5_mbk_avail_classify definition)

Counts (P, ECD OFF): gain HIUs 1209 (outside the k-eligible set: 0), loss HIUs 271 (outside: 0), k-eligible HIUs 9040

| Arm | Population (members of the HIUs) | Persons (M) | dMCD (M) | dESI (M) | dMKT + dOFF (M) | dUN (M) |
|---|---|---|---|---|---|---|
| P OFF | gain_children | 4.441 | 2.750 | -1.937 | -0.269 | -0.544 |
| P OFF | gain_adults | 3.972 | 0.000 | -0.210 | 0.065 | 0.145 |
| P OFF | loss_children | 1.156 | 0.753 | -0.302 | -0.193 | -0.258 |
| P OFF | loss_adults | 0.734 | 0.002 | -0.022 | 0.002 | 0.018 |
| P A | gain_children | 4.441 | 1.938 | -1.085 | -0.276 | -0.577 |
| P A | gain_adults | 3.972 | 0.000 | -0.140 | 0.088 | 0.052 |
| P A | loss_children | 1.156 | 0.604 | -0.173 | -0.181 | -0.249 |
| P A | loss_adults | 0.734 | 0.003 | -0.016 | 0.003 | 0.010 |
| E0 OFF | gain_children | 4.441 | 2.753 | -1.936 | -0.273 | -0.543 |
| E0 OFF | gain_adults | 3.972 | 0.000 | -0.210 | 0.064 | 0.145 |
| E0 OFF | loss_children | 1.156 | 0.800 | -0.296 | -0.253 | -0.251 |
| E0 OFF | loss_adults | 0.734 | 0.001 | -0.020 | -0.002 | 0.021 |
| E0 A | gain_children | 4.441 | 1.955 | -1.084 | -0.295 | -0.576 |
| E0 A | gain_adults | 3.972 | 0.000 | -0.138 | 0.085 | 0.052 |
| E0 A | loss_children | 1.156 | 0.668 | -0.166 | -0.261 | -0.241 |
| E0 A | loss_adults | 0.734 | 0.001 | -0.012 | -0.001 | 0.012 |

### 5c. mBk: probability-weighted mean k share by nongroup alternative (P) and the nongroup change, P minus E0

mB 0.064; mS 0.361; mG 0.060; oB 0.149; oS 0.307; oG 0.077

| ECD | (dMKT) P minus E0 (M) | (dOFF) P minus E0 (M) | (dMCD) P minus E0 (M) |
|---|---|---|---|
| OFF | 0.104 | 0.050 | -0.134 |
| A | 0.183 | 0.116 | -0.274 |

### 5d. Batch diagnostic: k-variant cells unavailable at the SOLVED factor (all 9,040 k-eligible HIUs; the losing HIUs among them)

k cells unavailable at BASE premiums (beside the solved-factor count): not saved in the arm objects (only the solved-factor counts were saved), so not shown.

| Arm | k-eligible HIUs | k cells unavailable (all) | loss HIUs (in k) | k cells unavailable (loss HIUs) | loss HIUs (all) |
|---|---|---|---|---|---|
| P OFF | 9040 | 7661 | 271 | 215 | 271 |
| P A | 9040 | 7719 | 271 | 216 | 271 |
| U OFF | 9040 | 7658 | 271 | 215 | 271 |
| M-N OFF | 9040 | 7771 | 271 | 216 | 271 |
| M-D OFF | 9040 | 7719 | 271 | 216 | 271 |

### 5e. dMCD by FPL band, newly eligible children (P)

| ECD | FPL measure | band | persons (M) | dMCD esi_priority | dMCD any_source |
|---|---|---|---|---|---|
| OFF | fpl | 100-138 | 0.171 | 0.132 | 0.134 |
| OFF | fpl | 200+ | 34.626 | 21.970 | 32.761 |
| OFF | fpl | 50-100 | 0.194 | 0.160 | 0.167 |
| OFF | fpl | 138-200 | 0.276 | 0.225 | 0.266 |
| OFF | fpl | 0-50 | 0.190 | 0.163 | 0.165 |
| OFF | fpl | ALL | 35.457 | 22.650 | 33.493 |
| OFF | fpl_cell | 100-138 | 0.522 | 0.327 | 0.382 |
| OFF | fpl_cell | 200+ | 33.771 | 21.323 | 32.016 |
| OFF | fpl_cell | 50-100 | 0.175 | 0.145 | 0.151 |
| OFF | fpl_cell | 138-200 | 0.840 | 0.731 | 0.818 |
| OFF | fpl_cell | 0-50 | 0.148 | 0.124 | 0.126 |
| OFF | fpl_cell | ALL | 35.457 | 22.650 | 33.493 |
| A | fpl | 100-138 | 0.171 | 0.127 | 0.128 |
| A | fpl | 200+ | 34.626 | 13.122 | 30.111 |
| A | fpl | 50-100 | 0.194 | 0.159 | 0.166 |
| A | fpl | 138-200 | 0.276 | 0.203 | 0.255 |
| A | fpl | 0-50 | 0.190 | 0.162 | 0.163 |
| A | fpl | ALL | 35.457 | 13.772 | 30.822 |
| A | fpl_cell | 100-138 | 0.522 | 0.315 | 0.364 |
| A | fpl_cell | 200+ | 33.771 | 12.551 | 29.441 |
| A | fpl_cell | 50-100 | 0.175 | 0.146 | 0.150 |
| A | fpl_cell | 138-200 | 0.840 | 0.636 | 0.743 |
| A | fpl_cell | 0-50 | 0.148 | 0.123 | 0.125 |
| A | fpl_cell | ALL | 35.457 | 13.772 | 30.822 |

Undocumented newly eligible children (P): persons and dMCD (esi_priority)

| ECD | persons (M) | dMCD (M) |
|---|---|---|
| OFF | 0.907 | 0.675 |
| A | 0.907 | 0.578 |

## 6. What is not claimed

Not a CBO-equivalent score, not a forecast; the ECD range is not a bound on the truth; B1 is a cohort limit; the 1,209/271-HIU line is a model effect, not an estimate of the policy; legal readings are the author's reading of the bill text.
