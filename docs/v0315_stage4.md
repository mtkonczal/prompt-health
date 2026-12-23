# v0.3.15 Stage 4: ten-year baseline and permanent credits

December 23, 2026. Branch `v0315-stage4-baseline`. Uses the provisional Stage 3 candidate, so every number here depends on that being approved. Rerun after the Stage 3 correction to the imputed-offer fix; little moved.

## Main result

Credit spending under current law comes to $850B over fiscal years 2027-2035, against CBO's $853B. The match hides two offsetting misses: the model has 9% fewer Marketplace enrollees and spends 9% more on each, on average.

Permanent enhanced credits match CBO on coverage and miss on cost. The model has net federal cost of $462B over 2027-2035; CBO has $326B. The model is 42% higher, or 35% higher with gradual employer response.

## Baseline, under 65 (millions)

| | 2027 model | 2027 CBO | 2036 model | 2036 CBO |
|---|---:|---:|---:|---:|
| Employer | 164.6 | 162.9 | 164.2 | 165.9 |
| Medicaid and CHIP | 69.9 | 72.1 | 61.8 | 62.1 |
| Marketplace | 11.7 | 12.8 | 13.5 | 14.7 |
| Other nongroup and Basic Health | 3.3 | 4.7 | 2.0 | 5.5 |
| Uninsured | 28.7 | 32.6 | 36.2 | 35.4 |

Marketplace enrollment follows CBO's changes from 2026 by construction. So does Medicaid, but only for people the model counts as mainly on Medicaid: that group falls 12.3M by 2036, the same as CBO. The row above counts everyone with Medicaid, including those who also have other coverage, and falls 9.5M. The 2026 starting levels are the model's own, so a gap in 2026 carries forward. Employer coverage, other nongroup and the uninsured are not tied to CBO. The model's uninsured count rises 10.7M from 2026 to 2036, against 6.8M for CBO. Another 1.2M people, mostly with only Medicare or military coverage, are outside these groups.

## Permanent credits

| | 2027 | 2030 | 2035 |
|---|---:|---:|---:|
| Insured, model (M) | 3.4 | 3.5 | 3.8 |
| Insured, CBO (M) | 3.5 | 3.6 | 3.8 |
| Marketplace, model (M) | 6.0 | 6.6 | 8.0 |
| Employer, model (M) | -2.6 | -3.1 | -4.3 |
| Benchmark premium, model (%) | -5.4 | -5.4 | -4.4 |
| Net cost, model, fiscal year ($B) | 40.3 | 46.7 | 65.8 |
| Net cost, CBO, fiscal year ($B) | 31.9 | 32.8 | 43.9 |

CBO's average benchmark change is -7.6%. Its numbers are from September 2025 (publication 61734).

What is known about the cost gap:

- **Credits per enrollee explain some of the early gap and none of the late one.** In the baseline they run 18% above CBO's in 2027, 13% in 2030 and level with CBO's by 2035. If the same excess carries over to the added credits, that is about $6.5B of the $14B gap in 2030 and almost none of the $22B gap in 2035.
- **CBO's timing is probably not the cause.** Its January 2026 score of a temporary extension, made after 2026 premiums were set, has a net cost of $29.5B in fiscal 2028. The model has $40.9B for the permanent version.
- **The premium response explains part.** In 2030 the benchmark falls 5.4% in the model, about 2 points less than CBO's average. On roughly $145B of credits that is about $3B more. It could be larger, because the drop applies to full premiums and not only the part credits cover.
- **The gap grows.** The model's cost rises about 7% a year from 2028 to 2035 and CBO's about 5%. The model's employer losses also grow, from 2.5M to 4.3M.

The rest is unexplained. The split below is of the model's own added cost, not of the gap with CBO. In 2026 terms, the $48.4B in added credits splits this way:

| | $B |
|---|---:|
| People already enrolled, after the drop in premiums | 5.6 |
| New Marketplace enrollees, employer offers held fixed | 33.5 |
| Changes in employer offers | 9.4 |

About a third of the new-enrollee cost ($10.3B) is at 150-200% of poverty, and $7.7B is above 400%. CBO does not publish this split, so it cannot say which part is wrong. Table: `results/v0315_stage4/credit_cost_split_2026.csv`.

## Gradual employer response

The table above gives employers their full long-run response from the first year. With `--persist`, each worker's offer moves only part of the way each year, as in v0.3.10's separate persistence path.

| | 2027 | 2030 | 2035 |
|---|---:|---:|---:|
| Insured (M) | 3.8 | 3.9 | 4.2 |
| Employer (M) | -0.9 | -1.3 | -2.1 |
| Benchmark premium (%) | -5.7 | -5.8 | -4.9 |
| Net cost, fiscal year ($B) | 38.2 | 44.8 | 62.7 |

Net cost over 2027-2035 falls to $442B, still 35% above CBO. The insured gain rises above CBO's, 4.2M against 3.8M in 2035. This is the version a ten-year report should use, so the report would currently miss on cost and run somewhat high on coverage.

On the earlier candidate, this run matched the separate persistence path to four digits in 2026, before anything grows.

## Not in these numbers

- **Enrollment inertia.** People adjust fully each year.

## Employer premium growth

The model and the budget ledger grew employer premiums at different rates. The ledger used the growth in JCT's tax exclusion per enrollee; the model used its own premium path. `--esi_path=model` puts the ledger on the model's path. The default is unchanged. It raises the ten-year net cost of permanent credits from $535B to $542B (calendar 2027-2036), measured on the earlier candidate. The tables above use the model's path, and now give $540B.

## Two failed runs in 2033

Both came from budget cliffs. When one household crosses an affordability threshold, premiums jump by a tiny amount, and there may be no exact solution.

1. The joint premium solver gave up, and the nested solver looped until its limit. The joint solver's accepted error is now a setting, `prem_joint_stall_tol`. Default 0.00001; these runs use 0.0001.
2. The employer-offer loop then flipped between two states 0.0002 apart. These runs use an `offer_outer_tol` of 0.0005 instead of 0.00001.

On the earlier candidate, 2032 was solved both ways. The largest difference was $0.0002B and about 100 people.

## Commands

Full employer response:

```bash
Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers v0315c2_full --config=choice_model/config/v0315_candidate.R --ledger --esi_path=model --set=prem_joint_stall_tol=1e-4,offer_outer_tol=5e-4
```

Gradual employer response. Always start in 2026: a run that starts later treats its first year as the policy's first year.

```bash
Rscript choice_model/run_projection.R aligned 2026:2036 baseline,perm_offers v0315c2_gradual --config=choice_model/config/v0315_candidate_persistence.R --ledger --persist --esi_path=model --set=prem_joint_stall_tol=1e-4,offer_outer_tol=5e-4
```

Exploratory public option:

```bash
Rscript choice_model/run_projection.R aligned 2028:2036 baseline,po_offers v0315c2_po --config=choice_model/config/v0315_candidate.R --ledger --esi_path=model --set=prem_joint_stall_tol=1e-4,offer_outer_tol=5e-4
```

Then the tables:

```bash
Rscript choice_model/validation_v2/24_v0315_ten_year.R
```

Tables are in `results/v0315_stage4/`.
