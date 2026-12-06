# Dual-child count convention in the enhanced-credit scenarios and in the base year (report)

ANALYSIS ONLY: no model code, default or switch changed. Branch `p3-dual-convention`. Expectations were committed first
(`p3_dual_convention_expectations.md`, 1e04bb2). Script `analysis/p3_dual_convention.R` (Session 14 config through `cm_params_from_config`),
one R process started only when no other R job ran; 2.4 min setup, about 6 min total, tables `p3_dual_*_2026-11-28.csv`.
Method as in `p3_pubchild_diag.md`: Medicaid (and ESI) change = sum over alternatives of the probability shift times the weight of members counted
as Medicaid (ESI) under each alternative; flows allocated pro rata within HIU; a D child (cover code `D` in ECD: on the employer plan with Medicaid secondary)
is counted as ESI only in the model (`fm_member_type`, 08:66).

**Reproduction.** Run exactly as `run_projection.R` does for 2026 (current-law base at observed premiums, silver loading, two WTP passes): perm_offers
offers lost 2.701M, benchmark factor 0.9513, modeled Medicaid change **+0.5015M**, employer **-3.5009M**, uninsured -3.4099M; temporary (`s3385_offers`,
same enhanced schedule, kappa_temp 9.75e-5) offers lost 1.067M, factor 0.9443, Medicaid **+0.4141M**, employer **-2.1027M**, uninsured -4.0422M. These equal the
refresh CSV (+0.50 / -3.50, +0.41 / -2.10).

## 1. Medicaid and employer change by convention (M persons, modeled; singles have no D children)

| | Medicaid, families | Medicaid, singles | **Medicaid, total** | Employer, families | Employer, singles | **Employer, total** |
|---|---|---|---|---|---|---|
| **perm_offers** current (D as ESI) | +0.523 | -0.021 | **+0.502** | -2.508 | -0.993 | **-3.501** |
| D as Medicaid | +0.121 | -0.021 | **+0.100** | -2.107 | -0.993 | **-3.100** |
| split 50/50 | +0.322 | -0.021 | **+0.301** | -2.307 | -0.993 | **-3.300** |
| both (CBO-style double count) | +0.121 | -0.021 | **+0.100** | -2.508 | -0.993 | **-3.501** |
| **temporary** current | +0.453 | -0.039 | **+0.414** | -1.580 | -0.523 | **-2.103** |
| D as Medicaid | +0.099 | -0.039 | **+0.060** | -1.225 | -0.523 | **-1.748** |
| split 50/50 | +0.276 | -0.039 | **+0.237** | -1.402 | -0.523 | **-1.925** |
| both | +0.099 | -0.039 | **+0.060** | -1.580 | -0.523 | **-2.103** |

The uninsured change, and so the insured effect, is identical under every convention (no probability changes). The convention that matches how CBO's tables count people
(a person with two sources appears in each) is **both**: Medicaid +0.100M and employer -3.501M (perm), Medicaid +0.060M and employer -2.103M (temporary).
**D as Medicaid** gives the same Medicaid number but removes the D children from the employer count (-3.100M, -1.748M); it is a person-count convention that would
not match CBO's double-counting tables on the ESI side.

## 2. How much of the +0.50M (+0.41M) is the ECD relabeling

Family Medicaid change by the alternative the probability mass leaves (M; "artifact" = model count minus D counted as Medicaid):

| Source | perm: current | perm: D as Medicaid | perm artifact | temp: current | temp: D as Medicaid | temp artifact |
|---|---|---|---|---|---|---|
| **ECD1 / ECD2** | **+0.4316 (82.6%)** | -0.0002 | **+0.4318** | **+0.3666 (80.9%)** | +0.0001 | **+0.3665** |
| EF1 / EF2 | +0.0687 (13.1%) | +0.0690 | -0.0004 | +0.0532 (11.7%) | +0.0533 | -0.0002 |
| UN | +0.0306 (5.9%) | +0.0306 | 0 | +0.0329 (7.3%) | +0.0329 | 0 |
| S1 / S2 / S12 | +0.0133 (2.6%) | +0.0134 | 0 | +0.0089 (2.0%) | +0.0089 | 0 |
| SPO* | -0.0204 (-3.9%) | +0.0095 | -0.0300 | -0.0078 (-1.7%) | +0.0040 | -0.0117 |
| Others (EPO*, PUB, mX, oX, SMk) | about 0 | | | about 0 | | |
| **Family total** | **+0.5227** | **+0.1214** | **+0.4013** | **+0.4534** | **+0.0988** | **+0.3546** |

About 81-83% of the family Medicaid gain is flows out of ECD, and 80% of the family gain (0.40M of 0.52M; 0.35M of 0.45M) is a pure convention effect. The employer
count carries the same children: employer change from flows out of ECD is -0.651M (current) against -0.219M (D as Medicaid) in perm, -0.540M against -0.173M in the temporary scenario.
The difference, 0.432M and 0.366M, equals the D children who "leave ESI": employer change is less negative by **0.40M (perm) and 0.355M (temp)** when D is counted as Medicaid.

## 3. What this does to the Session 14 Medicaid match

- The Session 14 write-up (PROGRESS_PLAN D19, "M4 closes the Medicaid miss") records +0.50M (60437 +0.5) and +0.41M (S.3385 +0.4). On the count that
  matches CBO's tables (both), the model's Medicaid change is **+0.10M and +0.06M**, a shortfall of about 0.40M and 0.34M. CBO 60437 (PDF p. 5): "a 500,000 combined increase
  in enrollment in Medicaid and CHIP", "driven primarily by a reduction in offers of employment-based coverage" (averages over 2025-2034, a permanent extension). The match at +0.50M was
  produced by 0.40M of counted dual children, not by children moving to Medicaid.
- Before M4 the model had +0.22M (D19). M4 raised the singles' Medicaid change (the credit bar), which here is -0.021M (perm), -0.039M (temporary); the match came from the family convention effect on top.
- The model has no Medicaid-eligible, ESI-covered, **not enrolled** child who can join Medicaid when the offer is lost: every pub child with employer coverage in the base is already a dual
  (`p3_pubchild_diag.md`, 100% of the 0.611M observed-ESI pub group), because the base file's Medicaid imputation is added alongside employer coverage (`base_file/R/09_medicaid_adjust.R`). CBO's text attributes its
  Medicaid gain to lost offers, which for children is exactly this woodwork move. This is the mechanism the pub-child design (Option A) tried to reach through `pi`; the diagnosis
  shows the gap is in the base-file duals and the count, not in a take-up parameter on exit, and the corrected model is below CBO, not above.
- Vintage and scope caveats: CBO's +0.5M is a 2025-2034 average of a permanent extension; the model's is a 2026 static response at the 2026 base. Medicaid is "modeled persons" (held-constant Medicaid persons do not change).

## 4. Base-year children (ages 0-18, 2026) under each convention, against CBO

**Comparator.** CBO publication 62539 (*Federal Subsidies for Health Insurance: 2026 to 2036*, July 2026), file
`references/baselines/2026-07_62539_federal_subsidies_2026-2036_data.xlsx`, sheet **Figure 7**, "Health Insurance Coverage, by Age, 2026 and 2036", the **ages 0-18** column for 2026
(extracted in `targets/coverage_targets_long.csv`, `age_group` age_0_18): employment-based coverage **38.384M**, Medicaid and CHIP **37.324M**, uninsured 4.792M, total population 76.778M. The table
double-counts people with more than one source (no adjustment row). The base file's children (`A_AGE` <= 18): 77.82M (1.04M above CBO's social-security-area figure).

Observed adjusted coverage in the base file (all children 0-18): employer only 32.33M, **dual 6.04M**, Medicaid only 31.23M. Modeled children: families ESI 35.71M (of which D 4.74M), Medicaid 30.84M; singles Medicaid 0.04M;
held-constant children 4.66M (ESI only 1.42M, dual 0.81M, Medicaid only 0.97M).

| Basis | Convention | ESI (M) | Medicaid (M) | ESI minus CBO | Medicaid minus CBO |
|---|---|---|---|---|---|
| Base-file flags | current (D as ESI) | 38.37 | 31.23 | -0.01 | **-6.09** |
| | D as Medicaid | 32.33 | 37.28 | -6.05 | -0.05 |
| | split 50/50 | 35.35 | 34.25 | -3.03 | -3.07 |
| | **both** | **38.37** | **37.28** | **-0.01** | **-0.05** |
| Model-predicted base (modeled + held) | current (D as ESI) | 37.94 | 31.85 | -0.44 | **-5.48** |
| | D as Medicaid | 32.40 | 37.39 | -5.99 | +0.07 |
| | split 50/50 | 35.17 | 34.62 | -3.22 | -2.70 |
| | **both** | **37.94** | **37.39** | **-0.44** | **+0.07** |

The adjusted flags counted in each source (both) reproduce CBO's children within 0.05M, by construction of the base-file adjustment (it targets these two CBO rows with duals counted in both). The model's own convention (current)
reports **Medicaid 5.5M below CBO's 37.3M** for children (6.1M below on the flags), with employer coverage matching because the duals sit inside ESI. The model-predicted base under *both* is within
0.44M (ESI) and 0.07M (Medicaid) of CBO: the calibration (by cell, on priority types) preserves the totals, so the convention is the only gap.

## Expectations versus results

| Expectation | Result |
|---|---|
| 60-85% of perm_offers Medicaid change from ECD flows; singles under 0.03M | 82.6% of the family gain; singles -0.021M. match |
| D as Medicaid: perm +0.08 to +0.22M (total under 0.25M) | families +0.121M, total +0.100M. match |
| split 50/50 about +0.25-0.35M | +0.301M. match |
| temporary: same share, D as Medicaid +0.06 to +0.18M | 80.9%; total +0.060M (families +0.099M). match (lower edge) |
| M4 "closes the Medicaid miss" is partly a coincidence of the convention; model below CBO under the CBO count | +0.100M against +0.5M (perm), +0.060M against +0.4M (temp). confirmed, stronger than "partly" |
| Employer less negative by 0.25-0.45M under D as Medicaid | +0.401M (perm), +0.355M (temp). match |
| Insured unchanged by convention | unchanged (uninsured -3.4099M, -4.0422M in all conventions). match |
| Base children, both within about 1M of CBO | 0.01 / 0.05M (flags), 0.44 / 0.07M (model). match |
| current Medicaid about 5-6M below CBO; D as Medicaid ESI about 5M below; split 2.5-3M | -6.09 / -5.48M; -6.05 / -5.99M ESI; -3.0 to -3.2M. match, slightly above the range |

Surprises: (i) no surprise in direction, but the corrected Medicaid change is far below CBO (about one fifth), which I had expected to be "below" without sizing; (ii) the singles' Medicaid
change is negative in both scenarios (M4 effect), so the whole positive Medicaid change was family relabeling; (iii) dual children number 6.04M in the base file: the 5.24M modeled pub duals of the pub-child diagnostic plus 0.81M held-constant children (the held-constant duals never enter the choice model, so they do not affect the scenario changes).

## Implications (diagnosis only, no change made)

1. A reporting-only change would make the Medicaid and employer totals comparable to CBO: report Medicaid including duals ("both"), default off and bit-identical. On that basis the model's
   Medicaid response to the enhanced credits is about one fifth of CBO's and should be listed as a miss, not a match, in PROGRESS_PLAN's Session 14 held-out table.
2. The structural gap is in the base: no Medicaid-eligible ESI-covered child outside Medicaid exists to join when an offer is lost. Revisiting the base-file Medicaid imputation for ESI children (rate and who gets it) is the
   lever that could create CBO's offer-loss-to-Medicaid move; this is a base-file decision, not a choice-model one. It would also change base-year dual counts, which now match CBO exactly under *both*, so any change has to
   keep the duals at CBO's 4.7M-implied level. Not tested here.
3. The pub-child Option A (`p3_pubchild_design.md`) stays dropped; this result gives no support for a take-up parameter.

## Caveats

Conventions change the weights used to count persons, not probabilities or shifters; employer and Medicaid persons here are modeled persons (held-constant persons do not move). Pro rata flow allocation. CBO's Medicaid
figure is a 2025-2034 average (60437, a permanent extension); the temporary comparator +0.4 is the S.3385 result recorded in PROGRESS_PLAN (not re-read from the CBO file in this task). The base-year comparison is for ages 0-18 only (CBO's Figure 7 age split);
the model's 1.04M extra children come from the CPS universe against CBO's social-security-area population.
