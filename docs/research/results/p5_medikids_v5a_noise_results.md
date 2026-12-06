# MediKids Stage 1: imputation-seed noise benchmark, results (lead, 2026-12-01; UNREVIEWED draft)

Governs with `p5_medikids_v5a_noise_prereg.md` (addendum 1), `p5_medikids_stage1_v5a_results.md`. Runner `p5_medikids_noise_batch.R` (commit 777fa0e), six batches, all DONE, no abort. Pair check passed before scoring (person and household files for seeds 507 to 509 differ only in `esi_replaced` and `cov_esi_adj`; wealth identical; each differs from v4). Seed 506 values come from the v4 and v5a Stage 1 batches. Grid per file: P (OFF, A), M-N (OFF), M-D (OFF, A). Paired differences d = household minus person, same seed. All statistics are in `p5_medikids_v5a_noise_paired_2026-12-01.csv`. Static CY2026, children 0-18, $B federal Medicaid/CHIP cost reading (a); NOT a CBO-equivalent score.

## 1. Answer

1. **The headline carries seed noise of about 2.7B (P OFF) and 0.8B (P A).** Person-draw P OFF federal cost across the four seeds is 108.5 (v4's committed seed), 111.2, 110.3, 114.9B (SD 2.66B); arm A is 66.9, 67.2, 66.3, 68.2B (SD 0.78B). The parent headline of 108.5B is one draw, at the low end.
2. **The v5a rerun's +2.9B in P OFF is within that noise.** The four paired differences are +2.83 (seed 506), +3.05, -0.06, -0.75B: mixed signs, mean +1.27B, SE 0.98B. Label: no detectable effect.
3. **In arm A the household draw adds about +1.2B (+1.8%).** Paired differences +0.52, +2.36, +0.65, +1.31B, all positive, mean +1.21B, SE 0.42B (2.9 SE; below the pre-registered 3.18 SE, so "suggestive", not "distinguishable"). With only the three new seeds: +1.44B, all positive, suggestive. Materiality |mean d| / N = 1.55 (above 1 but the SD is itself a 3-df estimate).
4. **A directional shift toward Medicaid-only appears in arm A.** Medicaid-only change +0.25M and employer change -0.26M (all four pairs same sign; suggestive); the uninsured change is smaller in absolute value by 0.013M in most arms (same sign across seeds, tiny). Under ECD OFF the same signs are mixed across seeds (no detectable effect).
5. **The pre-registered bounds of the v5a rerun hold under reseeding.** The person-draw files on seeds 506 to 509 give P OFF 108.5 to 114.9B (bound 97.7 to 119.4), P A 66.3 to 68.2B (bound 56.9 to 76.9), OFF-minus-A gap 41.6, 44.0, 43.9, 46.7B (bound 25 to 50). The soft marker D2 (gap at or below 41.6B) is met only by seed 506 itself: its miss in the rerun was noise.

## 2. Table (all four pairs; N = SD of the four person-draw values)

| Arm, ECD | Statistic | mean d | SE | same sign | N | label |
|---|---|---|---|---|---|---|
| P OFF | federal (a), $B | +1.27 | 0.98 | no | 2.66 | no detectable effect |
| P A | federal (a), $B | +1.21 | 0.42 | yes | 0.78 | suggestive |
| P OFF | dual change (M) | -0.23 | 0.18 | no | 0.50 | no detectable effect |
| P A | dual change (M) | -0.01 | 0.11 | no | 0.21 | no detectable effect |
| P A | Medicaid-only change (M) | +0.25 | 0.08 | yes | 0.16 | suggestive |
| P A | employer change (M) | -0.26 | 0.09 | yes | 0.17 | suggestive |
| M-N OFF | federal (a), $B | -0.07 | 0.05 | no | 0.15 | no detectable effect |
| M-D OFF | federal (a), $B | +2.12 | 1.99 | no | 2.51 | no detectable effect |
| M-D A | federal (a), $B | +1.29 | 0.48 | yes | 0.56 | suggestive |

With the three new seeds only (3 pairs, t = 4.30 for 2 df): P A federal +1.44B suggestive; M-N OFF uninsured change +0.020M "distinguishable" (a tiny shift, 0.02M); everything else no detectable effect or suggestive as above.

## 3. Pre-registered soft expectations (addendum 1 item 6)

SD of the four d_s for P OFF federal 0.3 to 3B: 1.95B, met. N for P OFF 0.3 to 4B: 2.66B, met. |C| within 5B: met. "Dual count differs about +/- 0.2M across seeds": the scenario dual change in P OFF varies with SD 0.50M across person seeds (10.2 to 11.4M), MISSED (the expectation was loosely stated for base duals and I did not check those; the scenario statistic is larger). Availability counts (gain / loss / k-eligible) were 1,210 / 271 / 9,040 on the new seeds (1,209 on seed 506): the k-eligible exactness held; the gain count differs by one HIU, recorded, not an abort.

## 4. What this means and does not

- **For the v5 decision.** The household-coherent draw has no detectable effect on the headline P OFF cost on this evidence and a small positive effect (about 1.2B, 2%) on arm A. v5 does not move the headline outside the imputation noise, and v4 stays the headline.
- **For the headline's precision.** The parent's 108.5B should carry a note that one reseed of the dual imputation moves it by about +/- 2.7B (1 SD, four seeds). That is a statement about this pipeline's imputation noise only.
- Limits (addendum 1 items 7 and 9 stand): three degrees of freedom, so every label is fragile; seed 506 is privileged (parameters fit on it); q is held fixed in household mode; structural and parameter uncertainty are not measured; the ECD1 identification problem and the zero dual-cost convention are untouched, and they, not the imputation seed, drive the 12-fold range. The analytic benchmark sqrt(sum w^2 p(1-p)) promised in addendum 1 item 5 was NOT computed. Unreviewed.
