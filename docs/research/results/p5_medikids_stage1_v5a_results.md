# MediKids Stage 1 on base file v5a: results of the sensitivity rerun (lead, 2026-12-01; UNREVIEWED draft)

Governs with `p5_medikids_stage1_v5a_prereg.md` (addenda 1 and 2) and `p5_medikids_stage1_results.md` (parent, v4 base file; stays the headline). Batch: runner `p5_medikids_stage1_batch_v5a.R`, commit 64abbb5, output `choice_model/output/p5_medikids_stage1_v5a_batch_64abbb5_2026-12-01_123915/` (13 arms, two base calibrations, DONE, no abort, 10.3 min). Gates run first and passed: `test_p5_mbk_ecd_v5a`, `check_mbk_stageb_identity_v5a on_mask`, dry run. No arm was rerun and no parameter was changed after any output existed. Static CY2026, S. 5037 as written, children 0-18; NOT a CBO-equivalent score. Dollars in billions per year, 2026 dollars.

## 1. Answer

On a household-coherent dual imputation the Stage 1 score barely moves. Federal Medicaid/CHIP cost (reading (a)) in P with ECD OFF is 111.4B against 108.5B (+2.7%), and in arm A 67.5B against 66.9B (+0.9%). Newly eligible uninsured children fall by 2.45M (OFF) and 2.48M (A) against 2.47M and 2.50M. The taste-rule range stays about twelvefold (total cost 111.6B for P OFF against 9.2B for M-N). The conclusion in the parent write-up does not change.

## 2. Side by side (P, ECD OFF and arm A; parent v4 beside v5a)

| Row | v4 OFF | v5a OFF | v4 A | v5a A |
|---|---|---|---|---|
| Federal Medicaid/CHIP cost, reading (a) ($B) | 108.5 | 111.4 | 66.9 | 67.5 |
| Total Medicaid/CHIP cost ($B) | 108.8 | 111.6 | 66.9 | 67.4 |
| Net federal, reading (a) ($B) | 72.2 | 73.7 | 44.4 | 44.3 |
| Newly eligible uninsured, change (M) | -2.47 | -2.45 | -2.50 | -2.48 |
| Medicaid-only, change (M, esi_priority) | 22.07 | 22.65 | 13.66 | 13.77 |
| Dual, change (M) | 11.38 | 10.84 | 17.38 | 17.05 |
| Employer coverage, change (M) | -16.99 | -17.59 | -8.63 | -8.74 |
| Model-implied take-up, esi_priority (%) | 62.2 | 63.9 | 38.5 | 38.8 |
| M-N total cost ($B) | 9.1 | 9.2 | 9.9 | 10.0 |
| M-D federal (a) ($B) | 70.9 | 78.2 | 50.2 | 52.2 |
| OFF minus A, federal (a) ($B) | 41.6 | 43.9 | | |

Availability counts (gain / loss / k-eligible HIUs) are 1,209 / 271 / 9,040 under both ECD arms, identical to the parent (the prereg expected gain and loss to differ; they did not). The tables script printed n/a in the "held-constant newly eligible" row of the v5a tables (a table-script path issue; the count is in `01_count_gate.txt` and equals the parent's 2.74M).

## 3. Pre-registered bounds (addendum 1)

| # | Bound | v5a | Result |
|---|---|---|---|
| 1 | P OFF federal (a) within 97.7 to 119.4B | 111.4 | met |
| 2 | P A federal (a) within 56.9 to 76.9B | 67.5 | met |
| 3 | OFF minus A gap in 25 to 50B | 43.9 | met |
| 4 | newly eligible uninsured change: OFF -2.47 +/- 0.15, A -2.50 +/- 0.15 | -2.45, -2.48 | met |
| 5 | M-N total cost 6 to 20 times lower than P OFF (parent 12) | 111.6 / 9.2 = 12.1 | met |
| 6 | Split among the 30.12M newly eligible children with base employer coverage within 2.5M of 17.0 / 11.4 (Medicaid-only = -dESI, dual = d_dual, employer-only = remainder) | 17.59 / 10.84 / 1.69 | met |
| 7 | k-eligible HIUs exactly 9,040; gain and loss recorded | 9,040; 1,209 / 271 | met (gain and loss did not differ) |
| D1 (soft) | OFF moves less than A | OFF +2.9B, A +0.6B | MISSED |
| D2 (soft) | gap at or below the parent's 41.6B | 43.9B | MISSED |

## 4. What this does and does not show

- Per addendum 1 item 8: the P cost and the OFF-minus-A gap are not sensitive, on this single imputation draw, to sibling-level mixing. This is NOT a statement about the 111.6B to 9.2B taste-rule range (only M-N is bounded, by the ratio) or about the zero-dual-cost convention.
- Direction: v5a shifts about 0.6M children from Medicaid-only-neutral toward more Medicaid-only (Medicaid-only +0.6M, employer -0.6M, dual -0.5M), consistent with v5a having 0.14M fewer ESI and dual children in the base. The soft marker D1 failed: the movement is in OFF, not in A. I did not predict that, and addendum 1 item 3(b) had already said OFF's observed alternatives change.
- The largest move is in M-D (donor-cell taste): federal 70.9 to 78.2B (+10%), 50.2 to 52.2B in A. M-D carries no pre-registered bound.
- Limits stand: one draw confounds coherence with a fresh random realization, and no noise benchmark (alternate seeds under the person draw) exists, so the 2.9B and the 0.5M split moves cannot be attributed to coherence. Parameters were fit on v4. The first-order identification problem (arm A calibrated to the imputation's q, dual cost 0, ECD1 uncalibrated) is untouched. v5a is unreviewed beyond the tests in `base_file/v5_dual_decisions.md`; this write-up has had no reviewer pass.
- Code departure (addendum 2): `21_nondep_par.R` carries a two-line roundoff clamp the parent batch did not; it cannot touch Stage 1.

## 5. Decision for the owner

Keep v4 as the headline (no change in any conclusion). Whether v5 becomes the default base file, and whether a seed-sensitivity run (three alternate draws, person and household) is worth doing to put a noise floor on the 2.9B, are the owner's calls.
