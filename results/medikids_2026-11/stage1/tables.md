# MediKids Stage 1: headline tables (prereg 2505827, section 6)

Units: persons in millions unless stated; ratios dimensionless; dollars are billions per year, 2026 dollars, deficit-increasing positive. Static 2026, S. 5037 as written, children 0-18.
P is the headline configuration (mBk on, lambda_rel 0.2, as-written credit rule, FMAP proxy P2, endpoint A). ECD OFF is listed first, arm A beside it. The ECD range is a SENSITIVITY range between two shifter treatments (ECD1 uncalibrated, D37a), NOT bounds on the truth.
E0 (mBk off) is the mechanical exit and an UPPER bound on nongroup exit; U (lambda_rel 1) is the column-adding upper arm; M-N and M-D bracket the extrapolation of low-income Medicaid tastes. These are model sensitivities, not CBO-equivalent scores or forecasts.

## 1. Headline rows and beside-values

| Row | P OFF | P A | ECD range (A - OFF) | E0 OFF | E0 A | U OFF | U A | M-N OFF | M-N A | M-D OFF | M-D A | X bound |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Newly eligible modeled persons (M) | 35.46 | 35.46 | 0.00 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 | 35.46 |  |
| dMCD (M), esi_priority | 22.07 | 13.66 | -8.41 | 22.20 | 13.94 | 22.07 | 13.66 | 1.86 | 2.11 | 14.38 | 10.24 |  |
| dMCD (M), any_source | 33.45 | 31.04 | -2.40 | 33.59 | 31.32 | 33.44 | 31.04 | 29.47 | 27.80 | 32.50 | 30.38 |  |
| dESI (M) | -16.99 | -8.63 | 8.37 | -16.98 | -8.61 | -16.99 | -8.63 | 1.57 | 1.38 | -9.36 | -5.27 |  |
| dMKT (M) | -2.15 | -2.11 | 0.03 | -2.24 | -2.30 | -2.15 | -2.11 | -1.62 | -1.66 | -2.15 | -2.11 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| dOFF (M) | -0.46 | -0.43 | 0.04 | -0.52 | -0.54 | -0.46 | -0.43 | -0.14 | -0.15 | -0.42 | -0.37 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| dUN (M) | -2.47 | -2.50 | -0.03 | -2.46 | -2.49 | -2.47 | -2.49 | -1.67 | -1.69 | -2.46 | -2.48 |  |
| d dual (M, cover D) | 11.38 | 17.38 | 6.01 | 11.38 | 17.39 | 11.37 | 17.38 | 27.61 | 25.69 | 18.12 | 20.15 |  |
| Held-constant newly eligible (M; person-file count, outside the modeled persons; source 01_count_gate.txt) | 2.74 | 2.74 | 0.00 | 2.74 | 2.74 | 2.74 | 2.74 | 2.74 | 2.74 | 2.74 | 2.74 |  |
| Model-implied take-up (%), esi_priority | 62.2 | 38.5 | -23.7 | 62.6 | 39.3 | 62.2 | 38.5 | 5.2 | 5.9 | 40.6 | 28.9 |  |
| Model-implied take-up (%), any_source | 94.3 | 87.6 | -6.8 | 94.7 | 88.3 | 94.3 | 87.5 | 83.1 | 78.4 | 91.7 | 85.7 |  |
| CO_priv | 0.89 | 0.82 | -0.07 | 0.89 | 0.82 | 0.89 | 0.82 | 0.10 | 0.20 | 0.83 | 0.76 |  |
| CO_esi (see note: esi_priority convention) | 0.77 | 0.63 | -0.14 | 0.76 | 0.62 | 0.77 | 0.63 | -0.84 | -0.66 | 0.65 | 0.51 |  |
| CO_ng | 0.12 | 0.19 | 0.07 | 0.12 | 0.20 | 0.12 | 0.19 | 0.94 | 0.86 | 0.18 | 0.24 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| CO_elig (RAND-comparable) | 0.56 | 0.29 | -0.28 | 0.56 | 0.29 | 0.56 | 0.29 | -0.05 | -0.05 | 0.31 | 0.18 |  |
| CO_priv, any_source | 0.59 | 0.36 | -0.23 | 0.59 | 0.37 | 0.59 | 0.36 | 0.01 | 0.02 | 0.37 | 0.26 |  |
| CO_ng, any_source | 0.08 | 0.08 | 0.00 | 0.08 | 0.09 | 0.08 | 0.08 | 0.06 | 0.06 | 0.08 | 0.08 | <= 1.009M persons (availability-based; observed-based 0.328M); never without E0 beside |
| Switch ratio -(dESI+dMKT+dOFF)/dMCD, Medicaid-only denominator (Urban-comparable candidate) | 0.89 | 0.82 | -0.07 | 0.89 | 0.82 | 0.89 | 0.82 | 0.10 | 0.20 | 0.83 | 0.76 |  |
| Switch ratio, Medicaid incl. duals denominator (dMCD + d dual) (Urban-comparable candidate) | 0.59 | 0.36 | -0.23 | 0.59 | 0.37 | 0.59 | 0.36 | 0.01 | 0.02 | 0.37 | 0.26 |  |
| Total Medicaid/CHIP cost change ($B/yr, 2026 $, deficit-increasing +) | 108.8 | 66.9 | -41.9 | 109.5 | 68.3 | 108.8 | 66.9 | 9.1 | 9.9 | 71.1 | 50.1 |  |
| Federal Medicaid/CHIP cost change, ordinary line (ledger medicaid change_B) ($B) | 65.3 | 40.2 | -25.1 | 65.7 | 41.0 | 65.3 | 40.2 | 5.5 | 6.0 | 42.7 | 30.1 |  |
|   plus: 100% FMAP adjustment, P2, separate-CHIP reading (a) ($B) | 43.2 | 26.7 | -16.5 | 43.5 | 27.3 | 43.2 | 26.7 | 3.6 | 4.1 | 28.1 | 20.0 |  |
|   plus: 100% FMAP adjustment, P2, reading (b) upper bound ($B) | 52.4 | 36.0 | -16.4 | 52.7 | 36.6 | 52.4 | 36.0 | 12.9 | 13.4 | 37.4 | 29.3 |  |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (a) ($B) | 108.5 | 66.9 | -41.6 | 109.2 | 68.3 | 108.5 | 66.9 | 9.2 | 10.1 | 70.9 | 50.2 |  |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (b) ($B) | 117.8 | 76.2 | -41.5 | 118.4 | 77.6 | 117.7 | 76.2 | 18.4 | 19.4 | 80.1 | 59.5 |  |
| State change = total cost change - federal (a) ($B; negative = state saving) | 0.3 | -0.0 | -0.3 | 0.3 | -0.0 | 0.3 | -0.0 | -0.1 | -0.2 | 0.2 | -0.1 |  |
| PTC change, full credit outlay incl. k-variant credit ($B; credit window 400% FPL) | -3.0 | -2.5 | 0.4 | -3.3 | -3.3 | -3.0 | -2.5 | 0.6 | 0.5 | -2.6 | -2.2 |  |
| ESI exclusion offset (JCT-style, full wage pass-through, both directions; ledger ESI revenue term, revenue gain shown negative) ($B) | -33.3 | -20.0 | 13.3 | -33.3 | -19.9 | -33.3 | -20.0 | 8.0 | 7.1 | -20.8 | -12.3 |  |
| Net federal cost, reading (a) = federal (a) + PTC change + ESI offset ($B) | 72.2 | 44.4 | -27.8 | 72.6 | 45.1 | 72.2 | 44.4 | 17.8 | 17.7 | 47.5 | 35.7 |  |
| Net federal cost, reading (b) = federal (b) + PTC change + ESI offset ($B) | 81.5 | 53.7 | -27.8 | 81.8 | 54.4 | 81.5 | 53.7 | 27.0 | 27.0 | 56.7 | 45.0 |  |

Notes: CO_esi follows the esi_priority convention: a child who moves from UN or MKT to cover D (Medicaid with ESI present) is counted as ESI, so a negative CO_esi (as in M-N) is NOT a crowd-out estimate. CO_elig is the RAND-comparable crowd-out measure. Both switch ratios are candidates for comparison with Urban (the first with a Medicaid-only denominator, the second with duals included).

## 2. Sensitivity arms (NOT the bill), ECD OFF: S-U keep PolicyEngine undocumented status; S-L keep the five-year LPR bar; S-F as written with an FPL cap of 400

| Row | P OFF | S-U | S-L | S-F |
|---|---|---|---|---|
| Newly eligible modeled persons (M) | 35.46 | 34.55 | 35.19 | 11.39 |
| dMCD (M), esi_priority | 22.07 | 21.34 | 21.91 | 7.00 |
| dMCD (M), any_source | 33.45 | 32.60 | 33.19 | 10.76 |
| dESI (M) | -16.99 | -16.75 | -16.87 | -4.07 |
| dMKT (M) | -2.15 | -2.15 | -2.13 | -1.26 |
| dOFF (M) | -0.46 | -0.42 | -0.46 | -0.06 |
| dUN (M) | -2.47 | -2.03 | -2.44 | -1.60 |
| d dual (M, cover D) | 11.38 | 11.27 | 11.28 | 3.76 |
| Held-constant newly eligible (M; person-file count, outside the modeled persons; source 01_count_gate.txt) | 2.74 | n/a | n/a | 1.15 |
| Model-implied take-up (%), esi_priority | 62.2 | 61.8 | 62.2 | 61.5 |
| Model-implied take-up (%), any_source | 94.3 | 94.4 | 94.3 | 94.5 |
| CO_priv | 0.89 | 0.90 | 0.89 | 0.77 |
| CO_esi (see note: esi_priority convention) | 0.77 | 0.78 | 0.77 | 0.58 |
| CO_ng | 0.12 | 0.12 | 0.12 | 0.19 |
| CO_elig (RAND-comparable) | 0.56 | 0.56 | 0.56 | 0.49 |
| CO_priv, any_source | 0.59 | 0.59 | 0.59 | 0.50 |
| CO_ng, any_source | 0.08 | 0.08 | 0.08 | 0.12 |
| Switch ratio -(dESI+dMKT+dOFF)/dMCD, Medicaid-only denominator (Urban-comparable candidate) | 0.89 | 0.90 | 0.89 | 0.77 |
| Switch ratio, Medicaid incl. duals denominator (dMCD + d dual) (Urban-comparable candidate) | 0.59 | 0.59 | 0.59 | 0.50 |
| Total Medicaid/CHIP cost change ($B/yr, 2026 $, deficit-increasing +) | 108.8 | 105.1 | 108.0 | 34.8 |
| Federal Medicaid/CHIP cost change, ordinary line (ledger medicaid change_B) ($B) | 65.3 | 63.1 | 64.8 | 20.9 |
|   plus: 100% FMAP adjustment, P2, separate-CHIP reading (a) ($B) | 43.2 | 41.8 | 42.9 | 13.7 |
|   plus: 100% FMAP adjustment, P2, reading (b) upper bound ($B) | 52.4 | 51.0 | 52.1 | 22.9 |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (a) ($B) | 108.5 | 104.9 | 107.7 | 34.6 |
| Federal Medicaid/CHIP cost = ordinary line + FMAP adjustment, reading (b) ($B) | 117.8 | 114.1 | 117.0 | 43.8 |
| State change = total cost change - federal (a) ($B; negative = state saving) | 0.3 | 0.2 | 0.3 | 0.2 |
| PTC change, full credit outlay incl. k-variant credit ($B; credit window 400% FPL) | -3.0 | -2.9 | -3.0 | -1.8 |
| ESI exclusion offset (JCT-style, full wage pass-through, both directions; ledger ESI revenue term, revenue gain shown negative) ($B) | -33.3 | -32.8 | -33.1 | -7.2 |
| Net federal cost, reading (a) = federal (a) + PTC change + ESI offset ($B) | 72.2 | 69.2 | 71.6 | 25.6 |
| Net federal cost, reading (b) = federal (b) + PTC change + ESI offset ($B) | 81.5 | 78.4 | 80.9 | 34.8 |

## 3. Endpoints (below the line)

B1 = endpoint A (the scored scenario of that column) PLUS a sweep of the children still uninsured in that scenario (the remaining P(UN) mass of eligible children 0-18, moved to Medicaid); FMAP split on that remainder only (newly eligible at 100 percent, previously eligible at the regular FMAP); group-average cost, an upper bound per enrollee; a ~19-year cohort limit, NEVER a 10-year figure.
B2 = ENROLLMENT only, cost NOT estimated: scenario ESI-type newly eligible children (esi_priority, duals included), all counted as enrolled secondary payers (payer-of-last-resort wrap-around; opt-out unresolved), an upper bound. B3 = the model's own ECD1 + ECD2 mass. Note: for newly eligible children B3 equals d dual by construction (base dual is 0).
Scale (printed for scale only): base UN mass of PREVIOUSLY eligible children 1.240 M; base UN mass of NEWLY eligible children 2.578 M; uninsured newly eligible children, FLAG-rule count 2.219 M (previously eligible 2.216 M); uninsured newly eligible children, official count 2.219 M; the two counts are different variables (official = the person file's `uninsured` column, NOW_COV == 2, present in this file and used at R/20_kids_switch.R:185; FLAG rule = no coverage flag set) that give equal totals for newly eligible children here

B1 totals (~19-year cohort limit, NEVER a 10-year figure): dMCD = endpoint-A dMCD of newly eligible children + endpoint-A dMCD of previously eligible children (spillover) + all swept children (newly and previously eligible), so the persons row and the cost rows cover the same population (all eligible children 0-18); total cost = endpoint-A total cost change + sweep cost; federal (P2 split, reading (a)) = endpoint-A federal Medicaid/CHIP cost + sweep federal.

| Arm | sweep, newly eligible (M) | sweep, previously eligible (M) | B1 dMCD = endpoint A + sweep (M) | sweep cost ($B) | B1 total cost = endpoint A + sweep ($B) | sweep federal, P2 split ($B) | B1 federal = endpoint A + sweep ($B) | sweep federal, regular FMAP all ($B) | B2 ESI-type enrolled secondary (M) | B2 dual only (M) | B3 ECD1+ECD2 mass (M) | sweep persons (M) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| P OFF | 0.11 | 1.22 | 23.51 | 6.5 | 115.3 | 4.2 | 112.7 | 4.0 | 13.12 | 11.38 | 11.38 | 1.33 |
| P A | 0.18 | 1.38 | 15.17 | 7.6 | 74.5 | 5.0 | 71.9 | 4.6 | 21.32 | 17.38 | 17.38 | 1.56 |
| E0 OFF | 0.12 | 1.22 | 23.65 | 6.6 | 116.0 | 4.2 | 113.4 | 4.0 | 13.13 | 11.38 | 11.38 | 1.34 |
| E0 A | 0.18 | 1.38 | 15.45 | 7.7 | 75.9 | 5.0 | 73.3 | 4.7 | 21.33 | 17.39 | 17.39 | 1.57 |
| U OFF | 0.11 | 1.22 | 23.51 | 6.5 | 115.3 | 4.2 | 112.7 | 4.0 | 13.12 | 11.37 | 11.37 | 1.33 |
| U A | 0.18 | 1.38 | 15.16 | 7.6 | 74.5 | 5.0 | 71.9 | 4.6 | 21.32 | 17.38 | 17.38 | 1.56 |

### Other members of the HIUs with a newly eligible child (beside the newly eligible children; not the primary population)

| Row | P OFF | P A | A - OFF |
|---|---|---|---|
| dMCD (M) | 0.129 | -0.038 | -0.166 |
| dESI (M) | -1.075 | -0.441 | 0.634 |
| dMKT + dOFF (M) | 0.092 | -0.025 | -0.118 |
| dUN (M) | 0.854 | 0.504 | -0.350 |

## 4. 100% FMAP adjustment grid ($B): proxy by separate-CHIP reading (total cost identical in every cell)

P2 = headline (flipped rows); P1 = adds reporters-only children; P3 = federal takeover of existing state-funded coverage (own line). (a) previously eligible separate-CHIP stays at the CHIP FMAP; (b) adds them at 100 percent, an UPPER bound (program type not in references/).

| Arm | CHIP reading | P1 | P2 | P3 |
|---|---|---|---|---|
| P OFF | a | 50.1 | 43.2 | 43.3 |
| P OFF | b | 59.3 | 52.4 | 52.6 |
| P A | a | 33.5 | 26.7 | 26.9 |
| P A | b | 42.8 | 36.0 | 36.2 |

## 5. Separate lines (never folded into the headline)

### 5a. Credit of children on the family nongroup plan (36B(c)(2)(D); its own PTC line), solved factors ($B/yr)

| Arm | total | revenue part (capped at HIU liability) | outlay part |
|---|---|---|---|
| P OFF | 1.21 | 0.10 | 1.11 |
| P A | 2.18 | 0.27 | 1.91 |
| E0 OFF | not applicable (mBk off) | not applicable (mBk off) | not applicable (mBk off) |
| E0 A | not applicable (mBk off) | not applicable (mBk off) | not applicable (mBk off) |

### 5b. Availability gain/loss HIUs (budget feasibility, a model effect; scenario M-variant availability at factor 1 vs base A0, six nongroup columns; p5_mbk_avail_classify definition)

Counts (P, ECD OFF): gain HIUs 1209 (outside the k-eligible set: 0), loss HIUs 271 (outside: 0), k-eligible HIUs 9040

| Arm | Population (members of the HIUs) | Persons (M) | dMCD (M) | dESI (M) | dMKT + dOFF (M) | dUN (M) |
|---|---|---|---|---|---|---|
| P OFF | gain_children | 4.441 | 2.628 | -1.811 | -0.263 | -0.554 |
| P OFF | gain_adults | 3.972 | 0.000 | -0.183 | 0.066 | 0.117 |
| P OFF | loss_children | 1.156 | 0.742 | -0.289 | -0.196 | -0.257 |
| P OFF | loss_adults | 0.734 | 0.002 | -0.019 | 0.005 | 0.012 |
| P A | gain_children | 4.441 | 1.872 | -1.015 | -0.268 | -0.589 |
| P A | gain_adults | 3.972 | 0.000 | -0.127 | 0.088 | 0.039 |
| P A | loss_children | 1.156 | 0.606 | -0.173 | -0.185 | -0.248 |
| P A | loss_adults | 0.734 | 0.002 | -0.012 | 0.006 | 0.004 |
| E0 OFF | gain_children | 4.441 | 2.632 | -1.811 | -0.267 | -0.553 |
| E0 OFF | gain_adults | 3.972 | 0.000 | -0.183 | 0.066 | 0.117 |
| E0 OFF | loss_children | 1.156 | 0.790 | -0.283 | -0.256 | -0.251 |
| E0 OFF | loss_adults | 0.734 | 0.001 | -0.017 | 0.003 | 0.013 |
| E0 A | gain_children | 4.441 | 1.889 | -1.014 | -0.287 | -0.588 |
| E0 A | gain_adults | 3.972 | 0.000 | -0.125 | 0.086 | 0.039 |
| E0 A | loss_children | 1.156 | 0.671 | -0.166 | -0.264 | -0.241 |
| E0 A | loss_adults | 0.734 | 0.000 | -0.009 | 0.005 | 0.004 |

### 5c. mBk: probability-weighted mean k share by nongroup alternative (P) and the nongroup change, P minus E0

mB 0.060; mS 0.330; mG 0.062; oB 0.145; oS 0.291; oG 0.080

| ECD | (dMKT) P minus E0 (M) | (dOFF) P minus E0 (M) | (dMCD) P minus E0 (M) |
|---|---|---|---|
| OFF | 0.097 | 0.056 | -0.133 |
| A | 0.184 | 0.116 | -0.276 |

### 5d. Batch diagnostic: k-variant cells unavailable at the SOLVED factor (all 9,040 k-eligible HIUs; the losing HIUs among them)

k cells unavailable at BASE premiums (beside the solved-factor count): not saved in the arm objects (only the solved-factor counts were saved), so not shown.

| Arm | k-eligible HIUs | k cells unavailable (all) | loss HIUs (in k) | k cells unavailable (loss HIUs) | loss HIUs (all) |
|---|---|---|---|---|---|
| P OFF | 9040 | 7719 | 271 | 216 | 271 |
| P A | 9040 | 7759 | 271 | 216 | 271 |
| U OFF | 9040 | 7717 | 271 | 216 | 271 |
| M-N OFF | 9040 | 7820 | 271 | 220 | 271 |
| M-D OFF | 9040 | 7765 | 271 | 216 | 271 |

### 5e. dMCD by FPL band, newly eligible children (P)

| ECD | FPL measure | band | persons (M) | dMCD esi_priority | dMCD any_source |
|---|---|---|---|---|---|
| OFF | fpl | 100-138 | 0.171 | 0.135 | 0.137 |
| OFF | fpl | 200+ | 34.626 | 21.387 | 32.708 |
| OFF | fpl | 50-100 | 0.194 | 0.163 | 0.169 |
| OFF | fpl | 138-200 | 0.276 | 0.223 | 0.267 |
| OFF | fpl | 0-50 | 0.190 | 0.164 | 0.166 |
| OFF | fpl | ALL | 35.457 | 22.072 | 33.447 |
| OFF | fpl_cell | 100-138 | 0.522 | 0.338 | 0.393 |
| OFF | fpl_cell | 200+ | 33.771 | 20.733 | 31.956 |
| OFF | fpl_cell | 50-100 | 0.175 | 0.149 | 0.153 |
| OFF | fpl_cell | 138-200 | 0.840 | 0.726 | 0.818 |
| OFF | fpl_cell | 0-50 | 0.148 | 0.126 | 0.127 |
| OFF | fpl_cell | ALL | 35.457 | 22.072 | 33.447 |
| A | fpl | 100-138 | 0.171 | 0.131 | 0.131 |
| A | fpl | 200+ | 34.626 | 13.006 | 30.323 |
| A | fpl | 50-100 | 0.194 | 0.162 | 0.168 |
| A | fpl | 138-200 | 0.276 | 0.199 | 0.257 |
| A | fpl | 0-50 | 0.190 | 0.163 | 0.163 |
| A | fpl | ALL | 35.457 | 13.661 | 31.043 |
| A | fpl_cell | 100-138 | 0.522 | 0.324 | 0.373 |
| A | fpl_cell | 200+ | 33.771 | 12.436 | 29.652 |
| A | fpl_cell | 50-100 | 0.175 | 0.150 | 0.152 |
| A | fpl_cell | 138-200 | 0.840 | 0.626 | 0.740 |
| A | fpl_cell | 0-50 | 0.148 | 0.125 | 0.125 |
| A | fpl_cell | ALL | 35.457 | 13.661 | 31.043 |

Undocumented newly eligible children (P): persons and dMCD (esi_priority)

| ECD | persons (M) | dMCD (M) |
|---|---|---|
| OFF | 0.907 | 0.668 |
| A | 0.907 | 0.570 |

## 6. What is not claimed

Not a CBO-equivalent score, not a forecast; the ECD range is not a bound on the truth; B1 is a cohort limit; the 1,209/271-HIU line is a model effect, not an estimate of the policy; legal readings are the author's reading of the bill text.
